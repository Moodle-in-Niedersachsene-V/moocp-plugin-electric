import 'schaltung.dart';
import 'zeitbaustein.dart';

/// Die Bausteintypen, wie der Prüfkern sie kennt (`TYPEN` in `logo-sim.js`),
/// mit dem Wort, das Rückmeldung und Korrektur benutzen.
enum Bausteintyp {
  und('AND', 'UND', 4, vertauschbar: true),
  nand('NAND', 'NAND', 4, vertauschbar: true),
  oder('OR', 'ODER', 4, vertauschbar: true),
  nor('NOR', 'NOR', 4, vertauschbar: true),
  xor('XOR', 'XOR', 2, vertauschbar: true),
  nicht('NOT', 'NICHT', 1),
  rs('RS', 'RS', 2, anschluesse: ['S', 'R']),
  ausgang('Q', 'Q', 1),
  merker('M', 'Merker', 1),
  eav('EAV', 'EAV', 1, istZeit: true, anschluesse: ['Trg']),
  woche('WOCHE', 'Wochenschaltuhr-Baustein', 0, istZeit: true),
  jahr('JAHR', 'Jahresschaltuhr-Baustein', 0, istZeit: true),
  komfort(
    'KOMFORT',
    'Komfortschalter',
    2,
    istZeit: true,
    anschluesse: ['Trg', 'R'],
  ),
  takt('TAKT', 'Impulsgeber', 2, istZeit: true, anschluesse: ['En', 'Inv']),
  zufall('ZUFALL', 'Zufallsgenerator', 1, istZeit: true, anschluesse: ['En']),
  treppe(
    'TREPPE',
    'Treppenlichtschalter',
    1,
    istZeit: true,
    anschluesse: ['Trg'],
  );

  const Bausteintyp(
    this.kuerzel,
    this.wort,
    this.pinzahl, {
    this.vertauschbar = false,
    this.istZeit = false,
    this.anschluesse = const [],
  });

  /// `typ` im Schaltungsformat.
  final String kuerzel;
  final String wort;
  final int pinzahl;

  /// Die Reihenfolge der Eingänge ändert nichts: Ein offener Pin bekommt den
  /// neutralen Wert und wirkt nicht mit (`offen` in `logo-sim.js`), also zählt
  /// nur die Menge der beschalteten Pins. Bei RS (Setzen, Rücksetzen), NICHT,
  /// Q und M zählt der Platz.
  final bool vertauschbar;

  /// Ein Zeitbaustein mit Parametern (`par`); es gibt ihn nur in Aufgaben, die
  /// Zeitbausteine anbieten.
  final bool istZeit;

  /// Die Namen der Eingänge, wo der Platz zählt und sie verschieden heißen.
  final List<String> anschluesse;

  static Bausteintyp? ausKuerzel(String kuerzel) {
    for (final t in values) {
      if (t.kuerzel == kuerzel) return t;
    }
    return null;
  }
}

/// Woher ein Pin sein Signal bekommt.
sealed class Quelle {
  const Quelle();
}

final class QuelleOffen extends Quelle {
  const QuelleOffen();
}

/// Ein Eingang, direkt genannt oder über einen Eingangsbaustein.
final class QuelleEingang extends Quelle {
  const QuelleEingang(this.id);
  final String id;
}

final class QuelleKnoten extends Quelle {
  const QuelleKnoten(this.knoten);
  final Knoten knoten;
}

/// Eine Quelle, die die Schaltung nicht auflöst. Ihr Text kommt nicht mit,
/// weil er beliebig sein kann.
final class QuelleUnbekannt extends Quelle {
  const QuelleUnbekannt();
}

class Pin {
  const Pin(this.quelle, {required this.negiert});
  final Quelle quelle;

  /// Nur an einem beschalteten Pin: Die Negation eines offenen Pins wirkt
  /// nicht (`einschwingen` in `logo-sim.js`).
  final bool negiert;
}

/// Ein Baustein der Schaltung außer den Eingangsbausteinen, die nur für einen
/// Eingang stehen.
class Knoten {
  Knoten._(this.kennung, this.typ, this.negAus, this.stelle, this.parameter);

  /// Die Id aus der Schaltung, wenn sie dem Muster ihres Typs folgt (B001,
  /// Q1, M1), sonst eine Ersatzkennung X1, X2 …
  final String kennung;

  /// `null`: ein Typ, den es nicht gibt.
  final Bausteintyp? typ;
  final bool negAus;

  /// Stelle in der Schaltung, nur um Gleichstände fest aufzulösen.
  final int stelle;

  /// Die geprüften Parameter eines Zeitbausteins, sonst `null`.
  final Zeitparameter? parameter;

  final List<Pin> pins = [];

  /// Ausgänge und Merker tragen ihren Namen in die Schaltung: Sie sind die
  /// festen Punkte, an denen ein Vergleich ansetzt und jede erlaubte
  /// Rückführung bricht (ADR 0010).
  bool get istAnker => typ == Bausteintyp.ausgang || typ == Bausteintyp.merker;

  /// Die Pins, die für das Verhalten zählen: bei vertauschbaren Typen nur die
  /// beschalteten.
  List<Pin> get wirksamePins => typ?.vertauschbar ?? false
      ? [
          for (final p in pins)
            if (p.quelle is! QuelleOffen) p,
        ]
      : pins;
}

final _eingangsKennung = RegExp(r'^I\d+$');
final _ausgangsKennung = RegExp(r'^Q\d+$');
final _merkerKennung = RegExp(r'^M[1-7]$');
final _bausteinKennung = RegExp(r'^B\d+$');

/// Die Nummer hinter dem Buchstaben einer musterkonformen Kennung, zum
/// Sortieren (Q2 vor Q10).
int kennungsNummer(String kennung) =>
    int.tryParse(kennung.substring(1)) ?? 1 << 30;

/// Der Aufbau einer Schaltung als Graph, so wie der Prüfkern sie liest
/// (`uebersetze` in `logo-sim.js`), ohne Lage, Beschreibung und Texte.
///
/// Aus der Schaltung kommen nur Typen aus [Bausteintyp], Kennungen nach Muster
/// und Ids von Eingängen nach Muster (oder aus der Aufgabe) heraus. Alles
/// andere, was frei geschrieben sein kann, bleibt drinnen: Wer Abgaben
/// durchsieht, gibt den Text womöglich an ein Sprachmodell weiter, und eine
/// Abgabe darf ihm nichts unterschieben.
class Aufbau {
  Aufbau._(this.knoten, this.fehler, this.verbunden);

  /// In der Reihenfolge der Schaltung.
  final List<Knoten> knoten;

  /// Was der Prüfkern als ungültig abweisen könnte (ohne die Aufgabe lässt
  /// sich nicht alles entscheiden), in Worten ohne Text aus der Schaltung.
  final List<String> fehler;

  /// Die Knoten mit einer Verbindung zu einem Ausgang oder Merker,
  /// diese eingeschlossen.
  final Set<Knoten> verbunden;

  /// Ausgänge, dann Merker, je nach Nummer; Ersatzkennungen zuletzt.
  List<Knoten> get anker {
    int rang(Knoten k) => k.kennung.startsWith('X')
        ? 2
        : k.typ == Bausteintyp.ausgang
        ? 0
        : 1;
    return [
      for (final k in knoten)
        if (k.istAnker) k,
    ]..sort((a, b) {
      final r = rang(a).compareTo(rang(b));
      if (r != 0) return r;
      if (rang(a) == 2) return a.stelle.compareTo(b.stelle);
      return kennungsNummer(a.kennung).compareTo(kennungsNummer(b.kennung));
    });
  }

  /// Liest [schaltung]. [eingaenge] sind die Ids der Eingänge der Aufgabe,
  /// falls bekannt; der Prüfkern löst eine Quelle zuerst nach ihnen auf. Ohne
  /// [zeitbausteine] sind deren Typen unbekannt.
  factory Aufbau.lies(
    Schaltung schaltung, {
    Set<String> eingaenge = const {},
    bool zeitbausteine = true,
  }) {
    final fehler = <String>[];
    void melde(String text) {
      if (!fehler.contains(text)) fehler.add(text);
    }

    final gesehen = <String>{};
    for (final b in schaltung.bloecke) {
      if (!gesehen.add(b.id)) melde('Eine Kennung kommt doppelt vor.');
    }

    final alias = <String, Quelle>{};
    for (final b in schaltung.bloecke.where((b) => b.typ == 'I')) {
      if (_eingangsKennung.hasMatch(b.id) || eingaenge.contains(b.id)) {
        melde('Ein Eingangsbaustein trägt die Kennung eines Eingangs.');
      }
      final e = b.eingang;
      if (e != null &&
          (eingaenge.contains(e) || _eingangsKennung.hasMatch(e))) {
        alias.putIfAbsent(b.id, () => QuelleEingang(e));
      } else {
        melde('Ein Eingangsbaustein nennt keinen gültigen Eingang.');
        alias.putIfAbsent(b.id, () => const QuelleUnbekannt());
      }
    }

    var ersatz = 0;
    final knoten = <Knoten>[];
    final nachId = <String, Knoten>{};
    final bloecke = [
      for (final b in schaltung.bloecke)
        if (b.typ != 'I') b,
    ];
    for (final (stelle, b) in bloecke.indexed) {
      final gefunden = Bausteintyp.ausKuerzel(b.typ);
      final typ = zeitbausteine || !(gefunden?.istZeit ?? false)
          ? gefunden
          : null;
      final muster = switch (typ) {
        Bausteintyp.ausgang => _ausgangsKennung,
        Bausteintyp.merker => _merkerKennung,
        _ => _bausteinKennung,
      };
      final kennung = muster.hasMatch(b.id) ? b.id : 'X${++ersatz}';
      if (kennung != b.id) {
        if (typ == Bausteintyp.ausgang) {
          melde('$kennung: Ein Ausgang heißt Q1, Q2 …');
        } else if (typ == Bausteintyp.merker) {
          melde('$kennung: Ein Merker heißt M1 bis M7.');
        } else if (_eingangsKennung.hasMatch(b.id) ||
            _ausgangsKennung.hasMatch(b.id) ||
            eingaenge.contains(b.id)) {
          melde(
            '$kennung: Ein Baustein trägt die Kennung eines Ein- oder '
            'Ausgangs.',
          );
        }
      }
      if (typ == null) melde('$kennung: unbekannter Bausteintyp.');
      final parameter = typ != null && typ.istZeit
          ? pruefeZeitparameter(typ, b.par)
          : null;
      for (final f in parameter?.fehler ?? const <String>[]) {
        melde('$kennung: $f');
      }
      final k = Knoten._(kennung, typ, b.negAus, stelle, parameter);
      knoten.add(k);
      nachId.putIfAbsent(b.id, () => k);
      if (alias.containsKey(b.id)) melde('Eine Kennung kommt doppelt vor.');
    }

    Quelle loese(String? q, Knoten k) {
      if (q == null || q.isEmpty) return const QuelleOffen();
      if (eingaenge.contains(q)) return QuelleEingang(q);
      final a = alias[q];
      if (a != null) return a;
      final n = nachId[q];
      if (n != null) return QuelleKnoten(n);
      if (_eingangsKennung.hasMatch(q)) return QuelleEingang(q);
      melde(
        '${k.kennung}: Ein Eingang ist mit einer Quelle verbunden, die '
        'es nicht gibt.',
      );
      return const QuelleUnbekannt();
    }

    for (final (stelle, b) in bloecke.indexed) {
      final k = knoten[stelle];
      final ein = b.ein ?? const <String?>[];
      final typ = k.typ;
      final pinzahl = typ?.pinzahl ?? ein.length;
      if (typ != null && ein.length > pinzahl) {
        melde('${k.kennung}: mehr Eingänge, als ein ${typ.wort} hat.');
      }
      for (final n in b.negEin) {
        if (n < 1 || n > pinzahl) {
          melde('${k.kennung}: Negation an einem Eingang, den es nicht gibt.');
        }
      }
      final negiert = b.negEin.toSet();
      for (var i = 0; i < (ein.length > pinzahl ? ein.length : pinzahl); i++) {
        final q = loese(i < ein.length ? ein[i] : null, k);
        k.pins.add(
          Pin(q, negiert: q is! QuelleOffen && negiert.contains(i + 1)),
        );
      }
    }

    _pruefeRueckfuehrungen(knoten, melde);

    final verbunden = <Knoten>{};
    void besuche(Knoten k) {
      if (!verbunden.add(k)) return;
      for (final p in k.pins) {
        final q = p.quelle;
        if (q is QuelleKnoten) besuche(q.knoten);
      }
    }

    for (final k in knoten) {
      if (k.istAnker) besuche(k);
    }
    return Aufbau._(
      List.unmodifiable(knoten),
      List.unmodifiable(fehler),
      verbunden,
    );
  }
}

/// Eine Schleife, die über keinen Ausgang und keinen Merker führt, macht die
/// Schaltung ungültig (ADR 0010); sie hätte außerdem keinen festen Punkt, an
/// dem ein Vergleich ansetzen könnte.
void _pruefeRueckfuehrungen(List<Knoten> knoten, void Function(String) melde) {
  final zustand = <Knoten, bool>{}; // false: in Arbeit, true: fertig
  bool schleife(Knoten k) {
    final z = zustand[k];
    if (z != null) return !z;
    zustand[k] = false;
    for (final p in k.pins) {
      final q = p.quelle;
      if (q is QuelleKnoten && !q.knoten.istAnker && schleife(q.knoten)) {
        return true;
      }
    }
    zustand[k] = true;
    return false;
  }

  for (final k in knoten) {
    if (!k.istAnker && schleife(k)) {
      melde('${k.kennung}: Rückführung ohne Merker oder Ausgang.');
      return;
    }
  }
}
