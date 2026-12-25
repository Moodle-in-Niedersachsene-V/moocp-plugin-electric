// Speichern, Öffnen und Zwischenablage (`verdrahteDateiablauf` in
// `web/gemeinsam/editor/dateiablauf.js`), wie beide Editoren sie einbinden, mit
// dem Ersatz-DOM. Die Oberfläche der Ablage ist hier nachgestellt.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden();
    js.ausfuehren(r'''
var wurzel = EditorTeile.dom.h('div');
document.body.append(wurzel);
FileReader = function () {
  this.readAsText = function (datei) {
    if (datei.kaputt) { this.onerror(); return; }
    this.result = datei.text; this.onload();
  };
};
var meldungen = [], geladen = [], downloads = [], gespeichert = null, kopiert = null, dialog = null, verstoss = null, offen = false;
var ui = {
  speichereUnterNamen: function (datei, o) { gespeichert = { datei: datei, o: o }; },
  waehleDatei: function (wahl, fehler) { offen = true; if (ui.ohneAuswahl) fehler(); },
  kopiereText: function (text, titel, fertig) { kopiert = text; fertig(); },
  oeffneEinfuegeDialog: function (lade, seite) { dialog = { lade: lade, seite: seite }; },
  beobachteVerstoss: function (f) { verstoss = f; },
};
var lesen = false, sim = false, abgelehnt = null, kaputt = false, optionen = {
  beiDownload: function (e) { downloads.push(e); },
};
var baue = function (annahme, mitZwischenablage) {
  return EditorTeile.verdrahteDateiablauf({
    wurzel: wurzel, ablageUi: ui, optionen: optionen, annahme: annahme, mitZwischenablage: mitZwischenablage,
    angezeigteSeite: false, name: 'Test',
    titel: function () { return 'Aufgabe'; },
    stand: function () { if (kaputt) throw new Error('kaputt'); return { s: 1 }; },
    kopie: function () { return { kopie: 2 }; },
    lies: function (text) { return text === 'unsinn' ? { fehler: 'Unlesbar.' } : { schaltung: text, zusatz: 'Z' }; },
    pruefe: function (s) { return abgelehnt ? { fehler: abgelehnt } : { schaltung: s + '!' }; },
    lade: function (s, zusatz) { geladen.push(s); return ' ' + zusatz + '.'; },
    lesen: function () { return lesen; },
    sim: function () { return sim; },
    melde: function (text, fehler) { meldungen.push([text, fehler]); },
    texte: { kopiereHinweis: 'Kopiere.' },
  });
};
var datei = baue('.json', true);
var wahl = wurzel.children[0];
var waehle = function (d) { wahl.files = [d]; ausloesen(wahl, 'change'); };
''');
  });
  tearDown(() => js.freigeben());

  Object? nach(String tun, String frage) {
    js.ausfuehren(tun);
    return js.wert(frage);
  }

  test('die Dateiauswahl nimmt die Endungen des Editors', () {
    expect(js.wert('wahl.getAttribute("accept")'), '.json');
    expect(
      nach(
        'wurzel.textContent = ""; baue(null, true);',
        'wurzel.children.length',
      ),
      0,
    );
  });

  test('eine gewählte Datei wird geprüft, geladen und gemeldet', () {
    js.ausfuehren("waehle({ name: 'a.json', text: 'x' });");
    expect(js.wert('geladen'), ['x!']);
    expect(js.wert('meldungen'), [
      ['„a.json“ ist geladen. Z. Strg+Z macht es rückgängig.', false],
    ]);
    expect(js.wert('wahl.value'), '');
  });

  test(
    'eine unlesbare Datei, ein Lesefehler und eine Ablehnung laden nichts',
    () {
      js.ausfuehren("waehle({ name: 'a', text: 'unsinn' });");
      js.ausfuehren("waehle({ name: 'b', kaputt: true });");
      js.ausfuehren(
        "abgelehnt = 'Gesperrt.'; waehle({ name: 'c', text: 'x' });",
      );
      expect(js.wert('geladen'), isEmpty);
      expect(js.wert('meldungen'), [
        ['Unlesbar.', true],
        ['„b“ konnte nicht gelesen werden.', true],
        ['„c“ wurde nicht geladen: Gesperrt.', true],
      ]);
    },
  );

  test('Lesemodus und Simulation sperren Laden, Öffnen und Einfügen', () {
    js.ausfuehren(
      'lesen = true; datei.waehleDatei(); datei.ladeAusZwischenablage();',
    );
    expect(
      js.wert("datei.ladeStand('x').meldung"),
      'Im Lesemodus lässt sich nichts laden.',
    );
    js.ausfuehren('lesen = false; sim = true;');
    expect(
      js.wert("datei.ladeStand('x').meldung"),
      'Während der Simulation lässt sich nichts laden.',
    );
    expect(js.wert('[offen, dialog === null, geladen.length]'), [
      false,
      true,
      0,
    ]);
  });

  test('das Einfügen lädt und nennt seine Herkunft', () {
    js.ausfuehren('datei.ladeAusZwischenablage();');
    expect(js.wert("dialog.lade('x')"), {
      'ok': true,
      'meldung': 'Der Stand aus der Zwischenablage ist geladen. Z. Strg+Z macht es rückgängig.',
    });
  });

  test('das Kopieren nimmt die Kopie als Text', () {
    js.ausfuehren('datei.kopiere();');
    expect(js.wert('kopiert'), '{"kopie":2}');
    expect(js.wert('meldungen'), [
      ['In die Zwischenablage kopiert.', false],
    ]);
  });

  test(
    'ohne Dateiauswahl sagt die Meldung den Weg über die Zwischenablage',
    () {
      js.ausfuehren('ui.ohneAuswahl = true; datei.waehleDatei();');
      expect(
        js.wert('meldungen[0][0]'),
        contains('„Aus Zwischenablage laden“'),
      );
      js.ausfuehren("meldungen = []; baue('.json', false).waehleDatei();");
      expect(
        js.wert('meldungen[0][0]'),
        'Die Dateiauswahl lässt sich hier nicht öffnen.',
      );
    },
  );

  test('Speichern nimmt JSON oder dateiErzeugen und meldet das Ergebnis', () {
    js.ausfuehren('datei.speichere();');
    expect(js.wert('[gespeichert.datei.name, gespeichert.datei.text]'), [
      'aufgabe-loesung.json',
      '{\n "s": 1\n}\n',
    ]);
    js.ausfuehren(
      "gespeichert.o.gespeichert('a.json', false); gespeichert.o.misslungen('nein');",
    );
    expect(js.wert('meldungen'), [
      ['„a.json“ ist gespeichert.', false],
      ['Das Speichern ist nicht gelungen.', true],
    ]);
    expect(js.wert('downloads'), [
      {'ok': true, 'fehler': ''},
      {'ok': false, 'fehler': 'nein'},
    ]);
    js.ausfuehren(
      "optionen.dateiErzeugen = function (s) { return { name: 'x.html', text: '' + s.s }; }; datei.speichere();",
    );
    expect(js.wert('gespeichert.datei.name'), 'x.html');
  });

  test('scheitert das Erzeugen der Datei, sagt der Editor es', () {
    js.ausfuehren('kaputt = true; datei.speichere();');
    expect(js.wert('gespeichert === null'), isTrue);
    expect(js.wert('meldungen'), [
      ['Das Speichern ist nicht gelungen.', true],
    ]);
    expect(js.wert('downloads[0].fehler'), 'kaputt');
  });

  test('ein Verstoß beim Herunterladen wird mit dem Hinweis gemeldet', () {
    js.ausfuehren("verstoss({ blockedURI: 'blob' });");
    expect(js.wert('meldungen'), [
      ['Speichern ist in diesem Browser hier nicht möglich. Kopiere.', true],
    ]);
    expect(
      js.wert('downloads[0].fehler'),
      'Verstoß gegen die Inhaltsrichtlinie: blob',
    );
  });
}
