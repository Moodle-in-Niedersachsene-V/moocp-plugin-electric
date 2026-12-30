/// Die Blöcke von STACK (`[[if …]]…[[/if]]`) in einem Text der Lehrkraft: was
/// darin Code ist und ob sie vollständig sind.
library;

/// Was für STACK kein HTML ist: Blöcke, deren Inhalt Code oder eine Notiz ist,
/// und CAS-Ausdrücke.
final _code = RegExp(
  r'\[\[\s*(jsxgraph|javascript|script|style|geogebra|parsons|iframe|comment|'
  r'escape|todo)\b[^\]]*\]\][\s\S]*?\[\[\s*/\s*\1\s*\]\]|'
  r'\{@[\s\S]*?@\}|\{#[\s\S]*?#\}',
);

/// Anfang und Ende eines Blocks, `[[else]]` und Blöcke ohne Ende (`[[… /]]`).
/// Eingaben (`[[input:ans1]]`) sind keine.
final _marke = RegExp(
  r'''\[\[\s*(/?)\s*([a-zA-Z]\w*)(?:\s+[\w-]+\s*=\s*(?:"[^"]*"|'[^']*'))*\s*(/?)\s*\]\]''',
);

/// Die Marke eines Blocks von STACK und ihre Stelle.
typedef BlockMarke = ({BlockArt art, String name, int start, int ende});

enum BlockArt { anfang, zweig, ende }

String _leer(Match m) => ' ' * m[0]!.length;

/// [text] ohne Code: Blöcke mit Code und CAS-Ausdrücke sind durch gleich viele
/// Leerzeichen ersetzt, die Stellen im Übrigen bleiben.
String ohneStackCode(String text) => text.replaceAllMapped(_code, _leer);

/// Wie [ohneStackCode], auch ohne die Marken der übrigen Blöcke.
String ohneStack(String text) =>
    ohneStackCode(text).replaceAllMapped(_marke, _leer);

/// Die Marken der Blöcke in [text], außer denen mit Code.
List<BlockMarke> blockMarken(String text) => [
  for (final m in _marke.allMatches(ohneStackCode(text)))
    if (m[3]!.isEmpty)
      (
        art: m[1] == '/'
            ? BlockArt.ende
            : const {'else', 'elif'}.contains(m[2])
            ? BlockArt.zweig
            : BlockArt.anfang,
        name: m[2]!,
        start: m.start,
        ende: m.end,
      ),
];

/// Ob jeder Block in [text] darin beginnt und endet.
bool bloeckeVollstaendig(String text) {
  final offen = <String>[];
  for (final m in blockMarken(text)) {
    switch (m.art) {
      case BlockArt.anfang:
        offen.add(m.name);
      case BlockArt.zweig:
        if (offen.lastOrNull != 'if') return false;
      case BlockArt.ende:
        if (offen.isEmpty || offen.removeLast() != m.name) return false;
    }
  }
  return offen.isEmpty;
}
