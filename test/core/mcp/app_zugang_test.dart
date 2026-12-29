// Der Weg zur Adresse der App für Plugins gegen ein nachgebautes moocp.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:test/test.dart';

void main() {
  late HttpServer moocp;
  late Uri adresse;
  final anfragen = <HttpRequest>[];
  final koerper = <String>[];
  Future<void>? vorher;
  var status = HttpStatus.ok;
  var antwort = '{"pfad":"/tmp/arbeit/plugin-elektro"}';

  setUp(() async {
    anfragen.clear();
    koerper.clear();
    vorher = null;
    status = HttpStatus.ok;
    antwort = '{"pfad":"/tmp/arbeit/plugin-elektro"}';
    moocp = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    adresse = Uri.parse('http://127.0.0.1:${moocp.port}');
    moocp.listen((anfrage) async {
      koerper.add(await utf8.decodeStream(anfrage));
      anfragen.add(anfrage);
      await vorher;
      anfrage.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(antwort);
      await anfrage.response.close();
    });
  });

  tearDown(() => moocp.close(force: true));

  HttpAppZugang zugang([Uri? a]) => HttpAppZugang(
    adresse: a ?? adresse,
    schluessel: 'der-schluessel',
    aufrufToken: 'das-token',
  );

  test('fragt /v1/arbeitsordner mit Schlüssel und Token des Aufrufs', () async {
    expect(await zugang().arbeitsunterordner(), '/tmp/arbeit/plugin-elektro');
    final a = anfragen.single;
    expect(a.method, 'POST');
    expect(a.uri.path, '/v1/arbeitsordner');
    expect(a.headers.value('authorization'), 'Bearer der-schluessel');
    expect(a.headers.value('moocp-aufruf'), 'das-token');
  });

  test('eine Ablehnung von moocp wird zur Meldung', () async {
    status = HttpStatus.unauthorized;
    antwort = '{"fehler":"Der Aufruf ist beendet."}';
    await expectLater(
      zugang().arbeitsunterordner(),
      throwsA(
        isA<AppZugangFehler>().having(
          (f) => f.meldung,
          'meldung',
          contains('Der Aufruf ist beendet.'),
        ),
      ),
    );
  });

  test('eine Antwort ohne Pfad ist ein Fehler', () async {
    antwort = '{}';
    await expectLater(
      zugang().arbeitsunterordner(),
      throwsA(isA<AppZugangFehler>()),
    );
  });

  test('ein nicht erreichbares moocp wird zur Meldung', () async {
    final port = moocp.port;
    await moocp.close(force: true);
    await expectLater(
      zugang(Uri.parse('http://127.0.0.1:$port')).arbeitsunterordner(),
      throwsA(
        isA<AppZugangFehler>().having(
          (f) => f.meldung,
          'meldung',
          contains('nicht erreichbar'),
        ),
      ),
    );
  });

  group('werkzeug', () {
    setUp(() => antwort = '{"text":"Gelesen: …","fehlgeschlagen":false}');

    Matcher fehler({
      required bool endgueltig,
      required bool nichtsGeschehen,
      String teil = '',
    }) => throwsA(
      isA<AppZugangFehler>()
          .having((f) => f.endgueltig, 'endgueltig', endgueltig)
          .having((f) => f.nichtsGeschehen, 'nichtsGeschehen', nichtsGeschehen)
          .having(
            (f) => f.meldung,
            'meldung',
            allOf(
              contains(teil),
              isNot(contains('der-schluessel')),
              isNot(contains('das-token')),
            ),
          ),
    );

    test('ruft ein eingebautes Werkzeug auf', () async {
      final ergebnis = await zugang().werkzeug('aktivitaet_lesen', {'cmid': 7});
      expect(ergebnis, (text: 'Gelesen: …', fehlgeschlagen: false));
      final a = anfragen.single;
      expect(a.uri.path, '/v1/werkzeug');
      expect(a.headers.value('authorization'), 'Bearer der-schluessel');
      expect(a.headers.value('moocp-aufruf'), 'das-token');
      expect(jsonDecode(koerper.single), {
        'name': 'aktivitaet_lesen',
        'argumente': {'cmid': 7},
      });
    });

    for (final (code, endgueltig, nichtsGeschehen) in [
      (400, false, true),
      (401, true, true),
      (403, true, true),
      (409, true, false),
      (422, false, true),
      (500, false, false),
    ]) {
      test(
        'Status $code sagt, ob es weitergeht und ob etwas geschah',
        () async {
          status = code;
          antwort = '{"fehler":"Grund."}';
          await expectLater(
            zugang().werkzeug('aendern', const {}),
            fehler(
              endgueltig: endgueltig,
              nichtsGeschehen: nichtsGeschehen,
              teil: 'Grund.',
            ),
          );
        },
      );
    }

    test('eine Antwort in fremder Form lässt den Ausgang offen', () async {
      antwort = '{"text":"x"}';
      await expectLater(
        zugang().werkzeug('aendern', const {}),
        fehler(endgueltig: false, nichtsGeschehen: false),
      );
    });

    test('eine abgerissene Verbindung lässt den Ausgang offen', () async {
      final bereit = Completer<void>();
      vorher = bereit.future;
      final ergebnis = zugang().werkzeug('aendern', const {});
      final erwartet = expectLater(
        ergebnis,
        fehler(endgueltig: false, nichtsGeschehen: false, teil: 'abgebrochen'),
      );
      while (anfragen.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await moocp.close(force: true);
      await erwartet;
      bereit.complete();
    });

    test('der Abbruch des Aufrufs beendet das Warten', () async {
      final bereit = Completer<void>();
      final abbruch = Completer<void>();
      vorher = bereit.future;
      final ergebnis = HttpAppZugang(
        adresse: adresse,
        schluessel: 'der-schluessel',
        aufrufToken: 'das-token',
        abbruch: abbruch.future,
      ).werkzeug('aendern', const {});
      final erwartet = expectLater(
        ergebnis,
        fehler(endgueltig: true, nichtsGeschehen: false),
      );
      while (anfragen.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      abbruch.complete();
      await erwartet;
      bereit.complete();
    });
  });
}
