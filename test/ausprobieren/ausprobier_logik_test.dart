// Was die Seite zum Ausprobieren entscheidet (`web/ausprobieren/ausprobier-logik.js`), ohne Oberfläche: welche Dateien und
// welche Aufgabe der Editor bekommt, was eine geöffnete Lösung ist und ob sie zur Aufgabe gehört.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/js_zugriff.dart';

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Map<String, Object?> _json(String pfad) =>
    (jsonDecode(_lies(pfad)) as Map).cast<String, Object?>();

Map<String, Object?> _aufgabe(String art, String name) =>
    _json('web/beispiele/$art/$name.json');

const _stande = 'test/engine/loesungen/2';

class _Logik extends JsZugriff {
  _Logik(super.engine);

  static Future<_Logik> laden() async => _Logik(
    await JsZugriff.ladeEngine([
      ['gemeinsam', 'editor', 'grund.js'],
      ['gemeinsam', 'editor', 'dom.js'],
      ['gemeinsam', 'editor', 'leiste.js'],
      ['gemeinsam', 'editor', 'ablage.js'],
      ['gemeinsam', 'editor', 'abgabe.js'],
      ['ausprobieren', 'ausprobier-logik.js'],
    ]),
  );

  Map<String, Object?> lies(String text) => (wert(
    'AusprobierLogik.leseLoesung(${jsonEncode(text)}, EditorTeile.abgabe.leseAbgabe)',
  ) as Map).cast<String, Object?>();

  Map<String, Object?> ohneAufgabe(String text) =>
      (rufe('AusprobierLogik.ohneAufgabe', [lies(text)]) as Map)
          .cast<String, Object?>();

  Object? andereAnschluesse(Map<String, Object?> aufgabe, String text) =>
      rufe('AusprobierLogik.andereAnschluesse', [aufgabe, lies(text)]);

  Object? passt(Map<String, Object?> aufgabe, String text) =>
      rufe('AusprobierLogik.passt', [aufgabe, lies(text)]);
}

void main() {
  late _Logik logik;

  setUpAll(() async => logik = await _Logik.laden());
  tearDownAll(() => logik.freigeben());

  group('Aufgabe für den Editor', () {
    test('die LOGO! kommt nur mit einer Aufgabe, die sie enthält', () {
      Object? liste(String art, String name) =>
          logik.rufe('AusprobierLogik.dateiliste', [_aufgabe(art, name)]);
      expect(liste('logik', 'muehle-band'), 'logik');
      expect(liste('stromlaufplan', 'selbsthaltung'), 'stromlaufplan');
      expect(liste('stromlaufplan', 'wendeschuetz-logo'), 'stromlaufplanLogo');
    });

    Object? anzeige(Map<String, Object?> aufgabe, {required bool pruefen}) =>
        (logik.rufe('AusprobierLogik.fuerEditor', [aufgabe, pruefen])
            as Map)['anzeige'];

    test('„Lösung prüfen“ gilt wie in der Aufgabe oder eingeschaltet', () {
      final aus = _aufgabe('logik', 'hauptschalter');
      expect((aus['anzeige'] as Map?)?['feedback'], isNot(true));
      expect(anzeige(aus, pruefen: false), containsPair('feedback', false));
      expect(anzeige(aus, pruefen: true), containsPair('feedback', true));
      final an = _aufgabe('logik', 'muehle-band');
      expect(anzeige(an, pruefen: false), containsPair('feedback', true));
    });

    test('ohne Anforderungen gibt es nichts zu prüfen', () {
      final ohne = _aufgabe('logik', 'muehle-band')..['anforderungen'] = [];
      expect(anzeige(ohne, pruefen: true), containsPair('feedback', false));
    });

    test('ohne Musterlösung gibt es ihren Knopf nicht', () {
      final ohne = _aufgabe('logik', 'muehle-band')..remove('musterloesung');
      expect(
        anzeige(ohne, pruefen: false),
        containsPair('musterloesung', false),
      );
    });

    test('eine Leerzeile trennt Absätze, ein Umbruch nicht', () {
      expect(
        logik.rufe('AusprobierLogik.absaetze', ['a\r\nb\r\n \r\n\r\nc\n']),
        ['a\nb', 'c'],
      );
      expect(logik.rufe('AusprobierLogik.absaetze', [null]), isEmpty);
    });
  });

  group('Lösung lesen', () {
    for (final (art, name) in [
      ('logik', 'treppenhaus'),
      ('stromlaufplan', 'wendeschuetz-logo'),
    ]) {
      test('$art: Datei und Text einer Abgabe ergeben dasselbe', () {
        final ordner = '$_stande/$art/$name';
        final datei = logik.lies('\uFEFF${_lies('$ordner/stand.json')}');
        final abgabe = logik.lies(_lies('$ordner/abgabe.txt'));
        final stand = _json('$ordner/stand.json');
        for (final gelesen in [datei, abgabe]) {
          expect(gelesen['fehler'], isNull);
          expect(gelesen['art'], art);
          expect(gelesen['titel'], stand['titel']);
          expect(gelesen['schaltung'], stand['schaltung']);
        }
      });
    }

    test('eine aus einem Test gespeicherte HTML-Seite', () {
      final stand = _lies('$_stande/logik/muehle-band/stand.json');
      final html =
          '<html><script>x=/*LOGO-STAND-ANFANG*/$stand/*LOGO-STAND-ENDE*/;</script></html>';
      expect(logik.lies(html)['titel'], 'Mühle mit Zuführband');
      expect(
        logik.lies(html.substring(0, html.length - 60))['fehler'],
        contains('beschädigt'),
      );
    });

    test('eine Schaltung ohne Angaben zur Aufgabe', () {
      final plan = _aufgabe('stromlaufplan', 'selbsthaltung')['musterloesung'];
      final gelesen = logik.lies(jsonEncode(plan));
      expect(gelesen['art'], 'stromlaufplan');
      expect(gelesen['titel'], '');
    });

    for (final (was, text, meldung) in [
      ('nichts', '  \n', 'kein Text'),
      ('irgendein Text', 'Hallo Welt', 'keine gespeicherte Lösung'),
      ('eine Zahl', '42', 'keine gespeicherte Lösung'),
      ('fremdes JSON', '{"a":1}', 'keine gespeicherte Lösung'),
      ('ein abgeschnittener Stand', '{"logo_stand":1,"ti', 'beschädigt'),
      ('ein Stand ohne Schaltung', '{"plan_stand":1}', 'Schaltung fehlt'),
    ]) {
      test('$was wird abgelehnt', () {
        expect(logik.lies(text), {'fehler': contains(meldung)});
      });
    }

    test('eine viel zu große Lösung wird abgelehnt', () {
      final text = '{"bloecke":[],"x":"${'a' * (1024 * 1024)}"}';
      expect(logik.lies(text), {'fehler': contains('zu groß')});
    });

    test('eine beschädigte Abgabe wird abgelehnt', () {
      final text = _lies('$_stande/logik/muehle-band/abgabe.txt').trim();
      final kaputt = text.substring(0, text.length - 20);
      expect(logik.lies(kaputt)['fehler'], isA<String>());
    });
  });

  group('Lösung und Aufgabe', () {
    final stand = _lies('$_stande/logik/muehle-band/stand.json');

    test('passt bei gleicher Art und gleichem Titel', () {
      expect(logik.passt(_aufgabe('logik', 'muehle-band'), stand), isTrue);
      expect(logik.passt(_aufgabe('logik', 'treppenhaus'), stand), isFalse);
      expect(
        logik.passt(_aufgabe('stromlaufplan', 'selbsthaltung'), stand),
        isFalse,
      );
    });

    test('erkennt andere Ein- und Ausgänge bei gleichem Titel', () {
      final aufgabe = _aufgabe('logik', 'muehle-band');
      expect(logik.andereAnschluesse(aufgabe, stand), isFalse);
      final ausgaenge = aufgabe['ausgaenge']! as List;
      final geaendert = {...aufgabe, 'ausgaenge': ausgaenge.sublist(1)};
      expect(logik.passt(geaendert, stand), isTrue);
      expect(logik.andereAnschluesse(geaendert, stand), isTrue);
      // Eine bloße Schaltung nennt keine; dort entscheidet der Editor.
      final schaltung = jsonEncode(aufgabe['musterloesung']);
      expect(logik.andereAnschluesse(geaendert, schaltung), isFalse);
    });

    test('ohne Titel genügt die Art, aber die LOGO! muss es dort geben', () {
      final mitLogo = jsonEncode(
        _aufgabe('stromlaufplan', 'wendeschuetz-logo')['musterloesung'],
      );
      Map<String, Object?> plan(String name) => _aufgabe('stromlaufplan', name);
      expect(logik.passt(plan('wendeschuetz-logo'), mitLogo), isTrue);
      expect(logik.passt(plan('wendeschuetz'), mitLogo), isFalse);
    });
  });

  group('ohne Aufgabe', () {
    test('nennt die Ein- und Ausgänge des Stands und gibt Zeit frei', () {
      final aufgabe = logik.ohneAufgabe(
        _lies('$_stande/logik/treppenhaus/stand.json'),
      );
      expect(aufgabe['anforderungen'], isEmpty);
      expect(aufgabe['eingaenge'], [
        {'id': 'I1'},
        {'id': 'I2'},
      ]);
      expect(aufgabe['ausgaenge'], hasLength(3));
      expect(aufgabe['zeitbausteine'], isTrue);
      expect(aufgabe['anzeige'], containsPair('feedback', false));
    });

    test('nimmt sie sonst aus der Schaltung', () {
      final muster = _aufgabe('logik', 'muehle-band')['musterloesung'];
      final aufgabe = logik.ohneAufgabe(jsonEncode(muster));
      expect(
        {for (final e in aufgabe['eingaenge']! as List) (e as Map)['id']},
        {'I1', 'I2', 'I3', 'I4'},
      );
      expect(aufgabe['zeitbausteine'], isFalse);
    });

    test('bringt für einen Plan mit LOGO! diese mit', () {
      for (final (name, zeit) in [
        ('wendeschuetz-logo', false),
        ('zeitrelais-logo-zeit', true),
      ]) {
        final aufgabe = logik.ohneAufgabe(
          _lies('$_stande/stromlaufplan/$name/stand.json'),
        );
        expect(
          logik.rufe('AusprobierLogik.dateiliste', [aufgabe]),
          'stromlaufplanLogo',
        );
        expect(aufgabe['zeitbausteine'], zeit, reason: name);
      }
    });
  });
}
