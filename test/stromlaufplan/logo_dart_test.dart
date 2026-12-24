// Die LOGO! 230RCE auf der Dart-Seite: was STACK-Frage und Element nur bei einer Aufgabe mit LOGO! tragen, wie Änderung,
// Aufbauvergleich und Aufgabenprüfung ihr Programm lesen und dass die Abnahme einen Plan mit LOGO! nachrechnet. Die
// Rechnung des Kerns selbst prüft logo_test.dart.
import 'dart:convert';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_abnahme.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_aenderung.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_aufbauvergleich.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bewertung.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_frage_daten.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_kern_zugriff.dart';

/// Die Selbsthaltung des Beispiels mit der LOGO! als Musterlösung; [weitere]
/// überschreibt Felder der Aufgabe.
Stromlaufplanaufgabe _aufgabe([Map<String, Object?> weitere = const {}]) =>
    Stromlaufplanaufgabe.ausJson(
      JsonObjekt.von({
        ...mitK1(beispielAufgabe('selbsthaltung')),
        'musterloesung': selbsthaltungMitLogo(),
        'gegenproben': <Object?>[],
        ...weitere,
      }, 'Aufgabe'),
    );

Stromlaufplanaufgabe _ohneLogo() => Stromlaufplanaufgabe.ausJson(
  JsonObjekt.von(beispielAufgabe('selbsthaltung'), 'Aufgabe'),
);

Stromlaufplan _plan(Map<String, Object?> j) =>
    Stromlaufplan.ausJson(JsonObjekt.von(j, 'Plan'));

/// Das Programm der Selbsthaltung, alle Bausteine um [versatz] verschoben.
List<Map<String, Object?>> _verschoben(int versatz) => [
  for (final (i, b) in selbsthaltungsProgramm().indexed)
    {...b, 'x': versatz + 100 * i, 'y': versatz},
];

/// Ein anderes Programm: ohne Selbsthaltung.
final _tippbetrieb = [
  baustein('B2', 'AND', ['I1', 'I2']),
  baustein('Q1', 'Q', ['B2']),
];

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanStackQuellen quellen;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    quellen = await PlanStackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  group('enthaeltLogo', () {
    test('Vorgabe, Musterlösung oder Gegenprobe genügt', () {
      final logo = selbsthaltungMitLogo();
      expect(_ohneLogo().enthaeltLogo, isFalse);
      expect(_aufgabe().enthaeltLogo, isTrue);
      for (final feld in ['ausgangsstellung', 'musterloesung']) {
        final a = _aufgabe({'musterloesung': null, feld: logo});
        expect(a.enthaeltLogo, isTrue, reason: feld);
      }
      final a = _aufgabe({
        'musterloesung': null,
        'gegenproben': [
          {'name': 'g', 'schaltung': logo},
        ],
      });
      expect(a.enthaeltLogo, isTrue);
    });
  });

  group('STACK-Frage und Element', () {
    StackFrage frage(Stromlaufplanaufgabe a) =>
        PlanStackFrageErzeuger(kern, quellen, zufall: Random(7)).erzeuge(a);

    test('ohne LOGO! tragen sie nichts von ihr', () {
      final f = frage(_ohneLogo());
      final element = PlanElementErzeuger(quellen).erzeuge(_ohneLogo()).html;
      for (final block in [f.fragetext, f.allgemeinesFeedback, element]) {
        expect(block, isNot(contains('LogoSim')));
        expect(block, isNot(contains('LogoEditor')));
      }
    });

    test('mit LOGO! tragen beide Blöcke Kern und Editor', () {
      final f = frage(_aufgabe());
      for (final block in [f.fragetext, f.allgemeinesFeedback]) {
        expect(block, contains('LogoSim'));
        expect(block, contains('LogoEditor'));
      }
    });

    for (final feedback in [true, false]) {
      test('Element mit LOGO!, feedback=$feedback, besteht die Regeln', () {
        final a = _aufgabe({
          'anzeige': {
            'feedback': feedback,
            'musterloesung': false,
            'export': false,
          },
        });
        final html = PlanElementErzeuger(quellen).erzeuge(a).html;
        expect(html, contains('LogoSim'));
        expect(html, contains('LogoEditor'));
        expect(elementFehler(html), isEmpty);
      });
    }

    test('die Blöcke sind übersetzbar', () {
      final a = _aufgabe();
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      for (final code in [
        planEditorCode(quellen, a, kennung: 1, schluessel: 2),
        planMusterCode(quellen, a),
      ]) {
        final r = engine.auswerten(
          '(function(){ new Function(${jsonEncode(code)}); return 1; })()',
        );
        expect(r.istFehler, isFalse, reason: r.text);
      }
    });

    test('die eingebetteten Dateien laden in dieser Reihenfolge', () {
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      final r = engine.auswerten(
        [
          quellen.kernGemeinsam,
          quellen.sim,
          quellen.logoKern,
          quellen.editor,
          quellen.logoEditor,
          'typeof LogoEditor + typeof PlanLogo',
        ].join('\n;\n'),
      );
      expect(r.istFehler, isFalse, reason: r.text);
      expect(r.text, 'objectobject');
    });
  });

  group('Änderung einordnen', () {
    Stromlaufplanaufgabe mit(List<Map<String, Object?>> programm) =>
        _aufgabe({'musterloesung': selbsthaltungMitLogo(programm)});

    test('ein verschobener Baustein ist nur Form', () {
      expect(
        ordnePlanAenderungEin(
          kern,
          mit(_verschoben(10)),
          mit(_verschoben(300)),
        ),
        isA<PlanNurForm>(),
      );
    });

    test('ein geändertes Programm ändert die Schaltung', () {
      expect(
        ordnePlanAenderungEin(kern, mit(_verschoben(10)), mit(_tippbetrieb)),
        isA<PlanSchaltungGeaendert>().having(
          (a) => a.musterloesungGeaendert,
          'musterloesungGeaendert',
          isTrue,
        ),
      );
    });
  });

  group('Aufbauvergleich', () {
    PlanAufbauvergleich vergleiche(
      List<Map<String, Object?>> a,
      List<Map<String, Object?>> b,
    ) => vergleichePlanAufbau(
      kern,
      _plan(selbsthaltungMitLogo(a)),
      _plan(selbsthaltungMitLogo(b)),
    );

    test('die Lage der Bausteine zählt nicht', () {
      expect(
        vergleiche(_verschoben(10), _verschoben(300)),
        isA<PlanAufbauGleich>(),
      );
    });

    test('ein anderes Programm ist verschieden, die Verdrahtung gleich', () {
      final v = vergleiche(_tippbetrieb, selbsthaltungsProgramm());
      expect(v, isA<PlanAufbauVerschieden>());
      final verschieden = v as PlanAufbauVerschieden;
      expect(verschieden.anderesProgramm.map((s) => s.kennzeichen), ['K1']);
      expect(verschieden.unterschiede, ['Anderes Programm: K1 (logo).']);
      expect(
        verschieden.verbindungen,
        isA<PlanVerbindungenVerglichen>()
            .having((x) => x.nurImPlan, 'nurImPlan', isEmpty)
            .having((x) => x.nurImBezug, 'nurImBezug', isEmpty),
      );
    });

    test('eine LOGO!, die nur eine Seite hat, ist kein anderes Programm', () {
      final v = vergleichePlanAufbau(
        kern,
        _plan(selbsthaltungMitLogo()),
        _ohneLogo().musterloesung!,
      ) as PlanAufbauVerschieden;
      expect(v.anderesProgramm, isEmpty);
    });
  });

  group('Aufgabenprüfung', () {
    const leer = 'Musterlösung mit leerem Programm';

    test('die Teillösungen nennen nur fehlende Hauptsymbole', () {
      final teile = PlanBewertung(kern).teilloesungen(_aufgabe());
      expect(teile, isNotEmpty);
      expect(teile.map((t) => t.kennzeichen), isNot(contains('K1')));
    });

    test('bewertet die Aufgabe das Programm, ist es keine Tatsache', () {
      final tatsachen = PlanBewertung(kern).tatsachen(_aufgabe());
      expect(tatsachen.where((t) => t.startsWith(leer)), isEmpty);
    });

    test(
      'volle Punkte mit leerem Programm sind eine Tatsache, kein Fehler',
      () {
        // Die Anforderung liest nur den Taster: Sie ist auch ohne Programm erfüllt.
        final a = _aufgabe({
          'anforderungen': [
            {'id': 'a', 'art': 'erreichbar', 'ausdruck': 'S1', 'punkte': 1},
          ],
        });
        final tatsachen = PlanBewertung(kern).tatsachen(a);
        expect(
          tatsachen.where((t) => t.startsWith('$leer (K1)')),
          hasLength(1),
        );
        expect(
          PlanBewertung(kern).pruefeAufgabe(a).where((m) => m.contains(leer)),
          isEmpty,
        );
      },
    );
  });

  group('Abnahme', () {
    test('rechnet eine Antwort mit LOGO! nach', () {
      final a = _aufgabe();
      final daten = FrageDaten(
        aufgabe: a,
        schluessel: 1234,
        kennung: 5678,
        hoechst: a.anforderungen.fold(0, (s, x) => s + x.punkte),
      );
      final plan = a.musterloesung!;
      final antwort = kern.auswertung(
        a,
        plan,
        kennung: daten.kennung,
        schluessel: daten.schluessel,
      );
      final abnahme = rechneAbnahmeNach(
        kern,
        daten,
        ans1: antwort.antwort,
        ans2: jsonEncode(plan.alsJson()),
        ans3: antwort.auswertung,
      ) as AbnahmeGerechnet;
      expect(abnahme.antwortPasst, isTrue);
      expect(abnahme.bestaetigt, isTrue);
      expect(abnahme.bericht.punkte, daten.hoechst);
    });
  });
}
