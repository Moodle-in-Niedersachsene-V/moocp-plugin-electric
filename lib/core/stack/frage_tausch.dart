/// Tauscht in einer Frage aus Moodle die Engine (ADR 0031): Ausgangspunkt ist
/// die exportierte XML, ersetzt werden nur die Teile, die der Engine gehören,
/// alles andere bleibt zeichengleich. Ist eine Stelle nicht eindeutig, entsteht
/// keine Frage, sondern der Grund.
library;

import 'dart:convert';

import '../engine/engine_stand.dart';
import '../json/json_lesen.dart';
import '../moodle/druck_fassung.dart';
import '../moodle/seiten_stelle.dart' show TauschHinweis, ersetztePapierfassung;
import '../text/zitat.dart';
import 'auswertung_text.dart';
import 'block_verpackung.dart';
import 'editor_stelle.dart';
import 'editorcode.dart';
import 'stack_text.dart';
import 'stack_xml.dart';
import 'xml_teile.dart';

/// Was der Austausch der Engine einer Frage ergibt.
sealed class FrageTausch {
  const FrageTausch();
}

/// Die nächste Version der Frage.
final class FrageGetauscht extends FrageTausch {
  /// Das `<question>`-Element, für [fragenAlsQuiz].
  final String xml;

  /// Was ersetzt wurde, obwohl es von dem abwich, was das Plugin schreibt; für
  /// den Bericht.
  final List<TauschHinweis> hinweise;

  const FrageGetauscht(this.xml, this.hinweise);
}

/// Die Frage lässt sich nicht ohne die KI tauschen; [grund] sagt, warum. Inhalt
/// aus Moodle steht darin nur als [zitat].
final class FrageNichtTauschbar extends FrageTausch {
  final String grund;

  const FrageNichtTauschbar(this.grund);

  /// Mit der Meldung eines Fehlers beim Lesen oder Erzeugen. Sie kann Inhalt aus
  /// Moodle an beliebiger Stelle enthalten und ist deshalb als Ganzes ein Zitat.
  FrageNichtTauschbar.wegen(String meldung)
    : grund =
          'Die neue Fassung lässt sich nicht erzeugen: '
          '${zitat(meldung, hoechstens: 400)}';
}

/// Eine Stelle der Frage ist nicht eindeutig; [grund] wie bei
/// [FrageNichtTauschbar].
final class _Unklar implements Exception {
  final String grund;

  const _Unklar(this.grund);
}

/// Erzeugt die Frage zu [aufgabeJson], dem JSON der bisherigen Frage, mit der
/// neuen Engine und der [fragenkennung] der bisherigen Frage.
typedef FrageErzeugen = StackFrage Function(
  String aufgabeJson, {
  required EngineStand engineStand,
  required Fragenkennung fragenkennung,
  required double abzug,
});

/// Die nächste Version von [alt] mit der Engine des Plugins. [erzeuge] darf
/// [FormatFehler], [StackFrageFehler] und [DruckFassungFehler] werfen; daraus
/// wird ein Grund.
///
/// Trägt der Code des Editors, den [alt] hat, nachweislich eine andere Aufgabe
/// oder andere Zahlen als die Fragenvariablen, entsteht keine Frage: Welche
/// gilt, weiß nur die Lehrkraft. [editorcode] ist der Code, den das Plugin dazu
/// schreibt. Beschädigter Code belegt keinen Unterschied und wird ersetzt; ein
/// Hinweis sagt, dass er nicht verglichen ist.
///
/// Ob ein Austausch angebracht ist (Nummer der Engine, Trockenlauf, Sachnummer),
/// entscheidet der Aufrufer vorher.
FrageTausch tauscheFrage(
  StackFrageExport alt, {
  required FrageErzeugen erzeuge,
  required Editorcode editorcode,
}) {
  try {
    return _tausche(alt, erzeuge, editorcode);
  } on _Unklar catch (e) {
    return FrageNichtTauschbar(e.grund);
  } on FormatFehler catch (e) {
    return FrageNichtTauschbar.wegen(e.meldung);
  } on StackFrageFehler catch (e) {
    return FrageNichtTauschbar.wegen(e.meldung);
  } on DruckFassungFehler catch (e) {
    return FrageNichtTauschbar.wegen(e.meldung);
  }
}

/// Was an [frage] nicht mehr startet, weil das Speichern im Frageformular den
/// Code umgebaut hat, je als Name für den Bericht; leer, wenn nichts beschädigt
/// ist. [aktuelleEngine] sagt, dass die Frage die Engine dieses Plugins nennt:
/// Dann zählt auch als beschädigt, wessen Code nicht der dieser Engine oder nicht
/// zu finden ist.
List<String> beschaedigterCode(
  StackFrageExport frage, {
  required bool aktuelleEngine,
}) {
  List<String> pruefe(
    String was,
    String element,
    bool Function(Zeichenblock) istGesucht,
  ) {
    final text = frage.frage.element(element)?.element('text')?.text ?? '';
    final bloecke = zeichenbloecke(text)?.where(istGesucht).toList();
    if (bloecke == null || bloecke.length != 1) {
      return [if (aktuelleEngine) '$was (nicht zu finden)'];
    }
    return [
      if (istBeschaedigt(bloecke.single.code, aktuelleEngine: aktuelleEngine))
        was,
    ];
  }

  return [
    ...pruefe('Code des Editors', 'questiontext', istEditorblock),
    ...pruefe(
      'Code der Musterlösung im allgemeinen Feedback',
      'generalfeedback',
      (_) => true,
    ),
  ];
}

/// Kennung und Schlüssel von [frage]. Wirft [FormatFehler], wenn sie nicht
/// sicher lesbar sind.
Fragenkennung fragenkennungVon(StackFrageExport frage) {
  try {
    return _fragenkennung(zerlegeKommentar(frage.marke, frage.variablen).rest);
  } on _Unklar catch (e) {
    throw FormatFehler(e.grund);
  }
}

/// Der Abzug je weiterem Versuch, wie er in Moodle an [frage] steht; `null`,
/// wenn er nicht sicher lesbar ist.
double? abzugVon(StackFrageExport frage) {
  final werte = frage.frage.elemente('penalty');
  return werte.length == 1 ? double.tryParse(werte.single.text.trim()) : null;
}

/// Der entpackte Code des Editors in [fragetext], mit dem Lernende bewertet
/// werden. Wirft [FormatFehler], wenn er nicht eindeutig zu finden oder
/// beschädigt ist; [aktuelleEngine] wie bei [beschaedigterCode].
String editorcodeAus(String fragetext, {required bool aktuelleEngine}) {
  final bloecke = zeichenbloecke(fragetext)?.where(istEditorblock).toList();
  if (bloecke == null || bloecke.length != 1) {
    throw const FormatFehler(
      'Der Block des Editors ist im Fragetext nicht eindeutig zu erkennen.',
    );
  }
  final block = bloecke.single.code;
  if (istBeschaedigt(block, aktuelleEngine: aktuelleEngine)) {
    throw const FormatFehler('Der Code des Editors ist beschädigt.');
  }
  return entpackterBlock(block) ?? block;
}

/// Worin [neu] eine gespeicherte Antwort anders abnimmt oder wertet als [alt],
/// ein Satz; `null`, wenn in nichts. [neu] ist mit der [fragenkennungVon] von
/// [alt] erzeugt. Verglichen wird alles, womit STACK aus der Antwort Punkte
/// macht: die Fragenvariablen hinter der Aufgabe (Abnahme, Kennung, Schlüssel,
/// Höchstpunkte), Punkte und Abzug der Frage, Einstellungen, Eingaben und
/// Rückmeldebaum. Die Musterlösung (`lk_muster`) zeigt STACK nur an, der
/// Rückmeldebaum liest sie nicht. Die Aufgabe selbst und die Nummer der Engine
/// vergleicht der Aufrufer.
String? andereAbnahme(StackFrageExport alt, StackFrage neu) {
  String rest(String variablen) => zerlegeKommentar(alt.marke, variablen).rest
      .replaceAll('\r\n', '\n')
      .replaceAll(
        RegExp(
          r'^lk_(?:engine|abgaben_ab|muster)[ \t]*:[^;\n]*;[ \t]*$',
          multiLine: true,
        ),
        '',
      )
      .trim();
  try {
    final frage = alt.frage;
    if (rest(alt.variablen) != rest(neu.variablen)) {
      return 'Die Fragenvariablen in Moodle sind anders als die, die das '
          'Plugin dazu schreibt.';
    }
    if (double.tryParse(_einzig(frage, 'defaultgrade').text.trim()) !=
        neu.punkte) {
      return 'Die Frage hat in Moodle eine andere Punktzahl als die '
          'Anforderungen zusammen (${neu.punkte}).';
    }
    if (abzugVon(alt) != neu.abzug) {
      return 'Der Abzug je weiterem Versuch ist in Moodle ein anderer als der, '
          'den die neue Version bekommt (${neu.abzug}).';
    }
    for (final MapEntry(key: name, value: wert)
        in StackFrage.einstellungen.entries) {
      if (_norm(_einzig(frage, name).text) != _norm(wert)) {
        return 'Eine Einstellung von STACK ist in Moodle geändert: '
            '${_einstellungsnamen[name]}.';
      }
    }
    final eingaben = _eingaben(frage);
    for (final (was, teil, xml) in [
      for (final e in neu.eingabenXml.entries)
        ('Die Eingabe ${e.key}', eingaben[e.key]!, e.value),
      ('Der Rückmeldebaum', _rueckmeldebaum(frage), neu.rueckmeldebaumXml),
    ]) {
      if (_abweichungen(teil, xmlTeile(xml).single).isNotEmpty) {
        return '$was ist in Moodle geändert.';
      }
    }
    return null;
  } on _Unklar catch (e) {
    return e.grund;
  }
}

FrageTausch _tausche(
  StackFrageExport alt,
  FrageErzeugen erzeuge,
  Editorcode editorcode,
) {
  final frage = alt.frage;
  if (frage.attribut('type') != 'stack') {
    throw const _Unklar('Die Frage ist keine STACK-Frage.');
  }
  final kommentar = zerlegeKommentar(alt.marke, alt.variablen);
  _pruefeVariablen(kommentar.rest);
  final stand = EngineStand.ausFragenvariablen(alt.variablen);

  final eingaben = _eingaben(frage);
  final baum = _rueckmeldebaum(frage);
  _pruefeRueckmeldung(frage);
  final fragetext = _einzig(frage, 'questiontext');
  final alterText = _einzig(fragetext, 'text');
  final alterTeil = _engineTeil(alterText.text);
  final feedbackText = _einzig(_einzig(frage, 'generalfeedback'), 'text');
  final alterBlock = _musterBlock(feedbackText.text);
  final abzug = double.tryParse(_einzig(frage, 'penalty').text.trim());
  if (abzug == null) {
    throw const _Unklar('Der Abzug (penalty) der Frage ist keine Zahl.');
  }

  final fragenkennung = _fragenkennung(kommentar.rest);
  final neu = erzeuge(
    kommentar.json,
    engineStand: neuerEngineStand(stand),
    fragenkennung: fragenkennung,
    abzug: abzug,
  );
  final hoechst = frageZahl(kommentar.rest, 'hoechst');
  if (hoechst != neu.punkte) {
    throw _Unklar(
      'Die Fragenvariablen nennen $hoechst Höchstpunkte (lk_hoechst), die '
      'Anforderungen der Aufgabe geben zusammen ${neu.punkte}.',
    );
  }

  final aenderungen = _Aenderungen(frage);
  final hinweise = <TauschHinweis>[];
  void nenne(String satz) => hinweise.add((satz: satz, ausMoodle: null));

  final imCode = _editoraufgabe(alterText.text);
  if (imCode == null) {
    nenne(
      'Der bisherige Code des Editors war nicht lesbar. Ob er zur Aufgabe in den '
      'Fragenvariablen gehörte, ist nicht geprüft; was alte Versuche beim '
      'Neubewerten bekämen, ist deshalb nicht sicher.',
    );
  } else if (!imCode.gleicht(
    Editoraufgabe.aus(
      editorcode(
        jsonDecode(kommentar.json) as Map<String, Object?>,
        fragenkennung,
      ),
    ),
  )) {
    throw const _Unklar(codePasstNicht);
  }

  // Die Aufgabe gehört nicht zur Engine: Ihr JSON kommt aus Moodle, damit auch
  // ein Feld bleibt, das diese Fassung nicht kennt. Neu geschrieben wird nur der
  // Kommentar darum, denn frühere Fassungen maskierten ihn weniger streng.
  aenderungen.inhalt(
    _einzig(_einzig(frage, 'questionvariables'), 'text'),
    alsCdata(
      jsonAlsKommentar(alt.marke, jsonDecode(kommentar.json)) +
          zerlegeKommentar(alt.marke, neu.variablen).rest,
    ),
  );

  final neuerText = neu.vollerFragetext;
  final neuerTeil = _engineTeil(neuerText);
  aenderungen.inhalt(
    alterText,
    alsCdata(
      alterText.text.substring(0, alterTeil.start) +
          neuerText.substring(neuerTeil.start),
    ),
  );
  _tauscheDateien(
    aenderungen,
    fragetext,
    alterText,
    papier: alterTeil.papier,
    neu: neu.dateienXml,
  );
  hinweise.addAll(ersetztePapierfassung(alterTeil.papier, neuerTeil.papier));

  final neuerBlock = _musterBlock(neu.allgemeinesFeedback);
  aenderungen.inhalt(
    feedbackText,
    alsCdata(
      feedbackText.text.replaceRange(
        alterBlock.start,
        alterBlock.ende,
        neu.allgemeinesFeedback.substring(neuerBlock.start, neuerBlock.ende),
      ),
    ),
  );

  final fehlende = <String>[];
  final geaendert = <String>[];
  for (final MapEntry(key: name, value: wert)
      in StackFrage.einstellungen.entries) {
    final vorhanden = frage.elemente(name);
    if (vorhanden.isEmpty) {
      fehlende.add('<$name>$wert</$name>');
    } else {
      final teil = _einzig(frage, name);
      final alt = _norm(teil.text);
      if (alt.isNotEmpty && alt != _norm(wert)) {
        geaendert.add(_einstellungsnamen[name]!);
      }
      aenderungen.inhalt(teil, wert);
    }
  }
  if (geaendert.isNotEmpty) {
    nenne(
      'Einstellungen von STACK in dieser Frage wichen von denen ab, mit denen '
      'das Plugin rechnet, und sind zurückgesetzt: ${geaendert.join(', ')}.',
    );
  }
  if (fehlende.isNotEmpty) {
    aenderungen.davor(eingaben.values.first, fehlende);
  }

  void ersetze(XmlTeil teil, String xml, String was) {
    final felder = _abweichungen(teil, xmlTeile(xml).single);
    if (felder.isNotEmpty) {
      nenne(
        '$was wich von dem ab, was das Plugin schreibt '
        '(${felder.map(zitat).join(', ')}), '
        'und ist ersetzt.',
      );
    }
    aenderungen.ganz(teil, [xml]);
  }

  for (final MapEntry(key: name, value: xml) in neu.eingabenXml.entries) {
    ersetze(eingaben[name]!, xml, 'Die Eingabe $name');
  }
  ersetze(baum, neu.rueckmeldebaumXml, 'Der Rückmeldebaum');

  final tests = frage.elemente('qtest');
  if (tests.isEmpty) {
    aenderungen.dahinter(baum, neu.testsXml);
  } else {
    aenderungen.ganz(tests.first, neu.testsXml);
    tests.skip(1).forEach(aenderungen.weg);
  }
  return FrageGetauscht(aenderungen.anwenden(), hinweise);
}

/// Womit der Editor in [fragetext] rechnet; `null`, wenn sein Code beschädigt ist
/// oder es nicht sagt. Hier zählt nur, ob er sich lesen lässt, deshalb gilt die
/// strengere Prüfung der aktuellen Engine nicht.
Editoraufgabe? _editoraufgabe(String fragetext) {
  try {
    return Editoraufgabe.aus(editorcodeAus(fragetext, aktuelleEngine: false));
  } on FormatFehler {
    return null;
  }
}

/// Wie die [StackFrage.einstellungen] im Bericht heißen.
const _einstellungsnamen = {
  'questionsimplify': 'Vereinfachen',
  'assumepositive': 'Variablen als positiv annehmen',
  'assumereal': 'Variablen als reell annehmen',
  'decimals': 'Dezimaltrennzeichen',
  'scientificnotation': 'Exponentialschreibweise',
  'multiplicationsign': 'Multiplikationszeichen',
  'sqrtsign': 'Wurzelzeichen',
  'complexno': 'Zeichen der imaginären Einheit',
  'inversetrig': 'Schreibweise der Umkehrfunktionen',
  'logicsymbol': 'logische Symbole',
  'matrixparens': 'Klammern von Matrizen',
};

/// Kennung und Schlüssel der bisherigen Frage. Sie bleiben, weil Moodle beim
/// Neubewerten eine gespeicherte Antwort an der neuesten Version misst: Mit
/// anderen Zahlen wiese `lk_abnahme` sie ab, und der Versuch bekäme 0 Punkte.
Fragenkennung _fragenkennung(String rest) {
  int zahl(String name) {
    final wert = frageZahl(rest, name);
    // In diesem Bereich rechnen Editor und Maxima dasselbe Kennzeichen.
    if (wert < 1 || wert >= 2147483647) {
      throw _Unklar(
        'lk_$name in den Fragenvariablen ist keine Zahl, die das Plugin '
        'schreibt.',
      );
    }
    return wert;
  }

  return (kennung: zahl('kennung'), schluessel: zahl('schluessel'));
}

/// Das einzige Element [name] in [in_]; wirft, wenn es fehlt oder mehrfach
/// vorkommt.
XmlTeil _einzig(XmlTeil in_, String name) {
  final treffer = in_.elemente(name);
  if (treffer.length == 1) return treffer.single;
  throw _Unklar(
    treffer.isEmpty
        ? 'In <${in_.name}> der Frage fehlt <$name>.'
        : 'In <${in_.name}> der Frage steht <$name> mehrfach.',
  );
}

/// Hinter der Aufgabe dürfen nur Zeilen dieses Plugins stehen; eine eigene der
/// Lehrkraft ginge verloren. Die Abnahme vor `lk_schluessel` kann eine andere
/// Fassung sein, aber jede ihrer Definitionen beginnt mit `lk_`.
void _pruefeVariablen(String rest) {
  final zeilen = const LineSplitter().convert(rest);
  final anfang = zeilen.indexWhere((z) => z.startsWith('lk_schluessel:'));
  if (anfang < 0) {
    throw const _Unklar(
      'Die Fragenvariablen enthalten keine Zeile „lk_schluessel: …;“: Die '
      'Frage stammt aus einer sehr alten Fassung oder wurde bearbeitet.',
    );
  }
  Never unbekannt(String zeile) {
    final z = zeile.trim();
    throw _Unklar(
      'Die Fragenvariablen enthalten eine Zeile, die nicht vom Plugin stammt: '
      '${zitat(z, hoechstens: 80)}.',
    );
  }

  for (final z in zeilen.take(anfang)) {
    if (z.trim().isNotEmpty && !RegExp(r'^(\s|lk_)').hasMatch(z)) unbekannt(z);
  }
  final bekannt = RegExp(
    r'^lk_(?:schluessel|kennung|hoechst|muster|engine|abgaben_ab)'
    r'\s*:[^;:]*;\s*$',
  );
  for (final z in zeilen.skip(anfang)) {
    if (z.trim().isNotEmpty && !bekannt.hasMatch(z)) unbekannt(z);
  }
}

/// Die Eingaben der Frage, je mit ihrem Namen; genau die drei des Plugins.
Map<String, XmlTeil> _eingaben(XmlTeil frage) {
  final eingaben = frage.elemente('input');
  final namen = [
    for (final e in eingaben) e.element('name')?.text.trim() ?? '',
  ];
  if (([...namen]..sort()).join(',') != 'ans1,ans2,ans3') {
    throw _Unklar(
      'Die Frage hat andere Eingaben als ans1, ans2 und ans3: '
      '${namen.isEmpty ? 'keine' : namen.map(zitat).join(', ')}.',
    );
  }
  return {for (final (i, n) in namen.indexed) n: eingaben[i]};
}

XmlTeil _rueckmeldebaum(XmlTeil frage) {
  final baeume = frage.elemente('prt');
  if (baeume.length != 1) {
    throw _Unklar(
      'Die Frage hat ${baeume.isEmpty ? 'keinen Rückmeldebaum' : '${baeume.length} Rückmeldebäume'}, '
      'das Plugin schreibt genau einen.',
    );
  }
  final knoten = baeume.single.elemente('node').length;
  if (knoten != 1) {
    throw _Unklar(
      'Der Rückmeldebaum hat $knoten Knoten, das Plugin schreibt genau einen.',
    );
  }
  if (baeume.single.element('name')?.text.trim() != 'prt1') {
    throw const _Unklar('Der Rückmeldebaum heißt nicht prt1.');
  }
  return baeume.single;
}

void _pruefeRueckmeldung(XmlTeil frage) {
  final text = _einzig(_einzig(frage, 'specificfeedback'), 'text').text;
  if (!text.contains('[[feedback:prt1]]')) {
    throw const _Unklar(
      'In der spezifischen Rückmeldung fehlt [[feedback:prt1]].',
    );
  }
}

/// Der Block der Musterlösung im allgemeinen Feedback. Ein anderer Block muss
/// von der Lehrkraft stammen; dann ist nicht sicher, was sie damit wollte.
Zeichenblock _musterBlock(String text) {
  final bloecke = zeichenbloecke(text);
  if (bloecke == null || bloecke.length != 1) {
    throw const _Unklar(
      'Im allgemeinen Feedback steht nicht genau ein Block [[jsxgraph]] mit '
      'der Musterlösung.',
    );
  }
  final code = bloecke.single.code;
  if (blockartVon(code) != Blockart.muster && !code.contains('var MUSTER =')) {
    throw const _Unklar(
      'Der Block [[jsxgraph]] im allgemeinen Feedback ist nicht die '
      'Musterlösung des Plugins.',
    );
  }
  return bloecke.single;
}

/// Der Teil des Fragetexts, der der Engine gehört: die Papierfassung ab
/// [start], dahinter der Editor und die Eingaben bis zum Ende. Wirft, wenn er
/// sich nicht sicher vom Text der Lehrkraft trennen lässt.
({int start, String papier}) _engineTeil(String text) {
  final EditorStelle stelle;
  try {
    stelle = EditorStelle.suche(text);
  } on EditorStelleUnklar catch (e) {
    throw _Unklar(e.grund);
  }
  final papier = stelle.papier;
  if (papier == null) {
    throw const _Unklar('Die Papierfassung fehlt über dem Editor.');
  }
  if (!nurLeereHuelle(stelle.umEditor(text, papier.ende))) {
    throw const _Unklar(
      'Zwischen Papierfassung und Editor oder hinter dem Editor steht etwas, '
      'das nicht vom Plugin stammt.',
    );
  }
  return (
    start: papier.start,
    papier: text.substring(papier.start, papier.ende),
  );
}

/// Die Dateien, auf die [html] verweist.
Set<String> _verwiesen(String html) => {
  for (final m in RegExp('@@PLUGINFILE@@/([^"\'?#\\s<>]+)').allMatches(html))
    _dekodiert(ohneXmlReferenzen(m[1]!)),
};

String _dekodiert(String s) {
  try {
    return Uri.decodeComponent(s);
  } on ArgumentError {
    return s;
  }
}

/// Ersetzt die Dateien der alten Papierfassung [papier] durch die [neu]en
/// (Name zu `<file>`-Element); alle anderen bleiben.
void _tauscheDateien(
  _Aenderungen aenderungen,
  XmlTeil fragetext,
  XmlTeil text, {
  required String papier,
  required Map<String, String> neu,
}) {
  final alte = _verwiesen(papier);
  final andere = _verwiesen(text.text.replaceFirst(papier, ''));
  final offen = {...neu};
  final dateien = fragetext.elemente('file');
  for (final datei in dateien) {
    final name = datei.attribut('name') ?? '';
    if (!alte.contains(name)) {
      if (neu.containsKey(name)) {
        throw _Unklar(
          'Die Datei ${zitat(name)} im Fragetext heißt wie eine Zeichnung der neuen '
          'Papierfassung, gehört aber nicht zur alten.',
        );
      }
    } else if (offen.remove(name) case final xml?) {
      aenderungen.ganz(datei, [xml]);
    } else if (neu.containsKey(name) || !andere.contains(name)) {
      aenderungen.weg(datei);
    }
  }
  if (offen.isNotEmpty) {
    aenderungen.dahinter(dateien.lastOrNull ?? text, [...offen.values]);
  }
}

/// Die Felder, in denen [alt] von [neu] abweicht. Ein Feld, das nur [neu] hat,
/// kennt die Instanz nicht; eines, das nur [alt] hat, zählt, wenn etwas darin
/// steht.
List<String> _abweichungen(XmlTeil alt, XmlTeil neu) {
  final a = _felder(alt), n = _felder(neu);
  return [
    for (final MapEntry(key: name, value: wert) in a.entries)
      if (wert != (n[name] ?? '')) name.split('/').last,
  ];
}

Map<String, String> _felder(XmlTeil teil, [String pfad = '']) => {
  for (final k in teil.kinder)
    if (k.name case final name?)
      if (name == 'text')
        pfad: _norm(k.text)
      else if (k.kinder.any((x) => x.name != null))
        ..._felder(k, '$pfad/$name')
      else
        '$pfad/$name': _norm(k.text),
};

/// Moodle schreibt Zahlen mit anderen Nachkommastellen und Zeilenenden als
/// `\r\n`, der Texteditor im Frageformular setzt zwischen Absätze einen
/// Zeilenumbruch; nichts davon ist eine Änderung.
String _norm(String s) {
  final t = s
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(_zwischenBloecken, (m) => m[1]!)
      .trim();
  return double.tryParse(t)?.toString() ?? t;
}

/// Ein Leerzeichen zwischen zwei Marken von Blockelementen; der Browser zeigt es
/// nicht.
final _zwischenBloecken = () {
  const block =
      r'</?(?:p|div|ul|ol|li|h[1-6]|table|thead|tbody|tr|td|th|blockquote|pre|hr)'
      r'\b[^<>]*>';
  return RegExp('($block) (?=$block)', caseSensitive: false);
}();

/// Sammelt Ersetzungen in einem Element und lässt alles dazwischen stehen.
final class _Aenderungen {
  final XmlTeil _in;
  final _liste = <({int von, int bis, String neu})>[];

  _Aenderungen(this._in);

  /// Der Leerraum vor [teil], mit dem auch neue Nachbarn eingerückt werden.
  String _einzug(XmlTeil teil) {
    var von = teil.start;
    while (von > 0 && ' \t\r\n'.contains(teil.quelle[von - 1])) {
      von--;
    }
    return teil.quelle.substring(von, teil.start);
  }

  void inhalt(XmlTeil teil, String neu) {
    if (teil.innenStart == teil.ende) {
      // Ein leeres Element in der kurzen Schreibweise hat kein Inneres.
      _liste.add((
        von: teil.start,
        bis: teil.ende,
        neu: '<${teil.name}>$neu</${teil.name}>',
      ));
    } else {
      _liste.add((von: teil.innenStart, bis: teil.innenEnde, neu: neu));
    }
  }

  void ganz(XmlTeil teil, List<String> neu) => _liste.add((
    von: teil.start,
    bis: teil.ende,
    neu: neu.join(_einzug(teil)),
  ));

  void davor(XmlTeil teil, List<String> neu) => _liste.add((
    von: teil.start,
    bis: teil.start,
    neu: [for (final n in neu) '$n${_einzug(teil)}'].join(),
  ));

  void dahinter(XmlTeil teil, List<String> neu) => _liste.add((
    von: teil.ende,
    bis: teil.ende,
    neu: [for (final n in neu) '${_einzug(teil)}$n'].join(),
  ));

  void weg(XmlTeil teil) => _liste.add((
    von: teil.start - _einzug(teil).length,
    bis: teil.ende,
    neu: '',
  ));

  String anwenden() {
    // Bei gleicher Stelle zählt die Reihenfolge des Eintragens.
    final sortiert = [..._liste.indexed]
      ..sort((a, b) {
        final stelle = a.$2.von.compareTo(b.$2.von);
        return stelle != 0 ? stelle : a.$1.compareTo(b.$1);
      });
    final aus = StringBuffer();
    var ab = _in.start;
    for (final (_, a) in sortiert) {
      aus
        ..write(_in.quelle.substring(ab, a.von))
        ..write(a.neu);
      ab = a.bis;
    }
    aus.write(_in.quelle.substring(ab, _in.ende));
    return aus.toString();
  }
}
