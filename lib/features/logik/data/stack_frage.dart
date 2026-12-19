import 'dart:convert';
import 'dart:math';

import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import '../domain/pruefkern.dart';
import '../domain/schaltung.dart';
import 'druck_fassung.dart';
import 'maxima_uebersetzung.dart';
import 'stack_ablage.dart';
import 'stack_bloecke.dart';
import 'stack_quellen.dart';

export 'druck_fassung.dart';
export 'stack_ablage.dart';
export 'stack_bloecke.dart';
export 'stack_quellen.dart';

/// Höchstzahl Zeichen einer Eingabe eines Testfalls. STACK legt die Eingaben
/// der Testfälle in einer Spalte mit 255 Zeichen ab; eine längere macht den
/// Import der ganzen Frage mit „Fehler beim Schreiben der Datenbank“
/// unmöglich. Ungeklärt ist, ob Moodle Zeichen oder Bytes zählt; deshalb
/// bleibt jede Eingabe auch in UTF-8-Bytes darunter (Zeichen sind nie länger
/// als ihre Bytes).
const testEingabeHoechstlaenge = 255;

/// Länge der Eingabe [wert] in UTF-8-Bytes, so wie sie als Wert in der XML
/// steht (ohne deren Maskierung von `&`, `<`, `>`).
int _eingabeLaenge(String wert) => utf8.encode(wert).length;

/// Ein Testfall der STACK-Frage: die erwartete Bewertung einer Abgabe.
class StackTestfall {
  final String beschreibung;

  /// Eingaben `ans1` (Zahlenliste), `ans2` (Schaltung) und `ans3` (Auswertung).
  final Map<String, String> eingaben;

  /// Anteil der Höchstpunkte, auf 4 Stellen gerundet.
  final double punkte;
  final double abzug;

  /// Antwortnotiz des Knotens (`prt1-1-T` oder `prt1-1-F`).
  final String hinweis;

  const StackTestfall({
    required this.beschreibung,
    required this.eingaben,
    required this.punkte,
    required this.abzug,
    required this.hinweis,
  });
}

/// Eine STACK-Frage mit ihren Teilen; [alsXml] schreibt sie als Moodle-XML.
class StackFrage {
  final String name;
  final String idnummer;
  final int punkte;
  final String beschreibung;
  final String variablen;
  final String fragetext;
  final String allgemeinesFeedback;
  final List<StackTestfall> tests;

  /// Zahl der Testfälle, die fehlen, weil eine Eingabe (`ans1`) länger als
  /// [testEingabeHoechstlaenge] wäre und sich nicht kürzen lässt.
  final int ausgelasseneTests;

  /// Dateien des Fragetexts (Name zu SVG-Text), in der XML als Base64.
  final Map<String, String> dateien;

  const StackFrage({
    required this.name,
    required this.idnummer,
    required this.punkte,
    required this.beschreibung,
    required this.variablen,
    required this.fragetext,
    required this.allgemeinesFeedback,
    required this.tests,
    this.ausgelasseneTests = 0,
    this.dateien = const {},
  });

  /// Moodle-XML einer Frage für `stack_version` der Instanz (siehe
  /// [stackVersionAusVorlage]). Wirft [StackFrageFehler], wenn ein Text `]]>`
  /// enthält und nicht in CDATA passt.
  ///
  /// Dezimaltrennzeichen ist der Punkt: Mit Komma läse STACK jedes Komma der
  /// Zahlenliste in `ans1` als Dezimalkomma („[8,3,0]“ würde zu 8,3 …) und
  /// wiese die Antwort ab. Die Testfälle merken das nicht, weil STACK
  /// Eingaben von Lehrkräften in Maxima-Schreibweise liest; Lernende tippen
  /// in diese Felder nichts, nur der Editor schreibt hinein.
  ///
  /// Mit [vorgaenger] wird die Frage dessen nächste Version: Sie trägt seine
  /// Sachnummer und davor den Kommentar mit seiner Kennung, wie
  /// `fragen_version_importieren` es erwartet.
  String alsXml(String stackVersion, {Vorgaenger? vorgaenger}) {
    String zahl(num x) => x.toStringAsFixed(7);
    final testsXml = [
      for (final (i, t) in tests.indexed)
        '''    <qtest>
      <testcase>${i + 1}</testcase>
      <description>${_xml(t.beschreibung)}</description>
${t.eingaben.entries.map((e) => '      <testinput><name>${e.key}</name><value>${_xml(e.value)}</value></testinput>').join('\n')}
      <expected><name>prt1</name><expectedscore>${zahl(t.punkte)}</expectedscore><expectedpenalty>${zahl(t.abzug)}</expectedpenalty><expectedanswernote>${t.hinweis}</expectedanswernote></expected>
    </qtest>''',
    ].join('\n');
    const eingaben = ['ans1', 'ans2', 'ans3'];
    final verborgen = eingaben
        .map((n) => '<div class="d-none">[[input:$n]] [[validation:$n]]</div>')
        .join('\n');
    // lk_text ist die Rückmeldung aus der Auswertung des Editors oder die Meldung
    // der Abnahme (logo-abnahme.mac).
    const trefferText =
        '<p>{@lk_punkte@} von {@lk_hoechst@} Punkten.</p><p>{@lk_text@}</p>';
    final dateienXml = [
      for (final d in dateien.entries)
        '\n      <file name="${_xml(d.key)}" path="/" encoding="base64">'
            '${base64.encode(utf8.encode(d.value))}</file>',
    ].join();
    return '''<?xml version="1.0" encoding="UTF-8"?>
<quiz>
${vorgaenger == null ? '' : '<!-- question: ${vorgaenger.frageId}  -->\n'}  <question type="stack">
    <name><text>${_xml(name)}</text></name>
    <questiontext format="html"><text>${_cdata('$fragetext\n$verborgen')}</text>$dateienXml</questiontext>
    <generalfeedback format="html"><text>${_cdata(allgemeinesFeedback)}</text></generalfeedback>
    <defaultgrade>$punkte</defaultgrade>
    <penalty>0.1</penalty>
    <hidden>0</hidden>
    <idnumber>${_xml(vorgaenger?.idnummer ?? idnummer)}</idnumber>
    <stackversion><text>$stackVersion</text></stackversion>
    <questionvariables><text>${_xml(variablen)}</text></questionvariables>
    <specificfeedback format="html"><text>${_cdata('<p>[[feedback:prt1]]</p>')}</text></specificfeedback>
    <questionnote format="html"><text>${_cdata('')}</text></questionnote>
    <questiondescription format="html"><text>${_cdata(beschreibung)}</text></questiondescription>
    <questionsimplify>1</questionsimplify>
    <assumepositive>0</assumepositive>
    <assumereal>0</assumereal>
    <prtcorrect format="html"><text>${_cdata('<p>Richtig.</p>')}</text></prtcorrect>
    <prtpartiallycorrect format="html"><text>${_cdata('<p>Teilweise richtig.</p>')}</text></prtpartiallycorrect>
    <prtincorrect format="html"><text>${_cdata('<p>Noch nicht richtig.</p>')}</text></prtincorrect>
    <decimals>.</decimals>
    <scientificnotation>*10</scientificnotation>
    <multiplicationsign>dot</multiplicationsign>
    <sqrtsign>1</sqrtsign>
    <complexno>i</complexno>
    <inversetrig>cos-1</inversetrig>
    <logicsymbol>lang</logicsymbol>
    <matrixparens>[</matrixparens>
    <variantsselectionseed></variantsselectionseed>
${_eingabeXml('ans1', 'algebraic', 'lk_muster')}
${_eingabeXml('ans2', 'string', '"{}"')}
${_eingabeXml('ans3', 'string', '"{}"')}
    <prt>
      <name>prt1</name>
      <value>1.0000000</value>
      <autosimplify>1</autosimplify>
      <feedbackstyle>1</feedbackstyle>
      <feedbackvariables><text>${_xml(_prtVariablen)}</text></feedbackvariables>
      <node>
        <name>0</name>
        <description>Volle Punktzahl?</description>
        <answertest>AlgEquiv</answertest>
        <sans>lk_anteil</sans>
        <tans>1</tans>
        <testoptions></testoptions>
        <quiet>0</quiet>
        <truescoremode>=</truescoremode>
        <truescore>1</truescore>
        <truepenalty></truepenalty>
        <truenextnode>-1</truenextnode>
        <trueanswernote>prt1-1-T</trueanswernote>
        <truefeedback format="html"><text>${_cdata(trefferText)}</text></truefeedback>
        <falsescoremode>=</falsescoremode>
        <falsescore>lk_anteil</falsescore>
        <falsepenalty></falsepenalty>
        <falsenextnode>-1</falsenextnode>
        <falseanswernote>prt1-1-F</falseanswernote>
        <falsefeedback format="html"><text>${_cdata(trefferText)}</text></falsefeedback>
      </node>
    </prt>
$testsXml
  </question>
</quiz>
''';
  }
}

/// Maxima rechnet nicht selbst: `lk_abnahme` prüft, dass die Auswertung in
/// `ans3` zu `ans1` und zu dieser Frage gehört, und übernimmt Punkte und
/// Rückmeldung (siehe `logo-abnahme.mac`).
const _prtVariablen =
    'lk_v: lk_abnahme(lk_schluessel, lk_kennung, lk_hoechst, ans1, ans3);\n'
    'lk_punkte: lk_v[1];\n'
    'lk_text: lk_v[2];\n'
    'lk_anteil: lk_punkte / lk_hoechst;';

String _xml(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

String _cdata(String s) {
  if (s.contains(']]>')) {
    throw const StackFrageFehler(
      'Ein Text der Frage enthält „]]>“ und passt nicht in CDATA.',
    );
  }
  return '<![CDATA[$s]]>';
}

String _eingabeXml(String name, String typ, String tans) =>
    '''    <input>
      <name>$name</name>
      <type>$typ</type>
      <tans>${_xml(tans)}</tans>
      <boxsize>15</boxsize>
      <strictsyntax>1</strictsyntax>
      <insertstars>0</insertstars>
      <syntaxhint></syntaxhint>
      <syntaxattribute>0</syntaxattribute>
      <forbidwords></forbidwords>
      <allowwords></allowwords>
      <forbidfloat>0</forbidfloat>
      <requirelowestterms>0</requirelowestterms>
      <checkanswertype>0</checkanswertype>
      <mustverify>0</mustverify>
      <showvalidation>0</showvalidation>
      <options>hideanswer,allowempty</options>
    </input>''';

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

  /// Erzeugt die Frage. [aufgabentextHtml] steht über dem Editor; ohne ihn
  /// gilt `<p>aufgabentext</p>`. Die Punkte der Testfälle (Musterlösung, leere
  /// Abgabe, jede Gegenprobe der Aufgabe) kommen vom Prüfkern.
  ///
  /// Wirft [StackFrageFehler] bei Verbotenem im Code der Blöcke und
  /// [LogikFormatFehler], wenn die Aufgabe unvollständig ist oder eine
  /// Schaltung nicht zu ihr passt.
  StackFrage erzeuge(Logikaufgabe aufgabe, {String? aufgabentextHtml}) {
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
    // Kennung und Schlüssel gehören dieser Frage und stehen in ihren
    // Fragenvariablen und im Code des Editors; eine neue Version bekommt neue.
    final kennung = 1 + _zufall.nextInt(2147483000);
    final schluessel = 1 + _zufall.nextInt(2147483000);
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
    ].join('\n');

    final faelle = [
      Gegenprobe('Musterlösung', muster),
      const Gegenprobe('leere Abgabe', Schaltung.leer),
      ...aufgabe.gegenproben,
    ];
    final berichte = _kern.bewerte(aufgabe, [
      for (final f in faelle) f.schaltung,
    ]);
    final alle = [
      for (final (i, f) in faelle.indexed)
        _testfall(
          f,
          // Festgelegte Punkte der Lehrkraft gelten, sonst das Ergebnis des Kerns.
          f.punkte ?? (berichte[i].gueltig ? berichte[i].punkte : 0),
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
          einzelfehler: berichte[i].korrektur != null,
        ),
      // Eine Auswertung, die nicht zur abgegebenen Schaltung gehört, zählt nicht.
      _testfall(
        const Gegenprobe(
          'Auswertung gehört nicht zur Schaltung',
          Schaltung.leer,
        ),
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
        einzelfehler: false,
      ),
    ];
    // `ans1` (die Zahlenliste einer großen Schaltung) lässt sich nicht
    // kürzen: Der Fall fällt weg, statt die Frage unimportierbar zu machen.
    final tests = [
      for (final t in alle)
        if (_eingabeLaenge(t.eingaben['ans1']!) <= testEingabeHoechstlaenge) t,
    ];

    final text = aufgabentextHtml == null || aufgabentextHtml.isEmpty
        ? '<p>${aufgabe.aufgabentext ?? ''}</p>'
        : aufgabentextHtml;
    final papier = _druck.erzeuge(aufgabe, dateinamenStammZu(titel));
    return StackFrage(
      name: titel,
      idnummer: idnummerZu(titel),
      punkte: hoechst,
      beschreibung: 'Logikaufgabe, erzeugt mit dem Plugin elektro.',
      variablen: variablen,
      // Die Papierfassung steht zwischen Aufgabentext und Editor; der Editor
      // fällt aus dem Druck.
      fragetext:
          '$text\n${papier.html}\n<div class="ab-nicht-drucken">'
          '[[jsxgraph input-ref-ans1="ans1Ref" input-ref-ans2="ans2Ref" input-ref-ans3="ans3Ref" '
          'width="100%" height="${hoeheEditor}px"]]\n$code\n[[/jsxgraph]]</div>',
      dateien: papier.dateien,
      // Moodle zeigt das allgemeine Feedback je nach Überprüfungsoptionen des
      // Tests (z. B. erst nach Testende); deshalb steht die Musterlösung
      // immer darin.
      allgemeinesFeedback:
          '<h4>Musterlösung</h4>\n[[jsxgraph width="100%" '
          'height="${hoeheMuster}px"]]\n$musterBlock\n[[/jsxgraph]]',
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
    required bool einzelfehler,
  }) {
    final anteil = erreicht / hoechst;
    final voll = anteil == 1;
    // Die umschließenden Anführungszeichen zählen mit. Der Text enthält kein
    // `&`, `<`, `>` (bereinigeText im Kern), die XML maskiert also nichts.
    final ans3 =
        '"${_kern.kuerzeAuswertung(auswertung.auswertung, auswertung.antwort, kennung: kennung, schluessel: schluessel, maxBytes: testEingabeHoechstlaenge - 2)}"';
    return StackTestfall(
      beschreibung:
          '${f.name}: $erreicht von $hoechst Punkten'
          '${einzelfehler ? ' (Einzelfehler)' : ''}',
      eingaben: {'ans1': antwort, 'ans2': '"{}"', 'ans3': ans3},
      punkte: (anteil * 10000).round() / 10000,
      abzug: voll ? 0 : 0.1,
      hinweis: voll ? 'prt1-1-T' : 'prt1-1-F',
    );
  }
}
