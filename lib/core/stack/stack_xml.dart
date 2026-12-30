import 'dart:convert';

import '../json/json_lesen.dart';
import '../moodle/aufgabentext.dart';
import 'block_marken.dart';
import 'editor_stelle.dart';
import 'stack_text.dart';
import 'xml_teile.dart';

/// Höchstzahl Zeichen einer Eingabe eines Testfalls. STACK legt die Eingaben
/// der Testfälle in einer Spalte mit 255 Zeichen ab; eine längere macht den
/// Import der ganzen Frage mit „Fehler beim Schreiben der Datenbank“
/// unmöglich. Ungeklärt ist, ob Moodle Zeichen oder Bytes zählt; deshalb
/// bleibt jede Eingabe auch in UTF-8-Bytes darunter (Zeichen sind nie länger
/// als ihre Bytes).
const testEingabeHoechstlaenge = 255;

/// Der Abzug je weiterem Versuch, den eine neue Frage bekommt.
const standardAbzug = 0.1;

/// Länge der Eingabe [wert] in UTF-8-Bytes, so wie sie als Wert in der XML
/// steht (ohne deren Maskierung von `&`, `<`, `>`).
int eingabeLaenge(String wert) => utf8.encode(wert).length;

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

/// Die Beschreibung eines Testfalls. Über sie ordnet der Austausch der Engine
/// einen gespeicherten Testfall seiner Lösung zu.
String testfallBeschreibung(
  String name,
  int erreicht,
  int hoechst, {
  bool einzelfehler = false,
}) =>
    '$name: $erreicht von $hoechst Punkten'
    '${einzelfehler ? ' (Einzelfehler)' : ''}';

/// Der Testfall zu einer Abgabe mit der Auswertung, die der Editor zu ihr
/// schreibt: [ans1] ist die Antwortliste (Maxima-Schreibweise), [auswertung] die
/// Zeichenkette `punkte;z;text` mit höchstens [testEingabeHoechstlaenge] - 2
/// Bytes (die umschließenden Anführungszeichen zählen mit). `ans2` bleibt
/// `"{}"`, weil die Frage nur `ans1` und `ans3` abnimmt. Der Text enthält kein
/// `&`, `<`, `>` (Bereinigung im Kern), die XML maskiert also nichts.
/// Die erwartete Bewertung ist [erreicht] von [hoechst] Punkten; bei weniger
/// als allen gilt der [abzug] eines weiteren Versuchs, wie ihn die Frage
/// festlegt.
StackTestfall abnahmeTestfall({
  required String name,
  required int erreicht,
  required int hoechst,
  required String ans1,
  required String auswertung,
  bool einzelfehler = false,
  double abzug = standardAbzug,
}) {
  final anteil = erreicht / hoechst;
  final voll = anteil == 1;
  return StackTestfall(
    beschreibung: testfallBeschreibung(
      name,
      erreicht,
      hoechst,
      einzelfehler: einzelfehler,
    ),
    eingaben: {'ans1': ans1, 'ans2': '"{}"', 'ans3': '"$auswertung"'},
    punkte: (anteil * 10000).round() / 10000,
    abzug: voll ? 0 : abzug,
    hinweis: voll ? 'prt1-1-T' : 'prt1-1-F',
  );
}

/// Eine STACK-Frage mit ihren Teilen; [alsXml] schreibt sie als Moodle-XML.
class StackFrage {
  final String name;
  final String idnummer;
  final int punkte;

  /// Abzug je weiterem Versuch.
  final double abzug;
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

  /// `<file>`-Elemente, die unverändert aus der bisherigen Frage in Moodle
  /// kommen: die Dateien eines übernommenen Aufgabentexts.
  final List<String> uebernommeneDateien;

  const StackFrage({
    required this.name,
    required this.idnummer,
    required this.punkte,
    required this.beschreibung,
    required this.variablen,
    required this.fragetext,
    required this.allgemeinesFeedback,
    required this.tests,
    this.abzug = standardAbzug,
    this.ausgelasseneTests = 0,
    this.dateien = const {},
    this.uebernommeneDateien = const [],
  });

  /// Dieselbe Frage mit [elemente] als [uebernommeneDateien].
  StackFrage mitDateien(List<String> elemente) => StackFrage(
    name: name,
    idnummer: idnummer,
    punkte: punkte,
    beschreibung: beschreibung,
    variablen: variablen,
    fragetext: fragetext,
    allgemeinesFeedback: allgemeinesFeedback,
    tests: tests,
    abzug: abzug,
    ausgelasseneTests: ausgelasseneTests,
    dateien: dateien,
    uebernommeneDateien: elemente,
  );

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
    final dateienText = [
      for (final d in dateienXml.values) '\n      $d',
      for (final d in uebernommeneDateien) '\n      $d',
    ].join();
    String einstellung(String name) =>
        '    <$name>${einstellungen[name]}</$name>';
    return fragenAlsQuiz([
      (
        frageId: vorgaenger?.frageId,
        xml:
            '''
<question type="stack">
    <name><text>${_xml(name)}</text></name>
    <questiontext format="html"><text>${_cdata(vollerFragetext)}</text>$dateienText</questiontext>
    <generalfeedback format="html"><text>${_cdata(allgemeinesFeedback)}</text></generalfeedback>
    <defaultgrade>$punkte</defaultgrade>
    <penalty>$abzug</penalty>
    <hidden>0</hidden>
    <idnumber>${_xml(vorgaenger?.idnummer ?? idnummer)}</idnumber>
    <stackversion><text>$stackVersion</text></stackversion>
    <questionvariables><text>${_xml(variablen)}</text></questionvariables>
    <specificfeedback format="html"><text>${_cdata('<p>[[feedback:prt1]]</p>')}</text></specificfeedback>
    <questionnote format="html"><text>${_cdata('')}</text></questionnote>
    <questiondescription format="html"><text>${_cdata(beschreibung)}</text></questiondescription>
${['questionsimplify', 'assumepositive', 'assumereal'].map(einstellung).join('\n')}
    <prtcorrect format="html"><text>${_cdata('<p>Richtig.</p>')}</text></prtcorrect>
    <prtpartiallycorrect format="html"><text>${_cdata('<p>Teilweise richtig.</p>')}</text></prtpartiallycorrect>
    <prtincorrect format="html"><text>${_cdata('<p>Noch nicht richtig.</p>')}</text></prtincorrect>
${['decimals', 'scientificnotation', 'multiplicationsign', 'sqrtsign', 'complexno', 'inversetrig', 'logicsymbol', 'matrixparens'].map(einstellung).join('\n')}
    <variantsselectionseed></variantsselectionseed>
${eingabenXml.values.map((e) => '    $e').join('\n')}
    $rueckmeldebaumXml
${testsXml.map((t) => '    $t').join('\n')}
  </question>''',
      ),
    ]);
  }

  /// Die Einstellungen von STACK, mit denen Eingaben, Rückmeldebaum und Editor
  /// rechnen, je mit ihrem Element in der XML.
  static const einstellungen = {
    'questionsimplify': '1',
    'assumepositive': '0',
    'assumereal': '0',
    'decimals': '.',
    'scientificnotation': '*10',
    'multiplicationsign': 'dot',
    'sqrtsign': '1',
    'complexno': 'i',
    'inversetrig': 'cos-1',
    'logicsymbol': 'lang',
    'matrixparens': '[',
  };

  /// Der [fragetext] mit den versteckten Eingaben, wie er in der XML steht.
  String get vollerFragetext => [
    fragetext,
    for (final n in eingabenXml.keys)
      '<div class="d-none">[[input:$n]] [[validation:$n]]</div>',
  ].join('\n');

  /// Die `<file>`-Elemente der eigenen [dateien], je mit ihrem Namen.
  Map<String, String> get dateienXml => {
    for (final d in dateien.entries)
      d.key:
          '<file name="${_xml(d.key)}" path="/" encoding="base64">'
          '${base64.encode(utf8.encode(d.value))}</file>',
  };

  /// Die `<input>`-Elemente, je mit dem Namen der Eingabe.
  Map<String, String> get eingabenXml => {
    'ans1': _eingabeXml('ans1', 'algebraic', 'lk_muster'),
    'ans2': _eingabeXml('ans2', 'string', '"{}"'),
    'ans3': _eingabeXml('ans3', 'string', '"{}"'),
  };

  /// Das `<prt>`-Element.
  String get rueckmeldebaumXml {
    // lk_text ist die Rückmeldung aus der Auswertung des Editors oder die Meldung
    // der Abnahme (logo-abnahme.mac).
    const trefferText =
        '<p>{@lk_punkte@} von {@lk_hoechst@} Punkten.</p><p>{@lk_text@}</p>';
    return '''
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
    </prt>''';
  }

  /// Die `<qtest>`-Elemente der [tests].
  List<String> get testsXml {
    String zahl(num x) => x.toStringAsFixed(7);
    return [
      for (final (i, t) in tests.indexed)
        '''
<qtest>
      <testcase>${i + 1}</testcase>
      <description>${_xml(t.beschreibung)}</description>
${t.eingaben.entries.map((e) => '      <testinput><name>${e.key}</name><value>${_xml(e.value)}</value></testinput>').join('\n')}
      <expected><name>prt1</name><expectedscore>${zahl(t.punkte)}</expectedscore><expectedpenalty>${zahl(t.abzug)}</expectedpenalty><expectedanswernote>${t.hinweis}</expectedanswernote></expected>
    </qtest>''',
    ];
  }
}

/// Eine Datei für den Import nach Moodle aus den `<question>`-Elementen
/// [fragen]. Vor einer Frage, die es dort schon gibt, steht der Kommentar mit
/// ihrer Kennung, wie im Export: `fragen_version_importieren` erkennt daran, von
/// welcher Version die Datei ausgeht.
String fragenAlsQuiz(Iterable<({int? frageId, String xml})> fragen) => [
  '<?xml version="1.0" encoding="UTF-8"?>',
  '<quiz>',
  for (final f in fragen) ...[
    if (f.frageId case final id?) '<!-- question: $id  -->',
    '  ${f.xml}',
  ],
  '</quiz>',
  '',
].join('\n');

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
    '''
<input>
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

/// Der Kommentar in der ersten Zeile der Fragenvariablen: [json] hinter der
/// Kennung [marke] (`/* MARKE json */`). So trägt eine Frage die vollständige
/// Aufgabe, die nur Lehrkräfte sehen (ADR 0004).
///
/// Jedes `/` steht als `\/` da (gültiges JSON-Escape), damit kein `*/` den
/// Kommentar beendet. Maxima verschachtelt Kommentare: Ein `/*` im Text würde
/// einen zweiten öffnen, auch als `\/*`; deshalb steht dort das `*` als
/// `\u002a`. Ein `/` kommt in JSON nur innerhalb von Zeichenketten vor.
String jsonAlsKommentar(String marke, Object? json) {
  final text = jsonEncode(json)
      .replaceAll('/', r'\/')
      .replaceAll(r'\/*', r'\/\u002a');
  return '/* $marke $text */';
}

/// Trennt den Kommentar mit der Kennung [marke] (`json`) vom übrigen Text der
/// Fragenvariablen (`rest`), in dem [frageZahl] seine Zeilen sucht. Wirft
/// [FormatFehler], wenn der Kommentar fehlt oder nicht abgeschlossen ist.
({String json, String rest}) zerlegeKommentar(String marke, String text) {
  final anfang = text.trimLeft();
  final kopf = '/* $marke ';
  if (!anfang.startsWith(kopf)) {
    throw FormatFehler(
      'Die Fragenvariablen beginnen nicht mit dem Kommentar '
      '/* $marke … */: Die Frage stammt nicht von diesem Plugin.',
    );
  }
  // Im JSON kommt kein unmaskiertes „/“ vor, das erste „*/“ beendet also
  // den Kommentar.
  final ende = anfang.indexOf('*/', kopf.length);
  if (ende < 0) {
    throw FormatFehler(
      'Der Kommentar $marke in den Fragenvariablen ist nicht abgeschlossen.',
    );
  }
  return (
    json: anfang.substring(kopf.length, ende),
    rest: anfang.substring(ende + 2),
  );
}

/// Die ganze Zahl der Zeile `lk_<name>: n;` im [rest] der Fragenvariablen
/// (`kennung`, `schluessel`, `hoechst`). Wirft [FormatFehler], wenn die Zeile
/// fehlt, mehrfach vorkommt oder keine ganze Zahl ist.
int frageZahl(String rest, String name) {
  final treffer = RegExp(
    '^lk_$name:\\s*(\\S*?)\\s*;\\s*\$',
    multiLine: true,
  ).allMatches(rest).toList();
  if (treffer.length != 1) {
    throw FormatFehler(
      treffer.isEmpty
          ? 'Die Fragenvariablen enthalten keine Zeile „lk_$name: …;“: '
                'Die Frage stammt nicht von diesem Plugin.'
          : 'Die Fragenvariablen enthalten „lk_$name“ mehrfach.',
    );
  }
  final wert = int.tryParse(treffer.single[1]!);
  if (wert == null) {
    throw FormatFehler(
      'lk_$name in den Fragenvariablen ist keine ganze Zahl: '
      '„${treffer.single[1]}“.',
    );
  }
  return wert;
}

/// Die Fragenvariablen der Frage in der Moodle-XML [xml], die mit der Kennung
/// [marke] beginnen. Die XML darf mehrere Fragen enthalten (Export einer
/// Kategorie mit `fragen_lesen`); genau eine davon muss von diesem Plugin sein.
/// Hat keine den Kommentar, kommt der Text der ersten Frage zurück, damit der
/// Aufrufer ihn mit [zerlegeKommentar] auf dieselbe Weise ablehnt. [mehrzahl]
/// nennt die Aufgaben in der Meldung („Logikaufgaben“). Wirft [FormatFehler],
/// wenn die XML keine Fragenvariablen enthält oder mehrere Fragen von diesem
/// Plugin.
String fragenvariablenAusStackXml(
  String marke,
  String xml, {
  required String mehrzahl,
}) {
  final variablen = [for (final f in _fragen(xml)) ?f.variablen];
  if (variablen.isEmpty) {
    throw const FormatFehler('Die XML enthält keine Fragenvariablen.');
  }
  final eigene = variablen.where((v) => _traegtMarke(v, marke)).toList();
  if (eigene.length > 1) {
    throw FormatFehler(
      'Die XML enthält ${eigene.length} $mehrzahl. Lies die gewünschte '
      'Frage einzeln mit frage_lesen.',
    );
  }
  return eigene.isEmpty ? variablen.first : eigene.single;
}

/// Die STACK-Version der Instanz aus einer Moodle-XML, die moocps `stack_xml`
/// gebaut hat (`<stackversion><text>2026101500</text>`); `null`, wenn die XML
/// keine nennt.
String? stackVersionAusVorlage(String xml) =>
    RegExp(r'<stackversion>\s*<text>\s*(\d+)\s*</text>').firstMatch(xml)?[1];

/// Die Frage in Moodle, deren nächste Version eine erzeugte Frage wird.
final class Vorgaenger {
  const Vorgaenger(this.frageId, this.idnummer);

  /// questionid aus dem Kommentar `<!-- question: <id> -->` des Exports.
  final int frageId;

  /// Sachnummer, über die `fragen_version_importieren` zuordnet.
  final String idnummer;
}

/// Die Frage dieses Plugins mit der Kennung [marke] in einer von moocp
/// exportierten XML (`frage_lesen`, `fragen_lesen`) als [Vorgaenger]; `null`,
/// wenn die XML keine aus Moodle enthält (eine Vorlage von `stack_xml` oder
/// eine Datei, die das Plugin selbst erzeugt hat, hat keinen Kommentar mit der
/// Kennung). [einzahl] und [mehrzahl] nennen die Aufgabe in den Meldungen
/// („Logikaufgabe“, „Logikaufgaben“). Wirft [FormatFehler] bei mehreren oder
/// wenn die Sachnummer fehlt: Ohne sie ließe sich keine neue Version zuordnen.
Vorgaenger? vorgaengerAusStackXml(
  String marke,
  String xml, {
  required String einzahl,
  required String mehrzahl,
}) {
  final fragen = eigeneFragenAusXml(marke, xml);
  if (fragen.isEmpty) return null;
  if (fragen.length > 1) {
    throw FormatFehler(
      'Die XML enthält ${fragen.length} $mehrzahl. Lies die Frage, die '
      'ersetzt werden soll, einzeln mit frage_lesen.',
    );
  }
  final StackFrageExport(frageId: id, :idnummer) = fragen.single;
  if (id == null) return null;
  if (idnummer == null) {
    throw FormatFehler(
      'Die Frage in Moodle hat keine Sachnummer; fragen_version_importieren '
      'kann ihr keine neue Version zuordnen. Die Lehrkraft vergibt sie in '
      'Moodle, oder die $einzahl kommt als neue Frage.',
    );
  }
  return Vorgaenger(id, idnummer);
}

/// Ein Testfall, wie er in Moodle steht: Beschreibung und erwarteter Anteil der
/// Höchstpunkte (`null`, wenn er keine Zahl trägt).
typedef GespeicherterTestfall = ({String beschreibung, double? anteil});

/// Eine Frage dieses Plugins in einer exportierten XML.
final class StackFrageExport {
  /// Die Kennung der Aufgabenart am Anfang der Fragenvariablen.
  final String marke;

  /// questionid aus dem Kommentar davor; `null`, wenn er fehlt.
  final int? frageId;

  /// Das `<question>`-Element.
  final XmlTeil frage;

  StackFrageExport._(this.marke, this.frageId, this.frage);

  /// Sachnummer; `null`, wenn die Frage keine hat.
  String? get idnummer {
    final text = frage.element('idnumber')?.text.trim();
    return text == null || text.isEmpty ? null : text;
  }

  /// Der Name der Frage in Moodle.
  String get name =>
      (frage.element('name')?.element('text')?.text ?? '').trim();

  /// Der Text der Fragenvariablen.
  String get variablen => _variablenVon(frage) ?? '';

  /// Die Testfälle in ihrer Reihenfolge.
  List<GespeicherterTestfall> get tests => [
    for (final t in frage.elemente('qtest'))
      (
        beschreibung: (t.element('description')?.text ?? '').trim(),
        anteil: double.tryParse(
          t.element('expected')?.element('expectedscore')?.text.trim() ?? '',
        ),
      ),
  ];
}

/// Alle Fragen dieses Plugins mit der Kennung [marke] in [xml], dem Export
/// einer Frage oder einer ganzen Kategorie. Wirft [FormatFehler], wenn die XML
/// nicht lesbar ist.
List<StackFrageExport> eigeneFragenAusXml(String marke, String xml) => [
  for (final (:id, :frage, :variablen) in _fragen(xml))
    if (variablen != null && _traegtMarke(variablen, marke))
      StackFrageExport._(marke, id, frage),
];

/// questionid (`null`, wenn der Kommentar davor fehlt) und Fragetyp aller Fragen
/// in [xml], auch der fremden; die Einträge der Kategorien gehören nicht dazu.
/// Wirft [FormatFehler], wenn die XML nicht lesbar ist.
List<({int? id, String? typ})> fragenInXml(String xml) => [
  for (final (:id, :frage, variablen: _) in _fragen(xml))
    if (frage.attribut('type') case final typ when typ != 'category')
      (id: id, typ: typ),
];

bool _traegtMarke(String variablen, String marke) =>
    variablen.trimLeft().startsWith('/* $marke ');

String? _variablenVon(XmlTeil frage) =>
    frage.element('questionvariables')?.element('text')?.text;

/// Alle `<question>`-Elemente in [xml], auch ohne `<quiz>` darum, mit der
/// Kennung aus dem Kommentar davor.
Iterable<({int? id, XmlTeil frage, String? variablen})> _fragen(
  String xml,
) sync* {
  int? id;
  for (final teil in [
    for (final t in xmlTeile(xml))
      if (t.name == 'quiz') ...t.kinder else t,
  ]) {
    if (teil.name == null) {
      final m = RegExp(r'^<!--\s*question:\s*(\d+)\s*-->$')
          .firstMatch(teil.roh);
      id = m == null ? null : int.parse(m[1]!);
      continue;
    }
    if (teil.name == 'question') {
      yield (id: id, frage: teil, variablen: _variablenVon(teil));
    }
    id = null;
  }
}

/// Der Text über dem Editor, wie er in einer Frage aus Moodle steht.
typedef FrageText = ({
  /// Alles vor Papierfassung und Editor, auch eigene Blöcke der Lehrkraft, als
  /// ausgeglichenes HTML; `null`, wenn sich die Grenze nicht sicher finden lässt.
  String? html,

  /// Warum [html] fehlt, ein Satz ohne Inhalt aus Moodle; sonst `null`.
  String? unklar,

  /// Der Text steht in einem Behälter (Kasten, Spalte), der auch den Editor
  /// umschließt; in [html] endet er vor dem Editor.
  bool behaelter,

  /// Die Papierfassung über dem Editor als HTML; `null`, wenn keine da ist.
  String? papier,

  /// Was zwischen Papierfassung und Editor oder hinter dem Editor dazugekommen
  /// ist, als HTML; leer, wenn nichts.
  String uebriges,

  /// Die `<file>`-Elemente des Fragetexts, je mit ihrem Namen.
  Map<String, String> dateien,
});

/// Der [FrageText] der einzigen Frage dieses Plugins in [xml]; `null`, wenn
/// keine (oder mehr als eine) oder keine mit Fragetext darin steht.
FrageText? frageTextAusXml(String marke, String xml) {
  final fragen = eigeneFragenAusXml(marke, xml);
  if (fragen.length != 1) return null;
  final block = fragen.single.frage.element('questiontext');
  final text = block?.element('text')?.text;
  if (block == null || text == null) return null;
  final dateien = {
    for (final d in block.elemente('file')) d.attribut('name') ?? '': d.roh,
  };
  FrageText unklar(String grund) => (
    html: null,
    unklar: grund,
    behaelter: false,
    papier: null,
    uebriges: '',
    dateien: dateien,
  );
  final EditorStelle stelle;
  try {
    stelle = EditorStelle.suche(text);
  } on EditorStelleUnklar catch (e) {
    return unklar(e.grund);
  }
  final davor = text.substring(0, stelle.editorStart);
  final papier = stelle.papier;
  if (papier == null && divMitKlasse('ab-nur-drucken').hasMatch(davor)) {
    return unklar(
      'Über dem Editor steht ein Abschnitt nur für den Druck, der sich nicht '
      'als Papierfassung des Plugins erkennen lässt.',
    );
  }
  final ende = papier?.start ?? _huelleUmEnde(davor) ?? davor.length;
  final ueber = davor.substring(0, ende).trim();
  if (!bloeckeVollstaendig(ueber)) {
    return unklar(
      'Ein Block von STACK (etwa [[if]]) ist über dem Editor nicht vollständig, '
      'er umschließt wohl auch den Editor.',
    );
  }
  final html = ausgeglichen(ueber);
  final uebriges = stelle.umEditor(text, papier?.ende ?? ende);
  final umschlossen = schliesstFremdes(uebriges);
  if (umschlossen && haengtVonStackAb(ueber)) {
    return unklar(
      'Ein Block von STACK (etwa [[if]]) öffnet über dem Editor einen Behälter, '
      'der erst hinter dem Editor endet.',
    );
  }
  return (
    html: html,
    unklar: null,
    behaelter: html != ueber && umschlossen,
    papier: papier == null ? null : text.substring(papier.start, papier.ende),
    uebriges: ohneInhalt(uebriges) ? '' : uebriges,
    dateien: dateien,
  );
}

/// Anfang der Hülle `ab-nicht-drucken`, die am Ende von [davor] noch offen ist;
/// `null`, wenn dort keine offen ist. Ein geschlossener Abschnitt dieser Klasse
/// gehört der Lehrkraft.
int? _huelleUmEnde(String davor) =>
    divMitKlasse('ab-nicht-drucken')
        .allMatches(davor)
        .where((m) => divEnde(davor, m.start) == null)
        .lastOrNull
        ?.start;
