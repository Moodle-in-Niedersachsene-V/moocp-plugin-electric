// Die Element-Datei, die `PlanElementErzeuger` baut: Hin- und Rückweg der
// Aufgabe (mit und ohne den Kopf, den moocp einfügt), die Prüfregeln von moocp
// für Elemente, was die Datei Lernenden zeigt (Positivliste), mehrere Elemente
// auf einer Seite, Stabilität der Ausgabe und der Vergleich mit der
// aufgezeichneten Datei je Beispiel
// (`test/stromlaufplan/vergleich/<beispiel>/element.html`). Ändert sich die
// Datei absichtlich, schreibt
// `VERGLEICH_NEU=1 dart test test/stromlaufplan/plan_element_datei_test.dart`
// die Aufzeichnungen neu; das Diff zeigt, was sich geändert hat. Kein Maxima
// nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/moodle/element_regeln.dart' show gibtStandAb;
import 'package:elektro/features/logik/data/element_datei.dart' as logik;
import 'package:elektro/features/logik/data/stack_bloecke.dart' show pruefeCode;
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/block_umgebung.dart';

const _beispiele = 'test/stromlaufplan/beispiele';
const _vergleich = 'test/stromlaufplan/vergleich';
const _namen = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Map<String, Object?> _json(String name) =>
    (jsonDecode(_lies(p.join(_beispiele, name, 'aufgabe.json'))) as Map)
        .cast<String, Object?>();

Stromlaufplanaufgabe _ausJson(Map<String, Object?> j) =>
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

Stromlaufplanaufgabe _aufgabe(String name) => _ausJson(_json(name));

/// Die Aufgabe mit anderen Schaltern; der Rest bleibt.
Stromlaufplanaufgabe _mit(
  Map<String, Object?> j, {
  bool feedback = false,
  bool muster = false,
  bool export = false,
  Map<String, Object?> weitere = const {},
}) => _ausJson({
  ...j,
  'anzeige': {
    'feedback': feedback,
    'musterloesung': muster,
    'export': export,
    'zwischenablage': true,
    ...weitere,
  },
});

/// Setzt den Kopf von moocp hinter `<head>`, wie `mitKopf` in moocp.
String _mitKopf(String html) => html.replaceFirst(
  '<head>\n',
  '<head>\n${_lies('test/logik/element/moocp-kopf.html')}',
);

/// Der Code des letzten Skriptelements.
String _skript(String html) =>
    RegExp(r'<script>\n([\s\S]*?)\n</script>').allMatches(html).last[1]!;

/// Alles, was nur die Lehrkraft setzt oder das Plugin nicht kennt, trägt diese
/// Kennung; es muss den Weg durch das Element überstehen (ADR 0004).
const _geheim = 'GEHEIM';

Map<String, Object?> _mitGeheimem(Map<String, Object?> j) {
  final k = (jsonDecode(jsonEncode(j)) as Map).cast<String, Object?>();
  k['x_aufgabe'] = '$_geheim-aufgabe';
  for (final (i, b) in (k['betriebsmittel'] as List).indexed) {
    (b as Map)
      ..['anlaufschutz'] = false
      ..['x_betriebsmittel'] = '$_geheim-bm$i';
  }
  for (final a in k['anforderungen'] as List) {
    (a as Map)['x_anforderung'] = '$_geheim-anf';
  }
  (k['beschriftung'] as Map)['x_beschriftung'] = '$_geheim-beschriftung';
  (k['anzeige'] as Map)['x_anzeige'] = '$_geheim-anzeige';
  (k['ausgangsstellung'] as Map)['x_plan'] = '$_geheim-vorgabe';
  (k['musterloesung'] as Map)['x_plan'] = '$_geheim-muster';
  for (final g in k['gegenproben'] as List) {
    (g as Map)['x_gegenprobe'] = '$_geheim-gegenprobe';
    (g['schaltung'] as Map)['x_plan'] = '$_geheim-gegenplan';
  }
  return k;
}

/// Ein Bauteil der Musterlösung, das die Vorgabe nicht hat: Steht es im Druck,
/// steht die Musterlösung darin.
String _nurImMuster(Stromlaufplanaufgabe a) {
  final vorgabe = {for (final b in a.ausgangsstellung!.bauteile) jsonEncode(b)};
  return jsonEncode(
    a.musterloesung!.bauteile.firstWhere(
      (b) => !vorgabe.contains(jsonEncode(b)),
    ),
  );
}

/// Alle `id="…"` in [html].
List<String> _ids(String html) => [
  for (final m in RegExp(r'\bid="([^"]*)"').allMatches(html)) m[1]!,
];

void main() {
  late PlanStackQuellen quellen;
  late PlanElementErzeuger erzeuger;

  setUpAll(() async {
    quellen = await PlanStackQuellen.ausWebOrdner();
    erzeuger = PlanElementErzeuger(quellen);
  });

  group('Hin- und Rückweg', () {
    for (final name in _namen) {
      test('$name, ohne und mit Kopf von moocp', () {
        final a = _mit(_json(name), feedback: true, muster: true, export: true);
        final datei = erzeuger.erzeuge(a);
        // Zurück kommt die vollständige Aufgabe.
        final erwartet = a.alsJson();
        expect(aufgabeAusElement(datei.html).alsJson(), erwartet);
        final mitKopf = _mitKopf(datei.html);
        expect(mitKopf.length, greaterThan(datei.html.length));
        expect(aufgabeAusElement(mitKopf).alsJson(), erwartet);
      });
    }

    for (final name in _namen) {
      test('$name: Gegenproben, anlaufschutz und fremde Felder bleiben', () {
        final j = _mitGeheimem(_json(name));
        final a = _ausJson(j);
        expect(a.gegenproben, isNotEmpty);
        for (final feedback in [false, true]) {
          for (final muster in [false, true]) {
            final datei = erzeuger.erzeuge(
              _ausJson({
                ...j,
                'anzeige': {
                  ...(j['anzeige'] as Map).cast<String, Object?>(),
                  'feedback': feedback,
                  'musterloesung': muster,
                },
              }),
            );
            final zurueck = aufgabeAusElement(datei.html);
            final text = jsonEncode(zurueck.alsJson());
            for (final marke in [
              '$_geheim-aufgabe',
              '$_geheim-bm0',
              '$_geheim-anf',
              '$_geheim-beschriftung',
              '$_geheim-anzeige',
              '$_geheim-vorgabe',
              '$_geheim-muster',
              '$_geheim-gegenprobe',
              '$_geheim-gegenplan',
              'anlaufschutz',
            ]) {
              expect(text, contains(marke), reason: marke);
            }
            expect(zurueck.gegenproben, hasLength(a.gegenproben.length));
            expect(
              [for (final g in zurueck.gegenproben) g.name],
              [for (final g in a.gegenproben) g.name],
            );
            expect(zurueck.musterloesung, isNotNull);
            expect(
              zurueck.alsJson(),
              _ausJson({
                ...j,
                'anzeige': {
                  ...(j['anzeige'] as Map).cast<String, Object?>(),
                  'feedback': feedback,
                  'musterloesung': muster,
                },
              }).alsJson(),
            );
          }
        }
      });
    }

    test('Sonderzeichen überstehen den Weg, auch </script> und */', () {
      const sonder =
          'Mühle „Ü“ "q" \\ </script> <!-- <script src=x> & > */ /* '
          "// ' ]]> {@x@} \u2028";
      final j = _json('selbsthaltung')
        ..['titel'] = 'Titel $sonder'
        ..['aufgabentext'] = 'Text $sonder';
      ((j['betriebsmittel'] as List).first as Map)['text'] = 'Bm $sonder';
      ((j['anforderungen'] as List).first as Map)['text'] = 'Anf $sonder';
      final a = _mit(j, feedback: true);
      final datei = erzeuger.erzeuge(a);
      final erwartet = a.alsJson();
      expect(aufgabeAusElement(datei.html).alsJson(), erwartet);
      expect(aufgabeAusElement(_mitKopf(datei.html)).alsJson(), erwartet);
      expect(aufgabeAusElement(datei.html).titel, 'Titel $sonder');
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

    test('Datei ohne Block wird gemeldet', () {
      expect(
        () => aufgabeAusElement('<html><head></head><body></body></html>'),
        throwsA(isA<FormatFehler>()),
      );
      expect(
        () => aufgabeAusElement(
          '<script type="application/json" '
          'id="elektro-stromlaufplanaufgabe">{</script>',
        ),
        throwsA(isA<FormatFehler>()),
      );
      expect(
        () => aufgabeAusElement(
          '<script type="application/json" id="elektro-logikaufgabe">{}'
          '</script>',
        ),
        throwsA(isA<FormatFehler>()),
        reason: 'der Block einer Logikaufgabe ist keine Stromlaufplanaufgabe',
      );
    });
  });

  group('Aufbau der Datei', () {
    for (final name in _namen) {
      test('$name erfüllt die Regeln von moocp, mit und ohne Kopf', () {
        final a = _mit(_json(name), feedback: true, muster: true);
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
        expect(html, contains('<div id="plan-editor"></div>'));
        expect(
          html,
          contains(
            '<script type="application/json" id="elektro-stromlaufplanaufgabe">',
          ),
        );
        // Block, Engine-Block und Code, mehr nicht.
        expect(RegExp('<script').allMatches(html), hasLength(3));
      });
    }

    for (final feedback in [false, true]) {
      test('Prüfkern nur mit feedback=$feedback, Simulation immer', () {
        final html = erzeuger
            .erzeuge(_mit(_json('selbsthaltung'), feedback: feedback))
            .html;
        expect(html.contains('wurzel.PlanPruef'), feedback);
        expect(html.contains('wurzel.ElektroErkundung'), feedback);
        expect(html.contains('wurzel.PlanSim'), isTrue);
        expect(html.contains('window.PlanEditor.starte'), isTrue);
        // Der Erstellmodus gehört nicht in ein Element.
        expect(html.contains('PLAN_HILFE'), isFalse);
      });
    }

    test('Das Skript startet den Editor mit der Aufgabe aus dem Block', () {
      final code = _skript(erzeuger.erzeuge(_aufgabe('selbsthaltung')).html);
      expect(
        code,
        contains(
          "JSON.parse(document.getElementById('elektro-stromlaufplanaufgabe')"
          '.textContent)',
        ),
      );
      expect(code, contains("document.getElementById('plan-editor')"));
      expect(code, contains('{ fuellen: true }'));
      expect(code, isNot(contains('vollbild: true')));
      expect(code, startsWith("(function () {\n  'use strict';"));
      expect(code, endsWith('})();'));
    });

    test('Start und Rahmen je Schalterkombination', () {
      Map<String, String> je(bool export, bool vollbild) {
        final a = _mit(
          _json('selbsthaltung'),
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

    test('für die Aktivität Aufgabe: gibt ab, und nur dort', () {
      final a = _mit(_json('selbsthaltung'), feedback: true);
      final ohne = erzeuger.erzeuge(a);
      expect(gibtStandAb(ohne.html), isFalse);
      expect(ohne.html, isNot(contains('moocpSubmission')));
      expect(ohne.html, isNot(contains('le-abgabeband')));

      final mit = erzeuger.erzeuge(a, abgabe: true);
      expect(gibtStandAb(mit.html), isTrue);
      expect(elementFehler(mit.html), isEmpty);
      expect(mit.rahmen, ohne.rahmen);
      final code = _skript(mit.html);
      expect(
        code,
        contains('window.EditorTeile.abgabe.starte(window.PlanEditor, kasten,'),
      );
      expect(() => pruefeCode(code, 'Element'), returnsNormally);
      expect(code, isNot(matches(RegExp(r'\b(import|fetch)\b'))));
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      final r = engine.auswerten('new Function(${jsonEncode(code)}); 1');
      expect(r.istFehler, isFalse, reason: r.text);
      expect(
        () => erzeuger.erzeuge(
          _mit(_json('selbsthaltung'), export: true),
          abgabe: true,
        ),
        throwsA(isA<ElementFehler>()),
      );
    });

    test('das Skript ist ein übersetzbares JavaScript-Programm', () {
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      for (final name in _namen) {
        final a = _mit(_json(name), feedback: true, muster: true);
        final code = _skript(erzeuger.erzeuge(a).html);
        final r = engine.auswerten(
          '(function(){ new Function(${jsonEncode(code)}); return 1; })()',
        );
        expect(r.istFehler, isFalse, reason: r.text);
      }
    });

    test('Dateiname und Rahmen', () {
      final d = erzeuger.erzeuge(_aufgabe('selbsthaltung'));
      expect(d.dateiname, 'motorsteuerung-mit-selbsthaltung.html');
      expect(
        d.rahmen,
        '<iframe sandbox="allow-scripts" '
        'src="@@PLUGINFILE@@/motorsteuerung-mit-selbsthaltung.html" '
        'title="Motorsteuerung mit Selbsthaltung" '
        'class="w-100 border-0 ab-nicht-drucken" height="900">'
        '</iframe>',
      );
      expect(d.ausschnitt, '${d.rahmen}\n${d.papierfassung}');
    });

    test('unvollständige Aufgaben werden gemeldet', () {
      final ohneTitel = _json('selbsthaltung')..remove('titel');
      expect(
        () => erzeuger.erzeuge(_ausJson(ohneTitel)),
        throwsA(isA<FormatFehler>()),
      );
      final ohneMuster = {..._json('selbsthaltung')}..remove('musterloesung');
      expect(
        () => erzeuger.erzeuge(_mit(ohneMuster, muster: true)),
        throwsA(isA<FormatFehler>()),
      );
    });

    test('scheitert der Start, steht im Rahmen eine Meldung', () {
      final datei = erzeuger.erzeuge(_aufgabe('selbsthaltung'));
      final skripte = RegExp(r'<script[^>]*>\n([\s\S]*?)\n</script>')
          .allMatches(datei.html)
          .toList();
      final block = skripte.first[1]!;
      final code = skripte.last[1]!;
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      for (final teil in [
        blockUmgebung,
        'editorWirft = true;',
        'document.getElementById = function (id) { return id === "plan-editor" ? kasten : '
            '{ textContent: ${jsonEncode(block)} }; };',
        code,
      ]) {
        final r = engine.auswerten(teil);
        expect(r.istFehler, isFalse, reason: r.text);
      }
      final text = engine
          .auswerten(
            'kasten.children.map(function (k) { return k.textContent; }).join("|")',
          )
          .text;
      expect(text, contains('konnte nicht starten'));
      expect(text, contains('Technische Angabe: Stand nicht ladbar'));
    });

    test('Verbotenes im Code der Quellen ergibt keine Datei', () {
      final j = _json('selbsthaltung');
      final mitAdresse = PlanStackQuellen(
        kernGemeinsam: quellen.kernGemeinsam,
        sim: quellen.sim,
        pruef: quellen.pruef,
        editor: '${quellen.editor}\nvar a = "http://beispiel.de/x";',
        editorCss: quellen.editorCss,
        abnahmeMac: quellen.abnahmeMac,
      );
      expect(
        () => PlanElementErzeuger(mitAdresse).erzeuge(_ausJson(j)),
        throwsA(isA<ElementFehler>()),
      );
    });
  });

  group('Papierfassung im Element', () {
    for (final name in _namen) {
      test('$name: nie die Lösung, auch mit musterloesung=true', () {
        final a = _ausJson(
          _mitGeheimem({
            ..._json(name),
            'anzeige': {
              ...(_json(name)['anzeige'] as Map).cast<String, Object?>(),
              'musterloesung': true,
            },
          }),
        );
        final datei = erzeuger.erzeuge(a);
        final druck = [datei.papierfassung, ...datei.dateien.values].join('\n');
        expect(druck.contains(_geheim), isFalse);
        expect(druck.contains('musterloesung'), isFalse);
        expect(druck.contains('gegenproben'), isFalse);
        expect(druck.contains(_nurImMuster(a)), isFalse);
      });
    }
  });

  group('Mehrere Elemente auf einer Seite', () {
    test('zwei Pläne: Ausschnitte ohne gemeinsame Kennungen', () {
      final eins = erzeuger.erzeuge(_aufgabe('selbsthaltung'));
      final zwei = erzeuger.erzeuge(_aufgabe('wendeschuetz'));
      expect(eins.dateiname, isNot(zwei.dateiname));
      expect(
        eins.dateien.keys.toSet().intersection(zwei.dateien.keys.toSet()),
        isEmpty,
      );
      final ids = _ids('${eins.ausschnitt}\n${zwei.ausschnitt}');
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('der Code lässt nichts im globalen Raum, die Teile legen sie an', () {
      // Der Start steht in einer Funktion: Ein zweites Element in derselben
      // Seite überschriebe sonst die Aufgabe des ersten. Die Dateien selbst
      // legen nur ihre Namen an (PlanEditor …, EditorTeile), und
      // `EditorTeile.naechsteKennung` behält beim zweiten Laden seinen Zähler.
      final code = _skript(erzeuger.erzeuge(_aufgabe('selbsthaltung')).html);
      expect(code, startsWith("(function () {\n  'use strict';"));
      expect(code, endsWith('})();'));
      expect(
        _lies('web/gemeinsam/editor/grund.js'),
        contains('if (!EditorTeile.naechsteKennung)'),
      );
      // Jede Instanz nummeriert ihre Ids mit der Kennung der Seite.
      expect(code, contains('naechsteKennung()'));
    });

    test('ein Plan-Element und ein Logik-Element: eigene Kennungen', () async {
      final logikQuellen = await StackQuellen.ausWebOrdner();
      final logikAufgabe = Logikaufgabe.ausJsonText(
        _lies('test/logik/beispiele/hauptschalter/aufgabe.json'),
      );
      final logikDatei = logik.ElementErzeuger(logikQuellen)
          .erzeuge(logikAufgabe);
      final plan = erzeuger.erzeuge(_aufgabe('selbsthaltung'));
      final ids = _ids('${plan.ausschnitt}\n${logikDatei.ausschnitt}');
      expect(ids.toSet(), hasLength(ids.length));
      expect(plan.dateiname, isNot(logikDatei.dateiname));
      // Jede Datei hat ihre eigenen Kennungen für Block und Behälter.
      expect(plan.html, contains('id="elektro-stromlaufplanaufgabe"'));
      expect(plan.html, isNot(contains('elektro-logikaufgabe')));
      expect(logikDatei.html, isNot(contains('elektro-stromlaufplanaufgabe')));
      expect(plan.html, contains('id="plan-editor"'));
      expect(plan.html, isNot(contains('logo-editor')));
      // Jede Datei liest nur ihren Block.
      expect(
        () => aufgabeAusElement(logikDatei.html),
        throwsA(isA<FormatFehler>()),
      );
    });
  });

  group('Ausgabe', () {
    test('gleiche Aufgabe, gleiche Datei', () {
      final a = _mit(_json('wendeschuetz'), feedback: true);
      final eins = erzeuger.erzeuge(a);
      final zwei = erzeuger.erzeuge(a);
      expect(zwei.html, eins.html);
      expect(zwei.rahmen, eins.rahmen);
      expect(zwei.papierfassung, eins.papierfassung);
      expect(zwei.dateien, eins.dateien);
    });

    for (final name in _namen) {
      test('Vergleich mit der aufgezeichneten Datei: $name', () {
        final html = erzeuger.erzeuge(_aufgabe(name)).html;
        final datei = File(p.join(_vergleich, name, 'element.html'));
        if (Platform.environment['VERGLEICH_NEU'] == '1') {
          datei.createSync(recursive: true);
          datei.writeAsStringSync(html);
        }
        expect(html, _lies(datei.path));
      });
    }
  });
}
