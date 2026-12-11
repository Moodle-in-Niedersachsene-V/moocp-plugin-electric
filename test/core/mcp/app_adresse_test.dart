import 'package:elektro/core/mcp/app_adresse.dart';
import 'package:test/test.dart';

void main() {
  Object? mit(String adresse) => {'schnittstelle': 1, 'adresse': adresse};

  test('eine Adresse auf dem eigenen Rechner gilt', () {
    expect(
      appAdresse(mit('http://127.0.0.1:45678')),
      Uri.parse('http://127.0.0.1:45678'),
    );
    expect(
      appAdresse(mit('http://localhost:45678')),
      Uri.parse('http://localhost:45678'),
    );
  });

  test('alles andere gilt nicht, damit der Schlüssel nirgends hin geht', () {
    for (final adresse in [
      'http://example.org:45678',
      'https://127.0.0.1:45678',
      'http://127.0.0.1',
      'http://nutzer@127.0.0.1:45678',
      'kein uri',
    ]) {
      expect(appAdresse(mit(adresse)), isNull, reason: adresse);
    }
    expect(appAdresse(null), isNull);
    expect(appAdresse('http://127.0.0.1:45678'), isNull);
    expect(appAdresse({'adresse': 5}), isNull);
    expect(appAdresse(<String, Object?>{}), isNull);
  });
}
