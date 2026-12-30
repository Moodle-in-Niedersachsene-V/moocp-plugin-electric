// Die zwei Zahlen an der Aufgabe (`core/engine/`): Lesen und Schreiben beider
// Formen, der Stand einer neu erzeugten Aufgabe und was die Erzeuger und die
// Ablage des Elements damit tun. Kein Maxima nötig.
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/mcp/arbeitsordner.dart';
import 'package:elektro/core/mcp/element_ablegen.dart';
import 'package:elektro/features/logik/data/element_datei.dart' as logik;
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart' as logik_frage;
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart'
    as plan;
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart'
    as plan_frage;
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _version = '2026101500';

/// Eine Liste, deren neueste Engine Lösungen erst ab Engine 3 öffnet.
const _liste = [
  ...engineListe,
  EngineEintrag(
    nummer: 3,
    aufgabendatenUnvertraeglich: false,
    oeffnetLoesungenAb: 3,
    neuLogik: 'x',
  ),
];

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

void main() {
  test('die Liste beginnt mit dem Schritt von 0 auf 1', () {
    final e = engineListe.first;
    expect(e.nummer, 1);
    expect(e.aufgabendatenUnvertraeglich, isFalse);
    expect(e.oeffnetLoesungenAb, 0);
    expect(e.neuLogik, e.neuStromlaufplan);
    expect(e.neuLogik, startsWith('Die Aufgabe trägt jetzt die Nummer'));
  });

  test('Engine 2 verpackt den Code und nimmt Aufgaben und Lösungen von allen '
      'davor', () {
    final e = engineListe.last;
    expect(e.nummer, 2);
    expect(e.aufgabendatenUnvertraeglich, isFalse);
    expect(e.oeffnetLoesungenAb, 0);
    expect(e.neuLogik, contains('Frageformular'));
    expect(e.neuStromlaufplan, e.neuLogik);
    expect(aktuelleEngine, 2);
  });

  group('Lesen', () {
    test('Fragenvariablen: beide Zeilen, fehlende zählen 0', () {
      expect(
        EngineStand.ausFragenvariablen(
          'lk_muster: [1];\nlk_engine: 3;\r\nlk_abgaben_ab: 2;',
        ),
        const EngineStand(3, 2),
      );
      expect(
        EngineStand.ausFragenvariablen('lk_muster: [1];'),
        EngineStand.ohneNummer,
      );
    });

    test('Element: der Block, fehlend zählt 0', () {
      const stand = EngineStand(4, 1);
      expect(EngineStand.ausElement('<body>${stand.elementBlock}'), stand);
      expect(EngineStand.ausElement('<body></body>'), EngineStand.ohneNummer);
    });

    test('unsinnige Zahlen werfen, statt als fehlend zu gelten', () {
      for (final wert in ['-1', 'x', '99999999999999999999', '1.5', '']) {
        expect(
          () => EngineStand.ausFragenvariablen('lk_engine: $wert;'),
          throwsA(isA<FormatFehler>()),
          reason: wert,
        );
      }
      expect(
        () => EngineStand.ausFragenvariablen('lk_engine: 1;\nlk_engine: 1;'),
        throwsA(isA<FormatFehler>()),
      );
      for (final block in [
        '{"engine":-1}',
        '{"engine":"x"}',
        '{"abgaben_ab":99999999999999999999}',
        '[1]',
        '{',
      ]) {
        expect(
          () => EngineStand.ausElement(
            '<script type="application/json" id="elektro-engine">$block</script>',
          ),
          throwsA(isA<FormatFehler>()),
          reason: block,
        );
      }
    });
  });

  group('Stand einer neu erzeugten Aufgabe', () {
    test('ohne Vorgänger beide aktuell, mit Vorgänger bleibt abgaben_ab', () {
      expect(neuerEngineStand(null), const EngineStand(2, 2));
      expect(neuerEngineStand(EngineStand.ohneNummer), const EngineStand(2, 0));
    });

    test('öffnet die neueste Engine die alten Lösungen nicht, beginnt '
        'abgaben_ab neu', () {
      expect(
        neuerEngineStand(const EngineStand(1, 1), liste: _liste),
        const EngineStand(3, 3),
      );
    });

    test('nicht lesbare Zahlen des Vorgängers gelten als keine', () {
      expect(
        vorgaengerStand(() => EngineStand.ausFragenvariablen('lk_engine: x;')),
        EngineStand.ohneNummer,
      );
    });
  });

  group('Erzeuger', () {
    late Logikaufgabe aufgabe;
    late Stromlaufplanaufgabe planAufgabe;
    late logik.ElementErzeuger element;
    late plan.PlanElementErzeuger planElement;
    late JsPruefkern kern;
    late JsStromlaufplanPruefkern planKern;
    late logik_frage.StackQuellen quellen;
    late plan_frage.PlanStackQuellen planQuellen;

    setUpAll(() async {
      aufgabe = Logikaufgabe.ausJsonText(
        _lies('test/engine/beispiele/logik.json'),
      );
      planAufgabe = Stromlaufplanaufgabe.ausJsonText(
        _lies('test/engine/beispiele/stromlaufplan.json'),
      );
      quellen = await logik_frage.StackQuellen.ausWebOrdner();
      planQuellen = await plan_frage.PlanStackQuellen.ausWebOrdner();
      element = logik.ElementErzeuger(quellen);
      planElement = plan.PlanElementErzeuger(planQuellen);
      kern = await JsPruefkern.laden();
      planKern = await JsStromlaufplanPruefkern.laden();
    });
    tearDownAll(() {
      kern.freigeben();
      planKern.freigeben();
    });

    test('neue Frage und neues Element tragen 2 und 2, die Aufgabe bleibt '
        'ohne Zahlen', () {
      final frage = logik_frage.StackFrageErzeuger(
        kern,
        quellen,
        zufall: Random(7),
      ).erzeuge(aufgabe);
      final planStackFrage = plan_frage.PlanStackFrageErzeuger(
        planKern,
        planQuellen,
        zufall: Random(7),
      ).erzeuge(planAufgabe);
      for (final f in [frage, planStackFrage]) {
        expect(f.variablen, endsWith('\nlk_engine: 2;\nlk_abgaben_ab: 2;'));
        expect(
          f.alsXml(_version),
          contains('lk_engine: 2;\nlk_abgaben_ab: 2;</text>'),
        );
      }
      for (final e in [
        element.erzeuge(aufgabe),
        planElement.erzeuge(planAufgabe),
      ]) {
        expect(EngineStand.ausElement(e.html), const EngineStand(2, 2));
      }
      expect(aufgabe.alsJson().keys, isNot(contains('engine')));
    });

    test('dieselbe Aufgabe mit und ohne Zahlen', () {
      final frage = logik_frage.StackFrageErzeuger(
        kern,
        quellen,
        zufall: Random(7),
      ).erzeuge(aufgabe);
      final ohne = frage.variablen.replaceAll(
        '\nlk_engine: 2;\nlk_abgaben_ab: 2;',
        '',
      );
      for (final variablen in [frage.variablen, ohne]) {
        expect(
          logik_frage.aufgabeAusFragenvariablen(variablen).alsJson(),
          aufgabe.alsJson(),
        );
        expect(
          logik_frage.frageDatenAusFragenvariablen(variablen).aufgabe.alsJson(),
          aufgabe.alsJson(),
        );
      }
      final html = element.erzeuge(aufgabe).html;
      for (final datei in [
        html,
        html.replaceFirst('${const EngineStand(2, 2).elementBlock}\n', ''),
      ]) {
        expect(logik.aufgabeAusElement(datei).alsJson(), aufgabe.alsJson());
      }
    });

    test('das neue Element führt den Stand des bisherigen weiter und warnt, '
        'wenn Abgaben verloren gehen können', () async {
      final tmp = Directory.systemTemp.createTempSync('elektro-engine-');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final arbeitsordner = Arbeitsordner.ausUnterordner(
        p.join(tmp.path, 'plugin-elektro'),
      );
      final seite = p.join(tmp.path, 'seite');
      final dateien = Directory(p.join(seite, 'dateien'))
        ..createSync(recursive: true);
      final neu = element.erzeuge(aufgabe);
      File(p.join(dateien.path, neu.dateiname)).writeAsStringSync(
        neu.html.replaceFirst('${const EngineStand(2, 2).elementBlock}\n', ''),
      );

      ({EngineStand stand, bool abgabenGefaehrdet}) waehle(
        List<EngineEintrag> liste,
      ) => waehleEngineStand(
        ordner: seite,
        dateiname: neu.dateiname,
        bisherigerName: null,
        liste: liste,
      );
      expect(waehle(engineListe), (
        stand: const EngineStand(2, 0),
        abgabenGefaehrdet: false,
      ));
      final mitListe = waehle(_liste);
      expect(mitListe, (
        stand: const EngineStand(3, 3),
        abgabenGefaehrdet: true,
      ));

      Future<String> antwort({required bool abgabe}) async {
        final muster = Logikaufgabe.ausJson(
          JsonObjekt.von({
            ...aufgabe.alsJson(),
            'anzeige': {
              'feedback': true,
              'musterloesung': false,
              'export': false,
            },
          }, 'Aufgabe'),
        );
        final a = await legeElementAb(
          arbeitsordner: arbeitsordner,
          ordnerArgument: seite,
          sitzungsOrdner: null,
          titel: aufgabe.titel!,
          erzeuge: (_) => element.erzeuge(
            muster,
            abgabe: abgabe,
            engineStand: mitListe.stand,
          ),
          zwischenablage: true,
          abgabenGefaehrdet: () => mitListe.abgabenGefaehrdet,
          lesbarHinweis: null,
        );
        return a.text;
      }

      expect(await antwort(abgabe: true), contains(warnungAbgaben));
      expect(await antwort(abgabe: false), isNot(contains(warnungAbgaben)));
    });
  });
}
