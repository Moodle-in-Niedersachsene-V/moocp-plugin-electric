/// Die Prüfregeln von moocp für Elemente (`elementFehler` in
/// `lib/moodle/elemente.dart` von moocp), als Kopie hier, damit das Plugin
/// keine Datei erzeugt, die moocp beim Schreiben abwiese. moocp prüft ohne den
/// Kopf, den es selbst setzt; so auch hier. Ändern sich die Regeln dort,
/// müssen sie hier folgen; der Test `element_datei_test.dart` hält die
/// bekannten Fälle fest.
library;

const _kopfAnfang = '<!-- moocp: Kopf des Elements, setzt die App -->';
const _kopfEnde = '<!-- /moocp -->';

final _kopf = RegExp(
  '${RegExp.escape(_kopfAnfang)}[\\s\\S]*?${RegExp.escape(_kopfEnde)}\\n?',
);

/// Der Text ohne den Kopf, den moocp einfügt.
String ohneMoocpKopf(String text) => text.replaceAll(_kopf, '');

/// Code im Sinne der Regeln: der Inhalt der Skriptelemente und der
/// Ereignis-Attribute.
String _code(String t) => [
  for (final m in RegExp(
    r'<script\b[^>]*>(.*?)</script\s*>',
    caseSensitive: false,
    dotAll: true,
  ).allMatches(t))
    m.group(1)!,
  for (final m in RegExp(
    r'''\son[a-z]+\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
    caseSensitive: false,
  ).allMatches(t))
    m.group(1) ?? m.group(2) ?? m.group(3)!,
].join('\n');

final _netz = [
  (RegExp(r'(^|[;{}\s])import\b', multiLine: true), 'import'),
  (RegExp(r'\bfetch\s*\('), 'fetch'),
  (RegExp(r'\bXMLHttpRequest\b'), 'XMLHttpRequest'),
  (RegExp(r'\bWebSocket\b'), 'WebSocket'),
  (RegExp(r'\bEventSource\b'), 'EventSource'),
  (RegExp(r'\bsendBeacon\b'), 'sendBeacon'),
  (RegExp(r'\bimportScripts\b'), 'importScripts'),
];

// Die drei Nachrichten an den Abgabebaustein im Wortlaut, wie moocp sie
// zulässt (`lib/moodle/submission_block.dart` dort): nur diese Felder in dieser
// Reihenfolge, als `state` und `open` nur der Name einer Variablen.
const _nachricht =
    r'(?<![\w$.])(?:window\s*\.\s*)?parent\s*\.\s*postMessage\s*\(\s*\{\s*'
    r'moocpSubmission\s*:\s*1\s*,\s*type\s*:\s*';
const _ziel = r'''\s*\}\s*,\s*(?:'\*'|"\*")\s*\)''';
final _anmelden = RegExp('$_nachricht(?:\'register\'|"register")$_ziel');
final _abgeben = RegExp(
  '$_nachricht(?:\'submit\'|"submit")'
  r'\s*,\s*state(?:\s*:\s*[A-Za-z_$][\w$]*)?'
  '$_ziel',
);
final _aenderungen = RegExp(
  '$_nachricht(?:\'changes\'|"changes")'
  r'\s*,\s*open(?:\s*:\s*[A-Za-z_$][\w$]*)?'
  '$_ziel',
);

/// Ob die Element-Datei [text] ihren Stand an den Abgabebaustein von moocp
/// gibt, also für die Beschreibung einer Aktivität Aufgabe erzeugt ist.
bool gibtStandAb(String text) => _anmelden.hasMatch(ohneMoocpKopf(text));

/// Was in einem Element nicht geht, je als Satz; leer heißt in Ordnung.
List<String> elementFehler(String text) {
  final t = ohneMoocpKopf(text);
  final code = _code(t)
      .replaceAll(_anmelden, 'void 0')
      .replaceAll(_abgeben, 'void 0')
      .replaceAll(_aenderungen, 'void 0');
  final aus = <String>[];
  void wenn(
    String muster,
    String satz, {
    bool gross = false,
    bool nurCode = false,
  }) {
    if (RegExp(muster, caseSensitive: gross).hasMatch(nurCode ? code : t)) {
      aus.add(satz);
    }
  }

  // Adressen in Attributen, CSS und Zeichenketten; Namensräume des W3C sind
  // keine Quelle.
  for (final m in RegExp(
    '''(?:[=("'`]\\s*|@import\\s+)((?:https?:)?//[^\\s"'`)<>]+)''',
    caseSensitive: false,
  ).allMatches(t)) {
    final adresse = m.group(1)!;
    if (RegExp(
      r'^(?:https?:)?//www\.w3\.org/',
      caseSensitive: false,
    ).hasMatch(adresse)) {
      continue;
    }
    aus.add(
      'Adresse „$adresse“: Ein Element lädt nichts und verweist nirgendwohin.',
    );
    break;
  }
  for (final (muster, was) in _netz) {
    if (muster.hasMatch(code)) {
      aus.add('Im Code steht $was: Ein Element lädt und sendet nichts.');
    }
  }
  wenn(
    r'\b(?:localStorage|sessionStorage|indexedDB)\b|document\s*\.\s*cookie',
    'Speichern im Browser: Ein Element merkt sich nichts.',
    gross: true,
    nurCode: true,
  );
  wenn(
    r'(?<![\w$.])(?:window\s*\.\s*)?(?:parent|top|opener)\s*\.',
    'Zugriff auf die Moodle-Seite (parent/top/opener).',
    gross: true,
    nurCode: true,
  );
  wenn(r'<script\b[^>]*\bsrc\s*=', 'Nachgeladenes Skript (<script src>).');
  wenn(r'<(?:iframe|frame|object|embed)\b', 'Rahmen oder Einbettung.');
  wenn(r'<meta\b[^>]*http-equiv', '<meta http-equiv> setzt nur moocp.');
  wenn(r'<base\b', '<base> ist gesperrt.');
  return aus;
}
