import '../../../core/json/json_lesen.dart';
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
/// er gleich ist. [unterschiede] beschreiben in Worten, was am Plan anders ist
/// als am Bezug; sie sind eine Lesehilfe, keine vollständige Liste.
final class PlanAufbauVerschieden extends PlanAufbauvergleich {
  const PlanAufbauVerschieden(this.unterschiede);

  final List<String> unterschiede;
}

/// Vergleicht den Aufbau von [plan] mit [bezug], typisch eine Abgabe mit der
/// Musterlösung oder einer Gegenprobe derselben Aufgabe. Das Verhalten
/// vergleicht `StromlaufplanPruefkern.vergleiche`.
///
/// Gleich heißt: dieselben Symbole (Typ, Kennzeichen und Anschlussbezeichnungen,
/// bei einer Schiene der Leiter) und dieselbe Aufteilung ihrer Anschlüsse auf
/// Netze (`StromlaufplanPruefkern.netzliste`); ein Anschluss heißt nach seinem
/// Symbol und seinem Platz am Symbol. Ohne Bedeutung sind die Kennungen der
/// Bauteile und Leitungen, ihre Reihenfolge in der Datei, Lage, Verlauf der
/// Leitungen und freie Texte.
///
/// Im Zweifel ist das Ergebnis „verschieden“, nie fälschlich „gleich“: Zwei
/// Symbole mit gleichem Typ, Kennzeichen und gleichen Bezeichnungen (oder zwei
/// Schienen desselben Leiters) lassen sich nicht auseinanderhalten und machen
/// den Vergleich unmöglich; ein Plan, den der Kern nicht lesen kann, ebenso.
/// Es gibt keine Umformungen: Ob zwei verschieden gebaute Pläne gleichwertig
/// sind, sagen das Verhalten und das Ermessen der Lehrkraft, nicht der Aufbau.
/// Die Meldungen enthalten keinen freien Text der Pläne (siehe [PlanSymbol]).
PlanAufbauvergleich vergleichePlanAufbau(
  StromlaufplanPruefkern kern,
  Stromlaufplan plan,
  Stromlaufplan bezug,
) {
  final a = _Aufbau.lies(kern, plan, 'Plan');
  final b = _Aufbau.lies(kern, bezug, 'Bezug');
  final meldungen = [...a.probleme, ...b.probleme];
  if (meldungen.isNotEmpty) {
    return PlanAufbauVerschieden([
      'Nicht vergleichbar, weil sich der Aufbau nicht eindeutig lesen lässt.',
      ...meldungen,
    ]);
  }
  if (a.text == b.text) return const PlanAufbauGleich();
  final unterschiede = [
    ..._nurIn(a.symbole, b.symbole, 'Symbol nur im Plan'),
    ..._nurIn(b.symbole, a.symbole, 'Symbol nur im Bezug'),
    ..._nurIn(a.netze, b.netze, 'Verbindung nur im Plan'),
    ..._nurIn(b.netze, a.netze, 'Verbindung nur im Bezug'),
  ];
  return PlanAufbauVerschieden(
    unterschiede.isEmpty
        ? ['Der Aufbau unterscheidet sich.']
        : unterschiede.take(_hoechstUnterschiede).toList(),
  );
}

const _hoechstUnterschiede = 12;

/// Die Einträge von [a], die [b] nicht hat, als Meldungen mit [kopf], nach
/// ihrem Text für Menschen.
Iterable<String> _nurIn(
  Map<String, String> a,
  Map<String, String> b,
  String kopf,
) => [
  for (final e in a.entries)
    if (!b.containsKey(e.key)) '$kopf: ${e.value}',
];

/// Ein Plan als Symbole und Netze, jeder Schlüssel der Vergleichstext, jeder
/// Wert der Text für Meldungen.
class _Aufbau {
  _Aufbau._(this.symbole, this.netze, this.probleme);

  final Map<String, String> symbole;
  final Map<String, String> netze;
  final List<String> probleme;

  String get text =>
      '${(symbole.keys.toList()..sort()).join('\n')}\n--\n'
      '${(netze.keys.toList()..sort()).join('\n')}';

  factory _Aufbau.lies(
    StromlaufplanPruefkern kern,
    Stromlaufplan plan,
    String wer,
  ) {
    final PlanNetze netze;
    try {
      netze = kern.netzliste(plan);
    } on FormatFehler catch (f) {
      return _Aufbau._({}, {}, ['$wer: ${f.meldung}']);
    }
    if (netze.fehler.isNotEmpty) {
      // Was der Kern fallen lässt, fehlt in den Netzen; zwei Pläne, die sich nur
      // darin unterscheiden, dürften sonst „gleich“ heißen.
      return _Aufbau._({}, {}, [
        '$wer: Der Plan lässt sich nicht vollständig lesen '
            '(${netze.fehler.length} Fehler); der Aufbau wäre unvollständig.',
      ]);
    }
    final symbole = planSymbole(plan);
    final bauteile = {
      for (final b in plan.bauteile)
        if (b['id'] is String) b['id'] as String: b,
    };
    // Der Schlüssel eines Symbols: alles, woran der Vergleich es erkennt. Er
    // enthält die Rohwerte; nur Texte für Meldungen gehen durch PlanSymbol.
    String schluesselVon(String id) {
      final b = bauteile[id]!;
      final anschluesse = b['anschluesse'];
      final bezeichnungen = anschluesse is Map
          ? ([
              for (final e in anschluesse.entries)
                if (e.value != '' && e.value != null) '${e.key}=${e.value}',
            ]..sort())
          : const <String>[];
      final bmk = b['bmk'] is String
          ? (b['bmk'] as String).trim().replaceFirst(RegExp(r'^-'), '')
          : '';
      final leiter = b['leiter'] is String ? b['leiter'] : '';
      return '${b['typ']}|$bmk|$leiter|${bezeichnungen.join(',')}';
    }

    final ids = {
      ...netze.anschluss.keys.map((k) => k.substring(0, k.indexOf('.'))),
      ...netze.schiene.keys,
    }.where(bauteile.containsKey);
    final schluessel = {for (final id in ids) id: schluesselVon(id)};
    final probleme = <String>[];
    final gesehen = <String, String>{};
    for (final id in ids) {
      final frueher = gesehen[schluessel[id]!];
      if (frueher != null) {
        probleme.add(
          '$wer: ${symbole[id]!.name} und ${symbole[frueher]!.name} sind nicht '
          'zu unterscheiden (gleicher Typ, gleiches Kennzeichen, gleiche '
          'Bezeichnungen).',
        );
      }
      gesehen[schluessel[id]!] = id;
    }
    final gruppen = <int, List<String>>{};
    void nimm(int netz, String id, String anschluss) =>
        (gruppen[netz] ??= []).add('${schluessel[id]}#$anschluss');
    for (final e in netze.anschluss.entries) {
      final punkt = e.key.indexOf('.');
      if (schluessel.containsKey(e.key.substring(0, punkt))) {
        nimm(e.value, e.key.substring(0, punkt), e.key.substring(punkt + 1));
      }
    }
    for (final e in netze.schiene.entries) {
      if (schluessel.containsKey(e.key)) nimm(e.value, e.key, '');
    }
    final zeilen = planNetzZeilen(plan, netze);
    return _Aufbau._(
      {for (final id in ids) schluessel[id]!: symbole[id]!.name},
      {
        for (final g in gruppen.entries)
          (g.value..sort()).join(';'): zeilen[g.key] ?? '',
      },
      probleme,
    );
  }
}
