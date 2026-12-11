// Die Frage, die `StackFrageErzeuger` baut, gegen die Vergleichsdaten
// (`test/logik/vergleich/<beispiel>/aufgabe.stack.xml`, erzeugt vom Generator
// des Baukastens): Mit der Fassung des Editors, die damals galt
// (`vergleich/editor-alt.js` und `editor-alt.css`), muss die XML bis auf die gewollten Änderungen
// zeichengleich sein. Dazu die Regeln, was der Fragetext Lernenden zeigt, und
// der Hin- und Rückweg der Ablage. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/data/stack_vorlagen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiele = 'test/logik/beispiele';
const _vergleich = 'test/logik/vergleich';
const _version = '2026101500';

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

String _xml(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

/// Der Block mit den gebundenen Eingaben im Fragetext einer XML.
final _editorBlock = RegExp(
  r'\[\[jsxgraph input-ref-ans1[\s\S]*?\[\[/jsxgraph\]\]',
);

List<Gegenprobe> _gegenproben(String name) {
  final dateien =
      Directory(p.join(_beispiele, name, 'loesungen'))
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final d in dateien)
      Gegenprobe(
        p.basenameWithoutExtension(d.path),
        Schaltung.ausJsonText(_lies(d.path)),
      ),
  ];
}

Logikaufgabe _aufgabe(String name) =>
    Logikaufgabe.ausJsonText(_lies(p.join(_beispiele, name, 'aufgabe.json')));

/// Die Aufgabe mit den Lösungen aus `loesungen/` als Gegenproben.
Logikaufgabe _aufgabeMitGegenproben(String name) {
  final j = _aufgabe(name).alsJson();
  j['gegenproben'] = [for (final g in _gegenproben(name)) g.alsJson()];
  return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

/// Die Aufgabe mit anderen Schaltern; der Rest bleibt.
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

void main() {
  late JsPruefkern kern;
  late StackQuellen quellen;
  late StackQuellen altQuellen;
  late StackFrageErzeuger erzeuger;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    quellen = await StackQuellen.ausWebOrdner();
    altQuellen = StackQuellen(
      logoSim: quellen.logoSim,
      logoPruef: quellen.logoPruef,
      hilfe: quellen.hilfe,
      editor: _lies(p.join(_vergleich, 'editor-alt.js')),
      editorCss: _lies(p.join(_vergleich, 'editor-alt.css')),
      kernMac: quellen.kernMac,
    );
    erzeuger = StackFrageErzeuger(kern, quellen);
  });
  tearDownAll(() => kern.freigeben());

  group('Vergleich mit den Vergleichsdaten', () {
    for (final name in ['muehle-band', 'hauptschalter']) {
      test(name, () {
        final aufgabe = _aufgabeMitGegenproben(name);
        final frage = StackFrageErzeuger(kern, altQuellen).erzeuge(aufgabe);
        final tatsaechlich = frage.alsXml(_version);
        final vorlage = _lies(p.join(_vergleich, name, 'aufgabe.stack.xml'));
        // Gewollte Änderungen: Kommentarzeile mit der Logikaufgabe in den
        // Fragenvariablen, Beschreibung ohne Verweis auf den alten Generator,
        // Hinweis und Kommentar zum gesperrten Speichern, Fehleranzeige im
        // Kasten, wenn der Editor nicht startet (statt stumm leer zu bleiben).
        final erwartet = vorlage
            .replaceAll(
              "  // Eigenständiger Betrieb: die heruntergeladene Seite (kein stack_js), Stand aus window.LOGO_STAND\n"
                  "  if (typeof stack_js === 'undefined' || typeof divid === 'undefined') {",
              '$startFehler\n'
                  "  // Eigenständiger Betrieb: die heruntergeladene Seite (kein divid), Stand aus window.LOGO_STAND\n"
                  "  if (typeof divid === 'undefined') {",
            )
            .replaceAll(
              "  var kasten = document.getElementById(divid);\n"
                  "  kasten.style.overflow = 'visible';\n"
                  "  var platz = kasten, diag = null;",
              "  var kasten = document.getElementById(divid);\n"
                  "  if (!kasten || typeof stack_js === 'undefined' || !stack_js || typeof stack_js.request_access_to_input !== 'function') {\n"
                  "    zeigeStartFehler(new Error('Die STACK-Schnittstelle stack_js.request_access_to_input fehlt oder hat sich geändert.'));\n"
                  "    return;\n"
                  "  }\n"
                  "  kasten.style.overflow = 'visible';\n"
                  "  var platz = kasten, diag = null;",
            )
            .replaceAll(
              '  Promise.all([stack_js.request_access_to_input(ans1Ref, true), stack_js.request_access_to_input(ans2Ref, true)]).then(function (ids) {',
              '  // Der Umweg über Promise.resolve().then fängt auch eine Ausnahme beim Aufruf von request_access_to_input ab.\n'
                  '  Promise.resolve().then(function () {\n'
                  '    return Promise.all([stack_js.request_access_to_input(ans1Ref, true), stack_js.request_access_to_input(ans2Ref, true)]);\n'
                  '  }).then(function (ids) {',
            )
            .replaceAll(
              '    zeigeDiag();\n  });',
              '    zeigeDiag();\n  }).catch(zeigeStartFehler);',
            )
            .replaceAll(
              "  var kasten = document.getElementById(divid);\n"
                  "  kasten.style.overflow = 'visible';\n"
                  "  window.LogoEditor.starte(kasten, AUFGABE, { nurLesen: true, fuellen: true, stand: MUSTER, lesenHinweis: 'Musterlösung – nur Ansicht und Simulation' });",
              '$startFehler\n'
                  "  try {\n"
                  "    var kasten = document.getElementById(divid);\n"
                  "    kasten.style.overflow = 'visible';\n"
                  "    window.LogoEditor.starte(kasten, AUFGABE, { nurLesen: true, fuellen: true, stand: MUSTER, lesenHinweis: 'Musterlösung – nur Ansicht und Simulation' });\n"
                  "  } catch (fehler) { zeigeStartFehler(fehler); }",
            )
            .replaceAll(
              "      o.dateiHinweis = 'Der Quelltext des Editors ist hier nicht lesbar. „Als Text …“ sichert den Stand trotzdem.';\n",
              '',
            )
            .replaceAll(
              'ohne Quelle bleibt der Knopf gesperrt',
              'ohne Quelle fehlt „Speichern“ im Menü „Datei“',
            )
            .replaceFirst(
              '<questionvariables><text>',
              '<questionvariables><text>'
                  '${_xml(aufgabeAlsKommentar(aufgabe))}\n',
            )
            .replaceFirst(
              RegExp(
                r'<questiondescription format="html"><text><!\[CDATA\[[^\]]*\]\]>',
              ),
              '<questiondescription format="html"><text>'
              '<![CDATA[${frage.beschreibung}]]>',
            );
        if (aufgabe.anzeige.feedback == true) {
          expect(tatsaechlich, erwartet);
        } else {
          // Ohne Freigaben fehlt im Editor-Block, was Lernende nicht sehen
          // dürfen; alles andere ist gleich.
          expect(
            tatsaechlich.replaceFirst(_editorBlock, 'BLOCK'),
            erwartet.replaceFirst(_editorBlock, 'BLOCK'),
          );
        }
      });
    }
  });

  group('Fragetext ohne Freigabe', () {
    final pruefZeile = ohneKommentare(
      File('web/logik/kern/logo-pruef.js').readAsStringSync(),
    ).split('\n').firstWhere((z) => z.trim().length > 50).trim();

    for (final name in ['muehle-band', 'hauptschalter']) {
      final basis = _aufgabeMitGegenproben(name);
      for (final feedback in [false, true]) {
        for (final muster in [false, true]) {
          test('$name, feedback=$feedback, musterloesung=$muster', () {
            final a = _mit(basis, feedback: feedback, muster: muster);
            final frage = erzeuger.erzeuge(a);
            final text = frage.fragetext;
            final musterJson = jsonEncode(basis.musterloesung!.alsJson());
            expect(text.contains(musterJson), muster);
            expect(
              text.contains(basis.musterloesung!.bloecke.last.id) &&
                  text.contains(
                    jsonEncode(basis.musterloesung!.bloecke.first.alsJson()),
                  ),
              muster,
            );
            for (final x in basis.anforderungen) {
              expect(
                text.contains(jsonEncode(x.alsJson())),
                feedback,
                reason: x.id,
              );
              expect(text.contains(jsonEncode(x.text)), feedback, reason: x.id);
            }
            expect(text.contains('"anforderungen"'), feedback);
            expect(text.contains('gegenproben'), isFalse);
            for (final g in basis.gegenproben.where(
              (g) => g.name.contains('_'),
            )) {
              expect(text.contains(g.name), isFalse, reason: g.name);
            }
            expect(text.contains(pruefZeile), feedback);
            // Das allgemeine Feedback zeigt Moodle nach den
            // Überprüfungsoptionen: Die Musterlösung steht immer darin.
            expect(frage.allgemeinesFeedback, contains(musterJson));
            expect(
              frage.allgemeinesFeedback.contains('"anforderungen"'),
              isFalse,
            );
            expect(frage.allgemeinesFeedback.contains('anlaufschutz'), isFalse);
          });
        }
      }
    }

    test(
      'Entscheidungen der Lehrkraft für die Prüfung bleiben im Kommentar',
      () {
        final j = _aufgabe('hauptschalter').alsJson();
        (j['ausgaenge'] as List)
                .cast<Map<String, Object?>>()
                .first['anlaufschutz'] =
            false;
        final a = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
        final frage = erzeuger.erzeuge(a);
        expect(frage.fragetext.contains('anlaufschutz'), isFalse);
        expect(
          aufgabeAusStackXml(frage.alsXml(_version))
              .ausgaenge
              .first
              .anlaufschutz,
          isFalse,
        );
      },
    );

    test('anzeige geht unverändert durch, auch unbekannte Schalter', () {
      final a = _mit(
        _aufgabe('hauptschalter'),
        weitere: {'zwischenablage': true, 'neu': 'x'},
      );
      final frage = erzeuger.erzeuge(a);
      expect(frage.fragetext, contains('"zwischenablage":true,"neu":"x"'));
      final zurueck = aufgabeAusStackXml(frage.alsXml(_version));
      expect(zurueck.anzeige.weitere, {'zwischenablage': true, 'neu': 'x'});
    });
  });

  group('Ablage der Logikaufgabe', () {
    const sonder = 'Mühle „Ü“ "q" \\ < & > */ /* // \' ]]> {@x@}';

    Logikaufgabe sonderAufgabe() {
      final j = _aufgabe('hauptschalter').alsJson();
      j['titel'] = 'Titel $sonder';
      j['aufgabentext'] = 'Text $sonder';
      ((j['anforderungen'] as List).first as Map)['text'] = 'Anf $sonder';
      ((j['eingaenge'] as List).first as Map)['text'] = 'Ein $sonder';
      return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
    }

    test('der Kommentar ist die erste Zeile und beendet sich nie selbst', () {
      final zeile = aufgabeAlsKommentar(sonderAufgabe());
      expect(zeile, startsWith('/* ELEKTRO_LOGIKAUFGABE {'));
      expect(zeile.indexOf('*/'), zeile.length - 2);
      expect(zeile.contains('/*', 2), isFalse);
      expect(zeile.contains('\n'), isFalse);
    });

    test('Hin- und Rückweg mit Sonderzeichen', () {
      final a = sonderAufgabe();
      expect(
        aufgabeAusFragenvariablen(aufgabeAlsKommentar(a)).alsJson(),
        a.alsJson(),
      );
      // Die Sonderzeichen kommen nur im Kommentar vor; den Fragetext prüft
      // pruefeCode, weshalb hier ohne „]]>“ und „{@“ erzeugt wird.
      final j = a.alsJson();
      for (final k in ['titel', 'aufgabentext']) {
        j[k] = (j[k] as String).replaceAll(']]>', '').replaceAll('{@x@}', '');
      }
      ((j['anforderungen'] as List).first as Map)['text'] = 'a */ /* & < >';
      ((j['eingaenge'] as List).first as Map)['text'] = 'Ü „“ " \\';
      final b = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
      final xml = erzeuger.erzeuge(b).alsXml(_version);
      expect(aufgabeAusStackXml(xml).alsJson(), b.alsJson());
    });

    test('Gegenproben überstehen den Hin- und Rückweg', () {
      final a = _aufgabeMitGegenproben('muehle-band');
      expect(a.gegenproben, isNotEmpty);
      final xml = erzeuger.erzeuge(a).alsXml(_version);
      final zurueck = aufgabeAusStackXml(xml);
      expect(
        zurueck.gegenproben.map((g) => g.name),
        a.gegenproben.map((g) => g.name),
      );
      expect(zurueck.alsJson(), a.alsJson());
    });

    test('ohne Gegenproben fehlt der Schlüssel', () {
      expect(
        _aufgabe('muehle-band').alsJson().containsKey('gegenproben'),
        isFalse,
      );
    });

    test('Rückweg aus Text und aus XML mit CDATA', () {
      final a = _aufgabe('muehle-band');
      final kommentar = aufgabeAlsKommentar(a);
      final vars = '$kommentar\nlk_a: 1;';
      expect(aufgabeAusFragenvariablen(vars).alsJson(), a.alsJson());
      final xml =
          '<question><questionvariables><text><![CDATA[$vars]]></text>'
          '</questionvariables></question>';
      expect(aufgabeAusStackXml(xml).alsJson(), a.alsJson());
    });

    test('Kategorie mit mehreren Fragen: die Logikaufgabe wird gefunden', () {
      final a = _aufgabe('muehle-band');
      String frage(String vars) =>
          '<question type="stack"><questionvariables><text><![CDATA[$vars]]>'
          '</text></questionvariables></question>';
      final fremd = frage('x: 1;');
      final eigen = frage('${aufgabeAlsKommentar(a)}\nlk_a: 1;');
      expect(
        aufgabeAusStackXml('<quiz>$fremd$eigen</quiz>').alsJson(),
        a.alsJson(),
      );
      expect(
        () => aufgabeAusStackXml('<quiz>$eigen$fremd$eigen</quiz>'),
        throwsA(isA<LogikFormatFehler>()),
      );
    });

    test('neue Version: Vorgänger aus einem moocp-Export', () {
      final a = _aufgabe('muehle-band');
      final frage = StackFrageErzeuger(kern, altQuellen).erzeuge(a);
      // So exportiert Moodle über moocp: Kennung im Kommentar, Version
      // mehrzeilig.
      final export = frage
          .alsXml(_version)
          .replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n')
          .replaceFirst(
            '<stackversion><text>$_version</text>',
            '<stackversion>\n      <text>$_version</text>',
          )
          .replaceFirst(
            '<idnumber>${frage.idnummer}</idnumber>',
            '<idnumber>alte-nummer</idnumber>',
          );
      expect(stackVersionAusVorlage(export), _version);
      final v = vorgaengerAusStackXml(export)!;
      expect((v.frageId, v.idnummer), (18214, 'alte-nummer'));
      final neu = frage.alsXml(_version, vorgaenger: v);
      expect(neu, contains('<quiz>\n<!-- question: 18214  -->\n  <question'));
      expect(neu, contains('<idnumber>alte-nummer</idnumber>'));
      expect(vorgaengerAusStackXml(frage.alsXml(_version)), isNull);
    });

    test('fehlender Kommentar wird gemeldet', () {
      expect(
        () => aufgabeAusFragenvariablen('lk_a: 1;'),
        throwsA(isA<LogikFormatFehler>()),
      );
      expect(
        () => aufgabeAusStackXml('<quiz></quiz>'),
        throwsA(isA<LogikFormatFehler>()),
      );
    });
  });

  group('Blöcke und Hilfen', () {
    test('beide Blöcke sind übersetzbare JavaScript-Programme', () {
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      for (final name in ['muehle-band', 'hauptschalter']) {
        final a = _mit(_aufgabe(name), feedback: true, muster: true);
        for (final code in [editorCode(quellen, a), musterCode(quellen, a)]) {
          final r = engine.auswerten(
            '(function(){ new Function(${jsonEncode(code)}); return 1; })()',
          );
          expect(r.istFehler, isFalse, reason: r.text);
        }
      }
    });

    test('pruefeCode weist Verbotenes ab', () {
      void wirft(String code, Pattern meldung) => expect(
        () => pruefeCode(code, 'Test'),
        throwsA(
          isA<StackFrageFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains(meldung),
          ),
        ),
      );
      wirft('var u = "http://x";', 'abweist');
      wirft('var u = "//x";', 'abweist');
      wirft('fetch(1)', 'abweist');
      wirft('new WebSocket(1)', 'abweist');
      wirft('x = "[[iframe"', 'abweist');
      wirft('x = {@a@}', 'CAS');
      wirft('x = {#a#}', 'CAS');
      wirft('var a = [[1]];', 'Block');
      wirft('var s = "</script>";', 'Skript');
      wirft('var s = "<!--";', 'Skript');
      pruefeCode('var a = [1, 2]; // fein', 'Test');
    });

    test('Aufgabe mit Verbotenem im Text ergibt keine Frage', () {
      final j = _aufgabe('hauptschalter').alsJson();
      j['aufgabentext'] = 'siehe http://beispiel.de';
      final a = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
      expect(() => erzeuger.erzeuge(a), throwsA(isA<StackFrageFehler>()));
    });

    test('ohneKommentare entfernt nur ganze Kommentarzeilen', () {
      expect(
        ohneKommentare(
          'a();\n  // x\n/* y */\n/*\n * z\n */\nb(); // bleibt\n',
        ),
        'a();\nb(); // bleibt',
      );
      expect(
        () => ohneKommentare('/*\n x */ b();'),
        throwsA(isA<StackFrageFehler>()),
      );
    });

    test('fuerStack trennt doppelte Klammern', () {
      expect(fuerStack('a[[1]]'), 'a[ [1] ]');
    });

    test('dateinameZu und Kennung', () {
      expect(
        dateinameZu('Mühle mit Zuführband'),
        'muehle-mit-zufuehrband-loesung.html',
      );
      expect(dateinameZu('  Café Ñ  '), 'cafe-n-loesung.html');
      expect(dateinameZu(null), 'aufgabe-loesung.html');
      expect(dateinameZu('!!!'), 'aufgabe-loesung.html');
      expect(
        idnummerZu('Pumpe mit Hauptschalter'),
        'logo-pumpe-mit-hauptschalter',
      );
    });

    test('STACK-Version aus einer Vorlage', () {
      expect(
        stackVersionAusVorlage(
          '<question><stackversion><text>2026101500</text></stackversion>',
        ),
        '2026101500',
      );
      expect(stackVersionAusVorlage('<quiz/>'), isNull);
    });

    test('Testfälle: Musterlösung voll, leere Abgabe mit Abzug', () {
      final frage = erzeuger.erzeuge(_aufgabeMitGegenproben('hauptschalter'));
      expect(frage.tests.first.punkte, 1);
      expect(frage.tests.first.hinweis, 'prt1-1-T');
      expect(frage.tests[1].beschreibung, startsWith('leere Abgabe: '));
      expect(frage.tests[1].abzug, 0.1);
      expect(frage.tests.length, 2 + 5);
    });

    test('unvollständige Aufgabe wird gemeldet', () {
      final j = _aufgabe('hauptschalter').alsJson()..remove('musterloesung');
      final a = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
      expect(() => erzeuger.erzeuge(a), throwsA(isA<LogikFormatFehler>()));
    });
  });
}
