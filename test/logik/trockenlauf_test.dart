// Der Trockenlauf einer Logikaufgabe vor dem Austausch der Engine: mit den
// Testfällen, die der Erzeuger schreibt, und mit Abweichungen davon. Kein
// Maxima nötig.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/features/engine/domain/einordnung.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/trockenlauf.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:test/test.dart';

import '../support/moodle_export.dart';

const _muehle = 'test/logik/beispiele/muehle-band/aufgabe.json';

/// Alle Beispielaufgaben, die ihre Prüfung bestehen, auch die mit
/// Zeitbausteinen.
const _beispiele = [
  'test/logik/beispiele/hauptschalter/aufgabe.json',
  _muehle,
  'test/logik/beispiele/steinmuehle/aufgabe.json',
  'test/logik/beispiele/treppenhaus/aufgabe.json',
  'test/engine/loesungen/0/logik/muehle-band/aufgabe.json',
  'test/engine/loesungen/0/logik/treppenhaus/aufgabe.json',
];

Map<String, Object?> _json(String pfad) =>
    (jsonDecode(File(pfad).readAsStringSync()) as Map).cast();

void main() {
  late JsPruefkern kern;
  late StackQuellen quellen;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    quellen = await StackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  StackFrageExport frage(Logikaufgabe aufgabe) => logikFragenAusStackXml(
    moodleExport(
      StackFrageErzeuger(kern, quellen, zufall: Random(7)).erzeuge(aufgabe),
    ),
  ).single;

  int hoechst(Logikaufgabe a) =>
      a.anforderungen.fold(0, (s, x) => s + x.punkte);

  List<String> lauf(Logikaufgabe aufgabe, List<GespeicherterTestfall> tests) =>
      trockenlaufFrage(kern, aufgabe, tests, hoechst: hoechst(aufgabe));

  for (final pfad in _beispiele) {
    test('$pfad: bestanden mit den Testfällen des Erzeugers', () {
      final aufgabe = Logikaufgabe.ausJsonText(File(pfad).readAsStringSync());
      expect(lauf(aufgabe, frage(aufgabe).tests), isEmpty);
      expect(trockenlaufElement(kern, aufgabe), isEmpty);
    });
  }

  Logikaufgabe muehle(void Function(Map<String, Object?> json) aendere) {
    final json = _json(_muehle);
    aendere(json);
    return Logikaufgabe.ausJsonText(jsonEncode(json));
  }

  test('eine Aufgabe ohne Nummer mit bestandenem Trockenlauf lässt sich '
      'aktualisieren, sonst braucht sie die KI', () {
    final aufgabe = muehle((_) {});
    final tests = frage(aufgabe).tests;
    Gruppe ein(List<GespeicherterTestfall> t) => ordneEin(
      stand: EngineStand.ohneNummer,
      trockenlauf: () => lauf(aufgabe, t),
    ).gruppe;
    expect(ein(tests), Gruppe.aktualisierbar);
    expect(
      ein([...tests, (beschreibung: 'von Hand', anteil: 1.0)]),
      Gruppe.brauchtKi,
    );
  });

  test('eine Musterlösung, die nicht mehr voll ist', () {
    final aufgabe = muehle((j) => j['musterloesung'] = j['ausgangsstellung']);
    final gruende = trockenlaufElement(kern, aufgabe);
    expect(gruende.first, startsWith('Die Musterlösung bekommt mit der neuen'));
  });

  test('eine Gegenprobe mit festgelegten Punkten weicht ab', () {
    final aufgabe = muehle(
      (j) => j['gegenproben'] = [
        {'name': 'wie fertig', 'schaltung': j['musterloesung'], 'punkte': 1},
      ],
    );
    expect(
      trockenlaufElement(kern, aufgabe).single,
      contains('Die Gegenprobe „wie fertig“ bekommt jetzt'),
    );
  });

  test('eine Gegenprobe ohne Punkte weicht vom Testfall ab', () {
    final aufgabe = muehle(
      (j) => j['gegenproben'] = [
        {'name': 'wie fertig', 'schaltung': j['musterloesung']},
      ],
    );
    final max = hoechst(aufgabe);
    final tests = [
      for (final t in frage(aufgabe).tests)
        t.beschreibung.startsWith('wie fertig')
            ? (
                beschreibung: t.beschreibung,
                anteil: (4 / max * 10000).round() / 10000,
              )
            : t,
    ];
    expect(
      lauf(aufgabe, tests).single,
      contains('bekam bisher 4 von $max Punkten, jetzt $max'),
    );
  });

  test('ein von Hand angelegter Testfall und ein krummer Anteil', () {
    final aufgabe = muehle((_) {});
    final tests = frage(aufgabe).tests;
    expect(
      lauf(aufgabe, [...tests, (beschreibung: 'eigener', anteil: 1.0)]).single,
      contains('erklärt keine Lösung'),
    );
    expect(
      lauf(aufgabe, [
        (beschreibung: tests.first.beschreibung, anteil: 0.99),
      ]).single,
      contains('keine ganze Punktzahl'),
    );
  });

  test('andere Höchstpunkte in der Frage', () {
    final aufgabe = muehle((_) {});
    expect(
      trockenlaufFrage(kern, aufgabe, [], hoechst: 99).single,
      contains('99 Höchstpunkte'),
    );
  });

  test('lange und gleiche Namen, wie Moodle sie kürzt', () {
    final lang = 'Gegenprobe: mit langem Namen ' * 12;
    final aufgabe = muehle(
      (j) => j['gegenproben'] = [
        {'name': lang, 'schaltung': j['musterloesung']},
        {'name': 'gleich', 'schaltung': j['ausgangsstellung']},
        {'name': 'gleich', 'schaltung': j['musterloesung']},
      ],
    );
    final tests = [
      for (final t in frage(aufgabe).tests)
        t.beschreibung.length > 231
            ? (beschreibung: t.beschreibung.substring(0, 231), anteil: t.anteil)
            : t,
    ];
    expect(tests.where((t) => t.beschreibung.length == 231), hasLength(1));
    expect(lauf(aufgabe, tests), isEmpty);
  });

  test('ein Element ohne Anforderungen und Musterlösung besteht', () {
    final aufgabe = muehle((j) {
      j.remove('musterloesung');
      j['anforderungen'] = [];
      j.remove('anzeige');
    });
    expect(trockenlaufElement(kern, aufgabe), isEmpty);
  });

  test('ein Element nur mit Musterlösung oder nur mit Anforderungen '
      'besteht', () {
    final nurMuster = muehle((j) => j['anforderungen'] = []);
    final nurAnforderungen = muehle((j) => j.remove('musterloesung'));
    expect(trockenlaufElement(kern, nurMuster), isEmpty);
    expect(trockenlaufElement(kern, nurAnforderungen), isEmpty);
  });

  group('ein Element ohne Musterlösung oder ohne Anforderungen', () {
    Map<String, Object?> erste(Map<String, Object?> j) =>
        ((j['anforderungen']! as List).first as Map).cast();
    const unbekannt = {
      'bloecke': [
        {'id': 'B1', 'typ': 'GIBTSNICHT'},
      ],
    };

    /// Was ohne das Fehlende prüfbar ist: Änderung und Teil der Meldung.
    final ohneMuster = <String, (void Function(Map<String, Object?>), String)>{
      'kaputter Ausdruck': (
        (j) => erste(j)['ausdruck'] = 'gibtesnicht & (',
        'Unerwartetes Zeichen',
      ),
      'reservierte Id': (
        (j) => (j['anforderungen']! as List).add({...erste(j), 'id': 'stabil'}),
        'reserviert',
      ),
      'doppelte Id': (
        (j) => (j['anforderungen']! as List).add({...erste(j)}),
        'doppelt',
      ),
      'unbekannte Voraussetzung': (
        (j) => erste(j)['setzt_voraus'] = ['fehlt'],
        'setzt unbekanntes fehlt voraus',
      ),
      'unbekannter Baustein': (
        (j) => j['ausgangsstellung'] = unbekannt,
        'Ausgangsstellung ungültig',
      ),
      'Punkte für die leere Schaltung': (
        (j) => (j['anforderungen']! as List).add({
          'id': 'geschenkt',
          'art': 'immer',
          'ausdruck': 'nicht Q1',
          'punkte': 1,
        }),
        'Die leere Schaltung',
      ),
    };
    for (final MapEntry(key: name, value: (aendere, satz))
        in ohneMuster.entries) {
      test('ohne Musterlösung: $name', () {
        final gruende = trockenlaufElement(
          kern,
          muehle((j) {
            j.remove('musterloesung');
            aendere(j);
          }),
        );
        expect(gruende.join('\n'), contains(satz));
        expect(gruende.join('\n'), isNot(contains('Keine Musterlösung')));
      });
    }

    for (final (feld, satz) in [
      ('ausgangsstellung', 'Ausgangsstellung ungültig'),
      ('musterloesung', 'Musterlösung ungültig'),
    ]) {
      test('ohne Anforderungen: unbekannter Baustein in $feld', () {
        final gruende = trockenlaufElement(
          kern,
          muehle((j) {
            j['anforderungen'] = [];
            j[feld] = unbekannt;
          }),
        );
        expect(gruende.single, contains(satz));
      });
    }

    test('nicht getroffene Entscheidungen und Punkte ohne Anforderungen sind '
        'kein Grund', () {
      final aufgabe = muehle((j) {
        j['gegenproben'] = [
          {'name': 'fertig', 'schaltung': j['musterloesung'], 'punkte': 3},
        ];
        j['anforderungen'] = [];
        j.remove('musterloesung');
        j.remove('ausgangsstellung');
        j.remove('anzeige');
      });
      expect(trockenlaufElement(kern, aufgabe), isEmpty);
    });
  });

  test('ein anderer Mangel wird mit seiner Meldung genannt', () {
    final aufgabe = muehle((j) => j.remove('anzeige'));
    expect(
      trockenlaufElement(kern, aufgabe).first,
      startsWith('Die Aufgabe besteht die Prüfung nicht: „anzeige.feedback'),
    );
  });
}
