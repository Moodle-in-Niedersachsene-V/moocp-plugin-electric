import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/core/web/editor_dienst.dart';
import 'package:elektro/core/web/editor_ergebnis.dart';
import 'package:elektro/features/logik/data/logik_editor.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Merkt sich die Adressen, statt einen Browser zu öffnen.
class _FalscherBrowser implements BrowserOeffner {
  final adressen = <Uri>[];
  Object? fehler;

  @override
  Future<void> oeffne(Uri adresse) async {
    final f = fehler;
    if (f != null) throw f;
    adressen.add(adresse);
  }

  /// Wartet auf die [index]-te geöffnete Adresse.
  Future<Uri> adresse(int index) async {
    for (var i = 0; i < 1000; i++) {
      if (adressen.length > index) return adressen[index];
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    throw TimeoutException('Der Browser wurde nicht geöffnet.');
  }
}

class _Antwort {
  _Antwort(this.status, this.text, this.kopf);
  final int status;
  final String text;
  final Map<String, String> kopf;
}

Future<_Antwort> _anfrage(String methode, Uri adresse, [Object? inhalt]) async {
  final client = HttpClient();
  try {
    final anfrage = await client.openUrl(methode, adresse);
    if (inhalt != null) {
      anfrage.headers.contentType = ContentType.json;
      anfrage.write(jsonEncode(inhalt));
    }
    final antwort = await anfrage.close();
    final text = await utf8.decodeStream(antwort);
    final kopf = <String, String>{};
    antwort.headers.forEach((n, w) => kopf[n] = w.join(','));
    return _Antwort(antwort.statusCode, text, kopf);
  } finally {
    client.close(force: true);
  }
}

Future<_Antwort> _hole(Uri adresse) => _anfrage('GET', adresse);

/// Eine Anfrage mit genau diesem Pfad und Host-Kopf, ohne dass ein Client den
/// Pfad „aufräumt“.
Future<String> _roh(int port, String pfad, {String? host}) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  socket.write(
    'GET $pfad HTTP/1.1\r\nHost: ${host ?? '127.0.0.1:$port'}\r\n'
    'Connection: close\r\n\r\n',
  );
  final antwort = await utf8.decodeStream(socket);
  socket.destroy();
  return antwort;
}

/// Die Adresse einer API-Anfrage derselben Sitzung wie [seite].
Uri _api(Uri seite, String name) =>
    seite.replace(pathSegments: [seite.pathSegments.first, 'api', name]);

Future<bool> _erreichbar(Uri adresse) async {
  try {
    await _hole(adresse);
    return true;
  } on SocketException {
    return false;
  }
}

void main() {
  late Directory temp;
  late Directory web;
  late _FalscherBrowser browser;
  late EditorDienst dienst;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('elektro_web_test');
    web = Directory(p.join(temp.path, 'web'))..createSync();
    Directory(p.join(web.path, 'logik', 'editor')).createSync(recursive: true);
    File(p.join(web.path, 'logik', 'editor', 'erstellen.html'))
        .writeAsStringSync('<html>Editor äö</html>');
    File(p.join(web.path, 'logik', 'editor', 'editor.js'))
        .writeAsStringSync('var a = 1;');
    File(p.join(web.path, 'logik', 'editor', 'editor.css'))
        .writeAsStringSync('body {}');
    File(p.join(temp.path, 'geheim.txt')).writeAsStringSync('GEHEIM');
    browser = _FalscherBrowser();
    dienst = EditorDienst(webOrdner: web, browser: browser);
  });

  tearDown(() {
    temp.deleteSync(recursive: true);
  });

  const seite = 'logik/editor/erstellen.html';

  group('Adresse und Schlüssel', () {
    test(
      'der Browser bekommt eine Adresse auf 127.0.0.1 mit Schlüssel',
      () async {
        final ergebnis = dienst.oeffne(seite: seite, entwurf: null);
        final adresse = await browser.adresse(0);

        expect(adresse.host, '127.0.0.1');
        expect(adresse.pathSegments.first.length, greaterThanOrEqualTo(32));
        expect(adresse.pathSegments.skip(1), seite.split('/'));
        expect(dienst.offen, isTrue);
        expect(dienst.laeuft, isTrue);

        await _anfrage('POST', _api(adresse, 'abbrechen'));
        await ergebnis;
      },
    );

    test(
      'ohne oder mit falschem Schlüssel abgelehnt, mit richtigem ausgeliefert',
      () async {
        final ergebnis = dienst.oeffne(seite: seite, entwurf: null);
        final adresse = await browser.adresse(0);
        final schluessel = adresse.pathSegments.first;

        expect((await _hole(adresse.replace(path: '/$seite'))).status, 403);
        expect((await _hole(adresse.replace(path: '/'))).status, 403);
        expect(
          (await _hole(adresse.replace(path: '/falsch/$seite'))).status,
          403,
        );
        expect(
          (await _hole(adresse.replace(path: '/${schluessel}x/$seite'))).status,
          403,
        );
        expect(
          (await _hole(adresse.replace(path: '/falsch/api/entwurf'))).status,
          403,
        );
        expect(
          (await _anfrage('POST', adresse.replace(path: '/x/api/fertig'), {
            'a': 1,
          })).status,
          403,
        );

        final richtig = await _hole(adresse);
        expect(richtig.status, 200);
        expect(richtig.text, '<html>Editor äö</html>');
        expect(richtig.kopf['content-type'], 'text/html; charset=utf-8');
        expect(richtig.kopf['referrer-policy'], 'no-referrer');
        expect(richtig.kopf['content-security-policy'], contains("'self'"));
        expect(richtig.kopf['x-content-type-options'], 'nosniff');

        await _anfrage('POST', _api(adresse, 'abbrechen'));
        await ergebnis;
      },
    );

    test('ein fremder Host-Kopf wird abgelehnt', () async {
      final ergebnis = dienst.oeffne(seite: seite, entwurf: null);
      final adresse = await browser.adresse(0);

      final antwort = await _roh(
        adresse.port,
        adresse.path,
        host: 'boese.example:${adresse.port}',
      );
      expect(antwort, startsWith('HTTP/1.1 403'));

      await _anfrage('POST', _api(adresse, 'abbrechen'));
      await ergebnis;
    });

    test('jeder Aufruf bekommt einen eigenen Schlüssel', () async {
      final erster = dienst.oeffne(seite: seite, entwurf: null);
      final a1 = await browser.adresse(0);
      final zweiter = dienst.oeffne(seite: seite, entwurf: null);
      final a2 = await browser.adresse(1);
      expect(a2.pathSegments.first, isNot(a1.pathSegments.first));
      expect(await erster, isA<EditorErsetzt>());

      await _anfrage('POST', _api(a2, 'abbrechen'));
      await zweiter;
    });
  });

  group('Dateien', () {
    late Future<EditorErgebnis> ergebnis;
    late Uri adresse;

    setUp(() async {
      ergebnis = dienst.oeffne(seite: seite, entwurf: null);
      adresse = await browser.adresse(0);
    });

    tearDown(() async {
      await _anfrage('POST', _api(adresse, 'abbrechen'));
      await ergebnis;
    });

    Uri datei(String pfad) => adresse.replace(
      pathSegments: [adresse.pathSegments.first, ...pfad.split('/')],
    );

    test('Inhaltstypen nach Endung', () async {
      final js = await _hole(datei('logik/editor/editor.js'));
      expect(js.status, 200);
      expect(js.kopf['content-type'], 'text/javascript; charset=utf-8');
      final css = await _hole(datei('logik/editor/editor.css'));
      expect(css.kopf['content-type'], 'text/css; charset=utf-8');
    });

    test('Unbekanntes ist 404, andere Methoden sind 405', () async {
      expect((await _hole(datei('logik/editor/gibtsnicht.js'))).status, 404);
      expect((await _hole(datei('logik/editor'))).status, 404);
      expect(
        (await _anfrage('POST', datei('logik/editor/editor.js'), {})).status,
        405,
      );
    });

    for (final pfad in [
      '/%SCHLUESSEL%/../geheim.txt',
      '/%SCHLUESSEL%/%2e%2e/geheim.txt',
      '/%SCHLUESSEL%/logik/../../geheim.txt',
      '/%SCHLUESSEL%/logik/%2e%2e/%2e%2e/geheim.txt',
      '/%SCHLUESSEL%/..%5cgeheim.txt',
      '/%SCHLUESSEL%/logik%2f..%2f..%2fgeheim.txt',
      '/%SCHLUESSEL%//geheim.txt',
      '/%SCHLUESSEL%/C:/Windows/win.ini',
    ]) {
      test('kein Zugriff über $pfad', () async {
        final antwort = await _roh(
          adresse.port,
          pfad.replaceAll('%SCHLUESSEL%', adresse.pathSegments.first),
        );
        expect(antwort, isNot(contains('GEHEIM')));
        expect(antwort, isNot(startsWith('HTTP/1.1 200')));
      });
    }
  });

  group('Entwurf und Stand', () {
    test('die Seite bekommt den Entwurf', () async {
      final ergebnis = dienst.oeffne(
        seite: seite,
        entwurf: {'titel': 'Mühle', 'eingaenge': <Object>[]},
      );
      final adresse = await browser.adresse(0);

      final antwort = await _hole(_api(adresse, 'entwurf'));
      expect(antwort.status, 200);
      expect(antwort.kopf['content-type'], contains('application/json'));
      expect(jsonDecode(antwort.text), {
        'titel': 'Mühle',
        'eingaenge': <Object>[],
      });
      expect(jsonDecode((await _hole(_api(adresse, 'status'))).text), {
        'zustand': 'offen',
      });

      await _anfrage('POST', _api(adresse, 'abbrechen'));
      await ergebnis;
    });

    test('ohne Entwurf ist er null', () async {
      final ergebnis = dienst.oeffne(seite: seite, entwurf: null);
      final adresse = await browser.adresse(0);
      expect((await _hole(_api(adresse, 'entwurf'))).text, 'null');
      await _anfrage('POST', _api(adresse, 'abbrechen'));
      await ergebnis;
    });

    test('Fertig gibt den Stand zurück und beendet den Server', () async {
      final ergebnis = dienst.oeffne(seite: seite, entwurf: null);
      final adresse = await browser.adresse(0);

      final antwort = await _anfrage('POST', _api(adresse, 'fertig'), {
        'titel': 'Fertig',
        'zahl': 3,
      });
      expect(antwort.status, 200);

      final r = await ergebnis;
      expect(r, isA<EditorFertig>());
      expect((r as EditorFertig).stand, {'titel': 'Fertig', 'zahl': 3});
      expect(dienst.offen, isFalse);
      expect(dienst.laeuft, isFalse);
      expect(await _erreichbar(adresse), isFalse);
    });

    test(
      'ungültiges JSON bei Fertig wird abgelehnt, der Editor bleibt offen',
      () async {
        final ergebnis = dienst.oeffne(seite: seite, entwurf: null);
        final adresse = await browser.adresse(0);

        final client = HttpClient();
        final anfrage = await client.postUrl(_api(adresse, 'fertig'));
        anfrage.write('{kaputt');
        final antwort = await anfrage.close();
        await antwort.drain<void>();
        client.close();
        expect(antwort.statusCode, 400);
        expect(dienst.offen, isTrue);

        await _anfrage('POST', _api(adresse, 'abbrechen'));
        await ergebnis;
      },
    );

    test(
      'ein Stand, den die Prüfung ablehnt, lässt den Editor offen',
      () async {
        final ergebnis = dienst.oeffne(
          seite: seite,
          entwurf: null,
          pruefeStand: (s) => s is Map ? null : 'Kein Objekt.',
        );
        final adresse = await browser.adresse(0);

        final abgelehnt = await _anfrage('POST', _api(adresse, 'fertig'), [1]);
        expect(abgelehnt.status, 400);
        expect(abgelehnt.text, 'Kein Objekt.');
        expect(dienst.offen, isTrue);

        await _anfrage('POST', _api(adresse, 'fertig'), {'ok': 1});
        expect(await ergebnis, isA<EditorFertig>());
      },
    );
  });

  group('Ende ohne Stand', () {
    test('Abbrechen in der Seite', () async {
      final ergebnis = dienst.oeffne(seite: seite, entwurf: null);
      final adresse = await browser.adresse(0);

      expect((await _anfrage('POST', _api(adresse, 'abbrechen'))).status, 200);

      expect(await ergebnis, isA<EditorAbbruchSeite>());
      expect(dienst.laeuft, isFalse);
      expect(await _erreichbar(adresse), isFalse);
    });

    test('Abbruch durch die KI', () async {
      final abbruch = Completer<void>();
      final ergebnis = dienst.oeffne(
        seite: seite,
        entwurf: null,
        abbruchDurchKi: abbruch.future,
      );
      final adresse = await browser.adresse(0);
      expect(await _erreichbar(adresse), isTrue);

      abbruch.complete();

      expect(await ergebnis, isA<EditorAbbruchKi>());
      expect(dienst.offen, isFalse);
      expect(dienst.laeuft, isFalse);
      expect(await _erreichbar(adresse), isFalse);
    });

    test(
      'ein Abbruch durch die KI mit Fehler beendet den Editor ebenso',
      () async {
        final abbruch = Completer<void>();
        final ergebnis = dienst.oeffne(
          seite: seite,
          entwurf: null,
          abbruchDurchKi: abbruch.future,
        );
        await browser.adresse(0);

        abbruch.completeError(StateError('abgebrochen'));

        expect(await ergebnis, isA<EditorAbbruchKi>());
        expect(dienst.laeuft, isFalse);
      },
    );

    test(
      'ein neuer Aufruf löst den offenen ab, dessen Seite erfährt es',
      () async {
        final erster = dienst.oeffne(seite: seite, entwurf: {'nr': 1});
        final alt = await browser.adresse(0);
        final zweiter = dienst.oeffne(seite: seite, entwurf: {'nr': 2});
        final neu = await browser.adresse(1);

        expect(await erster, isA<EditorErsetzt>());
        expect(alt.port, neu.port);
        expect(dienst.laeuft, isTrue);
        expect(dienst.offen, isTrue);

        // Die alte Seite sieht, dass sie abgelöst ist, und kann nichts mehr abgeben.
        expect(jsonDecode((await _hole(_api(alt, 'status'))).text), {
          'zustand': 'ersetzt',
        });
        expect((await _hole(_api(alt, 'entwurf'))).status, 410);
        expect(
          (await _anfrage('POST', _api(alt, 'fertig'), {'a': 1})).status,
          410,
        );

        // Die neue ist unberührt.
        expect(jsonDecode((await _hole(_api(neu, 'entwurf'))).text), {'nr': 2});
        await _anfrage('POST', _api(neu, 'fertig'), {'nr': 2});
        final r = await zweiter;
        expect((r as EditorFertig).stand, {'nr': 2});
        expect(dienst.laeuft, isFalse);
      },
    );
  });

  group('Fehler beim Start', () {
    test('ein Browser, der sich nicht öffnen lässt, beendet die Sitzung und meldet es', () async {
      browser.fehler = BrowserFehler('kein Browser');

      await expectLater(
        dienst.oeffne(seite: seite, entwurf: null),
        throwsA(isA<BrowserFehler>()),
      );
      expect(dienst.offen, isFalse);
      expect(dienst.laeuft, isFalse);
    });
  });

  group('Editor für Logikaufgaben', () {
    test(
      'öffnet den Erstellmodus und gibt den Stand als Objekt zurück',
      () async {
        final logik = LogikEditor(dienst);
        final ergebnis = logik.oeffne(entwurf: {'titel': 'Pumpe'});
        final adresse = await browser.adresse(0);

        expect(adresse.pathSegments.skip(1), LogikEditor.seite.split('/'));
        expect(jsonDecode((await _hole(_api(adresse, 'entwurf'))).text), {
          'titel': 'Pumpe',
        });
        expect(
          (await _anfrage('POST', _api(adresse, 'fertig'), [1, 2])).status,
          400,
        );
        await _anfrage('POST', _api(adresse, 'fertig'), {'titel': 'Pumpe 2'});

        final r = await ergebnis;
        expect((r as EditorFertig).stand, {'titel': 'Pumpe 2'});
      },
    );
  });
}
