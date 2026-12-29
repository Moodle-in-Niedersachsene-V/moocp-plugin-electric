/// Tauscht in einer Frage aus Moodle die Engine (ADR 0031): Ausgangspunkt ist
/// die exportierte XML, ersetzt werden nur die Teile, die der Engine gehören,
/// alles andere bleibt zeichengleich. Ist eine Stelle nicht eindeutig, entsteht
/// keine Frage, sondern der Grund.
library;

import 'dart:convert';

import '../engine/engine_stand.dart';
import '../json/json_lesen.dart';
import '../moodle/aufgabentext.dart';
import '../moodle/druck_fassung.dart';
import '../text/zitat.dart';
import 'auswertung_text.dart';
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
  final List<String> hinweise;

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
/// Ob ein Austausch angebracht ist (Nummer der Engine, Trockenlauf, Sachnummer),
/// entscheidet der Aufrufer vorher.
FrageTausch tauscheFrage(
  StackFrageExport alt, {
  required FrageErzeugen erzeuge,
}) {
  try {
    return _tausche(alt, erzeuge);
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

FrageTausch _tausche(StackFrageExport alt, FrageErzeugen erzeuge) {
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

  final neu = erzeuge(
    kommentar.json,
    engineStand: neuerEngineStand(stand),
    fragenkennung: _fragenkennung(kommentar.rest),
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
  final hinweise = <String>[];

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
  if (_lesetext(alterTeil.papier) != _lesetext(neuerTeil.papier)) {
    hinweise.add(
      'Der Text der Papierfassung wich von dem ab, den das Plugin schreibt, '
      'und ist ersetzt.',
    );
  }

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
    hinweise.add(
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
      hinweise.add(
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

final _blockAnfang = RegExp(r'\[\[\s*jsxgraph\b([^\]]*)\]\]');
final _blockEnde = RegExp(r'\[\[\s*/\s*jsxgraph\s*\]\]');
final _platzhalter = RegExp(
  r'\[\[\s*(?:input|validation)\s*:\s*ans[1-3]\s*\]\]',
);

typedef _Block = ({int start, int ende, String attribute, String code});

/// Die Zeichenblöcke in [text]; `null`, wenn Anfang und Ende nicht zueinander
/// passen.
List<_Block>? _bloecke(String text) {
  final anfaenge = _blockAnfang.allMatches(text).toList();
  final enden = _blockEnde.allMatches(text).toList();
  if (anfaenge.length != enden.length) return null;
  var ab = 0;
  final aus = <_Block>[];
  for (final (i, a) in anfaenge.indexed) {
    final e = enden[i];
    if (a.start < ab || e.start < a.end) return null;
    aus.add((
      start: a.start,
      ende: e.end,
      attribute: a[1]!,
      code: text.substring(a.end, e.start),
    ));
    ab = e.end;
  }
  return aus;
}

/// Der Block der Musterlösung im allgemeinen Feedback. Ein anderer Block muss
/// von der Lehrkraft stammen; dann ist nicht sicher, was sie damit wollte.
_Block _musterBlock(String text) {
  final bloecke = _bloecke(text);
  if (bloecke == null || bloecke.length != 1) {
    throw const _Unklar(
      'Im allgemeinen Feedback steht nicht genau ein Block [[jsxgraph]] mit '
      'der Musterlösung.',
    );
  }
  if (!bloecke.single.code.contains('var MUSTER =')) {
    throw const _Unklar(
      'Der Block [[jsxgraph]] im allgemeinen Feedback ist nicht die '
      'Musterlösung des Plugins.',
    );
  }
  return bloecke.single;
}

final _papierBild = RegExp(
  r'@@PLUGINFILE@@/[^"<>\s]*-(?:bausteine|bauteile)\.svg',
);

/// Der Teil des Fragetexts, der der Engine gehört: die Papierfassung ab
/// [start], dahinter der Editor und die Eingaben bis zum Ende. Wirft, wenn er
/// sich nicht sicher vom Text der Lehrkraft trennen lässt.
///
/// Über dem Editor darf alles stehen, auch ein eigener Zeichenblock und ein
/// eigener Abschnitt nur für den Druck: Den Editor kennzeichnen seine Eingaben,
/// die Papierfassung ihre Zeichnung.
({int start, String papier}) _engineTeil(String text) {
  final bloecke = _bloecke(text);
  final editoren = bloecke
      ?.where((b) => b.attribute.contains('input-ref-ans1'))
      .toList();
  if (editoren == null || editoren.length != 1) {
    throw const _Unklar(
      'Der Block des Editors ist im Fragetext nicht eindeutig zu erkennen.',
    );
  }
  final editor = editoren.single;
  final papiere = <({int start, int ende})>[];
  for (final m in divMitKlasse('ab-nur-drucken').allMatches(text)) {
    if (m.start >= editor.start) break;
    final ende = divEnde(text, m.start);
    if (ende == null || ende > editor.start) continue;
    if (_papierBild.hasMatch(text.substring(m.start, ende))) {
      papiere.add((start: m.start, ende: ende));
    }
  }
  if (papiere.length != 1) {
    throw _Unklar(
      'Die Papierfassung ${papiere.isEmpty ? 'fehlt über dem Editor' : 'steht mehrfach über dem Editor'}.',
    );
  }
  final papier = papiere.single;
  if (_platzhalter.hasMatch(text.substring(0, editor.start))) {
    throw const _Unklar('Eine Eingabe steht über dem Editor.');
  }
  final huelle =
      text.substring(papier.ende, editor.start) +
      text.substring(editor.ende).replaceAll(_platzhalter, '');
  if (!_nurHuelle(huelle)) {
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

/// Ob [html] nur leere, in sich geschlossene Behälter enthält: Alles andere,
/// auch ein Bild, ein Kommentar oder das Ende eines Behälters, der über der
/// Papierfassung beginnt, ginge beim Ersetzen verloren.
bool _nurHuelle(String html) {
  final offen = <String>[];
  var geschlossen = true;
  final rest = html.replaceAllMapped(
    RegExp(r'<(/?)(div|p|span)\b[^>]*>|<br\s*/?>', caseSensitive: false),
    (m) {
      final name = m[2]?.toLowerCase();
      if (name == null) return '';
      if (m[1] != '/') {
        offen.add(name);
      } else if (offen.isEmpty || offen.removeLast() != name) {
        geschlossen = false;
      }
      return '';
    },
  );
  return geschlossen &&
      offen.isEmpty &&
      rest.replaceAll(RegExp('&nbsp;|&#160;|\u00a0'), '').trim().isEmpty;
}

String _lesetext(String html) => htmlAlsLesetext(html, hoechstens: html.length);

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
/// `\r\n`; beides ist keine Änderung.
String _norm(String s) {
  final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return double.tryParse(t)?.toString() ?? t;
}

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
