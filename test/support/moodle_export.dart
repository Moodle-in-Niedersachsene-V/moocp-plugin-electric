import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/core/stack/xml_teile.dart';

const _version = '2026101500';

/// [frage], wie Moodle sie nach dem Import exportiert: mit der Kennung im
/// Kommentar davor, Texte mit Sonderzeichen in CDATA statt maskiert, Zahlen mit
/// sieben Nachkommastellen, dazu Startwerte und Schlagwörter
/// (`qformat_xml::xml_escape` und `export_to_xml` von qtype_stack).
String moodleExport(StackFrage frage, {int id = 18214}) {
  final xml = frage.alsXml(_version);
  final variablen = RegExp(
    r'<questionvariables><text>([\s\S]*?)</text></questionvariables>',
  );
  return xml
      .replaceFirst('<quiz>\n', '<quiz>\n<!-- question: $id  -->\n')
      .replaceFirstMapped(
        variablen,
        (m) =>
            '<questionvariables>\n      '
            '<text>${alsCdata(ohneXmlReferenzen(m[1]!))}</text>\n'
            '    </questionvariables>',
      )
      .replaceFirst('<penalty>0.1</penalty>', '<penalty>0.1000000</penalty>')
      .replaceFirst(
        '    <qtest>',
        '    <deployedseed>1</deployedseed>\n    <qtest>',
      )
      .replaceFirst(
        '  </question>',
        '    <tags>\n      <tag><text>SPS</text></tag>\n    </tags>\n  </question>',
      );
}
