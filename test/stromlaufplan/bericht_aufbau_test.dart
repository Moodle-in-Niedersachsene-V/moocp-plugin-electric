import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/domain/bericht.dart';
import 'package:test/test.dart';

import '../support/plan_pruef_zugriff.dart';

/// Die Berichte der beiden Aufgabenarten haben denselben Kern, damit Auswertung,
/// Rückmeldung und Berichtstexte dieselben Felder lesen. Dieser Test hält fest,
/// was gemeinsam ist und worin sich die Berichte unterscheiden; wer ein Feld
/// auf einer Seite hinzufügt, entscheidet hier, ob es auch auf die andere gehört.
void main() {
  late Set<String> planKopf;
  late Set<String> planZeile;

  /// Ein Bericht der Logikaufgabe mit allen freiwilligen Feldern.
  final logik = Bericht(
    gueltig: true,
    fehler: const [],
    punkte: 1,
    hoechstpunkte: 2,
    schwingt: true,
    zustaende: 3,
    ms: 4,
    ergebnisse: const [
      Anforderungsergebnis(
        id: 'a',
        text: 'Text',
        punkte: 1,
        erfuellt: false,
        erreicht: 0,
        start: [1],
        ablauf: [Schritt(1, 1)],
        gegenbeispiel: ['S1 betätigen'],
        schwingend: ['B1'],
        nichtAngerechnet: true,
        grund: 'Grund',
        grundId: 'b',
      ),
    ],
    korrektur: Korrektur(text: 'T', hinweis: [1, 2, 3, 4], baustein: 'B1'),
  ).alsJson();
  final logikKopf = logik.keys.toSet();
  final logikZeile = (logik['ergebnisse'] as List)
      .cast<Map>()
      .single
      .keys
      .cast<String>()
      .toSet();

  setUpAll(() async {
    final kern = await ladePruefKern();
    final aufgabe = jsonDecode(
      File('test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json')
          .readAsStringSync(),
    );
    planKopf = {};
    planZeile = {};
    // Verschiedene Pläne, damit jedes freiwillige Feld einmal vorkommt.
    for (final name in [
      'muster',
      'ohne-selbsthaltung',
      'flattert',
      'beschriftung-falsch',
      'leer',
      'kurzschluss-taster',
    ]) {
      final plan = jsonDecode(
        File('test/stromlaufplan/beispiele/selbsthaltung/loesungen/$name.json')
            .readAsStringSync(),
      );
      final bericht = kern.bericht(aufgabe, plan);
      planKopf.addAll(bericht.keys);
      for (final z in (bericht['ergebnisse'] as List).cast<Map>()) {
        planZeile.addAll(z.keys.cast<String>());
      }
    }
  });

  test('der Kopf des Berichts: gemeinsame Felder und je Art eigene', () {
    const gemeinsam = {
      'gueltig',
      'fehler',
      'punkte',
      'hoechstpunkte',
      'schwingt',
      'zustaende',
      'ergebnisse',
    };
    expect(planKopf.intersection(logikKopf), gemeinsam);
    // Nur die Logikaufgabe misst die Rechenzeit im Kern und sucht den Einzelfehler.
    expect(logikKopf.difference(planKopf), {'ms', 'korrektur'});
    // Nur der Plan nennt Hinweise der Aufgabe und die Quellen der Suche.
    expect(planKopf.difference(logikKopf), {'hinweise', 'quellen', 'fehlende'});
  });

  test('die Zeile einer Anforderung: gemeinsame Felder und je Art eigene', () {
    const gemeinsam = {
      'id',
      'text',
      'punkte',
      'erfuellt',
      'erreicht',
      'start',
      'ablauf',
      'gegenbeispiel',
      'schwingend',
      'nicht_angerechnet',
      'grund',
      'grund_id',
    };
    expect(planZeile.intersection(logikZeile), gemeinsam);
    expect(logikZeile.difference(planZeile), isEmpty);
    // Nur die Zeilen des Plans tragen Art, Kategorie und Regel der Formzeilen,
    // die Verstöße, die Betriebsmittel, die im Plan fehlen, und den Wert einer
    // Zeile ohne ihre Voraussetzung.
    expect(planZeile.difference(logikZeile), {
      'art',
      'kategorie',
      'regel',
      'verstoesse',
      'fehlt',
      'fehlt_arten',
      'erreicht_ohne_voraussetzung',
    });
  });
}
