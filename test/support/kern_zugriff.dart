import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;

/// Roher Zugriff auf `ausdruck.js`, `logo-sim.js`, `logo-pruef.js` und `logo-teil.js` in QuickJS für die
/// Kerntests: Dort wird mehr gebraucht als die Schnittstelle des Plugins
/// (Zustandsgrenze, einzelne Simulationsschritte, Netze). Aufgaben und Netze
/// bleiben auf der JavaScript-Seite, weil sich Funktionen und Bäume nicht über
/// die FFI-Grenze reichen lassen.
class KernZugriff {
  final JsEngine _engine;

  KernZugriff._(this._engine);

  static Future<KernZugriff> laden() async {
    final web = await findeWebOrdner();
    final engine = JsEngine();
    try {
      for (final datei in [
        p.join('gemeinsam', 'kern', 'ausdruck.js'),
        p.join('gemeinsam', 'kern', 'auswertung.js'),
        p.join('logik', 'kern', 'logo-sim.js'),
        p.join('logik', 'kern', 'logo-pruef.js'),
        p.join('logik', 'kern', 'logo-teil.js'),
      ]) {
        _auswerten(engine, File(p.join(web.path, datei)).readAsStringSync());
      }
      _auswerten(engine, _glue);
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
    return KernZugriff._(engine);
  }

  void freigeben() => _engine.freigeben();

  /// Ruft die JavaScript-Funktion [funktion] mit [argumente] (JSON) auf und
  /// gibt ihr Ergebnis als JSON-Wert zurück. Wirft [StateError], wenn die
  /// Funktion eine Ausnahme wirft.
  Object? rufe(String funktion, [List<Object?> argumente = const []]) {
    // jsonEncode eines Textes ist ein gültiges JavaScript-Zeichenkettenliteral.
    final literal = jsonEncode(jsonEncode(argumente));
    final ergebnis = _engine.auswerten(
      'JSON.stringify($funktion(...JSON.parse($literal))) ?? "null"',
    );
    if (ergebnis.istFehler) {
      throw StateError('$funktion: ${ergebnis.text}');
    }
    return jsonDecode(ergebnis.text);
  }

  /// Macht [aufgabe] unter dem Namen [schluessel] für die übrigen Aufrufe
  /// bekannt (Prüfdaten, Namensraum und Ausdrucksbäume werden einmal gebildet).
  void ladeAufgabe(String schluessel, Map<String, Object?> aufgabe) =>
      rufe('T.aufgabe', [schluessel, aufgabe]);

  /// Übersetzt [schaltung] in ein Netz; liefert dessen Nummer und die Fehler.
  /// Mit [fremde] darf sie Ein- und Ausgänge enthalten, die die Aufgabe nicht
  /// hat (Lösung von Lernenden).
  ({int netz, List<String> fehler}) uebersetze(
    String schluessel,
    Map<String, Object?> schaltung, {
    bool fremde = false,
  }) {
    final antwort = rufe('T.netz', [schluessel, schaltung, fremde]) as Map;
    return (
      netz: antwort['id'] as int,
      fehler: [for (final f in antwort['fehler'] as List) '$f'],
    );
  }

  /// Wie [uebersetze], wirft aber bei einer ungültigen Schaltung.
  int netz(
    String schluessel,
    Map<String, Object?> schaltung, {
    bool fremde = false,
  }) {
    final u = uebersetze(schluessel, schaltung, fremde: fremde);
    if (u.fehler.isNotEmpty) {
      throw StateError('Schaltung ungültig: ${u.fehler.join(' ')}');
    }
    return u.netz;
  }

  /// Die Zahlenliste `[bl, aus]` für `lk_bewerte` aus einem Netz.
  List<Object?> antwort(int netz) =>
      rufe('T.antwortNetz', [netz]) as List<Object?>;

  /// Die Zahlenliste `[bl, aus]` zu einer Schaltung; wirft bei ungültiger.
  List<Object?> antwortListe(
    String schluessel,
    Map<String, Object?> schaltung, {
    bool fremde = false,
  }) =>
      rufe('T.antwortListe', [schluessel, schaltung, fremde]) as List<Object?>;

  /// Ergebnis von `bewerteListe` (`false` oder `[punkte, liste, zustaende]`);
  /// mit [grenze] gilt die Zustandsgrenze nur für diesen Aufruf.
  Object? bewerteListe(String schluessel, Object? antwort, {int? grenze}) =>
      rufe('T.bewerteListe', [schluessel, antwort, grenze]);

  /// Die Korrektur des Einzelfehlers der Antwort [antwort] (`[bl, aus]`): die
  /// erste Ein-Schritt-Änderung, nach der die Schaltung nicht schwingt und die
  /// volle Punktzahl erreicht, oder `null`; mit [ohneAbkuerzung] ohne die
  /// ergebnisneutralen Abkürzungen.
  List<int>? suche(
    String schluessel,
    Object? antwort, {
    bool ohneAbkuerzung = false,
  }) {
    final h = rufe('T.suche', [schluessel, antwort, ohneAbkuerzung]);
    return h == null ? null : [for (final x in h as List) x as int];
  }

  /// Alle Ein-Schritt-Änderungen (Hinweise) der Antwort [antwort] in der festen
  /// Reihenfolge der Suche, auch die unzulässigen.
  List<List<int>> hinweise(String schluessel, Object? antwort) => [
    for (final h in rufe('T.hinweise', [schluessel, antwort]) as List)
      [for (final x in h as List) x as int],
  ];

  /// Die Antwort mit der Änderung [hinweis], oder `null`, wenn sie dort nicht
  /// zulässig ist.
  List<Object?>? anwenden(
    String schluessel,
    Object? antwort,
    List<int> hinweis,
  ) => rufe('T.anwenden', [schluessel, antwort, hinweis]) as List<Object?>?;

  /// Die Höchstpunktzahl der Aufgabe.
  int hoechstpunkte(String schluessel) =>
      rufe('T.hoechstpunkte', [schluessel]) as int;

  /// Wie der Editor in der STACK-Frage: [schaltung] ändern, der Auswerter
  /// schreibt Zwischenergebnisse. Mit [budgetMs] 0 läuft die Suche in Stücken,
  /// die hier sofort der Reihe nach ablaufen. Liefert alle Schreibvorgänge
  /// `[antwortText, auswertung]` in der Reihenfolge.
  List<List<Object?>> auswerten(
    String schluessel,
    Map<String, Object?> schaltung, {
    int kennung = 4711,
    int geheim = 98765,
    int budgetMs = 1000000,
  }) => [
    for (final w in rufe('T.auswerten', [
      schluessel,
      schaltung,
      kennung,
      geheim,
      budgetMs,
    ]) as List)
      (w as List).cast<Object?>(),
  ];

  /// Die Zustandsgrenze des JS-Kerns.
  int get grenze => rufe('T.grenze') as int;

  /// Bericht des JS-Kerns (`LogoPruef.bericht`).
  Map<String, Object?> bericht(
    String schluessel,
    Map<String, Object?> schaltung, {
    bool fremde = false,
  }) => (rufe('T.bericht', [schluessel, schaltung, fremde]) as Map).cast();

  /// Bericht aus dem Ergebnis eines anderen Kerns (`LogoPruef.berichtAus`),
  /// mit der Korrektur [hinweis], wenn es eine gibt.
  Map<String, Object?> berichtAus(
    String schluessel,
    int netz,
    Object? ergebnis,
    int ms, {
    List<int>? hinweis,
  }) => (rufe('T.berichtAus', [schluessel, netz, ergebnis, ms, hinweis]) as Map)
      .cast();

  /// Masken aller möglichen Einschaltzustände der Aufgabe.
  List<int> startMasken(String schluessel) => [
    for (final m in rufe('T.startMasken', [schluessel]) as List) m as int,
  ];

  /// Eingangsart-Nummern der Aufgabe (wie im Maxima-Kern).
  List<int> arten(String schluessel) => [
    for (final a in rufe('T.arten', [schluessel]) as List) a as int,
  ];

  /// Bausteinwerte nach dem Einschalten und nach jedem Wechsel in [schritte];
  /// endet mit `false`, sobald die Schaltung schwingt.
  List<Object?> folge(int netz, List<int> start, List<int> schritte) =>
      rufe('T.folge', [netz, start, schritte]) as List<Object?>;

  /// Spielt Start und Ablauf in der Simulation nach (Zustände einschließlich
  /// Einschalten). Mit [anforderung] ab 1 kommt der Wert dieser Anforderung
  /// je Schritt dazu (vor dem Einschalten: alle Ausgänge 0).
  ({List<int> masken, List<bool> stabil, List<int> werte}) spiele(
    String schluessel,
    int netz,
    List<int> start,
    List<List<int>> ablauf, {
    int anforderung = 0,
  }) {
    final r =
        rufe('T.spiele', [schluessel, netz, start, ablauf, anforderung]) as Map;
    return (
      masken: [for (final m in r['masken'] as List) m as int],
      stabil: [for (final s in r['stabil'] as List) s as bool],
      werte: [for (final w in r['werte'] as List) w as int],
    );
  }

  /// Zufällige Bedienung: Einschalten, dann je Eintrag von [schritte] ein
  /// Wechsel, bis die Schaltung schwingt. `stabil` hat einen Eintrag je
  /// erreichtem Zustand; `werte` je stabilem Zustand die Werte der
  /// Anforderungen (bei „immer“ für den Schritt vor → nach, bei „erreichbar“
  /// für den Zustand selbst).
  ({List<bool> stabil, List<List<int>> werte}) bedienfolge(
    String schluessel,
    int netz,
    List<int> start,
    List<int> schritte,
  ) {
    final r = rufe('T.bedienfolge', [schluessel, netz, start, schritte]) as Map;
    return (
      stabil: [for (final s in r['stabil'] as List) s as bool],
      werte: [
        for (final z in r['werte'] as List)
          [for (final w in z as List) w as int],
      ],
    );
  }

  static void _auswerten(JsEngine engine, String code) {
    final ergebnis = engine.auswerten(code);
    if (ergebnis.istFehler) {
      throw StateError('Der Prüfkern lässt sich nicht laden: ${ergebnis.text}');
    }
  }
}

/// JavaScript für [KernZugriff]; nur für Tests, die Kerndateien bleiben
/// unverändert.
const _glue = r'''
var T = (function () {
  'use strict';
  const aufgaben = new Map();
  const netze = [];
  const eigene = (key) => aufgaben.get(key);

  // Zustand vor dem Einschalten: Eingänge wie im Startzustand, alle Ausgänge 0.
  const vorDemEinschalten = (z) => ({ maske: z.maske, aus: z.aus.map(() => 0) });

  function aufgabe(key, a) {
    const namen = LogoSim.namensraum(a);
    aufgaben.set(key, {
      a,
      daten: LogoPruef.aufgabeDaten(a),
      baeume: (a.anforderungen || []).map((x) => LogoSim.parse(x.ausdruck, namen)),
    });
    return null;
  }
  function netz(key, schaltung, fremde) {
    const n = LogoSim.uebersetze(eigene(key).a, schaltung, fremde);
    netze.push(n);
    return { id: netze.length - 1, fehler: n.fehler };
  }
  const antwortNetz = (id) => LogoSim.antwortAusNetz(netze[id]);
  const antwortListe = (key, schaltung, fremde) => LogoSim.antwortListe(eigene(key).a, schaltung, fremde);
  function bewerteListe(key, antwort, grenze) {
    const d = eigene(key).daten;
    return LogoPruef.bewerteListe(grenze === null ? d : { ...d, grenze }, antwort);
  }
  const grenze = () => LogoPruef.GRENZE;
  // Zwei Änderungen kurz nacheinander: Die Suche zur ersten wird verworfen.
  function verwerfen(key, s1, s2) {
    const g = eigene(key);
    const schreibe = [];
    const warteschlange = [];
    const a = LogoPruef.auswerter(g.a, 4711, 98765, { budgetMs: 0, stueckMs: 0, warte: (f) => warteschlange.push(f) });
    const cb = (antwort, text) => schreibe.push([antwort, text]);
    a.aendere(s1, cb);
    a.aendere(s2, cb);
    while (warteschlange.length) warteschlange.shift()();
    return schreibe;
  }
  const suche = (key, antwort, ohne) => LogoPruef.sucheKorrektur(eigene(key).daten, antwort, ohne ? { ohneAbkuerzung: true } : undefined);
  function auswerten(key, schaltung, kennung, geheim, budget) {
    const g = eigene(key);
    const schreibe = [];
    const warteschlange = [];
    const a = LogoPruef.auswerter(g.a, kennung, geheim, { budgetMs: budget, stueckMs: 0, warte: (f) => warteschlange.push(f) });
    a.aendere(schaltung, (antwort, text) => schreibe.push([antwort, text]));
    while (warteschlange.length) warteschlange.shift()();
    return schreibe;
  }
  const bericht = (key, schaltung, fremde) => {
    const g = eigene(key);
    return LogoPruef.bericht(g.a, schaltung, g.daten, undefined, fremde);
  };
  const berichtAus = (key, id, ergebnis, ms, hinweis) => LogoPruef.berichtAus(eigene(key).a, netze[id], ergebnis, ms, hinweis);
  const hinweise = (key, antwort) => [...LogoPruef.intern.alleHinweise(eigene(key).daten.art.length, antwort[0])];
  function anwenden(key, antwort, h) {
    const k = LogoPruef.intern.anwende(eigene(key).daten.art.length, antwort[0], h);
    return k === null ? null : [k.bl, antwort[1]];
  }
  const hoechstpunkte = (key) => LogoPruef.intern.hoechstpunkte(eigene(key).daten);
  const startMasken = (key) => LogoSim.startMasken(eigene(key).a.eingaenge);
  const arten = (key) => eigene(key).a.eingaenge.map((e) => LogoSim.ARTEN[e.art]);

  function folge(id, start, schritte) {
    const n = netze[id];
    const ergebnis = [];
    let z = LogoSim.einschalten(n, start);
    if (!z.stabil) return [false];
    ergebnis.push(z.werte);
    for (const i of schritte) {
      z = LogoSim.schritt(n, z, i);
      if (!z.stabil) { ergebnis.push(false); break; }
      ergebnis.push(z.werte);
    }
    return ergebnis;
  }

  function spiele(key, id, start, ablauf, anforderung) {
    const g = eigene(key);
    const n = netze[id];
    const zustaende = [LogoSim.einschalten(n, start)];
    for (const [i] of ablauf) zustaende.push(LogoSim.schritt(n, zustaende[zustaende.length - 1], i));
    const baum = anforderung > 0 ? g.baeume[anforderung - 1] : null;
    return {
      masken: zustaende.map((z) => z.maske),
      stabil: zustaende.map((z) => z.stabil),
      werte: baum
        ? zustaende.map((z, j) => LogoSim.werte(baum, j === 0 ? vorDemEinschalten(zustaende[0]) : zustaende[j - 1], z))
        : [],
    };
  }

  function bedienfolge(key, id, start, schritte) {
    const g = eigene(key);
    const n = netze[id];
    const anf = g.a.anforderungen || [];
    const stabil = [];
    const werte = [];
    let z = LogoSim.einschalten(n, start);
    let vor = vorDemEinschalten(z);
    const zeile = () => anf.map((x, j) => (x.art === 'immer'
      ? LogoSim.werte(g.baeume[j], vor, z)
      : LogoSim.werte(g.baeume[j], z, z)));
    stabil.push(z.stabil);
    if (!z.stabil) return { stabil, werte };
    werte.push(zeile());
    for (const i of schritte) {
      vor = z;
      z = LogoSim.schritt(n, z, i);
      stabil.push(z.stabil);
      if (!z.stabil) break;
      werte.push(zeile());
    }
    return { stabil, werte };
  }

  return {
    aufgabe, netz, antwortNetz, antwortListe, bewerteListe, grenze, suche, hinweise, anwenden, hoechstpunkte, auswerten, verwerfen, bericht, berichtAus,
    startMasken, arten, folge, spiele, bedienfolge,
  };
})();
''';
