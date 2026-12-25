import 'dart:convert';

import 'package:test/test.dart';

import 'plan_kern_zugriff.dart';

/// Hilfen für die Tests in JavaScript: ein Prüfer für Ausdrücke und die Suche
/// in Scheiben.
///
/// `Orakel` ist ein Prüfer für Ausdrücke, der nichts vom Prüfkern benutzt außer dem
/// gemeinsamen Parser: Er liest Beobachtungen, die der Test selbst aus dem
/// Simulationskern gewonnen hat (Name → 0/1, auch `rechts(M1)` und so fort),
/// und wertet den Ausdruck der Anforderung für einen Schritt aus.
const orakelJs = '''
var Orakel = {
  gilt: function (ausdruck, vorher, nachher) {
    var schluessel = Object.keys(nachher).sort();
    var namen = new Map();
    schluessel.forEach(function (n, k) { if (n.indexOf('(') < 0) namen.set(n, { art: 'a', k: k }); });
    var funktionen = {};
    ['oeffner', 'schliesser', 'rechts', 'links', 'stern', 'dreieck', 'spannung'].forEach(function (f) {
      funktionen[f] = function (x) {
        var i = schluessel.indexOf(f + '(' + x + ')');
        return i < 0 ? null : { art: 'a', k: i };
      };
    });
    var baum = ElektroAusdruck.parse(ausdruck, namen, { funktionen: funktionen, muster: '[0-9]*[A-Za-z][A-Za-z0-9_]*' });
    var vektor = function (o) { return { aus: schluessel.map(function (n) { return o[n]; }) }; };
    return ElektroAusdruck.werte(baum, vektor(vorher), vektor(nachher)) === 1;
  }
};
var Scheiben = {
  lauf: function (aufgabe, plan, n) {
    var s = PlanPruef.starteBewertung(aufgabe, plan);
    while (!s.laufeSchritte(n)) { }
    return s.bericht;
  },
  zwischen: function (aufgabe, plan) {
    var s = PlanPruef.starteBewertung(aufgabe, plan);
    var vorher = s.bericht;
    var fertigVorher = s.fertig;
    s.laufeSchritte(1000000);
    return { vorher: vorher, fertigVorher: fertigVorher, nachher: s.bericht, fertigNachher: s.fertig };
  }
};
''';

/// Der Kern mit Prüfer.
Future<PlanKernZugriff> ladePruefKern() =>
    PlanKernZugriff.laden(zusatz: orakelJs);

/// Eine Kopie von [wert] (JSON), die der Aufrufer verändern darf.
T kopie<T>(T wert) => jsonDecode(jsonEncode(wert)) as T;

/// Die Zeile der Anforderung [id] im Bericht.
Map<String, Object?> zeile(Map<String, Object?> bericht, String id) =>
    ((bericht['ergebnisse'] as List).cast<Map>().singleWhere(
      (z) => z['id'] == id,
    )).cast();

/// Die Kennungen der Verhaltensanforderungen, die nicht erfüllt sind
/// (Formregeln und die eingebaute Zeile `stabil` zählen nicht).
Set<String> verletzt(Map<String, Object?> bericht) => {
  for (final z in (bericht['ergebnisse'] as List).cast<Map>())
    if (z['id'] != 'stabil' && z['art'] != 'form' && z['erfuellt'] == false)
      z['id'] as String,
};

/// Die Punkte, die alle Anforderungen der Aufgabe zusammen geben, Verhalten und
/// Formregeln.
int gesamtpunkte(Map<String, Object?> aufgabe) => [
  for (final a in (aufgabe['anforderungen'] as List).cast<Map>())
    (a['punkte'] as int?) ?? 0,
].fold(0, (s, p) => s + p);

/// Die Beobachtungen eines Laufs: jede Größe der Aufgabe als 0/1, bestimmt nur
/// aus der Anzeige des Simulationskerns und dem Plan (für `oeffner` und
/// `schliesser`), nie aus dem Prüfkern.
Map<String, int> beobachtung(
  Lauf lauf,
  Map<String, Object?> aufgabe,
  Map<String, Object?> plan,
) {
  int b(bool x) => x ? 1 : 0;
  final o = <String, int>{'kurzschluss': b(lauf.ks)};
  for (final bm in (aufgabe['betriebsmittel'] as List).cast<Map>()) {
    final name = bm['kennzeichen'] as String;
    switch (bm['art'] as String) {
      case 'taster' || 'schalter' || 'not_halt' || 'grenztaster':
      case 'naeherungsschalter':
        o[name] = b(lauf.betaetigt(name));
        final typen = _kontaktTypen(plan, name);
        o['oeffner($name)'] = b(typen.isNotEmpty && typen.every(_istOeffner));
        o['schliesser($name)'] = b(typen.isNotEmpty && !typen.any(_istOeffner));
      case 'sicherung' ||
          'leitungsschutzschalter' ||
          'motorschutzschalter' ||
          'motorschutzrelais':
        o[name] = b(lauf.ausgeloest(name));
      case 'schuetz' || 'zeitrelais_anzug' || 'zeitrelais_abfall':
        o[name] = b(lauf.angezogen(name));
      case 'leuchte':
        o[name] = b(lauf.leuchtet(name));
      case 'logo':
        // Keine Größe der Anforderungen: Beobachtet wird, was sie schaltet.
        break;
      default:
        final m = lauf.motor(name);
        final laeuft = m['laeuft'] == true;
        o[name] = b(laeuft);
        o['rechts($name)'] = b(laeuft && m['richtung'] == 'rechts');
        o['links($name)'] = b(laeuft && m['richtung'] == 'links');
        o['stern($name)'] = b(laeuft && m['schaltung'] == 'stern');
        o['dreieck($name)'] = b(laeuft && m['schaltung'] == 'dreieck');
        o['spannung($name)'] = b(lauf.spannung(name));
    }
  }
  return o;
}

/// Die Typen der Kontaktsymbole mit dem Kennzeichen [name] im Plan.
List<String> _kontaktTypen(Map<String, Object?> plan, String name) => [
  for (final b in (plan['bauteile'] as List).cast<Map>())
    if (b['bmk'] == name) b['typ'] as String,
];

bool _istOeffner(String typ) =>
    typ.endsWith('_oe') || typ.startsWith('oeffner');

/// Was das Nachspielen eines Gegenbeispiels zeigt: die Beobachtung nach dem
/// Einschalten und nach jedem Schritt (`schritte[0]` ist das Einschalten) und
/// der Lauf am Ende. `schwingt` ist wahr, wenn der Ablauf in ein Schwingen
/// führte; dann endet die Liste davor.
class Nachspiel {
  final List<Map<String, int>> schritte;
  final Lauf lauf;
  final bool schwingt;

  Nachspiel(this.schritte, this.lauf, this.schwingt);
}

/// Spielt `start` und `ablauf` einer Zeile des Berichts mit dem Simulationskern
/// nach, Schritt für Schritt über seine öffentlichen Funktionen: Die Nummern
/// der Quellen werden mit der Liste `quellen` des Berichts in Betätigungen
/// übersetzt (die der Aufgabe zuerst, danach die fremden des Plans; ein
/// Betriebsmittel ohne Kennzeichen heißt wie seine Kennung).
Nachspiel spieleNach(
  PlanKernZugriff kern,
  Map<String, Object?> aufgabe,
  Map<String, Object?> plan,
  Map<String, Object?> bericht,
  Map<String, Object?> zeile,
) {
  final quellen = [
    for (final q in bericht['quellen'] as List)
      {
        ...(q as Map).cast<String, Object?>(),
        'schluessel': q['kennzeichen'] == '' ? q['bauteil'] : q['kennzeichen'],
      },
  ];
  String name(Object? nr) => quellen[(nr as int) - 1]['schluessel'] as String;
  final start = {for (final nr in zeile['start'] as List) name(nr)};
  final lauf = kern.einschalten(
    kern.uebersetze(aufgabe, plan),
    betaetigt: start,
    endstand: zeile['start_endstand'] as int?,
  );
  final schritte = <Map<String, int>>[];
  var schwingt = !lauf.stabil;
  if (!schwingt) schritte.add(beobachtung(lauf, aufgabe, plan));
  for (final paar in (zeile['ablauf'] as List).cast<List>()) {
    if (schwingt) break;
    final q = quellen[(paar[0] as int) - 1];
    final n = q['schluessel'] as String;
    // Die dritte Zahl nennt den Endstand eines Wettlaufs.
    final endstand = paar.length > 2 ? paar[2] as int : null;
    final antwort = switch (q['ort']) {
      'ausg' => lauf.kippe(n, schutz: true, endstand: endstand),
      'zeit' => lauf.zeit(n, endstand: endstand),
      _ => lauf.kippe(n, endstand: endstand),
    };
    expect(antwort['fehler'], isNull, reason: 'Schritt $paar nicht möglich');
    if (q['ort'] == 'bet') {
      expect(lauf.betaetigt(n), paar[1] == 1, reason: 'Wert von $n');
    }
    schwingt = !lauf.stabil;
    if (!schwingt) schritte.add(beobachtung(lauf, aufgabe, plan));
  }
  return Nachspiel(schritte, lauf, schwingt);
}

/// Prüft, dass das Gegenbeispiel der Zeile [id] des Berichts, mit dem
/// Simulationskern nachgespielt, die Anforderung wirklich verletzt: Der letzte
/// Schritt verletzt den Ausdruck, kein früherer tut es (das Gegenbeispiel ist
/// das kürzeste), und der Ablauf schwingt nicht.
void pruefeGegenbeispiel(
  PlanKernZugriff kern,
  Map<String, Object?> aufgabe,
  Map<String, Object?> plan,
  Map<String, Object?> bericht,
  String id,
) {
  final z = zeile(bericht, id);
  final ausdruck =
      (aufgabe['anforderungen'] as List).cast<Map>().singleWhere(
            (a) => a['id'] == id,
          )['ausdruck']
          as String;
  if (!z.containsKey('ablauf')) {
    // Ein Ausdruck, der für den Plan fest steht, hat keinen Ablauf, nur einen Satz.
    expect(z['gegenbeispiel'], hasLength(1), reason: id);
    expect(z.containsKey('start'), isFalse, reason: id);
    return;
  }
  final nachgespielt = spieleNach(kern, aufgabe, plan, bericht, z);
  expect(nachgespielt.schwingt, isFalse, reason: '$id: schwingt im Ablauf');
  final beob = nachgespielt.schritte;
  final nullen = {for (final k in beob.first.keys) k: 0};
  bool gilt(Map<String, int> vor, Map<String, int> nach) =>
      kern.rufe('Orakel.gilt', [ausdruck, vor, nach]) == true;
  for (var i = 0; i < beob.length; i++) {
    final ok = gilt(i == 0 ? nullen : beob[i - 1], beob[i]);
    final letzter = i == beob.length - 1;
    expect(ok, !letzter, reason: '$id: Schritt $i von ${beob.length - 1}');
  }
  final text = (z['gegenbeispiel'] as List).cast<String>();
  expect(text, hasLength(beob.length), reason: '$id: eine Zeile je Schritt');
  expect(text.first, startsWith('Einschalten'));
}
