// Frage-Daten und Abnahme als Bibliothek: Was `StackFrageErzeuger` in die
// Fragenvariablen schreibt, liest `frageDatenAusFragenvariablen` zurück, und
// `rechneAbnahmeNach` rechnet für die Antworten der Testfälle nach, was die
// Frage tut. Kein Maxima nötig; die Abnahme in Maxima prüft `abnahme_test.dart`.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/abnahme.dart';
import 'package:elektro/features/logik/domain/frage_daten.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiele = 'test/logik/beispiele';

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

/// Die Aufgabe mit den Lösungen aus `loesungen/` als Gegenproben.
Logikaufgabe _aufgabeMitGegenproben(String name) {
  final j = (jsonDecode(_lies(p.join(_beispiele, name, 'aufgabe.json'))) as Map)
      .cast<String, Object?>();
  final dateien =
      Directory(p.join(_beispiele, name, 'loesungen'))
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  j['gegenproben'] = [
    for (final d in dateien)
      Gegenprobe(
        p.basenameWithoutExtension(d.path),
        Schaltung.ausJsonText(_lies(d.path)),
      ).alsJson(),
  ];
  return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

int _zahl(String variablen, String name) => int.parse(
  RegExp('^lk_$name: (\\d+);', multiLine: true).firstMatch(variablen)![1]!,
);

String _ohneAnfuehrungszeichen(String s) => s.substring(1, s.length - 1);

/// Eine Antwort so, wie der Editor sie schreibt.
typedef _Antwort = ({String ans1, String ans2, String ans3, Schaltung s});

void main() {
  late JsPruefkern kern;
  late StackFrageErzeuger erzeuger;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    erzeuger = StackFrageErzeuger(
      kern,
      await StackQuellen.ausWebOrdner(),
      zufall: Random(7),
    );
  });
  tearDownAll(() => kern.freigeben());

  for (final name in ['muehle-band', 'hauptschalter']) {
    group(name, () {
      late Logikaufgabe aufgabe;
      late StackFrage frage;
      late FrageDaten daten;
      late Map<String, _Antwort> antworten;

      setUpAll(() {
        aufgabe = _aufgabeMitGegenproben(name);
        frage = erzeuger.erzeuge(aufgabe);
        daten = frageDatenAusFragenvariablen(frage.variablen);
        final faelle = [
          Gegenprobe('Musterlösung', aufgabe.musterloesung!),
          const Gegenprobe('leere Abgabe', Schaltung.leer),
          ...aufgabe.gegenproben,
        ];
        // Die Testfälle der Frage tragen zu jeder Schaltung ans1 und ans3, wie
        // der Editor sie schreibt; ans2 ist dort ein Platzhalter.
        antworten = {
          for (final f in faelle)
            for (final t in frage.tests)
              if (t.beschreibung.startsWith('${f.name}: '))
                f.name: (
                  ans1: t.eingaben['ans1']!,
                  ans2: jsonEncode(f.schaltung.alsJson()),
                  ans3: t.eingaben['ans3']!,
                  s: f.schaltung,
                ),
        };
      });

      test('Frage-Daten: Rundlauf aus den Fragenvariablen', () {
        expect(daten.aufgabe.alsJson(), aufgabe.alsJson());
        expect(daten.kennung, _zahl(frage.variablen, 'kennung'));
        expect(daten.schluessel, _zahl(frage.variablen, 'schluessel'));
        expect(daten.hoechst, frage.punkte);
      });

      test('jede Antwort der Testfälle ist bestätigt und passt zu ihrer '
          'Schaltung', () {
        expect(antworten.keys, contains('Musterlösung'));
        for (final MapEntry(key: fall, value: a) in antworten.entries) {
          final r = rechneAbnahmeNach(
            kern,
            daten,
            ans1: a.ans1,
            ans2: a.ans2,
            ans3: a.ans3,
          );
          expect(r, isA<AbnahmeGerechnet>(), reason: fall);
          r as AbnahmeGerechnet;
          expect(r.antwortPasst, isTrue, reason: fall);
          expect(r.bestaetigt, isTrue, reason: fall);
          expect(r.auswertung!.punkte, r.bericht.punkte, reason: fall);
          expect(r.bericht.hoechstpunkte, daten.hoechst, reason: fall);
          // Ein nicht gekürzter Text ist der, den die Frage rechnet.
          if (!a.ans3.endsWith('…"')) {
            expect(
              r.auswertung!.text,
              kern
                  .auswertung(
                    aufgabe,
                    a.s,
                    kennung: daten.kennung,
                    schluessel: daten.schluessel,
                  )
                  .auswertung
                  .split(';')
                  .skip(2)
                  .join(';'),
              reason: fall,
            );
          }
        }
      });

      test('die Musterlösung hat die vollen Punkte', () {
        final a = antworten['Musterlösung']!;
        final r = rechneAbnahmeNach(
          kern,
          daten,
          ans1: a.ans1,
          ans2: a.ans2,
          ans3: a.ans3,
        ) as AbnahmeGerechnet;
        expect(r.bericht.punkte, daten.hoechst);
      });

      group('Auswertung ans3', () {
        late _Antwort a;
        setUpAll(() => a = antworten['Musterlösung']!);

        AbnahmeGerechnet rechne(String ans3, {String? ans1}) =>
            rechneAbnahmeNach(
              kern,
              daten,
              ans1: ans1 ?? a.ans1,
              ans2: a.ans2,
              ans3: ans3,
            ) as AbnahmeGerechnet;

        test('ein veränderter Hash wird nicht bestätigt', () {
          final teile = _ohneAnfuehrungszeichen(a.ans3).split(';');
          teile[1] = '${int.parse(teile[1]) + 1}';
          final r = rechne(teile.join(';'));
          expect(r.bestaetigt, isFalse);
          expect(r.auswertung!.punkte, int.parse(teile[0]));
        });

        test('veränderte Punkte oder ein veränderter Text werden nicht '
            'bestätigt', () {
          final teile = _ohneAnfuehrungszeichen(a.ans3).split(';');
          final mehr = [...teile]..[0] = '${int.parse(teile[0]) + 1}';
          expect(rechne(mehr.join(';')).bestaetigt, isFalse);
          expect(rechne('${teile.join(';')}x').bestaetigt, isFalse);
        });

        test('mehr Punkte als die Höchstpunkte gelten nicht, auch mit '
            'passendem Hash', () {
          final punkte = daten.hoechst + 1;
          final zahlen = [
            for (final b in (jsonDecode(a.ans1) as List)[0] as List)
              ...(b as List).cast<int>(),
            ...((jsonDecode(a.ans1) as List)[1] as List).cast<int>(),
          ];
          final z = kern.kennzeichen(
            schluessel: daten.schluessel,
            kennung: daten.kennung,
            zahlen: zahlen,
            punkte: punkte,
            text: '',
          );
          final r = rechne('$punkte;$z;');
          expect(r.bestaetigt, isFalse);
          expect(r.auswertung, (punkte: punkte, text: ''));
        });

        test('eine Auswertung zu einer anderen Zahlenliste wird nicht '
            'bestätigt', () {
          final leer = antworten['leere Abgabe']!;
          final r = rechne(a.ans3, ans1: leer.ans1);
          expect(r.bestaetigt, isFalse);
          expect(r.antwortPasst, isFalse);
        });

        test('ohne die Form punkte;z;text gibt es keine Auswertung', () {
          for (final ans3 in ['', 'abc', '1;2', 'x;1;y', '1;;y']) {
            final r = rechne(ans3);
            expect(r.bestaetigt, isFalse, reason: ans3);
            expect(r.auswertung, isNull, reason: ans3);
          }
        });
      });

      test('Anführungszeichen um ans2 stören nicht', () {
        final a = antworten['Musterlösung']!;
        final r = rechneAbnahmeNach(
          kern,
          daten,
          ans1: a.ans1,
          ans2: '"${a.ans2}"',
          ans3: a.ans3,
        ) as AbnahmeGerechnet;
        expect(r.antwortPasst, isTrue);
      });

      test('ans1, das nicht zu ans2 passt, wird erkannt', () {
        final muster = antworten['Musterlösung']!;
        final leer = antworten['leere Abgabe']!;
        final r = rechneAbnahmeNach(
          kern,
          daten,
          ans1: muster.ans1,
          ans2: leer.ans2,
          ans3: muster.ans3,
        ) as AbnahmeGerechnet;
        expect(r.antwortPasst, isFalse);
        // Die Frage nimmt nur ans1 und ans3 ab und bestätigt sie.
        expect(r.bestaetigt, isTrue);
        expect(r.bericht.punkte, 0);
      });

      test('die Auswertung einer anderen Schaltung zählt nicht', () {
        final leer = antworten['leere Abgabe']!;
        final muster = antworten['Musterlösung']!;
        final r = rechneAbnahmeNach(
          kern,
          daten,
          ans1: leer.ans1,
          ans2: leer.ans2,
          ans3: muster.ans3,
        ) as AbnahmeGerechnet;
        expect(r.antwortPasst, isTrue);
        expect(r.bestaetigt, isFalse);
      });
    });
  }

  group('Ausgänge', () {
    late FrageDaten daten;
    late Logikaufgabe aufgabe;

    setUpAll(() {
      aufgabe = _aufgabeMitGegenproben('muehle-band');
      daten = frageDatenAusFragenvariablen(erzeuger.erzeuge(aufgabe).variablen);
    });

    Abnahme rechne({String ans1 = '[[],[]]', String ans2 = '{"bloecke":[]}'}) =>
        rechneAbnahmeNach(kern, daten, ans1: ans1, ans2: ans2, ans3: '0;1;');

    test('unlesbares ans2 ist ein eigener Ausgang', () {
      for (final ans2 in ['', '{', '[]', '{"bloecke": 3}']) {
        final r = rechne(ans2: ans2);
        expect(r, isA<AbnahmeUnlesbar>(), reason: ans2);
        expect((r as AbnahmeUnlesbar).grund, startsWith('ans2'));
      }
    });

    test('unlesbares ans1 ist ein eigener Ausgang', () {
      for (final ans1 in ['', '[', '[1,2]', '[[[1]],[2.5]]', '{}', '[[[1]]]']) {
        final r = rechne(ans1: ans1);
        expect(r, isA<AbnahmeUnlesbar>(), reason: ans1);
        expect((r as AbnahmeUnlesbar).grund, startsWith('ans1'));
      }
    });

    test(
      'eine ungültige Schaltung wird bewertet und passt zu keiner Liste',
      () {
        final r = rechne(
          ans2: '{"bloecke":[{"id":"B1","typ":"AND","ein":["Z9","I1"]}]}',
        ) as AbnahmeGerechnet;
        expect(r.bericht.gueltig, isFalse);
        expect(r.antwortPasst, isFalse);
      },
    );

    test('eine Abgabe mit fremdem Eingang wird abgenommen', () {
      final j = (jsonDecode(
        _lies('$_beispiele/muehle-band/loesungen/richtig_selbsthaltung.json'),
      ) as Map).cast<String, Object?>();
      final b001 = ((j['bloecke'] as List).firstWhere(
        (b) => (b as Map)['id'] == 'B001',
      )) as Map;
      (b001['ein'] as List).add('I9');
      final s = Schaltung.ausJson(JsonObjekt.von(j, 'Schaltung'));
      final w = kern.auswertung(
        aufgabe,
        s,
        kennung: daten.kennung,
        schluessel: daten.schluessel,
      );
      final r = rechneAbnahmeNach(
        kern,
        daten,
        ans1: w.antwort,
        ans2: jsonEncode(j),
        ans3: w.auswertung,
      ) as AbnahmeGerechnet;
      expect(r.antwortPasst, isTrue);
      expect(r.bestaetigt, isTrue);
      expect(r.auswertung!.punkte, r.bericht.punkte);
    });
  });

  group('Frage-Daten aus den Fragenvariablen', () {
    late String variablen;
    setUpAll(() {
      variablen = erzeuger
          .erzeuge(_aufgabeMitGegenproben('hauptschalter'))
          .variablen;
    });

    test('jede der drei Zeilen ist nötig', () {
      for (final name in ['kennung', 'schluessel', 'hoechst']) {
        final ohne = variablen.replaceFirst(
          RegExp('^lk_$name: \\d+;\$', multiLine: true),
          '',
        );
        expect(
          () => frageDatenAusFragenvariablen(ohne),
          throwsA(
            isA<LogikFormatFehler>().having(
              (e) => e.meldung,
              'meldung',
              contains('lk_$name'),
            ),
          ),
          reason: name,
        );
      }
    });

    test('eine unlesbare oder doppelte Zahl ist ein Fehler', () {
      final kaputt = variablen.replaceFirst(
        RegExp(r'^lk_kennung: \d+;$', multiLine: true),
        'lk_kennung: abc;',
      );
      expect(
        () => frageDatenAusFragenvariablen(kaputt),
        throwsA(isA<LogikFormatFehler>()),
      );
      expect(
        () => frageDatenAusFragenvariablen('$variablen\nlk_hoechst: 3;'),
        throwsA(isA<LogikFormatFehler>()),
      );
    });

    test('ohne den Kommentar des Plugins ist es ein Fehler', () {
      expect(
        () => frageDatenAusFragenvariablen('lk_kennung: 1;'),
        throwsA(isA<LogikFormatFehler>()),
      );
    });
  });
}
