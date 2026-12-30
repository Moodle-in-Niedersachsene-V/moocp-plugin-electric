import '../../../core/stack/frage_tausch.dart';
import '../../../core/stack/stack_xml.dart';
import '../domain/logikaufgabe.dart';
import '../domain/pruefkern.dart';
import 'stack_frage.dart';

export '../../../core/stack/frage_tausch.dart'
    show FrageGetauscht, FrageNichtTauschbar, FrageTausch;

/// Die nächste Version der Logikaufgabe [alt] aus Moodle, in der nur die Engine
/// neu ist (siehe [tauscheFrage]).
FrageTausch tauscheLogikFrage(
  StackFrageErzeuger erzeuger,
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
            Logikaufgabe.ausJsonText(json),
            engineStand: engineStand,
            fragenkennung: fragenkennung,
            abzug: abzug,
          ),
      editorcode: erzeuger.editorcode,
    );
  } on PruefkernFehler catch (e) {
    return FrageNichtTauschbar.wegen(e.meldung);
  }
}
