import 'package:test/test.dart';

/// Ein Knoten eines gelesenen SVG.
class SvgKnoten {
  final String name;
  final Map<String, String> attribute;
  final List<SvgKnoten> kinder = [];
  final StringBuffer text = StringBuffer();

  SvgKnoten(this.name, this.attribute);

  /// Dieser Knoten und alle darunter.
  Iterable<SvgKnoten> get alle sync* {
    yield this;
    for (final k in kinder) {
      yield* k.alle;
    }
  }

  /// Die Klassen des Knotens.
  Set<String> get klassen => (attribute['class'] ?? '').split(' ').toSet();

  double zahl(String schluessel) => double.parse(attribute[schluessel]!);

  /// Die Verschiebung der Transformation `translate(x y)`; (0, 0) ohne sie.
  (double, double) get verschiebung {
    final m = RegExp(r'translate\((-?[\d.]+) (-?[\d.]+)\)')
        .firstMatch(attribute['transform'] ?? '');
    return m == null ? (0, 0) : (double.parse(m[1]!), double.parse(m[2]!));
  }
}

String _entschluesselt(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&amp;', '&');

/// Liest [xml] und prüft dabei, dass es wohlgeformt ist (Tags geschachtelt,
/// Attribute in Anführungszeichen, keine rohen `<` und `&` im Text, eine
/// Wurzel).
SvgKnoten leseSvg(String xml) {
  final stapel = <SvgKnoten>[];
  SvgKnoten? wurzel;
  var ende = 0;
  void text(String t) {
    expect(t.contains('<'), isFalse, reason: t);
    expect(
      RegExp(r'&(?!amp;|lt;|gt;|quot;|apos;|#\d+;)').hasMatch(t),
      isFalse,
      reason: t,
    );
    if (stapel.isNotEmpty) stapel.last.text.write(_entschluesselt(t));
  }

  for (final m in RegExp('<[^>]*>').allMatches(xml)) {
    text(xml.substring(ende, m.start));
    ende = m.end;
    final tag = m[0]!;
    if (tag.startsWith('</')) {
      expect(stapel, isNotEmpty, reason: tag);
      expect(tag, '</${stapel.removeLast().name}>');
      continue;
    }
    final k = RegExp(r'^<([A-Za-z][\w-]*)((?:\s+[\w:-]+="[^"<]*")*)\s*(/?)>$')
        .firstMatch(tag);
    expect(k, isNotNull, reason: tag);
    final attribute = {
      for (final a in RegExp(r'([\w:-]+)="([^"]*)"').allMatches(k![2]!))
        a[1]!: _entschluesselt(a[2]!),
    };
    final knoten = SvgKnoten(k[1]!, attribute);
    if (stapel.isEmpty) {
      expect(wurzel, isNull, reason: 'Es gibt nur eine Wurzel.');
      wurzel = knoten;
    } else {
      stapel.last.kinder.add(knoten);
    }
    if (k[3] != '/') stapel.add(knoten);
  }
  text(xml.substring(ende));
  expect(stapel, isEmpty);
  return wurzel!;
}
