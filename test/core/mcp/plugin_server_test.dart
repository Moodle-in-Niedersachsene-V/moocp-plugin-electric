import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/mcp/plugin_server.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:test/test.dart';

import '../../support/mcp_client.dart';

Werkzeug _werkzeug(
  String name,
  Future<Antwort> Function(Werkzeugaufruf) aufruf, {
  Wirkung wirkung = Wirkung.lesend,
}) => Werkzeug(
  name: name,
  titel: 'Titel $name',
  beschreibung: 'Beschreibung $name',
  wirkung: wirkung,
  aufruf: aufruf,
);

Future<PluginServer> _starten(List<Werkzeug> werkzeuge) async {
  final server = PluginServer(
    kurzname: 'elektro',
    name: 'test',
    version: '1.2.3',
    schluessel: testSchluessel,
    werkzeuge: werkzeuge,
  );
  await server.start();
  addTearDown(server.stop);
  return server;
}

void main() {
  // Die Meldungen der MCP-Bibliothek füllen sonst die Ausgabe der Tests.
  silenceMcpLogs();

  group('Start', () {
    test('lauscht auf dem gewählten Port nur auf 127.0.0.1', () async {
      final port = await freierPort();
      final server = PluginServer(
        kurzname: 'elektro',
        name: 'test',
        version: '1',
        schluessel: testSchluessel,
        werkzeuge: [
          _werkzeug('elektro_a', (_) async => const Antwort.text('')),
        ],
        port: port,
      );
      await server.start();
      addTearDown(server.stop);
      expect(server.port, port);
      final verbindung = await TestVerbindung.verbinden(port);
      addTearDown(verbindung.schliessen);
      expect((await verbindung.werkzeuge()).single.name, 'elektro_a');
    });

    test('Port 0 wählt einen freien Port', () async {
      final server = await _starten([]);
      expect(server.port, greaterThan(0));
    });

    test('ein Werkzeugname ohne Kurznamen wird abgewiesen', () {
      expect(
        () => PluginServer(
          kurzname: 'elektro',
          name: 'test',
          version: '1',
          schluessel: testSchluessel,
          werkzeuge: [_werkzeug('info', (_) async => const Antwort.text(''))],
        ),
        throwsArgumentError,
      );
    });

    test('ein doppelter Werkzeugname wird abgewiesen', () {
      Werkzeug eins() =>
          _werkzeug('elektro_a', (_) async => const Antwort.text(''));
      expect(
        () => PluginServer(
          kurzname: 'elektro',
          name: 'test',
          version: '1',
          schluessel: testSchluessel,
          werkzeuge: [eins(), eins()],
        ),
        throwsArgumentError,
      );
    });
  });

  group('Schlüsselprüfung', () {
    // Schickt ein initialize an /mcp, mit [kopf] als Authorization, und
    // liefert den Status.
    Future<int> anfragen(int port, {String? kopf}) async {
      final http = HttpClient();
      try {
        final anfrage = await http.postUrl(
          Uri.parse('http://127.0.0.1:$port/mcp'),
        );
        anfrage.headers
          ..contentType = ContentType.json
          ..set(
            HttpHeaders.acceptHeader,
            'application/json, text/event-stream',
          );
        if (kopf != null) {
          anfrage.headers.set(HttpHeaders.authorizationHeader, kopf);
        }
        anfrage.add(
          utf8.encode(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': 1,
              'method': 'initialize',
              'params': {
                'protocolVersion': '2025-03-26',
                'capabilities': <String, Object?>{},
                'clientInfo': {'name': 'probe', 'version': '1'},
              },
            }),
          ),
        );
        final antwort = await anfrage.close();
        await antwort.drain<void>();
        return antwort.statusCode;
      } finally {
        http.close(force: true);
      }
    }

    test('ohne Schlüssel wird die Anfrage abgewiesen', () async {
      final server = await _starten([]);
      expect(await anfragen(server.port), anyOf(401, 403));
    });

    test('mit falschem Schlüssel wird die Anfrage abgewiesen', () async {
      final server = await _starten([]);
      expect(
        await anfragen(server.port, kopf: 'Bearer falsch'),
        anyOf(401, 403),
      );
    });

    test('der Schlüssel ohne „Bearer“ genügt nicht', () async {
      final server = await _starten([]);
      expect(
        await anfragen(server.port, kopf: testSchluessel),
        anyOf(401, 403),
      );
    });

    test('mit dem richtigen Schlüssel wird die Anfrage angenommen', () async {
      final server = await _starten([]);
      expect(await anfragen(server.port, kopf: 'Bearer $testSchluessel'), 200);
    });

    test(
      'ein Client mit falschem Schlüssel kommt nicht zu Werkzeugen',
      () async {
        final server = await _starten([]);
        await expectLater(
          TestVerbindung.verbinden(server.port, schluessel: 'falsch'),
          throwsA(anything),
        );
        await expectLater(
          TestVerbindung.verbinden(server.port, schluessel: null),
          throwsA(anything),
        );
      },
    );
  });

  group('Werkzeugliste', () {
    test('nennt die Werkzeuge mit Beschreibung, Titel und Hinweisen', () async {
      final server = await _starten([
        _werkzeug('elektro_lesen', (_) async => const Antwort.text('')),
        _werkzeug(
          'elektro_schreiben',
          (_) async => const Antwort.text(''),
          wirkung: Wirkung.schreibend,
        ),
        _werkzeug(
          'elektro_loeschen',
          (_) async => const Antwort.text(''),
          wirkung: Wirkung.zerstoerend,
        ),
      ]);
      final verbindung = await TestVerbindung.verbinden(server.port);
      addTearDown(verbindung.schliessen);
      final werkzeuge = {
        for (final w in await verbindung.werkzeuge()) w.name: w,
      };
      expect(werkzeuge.keys, [
        'elektro_lesen',
        'elektro_schreiben',
        'elektro_loeschen',
      ]);
      for (final w in werkzeuge.values) {
        expect(w.description, 'Beschreibung ${w.name}');
        expect(w.annotations?.title, 'Titel ${w.name}');
        expect(w.annotations?.openWorldHint, isFalse);
      }
      expect(werkzeuge['elektro_lesen']!.annotations?.readOnlyHint, isTrue);
      expect(
        werkzeuge['elektro_schreiben']!.annotations?.readOnlyHint,
        isFalse,
      );
      expect(
        werkzeuge['elektro_schreiben']!.annotations?.destructiveHint,
        isFalse,
      );
      expect(
        werkzeuge['elektro_loeschen']!.annotations?.destructiveHint,
        isTrue,
      );
    });
  });

  group('Mitteilungen von moocp', () {
    // Mitteilungen haben keine Antwort: Der Test wartet auf das Eintreffen
    // beim Server, nie auf eine Zeit.
    Future<
      ({
        TestVerbindung verbindung,
        List<String> profile,
        StreamController<String> eingang,
      })
    >
    aufbauen(Completer<void> ende) async {
      final profile = <String>[];
      final eingang = StreamController<String>.broadcast();
      final server = PluginServer(
        kurzname: 'elektro',
        name: 'test',
        version: '1',
        schluessel: testSchluessel,
        werkzeuge: const [],
        beiEnde: () {
          if (!ende.isCompleted) ende.complete();
        },
        beiProfilEnde: (profil) {
          profile.add(profil);
          eingang.add(profil);
        },
      );
      await server.start();
      addTearDown(server.stop);
      final verbindung = await TestVerbindung.verbinden(server.port);
      addTearDown(verbindung.schliessen);
      addTearDown(eingang.close);
      return (verbindung: verbindung, profile: profile, eingang: eingang);
    }

    test('ende erreicht beiEnde', () async {
      final ende = Completer<void>();
      final lauf = await aufbauen(ende);
      await lauf.verbindung.benachrichtigen(PluginServer.methodeEnde);
      await ende.future.timeout(const Duration(seconds: 5));
    });

    test(
      'abgemeldet, ausgeschaltet und entfernt erreichen beiProfilEnde',
      () async {
        final lauf = await aufbauen(Completer<void>());
        final gesehen = lauf.eingang.stream.take(3).toList();
        for (final zustand in ['abgemeldet', 'ausgeschaltet', 'entfernt']) {
          await lauf.verbindung.benachrichtigen(PluginServer.methodeProfil, {
            'profil': 'p-$zustand',
            'zustand': zustand,
          });
        }
        expect(await gesehen.timeout(const Duration(seconds: 5)), [
          'p-abgemeldet',
          'p-ausgeschaltet',
          'p-entfernt',
        ]);
      },
    );

    test(
      'angemeldet, unbekannte Zustände und fehlende Angaben zählen nicht',
      () async {
        final lauf = await aufbauen(Completer<void>());
        final erstes = lauf.eingang.stream.first;
        final ungueltig = <Map<String, dynamic>>[
          {'profil': 'a', 'zustand': 'angemeldet'},
          {'profil': 'b', 'zustand': 'unbekannt'},
          {'zustand': 'abgemeldet'},
          {'profil': '', 'zustand': 'abgemeldet'},
          {'profil': 7, 'zustand': 'abgemeldet'},
          {'profil': 'c'},
          {'profil': 'd', 'zustand': 1},
        ];
        for (final params in ungueltig) {
          await lauf.verbindung.benachrichtigen(
            PluginServer.methodeProfil,
            params,
          );
        }
        await lauf.verbindung.benachrichtigen(PluginServer.methodeProfil);
        // Die Mitteilungen kommen der Reihe nach an: Ist die gültige da, waren
        // die davor schon verarbeitet.
        await lauf.verbindung.benachrichtigen(PluginServer.methodeProfil, {
          'profil': 'ok',
          'zustand': 'entfernt',
        });
        await erstes.timeout(const Duration(seconds: 5));
        expect(lauf.profile, ['ok']);
      },
    );
  });

  group('Aufruf', () {
    test('gibt Profil und Adresse der App aus dem initialize weiter', () async {
      Werkzeugaufruf? gesehen;
      final server = await _starten([
        _werkzeug('elektro_probe', (aufruf) async {
          gesehen = aufruf;
          return Antwort.text('Parameter: ${aufruf.argumente['x']}');
        }),
      ]);
      final verbindung = await TestVerbindung.verbinden(server.port);
      addTearDown(verbindung.schliessen);
      final ergebnis = await verbindung.aufrufen(
        'elektro_probe',
        argumente: {'x': 'y'},
        profil: 'moodle',
      );
      expect(antwortText(ergebnis), 'Parameter: y');
      expect(ergebnis.isError, isFalse);
      expect(gesehen?.profil, 'moodle');
      expect(gesehen?.appAdresse, Uri.parse(testAppAdresse));
    });

    test('eine fremde Adresse der App wird nicht weitergegeben', () async {
      Werkzeugaufruf? gesehen;
      final server = await _starten([
        _werkzeug('elektro_probe', (aufruf) async {
          gesehen = aufruf;
          return const Antwort.text('');
        }),
      ]);
      final verbindung = await TestVerbindung.verbinden(
        server.port,
        adresse: 'http://example.org:1',
      );
      addTearDown(verbindung.schliessen);
      await verbindung.aufrufen('elektro_probe');
      expect(gesehen?.appAdresse, isNull);
    });

    test(
      'der Zugang zur App gibt es nur mit Adresse und Token des Aufrufs',
      () async {
        final gesehen = <Werkzeugaufruf>[];
        final server = await _starten([
          _werkzeug('elektro_probe', (aufruf) async {
            gesehen.add(aufruf);
            return const Antwort.text('');
          }),
        ]);
        final verbindung = await TestVerbindung.verbinden(server.port);
        addTearDown(verbindung.schliessen);
        await verbindung.aufrufen('elektro_probe');
        await verbindung.aufrufen(
          'elektro_probe',
          meta: {'moocp/aufruf': 'token-1'},
        );
        expect(gesehen[0].appZugang, isNull);
        expect(gesehen[1].appZugang, isA<HttpAppZugang>());
      },
    );

    test('ein Werkzeugfehler kommt als isError an', () async {
      final server = await _starten([
        _werkzeug(
          'elektro_fehler',
          (_) async => const Antwort.fehler('Nicht möglich.'),
        ),
      ]);
      final verbindung = await TestVerbindung.verbinden(server.port);
      addTearDown(verbindung.schliessen);
      final ergebnis = await verbindung.aufrufen('elektro_fehler');
      expect(ergebnis.isError, isTrue);
      expect(antwortText(ergebnis), 'Nicht möglich.');
    });

    test('eine unerwartete Ausnahme wird zu einem festen Satz', () async {
      final server = await _starten([
        _werkzeug(
          'elektro_kaputt',
          (_) async => throw StateError('Pfad C:/geheim/Name.txt'),
        ),
      ]);
      final verbindung = await TestVerbindung.verbinden(server.port);
      addTearDown(verbindung.schliessen);
      final ergebnis = await verbindung.aufrufen('elektro_kaputt');
      expect(ergebnis.isError, isTrue);
      expect(antwortText(ergebnis), PluginServer.unerwartetText);
    });
  });
}
