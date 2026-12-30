import 'dart:math';

import '../../../core/engine/engine_stand.dart';
import '../../../core/json/json_lesen.dart';
import '../../../core/moodle/aufgabentext.dart';
import '../../../core/stack/auswertung_text.dart';
import '../../../core/stack/block_verpackung.dart';
import '../../../core/stack/stack_text.dart';
import '../../../core/stack/stack_xml.dart';
import '../../engine/domain/testfaelle_zuordnen.dart';
import '../domain/plan_pruefkern.dart';
import '../domain/plan_trockenlauf.dart';
import '../domain/stromlaufplan.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_druck_fassung.dart';
import 'plan_stack_ablage.dart';
import 'plan_stack_bloecke.dart';
import 'plan_stack_quellen.dart';

export '../../../core/stack/stack_xml.dart' show StackFrage, StackTestfall;
export 'plan_stack_ablage.dart';
export 'plan_stack_bloecke.dart';
export 'plan_stack_quellen.dart';

/// Erzeugt aus einer Stromlaufplanaufgabe die STACK-Frage: Fragetext mit dem
/// `[[jsxgraph]]`-Block des Editors, drei an den Block gebundene versteckte
/// Eingaben (`ans1`: Fingerabdruck des Plans, `ans2`: der Plan mit Positionen,
/// `ans3`: die Auswertung des Editors mit Punkten, Rückmeldung und Hash),
/// Rückmeldebaum mit `lk_abnahme`, die Musterlösung im allgemeinen Feedback und
/// Testfälle mit vorberechneten Auswertungen (ADR 0019).
///
/// Der Fragetext erreicht die Lernenden und enthält deshalb nur, was
/// [planEditorAufgabe] freigibt; die vollständige Aufgabe steht als Kommentar in
/// den Fragenvariablen ([aufgabeAlsKommentar]), die nur Lehrkräfte sehen.
class PlanStackFrageErzeuger {
  final StromlaufplanPruefkern _kern;
  final PlanStackQuellen _quellen;
  final Random _zufall;
  final PlanDruckFassungErzeuger _druck;

  /// [zufall] liefert Kennung und Schlüssel der Frage (ganze Zahlen unter
  /// 2^31); ohne Angabe sind es sichere Zufallszahlen, Tests geben einen
  /// festen Startwert vor. [druck] zeichnet die Papierfassung; ohne Angabe aus
  /// den [_quellen].
  PlanStackFrageErzeuger(
    this._kern,
    this._quellen, {
    Random? zufall,
    PlanDruckFassungErzeuger? druck,
  }) : _zufall = zufall ?? Random.secure(),
       _druck = druck ?? PlanDruckFassungErzeuger(_quellen);

  /// Der unverpackte Code des Editors zu [aufgabe] (ihrem JSON); siehe
  /// `Editorcode`.
  String editorcode(
    Map<String, Object?> aufgabe,
    Fragenkennung fragenkennung,
  ) => planEditorCode(
    _quellen,
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(aufgabe, 'Aufgabe')),
    kennung: fragenkennung.kennung,
    schluessel: fragenkennung.schluessel,
  );

  /// Erzeugt die Frage. [aufgabentextHtml] steht über dem Editor; ohne ihn
  /// steht dort das Feld `aufgabentext` in Absätzen ([aufgabentextAlsHtml]). Die Punkte der Testfälle (Musterlösung, leerer
  /// Plan, jede Gegenprobe der Aufgabe) kommen vom Prüfkern.
  ///
  /// [engineStand] sind die Zahlen der Engine, die hinter den Fragenvariablen
  /// stehen; ohne Angabe die einer Aufgabe ohne Vorgänger. [abzug] ist der Abzug
  /// je weiterem Versuch, den auch die Testfälle erwarten. [fragenkennung] sind
  /// Kennung und Schlüssel einer Frage, deren gespeicherte Antworten auch diese
  /// annehmen soll; ohne Angabe bekommt sie neue.
  ///
  /// Wirft [StackFrageFehler] bei Verbotenem im Code der Blöcke und
  /// [FormatFehler], wenn die Aufgabe unvollständig ist oder ein Plan nicht zu
  /// ihr passt.
  StackFrage erzeuge(
    Stromlaufplanaufgabe aufgabe, {
    String? aufgabentextHtml,
    EngineStand? engineStand,
    Fragenkennung? fragenkennung,
    double abzug = standardAbzug,
  }) {
    final titel = aufgabe.titel;
    if (titel == null || titel.trim().isEmpty) {
      throw const FormatFehler('titel fehlt.');
    }
    final muster = aufgabe.musterloesung;
    if (muster == null) {
      throw const FormatFehler('musterloesung fehlt.');
    }
    final hoechst = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
    if (hoechst <= 0) {
      throw const FormatFehler(
        'Die Anforderungen geben zusammen keine Punkte.',
      );
    }
    final (:kennung, :schluessel) = fragenkennung ?? neueKennung(_zufall);
    final code = planEditorCode(
      _quellen,
      aufgabe,
      kennung: kennung,
      schluessel: schluessel,
    );
    pruefeCode(code, 'Editor-Code');
    final musterBlock = planMusterCode(_quellen, aufgabe);
    pruefeCode(musterBlock, 'Code der Musterlösung');

    final variablen = [
      aufgabeAlsKommentar(aufgabe),
      _quellen.abnahmeMaxima,
      'lk_schluessel: $schluessel;',
      'lk_kennung: $kennung;',
      'lk_hoechst: $hoechst;',
      'lk_muster: ${_antwortZuMaxima(muster)};',
      (engineStand ?? neuerEngineStand(null)).fragenvariablen,
    ].join('\n');

    final faelle = planTestfallLoesungen(aufgabe);
    final berichte = _kern.bewerte(aufgabe, [
      for (final f in faelle) f.schaltung,
    ]);
    // Die Auswertungen, die der Editor zu diesen Plänen schreiben würde.
    final auswertungen = [
      for (final f in faelle)
        _kern.auswertung(
          aufgabe,
          f.schaltung,
          kennung: kennung,
          schluessel: schluessel,
        ),
    ];
    final tests = [
      for (final (i, f) in faelle.indexed)
        _testfall(
          f.name,
          planTestfallPunkte(f, berichte[i]),
          hoechst,
          auswertungen[i],
          kennung: kennung,
          schluessel: schluessel,
          abzug: abzug,
        ),
      // Eine Auswertung, die nicht zum abgegebenen Plan gehört, zählt nicht:
      // der leere Plan mit der Auswertung der Musterlösung.
      _testfall(
        testfallFremdeAuswertung,
        0,
        hoechst,
        (
          antwort: auswertungen[1].antwort,
          auswertung: auswertungen[0].auswertung,
        ),
        kennung: kennung,
        schluessel: schluessel,
        abzug: abzug,
        auswertungVon: auswertungen[0].antwort,
      ),
    ];

    // Der Aufgabentext der Aufgabe ist Text, kein HTML: Wie im Element steht er
    // maskiert da. Ein angegebener HTML-Text gilt, wie er ist.
    final text =
        aufgabentextHtml ??
        fuerStackText(aufgabentextAlsHtml(aufgabe.aufgabentext));
    final papier = _druck.erzeuge(aufgabe, dateinamenStammZu(titel));
    return StackFrage(
      name: titel,
      idnummer: planIdnummerZu(titel),
      punkte: hoechst,
      abzug: abzug,
      beschreibung: 'Stromlaufplanaufgabe, erzeugt mit dem Plugin elektro.',
      variablen: variablen,
      // Die Papierfassung steht zwischen Aufgabentext und Editor; der Editor
      // fällt aus dem Druck.
      fragetext:
          '$text\n${fuerStackText(papier.html)}\n<div class="ab-nicht-drucken">'
          '[[jsxgraph input-ref-ans1="ans1Ref" input-ref-ans2="ans2Ref" input-ref-ans3="ans3Ref" '
          'width="100%" height="${planHoeheEditor}px"]]\n${verpackterBlock(code, Blockart.editor)}\n[[/jsxgraph]]</div>',
      dateien: papier.dateien,
      // Moodle zeigt das allgemeine Feedback je nach Überprüfungsoptionen des
      // Tests (z. B. erst nach Testende); deshalb steht die Musterlösung
      // immer darin.
      allgemeinesFeedback:
          '<h4>Musterlösung</h4>\n[[jsxgraph width="100%" '
          'height="${planHoeheMuster}px"]]\n${verpackterBlock(musterBlock, Blockart.muster)}\n[[/jsxgraph]]',
      tests: tests,
    );
  }

  /// Der Fingerabdruck von [plan] als Maxima-Liste.
  String _antwortZuMaxima(Stromlaufplan plan) =>
      '[${_kern.fingerabdruck(plan).join(',')}]';

  /// Der Testfall zu einem Plan. `ans1` ist der Fingerabdruck aus
  /// [auswertung] (der des Plans, zu dem die Auswertung gehört). Ist `ans3`
  /// (`"punkte;z;text"` in Anführungszeichen) zu lang, trägt er dieselben
  /// Punkte mit gekürztem Text und neu berechnetem Hash: Moodle prüft dann
  /// weiter Punkte und Hash, nur der volle Text dieses Falls bleibt ungeprüft.
  /// [auswertungVon] ist die Antwort, über die der Hash der Auswertung läuft,
  /// wenn sie nicht die von [auswertung] ist.
  StackTestfall _testfall(
    String name,
    int erreicht,
    int hoechst,
    ({String antwort, String auswertung}) auswertung, {
    required int kennung,
    required int schluessel,
    required double abzug,
    String? auswertungVon,
  }) => abnahmeTestfall(
    name: name,
    erreicht: erreicht,
    hoechst: hoechst,
    ans1: auswertung.antwort,
    auswertung: _kern.kuerzeAuswertung(
      auswertung.auswertung,
      auswertungVon ?? auswertung.antwort,
      kennung: kennung,
      schluessel: schluessel,
      maxBytes: testEingabeHoechstlaenge - 2,
    ),
    abzug: abzug,
  );
}
