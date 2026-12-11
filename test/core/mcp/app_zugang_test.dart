// Der Weg zur Adresse der App für Plugins gegen ein nachgebautes moocp.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:test/test.dart';

void main() {
  late HttpServer moocp;
  late Uri adresse;
  final anfragen = <HttpRequest>[];
  var status = HttpStatus.ok;
  var antwort = '{"pfad":"/tmp/arbeit/plugin-elektro"}';

  setUp(() async {
    anfragen.clear();
    status = HttpStatus.ok;
    antwort = '{"pfad":"/tmp/arbeit/plugin-elektro"}';
    moocp = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    adresse = Uri.parse('http://127.0.0.1:${moocp.port}');
    moocp.listen((anfrage) async {
      await utf8.decodeStream(anfrage);
      anfragen.add(anfrage);
      anfrage.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(antwort);
      await anfrage.response.close();
    });
  });

  tearDown(() => moocp.close(force: true));

  HttpAppZugang zugang([Uri? a]) => HttpAppZugang(
    adresse: a ?? adresse,
    schluessel: 'der-schluessel',
    aufrufToken: 'das-token',
  );

  test('fragt /v1/arbeitsordner mit Schlüssel und Token des Aufrufs', () async {
    expect(await zugang().arbeitsunterordner(), '/tmp/arbeit/plugin-elektro');
    final a = anfragen.single;
    expect(a.method, 'POST');
    expect(a.uri.path, '/v1/arbeitsordner');
    expect(a.headers.value('authorization'), 'Bearer der-schluessel');
    expect(a.headers.value('moocp-aufruf'), 'das-token');
  });

  test('eine Ablehnung von moocp wird zur Meldung', () async {
    status = HttpStatus.unauthorized;
    antwort = '{"fehler":"Der Aufruf ist beendet."}';
    await expectLater(
      zugang().arbeitsunterordner(),
      throwsA(
        isA<AppZugangFehler>().having(
          (f) => f.meldung,
          'meldung',
          contains('Der Aufruf ist beendet.'),
        ),
      ),
    );
  });

  test('eine Antwort ohne Pfad ist ein Fehler', () async {
    antwort = '{}';
    await expectLater(
      zugang().arbeitsunterordner(),
      throwsA(isA<AppZugangFehler>()),
    );
  });

  test('ein nicht erreichbares moocp wird zur Meldung', () async {
    final port = moocp.port;
    await moocp.close(force: true);
    await expectLater(
      zugang(Uri.parse('http://127.0.0.1:$port')).arbeitsunterordner(),
      throwsA(
        isA<AppZugangFehler>().having(
          (f) => f.meldung,
          'meldung',
          contains('nicht erreichbar'),
        ),
      ),
    );
  });
}
