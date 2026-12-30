import 'json_lesen.dart';
import 'schaltung.dart';
import 'zeitablauf.dart';

/// Ein Eingang der Anlage (Taster oder Schalter).
class Eingang {
  final String id;
  final String? name;

  /// `taster_schliesser`, `taster_oeffner` oder `schalter`; die Gültigkeit
  /// prüft der Prüfkern.
  final String art;
  final String? text;

  const Eingang({required this.id, this.name, required this.art, this.text});

  factory Eingang.ausJson(JsonObjekt j) => Eingang(
    id: j.text('id'),
    name: j.textOderNull('name'),
    art: j.text('art'),
    text: j.textOderNull('text'),
  );

  Map<String, Object?> alsJson() => {
    'id': id,
    'name': ?name,
    'art': art,
    'text': ?text,
  };
}

/// Ein Ausgang der Anlage (Antrieb, Lampe, ...).
class Ausgang {
  final String id;
  final String? name;
  final String? text;

  /// `false`: Die Lehrkraft hat entschieden, dass die Anforderung „läuft nur
  /// mit Befehl an“ für diesen Ausgang fehlen darf. `null`: nicht entschieden.
  final bool? anlaufschutz;

  const Ausgang({required this.id, this.name, this.text, this.anlaufschutz});

  factory Ausgang.ausJson(JsonObjekt j) => Ausgang(
    id: j.text('id'),
    name: j.textOderNull('name'),
    text: j.textOderNull('text'),
    anlaufschutz: j.wahrheitswertOderNull('anlaufschutz'),
  );

  /// Der Name, unter dem Lernende den Ausgang kennen.
  String get anzeigename {
    final n = name;
    return n == null || n.isEmpty ? id : n;
  }

  Map<String, Object?> alsJson() => {
    'id': id,
    'name': ?name,
    'text': ?text,
    'anlaufschutz': ?anlaufschutz,
  };
}

/// Wie Berichte und Antworten eine Anforderung nennen: mit ihrem Text, ohne
/// Text (oder bei leerem Text) mit ihrer Id.
String anforderungsName(String id, String? text) =>
    (text == null || text.isEmpty) ? id : text;

/// Eine Anforderung an die Schaltung.
class Anforderung {
  final String id;

  /// `immer`, `erreichbar` oder `zeitablauf`; die Gültigkeit prüft der
  /// Prüfkern.
  final String art;

  /// Leer bei `zeitablauf`, das statt eines Ausdrucks [zeitablauf] hat.
  final String ausdruck;

  /// Die Felder `beginn`, `ein`, `ablauf` und `erwartet` einer Anforderung der
  /// Art `zeitablauf`, wie gelesen; sonst leer.
  final Map<String, Object?> zeitablauf;
  final int punkte;
  final List<String> setztVoraus;

  final String? text;

  String get name => anforderungsName(id, text);

  const Anforderung({
    required this.id,
    required this.art,
    this.ausdruck = '',
    this.zeitablauf = const {},
    this.punkte = 0,
    this.setztVoraus = const [],
    this.text,
  });

  factory Anforderung.ausJson(JsonObjekt j) {
    final id = j.text('id');
    final art = j.text('art');
    final istAblauf = art == artZeitablauf;
    return Anforderung(
      id: id,
      art: art,
      ausdruck: istAblauf
          ? j.textOderNull('ausdruck') ?? ''
          : j.text('ausdruck'),
      zeitablauf: istAblauf ? liesZeitablauf(j, id) : const {},
      punkte: j.ganzzahl('punkte', vorgabe: 0),
      setztVoraus: j.texte('setzt_voraus'),
      text: j.textOderNull('text'),
    );
  }

  Map<String, Object?> alsJson() => {
    'id': id,
    'art': art,
    if (art != artZeitablauf || ausdruck.isNotEmpty) 'ausdruck': ausdruck,
    ...zeitablauf,
    'punkte': punkte,
    if (setztVoraus.isNotEmpty) 'setzt_voraus': setztVoraus,
    'text': ?text,
  };
}

/// Was Lernende sehen dürfen. Jeder Schalter hat bewusst keinen Vorgabewert:
/// `null` heißt, die Lehrkraft hat nicht entschieden, und die Aufgabenprüfung
/// meldet es.
class Anzeige {
  final bool? feedback;
  final bool? musterloesung;
  final bool? export;

  /// Vollbild-Knopf im Editor. Er wirkt nur im Element (der Rahmen braucht
  /// `allowfullscreen`); in der STACK-Frage legt STACK den Rahmen an, und der
  /// Browser lehnte die Anfrage ab.
  final bool? vollbild;

  /// Schalter, die diese Fassung nicht kennt (etwa neuere); sie gehen
  /// unverändert mit, damit eine Logikaufgabe beim Lesen und Schreiben nichts
  /// verliert.
  final Map<String, Object?> weitere;

  const Anzeige({
    this.feedback,
    this.musterloesung,
    this.export,
    this.vollbild,
    this.weitere = const {},
  });

  static const _bekannt = {'feedback', 'musterloesung', 'export', 'vollbild'};

  factory Anzeige.ausJson(JsonObjekt j) => Anzeige(
    feedback: j.wahrheitswertOderNull('feedback'),
    musterloesung: j.wahrheitswertOderNull('musterloesung'),
    export: j.wahrheitswertOderNull('export'),
    vollbild: j.wahrheitswertOderNull('vollbild'),
    weitere: Map.unmodifiable(j.ohne(_bekannt)),
  );

  Map<String, Object?> alsJson() => {
    'feedback': ?feedback,
    'musterloesung': ?musterloesung,
    'export': ?export,
    'vollbild': ?vollbild,
    ...weitere,
  };
}

/// Eine Schaltung, die die Aufgabe nicht voll lösen soll (oder darf): ein
/// Fall für die Tests der Aufgabe und ein Testfall der STACK-Frage. Nur für
/// Lehrkräfte; Lernende bekommen sie nie.
class Gegenprobe {
  final String name;
  final Schaltung schaltung;

  /// Die Punkte, die die Lehrkraft für diese Schaltung festgelegt hat (Soll);
  /// `null`: nichts festgelegt, dann zeigt die Bewertung, was die Schaltung
  /// zeigen soll.
  final int? punkte;

  const Gegenprobe(this.name, this.schaltung, {this.punkte});

  factory Gegenprobe.ausJson(JsonObjekt j) => Gegenprobe(
    j.text('name'),
    j.objektOderNull('schaltung', Schaltung.ausJson) ??
        (throw const LogikFormatFehler('gegenproben[].schaltung fehlt.')),
    punkte: j.ganzzahlOderNull('punkte'),
  );

  Map<String, Object?> alsJson() => {
    'name': name,
    'schaltung': schaltung.alsJson(),
    'punkte': ?punkte,
  };
}

/// Eine Logikaufgabe (Format: README des Baukastens, Aufgabenformat).
class Logikaufgabe {
  final String? titel;
  final String? aufgabentext;
  final List<Eingang> eingaenge;
  final List<Ausgang> ausgaenge;
  final List<Anforderung> anforderungen;
  final Anzeige anzeige;
  final Schaltung? ausgangsstellung;
  final Schaltung? musterloesung;
  final List<Gegenprobe> gegenproben;

  /// Ob Lernende die Ausgangsstellung nicht ändern können: Bausteine, Eingänge
  /// und Ausgänge der Ausgangsstellung lassen sich nicht verschieben, löschen
  /// oder umbeschriften, ihre Leitungen und Negationen nicht ändern. Der
  /// Editor leitet die gesperrten Teile aus der Ausgangsstellung ab; in der
  /// Schaltung steht nichts davon, und die Bewertung kennt die Option nicht.
  final bool vorgabeGesperrt;

  /// Ob die Aufgabe die Zeitbausteine anbietet. Ohne das sind ihre Typen
  /// unbekannt.
  final bool zeitbausteine;

  const Logikaufgabe({
    this.titel,
    this.aufgabentext,
    required this.eingaenge,
    required this.ausgaenge,
    this.anforderungen = const [],
    this.anzeige = const Anzeige(),
    this.ausgangsstellung,
    this.musterloesung,
    this.gegenproben = const [],
    this.vorgabeGesperrt = false,
    this.zeitbausteine = false,
  });

  /// Ob es etwas zu bewerten gibt: Musterlösung und Anforderungen sind da. Ein
  /// Element darf ohne eines von beiden entstehen (reine Übung), dann gibt es
  /// keine Aufgabenprüfung zu bestehen; eine Frage braucht beides.
  bool get bewertbar => musterloesung != null && anforderungen.isNotEmpty;

  /// Liest eine Aufgabe aus dem Text einer `aufgabe.json`. Wirft
  /// [LogikFormatFehler] mit Stellenangabe, wenn der Text keine Aufgabe ist.
  factory Logikaufgabe.ausJsonText(String text) => Logikaufgabe.ausJson(
    JsonObjekt.von(jsonDecodeOderFehler(text), 'Aufgabe'),
  );

  factory Logikaufgabe.ausJson(JsonObjekt j) => Logikaufgabe(
    titel: j.textOderNull('titel'),
    aufgabentext: j.textOderNull('aufgabentext'),
    eingaenge: j.objekte('eingaenge', Eingang.ausJson, pflicht: true),
    ausgaenge: j.objekte('ausgaenge', Ausgang.ausJson, pflicht: true),
    anforderungen: j.objekte('anforderungen', Anforderung.ausJson),
    anzeige: j.objektOderNull('anzeige', Anzeige.ausJson) ?? const Anzeige(),
    ausgangsstellung: j.objektOderNull('ausgangsstellung', Schaltung.ausJson),
    musterloesung: j.objektOderNull('musterloesung', Schaltung.ausJson),
    gegenproben: j.objekte('gegenproben', Gegenprobe.ausJson),
    vorgabeGesperrt: j.wahrheitswertOderNull('vorgabe_gesperrt') ?? false,
    zeitbausteine: j.wahrheitswertOderNull('zeitbausteine') ?? false,
  );

  Map<String, Object?> alsJson() => {
    'titel': ?titel,
    'aufgabentext': ?aufgabentext,
    'eingaenge': [for (final e in eingaenge) e.alsJson()],
    'ausgaenge': [for (final a in ausgaenge) a.alsJson()],
    'anforderungen': [for (final a in anforderungen) a.alsJson()],
    'anzeige': anzeige.alsJson(),
    // Nur eine gesetzte Option steht in der Datei: Ältere Aufgaben bleiben, wie
    // sie waren.
    if (vorgabeGesperrt) 'vorgabe_gesperrt': true,
    if (zeitbausteine) 'zeitbausteine': true,
    'ausgangsstellung': ?ausgangsstellung?.alsJson(),
    'musterloesung': ?musterloesung?.alsJson(),
    if (gegenproben.isNotEmpty)
      'gegenproben': [for (final g in gegenproben) g.alsJson()],
  };
}
