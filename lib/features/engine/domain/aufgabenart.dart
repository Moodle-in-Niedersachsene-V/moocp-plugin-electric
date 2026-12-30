/// Was der Austausch der Engine von einer Aufgabenart wissen muss. Die Funktion
/// `engine` kennt keine Aufgabenart; jede bringt ihre Umsetzung mit.
library;

import '../../../core/engine/engine_liste.dart';
import '../../../core/engine/engine_stand.dart';
import '../../../core/moodle/seiten_stelle.dart' show TauschHinweis;
import 'einordnung.dart';

/// Eine Aufgabenart des Plugins (Logikaufgaben, Stromlaufplanaufgaben).
abstract interface class Aufgabenart {
  /// Wie eine Aufgabe im Bericht heißt („Logikaufgabe“).
  String get einzahl;
  String get mehrzahl;

  List<EngineEintrag> get liste;

  /// Was die Engine [eintrag] für diese Aufgabenart Neues bringt.
  String? neu(EngineEintrag eintrag);

  /// Die Aufgaben auf der Seite, die moocp in [ordner] abgelegt hat.
  List<ElementFund> elemente(String ordner);

  /// Die Aufgaben in [xml], dem Export einer Kategorie. Wirft `FormatFehler`,
  /// wenn die XML nicht lesbar ist.
  List<FrageFund> fragen(String xml);

  /// Gibt frei, was die Aufgabenart zum Rechnen geladen hat.
  void freigeben();
}

/// Die Gruppe einer Aufgabe und was der Austausch an ihr anders macht als
/// erwartet.
typedef Pruefung = ({Einordnung einordnung, List<TauschHinweis> hinweise});

/// Eine Aufgabe des Plugins an ihrem Ort, wie moocp sie abgelegt hat.
sealed class Aufgabenfund {
  final Aufgabenart art;
  final String? titel;

  /// `null`, wenn die Zahlen der Engine nicht lesbar sind.
  final EngineStand? stand;

  const Aufgabenfund(this.art, {required this.titel, required this.stand});

  bool get traegtNeueEngine => stand?.engine == art.liste.last.nummer;
}

/// Eine Aufgabe als Element auf einer Seite.
final class ElementFund extends Aufgabenfund {
  /// Name der Datei in `dateien/`.
  final String dateiname;

  /// Der Rahmen trägt Herunterladen oder Vollbild.
  final bool mehrRechte;

  /// Ordnet ein; rechnet, wenn die Aufgabe eine ältere Engine hat.
  final Pruefung Function({required bool trotzAbgaben}) pruefe;

  /// Tauscht die Engine im Ordner und nennt den Grund, wenn es nicht ging; dann
  /// ist der Ordner unverändert. Wirft `FileSystemException`.
  final String? Function() tausche;

  const ElementFund(
    super.art, {
    required super.titel,
    required super.stand,
    required this.dateiname,
    required this.mehrRechte,
    required this.pruefe,
    required this.tausche,
  });
}

/// Die nächste Version einer Frage: ihr `<question>`-Element oder der Grund,
/// warum es keine gibt.
typedef NeueFrage = ({String? xml, String? grund});

/// Eine Aufgabe als STACK-Frage.
final class FrageFund extends Aufgabenfund {
  /// questionid; `null`, wenn der Export sie nicht nennt.
  final int? frageId;

  /// Die Sachnummer; sie bleibt über die Versionen gleich.
  final String? idnummer;

  /// Ordnet ein; rechnet, wenn die Aufgabe eine ältere Engine hat oder
  /// beschädigt ist.
  final Pruefung Function() pruefe;
  final NeueFrage Function() tausche;

  /// Was am Code der Frage beschädigt ist, je Stelle ihr Name (`beschaedigterCode`).
  final List<String> schaeden;

  /// Eine beschädigte Frage nennt zwar die Engine, trägt aber deren Code nicht.
  @override
  bool get traegtNeueEngine => super.traegtNeueEngine && schaeden.isEmpty;

  const FrageFund(
    super.art, {
    required super.titel,
    required super.stand,
    required this.frageId,
    required this.idnummer,
    required this.pruefe,
    required this.tausche,
    this.schaeden = const [],
  });
}
