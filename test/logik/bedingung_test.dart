// Eine „immer“-Anforderung `A -> B` zählt nur, wenn ihre Bedingung A in der
// Schaltung eintreten kann (Ticket 01 von „Bewertung prüfen“). Sonst ist sie
// „nicht angerechnet“ mit eigenem Grund und ohne Gegenbeispiel. Die Aufgabe ist
// die Steinmühle: Das Band läuft nur mit der Mühle, die Anforderungen
// „S1 schaltet das Band ein, wenn die Mühle läuft“ und „Das Band läuft weiter“
// haben Q2 (Mühle) in der Bedingung und galten bei einer Schaltung, in der die
// Mühle nie läuft, als erfüllt.
import 'dart:convert';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:elektro/features/logik/domain/bericht.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:test/test.dart';

import '../support/befunde.dart';
import '../support/kern_zugriff.dart';
import '../support/maxima.dart';
import '../support/maxima_bericht.dart';
import '../support/steinmuehle.dart';

const _grundNie =
    'Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung '
    'nie vor.';

/// Das Band mit RS, S an I1 und R an I2 direkt, Q2 offen: Das Band läuft nur,
/// solange S1 und S2 zugleich gedrückt sind, die Mühle gar nicht.
final Map<String, Object?> _bandOhneMuehle = {
  'bloecke': [
    {
      'id': 'B001',
      'typ': 'RS',
      'ein': ['I1', 'I2'],
    },
    {
      'id': 'Q1',
      'typ': 'Q',
      'ein': ['B001'],
    },
    {
      'id': 'Q2',
      'typ': 'Q',
      'ein': [null],
    },
  ],
};

/// Die Musterlösung ohne Q2 und ohne B001 bis B003: Die Pins, die auf die
/// Mühle zeigten, bleiben offen.
final Map<String, Object?> _teilloesung = {
  'bloecke': [
    {
      'id': 'B004',
      'typ': 'AND',
      'ein': ['I1', null],
    },
    {
      'id': 'B005',
      'typ': 'NAND',
      'ein': ['I2', 'I3', null],
    },
    {
      'id': 'B006',
      'typ': 'RS',
      'ein': ['B004', 'B005'],
    },
    {
      'id': 'Q1',
      'typ': 'Q',
      'ein': ['B006'],
    },
  ],
};

Logikaufgabe _logikaufgabe() =>
    Logikaufgabe.ausJson(JsonObjekt.von(steinmuehleAufgabe, 'Aufgabe'));

Schaltung _schaltung(Map<String, Object?> j) =>
    Schaltung.ausJson(JsonObjekt.von(j, 'Schaltung'));

void main() {
  late JsPruefkern pruefkern;
  late KernZugriff kern;
  late MaximaUebersetzung uebersetzung;

  setUpAll(() async {
    pruefkern = await JsPruefkern.laden();
    kern = await KernZugriff.laden();
    uebersetzung = MaximaUebersetzung(pruefkern);
    kern.ladeAufgabe('stein', steinmuehleAufgabe);
  });
  tearDownAll(() {
    pruefkern.freigeben();
    kern.freigeben();
  });

  Bericht bewerte(Map<String, Object?> schaltung) {
    final b = pruefkern.bewerte(_logikaufgabe(), [
      _schaltung(schaltung),
    ]).single;
    return b;
  }

  Anforderungsergebnis ergebnis(Bericht b, String id) =>
      b.ergebnisse.firstWhere((r) => r.id == id);

  void erwarteNichtAngerechnet(Bericht b, String id) {
    final r = ergebnis(b, id);
    expect(r.erfuellt, isTrue, reason: '$id ist nicht verletzt');
    expect(r.nichtAngerechnet, isTrue, reason: '$id ist nicht angerechnet');
    expect(r.erreicht, 0, reason: id);
    expect(r.durchKorrektur, isFalse, reason: id);
    expect(r.grund, _grundNie, reason: id);
    expect(r.gegenbeispiel, isNull, reason: '$id hat kein Gegenbeispiel');
    expect(r.start, isNull, reason: id);
  }

  test('die Musterlösung bekommt alle Punkte', () {
    final b = bewerte(
      steinmuehleAufgabe['musterloesung']! as Map<String, Object?>,
    );
    expect(b.punkte, b.hoechstpunkte);
    expect(b.ergebnisse.where((r) => r.nichtAngerechnet), isEmpty);
  });

  test('Schaltung ohne Mühle: Band einschalten und Halten zählen nicht', () {
    final b = bewerte(_bandOhneMuehle);
    erwarteNichtAngerechnet(b, 'band_ein');
    erwarteNichtAngerechnet(b, 'band_halt');
    // Die Anlauf-Regel des Bandes hat ihre Bedingung (Q1 steigt) und zählt.
    expect(ergebnis(b, 'anlauf_band').erreicht, 1);
    // Nur die Anlauf-Regel zählt; die verletzten bleiben verletzt.
    expect(b.punkte, 1);
    expect(b.korrektur, isNull);
    expect(ergebnis(b, 'band_aus').erfuellt, isFalse);
  });

  test('Teillösung ohne Mühle: Band einschalten und Halten zählen nicht', () {
    final b = bewerte(_teilloesung);
    erwarteNichtAngerechnet(b, 'band_ein');
    erwarteNichtAngerechnet(b, 'band_halt');
    expect(ergebnis(b, 'muehle_ein').erfuellt, isFalse);
    expect(
      b.punkte,
      ergebnis(b, 'anlauf_band').erreicht + ergebnis(b, 'band_aus').erreicht,
    );
  });

  test(
    'fehlt eine Voraussetzung, nennt der Grund sie und nicht die Bedingung',
    () {
      final b = bewerte(_bandOhneMuehle);
      final r = ergebnis(b, 'muehle_aus');
      expect(r.nichtAngerechnet, isTrue);
      expect(r.grund, '„Die Mühle läuft überhaupt einmal.“ ist nicht erfüllt.');
      expect(r.grundId, 'muehle_laeuft');
    },
  );

  test('der Grund steht im Text des Berichts', () {
    final b = bewerte(_bandOhneMuehle);
    expect(jsonEncode(b.alsJson()), contains('"grund":"$_grundNie"'));
  });

  _maximaTest('JS-Kern = Maxima für die Steinmühle (Muster, Band ohne Mühle, '
      'Teillösung)', () async {
    final eintraege = <MaximaEintrag>[
      for (final (name, s) in [
        (
          'Muster',
          steinmuehleAufgabe['musterloesung']! as Map<String, Object?>,
        ),
        ('Band ohne Mühle', _bandOhneMuehle),
        ('Teillösung', _teilloesung),
      ])
        (
          name: name,
          antwort: kern.antwort(kern.netz('stein', s)),
          grenze: null,
        ),
    ];
    final mx = await maximaErgebnisse(
      aufgabeMaxima(uebersetzung, steinmuehleAufgabe),
      eintraege,
    );
    final befunde = <String>[];
    for (final (i, e) in eintraege.indexed) {
      final js = jsonEncode(kern.bewerteListe('stein', e.antwort));
      final m = jsonEncode(mx[i].ergebnis);
      if (js != m) befunde.add('${e.name}: JS-Kern $js, Maxima $m');
    }
    keineBefunde(befunde, 'Steinmühle');
  });
}

void _maximaTest(String name, Future<void> Function() rumpf) =>
    test(name, rumpf, tags: 'maxima', skip: maximaFehlt);
