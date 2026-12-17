// Ein nicht beschalteter Eingangspin wirkt nicht mit, auch wenn seine Negation
// gesetzt ist (wie bei LOGO!): Er zählt mit dem neutralen Wert (UND/NAND 1,
// sonst 0), die Negation bleibt gespeichert und wirkt, sobald der Pin
// beschaltet wird. Simulation (`logo-sim.js`), JS-Prüfkern (`logo-pruef.js`)
// und Maxima-Kern (`logo-kern.mac`, Tag `maxima`) müssen gleich rechnen.
import 'dart:convert';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:test/test.dart';

import '../support/befunde.dart';
import '../support/kern_zugriff.dart';
import '../support/maxima.dart';
import '../support/maxima_bericht.dart';

const _schluessel = 'freie-pins';

typedef _Json = Map<String, Object?>;

/// Zwei Schalter I1 (a) und I2 (b), ein Ausgang Q1; die Anforderung sagt, was Q1 sein muss.
_Json _aufgabe(String ausdruck) => {
  'titel': 'Freie Pins',
  'aufgabentext': 'Test',
  'eingaenge': [
    {'id': 'I1', 'name': 'S1', 'art': 'schalter'},
    {'id': 'I2', 'name': 'S2', 'art': 'schalter'},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'K1'},
  ],
  'anforderungen': [
    {'id': 'gleich', 'art': 'immer', 'ausdruck': ausdruck, 'punkte': 1},
  ],
};

/// Q1 stimmt mit dem Ausdruck [e] überein; ein Ausdruck mit `->` gilt unverändert.
String _gleich(String e) =>
    e.contains('->') ? e : '(K1 und ($e)) oder (nicht K1 und nicht ($e))';

_Json _schaltung(String typ, List<String?> ein, List<int> neg) => {
  'bloecke': [
    {'id': 'B001', 'typ': typ, 'ein': ein, if (neg.isNotEmpty) 'neg_ein': neg},
    {
      'id': 'Q1',
      'typ': 'Q',
      'ein': ['B001'],
    },
  ],
};

typedef _Fall = ({
  String name,
  String typ,
  List<String?> ein,
  List<int> neg,
  String erwartet,
  bool Function(bool a, bool b) wert,
});

// Jeder Fall hat mindestens einen freien, negierten Pin.
final _faelle = <_Fall>[
  (
    name: 'UND mit freiem negiertem Pin 3',
    typ: 'AND',
    ein: ['I1', 'I2'],
    neg: [3],
    erwartet: 'S1 und S2',
    wert: (a, b) => a && b,
  ),
  (
    name: 'NAND mit zwei Eingängen und freiem negiertem Pin 3',
    typ: 'NAND',
    ein: ['I1', 'I2'],
    neg: [3],
    erwartet: 'nicht (S1 und S2)',
    wert: (a, b) => !(a && b),
  ),
  (
    name: 'NAND mit freien negierten Pins 3 und 4',
    typ: 'NAND',
    ein: ['I1', 'I2'],
    neg: [3, 4],
    erwartet: 'nicht (S1 und S2)',
    wert: (a, b) => !(a && b),
  ),
  (
    name: 'ODER mit freiem negiertem Pin 3',
    typ: 'OR',
    ein: ['I1', 'I2'],
    neg: [3],
    erwartet: 'S1 oder S2',
    wert: (a, b) => a || b,
  ),
  (
    name: 'NOR mit freiem negiertem Pin 3',
    typ: 'NOR',
    ein: ['I1', 'I2'],
    neg: [3],
    erwartet: 'nicht (S1 oder S2)',
    wert: (a, b) => !(a || b),
  ),
  (
    name: 'XOR mit freiem negiertem Pin 2',
    typ: 'XOR',
    ein: ['I1'],
    neg: [2],
    erwartet: 'S1',
    wert: (a, b) => a,
  ),
  (
    name: 'RS mit freiem negiertem R setzt und hält nicht dauernd zurück',
    typ: 'RS',
    ein: ['I1'],
    neg: [2],
    erwartet: 'S1 -> K1',
    wert: (a, b) => a,
  ),
  (
    name: 'NICHT ohne Eingang, negiert',
    typ: 'NOT',
    ein: <String?>[],
    neg: [1],
    erwartet: 'wahr',
    wert: (a, b) => true,
  ),
];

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

  for (final f in _faelle) {
    test('${f.name}: Simulation und JS-Prüfkern rechnen ohne die Negation', () {
      final aufgabe = _aufgabe(_gleich(f.erwartet));
      kern.ladeAufgabe(_schluessel, aufgabe);
      final schaltung = _schaltung(f.typ, f.ein, f.neg);
      final netz = kern.netz(_schluessel, schaltung);

      // Simulation: Q1 (zweiter Baustein) in jeder Stellung der Schalter.
      for (final start in [
        <int>[],
        [1],
        [2],
        [1, 2],
      ]) {
        final w = kern.folge(netz, start, [])[0] as List;
        expect(
          w[1] == 1,
          f.wert(start.contains(1), start.contains(2)),
          reason: '${f.name}, Schalter $start',
        );
      }

      // JS-Prüfkern: volle Punktzahl (die Anforderung gilt in jedem Zustand).
      final r = kern.bewerteListe(
        _schluessel,
        kern.antwortListe(_schluessel, schaltung),
      );
      expect((r as List)[0], 1, reason: f.name);

      // Dieselbe Schaltung ohne die Negation verhält sich gleich.
      final ohne = _schaltung(f.typ, f.ein, []);
      expect(
        jsonEncode(
          kern.bewerteListe(_schluessel, kern.antwortListe(_schluessel, ohne)),
        ),
        jsonEncode(r),
        reason: f.name,
      );
    });
  }

  test('die Negation wirkt, sobald der Pin beschaltet wird', () {
    // NAND mit I1, I2 und dem negierten dritten Pin an I2: Der Pin liefert nicht b.
    kern.ladeAufgabe(
      _schluessel,
      _aufgabe(_gleich('nicht (S1 und S2 und nicht S2)')),
    );
    final schaltung = _schaltung('NAND', ['I1', 'I2', 'I2'], [3]);
    final r = kern.bewerteListe(
      _schluessel,
      kern.antwortListe(_schluessel, schaltung),
    );
    expect((r as List)[0], 1);
  });

  test(
    'Simulation, JS-Kern und Maxima stimmen bei freien negierten Pins überein',
    () async {
      final eintraege = <MaximaEintrag>[];
      for (final f in _faelle) {
        final aufgabe = _aufgabe(_gleich(f.erwartet));
        kern.ladeAufgabe(_schluessel, aufgabe);
        eintraege.add((
          name: f.name,
          antwort: kern.antwortListe(
            _schluessel,
            _schaltung(f.typ, f.ein, f.neg),
          ),
          grenze: null,
        ));
      }
      // Die Aufgaben unterscheiden sich nur im Ausdruck; Maxima bekommt die
      // Aufgabe je Fall einzeln.
      final befunde = <String>[];
      for (final (i, f) in _faelle.indexed) {
        final aufgabe = _aufgabe(_gleich(f.erwartet));
        kern.ladeAufgabe(_schluessel, aufgabe);
        final mx = (await maximaErgebnisse(
          aufgabeMaxima(uebersetzung, aufgabe),
          [eintraege[i]],
        )).single.ergebnis;
        final js = jsonEncode(
          kern.bewerteListe(_schluessel, eintraege[i].antwort),
        );
        if (js != jsonEncode(mx)) {
          befunde.add(
            '${f.name}: JS-Kern ${kurz(js)}, Maxima ${kurz(jsonEncode(mx))}',
          );
        }
      }
      keineBefunde(befunde, 'freie negierte Pins');
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );
}
