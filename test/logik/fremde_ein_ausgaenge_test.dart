// Lernende dürfen wie in LOGO!Soft Comfort Ein- und Ausgänge auf die Fläche
// legen, die die Aufgabe nicht hat (I5, Q3 …), und Ausgänge umnummerieren. Die
// Prüfkerne müssen solche Lösungen ohne Fehler bewerten: Ein fremder Eingang
// wird nie betätigt (Signal 0), ein fremder Ausgang zählt bei keiner
// Anforderung, ein fehlender Ausgang der Aufgabe bleibt 0. Der Editor schreibt
// dafür eine gewöhnliche Zahlenliste (siehe `antwortAusNetz`), die der
// Maxima-Kern ohne Sonderfall rechnet (ein fremder Eingang steht als Quelle
// -(n+1), ein beschalteter Pin, der immer 0 liefert); der Vergleich mit Maxima trägt den Tag
// `maxima` und wird ohne Maxima übersprungen.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:test/test.dart';

import '../support/befunde.dart';
import '../support/kern_zugriff.dart';
import '../support/maxima.dart';
import '../support/maxima_bericht.dart';

const _beispiel = 'test/logik/beispiele/muehle-band';
const _schluessel = 'fremde';

typedef _Json = Map<String, Object?>;

_Json _lies(String pfad) =>
    (jsonDecode(File(pfad).readAsStringSync()) as Map).cast();

/// Kopie der Lösung mit [aendere] auf der Liste der Bausteine.
_Json _mit(_Json basis, void Function(List<_Json> bloecke) aendere) {
  final kopie = (jsonDecode(jsonEncode(basis)) as Map).cast<String, Object?>();
  final bloecke = [
    for (final b in kopie['bloecke'] as List)
      (b as Map).cast<String, Object?>(),
  ];
  aendere(bloecke);
  kopie['bloecke'] = bloecke;
  return kopie;
}

_Json _block(List<_Json> bloecke, String id) =>
    bloecke.firstWhere((b) => b['id'] == id);

int _punkte(Object? ergebnis) => (ergebnis as List)[0] as int;

void main() {
  late KernZugriff kern;
  late JsPruefkern pruefkern;
  late MaximaUebersetzung uebersetzung;
  late _Json aufgabe;
  late _Json basis;

  setUpAll(() async {
    kern = await KernZugriff.laden();
    pruefkern = await JsPruefkern.laden();
    uebersetzung = MaximaUebersetzung(pruefkern);
    aufgabe = _lies('web/beispiele/logik/muehle-band.json');
    basis = _lies('$_beispiel/loesungen/richtig_selbsthaltung.json');
    kern.ladeAufgabe(_schluessel, aufgabe);
  });
  tearDownAll(() {
    kern.freigeben();
    pruefkern.freigeben();
  });

  List<Object?> antwort(_Json s) =>
      kern.antwortListe(_schluessel, s, fremde: true);
  Object? bewerte(_Json s) => kern.bewerteListe(_schluessel, antwort(s));

  // Fremder Eingang an einem ODER-Pin: Der Pin liefert 0, wie unbeschaltet.
  final eingangAmOder = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) => (_block(b, 'B001')['ein'] as List).add('I5'),
  );
  // Fremder Eingang an einem UND-Pin: Der Pin liefert 0, die Mühle läuft nie.
  final eingangAmUnd = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) {
      _block(b, 'B002')['ein'] = ['B001', 'I3', 'I4', 'I5'];
    },
  );
  // Dasselbe ohne fremden Eingang: Der Pin hängt an einem ODER ohne Eingänge, das immer 0 liefert.
  final undPinNull = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) {
      b.add({'id': 'B099', 'typ': 'OR', 'ein': <String>[]});
      _block(b, 'B002')['ein'] = ['B001', 'I3', 'I4', 'B099'];
    },
  );
  // Fremder Eingang an einem negierten UND-Pin: Der Pin liefert 1, die Mühle läuft wie ohne den Pin.
  final eingangAmUndNegiert = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) {
      _block(b, 'B002')['ein'] = ['B001', 'I3', 'I4', 'I5'];
      _block(b, 'B002')['neg_ein'] = [4];
    },
  );
  // Dasselbe ohne fremden Eingang: Der Pin hängt an einem NOR ohne Eingänge, das immer 1 liefert.
  final undPinEins = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) {
      b.add({'id': 'B099', 'typ': 'NOR', 'ein': <String>[]});
      _block(b, 'B002')['ein'] = ['B001', 'I3', 'I4', 'B099'];
    },
  );
  // Freier, aber negierter UND-Pin: Die Negation wirkt nicht, die Lösung bleibt richtig.
  final undPinFreiNegiert = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) => _block(b, 'B002')['neg_ein'] = [4],
  );
  // Zusätzlicher Ausgang Q3 am selben Baustein wie Q1.
  final fremderAusgang = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) => b.add({
      'id': 'Q3',
      'typ': 'Q',
      'ein': ['B002'],
    }),
  );
  // Q2 liegt als Q4 auf der Fläche: Q2 der Aufgabe fehlt, Q4 ist fremd.
  final umnummeriert = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) => _block(b, 'Q2')['id'] = 'Q4',
  );
  // Dasselbe, wie es Q2 ohne Verbindung wäre.
  final q2Offen = _mit(
    _lies('$_beispiel/loesungen/richtig_selbsthaltung.json'),
    (b) => _block(b, 'Q2')['ein'] = [null],
  );

  group('Zahlenliste', () {
    test('ein fremder Eingang steht als beschalteter Pin -(n+1), nie als unbeschaltet', () {
      final n = (aufgabe['eingaenge'] as List).length;
      final bl = antwort(eingangAmOder)[0] as List;
      expect((bl[0] as List)[3], -(n + 1));
      // Eine unbeschaltete Quelle (0) bliebe bei einer Negation wirkungslos.
      expect(
        jsonEncode(antwort(eingangAmOder)),
        isNot(jsonEncode(antwort(basis))),
      );
    });

    test('ein fremder Ausgang steht als Baustein in der Liste, nicht in den Ausgängen', () {
      final a = antwort(fremderAusgang);
      final b = antwort(basis);
      expect((a[0] as List).length, (b[0] as List).length + 1);
      expect(jsonEncode(a[1]), jsonEncode(b[1]));
    });

    test('ohne `fremde` bleiben fremde Ein- und Ausgänge ein Fehler', () {
      for (final s in [eingangAmOder, fremderAusgang, umnummeriert]) {
        expect(kern.uebersetze(_schluessel, s).fehler, isNotEmpty);
        expect(kern.uebersetze(_schluessel, s, fremde: true).fehler, isEmpty);
      }
    });
  });

  group('Bewertung im JS-Kern', () {
    test('fremde Ein- und Ausgänge ändern eine richtige Lösung nicht', () {
      expect(_punkte(bewerte(basis)), 12);
      expect(jsonEncode(bewerte(eingangAmOder)), jsonEncode(bewerte(basis)));
      expect(jsonEncode(bewerte(fremderAusgang)), jsonEncode(bewerte(basis)));
    });

    test('ein fremder Eingang wird nie betätigt und liefert 0', () {
      expect(_punkte(bewerte(eingangAmUnd)), lessThan(12));
      expect(
        jsonEncode(bewerte(eingangAmUnd)),
        jsonEncode(bewerte(undPinNull)),
      );
    });

    test('ein negierter fremder Eingang liefert 1', () {
      expect(_punkte(bewerte(eingangAmUndNegiert)), 12);
      expect(
        jsonEncode(bewerte(eingangAmUndNegiert)),
        jsonEncode(bewerte(undPinEins)),
      );
    });

    test('die Negation eines freien Pins wirkt nicht', () {
      expect(_punkte(bewerte(undPinFreiNegiert)), 12);
      expect(
        jsonEncode(bewerte(undPinFreiNegiert)),
        jsonEncode(bewerte(basis)),
      );
    });

    test('ein Ausgang der Aufgabe, den die Lösung nicht hat, bleibt 0', () {
      final r = bewerte(umnummeriert);
      expect(_punkte(r), lessThan(12));
      expect(_punkte(r), _punkte(bewerte(q2Offen)));
    });
  });

  group('Rückmeldung und Auswertung', () {
    test('der Bericht ist gültig und nennt keine Nummer, die die Aufgabe nicht hat', () {
      for (final s in [
        eingangAmOder,
        eingangAmUnd,
        fremderAusgang,
        umnummeriert,
      ]) {
        final b = kern.bericht(_schluessel, s, fremde: true);
        expect(b['gueltig'], isTrue, reason: '${b['fehler']}');
        final korrektur = b['korrektur'];
        if (korrektur is Map) {
          expect('${korrektur['text']}', isNot(contains('undefined')));
          expect('${korrektur['text']}', isNot(contains('I5')));
        }
      }
    });

    test('die Auswertung schreibt die Zahlenliste mit den fremden Teilen', () {
      final schreibe = kern.auswerten(_schluessel, eingangAmUnd);
      expect(schreibe, isNotEmpty);
      expect(schreibe.last[0], jsonEncode(antwort(eingangAmUnd)));
    });
  });

  test(
    'JS-Kern = Maxima für Lösungen mit fremden Ein- und Ausgängen',
    () async {
      final faelle = {
        'fremder Eingang am ODER': eingangAmOder,
        'fremder Eingang am UND': eingangAmUnd,
        'negierter fremder Eingang am UND': eingangAmUndNegiert,
        'freier negierter UND-Pin': undPinFreiNegiert,
        'fremder Ausgang': fremderAusgang,
        'Ausgang umnummeriert': umnummeriert,
      };
      final eintraege = <MaximaEintrag>[
        for (final e in faelle.entries)
          (name: e.key, antwort: antwort(e.value), grenze: null),
      ];
      final mx = [
        for (final e in await maximaErgebnisse(
          aufgabeMaxima(uebersetzung, aufgabe),
          eintraege,
        ))
          e.ergebnis,
      ];
      final befunde = <String>[];
      for (final (i, e) in eintraege.indexed) {
        final js = jsonEncode(
          kern.bewerteListe(_schluessel, e.antwort, grenze: e.grenze),
        );
        if (js != jsonEncode(mx[i])) {
          befunde.add(
            '${e.name}: JS-Kern ${kurz(js)}, Maxima ${kurz(jsonEncode(mx[i]))}',
          );
        }
      }
      keineBefunde(befunde, 'fremde Ein- und Ausgänge');
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );
}
