// Der Stand einer Lösung als Text (Datei und Zwischenablage) und der Entwurf
// der Lehrkraft, geprüft an den reinen Funktionen von `editor.js`: Sie laufen
// ohne Oberfläche in QuickJS. Die Menüs und Knöpfe selbst prüft nur ein
// Browser; hier steht, was sich ohne ihn prüfen lässt. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:path/path.dart' as p;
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
    expect(r.text, 'object');
  });
  tearDownAll(() => engine.freigeben());

  String lies(String pfad) =>
      File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

  /// Wertet [ausdruck] aus; die Aufgabe steht als `aufgabe`, eine Lösung als
  /// `schaltung`, `E` ist `LogoEditor._modell`.
  String js(String name, String ausdruck) {
    final aufgabe = lies(p.join(_beispiel, 'aufgabe.json'));
    final schaltung = lies(p.join(_beispiel, 'loesungen', '$name.json'));
    final r = engine.auswerten(
      '(function(){ var E = LogoEditor._modell;'
      ' var aufgabe = ${jsonEncode(jsonDecode(aufgabe))};'
      ' var schaltung = ${jsonEncode(jsonDecode(schaltung))};'
      ' return $ausdruck; })()',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return r.text;
  }

  group('Stand als Text', () {
    for (final name in [
      'richtig_selbsthaltung',
      'richtig_negiert',
      'richtig_eingangsbausteine',
      'schwingt',
      'leer',
    ]) {
      test('Hin- und Rückweg über den Text ergibt denselben Stand: $name', () {
        // Dieselben Schritte wie „In Zwischenablage kopieren“ und „Aus
        // Zwischenablage laden“.
        final r = js(name, '''(function(){
          var text = E.standAlsText(E.standErzeugen(aufgabe, schaltung));
          var gelesen = E.standLesen(text, aufgabe);
          if (gelesen.fehler) return 'Fehler: ' + gelesen.fehler;
          return JSON.stringify(gelesen.schaltung) === JSON.stringify(schaltung) ? 'gleich' : 'verschieden';
        })()''');
        expect(r, 'gleich');
      });

      test('Hin- und Rückweg über die HTML-Datei ergibt denselben Stand: '
          '$name', () {
        final r = js(name, '''(function(){
          var seite = E.seiteAlsHtml(aufgabe.titel, '/* Editor */', E.standErzeugen(aufgabe, schaltung));
          var gelesen = E.standLesen(seite, aufgabe);
          if (gelesen.fehler) return 'Fehler: ' + gelesen.fehler;
          return JSON.stringify(gelesen.schaltung) === JSON.stringify(schaltung) ? 'gleich' : 'verschieden';
        })()''');
        expect(r, 'gleich');
      });
    }

    test('Text einer anderen Aufgabe wird abgewiesen', () {
      final r = js('richtig_selbsthaltung', '''(function(){
        var stand = E.standErzeugen(aufgabe, schaltung);
        stand.titel = 'Andere Aufgabe';
        return E.standLesen(E.standAlsText(stand), aufgabe).fehler || 'kein Fehler';
      })()''');
      expect(r, contains('gehört zur Aufgabe'));
    });

    test('Beliebiger Text aus der Zwischenablage wird abgewiesen', () {
      final r = js('leer', '''(function(){
        return [E.standLesen('Hallo Welt', aufgabe).fehler, E.standLesen('', aufgabe).fehler].join('|');
      })()''');
      expect(r, contains('keine gespeicherte Lösung'));
      expect(r.split('|').every((t) => t.isNotEmpty), isTrue);
    });
  });

  group('Entwurf', () {
    test('der Schalter zwischenablage geht durch, Vorgabe ist aus', () {
      final r = js('leer', '''(function(){
        var an = new E.Entwurf({ anzeige: { feedback: true, zwischenablage: true } }).exportiere().anzeige;
        var aus = new E.Entwurf({}).exportiere().anzeige;
        return JSON.stringify([an, aus]);
      })()''');
      expect(jsonDecode(r), [
        {
          'feedback': true,
          'musterloesung': false,
          'export': false,
          'zwischenablage': true,
        },
        {
          'feedback': false,
          'musterloesung': false,
          'export': false,
          'zwischenablage': false,
        },
      ]);
    });
  });

  group('Änderung der KI am offenen Entwurf', () {
    // Ein Entwurf mit einem Eingang, einem NICHT und einem Ausgang auf der
    // Musterlösung; die Ausgangsstellung ist leer.
    const entwurf = '''{
      entwurf: true, titel: 'Alt', aufgabentext: 'Text',
      eingaenge: [{ id: 'I1', name: 'S1', text: 'Ein', art: 'schalter' }],
      ausgaenge: [{ id: 'Q1', name: 'M1' }],
      notiz: 'alt', anforderungen: [{ id: 'a' }],
      musterloesung: { bloecke: [
        { id: 'E1', typ: 'I', eingang: 'I1', x: 30, y: 40 },
        { id: 'B001', typ: 'NOT', ein: ['E1'], x: 150, y: 40 },
        { id: 'Q1', typ: 'Q', ein: ['B001'], x: 300, y: 40 } ] } }''';

    /// Wertet [ausdruck] aus; `e` ist ein Entwurf aus [entwurf], `m` das Modell
    /// seiner Musterlösung, `e.uebernimm` die Änderung der KI.
    dynamic werte(String ausdruck) {
      final r = engine.auswerten(
        '(function(){ var E = LogoEditor._modell;'
        ' var e = new E.Entwurf($entwurf);'
        ' var m = e.seiten.finde("muster").modell;'
        ' return JSON.stringify($ausdruck); })()',
      );
      expect(r.istFehler, isFalse, reason: r.text);
      return jsonDecode(r.text);
    }

    test(
      'ein Baustein ohne Position bekommt eine freie Stelle, nichts rückt',
      () {
        final r = werte('''(function(){
        var vorher = m.schaltung().bloecke;
        var neu = JSON.parse(JSON.stringify(e.exportiere()));
        neu.musterloesung.bloecke.push({ id: 'B002', typ: 'AND', ein: ['E1', 'B001'] });
        neu.musterloesung.bloecke.push({ id: 'B003', typ: 'OR', ein: ['E1', 'B001'] });
        var erg = e.uebernimm(neu);
        var nachher = m.schaltung().bloecke;
        function kasten(b) { var g = m.geometrie(b.id); return { x0: g.x, y0: g.y, x1: g.x + g.w, y1: g.y + g.h }; }
        var ueberlappt = [];
        for (var i = 0; i < nachher.length; i++) for (var k = i + 1; k < nachher.length; k++) {
          var a = kasten(nachher[i]), b = kasten(nachher[k]);
          if (a.x0 < b.x1 && b.x0 < a.x1 && a.y0 < b.y1 && b.y0 < a.y1) ueberlappt.push(nachher[i].id + '/' + nachher[k].id);
        }
        var bewegt = vorher.filter(function (v) { var n = nachher.filter(function (b) { return b.id === v.id; })[0]; return n.x !== v.x || n.y !== v.y; }).map(function (b) { return b.id; });
        return { ueberlappt: ueberlappt, bewegt: bewegt, neu: erg.seiten.muster.neu, ids: erg.seiten.muster.ids,
                 mitPosition: nachher.every(function (b) { return isFinite(b.x) && isFinite(b.y); }) };
      })()''') as Map;
        expect(r['ueberlappt'], isEmpty);
        expect(r['bewegt'], isEmpty);
        expect(r['neu'], 2);
        expect(r['ids'], ['B002', 'B003']);
        expect(r['mitPosition'], isTrue);
      },
    );

    test('Bausteine, die der Entwurf ohne Position nennt, behalten ihre', () {
      final r = werte('''(function(){
        var neu = JSON.parse(JSON.stringify(e.exportiere()));
        neu.musterloesung.bloecke.forEach(function (b) { delete b.x; delete b.y; });
        var erg = e.uebernimm(neu);
        return { bloecke: m.schaltung().bloecke.map(function (b) { return [b.id, b.x, b.y]; }),
                 ids: erg.seiten.muster.ids, schritt: m.kannRueckgaengig() };
      })()''') as Map;
      expect(r['bloecke'], [
        ['E1', 30, 40],
        ['B001', 150, 40],
        ['Q1', 300, 40],
      ]);
      expect(r['ids'], isEmpty);
      expect(r['schritt'], isFalse, reason: 'nichts geändert: kein Schritt');
    });

    test('die Schaltung kommt als ein Rückgängig-Schritt je Seite', () {
      final r = werte('''(function(){
        var vor = JSON.stringify(m.schaltung());
        var neu = JSON.parse(JSON.stringify(e.exportiere()));
        neu.musterloesung.bloecke.splice(1, 1);
        neu.musterloesung.bloecke[1].ein = ['E1'];
        neu.musterloesung.bloecke.push({ id: 'B002', typ: 'NOT', ein: ['E1'], x: 150, y: 140 });
        var erg = e.uebernimm(neu);
        var mitte = JSON.stringify(m.schaltung());
        m.rueckgaengig();
        var nach = JSON.stringify(m.schaltung());
        return { s: erg.seiten.muster, geaendert: mitte !== vor, zurueck: nach === vor, nochEiner: m.kannRueckgaengig(),
                 ausgang: e.seiten.finde('eigen').modell.kannRueckgaengig() };
      })()''') as Map;
      expect(r['s'], {
        'neu': 1,
        'geaendert': 1,
        'entfernt': 1,
        'ids': ['Q1', 'B002'],
      });
      expect(r['geaendert'], isTrue);
      expect(r['zurueck'], isTrue);
      expect(r['nochEiner'], isFalse);
      expect(r['ausgang'], isFalse);
    });

    test('Titel, Texte, Definitionen und übrige Felder werden ersetzt', () {
      final r = werte('''(function(){
        var neu = JSON.parse(JSON.stringify(e.exportiere()));
        neu.titel = 'Neu'; neu.aufgabentext = 'Anderer Text';
        neu.eingaenge[0].name = 'S9'; neu.ausgaenge = [{ id: 'Q1', name: 'Motor' }];
        neu.notiz = 'neu'; delete neu.anforderungen;
        neu.anzeige.feedback = true;
        var erg = e.uebernimm(neu);
        var aus = e.exportiere();
        return { felder: erg.felder, titel: aus.titel, text: aus.aufgabentext, ein: aus.eingaenge[0].name,
                 aus: aus.ausgaenge[0].name, notiz: aus.notiz, anf: 'anforderungen' in aus,
                 feedback: aus.anzeige.feedback, aufgabeNotiz: e.aufgabe.notiz, aufgabeAnf: 'anforderungen' in e.aufgabe,
                 aufgabeTitel: e.aufgabe.titel };
      })()''') as Map;
      expect(
        r['felder'],
        containsAll([
          'titel',
          'aufgabentext',
          'schalter',
          'ein- und ausgaenge',
          'rest',
        ]),
      );
      expect(r['titel'], 'Neu');
      expect(r['text'], 'Anderer Text');
      expect(r['ein'], 'S9');
      expect(r['aus'], 'Motor');
      expect(r['notiz'], 'neu');
      expect(r['anf'], isFalse);
      expect(r['feedback'], isTrue);
      expect(
        r['aufgabeNotiz'],
        'neu',
        reason: 'die Aufgabe der Simulation sieht es auch',
      );
      expect(r['aufgabeAnf'], isFalse);
      expect(r['aufgabeTitel'], 'Neu');
    });

    test('ein Entwurf ohne Musterlösung leert die Seite, Unbekanntes wird gemeldet', () {
      final r = werte('''(function(){
        var erg = e.uebernimm({ titel: 'Nur Titel', ausgangsstellung: { bloecke: [{ id: 'E9', typ: 'I', eingang: 'I9', x: 0, y: 0 }] } });
        return { entfernt: erg.seiten.muster.entfernt, leer: m.bloecke.length, hinweise: erg.hinweise };
      })()''') as Map;
      expect(r['entfernt'], 3);
      expect(r['leer'], 0);
      expect(r['hinweise'], [contains('I9')]);
    });
  });

  group('Beschriftung von Ein- und Ausgängen', () {
    test('Kopfzeile aus Name und Bedeutung, ohne Nummer', () {
      final r = js('leer', '''(function(){
        var m = E.neu(aufgabe);
        m.lade(aufgabe.ausgangsstellung);
        return JSON.stringify([m.beschriftung('E1'), m.beschriftung('Q1'), m.beschriftung('Q2')]);
      })()''');
      expect(jsonDecode(r), ['S1 Mühle Ein', 'M1 Mühle', 'M2 Zuführband']);
    });

    test('ohne Bedeutung nur der Name, ohne beides nichts, kein Doppeltes', () {
      final r = js('leer', '''(function(){
        var a = { eingaenge: [{ id: 'I1', name: 'S1', art: 'schalter' }, { id: 'I2', text: 'Nur Text', art: 'schalter' }, { id: 'I3', art: 'schalter' }],
                  ausgaenge: [{ id: 'Q1', name: 'M1' }] };
        var m = E.neu(a);
        m.lade({ bloecke: [
          { id: 'E1', typ: 'I', eingang: 'I1', x: 0, y: 0 }, { id: 'E2', typ: 'I', eingang: 'I2', x: 0, y: 100 },
          { id: 'E3', typ: 'I', eingang: 'I3', x: 0, y: 200 }, { id: 'Q1', typ: 'Q', ein: [null], x: 300, y: 0 } ] });
        return JSON.stringify(['E1', 'E2', 'E3', 'Q1'].map(function (id) { return m.beschriftung(id); }));
      })()''');
      expect(jsonDecode(r), ['S1', 'Nur Text', '', 'M1']);
    });

    test('lange Kopfzeilen werden gekürzt, der volle Text bleibt', () {
      final r = js('leer', '''(function(){
        var a = { eingaenge: [{ id: 'I1', name: 'S1', text: 'Sehr lange Bedeutung', art: 'schalter' }], ausgaenge: [] };
        var m = E.neu(a);
        m.lade({ bloecke: [{ id: 'E1', typ: 'I', eingang: 'I1', x: 0, y: 0 }] });
        return JSON.stringify([m.beschriftung('E1'), m.beschriftungVoll('E1'), m.geometrie('E1').sperr.length, m.geometrie('E1').unten - m.geometrie('E1').y - m.geometrie('E1').h]);
      })()''');
      final werte = jsonDecode(r) as List;
      expect((werte[0] as String).length, 16);
      expect(werte[0], endsWith('…'));
      expect(werte[1], 'S1 Sehr lange Bedeutung');
      expect(werte[2], 2, reason: 'Kasten und Kopfzeile, kein Schaltverhalten');
      expect(werte[3], 0, reason: 'Leitungen dürfen unter dem Kasten laufen');
    });
  });
}
