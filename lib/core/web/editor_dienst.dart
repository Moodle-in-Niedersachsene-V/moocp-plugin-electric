import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../mcp/schluesselvergleich.dart';
import 'browser_oeffner.dart';
import 'editor_ergebnis.dart';
import 'statische_dateien.dart';

/// Größte Nachricht, die eine Seite senden darf. Ein Entwurf ist wenige
/// Kilobyte groß; die Grenze schützt nur vor Unsinn.
const _hoechstGroesse = 8 * 1024 * 1024;

/// Die Seite darf nur Eigenes laden und nichts senden außer an das Plugin. Das
/// setzt „nichts wird von außen geladen“ im Browser durch, auch wenn ein
/// Editor einmal eine fremde Adresse einbinden wollte. Inline-Skripte und
/// -Stile bleiben erlaubt, weil die Seiten des Editors welche haben.
const _inhaltsrichtlinie =
    "default-src 'self'; script-src 'self' 'unsafe-inline'; "
    "style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; "
    "connect-src 'self'; frame-ancestors 'none'";

/// Lokaler Webserver für die Editoren im Browser ([ADR 0002](../../../docs/adr/0002-editor-im-browser.md)).
///
/// Er hört nur auf `127.0.0.1`, liefert Dateien aus `web/` aus und wickelt je
/// geöffnetem Editor eine Sitzung ab. Er läuft nur, solange ein Editor offen
/// ist. Es ist höchstens einer offen: Ein neuer Aufruf löst den offenen ab.
///
/// Der Schlüssel steht als erstes Pfadsegment der Adresse
/// (`http://127.0.0.1:<Port>/<Schlüssel>/<Seite>`) und gilt für genau eine
/// Sitzung. Im Pfad statt in der Abfrage, weil dann alle relativen Adressen der
/// Seite (Skripte, Stile, Aufrufe an das Plugin) ihn ohne Zutun der Seite
/// mitnehmen. In den `Referer` fremder Seiten kann er nicht geraten, weil die
/// Seiten nichts Fremdes laden; zusätzlich sendet der Server `Referrer-Policy:
/// no-referrer`.
///
/// Die Seite holt ihren Entwurf unter `api/entwurf`, sendet den Stand mit
/// `POST api/fertig` oder den Abbruch mit `POST api/abbrechen` und fragt unter
/// `api/status` einmal je Sekunde, ob die Sitzung noch offen ist. Abfragen statt
/// einer offenen Verbindung (Long-Poll, Server-Sent Events): Es bleibt keine
/// Anfrage hängen, die das Schließen des Servers aufhält, und es gibt keinen
/// Wiederverbindungszustand.
final class EditorDienst {
  EditorDienst({
    required this.webOrdner,
    BrowserOeffner? browser,
    Random? zufall,
  }) : _browser = browser ?? StandardBrowser(),
       _zufall = zufall ?? Random.secure();

  /// Der Ordner `web/`, aus dem Dateien ausgeliefert werden.
  final Directory webOrdner;

  final BrowserOeffner _browser;
  final Random _zufall;

  Future<HttpServer>? _server;
  final _sitzungen = <String, _Sitzung>{};
  _Sitzung? _aktiv;

  /// Ist ein Editor offen?
  bool get offen => _aktiv != null;

  /// Läuft der Server? Nur offene Editoren halten ihn am Leben.
  bool get laeuft => _server != null;

  /// Öffnet [seite] (Pfad unter `web/`, etwa `logik/editor/erstellen.html`) im
  /// Standardbrowser und liefert, wenn der Editor endet, wie er endete.
  ///
  /// [entwurf] (JSON) bekommt die Seite unter `api/entwurf`; `null` heißt, es
  /// gibt keinen. [abbruchDurchKi] ist die Verbindung zum Abbruch des
  /// Werkzeugaufrufs: Sobald das Future endet (mit Wert oder Fehler), endet der
  /// Editor ohne Stand. Ein offener Editor, der noch läuft, endet mit
  /// [EditorErsetzt], sobald dieser Aufruf kommt.
  ///
  /// [pruefeStand] prüft den Stand, den die Seite mit „Fertig“ sendet: Gibt es
  /// eine Meldung zurück, lehnt der Server ab, die Seite zeigt die Meldung, und
  /// der Editor bleibt mit seinem Stand offen, statt dass die Arbeit verloren
  /// geht.
  ///
  /// Scheitert der Start (Port, Browser), endet die Sitzung und der Fehler
  /// geht weiter.
  Future<EditorErgebnis> oeffne({
    required String seite,
    required Object? entwurf,
    Future<void>? abbruchDurchKi,
    String? Function(Object? stand)? pruefeStand,
  }) async {
    final sitzung = _Sitzung(_neuerSchluessel(), entwurf, pruefeStand);
    // Alles bis zum ersten await läuft ohne Unterbrechung: Zwei Aufrufe
    // hintereinander sehen sich also immer gegenseitig als alt und neu.
    final alte = _aktiv;
    _sitzungen[sitzung.schluessel] = sitzung;
    _aktiv = sitzung;
    if (alte != null) unawaited(_beende(alte, const EditorErsetzt()));
    if (abbruchDurchKi != null) {
      unawaited(
        abbruchDurchKi.then(
          (_) => _beende(sitzung, const EditorAbbruchKi()),
          onError: (Object _) => _beende(sitzung, const EditorAbbruchKi()),
        ),
      );
    }
    try {
      final server = await (_server ??= _starteServer());
      if (!sitzung.beendet) {
        await _browser.oeffne(
          Uri(
            scheme: 'http',
            host: '127.0.0.1',
            port: server.port,
            pathSegments: [sitzung.schluessel, ...seite.split('/')],
          ),
        );
      }
    } catch (_) {
      await _beende(sitzung, null);
      rethrow;
    }
    return sitzung.ergebnis.future;
  }

  String _neuerSchluessel() {
    final zufallswerte = Uint8List.fromList(
      List.generate(24, (_) => _zufall.nextInt(256)),
    );
    return base64Url.encode(zufallswerte).replaceAll('=', '');
  }

  Future<HttpServer> _starteServer() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((anfrage) => unawaited(_behandle(anfrage, server.port)));
    return server;
  }

  /// Beendet [sitzung] mit [ergebnis] (`null`: ohne Ergebnis, weil `oeffne`
  /// stattdessen den Fehler wirft) und stoppt den Server, wenn danach kein
  /// Editor mehr offen ist. Das Ergebnis kommt erst, wenn der Server aus ist.
  Future<void> _beende(_Sitzung sitzung, EditorErgebnis? ergebnis) async {
    if (sitzung.beendet) return;
    sitzung.zustand = ergebnis is EditorErsetzt ? 'ersetzt' : 'beendet';
    if (identical(_aktiv, sitzung)) _aktiv = null;
    try {
      if (_aktiv == null) await _stoppeServer();
    } finally {
      if (ergebnis != null) sitzung.ergebnis.complete(ergebnis);
    }
  }

  Future<void> _stoppeServer() async {
    final server = _server;
    // Gleich leeren, nicht erst nach dem Warten: Ein Aufruf, der dazwischen
    // kommt, startet einen eigenen Server mit eigenen Sitzungen.
    _server = null;
    _sitzungen.clear();
    if (server == null) return;
    HttpServer gebunden;
    try {
      gebunden = await server;
    } on SocketException {
      return; // Das Binden schlug fehl; es gibt nichts zu schließen, und der Fehler geht über oeffne weiter.
    }
    await gebunden.close(force: true);
  }

  _Sitzung? _finde(String schluessel) {
    for (final s in _sitzungen.values) {
      if (gleichInKonstanterZeit(schluessel, s.schluessel)) return s;
    }
    return null;
  }

  Future<void> _behandle(HttpRequest anfrage, int port) async {
    final antwort = anfrage.response;
    antwort.headers
      ..set('Cache-Control', 'no-store')
      ..set('Referrer-Policy', 'no-referrer')
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Content-Security-Policy', _inhaltsrichtlinie);
    try {
      // Gegen DNS-Rebinding: Eine fremde Adresse, die auf 127.0.0.1 zeigt,
      // trägt ihren eigenen Namen im Host-Kopf.
      if (anfrage.headers.host != '127.0.0.1' || anfrage.headers.port != port) {
        await _text(anfrage, HttpStatus.forbidden, 'Nicht erlaubt.');
        return;
      }
      final segmente = anfrage.uri.pathSegments;
      final sitzung = segmente.isEmpty ? null : _finde(segmente.first);
      if (sitzung == null) {
        await _text(anfrage, HttpStatus.forbidden, 'Nicht erlaubt.');
        return;
      }
      final rest = segmente.sublist(1);
      if (rest.isNotEmpty && rest.first == 'api') {
        await _api(anfrage, sitzung, rest.sublist(1));
      } else {
        await _datei(anfrage, rest);
      }
    } catch (_) {
      // Ein Fehler in einer Anfrage darf den Server nicht beenden. Die
      // Antwort kann scheitern, wenn der Browser die Verbindung schon
      // geschlossen hat; dann gibt es niemanden mehr, dem man es sagen müsste.
      try {
        await _text(
          anfrage,
          HttpStatus.internalServerError,
          'Fehler im Plugin.',
        );
      } catch (_) {}
    }
  }

  Future<void> _datei(HttpRequest anfrage, List<String> pfad) async {
    if (anfrage.method != 'GET') {
      await _text(anfrage, HttpStatus.methodNotAllowed, 'Nur GET.');
      return;
    }
    final datei = dateiUnter(webOrdner, pfad);
    if (datei == null) {
      await _text(anfrage, HttpStatus.notFound, 'Nicht gefunden.');
      return;
    }
    final antwort = anfrage.response;
    antwort.headers.contentType = ContentType.parse(inhaltsart(datei));
    await antwort.addStream(datei.openRead());
    await antwort.close();
  }

  Future<void> _api(
    HttpRequest anfrage,
    _Sitzung sitzung,
    List<String> pfad,
  ) async {
    final name = pfad.length == 1 ? pfad.first : '';
    final erwartet = name == 'fertig' || name == 'abbrechen' ? 'POST' : 'GET';
    if (!const {'status', 'entwurf', 'fertig', 'abbrechen'}.contains(name)) {
      await _text(anfrage, HttpStatus.notFound, 'Nicht gefunden.');
      return;
    }
    if (anfrage.method != erwartet) {
      await _text(anfrage, HttpStatus.methodNotAllowed, 'Nur $erwartet.');
      return;
    }
    if (name == 'status') {
      await _json(anfrage, HttpStatus.ok, {'zustand': sitzung.zustand});
      return;
    }
    // Gone: Die Sitzung gab es, sie ist vorbei. Die Seite zeigt es der
    // Lehrkraft, statt zu scheitern.
    if (sitzung.beendet) {
      await _json(anfrage, HttpStatus.gone, {'zustand': sitzung.zustand});
      return;
    }
    switch (name) {
      case 'entwurf':
        await _json(anfrage, HttpStatus.ok, sitzung.entwurf);
      case 'fertig':
        final Object? stand;
        try {
          stand = await _liesJson(anfrage);
        } on _Ablehnung catch (a) {
          await _text(anfrage, a.status, a.meldung);
          return;
        }
        final meldung = sitzung.pruefeStand?.call(stand);
        if (meldung != null) {
          await _text(anfrage, HttpStatus.badRequest, meldung);
          return;
        }
        // Erst antworten, dann beenden: Das Beenden stoppt den Server, und
        // die Seite soll ihre Bestätigung noch bekommen.
        await _json(anfrage, HttpStatus.ok, {'ok': true});
        await _beende(sitzung, EditorFertig(stand));
      case 'abbrechen':
        await anfrage.drain<void>();
        await _json(anfrage, HttpStatus.ok, {'ok': true});
        await _beende(sitzung, const EditorAbbruchSeite());
    }
  }

  Future<Object?> _liesJson(HttpRequest anfrage) async {
    if (anfrage.contentLength > _hoechstGroesse) {
      throw _Ablehnung(HttpStatus.requestEntityTooLarge, 'Zu groß.');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final stueck in anfrage) {
      bytes.add(stueck);
      if (bytes.length > _hoechstGroesse) {
        throw _Ablehnung(HttpStatus.requestEntityTooLarge, 'Zu groß.');
      }
    }
    try {
      return jsonDecode(utf8.decode(bytes.takeBytes()));
    } on FormatException {
      throw _Ablehnung(HttpStatus.badRequest, 'Kein gültiges JSON.');
    }
  }

  Future<void> _json(HttpRequest anfrage, int status, Object? inhalt) async {
    final antwort = anfrage.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(inhalt));
    await antwort.close();
  }

  Future<void> _text(HttpRequest anfrage, int status, String text) async {
    final antwort = anfrage.response
      ..statusCode = status
      ..headers.contentType = ContentType.text
      ..write(text);
    await antwort.close();
  }
}

/// Eine Anfrage, die der Server mit [status] abweist.
final class _Ablehnung implements Exception {
  _Ablehnung(this.status, this.meldung);

  final int status;
  final String meldung;
}

final class _Sitzung {
  _Sitzung(this.schluessel, this.entwurf, this.pruefeStand);

  final String schluessel;
  final Object? entwurf;
  final String? Function(Object? stand)? pruefeStand;
  final ergebnis = Completer<EditorErgebnis>();

  /// `offen`, `ersetzt` (ein neuer Aufruf hat sie abgelöst) oder `beendet`;
  /// so heißt es auch in `api/status`.
  String zustand = 'offen';

  bool get beendet => zustand != 'offen';
}
