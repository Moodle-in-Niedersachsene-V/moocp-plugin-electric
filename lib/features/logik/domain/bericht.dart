import 'json_lesen.dart';
import 'logikaufgabe.dart';

/// Ein Schritt eines Gegenbeispiels: [eingang] (ab 1) wechselt auf [wert].
class Schritt {
  final int eingang;
  final int wert;

  const Schritt(this.eingang, this.wert);

  List<int> alsJson() => [eingang, wert];
}

/// Ein Schritt eines Gegenbeispiels einer Aufgabe mit Zeitbausteinen.
class Zeitschritt {
  /// Der Schritt in Worten.
  final String text;

  /// Sekunden seit dem Einschalten; `null` bei `immer`, das keine Zeiten
  /// kennt.
  final num? bei;

  /// Kalenderzeit dazu in ms seit 2000-01-01T00:00:00.
  final int? uhr;

  /// Die Eingänge (Name oder Id), die hier betätigt bzw. losgelassen werden.
  final List<String> ein;
  final List<String> aus;

  /// Die Kalenderzeit, auf die die Uhr hier gestellt wird.
  final int? stellen;

  /// Nur bei `immer`: die Maske der betätigten Eingänge und der Wert jedes
  /// Bausteins nach dem Schritt.
  final int? maske;
  final Map<String, int>? werte;

  const Zeitschritt({
    required this.text,
    this.bei,
    this.uhr,
    this.ein = const [],
    this.aus = const [],
    this.stellen,
    this.maske,
    this.werte,
  });

  factory Zeitschritt.ausJson(JsonObjekt j) => Zeitschritt(
    text: j.text('text'),
    bei: j.zahlOderNull('bei'),
    uhr: j.ganzzahlOderNull('uhr'),
    ein: j.texte('ein'),
    aus: j.texte('aus'),
    stellen: j.ganzzahlOderNull('stellen'),
    maske: j.ganzzahlOderNull('maske'),
    werte: j.objektOderNull('werte', (w) {
      return {for (final k in w.ohne(const {}).keys) k: w.ganzzahl(k)};
    }),
  );

  Map<String, Object?> alsJson() => {
    'text': text,
    'bei': ?bei,
    'uhr': ?uhr,
    'ein': ein,
    'aus': aus,
    'stellen': ?stellen,
    'maske': ?maske,
    'werte': ?werte,
  };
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

  /// Statt [start] und [ablauf] bei verletzter Anforderung einer Aufgabe mit
  /// Zeitbausteinen.
  final List<Zeitschritt>? spur;

  /// Nur bei „stabil“, wenn die Schaltung schwingt: Ids der schwingenden Bausteine.
  final List<String>? schwingend;

  /// Erfüllt, aber ohne Punkte, weil eine Voraussetzung fehlt.
  final bool nichtAngerechnet;
  final String? grund;
  final String? grundId;

  String get name => anforderungsName(id, text);

  const Anforderungsergebnis({
    required this.id,
    this.text,
    required this.punkte,
    required this.erfuellt,
    required this.erreicht,
    this.start,
    this.ablauf,
    this.gegenbeispiel,
    this.spur,
    this.schwingend,
    this.nichtAngerechnet = false,
    this.grund,
    this.grundId,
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
    spur: j.hat('spur') ? j.objekte('spur', Zeitschritt.ausJson) : null,
    schwingend: j.hat('schwingend') ? j.texte('schwingend') : null,
    nichtAngerechnet: j.wahrheitswertOderNull('nicht_angerechnet') ?? false,
    grund: j.textOderNull('grund'),
    grundId: j.textOderNull('grund_id'),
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
    if (spur != null) 'spur': [for (final s in spur!) s.alsJson()],
    'schwingend': ?schwingend,
    if (nichtAngerechnet) 'nicht_angerechnet': true,
    'grund': ?grund,
    'grund_id': ?grundId,
  };
}

/// Die Korrektur eines Einzelfehlers: die Ein-Schritt-Änderung, nach der die
/// Schaltung die volle Punktzahl erreicht. Der Bericht nennt sie; die Punkte
/// ändert sie nie.
class Korrektur {
  /// Die Korrektur in der Sprache der Lernenden („Am Eingang R von B002 fehlt
  /// eine Negation.“).
  final String text;

  /// `[art, baustein, pin, wert]`, wie `alleHinweise` im JS-Kern ihn bildet.
  final List<int> hinweis;

  /// Id des Bausteins, an dem die Korrektur ansetzt.
  final String baustein;

  const Korrektur({
    required this.text,
    required this.hinweis,
    required this.baustein,
  });

  factory Korrektur.ausJson(JsonObjekt j) => Korrektur(
    text: j.text('text'),
    hinweis: j.ganzzahlen('hinweis'),
    baustein: j.text('baustein'),
  );

  Map<String, Object?> alsJson() => {
    'text': text,
    'hinweis': hinweis,
    'baustein': baustein,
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

  /// Die Korrektur des Einzelfehlers, wenn die Lösung einen hat, sonst `null`.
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
