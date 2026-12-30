import '../../../core/engine/engine_liste.dart';
import '../../../core/engine/engine_stand.dart';
import '../../../core/json/json_lesen.dart';
import '../../../core/moodle/element_tausch.dart';
import '../../../core/moodle/seiten_stelle.dart' show TauschHinweis;
import '../../../core/stack/frage_tausch.dart';
import '../../../core/stack/stack_xml.dart';
import '../../../core/text/zitat.dart';
import '../domain/aufgabenart.dart';
import '../domain/einordnung.dart' as einordnung;

/// Eine [Aufgabenart] aus dem Austausch und dem Trockenlauf einer Funktion; die
/// Funktionen unterscheiden sich nur in den Teilen, die sie hier übergeben.
final class AufgabenartAusTausch<A> implements Aufgabenart {
  @override
  final String einzahl;
  @override
  final String mehrzahl;
  final String? Function(EngineEintrag eintrag) _neu;
  final ElementTausch<A> _elemente;
  final List<String> Function(A aufgabe) _trockenlaufElement;
  final List<StackFrageExport> Function(String xml) _fragen;

  /// Darf [FormatFehler] werfen.
  final List<String> Function(StackFrageExport frage) _trockenlaufFrage;
  final FrageTausch Function(StackFrageExport frage) _tauscheFrage;
  final void Function() _freigeben;

  AufgabenartAusTausch({
    required this.einzahl,
    required this.mehrzahl,
    required this._neu,
    required this._elemente,
    required this._trockenlaufElement,
    required this._fragen,
    required this._trockenlaufFrage,
    required this._tauscheFrage,
    required this._freigeben,
  });

  @override
  List<EngineEintrag> get liste => _elemente.liste;

  @override
  String? neu(EngineEintrag eintrag) => _neu(eintrag);

  @override
  void freigeben() => _freigeben();

  @override
  List<ElementFund> elemente(String ordner) => [
    for (final element in _elemente.finde(ordner))
      ElementFund(
        this,
        titel: element.titel,
        stand: element.stand,
        dateiname: element.dateiname,
        mehrRechte: element.mehrRechte,
        pruefe: ({required trotzAbgaben}) =>
            _pruefeElement(ordner, element, trotzAbgaben: trotzAbgaben),
        tausche: () => switch (_elemente.tausche(
          ordner,
          element.dateiname,
          schreiben: true,
        )) {
          Getauscht() => null,
          NichtGetauscht(:final grund) => grund,
        },
      ),
  ];

  Pruefung _pruefeElement(
    String ordner,
    GelesenesElement<A> element, {
    required bool trotzAbgaben,
  }) => _pruefe(
    element.stand,
    probe: () => switch (_elemente.tausche(
      ordner,
      element.dateiname,
      schreiben: false,
    )) {
      Getauscht(:final hinweise) => (grund: null, hinweise: hinweise),
      NichtGetauscht(:final grund) => (grund: grund, hinweise: const []),
    },
    trockenlauf: () => _trockenlaufElement(element.aufgabe as A),
    elementMitAbgabe: element.mitAbgabe,
    trotzAbgaben: trotzAbgaben,
  );

  @override
  List<FrageFund> fragen(String xml) => [
    for (final frage in _fragen(xml))
      if (_stand(frage) case final stand)
        if (beschaedigterCode(
              frage,
              aktuelleEngine: stand?.engine == liste.last.nummer,
            )
            case final schaeden)
          FrageFund(
            this,
            titel: frage.name,
            stand: stand,
            frageId: frage.frageId,
            idnummer: frage.idnummer,
            schaeden: schaeden,
            pruefe: () => _pruefe(
              stand,
              probe: () => switch (_tauscheFrage(frage)) {
                FrageGetauscht(:final hinweise) => (
                  grund: null,
                  hinweise: [
                    for (final h in hinweise) (satz: h, ausMoodle: null),
                  ],
                ),
                FrageNichtTauschbar(:final grund) => (
                  grund: grund,
                  hinweise: const [],
                ),
              },
              trockenlauf: () {
                try {
                  return _trockenlaufFrage(frage);
                } on FormatFehler catch (f) {
                  return [
                    'Die Frage ist nicht lesbar: '
                        '${zitat(f.meldung, hoechstens: 400)}',
                  ];
                }
              },
              frageOhneSachnummer: frage.idnummer == null,
              beschaedigt: schaeden.isNotEmpty,
            ),
            tausche: () => switch (_tauscheFrage(frage)) {
              FrageGetauscht(:final xml) => (xml: xml, grund: null),
              FrageNichtTauschbar(:final grund) => (xml: null, grund: grund),
            },
          ),
  ];

  static EngineStand? _stand(StackFrageExport frage) {
    try {
      return EngineStand.ausFragenvariablen(frage.variablen);
    } on FormatFehler {
      return null;
    }
  }

  /// Ob der Austausch ginge, zeigt erst die Probe ([probe]); sie rechnet lange
  /// und bleibt aus, wenn schon die Nummer entscheidet.
  Pruefung _pruefe(
    EngineStand? stand, {
    required ({String? grund, List<TauschHinweis> hinweise}) Function() probe,
    required List<String> Function() trockenlauf,
    bool frageOhneSachnummer = false,
    bool elementMitAbgabe = false,
    bool trotzAbgaben = false,
    bool beschaedigt = false,
  }) {
    final (:grund, :hinweise) =
        stand != null &&
            (stand.engine > liste.last.nummer ||
                stand.engine == liste.last.nummer && !beschaedigt)
        ? (grund: null, hinweise: const <TauschHinweis>[])
        : probe();
    return (
      einordnung: einordnung.ordneEin(
        stand: stand,
        trockenlauf: trockenlauf,
        grund: grund,
        frageOhneSachnummer: frageOhneSachnummer,
        elementMitAbgabe: elementMitAbgabe,
        trotzAbgaben: trotzAbgaben,
        beschaedigt: beschaedigt,
        liste: liste,
      ),
      hinweise: hinweise,
    );
  }
}
