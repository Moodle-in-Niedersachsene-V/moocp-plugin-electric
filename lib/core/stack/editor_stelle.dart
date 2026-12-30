/// Wo in einem Fragetext aus Moodle Papierfassung und Editor stehen. Austausch
/// der Engine und Neuerzeugen durch die KI trennen damit den Text der Lehrkraft
/// vom Teil des Plugins.
///
/// Über dem Editor darf alles stehen, auch ein eigener Zeichenblock und ein
/// eigener Abschnitt nur für den Druck: Den Editor kennzeichnen seine Eingaben,
/// die Papierfassung ihre Zeichnung.
library;

import '../moodle/aufgabentext.dart';

/// Papierfassung und Editor sind im Fragetext nicht sicher zu erkennen; [grund]
/// ist ein Satz ohne Inhalt aus Moodle.
final class EditorStelleUnklar implements Exception {
  final String grund;

  const EditorStelleUnklar(this.grund);

  @override
  String toString() => 'EditorStelleUnklar: $grund';
}

/// Ein Block `[[jsxgraph …]]…[[/jsxgraph]]`.
typedef Zeichenblock = ({int start, int ende, String attribute, String code});

final _blockAnfang = RegExp(r'\[\[\s*jsxgraph\b([^\]]*)\]\]');
final _blockEnde = RegExp(r'\[\[\s*/\s*jsxgraph\s*\]\]');

/// Die Zeichenblöcke in [text]; `null`, wenn Anfang und Ende nicht zueinander
/// passen.
List<Zeichenblock>? zeichenbloecke(String text) {
  final anfaenge = _blockAnfang.allMatches(text).toList();
  final enden = _blockEnde.allMatches(text).toList();
  if (anfaenge.length != enden.length) return null;
  var ab = 0;
  final aus = <Zeichenblock>[];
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

/// Ob [block] der Editor des Plugins ist: Nur er hat Eingaben.
bool istEditorblock(Zeichenblock block) =>
    block.attribute.contains('input-ref-ans1');

final _platzhalter = RegExp(
  r'\[\[\s*(?:input|validation)\s*:\s*ans[1-3]\s*\]\]',
);

final _papierBild = RegExp(
  r'@@PLUGINFILE@@/[^"<>\s]*-(?:bausteine|bauteile)\.svg',
);

/// Die sicher erkannte Stelle in einem Fragetext.
final class EditorStelle {
  /// Der Block des Editors.
  final int editorStart, editorEnde;

  /// Die Papierfassung über dem Editor; `null`, wenn keine da ist, wie in Fragen
  /// aus der Zeit vor ihr.
  final ({int start, int ende})? papier;

  const EditorStelle._(this.editorStart, this.editorEnde, this.papier);

  /// Sucht die Stelle in [text]. Wirft [EditorStelleUnklar], wenn Editor oder
  /// Papierfassung nicht eindeutig sind oder eine Eingabe des Editors darüber
  /// steht.
  factory EditorStelle.suche(String text) {
    final editoren = zeichenbloecke(text)?.where(istEditorblock).toList();
    if (editoren == null || editoren.length != 1) {
      throw const EditorStelleUnklar(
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
    if (papiere.length > 1) {
      throw const EditorStelleUnklar(
        'Die Papierfassung steht mehrfach über dem Editor.',
      );
    }
    if (_platzhalter.hasMatch(text.substring(0, editor.start))) {
      throw const EditorStelleUnklar('Eine Eingabe steht über dem Editor.');
    }
    return EditorStelle._(editor.start, editor.ende, papiere.firstOrNull);
  }

  /// Was in [text] von [ab] bis zum Editor und hinter ihm steht, ohne die
  /// Eingaben: beim Plugin nur leere Behälter.
  String umEditor(String text, int ab) =>
      text.substring(ab, editorStart) +
      text.substring(editorEnde).replaceAll(_platzhalter, '');
}

final _behaelter = RegExp(
  r'<(/?)(div|p|span)\b[^>]*>|<br\s*/?>',
  caseSensitive: false,
);

/// Ob [html] nur leere, in sich geschlossene Behälter enthält: Alles andere,
/// auch ein Bild, ein Kommentar oder das Ende eines Behälters, der weiter oben
/// beginnt, ginge beim Ersetzen verloren.
bool nurLeereHuelle(String html) {
  final offen = <String>[];
  for (final m in _behaelter.allMatches(html)) {
    final name = m[2]?.toLowerCase();
    if (name == null) continue;
    if (m[1] != '/') {
      offen.add(name);
    } else if (offen.isEmpty || offen.removeLast() != name) {
      return false;
    }
  }
  return offen.isEmpty && _istLeer(html.replaceAll(_behaelter, ''));
}

/// Ob [html] keinen Inhalt hat, abgesehen von leeren Behältern und den
/// schließenden Marken solcher, die weiter oben beginnen.
bool ohneInhalt(String html) => _istLeer(
  html
      .replaceAll(_behaelter, '')
      .replaceAll(RegExp(r'</[a-zA-Z][\w:-]*\s*>'), ''),
);

bool _istLeer(String s) =>
    s.replaceAll(RegExp('&nbsp;|&#160;|\u00a0'), '').trim().isEmpty;
