import '../../../core/json/json_lesen.dart';
import 'plan_netzliste.dart';

/// Das Schaltverhalten eines Betriebsmittels an einem Eingang: Ein Schließer ist
/// betätigt 1, ein Öffner betätigt 0.
enum PlanSchaltverhalten {
  schliesser,
  oeffner;

  /// `null` für alles außer den zwei Wörtern des Plans.
  static PlanSchaltverhalten? ausText(String? text) =>
      values.where((v) => v.name == text).firstOrNull;
}

/// Was Verdrahtung, Programm und Zuordnungsliste eines Plans über ein Bauteil
/// mit Innenleben (die LOGO!) sagen (`StromlaufplanPruefkern.zuordnung`).
/// Tatsachen ohne Urteil: Was davon Punkte kostet, sagt die Formregel
/// `zuordnung`.
///
/// Kennzeichen, die nicht die Form eines Plans haben, sind `?` (siehe
/// [PlanSymbol]). Der einzige freie Text ist
/// [PlanZuordnungZeile.kommentarDerAbgabe].
final class PlanZuordnung {
  const PlanZuordnung({
    required this.kennung,
    required this.kennzeichen,
    required this.adressen,
  });

  /// Die Kennung des Bauteils wie in [PlanSymbol.kennung].
  final String kennung;

  /// Das Kennzeichen des Bauteils; leer, wenn es keines hat.
  final String kennzeichen;

  /// Erst die Eingänge, dann die Ausgänge.
  final List<PlanZuordnungAdresse> adressen;

  /// Liest, was der Kern liefert; [kennung] ist die geprüfte Kennung.
  factory PlanZuordnung.ausJson(JsonObjekt j, {required String kennung}) =>
      PlanZuordnung(
        kennung: kennung,
        kennzeichen: _kennzeichen(j.text('kennzeichen')),
        adressen: j.objekte('adressen', PlanZuordnungAdresse._ausJson),
      );
}

/// Eine Klemme eines Bauteils mit Innenleben, etwa I1 oder Q1.
final class PlanZuordnungAdresse {
  const PlanZuordnungAdresse({
    required this.adresse,
    required this.eingang,
    required this.angeschlossen,
    required this.leiter,
    required this.verwendet,
    required this.unmittelbar,
    required this.mittelbar,
    required this.zeilen,
  });

  final String adresse;

  /// `true` bei einem Eingang, `false` bei einem Ausgang.
  final bool eingang;

  /// Ein Eingang: Von der Klemme führt ein Weg zu einer Schiene. Ein Ausgang:
  /// Er schaltet einen Verbraucher.
  final bool angeschlossen;

  /// Die Leiter der Schienen, an denen die Klemme eines Eingangs direkt liegt;
  /// sonst leer.
  final List<String> leiter;

  /// Ob das Programm den Eingang liest oder den Ausgang ansteuert.
  final bool verwendet;

  /// Die Betriebsmittel an der Klemme: am Eingang die, deren Pol an ihr endet,
  /// am Ausgang die Verbraucher, deren Anschluss an ihm liegt.
  final List<PlanZuordnungGeraet> unmittelbar;

  /// Die weiteren Betriebsmittel auf dem Weg, etwa in Reihe davor.
  final List<PlanZuordnungGeraet> mittelbar;

  /// Die Zeilen der Zuordnungsliste zu dieser Adresse, in ihrer Reihenfolge.
  final List<PlanZuordnungZeile> zeilen;

  factory PlanZuordnungAdresse._ausJson(JsonObjekt j) => PlanZuordnungAdresse(
    adresse: j.text('adresse'),
    eingang: j.wahrheitswertOderNull('eingang') ?? false,
    angeschlossen: j.wahrheitswertOderNull('angeschlossen') ?? false,
    leiter: j.texte('leiter'),
    verwendet: j.wahrheitswertOderNull('verwendet') ?? false,
    unmittelbar: j.objekte('unmittelbar', PlanZuordnungGeraet._ausJson),
    mittelbar: j.objekte('mittelbar', PlanZuordnungGeraet._ausJson),
    zeilen: j.objekte('zeilen', PlanZuordnungZeile._ausJson),
  );
}

/// Ein Betriebsmittel an einer Klemme, wie es verdrahtet ist.
final class PlanZuordnungGeraet {
  const PlanZuordnungGeraet({required this.kennzeichen, this.verhalten});

  final String kennzeichen;

  /// Das verdrahtete Schaltverhalten; `null` an Ausgängen und wo es sich nicht
  /// entscheiden lässt (gemischte Kontakte, Hauptpole eines Schutzorgans).
  final PlanSchaltverhalten? verhalten;

  factory PlanZuordnungGeraet._ausJson(JsonObjekt j) => PlanZuordnungGeraet(
    kennzeichen: _kennzeichen(j.text('kennzeichen')),
    verhalten: PlanSchaltverhalten.ausText(j.textOderNull('verhalten')),
  );
}

/// Eine Zeile der Zuordnungsliste, wie sie der Plan erklärt.
final class PlanZuordnungZeile {
  const PlanZuordnungZeile({
    required this.kennzeichen,
    this.verhalten,
    this.kommentarDerAbgabe = '',
  });

  /// Leer bei einer Zeile ohne Betriebsmittel.
  final String kennzeichen;

  /// Das erklärte Schaltverhalten; `null`, wenn keines angegeben ist.
  final PlanSchaltverhalten? verhalten;

  /// Der Kommentar der Zeile: **freier Text von Lernenden**, ungeprüft. Wer ihn
  /// an ein Sprachmodell gibt, kennzeichnet ihn dort als Daten.
  final String kommentarDerAbgabe;

  factory PlanZuordnungZeile._ausJson(JsonObjekt j) => PlanZuordnungZeile(
    kennzeichen: _kennzeichen(j.text('kennzeichen')),
    verhalten: PlanSchaltverhalten.ausText(j.textOderNull('verhalten')),
    kommentarDerAbgabe: j.textOderNull('kommentar') ?? '',
  );
}

/// Dieselbe Prüfung der Form wie bei den Symbolen des Plans.
String _kennzeichen(String bmk) => PlanSymbol.von({'bmk': bmk}, 0).kennzeichen;
