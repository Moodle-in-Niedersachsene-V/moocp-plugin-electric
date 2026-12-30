import 'dart:math';

import '../../../core/engine/engine_stand.dart';
import '../../../core/moodle/aufgabentext.dart';
import '../../../core/stack/auswertung_text.dart';
import '../../../core/stack/block_verpackung.dart';
import '../../../core/stack/stack_text.dart' show fuerStackText;
import '../../../core/stack/stack_xml.dart';
import '../../engine/domain/testfaelle_zuordnen.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import '../domain/pruefkern.dart';
import '../domain/schaltung.dart';
import '../domain/trockenlauf.dart';
import 'druck_fassung.dart';
import 'maxima_uebersetzung.dart';
import 'stack_ablage.dart';
import 'stack_bloecke.dart';
import 'stack_quellen.dart';

export 'druck_fassung.dart';
export 'stack_ablage.dart';
export '../../../core/stack/stack_xml.dart'
    show StackFrage, StackTestfall, testEingabeHoechstlaenge;
export 'stack_bloecke.dart';
export 'stack_quellen.dart';

/// Erzeugt aus einer Logikaufgabe die STACK-Frage: Fragetext mit dem
/// `[[jsxgraph]]`-Block des Editors, zwei an den Block gebundene versteckte
/// Eingaben (`ans1`: Zahlenliste der Schaltung, `ans2`: die Schaltung mit
/// Positionen, `ans3`: die Auswertung des Editors mit Punkten, Rückmeldung und
/// Hash), Rückmeldebaum mit `lk_abnahme`, die Musterlösung im allgemeinen
/// Feedback und Testfälle mit vorberechneten Auswertungen.
///
/// Der Fragetext erreicht die Lernenden und enthält deshalb nur, was die
/// Anzeige-Schalter freigeben ([editorAufgabe]); die vollständige
/// Logikaufgabe steht als Kommentar in den Fragenvariablen
/// ([aufgabeAlsKommentar]), die nur Lehrkräfte sehen.
class StackFrageErzeuger {
  final Pruefkern _kern;
  final StackQuellen _quellen;
  final Random _zufall;
  final DruckFassungErzeuger _druck;

  /// [zufall] liefert Kennung und Schlüssel der Frage (ganze Zahlen unter
  /// 2^31); ohne Angabe sind es sichere Zufallszahlen, Tests geben einen
  /// festen Startwert vor. [druck] zeichnet die Papierfassung; ohne Angabe aus
  /// denselben Quellen wie der Editor.
  StackFrageErzeuger(
    this._kern,
    this._quellen, {
    Random? zufall,
    DruckFassungErzeuger? druck,
  }) : _zufall = zufall ?? Random.secure(),
       _druck = druck ?? DruckFassungErzeuger(_quellen);

  /// Der unverpackte Code des Editors zu [aufgabe] (ihrem JSON); siehe
  /// `Editorcode`.
  String editorcode(
    Map<String, Object?> aufgabe,
    Fragenkennung fragenkennung,
  ) => editorCode(
    _quellen,
    Logikaufgabe.ausJson(JsonObjekt.von(aufgabe, 'Aufgabe')),
    kennung: fragenkennung.kennung,
    schluessel: fragenkennung.schluessel,
  );

  /// Erzeugt die Frage. [aufgabentextHtml] steht über dem Editor; ohne ihn
  /// steht dort das Feld `aufgabentext` in Absätzen ([aufgabentextAlsHtml]). Die Punkte der Testfälle (Musterlösung, leere
  /// Abgabe, jede Gegenprobe der Aufgabe) kommen vom Prüfkern.
  ///
  /// [engineStand] sind die Zahlen der Engine, die hinter den Fragenvariablen
  /// stehen; ohne Angabe die einer Aufgabe ohne Vorgänger. [abzug] ist der Abzug
  /// je weiterem Versuch, den auch die Testfälle erwarten. [fragenkennung] sind
  /// Kennung und Schlüssel einer Frage, deren gespeicherte Antworten auch diese
  /// annehmen soll; ohne Angabe bekommt sie neue.
  ///
  /// Wirft [StackFrageFehler] bei Verbotenem im Code der Blöcke und
  /// [LogikFormatFehler], wenn die Aufgabe unvollständig ist oder eine
  /// Schaltung nicht zu ihr passt.
  StackFrage erzeuge(
    Logikaufgabe aufgabe, {
    String? aufgabentextHtml,
    EngineStand? engineStand,
    Fragenkennung? fragenkennung,
    double abzug = standardAbzug,
  }) {
    final titel = aufgabe.titel;
    if (titel == null || titel.trim().isEmpty) {
      throw const LogikFormatFehler('titel fehlt.');
    }
    final muster = aufgabe.musterloesung;
    if (muster == null) {
      throw const LogikFormatFehler('musterloesung fehlt.');
    }
    final hoechst = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
    if (hoechst <= 0) {
      throw const LogikFormatFehler(
        'Die Anforderungen geben zusammen keine Punkte.',
      );
    }
    final (:kennung, :schluessel) = fragenkennung ?? neueKennung(_zufall);
    final code = editorCode(
      _quellen,
      aufgabe,
      kennung: kennung,
      schluessel: schluessel,
    );
    pruefeCode(code, 'Editor-Code');
    final musterBlock = musterCode(_quellen, aufgabe);
    pruefeCode(musterBlock, 'Code der Musterlösung');

    final uebersetzung = MaximaUebersetzung(_kern);
    final variablen = [
      aufgabeAlsKommentar(aufgabe),
      _quellen.abnahmeMaxima,
      'lk_schluessel: $schluessel;',
      'lk_kennung: $kennung;',
      'lk_hoechst: $hoechst;',
      'lk_muster: ${uebersetzung.antwortZuMaxima(aufgabe, muster)};',
      (engineStand ?? neuerEngineStand(null)).fragenvariablen,
    ].join('\n');

    final faelle = testfallLoesungen(aufgabe);
    final berichte = _kern.bewerte(aufgabe, [
      for (final f in faelle) f.schaltung,
    ]);
    final alle = [
      for (final (i, f) in faelle.indexed)
        _testfall(
          f,
          testfallPunkte(f, berichte[i]),
          hoechst,
          uebersetzung.antwortZuMaxima(aufgabe, f.schaltung),
          // Die Auswertung, die der Editor zu dieser Schaltung schreiben würde.
          _kern.auswertung(
            aufgabe,
            f.schaltung,
            kennung: kennung,
            schluessel: schluessel,
          ),
          kennung: kennung,
          schluessel: schluessel,
          abzug: abzug,
          einzelfehler: berichte[i].korrektur != null,
        ),
      // Eine Auswertung, die nicht zur abgegebenen Schaltung gehört, zählt nicht.
      _testfall(
        const Gegenprobe(testfallFremdeAuswertung, Schaltung.leer),
        0,
        hoechst,
        uebersetzung.antwortZuMaxima(aufgabe, Schaltung.leer),
        _kern.auswertung(
          aufgabe,
          muster,
          kennung: kennung,
          schluessel: schluessel,
        ),
        kennung: kennung,
        schluessel: schluessel,
        abzug: abzug,
        einzelfehler: false,
      ),
    ];
    // `ans1` (die Zahlenliste einer großen Schaltung) lässt sich nicht
    // kürzen: Der Fall fällt weg, statt die Frage unimportierbar zu machen.
    final tests = [
      for (final t in alle)
        if (eingabeLaenge(t.eingaben['ans1']!) <= testEingabeHoechstlaenge) t,
    ];

    final text =
        aufgabentextHtml ??
        fuerStackText(aufgabentextAlsHtml(aufgabe.aufgabentext));
    final papier = _druck.erzeuge(aufgabe, dateinamenStammZu(titel));
    return StackFrage(
      name: titel,
      idnummer: idnummerZu(titel),
      punkte: hoechst,
      abzug: abzug,
      beschreibung: 'Logikaufgabe, erzeugt mit dem Plugin elektro.',
      variablen: variablen,
      // Die Papierfassung steht zwischen Aufgabentext und Editor; der Editor
      // fällt aus dem Druck.
      fragetext:
          '$text\n${papier.html}\n<div class="ab-nicht-drucken">'
          '[[jsxgraph input-ref-ans1="ans1Ref" input-ref-ans2="ans2Ref" input-ref-ans3="ans3Ref" '
          'width="100%" height="${hoeheEditor}px"]]\n${verpackterBlock(code, Blockart.editor)}\n[[/jsxgraph]]</div>',
      dateien: papier.dateien,
      // Moodle zeigt das allgemeine Feedback je nach Überprüfungsoptionen des
      // Tests (z. B. erst nach Testende); deshalb steht die Musterlösung
      // immer darin.
      allgemeinesFeedback:
          '<h4>Musterlösung</h4>\n[[jsxgraph width="100%" '
          'height="${hoeheMuster}px"]]\n${verpackterBlock(musterBlock, Blockart.muster)}\n[[/jsxgraph]]',
      tests: tests,
      ausgelasseneTests: alle.length - tests.length,
    );
  }

  /// Der Testfall zu [f]. Ist `ans3` (`"punkte;z;text"` in Anführungszeichen)
  /// zu lang, trägt er dieselben Punkte mit gekürztem Text und neu berechnetem
  /// Hash: Moodle prüft dann weiter Punkte und Hash, nur der volle Text
  /// dieses Falls bleibt ungeprüft.
  StackTestfall _testfall(
    Gegenprobe f,
    int erreicht,
    int hoechst,
    String antwort,
    ({String antwort, String auswertung}) auswertung, {
    required int kennung,
    required int schluessel,
    required double abzug,
    required bool einzelfehler,
  }) => abnahmeTestfall(
    name: f.name,
    erreicht: erreicht,
    hoechst: hoechst,
    ans1: antwort,
    auswertung: _kern.kuerzeAuswertung(
      auswertung.auswertung,
      auswertung.antwort,
      kennung: kennung,
      schluessel: schluessel,
      maxBytes: testEingabeHoechstlaenge - 2,
    ),
    einzelfehler: einzelfehler,
    abzug: abzug,
  );
}
