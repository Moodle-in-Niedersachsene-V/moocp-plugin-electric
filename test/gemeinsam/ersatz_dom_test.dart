// Das Ersatz-DOM (test/support/fake_dom.js), mit dem die gemeinsamen
// Editor-Teile getestet werden, verhält sich bei Ereignissen wie ein Browser.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUpAll(() async => js = await GemeinsamZugriff.laden());
  tearDownAll(() => js.freigeben());

  test('Ereignisse fangen vom Dokument abwärts und steigen auf', () {
    js.ausfuehren(r'''
var folge = [];
var aussen = EditorTeile.dom.h('div'), innen = EditorTeile.dom.h('button', { class: 'a b' });
aussen.append(innen);
document.body.append(aussen);
document.addEventListener('klick', function () { folge.push('dokument fängt'); }, true);
document.addEventListener('klick', function () { folge.push('dokument'); });
aussen.addEventListener('klick', function () { folge.push('außen'); });
innen.addEventListener('klick', function () { folge.push('innen'); });
ausloesen(innen, 'klick');
''');
    expect(js.wert('folge'), ['dokument fängt', 'innen', 'außen', 'dokument']);
    expect(js.wert("aussen.querySelector('.b') === innen"), isTrue);
    expect(js.wert('innen.isConnected'), isTrue);
    js.ausfuehren('aussen.remove();');
    expect(js.wert('innen.isConnected'), isFalse);
  });
}
