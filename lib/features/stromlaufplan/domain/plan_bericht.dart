import '../../../core/json/json_lesen.dart';

/// Ein Schritt eines Gegenbeispiels: Die Quelle [quelle] (ab 1, die Stelle in
/// [PlanBericht.quellen]) wechselt auf [wert] (1 betätigt, ausgelöst oder
/// abgelaufen, 0 losgelassen oder zurückgesetzt).
class PlanSchritt {
  final int quelle;
  final int wert;

  /// Nur wenn der Schritt wegen eines Wettlaufs mehrere Endstände hat: die
  /// Nummer des Endstands (ab 1), den das Gegenbeispiel meint.
  final int? endstand;

  const PlanSchritt(this.quelle, this.wert, {this.endstand});

  factory PlanSchritt.ausZahlen(List<int> zahlen) => switch (zahlen) {
    [final quelle, final wert] => PlanSchritt(quelle, wert),
    [final quelle, final wert, final endstand] => PlanSchritt(
      quelle,
      wert,
      endstand: endstand,
    ),
    _ => throw const FormatFehler(
      'Ein Schritt eines Ablaufs besteht aus Quelle, Wert und höchstens der '
      'Nummer des Endstands.',
    ),
  };
}

/// Ein Verstoß gegen eine Formregel: die Kennungen der Bauteile, an denen er
/// sich zeigt (der Editor wählt sie aus), und der Satz für die Lernenden.
class PlanVerstoss {
  final List<String> bauteile;
  final String text;

  const PlanVerstoss({required this.bauteile, required this.text});

  factory PlanVerstoss.ausJson(JsonObjekt j) =>
      PlanVerstoss(bauteile: j.texte('bauteile'), text: j.text('text'));
}

/// Eine Quelle der Suche, wie der Bericht sie nennt: eine Betätigung, ein
/// Schutzorgan oder ein Zeitrelais, das die Aufgabe nennt, oder eine Betätigung
/// oder ein Zeitrelais im Plan, das sie nicht nennt ([fremd]).
class PlanQuelle {
  /// Wie Gegenbeispiele sie nennen: das Kennzeichen, ohne Kennzeichen Art und
  /// Strompfad.
  final String name;

  /// Das Kennzeichen, leer bei einem Betriebsmittel ohne.
  final String kennzeichen;

  /// Die Kennung des Hauptsymbols im Plan, `null` bei einem Betriebsmittel der
  /// Aufgabe, das der Plan nicht hat.
  final String? bauteil;
  final String art;

  /// `bet` (Betätigung), `ausg` (Schutzorgan) oder `zeit` (Zeitrelais); in
  /// einem Plan mit Zeitbausteinen auch `innen` (ein Baustein, dessen Zeit
  /// abläuft) und `uhr` (Schaltuhren; im Ablauf ist der Wert die Nummer des
  /// Übergangs ab 1, 0 das Ende eines Impulses).
  final String ort;
  final bool fremd;

  const PlanQuelle({
    required this.name,
    required this.kennzeichen,
    required this.bauteil,
    required this.art,
    required this.ort,
    required this.fremd,
  });

  factory PlanQuelle.ausJson(JsonObjekt j) => PlanQuelle(
    name: j.text('name'),
    kennzeichen: j.text('kennzeichen'),
    bauteil: j.textOderNull('bauteil'),
    art: j.text('art'),
    ort: j.text('ort'),
    fremd: j.wahrheitswertOderNull('fremd') ?? false,
  );
}

/// Ein Hauptsymbol im Plan, das zu einem fehlenden Betriebsmittel passen
/// könnte: eine zulässige Art, aber kein Betriebsmittel der Aufgabe.
class PlanKandidat {
  /// Die Kennung des Bauteils im Plan.
  final String bauteil;

  /// Sein fremdes Kennzeichen, leer ohne Kennzeichen.
  final String kennzeichen;

  /// Seine Art; bei mehreren zulässigen Arten nicht immer die, die die Aufgabe
  /// zuerst nennt.
  final String? art;

  const PlanKandidat({
    required this.bauteil,
    required this.kennzeichen,
    this.art,
  });

  factory PlanKandidat.ausJson(JsonObjekt j) => PlanKandidat(
    bauteil: j.text('bauteil'),
    kennzeichen: j.text('kennzeichen'),
    art: j.textOderNull('art'),
  );
}

/// Ein Betriebsmittel der Aufgabe, das der Plan nicht (mit einer zulässigen Art)
/// hat, mit dem, was der Plan dazu enthält. Tatsachen für die Rückmeldung: Sie ordnen
/// kein Bauteil zu, und keine Punkte hängen daran.
class PlanFehlendes {
  final String kennzeichen;

  /// Die Art, die die Aufgabe nennt.
  final String art;

  /// Die weiteren Arten, die die Aufgabe unter diesem Kennzeichen zulässt.
  final List<String> auchZulaessig;

  /// Der Satz dazu, wenn unter dem Kennzeichen etwas anderes steht (andere Art,
  /// nur Kontakte), sonst `null`.
  final String? abweichung;

  /// Die Kennungen der Bauteile unter dem Kennzeichen.
  final List<String> bauteile;
  final List<PlanKandidat> kandidaten;

  const PlanFehlendes({
    required this.kennzeichen,
    required this.art,
    this.auchZulaessig = const [],
    this.abweichung,
    required this.bauteile,
    required this.kandidaten,
  });

  factory PlanFehlendes.ausJson(JsonObjekt j) => PlanFehlendes(
    kennzeichen: j.text('kennzeichen'),
    art: j.text('art'),
    auchZulaessig: j.texte('auch_zulaessig'),
    abweichung: j.textOderNull('abweichung'),
    bauteile: j.texte('bauteile'),
    kandidaten: j.objekte('kandidaten', PlanKandidat.ausJson),
  );
}

/// Ergebnis einer Zeile des Berichts. Die erste Zeile eines Berichts ist die
/// eingebaute Anforderung „stabil“ (schwingt nicht, 0 Punkte).
class PlanErgebnis {
  final String id;
  final String? text;
  final int punkte;

  /// `immer`, `erreichbar`, `zeitablauf` oder `form`; die Zeile „stabil“ hat
  /// keine Art.
  final String? art;
  final String? kategorie;

  /// Nur bei Formzeilen: die Regel.
  final String? regel;
  final bool erfuellt;
  final int erreicht;

  /// Nur bei verletzter „immer“-Anforderung (und bei „stabil“, wenn der Plan
  /// schwingt): die Quellen, die beim Einschalten auf Ein stehen, der Ablauf
  /// und der nachgespielte Ablauf in Worten.
  final List<int>? start;
  final List<PlanSchritt>? ablauf;
  final List<String>? gegenbeispiel;

  /// Nur wenn schon das Einschalten wegen eines Wettlaufs mehrere Endstände hat:
  /// die Nummer des Endstands (ab 1), den das Gegenbeispiel meint.
  final int? startEndstand;

  /// Nur bei „stabil“, wenn der Plan schwingt: die schwingenden Betriebsmittel.
  final List<String>? schwingend;

  /// Nur bei Verhaltenszeilen, die ein Betriebsmittel nennen, das der Plan nicht
  /// (oder mit einer nicht zulässigen Art) hat: dessen Kennzeichen.
  final List<String>? fehlt;

  /// Nur bei Formzeilen: die Verstöße.
  final List<PlanVerstoss>? verstoesse;

  /// Erfüllt, aber ohne Punkte, weil eine Voraussetzung fehlt.
  final bool nichtAngerechnet;
  final String? grund;
  final String? grundId;

  /// Nur bei [nichtAngerechnet]: was die Zeile ohne ihre Voraussetzung zählte,
  /// bei Formzeilen also nach Abzug der Verstöße. 0, wenn auch dann nichts
  /// zählte: Der Plan schwingt, oder die Bedingung der Zeile tritt nie ein.
  final int? erreichtOhneVoraussetzung;

  /// Wie Berichte und Antworten die Zeile nennen: mit ihrem Text, ohne Text
  /// (oder bei leerem Text) mit ihrer Id.
  String get name => (text == null || text!.isEmpty) ? id : text!;

  const PlanErgebnis({
    required this.id,
    this.text,
    required this.punkte,
    this.art,
    this.kategorie,
    this.regel,
    required this.erfuellt,
    required this.erreicht,
    this.start,
    this.ablauf,
    this.gegenbeispiel,
    this.startEndstand,
    this.schwingend,
    this.fehlt,
    this.verstoesse,
    this.nichtAngerechnet = false,
    this.grund,
    this.grundId,
    this.erreichtOhneVoraussetzung,
  });

  factory PlanErgebnis.ausJson(JsonObjekt j) => PlanErgebnis(
    id: j.text('id'),
    text: j.textOderNull('text'),
    punkte: j.ganzzahl('punkte'),
    art: j.textOderNull('art'),
    kategorie: j.textOderNull('kategorie'),
    regel: j.textOderNull('regel'),
    erfuellt: j.wahrheitswertOderNull('erfuellt') ?? false,
    erreicht: j.ganzzahl('erreicht'),
    start: j.hat('start') ? j.ganzzahlen('start') : null,
    ablauf: j.hat('ablauf')
        ? List.unmodifiable(
            j.ganzzahlListen('ablauf').map(PlanSchritt.ausZahlen),
          )
        : null,
    gegenbeispiel: j.hat('gegenbeispiel') ? j.texte('gegenbeispiel') : null,
    startEndstand: j.hat('start_endstand')
        ? j.ganzzahl('start_endstand')
        : null,
    schwingend: j.hat('schwingend') ? j.texte('schwingend') : null,
    fehlt: j.hat('fehlt') ? j.texte('fehlt') : null,
    verstoesse: j.hat('verstoesse')
        ? j.objekte('verstoesse', PlanVerstoss.ausJson)
        : null,
    nichtAngerechnet: j.wahrheitswertOderNull('nicht_angerechnet') ?? false,
    grund: j.textOderNull('grund'),
    grundId: j.textOderNull('grund_id'),
    erreichtOhneVoraussetzung: j.hat('erreicht_ohne_voraussetzung')
        ? j.ganzzahl('erreicht_ohne_voraussetzung')
        : null,
  );
}

/// Bericht zu einem bewerteten Plan.
class PlanBericht {
  /// Ob der Plan zur Aufgabe passt und bewertet werden konnte.
  final bool gueltig;
  final List<String> fehler;
  final int punkte;
  final int hoechstpunkte;
  final bool schwingt;
  final int zustaende;

  /// Was an der Aufgabe oder am Plan auffällt, ohne die Punkte zu ändern: ein
  /// Betriebsmittel der Aufgabe, das der Plan nicht hat, und Diagnosen zu
  /// Verbrauchern, die nie erregt werden.
  final List<String> hinweise;

  /// Die Quellen der Suche für diesen Plan; die Nummern in `start` und
  /// `ablauf` der Zeilen zählen ab 1 in dieser Liste. Zuerst kommen die der
  /// Aufgabe in deren Reihenfolge, danach die fremden des Plans. Leer, wenn der
  /// Plan Fehler hat.
  final List<PlanQuelle> quellen;

  /// Die Betriebsmittel der Aufgabe, die dem Plan fehlen, in der Reihenfolge der
  /// Aufgabe. Leer, wenn der Plan Fehler hat.
  final List<PlanFehlendes> fehlende;
  final List<PlanErgebnis> ergebnisse;

  /// Ob die Suche die Grenze der untersuchten Zustände erreicht hat
  /// (`PlanPruef.GRENZE`) oder ein einzelner Schritt zu viele mögliche Zustände
  /// hat (`PlanSim.MAX_ZUSTAENDE`): Der Plan ist dann ungültig, bekommt 0 Punkte, und
  /// [fehler] nennt den Grund. Das ist nicht „der Plan tut nichts“, sondern „der
  /// Plan lässt sich nicht prüfen“. Andere ungültige Berichte haben 0 Zustände.
  bool get zuGrossZumPruefen => !gueltig && zustaende > 0;

  const PlanBericht({
    required this.gueltig,
    required this.fehler,
    required this.punkte,
    required this.hoechstpunkte,
    required this.schwingt,
    required this.zustaende,
    required this.hinweise,
    required this.quellen,
    this.fehlende = const [],
    required this.ergebnisse,
  });

  factory PlanBericht.ausJson(JsonObjekt j) => PlanBericht(
    gueltig: j.wahrheitswertOderNull('gueltig') ?? false,
    fehler: j.texte('fehler'),
    punkte: j.ganzzahl('punkte'),
    hoechstpunkte: j.ganzzahl('hoechstpunkte'),
    schwingt: j.wahrheitswertOderNull('schwingt') ?? false,
    zustaende: j.ganzzahl('zustaende'),
    hinweise: j.texte('hinweise'),
    quellen: j.objekte('quellen', PlanQuelle.ausJson),
    fehlende: j.objekte('fehlende', PlanFehlendes.ausJson),
    ergebnisse: j.objekte('ergebnisse', PlanErgebnis.ausJson),
  );
}

/// Das Ergebnis einer Formregel für einen Plan.
class FormregelErgebnis {
  final List<PlanVerstoss> verstoesse;

  /// Wie viele Einheiten die Regel gesehen hat; ohne sie gibt die Formzeile
  /// einer Aufgabe keine Punkte.
  final int beurteilt;

  const FormregelErgebnis({required this.verstoesse, required this.beurteilt});

  factory FormregelErgebnis.ausJson(JsonObjekt j) => FormregelErgebnis(
    verstoesse: j.objekte('verstoesse', PlanVerstoss.ausJson),
    beurteilt: j.ganzzahl('beurteilt'),
  );
}

/// Die Formregeln (`kennzeichen`, `anschluesse`, `strompfade`, `absicherung`,
/// `motorschutz`, `zeitrelais`, `geraeteart`, `zuordnung`) für einen Plan.
class PlanFormregeln {
  /// Ob der Plan lesbar ist; sonst nennt [fehler] die Gründe und [regeln] ist leer.
  final bool gueltig;
  final List<String> fehler;
  final Map<String, FormregelErgebnis> regeln;

  const PlanFormregeln({
    required this.gueltig,
    required this.fehler,
    required this.regeln,
  });

  factory PlanFormregeln.ausJson(JsonObjekt j) {
    final roh = j.objektOderNull('regeln', (r) => r.ohne(const {})) ?? const {};
    return PlanFormregeln(
      gueltig: j.wahrheitswertOderNull('gueltig') ?? false,
      fehler: j.texte('fehler'),
      regeln: Map.unmodifiable({
        for (final e in roh.entries)
          e.key: FormregelErgebnis.ausJson(
            JsonObjekt.von(e.value, 'regeln.${e.key}'),
          ),
      }),
    );
  }
}
