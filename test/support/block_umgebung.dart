/// Die Umgebung, die STACK dem Block einer Frage oder die Seite einem Element
/// bietet, für QuickJS: Fenster, Dokument mit drei Eingaben und einem Kasten,
/// `stack_js` und Versprechen, die sofort einlösen (QuickJS führt ohne Aufruf
/// keine Folgeaufträge aus). Der Editor ist ein Ersatz mit der Schnittstelle,
/// die der Start nutzt; sein Plan wird von außen gesetzt (`ladePlan`).
///
/// Steuerung aus dem Test: `starteWirft` (der Editor lehnt einen gespeicherten
/// Stand ab), `auswertungWirft` (die Auswertung wirft), `editorWirft` (jeder
/// Start wirft), `abgegeben` (der Editor ist im Lesemodus). Der Ersatz merkt sich `meldungen` und die `optionen` des
/// letzten Starts.
///
/// Diese Fassung ist die des Stromlaufplans, [logikBlockUmgebung] die der
/// Logikaufgabe.
const blockUmgebung = r'''
var self = globalThis, window = globalThis;
var divid = 'kasten', ans1Ref = 'ans1', ans2Ref = 'ans2', ans3Ref = 'ans3';
function Event(art) { this.type = art; }
function knoten(id) {
  var text = '';
  return { id: id,
    // Ein Eingabefeld macht aus jedem Wert einen Text.
    get value() { return text; }, set value(w) { text = String(w); },
    style: {}, children: [], readOnly: false, disabled: false, textContent: '',
    appendChild: function (k) { this.children.push(k); return k; },
    hasAttribute: function () { return false; }, dispatchEvent: function () { return true; } };
}
var eingaben = { feld1: knoten('feld1'), feld2: knoten('feld2'), feld3: knoten('feld3') };
var kasten = knoten('kasten');
var document = {
  head: knoten('head'), body: knoten('body'),
  getElementById: function (id) { return id === 'kasten' ? kasten : eingaben[id] || null; },
  createElement: function () { return knoten('neu'); },
};
var stack_js = { request_access_to_input: function (ref) { return 'feld' + ref.slice(3); } };
function sofort(wert, fehler) {
  return {
    eingeloest: wert,
    then: function (f) {
      if (fehler !== undefined) return this;
      try {
        var r = f(wert);
        return sofort(r && 'eingeloest' in r ? r.eingeloest : r);
      } catch (e) { return sofort(undefined, e); }
    },
    catch: function (g) {
      if (fehler !== undefined) g(fehler);
      return this;
    },
  };
}
var Promise = { resolve: function (w) { return sofort(w); }, all: function (a) { return sofort(a); } };
var plan = { bauteile: [], leitungen: [] };
var optionen = null, meldungen = [], starts = 0;
var starteWirft = false, auswertungWirft = false, editorWirft = false, abgegeben = false;
var editorErsatz = {
  schaltung: function () { return plan; },
  nurLesen: function () { return abgegeben; },
  sperre: function () {},
  meldung: function (text, fehler) { meldungen.push({ text: text, fehler: fehler }); },
};
Object.defineProperty(globalThis, 'PlanEditor', {
  get: function () {
    return { starte: function (platz, aufgabe, o) {
      starts++;
      if (editorWirft || (starteWirft && o.stand)) throw new Error('Stand nicht ladbar');
      optionen = o;
      return editorErsatz;
    } };
  },
  set: function () {},
});
var echterAuswerter = null;
Object.defineProperty(globalThis, 'PlanPruef', {
  get: function () {
    return Object.assign({}, echterAuswerter, { auswerter: function (a, k, s) {
      var echt = echterAuswerter.auswerter(a, k, s);
      return { aendere: function (schaltung, schreibe, scheitere) {
        if (auswertungWirft) throw new Error('Auswertung kaputt');
        return echt.aendere(schaltung, schreibe, scheitere);
      } };
    } });
  },
  set: function (w) { echterAuswerter = w; },
});
function ladePlan(neu) { plan = neu; optionen.beiAenderung(editorErsatz); }
''';

/// [blockUmgebung] mit den Namen und dem leeren Stand der Logikaufgabe.
final logikBlockUmgebung = blockUmgebung
    .replaceAll('PlanEditor', 'LogoEditor')
    .replaceAll('PlanPruef', 'LogoPruef')
    .replaceAll('{ bauteile: [], leitungen: [] }', '{ bloecke: [] }');
