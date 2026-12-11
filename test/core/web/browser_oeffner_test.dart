import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:test/test.dart';

void main() {
  final adresse = Uri.parse('http://127.0.0.1:5000/abc/seite.html');

  test('Windows: rundll32 statt einer Shell', () {
    final (programm, argumente) = browserKommando('windows', adresse)!;
    expect(programm, 'rundll32');
    expect(argumente, ['url.dll,FileProtocolHandler', '$adresse']);
  });

  test('Linux: xdg-open', () {
    final (programm, argumente) = browserKommando('linux', adresse)!;
    expect(programm, 'xdg-open');
    expect(argumente, ['$adresse']);
  });

  test('macOS: open', () {
    final (programm, argumente) = browserKommando('macos', adresse)!;
    expect(programm, 'open');
    expect(argumente, ['$adresse']);
  });

  test('ein unbekanntes System ergibt kein Kommando', () {
    expect(browserKommando('fuchsia', adresse), isNull);
  });
}
