import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Der Entwurf der Lehrkraft und der Stand einer Datei (`editor/entwurf.js`),
/// die echte Klasse ohne DOM.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
  });
  tearDownAll(() => js.freigeben());

  group('standLesen und standErzeugen', () {
    test('lesen gibt die Schaltung eines Stands zurück', () {
      final r = js.wert(
        'JSON.stringify(PlanEntwurf.standLesen(JSON.stringify('
        '{plan_stand: 1, schaltung: {bauteile: [], leitungen: []}})))',
      );
      expect(r, contains('"schaltung"'));
    });

    test('lesen nimmt eine bloße Schaltung', () {
      final r = js.wert(
        'JSON.stringify(PlanEntwurf.standLesen(\'{"bauteile":[],"leitungen":[]}\'))',
      );
      expect(r, contains('"schaltung"'));
    });

    test('lesen meldet Text ohne JSON und fremde Dateien', () {
      expect(
        js.wert('PlanEntwurf.standLesen("kein json").fehler'),
        contains('kein gültiges JSON'),
      );
      expect(
        js.wert('PlanEntwurf.standLesen("{\\"a\\": 1}").fehler'),
        contains('keinen Stromlaufplan'),
      );
    });

    test('erzeugen übernimmt den Titel und kopiert die Schaltung', () {
      expect(
        js.wert(
          '(function () { '
          'const s = {bauteile: [], leitungen: []};'
          'const st = PlanEntwurf.standErzeugen({titel: "T"}, s);'
          'return [st.plan_stand, st.titel, st.schaltung === s].join()'
          ' })()',
        ),
        '1,T,false',
      );
    });
  });

  group('Kopf der Aufgabe', () {
    test('die Stufen der Beschriftung stehen an der Aufgabe, sobald sie gesetzt sind', () {
      expect(
        js.wert(
          '(function () { '
          'const e = new PlanEntwurf.Entwurf({});'
          'const vorher = e.aufgabe.beschriftung;'
          'e.setzeStufe("strompfade", "von_hand");'
          'return [vorher, JSON.stringify(e.aufgabe.beschriftung)].join("|")'
          ' })()',
        ),
        '|{"strompfade":"von_hand"}',
      );
    });

    test('der Text eines Betriebsmittels lässt sich setzen und löschen', () {
      expect(
        js.wert(
          '(function () { '
          'const e = new PlanEntwurf.Entwurf({betriebsmittel: [{kennzeichen: "Q1", art: "schuetz"}]});'
          'e.setzeBetriebsmitteltext(0, "Motorschütz");'
          'const mit = e.betriebsmittel[0].text;'
          'e.setzeBetriebsmitteltext(0, "");'
          'return [mit, "text" in e.betriebsmittel[0]].join()'
          ' })()',
        ),
        'Motorschütz,false',
      );
    });

    test('die weiteren zulässigen Arten stehen am Betriebsmittel, ohne eine entfällt das Feld', () {
      expect(
        js.wert(
          '(function () { '
          'const e = new PlanEntwurf.Entwurf({betriebsmittel: [{kennzeichen: "F2", art: "motorschutzrelais"}]});'
          'e.setzeAuchZulaessig(0, ["motorschutzschalter"]);'
          'const mit = e.exportiere().betriebsmittel[0].auch_zulaessig;'
          'e.setzeAuchZulaessig(0, []);'
          'return [mit, "auch_zulaessig" in e.betriebsmittel[0]].join()'
          ' })()',
        ),
        'motorschutzschalter,false',
      );
    });

    test('eine Quelle mit unlesbarer Seite ist ein EntwurfFehler', () {
      expect(
        js.wert(
          '(function () { '
          'const e = new PlanEntwurf.Entwurf({});'
          'try { e.uebernimm({musterloesung: {bauteile: [{id: "B1", typ: "gibtsnicht", x: 0, y: 0}], leitungen: []}}); return "kein Fehler"; }'
          ' catch (f) { return [f instanceof PlanEntwurf.EntwurfFehler, f.message.indexOf("Musterlösung") === 0].join() }'
          ' })()',
        ),
        'true,true',
      );
    });
  });

  group('Entwurf', () {
    test('liest nur bekannte Typen der Felder, der Rest geht durch', () {
      expect(
        js.wert(
          '(function () { '
          'const e = new PlanEntwurf.Entwurf({titel: 5, aufgabentext: "A", '
          'anforderungen: [1]});'
          'return [e.titel === "", e.aufgabentext, JSON.stringify(e.rest)].join("|")'
          ' })()',
        ),
        'true|A|{"anforderungen":[1]}',
      );
    });

    test('exportiere kennzeichnet den Entwurf und trägt beide Pläne', () {
      expect(
        js.wert(
          '(function () { '
          'const o = new PlanEntwurf.Entwurf({titel: "T"}).exportiere();'
          'return [o.entwurf, o.titel, Array.isArray(o.ausgangsstellung.bauteile), '
          'Array.isArray(o.musterloesung.leitungen)].join()'
          ' })()',
        ),
        'true,T,true,true',
      );
    });

    test('uebernimm meldet, was sich geändert hat', () {
      expect(
        js.wert(
          '(function () { '
          'const e = new PlanEntwurf.Entwurf({titel: "A"});'
          'const r = e.uebernimm({titel: "B"});'
          'return [r.felder.join(), r.seiten.eigen, r.seiten.muster, e.titel].join("|")'
          ' })()',
        ),
        'felder|false|false|B',
      );
    });

    test(
      'uebernimm lässt den Entwurf unverändert, wenn ein Plan nicht lädt',
      () {
        expect(
          js.wert(
            '(function () { '
            'const e = new PlanEntwurf.Entwurf({titel: "A"});'
            'let msg = "";'
            'try { e.uebernimm({titel: "B", ausgangsstellung: '
            '{bauteile: [{id: "B1", typ: "gibtsnicht", x: 0, y: 0}], leitungen: []}}); }'
            'catch (f) { msg = f.message; }'
            'return [e.titel, msg.indexOf("Vorgabe") === 0].join()'
            ' })()',
          ),
          'A,true',
        );
      },
    );

    test('schluessel ändert sich mit dem Titel', () {
      expect(
        js.wert(
          '(function () { '
          'const e = new PlanEntwurf.Entwurf({titel: "A"});'
          'const a = e.schluessel(); e.uebernimm({titel: "B"});'
          'return a !== e.schluessel()'
          ' })()',
        ),
        isTrue,
      );
    });

    test('der Editor führt dieselbe Klasse', () {
      expect(js.wert('typeof PlanEntwurf.Entwurf'), 'function');
    });
  });

  group('Eingabeprüfung der Eigenschaften', () {
    test('kennzeichenFormFehler', () {
      expect(js.wert('PlanBeschriftung.kennzeichenFormFehler("", "")'), '');
      expect(
        js.wert('PlanBeschriftung.kennzeichenFormFehler("", "1")'),
        contains('Kennbuchstabe'),
      );
      expect(
        js.wert('PlanBeschriftung.kennzeichenFormFehler("K", "")'),
        contains('Zählnummer'),
      );
      expect(
        js.wert('PlanBeschriftung.kennzeichenFormFehler("K", "a")'),
        contains('Ziffern'),
      );
      expect(js.wert('PlanBeschriftung.kennzeichenFormFehler("K", "12")'), '');
    });

    test('zeitLesen', () {
      expect(js.wert('PlanBeschriftung.zeitLesen(" 2,5 ").wert'), 2.5);
      expect(js.wert('PlanBeschriftung.zeitLesen("").wert'), isNull);
      expect(js.wert('PlanBeschriftung.zeitLesen("").fehler'), '');
      expect(js.wert('PlanBeschriftung.zeitLesen("0").fehler'), isNotEmpty);
      expect(js.wert('PlanBeschriftung.zeitLesen("x").fehler'), isNotEmpty);
    });
  });
}
