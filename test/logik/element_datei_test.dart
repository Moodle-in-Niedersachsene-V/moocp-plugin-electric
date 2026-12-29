// Die Element-Datei, die `ElementErzeuger` baut: Hin- und Rückweg der
// Logikaufgabe (mit und ohne den Kopf, den moocp einfügt), die Prüfregeln von
// moocp für Elemente, was die Datei Lernenden zeigt, und dass das Skript
// übersetzbar ist. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/moodle/element_regeln.dart' show gibtStandAb;
import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiele = 'test/logik/beispiele';

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Logikaufgabe _aufgabe(String name) =>
    Logikaufgabe.ausJsonText(_lies(p.join(_beispiele, name, 'aufgabe.json')));

Logikaufgabe _mit(
  Logikaufgabe a, {
  bool feedback = false,
  bool muster = false,
  bool export = false,
  Map<String, Object?> weitere = const {},
}) {
  final j = a.alsJson();
  j['anzeige'] = {
    'feedback': feedback,
    'musterloesung': muster,
    'export': export,
    ...weitere,
  };
  return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

Logikaufgabe _geaendert(Logikaufgabe a, void Function(Map<String, Object?>) f) {
  final j = a.alsJson();
  f(j);
  return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

/// Setzt den Kopf von moocp hinter `<head>`, wie `mitKopf` in moocp.
String _mitKopf(String html) => html.replaceFirst(
  '<head>\n',
  '<head>\n${_lies('test/logik/element/moocp-kopf.html')}',
);

/// Der Code des letzten Skriptelements.
String _skript(String html) {
  final m = RegExp(r'<script>\n([\s\S]*?)\n</script>').allMatches(html).last;
  return m[1]!;
}

void main() {
  late StackQuellen quellen;
  late ElementErzeuger erzeuger;

  setUpAll(() async {
    quellen = await StackQuellen.ausWebOrdner();
    erzeuger = ElementErzeuger(quellen);
  });

  final voll = ['muehle-band', 'hauptschalter'];

  group('Hin- und Rückweg', () {
    for (final name in voll) {
      test('$name, ohne und mit Kopf von moocp', () {
        final a = _mit(
          _aufgabe(name),
          feedback: true,
          muster: true,
          export: true,
          weitere: {'zwischenablage': true},
        );
        final datei = erzeuger.erzeuge(a);
        expect(aufgabeAusElement(datei.html).alsJson(), a.alsJson());
        final mitKopf = _mitKopf(datei.html);
        expect(mitKopf.length, greaterThan(datei.html.length));
        expect(aufgabeAusElement(mitKopf).alsJson(), a.alsJson());
      });
    }

    test('Sonderzeichen überstehen den Weg, auch </script> und */', () {
      const sonder =
          'Mühle „Ü“ "q" \\ </script> <!-- <script src=x> & > */ /* '
          "// ' ]]> {@x@} \u2028";
      final a = _geaendert(_aufgabe('hauptschalter'), (j) {
        j['titel'] = 'Titel $sonder';
        j['aufgabentext'] = 'Text $sonder';
        ((j['anforderungen'] as List).first as Map)['text'] = 'Anf $sonder';
        ((j['eingaenge'] as List).first as Map)['text'] = 'Ein $sonder';
      });
      final datei = erzeuger.erzeuge(a);
      expect(aufgabeAusElement(datei.html).alsJson(), a.alsJson());
      expect(aufgabeAusElement(_mitKopf(datei.html)).alsJson(), a.alsJson());
      // Genau drei Skriptelemente (Block, Engine-Block und Code), nichts
      // vorzeitig beendet.
      expect(
        RegExp('</script', caseSensitive: false).allMatches(datei.html),
        hasLength(3),
      );
      expect(
        RegExp('<script', caseSensitive: false).allMatches(datei.html),
        hasLength(3),
      );
      expect(elementFehler(datei.html), isEmpty);
      expect(datei.rahmen, isNot(contains('<script')));
    });

    test('Gegenproben und unbekannte Schalter gehen mit', () {
      final j = _aufgabe('muehle-band').alsJson();
      j['gegenproben'] = [
        {'name': 'leer', 'schaltung': j['ausgangsstellung']},
      ];
      final a = _geaendert(
        Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe')),
        (j) => j['anzeige'] = {
          'feedback': true,
          'export': true,
          'zwischenablage': true,
          'neu': 'x',
        },
      );
      expect(a.gegenproben, isNotEmpty);
      final zurueck = aufgabeAusElement(erzeuger.erzeuge(a).html);
      expect(zurueck.alsJson(), a.alsJson());
      expect(zurueck.anzeige.weitere, {'zwischenablage': true, 'neu': 'x'});
    });

    test('Datei ohne Block wird gemeldet', () {
      expect(
        () => aufgabeAusElement('<html><head></head><body></body></html>'),
        throwsA(isA<LogikFormatFehler>()),
      );
      expect(
        () => aufgabeAusElement(
          '<script type="application/json" id="elektro-logikaufgabe">{</script>',
        ),
        throwsA(isA<LogikFormatFehler>()),
      );
    });
  });

  group('Für die Aktivität Aufgabe', () {
    test('gibt ab, und nur dort steht der Code dafür', () {
      final a = _mit(_aufgabe('muehle-band'), feedback: true);
      final ohne = erzeuger.erzeuge(a);
      expect(ohne.abgabe, isFalse);
      expect(gibtStandAb(ohne.html), isFalse);
      expect(ohne.html, isNot(contains('moocpSubmission')));
      expect(ohne.html, isNot(contains('le-abgabeband')));

      final mit = erzeuger.erzeuge(a, abgabe: true);
      expect(mit.abgabe, isTrue);
      expect(gibtStandAb(mit.html), isTrue);
      expect(elementFehler(mit.html), isEmpty);
      expect(mit.rahmen, contains('<iframe sandbox="allow-scripts" src='));
      expect(mit.rahmen, ohne.rahmen);
      expect(
        _skript(mit.html),
        contains('window.EditorTeile.abgabe.starte(window.LogoEditor, '),
      );
      expect(mit.html, contains('.le-abgabeband {'));
      expect(aufgabeAusElement(mit.html).alsJson(), a.alsJson());
    });

    test('nicht mit einem Rahmen, der mehr Rechte trägt', () {
      for (final a in [
        _mit(_aufgabe('muehle-band'), export: true),
        _mit(_aufgabe('muehle-band'), weitere: {'vollbild': true}),
      ]) {
        expect(
          () => erzeuger.erzeuge(a, abgabe: true),
          throwsA(
            isA<ElementFehler>().having(
              (f) => f.meldung,
              'meldung',
              contains('Abgabebaustein'),
            ),
          ),
        );
      }
    });
  });

  group('Aufbau der Datei', () {
    for (final name in voll) {
      test('$name erfüllt die Regeln von moocp, mit und ohne Kopf', () {
        final a = _mit(_aufgabe(name), feedback: true, muster: true);
        final html = erzeuger.erzeuge(a).html;
        expect(elementFehler(html), isEmpty);
        // moocp prüft ohne seinen Kopf: Er enthält Adressen und parent.
        expect(elementFehler(_mitKopf(html)), isEmpty);
        expect(html, isNot(contains('Content-Security-Policy')));
        expect(html, isNot(matches(RegExp(r'https?://'))));
        expect(
          html,
          isNot(
            matches(RegExp(r'<script\b[^>]*\bsrc\s*=', caseSensitive: false)),
          ),
        );
        expect(html, startsWith('<!DOCTYPE html>\n<html lang="de">\n<head>\n'));
        expect(html, contains('<div id="logo-editor"></div>'));
      });
    }

    final pruefZeile = ohneKommentareUndEinzug(
      File('web/logik/kern/logo-pruef.js').readAsStringSync(),
    ).split('\n').firstWhere((z) => z.trim().length > 50).trim();

    for (final feedback in [false, true]) {
      test('Prüfkern nur mit feedback=$feedback', () {
        final a = _mit(_aufgabe('muehle-band'), feedback: feedback);
        final html = erzeuger.erzeuge(a).html;
        expect(html.contains(pruefZeile), feedback);
        expect(html.contains('"anforderungen"'), isTrue); // ADR 0004: lesbar
      });
    }

    test('Das Skript startet den Editor mit der Aufgabe aus dem Block', () {
      final html = erzeuger.erzeuge(_aufgabe('muehle-band')).html;
      final code = _skript(html);
      expect(
        code,
        contains(
          "JSON.parse(document.getElementById('elektro-logikaufgabe').textContent)",
        ),
      );
      // muehle-band schaltet export ein; das Menü selbst prüft kein Test
      // (kein DOM), geprüft ist nur der Start ohne Vollbild.
      expect(code, contains('{ fuellen: true }'));
      expect(code, isNot(contains('vollbild: true')));
    });

    test('Start und Rahmen je Schalterkombination', () {
      Map<String, String> je(bool export, bool vollbild) {
        final a = _mit(
          _aufgabe('hauptschalter'),
          export: export,
          weitere: {if (vollbild) 'vollbild': true},
        );
        final d = erzeuger.erzeuge(a);
        expect(d.herunterladen, export);
        expect(d.vollbild, vollbild);
        expect(d.brauchtCodeausnahme, export || vollbild);
        expect(elementFehler(d.html), isEmpty);
        return {'rahmen': d.rahmen, 'code': _skript(d.html)};
      }

      final keiner = je(false, false);
      expect(
        keiner['rahmen'],
        contains('<iframe sandbox="allow-scripts" src='),
      );
      expect(keiner['rahmen'], isNot(contains('allowfullscreen')));
      expect(keiner['code'], contains('{ fuellen: true }'));

      final export = je(true, false);
      expect(
        export['rahmen'],
        contains('<iframe sandbox="allow-scripts allow-downloads" src='),
      );
      expect(export['rahmen'], isNot(contains('allowfullscreen')));
      expect(export['code'], contains('{ fuellen: true }'));

      final vollbild = je(false, true);
      expect(
        vollbild['rahmen'],
        contains('<iframe sandbox="allow-scripts" allowfullscreen src='),
      );
      expect(vollbild['code'], contains('{ fuellen: true, vollbild: true }'));

      final beide = je(true, true);
      expect(
        beide['rahmen'],
        contains(
          '<iframe sandbox="allow-scripts allow-downloads" allowfullscreen src=',
        ),
      );
      expect(beide['code'], contains('{ fuellen: true, vollbild: true }'));
      expect(beide['rahmen'], isNot(contains('allow-same-origin')));
    });

    test('anzeige.vollbild wird gelesen und geschrieben', () {
      final a = _mit(_aufgabe('hauptschalter'), weitere: {'vollbild': true});
      expect(a.anzeige.vollbild, isTrue);
      expect(a.anzeige.weitere, isEmpty);
      expect(a.alsJson()['anzeige'], containsPair('vollbild', true));
      final zurueck = aufgabeAusElement(erzeuger.erzeuge(a).html);
      expect(zurueck.anzeige.vollbild, isTrue);
      expect(zurueck.alsJson(), a.alsJson());
      final ohne = _aufgabe('hauptschalter');
      expect(ohne.anzeige.vollbild, isNull);
      expect(ohne.alsJson()['anzeige'], isNot(contains('vollbild')));
    });

    test('das Skript ist ein übersetzbares JavaScript-Programm', () {
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      for (final name in voll) {
        final a = _mit(_aufgabe(name), feedback: true, muster: true);
        final code = _skript(erzeuger.erzeuge(a).html);
        final r = engine.auswerten(
          '(function(){ new Function(${jsonEncode(code)}); return 1; })()',
        );
        expect(r.istFehler, isFalse, reason: r.text);
      }
    });

    test('Dateiname und Rahmen', () {
      final a = _aufgabe('muehle-band');
      final d = erzeuger.erzeuge(a);
      expect(d.dateiname, 'muehle-mit-zufuehrband.html');
      expect(
        d.rahmen,
        '<iframe sandbox="allow-scripts allow-downloads" '
        'src="@@PLUGINFILE@@/muehle-mit-zufuehrband.html" '
        'title="Mühle mit Zuführband" class="w-100 border-0 ab-nicht-drucken" '
        'height="900">'
        '</iframe>',
      );
      expect(
        rahmenFuer('a.html', 'Ein "Titel" <b> & mehr'),
        contains('title="Ein &quot;Titel&quot; &lt;b&gt; &amp; mehr"'),
      );
      expect(
        rahmenFuer('a.html', 't', herunterladen: true, vollbild: true),
        startsWith(
          '<iframe sandbox="allow-scripts allow-downloads" allowfullscreen '
          'src="@@PLUGINFILE@@/a.html"',
        ),
      );
    });

    test('unvollständige Aufgaben werden gemeldet', () {
      final ohneTitel = _geaendert(
        _aufgabe('hauptschalter'),
        (j) => j.remove('titel'),
      );
      expect(
        () => erzeuger.erzeuge(ohneTitel),
        throwsA(isA<LogikFormatFehler>()),
      );
      final ohneMuster = _geaendert(
        _mit(_aufgabe('hauptschalter'), muster: true),
        (j) => j.remove('musterloesung'),
      );
      expect(
        () => erzeuger.erzeuge(ohneMuster),
        throwsA(isA<LogikFormatFehler>()),
      );
    });

    test('Aufgabe mit fremder Adresse ergibt keine Datei', () {
      final a = _geaendert(
        _aufgabe('hauptschalter'),
        (j) => j['aufgabentext'] = 'siehe "http://beispiel.de/x"',
      );
      expect(() => erzeuger.erzeuge(a), throwsA(isA<ElementFehler>()));
    });
  });

  group('Prüfregeln von moocp', () {
    void fehler(String text, String meldung) => expect(
      elementFehler('<head></head><body>$text</body>'),
      anyElement(contains(meldung)),
    );

    test('weisen Verbotenes ab', () {
      fehler('<img src="https://x.de/a.png">', 'Adresse');
      fehler('<style>a{background:url(//x.de/a)}</style>', 'Adresse');
      fehler('<script>fetch("a")</script>', 'fetch');
      fehler('<script>new WebSocket(1)</script>', 'WebSocket');
      fehler('<script>localStorage.x=1</script>', 'Speichern');
      fehler('<script>parent.postMessage(1)</script>', 'parent');
      fehler('<script src="a.js"></script>', 'script src');
      fehler('<iframe></iframe>', 'Rahmen');
      fehler('<base href="x">', '<base>');
      fehler('<meta http-equiv="refresh" content="0">', 'http-equiv');
    });

    test('lassen genau die drei Nachrichten an den Abgabebaustein zu', () {
      List<String> im(String code) => elementFehler('<script>$code</script>');
      const anmelden =
          "parent.postMessage({ moocpSubmission: 1, type: 'register' }, '*');";
      const abgeben =
          "parent.postMessage({ moocpSubmission: 1, type: 'submit', state: stand }, '*');";
      const aenderungen =
          "parent.postMessage({ moocpSubmission: 1, type: 'changes', open: offen }, '*');";
      for (final gut in [
        anmelden,
        abgeben,
        aenderungen,
        '$anmelden\n$abgeben\n$aenderungen',
        aenderungen.replaceFirst('offen', 'true'),
        'parent.postMessage({moocpSubmission:1,type:"changes",open},"*")',
        'window.parent.postMessage({moocpSubmission:1,type:"register"},"*")',
        'parent.postMessage({moocpSubmission:1,type:"submit",state},"*")',
      ]) {
        expect(im(gut), isEmpty, reason: gut);
      }
      for (final schlecht in [
        anmelden.replaceFirst('1', '2'),
        anmelden.replaceFirst('register', 'load'),
        anmelden.replaceFirst("'*'", 'ziel'),
        anmelden.replaceFirst("'register'", "'register', mehr: 1"),
        abgeben.replaceFirst('stand', 'JSON.stringify(stand)'),
        abgeben.replaceFirst('stand', 'a.b'),
        aenderungen.replaceFirst('offen', '!offen'),
        aenderungen.replaceFirst('open', 'state'),
        '$anmelden parent.postMessage(1, "*");',
        '$abgeben top.location = 1;',
        'a.$anmelden parent.document;',
      ]) {
        expect(im(schlecht), [contains('parent')], reason: schlecht);
      }
      expect(gibtStandAb('<script>$anmelden</script>'), isTrue);
      expect(gibtStandAb('<script>$abgeben</script>'), isFalse);
    });

    test('lassen Erlaubtes durch', () {
      expect(
        elementFehler(
          '<head></head><body><svg xmlns="http://www.w3.org/2000/svg"></svg>'
          '<script>var a = x.parent.y; // fein\n</script></body>',
        ),
        isEmpty,
      );
    });
  });
}
