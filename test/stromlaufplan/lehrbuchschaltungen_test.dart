// Das Urteil „kann schwingen“ des Simulationskerns gegen eine zweite Rechnung,
// die nichts von ihm benutzt: In ihr schaltet immer genau ein Relais, in jeder
// möglichen Reihenfolge, und was dauernd ansteht, schaltet irgendwann
// (docs/adr/0021-wettlauf.md). Geprüft an Schaltungen, wie sie in Lehrbüchern
// stehen, an jeder Ruhelage und jedem Ereignis, und an zufälligen Schaltungen.
import 'dart:math';

import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

final _lehrbuch = <String, Relaisschaltung>{
  'Selbsthaltung, Aus dominiert': _taster(['Q1 = !S0 & (S1 | Q1)']),
  'Selbsthaltung, Ein dominiert': _taster(['Q1 = S1 | !S0 & Q1']),
  'Umsteuern, Schütz- und Tasterverriegelung': _taster([
    'Q1 = !S0 & (S1 | Q1) & !S2 & !Q2',
    'Q2 = !S0 & (S2 | Q2) & !S1 & !Q1',
  ]),
  'Umsteuern, nur Schützverriegelung': _taster([
    'Q1 = !S0 & (S1 | Q1) & !Q2',
    'Q2 = !S0 & (S2 | Q2) & !Q1',
  ]),
  'Umsteuern, nur Tasterverriegelung': _taster([
    'Q1 = !S0 & (S1 | Q1) & !S2',
    'Q2 = !S0 & (S2 | Q2) & !S1',
  ]),
  'Umsteuern, die Selbsthaltung umgeht die Verriegelung': _taster([
    'Q1 = !S0 & (S1 & !Q2 | Q1)',
    'Q2 = !S0 & (S2 & !Q1 | Q2)',
  ]),
  'Folgeschaltung': _taster([
    'Q1 = !S0 & (S1 | Q1)',
    'Q2 = !S0 & Q1 & (S2 | Q2)',
  ]),
  'Folgeschaltung, selbsttätig': _taster([
    'Q1 = !S0 & (S1 | Q1)',
    'Q2 = Q1',
    'Q3 = Q2 & !S0',
  ]),
  'Stern-Dreieck mit Zeitrelais': _taster([
    'Q1 = !S0 & (S1 & Q2 | Q1)',
    'Q2 = !S0 & (S1 | Q1) & !K1 & !Q3',
    'K1:anzug = !S0 & Q1',
    'Q3 = !S0 & Q1 & !Q2',
  ]),
  'Stern-Dreieck, der Zeitkontakt schaltet um': _taster([
    'Q1 = !S0 & (S1 | Q1)',
    'Q2 = !S0 & Q1 & !K1',
    'K1:anzug = !S0 & Q1',
    'Q3 = !S0 & Q1 & K1',
  ]),
  'Wischimpuls setzt Speicher': _taster([
    'K1 = S1 & !K2',
    'K2 = S1 & (K1 | K2)',
    'K3 = !S0 & (K1 | K3)',
  ]),
  'Stromstoßschaltung mit gesperrten Hilfsschützen': _taster([
    'K1 = S1 & !Q1 & !K2 | S1 & K1',
    'K2 = S1 & Q1 & !K1 | S1 & K2',
    'Q1 = K1 | Q1 & !K2',
  ]),
  'Stromstoßschaltung ohne Sperre der Hilfsschütze': _taster([
    'K1 = S1 & !Q1 | S1 & K1',
    'K2 = S1 & Q1 | S1 & K2',
    'Q1 = K1 | Q1 & !K2',
  ]),
  'Tippen und Dauerbetrieb': _taster([
    'K1 = !S0 & (S1 | K1)',
    'Q1 = !S0 & (S2 | K1)',
  ]),
  'Tippen über den Öffner des Tasters': _taster([
    'Q1 = !S0 & (S1 | S2 | Q1 & !S2)',
  ]),
  _blinker: _taster(['K1 = S1 & !K2', 'K2 = S1 & K1']),
  'Zwei Schütze, gesperrt, ein Starttaster': _taster([
    'Q1 = !S0 & (S1 | Q1) & !Q2',
    'Q2 = !S0 & (S1 | Q2) & !Q1',
  ]),
};

const _blinker = 'Blinker aus zwei Schützen';

Relaisschaltung _taster(List<String> zeilen) =>
    Relaisschaltung(zeilen, taster: true);

/// Eingänge und Relais als Bits: Bit i von `ein` ist der Eingang i, Bit j von
/// `an` das Relais j.
typedef _Lage = ({int ein, int an});

class _Modell {
  final Relaisschaltung s;
  _Modell(this.s);

  int get relais => s.relais.length;

  bool _wert(_Lage l, String name) {
    final i = s.eingaenge.indexOf(name);
    if (i >= 0) return l.ein >> i & 1 == 1;
    return l.an >> s.relais.indexWhere((r) => r.name == name) & 1 == 1;
  }

  bool erregt(_Lage l, int j) => s.relais[j].wege.any(
    (weg) => weg.every((k) => _wert(l, k.name) != k.negiert),
  );

  /// Die Relais, die in [l] von selbst schalten: Ein verzögertes tut es nur in
  /// der Richtung ohne Verzögerung.
  Set<int> offen(_Lage l) => {
    for (var j = 0; j < relais; j++)
      if (erregt(l, j) != (l.an >> j & 1 == 1) && !verzoegert(l, j)) j,
  };

  bool verzoegert(_Lage l, int j) =>
      erregt(l, j) != (l.an >> j & 1 == 1) &&
      s.relais[j].art == (erregt(l, j) ? 'anzug' : 'abfall');

  /// Von [l] aus in jeder Reihenfolge: die Ruhelagen, und ob es einen Kreis
  /// gibt, aus dem nichts herausführt, was dauernd ansteht.
  ({Set<_Lage> ruhe, bool schwingt}) einschwingen(_Lage l) {
    final nach = <int, Map<int, int>>{};
    final warte = [l.an];
    while (warte.isNotEmpty) {
      final an = warte.removeLast();
      if (nach.containsKey(an)) continue;
      nach[an] = {
        for (final j in offen((ein: l.ein, an: an))) j: an ^ (1 << j),
      };
      warte.addAll(nach[an]!.values);
    }
    Set<int> erreichbar(int von) {
      final da = <int>{};
      final stapel = [von];
      while (stapel.isNotEmpty) {
        for (final ziel in nach[stapel.removeLast()]!.values) {
          if (da.add(ziel)) stapel.add(ziel);
        }
      }
      return da;
    }

    final weit = {for (final an in nach.keys) an: erreichbar(an)};
    bool dauernd(int start) {
      final kreis = {
        for (final x in weit[start]!)
          if (weit[x]!.contains(start)) x,
      };
      return kreis.isNotEmpty &&
          Iterable.generate(relais).every(
            (j) =>
                kreis.any((x) => !nach[x]!.containsKey(j)) ||
                kreis.any((x) => kreis.contains(nach[x]![j])),
          );
    }

    return (
      ruhe: {
        for (final e in nach.entries)
          if (e.value.isEmpty) (ein: l.ein, an: e.key),
      },
      schwingt: nach.keys.any(dauernd),
    );
  }

  /// Was in der Ruhelage [l] geschehen kann: der Name des Ereignisses und die
  /// Lage gleich danach.
  Iterable<({String name, bool zeit, _Lage danach})> ereignisse(_Lage l) sync* {
    for (final (i, name) in s.eingaenge.indexed) {
      yield (name: name, zeit: false, danach: (ein: l.ein ^ 1 << i, an: l.an));
    }
    for (var j = 0; j < relais; j++) {
      if (!verzoegert(l, j)) continue;
      yield (
        name: s.relais[j].name,
        zeit: true,
        danach: (ein: l.ein, an: l.an ^ 1 << j),
      );
    }
  }
}

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  /// Vergleicht den Kern mit der zweiten Rechnung an jeder Ruhelage, die von
  /// „alles aus“ erreichbar ist, und jedem Ereignis. Gibt zurück, wie oft beide
  /// „schwingt“ sagen.
  int vergleiche(String name, Relaisschaltung s) {
    final modell = _Modell(s);
    final anlage = kern.uebersetze(null, s.plan);
    expect(anlage['fehler'], isEmpty, reason: name);
    final bm = (anlage['betriebsmittel'] as List).cast<Map>();
    List<String> namen(String liste) => [
      for (final i in (anlage[liste] as List).cast<int>())
        bm[i]['kennzeichen'] as String,
    ];
    final bet = namen('bet');
    final an = namen('an');
    final relais = [for (final r in s.relais) r.name];
    Map<String, Object?> zustand(_Lage l) => {
      'bet': [for (final n in bet) l.ein >> s.eingaenge.indexOf(n) & 1],
      'ausg': <int>[],
      'an': [for (final n in an) l.an >> relais.indexOf(n) & 1],
      'ks': 0,
      'inneres': <String, Object?>{},
    };
    final anfang = modell.einschwingen((ein: 0, an: 0));
    final gesehen = {...anfang.ruhe};
    final warte = [...anfang.ruhe];
    var schwingt = anfang.schwingt ? 1 : 0;
    expect(
      (kern.rufe('PlanSim.einschaltenAlle', [anlage, null])
              as Map)['schwingen'] !=
          null,
      anfang.schwingt,
      reason: '$name: Einschalten',
    );
    while (warte.isNotEmpty) {
      final l = warte.removeLast();
      for (final e in modell.ereignisse(l)) {
        final soll = modell.einschwingen(e.danach);
        final ist = kern.rufe('PlanSim.schrittAlle', [
          anlage,
          zustand(l),
          e.zeit
              ? {'art': 'zeit', 'k': an.indexOf(e.name)}
              : {'art': 'eingang', 'liste': 'bet', 'i': bet.indexOf(e.name)},
        ]) as Map;
        expect(ist['fehler'], isNull);
        expect(ist['zuGross'], isFalse);
        expect(
          ist['schwingen'] != null,
          soll.schwingt,
          reason: '$name: ${e.name} in $l',
        );
        if (soll.schwingt) schwingt++;
        warte.addAll(soll.ruhe.where(gesehen.add));
      }
    }
    return schwingt;
  }

  for (final MapEntry(key: name, value: s) in _lehrbuch.entries) {
    test('$name: ${name == _blinker ? 'schwingt' : 'schwingt nie'}', () {
      expect(vergleiche(name, s), name == _blinker ? isPositive : 0);
    });
  }

  test('zufällige Schaltungen: Jedes Schwingen in irgendeiner Reihenfolge '
      'findet der Kern, und keines, das es nicht gibt', () {
    final zufall = Random(52);
    var schwingende = 0;
    for (var n = 0; n < 250; n++) {
      final anzahl = 3 + n % 2;
      final namen = ['S1', 'S2', for (var i = 1; i <= anzahl; i++) 'K$i'];
      String kontakt() =>
          '${zufall.nextBool() ? '!' : ''}${namen[zufall.nextInt(namen.length)]}';
      final zeilen = [
        for (var i = 1; i <= anzahl; i++)
          'K$i = ${[
            for (var w = 0; w <= zufall.nextInt(2); w++) [for (var k = 0; k <= zufall.nextInt(3); k++) kontakt()].join(' & '),
          ].join(' | ')}',
      ];
      if (vergleiche(zeilen.join('; '), Relaisschaltung(zeilen)) > 0) {
        schwingende++;
      }
    }
    expect(schwingende, greaterThan(30));
  });
}
