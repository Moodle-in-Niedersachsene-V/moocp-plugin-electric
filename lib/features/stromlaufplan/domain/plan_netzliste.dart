import 'dart:convert';

import 'plan_pruefkern.dart';
import 'stromlaufplan.dart';

/// Ein Bauteil des Plans mit dem, was ein Text über es sagen darf. Ein
/// Kennzeichen, ein Typ oder eine Anschlussbezeichnung, die nicht die Form hat,
/// die ein Plan haben kann, ist freier Text einer Abgabe und steht nicht in
/// Antworten: Wer Abgaben durchsieht, gibt den Text womöglich an ein
/// Sprachmodell weiter, und eine Abgabe darf ihm nichts unterschieben. Mit
/// `woertlich` stehen Kennzeichen und Anschlussbezeichnungen trotzdem darin,
/// so geschrieben, dass sie den Aufbau des Textes nicht stören (siehe
/// [planNetzliste]).
class PlanSymbol {
  PlanSymbol._(
    this.kennung,
    this.typ,
    this.kennzeichen,
    this.leiter,
    this.bezeichnungen,
  );

  /// Die Kennung des Bauteils im Plan.
  final String kennung;
  final String typ;

  /// Das Kennzeichen ohne Leerraum und ohne führendes „-“; leer, wenn es keines
  /// gibt.
  final String kennzeichen;

  /// Der Leiter einer Schiene; leer bei allem anderen.
  final String leiter;

  /// Die gesetzten Anschlussbezeichnungen, nach Anschluss.
  final Map<String, String> bezeichnungen;

  static final _kennung = RegExp(r'^[A-Za-z][0-9]{1,5}$');
  static final _typForm = RegExp(r'^[a-z][a-z0-9_]{0,31}$');
  static final _kennzeichenForm = RegExp(r'^[0-9]{0,2}[A-Z][0-9]{1,3}$');
  static final _bezeichnungForm = RegExp(r'^[0-9A-Za-z]{1,4}$');
  static final _anschlussForm = RegExp(r'^[a-z][a-z0-9]{0,7}$');

  /// Das Bauteil als [PlanSymbol]; [nr] ersetzt eine Kennung, die nicht die Form
  /// B1, V2 … hat.
  factory PlanSymbol.von(
    Map<String, Object?> bauteil,
    int nr, {
    bool woertlich = false,
  }) {
    String wert(String text, RegExp form) => form.hasMatch(text)
        ? text
        : woertlich
        ? _alsWert(text)
        : '?';
    final id = bauteil['id'];
    final typ = bauteil['typ'];
    final bmk = bauteil['bmk'];
    final anschluesse = bauteil['anschluesse'];
    final leiter = bauteil['leiter'];
    final kennzeichen = bmk is String
        ? bmk.trim().replaceFirst(RegExp(r'^-'), '')
        : '';
    return PlanSymbol._(
      id is String && _kennung.hasMatch(id) ? id : 'X$nr',
      typ is String && _typForm.hasMatch(typ) ? typ : 'unbekannt',
      kennzeichen.isEmpty ? '' : wert(kennzeichen, _kennzeichenForm),
      leiter is String && leiter.isNotEmpty
          ? wert(leiter, _bezeichnungForm)
          : '',
      {
        if (anschluesse is Map)
          for (final e in anschluesse.entries)
            // Ein Schlüssel, den kein Anschluss hat, wäre freier Text.
            if (e.key case final String key when _anschlussForm.hasMatch(key))
              if (e.value case final String text when text.isNotEmpty)
                key: wert(text, _bezeichnungForm),
      },
    );
  }

  static final _einWort = RegExp(r'^[\p{L}\p{N}._+/-]+$', unicode: true);

  /// Steuerzeichen, Zeilentrenner und unsichtbare Formatzeichen (etwa ein
  /// Wechsel der Schreibrichtung).
  static final _unsichtbar = RegExp(
    r'[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]',
    unicode: true,
  );

  /// [text] als ein Wert in einer Zeile: ein einzelnes Wort, wie es ist, alles
  /// andere als Zeichenkette in JSON-Schreibweise.
  static String _alsWert(String text) => _einWort.hasMatch(text)
      ? text
      : jsonEncode(text).replaceAllMapped(
          _unsichtbar,
          (m) => [
            for (final einheit in m[0]!.codeUnits)
              '\\u${einheit.toRadixString(16).padLeft(4, '0')}',
          ].join(),
        );

  /// Wie Texte das Bauteil nennen: das Kennzeichen, sonst die Kennung, und
  /// immer der Typ.
  String get name => '${kennzeichen.isEmpty ? kennung : kennzeichen} ($typ)';
}

/// Die Symbole des Plans nach Kennung.
Map<String, PlanSymbol> planSymbole(
  Stromlaufplan plan, {
  bool woertlich = false,
}) => {
  for (final (i, b) in plan.bauteile.indexed)
    if (b['id'] is String)
      b['id'] as String: PlanSymbol.von(b, i + 1, woertlich: woertlich),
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
///
/// Mit [woertlich] stehen Kennzeichen und Anschlussbezeichnungen darin, wie der
/// Plan sie schreibt (ein Kennzeichen ohne Leerraum am Rand und ohne führendes
/// „-“): ein Wort aus Buchstaben, Ziffern und `. _ + / -` unverändert, alles
/// andere als Zeichenkette in JSON-Schreibweise (`"K 1"`). Ein Zeilenumbruch
/// wird darin zu `\n`, jedes andere Steuer- oder unsichtbare Formatzeichen zu
/// `\uXXXX`; so bleibt es bei einer Zeile je Netz, und kein Wert lässt sich mit
/// einem weiteren Eintrag verwechseln. Das ist Text von Lernenden: Wer ihn an
/// ein Sprachmodell gibt, kennzeichnet ihn dort als Daten.
String planNetzliste(
  Stromlaufplan plan,
  PlanNetze netze, {
  bool woertlich = false,
}) => planNetzZeilen(plan, netze, woertlich: woertlich).values.join('\n');

/// Die Zeilen von [planNetzliste] nach der Nummer des Netzes (ab 0); Netze ohne
/// Anschluss und ohne Schiene haben keine.
Map<int, String> planNetzZeilen(
  Stromlaufplan plan,
  PlanNetze netze, {
  bool woertlich = false,
}) {
  final symbole = planSymbole(plan, woertlich: woertlich);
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
