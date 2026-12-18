/// Deterministischer Zufallsgenerator (mulberry32) wie im Baukasten, damit
/// dieselben Startwerte dieselben Schaltungen und Bedienfolgen ergeben.
class Zufall {
  static const _maske = 0xFFFFFFFF;
  int _s;

  Zufall(int startwert) : _s = startwert & _maske;

  // Math.imul des Baukastens: nur die unteren 32 Bit des Produkts zählen.
  static int _imul(int a, int b) => (a * b) & _maske;

  /// Die nächste Zahl in [0, 1).
  double naechste() {
    _s = (_s + 0x6d2b79f5) & _maske;
    var t = _s;
    t = _imul(t ^ (t >>> 15), t | 1);
    t ^= (t + _imul(t ^ (t >>> 7), t | 61)) & _maske;
    return ((t ^ (t >>> 14)) & _maske) / 4294967296;
  }

  /// Eine ganze Zahl aus [0, n).
  int ganz(int n) => (naechste() * n).floor();

  /// Ein zufälliges Element von [liste].
  T wahl<T>(List<T> liste) => liste[ganz(liste.length)];
}

/// Aufgabe und Schaltungen als JSON-Strukturen (Aufgaben- und
/// Schaltungsformat des Baukastens).
typedef Zufallsschaltungen = ({
  Map<String, Object?> aufgabe,
  List<Map<String, Object?>> schaltungen,
});

// Eingangszahl je Bausteintyp wie `TYPEN` in `logo-sim.js`.
const _typen = [
  'AND',
  'AND',
  'OR',
  'OR',
  'NOT',
  'NAND',
  'NOR',
  'XOR',
  'RS',
  'RS',
  'RS',
];
const _eingaengeJeTyp = {
  'AND': 4,
  'NAND': 4,
  'OR': 4,
  'NOR': 4,
  'XOR': 2,
  'NOT': 1,
  'RS': 2,
};

/// Erzeugt [anzahl] Zufallsschaltungen mit [nEin] Eingängen und [nBl]
/// Bausteinen (dazu vier Ausgangsbausteine und bis zu sieben Merker) für
/// dieselbe Aufgabe, auch mit Rückkopplungen und Schwingern; für denselben
/// [seed] immer dieselben. Jede Schaltung hält die Rückführungsregel ein
/// (jede Schleife führt über Q oder M, ADR 0010): siehe [_mitMerkern].
///
/// Gleicher Aufbau wie `werkzeuge/zufall.js` des Baukastens, einschließlich
/// der Reihenfolge, in der Zufallszahlen verbraucht werden. Eingangsarten:
/// jeder vierte Eingang (S4, S8) ist ein Schalter, sonst jeder dritte (S3, S6)
/// ein Taster-Öffner, der Rest Taster-Schließer. Die Negationen kommen aus
/// einem eigenen Generator, damit Aufbau und Verdrahtung unabhängig davon
/// bleiben.
Zufallsschaltungen erzeugeZufallsschaltungen(
  int anzahl,
  int nEin,
  int nBl,
  int seed,
) {
  final zufall = Zufall(seed);
  final zufallNeg = Zufall(seed ^ 0x9e3779b9);

  const nAus = 4;
  final aufgabe = <String, Object?>{
    'titel': 'Zufall',
    'eingaenge': [
      for (var i = 0; i < nEin; i++)
        {
          'id': 'I${i + 1}',
          'name': 'S${i + 1}',
          'art': i % 4 == 3
              ? 'schalter'
              : i % 3 == 2
              ? 'taster_oeffner'
              : 'taster_schliesser',
        },
    ],
    'ausgaenge': [
      for (var k = 0; k < nAus; k++) {'id': 'Q${k + 1}', 'name': 'M${k + 1}'},
    ],
    'anforderungen': [
      {
        'id': 'a1',
        'art': 'immer',
        'ausdruck': 'S1 und nicht S3 -> M1',
        'punkte': 1,
      },
      {
        'id': 'a2',
        'art': 'immer',
        'ausdruck': 'S3 -> nicht M1 und nicht M2',
        'punkte': 2,
        'setzt_voraus': ['a1'],
      },
      {
        'id': 'a3',
        'art': 'immer',
        'ausdruck': 'steigt(M2) -> S2',
        'punkte': 2,
        'setzt_voraus': ['a1'],
      },
      {
        'id': 'a4',
        'art': 'immer',
        'ausdruck': 'M3 -> M1',
        'punkte': 1,
        'setzt_voraus': ['a5'],
      },
      {'id': 'a5', 'art': 'erreichbar', 'ausdruck': 'M2 und M3', 'punkte': 1},
      {
        'id': 'a6',
        'art': 'immer',
        'ausdruck': 'nicht (M1 und M4) oder vorher(M4)',
        'punkte': 1,
      },
      {
        'id': 'a7',
        'art': 'immer',
        'ausdruck': 'faellt(M1) -> S3 oder S6',
        'punkte': 1,
        'setzt_voraus': ['a1'],
      },
    ],
  };

  Map<String, Object?> zufallsSchaltung() {
    final ids = [for (var j = 0; j < nBl; j++) 'B${j + 1}'];
    final quellenPool = [
      for (var i = 0; i < nEin; i++) 'I${i + 1}',
      ...ids,
      for (var k = 0; k < nAus; k++) 'Q${k + 1}',
    ];
    final bloecke = <Map<String, Object?>>[];
    for (final id in ids) {
      final typ = zufall.wahl(_typen);
      final anzahlEin = _eingaengeJeTyp[typ]!;
      final ein = <String?>[];
      for (var k = 0; k < anzahlEin; k++) {
        ein.add(zufall.naechste() < 0.2 ? null : zufall.wahl(quellenPool));
      }
      final negEin = [
        for (var k = 1; k <= anzahlEin; k++)
          if (zufallNeg.naechste() < 0.12) k,
      ];
      bloecke.add({
        'id': id,
        'typ': typ,
        'ein': ein,
        if (negEin.isNotEmpty) 'neg_ein': negEin,
        if (zufallNeg.naechste() < 0.12) 'neg_aus': true,
      });
    }
    for (var k = 0; k < nAus; k++) {
      bloecke.add({
        'id': 'Q${k + 1}',
        'typ': 'Q',
        'ein': [zufall.wahl(ids)],
      });
    }
    _mitMerkern(bloecke, ids);
    // Reihenfolge mischen, damit auch Q-Bausteine mitten in der Liste vorkommen.
    for (var i = bloecke.length - 1; i > 0; i--) {
      final j = zufall.ganz(i + 1);
      final tausch = bloecke[i];
      bloecke[i] = bloecke[j];
      bloecke[j] = tausch;
    }
    return {'bloecke': bloecke};
  }

  return (
    aufgabe: aufgabe,
    schaltungen: [for (var i = 0; i < anzahl; i++) zufallsSchaltung()],
  );
}

/// Führt jede Rückführung zwischen Bausteinen über einen Merker: Liest ein
/// Baustein einen Baustein, der in [ids] nicht vor ihm steht (sich selbst
/// eingeschlossen), liest er stattdessen dessen Merker. Danach laufen
/// Leitungen zwischen Bausteinen nur noch vorwärts, jede Schleife also über Q
/// oder M; Rückkopplungen und Schwinger bleiben (über den Merker). Es gibt nur
/// sieben Merker: Weitere solche Pins bleiben unbeschaltet. Verbraucht keine
/// Zufallszahlen, damit Aufbau und Verdrahtung dieselben bleiben.
void _mitMerkern(List<Map<String, Object?>> bloecke, List<String> ids) {
  final rang = {for (final (i, id) in ids.indexed) id: i};
  final merker = <String, String>{};
  for (final b in [...bloecke]) {
    final eigen = rang[b['id']];
    if (eigen == null) continue;
    final ein = b['ein'] as List<String?>;
    for (var k = 0; k < ein.length; k++) {
      final q = ein[k];
      final r = rang[q];
      if (q == null || r == null || r < eigen) continue;
      var m = merker[q];
      if (m == null && merker.length < 7) {
        m = merker[q] = 'M${merker.length + 1}';
        bloecke.add({
          'id': m,
          'typ': 'M',
          'ein': [q],
        });
      }
      ein[k] = m;
    }
  }
}
