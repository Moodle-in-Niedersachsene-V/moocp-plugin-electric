import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';
import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

typedef _Karte = Map<String, Object?>;

/// Das Ansichtsmodell der Rückmeldung (`editor/rueckmeldung.js`) auf den Beispiellösungen und die Prüfung in
/// Scheiben (`editor/pruefung.js`), beide ohne DOM.
void main() {
  late PlanEditorZugriff js;
  final aufgabe = beispielAufgabe('selbsthaltung');

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
    js.ausfuehren('''
function ansicht(a, p) { return PlanRueckmeldung.anzeige(PlanPruef.bericht(a, p)); }
function ansichtMitPlan(a, p) { return PlanRueckmeldung.anzeige(PlanPruef.bericht(a, p), p); }
function formen(a, p) { return PlanRueckmeldung.formAnzeige(PlanPruef.formregeln(a, p)); }
// Eine Uhr, die bei jeder Frage eine Millisekunde weiterläuft: Eine Scheibe von n ms erweitert etwa n Zustände.
function scheiben(a, p, abbrechenNach) {
  var uhr = 0, aufrufe = [], fertige = [];
  var lauf = PlanPruefung.starte(PlanPruefung.bewertung(a, p), {
    jetzt: function () { return uhr++; },
    plane: function (fn) { aufrufe.push(fn); return function () { aufrufe = aufrufe.filter(function (x) { return x !== fn; }); }; },
    beiFertig: function (b) { fertige.push(b); },
    erstMs: 5, scheibeMs: 5
  });
  var scheibenZahl = 1, sofort = lauf.fertig;
  while (aufrufe.length > 0) {
    if (abbrechenNach !== null && scheibenZahl > abbrechenNach) { lauf.bricheAb(); break; }
    var fn = aufrufe.shift();
    scheibenZahl++;
    fn();
  }
  return { sofort: sofort, scheiben: scheibenZahl, fertig: lauf.fertig, abgebrochen: lauf.abgebrochen, anzahl: fertige.length, bericht: fertige[0] || lauf.bericht };
}
''');
  });
  tearDownAll(() => js.freigeben());

  _Karte ansicht(Object? a, String beispiel, String name) =>
      (js.rufe('ansicht', [a, beispielLoesung(beispiel, name)]) as Map).cast();

  List<_Karte> zeilen(_Karte an) => [
    for (final g in (an['gruppen'] as List).cast<Map>())
      for (final z in (g['zeilen'] as List).cast<Map>())
        z.cast<String, Object?>(),
  ];

  List<_Karte> nichtOk(_Karte an) => [
    for (final z in zeilen(an))
      if (z['art'] != 'ok') z,
  ];

  group('Ansichtsmodell eines Berichts', () {
    test('die Musterlösung erfüllt alles, in Gruppen nach Kategorie', () {
      final an = ansicht(aufgabe, 'selbsthaltung', 'muster');
      expect(an['gueltig'], isTrue);
      expect(an['summe'], 'Punkte: 24 von 24');
      expect(nichtOk(an), isEmpty);
      expect(an['hinweise'], isEmpty);
      expect(
        [for (final g in (an['gruppen'] as List).cast<Map>()) g['titel']],
        ['Funktion', 'Sicherheit', 'Absicherung', 'Kennzeichen', 'Anschlüsse'],
      );
      // Die erfüllte Zeile ohne Punkte („laeuft“) und die eingebaute „stabil“ sind nicht zu sehen.
      expect(zeilen(an).map((z) => z['id']), isNot(contains('laeuft')));
      expect(zeilen(an).map((z) => z['id']), isNot(contains('stabil')));
    });

    test('ein Verhaltensfehler zeigt das Gegenbeispiel als Schritte', () {
      final an = ansicht(aufgabe, 'selbsthaltung', 'ohne-selbsthaltung');
      expect(an['summe'], 'Punkte: 21 von 24');
      final falsch = nichtOk(an).single;
      expect(falsch['id'], 'selbsthaltung');
      expect(falsch['art'], 'falsch');
      expect(falsch['punkte'], '0/3');
      final bericht = js.rufe('PlanPruef.bericht', [
        aufgabe,
        beispielLoesung('selbsthaltung', 'ohne-selbsthaltung'),
      ]) as Map;
      final zeile = (bericht['ergebnisse'] as List).cast<Map>().singleWhere(
        (r) => r['id'] == 'selbsthaltung',
      );
      expect(falsch['schritte'], zeile['gegenbeispiel']);
      expect((falsch['schritte'] as List).first, startsWith('Einschalten'));
      expect((falsch['schritte'] as List).last, contains('S1 loslassen'));
    });

    test('eine nicht angerechnete Zeile nennt die Zeile, an der es liegt', () {
      final an = ansicht(aufgabe, 'selbsthaltung', 'schuetz-dauernd-erregt');
      final offen = zeilen(an).where((z) => z['art'] == 'offen').toList();
      expect(offen.map((z) => z['id']), [
        'einschalten',
        'selbsthaltung',
        'kein_kurzschluss',
        'form_kennzeichen',
        'form_anschluesse',
      ]);
      final grund = zeilen(an).singleWhere((z) => z['id'] == 'ausschalten');
      for (final z in offen) {
        expect(z['grund'], startsWith('Zählt erst, wenn '));
        expect(z['grundK'], grund['k']);
      }
    });

    test('Formverstöße nennen ihre Bauteile, die es im Plan gibt', () {
      final plan = beispielLoesung('selbsthaltung', 'beschriftung-falsch');
      final ids = {
        for (final b in (plan['bauteile'] as List).cast<Map>()) b['id'],
      };
      final an = ansicht(aufgabe, 'selbsthaltung', 'beschriftung-falsch');
      final kennzeichen = zeilen(
        an,
      ).singleWhere((z) => z['form'] == true && z['id'] == 'form_kennzeichen');
      final anschluesse = zeilen(an)
          .singleWhere((z) => z['id'] == 'form_anschluesse');
      expect(kennzeichen['art'], 'falsch');
      expect(kennzeichen['verstoesse'], hasLength(2));
      expect(anschluesse['verstoesse'], hasLength(2));
      for (final z in [kennzeichen, anschluesse]) {
        for (final v in (z['verstoesse'] as List).cast<Map>()) {
          expect(v['text'], isNotEmpty);
          expect(v['bauteile'], isNotEmpty);
          expect(ids.containsAll(v['bauteile'] as List), isTrue);
        }
      }
      expect(kennzeichen['punkte'], '1/3');
    });

    test('fehlende Betriebsmittel stehen einmal oben, nicht an jeder Zeile und nicht bei den Hinweisen', () {
      final an = ansicht(aufgabe, 'selbsthaltung', 'beschriftung-falsch');
      expect(
        an['fehlt'],
        'Im Plan fehlt: Leuchte P1 (so nennt es die Aufgabe).',
      );
      for (final z in zeilen(an)) {
        expect(z.containsKey('fehlt'), isFalse);
      }
      final meldung = zeilen(an).singleWhere((z) => z['id'] == 'meldung');
      expect(meldung['schritte'], isEmpty);
      expect(an['hinweise'], isEmpty);
      final leer = ansicht(aufgabe, 'selbsthaltung', 'leer');
      expect(leer['fehlt'], startsWith('Im Plan fehlen: '));
      expect(leer['fehlt'], contains(' und '));
      expect(leer['fehlt'], endsWith('(so nennt die Aufgabe sie).'));
      expect(leer['summe'], 'Punkte: 0 von 24');
      expect(ansicht(aufgabe, 'selbsthaltung', 'muster')['fehlt'], isNull);
    });

    test('Kontakte einer noch nicht gezeichneten Spule sind kein Beschriftungsfehler', () {
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      (plan['bauteile'] as List).removeWhere(
        (b) => (b as Map)['typ'] == 'spule',
      );
      final ohne = (js.rufe('ansichtMitPlan', [aufgabe, plan]) as Map)
          .cast<String, Object?>();
      final roh = (js.rufe('ansicht', [aufgabe, plan]) as Map)
          .cast<String, Object?>();
      expect(ohne['fehlt'], contains('Q1'));
      List<Object?> verstoesse(_Karte an) => [
        for (final z in zeilen(an).where((z) => z['form'] == true))
          ...(z['verstoesse'] as List),
      ];
      // Ohne den Plan bleiben die Sätze des Kerns; mit ihm gelten sie als „wartet auf das fehlende Betriebsmittel“.
      expect(verstoesse(roh), isNotEmpty);
      expect(verstoesse(ohne), isEmpty);
      final wartet = zeilen(ohne).where(
        (z) =>
            z['grund'] ==
            'Wartet auf die fehlenden Betriebsmittel (siehe oben).',
      );
      expect(wartet, isNotEmpty);
    });

    test('der leere Plan: Formzeilen, die nichts beurteilen, sagen es', () {
      final an = ansicht(aufgabe, 'selbsthaltung', 'leer');
      final form = zeilen(an).where((z) => z['form'] == true);
      expect(form, hasLength(3));
      for (final z in form) {
        expect(z['art'], 'falsch');
        expect(z['verstoesse'], isEmpty);
        expect(z['grund'], isNotNull);
      }
    });

    test('ein schwingender Plan zeigt nur den Satz und den Ablauf', () {
      final an = ansicht(aufgabe, 'selbsthaltung', 'flattert');
      expect(an['summe'], isNull);
      expect(an['gruppen'], isEmpty);
      final schwingt = (an['schwingt'] as Map).cast<String, Object?>();
      expect(schwingt['text'], contains('schwingt'));
      expect(schwingt['schwingend'], ['Q1']);
      expect(schwingt['schritte'], isNotEmpty);
    });

    test(
      'ein Plan, der sich nicht lesen lässt, bekommt die Sätze des Kerns',
      () {
        final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
        (plan['bauteile'] as List).add((plan['bauteile'] as List).first);
        final bericht = js.rufe('PlanPruef.bericht', [aufgabe, plan]) as Map;
        expect(bericht['gueltig'], isFalse);
        final an = (js.rufe('PlanRueckmeldung.anzeige', [bericht]) as Map)
            .cast<String, Object?>();
        expect(an['gueltig'], isFalse);
        expect(an['fehlerKopf'], 'Die Lösung kann nicht geprüft werden:');
        expect(an['fehler'], bericht['fehler']);
        expect(an['fehler'], isNotEmpty);
        expect(an['summe'], isNull);
        expect(an['gruppen'], isEmpty);
      },
    );

    test('Kategorien ohne eigenen Titel stehen am Ende', () {
      final bericht = {
        'gueltig': true,
        'fehler': [],
        'punkte': 0,
        'hoechstpunkte': 2,
        'schwingt': false,
        'hinweise': [],
        'ergebnisse': [
          {
            'id': 'stabil',
            'text': 's',
            'punkte': 0,
            'erfuellt': true,
            'erreicht': 0,
          },
          for (final k in ['zusatz', 'funktion'])
            {
              'id': k,
              'text': k,
              'punkte': 1,
              'erfuellt': false,
              'erreicht': 0,
              'kategorie': k,
            },
        ],
      };
      final an = (js.rufe('PlanRueckmeldung.anzeige', [bericht]) as Map)
          .cast<String, Object?>();
      expect(
        [for (final g in (an['gruppen'] as List).cast<Map>()) g['titel']],
        ['Funktion', 'Zusatz'],
      );
    });
  });

  group('Ansicht der Formregeln allein (Musterlösung der Lehrkraft)', () {
    _Karte formen(String name) => (js.rufe('formen', [
      aufgabe,
      beispielLoesung('selbsthaltung', name),
    ]) as Map).cast();

    test('die Musterlösung hat keine Verstöße', () {
      final an = formen('muster');
      expect(an['summe'], 'Keine Formverstöße');
      expect(an['gruppen'], hasLength(1));
      expect(
        nichtOk(an).where((z) => (z['verstoesse'] as List).isNotEmpty),
        isEmpty,
      );
    });

    test('Verstöße stehen an ihrer Regel, mit den Bauteilen', () {
      final an = formen('beschriftung-falsch');
      expect(an['summe'], '4 Formverstöße');
      final mitVerstoss = zeilen(an)
          .where((z) => (z['verstoesse'] as List).isNotEmpty);
      expect(mitVerstoss.map((z) => z['id']), ['kennzeichen', 'anschluesse']);
      for (final z in mitVerstoss) {
        expect(z['art'], 'falsch');
        for (final v in (z['verstoesse'] as List).cast<Map>()) {
          expect(v['bauteile'], isNotEmpty);
        }
      }
    });

    test('eine fehlende Sicherung ist ein Verstoß je Verbraucher', () {
      final an = formen('ohne-sicherung');
      expect(an['summe'], '2 Formverstöße');
    });

    test('ein Plan mit Fehlern lässt sich nicht beurteilen', () {
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      (plan['bauteile'] as List).add((plan['bauteile'] as List).first);
      final an = (js.rufe('formen', [aufgabe, plan]) as Map)
          .cast<String, Object?>();
      expect(an['gueltig'], isFalse);
      expect(an['fehlerKopf'], startsWith('Die Musterlösung'));
      expect(an['fehler'], isNotEmpty);
    });
  });

  group('Prüfung in Scheiben', () {
    final sd = beispielAufgabe('stern-dreieck');
    final sdMuster = beispielLoesung('stern-dreieck', 'muster');

    test('rechnet in mehreren Scheiben und liefert den Bericht des Kerns', () {
      final r = (js.rufe('scheiben', [sd, sdMuster, null]) as Map)
          .cast<String, Object?>();
      expect(r['sofort'], isFalse);
      expect(r['scheiben'] as int, greaterThan(2));
      expect(r['fertig'], isTrue);
      expect(r['anzahl'], 1, reason: 'beiFertig genau einmal');
      expect(r['bericht'], js.rufe('PlanPruef.bericht', [sd, sdMuster]));
    });

    test('abgebrochen kommt nie ein Ergebnis', () {
      final r = (js.rufe('scheiben', [sd, sdMuster, 1]) as Map)
          .cast<String, Object?>();
      expect(r['abgebrochen'], isTrue);
      expect(r['fertig'], isFalse);
      expect(r['anzahl'], 0);
      expect(r['bericht'], isNull);
    });

    test('ein kleiner Plan ist in der ersten Scheibe fertig', () {
      final r = (js.rufe('scheiben', [
        aufgabe,
        {'bauteile': [], 'leitungen': []},
        null,
      ]) as Map).cast<String, Object?>();
      expect(r['sofort'], isTrue);
      expect(
        r['anzahl'],
        0,
        reason: 'beiFertig nur, wenn spätere Scheiben nötig waren',
      );
      expect((r['bericht'] as Map)['punkte'], 0);
    });

    test('eine Aufgabe, die sich nicht bewerten lässt, ergibt einen Bericht mit dem Satz', () {
      final r = (js.rufe('scheiben', [
        {'titel': 'ohne alles'},
        {'bauteile': [], 'leitungen': []},
        null,
      ]) as Map).cast<String, Object?>();
      final b = (r['bericht'] as Map).cast<String, Object?>();
      expect(b['gueltig'], isFalse);
      expect(b['fehler'], isNotEmpty);
    });

    test('die Antwort ist der Fingerabdruck als Text', () {
      final plan = beispielLoesung('selbsthaltung', 'muster');
      final abdruck = js.rufe('PlanPruef.fingerabdruck', [plan]) as List;
      expect(js.rufe('PlanPruefung.antwort', [plan]), '[${abdruck.join(',')}]');
      expect(
        () => js.rufe('PlanPruefung.antwort', [5]),
        throwsA(isA<StateError>()),
      );
    });

    test('der Schlüssel ändert sich mit dem Plan, nicht mit der Lage der Beschriftung', () {
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      final alt = js.rufe('PlanPruefung.schluessel', [plan]);
      final bauteil = (plan['bauteile'] as List).cast<Map>().firstWhere(
        (b) => b['bmk'] == 'Q1',
      );
      bauteil['lage'] = {
        'bmk': [9, 9],
      };
      expect(js.rufe('PlanPruefung.schluessel', [plan]), alt);
      bauteil['bmk'] = 'Q9';
      expect(js.rufe('PlanPruefung.schluessel', [plan]), isNot(alt));
      expect(js.rufe('PlanPruefung.schluessel', [5]), startsWith('ungültig'));
    });
  });
}
