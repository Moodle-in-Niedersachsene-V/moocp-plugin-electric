import '../../../core/json/json_lesen.dart';
import '../../logik/domain/zeitablauf.dart';
import 'stromlaufplan.dart';

// Alle Klassen dieser Datei behalten Felder, die diese Fassung nicht kennt
// (`weitere`), damit eine Aufgabe beim Lesen und Schreiben nichts verliert,
// auch nicht ein Feld einer neueren Fassung oder das Merkmal `entwurf`.

/// Ein Betriebsmittel, das die Aufgabe nennt. Die Anforderungen sprechen es mit
/// seinem Kennzeichen an; welche Arten es gibt, steht im Kern.
class Betriebsmittel {
  final String kennzeichen;

  /// `taster`, `schuetz`, `motor3` …; die Gültigkeit prüft der Prüfkern.
  final String art;

  /// Weitere Arten, die unter diesem Kennzeichen ebenso richtig sind wie [art];
  /// welche sich zusammen zulassen lassen, prüft der Prüfkern.
  final List<String> auchZulaessig;
  final String? text;

  /// Sollzeit eines Zeitrelais in Sekunden; die Formregel `zeitrelais` prüft
  /// sie nur, wenn sie da ist.
  final num? zeit;

  /// `false`: Die Lehrkraft hat entschieden, dass die Anforderung „läuft nur
  /// mit Befehl an“ für dieses Betriebsmittel fehlen darf. `null`: nicht
  /// entschieden.
  final bool? anlaufschutz;
  final Map<String, Object?> weitere;

  const Betriebsmittel({
    required this.kennzeichen,
    required this.art,
    this.auchZulaessig = const [],
    this.text,
    this.zeit,
    this.anlaufschutz,
    this.weitere = const {},
  });

  static const _bekannt = {
    'kennzeichen',
    'art',
    'auch_zulaessig',
    'text',
    'zeit',
    'anlaufschutz',
  };

  factory Betriebsmittel.ausJson(JsonObjekt j) => Betriebsmittel(
    kennzeichen: j.text('kennzeichen'),
    art: j.text('art'),
    auchZulaessig: j.texte('auch_zulaessig'),
    text: j.textOderNull('text'),
    zeit: j.zahlOderNull('zeit'),
    anlaufschutz: j.wahrheitswertOderNull('anlaufschutz'),
    weitere: Map.unmodifiable(j.ohne(_bekannt)),
  );

  Map<String, Object?> alsJson() => {
    'kennzeichen': kennzeichen,
    'art': art,
    if (auchZulaessig.isNotEmpty) 'auch_zulaessig': auchZulaessig,
    'text': ?text,
    'zeit': ?zeit,
    'anlaufschutz': ?anlaufschutz,
    ...weitere,
  };
}

/// Eine Anforderung an den Plan: eine Verhaltensanforderung (`immer`,
/// `erreichbar`, mit [ausdruck], oder `zeitablauf`, dessen Felder in [weitere]
/// stehen) oder eine Formregel (`form`, mit [regel]).
class PlanAnforderung {
  final String id;

  /// `immer`, `erreichbar`, `zeitablauf` oder `form`; die Gültigkeit prüft der
  /// Prüfkern.
  final String art;
  final String? ausdruck;
  final String? regel;
  final int punkte;

  /// `funktion` oder `sicherheit`; nur zur Gruppierung der Anzeige.
  final String? kategorie;
  final List<String> setztVoraus;
  final String? text;
  final Map<String, Object?> weitere;

  /// Wie Berichte und Antworten die Anforderung nennen: mit ihrem Text, ohne
  /// Text (oder bei leerem Text) mit ihrer Id.
  String get name => (text == null || text!.isEmpty) ? id : text!;

  const PlanAnforderung({
    required this.id,
    required this.art,
    this.ausdruck,
    this.regel,
    this.punkte = 0,
    this.kategorie,
    this.setztVoraus = const [],
    this.text,
    this.weitere = const {},
  });

  static const _bekannt = {
    'id',
    'art',
    'ausdruck',
    'regel',
    'punkte',
    'kategorie',
    'setzt_voraus',
    'text',
  };

  factory PlanAnforderung.ausJson(JsonObjekt j) {
    final id = j.text('id');
    final art = j.text('art');
    if (art == artZeitablauf) liesZeitablauf(j, id);
    return PlanAnforderung(
      id: id,
      art: art,
      ausdruck: j.textOderNull('ausdruck'),
      regel: j.textOderNull('regel'),
      punkte: j.ganzzahl('punkte', vorgabe: 0),
      kategorie: j.textOderNull('kategorie'),
      setztVoraus: j.texte('setzt_voraus'),
      text: j.textOderNull('text'),
      weitere: Map.unmodifiable(j.ohne(_bekannt)),
    );
  }

  Map<String, Object?> alsJson() => {
    'id': id,
    'art': art,
    'ausdruck': ?ausdruck,
    'regel': ?regel,
    'punkte': punkte,
    'kategorie': ?kategorie,
    if (setztVoraus.isNotEmpty) 'setzt_voraus': setztVoraus,
    'text': ?text,
    ...weitere,
  };
}

/// Wie Lernende die Bezeichnungen setzen: `automatisch`, `auswahlliste` oder
/// `freitext` für Kennzeichen, `automatisch` oder `freitext` für Anschlüsse,
/// `automatisch` oder `von_hand` für die Strompfadnummern. Fehlende und
/// unbekannte Angaben gelten als `freitext`, `freitext` und `automatisch`.
class Beschriftung {
  final String kennzeichen;
  final String anschluesse;
  final String strompfade;
  final Map<String, Object?> weitere;

  const Beschriftung({
    this.kennzeichen = 'freitext',
    this.anschluesse = 'freitext',
    this.strompfade = 'automatisch',
    this.weitere = const {},
  });

  static const _bekannt = {'kennzeichen', 'anschluesse', 'strompfade'};

  factory Beschriftung.ausJson(JsonObjekt j) => Beschriftung(
    kennzeichen: j.textOderNull('kennzeichen') ?? 'freitext',
    anschluesse: j.textOderNull('anschluesse') ?? 'freitext',
    strompfade: j.textOderNull('strompfade') ?? 'automatisch',
    weitere: Map.unmodifiable(j.ohne(_bekannt)),
  );

  Map<String, Object?> alsJson() => {
    'kennzeichen': kennzeichen,
    'anschluesse': anschluesse,
    'strompfade': strompfade,
    ...weitere,
  };
}

/// Was Lernende sehen und tun dürfen. Jeder Schalter hat bewusst keinen
/// Vorgabewert: `null` heißt, die Lehrkraft hat nicht entschieden, und die
/// Aufgabenprüfung meldet es.
class PlanAnzeige {
  final bool? feedback;
  final bool? musterloesung;
  final bool? export;
  final bool? zwischenablage;
  final bool? vollbild;
  final Map<String, Object?> weitere;

  const PlanAnzeige({
    this.feedback,
    this.musterloesung,
    this.export,
    this.zwischenablage,
    this.vollbild,
    this.weitere = const {},
  });

  static const _bekannt = {
    'feedback',
    'musterloesung',
    'export',
    'zwischenablage',
    'vollbild',
  };

  factory PlanAnzeige.ausJson(JsonObjekt j) => PlanAnzeige(
    feedback: j.wahrheitswertOderNull('feedback'),
    musterloesung: j.wahrheitswertOderNull('musterloesung'),
    export: j.wahrheitswertOderNull('export'),
    zwischenablage: j.wahrheitswertOderNull('zwischenablage'),
    vollbild: j.wahrheitswertOderNull('vollbild'),
    weitere: Map.unmodifiable(j.ohne(_bekannt)),
  );

  Map<String, Object?> alsJson() => {
    'feedback': ?feedback,
    'musterloesung': ?musterloesung,
    'export': ?export,
    'zwischenablage': ?zwischenablage,
    'vollbild': ?vollbild,
    ...weitere,
  };
}

/// Ein Plan, den die Aufgabe nicht voll lösen soll (oder darf): ein Fall für
/// die Tests der Aufgabe und ein Testfall der STACK-Frage. Nur für Lehrkräfte.
class PlanGegenprobe {
  final String name;
  final Stromlaufplan schaltung;

  /// Die Punkte, die die Lehrkraft für diesen Plan festgelegt hat (Soll);
  /// `null`: nichts festgelegt.
  final int? punkte;
  final Map<String, Object?> weitere;

  const PlanGegenprobe(
    this.name,
    this.schaltung, {
    this.punkte,
    this.weitere = const {},
  });

  static const _bekannt = {'name', 'schaltung', 'punkte'};

  factory PlanGegenprobe.ausJson(JsonObjekt j) => PlanGegenprobe(
    j.text('name'),
    j.objektOderNull('schaltung', Stromlaufplan.ausJson) ??
        (throw const FormatFehler('gegenproben[].schaltung fehlt.')),
    punkte: j.ganzzahlOderNull('punkte'),
    weitere: Map.unmodifiable(j.ohne(_bekannt)),
  );

  Map<String, Object?> alsJson() => {
    'name': name,
    'schaltung': schaltung.alsJson(),
    'punkte': ?punkte,
    ...weitere,
  };
}

/// Eine Stromlaufplanaufgabe (Format: docs/design.md).
class Stromlaufplanaufgabe {
  final String? titel;
  final String? aufgabentext;
  final List<Betriebsmittel> betriebsmittel;
  final List<PlanAnforderung> anforderungen;
  final Beschriftung beschriftung;

  /// Ob die Vorgabe für Lernende gesperrt ist (nicht änderbar).
  final bool vorgabeGesperrt;

  /// Ob die Aufgabe für die LOGO! die Zeitbausteine anbietet.
  final bool zeitbausteine;
  final PlanAnzeige anzeige;

  /// Die Vorgabe, mit der Lernende beginnen.
  final Stromlaufplan? ausgangsstellung;
  final Stromlaufplan? musterloesung;
  final List<PlanGegenprobe> gegenproben;
  final Map<String, Object?> weitere;

  const Stromlaufplanaufgabe({
    this.titel,
    this.aufgabentext,
    required this.betriebsmittel,
    this.anforderungen = const [],
    this.beschriftung = const Beschriftung(),
    this.vorgabeGesperrt = false,
    this.zeitbausteine = false,
    this.anzeige = const PlanAnzeige(),
    this.ausgangsstellung,
    this.musterloesung,
    this.gegenproben = const [],
    this.weitere = const {},
  });

  /// Liest eine Aufgabe aus dem Text einer `aufgabe.json`. Wirft
  /// [FormatFehler] mit Stellenangabe, wenn der Text keine Aufgabe ist.
  factory Stromlaufplanaufgabe.ausJsonText(String text) =>
      Stromlaufplanaufgabe.ausJson(
        JsonObjekt.von(jsonDecodeOderFehler(text), 'Aufgabe'),
      );

  static const _bekannt = {
    'titel',
    'aufgabentext',
    'betriebsmittel',
    'anforderungen',
    'beschriftung',
    'vorgabe_gesperrt',
    'zeitbausteine',
    'anzeige',
    'ausgangsstellung',
    'musterloesung',
    'gegenproben',
  };

  factory Stromlaufplanaufgabe.ausJson(JsonObjekt j) => Stromlaufplanaufgabe(
    titel: j.textOderNull('titel'),
    aufgabentext: j.textOderNull('aufgabentext'),
    betriebsmittel: j.objekte(
      'betriebsmittel',
      Betriebsmittel.ausJson,
      pflicht: true,
    ),
    anforderungen: j.objekte('anforderungen', PlanAnforderung.ausJson),
    beschriftung:
        j.objektOderNull('beschriftung', Beschriftung.ausJson) ??
        const Beschriftung(),
    vorgabeGesperrt: j.wahrheitswertOderNull('vorgabe_gesperrt') ?? false,
    zeitbausteine: j.wahrheitswertOderNull('zeitbausteine') ?? false,
    anzeige:
        j.objektOderNull('anzeige', PlanAnzeige.ausJson) ?? const PlanAnzeige(),
    ausgangsstellung: j.objektOderNull(
      'ausgangsstellung',
      Stromlaufplan.ausJson,
    ),
    musterloesung: j.objektOderNull('musterloesung', Stromlaufplan.ausJson),
    gegenproben: j.objekte('gegenproben', PlanGegenprobe.ausJson),
    weitere: Map.unmodifiable(j.ohne(_bekannt)),
  );

  /// Ob ein Plan der Aufgabe (Vorgabe, Musterlösung oder Gegenprobe) eine LOGO!
  /// enthält. Nur dann tragen STACK-Frage und Element ihren Kern und den Editor
  /// für ihr Programm.
  bool get enthaeltLogo => [
    ?ausgangsstellung,
    ?musterloesung,
    for (final g in gegenproben) g.schaltung,
  ].any((p) => p.bauteile.any((b) => b['typ'] == _logoTyp));

  /// Ob eine Anforderung einen Ablauf mit Zeitpunkten beschreibt. Nur dann
  /// tragen STACK-Frage und Element `zeitablauf.js`.
  bool get enthaeltZeitablauf =>
      anforderungen.any((a) => a.art == artZeitablauf);

  /// Der Bauteiltyp der LOGO! (`PlanLogo.TYP`).
  static const _logoTyp = 'logo';

  Map<String, Object?> alsJson() => {
    'titel': ?titel,
    'aufgabentext': ?aufgabentext,
    'betriebsmittel': [for (final b in betriebsmittel) b.alsJson()],
    'anforderungen': [for (final a in anforderungen) a.alsJson()],
    'beschriftung': beschriftung.alsJson(),
    'vorgabe_gesperrt': vorgabeGesperrt,
    if (zeitbausteine) 'zeitbausteine': true,
    'anzeige': anzeige.alsJson(),
    'ausgangsstellung': ?ausgangsstellung?.alsJson(),
    'musterloesung': ?musterloesung?.alsJson(),
    if (gegenproben.isNotEmpty)
      'gegenproben': [for (final g in gegenproben) g.alsJson()],
    ...weitere,
  };
}
