import 'json_lesen.dart';
import 'schaltung.dart';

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

/// Eine Anforderung an die Schaltung.
class Anforderung {
  final String id;

  /// `immer` oder `erreichbar`; die Gültigkeit prüft der Prüfkern.
  final String art;
  final String ausdruck;
  final int punkte;
  final List<String> setztVoraus;
  final String? text;

  const Anforderung({
    required this.id,
    required this.art,
    required this.ausdruck,
    this.punkte = 0,
    this.setztVoraus = const [],
    this.text,
  });

  factory Anforderung.ausJson(JsonObjekt j) => Anforderung(
    id: j.text('id'),
    art: j.text('art'),
    ausdruck: j.text('ausdruck'),
    punkte: j.ganzzahl('punkte', vorgabe: 0),
    setztVoraus: j.texte('setzt_voraus'),
    text: j.textOderNull('text'),
  );

  Map<String, Object?> alsJson() => {
    'id': id,
    'art': art,
    'ausdruck': ausdruck,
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

  const Anzeige({this.feedback, this.musterloesung, this.export});

  factory Anzeige.ausJson(JsonObjekt j) => Anzeige(
    feedback: j.wahrheitswertOderNull('feedback'),
    musterloesung: j.wahrheitswertOderNull('musterloesung'),
    export: j.wahrheitswertOderNull('export'),
  );

  Map<String, Object?> alsJson() => {
    'feedback': ?feedback,
    'musterloesung': ?musterloesung,
    'export': ?export,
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

  const Logikaufgabe({
    this.titel,
    this.aufgabentext,
    required this.eingaenge,
    required this.ausgaenge,
    this.anforderungen = const [],
    this.anzeige = const Anzeige(),
    this.ausgangsstellung,
    this.musterloesung,
  });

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
  );

  Map<String, Object?> alsJson() => {
    'titel': ?titel,
    'aufgabentext': ?aufgabentext,
    'eingaenge': [for (final e in eingaenge) e.alsJson()],
    'ausgaenge': [for (final a in ausgaenge) a.alsJson()],
    'anforderungen': [for (final a in anforderungen) a.alsJson()],
    'anzeige': anzeige.alsJson(),
    'ausgangsstellung': ?ausgangsstellung?.alsJson(),
    'musterloesung': ?musterloesung?.alsJson(),
  };
}
