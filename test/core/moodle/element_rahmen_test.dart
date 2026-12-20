import 'package:elektro/core/moodle/element_rahmen.dart';
import 'package:test/test.dart';

void main() {
  group('JSON-Block mit Kennung', () {
    test('schreibt und liest unter jeder Kennung', () {
      final html =
          '<!-- moocp: Kopf des Elements, setzt die App -->\n<!-- /moocp -->\n'
          '${jsonBlockElement('elektro-andere', {'t': '</script><!--'})}';
      expect(html, isNot(contains('</script><!--')));
      expect(
        jsonBlockInhalt(html, 'elektro-andere'),
        contains(r'\u003c/script'),
      );
      expect(jsonBlockInhalt(html, 'elektro-logikaufgabe'), isNull);
    });
  });
}
