// Nummern von Ein- und Ausgängen im Editor wie in LOGO!Soft Comfort: Jede Nummer
// liegt höchstens einmal auf der Fläche, neue Teile bekommen die kleinste freie
// Nummer, in den Eigenschaften stehen nur freie Nummern zur Wahl, und die
// Lernenden dürfen Teile legen, die die Aufgabe nicht hat. Geprüft an der
// reinen Logik von `editor.js` ohne Oberfläche (QuickJS), wie `editor_stand_test`.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:test/test.dart';

const _beispiel = 'test/logik/beispiele/muehle-band';

void main() {
  late JsEngine engine;

  setUpAll(() async {
    final quellen = await StackQuellen.ausWebOrdner();
    engine = JsEngine();
    final r = engine.auswerten(
      '${quellen.logoSim}\n${quellen.editor}\n;typeof LogoEditor',
    );
    expect(r.istFehler, isFalse, reason: r.text);
  });
  tearDownAll(() => engine.freigeben());

  /// Wertet [rumpf] (Funktionsrumpf mit `return`) aus; `E` ist
  /// `LogoEditor._modell`, `M` ein neues Modell der Aufgabe, `aufgabe` die Aufgabe.
  String js(String rumpf) {
    final aufgabe = File('$_beispiel/aufgabe.json').readAsStringSync();
    final r = engine.auswerten(
      '(function(){ var E = LogoEditor._modell;'
      ' var aufgabe = ${jsonEncode(jsonDecode(aufgabe))};'
      ' var M = E.neu(aufgabe);'
      ' $rumpf })()',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return r.text;
  }

  group('Anlegen', () {
    test('Eingänge bekommen die kleinste freie Nummer, auch über die Aufgabe hinaus', () {
      final r = js('''
        for (var i = 0; i < 8; i++) M.legeAn('I', 30, 30 + i * 60);
        return M.bloecke.map(function (b) { return b.eingang; }).join(',');''');
      expect(r, 'I1,I2,I3,I4,I5,I6,I7,I8');
    });

    test('sind alle Eingänge belegt, wird nichts angelegt', () {
      final r = js(
        '''
        for (var i = 0; i < 8; i++) M.legeAn('I', 30, 30 + i * 60);
        return JSON.stringify([M.freierEingang(), M.legeAn('I', 300, 30), M.bloecke.length]);''',
      );
      expect(r, '[null,null,8]');
    });

    test('eine gelöschte Nummer wird als Erste wieder vergeben', () {
      final r = js('''
        for (var i = 0; i < 4; i++) M.legeAn('I', 30, 30 + i * 60);
        M.loesche('E2');
        var neu = M.legeAn('I', 300, 30);
        return M.knoten(neu).eingang;''');
      expect(r, 'I2');
    });

    test('Ausgänge: Q1 bis Q4, dann ist Schluss', () {
      final r = js('''
        var ids = [];
        for (var i = 0; i < 5; i++) ids.push(M.legeAn('Q', 500, 30 + i * 60));
        return JSON.stringify(ids.concat([M.freierAusgang()]));''');
      expect(r, '["Q1","Q2","Q3","Q4",null,null]');
    });
  });

  group('Nummer ändern', () {
    test('zur Wahl stehen die eigene und die freien Nummern', () {
      final r = js('''
        M.legeAn('I', 30, 30); M.legeAn('I', 30, 90); M.legeAn('I', 30, 150);
        return M.freieNummern('E2').join(',');''');
      expect(r, 'I2,I4,I5,I6,I7,I8');
    });

    test('eine belegte Nummer wird abgelehnt, nichts ändert sich', () {
      final r = js(
        '''
        M.legeAn('I', 30, 30); M.legeAn('I', 30, 90);
        var neu = M.aendereEigenschaften('E2', { nummer: 'I1' });
        return JSON.stringify([neu, M.knoten('E2').eingang, M.kannRueckgaengig()]);''',
      );
      expect(r, '[null,"I2",true]');
    });

    test(
      'Umnummerieren ist ein Rückgängig-Schritt und lässt sich wiederholen',
      () {
        final r = js('''
        M.legeAn('I', 30, 30);
        var davor = M.merke();
        M.aendereEigenschaften('E1', { nummer: 'I6' });
        var neu = M.knoten('E1').eingang;
        M.rueckgaengig();
        var zurueck = M.knoten('E1').eingang;
        M.wiederholen();
        return [neu, zurueck, M.knoten('E1').eingang].join(',');''');
        expect(r, 'I6,I1,I6');
      },
    );

    test('ein umnummerierter Ausgang nimmt seine Leitungen mit', () {
      final r = js('''
        M.legeAn('I', 30, 30);
        M.legeAn('Q', 500, 30);
        M.verbinde('E1', 'Q1', 0);
        M.legeAn('Q', 500, 120);
        M.verbinde('Q1', 'Q2', 0);
        var belegt = M.aendereEigenschaften('Q1', { nummer: 'Q2' });
        var neu = M.aendereEigenschaften('Q1', { nummer: 'Q3' });
        return JSON.stringify([belegt, neu, M.knoten('Q2').ein[0]]);''');
      expect(r, '[null,"Q3","Q3"]');
    });

    test('Lernende stellen Name, Beschreibung und Schaltverhalten ein', () {
      final r = js(
        '''
        M.legeAn('I', 30, 30);
        var davor = M.beschriftungVoll('E1');
        M.aendereEigenschaften('E1', { name: 'X9', art: 'schalter', text: 'Anderes' });
        return [davor, M.beschriftungVoll('E1'), M.einstellung('I1').art].join('|');''',
      );
      expect(r, 'S1 Mühle Ein|X9 Anderes|schalter');
    });

    test('jede Einstellung ist ein Rückgängig-Schritt', () {
      final r = js('''
        M.legeAn('I', 30, 30);
        M.setzeEinstellung('I1', { name: 'Neu' });
        M.setzeEinstellung('I1', { art: 'schalter' });
        var a = M.einstellung('I1').name + ',' + M.einstellung('I1').art;
        M.rueckgaengig();
        var b = M.einstellung('I1').name + ',' + M.einstellung('I1').art;
        M.rueckgaengig();
        var c = M.einstellung('I1').name + ',' + M.einstellung('I1').art;
        M.wiederholen();
        return [a, b, c, M.einstellung('I1').name].join('|');''');
      expect(r, 'Neu,schalter|Neu,taster_schliesser|S1,taster_schliesser|Neu');
    });

    test('Einstellungen gelten nur als Abweichung von der Aufgabe', () {
      final r = js('''
        M.legeAn('I', 30, 30);
        M.setzeEinstellung('I1', { name: 'S1', text: 'Mühle Ein', art: 'taster_schliesser' });
        var leer = JSON.stringify(M.schaltung().einstellungen);
        M.setzeEinstellung('I1', { name: 'A', text: 'B', art: 'schalter' });
        return leer + '|' + JSON.stringify(M.schaltung().einstellungen);''');
      expect(r, 'undefined|{"I1":{"name":"A","text":"B","art":"schalter"}}');
    });

    test('ein umnummeriertes Teil behält seine Einstellungen, die alte Nummer fällt zurück', () {
      final r = js('''
        M.legeAn('I', 30, 30);
        M.setzeEinstellung('I1', { name: 'Mein', art: 'schalter' });
        M.aendereEigenschaften('E1', { nummer: 'I6' });
        var neu = M.legeAn('I', 30, 90);
        return [M.beschriftungVoll('E1'), M.einstellung('I6').art, M.beschriftungVoll(neu), M.einstellung('I1').art,
          JSON.stringify(M.schaltung().einstellungen)].join('|');''');
      expect(
        r,
        'Mein Mühle Ein|schalter|S1 Mühle Ein|taster_schliesser|{"I6":{"name":"Mein","text":"Mühle Ein","art":"schalter"}}',
      );
    });

    test('Einstellungen ändern die Antwort für die Bewertung nicht', () {
      final r = js('''
        M.legeAn('I', 30, 30); M.legeAn('Q', 500, 30); M.verbinde('E1', 'Q1', 0);
        var davor = M.antwort();
        M.setzeEinstellung('I1', { art: 'schalter', name: 'X' });
        return davor === M.antwort();''');
      expect(r, 'true');
    });

    test(
      'ältere Dateien ohne Beschreibung und mit Einstellungen werden gelesen',
      () {
        final r = js(
          '''
        M.lade({ bloecke: [{ id: 'E1', typ: 'I', eingang: 'I2' }],
          einstellungen: { I2: { name: 'Alt', art: 'schalter' }, I9: { name: 'weg' } } });
        var e = M.einstellung('I2');
        return [e.name, e.text, e.art, JSON.stringify(M.schaltung().einstellungen)].join('|');''',
        );
        expect(
          r,
          'Alt|Band Ein|schalter|{"I2":{"name":"Alt","art":"schalter"}}',
        );
      },
    );
  });

  group('Fremde Ein- und Ausgänge', () {
    test('ohne Namen, als Taster (Schließer)', () {
      final r = js('''
        for (var i = 0; i < 5; i++) M.legeAn('I', 30, 30 + i * 60);
        var e = M.einstellung('I5');
        return [M.beschriftung('E5'), e.name, e.art].join('|');''');
      expect(r, '||taster_schliesser');
    });

    test('die Simulation rechnet fremde Eingänge als weitere Taster mit', () {
      final r = js(
        '''
        for (var i = 0; i < 5; i++) M.legeAn('I', 30, 30 + i * 60);
        M.legeAn('Q', 500, 30);
        M.verbinde('E5', 'Q1', 0);
        var netz = LogoSim.uebersetze(M.aufgabeFuerSimulation(), M.schaltung(), true);
        var z = LogoSim.schritt(netz, LogoSim.einschalten(netz, []), 5);
        return [netz.eingaenge.map(function (e) { return e.id; }).join(','), z.aus.join(',')].join('|');''',
      );
      expect(r, 'I1,I2,I3,I4,I5|1,0');
    });

    test('ein fremder Eingang lässt sich benennen und als Schalter einstellen, die Simulation folgt', () {
      final r = js('''
        for (var i = 0; i < 5; i++) M.legeAn('I', 30, 30 + i * 60);
        M.setzeEinstellung('I5', { name: 'S9', art: 'schalter' });
        var sim = M.aufgabeFuerSimulation().eingaenge[4];
        return [M.beschriftungVoll('E5'), sim.id, sim.art].join('|');''');
      expect(r, 'S9|I5|schalter');
    });

    test('die Antwort für die Bewertung betätigt sie nie und ist gültig', () {
      final r = js('''
        for (var i = 0; i < 5; i++) M.legeAn('I', 30, 30 + i * 60);
        M.legeAn('Q', 500, 30); M.legeAn('Q', 500, 90); M.legeAn('Q', 500, 150);
        M.verbinde('E5', 'Q1', 0);
        M.verbinde('E1', 'Q3', 0);
        var a = JSON.parse(M.antwort());
        return JSON.stringify(a);''');
      // Q1 liest einen fremden Eingang (Quelle -(n+1), n = 4, liefert 0), Q3 ist fremd; Q2 bleibt unbeschaltet.
      expect(r, '[[[8,-5,0],[8,0,0],[8,-1,0]],[1,2]]');
    });

    test(
      'Laden nimmt fremde Nummern an, auch als Quelle ohne Eingangsbaustein',
      () {
        final r = js(
          '''
        M.lade({ bloecke: [{ id: 'Q3', typ: 'Q', ein: ['I6'] }] });
        return M.bloecke.map(function (b) { return b.typ + ':' + (b.eingang || b.id); }).join(',');''',
        );
        expect(r, 'I:I6,Q:Q3');
      },
    );

    test('ein gespeicherter Stand mit fremden Nummern wird gelesen, andere Nummern nicht', () {
      final r = js('''
        var ok = E.standLesen(JSON.stringify({ bloecke: [{ id: 'E1', typ: 'I', eingang: 'I5' }, { id: 'Q3', typ: 'Q', ein: ['E1'] }] }), aufgabe);
        var zuviel = E.standLesen(JSON.stringify({ bloecke: [{ id: 'E1', typ: 'I', eingang: 'I9' }] }), aufgabe);
        return [!!ok.schaltung, !!zuviel.fehler].join(',');''');
      expect(r, 'true,true');
    });
  });
}
