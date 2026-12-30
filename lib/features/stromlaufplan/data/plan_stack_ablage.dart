import '../../../core/engine/engine_stand.dart';
import '../../../core/json/json_lesen.dart';
import '../../../core/stack/stack_xml.dart' as kern;
import '../domain/plan_frage_daten.dart';
import '../domain/stromlaufplanaufgabe.dart';

export '../../../core/stack/stack_xml.dart'
    show Vorgaenger, stackVersionAusVorlage;

/// Kennung am Anfang des Kommentars in den Fragenvariablen.
const planFrageMarke = 'ELEKTRO_STROMLAUFPLANAUFGABE';

/// Die erste Zeile der Fragenvariablen: die vollständige Stromlaufplanaufgabe
/// als JSON in einem Kommentar (ADR 0004).
String aufgabeAlsKommentar(Stromlaufplanaufgabe aufgabe) =>
    kern.jsonAlsKommentar(planFrageMarke, aufgabe.alsJson());

/// Gewinnt die Stromlaufplanaufgabe aus dem Text der Fragenvariablen zurück
/// (Umkehrung von [aufgabeAlsKommentar]). Wirft [FormatFehler], wenn der
/// Kommentar fehlt oder kein gültiges JSON enthält.
Stromlaufplanaufgabe aufgabeAusFragenvariablen(String text) =>
    Stromlaufplanaufgabe.ausJsonText(
      kern.zerlegeKommentar(planFrageMarke, text).json,
    );

/// Gewinnt Aufgabe, Kennung, Schlüssel und Höchstpunkte aus dem Text der
/// Fragenvariablen zurück: den Kommentar von [aufgabeAlsKommentar] und die
/// Zeilen `lk_kennung: n;`, `lk_schluessel: n;`, `lk_hoechst: n;`, die
/// `PlanStackFrageErzeuger` schreibt. Wirft [FormatFehler], wenn der Kommentar
/// oder eine der drei Zeilen fehlt, mehrfach vorkommt oder keine ganze Zahl ist.
FrageDaten frageDatenAusFragenvariablen(String text) {
  final teile = kern.zerlegeKommentar(planFrageMarke, text);
  return FrageDaten(
    aufgabe: Stromlaufplanaufgabe.ausJsonText(teile.json),
    kennung: kern.frageZahl(teile.rest, 'kennung'),
    schluessel: kern.frageZahl(teile.rest, 'schluessel'),
    hoechst: kern.frageZahl(teile.rest, 'hoechst'),
  );
}

/// Gewinnt die Stromlaufplanaufgabe aus der Moodle-XML einer Frage zurück. Die
/// XML darf mehrere Fragen enthalten (Export einer Kategorie mit
/// `fragen_lesen`); genau eine davon muss eine Stromlaufplanaufgabe dieses
/// Plugins sein. Wirft [FormatFehler], wenn keine oder mehrere es sind.
Stromlaufplanaufgabe aufgabeAusStackXml(String xml) =>
    aufgabeAusFragenvariablen(
      kern.fragenvariablenAusStackXml(
        planFrageMarke,
        xml,
        mehrzahl: 'Stromlaufplanaufgaben',
      ),
    );

/// Die Stromlaufplanaufgabe dieses Plugins in einer von moocp exportierten XML
/// (`frage_lesen`, `fragen_lesen`) als [kern.Vorgaenger]; `null`, wenn die XML
/// keine aus Moodle enthält. Wirft [FormatFehler] bei mehreren oder wenn die
/// Sachnummer fehlt.
kern.Vorgaenger? vorgaengerAusStackXml(String xml) =>
    kern.vorgaengerAusStackXml(
      planFrageMarke,
      xml,
      einzahl: 'Stromlaufplanaufgabe',
      mehrzahl: 'Stromlaufplanaufgaben',
    );

/// Der Text über dem Editor der Frage dieses Plugins in [xml] (siehe
/// [kern.frageTextAusXml]).
kern.FrageText? frageTextAusStackXml(String xml) =>
    kern.frageTextAusXml(planFrageMarke, xml);

/// Die Zahlen der Engine der einzigen Frage dieses Plugins in [xml]. Wirft
/// [FormatFehler] wie `aufgabeAusStackXml`, oder wenn die Zahlen nicht lesbar
/// sind.
EngineStand engineStandAusStackXml(String xml) =>
    EngineStand.ausFragenvariablen(
      kern.fragenvariablenAusStackXml(
        planFrageMarke,
        xml,
        mehrzahl: 'Stromlaufplanaufgaben',
      ),
    );

/// Alle Stromlaufplanaufgaben in [xml], dem Export einer Frage oder einer ganzen
/// Kategorie. Wirft [FormatFehler], wenn die XML nicht lesbar ist.
List<kern.StackFrageExport> planFragenAusStackXml(String xml) =>
    kern.eigeneFragenAusXml(planFrageMarke, xml);
