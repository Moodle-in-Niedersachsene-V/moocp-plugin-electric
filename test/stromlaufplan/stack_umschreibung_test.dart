// STACK schreibt Eingaben der Lernenden um (Zeichenfolgen wie `$$`, `on…=`,
// `href=`); steht so etwas in der Auswertung in `ans3`, stimmt die Prüfsumme
// nicht mehr und die Abgabe bekommt keine Punkte. Hier läuft jede Auswertung,
// die der Prüfkern schreibt, durch eine Nachbildung dieser Regeln.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

/// Die Regeln, mit denen STACK Eingaben säubert (Nachbildung für den Test):
/// Ein Treffer heißt, dass STACK den Text ändern würde.
final _regeln = <String, RegExp>{
  'Formelzeichen': RegExp(r'\$\$'),
  'Ereignisattribut': RegExp(r'(on)([a-z]+\s*)(=)', caseSensitive: false),
  'href': RegExp(r'href\s*=', caseSensitive: false),
  'src': RegExp(r'src\s*=', caseSensitive: false),
  'LaTeX-Klammer': RegExp(r'\\[\[(]'),
  'Tag-Ende': RegExp(r'</|/>'),
  'Kommentar': RegExp(r'<!--|-->'),
  'Tags': RegExp(r'<\s*/?\s*(script|iframe|style|div)', caseSensitive: false),
};

const _feindlich =
    r'Kontakt = Q1 $$ x onload=1 onclick = 2 href = a src=b \[ \( </script> '
    r'<!-- --> <div> <iframe <style a & b "x"';

Map<String, Object?> _json(String name) => (jsonDecode(
  File('test/stromlaufplan/beispiele/$name/aufgabe.json').readAsStringSync(),
) as Map).cast<String, Object?>();

void main() {
  late JsStromlaufplanPruefkern kern;
  setUpAll(() async => kern = await JsStromlaufplanPruefkern.laden());
  tearDownAll(() => kern.freigeben());

  void pruefe(Stromlaufplanaufgabe aufgabe, List<Stromlaufplan> plaene) {
    for (final plan in plaene) {
      final text = kern
          .auswertung(aufgabe, plan, kennung: 11, schluessel: 22)
          .auswertung;
      for (final MapEntry(key: name, value: regel) in _regeln.entries) {
        expect(regel.hasMatch(text), isFalse, reason: '$name in: $text');
      }
    }
  }

  for (final name in [
    'selbsthaltung',
    'wendeschuetz',
    'stern-dreieck',
    'wendeschuetz-logo',
  ]) {
    test('$name: die Auswertung bleibt von den Regeln von STACK unberührt', () {
      final j = _json(name);
      j['anzeige'] = {'feedback': true};
      final aufgabe = Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'A'));
      pruefe(aufgabe, [
        aufgabe.musterloesung!,
        Stromlaufplan.leer,
        for (final g in aufgabe.gegenproben) g.schaltung,
      ]);
    });

    test(
      '$name: feindliche Texte der Aufgabe und der Lernenden bleiben heil',
      () {
        final j = _json(name);
        j['anzeige'] = {'feedback': true};
        for (final a in (j['anforderungen'] as List).cast<Map>()) {
          a['text'] = '${a['text']} $_feindlich';
        }
        for (final b in (j['betriebsmittel'] as List).cast<Map>()) {
          b['text'] = _feindlich;
        }
        final aufgabe = Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'A'));
        // Die Lernenden beschriften Bauteile mit dem Text und ersetzen eines.
        final plan = _json(name)['musterloesung'] as Map;
        final bauteile = (plan['bauteile'] as List).cast<Map>();
        for (final b in bauteile.where((b) => b['bmk'] != null)) {
          b['text'] = _feindlich;
        }
        bauteile.firstWhere((b) => b['bmk'] != null)['bmk'] = r'Q9=$$';
        final lernend = Stromlaufplan.ausJson(
          JsonObjekt.von(plan.cast<String, Object?>(), 'P'),
        );
        pruefe(aufgabe, [aufgabe.musterloesung!, Stromlaufplan.leer, lernend]);
      },
    );
  }
}
