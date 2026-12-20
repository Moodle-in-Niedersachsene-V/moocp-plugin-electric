import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/stack/stack_vorlagen.dart';
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:test/test.dart';

/// Die Parameter, die die Logikaufgabe nur mit einem Wert aufruft: ein zweiter
/// Wert muss sich genauso verhalten.
void main() {
  group('Kommentar der Aufgabe in den Fragenvariablen', () {
    const marke = 'ELEKTRO_ANDERE_AUFGABE';

    test('trägt die Kennung und lässt sich zurücklesen', () {
      final kommentar = jsonAlsKommentar(marke, {'titel': 'a/b /* c */'});
      expect(kommentar, startsWith('/* $marke {'));
      expect(kommentar, isNot(contains('*/ ')));
      final teile = zerlegeKommentar(marke, '$kommentar\nlk_kennung: 7;');
      expect(teile.json, contains('"titel"'));
      expect(frageZahl(teile.rest, 'kennung'), 7);
    });

    test('eine fremde Kennung wird abgelehnt', () {
      final kommentar = jsonAlsKommentar('ELEKTRO_LOGIKAUFGABE', {});
      expect(
        () => zerlegeKommentar(marke, kommentar),
        throwsA(isA<FormatFehler>()),
      );
    });

    test('die XML wird nach der Kennung durchsucht', () {
      String frage(String m, String id) =>
          '<!-- question: 5  -->\n<question type="stack">'
          '<idnumber>$id</idnumber>'
          '<questionvariables><text>/* $m {} */</text></questionvariables>'
          '</question>';
      final xml =
          '<quiz>${frage('ELEKTRO_LOGIKAUFGABE', 'a')}'
          '${frage(marke, 'b')}</quiz>';
      final v = vorgaengerAusStackXml(
        marke,
        xml,
        einzahl: 'Aufgabe',
        mehrzahl: 'Aufgaben',
      )!;
      expect((v.frageId, v.idnummer), (5, 'b'));
      expect(
        fragenvariablenAusStackXml(marke, xml, mehrzahl: 'Aufgaben'),
        startsWith('/* $marke '),
      );
    });
  });

  group('Startcode der Blöcke', () {
    test('setzt die Namen von Editor und Auswerter ein', () {
      final start = editorStart(editor: 'PlanEditor', auswerter: 'PlanPruef');
      expect(start, contains('var PlanEditor = window.PlanEditor;'));
      expect(start, contains('window.PlanPruef.auswerter('));
      expect(start, isNot(contains('LogoEditor')));
      expect(start, isNot(contains('LogoPruef')));
      expect(start, contains('@@CSS@@'));
      expect(
        musterStart(editor: 'PlanEditor'),
        contains('window.PlanEditor.starte('),
      );
    });
  });
}
