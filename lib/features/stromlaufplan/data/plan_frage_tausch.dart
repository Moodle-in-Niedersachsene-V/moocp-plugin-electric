import '../../../core/stack/frage_tausch.dart';
import '../../../core/stack/stack_xml.dart';
import '../domain/plan_pruefkern.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_stack_frage.dart';

export '../../../core/stack/frage_tausch.dart'
    show FrageGetauscht, FrageNichtTauschbar, FrageTausch;

/// Die nächste Version der Stromlaufplanaufgabe [alt] aus Moodle, in der nur die
/// Engine neu ist (siehe [tauscheFrage]).
FrageTausch tauschePlanFrage(
  PlanStackFrageErzeuger erzeuger,
  StackFrageExport alt,
) {
  try {
    return tauscheFrage(
      alt,
      erzeuge:
          (
            json, {
            required engineStand,
            required fragenkennung,
            required abzug,
          }) => erzeuger.erzeuge(
            Stromlaufplanaufgabe.ausJsonText(json),
            engineStand: engineStand,
            fragenkennung: fragenkennung,
            abzug: abzug,
          ),
      editorcode: erzeuger.editorcode,
    );
  } on PlanPruefkernFehler catch (e) {
    return FrageNichtTauschbar.wegen(e.meldung);
  }
}
