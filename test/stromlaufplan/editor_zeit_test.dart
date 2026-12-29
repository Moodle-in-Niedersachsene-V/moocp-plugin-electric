// Die Zeitfunktionen der LOGO! im Stromlaufplan-Editor, mit dem ganzen Editor im
// Ersatz-DOM: die eine Uhr und der eine Takt der Simulation, die
// Programmansicht und die Freigabe im Erstellmodus. Zeit und Takt stellt der
// Test von Hand weiter; die Simulation beginnt am Montag, dem 02.03.2026, um
// 07:59:00.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/js_zugriff.dart';
import '../support/logo_plaene.dart';

class _Editor extends JsZugriff {
  _Editor(super.engine);
}

/// Die Dateien wie in `erstellen.html`, samt Zeitkern vor `plan-logo.js`.
List<String> _dateien() {
  final html = File('web/stromlaufplan/editor/erstellen.html')
      .readAsStringSync();
  return [
    for (final m in RegExp(r'<script src="([^"]+)"').allMatches(html))
      if (!m[1]!.endsWith('erstellseite.js'))
        Uri.parse('stromlaufplan/editor/').resolve(m[1]!).path,
  ];
}

const _helfer = r'''
var jetzt = 0, taktFunktionen = {}, taktNummer = 0, laufend = 0;
var container = null, editor = null;
globalThis.addEventListener = function () {};
globalThis.setTimeout = () => 0;
globalThis.clearTimeout = () => {};
Object.getPrototypeOf(document.body).querySelectorAll = () => [];
Object.defineProperty(Object.getPrototypeOf(document.body), 'firstElementChild', { get: function () { return this.children[0] || null; } });
globalThis.removeEventListener = function () {};
globalThis.ResizeObserver = class { observe() {} disconnect() {} };
Date.now = () => jetzt;
globalThis.setInterval = (f) => { taktFunktionen[++taktNummer] = f; laufend++; return taktNummer; };
globalThis.clearInterval = (k) => { if (taktFunktionen[k]) laufend--; delete taktFunktionen[k]; };
globalThis.FileReader = class { readAsText(datei) { this.result = datei.text; this.onload(); } };
ElektroKalender.vonOrtszeit = () => ElektroKalender.ausText('2026-03-02T07:59:00');

function vor(ms) { jetzt += ms; }
function takt() { for (const f of Object.values(taktFunktionen)) f(); }
function alle(wurzel, passt) {
  const liste = [];
  const gehe = (e) => { for (const k of e.children) { if (passt(k)) liste.push(k); gehe(k); } };
  gehe(wurzel);
  return liste;
}
const mitKlasse = (name, wurzel) => alle(wurzel || container, (e) => e.classList.contains(name));
const klasse = (name, wurzel) => mitKlasse(name, wurzel)[0] || null;
const knopf = (text) => alle(container, (e) => e.tagName === 'BUTTON' && e.textContent === text)[0];
const klicke = (text) => ausloesen(knopf(text), 'click');

function baue(aufgabe, optionen) {
  if (editor) editor.beende();
  container = document.createElement('div');
  document.body.append(container);
  editor = PlanEditor.starte(container, aufgabe, optionen || {});
}
const uhren = () => mitKlasse('le-uhr').length;
const uhrText = () => klasse('le-uhr-zeit').textContent;
/** Schaltet den Schalter oder Taster mit der Kennung `id` im Plan mit der Eingabetaste. */
function bediene(id) {
  const g = alle(container, (e) => e.getAttribute('data-id') === id && e.classList.contains('sp-bedienbar'))[0];
  ausloesen(g, 'keydown', { key: 'Enter' });
}
function stelleUhr(datum, zeit) {
  ausloesen(klasse('le-uhr-knopf'), 'click');
  const felder = alle(container, (e) => e.tagName === 'INPUT' && /^le-uhr-/.test(e.id || ''));
  felder[0].value = datum;
  felder[1].value = zeit;
  ausloesen(alle(container, (e) => e.tagName === 'FORM').pop(), 'submit');
}
// Die Programmansicht in der Simulation.
const ansicht = () => klasse('sp-pa');
const baustein = (id) => alle(ansicht(), (e) => e.getAttribute('data-id') === id && e.getAttribute('data-art') === 'knoten')[0];
const an = (id) => alle(baustein(id), () => true).concat(baustein(id)).some((e) => e.classList.contains('le-rot'));
const rest = () => { const e = klasse('le-restzeit', ansicht()); return e ? e.textContent.replace(/^B\d+ · /, '') : null; };

/** Im Erstellmodus: das Programm der einzigen LOGO! des Plans öffnen. */
function oeffneProgramm() {
  ausloesen(klasse('sp-wurzel'), 'keydown', { key: 'a', ctrlKey: true });
  ausloesen(klasse('sp-wurzel'), 'keydown', { key: 'Enter' });
  ausloesen(alle(container, (e) => e.tagName === 'BUTTON' && e.textContent === 'Programm bearbeiten …')[0], 'click');
}
const programm = () => klasse('sp-programm');
const zeitSchalter = () => alle(container, (e) => e.tagName === 'INPUT' && /-zeit$/.test(e.id || ''))[0];
function schalteZeit(an) {
  const s = zeitSchalter();
  s.checked = an;
  ausloesen(s, 'change');
}
''';

Map<String, Object?> _block(
  String id,
  String typ,
  Map<String, Object?> par, [
  List<String> ein = const [],
]) => {'id': id, 'typ': typ, 'ein': ein, 'par': par};

List<Map<String, Object?>> _verzoegerung() => [
  _block('B1', 'EAV', {'th': 5000, 'tl': 0}, ['I1']),
  baustein('Q1', 'Q', ['B1']),
];

List<Map<String, Object?>> _schaltuhr() => [
  _block('U1', 'WOCHE', {
    'nocken': [
      {
        'tage': [1, 2, 3, 4, 5],
        'ein': '08:00',
        'aus': '17:00',
      },
      null,
      null,
    ],
    'impuls': false,
  }),
  baustein('Q1', 'Q', ['U1']),
];

/// Der Plan aus `logo_plan_editor.json`, mit S1 (an I1) als Schalter, ohne
/// die Teile [ohne] und mit dem Programm [bloecke] in der LOGO! K1 (B9). Q1 der
/// LOGO! schaltet das Schütz Q1.
Map<String, Object?> _plan(
  List<Map<String, Object?>>? bloecke, {
  Set<String> ohne = const {},
  List<Map<String, Object?>> mehr = const [],
  List<(String, String)> draehte = const [],
}) {
  final plan = jsonDecode(
    File('test/support/logo_plan_editor.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final bauteile = (plan['bauteile'] as List).cast<Map<String, Object?>>();
  bauteile.removeWhere((b) => ohne.contains(b['id']));
  for (final b in bauteile) {
    if (b['id'] == 'B5') b['typ'] = 'schalter_s';
    if (b['id'] == 'B9' && bloecke != null) b['inneres'] = {'bloecke': bloecke};
  }
  bauteile.addAll(mehr);
  final leitungen = (plan['leitungen'] as List).cast<Map<String, Object?>>();
  leitungen.removeWhere(
    (l) => [
      'von',
      'nach',
    ].any((ende) => ohne.contains((l[ende] as String).split('.').first)),
  );
  for (final (i, (von, nach)) in draehte.indexed) {
    leitungen.add({'id': 'W$i', 'von': von, 'nach': nach});
  }
  return plan;
}

/// Nur eine LOGO!, für die Bedienung im Erstellmodus.
Map<String, Object?> _nurLogo(List<Map<String, Object?>> bloecke) =>
    _plan(bloecke, ohne: {for (var i = 1; i <= 8; i++) 'B$i'});

Map<String, Object?> _ohneLogo() => _plan(null, ohne: {'B9'});

void main() {
  late _Editor js;

  setUp(() async {
    js = _Editor(
      await JsZugriff.ladeEngine([
        for (final d in _dateien()) d.split('/'),
      ], zusatz: File('test/support/fake_dom.js').readAsStringSync()),
    );
    js.ausfuehren(_helfer);
  });
  tearDown(() => js.freigeben());

  void baue(
    Map<String, Object?> aufgabe, [
    Map<String, Object?> optionen = const {},
  ]) => js.rufe('baue', [aufgabe, optionen]);

  /// Die Simulation eines Plans für Lernende.
  void simuliere(Map<String, Object?> plan, {bool zeit = true}) {
    baue({'ausgangsstellung': plan, if (zeit) 'zeitbausteine': true});
    js.ausfuehren("editor.modus('simulation');");
  }

  group('Uhr in der Simulation', () {
    test('mit LOGO! genau eine Uhr und ein Takt, auch neben der '
        'Programmansicht', () {
      simuliere(_plan(_verzoegerung()));
      expect(js.wert('ansicht() !== null'), isTrue);
      expect(js.wert('uhren()'), 1);
      expect(js.wert('laufend'), 1);
      expect(js.wert('uhrText()'), 'Mo 02.03.2026 07:59:00');
    });

    test('keine Uhr in einem Relaisplan und ohne Freigabe', () {
      simuliere(_ohneLogo());
      expect(js.wert('uhren()'), 0);
      simuliere(_plan(const []), zeit: false);
      expect(js.wert('uhren()'), 0);
    });

    test('sie läuft ohne ausstehende Zeit, ohne dass der Plan neu gezeichnet '
        'wird', () {
      simuliere(_plan(const []));
      js.ausfuehren("var vorher = klasse('sp-bedienbar'); vor(61000); takt();");
      expect(js.wert('uhrText()'), 'Mo 02.03.2026 08:00:01');
      expect(js.wert("klasse('sp-bedienbar') === vorher"), isTrue);
    });

    test('sie läuft weiter, wenn die Schaltung schwingt', () {
      // Das Schütz K9 unterbricht mit seinem Öffner die eigene Spule.
      simuliere(
        _plan(
          const [],
          mehr: [
            {'id': 'B10', 'typ': 'oeffner', 'x': 620, 'y': 180, 'bmk': 'K9'},
            {'id': 'B11', 'typ': 'spule', 'x': 620, 'y': 440, 'bmk': 'K9'},
          ],
          draehte: [('B5.u', 'B10.o'), ('B10.u', 'B11.o'), ('B11.u', 'B2')],
        ),
      );
      js.ausfuehren("bediene('B5');");
      expect(
        js.wert("klasse('sp-sim-kurz').textContent"),
        contains('schwingt'),
      );
      js.ausfuehren('vor(2000); takt();');
      expect(js.wert('uhrText()'), 'Mo 02.03.2026 07:59:02');
    });

    test('die Restzeit in der Programmansicht zählt mit dem Takt', () {
      simuliere(_plan(_verzoegerung()));
      js.ausfuehren("bediene('B5');");
      expect(js.wert('rest()'), 'noch 5,0 s');
      js.ausfuehren('vor(3000); takt();');
      expect(js.wert('rest()'), 'noch 2,0 s');
      expect(js.wert("an('Q1')"), isFalse);
      js.ausfuehren('vor(2000); takt();');
      expect(js.wert("an('Q1')"), isTrue);
      expect(js.wert('rest()'), isNull);
    });

    test('Uhr stellen wirkt sofort auf das Programm, Zurücksetzen behält die '
        'Uhr', () {
      simuliere(_plan(_schaltuhr()));
      expect(js.wert("an('Q1')"), isFalse);
      js.ausfuehren("stelleUhr('2026-03-03', '09:00:00');");
      expect(js.wert("an('Q1')"), isTrue);
      expect(js.wert('uhrText()'), 'Di 03.03.2026 09:00:00');
      js.ausfuehren("klicke('Zurücksetzen');");
      expect(js.wert('uhrText()'), 'Di 03.03.2026 09:00:00');
      expect(js.wert("an('Q1')"), isTrue);
    });

    test('mit dem Ende der Simulation verschwinden Uhr, Takt und Fenster', () {
      simuliere(_plan(_verzoegerung()));
      js.ausfuehren("ausloesen(klasse('le-uhr-knopf'), 'click');");
      expect(js.wert("klasse('le-dialog') !== null"), isTrue);
      js.ausfuehren("editor.modus('bearbeiten');");
      expect(js.wert('uhren()'), 0);
      expect(js.wert('laufend'), 0);
      expect(js.wert("klasse('le-dialog')"), isNull);
    });
  });

  group('Programm bearbeiten', () {
    void erstelle(List<Map<String, Object?>> bloecke, {bool zeit = true}) =>
        baue(
          {'musterloesung': _nurLogo(bloecke), if (zeit) 'zeitbausteine': true},
          {'modus': 'erstellen'},
        );

    test('mit Freigabe gibt es die Zeitbausteine, eine eigene Uhr und nach '
        'dem Schließen keinen Takt mehr', () {
      erstelle(_verzoegerung());
      js.ausfuehren("editor.seite('muster'); oeffneProgramm();");
      expect(js.wert("klasse('le-zeitgruppe', programm()).hidden"), isFalse);
      js.ausfuehren(
        "ausloesen(alle(programm(), (e) => e.textContent === 'Simulation starten')[0], 'click');",
      );
      expect(js.wert("klasse('le-uhr', programm()).hidden"), isFalse);
      expect(js.wert("klasse('sp-sim-uhr').children.length"), 0);
      expect(js.wert('laufend'), 1);
      js.ausfuehren("klicke('Fertig');");
      expect(js.wert('laufend'), 0);
      expect(
        js.wert(
          "editor.entwurf().musterloesung.bauteile[0].inneres.bloecke[0].par",
        ),
        {'th': 5000, 'tl': 0},
      );
    });

    test('ohne Freigabe nicht', () {
      erstelle(const [], zeit: false);
      js.ausfuehren("editor.seite('muster'); oeffneProgramm();");
      expect(js.wert("klasse('le-zeitgruppe', programm())"), isNull);
    });

    test('ein Programm aus einer Datei behält seine Zeitbausteine', () {
      erstelle(const []);
      final datei = jsonEncode({'bloecke': _verzoegerung()});
      js.rufe(
        '(function (text) { editor.seite("muster"); oeffneProgramm(); '
        'const wahl = alle(programm(), (e) => e.tagName === "INPUT" && e.getAttribute("type") === "file")[0]; '
        'wahl.files = [{ name: "p.json", text: text }]; ausloesen(wahl, "change"); klicke("Fertig"); })',
        [datei],
      );
      expect(
        js.wert(
          'editor.entwurf().musterloesung.bauteile[0].inneres.bloecke.map((b) => b.typ)',
        ),
        ['I', 'EAV', 'Q'],
      );
    });
  });

  group('Freigabe im Erstellmodus', () {
    void erstelle(Map<String, Object?> quelle) =>
        baue(quelle, {'modus': 'erstellen'});

    test('der Schalter erscheint erst mit einer LOGO!', () {
      erstelle({'musterloesung': _ohneLogo()});
      expect(js.wert('zeitSchalter().parentNode.hidden'), isTrue);
      erstelle({'musterloesung': _nurLogo(const [])});
      expect(js.wert('zeitSchalter().parentNode.hidden'), isFalse);
      js.ausfuehren('schalteZeit(true);');
      expect(js.wert('editor.entwurf().zeitbausteine'), isTrue);
      js.ausfuehren('schalteZeit(false);');
      expect(js.wert("'zeitbausteine' in editor.entwurf()"), isFalse);
    });

    test('er lässt sich mit liegendem Zeitbaustein nicht ausschalten', () {
      erstelle({
        'zeitbausteine': true,
        'musterloesung': _nurLogo(_verzoegerung()),
      });
      js.ausfuehren('schalteZeit(false);');
      expect(js.wert('zeitSchalter().checked'), isTrue);
      expect(js.wert('editor.entwurf().zeitbausteine'), isTrue);
      expect(
        js.wert('zeitSchalter().title'),
        contains('B1 in K1 auf der Musterlösung'),
      );
      // Die Statuszeile sagt es auch.
      expect(
        js.wert('container.textContent'),
        contains('lässt sich nicht ausschalten'),
      );
    });

    test('auch ein Zeitbaustein auf „Ausprobieren“ sperrt ihn', () {
      erstelle({
        'zeitbausteine': true,
        'ausgangsstellung': _nurLogo(_verzoegerung()),
      });
      js.ausfuehren("editor.seite('probe'); schalteZeit(false);");
      expect(
        js.wert('zeitSchalter().title'),
        allOf(contains('auf der Vorgabe'), contains('„Ausprobieren“')),
      );
    });

    test('ein Entwurf mit Zeitbaustein ist freigegeben, und eine Anforderung '
        'zeitablauf geht unverändert durch', () {
      final anforderung = {
        'id': 'z',
        'art': 'zeitablauf',
        'punkte': 1,
        'text': 'A',
        'erwartet': [
          {'von': 0, 'bis': 1, 'gilt': 'nicht P1'},
        ],
      };
      erstelle({
        'musterloesung': _plan(_verzoegerung()),
        'anforderungen': [anforderung],
      });
      js.ausfuehren("editor.seite('muster');");
      expect(js.wert('editor.entwurf().zeitbausteine'), isTrue);
      expect(js.wert('editor.entwurf().anforderungen'), [anforderung]);
    });
  });

  group('Parameter im Plan', () {
    test('sie überstehen Speichern, Laden, Rückgängig und Kopieren', () {
      final plan = _plan(_verzoegerung());
      js.ausfuehren('var plan = ${jsonEncode(plan)};');
      js.ausfuehren('''
        var par = (s) => s.bauteile.find((b) => b.id === 'B9').inneres.bloecke[0].par;
        var m = new PlanModell({});
        m.lade(plan);
        var geladen = PlanEditor.standLesen(JSON.stringify(PlanEditor.standErzeugen({ titel: 't' }, m.schaltung())), { titel: 't' });
        m.setzeInneres('B9', { bloecke: [] });
        m.rueckgaengig();
        baue({ zeitbausteine: true, ausgangsstellung: plan });
        var kopie = editor.schaltung();
        editor.lade(kopie);
      ''');
      for (final ausdruck in [
        'par(geladen.schaltung)',
        'par(m.schaltung())',
        'par(editor.schaltung())',
      ]) {
        expect(js.wert(ausdruck), {'th': 5000, 'tl': 0}, reason: ausdruck);
      }
    });
  });
}
