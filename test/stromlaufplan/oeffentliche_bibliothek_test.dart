// Die öffentliche Oberfläche `package:elektro/stromlaufplan.dart`: Dieser Test
// importiert aus dem Paket nur sie (und `logik.dart` mit Präfix, um beide
// zusammen zu zeigen) und erreicht damit, was ein fremdes Programm braucht, um
// zu einer Antwort auf eine Stromlaufplan-Frage dieses Plugins die Tatsachen der
// Bewertung zu rechnen. Die Frage kommt aus dem Erzeuger des Plugins
// (`test/support/plan_frage_beispiel.dart`); alles Weitere geht nur über
// Zeichenketten und die Bibliothek.
//
// Die Datei heißt nicht `bibliothek_test.dart`: Diesen Namen hat schon der Test
// der Bauteilbibliothek des Kerns.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/logik.dart' as logik;
import 'package:elektro/stromlaufplan.dart';
import 'package:test/test.dart';

import '../support/plan_frage_beispiel.dart';

/// Die Punkte, die die Bewertung den Lösungen der Beispiele gibt (Höchstpunkte:
/// selbsthaltung 31, sonst 30).
const _erwartet = <String, Map<String, int>>{
  'selbsthaltung': {
    'aus-als-schliesser': 12,
    'beschriftung-falsch': 26,
    'flattert': 0,
    'kurzschluss-taster': 16,
    'leer': 0,
    'motor-am-netz': 22,
    'muster': 31,
    'ohne-selbsthaltung': 28,
    'ohne-sicherung': 29,
    'pol-ueberbrueckt': 23,
    'schuetz-dauernd-erregt': 11,
  },
  'wendeschuetz': {
    'beschriftung-falsch': 19,
    'flattert': 0,
    'kurzschluss-taster': 8,
    'leer': 0,
    'motor-am-netz': 20,
    'muster': 30,
    'ohne-linkslauf': 21,
    'ohne-selbsthaltung': 28,
    'ohne-sicherung': 28,
    'ohne-verriegelung': 23,
    'pol-ueberbrueckt': 28,
    'schuetz-q1-dauernd-erregt': 3,
    'schuetz-q2-dauernd-erregt': 0,
  },
  'stern-dreieck': {
    'beschriftung-falsch': 7,
    'flattert': 0,
    'kurzschluss-taster': 7,
    'leer': 0,
    'muster': 30,
    'ohne-selbsthaltung': 28,
    'ohne-sicherung': 28,
    'ohne-verriegelung': 7,
    'pol-ueberbrueckt': 28,
    'schuetz-q1-dauernd-erregt': 3,
  },
  'wendeschuetz-logo': {
    'anders-richtig': 30,
    'aus-in-der-liste-als-schliesser': 29,
    'beschriftung-falsch': 29,
    'eingang-nicht-verdrahtet': 0,
    'flattert': 0,
    'leer': 0,
    'motorschutz-nur-im-spulenkreis': 27,
    'muster': 30,
    'ohne-selbsthaltung': 26,
    'ohne-sicherung': 28,
    'verriegelung-nur-im-programm': 24,
  },
};

String _entschluesselt(String s) =>
    s.replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');

void main() {
  late JsStromlaufplanPruefkern kern;
  final variablen = <String, String>{};

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden(webOrdner: Directory('web'));
    for (final b in planBeispiele) {
      variablen[b] = await planBeispielVariablen(kern, b);
    }
  });
  tearDownAll(() => kern.freigeben());

  FrageDaten daten(String beispiel) =>
      frageDatenAusFragenvariablen(variablen[beispiel]!)!;

  /// Die drei Antwortfelder, wie der Editor sie zu einem Plan schreibt.
  ({String ans1, String ans2, String ans3}) antwort(
    String beispiel,
    String name,
  ) {
    final d = daten(beispiel);
    final text = planLoesungText(beispiel, name);
    final geschrieben = kern.auswertung(
      d.aufgabe,
      Stromlaufplan.ausJsonText(text),
      kennung: d.kennung,
      schluessel: d.schluessel,
    );
    return (
      ans1: geschrieben.antwort,
      ans2: text,
      ans3: geschrieben.auswertung,
    );
  }

  AbnahmeGerechnet gerechnet(Abnahme a) => switch (a) {
    AbnahmeGerechnet() => a,
    AbnahmeUnlesbar(:final grund) => fail('unlesbar: $grund'),
  };

  Abnahme nachgerechnet(
    String beispiel, {
    required String ans1,
    required String ans2,
    required String ans3,
  }) => rechneAbnahmeNach(
    kern,
    daten(beispiel),
    ans1: ans1,
    ans2: ans2,
    ans3: ans3,
  );

  group('Aufgabe und Frage aus den Fragenvariablen', () {
    for (final b in planBeispiele) {
      test(b, () {
        final d = daten(b);
        expect(d.aufgabe.musterloesung, isNotNull);
        expect(d.hoechst, _erwartet[b]!['muster']);
        expect(d.kennung, greaterThan(0));
        expect(d.schluessel, greaterThan(0));
        expect(
          aufgabeAusFragenvariablen(variablen[b]!)!.alsJson(),
          d.aufgabe.alsJson(),
        );
      });
    }

    test('Text, der keine Frage dieses Plugins ist: ein klarer Fehler', () {
      expect(
        () => frageDatenAusFragenvariablen('x: 1;'),
        throwsA(isA<FormatFehler>()),
      );
      expect(() => aufgabeAusFragenvariablen(''), throwsA(isA<FormatFehler>()));
      expect(
        () => aufgabeAusFragenvariablen('/* ELEKTRO_STROMLAUFPLANAUFGABE {'),
        throwsA(isA<FormatFehler>()),
      );
      expect(
        () => aufgabeAusFragenvariablen('/* ELEKTRO_STROMLAUFPLANAUFGABE x */'),
        throwsA(isA<FormatFehler>()),
      );
      expect(
        () => frageDatenAusFragenvariablen(
          variablen['selbsthaltung']!.replaceAll('lk_hoechst', 'lk_x'),
        ),
        throwsA(isA<FormatFehler>()),
      );
    });
  });

  group(
    'eine Aufgabe, der die Entscheidung über das andere Schutzgerät fehlt',
    () {
      // Wie eine Frage, die es ohne die Regel geraeteart schon in Moodle gibt.
      Stromlaufplanaufgabe ohneEntscheidung() {
        final json = daten('selbsthaltung').aufgabe.alsJson();
        final alle = json['anforderungen'] as List;
        final ohne = [
          for (final z in alle)
            if ((z as Map)['regel'] != 'geraeteart') z,
        ];
        expect(ohne, hasLength(alle.length - 1));
        return Stromlaufplanaufgabe.ausJsonText(
          jsonEncode({...json, 'anforderungen': ohne}),
        );
      }

      test('ist lesbar und bewertbar', () {
        final aufgabe = ohneEntscheidung();
        expect(kern.aufgabeFehler(aufgabe), isEmpty);
        final [bericht] = kern.bewerte(aufgabe, [aufgabe.musterloesung!]);
        expect(bericht.gueltig, isTrue);
        expect(bericht.punkte, 30);
        expect(bericht.hoechstpunkte, 30);
        expect(PlanBewertung(kern).teilloesungen(aufgabe), isNotEmpty);
      });

      test('die Prüfung beim Erstellen verlangt die Entscheidung', () {
        final aufgabe = ohneEntscheidung();
        final satz = startsWith(
          'F2 ist ein Motorschutzrelais; dieselbe Schutzfunktion erfüllt auch ',
        );
        expect(kern.offeneEntscheidungen(aufgabe), [satz]);
        expect(PlanBewertung(kern).pruefeAufgabe(aufgabe), [satz]);
      });
    },
  );

  group('Abnahme jeder Lösung der Beispiele', () {
    for (final b in planBeispiele) {
      test('$b: Punkte, Bestätigung und frische Auswertung', () {
        expect(planLoesungsnamen(b), _erwartet[b]!.keys.toList()..sort());
        for (final MapEntry(key: name, value: punkte)
            in _erwartet[b]!.entries) {
          final a = antwort(b, name);
          final g = gerechnet(
            nachgerechnet(b, ans1: a.ans1, ans2: a.ans2, ans3: a.ans3),
          );
          expect(g.antwortPasst, isTrue, reason: name);
          expect(g.bestaetigt, isTrue, reason: name);
          expect(g.bericht.gueltig, isTrue, reason: name);
          expect(g.bericht.punkte, punkte, reason: name);
          expect(g.bericht.hoechstpunkte, daten(b).hoechst, reason: name);
          expect(g.auswertung!.punkte, punkte, reason: name);
          expect(g.neueAuswertung, g.auswertung, reason: name);
        }
      });
    }

    test('die Musterlösung hat volle Punkte, der Bericht trägt die Zeilen', () {
      final a = antwort('selbsthaltung', 'muster');
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: a.ans1,
          ans2: a.ans2,
          ans3: a.ans3,
        ),
      );
      expect(g.bericht.punkte, g.bericht.hoechstpunkte);
      expect(g.bericht.ergebnisse.skip(1).every((r) => r.erfuellt), isTrue);
      expect(g.bericht.zuGrossZumPruefen, isFalse);
    });

    test('eine verletzte Anforderung kommt mit Gegenbeispiel', () {
      final a = antwort('selbsthaltung', 'ohne-selbsthaltung');
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: a.ans1,
          ans2: a.ans2,
          ans3: a.ans3,
        ),
      );
      final verletzt = g.bericht.ergebnisse.where((r) => !r.erfuellt);
      expect(verletzt, isNotEmpty);
      expect(verletzt.any((r) => r.gegenbeispiel?.isNotEmpty ?? false), isTrue);
    });

    test('umschließende Anführungszeichen der Testfälle sind erlaubt', () {
      final a = antwort('wendeschuetz', 'muster');
      final g = gerechnet(
        nachgerechnet(
          'wendeschuetz',
          ans1: a.ans1,
          ans2: '"${a.ans2}"',
          ans3: '"${a.ans3}"',
        ),
      );
      expect(g.antwortPasst, isTrue);
      expect(g.bestaetigt, isTrue);
    });
  });

  group('Gefälschtes und Fremdes', () {
    test('mehr Punkte in ans3: nicht bestätigt, das Gerechnete bleibt', () {
      final a = antwort('selbsthaltung', 'ohne-selbsthaltung');
      final teile = a.ans3.split(';');
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: a.ans1,
          ans2: a.ans2,
          ans3: [31, ...teile.skip(1)].join(';'),
        ),
      );
      expect(g.bestaetigt, isFalse);
      expect(g.auswertung!.punkte, 31);
      expect(g.antwortPasst, isTrue);
      expect(g.bericht.punkte, 28);
      expect(g.neueAuswertung!.punkte, 28);
    });

    test('Punkte über dem Höchstwert und geänderter Text: nicht bestätigt', () {
      final a = antwort('selbsthaltung', 'muster');
      final teile = a.ans3.split(';');
      for (final ans3 in [
        [32, ...teile.skip(1)].join(';'),
        '${a.ans3} x',
        'Auswertung',
        '',
      ]) {
        final g = gerechnet(
          nachgerechnet(
            'selbsthaltung',
            ans1: a.ans1,
            ans2: a.ans2,
            ans3: ans3,
          ),
        );
        expect(g.bestaetigt, isFalse, reason: ans3);
      }
    });

    test('ans3 ohne die Form punkte;z;text: keine Auswertung', () {
      final a = antwort('selbsthaltung', 'muster');
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: a.ans1,
          ans2: a.ans2,
          ans3: 'viel Glück',
        ),
      );
      expect(g.auswertung, isNull);
      expect(g.bestaetigt, isFalse);
      expect(g.bericht.punkte, 31);
    });

    test('ans2 eines anderen Plans: passt nicht zu ans1', () {
      final muster = antwort('selbsthaltung', 'muster');
      final andere = antwort('selbsthaltung', 'ohne-selbsthaltung');
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: muster.ans1,
          ans2: andere.ans2,
          ans3: muster.ans3,
        ),
      );
      expect(g.antwortPasst, isFalse);
      // ans1 und ans3 gehören zusammen; die Frage nähme sie an.
      expect(g.bestaetigt, isTrue);
      expect(g.auswertung!.punkte, 31);
      expect(g.bericht.punkte, 28);
    });

    test('ans1 oder ans3 einer anderen Frage: nicht bestätigt', () {
      final a = antwort('selbsthaltung', 'muster');
      final b = antwort('wendeschuetz', 'muster');
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: a.ans1,
          ans2: a.ans2,
          ans3: b.ans3,
        ),
      );
      expect(g.bestaetigt, isFalse);
    });

    test('ein Fingerabdruck, der um eine Zahl abweicht, passt nicht', () {
      final a = antwort('selbsthaltung', 'muster');
      final z = (jsonDecode(a.ans1) as List).cast<int>();
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: jsonEncode([...z.take(4), z.last + 1]),
          ans2: a.ans2,
          ans3: a.ans3,
        ),
      );
      expect(g.antwortPasst, isFalse);
      expect(g.bestaetigt, isFalse);
    });

    test(
      'ein Plan mit Lage verschobenen Texten hat denselben Fingerabdruck',
      () {
        final a = antwort('selbsthaltung', 'muster');
        final plan = jsonDecode(a.ans2) as Map<String, Object?>;
        for (final b in plan['bauteile'] as List) {
          if ((b as Map)['text'] != null) b['text'] = 'anders';
        }
        final g = gerechnet(
          nachgerechnet(
            'selbsthaltung',
            ans1: a.ans1,
            ans2: jsonEncode(plan),
            ans3: a.ans3,
          ),
        );
        expect(g.antwortPasst, isTrue);
        expect(g.bestaetigt, isTrue);
      },
    );
  });

  group('feindliche Zeichenketten', () {
    String tief(int n) => '${'[' * n}${']' * n}';
    final unsinn = <String, String>{
      'leer': '',
      'Leerraum': '  \n\t',
      'kein JSON': 'das ist kein JSON',
      'abgeschnitten': '{"bauteile": [',
      'null': 'null',
      'Zahl': '42',
      'Text': '"Text"',
      'Liste': '[]',
      'leeres Objekt': '{}',
      'bauteile keine Liste': '{"bauteile": 1, "leitungen": []}',
      'Eintrag kein Objekt': '{"bauteile": [1, "x", null], "leitungen": []}',
      'Felder falschen Typs':
          '{"bauteile": [{"id": 5, "typ": [], "x": "a", "anschluesse": 3}], '
          '"leitungen": [{"id": {}, "punkte": "p"}], "strompfade": "x"}',
      'unbekannter Typ':
          '{"bauteile": [{"id": "B1", "typ": "gibt_es_nicht", "x": 0, "y": 0}], '
          '"leitungen": []}',
      'NUL und Steuerzeichen': '\u0000\u0001\u0002{"bauteile":[]}',
      'Unicode': '{"bauteile": [{"id": "\u{1F600}", "typ": "\u202e"}], "leitungen": []}',
      'tief verschachtelt': tief(200000),
      'tief im Plan': '{"bauteile": [], "leitungen": [], "x": ${tief(200000)}}',
      'zu lang': '[${'1,' * hoechstlaengeEinerAntwort}1]',
      'sehr viele Bauteile':
          '{"bauteile": [${List.filled(20000, '{"id":"B1","typ":"taster_s"}').join(',')}], "leitungen": []}',
    };

    ({String ans1, String ans2, String ans3}) a() =>
        antwort('selbsthaltung', 'muster');

    for (final MapEntry(key: name, value: text) in unsinn.entries) {
      test('ans2: $name', () {
        final r = nachgerechnet(
          'selbsthaltung',
          ans1: a().ans1,
          ans2: text,
          ans3: a().ans3,
        );
        switch (r) {
          case AbnahmeUnlesbar(:final grund):
            expect(grund, startsWith('ans2: '));
            expect(grund.length, lessThan(1000));
          case AbnahmeGerechnet(:final antwortPasst, :final bericht):
            // Was sich lesen lässt, aber kein Plan der Aufgabe ist: ungültig,
            // 0 Punkte, nie ein Absturz.
            expect(antwortPasst, isFalse);
            expect(bericht.punkte, 0);
        }
      });

      test('ans1: $name', () {
        final r = nachgerechnet(
          'selbsthaltung',
          ans1: text,
          ans2: a().ans2,
          ans3: a().ans3,
        );
        switch (r) {
          case AbnahmeUnlesbar(:final grund):
            expect(grund, startsWith('ans1: '));
          case AbnahmeGerechnet(:final antwortPasst, :final bestaetigt):
            // Die leere Liste ist eine lesbare Liste ganzer Zahlen.
            expect(text, '[]');
            expect(antwortPasst, isFalse);
            expect(bestaetigt, isFalse);
        }
      });

      test('ans3: $name', () {
        final r = nachgerechnet(
          'selbsthaltung',
          ans1: a().ans1,
          ans2: a().ans2,
          ans3: text,
        );
        final g = gerechnet(r);
        expect(g.bestaetigt, isFalse);
        expect(g.auswertung, isNull);
        expect(g.antwortPasst, isTrue);
        expect(g.bericht.punkte, 31);
      });
    }

    test('ans1 mit falschen Zahlen: unlesbar', () {
      for (final ans1 in [
        '[1, 2.5]',
        '["a"]',
        '{"a": 1}',
        '[1, [2]]',
        '[99999999999999999999999]',
      ]) {
        final r = nachgerechnet(
          'selbsthaltung',
          ans1: ans1,
          ans2: a().ans2,
          ans3: a().ans3,
        );
        if (r is AbnahmeGerechnet) {
          // Eine lesbare, aber falsche Liste ist eine Antwort, die nicht passt.
          expect(r.antwortPasst, isFalse, reason: ans1);
          expect(r.bestaetigt, isFalse, reason: ans1);
        }
      }
    });
  });

  group('Pläne, die sich nicht prüfen lassen', () {
    test('ein Plan mit Fehlern: ungültig mit Grund, nicht nur 0 Punkte', () {
      final a = antwort('selbsthaltung', 'muster');
      final plan = jsonDecode(a.ans2) as Map<String, Object?>;
      (plan['bauteile'] as List).add({'id': 'B1', 'typ': 'schiene'});
      final g = gerechnet(
        nachgerechnet(
          'selbsthaltung',
          ans1: a.ans1,
          ans2: jsonEncode(plan),
          ans3: a.ans3,
        ),
      );
      expect(g.bericht.gueltig, isFalse);
      expect(g.bericht.punkte, 0);
      expect(g.bericht.fehler, isNotEmpty);
      expect(g.bericht.zuGrossZumPruefen, isFalse);
      expect(g.antwortPasst, isFalse);
    });

    test('die Zustandsgrenze ist am Bericht zu erkennen', () {
      PlanBericht bericht({required bool gueltig, required int zustaende}) =>
          PlanBericht(
            gueltig: gueltig,
            fehler: gueltig ? const [] : const ['Grund'],
            punkte: 0,
            hoechstpunkte: 10,
            schwingt: false,
            zustaende: zustaende,
            hinweise: const [],
            quellen: const [],
            ergebnisse: const [],
          );
      expect(
        bericht(gueltig: false, zustaende: 100000).zuGrossZumPruefen,
        isTrue,
      );
      expect(bericht(gueltig: false, zustaende: 0).zuGrossZumPruefen, isFalse);
      expect(bericht(gueltig: true, zustaende: 5).zuGrossZumPruefen, isFalse);
      expect(hoechstZustaendeDerPruefung, lessThan(100000));
    });
  });

  group('Netzliste und Aufbauvergleich', () {
    test('derselbe Aufbau trotz anderer Reihenfolge und Kennungen', () {
      final muster = Stromlaufplan.ausJsonText(
        planLoesungText('selbsthaltung', 'muster'),
      );
      final umgestellt = Stromlaufplan(
        bauteile: muster.bauteile.reversed.toList(),
        leitungen: muster.leitungen.reversed.toList(),
      );
      expect(netzliste(kern, umgestellt), netzliste(kern, muster));
      expect(netzliste(kern, muster), contains('Netz 1'));
      expect(
        vergleicheAufbau(kern, umgestellt, muster),
        isA<PlanAufbauGleich>(),
      );
    });

    test('eine andere Lösung ist verschieden, mit Worten', () {
      final muster = Stromlaufplan.ausJsonText(
        planLoesungText('selbsthaltung', 'muster'),
      );
      final andere = Stromlaufplan.ausJsonText(
        planLoesungText('selbsthaltung', 'ohne-selbsthaltung'),
      );
      switch (vergleicheAufbau(kern, andere, muster)) {
        case PlanAufbauGleich():
          fail('gleich');
        case PlanAufbauVerschieden(:final unterschiede):
          expect(unterschiede, isNotEmpty);
      }
    });

    test(
      'ein Plan, der sich nur um einen fallengelassenen Eintrag unterscheidet, '
      'ist nie „gleich“',
      () {
        final muster = Stromlaufplan.ausJsonText(
          planLoesungText('selbsthaltung', 'muster'),
        );
        final mit = {
          'kein Objekt': Stromlaufplan(
            bauteile: [
              ...muster.bauteile,
              {'id': 5},
            ],
            leitungen: muster.leitungen,
          ),
          'unbekannter Typ': Stromlaufplan(
            bauteile: [
              ...muster.bauteile,
              {'id': 'Z9', 'typ': 'gibt_es_nicht', 'x': 0, 'y': 0},
            ],
            leitungen: muster.leitungen,
          ),
          'Schiene ohne Leiter': Stromlaufplan(
            bauteile: [
              ...muster.bauteile,
              {'id': 'B99', 'typ': 'schiene'},
            ],
            leitungen: muster.leitungen,
          ),
          'ungültige Leitung': Stromlaufplan(
            bauteile: muster.bauteile,
            leitungen: [
              ...muster.leitungen,
              {'id': 7},
            ],
          ),
        };
        for (final MapEntry(key: name, value: plan) in mit.entries) {
          for (final (a, b) in [(plan, muster), (muster, plan), (plan, plan)]) {
            switch (vergleicheAufbau(kern, a, b)) {
              case PlanAufbauGleich():
                fail('gleich: $name');
              case PlanAufbauVerschieden(:final unterschiede):
                expect(
                  unterschiede.join(' '),
                  contains('nicht vollständig lesen'),
                  reason: name,
                );
            }
          }
        }
      },
    );

    test(
      'ein Plan mit unlesbarem Eintrag ist nicht gleich der Musterlösung',
      () {
        final muster = Stromlaufplan.ausJsonText(
          planLoesungText('selbsthaltung', 'muster'),
        );
        final kaputt = Stromlaufplan(
          bauteile: [
            {'id': 5, 'typ': 'taster_s'},
          ],
          leitungen: const [],
        );
        expect(
          vergleicheAufbau(kern, kaputt, muster),
          isA<PlanAufbauVerschieden>(),
        );
      },
    );
  });

  group('zusammen mit lib/logik.dart', () {
    late logik.JsPruefkern logikKern;
    late String logikVariablen;

    setUpAll(() async {
      logikKern = await logik.JsPruefkern.laden(webOrdner: Directory('web'));
      final xml = File('test/logik/vergleich/muehle-band/aufgabe.stack.xml')
          .readAsStringSync()
          .replaceAll('\r\n', '\n');
      logikVariablen = _entschluesselt(
        RegExp(r'<questionvariables><text>([\s\S]*?)</text>')
            .firstMatch(xml)![1]!,
      );
    });
    tearDownAll(() => logikKern.freigeben());

    test('der Leser der Stromlaufplanaufgabe gibt null für die Logikfrage', () {
      expect(aufgabeAusFragenvariablen(logikVariablen), isNull);
      expect(frageDatenAusFragenvariablen(logikVariablen), isNull);
      expect(aufgabeAusFragenvariablen('\n  $logikVariablen'), isNull);
    });

    test('wer beide kennt, fragt erst diese Bibliothek, dann die andere', () {
      for (final text in [logikVariablen, variablen['wendeschuetz']!]) {
        final plan = frageDatenAusFragenvariablen(text);
        if (plan != null) {
          expect(plan.aufgabe.musterloesung, isNotNull);
          expect(text, variablen['wendeschuetz']);
          // Die Frage der Logikaufgabe lehnt der Leser der anderen ab.
          expect(
            () => logik.frageDatenAusFragenvariablen(text),
            throwsA(isA<logik.LogikFormatFehler>()),
          );
        } else {
          final l = logik.frageDatenAusFragenvariablen(text);
          expect(l.aufgabe.musterloesung, isNotNull);
          expect(l.hoechst, greaterThan(0));
        }
      }
    });

    test('beide rechnen eine Antwort nach, jede mit ihrem Kern', () {
      final a = antwort('stern-dreieck', 'muster');
      final g = gerechnet(
        nachgerechnet(
          'stern-dreieck',
          ans1: a.ans1,
          ans2: a.ans2,
          ans3: a.ans3,
        ),
      );
      expect(g.bericht.punkte, 30);

      final l = logik.frageDatenAusFragenvariablen(logikVariablen);
      final muster = jsonEncode(l.aufgabe.musterloesung!.alsJson());
      final ergebnis = logikKern.auswertung(
        l.aufgabe,
        l.aufgabe.musterloesung!,
        kennung: l.kennung,
        schluessel: l.schluessel,
      );
      final r = logik.rechneAbnahmeNach(
        logikKern,
        l,
        ans1: ergebnis.antwort,
        ans2: muster,
        ans3: ergebnis.auswertung,
      );
      expect(r, isA<logik.AbnahmeGerechnet>());
      expect((r as logik.AbnahmeGerechnet).bericht.punkte, l.hoechst);
    });
  });
}
