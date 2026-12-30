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

/// Wie lange sich eine Seite nicht melden darf, bis [EditorOffen.seiteAktiv]
/// `false` ist. Die Seite fragt einmal je Sekunde; ein Browser drosselt
/// Fenster im Hintergrund auf etwa dasselbe, und Ruhezustände dauern länger.
const _seiteInaktivNach = Duration(seconds: 10);

/// Abstand der Standnummern zwischen zwei Ladevorgängen der Seite; so viele
/// Änderungen macht niemand, ohne neu zu laden.
const _nummernJeLaden = 1000000;

/// Lokaler Webserver für die Editoren im Browser ([ADR 0002](../../../docs/adr/0002-editor-im-browser.md)).
///
/// Er hört nur auf `127.0.0.1`, liefert Dateien aus `web/` aus und wickelt je
/// geöffnetem Editor eine Sitzung ab. Es ist höchstens ein Editor offen: Ein
/// neuer Aufruf löst den offenen ab.
///
/// Der Server läuft, solange ein Editor offen ist. „Fertig“ und „Abbrechen“ der
/// Seite beenden ihn; ihr Ergebnis bleibt im Dienst ([lies]), bis ein neuer
/// Editor geöffnet wird. So kann die KI den fertigen Stand abholen, wann sie
/// will, und es gibt keinen Server, der auf sie wartet.
///
/// Der Schlüssel steht als erstes Pfadsegment der Adresse
/// (`http://127.0.0.1:<Port>/<Schlüssel>/<Seite>`) und gilt für genau eine
/// Sitzung. Im Pfad statt in der Abfrage, weil dann alle relativen Adressen der
/// Seite (Skripte, Stile, Aufrufe an das Plugin) ihn ohne Zutun der Seite
/// mitnehmen. In den `Referer` fremder Seiten kann er nicht geraten, weil die
/// Seiten nichts Fremdes laden; zusätzlich sendet der Server `Referrer-Policy:
/// no-referrer`.
///
/// Die Seite holt ihren Entwurf unter `api/entwurf`, meldet jede Änderung der
/// Lehrkraft mit ihrer Standnummer unter `POST api/stand`, sendet den fertigen
/// Stand mit `POST api/fertig` oder den Abbruch mit `POST api/abbrechen` und
/// fragt unter `api/status` einmal je Sekunde, ob die Sitzung noch offen ist
/// und ob die KI eine Änderung geschickt hat ([aendere]). Abfragen statt einer
/// offenen Verbindung (Long-Poll, Server-Sent Events): Es bleibt keine Anfrage
/// hängen, die das Schließen des Servers aufhält, und es gibt keinen
/// Wiederverbindungszustand.
///
/// Die Standnummer zählt die Seite, nicht der Server: Nur sie weiß, wann die
/// Lehrkraft etwas ändert, auch in der Sekunde, die die Meldung unterwegs ist.
/// Übernimmt sie eine Änderung der KI, prüft sie die Nummer deshalb noch einmal
/// selbst und sagt dem Server, was daraus wurde.
///
/// Wo sie zu zählen beginnt, sagt ihr der Server mit dem Entwurf
/// (`X-Elektro-Nummer`): Jedes Laden (F5, ein zweiter Tab mit derselben Adresse)
/// bekommt einen eigenen Bereich. So gilt, was die zuletzt geladene oder benutzte
/// Seite zeigt, und eine Nummer meint nie zwei verschiedene Stände.
///
/// Was eine Seite gemeldet hat, bleibt bis zum Ende der Sitzung. Ist es ein
/// Entwurf (`standIstEntwurf` in [oeffne]), bekommt ihn die nächste geladene
/// Seite unter `api/weiter`: So geht mit F5, einem Absturz oder einem
/// verworfenen Tab keine Arbeit verloren.
final class EditorDienst {
  EditorDienst({
    required this.webOrdner,
    BrowserOeffner? browser,
    Random? zufall,
    DateTime Function()? jetzt,
    this.quittungsfrist = const Duration(seconds: 5),
  }) : _browser = browser ?? StandardBrowser(),
       _zufall = zufall ?? Random.secure(),
       _jetzt = jetzt ?? DateTime.now;

  /// Der Ordner `web/`, aus dem Dateien ausgeliefert werden.
  final Directory webOrdner;

  /// Wie lange [aendere] auf die Antwort der Seite wartet. Ein Fenster im
  /// Hintergrund fragt nur etwa einmal je Sekunde.
  final Duration quittungsfrist;

  final BrowserOeffner _browser;
  final Random _zufall;
  final DateTime Function() _jetzt;

  Future<HttpServer>? _server;
  final _sitzungen = <String, _Sitzung>{};
  _Sitzung? _aktiv;
  EditorErgebnis? _ende;
  var _aenderungen = 0;

  /// Ist ein Editor offen?
  bool get offen => _aktiv != null;

  /// Läuft der Server? Nur offene Editoren halten ihn am Leben.
  bool get laeuft => _server != null;

  /// Öffnet [seite] (Pfad unter `web/`, etwa `logik/editor/erstellen.html`) im
  /// Standardbrowser und kehrt zurück, sobald der Browser gestartet ist. Der
  /// Editor bleibt offen, bis die Lehrkraft „Fertig“ oder „Abbrechen“ drückt
  /// oder ein neuer Aufruf ihn ablöst; den Stand liefert [lies].
  ///
  /// [entwurf] (JSON) bekommt die Seite unter `api/entwurf`; `null` heißt, es
  /// gibt keinen. Ein offener Editor endet ohne Stand, sobald dieser Aufruf
  /// kommt, und das Ergebnis eines früheren Editors ist weg.
  ///
  /// [profil] ist das Instanzprofil, aus dem der Aufruf kam (`null`, wenn
  /// unbekannt); [beendeProfil] beendet den Editor, wenn moocp es abmeldet.
  ///
  /// [pruefeStand] prüft den Stand, den die Seite mit „Fertig“ sendet: Gibt es
  /// eine Meldung zurück, lehnt der Server ab, die Seite zeigt die Meldung, und
  /// der Editor bleibt mit seinem Stand offen, statt dass die Arbeit verloren
  /// geht.
  ///
  /// [standIstEntwurf] sagt, dass die Seite ihren gemeldeten Stand wieder laden
  /// kann. Sonst beginnt sie nach jedem Laden mit [entwurf], und der Stand mit
  /// ihr.
  ///
  /// Scheitert der Start (Port, Browser), endet die Sitzung und der Fehler
  /// geht weiter.
  Future<void> oeffne({
    required String seite,
    required Object? entwurf,
    String? Function(Object? stand)? pruefeStand,
    String? profil,
    bool standIstEntwurf = false,
  }) async {
    final sitzung = _Sitzung(
      _neuerSchluessel(),
      entwurf,
      pruefeStand,
      _jetzt(),
      profil,
      standIstEntwurf,
    );
    // Alles bis zum ersten await läuft ohne Unterbrechung: Zwei Aufrufe
    // hintereinander sehen sich also immer gegenseitig als alt und neu.
    final alte = _aktiv;
    _sitzungen[sitzung.schluessel] = sitzung;
    _aktiv = sitzung;
    _ende = null;
    if (alte != null) {
      alte.zustand = 'ersetzt';
      alte.beendeAenderung(const EditorAenderungKeinEditor());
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
      await _beende(sitzung, 'beendet', null);
      rethrow;
    }
  }

  /// moocp hat das Instanzprofil [profil] abgemeldet oder das Plugin dort
  /// ausgeschaltet: Ein offener Editor, der aus genau diesem Profil geöffnet
  /// wurde, endet ohne Stand ([EditorGeschlossen]). Ein Editor aus einem anderen
  /// Profil oder ohne Profil bleibt, ebenso ein fertiges Ergebnis: Dann ist
  /// kein Fenster mehr offen.
  Future<void> beendeProfil(String profil) async {
    final sitzung = _aktiv;
    if (sitzung == null || sitzung.profil != profil) return;
    await _beende(sitzung, 'geschlossen', const EditorGeschlossen());
  }

  /// moocp endet: Ein offener Editor endet ohne Stand, gleich aus welchem
  /// Profil.
  Future<void> beendeAlle() async {
    final sitzung = _aktiv;
    if (sitzung == null) return;
    await _beende(sitzung, 'geschlossen', const EditorGeschlossen());
  }

  /// Wie es um den Editor steht: offen mit dem Stand, den die Seite zuletzt
  /// gemeldet hat, fertig mit dem Stand der Lehrkraft, abgebrochen; `null`,
  /// wenn es seit dem Start des Plugins keinen Editor gab. Ein Ergebnis bleibt
  /// lesbar, bis ein neuer Editor geöffnet wird.
  EditorErgebnis? lies() {
    final sitzung = _aktiv;
    if (sitzung == null) return _ende;
    return EditorOffen(
      stand: sitzung.stand,
      nummer: sitzung.nummer,
      seiteAktiv:
          _jetzt().difference(sitzung.zuletztGesehen) < _seiteInaktivNach,
      seiteHatGemeldet: sitzung.seiteHatGemeldet,
    );
  }

  /// Schickt [entwurf] (JSON) an die Seite des offenen Editors, die ihn als
  /// einen Rückgängig-Schritt übernimmt. [basisNummer] ist die Standnummer, auf
  /// der er beruht (aus [lies] oder der letzten Änderung): Hat die Lehrkraft
  /// seitdem etwas geändert, lehnt der Dienst ab, und die KI überschreibt nie,
  /// was sie gebaut hat.
  ///
  /// Wartet auf die Antwort der Seite, höchstens [quittungsfrist]; die Seite
  /// fragt nur einmal je Sekunde.
  Future<EditorAenderung> aendere({
    required Object? entwurf,
    required int basisNummer,
  }) async {
    final sitzung = _aktiv;
    if (sitzung == null) {
      return switch (_ende) {
        EditorFertig() => const EditorAenderungBeendet(fertig: true),
        EditorAbbruchSeite() => const EditorAenderungBeendet(fertig: false),
        EditorGeschlossen() => const EditorAenderungGeschlossen(),
        _ => const EditorAenderungKeinEditor(),
      };
    }
    if (basisNummer != sitzung.nummer) {
      return EditorAenderungVeraltet(sitzung.nummer);
    }
    // Eine ältere Änderung, die die Seite noch nicht geholt hat, ist
    // überholt: Die neue ist ein vollständiger Entwurf.
    sitzung.beendeAenderung(const EditorAenderungNichtBestaetigt());
    final aenderung = _Aenderung(++_aenderungen, basisNummer, entwurf);
    sitzung.aenderung = aenderung;
    try {
      return await aenderung.ergebnis.future.timeout(
        quittungsfrist,
        onTimeout: () => const EditorAenderungNichtBestaetigt(),
      );
    } finally {
      if (identical(sitzung.aenderung, aenderung)) sitzung.aenderung = null;
    }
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

  /// Beendet [sitzung] mit [zustand] (`fertig`, `abgebrochen`, `geschlossen`,
  /// `beendet`) und merkt sich [ergebnis] (`null`: es gibt keines, weil
  /// `oeffne` stattdessen den Fehler wirft). Stoppt den Server, wenn danach kein
  /// Editor mehr offen ist.
  Future<void> _beende(
    _Sitzung sitzung,
    String zustand,
    EditorErgebnis? ergebnis,
  ) async {
    _markiereBeendet(sitzung, zustand, ergebnis);
    await _stoppeServerWennLeer();
  }

  /// Der Zustand allein, ohne den Server zu stoppen: Die Anfrage der Seite
  /// braucht ihn noch, um ihre Antwort zu bekommen, aber [lies] soll das
  /// Ergebnis schon zeigen, wenn die Seite die Antwort hat.
  void _markiereBeendet(
    _Sitzung sitzung,
    String zustand,
    EditorErgebnis? ergebnis,
  ) {
    if (sitzung.beendet) return;
    sitzung.zustand = zustand;
    sitzung.beendeAenderung(
      zustand == 'geschlossen'
          ? const EditorAenderungGeschlossen()
          : EditorAenderungBeendet(fertig: zustand == 'fertig'),
    );
    if (identical(_aktiv, sitzung)) {
      _aktiv = null;
      _ende = ergebnis;
    }
  }

  Future<void> _stoppeServerWennLeer() async {
    if (_aktiv == null) await _stoppeServer();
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
    final erwartet = const {'stand', 'fertig', 'abbrechen'}.contains(name)
        ? 'POST'
        : 'GET';
    if (!const {
      'status',
      'entwurf',
      'weiter',
      'stand',
      'fertig',
      'abbrechen',
    }.contains(name)) {
      await _text(anfrage, HttpStatus.notFound, 'Nicht gefunden.');
      return;
    }
    if (anfrage.method != erwartet) {
      await _text(anfrage, HttpStatus.methodNotAllowed, 'Nur $erwartet.');
      return;
    }
    final nummer = int.tryParse(anfrage.uri.queryParameters['nummer'] ?? '');
    // Fragt ein anderer Tab, sagt das nichts über die Seite, deren Stand gilt:
    // Ist sie zu, soll die KI das erfahren.
    final andereSeite =
        name == 'status' && nummer != null && !sitzung.gleichesLaden(nummer);
    if (!sitzung.beendet && !andereSeite) sitzung.zuletztGesehen = _jetzt();
    if (name == 'status') {
      // Eine Änderung der KI gilt nur der Seite, deren Stand sie gelesen hat; ein
      // anderer Tab darf sie nicht an ihrer Stelle beantworten.
      final aenderung = andereSeite ? null : sitzung.aenderung;
      await _json(anfrage, HttpStatus.ok, {
        'zustand': sitzung.zustand,
        if (aenderung != null)
          'aenderung': {
            'id': aenderung.id,
            'basis': aenderung.basis,
            'entwurf': aenderung.entwurf,
          },
      });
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
        sitzung.beginneLaden(nummer);
        anfrage.response.headers.set('X-Elektro-Nummer', '${sitzung.nummer}');
        await _json(anfrage, HttpStatus.ok, sitzung.entwurf);
      case 'weiter':
        await _json(anfrage, HttpStatus.ok, sitzung.standZu(nummer));
      case 'stand':
        final Object? inhalt;
        try {
          inhalt = await _liesJson(anfrage);
        } on _Ablehnung catch (a) {
          await _text(anfrage, a.status, a.meldung);
          return;
        }
        final meldung = _meldeStand(sitzung, inhalt);
        if (meldung != null) {
          await _text(anfrage, HttpStatus.badRequest, meldung);
          return;
        }
        await _json(anfrage, HttpStatus.ok, {'ok': true});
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
        // Erst antworten, dann den Server stoppen: Die Seite soll ihre
        // Bestätigung noch bekommen.
        _markiereBeendet(sitzung, 'fertig', EditorFertig(stand));
        await _json(anfrage, HttpStatus.ok, {'ok': true});
        await _stoppeServerWennLeer();
      case 'abbrechen':
        await anfrage.drain<void>();
        _markiereBeendet(sitzung, 'abgebrochen', const EditorAbbruchSeite());
        await _json(anfrage, HttpStatus.ok, {'ok': true});
        await _stoppeServerWennLeer();
    }
  }

  /// Übernimmt die Meldung der Seite `{nummer, stand, quittung?}` in
  /// [sitzung]. Gibt eine Meldung zurück, wenn sie nicht stimmt.
  String? _meldeStand(_Sitzung sitzung, Object? inhalt) {
    if (inhalt is! Map) return 'Kein Objekt.';
    final nummer = inhalt['nummer'];
    if (nummer is! int || nummer < 0) return 'nummer fehlt.';
    final quittung = inhalt['quittung'];
    EditorAenderung? antwort;
    if (quittung != null) {
      final aenderung = sitzung.aenderung;
      if (quittung is! Map || quittung['id'] is! int) return 'quittung fehlt.';
      if (aenderung != null && aenderung.id == quittung['id']) {
        antwort = switch (quittung['ergebnis']) {
          'uebernommen' => EditorAenderungUebernommen(nummer),
          'aufgeschoben' => const EditorAenderungAufgeschoben(),
          'veraltet' => EditorAenderungVeraltet(nummer),
          'abgelehnt' => EditorAenderungAbgelehnt(
            quittung['grund'] is String
                ? quittung['grund'] as String
                : 'Ein Grund wurde nicht genannt.',
          ),
          _ => null,
        };
        if (antwort == null) return 'quittung.ergebnis unbekannt.';
      }
    }
    sitzung.melde(nummer, inhalt['stand']);
    if (antwort != null) sitzung.beendeAenderung(antwort);
    return null;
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

/// Eine Änderung der KI, die auf die Seite wartet.
final class _Aenderung {
  _Aenderung(this.id, this.basis, this.entwurf);

  final int id;
  final int basis;
  final Object? entwurf;
  final ergebnis = Completer<EditorAenderung>();
}

final class _Sitzung {
  _Sitzung(
    this.schluessel,
    this.entwurf,
    this.pruefeStand,
    this.zuletztGesehen,
    this.profil,
    this.standIstEntwurf,
  ) : stand = entwurf;

  final String schluessel;

  /// Das Instanzprofil, aus dem der Editor geöffnet wurde; `null`: unbekannt.
  final String? profil;
  final Object? entwurf;
  final String? Function(Object? stand)? pruefeStand;
  final bool standIstEntwurf;

  /// `offen`, `ersetzt` (ein neuer Aufruf hat sie abgelöst), `fertig`,
  /// `abgebrochen`, `geschlossen` (moocp hat sie beendet) oder `beendet` (der
  /// Start scheiterte); so heißt es auch in `api/status`.
  String zustand = 'offen';

  /// Was die Seite zuletzt gemeldet hat; bis dahin der Entwurf, mit dem sie
  /// geöffnet wurde. [nummer] zählt die Änderungen der Lehrkraft seitdem, je
  /// Laden in einem eigenen Bereich.
  Object? stand;
  int nummer = 0;
  bool seiteHatGemeldet = false;
  DateTime zuletztGesehen;

  _Aenderung? aenderung;

  bool get beendet => zustand != 'offen';

  var _geladen = 0;

  /// Die letzte Meldung jeder geladenen Seite, nach dem Bereich ihrer Nummern.
  final _gemeldet = <int, ({int nummer, Object? stand})>{};

  static int _bereich(int nummer) => nummer ~/ _nummernJeLaden;

  /// Eine Seite wird geladen. [vorher] ist eine Nummer der Seite, die vor F5
  /// oder Absturz in diesem Tab stand (`null`: ein neuer Tab): Deren Stand
  /// führt sie fort, sonst den, der gerade gilt. Ohne einen solchen beginnt sie
  /// mit dem Entwurf.
  ///
  /// Eine wartende Änderung der KI ist überholt. Nur beim ersten Laden gilt der
  /// Entwurf schon, und eine Änderung daran wartet auf die Seite.
  void beginneLaden(int? vorher) {
    if (_geladen++ == 0) return;
    final voriger =
        (_gemeldet[_bereich(vorher ?? nummer)] ?? _gemeldet[_bereich(nummer)])
            ?.stand;
    nummer = (_geladen - 1) * _nummernJeLaden;
    if (standIstEntwurf && voriger is Map) {
      melde(nummer, voriger);
    } else {
      stand = entwurf;
      seiteHatGemeldet = false;
    }
    beendeAenderung(EditorAenderungVeraltet(nummer));
  }

  /// Der Stand, mit dem die Seite weitermacht, die bei [nummer] beginnt; `null`,
  /// wenn es noch keinen gibt.
  Object? standZu(int? nummer) =>
      nummer == null ? null : _gemeldet[_bereich(nummer)]?.stand;

  /// Eine Seite zeigt unter [neueNummer] den Stand [neuerStand]. Zwei Meldungen
  /// einer Seite können sich überholen; die mit der höheren Nummer gilt.
  /// Zwischen zwei Seiten gilt die, die sich zuletzt meldet.
  void melde(int neueNummer, Object? neuerStand) {
    final bereich = _bereich(neueNummer);
    if (neueNummer < (_gemeldet[bereich]?.nummer ?? 0)) return;
    _gemeldet[bereich] = (nummer: neueNummer, stand: neuerStand);
    stand = neuerStand;
    nummer = neueNummer;
    seiteHatGemeldet = true;
  }

  /// Stammt [andere] von derselben geladenen Seite wie [nummer]?
  bool gleichesLaden(int andere) => _bereich(andere) == _bereich(nummer);

  /// Schließt die wartende Änderung mit [ergebnis] ab, falls es eine gibt.
  void beendeAenderung(EditorAenderung ergebnis) {
    final a = aenderung;
    aenderung = null;
    if (a != null && !a.ergebnis.isCompleted) a.ergebnis.complete(ergebnis);
  }
}
