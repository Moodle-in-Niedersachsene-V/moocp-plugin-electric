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

/// Wartet, bis [bedingung] gilt: Der Server stoppt kurz nach der Antwort.
Future<void> _warteBis(bool Function() bedingung) async {
  for (var i = 0; i < 400 && !bedingung(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// Wartet, bis unter [adresse] kein Server mehr antwortet.
Future<void> _warteBisAus(Uri adresse) async {
  for (var i = 0; i < 400 && await _erreichbar(adresse); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  late Directory temp;
  late Directory web;
  late _FalscherBrowser browser;
  late EditorDienst dienst;
  late DateTime jetzt;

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
    jetzt = DateTime.utc(2026, 1, 1);
    dienst = EditorDienst(
      webOrdner: web,
      browser: browser,
      jetzt: () => jetzt,
      quittungsfrist: const Duration(milliseconds: 300),
    );
  });

  tearDown(() async {
    // Ein Test, der den Editor offen lässt, soll den Server nicht hängen lassen.
    if (dienst.offen && browser.adressen.isNotEmpty) {
      await _anfrage('POST', _api(browser.adressen.last, 'abbrechen'));
    }
    await _warteBis(() => !dienst.laeuft);
    temp.deleteSync(recursive: true);
  });

  const seite = 'logik/editor/erstellen.html';

  /// Öffnet den Editor und gibt die Adresse zurück, unter der die Seite läuft.
  Future<Uri> oeffneEditor({Object? entwurf}) async {
    final n = browser.adressen.length;
    await dienst.oeffne(seite: seite, entwurf: entwurf);
    return browser.adresse(n);
  }

  group('Adresse und Schlüssel', () {
    test(
      'der Browser bekommt eine Adresse auf 127.0.0.1 mit Schlüssel',
      () async {
        final adresse = await oeffneEditor();

        expect(adresse.host, '127.0.0.1');
        expect(adresse.pathSegments.first.length, greaterThanOrEqualTo(32));
        expect(adresse.pathSegments.skip(1), seite.split('/'));
        expect(dienst.offen, isTrue);
        expect(dienst.laeuft, isTrue);
      },
    );

    test(
      'ohne oder mit falschem Schlüssel abgelehnt, mit richtigem ausgeliefert',
      () async {
        final adresse = await oeffneEditor();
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
        expect(
          (await _anfrage('POST', adresse.replace(path: '/x/api/stand'), {
            'nummer': 1,
            'stand': {},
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
      },
    );

    test('ein fremder Host-Kopf wird abgelehnt', () async {
      final adresse = await oeffneEditor();

      final antwort = await _roh(
        adresse.port,
        adresse.path,
        host: 'boese.example:${adresse.port}',
      );
      expect(antwort, startsWith('HTTP/1.1 403'));
    });

    test('jeder Aufruf bekommt einen eigenen Schlüssel', () async {
      final a1 = await oeffneEditor();
      final a2 = await oeffneEditor();
      expect(a2.pathSegments.first, isNot(a1.pathSegments.first));
    });
  });

  group('Dateien', () {
    late Uri adresse;

    setUp(() async {
      adresse = await oeffneEditor();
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

  group('Entwurf und Fertig', () {
    test(
      'die Seite bekommt den Entwurf, der Aufruf kehrt sofort zurück',
      () async {
        final adresse = await oeffneEditor(
          entwurf: {'titel': 'Mühle', 'eingaenge': <Object>[]},
        );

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
        expect(dienst.offen, isTrue);
      },
    );

    test('ohne Entwurf ist er null', () async {
      final adresse = await oeffneEditor();
      expect((await _hole(_api(adresse, 'entwurf'))).text, 'null');
    });

    test('Fertig beendet den Server; der Stand bleibt lesbar, bis ein neuer Editor kommt', () async {
      final adresse = await oeffneEditor();

      final antwort = await _anfrage('POST', _api(adresse, 'fertig'), {
        'titel': 'Fertig',
        'zahl': 3,
      });
      expect(antwort.status, 200);

      expect(dienst.offen, isFalse);
      await _warteBis(() => !dienst.laeuft);
      await _warteBisAus(adresse);
      expect(dienst.laeuft, isFalse);
      expect(await _erreichbar(adresse), isFalse);
      for (var i = 0; i < 2; i++) {
        final r = dienst.lies();
        expect(r, isA<EditorFertig>());
        expect((r as EditorFertig).stand, {'titel': 'Fertig', 'zahl': 3});
      }

      await oeffneEditor();
      expect(dienst.lies(), isA<EditorOffen>());
      expect(dienst.laeuft, isTrue);
    });

    test(
      'ungültiges JSON bei Fertig wird abgelehnt, der Editor bleibt offen',
      () async {
        final adresse = await oeffneEditor();

        final client = HttpClient();
        final anfrage = await client.postUrl(_api(adresse, 'fertig'));
        anfrage.write('{kaputt');
        final antwort = await anfrage.close();
        await antwort.drain<void>();
        client.close();
        expect(antwort.statusCode, 400);
        expect(dienst.offen, isTrue);
        expect(dienst.lies(), isA<EditorOffen>());
      },
    );

    test(
      'ein Stand, den die Prüfung ablehnt, lässt den Editor offen',
      () async {
        await dienst.oeffne(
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
        expect(dienst.lies(), isA<EditorFertig>());
      },
    );
  });

  group('Ende durch moocp', () {
    Future<Uri> oeffneAus(String? profil) async {
      final n = browser.adressen.length;
      await dienst.oeffne(seite: seite, entwurf: null, profil: profil);
      return browser.adresse(n);
    }

    test('der Editor aus dem Profil endet, der Server stoppt', () async {
      final adresse = await oeffneAus('a');

      await dienst.beendeProfil('a');

      expect(dienst.lies(), isA<EditorGeschlossen>());
      expect(dienst.offen, isFalse);
      expect(dienst.laeuft, isFalse);
      await _warteBisAus(adresse);
      expect(await _erreichbar(adresse), isFalse);
    });

    test('ein anderes Profil und ein Editor ohne Profil bleiben', () async {
      final a = await oeffneAus('a');
      await dienst.beendeProfil('b');
      expect(dienst.offen, isTrue);
      expect(dienst.lies(), isA<EditorOffen>());
      expect(
        jsonDecode((await _hole(_api(a, 'status'))).text)['zustand'],
        'offen',
      );

      await oeffneAus(null);
      await dienst.beendeProfil('a');
      expect(dienst.offen, isTrue);
    });

    test('ohne Editor geschieht nichts', () async {
      await dienst.beendeProfil('a');
      await dienst.beendeAlle();
      expect(dienst.lies(), isNull);
    });

    test('beendeAlle beendet jeden offenen Editor', () async {
      await oeffneAus(null);
      await dienst.beendeAlle();
      expect(dienst.lies(), isA<EditorGeschlossen>());
      expect(dienst.laeuft, isFalse);

      await oeffneAus('a');
      await dienst.beendeAlle();
      expect(dienst.lies(), isA<EditorGeschlossen>());
    });

    test('ein fertiges Ergebnis bleibt lesbar', () async {
      final adresse = await oeffneAus('a');
      await _anfrage('POST', _api(adresse, 'fertig'), {'nr': 1});
      await _warteBis(() => !dienst.laeuft);

      await dienst.beendeProfil('a');
      await dienst.beendeAlle();

      expect((dienst.lies() as EditorFertig).stand, {'nr': 1});
    });

    test('eine wartende Änderung bekommt ein Ergebnis', () async {
      await oeffneAus('a');
      final aenderung = dienst.aendere(entwurf: {'x': 1}, basisNummer: 0);

      await dienst.beendeProfil('a');

      expect(await aenderung, isA<EditorAenderungGeschlossen>());
      expect(
        await dienst.aendere(entwurf: {}, basisNummer: 0),
        isA<EditorAenderungGeschlossen>(),
      );
    });

    test('ein neuer Editor lässt das Ende vergessen', () async {
      await oeffneAus('a');
      await dienst.beendeAlle();
      await oeffneAus('a');
      expect(dienst.lies(), isA<EditorOffen>());
    });
  });

  group('Ende ohne Stand', () {
    test('Abbrechen in der Seite', () async {
      final adresse = await oeffneEditor();

      expect((await _anfrage('POST', _api(adresse, 'abbrechen'))).status, 200);

      expect(dienst.lies(), isA<EditorAbbruchSeite>());
      expect(dienst.offen, isFalse);
      await _warteBis(() => !dienst.laeuft);
      expect(dienst.laeuft, isFalse);
      await _warteBisAus(adresse);
      expect(await _erreichbar(adresse), isFalse);
    });

    test('vor dem ersten Editor gibt es nichts zu lesen', () {
      expect(dienst.lies(), isNull);
    });

    test(
      'ein neuer Aufruf löst den offenen ab, dessen Seite erfährt es',
      () async {
        final alt = await oeffneEditor(entwurf: {'nr': 1});
        final neu = await oeffneEditor(entwurf: {'nr': 2});

        expect(alt.port, neu.port);
        expect(dienst.laeuft, isTrue);
        expect(dienst.offen, isTrue);
        expect((dienst.lies() as EditorOffen).stand, {'nr': 2});

        // Die alte Seite sieht, dass sie abgelöst ist, und kann nichts mehr abgeben.
        expect(jsonDecode((await _hole(_api(alt, 'status'))).text), {
          'zustand': 'ersetzt',
        });
        expect((await _hole(_api(alt, 'entwurf'))).status, 410);
        expect(
          (await _anfrage('POST', _api(alt, 'fertig'), {'a': 1})).status,
          410,
        );
        expect(
          (await _anfrage('POST', _api(alt, 'stand'), {
            'nummer': 5,
            'stand': {'nr': 1},
          })).status,
          410,
        );

        // Die neue ist unberührt.
        expect(jsonDecode((await _hole(_api(neu, 'entwurf'))).text), {'nr': 2});
        await _anfrage('POST', _api(neu, 'fertig'), {'nr': 2});
        expect((dienst.lies() as EditorFertig).stand, {'nr': 2});
        await _warteBis(() => !dienst.laeuft);
        expect(dienst.laeuft, isFalse);
      },
    );

    test('ein neuer Aufruf lässt das Ergebnis des alten vergessen', () async {
      final alt = await oeffneEditor();
      await _anfrage('POST', _api(alt, 'abbrechen'));
      expect(dienst.lies(), isA<EditorAbbruchSeite>());

      await oeffneEditor();
      expect(dienst.lies(), isA<EditorOffen>());
    });
  });

  group('Stand der Seite', () {
    test(
      'bis die Seite sich meldet, ist es der Entwurf; danach ihr Stand',
      () async {
        final adresse = await oeffneEditor(entwurf: {'titel': 'A'});

        var r = dienst.lies() as EditorOffen;
        expect(r.stand, {'titel': 'A'});
        expect(r.nummer, 0);
        expect(r.seiteHatGemeldet, isFalse);

        final antwort = await _anfrage('POST', _api(adresse, 'stand'), {
          'nummer': 2,
          'stand': {'titel': 'B'},
        });
        expect(antwort.status, 200);

        r = dienst.lies() as EditorOffen;
        expect(r.stand, {'titel': 'B'});
        expect(r.nummer, 2);
        expect(r.seiteHatGemeldet, isTrue);
      },
    );

    test('eine überholte Meldung mit kleinerer Nummer gilt nicht', () async {
      final adresse = await oeffneEditor();
      await _anfrage('POST', _api(adresse, 'stand'), {
        'nummer': 3,
        'stand': {'v': 3},
      });
      await _anfrage('POST', _api(adresse, 'stand'), {
        'nummer': 2,
        'stand': {'v': 2},
      });

      final r = dienst.lies() as EditorOffen;
      expect(r.stand, {'v': 3});
      expect(r.nummer, 3);
    });

    test(
      'eine Meldung ohne Nummer oder mit falschem Aufbau wird abgelehnt',
      () async {
        final adresse = await oeffneEditor();
        for (final inhalt in [
          [1],
          {'stand': {}},
          {'nummer': -1, 'stand': {}},
          {'nummer': 'x', 'stand': {}},
          {'nummer': 1, 'stand': {}, 'quittung': 5},
        ]) {
          expect(
            (await _anfrage('POST', _api(adresse, 'stand'), inhalt)).status,
            400,
            reason: '$inhalt',
          );
        }
        expect((await _hole(_api(adresse, 'stand'))).status, 405);
      },
    );

    test('die Seite gilt als aktiv, solange sie sich meldet', () async {
      final adresse = await oeffneEditor();
      expect((dienst.lies() as EditorOffen).seiteAktiv, isTrue);

      jetzt = jetzt.add(const Duration(seconds: 11));
      expect((dienst.lies() as EditorOffen).seiteAktiv, isFalse);

      await _hole(_api(adresse, 'status'));
      expect((dienst.lies() as EditorOffen).seiteAktiv, isTrue);
    });
  });

  group('Änderung durch die KI', () {
    /// Die Seite fragt den Status und bekommt die wartende Änderung.
    Future<Map<String, dynamic>> hole(Uri adresse) async {
      for (var i = 0; i < 200; i++) {
        final status =
            jsonDecode((await _hole(_api(adresse, 'status'))).text) as Map;
        if (status['aenderung'] != null) {
          return (status['aenderung'] as Map).cast<String, dynamic>();
        }
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      throw TimeoutException('Keine Änderung angekommen.');
    }

    Future<void> melde(Uri adresse, int nummer, Object? stand, [Object? q]) =>
        _anfrage('POST', _api(adresse, 'stand'), {
          'nummer': nummer,
          'stand': stand,
          'quittung': ?q,
        });

    /// Lädt die Seite; zurück kommt die Nummer, bei der sie zu zählen beginnt.
    /// [vorher] ist eine Nummer der Seite, die vorher in diesem Tab stand.
    Future<int> lade(Uri adresse, {int? vorher}) async => int.parse(
      (await _hole(
        _api(
          adresse,
          'entwurf',
        ).replace(query: vorher == null ? null : 'nummer=$vorher'),
      )).kopf['x-elektro-nummer']!,
    );

    /// Der Stand, mit dem die Seite weitermacht, die bei [nummer] beginnt.
    Future<Object?> weiter(Uri adresse, int nummer) async => jsonDecode(
      (await _hole(_api(adresse, 'weiter').replace(query: 'nummer=$nummer')))
          .text,
    );

    group('neu geladen, wenn der Stand ein Entwurf ist', () {
      late Uri adresse;

      EditorOffen lies() => dienst.lies()! as EditorOffen;

      setUp(() async {
        await dienst.oeffne(
          seite: seite,
          entwurf: {'v': 'Entwurf'},
          standIstEntwurf: true,
          pruefeStand: (s) => (s! as Map)['v'] == 'schlecht' ? 'Nein.' : null,
        );
        adresse = await browser.adresse(0);
      });

      test('bleibt die Arbeit nach F5 oder Absturz', () async {
        final alt = await lade(adresse);
        expect(await weiter(adresse, alt), isNull);
        await melde(adresse, alt + 3, {'v': 'Arbeit'});

        // Ein Absturz: Die Seite kann sich nicht verabschieden.
        final neu = await lade(adresse, vorher: alt);
        expect(neu, isNot(alt));
        expect(jsonDecode((await _hole(_api(adresse, 'entwurf'))).text), {
          'v': 'Entwurf',
        });
        expect(await weiter(adresse, neu), {'v': 'Arbeit'});
        expect(lies().stand, {'v': 'Arbeit'});
        expect(lies().seiteHatGemeldet, isTrue);
      });

      test('auch mehrmals und ohne neue Meldung dazwischen', () async {
        var nummer = await lade(adresse);
        await melde(adresse, nummer + 1, {'v': 'Arbeit'});
        for (var i = 0; i < 3; i++) {
          nummer = await lade(adresse, vorher: nummer);
          expect(lies().nummer, nummer);
        }
        expect(await weiter(adresse, nummer), {'v': 'Arbeit'});
      });

      test('führt jeder von zwei Tabs seine eigene Arbeit fort', () async {
        final a = await lade(adresse);
        await melde(adresse, a + 1, {'v': 'A1'});
        final b = await lade(adresse);
        expect(await weiter(adresse, b), {'v': 'A1'});

        await melde(adresse, b + 1, {'v': 'B1'});
        await melde(adresse, a + 2, {'v': 'A2'});
        expect(await weiter(adresse, b), {'v': 'B1'});

        // B wird verworfen und neu geladen, während A gilt.
        final b2 = await lade(adresse, vorher: b);
        expect(await weiter(adresse, b2), {'v': 'B1'});
        expect(lies().stand, {'v': 'B1'});
        final a2 = await lade(adresse, vorher: a);
        expect(await weiter(adresse, a2), {'v': 'A2'});
      });

      test('ist eine nicht abgeholte Änderung der KI überholt', () async {
        final alt = await lade(adresse);
        await melde(adresse, alt + 1, {'v': 'Arbeit'});
        final ergebnis = dienst.aendere(
          entwurf: {'v': 'KI'},
          basisNummer: alt + 1,
        );
        final neu = await lade(adresse, vorher: alt);
        expect(await ergebnis, isA<EditorAenderungVeraltet>());
        expect(await weiter(adresse, neu), {'v': 'Arbeit'});
      });

      test('kommt ein unbrauchbarer Stand nicht zurück', () async {
        final alt = await lade(adresse);
        await melde(adresse, alt + 1, 'kaputt');
        final neu = await lade(adresse, vorher: alt);
        expect(await weiter(adresse, neu), isNull);
        expect(lies().stand, {'v': 'Entwurf'});
        expect(await weiter(adresse, 99000000), isNull);
        final antwort = await _hole(
          _api(adresse, 'weiter').replace(query: 'nummer=x'),
        );
        expect(antwort.text, 'null');
      });

      test('bleibt die Arbeit nach einem abgelehnten „Fertig“', () async {
        final alt = await lade(adresse);
        await melde(adresse, alt + 1, {'v': 'schlecht'});
        await _anfrage('POST', _api(adresse, 'fertig'), {'v': 'schlecht'});
        final neu = await lade(adresse, vorher: alt);
        expect(await weiter(adresse, neu), {'v': 'schlecht'});
      });

      test('kommt nach „Fertig“ nichts zurück', () async {
        final alt = await lade(adresse);
        await melde(adresse, alt + 1, {'v': 'Arbeit'});
        await _anfrage('POST', _api(adresse, 'fertig'), {'v': 'Ende'});
        expect((dienst.lies()! as EditorFertig).stand, {'v': 'Ende'});
        await _warteBis(() => !dienst.laeuft);
        expect(dienst.laeuft, isFalse);
      });
    });

    group('neu geladen', () {
      late Uri adresse;

      EditorOffen lies() => dienst.lies()! as EditorOffen;

      setUp(() async {
        await dienst.oeffne(seite: seite, entwurf: {'v': 'Entwurf'});
        adresse = await browser.adresse(0);
      });

      test('gilt nach F5 der Stand der neuen Seite', () async {
        final alt = await lade(adresse);
        for (var i = 1; i <= 5; i++) {
          await melde(adresse, alt + i, {'v': 'alt $i'});
        }
        final neu = await lade(adresse);
        expect(lies().seiteHatGemeldet, isFalse);
        expect(lies().stand, {'v': 'Entwurf'});

        await melde(adresse, neu, {'v': 'neu'});
        expect(lies().stand, {'v': 'neu'});
        expect(lies().nummer, neu);
        final r = await dienst.aendere(entwurf: {}, basisNummer: alt + 5);
        expect(r, isA<EditorAenderungVeraltet>());
      });

      test('gilt von zwei Tabs der zuletzt benutzte', () async {
        final a = await lade(adresse);
        await melde(adresse, a + 7, {'v': 'A7'});
        final b = await lade(adresse);
        await melde(adresse, b + 1, {'v': 'B1'});
        await melde(adresse, a + 8, {'v': 'A8'});
        expect(lies().stand, {'v': 'A8'});
        await melde(adresse, b + 2, {'v': 'B2'});
        expect(lies().stand, {'v': 'B2'});

        // Auch nachdem wieder der ältere Tab galt, bekommt ein neuer Tab einen
        // eigenen Bereich.
        await melde(adresse, a + 9, {'v': 'A9'});
        final c = await lade(adresse);
        expect({a, b, c}, hasLength(3));
      });

      test('gilt eine überholte Meldung derselben Seite nicht', () async {
        await lade(adresse);
        final n = await lade(adresse);
        await melde(adresse, n + 2, {'v': 2});
        await melde(adresse, n + 1, {'v': 1});
        expect(lies().stand, {'v': 2});
      });

      test('gibt es keinen Stand zum Weitermachen', () async {
        await melde(adresse, await lade(adresse) + 1, {'v': 'alt'});
        final neu = await lade(adresse);
        expect(await weiter(adresse, neu), isNull);
      });

      test('ist die geltende Seite zu, hilft ein anderer Tab nicht', () async {
        final a = await lade(adresse);
        await melde(adresse, a + 1, {'v': 'A'});
        final b = await lade(adresse);
        await melde(adresse, b, {'v': 'B'});
        jetzt = jetzt.add(const Duration(seconds: 11));
        await _hole(_api(adresse, 'status').replace(query: 'nummer=${a + 1}'));
        expect(lies().seiteAktiv, isFalse);
        // Der offene Tab bekommt den Fokus und meldet sich unter derselben
        // Nummer noch einmal.
        await melde(adresse, a + 1, {'v': 'A'});
        expect(lies().stand, {'v': 'A'});
        expect(lies().seiteAktiv, isTrue);
      });

      test('bekommt nur der gelesene Tab die Änderung der KI', () async {
        final a = await lade(adresse);
        final b = await lade(adresse);
        await melde(adresse, b + 1, {'v': 'B1'});
        final ergebnis = dienst.aendere(entwurf: {'v': 9}, basisNummer: b + 1);
        Future<Object?> status(int nummer) async => jsonDecode(
          (await _hole(
            _api(adresse, 'status').replace(query: 'nummer=$nummer'),
          )).text,
        );
        expect(await status(a), isNot(contains('aenderung')));
        expect(await status(b + 1), contains('aenderung'));

        // Lädt die Seite neu, ist die Änderung überholt, statt ins Leere zu
        // laufen.
        await lade(adresse);
        expect(await ergebnis, isA<EditorAenderungVeraltet>());
      });
    });

    test('die Seite holt die Änderung ab und bestätigt sie', () async {
      final adresse = await oeffneEditor();
      final ergebnis = dienst.aendere(entwurf: {'titel': 'KI'}, basisNummer: 0);

      final a = await hole(adresse);
      expect(a['basis'], 0);
      expect(a['entwurf'], {'titel': 'KI'});
      // Bis zur Antwort bietet der Dienst sie weiter an.
      expect((await hole(adresse))['id'], a['id']);

      await melde(
        adresse,
        1,
        {'titel': 'KI'},
        {'id': a['id'], 'ergebnis': 'uebernommen'},
      );

      final r = await ergebnis;
      expect(r, isA<EditorAenderungUebernommen>());
      expect((r as EditorAenderungUebernommen).nummer, 1);
      final lage = dienst.lies() as EditorOffen;
      expect(lage.nummer, 1);
      expect(lage.stand, {'titel': 'KI'});
      expect(
        jsonDecode((await _hole(_api(adresse, 'status'))).text),
        isNot(contains('aenderung')),
      );
    });

    test(
      'eine veraltete Nummer wird ohne Umweg über die Seite abgewiesen',
      () async {
        final adresse = await oeffneEditor();
        await melde(adresse, 4, {'titel': 'Lehrkraft'});

        final r = await dienst.aendere(
          entwurf: {'titel': 'KI'},
          basisNummer: 3,
        );

        expect(r, isA<EditorAenderungVeraltet>());
        expect((r as EditorAenderungVeraltet).aktuelleNummer, 4);
        expect(
          jsonDecode((await _hole(_api(adresse, 'status'))).text),
          isNot(contains('aenderung')),
        );
      },
    );

    test(
      'hat die Lehrkraft in der Sekunde dazwischen geändert, sagt es die Seite',
      () async {
        final adresse = await oeffneEditor();
        final ergebnis = dienst.aendere(
          entwurf: {'titel': 'KI'},
          basisNummer: 0,
        );
        final a = await hole(adresse);

        await melde(
          adresse,
          1,
          {'titel': 'Lehrkraft'},
          {'id': a['id'], 'ergebnis': 'veraltet'},
        );

        final r = await ergebnis;
        expect(r, isA<EditorAenderungVeraltet>());
        expect((r as EditorAenderungVeraltet).aktuelleNummer, 1);
      },
    );

    test('lehnt die Seite die Änderung ab, kommt ihr Grund an', () async {
      final adresse = await oeffneEditor();
      final ergebnis = dienst.aendere(entwurf: {'titel': 'KI'}, basisNummer: 0);
      final a = await hole(adresse);

      await melde(
        adresse,
        0,
        {'titel': 'Lehrkraft'},
        {'id': a['id'], 'ergebnis': 'abgelehnt', 'grund': 'Kein Weg.'},
      );

      final r = await ergebnis;
      expect(r, isA<EditorAenderungAbgelehnt>());
      expect((r as EditorAenderungAbgelehnt).grund, 'Kein Weg.');
    });

    test('zieht die Lehrkraft gerade, meldet die Seite es', () async {
      final adresse = await oeffneEditor();
      final ergebnis = dienst.aendere(entwurf: {'titel': 'KI'}, basisNummer: 0);
      final a = await hole(adresse);

      await melde(
        adresse,
        0,
        {'titel': ''},
        {'id': a['id'], 'ergebnis': 'aufgeschoben'},
      );

      expect(await ergebnis, isA<EditorAenderungAufgeschoben>());
    });

    test('antwortet die Seite nicht, ist es nicht bestätigt', () async {
      await oeffneEditor();

      final r = await dienst.aendere(entwurf: {'titel': 'KI'}, basisNummer: 0);

      expect(r, isA<EditorAenderungNichtBestaetigt>());
    });

    test('eine Quittung für eine andere Änderung zählt nicht', () async {
      final adresse = await oeffneEditor();
      final ergebnis = dienst.aendere(entwurf: {'titel': 'KI'}, basisNummer: 0);
      final a = await hole(adresse);

      await melde(
        adresse,
        1,
        {'titel': 'x'},
        {'id': (a['id'] as int) + 1, 'ergebnis': 'uebernommen'},
      );

      expect(await ergebnis, isA<EditorAenderungNichtBestaetigt>());
      expect(
        (await _anfrage('POST', _api(adresse, 'stand'), {
          'nummer': 2,
          'stand': {},
          'quittung': {'id': 1, 'ergebnis': 'unsinn'},
        })).status,
        200,
        reason: 'ohne wartende Änderung bleibt die Quittung folgenlos',
      );
    });

    test('eine neue Änderung überholt die noch nicht abgeholte', () async {
      final adresse = await oeffneEditor();
      final erste = dienst.aendere(entwurf: {'v': 1}, basisNummer: 0);
      await hole(adresse);
      final zweite = dienst.aendere(entwurf: {'v': 2}, basisNummer: 0);

      expect(await erste, isA<EditorAenderungNichtBestaetigt>());
      final a = await hole(adresse);
      expect(a['entwurf'], {'v': 2});
      await melde(
        adresse,
        1,
        {'v': 2},
        {'id': a['id'], 'ergebnis': 'uebernommen'},
      );
      expect(await zweite, isA<EditorAenderungUebernommen>());
    });

    test('ohne Editor wird nichts geändert', () async {
      expect(
        await dienst.aendere(entwurf: {}, basisNummer: 0),
        isA<EditorAenderungKeinEditor>(),
      );
    });

    test(
      'nach Fertig und nach Abbrechen sagt die Antwort, was geschah',
      () async {
        var adresse = await oeffneEditor();
        await _anfrage('POST', _api(adresse, 'fertig'), {'titel': 'F'});
        var r = await dienst.aendere(entwurf: {}, basisNummer: 0);
        expect(r, isA<EditorAenderungBeendet>());
        expect((r as EditorAenderungBeendet).fertig, isTrue);

        adresse = await oeffneEditor();
        await _anfrage('POST', _api(adresse, 'abbrechen'));
        r = await dienst.aendere(entwurf: {}, basisNummer: 0);
        expect((r as EditorAenderungBeendet).fertig, isFalse);
      },
    );

    test(
      'drückt die Lehrkraft Fertig, während eine Änderung wartet, endet sie',
      () async {
        final adresse = await oeffneEditor();
        final ergebnis = dienst.aendere(entwurf: {'v': 1}, basisNummer: 0);
        await hole(adresse);

        await _anfrage('POST', _api(adresse, 'fertig'), {'titel': 'F'});

        final r = await ergebnis;
        expect(r, isA<EditorAenderungBeendet>());
        expect((r as EditorAenderungBeendet).fertig, isTrue);
      },
    );

    test('ein neuer Editor beendet die wartende Änderung des alten', () async {
      final adresse = await oeffneEditor();
      final ergebnis = dienst.aendere(entwurf: {'v': 1}, basisNummer: 0);
      await hole(adresse);

      final neu = await oeffneEditor();

      expect(await ergebnis, isA<EditorAenderungKeinEditor>());
      expect(
        jsonDecode((await _hole(_api(neu, 'status'))).text),
        isNot(contains('aenderung')),
      );
    });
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
      expect(dienst.lies(), isNull);
    });
  });

  group('Editor für Logikaufgaben', () {
    test(
      'öffnet den Erstellmodus; der Stand der Lehrkraft ist lesbar',
      () async {
        final logik = LogikEditor(dienst);
        await logik.oeffne(quelle: {'titel': 'Pumpe'});
        final adresse = await browser.adresse(0);

        expect(adresse.pathSegments.skip(1), LogikEditor.seite.split('/'));
        expect(jsonDecode((await _hole(_api(adresse, 'entwurf'))).text), {
          'titel': 'Pumpe',
        });
        expect(
          (await _anfrage('POST', _api(adresse, 'fertig'), [1, 2])).status,
          400,
        );
        expect(logik.lies(), isA<LogikEditorOffen>());
      },
    );
  });
}
