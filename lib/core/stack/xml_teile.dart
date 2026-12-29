/// Liest eine Moodle-XML in ihren Teilen, ohne sie neu zu schreiben: Jeder Teil
/// kennt seine Stelle im Text, damit sich einzelne ersetzen lassen und der Rest
/// zeichengleich bleibt. CDATA, Kommentare und Attributwerte zählen nie als
/// Marken; der Code des Editors und der Text der Lehrkraft enthalten beides.
library;

import '../json/json_lesen.dart';

const _cdataAnfang = '<![CDATA[';
const _cdataEnde = ']]>';

final _marke = RegExp(
  r'''<(/?)([A-Za-z_][\w:.-]*)((?:"[^"]*"|'[^']*'|[^'"<>])*)>''',
);

/// Ein Element oder ein Kommentar in [quelle].
final class XmlTeil {
  /// Der ganze Text, in dem der Teil steht.
  final String quelle;

  /// Der Name des Elements; `null` bei einem Kommentar.
  final String? name;

  final String _attribute;

  /// Von `<` bis hinter `>` der schließenden Marke.
  final int start, ende;

  /// Der Inhalt zwischen den Marken (bei einem Kommentar der Kommentartext).
  final int innenStart, innenEnde;

  XmlTeil._(
    this.quelle,
    this.name,
    this._attribute,
    this.start,
    this.innenStart,
    this.innenEnde,
    this.ende,
  );

  /// Der Teil, wie er dasteht.
  String get roh => quelle.substring(start, ende);

  /// Elemente und Kommentare direkt darunter.
  late final List<XmlTeil> kinder = xmlTeile(quelle, innenStart, innenEnde);

  /// Die Elemente [name] direkt darunter.
  List<XmlTeil> elemente(String name) => [
    for (final k in kinder)
      if (k.name == name) k,
  ];

  /// Das erste Element [name] direkt darunter.
  XmlTeil? element(String name) => elemente(name).firstOrNull;

  /// Der Text darin, mit aufgelösten Zeichenreferenzen bzw. CDATA.
  late final String text = _text(quelle, innenStart, innenEnde);

  /// Der Wert des Attributs [name]; `null`, wenn es fehlt.
  String? attribut(String name) {
    final m = RegExp('\\s$name\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')')
        .firstMatch(_attribute);
    return m == null ? null : ohneXmlReferenzen(m[1] ?? m[2]!);
  }
}

/// Elemente und Kommentare der obersten Ebene von [xml] zwischen [von] und
/// [bis]. Wirft [FormatFehler], wenn die Marken nicht zueinander passen.
List<XmlTeil> xmlTeile(String xml, [int von = 0, int? bis]) {
  final grenze = bis ?? xml.length;
  final aus = <XmlTeil>[];
  final offen = <String>[];
  Match? erste;
  Never fehler(String grund) =>
      throw FormatFehler('Die XML ist nicht lesbar: $grund.');
  int hinter(String was, int ab) {
    final i = xml.indexOf(was, ab);
    if (i < 0 || i + was.length > grenze) fehler('„$was“ fehlt');
    return i + was.length;
  }

  var i = von;
  while (true) {
    i = xml.indexOf('<', i);
    if (i < 0 || i >= grenze) break;
    if (xml.startsWith(_cdataAnfang, i)) {
      i = hinter(_cdataEnde, i + _cdataAnfang.length);
    } else if (xml.startsWith('<!--', i)) {
      final ende = hinter('-->', i + 4);
      if (offen.isEmpty) {
        aus.add(XmlTeil._(xml, null, '', i, i + 4, ende - 3, ende));
      }
      i = ende;
    } else if (xml.startsWith('<?', i)) {
      i = hinter('?>', i);
    } else if (xml.startsWith('<!', i)) {
      i = hinter('>', i);
    } else {
      final m = _marke.matchAsPrefix(xml, i);
      if (m == null || m.end > grenze) {
        fehler('unvollständige Marke an Stelle $i');
      }
      final name = m[2]!;
      if (m[1] == '/') {
        if (offen.isEmpty || offen.removeLast() != name) {
          fehler('</$name> schließt kein offenes Element');
        }
        if (offen.isEmpty) {
          final a = erste!;
          aus.add(XmlTeil._(xml, name, a[3]!, a.start, a.end, m.start, m.end));
        }
      } else if (m[3]!.endsWith('/')) {
        if (offen.isEmpty) {
          aus.add(XmlTeil._(xml, name, m[3]!, m.start, m.end, m.end, m.end));
        }
      } else {
        if (offen.isEmpty) erste = m;
        offen.add(name);
      }
      i = m.end;
    }
  }
  if (offen.isNotEmpty) fehler('<${offen.last}> ist nicht geschlossen');
  return aus;
}

String _text(String xml, int von, int bis) {
  final stuecke = <({bool cdata, String text})>[];
  var i = von;
  while (i < bis) {
    var marke = xml.indexOf('<', i);
    if (marke < 0 || marke > bis) marke = bis;
    stuecke.add((
      cdata: false,
      text: ohneXmlReferenzen(xml.substring(i, marke)),
    ));
    if (marke == bis) break;
    if (xml.startsWith(_cdataAnfang, marke)) {
      final anfang = marke + _cdataAnfang.length;
      final ende = xml.indexOf(_cdataEnde, anfang);
      stuecke.add((cdata: true, text: xml.substring(anfang, ende)));
      i = ende + _cdataEnde.length;
    } else if (xml.startsWith('<!--', marke)) {
      i = xml.indexOf('-->', marke) + 3;
    } else if (xml.startsWith('<?', marke)) {
      i = xml.indexOf('?>', marke) + 2;
    } else {
      i = _marke.matchAsPrefix(xml, marke)!.end;
    }
  }
  // Leerraum neben CDATA ist Einrückung, kein Inhalt.
  final mitCdata = stuecke.any((s) => s.cdata);
  return [
    for (final s in stuecke)
      if (s.cdata || !mitCdata || s.text.trim().isNotEmpty) s.text,
  ].join();
}

/// [s] mit aufgelösten Zeichenreferenzen von XML; eine unbekannte bleibt stehen.
String ohneXmlReferenzen(String s) =>
    s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|\w+);'), (e) {
      final n = e[1]!;
      if (n.startsWith('#')) {
        final zahl = n.startsWith('#x')
            ? int.tryParse(n.substring(2), radix: 16)
            : int.tryParse(n.substring(1));
        return zahl == null || zahl > 0x10FFFF
            ? e[0]!
            : String.fromCharCode(zahl);
      }
      return switch (n) {
        'amp' => '&',
        'lt' => '<',
        'gt' => '>',
        'quot' => '"',
        'apos' => "'",
        _ => e[0]!,
      };
    });

/// [s] als Inhalt eines Elements. Ein `]]>` im Text wird wie im Export von
/// Moodle auf zwei CDATA-Abschnitte verteilt.
String alsCdata(String s) =>
    '$_cdataAnfang${s.replaceAll(_cdataEnde, ']]]]><![CDATA[>')}$_cdataEnde';
