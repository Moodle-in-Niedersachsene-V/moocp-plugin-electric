import 'plan_pruefkern.dart';
import 'stromlaufplan.dart';

/// Ein Bauteil des Plans mit dem, was ein Text über es sagen darf. Ein
/// Kennzeichen, ein Typ oder eine Anschlussbezeichnung, die nicht die Form hat,
/// die ein Plan haben kann, ist freier Text einer Abgabe und steht nicht in
/// Antworten: Wer Abgaben durchsieht, gibt den Text womöglich an ein
/// Sprachmodell weiter, und eine Abgabe darf ihm nichts unterschieben.
class PlanSymbol {
  PlanSymbol._(this.kennung, this.typ, this.kennzeichen, this.bezeichnungen);

  /// Die Kennung des Bauteils im Plan.
  final String kennung;
  final String typ;

  /// Das Kennzeichen ohne Leerraum und ohne führendes „-“; leer, wenn es keines
  /// gibt.
  final String kennzeichen;

  /// Die gesetzten Anschlussbezeichnungen, nach Anschluss.
  final Map<String, String> bezeichnungen;

  static final _kennung = RegExp(r'^[A-Za-z][0-9]{1,5}$');
  static final _typForm = RegExp(r'^[a-z][a-z0-9_]{0,31}$');
  static final _kennzeichenForm = RegExp(r'^[0-9]{0,2}[A-Z][0-9]{1,3}$');
  static final _bezeichnungForm = RegExp(r'^[0-9A-Za-z]{1,4}$');

  /// Das Bauteil als [PlanSymbol]; [nr] ersetzt eine Kennung, die nicht die Form
  /// B1, V2 … hat.
  factory PlanSymbol.von(Map<String, Object?> bauteil, int nr) {
    final id = bauteil['id'];
    final typ = bauteil['typ'];
    final bmk = bauteil['bmk'];
    final anschluesse = bauteil['anschluesse'];
    final kennzeichen = bmk is String
        ? bmk.trim().replaceFirst(RegExp(r'^-'), '')
        : '';
    return PlanSymbol._(
      id is String && _kennung.hasMatch(id) ? id : 'X$nr',
      typ is String && _typForm.hasMatch(typ) ? typ : 'unbekannt',
      kennzeichen.isEmpty
          ? ''
          : _kennzeichenForm.hasMatch(kennzeichen)
          ? kennzeichen
          : '?',
      {
        if (anschluesse is Map)
          for (final e in anschluesse.entries)
            if (e.key is String && e.value is String && e.value != '')
              e.key as String: _bezeichnungForm.hasMatch(e.value as String)
                  ? e.value as String
                  : '?',
      },
    );
  }

  /// Wie Texte das Bauteil nennen: das Kennzeichen, sonst die Kennung, und
  /// immer der Typ.
  String get name => '${kennzeichen.isEmpty ? kennung : kennzeichen} ($typ)';
}

/// Die Symbole des Plans nach Kennung.
Map<String, PlanSymbol> planSymbole(Stromlaufplan plan) => {
  for (final (i, b) in plan.bauteile.indexed)
    if (b['id'] is String) b['id'] as String: PlanSymbol.von(b, i + 1),
};

/// Der Plan als kurzer Text, eine Zeile je Netz, etwa
///
/// ```text
/// Netz 1 (L1): Q1 (hauptkontakt3) o1 = 1, F1 (sicherung1) o1 = 1
/// Netz 2: S1 (taster_s) u = 14, Q1 (schliesser) o = 13
/// ```
///
/// Damit lesen ein Mensch oder ein Sprachmodell den Aufbau ohne JSON und
/// Positionen. Ein Netz ist eine Gruppe von Anschlüssen und Schienen, die
/// verbunden sind (die Netze von [PlanNetze]); die Zeilen folgen den Nummern der
/// Netze, die Anschlüsse eines Netzes stehen nach Bauteil und Anschluss. `= 1`
/// nennt die Bezeichnung am Anschluss, wenn der Plan eine hat. Dieselbe
/// Schaltung ergibt denselben Text, auch mit anderer Reihenfolge der Bauteile
/// oder Leitungen in der Datei; Lage, Verlauf der Leitungen und freie Texte
/// stehen nicht darin, ein Kennzeichen, einen Typ oder eine Bezeichnung, die
/// nicht die Form eines Plans haben, ersetzt `?` (siehe [PlanSymbol]).
String planNetzliste(Stromlaufplan plan, PlanNetze netze) =>
    planNetzZeilen(plan, netze).values.join('\n');

/// Die Zeilen von [planNetzliste] nach der Nummer des Netzes (ab 0); Netze ohne
/// Anschluss und ohne Schiene haben keine.
Map<int, String> planNetzZeilen(Stromlaufplan plan, PlanNetze netze) {
  final symbole = planSymbole(plan);
  final teile = List.generate(netze.anzahl, (_) => <String>[]);
  for (final e in netze.anschluss.entries) {
    final punkt = e.key.indexOf('.');
    final symbol = symbole[e.key.substring(0, punkt)];
    final anschluss = e.key.substring(punkt + 1);
    final bezeichnung = symbol?.bezeichnungen[anschluss];
    teile[e.value].add(
      '${symbol?.name ?? e.key.substring(0, punkt)} $anschluss'
      '${bezeichnung == null ? '' : ' = $bezeichnung'}',
    );
  }
  for (final e in netze.schiene.entries) {
    teile[e.value].add('Schiene ${symbole[e.key]?.name ?? e.key}');
  }
  return {
    for (var n = 0; n < netze.anzahl; n++)
      if (teile[n].isNotEmpty)
        n:
            'Netz ${n + 1}'
            '${netze.leiter[n].isEmpty ? '' : ' (${netze.leiter[n].join(', ')})'}: '
            '${(teile[n]..sort()).join(', ')}',
  };
}
