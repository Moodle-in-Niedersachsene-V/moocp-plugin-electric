import 'dart:convert';

import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';
import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

/// Die Steuerung der Simulation (`editor/sim-steuerung.js`) ohne DOM, mit einer
/// Uhr und einem Takt, die der Test von Hand weiterstellt. Der Zustand lebt in
/// der Engine; die Hilfen dort sprechen die Betriebsmittel mit ihrem Namen an.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
    js.ausfuehren('''
globalThis.uhr = 0;
globalThis.taktFunktion = null;
globalThis.taktGestartet = 0;
globalThis.taktGestoppt = 0;
globalThis.meldungen = [];
globalThis.anlage = null;
globalThis.st = null;
globalThis.bm = function (name) {
  return anlage.betriebsmittel.find(function (b) { return (b.kennzeichen || b.anonymId) === name; });
};
globalThis.setzeEin = function (name) { const b = bm(name); return st.setze(b.liste, b.platz, 1); };
globalThis.setzeAus = function (name) { const b = bm(name); return st.setze(b.liste, b.platz, 0); };
globalThis.kippe = function (name) { const b = bm(name); return st.kippe(b.liste, b.platz); };
globalThis.stelle = function (ms) { uhr = ms; taktFunktion(); return true; };
globalThis.eintrag = function (name) {
  return st.anzeige().betriebsmittel.find(function (b) { return b.name === name; });
};
globalThis.an = function (name) { return eintrag(name).angezogen; };
globalThis.rest = function (name) { return st.anzeige().restzeiten[bm(name).platz]; };
globalThis.restzeiten = function () { return st.anzeige().restzeiten; };
globalThis.schaltung = function (name) { return eintrag(name).motor.schaltung; };
globalThis.neu = function (aufgabe, plan, optionen) {
  uhr = 0; taktFunktion = null; taktGestartet = 0; taktGestoppt = 0; meldungen = [];
  anlage = PlanSim.uebersetze(aufgabe, plan);
  const o = {
    jetzt: function () { return uhr; },
    takt: {
      starte: function (f, ms) { taktFunktion = f; taktGestartet += 1; return ms; },
      stoppe: function (kennung) { taktGestoppt += 1; },
    },
    beiAenderung: function (art) { meldungen.push(art); },
  };
  Object.keys(optionen || {}).forEach(function (k) { o[k] = optionen[k]; });
  st = new SimSteuerung(anlage, o);
  return true;
};
''');
  });
  tearDownAll(() => js.freigeben());

  /// Startet eine Steuerung für [plan]; [zeiten] setzt `zeit` an Bauteilen
  /// (Kennung → Sekunden).
  void starte(
    Map<String, Object?> plan, {
    Map<String, num> zeiten = const {},
    Object? aufgabe,
  }) {
    final kopie = (jsonDecode(jsonEncode(plan)) as Map).cast<String, Object?>();
    for (final b in (kopie['bauteile'] as List).cast<Map>()) {
      final z = zeiten[b['id']];
      if (z != null) b['zeit'] = z;
    }
    js.rufe('neu', [aufgabe, kopie]);
  }

  bool an(String name) => js.rufe('an', [name]) == true;
  double? rest(String name) => (js.rufe('rest', [name]) as num?)?.toDouble();
  Map<String, Object?> restzeiten() =>
      (js.rufe('restzeiten') as Map).cast<String, Object?>();
  void stelle(int ms) => js.rufe('stelle', [ms]);
  void setzeUhr(int ms) => js.ausfuehren('uhr = $ms;');
  Object? meldungen() => js.rufe('(function () { return meldungen; })');

  group('Frist und Restzeit', () {
    test('die Frist ist Jetzt plus Zeit, ein früher Takt tut nichts', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      setzeUhr(1000);
      expect(js.rufe('kippe', ['S1']), isNull);
      expect(an('K1'), isFalse);
      expect(rest('K1'), 3.0);

      stelle(3999);
      expect(an('K1'), isFalse);
      expect(rest('K1'), closeTo(0.001, 1e-9));

      stelle(4000);
      expect(an('K1'), isTrue);
      expect(restzeiten(), isEmpty);
    });

    test('die Restzeit zählt mit der Uhr herunter und bleibt nie negativ', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 4});
      js.rufe('kippe', ['S1']);
      stelle(1500);
      expect(rest('K1'), 2.5);
      stelle(3900);
      expect(rest('K1'), closeTo(0.1, 1e-9));
    });

    test(
      'ein Takt ohne Ablauf meldet nur die Restzeit, nicht einen Schritt',
      () {
        starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
        js.rufe('kippe', ['S1']);
        js.ausfuehren('meldungen = [];');
        stelle(1000);
        stelle(2000);
        expect(meldungen(), ['takt', 'takt']);
        stelle(3000);
        expect(meldungen(), ['takt', 'takt', 'schritt']);
      },
    );

    test('ohne ausstehenden Ablauf meldet der Takt nichts', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      stelle(5000);
      expect(meldungen(), isEmpty);
    });

    test('ohne Zeit im Plan gilt die Standardzeit und wird gemeldet', () {
      starte(zeitrelais('anzug').plan);
      js.rufe('kippe', ['S1']);
      expect(rest('K1'), 5.0);
      expect(js.rufe('(function () { return st.anzeige().ohneZeit; })'), [0]);
      stelle(4999);
      expect(an('K1'), isFalse);
      stelle(5000);
      expect(an('K1'), isTrue);
    });

    test('die Zeit der Aufgabe gilt, wenn der Plan keine nennt', () {
      starte(
        zeitrelais('anzug').plan,
        aufgabe: {
          'betriebsmittel': [
            {'kennzeichen': 'S1', 'art': 'schalter'},
            {'kennzeichen': 'K1', 'art': 'zeitrelais_anzug', 'zeit': 2},
            {'kennzeichen': 'P1', 'art': 'leuchte'},
          ],
        },
      );
      js.rufe('kippe', ['S1']);
      expect(rest('K1'), 2.0);
    });
  });

  test('eine Bedienung gilt zu dem Zeitpunkt, bis zu dem vorher alles '
      'Fällige lief, auch wenn die Uhr dabei weiterläuft', () {
    final plan = zeitrelais('anzug').plan;
    (plan['bauteile'] as List).cast<Map<String, Object?>>().firstWhere(
      (b) => b['id'] == 'A',
    )['zeit'] = 3;
    starte(plan);
    // Jeder Blick auf die Uhr findet sie 1 ms weiter.
    js.ausfuehren('''
var vorgerueckt = 1000, schritt = 1;
st = new SimSteuerung(anlage, {
  jetzt: function () { const t = vorgerueckt; vorgerueckt += schritt; return t; }, takt: null,
});
vorgerueckt = 2000;
kippe('S1');
schritt = 0;
vorgerueckt = 3001;
''');
    // Der Druck gilt zur Laufzeit 999; bei 2000 fehlen noch 1999 ms.
    expect(rest('K1'), 1.999);
  });

  group('Verwerfen', () {
    test('ein Ablauf, der nicht mehr aussteht, verfällt', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      setzeUhr(0);
      js.rufe('kippe', ['S1']);
      expect(restzeiten(), isNotEmpty);

      setzeUhr(2000);
      js.rufe('kippe', ['S1']);
      expect(restzeiten(), isEmpty);

      stelle(10000);
      expect(an('K1'), isFalse);
    });

    test('ein neues Einschalten beginnt die Zeit von vorn', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      js.rufe('kippe', ['S1']);
      setzeUhr(2000);
      js.rufe('kippe', ['S1']);
      js.rufe('kippe', ['S1']);
      expect(rest('K1'), 3.0);
      stelle(4999);
      expect(an('K1'), isFalse);
      stelle(5000);
      expect(an('K1'), isTrue);
    });

    test('abfallverzögert: Die Frist beginnt beim Abschalten', () {
      starte(zeitrelais('abfall').plan, zeiten: {'A': 2});
      js.rufe('kippe', ['S1']);
      expect(an('K1'), isTrue);
      expect(restzeiten(), isEmpty);

      setzeUhr(1000);
      js.rufe('kippe', ['S1']);
      expect(an('K1'), isTrue);
      expect(rest('K1'), 2.0);
      stelle(2999);
      expect(an('K1'), isTrue);
      stelle(3000);
      expect(an('K1'), isFalse);
    });

    test('abfallverzögert: Erneutes Einschalten vor Ablauf verwirft ihn', () {
      starte(zeitrelais('abfall').plan, zeiten: {'A': 2});
      js.rufe('kippe', ['S1']);
      js.rufe('kippe', ['S1']);
      expect(restzeiten(), isNotEmpty);
      setzeUhr(500);
      js.rufe('kippe', ['S1']);
      expect(restzeiten(), isEmpty);
      stelle(9000);
      expect(an('K1'), isTrue);
    });
  });

  group('mehrere Relais', () {
    /// K1 und K2 liegen hinter demselben Schalter S1, jedes mit eigener Zeit.
    PlanSkizze zwei() => PlanSkizze()
      ..alleSchienen()
      ..bauteil('W', 'schalter_s', 'S1')
      ..bauteil('A1', 'spule_anzug', 'K1')
      ..bauteil('A2', 'spule_anzug', 'K2')
      ..kette(['L1', 'W.o'])
      ..kette(['W.u', 'A1.o'])
      ..kette(['A1.u', 'N'])
      ..kette(['W.u', 'A2.o'])
      ..kette(['A2.u', 'N']);

    test('jedes läuft zu seiner Zeit ab, das kürzere zuerst', () {
      starte(zwei().plan, zeiten: {'A1': 5, 'A2': 3});
      js.rufe('kippe', ['S1']);
      expect(rest('K1'), 5.0);
      expect(rest('K2'), 3.0);

      stelle(3000);
      expect(an('K2'), isTrue);
      expect(an('K1'), isFalse);
      expect(rest('K1'), 2.0);

      stelle(5000);
      expect(an('K1'), isTrue);
      expect(restzeiten(), isEmpty);
    });

    test('ein später Takt führt beide Abläufe aus', () {
      starte(zwei().plan, zeiten: {'A1': 5, 'A2': 3});
      js.rufe('kippe', ['S1']);
      stelle(60000);
      expect(an('K1'), isTrue);
      expect(an('K2'), isTrue);
    });

    test('die Zeit eines Folgerelais läuft ab dem Ablauf des ersten', () {
      // K2 wird von einem Schließer von K1 eingeschaltet: Er schließt nach
      // 2 s, K2 braucht 3 s. Kommt der Takt erst bei 2,5 s, endet K2 bei 5 s.
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('W', 'schalter_s', 'S1')
        ..bauteil('A1', 'spule_anzug', 'K1')
        ..bauteil('K', 'schliesser', 'K1')
        ..bauteil('A2', 'spule_anzug', 'K2')
        ..kette(['L1', 'W.o'])
        ..kette(['W.u', 'A1.o'])
        ..kette(['A1.u', 'N'])
        ..kette(['L1', 'K.o'])
        ..kette(['K.u', 'A2.o'])
        ..kette(['A2.u', 'N']);
      starte(s.plan, zeiten: {'A1': 2, 'A2': 3});
      js.rufe('kippe', ['S1']);
      stelle(2500);
      expect(an('K1'), isTrue);
      expect(an('K2'), isFalse);
      expect(rest('K2'), 2.5);
      stelle(4999);
      expect(an('K2'), isFalse);
      stelle(5000);
      expect(an('K2'), isTrue);
    });
  });

  group('Stern-Dreieck', () {
    test('schaltet nach der Zeit von Stern auf Dreieck um', () {
      starte(sternDreieck().plan, zeiten: {'A4': 5});
      js.rufe('kippe', ['S1']);
      expect(an('Q1'), isTrue);
      expect(an('Q2'), isTrue);
      expect(an('Q3'), isFalse);
      expect(js.rufe('schaltung', ['M1']), 'stern');
      expect(rest('K4'), 5.0);

      stelle(4900);
      expect(js.rufe('schaltung', ['M1']), 'stern');
      expect(rest('K4'), closeTo(0.1, 1e-9));

      stelle(5000);
      expect(an('Q1'), isTrue);
      expect(an('Q2'), isFalse);
      expect(an('Q3'), isTrue);
      expect(js.rufe('schaltung', ['M1']), 'dreieck');
      expect(restzeiten(), isEmpty);
      expect(
        js.rufe('(function () { return st.anzeige().ks; })'),
        isFalse,
        reason: 'Die verriegelte Schaltung hat keinen Kurzschluss',
      );
    });

    test('Ausschalten vor Ablauf bleibt in Stern und verwirft die Zeit', () {
      starte(sternDreieck().plan, zeiten: {'A4': 5});
      js.rufe('kippe', ['S1']);
      setzeUhr(2000);
      js.rufe('kippe', ['S1']);
      expect(an('Q1'), isFalse);
      expect(restzeiten(), isEmpty);
      stelle(9000);
      expect(an('Q3'), isFalse);
    });
  });

  group('Bedienung', () {
    test('setze stellt nur, wenn sich etwas ändert', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      js.ausfuehren('meldungen = [];');
      expect(js.rufe('setzeEin', ['S1']), isNull);
      expect(js.rufe('setzeEin', ['S1']), isNull);
      expect(meldungen(), ['schritt']);
      expect(js.rufe('setzeAus', ['S1']), isNull);
      expect(meldungen(), ['schritt', 'schritt']);
    });

    test('ein unzulässiger Schritt gibt den Fehler zurück', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      final r = js.rufe('(function () { return st.kippe("bet", 99); })') as Map;
      expect(r['fehler'], isA<String>());
    });

    test('zuruecksetze schaltet neu ein und verwirft die Fristen', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      js.rufe('kippe', ['S1']);
      expect(restzeiten(), isNotEmpty);
      expect(js.rufe('(function () { return st.zuruecksetze(); })'), isNull);
      expect(restzeiten(), isEmpty);
      expect(
        js.rufe('(function () { return eintrag("S1").betaetigt; })'),
        false,
      );
      stelle(9000);
      expect(an('K1'), isFalse);
    });

    test('eine schwingende Schaltung steht, bis sie zurückgesetzt wird', () {
      starte(
        beispielLoesung('selbsthaltung', 'flattert'),
        aufgabe: beispielAufgabe('selbsthaltung'),
      );
      expect(js.rufe('(function () { return st.schwingt(); })'), false);
      expect(js.rufe('setzeEin', ['S1']), isNull);
      expect(js.rufe('(function () { return st.schwingt(); })'), true);
      final r = js.rufe('setzeAus', ['S1']) as Map;
      expect(r['fehler'], contains('schwingt'));
      stelle(60000);
      expect(js.rufe('(function () { return st.zuruecksetze(); })'), isNull);
      expect(js.rufe('(function () { return st.schwingt(); })'), false);
    });
  });

  group('Der letzte Schritt lässt die Anlage stehen', () {
    Object? sagt(String methode) =>
        js.rufe('(function () { return st.$methode(); })');

    test('hängt das Schwingen an der Reihenfolge, nennt sie, an welcher', () {
      starte(
        Relaisschaltung(['K1 = S1 & (K2 | !K1 & !K2)', 'K2 = S1 & (K1 | K2)'])
            .plan,
      );
      js.rufe('setzeEin', ['S1']);
      expect(sagt('schwingt'), isTrue);
      expect(sagt('schwingtImmer'), isFalse);
      expect(sagt('schwingendeNamen'), ['K1']);
      expect(sagt('schwingBedingungen'), [
        'K1 jedes Mal abfällt, bevor K2 anzieht',
      ]);
      js.rufe('(function () { return st.zuruecksetze(); })');
      expect(sagt('schwingt'), isFalse);
      expect(sagt('schwingBedingungen'), isEmpty);
    });

    test('ein zu großer Schritt hält sie an, bis sie zurückgesetzt wird', () {
      starte(
        Relaisschaltung([
          for (var i = 1; i <= 6; i++) ...[
            'A$i = S1 & !B$i',
            'B$i = S1 & !A$i',
          ],
        ]).plan,
      );
      js.rufe('setzeEin', ['S1']);
      expect(sagt('zuGross'), isTrue);
      expect(sagt('schwingt'), isFalse);
      expect((js.rufe('setzeAus', ['S1']) as Map)['fehler'], isNotEmpty);
      js.rufe('(function () { return st.zuruecksetze(); })');
      expect(sagt('zuGross'), isFalse);
    });
  });

  group('Wettlauf', () {
    Object? wettlauf() =>
        js.rufe('(function () { return st.wettlauf(); })', const []);

    /// S1 und S2 (zwei Taster) legen je ein Relais über den Öffner des anderen
    /// an; S0 gibt sie frei.
    PlanSkizze zweiGesperrte() {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('W0', 'schalter_s', 'S0')
        ..kette(['L1', 'W0.o']);
      for (final (t, k, anderes) in [('S1', 'K1', 'K2'), ('S2', 'K2', 'K1')]) {
        s
          ..bauteil('W$t', 'taster_s', t)
          ..bauteil('V$t', 'oeffner', anderes)
          ..bauteil('A$t', 'spule', k)
          ..kette(['W0.u', 'W$t.o'])
          ..kette(['W$t.u', 'V$t.o'])
          ..kette(['V$t.u', 'A$t.o'])
          ..kette(['A$t.u', 'N']);
      }
      return s;
    }

    test('nimmt den ersten Endstand und nennt die Beteiligten, bis einer von '
        'ihnen wieder schaltet', () {
      starte(zweiGesperrte().plan);
      expect(wettlauf(), isEmpty);
      for (final t in ['S1', 'S2', 'S0']) {
        js.rufe('setzeEin', [t]);
      }
      expect((an('K1'), an('K2')), (true, false));
      expect(wettlauf(), ['K1', 'K2']);
      js.rufe('setzeAus', ['S2']);
      expect(wettlauf(), ['K1', 'K2']);
      js.rufe('setzeAus', ['S1']);
      expect(wettlauf(), isEmpty);
    });

    test('nennt ein Betriebsmittel ohne Kennzeichen nach seinem Platz', () {
      final s = Relaisschaltung(['K1 = S1 & !K2', 'K2 = S1 & !K1']).skizze
        ..bauteil('W', 'schalter_s', 'S1')
        ..bauteil('O', 'oeffner', 'K1')
        ..bauteil('A', 'spule')
        ..kette(['L1', 'W.o'])
        ..kette(['W.u', 'O.o'])
        ..kette(['O.u', 'A.o'])
        ..kette(['A.u', 'N']);
      starte(s.plan);
      js.rufe('setzeEin', ['S1']);
      expect(wettlauf(), ['K1', 'K2', startsWith('Schütz in Strompfad ')]);
    });

    test('Zurücksetzen löscht die Meldung', () {
      starte(zweiGesperrte().plan);
      for (final t in ['S1', 'S2', 'S0']) {
        js.rufe('setzeEin', [t]);
      }
      js.rufe('(function () { return st.zuruecksetze(); })');
      expect(wettlauf(), isEmpty);
    });
  });

  group('Ende', () {
    test('der Takt läuft beim Erzeugen an und hört bei stoppe auf', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      expect(js.rufe('(function () { return taktGestartet; })'), 1);
      expect(js.rufe('(function () { return taktGestoppt; })'), 0);
      js.ausfuehren('st.stoppe(); st.stoppe();');
      expect(js.rufe('(function () { return taktGestoppt; })'), 1);
    });

    test('stoppe verwirft alle Fristen, danach tut nichts mehr etwas', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      js.rufe('kippe', ['S1']);
      expect(restzeiten(), isNotEmpty);
      js.ausfuehren('st.stoppe();');
      expect(restzeiten(), isEmpty);
      js.ausfuehren('meldungen = [];');
      stelle(60000);
      expect(an('K1'), isFalse);
      expect(meldungen(), isEmpty);
      final r = js.rufe('kippe', ['S1']) as Map;
      expect(r['fehler'], isA<String>());
      final z = js.rufe('(function () { return st.zuruecksetze(); })') as Map;
      expect(z['fehler'], isA<String>());
    });

    test('zwei Steuerungen haben zwei unabhängige Uhren', () {
      starte(zeitrelais('anzug').plan, zeiten: {'A': 3});
      js.ausfuehren('''
globalThis.zweite = new SimSteuerung(anlage, { jetzt: function () { return 100000; }, takt: null });
const b = bm('S1');
zweite.setze(b.liste, b.platz, 1);
''');
      js.rufe('kippe', ['S1']);
      expect(rest('K1'), 3.0);
      expect(
        js.rufe(
          '(function () { return zweite.anzeige().restzeiten[bm("K1").platz]; })',
        ),
        3.0,
      );
      stelle(3000);
      expect(an('K1'), isTrue);
      expect(
        js.rufe(
          '(function () { return zweite.anzeige().betriebsmittel.find(function (b) { return b.name === "K1"; }).angezogen; })',
        ),
        false,
      );
    });

    test('eine Anlage mit Fehlern startet nicht', () {
      expect(
        () => js.ausfuehren(
          'new SimSteuerung({ fehler: ["Ein Fehler."] }, { takt: null });',
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
  group('Anzeige beim Schwingen (9)', () {
    test('zu jedem ausstehenden Zeitrelais gibt es eine Restzeit', () {
      // K1 speist sich über seinen Öffner und schwingt; K2 läuft nebenher.
      final s = selbstOeffner()
        ..bauteil('A', 'spule_anzug', 'K2')
        ..kette(['L1', 'A.o'])
        ..kette(['A.u', 'N']);
      starte(s.plan, zeiten: {'A': 3});
      expect(js.rufe('(function () { return st.schwingt(); })'), true);
      final a = js.rufe('(function () { return st.anzeige(); })') as Map;
      final rest = (a['restzeiten'] as Map);
      for (final e in (a['ereignisse'] as List).cast<Map>()) {
        expect(
          rest[e['k'].toString()],
          isA<num>(),
          reason: 'Ohne Restzeit liefe der Zähler als „NaN“ im Bild.',
        );
      }
    });
  });

  group('Ursache des Kurzschlusses (10)', () {
    PlanSkizze zweiSicherungen() => kurzschlussHinterSicherung()
      ..bauteil('G', 'sicherung1', 'F2')
      ..bauteil('P', 'leuchte', 'P1')
      ..kette(['L1', 'G.o1'])
      ..kette(['G.u1', 'P.o'])
      ..kette(['P.u', 'N']);

    List<Object?> ausloeser() =>
        (js.rufe('(function () { return st.anzeige().kurzschlussAusloeser; })')
            as List);

    test('der Kurzschluss nennt das Schutzorgan, das er ausgelöst hat', () {
      starte(zweiSicherungen().plan);
      expect(ausloeser(), isEmpty);
      js.rufe('kippe', ['S1']);
      expect(ausloeser(), ['F1']);
    });

    test('ein von Hand ausgelöstes Schutzorgan kommt nicht dazu', () {
      starte(zweiSicherungen().plan);
      js.rufe('kippe', ['S1']);
      js.rufe('kippe', ['S1']);
      js.rufe('kippe', ['F2']);
      expect(ausloeser(), ['F1']);
    });

    test('eines, das schon vorher ausgelöst war, gehört nicht zur Ursache', () {
      starte(zweiSicherungen().plan);
      js.rufe('kippe', ['F2']);
      js.rufe('kippe', ['S1']);
      expect(ausloeser(), ['F1']);
    });

    test('die Ursache endet mit dem Zurücksetzen des Schutzorgans', () {
      starte(zweiSicherungen().plan);
      js.rufe('kippe', ['S1']);
      js.rufe('kippe', ['S1']);
      js.rufe('kippe', ['F2']);
      js.rufe('kippe', ['F1']);
      expect(ausloeser(), isEmpty);
    });

    test('die Knoten des Kurzschlusses bleiben erhalten, solange die Ursache '
        'genannt wird', () {
      starte(zweiSicherungen().plan);
      expect(
        js.rufe('(function () { return st.anzeige().kurzschlussNetze; })'),
        isEmpty,
      );
      js.rufe('kippe', ['S1']);
      final netze = js.rufe(
        '(function () { return st.anzeige().kurzschlussNetze; })',
      ) as List;
      expect(
        netze.where((n) => (n as List).length >= 2),
        isNotEmpty,
        reason:
            'Der Weg des Kurzschlusses lässt sich nach dem Auslösen noch '
            'zeigen.',
      );
      js.rufe('kippe', ['S1']);
      js.rufe('kippe', ['F1']);
      expect(
        js.rufe('(function () { return st.anzeige().kurzschlussNetze; })'),
        isEmpty,
      );
    });

    test('Zurücksetzen der Anlage löscht sie', () {
      starte(zweiSicherungen().plan);
      js.rufe('kippe', ['S1']);
      js.rufe('(function () { return st.zuruecksetze(); })');
      expect(ausloeser(), isEmpty);
    });
  });
}
