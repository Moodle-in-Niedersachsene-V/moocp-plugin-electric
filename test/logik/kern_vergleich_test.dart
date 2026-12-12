// Der JS-Prüfkern (`logo-pruef.js`, in QuickJS) muss für jede Aufgabe und jede
// Antwort bitgleich dasselbe liefern wie der Maxima-Kern (`lk_bewerte` in
// `logo-kern.mac`, als Prozess): dasselbe Ergebnis (`false` oder
// `[punkte, [[erfüllt, erreicht, start, ablauf], …], zustaende]`), dieselbe
// Reihenfolge der Startzustände, dieselbe Breitensuche, dieselbe erste
// Verletzung je Anforderung, dieselben Abläufe. Verglichen wird der JSON-Text
// beider Ergebnisse. Maxima bleibt maßgeblich für STACK; schlägt ein Vergleich
// fehl, ist der JS-Kern zu ändern (oder der Maxima-Kern bewusst zu ändern und
// der JS-Kern nachzuziehen).
//
//   1. Beispiele: Musterlösung, Ausgangsstellung und jede Lösung.
//   2. Zufallsschaltungen (mit Schaltern, Öffnern, Negationen, Rückkopplungen
//      und Schwingern) in mehreren Größen und mit mehreren Startwerten.
//   3. Zustandsgrenze (`lk_grenze` in Maxima, `grenze` in den Daten des
//      JS-Kerns) um die tatsächliche Zustandszahl, Randfälle ohne Eingänge
//      bzw. Ausgänge und lange Ketten gegen die Bausteinreihenfolge.
//   4. Ungültige und manipulierte Antworten: beide liefern `false`.
//   5. Der Bericht aus dem JS-Kern stimmt mit dem Bericht aus dem Ergebnis des
//      Maxima-Kerns überein (alle Felder außer ms).
//
// Alles mit Maxima trägt den Tag `maxima` und wird ohne Maxima mit Hinweis
// übersprungen.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/befunde.dart';
import '../support/kern_zugriff.dart';
import '../support/korrektur_beispiel.dart';
import '../support/maxima.dart';
import '../support/maxima_bericht.dart';
import '../support/zufall.dart';

const _beispiele = 'test/logik/beispiele';

// Zufallsschaltungen: (Eingänge, Bausteine, Startwerte, Schaltungen je
// Startwert). Die Aufgabe nennt S1 bis S6, deshalb mindestens 6 Eingänge. Die
// Größe bestimmt die Maxima-Zeit (rund 0,1 s je Schaltung bei 6/15, bis 2 s bei
// 8/25).
const _gruppen = [
  (eingaenge: 6, bausteine: 8, seeds: [11, 12, 13], anzahl: 40),
  (eingaenge: 6, bausteine: 15, seeds: [21, 22, 23], anzahl: 40),
  (eingaenge: 7, bausteine: 12, seeds: [41, 42], anzahl: 30),
  (eingaenge: 8, bausteine: 25, seeds: [31, 32], anzahl: 20),
];

typedef _Json = Map<String, Object?>;

typedef _Beispiel = ({
  String name,
  _Json aufgabe,
  List<({String name, _Json schaltung})> schaltungen,
});

_Json _liesJson(String pfad) =>
    (jsonDecode(File(pfad).readAsStringSync()) as Map).cast();

/// Alle Aufgaben unter `test/logik/beispiele` mit Musterlösung,
/// Ausgangsstellung und allen Lösungen.
List<_Beispiel> _beispielLoesungen() {
  final namen =
      Directory(_beispiele)
          .listSync()
          .whereType<Directory>()
          .map((d) => p.basename(d.path))
          .toList()
        ..sort();
  _Beispiel lade(String name) {
    final aufgabe = _liesJson(p.join(_beispiele, name, 'aufgabe.json'));
    final dateien =
        Directory(p.join(_beispiele, name, 'loesungen'))
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    _Json schaltung(Object? o) => (o as Map).cast();
    return (
      name: name,
      aufgabe: aufgabe,
      schaltungen: [
        if (aufgabe['musterloesung'] != null)
          (
            name: 'Musterlösung',
            schaltung: schaltung(aufgabe['musterloesung']),
          ),
        if (aufgabe['ausgangsstellung'] != null)
          (
            name: 'Ausgangsstellung',
            schaltung: schaltung(aufgabe['ausgangsstellung']),
          ),
        for (final d in dateien)
          (name: p.basename(d.path), schaltung: _liesJson(d.path)),
      ],
    );
  }

  return [for (final name in namen) lade(name)];
}

// `r` ist ein Ergebnis von lk_bewerte: false oder
// [punkte, [[erfüllt, …], …], zustaende].
bool _stabil(List<Object?> r) => ((r[1] as List)[0] as List)[0] == 1;

/// Zählt, was die Ergebnisse abdecken: Gültige, Schwinger beim Einschalten
/// bzw. später, Zustände.
({int stabil, int schwingend, int schwingtSpaeter, String text}) _statistik(
  List<Object?> ergebnisse,
) {
  var ungueltig = 0, stabil = 0, schwingtStart = 0, schwingtSpaeter = 0;
  var zustaende = 0, groesste = 0;
  for (final r in ergebnisse) {
    if (r is! List<Object?>) {
      ungueltig++;
      continue;
    }
    final z = r[2] as int;
    if (_stabil(r)) {
      stabil++;
    } else if (z == 0) {
      schwingtStart++;
    } else {
      schwingtSpaeter++;
    }
    zustaende += z;
    if (z > groesste) groesste = z;
  }
  return (
    stabil: stabil,
    schwingend: schwingtStart + schwingtSpaeter,
    schwingtSpaeter: schwingtSpaeter,
    text:
        '${ergebnisse.length} Antworten: $stabil stabil, $schwingtStart '
        'schwingen beim Einschalten, $schwingtSpaeter später, $ungueltig '
        'false; $zustaende Zustände, größte Schaltung $groesste',
  );
}

/// Wie `test`, aber mit Maxima: getaggt, ohne Maxima mit Hinweis übersprungen.
void _maximaTest(String name, Future<void> Function() rumpf) =>
    test(name, rumpf, tags: 'maxima', skip: maximaFehlt);

_Json _baustein(
  String id,
  String typ,
  List<String?> ein, {
  List<int>? negEin,
}) => {'id': id, 'typ': typ, 'ein': ein, 'neg_ein': ?negEin};

void main() {
  late KernZugriff kern;
  late JsPruefkern pruefkern;
  late MaximaUebersetzung uebersetzung;

  setUpAll(() async {
    kern = await KernZugriff.laden();
    pruefkern = await JsPruefkern.laden();
    uebersetzung = MaximaUebersetzung(pruefkern);
  });
  tearDownAll(() {
    kern.freigeben();
    pruefkern.freigeben();
  });

  /// Rechnet [eintraege] im JS-Kern und in Maxima und liefert die Ergebnisse
  /// und die Abweichungen. Die Aufgabe wird unter [schluessel] geladen.
  Future<({List<Object?> js, List<Object?> mx, List<String> befunde})>
  vergleiche(
    String schluessel,
    _Json aufgabe,
    List<MaximaEintrag> eintraege,
  ) async {
    kern.ladeAufgabe(schluessel, aufgabe);
    final mx = [
      for (final e in await maximaErgebnisse(
        aufgabeMaxima(uebersetzung, aufgabe),
        eintraege,
      ))
        e.ergebnis,
    ];
    final js = [
      for (final e in eintraege)
        kern.bewerteListe(schluessel, e.antwort, grenze: e.grenze),
    ];
    final befunde = <String>[];
    for (final (i, e) in eintraege.indexed) {
      final a = jsonEncode(js[i]);
      final b = jsonEncode(mx[i]);
      if (a != b) {
        befunde.add('${e.name}: JS-Kern ${kurz(a)}, Maxima ${kurz(b)}');
      }
    }
    return (js: js, mx: mx, befunde: befunde);
  }

  /// Eintrag ohne eigene Grenze für eine gültige Schaltung.
  MaximaEintrag eintrag(String name, String schluessel, _Json s) => (
    name: name,
    antwort: kern.antwort(kern.netz(schluessel, s)),
    grenze: null,
  );

  // ----------------------------------------------------------------------
  // 0. Standardgrenze
  // ----------------------------------------------------------------------

  _maximaTest('Zustandsgrenze des JS-Kerns ist die des Maxima-Kerns', () async {
    final aus = await fuehreMaximaAus(
      'printf(true, "LKGRENZE ~d~%", lk_grenze)\$',
    );
    final m = RegExp(r'LKGRENZE (\d+)').firstMatch(aus);
    expect(m, isNotNull, reason: 'Maxima nannte lk_grenze nicht:\n$aus');
    expect(kern.grenze, int.parse(m![1]!));
  });

  // ----------------------------------------------------------------------
  // 1. Beispiele
  // ----------------------------------------------------------------------

  final beispiele = _beispielLoesungen();

  test('es gibt Beispielaufgaben mit Lösungen', () {
    expect(beispiele, isNotEmpty);
    expect(beispiele.every((b) => b.schaltungen.isNotEmpty), isTrue);
  });

  for (final b in beispiele) {
    _maximaTest('Beispiel ${b.name}: JS-Kern = Maxima für Musterlösung, '
        'Ausgangsstellung und alle Lösungen', () async {
      kern.ladeAufgabe(b.name, b.aufgabe);
      final eintraege = [
        for (final s in b.schaltungen)
          eintrag('${b.name}/${s.name}', b.name, s.schaltung),
      ];
      final r = await vergleiche(b.name, b.aufgabe, eintraege);
      printOnFailure(_statistik(r.js).text);
      keineBefunde(r.befunde, '${b.name}: Beispiele');
    });
  }

  // ----------------------------------------------------------------------
  // 2. Zufallsschaltungen
  // ----------------------------------------------------------------------

  for (final g in _gruppen) {
    final (:eingaenge, :bausteine, :seeds, :anzahl) = g;
    _maximaTest('Zufall $eingaenge/$bausteine (Startwerte ${seeds.join(', ')}, '
        'je $anzahl): JS-Kern = Maxima', () async {
      // Alle Startwerte einer Größe teilen dieselbe Aufgabe und gehen in
      // einen Maxima-Lauf.
      final schluessel = 'zufall-$eingaenge-$bausteine';
      final eintraege = <MaximaEintrag>[];
      late _Json aufgabe;
      for (final seed in seeds) {
        final z = erzeugeZufallsschaltungen(anzahl, eingaenge, bausteine, seed);
        aufgabe = z.aufgabe;
        kern.ladeAufgabe(schluessel, aufgabe);
        for (final (k, s) in z.schaltungen.indexed) {
          final netz = kern.uebersetze(schluessel, s);
          expect(
            netz.fehler,
            isEmpty,
            reason: 'Startwert $seed, Schaltung $k: ungültig',
          );
          eintraege.add((
            name: 'Startwert $seed, Schaltung $k ($eingaenge/$bausteine)',
            antwort: kern.antwort(netz.netz),
            grenze: null,
          ));
        }
      }
      final r = await vergleiche(schluessel, aufgabe, eintraege);
      final s = _statistik(r.js);
      printOnFailure(s.text);
      expect(
        s.stabil > 0 && s.schwingend > 0,
        isTrue,
        reason:
            'Die Zufallsschaltungen sollten stabile und schwingende '
            'enthalten',
      );
      keineBefunde(r.befunde, 'Zufall $eingaenge/$bausteine');
    });
  }

  // ----------------------------------------------------------------------
  // 3. Zustandsgrenze, Randfälle, Ketten
  // ----------------------------------------------------------------------

  _maximaTest(
    'Grenze: Zustandsgrenze um die tatsächliche Zahl (>, nicht >=), auch bei '
    'Schwingern',
    () async {
      const schluessel = 'grenze';
      final z = erzeugeZufallsschaltungen(20, 6, 10, 51);
      kern.ladeAufgabe(schluessel, z.aufgabe);
      final eintraege = <MaximaEintrag>[];
      for (final (k, s) in z.schaltungen.indexed) {
        final antwort = kern.antwortListe(schluessel, s);
        final r = kern.bewerteListe(schluessel, antwort);
        final zustaende = r is List ? r[2] as int : 0;
        // Schwingt eine Schaltung schon beim Einschalten, endet lk_bewerte vor
        // jeder Grenzprüfung (zustaende = 0).
        final grenzen = zustaende == 0
            ? [0, 100]
            : [0, zustaende ~/ 2, zustaende - 1, zustaende, zustaende + 1];
        for (final grenze in grenzen) {
          eintraege.add((
            name: 'Schaltung $k ($zustaende Zustände), Grenze $grenze',
            antwort: antwort,
            grenze: grenze,
          ));
        }
      }
      final r = await vergleiche(schluessel, z.aufgabe, eintraege);
      printOnFailure(_statistik(r.js).text);
      final falsch = r.js.where((e) => e == false).length;
      expect(
        falsch > 10 && falsch < r.js.length - 10,
        isTrue,
        reason:
            'Die Grenzen sollten oft und nicht immer greifen '
            '(false: $falsch von ${r.js.length})',
      );
      keineBefunde(r.befunde, 'Zustandsgrenze');
    },
  );

  _maximaTest(
    'Randfälle: keine Eingänge, keine Ausgänge, nur Schalter',
    () async {
      final befunde = <String>[];
      Future<void> fall(
        String name,
        _Json aufgabe,
        List<List<_Json>> schaltungen,
      ) async {
        kern.ladeAufgabe(name, aufgabe);
        final eintraege = [
          for (final (k, bloecke) in schaltungen.indexed)
            (
              name: '$name, Schaltung $k',
              antwort: kern.antwortListe(name, {'bloecke': bloecke}),
              grenze: null,
            ),
        ];
        befunde.addAll((await vergleiche(name, aufgabe, eintraege)).befunde);
      }

      // Ohne Eingänge: ein einziger Startzustand, keine Schritte.
      await fall(
        'Ohne Eingänge',
        {
          'eingaenge': <Object?>[],
          'ausgaenge': [
            {'id': 'Q1', 'name': 'M1'},
          ],
          'anforderungen': [
            {'id': 'a', 'art': 'immer', 'ausdruck': 'nicht M1', 'punkte': 2},
            {'id': 'b', 'art': 'erreichbar', 'ausdruck': 'M1', 'punkte': 1},
          ],
        },
        [
          [],
          [
            _baustein('B1', 'NOT', [null]),
            _baustein('Q1', 'Q', ['B1']),
          ],
          [
            _baustein('B1', 'NOT', ['Q1']),
            _baustein('Q1', 'Q', ['B1']),
          ],
        ],
      );

      // Ohne Ausgänge: Anforderungen nur über Eingänge.
      await fall(
        'Ohne Ausgänge',
        {
          'eingaenge': [
            {'id': 'I1', 'name': 'S1', 'art': 'taster_schliesser'},
            {'id': 'I2', 'name': 'S2', 'art': 'schalter'},
          ],
          'ausgaenge': <Object?>[],
          'anforderungen': [
            {
              'id': 'a',
              'art': 'immer',
              'ausdruck': 'S1 oder nicht S1',
              'punkte': 1,
            },
            {
              'id': 'b',
              'art': 'erreichbar',
              'ausdruck': 'S1 und S2',
              'punkte': 1,
            },
            {
              'id': 'c',
              'art': 'immer',
              'ausdruck': 'S1 -> S2',
              'punkte': 1,
              'setzt_voraus': ['b'],
            },
          ],
        },
        [
          [],
          [
            _baustein('B1', 'NOT', ['I1']),
          ],
        ],
      );

      // Nur Schalter (mehrere Startzustände, Öffner dazu).
      await fall(
        'Nur Schalter',
        {
          'eingaenge': [
            {'id': 'I1', 'name': 'S1', 'art': 'schalter'},
            {'id': 'I2', 'name': 'S2', 'art': 'schalter'},
            {'id': 'I3', 'name': 'S3', 'art': 'schalter'},
            {'id': 'I4', 'name': 'S4', 'art': 'taster_oeffner'},
          ],
          'ausgaenge': [
            {'id': 'Q1', 'name': 'M1'},
            {'id': 'Q2', 'name': 'M2'},
          ],
          'anforderungen': [
            {
              'id': 'a',
              'art': 'immer',
              'ausdruck': 'steigt(M1) -> S1',
              'punkte': 2,
            },
            {'id': 'b', 'art': 'immer', 'ausdruck': 'M2 -> M1', 'punkte': 1},
            {
              'id': 'c',
              'art': 'erreichbar',
              'ausdruck': 'M1 und M2',
              'punkte': 1,
            },
            {
              'id': 'd',
              'art': 'immer',
              'ausdruck': 'S4 -> nicht M1',
              'punkte': 1,
              'setzt_voraus': ['c'],
            },
          ],
        },
        [
          [],
          [
            _baustein('B1', 'AND', ['I1', 'I2']),
            _baustein('B2', 'OR', ['B1', 'I3']),
            _baustein('Q1', 'Q', ['B1']),
            _baustein('Q2', 'Q', ['B2']),
          ],
          [
            _baustein('B1', 'RS', ['I1', 'I4']),
            _baustein('B2', 'AND', ['B1', 'I2', 'I3'], negEin: [3]),
            _baustein('Q1', 'Q', ['B1']),
            _baustein('Q2', 'Q', ['B2']),
          ],
        ],
      );

      keineBefunde(befunde, 'Randfälle');
    },
  );

  _maximaTest(
    'Ketten: lange Ketten gegen die Bausteinreihenfolge und Ringe',
    () async {
      // Steht ein Baustein vor seiner Quelle in der Liste, wandert eine
      // Änderung nur einen Baustein je Durchlauf weiter. Das prüft die
      // Verwaltung der „schmutzigen“ Bausteine über viele Durchläufe.
      const schluessel = 'ketten';
      final aufgabe = <String, Object?>{
        'eingaenge': [
          {'id': 'I1', 'name': 'S1', 'art': 'taster_schliesser'},
          {'id': 'I2', 'name': 'S2', 'art': 'taster_schliesser'},
        ],
        'ausgaenge': [
          {'id': 'Q1', 'name': 'M1'},
        ],
        'anforderungen': [
          {
            'id': 'a',
            'art': 'immer',
            'ausdruck': 'M1 -> S1 oder S2',
            'punkte': 1,
          },
          {'id': 'b', 'art': 'erreichbar', 'ausdruck': 'M1', 'punkte': 1},
        ],
      };
      kern.ladeAufgabe(schluessel, aufgabe);
      final eintraege = <MaximaEintrag>[];
      void nimm(String name, List<_Json> bloecke) {
        final netz = kern.uebersetze(schluessel, {'bloecke': bloecke});
        expect(netz.fehler, isEmpty, reason: '$name: ungültig');
        eintraege.add((
          name: name,
          antwort: kern.antwort(netz.netz),
          grenze: null,
        ));
      }

      List<_Json> nots(int von, int bis) => [
        for (var i = 0; i < bis - von; i++)
          _baustein('B${von + i}', 'NOT', ['B${von + i + 1}']),
      ];

      for (var l = 2; l <= 24; l++) {
        // Kette B1 ← B2 ← … ← BL mit RS-Rückführung auf den Kettenanfang (XOR),
        // mehrere Wellen.
        nimm('Kette mit Rückführung, Länge $l', [
          _baustein('R1', 'RS', ['B1', 'I2']),
          _baustein('R2', 'RS', ['NB', 'I2']),
          _baustein('NB', 'NOT', ['B1']),
          ...nots(1, l),
          _baustein('B$l', 'XOR', ['R1', 'R2']),
          _baustein('Q1', 'Q', ['B1']),
        ]);
        // Ring aus L Negierern, mit S1 aufgetrennt: schwingt bei ungerader
        // Länge, sobald S1 betätigt ist.
        nimm('Ring, Länge $l', [
          ...nots(1, l),
          _baustein('B$l', 'NAND', ['I1', 'B1']),
          _baustein('Q1', 'Q', ['B${(l / 2).ceil()}']),
        ]);
      }
      final r = await vergleiche(schluessel, aufgabe, eintraege);
      final s = _statistik(r.js);
      printOnFailure(s.text);
      expect(
        s.stabil > 10 && s.schwingtSpaeter > 5,
        isTrue,
        reason:
            'Die Ketten sollten stabile und später schwingende Schaltungen '
            'enthalten',
      );
      keineBefunde(r.befunde, 'Ketten');
    },
  );

  // ----------------------------------------------------------------------
  // 4. Ungültige und manipulierte Antworten
  // ----------------------------------------------------------------------

  _maximaTest(
    'ungültige und manipulierte Antworten liefern in beiden Kernen false, '
    'extreme gültige dasselbe',
    () async {
      final aufgabe = _liesJson(
        p.join(_beispiele, 'muehle-band', 'aufgabe.json'),
      );
      const schluessel = 'manipuliert';
      kern.ladeAufgabe(schluessel, aufgabe);
      final basis = kern.antwortListe(
        schluessel,
        (aufgabe['musterloesung'] as Map).cast<String, Object?>(),
      );
      final n = (aufgabe['eingaenge'] as List).length;
      final m = (basis[0] as List).length;
      final faelle = <({String name, Object? antwort, bool ungueltig})>[];

      List<dynamic> kopie() => jsonDecode(jsonEncode(basis)) as List<dynamic>;
      List<dynamic> bl(List<dynamic> a) => a[0] as List<dynamic>;

      // Ändert eine Kopie der gültigen Antwort an Ort und Stelle.
      void aender(
        String name,
        void Function(List<dynamic> a) f, {
        bool ungueltig = true,
      }) {
        final a = kopie();
        f(a);
        faelle.add((name: name, antwort: a, ungueltig: ungueltig));
      }

      // Ersetzt die ganze Antwort.
      void ersetze(String name, Object? Function(List<dynamic> a) f) =>
          faelle.add((name: name, antwort: f(kopie()), ungueltig: true));

      // Je Bausteinart ein Baustein: NOT, OR, RS, AND (falls vorhanden), Q.
      final nachTyp = <Object?, int>{};
      for (final (j, b) in bl(basis).indexed) {
        nachTyp.putIfAbsent((b as List)[0], () => j);
      }
      final json = jsonEncode;
      for (final MapEntry(key: typ, value: j) in nachTyp.entries) {
        final k0 = (bl(basis)[j] as List).length - 2;
        final name = 'Baustein ${j + 1} (Typ $typ)';
        List<dynamic> b(List<dynamic> a) => bl(a)[j] as List<dynamic>;
        aender('$name zu kurz', (a) => b(a).removeAt(1));
        aender('$name ohne Negationsmaske', (a) => b(a).removeLast());
        aender('$name zu lang', (a) => b(a).insert(1, 0));
        aender('$name leer', (a) => bl(a)[j] = <dynamic>[]);
        for (final wert in <Object?>[
          0,
          9,
          -1,
          1.5,
          '1',
          null,
          [1],
          true,
        ]) {
          aender('$name mit Typ ${json(wert)}', (a) => b(a)[0] = wert);
        }
        final quellen = <Object?>[
          m + 1,
          -(n + 1),
          1000,
          -1000,
          1.5,
          '1',
          null,
          true,
          [1],
        ];
        for (final wert in quellen) {
          aender('$name mit Quelle ${json(wert)}', (a) => b(a)[1] = wert);
        }
        final masken = <Object?>[
          1 << (1 + k0),
          (1 << (1 + k0)) + 1,
          1000,
          -1,
          1.5,
          '0',
          null,
          true,
          [0],
        ];
        for (final wert in masken) {
          aender(
            '$name mit Negationsmaske ${json(wert)}',
            (a) => b(a)[b(a).length - 1] = wert,
          );
        }
      }
      for (final wert in <Object?>[
        5,
        'x',
        null,
        true,
        [5],
        1.5,
      ]) {
        aender('Baustein 1 ist ${json(wert)}', (a) => bl(a)[0] = wert);
      }
      ersetze('Antwort nur [bl]', (a) => [a[0]]);
      ersetze('Antwort mit vier Einträgen', (a) => [a[0], a[1], 1, 1]);
      ersetze('Antwort leer', (a) => <dynamic>[]);
      for (final wert in <Object?>[42, 'abc', null, true, 1.5]) {
        ersetze('Antwort ist ${json(wert)}', (a) => wert);
      }
      for (final wert in <Object?>[5, 'ab', null, true, 1.5]) {
        ersetze('bl ist ${json(wert)}', (a) => [wert, a[1]]);
      }
      for (final wert in <Object?>[5, 'ab', null, true, 1.5]) {
        ersetze('aus ist ${json(wert)}', (a) => [a[0], wert]);
      }
      aender('aus zu kurz', (a) => (a[1] as List).removeLast());
      aender('aus zu lang', (a) => (a[1] as List).add(1));
      aender('aus leer', (a) => a[1] = <dynamic>[]);
      for (final wert in <Object?>[
        0,
        m + 1,
        -1,
        1.5,
        '1',
        null,
        true,
        [1],
      ]) {
        aender('aus mit ${json(wert)}', (a) => (a[1] as List)[0] = wert);
      }
      aender('bl leer', (a) => a[0] = <dynamic>[]);

      // Extrem, aber gültig: beide müssen dasselbe liefern (auch Schwinger).
      void quellenSetzen(List<dynamic> a, int Function(int j) quelle) {
        for (final (j, b) in bl(a).indexed) {
          final baustein = b as List<dynamic>;
          for (var k = 1; k <= baustein.length - 2; k++) {
            baustein[k] = quelle(j);
          }
        }
      }

      void negationen(List<dynamic> a, int Function(int laenge) maske) {
        for (final b in bl(a)) {
          final baustein = b as List<dynamic>;
          baustein[baustein.length - 1] = maske(baustein.length);
        }
      }

      void gueltig(String name, void Function(List<dynamic> a) f) =>
          aender(name, f, ungueltig: false);

      gueltig('alle Quellen unbeschaltet', (a) => quellenSetzen(a, (j) => 0));
      gueltig(
        'alle Quellen letzter Eingang',
        (a) => quellenSetzen(a, (j) => -n),
      );
      gueltig(
        'alle Quellen letzter Baustein',
        (a) => quellenSetzen(a, (j) => m),
      );
      gueltig(
        'alle Quellen der Baustein selbst',
        (a) => quellenSetzen(a, (j) => j + 1),
      );
      gueltig(
        'alle Quellen der Vorgänger',
        (a) => quellenSetzen(a, (j) => j == 0 ? -1 : j),
      );
      gueltig(
        'alle Negationsmasken am Anschlag',
        (a) => negationen(a, (l) => (1 << (l - 1)) - 1),
      );
      gueltig(
        'Eingangsnegationen ohne Ausgangsnegation',
        (a) => negationen(a, (l) => (1 << (l - 2)) - 1),
      );
      gueltig(
        'nur Ausgangsnegationen',
        (a) => negationen(a, (l) => 1 << (l - 2)),
      );
      gueltig(
        'alle Ausgänge am selben Baustein',
        (a) => a[1] = [for (final _ in a[1] as List) m],
      );
      gueltig(
        'alle Ausgänge am ersten Baustein',
        (a) => a[1] = [for (final _ in a[1] as List) 1],
      );
      gueltig(
        'Ausgänge vertauscht',
        (a) => a[1] = (a[1] as List).reversed.toList(),
      );
      gueltig('Bausteine rückwärts', (a) {
        a[0] = bl(a).reversed.toList();
        for (final b in bl(a)) {
          final baustein = b as List<dynamic>;
          for (var k = 1; k <= baustein.length - 2; k++) {
            final quelle = baustein[k] as int;
            if (quelle > 0) baustein[k] = m + 1 - quelle;
          }
        }
        a[1] = [for (final j in a[1] as List) m + 1 - (j as int)];
      });

      // Ein dritter Eintrag ist ein Hinweis (eine Korrektur). Ein unzulässiger
      // wird verworfen: Das Ergebnis ist das der Antwort ohne Hinweis.
      for (final (name, hinweis) in <(String, Object?)>[
        ('keine Liste', 1),
        ('leer', <int>[]),
        ('zu kurz', [1, 1, 0]),
        ('zu lang', [1, 1, 0, 0, 0]),
        ('Baustein 0', [1, 0, 0, 0]),
        ('Baustein hinter dem Ende', [1, 99, 0, 0]),
        ('unbekannte Art', [4, 1, 0, 0]),
        ('Bit hinter dem Ausgang', [1, 1, 9, 0]),
        ('Negation mit Wert', [1, 1, 0, 1]),
        ('Typtausch mit Pin', [2, 1, 1, 3]),
        ('Typtausch zum selben Typ', [2, 1, 0, 1]),
        ('Typtausch zu NOT', [2, 1, 0, 6]),
        ('Quelle hinter dem Ende', [3, 1, 1, 99]),
        ('Quelle vor dem Anfang', [3, 1, 1, -99]),
        ('Quelle unverändert', [3, 1, 1, 0]),
        ('Pin 0', [3, 1, 0, 1]),
        ('Kommazahl', [1, 1, 0, 1.5]),
        ('Text', [1, 1, 0, 'x']),
        ('null', null),
      ]) {
        gueltig('Hinweis $name', (a) => a.add(hinweis));
      }

      final eintraege = [
        for (final f in faelle)
          (name: f.name, antwort: f.antwort, grenze: null),
      ];
      final r = await vergleiche(schluessel, aufgabe, eintraege);
      printOnFailure(
        '${faelle.where((f) => f.ungueltig).length} ungültige, '
        '${faelle.where((f) => !f.ungueltig).length} extreme gültige '
        'Antworten',
      );
      final befunde = [...r.befunde];
      for (final (i, f) in faelle.indexed) {
        if (f.ungueltig && (r.js[i] != false || r.mx[i] != false)) {
          befunde.add(
            '${f.name}: soll ungültig sein, JS-Kern '
            '${kurz(jsonEncode(r.js[i]))}, Maxima ${kurz(jsonEncode(r.mx[i]))}',
          );
        }
        if (!f.ungueltig && r.js[i] == false) {
          befunde.add('${f.name}: soll gültig sein, der JS-Kern lehnt sie ab');
        }
      }
      keineBefunde(befunde, 'Manipulierte Antworten');
    },
  );

  // ----------------------------------------------------------------------
  // 4a. Hinweis (Ein-Schritt-Korrektur) und Suche
  // ----------------------------------------------------------------------

  /// Antworten mit dem Hinweis, den die Suche des JS-Kerns findet, und mit
  /// zufälligen Hinweisen (zulässigen und erfundenen).
  List<MaximaEintrag> mitHinweisen(
    String schluessel,
    String name,
    List<Object?> antwort,
    Zufall zufall,
  ) {
    final bl = antwort[0] as List;
    final n = (kern.arten(schluessel)).length;
    final eintraege = <MaximaEintrag>[];
    void dazu(String art, Object? hinweis) => eintraege.add((
      name: '$name, $art ${jsonEncode(hinweis)}',
      antwort: [...antwort, hinweis],
      grenze: null,
    ));
    final gefunden = kern.suche(schluessel, antwort);
    if (gefunden != null) dazu('Suche', gefunden);
    for (var i = 0; i < 6; i++) {
      // Meist zulässig (Baustein, Pin und Quelle im Bereich), manchmal knapp daneben.
      final art = 1 + zufall.ganz(3);
      final j = 1 + zufall.ganz(bl.length + (zufall.ganz(8) == 0 ? 1 : 0));
      final k0 = j <= bl.length ? (bl[j - 1] as List).length - 2 : 1;
      dazu('zufällig', switch (art) {
        1 => [1, j, zufall.ganz(k0 + 2), 0],
        2 => [
          2,
          j,
          0,
          zufall.wahl([1, 2, 3, 4, 5, 6, 7]),
        ],
        _ => [
          3,
          j,
          1 + zufall.ganz(k0 + 1),
          zufall.ganz(n + bl.length + 3) - n - 1,
        ],
      });
    }
    return eintraege;
  }

  for (final b in beispiele) {
    _maximaTest(
      'Beispiel ${b.name}: Antworten mit Hinweis, JS-Kern = Maxima',
      () async {
        kern.ladeAufgabe(b.name, b.aufgabe);
        final zufall = Zufall(77);
        final eintraege = [
          for (final s in b.schaltungen)
            ...mitHinweisen(
              b.name,
              '${b.name}/${s.name}',
              kern.antwort(kern.netz(b.name, s.schaltung)),
              zufall,
            ),
        ];
        final r = await vergleiche(b.name, b.aufgabe, eintraege);
        final wirksam = r.js.where((e) => e is List && e.length == 4).length;
        printOnFailure(
          '${eintraege.length} Antworten mit Hinweis, $wirksam mit Wirkung',
        );
        // Im Beispiel hauptschalter gibt es keine Lösung, der eine Korrektur hilft.
        if (b.name == 'muehle-band') {
          expect(wirksam, greaterThan(0), reason: 'Kein Hinweis hatte Wirkung');
        }
        keineBefunde(r.befunde, '${b.name}: Hinweise');
      },
    );
  }

  for (final g in _gruppen.take(2)) {
    final (:eingaenge, :bausteine, :seeds, :anzahl) = g;
    _maximaTest(
      'Zufall $eingaenge/$bausteine: Antworten mit Hinweis, JS-Kern = Maxima',
      () async {
        final schluessel = 'hinweis-$eingaenge-$bausteine';
        final eintraege = <MaximaEintrag>[];
        late _Json aufgabe;
        final zufall = Zufall(5);
        for (final seed in seeds) {
          final z = erzeugeZufallsschaltungen(15, eingaenge, bausteine, seed);
          aufgabe = z.aufgabe;
          kern.ladeAufgabe(schluessel, aufgabe);
          for (final (k, sch) in z.schaltungen.indexed) {
            eintraege.addAll(
              mitHinweisen(
                schluessel,
                'Startwert $seed, Schaltung $k',
                kern.antwortListe(schluessel, sch),
                zufall,
              ),
            );
          }
        }
        final r = await vergleiche(schluessel, aufgabe, eintraege);
        final wirksam = r.js.where((e) => e is List && e.length == 4).length;
        printOnFailure(
          '${eintraege.length} Antworten mit Hinweis, $wirksam mit Wirkung',
        );
        expect(wirksam, greaterThan(0), reason: 'Kein Hinweis hatte Wirkung');
        keineBefunde(r.befunde, 'Zufall $eingaenge/$bausteine: Hinweise');
      },
    );
  }

  _maximaTest(
    'Suche: lk_suche = Suche des JS-Kerns (mit und ohne Abkürzungen)',
    () async {
      // Das Beispiel aus dem Ticket, einige Abwandlungen und kleine
      // Zufallsschaltungen; die Suche in Maxima rechnet jeden Kandidaten.
      const ticket = 'ticket';
      kern.ladeAufgabe(ticket, korrekturAufgabe);
      final faelle = <(String, String, Map<String, Object?>)>[
        (ticket, 'Muster', korrekturMuster),
        (ticket, 'Negation fehlt', korrekturFehler),
        (ticket, 'leer', {'bloecke': <Object?>[]}),
      ];
      final z = erzeugeZufallsschaltungen(6, 6, 3, 91);
      const klein = 'such-zufall';
      kern.ladeAufgabe(klein, z.aufgabe);
      final befunde = <String>[];
      var gefunden = 0;
      for (final (schluessel, aufgabe, liste) in [
        (ticket, korrekturAufgabe, faelle),
        (
          klein,
          z.aufgabe,
          [for (final (k, s) in z.schaltungen.indexed) (klein, 'Zufall $k', s)],
        ),
      ]) {
        final antworten = [
          for (final (_, _, s) in liste) kern.antwortListe(schluessel, s),
        ];
        final mx = await maximaSuchen(aufgabeMaxima(uebersetzung, aufgabe), [
          for (final (i, a) in antworten.indexed)
            (name: liste[i].$2, antwort: a, grenze: null),
        ]);
        for (final (i, a) in antworten.indexed) {
          final voll = kern.suche(schluessel, a, ohneAbkuerzung: true);
          final kurz = kern.suche(schluessel, a);
          final m = mx[i].ergebnis;
          if (voll != null) gefunden++;
          for (final (art, js) in [('ohne Abkürzung', voll), ('mit', kurz)]) {
            if (jsonEncode(js ?? false) != jsonEncode(m)) {
              befunde.add(
                '${liste[i].$2} ($art): JS-Kern ${jsonEncode(js)}, Maxima '
                '${jsonEncode(m)}',
              );
            }
          }
        }
      }
      expect(gefunden, greaterThan(0), reason: 'Keine Suche fand etwas');
      keineBefunde(befunde, 'Suche');
    },
  );

  // ----------------------------------------------------------------------
  // 5. Bericht
  // ----------------------------------------------------------------------

  for (final b in beispiele) {
    _maximaTest(
      'Beispiel ${b.name}: Bericht des JS-Kerns = Bericht aus dem Ergebnis '
      'von Maxima (alle Felder außer ms)',
      () async {
        // Dazu zwei unbrauchbare Schaltungen: Fehler in der Schaltung gibt
        // einen leeren Bericht ohne Prüfkern.
        final alle = [
          ...b.schaltungen,
          (
            name: 'unbekannte Quelle',
            schaltung: <String, Object?>{
              'bloecke': [
                _baustein('B1', 'AND', ['X9']),
              ],
            },
          ),
          (
            name: 'unbekannter Baustein',
            schaltung: <String, Object?>{
              'bloecke': [_baustein('B1', 'UND', [])],
            },
          ),
        ];
        kern.ladeAufgabe(b.name, b.aufgabe);
        final mx = await maximaBerichte(kern, uebersetzung, b.name, b.aufgabe, [
          for (final s in alle) s.schaltung,
        ]);
        final befunde = <String>[];
        for (final (i, s) in alle.indexed) {
          final js = kern.bericht(b.name, s.schaltung);
          expect(js['ms'], isA<num>(), reason: '${s.name}: ms fehlt');
          final a = jsonEncode({...js, 'ms': 0});
          final c = jsonEncode({...mx[i], 'ms': 0});
          if (a != c) {
            befunde.add(
              '${b.name}/${s.name}: Bericht ${kurz(a)}, aus Maxima ${kurz(c)}',
            );
          }
        }
        printOnFailure('${alle.length} Berichte verglichen');
        keineBefunde(befunde, '${b.name}: Berichte');
      },
    );
  }

  // ----------------------------------------------------------------------
  // Ohne Maxima
  // ----------------------------------------------------------------------

  test(
    'LogoPruef ohne vorher geladenes LogoSim scheitert beim Laden klar',
    () async {
      final web = await findeWebOrdner();
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      final ergebnis = engine.auswerten(
        File(p.join(web.path, 'logik', 'kern', 'logo-pruef.js'))
            .readAsStringSync(),
      );
      expect(ergebnis.istFehler, isTrue);
      expect(ergebnis.text, matches(RegExp(r'LogoSim .* vorher geladen')));
    },
  );

  test('Bericht kennt ein Ergebnis false (Antwort ungültig oder zu groß)', () {
    final z = erzeugeZufallsschaltungen(1, 6, 8, 1);
    kern.ladeAufgabe('einzeln', z.aufgabe);
    final netz = kern.netz('einzeln', z.schaltungen[0]);
    final b = kern.berichtAus('einzeln', netz, false, 7);
    expect(b['gueltig'], isFalse);
    expect(b['fehler'], ['Prüfkern: Schaltung ungültig oder zu groß.']);
    expect(b['ms'], 7);
  });
}
