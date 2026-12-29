import 'aufbau.dart';
import 'logikaufgabe.dart';
import 'schaltung.dart';

/// Das Ergebnis von [vergleicheAufbau].
sealed class Aufbauvergleich {
  const Aufbauvergleich({this.hinweise = const []});

  /// Was am Ergebnis nichts ändert, aber auffällt: Bausteine ohne Verbindung
  /// zu einem Ausgang oder Merker, je Schaltung mit den Kennungen ihrer
  /// [netzliste].
  final List<String> hinweise;
}

/// Beide Schaltungen haben denselben Aufbau.
final class AufbauGleich extends Aufbauvergleich {
  const AufbauGleich({super.hinweise});
}

/// Der Aufbau unterscheidet sich, oder es lässt sich nicht sicher sagen, dass
/// er gleich ist. [unterschiede] beschreiben in Worten, was an der Schaltung
/// anders ist als am Bezug, verankert an den Ausgängen und Merkern; sie sind
/// eine Lesehilfe, keine vollständige Liste.
final class AufbauVerschieden extends Aufbauvergleich {
  const AufbauVerschieden(
    this.unterschiede, {
    this.parameter = const [],
    super.hinweise,
  });

  final List<String> unterschiede;

  /// Die Unterschiede der Parameter von Zeitbausteinen, die sich entsprechen;
  /// sie stehen auch in [unterschiede].
  final List<String> parameter;
}

/// Vergleicht den Aufbau von [schaltung] mit [bezug], typisch eine Abgabe mit
/// der Musterlösung oder einer Gegenprobe derselben Aufgabe. Das Verhalten
/// vergleicht `Pruefkern.vergleiche`.
///
/// Gleich heißt: derselbe Graph aus Bausteinen mit gleichem Typ, gleichen
/// Parametern (Zeitbausteine), gleichen Negationen an Ein- und Ausgängen und gleicher Verdrahtung auf die Eingänge,
/// Ausgänge und Merker, die beide Schaltungen beim Namen nennen. Ohne
/// Bedeutung sind die Nummern der Bausteine (B001 …), ihre Reihenfolge in der
/// Datei, Positionen, Freitext, Eingangsbausteine statt der Id des Eingangs,
/// die Reihenfolge der Eingänge eines vertauschbaren Bausteins (UND, ODER,
/// XOR …) und dessen offene Eingänge, weil ein offener Eingang dort nicht
/// mitwirkt. Bei RS, NICHT, Q und M zählt jeder Platz.
///
/// Die Nummer eines Merkers zählt mit: Merker und Ausgänge sind die benannten
/// festen Punkte, von denen der Vergleich ausgeht und die jede erlaubte
/// Rückführung brechen (ADR 0010).
///
/// Bausteine ohne Verbindung zu einem Ausgang oder Merker verhindern „gleich“
/// nicht, sie stehen in [Aufbauvergleich.hinweise]: Sie wirken auf keinen
/// Ausgang. Schwingen können sie nicht, denn eine Schleife unter ihnen bräuchte
/// einen Merker, und Merker zählen immer mit; einen Fehler unter ihnen
/// (unbekannter Typ, Schleife ohne Merker) behandelt der Vergleich wie jeden
/// anderen.
///
/// Im Zweifel ist das Ergebnis „verschieden“, nie fälschlich „gleich“:
///
/// - Es gibt keine logischen Umformungen: ein NICHT-Baustein ist kein
///   negierter Eingang, ein NAND kein UND mit negiertem Ausgang, eine doppelte
///   Negation bleibt doppelt, auch eine Negation am Ausgang eines Bausteins,
///   der nur einen Eingang speist, gilt nicht als Negation an diesem Eingang.
///   Ob zwei verschieden gebaute Lösungen gleichwertig sind, sagen das
///   Verhalten und das Ermessen der Lehrkraft, nicht der Aufbau.
/// - Ein Baustein, der zwei Eingänge speist, ist nicht dasselbe wie zwei
///   gleiche Bausteine. Der Prüfkern rechnet die Bausteine der Reihe nach
///   durch (`einschwingen` in `logo-sim.js`); zwei Kopien eines RS können dabei
///   einen kurzen Puls verschieden fangen.
/// - Hat eine Schaltung Fehler, die der Prüfkern abweisen könnte (unbekannter
///   Typ, Quelle, die es nicht gibt, doppelte Kennung, Rückführung ohne Merker
///   …), ist der Aufbau nicht vergleichbar.
/// - Lässt sich die Normalform nicht eindeutig bilden (gleiche Teilschaltungen
///   an einem vertauschbaren Baustein, von denen eine auch anderswo
///   angeschlossen ist), ist das Ergebnis „verschieden“.
///
/// Gleich im Aufbau heißt nicht immer gleiche Punkte: Weil der Prüfkern in der
/// Reihenfolge der Datei rechnet, kann eine Schaltung, in der ein kurzer Puls
/// ein RS setzt, je nach Reihenfolge anders einschwingen.
///
/// [aufgabe] gibt den Eingängen in den Meldungen ihre Namen und löst Quellen
/// wie der Prüfkern zuerst nach ihren Ids auf. Die Meldungen enthalten keinen
/// Freitext der Schaltungen; Bausteine nennen sie mit der Kennung aus der
/// [netzliste] der Schaltung.
Aufbauvergleich vergleicheAufbau(
  Schaltung schaltung,
  Schaltung bezug, {
  Logikaufgabe? aufgabe,
}) {
  final eingaenge = {...?aufgabe?.eingaenge.map((e) => e.id)};
  final zeit = aufgabe?.zeitbausteine ?? true;
  final a = Aufbau.lies(schaltung, eingaenge: eingaenge, zeitbausteine: zeit);
  final b = Aufbau.lies(bezug, eingaenge: eingaenge, zeitbausteine: zeit);
  final hinweise = [
    ..._ohneVerbindung(a, 'In der Schaltung'),
    ..._ohneVerbindung(b, 'Im Bezug'),
  ];
  if (a.fehler.isNotEmpty || b.fehler.isNotEmpty) {
    return AufbauVerschieden([
      'Nicht vergleichbar, weil der Aufbau Fehler hat.',
      for (final f in a.fehler) 'Schaltung: $f',
      for (final f in b.fehler) 'Bezug: $f',
    ], hinweise: hinweise);
  }
  final na = _Normalform(a);
  final nb = _Normalform(b);
  if (na.mehrdeutigBei == null &&
      nb.mehrdeutigBei == null &&
      na.text == nb.text) {
    return AufbauGleich(hinweise: hinweise);
  }

  final vergleich = _Unterschiede(na, nb, aufgabe);
  final meldungen = vergleich.alle();
  for (final (n, wo) in [(na, 'In der Schaltung'), (nb, 'Im Bezug')]) {
    final anker = n.mehrdeutigBei;
    if (anker != null) {
      meldungen.add(
        'Nicht eindeutig vergleichbar: $wo hängen auf dem Weg zu $anker '
        'gleiche Teilschaltungen an einem Baustein, und eine davon ist auch '
        'anderswo angeschlossen.',
      );
    }
  }
  if (meldungen.isEmpty) {
    final za = _gatterZahl(a);
    final zb = _gatterZahl(b);
    meldungen.add(
      za == zb
          ? 'Gleiche Bausteine je Ausgang, aber anders untereinander verbunden.'
          : 'Gleiche Bausteine je Ausgang, aber anders geteilt: Die Schaltung '
                'hat $za Bausteine mit Verbindung zu einem Ausgang, der Bezug '
                '$zb. Ein Baustein, der mehrere Eingänge speist, ist nicht '
                'dasselbe wie gleiche Bausteine für jeden Eingang.',
    );
  }
  const hoechstens = 12;
  return AufbauVerschieden(
    [
      ...meldungen.take(hoechstens),
      if (meldungen.length > hoechstens) 'Dazu weitere Unterschiede.',
    ],
    parameter: vergleich.parameter,
    hinweise: hinweise,
  );
}

List<String> _ohneVerbindung(Aufbau a, String wo) {
  final ohne = [
    for (final k in a.knoten)
      if (!a.verbunden.contains(k)) k.kennung,
  ];
  return [
    if (ohne.isNotEmpty)
      '$wo ohne Verbindung zu einem Ausgang: ${ohne.join(', ')}.',
  ];
}

int _gatterZahl(Aufbau a) => a.verbunden.where((k) => !k.istAnker).length;

/// Die Normalform: ein Text, der nur vom Graphen abhängt. Jeder Baustein
/// bekommt eine Nummer in der Reihenfolge, in der man ihn von den Ausgängen
/// und Merkern (nach Kennung) über die Eingänge erreicht; die Eingänge eines
/// vertauschbaren Bausteins werden dafür nach einem Schlüssel ihres Teilbaums
/// geordnet. Gleiche Texte heißen gleiche Graphen, weil der Text jeden
/// Baustein mit Typ, Negationen und den Nummern seiner Quellen festhält; ein
/// Gleichstand beim Ordnen kann nur zwei gleiche Graphen verschieden aussehen
/// lassen, nie zwei verschiedene gleich.
class _Normalform {
  _Normalform(this.aufbau) {
    for (final k in aufbau.verbunden) {
      for (final p in k.pins) {
        final q = p.quelle;
        if (q is QuelleKnoten && !q.knoten.istAnker) {
          _fanout[q.knoten] = (_fanout[q.knoten] ?? 0) + 1;
        }
      }
    }
    _baue();
  }

  final Aufbau aufbau;
  final _schluessel = <Knoten, String>{};
  final _fanout = <Knoten, int>{};
  final _rein = <Knoten, bool>{};

  /// Der Anker, auf dessen Weg sich die Normalform nicht eindeutig bilden
  /// ließ; dann ist [text] ohne Bedeutung.
  String? mehrdeutigBei;
  late final String text;

  /// Schlüssel des Teilbaums unter [k] bis zu Eingängen, Ausgängen und
  /// Merkern, ohne Rücksicht darauf, ob Bausteine darin geteilt sind. Er
  /// ordnet nur; gleich sein müssen am Ende die ganzen Texte. Als Prüfsumme,
  /// damit der Schlüssel auch bei vielfach geteilten Bausteinen kurz bleibt.
  String schluessel(Knoten k) =>
      _schluessel[k] ??= _pruefsumme(_inhalt(k, pinSchluessel));

  String quellSchluessel(Quelle q) => switch (q) {
    QuelleOffen() => 'o',
    QuelleEingang(:final id) => 'e:$id',
    QuelleKnoten(:final knoten) =>
      knoten.istAnker ? 'a:${knoten.kennung}' : 'g:${schluessel(knoten)}',
    QuelleUnbekannt() => 'u',
  };

  String pinSchluessel(Pin p) =>
      '${p.negiert ? '!' : ''}${quellSchluessel(p.quelle)}';

  static String _inhalt(Knoten k, String Function(Pin) pin) {
    final pins = k.wirksamePins.map(pin).toList();
    if (k.typ?.vertauschbar ?? false) pins.sort();
    final angaben = k.parameter?.angaben;
    final par = angaben == null
        ? ''
        : '[${angaben.map((a) => '${a.name}=${a.wert}').join(';')}]';
    return '${k.typ?.kuerzel}${k.negAus ? '!' : ''}$par(${pins.join(',')})';
  }

  void _baue() {
    final nummer = <Knoten, int>{};
    final gatter = <String>[];
    String verweis(Pin p) {
      final q = p.quelle;
      return q is QuelleKnoten && !q.knoten.istAnker
          ? '${p.negiert ? '!' : ''}g#${nummer[q.knoten]}'
          : pinSchluessel(p);
    }

    void besuche(Knoten k, String anker) {
      if (nummer.containsKey(k)) return;
      nummer[k] = nummer.length + 1;
      gatter.add('');
      final platz = gatter.length - 1;
      for (final kind in _kinder(k, anker)) {
        besuche(kind, anker);
      }
      gatter[platz] = _inhalt(k, verweis);
    }

    final zeilen = <String>[];
    for (final k in aufbau.anker) {
      for (final kind in _kinder(k, k.kennung)) {
        besuche(kind, k.kennung);
      }
      zeilen.add('${k.kennung}=${_inhalt(k, verweis)}');
    }
    text = [...zeilen, ...gatter].join('\n');
  }

  /// Die Bausteine an den Eingängen von [k] in fester Reihenfolge.
  List<Knoten> _kinder(Knoten k, String anker) {
    final pins = [
      for (final p in k.wirksamePins)
        if (p.quelle case QuelleKnoten(:final knoten) when !knoten.istAnker) p,
    ];
    if (k.typ?.vertauschbar ?? false) {
      final gruppen = <String, Set<Knoten>>{};
      for (final p in pins) {
        gruppen
            .putIfAbsent(pinSchluessel(p), () => {})
            .add((p.quelle as QuelleKnoten).knoten);
      }
      // Gleiche Teilbäume dürfen in beliebiger Reihenfolge stehen, solange
      // keiner ihrer Bausteine anderswo angeschlossen ist: Dann sind ihre
      // Nummern bloß vertauscht. Sonst hinge die Normalform von der Datei ab.
      if (gruppen.values.any((g) => g.length > 1 && !g.every(_istRein))) {
        mehrdeutigBei ??= anker;
      }
      pins.sort((x, y) {
        final s = pinSchluessel(x).compareTo(pinSchluessel(y));
        return s != 0
            ? s
            : (x.quelle as QuelleKnoten).knoten.stelle.compareTo(
                (y.quelle as QuelleKnoten).knoten.stelle,
              );
      });
    }
    return [for (final p in pins) (p.quelle as QuelleKnoten).knoten];
  }

  bool _istRein(Knoten k) => _rein[k] ??=
      (_fanout[k] ?? 0) == 1 &&
      k.pins.every(
        (p) => switch (p.quelle) {
          QuelleKnoten(:final knoten) => knoten.istAnker || _istRein(knoten),
          _ => true,
        },
      );
}

/// FNV-1a mit 64 Bit über die Zeichen; fest, damit der Text nicht vom
/// Programmlauf abhängt.
String _pruefsumme(String text) {
  var h = 0xcbf29ce484222325;
  for (final c in text.codeUnits) {
    h = (h ^ c) * 0x100000001b3;
  }
  return h.toRadixString(16);
}

/// Wo ein Baustein sitzt, von einem Ausgang oder Merker aus gesehen.
class _Lage {
  const _Lage(this.anker, this.tiefe, this.text);

  _Lage.vor(String anker) : this(anker, 1, 'vor $anker');

  /// Tiefer als zwei Bausteine nennt die Lage nur noch den Anker; die
  /// Kennung des Bausteins steht ohnehin in jeder Meldung.
  _Lage kind(Knoten eltern, String pin) => tiefe == 1
      ? _Lage(anker, 2, 'am $pin des ${_wort(eltern)} $text')
      : _Lage(anker, tiefe + 1, 'auf dem Weg zu $anker');

  final String anker;
  final int tiefe;
  final String text;
}

String _wort(Knoten k) => k.typ?.wort ?? 'Baustein';

String _gross(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _negation(bool zuViel) =>
    zuViel ? 'ist eine Negation zu viel' : 'fehlt die Negation';

/// Die Unterschiede in Worten, aus der Sicht der Schaltung (a) gegenüber dem
/// Bezug (b). Verglichen werden die Teilbäume unter den gemeinsamen Ankern
/// von oben nach unten, solange ein Paar von Bausteinen eindeutig
/// zusammengehört; sonst steht eine allgemeine Meldung.
class _Unterschiede {
  _Unterschiede(this.a, this.b, this.aufgabe);

  final _Normalform a;
  final _Normalform b;
  final Logikaufgabe? aufgabe;
  final _meldungen = <String>[];

  /// Die Meldungen zu Parametern, auch in den Meldungen von [alle].
  final parameter = <String>[];
  final _verglichen = <(Knoten, Knoten)>{};

  List<String> alle() {
    final ankerA = {for (final k in a.aufbau.anker) k.kennung: k};
    final ankerB = {for (final k in b.aufbau.anker) k.kennung: k};
    for (final k in b.aufbau.anker) {
      if (!ankerA.containsKey(k.kennung)) _meldungen.add('${k.kennung} fehlt.');
    }
    for (final k in a.aufbau.anker) {
      if (!ankerB.containsKey(k.kennung)) {
        _meldungen.add('Zusätzlich gibt es ${k.kennung}.');
      }
    }
    for (final ka in a.aufbau.anker) {
      final kb = ankerB[ka.kennung];
      if (kb != null) _anker(ka, kb);
    }
    return _meldungen;
  }

  void _anker(Knoten ka, Knoten kb) {
    final id = ka.kennung;
    if (ka.negAus != kb.negAus) {
      _meldungen.add('Am Ausgang von $id ${_negation(ka.negAus)}.');
    }
    final pa = ka.pins.single;
    final pb = kb.pins.single;
    if (a.pinSchluessel(pa) == b.pinSchluessel(pb)) return;
    if (a.quellSchluessel(pa.quelle) == b.quellSchluessel(pb.quelle)) {
      _meldungen.add('Am Eingang von $id ${_negation(pa.negiert)}.');
      return;
    }
    if ((_gatter(pa), _gatter(pb)) case (final ga?, final gb?)) {
      if (pa.negiert != pb.negiert) {
        _meldungen.add('Am Eingang von $id ${_negation(pa.negiert)}.');
      }
      _knoten(ga, gb, _Lage.vor(id));
      return;
    }
    _meldungen.add(
      '$id hängt an ${_dativ(pa, eigen: true)} statt an ${_dativ(pb)}.',
    );
  }

  void _knoten(Knoten ka, Knoten kb, _Lage lage) {
    if (a.schluessel(ka) == b.schluessel(kb)) return;
    if (!_verglichen.add((ka, kb))) return;
    final ta = ka.typ;
    final tb = kb.typ;
    if (ta == null || tb == null) return;
    if (ta != tb) {
      _meldungen.add(
        '${_gross(lage.text)} steht ein ${ta.wort} statt eines ${tb.wort} '
        '(${ka.kennung}).',
      );
      if (!(ta.vertauschbar && tb.vertauschbar)) return;
    }
    if (ka.negAus != kb.negAus) {
      _meldungen.add(
        'Am Ausgang ${_genitiv(ka, lage)} ${_negation(ka.negAus)}.',
      );
    }
    _parameter(ka, kb);
    if (ta.vertauschbar) {
      _vertauschbar(ka, kb, lage);
    } else {
      _platzweise(ka, kb, lage);
    }
  }

  void _parameter(Knoten ka, Knoten kb) {
    if (ka.typ != kb.typ) return;
    final pa = ka.parameter?.angaben ?? const [];
    final pb = kb.parameter?.angaben ?? const [];
    final anders = [
      for (var i = 0; i < pa.length && i < pb.length; i++)
        if (pa[i].wert != pb[i].wert)
          '${pa[i].name} ${pa[i].wert} statt ${pb[i].wert}',
    ];
    if (anders.isEmpty) return;
    final satz = '${ka.kennung}: ${anders.join(', ')}.';
    parameter.add(satz);
    _meldungen.add(satz);
  }

  void _platzweise(Knoten ka, Knoten kb, _Lage lage) {
    for (var i = 0; i < ka.pins.length && i < kb.pins.length; i++) {
      final pa = ka.pins[i];
      final pb = kb.pins[i];
      if (a.pinSchluessel(pa) == b.pinSchluessel(pb)) continue;
      final namen = ka.typ?.anschluesse ?? const [];
      final pin = namen.length > 1 && i < namen.length
          ? 'Eingang ${namen[i]}'
          : 'Eingang';
      final ort = '$pin ${_genitiv(ka, lage)}';
      if (a.quellSchluessel(pa.quelle) == b.quellSchluessel(pb.quelle)) {
        _meldungen.add('Am $ort ${_negation(pa.negiert)}.');
      } else if ((_gatter(pa), _gatter(pb)) case (final ga?, final gb?)
          when _verwandt(ga, gb)) {
        if (pa.negiert != pb.negiert) {
          _meldungen.add('Am $ort ${_negation(pa.negiert)}.');
        }
        _knoten(ga, gb, lage.kind(ka, pin));
      } else {
        _meldungen.add(
          'Am $ort liegt ${_nominativ(pa, eigen: true)} '
          'statt ${_stattQuelle(pb)}.',
        );
      }
    }
  }

  void _vertauschbar(Knoten ka, Knoten kb, _Lage lage) {
    final ra = [...ka.wirksamePins];
    final rb = [...kb.wirksamePins];
    final wo = '${_wort(ka)} ${lage.text} (${ka.kennung})';

    void paare(bool Function(Pin, Pin) passt, void Function(Pin, Pin) tue) {
      for (final p in [...ra]) {
        final i = rb.indexWhere((q) => passt(p, q));
        if (i < 0) continue;
        final q = rb.removeAt(i);
        ra.remove(p);
        tue(p, q);
      }
    }

    void leitung(Pin p) => _meldungen.add(
      'An der Leitung von ${_dativ(p, eigen: true, ohneNegation: true)} '
      'zum $wo ${_negation(p.negiert)}.',
    );

    paare((p, q) => a.pinSchluessel(p) == b.pinSchluessel(q), (_, _) {});
    paare(
      (p, q) => a.quellSchluessel(p.quelle) == b.quellSchluessel(q.quelle),
      (p, _) => leitung(p),
    );
    // Je Negation und Typ genau ein Baustein auf beiden Seiten: Die beiden
    // gehören zusammen, und der Vergleich geht in ihnen weiter.
    String? art(Pin p) =>
        _gatter(p) == null ? null : '${p.negiert}${_gatter(p)?.typ}';
    final einzelnA = _einzeln(ra.map(art));
    final einzelnB = _einzeln(rb.map(art));
    paare(
      (p, q) =>
          art(p) != null &&
          art(p) == art(q) &&
          einzelnA.contains(art(p)) &&
          einzelnB.contains(art(q)),
      (p, q) {
        if ((_gatter(p), _gatter(q)) case (final ga?, final gb?)) {
          _knoten(ga, gb, lage.kind(ka, 'Eingang'));
        }
      },
    );

    if (ra.length == 1 && rb.length == 1) {
      final p = ra.single;
      final q = rb.single;
      if ((_gatter(p), _gatter(q)) case (final ga?, final gb?)
          when _verwandt(ga, gb)) {
        if (p.negiert != q.negiert) leitung(p);
        _knoten(ga, gb, lage.kind(ka, 'Eingang'));
      } else {
        _meldungen.add(
          'An einem Eingang ${_genitiv(ka, lage)} liegt '
          '${_nominativ(p, eigen: true)} statt ${_stattQuelle(q)}.',
        );
      }
    } else if (rb.isEmpty) {
      for (final p in ra) {
        _meldungen.add(
          'Das $wo hängt zusätzlich an ${_dativ(p, eigen: true)}.',
        );
      }
    } else if (ra.isEmpty) {
      for (final q in rb) {
        _meldungen.add('Am $wo fehlt der Eingang von ${_dativ(q)}.');
      }
    } else {
      _meldungen.add('Die Eingänge ${_genitiv(ka, lage)} weichen ab.');
    }
  }

  /// Zwei Bausteine an derselben Stelle, deren Eingänge sich vergleichen
  /// lassen; sonst sagt „ein NICHT statt eines RS“ mehr als jeder Vergleich
  /// darunter.
  static bool _verwandt(Knoten a, Knoten b) =>
      a.typ == b.typ ||
      ((a.typ?.vertauschbar ?? false) && (b.typ?.vertauschbar ?? false));

  static Set<String> _einzeln(Iterable<String?> arten) {
    final zahl = <String, int>{};
    for (final x in arten.nonNulls) {
      zahl[x] = (zahl[x] ?? 0) + 1;
    }
    return {
      for (final e in zahl.entries)
        if (e.value == 1) e.key,
    };
  }

  static Knoten? _gatter(Pin p) => switch (p.quelle) {
    QuelleKnoten(:final knoten) when !knoten.istAnker => knoten,
    _ => null,
  };

  String _genitiv(Knoten k, _Lage lage) =>
      'des ${_wort(k)} ${lage.text} (${k.kennung})';

  String _eingang(String id) {
    for (final e in aufgabe?.eingaenge ?? const <Eingang>[]) {
      final name = e.name;
      if (e.id == id && name != null && name.isNotEmpty) return '$id ($name)';
    }
    return id;
  }

  /// [eigen]: Die Quelle gehört zur Schaltung, ihre Kennung passt also zu
  /// deren [netzliste]; die des Bezugs bliebe dem Leser fremd.
  String _quelle(Pin p, String artikel, {bool eigen = false}) {
    return switch (p.quelle) {
      QuelleOffen() => 'nichts',
      QuelleEingang(:final id) => _eingang(id),
      QuelleKnoten(:final knoten) when knoten.istAnker => knoten.kennung,
      QuelleKnoten(:final knoten) =>
        '$artikel ${_wort(knoten)}${eigen ? ' (${knoten.kennung})' : ''}',
      QuelleUnbekannt() => 'einer unbekannten Quelle',
    };
  }

  String _nominativ(Pin p, {bool eigen = false}) =>
      '${_quelle(p, 'ein', eigen: eigen)}${p.negiert ? ' (negiert)' : ''}';

  String _stattQuelle(Pin p) =>
      '${_quelle(p, 'eines')}${p.negiert ? ' (negiert)' : ''}';

  String _dativ(Pin p, {bool eigen = false, bool ohneNegation = false}) =>
      '${_quelle(p, 'einem', eigen: eigen)}'
      '${p.negiert && !ohneNegation ? ' (negiert)' : ''}';
}
