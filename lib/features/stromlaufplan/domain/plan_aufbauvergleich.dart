import '../../../core/json/json_lesen.dart';
import '../../logik/domain/aufbauvergleich.dart';
import '../../logik/domain/schaltung.dart';
import 'plan_netzliste.dart';
import 'plan_pruefkern.dart';
import 'stromlaufplan.dart';

/// Das Ergebnis von [vergleichePlanAufbau].
sealed class PlanAufbauvergleich {
  const PlanAufbauvergleich();
}

/// Beide Pläne haben denselben Aufbau.
final class PlanAufbauGleich extends PlanAufbauvergleich {
  const PlanAufbauGleich();
}

/// Der Aufbau unterscheidet sich, oder es lässt sich nicht sicher sagen, dass
/// er gleich ist. Die Unterschiede stehen nach Art getrennt und vollständig
/// da; wie viele ein Aufrufer zeigt, entscheidet er. [unterschiede] ist
/// dasselbe in Worten.
///
/// „Plan“ ist der verglichene Plan, „Bezug“ der, mit dem er verglichen wird.
/// Symbole, die auf beiden Seiten mit Typ, Kennzeichen, Leiter und
/// Anschlussbezeichnungen vorkommen, erscheinen nicht. Gezählt wird dabei:
/// Symbole, die darin übereinstimmen, sind austauschbar, und was eine Seite
/// davon mehr hat, bleibt übrig (welches der gleichen Stücke genannt wird, hat
/// keine Bedeutung). Die übrigen verteilen sich so:
///
/// 1. [andereBezeichnungen]: Typ, Kennzeichen und Leiter bleiben auf beiden
///    Seiten übrig. Bei mehreren (etwa zwei Schließern von Q1) wird nicht
///    gesagt, welches welchem entspricht.
/// 2. [anderesKennzeichen]: Vom Rest hat jede Seite genau ein Symbol eines Typs
///    (bei einer Schiene auch eines Leiters), und beide Pläne haben davon
///    gleich viele. Nur dann werden die zwei gepaart.
/// 3. [nurImPlan] und [nurImBezug]: alles andere.
///
/// Unabhängig davon nennt [anderesProgramm] die Bauteile mit Innenleben (die
/// LOGO!), die sich in Typ, Kennzeichen und Leiter entsprechen (oder nach Regel
/// 2 gepaart sind), deren Programm sich aber unterscheidet; verglichen wird die
/// Prüfform des Kerns, die Lage der Bausteine zählt also nicht.
///
/// Diese Listen gelten auch, wenn sich Symbole nicht unterscheiden lassen, denn
/// sie zählen nur. Die Verbindungen lassen sich dann nicht vergleichen
/// ([PlanVerbindungenNichtVerglichen.ununterscheidbar]); sind alle Listen leer,
/// ist nur das der Grund für „verschieden“.
///
/// Gar nichts verglichen ist nur, wenn ein Plan nicht vollständig zu lesen ist
/// ([nichtVergleichbar]).
final class PlanAufbauVerschieden extends PlanAufbauvergleich {
  const PlanAufbauVerschieden({
    this.nichtVergleichbar = const [],
    this.nurImPlan = const [],
    this.nurImBezug = const [],
    this.anderesKennzeichen = const [],
    this.andereBezeichnungen = const [],
    this.anderesProgramm = const [],
    this.programmParameter = const {},
    this.verbindungen = const PlanVerbindungenNichtVerglichen(),
  });

  /// Warum sich ein Plan nicht vollständig lesen lässt (der Kern kann ihn nicht
  /// lesen oder lässt Teile fallen), ein Satz je Plan. Gibt es einen, ist nichts
  /// verglichen: Alle anderen Listen sind leer.
  final List<String> nichtVergleichbar;
  final List<PlanSymbol> nurImPlan;
  final List<PlanSymbol> nurImBezug;
  final List<PlanAnderesKennzeichen> anderesKennzeichen;
  final List<PlanAndereBezeichnungen> andereBezeichnungen;

  /// Die Bauteile des Plans, deren Programm ein anderes ist als beim
  /// entsprechenden Bauteil des Bezugs.
  final List<PlanSymbol> anderesProgramm;

  /// Zu einem Bauteil aus [anderesProgramm] die Parameter der Zeitbausteine,
  /// die anders sind, wie [AufbauVerschieden.parameter] sie nennt.
  final Map<PlanSymbol, List<String>> programmParameter;
  final PlanVerbindungsvergleich verbindungen;

  /// Die Unterschiede in Worten, ein Satz je Eintrag.
  List<String> get unterschiede {
    if (nichtVergleichbar.isNotEmpty) {
      return [
        'Nicht vergleichbar, weil sich der Aufbau nicht vollständig lesen lässt.',
        ...nichtVergleichbar,
      ];
    }
    final saetze = [
      for (final s in nurImPlan) 'Symbol nur im Plan: ${_nenne(s)}',
      for (final s in nurImBezug) 'Symbol nur im Bezug: ${_nenne(s)}',
      for (final p in anderesKennzeichen)
        'Anderes Kennzeichen (${p.plan.typ}): im Plan ${_kennzeichen(p.plan)}, '
            'im Bezug ${_kennzeichen(p.bezug)}.',
      for (final g in andereBezeichnungen)
        'Andere Anschlussbezeichnungen an ${_nenne(g.plan.first)}: '
            'im Plan ${_bezeichnungen(g.plan)}, '
            'im Bezug ${_bezeichnungen(g.bezug)}.',
      for (final s in anderesProgramm)
        ['Anderes Programm: ${_nenne(s)}.', ...?programmParameter[s]].join(' '),
      ...switch (verbindungen) {
        PlanVerbindungenNichtVerglichen(:final ununterscheidbar)
            when ununterscheidbar.isEmpty =>
          const [
            'Die Verbindungen wurden nicht verglichen, weil die Symbole nicht '
                'zueinander passen.',
          ],
        PlanVerbindungenNichtVerglichen(:final ununterscheidbar) => [
          'Die Verbindungen wurden nicht verglichen, weil sich Symbole nicht '
              'unterscheiden lassen.',
          for (final g in ununterscheidbar) _gleiche(g),
        ],
        PlanVerbindungenVerglichen(:final nurImPlan, :final nurImBezug) => [
          for (final n in nurImPlan) 'Verbindung nur im Plan: ${n.zeile}',
          for (final n in nurImBezug) 'Verbindung nur im Bezug: ${n.zeile}',
        ],
      },
    ];
    return saetze.isEmpty ? const ['Der Aufbau unterscheidet sich.'] : saetze;
  }

  static String _gleiche(PlanGleicheSymbole g) {
    final wo = switch (g.seite) {
      PlanSeite.plan => 'Im Plan',
      PlanSeite.bezug => 'Im Bezug',
    };
    final worin = g.symbole.first.leiter.isEmpty
        ? 'gleicher Typ, gleiches Kennzeichen, gleiche Bezeichnungen'
        : 'gleicher Typ, gleicher Leiter';
    return '$wo nicht zu unterscheiden: '
        '${g.symbole.map((s) => s.name).join(', ')} ($worin).';
  }

  static String _nenne(PlanSymbol s) =>
      s.leiter.isEmpty ? s.name : '${s.name} ${s.leiter}';

  static String _kennzeichen(PlanSymbol s) =>
      s.kennzeichen.isEmpty ? 'ohne Kennzeichen (${s.kennung})' : s.kennzeichen;

  static String _bezeichnungen(List<PlanSymbol> symbole) {
    final je = [
      for (final s in symbole)
        s.bezeichnungen.isEmpty
            ? 'keine'
            : (s.bezeichnungen.keys.toList()..sort())
                  .map((k) => '$k = ${s.bezeichnungen[k]}')
                  .join(', '),
    ];
    return je.length == 1 ? je.single : je.map((t) => '($t)').join(' und ');
  }
}

/// Zwei Symbole desselben Typs, die sich eindeutig entsprechen und ein anderes
/// oder auf einer Seite kein Kennzeichen haben. Auch ihre Bezeichnungen können
/// sich unterscheiden.
final class PlanAnderesKennzeichen {
  const PlanAnderesKennzeichen({required this.plan, required this.bezug});

  final PlanSymbol plan;
  final PlanSymbol bezug;
}

/// Die Symbole eines Typs mit demselben Kennzeichen (bei einer Schiene
/// desselben Leiters), deren Anschlussbezeichnungen auf der anderen Seite nicht
/// vorkommen. Beide Listen sind nie leer; sind sie verschieden lang, hat eine
/// Seite auch mehr solche Symbole, ohne dass sich sagen lässt, welches.
final class PlanAndereBezeichnungen {
  const PlanAndereBezeichnungen({required this.plan, required this.bezug});

  final List<PlanSymbol> plan;
  final List<PlanSymbol> bezug;
}

/// Ob die Verbindungen verglichen sind.
sealed class PlanVerbindungsvergleich {
  const PlanVerbindungsvergleich();
}

/// Die Symbole lassen sich nicht eins zu eins zuordnen (eines nur auf einer
/// Seite, ein anderes Kennzeichen, mehrere mit anderen Bezeichnungen, mehrere
/// nicht zu unterscheidende), oder ein Plan ist nicht lesbar: Über die
/// Verbindungen ist nichts gesagt.
final class PlanVerbindungenNichtVerglichen extends PlanVerbindungsvergleich {
  const PlanVerbindungenNichtVerglichen({this.ununterscheidbar = const []});

  /// Die Symbole, die sich innerhalb eines Plans nicht unterscheiden lassen,
  /// erst die des Plans, dann die des Bezugs. Leer, wenn es daran nicht liegt.
  final List<PlanGleicheSymbole> ununterscheidbar;
}

/// Einer der beiden verglichenen Pläne (siehe [PlanAufbauVerschieden]).
enum PlanSeite { plan, bezug }

/// Mindestens zwei Symbole eines Plans mit gleichem Typ, Kennzeichen, Leiter
/// und gleichen Anschlussbezeichnungen (bei Schienen: desselben Leiters).
final class PlanGleicheSymbole {
  const PlanGleicheSymbole({required this.seite, required this.symbole});

  final PlanSeite seite;
  final List<PlanSymbol> symbole;
}

/// Jedem Symbol entspricht eines der anderen Seite (höchstens mit anderen
/// Bezeichnungen). Die Listen nennen die Netze, die die andere Seite nicht hat;
/// sind beide leer, sind die Verbindungen gleich.
final class PlanVerbindungenVerglichen extends PlanVerbindungsvergleich {
  const PlanVerbindungenVerglichen({
    required this.nurImPlan,
    required this.nurImBezug,
  });

  final List<PlanNetz> nurImPlan;
  final List<PlanNetz> nurImBezug;
}

/// Ein Netz eines Plans.
final class PlanNetz {
  const PlanNetz({required this.anschluesse, required this.zeile});

  final List<PlanNetzAnschluss> anschluesse;

  /// Das Netz als Zeile der Netzliste (`planNetzliste`).
  final String zeile;
}

/// Ein Anschluss in einem Netz; bei einer Schiene ist [anschluss] leer.
final class PlanNetzAnschluss {
  const PlanNetzAnschluss(this.symbol, this.anschluss);

  final PlanSymbol symbol;
  final String anschluss;
}

/// Vergleicht den Aufbau von [plan] mit [bezug], typisch eine Abgabe mit der
/// Musterlösung oder einer Gegenprobe derselben Aufgabe. Das Verhalten
/// vergleicht `StromlaufplanPruefkern.vergleiche`.
///
/// Gleich heißt: dieselben Symbole (Typ, Kennzeichen und Anschlussbezeichnungen,
/// bei einer Schiene der Leiter) und dieselbe Aufteilung ihrer Anschlüsse auf
/// Netze (`StromlaufplanPruefkern.netzliste`), bei Bauteilen mit Innenleben auch
/// dasselbe Programm ([PlanNetze.innenleben]); ein Anschluss heißt nach seinem
/// Symbol und seinem Platz am Symbol. Ohne Bedeutung sind die Kennungen der
/// Bauteile und Leitungen, ihre Reihenfolge in der Datei, Lage, Verlauf der
/// Leitungen und freie Texte. Auch die Zuordnungsliste eines Bauteils mit
/// Innenleben zählt nicht: Sie erklärt den Aufbau, gehört aber nicht dazu.
///
/// Im Zweifel ist das Ergebnis „verschieden“, nie fälschlich „gleich“: Zwei
/// Symbole mit gleichem Typ, Kennzeichen und gleichen Bezeichnungen (oder zwei
/// Schienen desselben Leiters) lassen sich nicht auseinanderhalten, die
/// Verbindungen lassen sich dann nicht vergleichen; ein Plan, den der Kern nicht
/// vollständig lesen kann, ist mit gar nichts zu vergleichen.
/// Es gibt keine Umformungen: Ob zwei verschieden gebaute Pläne gleichwertig
/// sind, sagen das Verhalten und das Ermessen der Lehrkraft, nicht der Aufbau.
/// Was verschieden ist, steht nach Art getrennt in [PlanAufbauVerschieden].
/// Weder die Werte noch die Texte enthalten freien Text der Pläne (siehe
/// [PlanSymbol]).
PlanAufbauvergleich vergleichePlanAufbau(
  StromlaufplanPruefkern kern,
  Stromlaufplan plan,
  Stromlaufplan bezug,
) {
  final a = _Aufbau.lies(kern, plan, 'Plan');
  final b = _Aufbau.lies(kern, bezug, 'Bezug');
  final probleme = [...a.probleme, ...b.probleme];
  if (probleme.isNotEmpty) {
    return PlanAufbauVerschieden(nichtVergleichbar: probleme);
  }
  final ununterscheidbar = [
    ...a.ununterscheidbar(PlanSeite.plan),
    ...b.ununterscheidbar(PlanSeite.bezug),
  ];
  // Mit gleichen Symbolen fallen Netze im Text zusammen; er sagt dann nichts.
  if (ununterscheidbar.isEmpty && a.text() == b.text()) {
    return const PlanAufbauGleich();
  }
  return _unterschiede(a, b, ununterscheidbar);
}

/// Ordnet die Symbole, die nicht auf beiden Seiten gleich sind, nach den Regeln
/// von [PlanAufbauVerschieden] ein und vergleicht die Netze, wenn sich jedes
/// Symbol zuordnen lässt.
PlanAufbauVerschieden _unterschiede(
  _Aufbau a,
  _Aufbau b,
  List<PlanGleicheSymbole> ununterscheidbar,
) {
  var restA = a.ohne(b);
  var restB = b.ohne(a);

  final andereBezeichnungen = <PlanAndereBezeichnungen>[];
  // Schlüssel des Bezugs, die im Netzvergleich für den des Plans stehen.
  final entspricht = <String, String>{};
  var mehrdeutig = false;
  for (final merkmal in {for (final t in restA) t.merkmal}) {
    final vonA = [
      for (final t in restA)
        if (t.merkmal == merkmal) t,
    ];
    final vonB = [
      for (final t in restB)
        if (t.merkmal == merkmal) t,
    ];
    if (vonB.isEmpty) continue;
    andereBezeichnungen.add(
      PlanAndereBezeichnungen(
        plan: [for (final t in vonA) t.symbol],
        bezug: [for (final t in vonB) t.symbol],
      ),
    );
    if (vonA.length == 1 && vonB.length == 1) {
      entspricht[vonB.single.schluessel] = vonA.single.schluessel;
    } else {
      mehrdeutig = true;
    }
    restA = [
      for (final t in restA)
        if (t.merkmal != merkmal) t,
    ];
    restB = [
      for (final t in restB)
        if (t.merkmal != merkmal) t,
    ];
  }

  final anderesKennzeichen = <PlanAnderesKennzeichen>[];
  final gepaart = <_Teil>{};
  final gepaartMitAnderemKennzeichen = <(_Teil, _Teil)>[];
  for (final t in restA) {
    final art = t.art;
    final vonB = [
      for (final u in restB)
        if (u.art == art) u,
    ];
    if (vonB.length == 1 &&
        restA.where((u) => u.art == art).length == 1 &&
        a.anzahl(art) == b.anzahl(art)) {
      anderesKennzeichen.add(
        PlanAnderesKennzeichen(plan: t.symbol, bezug: vonB.single.symbol),
      );
      gepaart.addAll([t, vonB.single]);
      gepaartMitAnderemKennzeichen.add((t, vonB.single));
    }
  }
  final nurImPlan = [
    for (final t in restA)
      if (!gepaart.contains(t)) t.symbol,
  ];
  final nurImBezug = [
    for (final t in restB)
      if (!gepaart.contains(t)) t.symbol,
  ];

  final zuordenbar =
      ununterscheidbar.isEmpty &&
      !mehrdeutig &&
      anderesKennzeichen.isEmpty &&
      nurImPlan.isEmpty &&
      nurImBezug.isEmpty;
  final anderesProgramm = _anderesProgramm(a, b, gepaartMitAnderemKennzeichen);
  return PlanAufbauVerschieden(
    nurImPlan: nurImPlan,
    nurImBezug: nurImBezug,
    anderesKennzeichen: anderesKennzeichen,
    andereBezeichnungen: andereBezeichnungen,
    anderesProgramm: anderesProgramm,
    programmParameter: {
      for (final symbol in anderesProgramm)
        symbol: _programmParameter(a, b, symbol, gepaartMitAnderemKennzeichen),
    },
    verbindungen: zuordenbar
        ? _vergleicheNetze(a.netze(), b.netze(entspricht))
        : PlanVerbindungenNichtVerglichen(ununterscheidbar: ununterscheidbar),
  );
}

/// Die Symbole des Plans, deren Programm beim entsprechenden Symbol des Bezugs
/// fehlt: je Typ, Kennzeichen und Leiter nach Anzahl verglichen, dazu die
/// [gepaart]en mit anderem Kennzeichen. Was nur eine Seite hat, ist schon als
/// Symbol genannt.
List<PlanSymbol> _anderesProgramm(
  _Aufbau a,
  _Aufbau b,
  List<(_Teil, _Teil)> gepaart,
) {
  final dort = <(String, String, String), List<String>>{};
  for (final t in b.teile.values) {
    if (t.programm case final programm?) {
      (dort[t.merkmal] ??= []).add(programm);
    }
  }
  final rest = <_Teil>[];
  for (final t in a.teile.values) {
    final programm = t.programm;
    final gleichartige = dort[t.merkmal];
    if (programm == null || gleichartige == null) continue;
    if (!gleichartige.remove(programm)) rest.add(t);
  }
  return [
    // Ohne übrige Programme der Gegenseite fehlt ihr das Symbol, nicht nur das
    // Programm.
    for (final t in rest)
      if (dort[t.merkmal]!.isNotEmpty) t.symbol,
    for (final (t, u) in gepaart)
      if (t.programm != u.programm) t.symbol,
  ];
}

/// Die anderen Parameter der Zeitbausteine im Programm von [symbol], wenn
/// eindeutig ist, welches Bauteil des Bezugs ihm entspricht.
List<String> _programmParameter(
  _Aufbau a,
  _Aufbau b,
  PlanSymbol symbol,
  List<(_Teil, _Teil)> gepaart,
) {
  final teil = a.teile.values.firstWhere((t) => t.symbol == symbol);
  var dort = [
    for (final (t, u) in gepaart)
      if (t == teil) u,
  ];
  if (dort.isEmpty &&
      a.teile.values.where((t) => t.merkmal == teil.merkmal).length == 1) {
    dort = [
      for (final u in b.teile.values)
        if (u.merkmal == teil.merkmal) u,
    ];
  }
  final eigenes = teil.schaltung;
  final anderes = dort.length == 1 ? dort.single.schaltung : null;
  if (eigenes == null || anderes == null) return const [];
  final vergleich = vergleicheAufbau(eigenes, anderes);
  return vergleich is AufbauVerschieden ? vergleich.parameter : const [];
}

PlanVerbindungenVerglichen _vergleicheNetze(
  Map<String, PlanNetz> a,
  Map<String, PlanNetz> b,
) => PlanVerbindungenVerglichen(
  nurImPlan: [
    for (final e in a.entries)
      if (!b.containsKey(e.key)) e.value,
  ],
  nurImBezug: [
    for (final e in b.entries)
      if (!a.containsKey(e.key)) e.value,
  ],
);

/// Ein Symbol eines Plans mit dem, woran der Vergleich es erkennt. Die
/// Merkmale sind die Rohwerte; nur [symbol] ist für Texte.
class _Teil {
  _Teil({
    required this.typ,
    required this.kennzeichen,
    required this.leiter,
    required this.bezeichnungen,
    required this.programm,
    required this.schaltung,
    required this.symbol,
  });

  final String typ;
  final String kennzeichen;
  final String leiter;
  final String bezeichnungen;

  /// Die Prüfform des Innenlebens; `null` ohne Innenleben. Sie gehört nicht zu
  /// [schluessel], damit die Verbindungen auch bei anderem Programm verglichen
  /// werden.
  final String? programm;

  /// Das Programm, falls es sich als Schaltung lesen lässt.
  final Schaltung? schaltung;
  final PlanSymbol symbol;

  /// Alles, woran der Vergleich das Symbol erkennt.
  String get schluessel => '$typ|$kennzeichen|$leiter|$bezeichnungen';

  /// Alles außer den Anschlussbezeichnungen.
  (String, String, String) get merkmal => (typ, kennzeichen, leiter);

  /// Alles außer Kennzeichen und Bezeichnungen.
  (String, String) get art => (typ, leiter);
}

/// Ein Plan als Symbole und Netze.
class _Aufbau {
  _Aufbau._(this.teile, this._gruppen, this.probleme);

  _Aufbau.unlesbar(List<String> probleme) : this._({}, const [], probleme);

  /// Die Symbole mit Anschlüssen nach Kennung, in der Reihenfolge des Plans.
  final Map<String, _Teil> teile;

  /// Je Netz seine Anschlüsse (Kennung und Anschluss) und seine Zeile.
  final List<(List<(String, String)>, String)> _gruppen;
  final List<String> probleme;

  /// Die Netze nach ihrem Vergleichstext. [entspricht] ersetzt Schlüssel von
  /// Symbolen.
  Map<String, PlanNetz> netze([Map<String, String> entspricht = const {}]) {
    String von(String id) {
      final schluessel = teile[id]!.schluessel;
      return entspricht[schluessel] ?? schluessel;
    }

    return {
      for (final (anschluesse, zeile) in _gruppen)
        ([
          for (final (id, a) in anschluesse) '${von(id)}#$a',
        ]..sort()).join(';'): PlanNetz(
          anschluesse: [
            for (final (id, a) in anschluesse)
              PlanNetzAnschluss(teile[id]!.symbol, a),
          ],
          zeile: zeile,
        ),
    };
  }

  String text() =>
      '${([for (final t in teile.values) '${t.schluessel}|${t.programm}']..sort()).join('\n')}\n'
      '--\n${(netze().keys.toList()..sort()).join('\n')}';

  /// Die Symbole, die [anderer] nicht genau so hat, nach Anzahl: Von gleichen
  /// bleiben so viele übrig, wie es hier mehr sind.
  List<_Teil> ohne(_Aufbau anderer) {
    final dort = <String, int>{};
    for (final t in anderer.teile.values) {
      dort.update(t.schluessel, (n) => n + 1, ifAbsent: () => 1);
    }
    final rest = <_Teil>[];
    for (final t in teile.values) {
      final n = dort[t.schluessel] ?? 0;
      if (n == 0) {
        rest.add(t);
      } else {
        dort[t.schluessel] = n - 1;
      }
    }
    return rest;
  }

  /// Die Symbole, die sich nicht unterscheiden lassen, je Gruppe.
  List<PlanGleicheSymbole> ununterscheidbar(PlanSeite seite) {
    final je = <String, List<PlanSymbol>>{};
    for (final t in teile.values) {
      (je[t.schluessel] ??= []).add(t.symbol);
    }
    return [
      for (final symbole in je.values)
        if (symbole.length > 1)
          PlanGleicheSymbole(seite: seite, symbole: symbole),
    ];
  }

  int anzahl((String, String) art) =>
      teile.values.where((t) => t.art == art).length;

  factory _Aufbau.lies(
    StromlaufplanPruefkern kern,
    Stromlaufplan plan,
    String wer,
  ) {
    final PlanNetze netze;
    try {
      netze = kern.netzliste(plan);
    } on FormatFehler catch (f) {
      return _Aufbau.unlesbar(['$wer: ${f.meldung}']);
    }
    if (netze.fehler.isNotEmpty) {
      // Was der Kern fallen lässt, fehlt in den Netzen; zwei Pläne, die sich nur
      // darin unterscheiden, dürften sonst „gleich“ heißen.
      return _Aufbau.unlesbar([
        '$wer: Der Plan lässt sich nicht vollständig lesen '
            '(${netze.fehler.length} Fehler); der Aufbau wäre unvollständig.',
      ]);
    }
    final symbole = planSymbole(plan);
    final bauteile = {
      for (final b in plan.bauteile)
        if (b['id'] is String) b['id'] as String: b,
    };
    _Teil teil(String id) {
      final b = bauteile[id]!;
      final anschluesse = b['anschluesse'];
      final bezeichnungen = anschluesse is Map
          ? ([
              for (final e in anschluesse.entries)
                if (e.value != '' && e.value != null) '${e.key}=${e.value}',
            ]..sort())
          : const <String>[];
      final bmk = b['bmk'];
      final leiter = b['leiter'];
      return _Teil(
        typ: '${b['typ']}',
        kennzeichen: bmk is String
            ? bmk.trim().replaceFirst(RegExp(r'^-'), '')
            : '',
        leiter: leiter is String ? leiter : '',
        bezeichnungen: bezeichnungen.join(','),
        programm: netze.innenleben[id],
        schaltung: netze.innenleben.containsKey(id)
            ? _schaltung(b['inneres'])
            : null,
        symbol: symbole[id]!,
      );
    }

    final verbunden = {
      ...netze.anschluss.keys.map((k) => k.substring(0, k.indexOf('.'))),
      ...netze.schiene.keys,
    };
    final teile = {
      for (final id in bauteile.keys)
        if (verbunden.contains(id)) id: teil(id),
    };
    final gruppen = <int, List<(String, String)>>{};
    void nimm(int netz, String id, String anschluss) {
      if (teile.containsKey(id)) (gruppen[netz] ??= []).add((id, anschluss));
    }

    for (final e in netze.anschluss.entries) {
      final punkt = e.key.indexOf('.');
      nimm(e.value, e.key.substring(0, punkt), e.key.substring(punkt + 1));
    }
    for (final e in netze.schiene.entries) {
      nimm(e.value, e.key, '');
    }
    final zeilen = planNetzZeilen(plan, netze);
    return _Aufbau._(teile, [
      for (final n in gruppen.keys.toList()..sort())
        (gruppen[n]!, zeilen[n] ?? ''),
    ], const []);
  }
}

Schaltung? _schaltung(Object? inneres) {
  try {
    return inneres == null
        ? Schaltung.leer
        : Schaltung.ausJson(JsonObjekt.von(inneres, 'Programm'));
  } on FormatFehler {
    return null;
  }
}
