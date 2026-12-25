// Was nur der Erstellmodus braucht (erstellen.js, aufgabenkopf.js und ihre
// Stile), steckt weder in STACK-Frage noch Element beider Aufgabenarten; die
// Seite des Erstellmodus lädt es. Ein Editor ohne diese Dateien lehnt den
// Erstellmodus laut ab.
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/web/gemeinsame_quellen.dart';
import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart'
    show PlanElementErzeuger;
import 'package:elektro/features/stromlaufplan/data/plan_quellen.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_kern_zugriff.dart';

/// Woran man den Code und die Stile des Erstellmodus erkennt.
const _zeichen = [
  'class ErstellModell',
  'class ProbeModell',
  'class Entwurf ',
  'uebernimmKiEntwurf',
  'global.PlanAufgabenkopf = ',
  'global.PlanErstellen = ',
  'LogoEditor.erstellen = ',
  '.le-erstellkopf',
  '.le-ek-',
  '.seite-kopf',
  '.sp-erstellkopf',
  '.sp-ek-',
  'PLAN_HILFE',
];

String _lies(String unter) => File('web/$unter').readAsStringSync();

Stromlaufplanaufgabe _plan(Map<String, Object?> j) =>
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

void main() {
  late List<(String, String)> eingebettet;

  setUpAll(() async {
    final logikKern = await JsPruefkern.laden();
    final planKern = await JsStromlaufplanPruefkern.laden();
    addTearDown(logikKern.freigeben);
    addTearDown(planKern.freigeben);
    final logikQuellen = await StackQuellen.ausWebOrdner();
    final planQuellen = await PlanStackQuellen.ausWebOrdner();
    final logik = Logikaufgabe.ausJsonText(
      File('test/logik/beispiele/muehle-band/aufgabe.json').readAsStringSync(),
    );
    final beispiel = beispielAufgabe('wendeschuetz');
    final mitLogo = _plan({
      ...mitK1(beispiel),
      'musterloesung': wendeschuetzMitLogo(verdrahtet: true),
      'gegenproben': <Object?>[],
    });
    eingebettet = [
      (
        'Logikfrage',
        StackFrageErzeuger(
          logikKern,
          logikQuellen,
          zufall: Random(7),
        ).erzeuge(logik).alsXml('1'),
      ),
      ('Logik-Element', ElementErzeuger(logikQuellen).erzeuge(logik).html),
      (
        'Plan-Frage mit LOGO!',
        PlanStackFrageErzeuger(
          planKern,
          planQuellen,
          zufall: Random(7),
        ).erzeuge(mitLogo).alsXml('1'),
      ),
      (
        'Plan-Element ohne LOGO!',
        PlanElementErzeuger(planQuellen).erzeuge(_plan(beispiel)).html,
      ),
      (
        'Plan-Element mit LOGO!',
        PlanElementErzeuger(planQuellen).erzeuge(mitLogo).html,
      ),
    ];
  });

  test('Frage und Element tragen nichts vom Erstellmodus', () {
    for (final (name, text) in eingebettet) {
      for (final z in _zeichen) {
        expect(text.contains(z), isFalse, reason: '$name: $z');
      }
    }
  });

  test('die Seiten des Erstellmodus laden alles davon', () {
    final dateien = [
      logikErstellDatei,
      logikErstellStil,
      ...planErstellDateien,
      planErstellStil,
      seitenStil,
    ].map(_lies).join('\n');
    for (final z in _zeichen) {
      expect(dateien.contains(z), isTrue, reason: z);
    }
    for (final (seite, braucht) in [
      ('logik/editor/erstellen.html', ['erstellen.js"', 'erstellen.css"']),
      (
        'stromlaufplan/editor/erstellen.html',
        ['erstellen.js"', 'erstellen.css"', 'aufgabenkopf.js"'],
      ),
    ]) {
      final html = _lies(seite);
      for (final b in braucht) {
        expect(html.contains(b), isTrue, reason: '$seite: $b');
      }
    }
  });

  test('ohne die Dateien lehnt der Editor den Erstellmodus laut ab', () async {
    final logikQuellen = await StackQuellen.ausWebOrdner();
    final planQuellen = await PlanStackQuellen.ausWebOrdner();
    for (final (editor, code) in [
      ('LogoEditor', '${logikQuellen.logoSim}\n${logikQuellen.editor}'),
      ('PlanEditor', '${planQuellen.sim}\n${planQuellen.editor}'),
    ]) {
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      final r = engine.auswerten(
        '$code\n;var m; try { $editor.starte(null, {}, { modus: "erstellen" }); '
        'm = "gestartet"; } catch (f) { m = f.message; } m',
      );
      expect(r.istFehler, isFalse, reason: r.text);
      expect(r.text, contains('editor/erstellen.js'), reason: editor);
    }
  });
}
