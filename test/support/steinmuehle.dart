Map<String, Object?> _anforderung(
  String id,
  String art,
  String ausdruck,
  int punkte,
  List<String> betrifft,
  String text, {
  List<String> voraus = const [],
}) => {
  'id': id,
  'art': art,
  'ausdruck': ausdruck,
  'punkte': punkte,
  'betrifft': betrifft,
  'setzt_voraus': voraus,
  'text': text,
};

/// Alle Eingänge: Die Anforderung hängt über die Mühle von jedem ab, eine
/// einzelne Korrektur kann sie nie freigeben.
const _alle = ['S1', 'S2', 'F1', 'S3', 'S4', 'F2'];

/// Die Steinmühle (Aufgabe 2 im Kurs 47): Das Band läuft nur, solange die Mühle
/// läuft. Die Anforderungen „S1 schaltet das Band ein, wenn die Mühle läuft“
/// und „Das Band läuft weiter“ haben Q2 (Mühle) in der Bedingung.
final Map<String, Object?> steinmuehleAufgabe = {
  'titel': 'Steuerung einer Steinmühle',
  'aufgabentext': 'Das Band läuft nur, solange die Mühle läuft.',
  'eingaenge': [
    {'id': 'I1', 'name': 'S1', 'art': 'taster_schliesser', 'text': 'Band Ein'},
    {'id': 'I2', 'name': 'S2', 'art': 'taster_oeffner', 'text': 'Band Aus'},
    {'id': 'I3', 'name': 'F1', 'art': 'schalter', 'text': 'Freigabe Band'},
    {'id': 'I4', 'name': 'S3', 'art': 'taster_schliesser', 'text': 'Mühle Ein'},
    {'id': 'I5', 'name': 'S4', 'art': 'taster_oeffner', 'text': 'Mühle Aus'},
    {'id': 'I6', 'name': 'F2', 'art': 'schalter', 'text': 'Freigabe Mühle'},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'Q1', 'text': 'Band'},
    {'id': 'Q2', 'name': 'Q2', 'text': 'Mühle'},
  ],
  'anforderungen': [
    _anforderung('muehle_laeuft', 'erreichbar', 'Q2', 0, [
      'S3',
    ], 'Die Mühle läuft überhaupt einmal.'),
    _anforderung('band_laeuft', 'erreichbar', 'Q1', 0, [
      'S1',
    ], 'Das Band läuft überhaupt einmal.'),
    _anforderung(
      'muehle_ein',
      'immer',
      'S3 und nicht S4 und F2 -> Q2',
      1,
      ['S3', 'S4', 'F2'],
      'S3 schaltet die Mühle ein.',
      voraus: ['muehle_laeuft'],
    ),
    _anforderung(
      'muehle_aus',
      'immer',
      'S4 -> nicht Q2',
      1,
      ['S4', 'S3', 'F2'],
      'S4 schaltet die Mühle aus.',
      voraus: ['muehle_laeuft'],
    ),
    _anforderung(
      'band_ein',
      'immer',
      'S1 und Q2 und nicht S2 und F1 -> Q1',
      1,
      _alle,
      'S1 schaltet das Band ein, wenn die Mühle läuft.',
      voraus: ['anlauf_band'],
    ),
    _anforderung(
      'band_halt',
      'immer',
      'vorher(Q1) und Q2 und nicht S2 und F1 -> Q1',
      1,
      _alle,
      'Das Band läuft nach dem Loslassen von S1 weiter.',
      voraus: ['band_laeuft'],
    ),
    _anforderung(
      'band_aus',
      'immer',
      'S2 -> nicht Q1',
      1,
      ['S2', 'S1', 'F1'],
      'S2 schaltet das Band aus.',
      voraus: ['band_laeuft'],
    ),
    _anforderung(
      'band_nur_mit_muehle',
      'immer',
      'Q1 -> Q2',
      2,
      _alle,
      'Das Band läuft nie ohne die Mühle.',
      voraus: ['band_laeuft'],
    ),
    _anforderung(
      'anlauf_band',
      'immer',
      'steigt(Q1) -> S1',
      1,
      _alle,
      'Das Band läuft nur mit S1 an.',
      voraus: ['band_laeuft'],
    ),
  ],
  'musterloesung': {
    'bloecke': [
      {
        'id': 'B001',
        'typ': 'AND',
        'ein': ['I4', 'I6'],
      },
      {
        'id': 'B002',
        'typ': 'NAND',
        'ein': ['I5', 'I6'],
      },
      {
        'id': 'B003',
        'typ': 'RS',
        'ein': ['B001', 'B002'],
      },
      {
        'id': 'B004',
        'typ': 'AND',
        'ein': ['I1', 'B003'],
      },
      {
        'id': 'B005',
        'typ': 'NAND',
        'ein': ['I2', 'I3', 'B003'],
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
      {
        'id': 'Q2',
        'typ': 'Q',
        'ein': ['B003'],
      },
    ],
  },
};
