import '../support/plan_kern_zugriff.dart';

/// Kleine Schaltungen für die Tests von Schritt, Zeit und Reihenfolge. Alle
/// Kennzeichen sind benannt; die Kennungen der Bauteile sind frei gewählt.

/// Selbsthaltung: S0 (Taster, Öffner) und S1 (Taster, Schließer) schalten Q1,
/// dessen Schließer S1 überbrückt. Mit [schutzrelais] liegt der Öffner
/// (95-96) von F2 in Reihe zur Spule.
PlanSkizze selbsthaltung({bool schutzrelais = false}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('S0', 'taster_oe', 'S0')
    ..bauteil('S1', 'taster_s', 'S1')
    ..bauteil('K', 'schliesser', 'Q1')
    ..bauteil('A', 'spule', 'Q1');
  if (schutzrelais) {
    s
      ..bauteil('R', 'motorschutzrelais', 'F2')
      ..bauteil('FR', 'oeffner', 'F2');
  }
  s
    ..kette(['L1', 'S0.o'])
    ..kette(['S0.u', 'S1.o'])
    ..draht('S0.u', 'K.o')
    ..kette(['S1.u', 'K.u'])
    ..kette(['K.u', schutzrelais ? 'FR.o' : 'A.o']);
  if (schutzrelais) s.kette(['FR.u', 'A.o']);
  s.kette(['A.u', 'N']);
  return s;
}

/// Ein Taster und ein Schalter, jeder schaltet seine Leuchte.
PlanSkizze tasterUndSchalter() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('T', 'taster_s', 'S1')
  ..bauteil('W', 'schalter_s', 'S2')
  ..bauteil('P', 'leuchte', 'P1')
  ..bauteil('Q', 'leuchte', 'P2')
  ..kette(['L1', 'T.o'])
  ..kette(['T.u', 'P.o'])
  ..kette(['P.u', 'N'])
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'Q.o'])
  ..kette(['Q.u', 'N']);

/// Leuchte P1 hinter der Sicherung F1.
PlanSkizze sicherungMitLeuchte() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('F', 'sicherung1', 'F1')
  ..bauteil('P', 'leuchte', 'P1')
  ..kette(['L1', 'F.o1'])
  ..kette(['F.u1', 'P.o'])
  ..kette(['P.u', 'N']);

/// Der Schalter S1 legt L1 hinter der Sicherung F1 an N (Kurzschluss);
/// S2 ist ein zweiter, unbeteiligter Schalter.
PlanSkizze kurzschlussHinterSicherung() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('F', 'sicherung1', 'F1')
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('V', 'schalter_s', 'S2')
  ..kette(['L1', 'F.o1'])
  ..kette(['F.u1', 'W.o'])
  ..kette(['W.u', 'N']);

/// Wie [kurzschlussHinterSicherung] ohne Sicherung.
PlanSkizze kurzschlussUngeschuetzt() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('V', 'schalter_s', 'S2')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'N']);

/// Wendeschützschaltung mit Motor M1 an F1. Der Schalter S1 legt in
/// Stellung 0 Q2 (links) an, betätigt Q1 (rechts). Mit [verriegelt] liegt in
/// jedem Spulenpfad der Öffner des anderen Schützes.
PlanSkizze wendeschuetz({required bool verriegelt}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('F', 'sicherung3', 'F1')
    ..bauteil('H1', 'hauptkontakt3', 'Q1')
    ..bauteil('H2', 'hauptkontakt3', 'Q2')
    ..bauteil('M', 'motor3', 'M1')
    ..bauteil('SA', 'schalter_s', 'S1')
    ..bauteil('SB', 'schalter_oe', 'S1')
    ..bauteil('A1', 'spule', 'Q1')
    ..bauteil('A2', 'spule', 'Q2');
  if (verriegelt) {
    s
      ..bauteil('V1', 'oeffner', 'Q1')
      ..bauteil('V2', 'oeffner', 'Q2');
  }
  for (var k = 1; k <= 3; k++) {
    s.kette(['L$k', 'F.o$k']);
  }
  // Q1 dreht rechts, Q2 vertauscht L1 und L2.
  s
    ..kette(['F.u1', 'H1.o1'])
    ..kette(['F.u2', 'H1.o2'])
    ..kette(['F.u3', 'H1.o3'])
    ..kette(['F.u2', 'H2.o1'])
    ..kette(['F.u1', 'H2.o2'])
    ..kette(['F.u3', 'H2.o3']);
  for (final h in ['H1', 'H2']) {
    s
      ..kette(['$h.u1', 'M.u1'])
      ..kette(['$h.u2', 'M.v1'])
      ..kette(['$h.u3', 'M.w1']);
  }
  s
    ..kette(['L1', 'SA.o'])
    ..kette(['SA.u', verriegelt ? 'V2.o' : 'A1.o']);
  if (verriegelt) s.kette(['V2.u', 'A1.o']);
  s.kette(['A1.u', 'N']);
  s
    ..kette(['L1', 'SB.o'])
    ..kette(['SB.u', verriegelt ? 'V1.o' : 'A2.o']);
  if (verriegelt) s.kette(['V1.u', 'A2.o']);
  s.kette(['A2.u', 'N']);
  return s;
}

/// Die Leuchte P1 hinter einem Schließer des Zeitrelais K1, das der
/// Schalter S1 einschaltet. [typ] ist `anzug` oder `abfall`.
PlanSkizze zeitrelais(String typ) => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('A', 'spule_$typ', 'K1')
  ..bauteil('K', 'schliesser_$typ', 'K1')
  ..bauteil('P', 'leuchte', 'P1')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'A.o'])
  ..kette(['A.u', 'N'])
  ..kette(['L1', 'K.o'])
  ..kette(['K.u', 'P.o'])
  ..kette(['P.u', 'N']);

/// Ein Relais, das über seinen eigenen Öffner gespeist wird.
PlanSkizze selbstOeffner() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('KO', 'oeffner', 'K1')
  ..bauteil('KS', 'spule', 'K1')
  ..kette(['L1', 'KO.o'])
  ..kette(['KO.u', 'KS.o'])
  ..kette(['KS.u', 'N']);

/// Stern-Dreieck-Anlauf: S1 startet Q1 (Netz) und K4 (anzugverzögert); Q2
/// (Stern) zieht, solange K4 nicht abgelaufen ist, Q3 (Dreieck) danach. Jedes
/// Schütz sperrt das andere durch seinen Öffner.
PlanSkizze sternDreieck() {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('F', 'sicherung3', 'F1')
    ..bauteil('H1', 'hauptkontakt3', 'Q1')
    ..bauteil('H2', 'hauptkontakt3', 'Q2')
    ..bauteil('H3', 'hauptkontakt3', 'Q3')
    ..bauteil('M', 'motor6', 'M1')
    ..bauteil('SW', 'schalter_s', 'S1')
    ..bauteil('A1', 'spule', 'Q1')
    ..bauteil('A2', 'spule', 'Q2')
    ..bauteil('A3', 'spule', 'Q3')
    ..bauteil('A4', 'spule_anzug', 'K4')
    ..bauteil('KO', 'oeffner_anzug', 'K4')
    ..bauteil('KS', 'schliesser_anzug', 'K4')
    ..bauteil('V2', 'oeffner', 'Q2')
    ..bauteil('V3', 'oeffner', 'Q3');
  for (var k = 1; k <= 3; k++) {
    s
      ..kette(['L$k', 'F.o$k'])
      ..kette(['F.u$k', 'H1.o$k'])
      ..kette(['F.u$k', 'H3.o$k']);
  }
  s
    ..kette(['H1.u1', 'M.u1'])
    ..kette(['H1.u2', 'M.v1'])
    ..kette(['H1.u3', 'M.w1'])
    // Stern: die drei Enden der Wicklungen an einen Sternpunkt.
    ..kette(['H2.o1', 'M.u2'])
    ..kette(['H2.o2', 'M.v2'])
    ..kette(['H2.o3', 'M.w2'])
    ..kette(['H2.u1', 'H2.u2', 'H2.u3'])
    // Dreieck: u1-w2, v1-u2, w1-v2.
    ..kette(['H3.u1', 'M.w2'])
    ..kette(['H3.u2', 'M.u2'])
    ..kette(['H3.u3', 'M.v2'])
    // Steuerung
    ..kette(['L1', 'SW.o'])
    ..kette(['SW.u', 'A1.o'])
    ..kette(['A1.u', 'N'])
    ..kette(['SW.u', 'A4.o'])
    ..kette(['A4.u', 'N'])
    ..kette(['SW.u', 'KO.o'])
    ..kette(['KO.u', 'V3.o'])
    ..kette(['V3.u', 'A2.o'])
    ..kette(['A2.u', 'N'])
    ..kette(['SW.u', 'KS.o'])
    ..kette(['KS.u', 'V2.o'])
    ..kette(['V2.u', 'A3.o'])
    ..kette(['A3.u', 'N']);
  return s;
}

/// Ein Ereignis einer Folge: `kippe` (Hand- oder Sensorbetätigung), `schutz`
/// (Schutzorgan auslösen oder zurücksetzen) oder `zeit` (Ablauf), je mit dem
/// Kennzeichen.
typedef Schritt = (String, String);

/// Eine Schaltung mit einer Folge von Ereignissen für den Vergleich.
class Fall {
  final String name;
  final PlanSkizze Function() bau;
  final List<Schritt> folge;
  const Fall(this.name, this.bau, this.folge);
}

/// Die Schaltungen, deren Ablauf von der Reihenfolge der Eingabe nicht
/// abhängen darf.
final faelle = <Fall>[
  Fall(
    'Selbsthaltung mit Motorschutzrelais',
    () => selbsthaltung(schutzrelais: true),
    const [
      ('kippe', 'S1'),
      ('kippe', 'S1'),
      ('schutz', 'F2'),
      ('schutz', 'F2'),
      ('kippe', 'S1'),
      ('kippe', 'S1'),
      ('kippe', 'S0'),
    ],
  ),
  Fall('Kurzschluss hinter Sicherung', kurzschlussHinterSicherung, const [
    ('kippe', 'S1'),
    ('kippe', 'S2'),
    ('schutz', 'F1'),
    ('kippe', 'S1'),
  ]),
  Fall(
    'Wendeschütz ohne Verriegelung',
    () => wendeschuetz(verriegelt: false),
    const [('kippe', 'S1'), ('schutz', 'F1'), ('kippe', 'S1')],
  ),
  Fall(
    'Wendeschütz mit Verriegelung',
    () => wendeschuetz(verriegelt: true),
    const [('kippe', 'S1'), ('kippe', 'S1')],
  ),
  Fall('Stern-Dreieck', sternDreieck, const [
    ('kippe', 'S1'),
    ('zeit', 'K4'),
    ('kippe', 'S1'),
  ]),
  Fall('Abfallverzögert', () => zeitrelais('abfall'), const [
    ('kippe', 'S1'),
    ('kippe', 'S1'),
    ('zeit', 'K1'),
  ]),
];

/// Der Plan [plan] mit anderer Reihenfolge von Bauteilen und Leitungen und
/// neu vergebenen Kennungen, deren Sortierreihenfolge eine andere ist.
/// [variante] 0 kehrt die Listen um, 1 rotiert sie um ein Drittel.
Map<String, Object?> gemischt(Map<String, Object?> plan, int variante) {
  List<T> ordne<T>(List<T> liste) {
    if (variante == 0) return liste.reversed.toList();
    final n = liste.length ~/ 3;
    return [...liste.skip(n), ...liste.take(n)];
  }

  final bauteile = (plan['bauteile'] as List).cast<Map<String, Object?>>();
  final leitungen = (plan['leitungen'] as List).cast<Map<String, Object?>>();
  // Neue Kennungen: je Listenplatz, in umgekehrter Sortierfolge zur Eingabe.
  final neu = <String, String>{};
  for (var i = 0; i < bauteile.length; i++) {
    neu[bauteile[i]['id'] as String] =
        'Z${(bauteile.length - i).toString().padLeft(3, '0')}';
  }
  String ende(String e) {
    final punkt = e.indexOf('.');
    if (punkt < 0) return neu[e] ?? e;
    return '${neu[e.substring(0, punkt)]}${e.substring(punkt)}';
  }

  return {
    'bauteile': ordne([
      for (final b in bauteile) {...b, 'id': neu[b['id']]},
    ]),
    'leitungen': ordne([
      for (var i = 0; i < leitungen.length; i++)
        {
          ...leitungen[i],
          'id': 'Y${(leitungen.length - i).toString().padLeft(3, '0')}',
          'von': ende(leitungen[i]['von'] as String),
          'nach': ende(leitungen[i]['nach'] as String),
        },
    ]),
  };
}
