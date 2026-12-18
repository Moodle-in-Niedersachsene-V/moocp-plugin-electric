import 'json_lesen.dart';

/// Ein Baustein einer Schaltung (Format: README des Baukastens, Schaltungsformat).
class Baustein {
  final String id;

  /// AND, NAND, OR, NOR, XOR, NOT, RS, Q, M (Merker) oder I. Ob der Typ gültig ist,
  /// entscheidet der Prüfkern, damit die Meldung dieselbe bleibt wie im Editor.
  final String typ;

  /// Nur für Typ I: der Eingang der Aufgabe, für den der Baustein steht.
  final String? eingang;

  /// Quellen der Eingangspins; `null` an einer Stelle heißt unbeschaltet,
  /// fehlende Liste heißt ohne Angabe.
  final List<String?>? ein;

  /// Negierte Eingangspins (ab 1).
  final List<int> negEin;
  final bool negAus;

  /// Lage im Editor; für die Bewertung ohne Bedeutung, geht aber nicht verloren.
  final num? x;
  final num? y;

  const Baustein({
    required this.id,
    required this.typ,
    this.eingang,
    this.ein,
    this.negEin = const [],
    this.negAus = false,
    this.x,
    this.y,
  });

  factory Baustein.ausJson(JsonObjekt j) => Baustein(
    id: j.text('id'),
    typ: j.text('typ'),
    eingang: j.textOderNull('eingang'),
    ein: j.textlisteOderNull('ein'),
    negEin: j.ganzzahlen('neg_ein'),
    negAus: j.wahrheitswertOderNull('neg_aus') ?? false,
    x: j.zahlOderNull('x'),
    y: j.zahlOderNull('y'),
  );

  Map<String, Object?> alsJson() => {
    'id': id,
    'typ': typ,
    'eingang': ?eingang,
    'ein': ?ein,
    if (negEin.isNotEmpty) 'neg_ein': negEin,
    if (negAus) 'neg_aus': true,
    'x': ?x,
    'y': ?y,
  };
}

/// Eine Schaltung: Abgabe, Musterlösung oder Ausgangsstellung.
class Schaltung {
  final List<Baustein> bloecke;
  final String? beschreibung;

  const Schaltung({required this.bloecke, this.beschreibung});

  /// Die leere Fläche.
  static const leer = Schaltung(bloecke: []);

  /// Liest eine Schaltung aus dem Text einer JSON-Datei. Weitere Felder
  /// (etwa `erwartet` in den Beispielen) werden übergangen.
  factory Schaltung.ausJsonText(String text) => Schaltung.ausJson(
    JsonObjekt.von(jsonDecodeOderFehler(text), 'Schaltung'),
  );

  factory Schaltung.ausJson(JsonObjekt j) => Schaltung(
    bloecke: j.objekte('bloecke', Baustein.ausJson, pflicht: true),
    beschreibung: j.textOderNull('beschreibung'),
  );

  Map<String, Object?> alsJson() => {
    if (beschreibung != null) 'beschreibung': beschreibung,
    'bloecke': [for (final b in bloecke) b.alsJson()],
  };
}
