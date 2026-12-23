import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

/// Drei Testattrappen für Bauteile mit Innenleben, die nicht sofort zur Ruhe
/// kommen. Alle haben nur die Versorgungsklemmen `l` und `n`.
///
///  - `zaehler`: rechnet zehn Durchläufe (`stabil: false`) und ändert dabei
///    seinen Schlüssel, dann ist er fertig.
///  - `haengt`: meldet immer `stabil: false`, ändert den Schlüssel aber nie.
///  - `endlos`: meldet immer `stabil: false` und zählt ohne Ende hoch.
const _attrappen = r'''
['zaehler', 'haengt', 'endlos'].forEach(function (name) {
  PlanBibliothek.ergaenze('test_' + name, {
    gruppe: 'Sonstiges',
    name: 'Testattrappe ' + name,
    rolle: 'inneres',
    anschluesse: [ { key: 'l', x: 0, y: 0 }, { key: 'n', x: 20, y: 0 } ],
    inneres: name,
    versorgung: { leiter: 'l', neutral: 'n' },
    eingaenge: [],
    ausgaenge: [],
  });
});
function anmelden(name, schritt, schluessel) {
  PlanSim.registriereInneres(name, {
    erzeuge: function (daten) { return { fehler: [], zustand: { n: 0 } }; },
    schritt: schritt,
    schluessel: schluessel,
    ereignisse: function (zustand) { return []; },
  });
}
anmelden('zaehler', function (zustand, ein) {
  if (zustand.n < 10) zustand.n += 1;
  return { zustand: zustand, aus: [], stabil: zustand.n >= 10 };
}, function (zustand) { return zustand.n; });
anmelden('haengt', function (zustand, ein) {
  return { zustand: zustand, aus: [], stabil: false };
}, function (zustand) { return 'immer gleich'; });
anmelden('endlos', function (zustand, ein) {
  zustand.n += 1;
  return { zustand: zustand, aus: [], stabil: false };
}, function (zustand) { return zustand.n; });
''';

/// Ein Zähler aus vier Relais `K1` bis `K4` (Bit 0 bis 3), der bei gedrücktem
/// Taster `S1` in jedem Durchlauf um eins hochzählt und bei 15 stehen bleibt.
/// Das ist ein Relaisring, der erst nach 15 Durchläufen zur Ruhe kommt, mehr
/// als `2 * 5 + 4` für fünf Betriebsmittel. Die Spule von Bit b liegt hinter
/// einem Zweig je Zählerstand, der das Bit im nächsten Stand setzt. [kode]
/// sagt, welche Relais bei einem Stand angezogen sind.
PlanSkizze relaiszaehler(int Function(int stand) kode) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('T', 'taster_s', 'S1')
    ..kette(['L1', 'T.o']);
  for (var b = 0; b < 4; b++) {
    s.bauteil('A$b', 'spule', 'K${b + 1}');
    s.kette(['A$b.u', 'N']);
  }
  for (var b = 0; b < 4; b++) {
    for (var stand = 0; stand < 16; stand++) {
      final naechster = stand < 15 ? stand + 1 : 15;
      if ((kode(naechster) >> b) & 1 == 0) continue;
      var vorher = 'T.u';
      for (var j = 0; j < 4; j++) {
        final id = 'C${b}_${stand}_$j';
        final gesetzt = (kode(stand) >> j) & 1 == 1;
        s.bauteil(id, gesetzt ? 'schliesser' : 'oeffner', 'K${j + 1}');
        s.draht(vorher, '$id.o');
        vorher = '$id.u';
      }
      s.draht(vorher, 'A$b.o');
    }
  }
  return s;
}

/// Der Gray-Kode: Von einem Stand zum nächsten schaltet genau ein Relais.
int einRelaisJeSchritt(int stand) => stand ^ (stand >> 1);

PlanSkizze mitAttrappe(String name) => PlanSkizze()
  ..alleSchienen()
  ..bauteil('K', 'test_$name', 'K9')
  ..kette(['L1', 'K.l'])
  ..kette(['N', 'K.n']);

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden(zusatz: _attrappen));
  tearDownAll(() => kern.freigeben());

  Lauf lauf(PlanSkizze s, {Set<String> betaetigt = const {}}) =>
      kern.einschalten(kern.uebersetze(null, s.plan), betaetigt: betaetigt);

  group('Schwingen wird genau erkannt', () {
    test('ein Relaisring mit mehr Durchläufen als 2n + 4 kommt zur Ruhe', () {
      final l = lauf(relaiszaehler(einRelaisJeSchritt), betaetigt: {'S1'});
      expect(l.stabil, isTrue);
      expect(l.schwingend, isEmpty);
      expect(l.durchlaeufe, 15);
      expect(l.angezogen('K4'), isTrue, reason: 'der letzte Stand');
      for (final k in ['K1', 'K2', 'K3']) {
        expect(l.angezogen(k), isFalse, reason: k);
      }
    });

    test('müssen dafür mehrere Relais im selben Augenblick schalten, kann er '
        'schwingen', () {
      // Von Stand 1 (nur K1) zu Stand 2 (nur K2) fällt K1 ab, während K2
      // anzieht. Fällt K1 jedes Mal zuerst ab, ist K2 noch nicht angezogen:
      // Es ist wieder Stand 0, und K1 zieht von Neuem an.
      final l = lauf(relaiszaehler((stand) => stand), betaetigt: {'S1'});
      expect(l.stabil, isFalse);
      expect(l.schwingend, containsAll(['K1', 'K2']));
    });

    test(
      'ein Relais über seinen Öffner schwingt: der Zustand kehrt wieder',
      () {
        final s = PlanSkizze()
          ..alleSchienen()
          ..bauteil('KO', 'oeffner', 'K1')
          ..bauteil('KS', 'spule', 'K1')
          ..kette(['L1', 'KO.o'])
          ..kette(['KO.u', 'KS.o'])
          ..kette(['KS.u', 'N']);
        final l = lauf(s);
        expect(l.stabil, isFalse);
        expect(l.schwingend, ['K1']);
        expect(l.durchlaeufe, 2);
      },
    );

    test('schwingend nennt nur, was im Kreis schaltet, sortiert', () {
      // K2 zieht einmal an (über den Taster-Schließer), danach schwingt K1
      // über seinen Öffner; K2 gehört nicht zum Kreis.
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('KO', 'oeffner', 'K1')
        ..bauteil('KS', 'spule', 'K1')
        ..bauteil('KT', 'schliesser', 'K2')
        ..bauteil('K2S', 'spule', 'K2')
        ..bauteil('A', 'spule', 'K3')
        ..bauteil('AS', 'schliesser', 'K1')
        ..kette(['L1', 'KO.o'])
        ..kette(['KO.u', 'KS.o'])
        ..kette(['KS.u', 'N'])
        ..kette(['L1', 'K2S.o'])
        ..kette(['K2S.u', 'N'])
        ..kette(['L1', 'AS.o'])
        ..kette(['AS.u', 'A.o'])
        ..kette(['A.u', 'N']);
      final l = lauf(s);
      expect(l.stabil, isFalse);
      expect(l.schwingend, ['K1', 'K3']);
    });
  });

  group('Bauteile mit Innenleben', () {
    test('zehn Durchläufe mit sich änderndem Schlüssel, dann Ruhe: stabil', () {
      final l = lauf(mitAttrappe('zaehler'));
      expect(l.stabil, isTrue);
      expect(l.durchlaeufe, 10);
      expect(l.schwingend, isEmpty);
    });

    test('stabil: false ohne neuen Schlüssel ist Schwingen, mit dem Namen', () {
      final l = lauf(mitAttrappe('haengt'));
      expect(l.stabil, isFalse);
      expect(l.schwingend, ['K9']);
      expect(l.durchlaeufe, 1);
    });

    test('ein Schlüssel, der sich nie wiederholt, trifft die Obergrenze', () {
      final l = lauf(mitAttrappe('endlos'));
      expect(l.stabil, isFalse);
      expect(l.schwingend, ['K9']);
      expect(l.durchlaeufe, 10000);
    });
  });
}
