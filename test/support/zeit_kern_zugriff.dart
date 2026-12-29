import 'js_zugriff.dart';

/// `logo-sim.js` mit den Zeitfunktionen (`kalender.js`, `logo-zeit.js`) in
/// QuickJS, dazu ein Zeitlauf für die Tests: Er führt Fälliges in der
/// Reihenfolge der Spezifikation aus (erst Schaltuhren, dann Zeitbausteine nach
/// Planplatz, dann die Bedienung zum selben Zeitpunkt).
class ZeitKernZugriff extends JsZugriff {
  ZeitKernZugriff._(super.engine);

  static Future<ZeitKernZugriff> laden() async => ZeitKernZugriff._(
    await JsZugriff.ladeEngine([
      ['gemeinsam', 'kern', 'ausdruck.js'],
      ['gemeinsam', 'kern', 'kalender.js'],
      ['logik', 'kern', 'logo-sim.js'],
      ['logik', 'kern', 'logo-zeit.js'],
    ], zusatz: _glue),
  );

  /// Die Umschaltungen der Ausgänge `Q1` bis [ausgaenge] als
  /// `[Zeit in ms, Q1, Q2, …]`, beginnend nach dem ersten Wert ungleich 0.
  ///
  /// [aktionen] sind `[Zeit, Eingang ab 1, Signal]`; die zur Zeit 0 gelten
  /// schon beim Einschalten. [kalender] ist die Uhrzeit beim Einschalten
  /// (`JJJJ-MM-TTTHH:MM:SS`), [stellen] sind `[Zeit, Uhrzeit]`.
  List<List<int>> lauf(
    List<Map<String, Object?>> bloecke, {
    List<List<int>> aktionen = const [],
    required int bis,
    int keim = 1,
    int ausgaenge = 1,
    String kalender = '2026-03-02T00:00:00',
    List<List<Object>> stellen = const [],
  }) => [
    for (final z in rufe('Z.lauf', [
      {
        'bloecke': bloecke,
        'aktionen': aktionen,
        'bis': bis,
        'keim': keim,
        'ausgaenge': ausgaenge,
        'kalender': kalender,
        'stellen': stellen,
      },
    ]) as List)
      [for (final x in z as List) x as int],
  ];
}

/// Ein Zeitbaustein [typ] an den Quellen [ein], dessen Ausgang auf `Q1` liegt.
List<Map<String, Object?>> einBaustein(
  String typ,
  Map<String, Object?> par, [
  List<String?> ein = const [],
]) => [
  {'id': 'B001', 'typ': typ, 'ein': ein, 'par': par},
  {
    'id': 'Q1',
    'typ': 'Q',
    'ein': ['B001'],
  },
];

const _glue = r'''
var Z = (function () {
  'use strict';
  const AUFGABE = {
    eingaenge: [1, 2, 3, 4].map((n) => ({ id: 'I' + n, art: 'taster_schliesser' })),
    ausgaenge: [1, 2, 3, 4].map((n) => ({ id: 'Q' + n })),
  };

  function netz(bloecke) {
    const n = LogoSim.uebersetze(AUFGABE, { bloecke }, false);
    if (n.fehler.length) throw new Error(n.fehler.join(' '));
    return n;
  }

  function lauf(o) {
    const n = netz(o.bloecke);
    const kal = (text) => ElektroKalender.ausText(text);
    let versatz = kal(o.kalender);
    const ein = [0, 0, 0, 0];
    const aktionen = o.aktionen.slice();
    const stellen = o.stellen.slice();
    while (aktionen.length && aktionen[0][0] === 0) { const a = aktionen.shift(); ein[a[1] - 1] = a[2]; }

    const spur = [];
    let letzte = new Array(o.ausgaenge).fill(0).join();
    let z;
    let uhr = LogoZeit.uhren(n, versatz);
    const umwelt = (zeit, werte) => ({ zeit, uhr: werte || uhr, keim: o.keim });
    const nimm = (r, zeit) => {
      if (!r.stabil) throw new Error('schwingt: ' + r.schwinger.join(','));
      z = r.zustand;
      const q = n.ausgaenge.slice(0, o.ausgaenge).map((a) => r.werte[a.block]);
      if (q.join() !== letzte) spur.push([zeit].concat(q));
      letzte = q.join();
    };
    const impuls = (zeit, impulse) => {
      if (impulse.includes(1)) nimm(LogoZeit.rechne(n, z, ein, umwelt(zeit, uhr.map((w, i) => w | impulse[i]))), zeit);
      nimm(LogoZeit.rechne(n, z, ein, umwelt(zeit)), zeit);
    };
    nimm(LogoZeit.einschalten(n, ein, umwelt(0)), 0);

    let zeit = 0;
    for (let i = 0; ; i++) {
      if (i > 100000) throw new Error('kein Ende');
      const fristen = LogoZeit.ausstehend(n, z);
      const sp = LogoZeit.naechsterSchaltpunkt(n, versatz + zeit);
      const zeiten = fristen.map((f) => f.frist);
      if (sp) zeiten.push(sp.bei - versatz);
      if (aktionen.length) zeiten.push(aktionen[0][0]);
      if (stellen.length) zeiten.push(stellen[0][0]);
      const naechste = Math.min.apply(null, zeiten.concat([Infinity]));
      if (naechste > o.bis) break;
      const schaltet = sp !== null && sp.bei - versatz === naechste;
      zeit = naechste;
      if (schaltet) {
        uhr = sp.werte;
        impuls(zeit, sp.impuls);
        continue;
      }
      const faellig = fristen.filter((f) => f.frist <= zeit).sort((a, b) => a.frist - b.frist || a.b - b.b)[0];
      if (faellig) {
        z = LogoZeit.laeuftAb(n, z, faellig.b, umwelt(zeit)).zustand;
        nimm(LogoZeit.rechne(n, z, ein, umwelt(zeit)), zeit);
        continue;
      }
      if (aktionen.length && aktionen[0][0] === zeit) {
        // Was zum selben Zeitpunkt bedient wird, sieht der Kern in einem Schritt.
        while (aktionen.length && aktionen[0][0] === zeit) { const a = aktionen.shift(); ein[a[1] - 1] = a[2]; }
        nimm(LogoZeit.rechne(n, z, ein, umwelt(zeit)), zeit);
        continue;
      }
      versatz = kal(stellen.shift()[1]) - zeit;
      uhr = LogoZeit.uhren(n, versatz + zeit);
      const genau = LogoZeit.naechsterSchaltpunkt(n, versatz + zeit - 1);
      impuls(zeit, genau && genau.bei === versatz + zeit ? genau.impuls : uhr.map(() => 0));
    }
    return spur;
  }

  return { netz, lauf };
})();
''';
