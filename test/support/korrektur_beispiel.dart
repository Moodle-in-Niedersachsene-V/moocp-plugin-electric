/// Die Aufgabe aus Ticket 19: S3 schaltet M ein, der Öffner S4 schaltet aus.
/// Fehlt am R-Eingang des Flipflops die Negation für den Öffner, läuft M nur
/// an, solange S4 gedrückt ist: Das Einschalten (betrifft S3) ist richtig,
/// Halten und Ausschalten (betreffen S4) sind es nicht.
final Map<String, Object?> korrekturAufgabe = {
  'titel': 'Ein-Aus',
  'aufgabentext': 'S3 schaltet M ein, der Öffner S4 schaltet aus.',
  'eingaenge': [
    {'id': 'I1', 'name': 'S3', 'art': 'taster_schliesser', 'text': 'Ein'},
    {'id': 'I2', 'name': 'S4', 'art': 'taster_oeffner', 'text': 'Aus'},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'M', 'text': 'Motor'},
  ],
  'anforderungen': [
    {
      'id': 'laeuft',
      'art': 'erreichbar',
      'ausdruck': 'M',
      'punkte': 0,
      'betrifft': ['S3'],
      'text': 'M läuft überhaupt einmal.',
    },
    {
      'id': 'ein',
      'art': 'immer',
      'ausdruck': 'S3 und nicht S4 -> M',
      'punkte': 1,
      'betrifft': ['S3'],
      'setzt_voraus': ['kein_anlauf'],
      'text': 'S3 schaltet M ein.',
    },
    {
      'id': 'haelt',
      'art': 'immer',
      'ausdruck': 'vorher(M) und nicht S4 -> M',
      'punkte': 1,
      'betrifft': ['S3', 'S4'],
      'setzt_voraus': ['ein'],
      'text': 'M läuft nach dem Loslassen von S3 weiter.',
    },
    {
      'id': 'aus',
      'art': 'immer',
      'ausdruck': 'S4 -> nicht M',
      'punkte': 1,
      'betrifft': ['S4'],
      'setzt_voraus': ['laeuft'],
      'text': 'S4 schaltet M aus.',
    },
    {
      'id': 'kein_anlauf',
      'art': 'immer',
      'ausdruck': 'steigt(M) -> S3',
      'punkte': 1,
      'betrifft': ['S3', 'S4'],
      'setzt_voraus': ['laeuft'],
      'text': 'M läuft nur mit S3 an.',
    },
  ],
  'anzeige': {'feedback': true, 'musterloesung': false, 'export': false},
  'ausgangsstellung': {'bloecke': <Object?>[]},
};

/// Richtig: R = NICHT S4.
final Map<String, Object?> korrekturMuster = {
  'bloecke': [
    {
      'id': 'B1',
      'typ': 'NOT',
      'ein': ['I2'],
    },
    {
      'id': 'B2',
      'typ': 'RS',
      'ein': ['I1', 'B1'],
    },
    {
      'id': 'Q1',
      'typ': 'Q',
      'ein': ['B2'],
    },
  ],
};

/// Am R-Eingang fehlt die Negation für den Öffner.
final Map<String, Object?> korrekturFehler = {
  'bloecke': [
    {
      'id': 'B1',
      'typ': 'RS',
      'ein': ['I1', 'I2'],
    },
    {
      'id': 'Q1',
      'typ': 'Q',
      'ein': ['B1'],
    },
  ],
};
