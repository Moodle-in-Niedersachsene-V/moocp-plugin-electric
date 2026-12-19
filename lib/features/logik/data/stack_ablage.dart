import 'dart:convert';

import '../domain/frage_daten.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';

/// Kennung am Anfang des Kommentars in den Fragenvariablen.
const _marke = 'ELEKTRO_LOGIKAUFGABE';

/// Die erste Zeile der Fragenvariablen: die vollständige Logikaufgabe als JSON
/// in einem Kommentar (ADR 0004).
///
/// Jedes `/` steht als `\/` da (gültiges JSON-Escape), damit kein `*/` den
/// Kommentar beendet. Maxima verschachtelt Kommentare: Ein `/*` im Text würde
/// einen zweiten öffnen, auch als `\/*`; deshalb steht dort das `*` als
/// `\u002a`. Ein `/` kommt in JSON nur innerhalb von Zeichenketten vor.
String aufgabeAlsKommentar(Logikaufgabe aufgabe) {
  final json = jsonEncode(aufgabe.alsJson())
      .replaceAll('/', r'\/')
      .replaceAll(r'\/*', r'\/\u002a');
  return '/* $_marke $json */';
}

/// Gewinnt die Logikaufgabe aus dem Text der Fragenvariablen zurück (Umkehrung
/// von [aufgabeAlsKommentar]). Wirft [LogikFormatFehler], wenn der Kommentar
/// fehlt oder kein gültiges JSON enthält.
Logikaufgabe aufgabeAusFragenvariablen(String text) =>
    Logikaufgabe.ausJsonText(_zerlege(text).json);

/// Gewinnt Logikaufgabe, Kennung, Schlüssel und Höchstpunkte aus dem Text der
/// Fragenvariablen zurück: den Kommentar von [aufgabeAlsKommentar] und die
/// Zeilen `lk_kennung: n;`, `lk_schluessel: n;`, `lk_hoechst: n;`, die
/// `StackFrageErzeuger` schreibt. Wirft [LogikFormatFehler], wenn der Kommentar
/// oder eine der drei Zeilen fehlt, mehrfach vorkommt oder keine ganze Zahl ist.
FrageDaten frageDatenAusFragenvariablen(String text) {
  final teile = _zerlege(text);
  int zahl(String name) {
    final treffer = RegExp(
      '^lk_$name:\\s*(\\S*?)\\s*;\\s*\$',
      multiLine: true,
    ).allMatches(teile.rest).toList();
    if (treffer.length != 1) {
      throw LogikFormatFehler(
        treffer.isEmpty
            ? 'Die Fragenvariablen enthalten keine Zeile „lk_$name: …;“: '
                  'Die Frage stammt nicht von diesem Plugin.'
            : 'Die Fragenvariablen enthalten „lk_$name“ mehrfach.',
      );
    }
    final wert = int.tryParse(treffer.single[1]!);
    if (wert == null) {
      throw LogikFormatFehler(
        'lk_$name in den Fragenvariablen ist keine ganze Zahl: '
        '„${treffer.single[1]}“.',
      );
    }
    return wert;
  }

  return FrageDaten(
    aufgabe: Logikaufgabe.ausJsonText(teile.json),
    kennung: zahl('kennung'),
    schluessel: zahl('schluessel'),
    hoechst: zahl('hoechst'),
  );
}

/// Trennt den Kommentar mit der Logikaufgabe (`json`) vom übrigen Text der
/// Fragenvariablen (`rest`), in dem [frageDatenAusFragenvariablen] seine Zeilen
/// sucht.
({String json, String rest}) _zerlege(String text) {
  final anfang = text.trimLeft();
  const kopf = '/* $_marke ';
  if (!anfang.startsWith(kopf)) {
    throw const LogikFormatFehler(
      'Die Fragenvariablen beginnen nicht mit dem Kommentar '
      '/* $_marke … */: Die Frage stammt nicht von diesem Plugin.',
    );
  }
  // Im JSON kommt kein unmaskiertes „/“ vor, das erste „*/“ beendet also
  // den Kommentar.
  final ende = anfang.indexOf('*/', kopf.length);
  if (ende < 0) {
    throw const LogikFormatFehler(
      'Der Kommentar $_marke in den Fragenvariablen ist nicht abgeschlossen.',
    );
  }
  return (
    json: anfang.substring(kopf.length, ende),
    rest: anfang.substring(ende + 2),
  );
}

/// Gewinnt die Logikaufgabe aus der Moodle-XML einer Frage zurück. Die XML
/// darf mehrere Fragen enthalten (Export einer Kategorie mit `fragen_lesen`);
/// genau eine davon muss eine Logikaufgabe dieses Plugins sein. Wirft
/// [LogikFormatFehler], wenn keine oder mehrere es sind.
Logikaufgabe aufgabeAusStackXml(String xml) {
  final variablen = _xmlTexte(xml, 'questionvariables').toList();
  if (variablen.isEmpty) {
    throw const LogikFormatFehler('Die XML enthält keine Fragenvariablen.');
  }
  final eigene = variablen
      .where((v) => v.trimLeft().startsWith('/* $_marke '))
      .toList();
  if (eigene.length > 1) {
    throw LogikFormatFehler(
      'Die XML enthält ${eigene.length} Logikaufgaben. Lies die gewünschte '
      'Frage einzeln mit frage_lesen.',
    );
  }
  return aufgabeAusFragenvariablen(
    eigene.isEmpty ? variablen.first : eigene.single,
  );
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

/// Die Logikaufgabe dieses Plugins in einer von moocp exportierten XML
/// (`frage_lesen`, `fragen_lesen`) als [Vorgaenger]; `null`, wenn die XML
/// keine aus Moodle enthält (eine Vorlage von `stack_xml` oder eine Datei, die
/// das Plugin selbst erzeugt hat, hat keinen Kommentar mit der Kennung). Wirft
/// [LogikFormatFehler] bei mehreren oder wenn die Sachnummer fehlt: Ohne sie
/// ließe sich keine neue Version zuordnen.
Vorgaenger? vorgaengerAusStackXml(String xml) {
  final fragen =
      RegExp(
        r'(?:<!--\s*question:\s*(\d+)\s*-->\s*)?<question\b[\s\S]*?</question>',
      ).allMatches(xml).where((m) {
        final vars = _xmlTexte(m[0]!, 'questionvariables');
        return vars.isNotEmpty &&
            vars.first.trimLeft().startsWith('/* $_marke ');
      }).toList();
  if (fragen.isEmpty) return null;
  if (fragen.length > 1) {
    throw LogikFormatFehler(
      'Die XML enthält ${fragen.length} Logikaufgaben. Lies die Frage, die '
      'ersetzt werden soll, einzeln mit frage_lesen.',
    );
  }
  final m = fragen.single;
  final id = m[1];
  if (id == null) return null;
  final idnummer = RegExp(r'<idnumber>([^<]+)</idnumber>')
      .firstMatch(m[0]!)?[1];
  if (idnummer == null) {
    throw const LogikFormatFehler(
      'Die Frage in Moodle hat keine Sachnummer; fragen_version_importieren '
      'kann ihr keine neue Version zuordnen. Die Lehrkraft vergibt sie in '
      'Moodle, oder die Logikaufgabe kommt als neue Frage.',
    );
  }
  return Vorgaenger(int.parse(id), idnummer.trim());
}

/// Alle Texte der Elemente `<name><text>…</text></name>` in [xml], mit
/// aufgelösten Entitäten bzw. CDATA.
Iterable<String> _xmlTexte(String xml, String name) =>
    RegExp('<$name\\b[^>]*>\\s*<text>([\\s\\S]*?)</text>')
        .allMatches(xml)
        .map((m) => _entschluesselt(m[1]!));

String _entschluesselt(String inhalt) {
  final cdata = RegExp(r'^\s*<!\[CDATA\[([\s\S]*)\]\]>\s*$').firstMatch(inhalt);
  if (cdata != null) return cdata[1]!;
  return inhalt.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|\w+);'), (e) {
    final n = e[1]!;
    if (n.startsWith('#x')) {
      return String.fromCharCode(int.parse(n.substring(2), radix: 16));
    }
    if (n.startsWith('#')) {
      return String.fromCharCode(int.parse(n.substring(1)));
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
}
