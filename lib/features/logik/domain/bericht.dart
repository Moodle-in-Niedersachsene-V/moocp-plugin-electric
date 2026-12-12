import 'json_lesen.dart';

/// Ein Schritt eines Gegenbeispiels: [eingang] (ab 1) wechselt auf [wert].
class Schritt {
  final int eingang;
  final int wert;

  const Schritt(this.eingang, this.wert);

  List<int> alsJson() => [eingang, wert];
}

/// Ergebnis einer Anforderung im Bericht. Das erste Ergebnis eines Berichts ist
/// die eingebaute Anforderung „stabil“ (schwingt nicht, 0 Punkte).
class Anforderungsergebnis {
  final String id;
  final String? text;
  final int punkte;
  final bool erfuellt;
  final int erreicht;

  /// Nur bei verletzter Anforderung: Eingänge (ab 1), die beim Einschalten auf
  /// Ein stehen, der Ablauf und der nachgespielte Ablauf in Worten.
  final List<int>? start;
  final List<Schritt>? ablauf;
  final List<String>? gegenbeispiel;

  /// Nur bei „stabil“, wenn die Schaltung schwingt: Ids der schwingenden Bausteine.
  final List<String>? schwingend;

  /// Erfüllt, aber ohne Punkte, weil eine Voraussetzung fehlt.
  final bool nichtAngerechnet;
  final String? grund;
  final String? grundId;

  /// Nicht erfüllt, aber mit Punkten angerechnet, weil die vermutete
  /// Korrektur ([Bericht.korrektur]) den Fehler dieser Anforderung erklärt.
  final bool durchKorrektur;

  const Anforderungsergebnis({
    required this.id,
    this.text,
    required this.punkte,
    required this.erfuellt,
    required this.erreicht,
    this.start,
    this.ablauf,
    this.gegenbeispiel,
    this.schwingend,
    this.nichtAngerechnet = false,
    this.grund,
    this.grundId,
    this.durchKorrektur = false,
  });

  factory Anforderungsergebnis.ausJson(JsonObjekt j) => Anforderungsergebnis(
    id: j.text('id'),
    text: j.textOderNull('text'),
    punkte: j.ganzzahl('punkte'),
    erfuellt: j.wahrheitswertOderNull('erfuellt') ?? false,
    erreicht: j.ganzzahl('erreicht'),
    start: j.hat('start') ? j.ganzzahlen('start') : null,
    ablauf: j.hat('ablauf')
        ? [
            for (final paar in j.ganzzahlPaare('ablauf'))
              Schritt(paar.$1, paar.$2),
          ]
        : null,
    gegenbeispiel: j.hat('gegenbeispiel') ? j.texte('gegenbeispiel') : null,
    schwingend: j.hat('schwingend') ? j.texte('schwingend') : null,
    nichtAngerechnet: j.wahrheitswertOderNull('nicht_angerechnet') ?? false,
    grund: j.textOderNull('grund'),
    grundId: j.textOderNull('grund_id'),
    durchKorrektur: j.wahrheitswertOderNull('durch_korrektur') ?? false,
  );

  /// Reihenfolge der Schlüssel wie im Bericht des Baukastens.
  Map<String, Object?> alsJson() => {
    'id': id,
    'text': ?text,
    'punkte': punkte,
    'erfuellt': erfuellt,
    'erreicht': erreicht,
    'start': ?start,
    if (ablauf != null) 'ablauf': [for (final s in ablauf!) s.alsJson()],
    'gegenbeispiel': ?gegenbeispiel,
    'schwingend': ?schwingend,
    if (nichtAngerechnet) 'nicht_angerechnet': true,
    'grund': ?grund,
    'grund_id': ?grundId,
    if (durchKorrektur) 'durch_korrektur': true,
  };
}

/// Die vermutete Ein-Schritt-Korrektur, mit der ein Bericht gerechnet hat:
/// Ein einzelner Fehler in der Schaltung kippt mehrere Anforderungen, und die
/// nicht vom Fehler betroffenen zählen trotzdem.
class Korrektur {
  /// Die Korrektur in der Sprache der Lernenden („Am Eingang R von B002 fehlt
  /// vermutlich eine Negation.“).
  final String text;

  /// `[art, baustein, pin, wert]`, wie ihn der Maxima-Kern als Hinweis liest.
  final List<int> hinweis;

  /// Id des Bausteins, an dem die Korrektur ansetzt.
  final String baustein;

  /// Eingänge (Namen), die vom Fehler betroffen sind.
  final List<String> ort;

  /// Anforderungen mit Punkten, die nur dank der Korrektur zählen (Ids und Texte).
  final List<String> zaehlt;
  final List<String> zaehltText;

  /// Punkte, die die Korrektur bringt.
  final int gewinn;

  const Korrektur({
    required this.text,
    required this.hinweis,
    required this.baustein,
    required this.ort,
    required this.zaehlt,
    required this.zaehltText,
    required this.gewinn,
  });

  factory Korrektur.ausJson(JsonObjekt j) => Korrektur(
    text: j.text('text'),
    hinweis: j.ganzzahlen('hinweis'),
    baustein: j.text('baustein'),
    ort: j.texte('ort'),
    zaehlt: j.texte('zaehlt'),
    zaehltText: j.texte('zaehlt_text'),
    gewinn: j.ganzzahl('gewinn'),
  );

  Map<String, Object?> alsJson() => {
    'text': text,
    'hinweis': hinweis,
    'baustein': baustein,
    'ort': ort,
    'zaehlt': zaehlt,
    'zaehlt_text': zaehltText,
    'gewinn': gewinn,
  };
}

/// Bericht zu einer bewerteten Schaltung.
class Bericht {
  /// Ob die Schaltung zur Aufgabe passt und bewertet werden konnte.
  final bool gueltig;
  final List<String> fehler;
  final int punkte;
  final int hoechstpunkte;
  final bool schwingt;
  final int zustaende;

  /// Rechenzeit des Prüfkerns in Millisekunden.
  final int ms;
  final List<Anforderungsergebnis> ergebnisse;

  /// Die vermutete Korrektur, wenn sie Punkte bringt, sonst `null`.
  final Korrektur? korrektur;

  const Bericht({
    required this.gueltig,
    required this.fehler,
    required this.punkte,
    required this.hoechstpunkte,
    required this.schwingt,
    required this.zustaende,
    required this.ms,
    required this.ergebnisse,
    this.korrektur,
  });

  factory Bericht.ausJsonText(String text) =>
      Bericht.ausJson(JsonObjekt.von(jsonDecodeOderFehler(text), 'Bericht'));

  factory Bericht.ausJson(JsonObjekt j) => Bericht(
    gueltig: j.wahrheitswertOderNull('gueltig') ?? false,
    fehler: j.texte('fehler'),
    punkte: j.ganzzahl('punkte'),
    hoechstpunkte: j.ganzzahl('hoechstpunkte'),
    schwingt: j.wahrheitswertOderNull('schwingt') ?? false,
    zustaende: j.ganzzahl('zustaende'),
    ms: j.ganzzahl('ms'),
    ergebnisse: j.objekte('ergebnisse', Anforderungsergebnis.ausJson),
    korrektur: j.objektOderNull('korrektur', Korrektur.ausJson),
  );

  /// Dieselben Werte mit anderer Rechenzeit; die Vergleichsdaten haben 0.
  Bericht mitMs(int neu) => Bericht(
    gueltig: gueltig,
    fehler: fehler,
    punkte: punkte,
    hoechstpunkte: hoechstpunkte,
    schwingt: schwingt,
    zustaende: zustaende,
    ms: neu,
    ergebnisse: ergebnisse,
    korrektur: korrektur,
  );

  /// Schlüsselreihenfolge wie beim Baukasten (der Bericht einer ungültigen
  /// Schaltung hat eine andere als der einer gültigen).
  Map<String, Object?> alsJson() {
    final liste = [for (final e in ergebnisse) e.alsJson()];
    if (!gueltig) {
      return {
        'gueltig': gueltig,
        'fehler': fehler,
        'ergebnisse': liste,
        'punkte': punkte,
        'hoechstpunkte': hoechstpunkte,
        'schwingt': schwingt,
        'zustaende': zustaende,
        'ms': ms,
      };
    }
    return {
      'gueltig': gueltig,
      'fehler': fehler,
      'punkte': punkte,
      'hoechstpunkte': hoechstpunkte,
      'zustaende': zustaende,
      'ms': ms,
      'schwingt': schwingt,
      'ergebnisse': liste,
      if (korrektur != null) 'korrektur': korrektur!.alsJson(),
    };
  }
}
