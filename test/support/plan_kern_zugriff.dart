import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/stromlaufplan/data/plan_quellen.dart';
import 'package:path/path.dart' as p;

import 'js_zugriff.dart';

/// Roher Zugriff auf die Kerndateien des Stromlaufplans (`plan-bibliothek.js`,
/// `plan-sim.js`, `plan-logo.js`, `plan-pruef.js`) in QuickJS für die Kerntests. Wie `KernZugriff` für die
/// Logikaufgabe: Aufgerufen wird mit JSON, zurück kommt JSON.
class PlanKernZugriff extends JsZugriff {
  PlanKernZugriff._(super.engine);

  /// Die Kerndateien unter `web/`, dieselben und in derselben Reihenfolge wie im
  /// Prüfkern des Plugins.
  static final _dateien = [
    for (final datei in PlanQuellen.dateien) p.split(datei),
  ];

  /// Lädt die Kerndateien; [zusatz] ist JavaScript, das danach läuft (etwa die
  /// Anmeldung einer Testattrappe für ein Bauteil mit Innenleben). Mit
  /// [zeitkern] kommt vor `plan-logo.js` der Zeitkern der LOGO! dazu.
  static Future<PlanKernZugriff> laden({
    String? zusatz,
    bool zeitkern = false,
  }) async {
    final dateien = [..._dateien];
    if (zeitkern) {
      dateien.insertAll(
        dateien.indexWhere((t) => t.last == 'plan-logo.js'),
        planZeitKernDateien.map(p.url.split),
      );
    }
    return PlanKernZugriff._(
      await JsZugriff.ladeEngine(dateien, zusatz: zusatz),
    );
  }

  /// `PlanSim.lies`: Fehler, normalisierte Bauteile, Leitungen und Strompfade.
  Map<String, Object?> lies(Object? schaltung) =>
      (rufe('PlanSim.lies', [schaltung]) as Map).cast();

  /// `PlanSim.netze`: Netznummern je Anschluss, Leitung und Schiene.
  Map<String, Object?> netze(Object? schaltung) =>
      (rufe('PlanSim.netze', [schaltung]) as Map).cast();

  /// `PlanSim.uebersetze`: die Anlage; [aufgabe] darf null sein.
  Map<String, Object?> uebersetze(Object? aufgabe, Object? schaltung) =>
      (rufe('PlanSim.uebersetze', [aufgabe, schaltung]) as Map).cast();

  /// `PlanPruef.bericht`: der Bericht über [schaltung] zur [aufgabe], bei einer
  /// Aufgabe, die sich nicht bewerten lässt, `{fehler: 'Satz'}`. [optionen]
  /// kann `grenze` nennen.
  Map<String, Object?> bericht(
    Object? aufgabe,
    Object? schaltung, [
    Map<String, Object?>? optionen,
  ]) =>
      (rufe('PlanPruef.bericht', [aufgabe, schaltung, optionen]) as Map).cast();

  /// `PlanPruef.pruefeAufgabe`: die Sätze, die die Bewertung an der Aufgabe
  /// nicht lesen kann.
  List<String> pruefeAufgabe(Object? aufgabe) => [
    for (final f in rufe('PlanPruef.pruefeAufgabe', [aufgabe]) as List) '$f',
  ];

  /// `PlanPruef.quellen`: die Ereignisquellen der Aufgabe in der Reihenfolge
  /// ihrer Nummern (ab 1).
  List<Map<String, Object?>> quellen(Object? aufgabe) => [
    for (final q in rufe('PlanPruef.quellen', [aufgabe]) as List)
      (q as Map).cast<String, Object?>(),
  ];

  /// Nur die Fehlermeldungen von `PlanSim.lies`.
  List<String> fehler(Object? schaltung) => [
    for (final f in lies(schaltung)['fehler'] as List) '$f',
  ];

  /// `PlanSim.auswerten`: Die Stellung wird mit Kennzeichen angegeben
  /// ([betaetigt] Hand- und Sensorbetätigungen, [ausgeloest] Schutzorgane,
  /// [angezogen] Spulen) und in die Felder der Anlage übersetzt.
  Auswertung auswerten(
    Map<String, Object?> anlage, {
    Set<String> betaetigt = const {},
    Set<String> ausgeloest = const {},
    Set<String> angezogen = const {},
  }) {
    final stellung = {
      'bet': _feld(anlage, 'bet', betaetigt),
      'ausg': _feld(anlage, 'ausg', ausgeloest),
      'an': _feld(anlage, 'an', angezogen),
      'aus': [
        for (final c in anlage['inneres'] as List)
          for (var k = 0; k < ((c as Map)['ausgaenge'] as List).length; k++) 0,
      ],
    };
    final roh = (rufe('PlanSim.auswerten', [anlage, stellung]) as Map)
        .cast<String, Object?>();
    return Auswertung._(this, anlage, stellung, roh);
  }

  /// Ein Lauf über [anlage]: einschalten und Ereignisse nach Kennzeichen. Mit
  /// [endstand] (ab 1) folgt er diesem Endstand eines Wettlaufs, sonst dem, den
  /// `PlanSim.einschalten` nimmt.
  Lauf einschalten(
    Map<String, Object?> anlage, {
    Set<String> betaetigt = const {},
    int? endstand,
  }) => Lauf._(this, anlage, betaetigt, endstand);

  static List<int> _feld(
    Map<String, Object?> anlage,
    String liste,
    Set<String> gesetzt,
  ) {
    final bm = (anlage['betriebsmittel'] as List).cast<Map>();
    return [
      for (final i in (anlage[liste] as List).cast<int>())
        gesetzt.contains(_name(bm[i])) ? 1 : 0,
    ];
  }
}

/// Wie die Tests ein Betriebsmittel der Anlage ansprechen: mit seinem
/// Kennzeichen, ein namenloses mit der Kennung seines Hauptsymbols.
String _name(Map bm) => bm['kennzeichen'] == ''
    ? bm['anonymId'] as String
    : bm['kennzeichen'] as String;

/// Ergebnis von `PlanSim.auswerten`, mit Kennzeichen statt Listenindizes
/// abfragbar.
class Auswertung {
  final PlanKernZugriff _kern;
  final Map<String, Object?> _anlage;
  final Map<String, Object?> _stellung;
  final Map<String, Object?> roh;

  Auswertung._(this._kern, this._anlage, this._stellung, this.roh);

  List<Map<String, Object?>> get _betriebsmittel => [
    for (final b in _anlage['betriebsmittel'] as List)
      (b as Map).cast<String, Object?>(),
  ];

  int _index(String kennzeichen) {
    final i = _betriebsmittel.indexWhere((b) => _name(b) == kennzeichen);
    if (i < 0) throw StateError('Kein Betriebsmittel $kennzeichen');
    return i;
  }

  bool erregt(String kennzeichen) {
    final bm = _betriebsmittel[_index(kennzeichen)];
    return (roh['erregt'] as List)[bm['platz'] as int] == 1;
  }

  bool leuchtet(String kennzeichen) =>
      (roh['leuchtet'] as List)[_index(kennzeichen)] == 1;

  /// `{laeuft, richtung, schaltung}` des Motors.
  Map<String, Object?> motor(String kennzeichen) =>
      ((roh['motor'] as List)[_index(kennzeichen)] as Map).cast();

  bool get kurzschluss => roh['kurzschluss'] as bool;

  bool get ungeschuetzt => roh['ungeschuetzt'] as bool;

  /// Kennzeichen der auslösenden Schutzorgane, sortiert.
  List<String> get loestAus {
    final ausg = (_anlage['ausg'] as List).cast<int>();
    final bm = _betriebsmittel;
    return [
      for (final p in (roh['loestAus'] as List).cast<int>()) _name(bm[ausg[p]]),
    ]..sort();
  }

  /// Die Diagnosetexte zum Verbraucher mit [kennzeichen] (`PlanSim.diagnosen`).
  List<String> diagnosen(String kennzeichen) => [
    for (final d
        in _kern.rufe('PlanSim.diagnosen', [_anlage, _stellung]) as List)
      if ((d as Map)['kennzeichen'] == kennzeichen) d['text'] as String,
  ];
}

/// Baut einen kleinen Plan wie eine Netzliste: Bauteile werden weit
/// auseinander gesetzt und nur über Leitungen mit `von`/`nach` verbunden, die
/// Schienen heißen wie ihr Leiter.
class PlanSkizze {
  final List<Map<String, Object?>> _bauteile = [];
  final List<Map<String, Object?>> _leitungen = [];
  var _schienen = 0;

  /// Eine Schiene für [leiter] (`L1` … `PE`); ihre Kennung ist der Leiter.
  void schiene(String leiter) {
    _bauteile.add({
      'id': leiter,
      'typ': 'schiene',
      'leiter': leiter,
      'x': 3000,
      'y': 200 + 50 * _schienen++,
      'laenge': 10,
    });
  }

  /// Die Schienen L1, L2, L3, N und PE.
  void alleSchienen() => ['L1', 'L2', 'L3', 'N', 'PE'].forEach(schiene);

  /// Ein Bauteil [id] vom Typ [typ] mit Kennzeichen [bmk].
  void bauteil(String id, String typ, [String bmk = '']) {
    _bauteile.add({
      'id': id,
      'typ': typ,
      'bmk': bmk,
      'x': 100 * _bauteile.length,
      'y': 0,
    });
  }

  /// Verbindet die Enden [von] und [nach] („Bauteil.Anschluss“ oder
  /// Schiene).
  void draht(String von, String nach) => _leitungen.add({
    'id': 'W${_leitungen.length + 1}',
    'von': von,
    'nach': nach,
  });

  /// Verbindet nacheinander die Enden [enden] mit je einer Leitung.
  void kette(List<String> enden) {
    for (var i = 1; i < enden.length; i++) {
      draht(enden[i - 1], enden[i]);
    }
  }

  Map<String, Object?> get plan => {
    'bauteile': _bauteile,
    'leitungen': _leitungen,
  };
}

/// Ein Lauf eines Plans: `einschalten` und `schritt` mit dem Zustand im
/// Gedächtnis, Ereignisse und Abfragen nach Kennzeichen.
class Lauf {
  final PlanKernZugriff _kern;
  final Map<String, Object?> anlage;
  late Map<String, Object?> zustand;
  late Map<String, Object?> letztes;

  Lauf._(this._kern, this.anlage, Set<String> betaetigt, int? endstand) {
    final start = {'bet': PlanKernZugriff._feld(anlage, 'bet', betaetigt)};
    _uebernimm(_ergebnis('einschalten', [anlage, start], endstand));
  }

  /// `PlanSim.einschalten` oder `PlanSim.schritt`, mit [endstand] (ab 1) der
  /// genannte Endstand von `einschaltenAlle` oder `schrittAlle`.
  Object? _ergebnis(String funktion, List<Object?> eingaben, int? endstand) {
    if (endstand == null) return _kern.rufe('PlanSim.$funktion', eingaben);
    final alle = (_kern.rufe('PlanSim.${funktion}Alle', eingaben) as Map);
    return {
      ...((alle['endstaende'] as List)[endstand - 1] as Map),
      'stabil': true,
      'schwingend': <Object?>[],
    };
  }

  /// Alle Endstände des Ereignisses „[name] kippt“, ohne es auszuführen.
  Map<String, Object?> alleEndstaende(String name) =>
      (_kern.rufe('PlanSim.schrittAlle', [
        anlage,
        zustand,
        {'art': 'eingang', 'liste': 'bet', 'i': _platz(name, 'bet')},
      ]) as Map).cast();

  List<Map> get _betriebsmittel => (anlage['betriebsmittel'] as List).cast();

  void _uebernimm(Object? roh) {
    letztes = (roh as Map).cast();
    final z = letztes['zustand'];
    if (z != null) zustand = (z as Map).cast();
  }

  /// Das Ergebnis des letzten Schritts ist ein Fehlerwert.
  bool get fehlerhaft => letztes.containsKey('fehler');
  String? get fehler => letztes['fehler'] as String?;
  bool get stabil => letztes['stabil'] as bool;
  int get durchlaeufe => letztes['durchlaeufe'] as int;
  List<String> get schwingend => (letztes['schwingend'] as List).cast();
  bool get ks => zustand['ks'] == 1;

  int _platz(String name, String liste) {
    final bm = _betriebsmittel.singleWhere((b) => _name(b) == name);
    if (bm['liste'] != liste) {
      throw StateError('$name steht nicht in der Liste $liste');
    }
    return bm['platz'] as int;
  }

  Map<String, Object?> get anzeige =>
      (_kern.rufe('PlanSim.anzeige', [anlage, zustand]) as Map).cast();

  Map<String, Object?> _bm(String name) {
    final i = _betriebsmittel.indexWhere((b) => _name(b) == name);
    return ((anzeige['betriebsmittel'] as List)[i] as Map).cast();
  }

  bool angezogen(String name) => _bm(name)['angezogen'] as bool;
  bool erregt(String name) => _bm(name)['erregt'] as bool;
  bool leuchtet(String name) => _bm(name)['leuchtet'] as bool;
  bool ausgeloest(String name) => _bm(name)['ausgeloest'] as bool;
  bool betaetigt(String name) => _bm(name)['betaetigt'] as bool;
  Map<String, Object?> motor(String name) => (_bm(name)['motor'] as Map).cast();

  /// An mindestens einer Klemme des Motors [name] liegt ein Außenleiter
  /// (gleich ob er läuft), gelesen aus den Netzen der Anzeige und den Klemmen
  /// des Hauptsymbols in der Anlage.
  bool spannung(String name) {
    final bm = _betriebsmittel.singleWhere((b) => _name(b) == name);
    final haupt = (anlage['bauteile'] as List).cast<Map>().singleWhere(
      (b) => b['id'] == (bm['haupt'] as List).first,
    );
    final netze = (anzeige['netze'] as List).cast<List>();
    return [for (final n in (haupt['netze'] as Map).values) ...netze[n as int]]
        .any(const ['L1', 'L2', 'L3'].contains);
  }

  /// Die Zeitabläufe, die ausstehen, als Kennzeichen.
  List<String> get ausstehend => [
    for (final e in _kern.rufe('PlanSim.ereignisse', [anlage, zustand]) as List)
      (e as Map)['kennzeichen'] as String,
  ];

  /// Ein Eingang oder ein Schutzorgan kippt (`bet` oder `ausg`).
  Map<String, Object?> kippe(
    String name, {
    bool schutz = false,
    int? endstand,
  }) {
    final liste = schutz ? 'ausg' : 'bet';
    return ereignis({
      'art': 'eingang',
      'liste': liste,
      'i': _platz(name, liste),
    }, endstand: endstand);
  }

  /// Der Zeitablauf des Relais [name].
  Map<String, Object?> zeit(String name, {int? endstand}) =>
      ereignis({'art': 'zeit', 'k': _platz(name, 'an')}, endstand: endstand);

  /// Drücken und Loslassen eines Tasters.
  void tippe(String name) {
    kippe(name);
    kippe(name);
  }

  /// Ein Ereignis in der Form des Kerns.
  Map<String, Object?> ereignis(Map<String, Object?> e, {int? endstand}) {
    _uebernimm(_ergebnis('schritt', [anlage, zustand, e], endstand));
    return letztes;
  }

  /// Alles, was ein Beobachter sieht, als Text; unabhängig von
  /// Listenreihenfolgen der Anlage.
  String beobachtung() {
    final a = anzeige;
    final teile = <String>[];
    for (final b in (a['betriebsmittel'] as List).cast<Map>()) {
      final merk = [
        if (b['angezogen'] == true) 'an',
        if (b['ausgeloest'] == true) 'ausg',
        if (b['betaetigt'] == true) 'bet',
        if (b['leuchtet'] == true) 'licht',
        if (b['motor'] != null) '${b['motor']}',
      ];
      teile.add('${b['name']}:${merk.join(',')}');
    }
    teile.sort();
    return '${teile.join(' ')} ks=${a['ks']} stabil=$stabil';
  }
}

/// Die Aufgabe eines Beispiels unter `test/stromlaufplan/beispiele/`.
Map<String, Object?> beispielAufgabe(String beispiel) => (jsonDecode(
  File('test/stromlaufplan/beispiele/$beispiel/aufgabe.json')
      .readAsStringSync(),
) as Map).cast();

/// Eine Lösungsdatei (`muster`, `flattert`, …) eines Beispiels.
Map<String, Object?> beispielLoesung(String beispiel, String name) =>
    (jsonDecode(
      File('test/stromlaufplan/beispiele/$beispiel/loesungen/$name.json')
          .readAsStringSync(),
    ) as Map).cast();
