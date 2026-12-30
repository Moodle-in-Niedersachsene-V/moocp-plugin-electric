// Die Frage, die `StackFrageErzeuger` baut, gegen die Vergleichsdaten
// (`test/logik/vergleich/<beispiel>/aufgabe.stack.xml`): Mit der Fassung des
// Editors in `vergleich/editor-alt.js` und `editor-alt.css` und festen Zufallszahlen
// für Kennung und Schlüssel muss die XML zeichengleich sein. Die Vergleichsdaten
// stammten ursprünglich vom Generator des Baukastens; seit der Bewertung im
// Browser (Issue #54: Auswertung im Antwortfeld, Abnahme in Maxima) sind sie die
// Ausgabe dieses Generators und fangen unbeabsichtigte Änderungen der Frage ab.
// Dazu die Regeln, was der Fragetext Lernenden zeigt, und der Hin- und Rückweg
// der Ablage. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/block_code.dart';
import '../support/kern_zugriff.dart';

const _beispiele = 'test/logik/beispiele';
const _vergleich = 'test/logik/vergleich';
const _version = '2026101500';

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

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

/// Die XML, wie sie vor der Papierfassung war: ohne den Block, den Rahmen um
/// den Editor und die Dateien (die Papierfassung prüft `druck_fassung_test.dart`).
String _ohnePapierfassung(String xml) => xml
    .replaceAll(RegExp(r'\n\s*<file [^>]*>[^<]*</file>'), '')
    .replaceAll(
      RegExp(
        r'\n<div class="ab-nur-drucken[\s\S]*?</div>\n<div class="ab-nicht-drucken">(?=\[\[jsxgraph)',
      ),
      '',
    )
    .replaceAll(
      '[[/jsxgraph]]</div>\n<div class="d-none">',
      '[[/jsxgraph]]\n<div class="d-none">',
    );

List<Object?> _flach(Object? x) =>
    x is List ? [for (final e in x) ..._flach(e)] : [x];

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
      abnahmeMac: quellen.abnahmeMac,
    );
    erzeuger = StackFrageErzeuger(kern, quellen, zufall: Random(7));
  });
  tearDownAll(() => kern.freigeben());

  group('Vergleich mit den Vergleichsdaten', () {
    for (final name in ['muehle-band', 'hauptschalter']) {
      test(name, () {
        final aufgabe = _aufgabeMitGegenproben(name);
        final frage = StackFrageErzeuger(
          kern,
          altQuellen,
          zufall: Random(7),
          druck: DruckFassungErzeuger(quellen),
        ).erzeuge(aufgabe);
        final vorlage = _lies(p.join(_vergleich, name, 'aufgabe.stack.xml'));
        expect(
          _ohnePapierfassung(mitEntpacktemCode(frage.alsXml(_version))),
          vorlage,
        );
      });
    }
  });

  group('Eingaben der Testfälle', () {
    // STACK speichert jede Eingabe eines Testfalls in 255 Zeichen; mehr macht
    // den Import der ganzen Frage unmöglich.
    String entmaskiert(String s) => s
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');

    test('keine Vergleichsdatei hat eine Eingabe über 255 Zeichen', () {
      final dateien = Directory(_vergleich)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('aufgabe.stack.xml'));
      expect(dateien, isNotEmpty);
      for (final d in dateien) {
        final eingaben = RegExp(
          r'<testinput><name>(\w+)</name><value>([^<]*)</value>',
        ).allMatches(_lies(d.path));
        expect(eingaben, isNotEmpty, reason: d.path);
        for (final e in eingaben) {
          final wert = entmaskiert(e[2]!);
          final grund = '${d.path} ${e[1]}';
          expect(wert.runes.length, lessThanOrEqualTo(255), reason: grund);
          expect(
            utf8.encode(wert).length,
            lessThanOrEqualTo(255),
            reason: grund,
          );
        }
      }
    });

    test(
      'ein zu langer Rückmeldetext wird gekürzt, Punkte und Hash stimmen',
      () async {
        final frage = erzeuger.erzeuge(_aufgabeMitGegenproben('muehle-band'));
        final gekuerzt = [
          for (final t in frage.tests)
            if (t.eingaben['ans3']!.endsWith('…"')) t,
        ];
        expect(
          gekuerzt,
          isNotEmpty,
          reason: 'muehle-band hat einen Fall mit langem Text',
        );
        final zugriff = await KernZugriff.laden();
        addTearDown(zugriff.freigeben);
        int zahl(String name) => int.parse(
          RegExp('lk_$name: (\\d+);').firstMatch(frage.variablen)!.group(1)!,
        );
        for (final t in gekuerzt) {
          final ans3 = t.eingaben['ans3']!;
          expect(utf8.encode(ans3).length, lessThanOrEqualTo(255));
          final teile = ans3.substring(1, ans3.length - 1).split(';');
          final punkte = int.parse(teile[0]);
          final text = teile.sublist(2).join(';');
          final zahlen = _flach(jsonDecode(t.eingaben['ans1']!));
          final erwartet = zugriff.rufe('LogoPruef.kennzeichen', [
            zahl('schluessel'),
            zahl('kennung'),
            zahlen,
            punkte,
            text,
          ]);
          expect(int.parse(teile[1]), erwartet);
          expect(t.punkte, closeTo(punkte / frage.punkte, 0.0001));
        }
      },
    );

    test('eine zu große Schaltung lässt ihren Testfall weg und zählt ihn', () {
      final basis = _aufgabeMitGegenproben('muehle-band');
      final json = basis.musterloesung!.alsJson();
      // Eine lange Kette von Bausteinen macht die Zahlenliste in `ans1` länger
      // als 255 Zeichen; ihr Ausgang ändert das Verhalten nicht.
      final bloecke = [...(json['bloecke'] as List)];
      var vorher = 'I1';
      for (var i = 0; i < 60; i++) {
        final id = 'X${i.toString().padLeft(3, '0')}';
        bloecke.add({
          'id': id,
          'typ': 'AND',
          'ein': [vorher, 'I2'],
        });
        vorher = id;
      }
      json['bloecke'] = bloecke;
      final a = basis.alsJson();
      a['gegenproben'] = [
        {'name': 'gross', 'schaltung': json, 'punkte': 7},
      ];
      final frage = erzeuger.erzeuge(
        Logikaufgabe.ausJson(JsonObjekt.von(a, 'Aufgabe')),
      );
      expect(frage.ausgelasseneTests, 1);
      for (final t in frage.tests) {
        for (final e in t.eingaben.entries) {
          expect(utf8.encode(e.value).length, lessThanOrEqualTo(255));
        }
      }
    });
  });

  group('Fragenvariablen', () {
    // STACK weist beim Import Funktionen ab, die Zeichenketten als Ausdruck
    // auswerten; die Frage darf sie nirgends enthalten.
    test('enthalten keine von STACK verbotene Funktion', () {
      final xml = erzeuger.erzeuge(_aufgabe('hauptschalter')).alsXml(_version);
      final variablen = RegExp(r'<questionvariables><text>([\s\S]*?)</text>')
          .firstMatch(xml)!
          .group(1)!;
      expect(variablen, contains('lk_ziffern'));
      for (final name in ['parse_string', 'eval_string']) {
        expect(variablen.contains(name), isFalse, reason: name);
      }
    });
  });

  group('Fragetext ohne Freigabe', () {
    final pruefZeile = ohneKommentareUndEinzug(
      File('web/logik/kern/logo-pruef.js').readAsStringSync(),
    ).split('\n').firstWhere((z) => z.trim().length > 50).trim();

    for (final name in ['muehle-band', 'hauptschalter']) {
      final basis = _aufgabeMitGegenproben(name);
      for (final feedback in [false, true]) {
        for (final muster in [false, true]) {
          test('$name, feedback=$feedback, musterloesung=$muster', () {
            final a = _mit(basis, feedback: feedback, muster: muster);
            final frage = erzeuger.erzeuge(a);
            final text = mitEntpacktemCode(frage.fragetext);
            final feedbackText = mitEntpacktemCode(frage.allgemeinesFeedback);
            final musterJson = jsonEncode(basis.musterloesung!.alsJson());
            expect(text.contains(musterJson), muster);
            expect(
              text.contains(basis.musterloesung!.bloecke.last.id) &&
                  text.contains(
                    jsonEncode(basis.musterloesung!.bloecke.first.alsJson()),
                  ),
              muster,
            );
            // Der Editor bewertet in der Frage selbst: Die Anforderungen stehen
            // immer darin, ihre Texte nur mit Feedback.
            for (final x in basis.anforderungen) {
              expect(
                text.contains(jsonEncode(x.alsJson())),
                feedback,
                reason: x.id,
              );
              expect(
                text.contains(jsonEncode(x.alsJson()..remove('text'))),
                !feedback,
                reason: x.id,
              );
              expect(text.contains(jsonEncode(x.text)), feedback, reason: x.id);
            }
            expect(text.contains('"anforderungen"'), isTrue);
            expect(text.contains('gegenproben'), isFalse);
            for (final g in basis.gegenproben.where(
              (g) => g.name.contains('_'),
            )) {
              expect(text.contains(g.name), isFalse, reason: g.name);
            }
            expect(text.contains(pruefZeile), isTrue);
            // Das allgemeine Feedback zeigt Moodle nach den
            // Überprüfungsoptionen: Die Musterlösung steht immer darin.
            expect(feedbackText, contains(musterJson));
            expect(feedbackText.contains('"anforderungen"'), isFalse);
            expect(feedbackText.contains('anlaufschutz'), isFalse);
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
        expect(
          mitEntpacktemCode(frage.fragetext).contains('anlaufschutz'),
          isFalse,
        );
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
      expect(
        mitEntpacktemCode(frage.fragetext),
        contains('"zwischenablage":true,"neu":"x"'),
      );
      final zurueck = aufgabeAusStackXml(frage.alsXml(_version));
      expect(zurueck.anzeige.weitere, {'zwischenablage': true, 'neu': 'x'});
    });
  });

  group('Vollbild', () {
    test('die Vorlage gibt die Option vollbild nie an den Editor', () {
      final a = _mit(
        _aufgabe('hauptschalter'),
        export: true,
        weitere: {'vollbild': true},
      );
      final frage = erzeuger.erzeuge(a);
      // Der Schalter steht nur in den Daten der Aufgabe.
      final text = mitEntpacktemCode(frage.fragetext);
      expect(text, contains('"vollbild":true'));
      // Der Code des Editors kennt die Option; der Start der Frage setzt sie nie.
      expect(
        text,
        isNot(matches(RegExp(r'\bo\d?\.vollbild|vollbild:\s*true'))),
      );
      expect(aufgabeAusStackXml(frage.alsXml(_version)).anzeige.vollbild, true);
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
      final frage = StackFrageErzeuger(
        kern,
        altQuellen,
        druck: DruckFassungErzeuger(quellen),
      ).erzeuge(a);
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
        for (final code in [
          editorCode(quellen, a, kennung: 1, schluessel: 2),
          musterCode(quellen, a),
        ]) {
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

    test('ohneKommentareUndEinzug: ganze Kommentarzeilen und Zeilenränder', () {
      expect(
        ohneKommentareUndEinzug(
          'a();\n  // x\n/* y */\n/*\n * z\n */\n  b(); // bleibt  \n'
          '\tc(\'  d  \');\n  /* e */ f();\n',
        ),
        'a();\nb(); // bleibt\nc(\'  d  \');\n/* e */ f();',
      );
      expect(
        () => ohneKommentareUndEinzug('/*\n x */ b();'),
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
      expect(frage.tests.length, 2 + 5 + 1);
    });

    test('unvollständige Aufgabe wird gemeldet', () {
      final j = _aufgabe('hauptschalter').alsJson()..remove('musterloesung');
      final a = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
      expect(() => erzeuger.erzeuge(a), throwsA(isA<LogikFormatFehler>()));
    });
  });
}
