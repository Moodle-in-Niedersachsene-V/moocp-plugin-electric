// „Vorgabe sperren“ der Logikaufgabe: das Feld im Format, die Rückgabe an
// Lernende, die Einordnung einer Änderung und die Regeln des Modells im Editor
// (`editor.js`, ohne Oberfläche in QuickJS). Die Bedienung mit Maus und
// Tastatur prüft nur ein Browser. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/stack_bloecke.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/aenderung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiel = 'test/logik/beispiele/muehle-band';

Map<String, Object?> _json() => (jsonDecode(
  File(p.join(_beispiel, 'aufgabe.json'))
      .readAsStringSync()
      .replaceAll('\r\n', '\n'),
) as Map).cast<String, Object?>();

Logikaufgabe _lies(Map<String, Object?> j) =>
    Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

Logikaufgabe _mit({required bool gesperrt}) {
  final j = _json();
  if (gesperrt) j['vorgabe_gesperrt'] = true;
  return _lies(j);
}

void main() {
  late StackQuellen quellen;
  late JsEngine engine;

  setUpAll(() async {
    quellen = await StackQuellen.ausWebOrdner();
    engine = JsEngine();
    final r = engine.auswerten(
      '${quellen.logoSim}\n${quellen.editor}\n;'
      '${File('web/$logikErstellDatei').readAsStringSync()}\n;typeof LogoEditor',
    );
    expect(r.istFehler, isFalse, reason: r.text);
  });
  tearDownAll(() => engine.freigeben());

  group('Format', () {
    test('ohne das Feld ist die Sperre aus und steht nicht in der Datei', () {
      final a = _mit(gesperrt: false);
      expect(a.vorgabeGesperrt, isFalse);
      expect(a.alsJson().containsKey('vorgabe_gesperrt'), isFalse);
      expect(jsonEncode(a.alsJson()), jsonEncode(_lies(a.alsJson()).alsJson()));
    });

    test('mit dem Feld überlebt es Lesen und Schreiben', () {
      final a = _mit(gesperrt: true);
      expect(a.vorgabeGesperrt, isTrue);
      expect(a.alsJson()['vorgabe_gesperrt'], isTrue);
      final zurueck = _lies(
        (jsonDecode(jsonEncode(a.alsJson())) as Map).cast<String, Object?>(),
      );
      expect(zurueck.vorgabeGesperrt, isTrue);
    });

    test('ein ausdrückliches false ist die Sperre aus', () {
      final j = _json()..['vorgabe_gesperrt'] = false;
      final a = _lies(j);
      expect(a.vorgabeGesperrt, isFalse);
      expect(a.alsJson().containsKey('vorgabe_gesperrt'), isFalse);
    });

    test('unbekannte Schalter der Anzeige gehen weiter mit', () {
      final j = _json();
      (j['anzeige']! as Map<String, Object?>)['kuenftig'] = 'ja';
      j['vorgabe_gesperrt'] = true;
      final a = _lies(j);
      expect(
        (a.alsJson()['anzeige']! as Map<String, Object?>)['kuenftig'],
        'ja',
      );
      expect(a.alsJson()['vorgabe_gesperrt'], isTrue);
    });

    test('ein Wert, der kein Wahrheitswert ist, ist ein Formatfehler', () {
      final j = _json()..['vorgabe_gesperrt'] = 'ja';
      expect(() => _lies(j), throwsA(isA<LogikFormatFehler>()));
    });
  });

  group('Rückgabe an Lernende', () {
    test('ohne die Option steht nichts davon in der Aufgabe des Editors', () {
      expect(
        editorAufgabe(_mit(gesperrt: false)).containsKey('vorgabe_gesperrt'),
        isFalse,
      );
    });

    test('mit der Option bekommt der Editor sie', () {
      expect(editorAufgabe(_mit(gesperrt: true))['vorgabe_gesperrt'], isTrue);
    });

    test('der Code der Frage trägt die Option', () {
      String code(bool g) =>
          editorCode(quellen, _mit(gesperrt: g), kennung: 1, schluessel: 2);
      expect(code(true), contains('"vorgabe_gesperrt":true'));
      expect(code(false), isNot(contains('vorgabe_gesperrt":')));
    });

    test('die Element-Datei trägt die Option und liest sie zurück', () {
      final a = _mit(gesperrt: true);
      final html = ElementErzeuger(quellen).erzeuge(a).html;
      expect(html, contains('"vorgabe_gesperrt":true'));
      expect(aufgabeAusElement(html).vorgabeGesperrt, isTrue);
      final ohne = ElementErzeuger(quellen).erzeuge(_mit(gesperrt: false)).html;
      expect(ohne, isNot(contains('"vorgabe_gesperrt"')));
    });
  });

  group('Einordnung einer Änderung', () {
    test('die Sperre an- oder auszuschalten ist Schaltung, nicht Form', () {
      expect(
        ordneAenderungEin(_mit(gesperrt: false), _mit(gesperrt: true)),
        isA<SchaltungGeaendert>(),
      );
      expect(
        ordneAenderungEin(_mit(gesperrt: true), _mit(gesperrt: false)),
        isA<SchaltungGeaendert>(),
      );
    });

    test('ohne Änderung der Sperre bleibt es Form', () {
      expect(
        ordneAenderungEin(_mit(gesperrt: true), _mit(gesperrt: true)),
        isA<NurForm>(),
      );
    });
  });

  group('Regeln im Editor', () {
    /// Eine kleine Vorgabe: E1 (I1) -> B001 (NICHT) -> Q1, dazu ein UND-Baustein
    /// B002, dessen erster Pin schon an E1 hängt und dessen zweiter frei ist.
    const vorgabe = '''{"bloecke":[
      {"id":"E1","typ":"I","eingang":"I1","x":30,"y":40},
      {"id":"E2","typ":"I","eingang":"I2","x":30,"y":140},
      {"id":"B001","typ":"NOT","ein":["E1"],"x":200,"y":40},
      {"id":"B002","typ":"AND","ein":["E1",null],"x":200,"y":140},
      {"id":"Q1","typ":"Q","ein":["B001"],"x":400,"y":40}]}''';

    /// Wertet [ausdruck] aus; `E` ist `LogoEditor._modell`, `aufgabe` die
    /// muehle-band-Aufgabe mit der Vorgabe oben (Sperre nach [gesperrt]) und
    /// `m` das Modell der eigenen Lösung.
    dynamic js(String ausdruck, {bool gesperrt = true}) {
      final r = engine.auswerten('''(function(){
        var E = LogoEditor._modell;
        var aufgabe = ${jsonEncode(_json())};
        aufgabe.ausgangsstellung = $vorgabe;
        ${gesperrt ? 'aufgabe.vorgabe_gesperrt = true;' : ''}
        var satz = new E.Seiten(aufgabe, true, {});
        var m = satz.finde('eigen').modell;
        return JSON.stringify($ausdruck);
      })()''');
      expect(r.istFehler, isFalse, reason: r.text);
      return jsonDecode(r.text);
    }

    test('ein Baustein der Vorgabe lässt sich nicht verschieben', () {
      expect(js('[m.verschiebe("B001", 300, 300), m.knoten("B001").x]'), [
        false,
        200,
      ]);
      expect(
        js(
          '[m.verschiebe("B001", 300, 300), m.knoten("B001").x]',
          gesperrt: false,
        ),
        [true, 300],
      );
    });

    test('ein Baustein der Vorgabe bleibt in einer Gruppe stehen', () {
      final r = js('''(function(){
        var neu = m.legeAn('OR', 500, 300);
        var u = {}; u[neu] = {x: 500, y: 300}; u.B001 = {x: 200, y: 40};
        m.verschiebeGruppe(u, 100, 0);
        return [m.knoten(neu).x, m.knoten('B001').x];
      })()''');
      expect(r, [600, 200]);
    });

    test('Eingänge und Ausgänge der Vorgabe sind gesperrt, auch die nur '
        'genannten', () {
      expect(js('[m.istFest("E1"), m.istFest("Q1"), m.istFest("B002")]'), [
        true,
        true,
        true,
      ]);
    });

    test('ein eigener Baustein ist frei', () {
      expect(
        js('''(function(){
          var id = m.legeAn('OR', 500, 300);
          return [m.istFest(id), m.verschiebe(id, 520, 300), m.loesche(id)];
        })()'''),
        [false, true, true],
      );
    });

    test('Löschen entfernt nur freie Teile', () {
      final r = js('''(function(){
        var id = m.legeAn('OR', 500, 300);
        var n = m.loescheMehrere(['B001', id, 'Q1']);
        return [n, m.knoten('B001') !== null, m.knoten('Q1') !== null, m.knoten(id)];
      })()''');
      expect(r, [1, true, true, null]);
    });

    test('Leitungen der Vorgabe lassen sich nicht trennen, umhängen oder '
        'ersetzen', () {
      final r = js('''(function(){
        var frei = m.legeAn('OR', 500, 300);
        return [
          m.trenne('B001', 0), m.trenne('Q1', 0),
          m.verbinde('E2', 'B001', 0),
          m.haengeUm({ziel: 'B001', pin: 0}, {ziel: frei, pin: 0}),
          m.quelleVon('B001', 0), m.quelleVon('Q1', 0)
        ];
      })()''');
      expect(r, [false, false, false, false, 'E1', 'B001']);
    });

    test('freie Pins an gesperrten Bausteinen dürfen verdrahtet und wieder '
        'gelöst werden', () {
      final r = js('''(function(){
        var a = m.verbinde('E2', 'B002', 1);
        var q = m.quelleVon('B002', 1);
        var b = m.trenne('B002', 1);
        return [a, q, b, m.quelleVon('B002', 1)];
      })()''');
      expect(r, [true, 'E2', true, null]);
    });

    test('die Negationen gesperrter Bausteine sind gesperrt, die eigener '
        'nicht', () {
      final r = js('''(function(){
        var frei = m.legeAn('AND', 500, 300);
        return [m.negiere('B002', 'aus'), m.negiere('B002', 'ein', 1), m.negiere(frei, 'aus')];
      })()''');
      expect(r, [false, false, true]);
    });

    test('Nummer, Name und Schaltverhalten gesperrter Teile bleiben', () {
      final r = js('''(function(){
        return [
          m.aendereEigenschaften('E1', {name: 'X'}),
          m.aendereEigenschaften('Q1', {nummer: 'Q2'}),
          m.setzeEinstellung('I1', {name: 'X'}),
          m.setzeEinstellung('I3', {name: 'Y'})
        ];
      })()''');
      expect(r, [null, null, false, true]);
    });

    test('Rückgängig entfernt nie ein Teil der Vorgabe', () {
      final r = js('''(function(){
        m.legeAn('OR', 500, 300);
        m.rueckgaengig(); m.rueckgaengig(); m.rueckgaengig();
        return m.schaltung().bloecke.map(function(b){ return b.id; });
      })()''');
      expect(r, containsAll(['E1', 'E2', 'B001', 'B002', 'Q1']));
    });

    test('ohne die Option bleibt alles wie bisher', () {
      final r = js('''(function(){
        return [m.istFest('B001'), m.verschiebe('B001', 300, 300),
          m.trenne('B001', 0), m.negiere('B002', 'aus'), m.loesche('Q1'),
          m.festSatz(['B001'], 'löschen')];
      })()''', gesperrt: false);
      expect(r, [false, true, true, true, true, '']);
    });

    test('die Musterlösung ist eine freie Kopie', () {
      final r = js('''(function(){
        var mu = satz.finde('muster').modell;
        var id = mu.liste ? null : mu.bloecke[0].id;
        return [mu.istFest(id), mu.verschiebe(id, 500, 500)];
      })()''');
      expect(r, [false, true]);
    });

    test('der Satz nennt Teil und Handlung', () {
      expect(
        js('m.festSatz(["B001"], "löschen")'),
        '„Baustein B001 (NOT)“ gehört zur gesperrten Ausgangsstellung und lässt sich nicht löschen.',
      );
      expect(
        js('m.festSatz(["E1", "Q1", "B001"], "verschieben")'),
        '„Eingang I1“ und 2 weitere Teile gehören zur gesperrten Ausgangsstellung und lassen sich nicht verschieben.',
      );
      expect(js('m.festSatz(["gibtesnicht"], "löschen")'), '');
      expect(
        js('m.festBleibtSatz(["E1", "B001"], "löschen")'),
        endsWith('Die gesperrten Teile bleiben stehen.'),
      );
      expect(
        js('m.festBleibtSatz(["E1", "gibtesnicht"], "löschen")'),
        endsWith('Der gesperrte Teil bleibt stehen.'),
      );
      expect(js('m.festBleibtSatz(["gibtesnicht"], "löschen")'), '');
    });
  });

  group('Laden eines Stands', () {
    const vorgabe = '''{"bloecke":[
      {"id":"E1","typ":"I","eingang":"I1","x":30,"y":40},
      {"id":"B001","typ":"NOT","ein":["E1"],"x":200,"y":40},
      {"id":"B002","typ":"AND","ein":["E1",null],"x":200,"y":140},
      {"id":"Q1","typ":"Q","ein":["B001"],"x":400,"y":40}]}''';

    /// Wie oben; [aenderung] ändert den Stand `stand` (die Vorgabe als
    /// Schaltung des Editors) vor dem Prüfen.
    dynamic js(String aenderung, {bool gesperrt = true}) {
      final r = engine.auswerten('''(function(){
        var E = LogoEditor._modell;
        var aufgabe = ${jsonEncode(_json())};
        aufgabe.ausgangsstellung = $vorgabe;
        ${gesperrt ? 'aufgabe.vorgabe_gesperrt = true;' : ''}
        var m = new E.Seiten(aufgabe, false, {}).finde('eigen').modell;
        var stand = m.schaltung();
        $aenderung
        return JSON.stringify(m.vorgabeAbweichung(stand));
      })()''');
      expect(r.istFehler, isFalse, reason: r.text);
      return jsonDecode(r.text);
    }

    test('der unveränderte Stand ist in Ordnung', () {
      expect(js(''), isNull);
    });

    test('Lage und eigene Teile ändern nichts', () {
      expect(
        js('''
        stand.bloecke.forEach(function(b){ b.x += 50; });
        stand.bloecke.push({id: 'B009', typ: 'OR', ein: ['E1', 'B001'], x: 700, y: 10});
        stand.bloecke.filter(function(b){ return b.id === 'B002'; })[0].ein[1] = 'B001';
      '''),
        isNull,
      );
    });

    test('ein fehlendes Teil wird genannt', () {
      expect(
        js(
          'stand.bloecke = stand.bloecke.filter(function(b){ return b.id !== "B001"; });',
        ),
        contains('Baustein B001 (NOT)'),
      );
      expect(
        js(
          'stand.bloecke = stand.bloecke.filter(function(b){ return b.id !== "B001"; });',
        ),
        contains('fehlt'),
      );
    });

    test('eine geänderte Leitung der Vorgabe wird genannt', () {
      expect(
        js(
          'stand.bloecke.filter(function(b){ return b.id === "Q1"; })[0].ein = ["B002"];',
        ),
        allOf(contains('Ausgang Q1'), contains('ist anders')),
      );
    });

    test('eine geänderte Negation wird genannt', () {
      expect(
        js(
          'stand.bloecke.filter(function(b){ return b.id === "B002"; })[0].neg_aus = true;',
        ),
        contains('ist anders'),
      );
    });

    test('ohne die Option gibt es nichts zu melden', () {
      expect(js('stand.bloecke = [];', gesperrt: false), isNull);
    });

    test('ein gespeicherter Stand mit geänderter Vorgabe wird trotzdem '
        'gezeigt', () {
      final r = engine.auswerten('''(function(){
        var E = LogoEditor._modell;
        var aufgabe = ${jsonEncode(_json())};
        aufgabe.ausgangsstellung = $vorgabe;
        aufgabe.vorgabe_gesperrt = true;
        var stand = {bloecke: [{id: 'E1', typ: 'I', eingang: 'I1', x: 30, y: 40}]};
        var satz = new E.Seiten(aufgabe, false, {anfaenge: {eigen: stand}});
        return JSON.stringify(satz.finde('eigen').modell.bloecke.map(function(b){ return b.id; }));
      })()''');
      expect(r.istFehler, isFalse, reason: r.text);
      expect(jsonDecode(r.text), ['E1']);
    });
  });

  group('Entwurf der Lehrkraft', () {
    String js(String ausdruck) {
      final r = engine.auswerten('''(function(){
        var E = LogoEditor._modell;
        return JSON.stringify($ausdruck);
      })()''');
      expect(r.istFehler, isFalse, reason: r.text);
      return r.text;
    }

    test('die Option geht durch den Entwurf und steht nur, wenn sie gesetzt '
        'ist', () {
      final quelle = jsonEncode({
        'titel': 'T',
        'vorgabe_gesperrt': true,
        'ausgangsstellung': {'bloecke': <Object?>[]},
      });
      expect(
        js('new E.Entwurf($quelle).exportiere().vorgabe_gesperrt'),
        'true',
      );
      expect(
        js('"vorgabe_gesperrt" in new E.Entwurf({titel: "T"}).exportiere()'),
        'false',
      );
      expect(
        js('''(function(){
          var e = new E.Entwurf($quelle);
          e.vorgabeGesperrt = false;
          return "vorgabe_gesperrt" in e.exportiere();
        })()'''),
        'false',
      );
    });

    test('im Erstellmodus ist nichts gesperrt', () {
      final quelle = jsonEncode({
        'titel': 'T',
        'vorgabe_gesperrt': true,
        'eingaenge': [
          {'id': 'I1', 'art': 'taster_schliesser'},
        ],
        'ausgaenge': [
          {'id': 'Q1'},
        ],
        'ausgangsstellung': {
          'bloecke': [
            {'id': 'E1', 'typ': 'I', 'eingang': 'I1', 'x': 30, 'y': 40},
          ],
        },
      });
      expect(
        js('''(function(){
          var e = new E.Entwurf($quelle);
          var m = e.seiten.finde('eigen').modell;
          return [m.istFest('E1'), m.verschiebe('E1', 100, 100), m.loesche('E1')];
        })()'''),
        '[false,true,true]',
      );
    });
  });
}
