// Der Fingerabdruck der Engine (ADR 0031): eine Prüfsumme über alles, was das
// Plugin nach Moodle bringt. Er entsteht aus den Quellen, die Frage und Element
// einbetten, und aus den fertigen Ausgaben für die eingefrorenen Aufgaben unter
// `test/engine/beispiele/`, damit auch Vorlagen in Dart, CSS und Papierfassung
// zählen.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';

import '../support/block_code.dart';

/// Ein benannter Teil dessen, was gehasht wird.
typedef Teil = (String name, String inhalt);

const _version = '2026101500';

/// Die Anzeige-Schalter der Varianten. Abgeben geht nicht zusammen mit
/// Herunterladen und Vollbild, deshalb steht es in einer eigenen Variante.
const _an = {
  'feedback': true,
  'musterloesung': true,
  'export': true,
  'zwischenablage': true,
  'vollbild': true,
};
const _abgeben = {
  'feedback': true,
  'musterloesung': true,
  'export': false,
  'zwischenablage': true,
  'vollbild': false,
};
const _aus = {
  'feedback': false,
  'musterloesung': false,
  'export': false,
  'zwischenablage': false,
  'vollbild': false,
};

/// SHA-256 über die [teile] in ihrer Reihenfolge: je Teil Name, Länge und
/// Inhalt in UTF-8, mit LF als Zeilenende.
String fingerabdruck(List<Teil> teile) {
  final bytes = <int>[];
  for (final (name, inhalt) in teile) {
    final text = utf8.encode(inhalt.replaceAll('\r\n', '\n'));
    bytes
      ..addAll(utf8.encode('$name\n${text.length}\n'))
      ..addAll(text);
  }
  return sha256.convert(bytes).toString();
}

/// Die Quellen, die nach Moodle gehen, ohne Kommentare und Einzug: ein
/// geänderter Kommentar ändert die Engine nicht. Die Maxima-Kerne, die nie nach
/// Moodle gehen, fehlen.
List<Teil> quellTeile(StackQuellen q, PlanStackQuellen p) => [
  for (final (name, inhalt) in [
    ('logik.logoSim', q.logoSim),
    ('logik.logoPruef', q.logoPruef),
    ('logik.hilfe', q.hilfe),
    ('logik.editor', q.editor),
    ('logik.editorMitAbgabe', q.editorMitAbgabe),
    ('logik.editorCss', q.editorCss),
    ('logik.abgabeCss', q.abgabeCss),
    ('logik.zeitSim', q.zeitSim),
    ('logik.zeitPruef', q.zeitPruef),
    ('logik.zeitEditor', q.zeitEditor),
    ('logik.zeitEditorMitAbgabe', q.zeitEditorMitAbgabe),
    ('logik.zeitEditorCss', q.zeitEditorCss),
    ('plan.kernGemeinsam', p.kernGemeinsam),
    ('plan.sim', p.sim),
    ('plan.logoKern', p.logoKern),
    ('plan.pruef', p.pruef),
    ('plan.kalender', p.kalender),
    ('plan.zeitablauf', p.zeitablauf),
    ('plan.logoZeitKern', p.logoZeitKern),
    ('plan.logoZeitEditor', p.logoZeitEditor),
    ('plan.editor', p.editor),
    ('plan.editorMitAbgabe', p.editorMitAbgabe),
    ('plan.editorOhneKalender', p.editorOhneKalender),
    ('plan.editorMitAbgabeOhneKalender', p.editorMitAbgabeOhneKalender),
    ('plan.editorCss', p.editorCss),
    ('plan.abgabeCss', p.abgabeCss),
    ('plan.logoEditor', p.logoEditor),
    ('plan.logoEditorLesen', p.logoEditorLesen),
    ('plan.logoCss', p.logoCss),
  ])
    (name, ohneKommentareUndEinzug(inhalt)),
  ('logik.abnahmeMaxima', q.abnahmeMaxima),
  ('plan.abnahmeMaxima', p.abnahmeMaxima),
];

Map<String, Object?> _beispiel(String name, Map<String, bool> anzeige) => {
  ...(jsonDecode(
    File('test/engine/beispiele/$name.json')
        .readAsStringSync()
        .replaceAll('\r\n', '\n'),
  ) as Map).cast<String, Object?>(),
  'anzeige': anzeige,
};

/// Die Nutzlast der Blöcke zählt ausgepackt: Eine andere Fassung von zlib im SDK
/// packt denselben Code eventuell in andere Bytes, und das ist keine neue
/// Engine. Der Start um sie zählt, wie er ist.
List<Teil> _frageTeile(String name, StackFrage frage) => [
  ('$name.xml', mitLesbarerNutzlast(frage.alsXml(_version))),
];

List<Teil> _elementTeile(String name, ElementDatei element) => [
  ('$name.html', element.html),
  ('$name.ausschnitt', element.ausschnitt),
  for (final datei in element.dateien.keys.toList()..sort())
    ('$name.$datei', element.dateien[datei]!),
];

/// Frage und Element jeder Beispielaufgabe in den Varianten der Schalter.
List<Teil> ausgabeTeile(
  StackQuellen quellen,
  PlanStackQuellen planQuellen,
  JsPruefkern kern,
  JsStromlaufplanPruefkern planKern,
) {
  final teile = <Teil>[];
  for (final name in ['logik', 'logik-zeit']) {
    Logikaufgabe aufgabe(Map<String, bool> anzeige) =>
        Logikaufgabe.ausJson(JsonObjekt.von(_beispiel(name, anzeige), name));
    for (final (variante, anzeige) in [('an', _an), ('aus', _aus)]) {
      teile.addAll(
        _frageTeile(
          '$name.frage-$variante',
          StackFrageErzeuger(
            kern,
            quellen,
            zufall: Random(7),
          ).erzeuge(aufgabe(anzeige)),
        ),
      );
    }
    for (final (variante, anzeige, abgabe) in [
      ('an', _an, false),
      ('abgeben', _abgeben, true),
      ('aus', _aus, false),
    ]) {
      teile.addAll(
        _elementTeile(
          '$name.element-$variante',
          ElementErzeuger(quellen).erzeuge(aufgabe(anzeige), abgabe: abgabe),
        ),
      );
    }
  }
  for (final name in [
    'stromlaufplan',
    'stromlaufplan-logo',
    'stromlaufplan-zeit',
  ]) {
    Stromlaufplanaufgabe aufgabe(Map<String, bool> anzeige) =>
        Stromlaufplanaufgabe.ausJson(
          JsonObjekt.von(_beispiel(name, anzeige), name),
        );
    for (final (variante, anzeige) in [('an', _an), ('aus', _aus)]) {
      teile.addAll(
        _frageTeile(
          '$name.frage-$variante',
          PlanStackFrageErzeuger(
            planKern,
            planQuellen,
            zufall: Random(7),
          ).erzeuge(aufgabe(anzeige)),
        ),
      );
    }
    for (final (variante, anzeige, abgabe) in [
      ('an', _an, false),
      ('abgeben', _abgeben, true),
      ('aus', _aus, false),
    ]) {
      teile.addAll(
        _elementTeile(
          '$name.element-$variante',
          PlanElementErzeuger(planQuellen)
              .erzeuge(aufgabe(anzeige), abgabe: abgabe),
        ),
      );
    }
  }
  return teile;
}

/// Der Eintrag einer Engine in `fingerabdruecke.json`.
typedef Eintrag = ({int engine, String sha256, bool freigegeben});

const fingerabdruckDatei = 'test/engine/fingerabdruecke.json';

List<Eintrag> leseFingerabdruecke() => [
  for (final e
      in jsonDecode(File(fingerabdruckDatei).readAsStringSync()) as List)
    (
      engine: (e as Map)['engine'] as int,
      sha256: e['sha256'] as String,
      freigegeben: e['freigegeben'] as bool,
    ),
];

/// Was zu tun ist, wenn der Fingerabdruck [neu] nicht zum [eintrag] der
/// aktuellen Engine passt.
String abweichung(Eintrag eintrag, String neu) =>
    'Die Engine ${eintrag.engine} bringt etwas anderes nach Moodle als beim '
    'Eintrag in $fingerabdruckDatei. Neuer Fingerabdruck: $neu\n'
    '${eintrag.freigegeben ? 'Die Engine ${eintrag.engine} ist freigegeben, ihr Wert steht fest. Neue Nummer: Eintrag in der Engine-Liste und in $fingerabdruckDatei, Musterlösungen unter test/engine/loesungen/<nummer>/ und den Entwickler nach der Unterstützung alter Nummern fragen (README, „Engine-Nummer“).' : 'Die Engine ${eintrag.engine} ist noch in keinem Release: den neuen Wert bei ihr eintragen, die Nummer bleibt.'}';
