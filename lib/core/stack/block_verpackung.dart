/// Der Code eines Blocks `[[jsxgraph]]`, wie er in Moodle steht: verpackt, damit
/// er das Speichern im Frageformular übersteht (ADR 0032).
///
/// Der Texteditor des Formulars liest den Code als HTML: Er macht aus
/// Zeilenumbrüchen Leerzeichen, maskiert `&` und `>` und baut um, was wie ein
/// Tag aussieht. Deshalb steht der Code als Zeichenkette aus Wortzeichen in
/// einem kurzen Start, der selbst ohne `<`, `>`, `&`, Kommentare und bedeutsame
/// Zeilenumbrüche auskommt.
library;

import 'dart:convert';
import 'dart:io';

import 'stack_text.dart';
import 'stack_vorlagen.dart';

/// Welcher der beiden Blöcke einer Frage: [namen] sind die Bezeichner, die STACK
/// ihm mitgibt.
enum Blockart {
  editor('Editor', ['divid', 'stack_js', 'ans1Ref', 'ans2Ref', 'ans3Ref']),
  muster('Musterloesung', ['divid']);

  /// Steht im Start; daran ist der Block auch beschädigt zu erkennen.
  final String kennung;
  final List<String> namen;

  const Blockart(this.kennung, this.namen);
}

/// 62 Zeichen für die Werte 0 bis 61; 62 und 63 sind `_0` und `_1`. So besteht
/// die Nutzlast nur aus Wortzeichen, und weder STACK noch ein Filter von Moodle,
/// der ganze Wörter oder Satzzeichen sucht, findet etwas darin.
const _zeichen =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

/// Nach so vielen Werten steht ein Komma: Reguläre Ausdrücke, die ein Wort bis
/// zum Ende lesen und zurückgehen, blieben an einem Wort von Hunderttausenden
/// Zeichen hängen.
const _stueck = 1000;

/// Packt [code] ein. Wirft [StackFrageFehler], wenn der fertige Block etwas
/// enthält, das den Texteditor nicht übersteht.
String verpackterBlock(String code, Blockart art) {
  final block = _start(art).replaceFirst('@@NUTZLAST@@', _kodiert(code));
  final m = RegExp('[<>&]').firstMatch(block);
  if (m != null) {
    throw StackFrageFehler('Im verpackten Block steht „${m[0]}“.');
  }
  return block;
}

/// Ob [block] verpackt ist, auch wenn er beschädigt ist.
bool istVerpackt(String block) => block.contains(_vorNutzlast);

/// Der Code in [block]; `null`, wenn er nicht verpackt oder nicht mehr
/// vollständig ist.
String? entpackterBlock(String block) {
  final teile = _zerlegt(block);
  return teile == null ? null : _dekodiert(teile.nutzlast);
}

/// Ob der Code in [block] im Browser nicht mehr startet, weil ihn der Texteditor
/// von Moodle umgebaut hat. Mit [aktuelleEngine] gilt als beschädigt auch jeder
/// verpackte Block, dessen Start nicht der dieses Plugins ist, und jeder nicht
/// verpackte.
bool istBeschaedigt(String block, {bool aktuelleEngine = false}) {
  if (!istVerpackt(block)) return aktuelleEngine || _umgebaut.hasMatch(block);
  final teile = _zerlegt(block);
  if (teile == null || _dekodiert(teile.nutzlast) == null) return true;
  if (RegExp('[<>&]').hasMatch(teile.davor + teile.danach)) return true;
  return aktuelleEngine &&
      !Blockart.values.any(
        (art) =>
            _einzeilig(_start(art)) ==
            _einzeilig('${teile.davor}@@NUTZLAST@@${teile.danach}'),
      );
}

/// Die Art von [block]; `null`, wenn er nicht verpackt ist.
Blockart? blockartVon(String block) => istVerpackt(block)
    ? Blockart.values
          .where((a) => block.contains("var block = '${a.kennung}'"))
          .firstOrNull
    : null;

/// Spuren des Texteditors in unverpacktem Code: Der erste Zeilenumbruch fehlt,
/// oder Zeichen von Operatoren sind maskiert.
final _umgebaut = RegExp(
  r"^\s*\(function \w*\s?\(\) \{\s*'use strict';[ \u00a0]*[^\s]|"
  '=&gt;|&amp;&amp;',
);

String _einzeilig(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

const _vorNutzlast = "var nutzlast = '";

({String davor, String nutzlast, String danach})? _zerlegt(String block) {
  final anfang = block.indexOf(_vorNutzlast);
  if (anfang < 0) return null;
  final von = anfang + _vorNutzlast.length;
  final bis = block.indexOf("'", von);
  if (bis < 0) return null;
  return (
    davor: block.substring(0, von),
    nutzlast: block.substring(von, bis),
    danach: block.substring(bis),
  );
}

/// Zeichen außerhalb von ASCII stehen wie bei `unescape` als `%uXXXX`; der Start
/// braucht dann keinen Dekodierer für UTF-8.
String _alsAscii(String code) => code.replaceAllMapped(
  RegExp('[^\\x00-\\x24\\x26-\\x7f]'),
  (m) => m[0] == '%'
      ? '%25'
      : [
          for (final e in m[0]!.codeUnits)
            '%u${e.toRadixString(16).padLeft(4, '0')}',
        ].join(),
);

String _ausAscii(String text) => text.replaceAllMapped(
  RegExp('%(?:u([0-9a-f]{4})|25)'),
  (m) => m[1] == null ? '%' : String.fromCharCode(int.parse(m[1]!, radix: 16)),
);

String _kodiert(String code) {
  final bytes = ZLibEncoder(level: 9).convert(ascii.encode(_alsAscii(code)));
  final aus = StringBuffer();
  var rest = 0, offen = 0, zahl = 0;
  void schreibe(int wert) {
    if (zahl > 0 && zahl % _stueck == 0) aus.write(',');
    aus.write(wert < _zeichen.length ? _zeichen[wert] : '_${wert - 62}');
    zahl++;
  }

  // Das niederwertige Bit zuerst, wie zlib seine Bits liest.
  for (final b in bytes) {
    rest |= b << offen;
    offen += 8;
    while (offen >= 6) {
      schreibe(rest & 63);
      rest >>= 6;
      offen -= 6;
    }
  }
  if (offen > 0) schreibe(rest);
  return aus.toString();
}

String? _dekodiert(String nutzlast) {
  if (!RegExp(r'^(?:[A-Za-z0-9]|_[01]|,)+$').hasMatch(nutzlast)) return null;
  final bytes = <int>[];
  var rest = 0, offen = 0;
  for (final m in RegExp('_[01]|[A-Za-z0-9]').allMatches(nutzlast)) {
    final z = m[0]!;
    rest |= (z.length == 2 ? 62 + int.parse(z[1]) : _werte[z]!) << offen;
    offen += 6;
    if (offen >= 8) {
      bytes.add(rest & 255);
      rest >>= 8;
      offen -= 8;
    }
  }
  final List<int> text;
  try {
    text = ZLibDecoder().convert(bytes);
  } on FormatException {
    return null;
  }
  // Einem abgeschnittenen Strom gibt der Dekodierer ohne Fehler seinen Anfang
  // zurück; die Prüfsumme am Ende zeigt es.
  if (bytes.length < 4 || _adler32(text) != _zahl(bytes)) return null;
  return _ausAscii(latin1.decode(text));
}

final _werte = {for (var i = 0; i < _zeichen.length; i++) _zeichen[i]: i};

int _zahl(List<int> bytes) =>
    bytes.sublist(bytes.length - 4).fold(0, (s, b) => s << 8 | b);

int _adler32(List<int> bytes) {
  var a = 1, b = 0;
  for (final x in bytes) {
    a = (a + x) % 65521;
    b = (b + a) % 65521;
  }
  return b << 16 | a;
}

/// Der Start eines Blocks mit `@@NUTZLAST@@` an der Stelle des verpackten Codes.
///
/// Er packt selbst aus (RFC 1950/1951), statt `DecompressionStream` zu benutzen:
/// So beginnt der Editor im selben Zug wie der Block und braucht keinen neueren
/// Browser. Verglichen und geschoben wird nur mit Grundrechenarten, weil `<`,
/// `>` und `&` nicht darin stehen dürfen.
String _start(Blockart art) =>
    '''
(function () {
'use strict';
${ohneKommentareUndEinzug(startFehler)}
var block = '${art.kennung}';
$_vorNutzlast@@NUTZLAST@@';
${ohneKommentareUndEinzug(_entpacker)}
try {
Function(${art.namen.map((n) => "'$n'").join(', ')}, unescape(entpacke(nutzlast)))(${art.namen.map((n) => "typeof $n === 'undefined' ? undefined : $n").join(', ')});
} catch (fehler) {
zeigeStartFehler(fehler);
}
})();''';

const _entpacker =
    '''
  function entpacke(text) {
    var zeichen = '$_zeichen';
    var stelle = 0, rest = 0, offen = 0, gelesen = 0, aus = [];
    function defekt() {
      return new Error('Der Code (' + block + ') in der Frage ist defekt.');
    }
    function naechster() {
      var z = text.charAt(stelle++);
      if (z === ',') z = text.charAt(stelle++);
      if (z === '_') return 62 + Number(text.charAt(stelle++));
      var wert = z ? zeichen.indexOf(z) : -1;
      if (wert === -1) throw defekt();
      return wert;
    }
    function bits(anzahl) {
      var wert = 0, stufe = 1;
      while (anzahl--) {
        if (!offen) {
          rest = naechster();
          offen = 6;
        }
        wert += rest % 2 * stufe;
        rest = Math.floor(rest / 2);
        stufe *= 2;
        offen--;
        gelesen++;
      }
      return wert;
    }
    // Schluessel ist der Code mit einer 1 davor: So gehoeren die Laenge und der Wert zusammen.
    function tabelle(laengen) {
      var anzahl = [], code = 0, folgende = [], symbole = [], i;
      for (i = 0; i !== 16; i++) anzahl.push(0);
      laengen.forEach(function (l) { if (l) anzahl[l]++; });
      for (i = 1; i !== 16; i++) {
        code = (code + anzahl[i - 1]) * 2;
        folgende[i] = Math.pow(2, i) + code;
      }
      laengen.forEach(function (l, s) { if (l) symbole[folgende[l]++] = s; });
      return symbole;
    }
    function symbol(symbole) {
      var code = 1, n = 15;
      while (n--) {
        code = code * 2 + bits(1);
        if (symbole[code] !== undefined) return symbole[code];
      }
      throw defekt();
    }
    function wiederholt(wert, anzahl) {
      var liste = [];
      while (anzahl--) liste.push(wert);
      return liste;
    }
    function basen(erste, anzahl, zusatz) {
      var liste = [], i;
      for (i = 0; i !== anzahl; i++) {
        liste.push({ ab: erste, bits: zusatz(i) });
        erste += Math.pow(2, zusatz(i));
      }
      return liste;
    }
    var laengen = basen(3, 28, function (i) { return Math.floor(Math.max(i - 4, 0) / 4); });
    laengen.push({ ab: 258, bits: 0 });
    var weiten = basen(1, 30, function (i) { return Math.floor(Math.max(i - 2, 0) / 2); });
    var folge = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];
    function verteilung() {
      var worte = bits(5) + 257, abstaende = bits(5) + 1, n = bits(4) + 4, kurz = wiederholt(0, 19), i, s;
      for (i = 0; i !== n; i++) {
        s = folge[i];
        kurz[s] = bits(3);
      }
      var symbole = tabelle(kurz), alle = [];
      while (alle.length !== worte + abstaende) {
        s = symbol(symbole);
        if (s === 16) alle = alle.concat(wiederholt(alle[alle.length - 1], 3 + bits(2)));
        else if (s === 17) alle = alle.concat(wiederholt(0, 3 + bits(3)));
        else if (s === 18) alle = alle.concat(wiederholt(0, 11 + bits(7)));
        else alle.push(s);
        if (Math.max(alle.length, worte + abstaende) !== worte + abstaende) throw defekt();
      }
      return [tabelle(alle.slice(0, worte)), tabelle(alle.slice(worte))];
    }
    var letzter, art, tabellen, s, n, von;
    bits(16);
    do {
      letzter = bits(1);
      art = bits(2);
      // Ungepackte Stuecke kommen nicht vor: Bei reinem ASCII sind sie immer laenger.
      if (art === 1) tabellen = [
        tabelle(wiederholt(8, 144).concat(wiederholt(9, 112), wiederholt(7, 24), wiederholt(8, 8))),
        tabelle(wiederholt(5, 30))
      ];
      else if (art === 2) tabellen = verteilung();
      else throw defekt();
      while ((s = symbol(tabellen[0])) !== 256) {
        if (!laengen[s - 257]) {
          aus.push(String.fromCharCode(s));
          continue;
        }
        n = laengen[s - 257].ab + bits(laengen[s - 257].bits);
        s = weiten[symbol(tabellen[1])];
        von = aus.length - s.ab - bits(s.bits);
        while (n--) aus.push(aus[von++]);
      }
    } while (!letzter);
    // Dahinter steht ab dem naechsten ganzen Byte die Pruefsumme (Adler-32).
    bits((8 - gelesen % 8) % 8);
    var a = 1, b = 0, i;
    aus = aus.join('');
    for (i = 0; i !== aus.length; i++) {
      a = (a + aus.charCodeAt(i)) % 65521;
      b = (b + a) % 65521;
    }
    for (i = 0; i !== 4; i++) {
      if (bits(8) !== [Math.floor(b / 256), b % 256, Math.floor(a / 256), a % 256][i]) throw defekt();
    }
    return aus;
  }''';
