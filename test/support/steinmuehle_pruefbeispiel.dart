/// Das Prüfbeispiel der Spec „Bewertung nach Verhalten“: die Steinmühle mit zwei
/// RS-Flipflops, 13 Anforderungen und 25 Punkten. Die Lösungen
/// und ihre erwarteten Punkte stehen in `korrektur_test.dart`.
Map<String, Object?> _anforderung(
  String id,
  String art,
  String ausdruck,
  int punkte,
  String text, {
  List<String> voraus = const [],
}) => {
  'id': id,
  'art': art,
  'ausdruck': ausdruck,
  'punkte': punkte,
  'setzt_voraus': voraus,
  'text': text,
};

final Map<String, Object?> pruefbeispielAufgabe = {
  'titel': 'Steuerung einer Steinmühle',
  'aufgabentext': 'Das Band läuft nur, solange die Mühle läuft.',
  'eingaenge': [
    {'id': 'I1', 'name': 'S1', 'art': 'taster_schliesser', 'text': 'Band Ein'},
    {'id': 'I2', 'name': 'S2', 'art': 'taster_oeffner', 'text': 'Band Aus'},
    {'id': 'I3', 'name': 'F1', 'art': 'schalter', 'text': 'Motorschutz ok'},
    {'id': 'I4', 'name': 'S3', 'art': 'taster_schliesser', 'text': 'Mühle Ein'},
    {'id': 'I5', 'name': 'S4', 'art': 'taster_oeffner', 'text': 'Mühle Aus'},
    {'id': 'I6', 'name': 'F2', 'art': 'schalter', 'text': 'Motorschutz ok'},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'Q1', 'text': 'Förderband'},
    {'id': 'Q2', 'name': 'Q2', 'text': 'Mühle'},
  ],
  'anforderungen': [
    _anforderung(
      'muehle_laeuft',
      'erreichbar',
      'Q2',
      0,
      'Die Mühle läuft überhaupt einmal.',
    ),
    _anforderung(
      'band_laeuft',
      'erreichbar',
      'Q1',
      0,
      'Das Band läuft überhaupt einmal.',
    ),
    _anforderung(
      'anlauf_muehle',
      'immer',
      'steigt(Q2) -> S3',
      3,
      'Die Mühle läuft nur mit S3 an.',
      voraus: ['muehle_laeuft'],
    ),
    _anforderung(
      'anlauf_band',
      'immer',
      'steigt(Q1) -> S1',
      3,
      'Das Band läuft nur mit S1 an.',
      voraus: ['band_laeuft'],
    ),
    _anforderung(
      'band_nur_mit_muehle',
      'immer',
      'Q1 -> Q2',
      3,
      'Das Band läuft nie ohne die Mühle.',
      voraus: ['band_laeuft'],
    ),
    _anforderung(
      'muehle_aus_s4',
      'immer',
      'S4 -> nicht Q2',
      2,
      'S4 schaltet die Mühle aus.',
      voraus: ['muehle_laeuft'],
    ),
    _anforderung(
      'muehle_aus_f2',
      'immer',
      'nicht F2 -> nicht Q2',
      2,
      'Der Motorschutz F2 schaltet die Mühle aus.',
      voraus: ['muehle_laeuft'],
    ),
    _anforderung(
      'band_aus_s2',
      'immer',
      'S2 -> nicht Q1',
      2,
      'S2 schaltet das Band aus.',
      voraus: ['band_laeuft'],
    ),
    _anforderung(
      'band_aus_f1',
      'immer',
      'nicht F1 -> nicht Q1',
      2,
      'Der Motorschutz F1 schaltet das Band aus.',
      voraus: ['band_laeuft'],
    ),
    _anforderung(
      'muehle_ein',
      'immer',
      'S3 und nicht S4 und F2 -> Q2',
      2,
      'S3 schaltet die Mühle ein.',
      voraus: ['anlauf_muehle'],
    ),
    _anforderung(
      'muehle_halt',
      'immer',
      'vorher(Q2) und nicht S4 und F2 -> Q2',
      2,
      'Die Mühle läuft nach dem Loslassen von S3 weiter.',
      voraus: ['muehle_laeuft'],
    ),
    _anforderung(
      'band_ein',
      'immer',
      'S1 und Q2 und nicht S2 und F1 -> Q1',
      2,
      'S1 schaltet das Band ein, wenn die Mühle läuft.',
      voraus: ['anlauf_band'],
    ),
    _anforderung(
      'band_halt',
      'immer',
      'vorher(Q1) und Q2 und nicht S2 und F1 -> Q1',
      2,
      'Das Band läuft nach dem Loslassen von S1 weiter.',
      voraus: ['band_laeuft'],
    ),
  ],
  'anzeige': {'feedback': true, 'musterloesung': false, 'export': false},
};

Map<String, Object?> _baustein(
  String id,
  String typ,
  List<String> ein, [
  List<int>? negEin,
]) => {'id': id, 'typ': typ, 'ein': ein, 'neg_ein': ?negEin};

/// Die Musterlösung: 25 Punkte.
final Map<String, Object?> pruefbeispielMuster = {
  'bloecke': [
    _baustein('B001', 'OR', ['I5', 'I6'], [1, 2]),
    _baustein('B002', 'RS', ['I4', 'B001']),
    _baustein('Q2', 'Q', ['B002']),
    _baustein('B003', 'AND', ['I1', 'Q2']),
    _baustein('B004', 'OR', ['I2', 'I3', 'Q2'], [1, 2, 3]),
    _baustein('B005', 'RS', ['B003', 'B004']),
    _baustein('Q1', 'Q', ['B005']),
  ],
};

/// Die Musterlösung mit einem geänderten Baustein.
Map<String, Object?> pruefbeispielMit(Map<String, Object?> neu) => {
  'bloecke': [
    for (final b in pruefbeispielMuster['bloecke']! as List)
      (b as Map<String, Object?>)['id'] == neu['id'] ? neu : b,
  ],
};

/// Die Lösungen der Tabelle „Erwartet“ in der Spec.
final Map<String, Map<String, Object?>> pruefbeispielLoesungen = {
  'B001 Pin 1 an I6': pruefbeispielMit(
    _baustein('B001', 'OR', ['I6', 'I6'], [1, 2]),
  ),
  'B001 Pin 1 an B003': pruefbeispielMit(
    _baustein('B001', 'OR', ['B003', 'I6'], [1, 2]),
  ),
  'B002 Negation an S': pruefbeispielMit(
    _baustein('B002', 'RS', ['I4', 'B001'], [1]),
  ),
  'ohne Band': {
    'bloecke': [
      for (final b in (pruefbeispielMuster['bloecke']! as List).take(3)) b,
    ],
  },
  'B003 Pin 2 an I4': pruefbeispielMit(_baustein('B003', 'AND', ['I1', 'I4'])),
};

/// Eine Lösung mit Einzelfehler, deren Korrektur weit hinten in der Reihenfolge
/// der Suche steht (23 Punkte).
final Map<String, Object?> pruefbeispielFehler =
    pruefbeispielLoesungen['B003 Pin 2 an I4']!;
