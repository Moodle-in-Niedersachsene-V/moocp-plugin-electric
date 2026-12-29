import '../../../core/engine/engine_liste.dart';
import '../../../core/moodle/element_tausch.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_element_datei.dart';

export '../../../core/moodle/element_tausch.dart';

/// Der Austausch der Engine für Stromlaufplanaufgaben auf Seiten.
ElementTausch<Stromlaufplanaufgabe> planElementTausch(
  PlanElementErzeuger erzeuger, {
  List<EngineEintrag> liste = engineListe,
}) => ElementTausch(
  blockId: planElementBlock,
  lies: aufgabeAusElement,
  angaben: (a) => (
    titel: a.titel,
    aufgabentext: a.aufgabentext,
    herunterladen: a.anzeige.export == true,
    vollbild: a.anzeige.vollbild == true,
  ),
  erzeuge:
      (
        a, {
        required json,
        required stamm,
        required abgabe,
        required engineStand,
      }) => erzeuger.erzeuge(
        a,
        jsonAusMoodle: json,
        stamm: stamm,
        abgabe: abgabe,
        engineStand: engineStand,
      ),
  liste: liste,
);
