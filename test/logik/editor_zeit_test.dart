import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

/// Die Zeitfunktionen im Logikeditor, mit Ersatz-DOM: Parameter, Fenster,
/// Simulation mit von Hand gestellter Zeit, Uhr und Erstellmodus.
void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden(_dateien);
    js.ausfuehren(_helfer);
  });

  tearDown(() => js.freigeben());

  group('Parameter', () {
    test('neuer Baustein bekommt Vorgaben, die Speichern, Laden, '
        'Rückgängig und den Stand überstehen', () {
      js.ausfuehren('''
        var m = LogoEditor._modell.neu(aufgabe());
        var id = m.legeAn('EAV', 100, 100);
        m.setzeParameter(id, { th: 90000, tl: 10 });
        var zweites = LogoEditor._modell.neu(aufgabe());
        zweites.lade(JSON.parse(JSON.stringify(m.schaltung())));
        var stand = LogoEditor.standErzeugen(aufgabe(), m.schaltung());
      ''');
      expect(js.wert('m.schaltung().bloecke[0].par'), {'th': 90000, 'tl': 10});
      expect(js.wert('zweites.schaltung()'), js.wert('m.schaltung()'));
      expect(js.wert('stand.schaltung.bloecke[0].par'), {
        'th': 90000,
        'tl': 10,
      });
      js.ausfuehren('m.rueckgaengig();');
      expect(js.wert('m.schaltung().bloecke[0].par'), {'th': 5000, 'tl': 3000});
      js.ausfuehren('m.wiederholen();');
      expect(js.wert('m.schaltung().bloecke[0].par.th'), 90000);
    });

    test('die Antwort trägt die Parameter', () {
      js.ausfuehren('''
        var m = LogoEditor._modell.neu(aufgabe());
        m.legeAn('TREPPE', 100, 100);
      ''');
      expect(js.wert('m.antwort()'), contains('60000,15000,1000'));
    });

    test('ohne Freigabe sind die Typen unbekannt', () {
      js.ausfuehren('''
        var m = LogoEditor._modell.neu(aufgabe({ zeitbausteine: false }));
        var neu = m.legeAn('EAV', 100, 100);
        m.lade({ bloecke: [{ id: 'B001', typ: 'EAV', ein: [null], par: { th: 1000, tl: 0 } }] });
      ''');
      expect(js.wert('neu'), isNull);
      expect(js.wert('m.schaltung().bloecke'), isEmpty);
    });

    test('eine gesperrte Vorgabe erlaubt keine neuen Parameter', () {
      js.ausfuehren('''
        var a = aufgabe({ vorgabe_gesperrt: true, ausgangsstellung: eav(5000, 0) });
        var m = LogoEditor._modell.neu(a);
        m.lade(a.ausgangsstellung);
        var geaendert = m.setzeParameter('B001', { th: 1000, tl: 0 });
        var anders = eav(1000, 0);
      ''');
      expect(js.wert('geaendert'), false);
      expect(js.wert('m.vorgabeAbweichung(anders)'), contains('B001'));
      expect(js.wert('m.vorgabeAbweichung(a.ausgangsstellung)'), isNull);
    });
  });

  group('Fenster der Eigenschaften', () {
    test('die Einheit rechnet verlustfrei um', () {
      js.ausfuehren('''
        oeffne('EAV', { th: 90000, tl: 10 });
        waehle('th-einheit', 'min');
      ''');
      expect(js.wert("feld('th').value"), '1,5');
      js.ausfuehren("waehle('th-einheit', 's'); waehle('th-einheit', 'h');");
      js.ausfuehren("waehle('th-einheit', 's'); ok();");
      expect(js.wert('uebernommen'), {'th': 90000, 'tl': 10});
    });

    test('Fehler stehen am Feld und nichts wird übernommen', () {
      js.ausfuehren('''
        oeffne('TAKT', { th: 1000, tl: 1000 });
        feld('th').value = '0,05';
        feld('tl').value = 'abc';
        ok();
      ''');
      expect(js.wert("feld('tl-fehler').textContent"), contains('Zahl'));
      js.ausfuehren("feld('tl').value = '1'; ok();");
      expect(
        js.wert("feld('th-fehler').textContent"),
        'TH muss mindestens 100 ms sein.',
      );
      expect(js.wert('uebernommen'), isNull);
    });

    test('die Vorgabe der Vorwarnung folgt der Einheit von T', () {
      js.ausfuehren('''
        oeffne('TREPPE', LogoZeitEigenschaften.vorgabePar('TREPPE'));
        waehle('t-einheit', 's');
        waehle('t-einheit', 'h');
      ''');
      expect(js.wert("[feld('tv').value, feld('tv-einheit').value]"), [
        '15',
        'min',
      ]);
      expect(js.wert("[feld('tvl').value, feld('tvl-einheit').value]"), [
        '1',
        'min',
      ]);
    });

    test('eine selbst gewählte Vorwarnung bleibt', () {
      js.ausfuehren('''
        oeffne('TREPPE', { t: 60000, tv: 7000, tvl: 500 });
        waehle('t-einheit', 's');
      ''');
      expect(js.wert("feld('tv').value"), '7');
    });

    test('Wochenschaltuhr und Jahresschaltuhr', () {
      js.ausfuehren('''
        oeffne('WOCHE', LogoZeitEigenschaften.vorgabePar('WOCHE'));
        feld('n0-tag6').checked = true;
        feld('impuls').checked = true;
        ok();
      ''');
      expect(js.wert('uebernommen.nocken[0].tage'), [1, 2, 3, 4, 5, 6]);
      expect(js.wert('uebernommen.nocken[1]'), isNull);
      expect(js.wert('uebernommen.impuls'), true);
      js.ausfuehren('''
        oeffne('JAHR', LogoZeitEigenschaften.vorgabePar('JAHR'));
        feld('ein').value = '';
        ok();
      ''');
      expect(js.wert("feld('ein-fehler').textContent"), contains('Ein-Datum'));
    });

    test('Jahresschaltuhr: monatlich setzt jährlich und hält es fest', () {
      js.ausfuehren('''
        oeffne('JAHR', { ein: '2026-01-10', aus: '2027-01-20', jaehrlich: false, monatlich: false, impuls: false });
        feld('monatlich').checked = true;
        ausloesen(feld('monatlich'), 'change');
      ''');
      expect(
        js.wert("[feld('jaehrlich').checked, feld('jaehrlich').disabled]"),
        [true, true],
      );
      js.ausfuehren('ok();');
      expect(js.wert('[uebernommen.jaehrlich, uebernommen.monatlich]'), [
        true,
        true,
      ]);
      expect(js.wert("LogoZeitEigenschaften.parZeilen('JAHR', uebernommen)"), [
        '10.–20. monatlich',
        '2026–2027',
      ]);
      expect(
        js.wert(
          "LogoZeitEigenschaften.parZeilen('JAHR', "
          "Object.assign({}, uebernommen, { aus: '2026-01-20', impuls: true }))",
        ),
        ['10. monatlich, Impuls', '2026'],
      );
      js.ausfuehren('''
        feld('monatlich').checked = false;
        ausloesen(feld('monatlich'), 'change');
      ''');
      expect(js.wert("feld('jaehrlich').disabled"), false);
    });

    test('die Zeilen unter dem Baustein', () {
      expect(
        js.wert(
          "LogoZeitEigenschaften.parZeilen('WOCHE', "
          "LogoZeitEigenschaften.vorgabePar('WOCHE'))",
        ),
        ['Mo–Fr 08:00–17:00'],
      );
      expect(
        js.wert("LogoZeitEigenschaften.parZeilen('EAV', { th: 5000, tl: 0 })"),
        ['TH 5 s', 'TL 0 s'],
      );
    });
  });

  group('Simulation', () {
    test('die Zeit läuft mit dem Takt, die Restzeit steht am Baustein', () {
      js.ausfuehren("starte(eav(5000, 0)); druecke('I1');");
      expect(js.wert("an('Q1')"), false);
      expect(js.wert('rest()'), 'noch 5,0 s');
      js.ausfuehren('vor(3000); takt();');
      expect(js.wert('rest()'), 'noch 2,0 s');
      expect(js.wert("klasse('le-restzeit').textContent"), 'B001 · noch 2,0 s');
      js.ausfuehren('vor(2000); takt();');
      expect(js.wert("an('Q1')"), true);
      expect(js.wert('rest()'), isNull);
    });

    test('Loslassen nach Fristablauf vor dem nächsten Takt verliert den '
        'Ablauf nicht', () {
      js.ausfuehren('''
        starte(eavMitSpeicher(5000));
        druecke('I1'); vor(5050); loslassen('I1');
      ''');
      expect(js.wert("an('Q1')"), true);
    });

    test('die Uhr läuft, auch wenn nichts aussteht', () {
      js.ausfuehren('starte(eav(5000, 0));');
      expect(js.wert('uhrText()'), 'Mo 02.03.2026 07:59:00');
      js.ausfuehren('vor(61000); takt();');
      expect(js.wert('uhrText()'), 'Mo 02.03.2026 08:00:01');
    });

    test('Uhr stellen lässt laufende Zeiten ungestört, Zurücksetzen behält '
        'die Uhr', () {
      js.ausfuehren('''
        starte(eav(5000, 0));
        druecke('I1'); vor(1000); takt();
        stelleUhr('2030-01-01', '12:00:00');
      ''');
      expect(js.wert('rest()'), 'noch 4,0 s');
      expect(js.wert('uhrText()'), 'Di 01.01.2030 12:00:00');
      js.ausfuehren('zuruecksetzen();');
      expect(js.wert('rest()'), isNull);
      expect(js.wert('uhrText()'), 'Di 01.01.2030 12:00:00');
    });

    test('Impuls der Schaltuhr: beim Beginn und beim Stellen genau auf die '
        'Zeit, nicht beim Überspringen', () {
      js.ausfuehren("starte(wocheMitSpeicher(), '2026-03-02T07:00:00');");
      js.ausfuehren("stelleUhr('2026-03-02', '09:00:00');");
      expect(js.wert("an('Q1')"), false);
      js.ausfuehren("stelleUhr('2026-03-03', '08:00:00');");
      expect(js.wert("an('Q1')"), true);
      js.ausfuehren('editor.beende();');
      js.ausfuehren("starte(wocheMitSpeicher(), '2026-03-02T08:00:00');");
      expect(js.wert("an('Q1')"), true);
    });

    test('der Impuls kommt auch durch laufende Zeit', () {
      js.ausfuehren("starte(wocheMitSpeicher(), '2026-03-02T07:59:59');");
      js.ausfuehren('vor(1500); takt();');
      expect(js.wert("an('Q1')"), true);
    });

    test('derselbe Keim gibt dieselbe Zufallszeit', () {
      js.ausfuehren("starte(zufall()); druecke('I1');");
      final erste = js.wert('rest()');
      js.ausfuehren("editor.beende(); starte(zufall()); druecke('I1');");
      expect(js.wert('rest()'), erste);
    });

    test('der Takt endet mit der Simulation, beim Seitenwechsel und beim '
        'Abbau', () {
      js.ausfuehren(
        'starte(eav(5000, 0), null, '
        "{ anzeige: { musterloesung: true }, musterloesung: eav(1000, 0) });",
      );
      expect(js.wert('laufend'), 1);
      js.ausfuehren("editor.modus('bearbeiten');");
      expect(js.wert('laufend'), 0);
      js.ausfuehren("editor.modus('simulation'); editor.seite('muster');");
      expect(js.wert('laufend'), 0);
      js.ausfuehren("editor.modus('simulation'); editor.beende();");
      expect(js.wert('laufend'), 0);
    });

    test('ohne Freigabe gibt es weder Uhr noch Takt noch Gruppe', () {
      js.ausfuehren('starte({ bloecke: [] }, null, { zeitbausteine: false });');
      expect(js.wert('laufend'), 0);
      expect(js.wert("klasse('le-uhr')"), isNull);
      expect(js.wert("klasse('le-zeitgruppe')"), isNull);
    });

    test('mit fremdeWerte kein Takt und keine Uhr, die Restzeiten kommen vom '
        'Host', () {
      js.ausfuehren('''
        baue(aufgabe({ ausgangsstellung: eav(5000, 0) }), { fremdeWerte: true });
        editor.setzeWerte({ I1: 1, B001: 0, Q1: 0 }, { B001: 2500 });
      ''');
      expect(js.wert('laufend'), 0);
      expect(js.wert("klasse('le-uhr')"), isNull);
      expect(js.wert('rest()'), 'noch 2,5 s');
    });

    test('ein Gegenbeispiel mit Zeitpunkten wird nachgespielt', () {
      js.ausfuehren('''
        var netz = LogoSim.uebersetze(aufgabe(), eav(5000, 0), true);
        var z = LogoZeitSteuerung.spiele(netz, [
          { bei: 0, uhr: 1000, text: 'Einschalten', ein: [], aus: [], stellen: null },
          { bei: 1, uhr: 2000, text: 'S1', ein: ['I1'], aus: [], stellen: null },
          { bei: 4, uhr: 5000, text: '', ein: [], aus: [], stellen: null },
          { bei: 6, uhr: 7000, text: '', ein: [], aus: [], stellen: null },
        ], LogoSim.namensraum(aufgabe()));
      ''');
      expect(js.wert('z.map((x) => x.aus[0])'), [0, 0, 0, 1]);
      expect(js.wert('z.map((x) => x.uhr)'), [1000, 2000, 5000, 7000]);
      expect(js.wert('z[2].rest'), {'B001': 2000});
    });
  });

  group('Hilfe', () {
    // Rechtsklick auf `ziel`; liefert die Einträge des Menüs.
    const rechtsklick = r'''
      function rechtsklick(ziel, x, y) {
        ausloesen(ziel, 'contextmenu', { clientX: x || 0, clientY: y || 0 });
        return alle(document.body, (e) => e.classList.contains('le-menue-eintrag'));
      }
      function aufKnoten(id) {
        const b = editor.schaltung().bloecke.find((k) => k.id === id);
        return rechtsklick(klasse('le-svg'), b.x + 10, b.y + 10);
      }
      const texte = (liste) => liste.map((e) => e.textContent);
    ''';
    const titel = "klasse('le-dialog-titel').textContent";

    test('Rechtsklick in der Leiste zeigt die Hilfe mit Bild', () {
      js.ausfuehren('''
        $rechtsklick
        baue(aufgabe());
        var eintrag = alle(container, (e) => e.getAttribute('data-typ') === 'TREPPE')[0];
        var menue = rechtsklick(eintrag);
        var namen = texte(menue);
        ausloesen(menue[0], 'click');
      ''');
      expect(js.wert('namen'), ['Hilfe']);
      expect(js.wert(titel), 'Treppenlichtschalter');
      expect(js.wert("!!klasse('le-hilfe-bild')"), true);
      expect(js.wert("!!klasse('le-zeitdiagramm')"), true);
    });

    test('in der Simulation gibt es die Hilfe am Baustein, aber kein Menü am '
        'Eingang', () {
      js.ausfuehren('''
        $rechtsklick
        starte(eav(5000, 0));
        var amEingang = texte(aufKnoten('E1'));
        var menue = aufKnoten('B001');
        var amBaustein = texte(menue);
        ausloesen(menue[0], 'click');
      ''');
      expect(js.wert('amEingang'), isEmpty);
      expect(js.wert('amBaustein'), ['Hilfe']);
      expect(js.wert(titel), 'Ein-/Ausschaltverzögerung');
    });

    test('das Fenster der Eigenschaften enthält die Hilfe zugeklappt', () {
      js.ausfuehren('''
        $rechtsklick
        baue(aufgabe({ ausgangsstellung: eav(5000, 0) }));
        var menue = aufKnoten('B001');
        ausloesen(menue.find((e) => e.textContent === 'Eigenschaften'), 'click');
        var klappe = klasse('le-hilfe-klappe');
      ''');
      expect(js.wert("klappe.getAttribute('open')"), isNull);
      expect(js.wert("!!klappe.querySelector('.le-hilfe-bild')"), true);
      expect(js.wert("!!klasse('le-zeitform')"), true);
    });
  });

  group('am Editor', () {
    test('Enter öffnet die Eigenschaften, „OK“ übernimmt sie, Strg+Z nimmt '
        'sie zurück', () {
      js.ausfuehren('''
        baue(aufgabe({ ausgangsstellung: eav(5000, 0) }));
        var b = editor.schaltung().bloecke[1];
        var maus = { pointerId: 1, button: 0, clientX: b.x + 10, clientY: b.y + 10, timeStamp: 0 };
        ausloesen(knoten('B001'), 'pointerdown', maus);
        ausloesen(klasse('le-svg'), 'pointerup', maus);
        ausloesen(klasse('le-wurzel'), 'keydown', { key: 'Enter' });
        var form = klasse('le-zeitform');
        alle(form, (e) => /-th\$/.test(e.id || ''))[0].value = '2';
        ausloesen(form, 'submit');
      ''');
      expect(js.wert('editor.schaltung().bloecke[1].par.th'), 2000);
      expect(
        js.wert(
          "alle(knoten('B001'), (e) => e.textContent === 'TH 2 s').length",
        ),
        1,
      );
      js.ausfuehren(
        "ausloesen(klasse('le-wurzel'), 'keydown', { key: 'z', ctrlKey: true });",
      );
      expect(js.wert('editor.schaltung().bloecke[1].par.th'), 5000);
    });

    for (final (art, anforderung) in [
      (
        'mit Zeitpunkten',
        "{ id: 'a', text: 'A', art: 'zeitablauf', punkte: 1, beginn: '2026-03-02T08:00:00', "
            "ablauf: [{ bei: 1, ein: ['S1'] }], erwartet: [{ von: 2, bis: 3, gilt: 'H1' }] }",
      ),
      (
        'der Suche',
        "{ id: 'a', text: 'A', art: 'immer', punkte: 1, ausdruck: 'nicht H1' }",
      ),
    ]) {
      test('die Wiedergabe eines Gegenbeispiels $art geht bis zum letzten '
          'Schritt', () {
        js.ausfuehren('''
          baue(aufgabe({ ausgangsstellung: eav(5000, 0), anzeige: { feedback: true }, anforderungen: [$anforderung] }));
          var bericht = editor.pruefe();
          ausloesen(alle(container, (e) => e.getAttribute('data-zeile') === '1')[0], 'click');
          var weiter = alle(container, (e) => e.tagName === 'BUTTON' && e.textContent === 'Weiter')[0];
          for (let i = 0; i < 20 && !weiter.disabled; i++) ausloesen(weiter, 'click');
        ''');
        expect(js.wert('bericht.ergebnisse[1].erfuellt'), false);
        expect(js.wert('editor.modus()'), 'simulation');
        expect(js.wert('weiter.disabled'), true);
        expect(js.wert('laufend'), 0);
        expect(js.wert("klasse('le-wd-text').textContent"), isNot(isEmpty));
        // Die Wiedergabe der Suche kennt keine Uhrzeit und zeigt keine.
        expect(js.wert("klasse('le-uhr').hidden"), art != 'mit Zeitpunkten');
        expect(js.wert("an('Q1')"), art != 'mit Zeitpunkten');
      });
    }
  });

  group('Erstellmodus', () {
    test('„Zeitfunktionen“ lässt sich mit liegendem Zeitbaustein nicht '
        'ausschalten', () {
      js.ausfuehren('''
        baue({ zeitbausteine: true, musterloesung: eav(5000, 0) }, { modus: 'erstellen' });
        var schalter = alle(container, (e) => e.tagName === 'INPUT' && /-zeit\$/.test(e.id || ''))[0];
        schalter.checked = false;
        ausloesen(schalter, 'change');
      ''');
      expect(js.wert('schalter.checked'), true);
      expect(
        js.wert("klasse('le-ek-meldung').textContent"),
        contains('B001 auf der Musterlösung'),
      );
      expect(js.wert('editor.entwurf().zeitbausteine'), true);
    });

    test('ohne Zeitbaustein lässt er sich ausschalten, die Gruppe weicht', () {
      js.ausfuehren('''
        baue({ zeitbausteine: true }, { modus: 'erstellen' });
        var schalter = alle(container, (e) => e.tagName === 'INPUT' && /-zeit\$/.test(e.id || ''))[0];
        schalter.checked = false;
        ausloesen(schalter, 'change');
      ''');
      expect(js.wert("klasse('le-zeitgruppe').hidden"), true);
      expect(js.wert("'zeitbausteine' in editor.entwurf()"), false);
    });

    test('ein Entwurf mit Zeitbaustein ohne Freigabe verliert ihn nicht', () {
      js.ausfuehren(
        'var e = new LogoEditor.erstellen.Entwurf({ musterloesung: eav(5000, 0) });',
      );
      expect(js.wert('e.exportiere().zeitbausteine'), true);
      expect(js.wert('e.exportiere().musterloesung.bloecke.length'), 3);
    });

    test('die Hinweise vertragen eine Anforderung der Art zeitablauf', () {
      js.ausfuehren('''
        var e = new LogoEditor.erstellen.Entwurf({ zeitbausteine: true, musterloesung: eav(5000, 0),
          anforderungen: [{ id: 'z', art: 'zeitablauf', erwartet: [{ von: 0, bis: 1, gilt: 'nicht Q1' }] }] });
      ''');
      expect(js.wert("e.hinweise().filter((h) => h.includes('„z“'))"), isEmpty);
    });
  });

  test('jede Zeitfunktion hat einen Hilfetext', () {
    expect(
      js.wert('LogoZeitEigenschaften.TYPEN.filter((t) => !LOGO_HILFE[t])'),
      isEmpty,
    );
  });
}

const _dateien = [
  'gemeinsam/kern/ausdruck.js',
  'logik/kern/logo-sim.js',
  'gemeinsam/kern/kalender.js',
  'logik/kern/logo-zeit.js',
  'gemeinsam/editor/zeitbasis.js',
  'gemeinsam/editor/uhr.js',
  'logik/editor/zeit-steuerung.js',
  'logik/editor/zeit-eigenschaften.js',
  'gemeinsam/kern/auswertung.js',
  'logik/kern/logo-pruef.js',
  'gemeinsam/kern/erkundung.js',
  'gemeinsam/kern/zeitablauf.js',
  'logik/kern/logo-zeitpruef.js',
  'logik/editor/hilfe.js',
  'logik/editor/editor.js',
  'logik/editor/erstellen.js',
];

const _helfer = r'''
var jetzt = 0, taktFunktionen = {}, taktNummer = 0, laufend = 0;
var container = null, editor = null, uebernommen = null, fenster = null;
var TAKT = {
  starte: (f) => { taktFunktionen[++taktNummer] = f; laufend++; return taktNummer; },
  stoppe: (k) => { delete taktFunktionen[k]; laufend--; },
};
function vor(ms) { jetzt += ms; }
function takt() { for (const f of Object.values(taktFunktionen)) f(); }

function aufgabe(extra) {
  return Object.assign({ titel: 'T', zeitbausteine: true,
    eingaenge: [{ id: 'I1', name: 'S1', art: 'taster_schliesser' }],
    ausgaenge: [{ id: 'Q1', name: 'H1' }] }, extra);
}
const E1 = { id: 'E1', typ: 'I', eingang: 'I1' };
const q1 = (q) => ({ id: 'Q1', typ: 'Q', ein: [q] });
const zeitBlock = (typ, ein, par) => ({ id: 'B001', typ, ein, par });
const eav = (th, tl) => ({ bloecke: [E1, zeitBlock('EAV', ['E1'], { th, tl }), q1('B001')] });
// Der Impuls oder die abgelaufene Zeit bleibt im RS stehen.
const speicher = (block) => ({ bloecke: [E1, block, { id: 'B002', typ: 'RS', ein: ['B001', null] }, q1('B002')] });
const eavMitSpeicher = (th) => speicher(zeitBlock('EAV', ['E1'], { th, tl: 0 }));
const wocheMitSpeicher = () => speicher(zeitBlock('WOCHE', [], {
  nocken: [{ tage: [1, 2, 3, 4, 5], ein: '08:00', aus: null }, null, null], impuls: true }));
const zufall = () => ({ bloecke: [E1, zeitBlock('ZUFALL', ['E1'], { th: 100000, tl: 0 }), q1('B001')] });

function alle(wurzel, passt) {
  const liste = [];
  const gehe = (e) => { for (const k of e.children) { if (passt(k)) liste.push(k); gehe(k); } };
  gehe(wurzel);
  return liste;
}
const klasse = (name) => (container.querySelector('.' + name) || null);

function baue(a, optionen) {
  container = document.createElement('div');
  document.body.append(container);
  editor = LogoEditor.starte(container, a, Object.assign({ jetzt: () => jetzt, takt: TAKT, keim: 7 }, optionen));
}
function starte(stand, beginn, extra) {
  baue(aufgabe(Object.assign({ ausgangsstellung: stand }, extra)),
    { beginn: ElektroKalender.ausText(beginn || '2026-03-02T07:59:00') });
  editor.modus('simulation');
}

const knoten = (id) => alle(container, (e) => e.getAttribute('data-id') === id && e.getAttribute('data-art') === 'knoten')[0];
const an = (id) => alle(knoten(id), () => true).concat(knoten(id)).some((e) => e.classList.contains('le-rot'));
// Die Restzeit steht hinter der Bausteinnummer („B001 · noch 5,0 s“).
const rest = () => { const e = klasse('le-restzeit'); return e ? e.textContent.replace(/^B\d+ · /, '') : null; };
const uhrText = () => klasse('le-uhr-zeit').textContent;
const eingangFeld = () => alle(container, (e) => e.getAttribute('data-eingang') === '0')[0];
function druecke() { ausloesen(eingangFeld(), 'pointerdown', { pointerId: 1, button: 0, clientX: 0, clientY: 0 }); }
function loslassen() { ausloesen(klasse('le-svg'), 'pointerup', { pointerId: 1, button: 0, clientX: 0, clientY: 0 }); }
function zuruecksetzen() {
  ausloesen(alle(container, (e) => e.tagName === 'BUTTON' && e.textContent === 'Zurücksetzen')[0], 'click');
}
function stelleUhr(datum, zeit) {
  ausloesen(klasse('le-uhr-knopf'), 'click');
  const felder = alle(container, (e) => e.tagName === 'INPUT' && /^le-uhr-/.test(e.id || ''));
  felder[0].value = datum;
  felder[1].value = zeit;
  ausloesen(alle(container, (e) => e.tagName === 'FORM').pop(), 'submit');
}

function oeffne(typ, par) {
  uebernommen = null;
  fenster = LogoZeitEigenschaften.formular(typ, par, 1, { uebernimm: (p) => { uebernommen = p; }, abbrechen: () => {} });
}
const feld = (name) => alle(fenster.form, (e) => e.id === 'le-z-1-' + name)[0];
function waehle(name, wert) { feld(name).value = wert; ausloesen(feld(name), 'change'); }
function ok() { ausloesen(fenster.form, 'submit'); }
''';
