import 'plan_kern_zugriff.dart';

/// Die Anschlussbezeichnungen je Bauteiltyp, die die Formregel verlangt; bei den
/// Hilfskontakten die der ersten Ordnungsziffer.
const _bezeichnungen = {
  'taster_s': {'o': '13', 'u': '14'},
  'taster_oe': {'o': '11', 'u': '12'},
  'schliesser': {'o': '13', 'u': '14'},
  'oeffner': {'o': '21', 'u': '22'},
  'spule': {'o': 'A1', 'u': 'A2'},
  'ls1': {'o1': '1', 'u1': '2'},
  'hauptkontakt3': _pole3,
  'motorschutzschalter': _pole3,
  'motorschutzrelais': _pole3,
  'sicherung3': _pole3,
};
const _pole3 = {
  'o1': '1', 'u1': '2', 'o2': '3', 'u2': '4', 'o3': '5', 'u3': '6', //
};

/// Der Plan der Skizze, normgerecht beschriftet, mit dem Programm [bloecke] in
/// der LOGO!.
Map<String, Object?> fertigerPlan(
  PlanSkizze s, [
  List<Map<String, Object?>>? bloecke,
]) {
  final plan = s.plan;
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    final typ = b['typ'];
    if (typ == 'logo') b['inneres'] = {'bloecke': bloecke};
    b['anschluesse'] = typ == 'oeffner' && b['bmk'] == 'F2'
        ? {'o': '95', 'u': '96'}
        : _bezeichnungen[typ] ?? <String, String>{};
  }
  return plan;
}

Map<String, Object?> baustein(
  String id,
  String typ,
  List<String> ein, {
  List<int> negiert = const [],
}) => {
  'id': id,
  'typ': typ,
  'ein': ein,
  if (negiert.isNotEmpty) 'neg_ein': negiert,
};

/// Die Speisung der Steuerung hinter F1 und der gemeinsame Aus-Zweig: Der Öffner
/// von F2 liegt in Reihe mit S0 am Eingang [eingang] der LOGO!. In der Reihe zur
/// Spule vergäße das Programm den Befehl beim Auslösen nicht, und das Schütz
/// zöge nach dem Zurücksetzen von selbst wieder an.
void _steuerung(PlanSkizze s, String eingang) {
  s
    ..bauteil('F1', 'ls1', 'F1')
    ..bauteil('F2H', 'oeffner', 'F2')
    ..bauteil('S0', 'taster_oe', 'S0')
    ..kette(['L1', 'F1.o1'])
    ..kette(['F1.u1', 'F2H.o'])
    ..kette(['F2H.u', 'S0.o'])
    ..kette(['S0.u', 'K.$eingang'])
    ..kette(['F1.u1', 'K.l1'])
    ..kette(['K.n', 'N']);
}

void _taster(PlanSkizze s, String name, String eingang) => s
  ..bauteil(name, 'taster_s', name)
  ..kette(['F1.u1', '$name.o'])
  ..kette(['$name.u', 'K.$eingang']);

/// Das Programm zu [selbsthaltungMitLogo].
List<Map<String, Object?>> selbsthaltungsProgramm() => [
  baustein('B1', 'OR', ['I1', 'Q1']),
  baustein('B2', 'AND', ['B1', 'I2']),
  baustein('Q1', 'Q', ['B2']),
];

/// Selbsthaltung: S1 an I1, S0 (Öffner) an I2, der Ausgang Q1 der LOGO! schaltet
/// das Schütz Q1. Ohne [programm] gilt [selbsthaltungsProgramm].
Map<String, Object?> selbsthaltungMitLogo([
  List<Map<String, Object?>>? programm,
]) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('Q2', 'motorschutzschalter', 'Q2')
    ..bauteil('Q1H', 'hauptkontakt3', 'Q1')
    ..bauteil('F2', 'motorschutzrelais', 'F2')
    ..bauteil('M', 'motor3', 'M1');
  for (final (k, klemme) in ['u1', 'v1', 'w1'].indexed) {
    final p = k + 1;
    s
      ..kette(['L$p', 'Q2.o$p'])
      ..kette(['Q2.u$p', 'Q1H.o$p'])
      ..kette(['Q1H.u$p', 'F2.o$p'])
      ..kette(['F2.u$p', 'M.$klemme']);
  }
  _steuerung(s, 'i2');
  _taster(s, 'S1', 'i1');
  s
    ..bauteil('Q1A', 'spule', 'Q1')
    ..bauteil('Q1S', 'schliesser', 'Q1')
    ..bauteil('P1', 'leuchte', 'P1')
    ..kette(['F1.u1', 'K.q11'])
    ..kette(['K.q12', 'Q1A.o'])
    ..kette(['Q1A.u', 'N'])
    ..kette(['F1.u1', 'Q1S.o'])
    ..kette(['Q1S.u', 'P1.o'])
    ..kette(['P1.u', 'N'])
    // Zuletzt, weil sie breiter ist als der Abstand der Bauteile in der Skizze.
    ..bauteil('K', 'logo', 'K1');
  return fertigerPlan(s, programm ?? selbsthaltungsProgramm());
}

/// Wendeschaltung: S1 an I1, S2 an I2, S0 (Öffner) an I3; das Programm verriegelt
/// Schütze und Taster. Mit [verdrahtet] liegt in jedem Spulenpfad zusätzlich der
/// Öffner des anderen Schützes.
Map<String, Object?> wendeschuetzMitLogo({required bool verdrahtet}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('F3', 'sicherung3', 'F3')
    ..bauteil('Q1H', 'hauptkontakt3', 'Q1')
    ..bauteil('Q2H', 'hauptkontakt3', 'Q2')
    ..bauteil('F2', 'motorschutzrelais', 'F2')
    ..bauteil('M', 'motor3', 'M1');
  for (final (k, klemme) in ['u1', 'v1', 'w1'].indexed) {
    final p = k + 1;
    s
      ..kette(['L$p', 'F3.o$p'])
      ..kette(['F3.u$p', 'Q1H.o$p'])
      ..kette(['F3.u$p', 'Q2H.o$p'])
      ..kette(['Q1H.u$p', 'F2.o$p'])
      // Q2 vertauscht L1 und L3.
      ..kette(['Q2H.u$p', 'F2.o${4 - p}'])
      ..kette(['F2.u$p', 'M.$klemme']);
  }
  _steuerung(s, 'i3');
  _taster(s, 'S1', 'i1');
  _taster(s, 'S2', 'i2');
  for (final (n, anderes) in [(1, 2), (2, 1)]) {
    s
      ..bauteil('A$n', 'spule', 'Q$n')
      ..kette(['F1.u1', 'K.q${n}1']);
    if (verdrahtet) {
      s
        ..bauteil('V$n', 'oeffner', 'Q$anderes')
        ..kette(['K.q${n}2', 'V$n.o'])
        ..kette(['V$n.u', 'A$n.o']);
    } else {
      s.kette(['K.q${n}2', 'A$n.o']);
    }
    s.kette(['A$n.u', 'N']);
  }
  s.bauteil('K', 'logo', 'K1');
  return fertigerPlan(s, [
    baustein('B1', 'OR', ['I1', 'Q1']),
    baustein('B2', 'AND', ['B1', 'I3', 'I2', 'Q2'], negiert: [3, 4]),
    baustein('Q1', 'Q', ['B2']),
    baustein('B3', 'OR', ['I2', 'Q2']),
    baustein('B4', 'AND', ['B3', 'I3', 'I1', 'Q1'], negiert: [3, 4]),
    baustein('Q2', 'Q', ['B4']),
  ]);
}

/// Die [aufgabe], die zusätzlich die LOGO! K1 als Betriebsmittel nennt.
Map<String, Object?> mitK1(Map<String, Object?> aufgabe) => {
  ...aufgabe,
  'betriebsmittel': [
    ...aufgabe['betriebsmittel'] as List,
    {'kennzeichen': 'K1', 'art': 'logo', 'text': 'Kleinsteuerung'},
  ],
};
