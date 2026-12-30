import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/mcp/arbeitsordner.dart';
import '../../../core/stack/stack_xml.dart' show fragenAlsQuiz;
import '../domain/aufgabenart.dart';
import '../domain/bericht.dart';
import 'aktivitaet_ordner.dart';
import 'kursgang.dart';
import 'moocp_aufrufe.dart';
import 'moocp_texte.dart';

/// Was Moodle nach einem Schreibaufruf zeigt.
enum _Stand { neu, alt, unbekannt }

/// Schreibt die getauschten Aufgaben über moocp und trägt das Ergebnis in den
/// Bericht ein.
///
/// Was gelungen ist, sagt das Neulesen, nicht die Meldung von moocp. moocp hört
/// beim ersten Fehler eines Aufrufs auf; damit eine Aufgabe die anderen nicht
/// aufhält, folgt je nach Lage ein Aufruf mit weniger Aufgaben ([_werteAus]).
final class Schreiber {
  final MoocpAufrufe _moocp;
  final Arbeitsordner _ordner;
  final List<Aufgabenart> _arten;

  Schreiber(this._moocp, this._ordner, this._arten);

  /// Warum nichts mehr geschrieben wird; gilt für alles, was noch aussteht.
  String? _halt;

  /// Warum der Lauf vor dem letzten Schreiben endete.
  String? get ende => _ende;
  String? _ende;

  /// Warum keine Frage mehr geschrieben wird.
  String? _haltFragen;

  static const _codeAusnahme =
      'Austausch der Engine: Die Rahmen haben die Rechte zum Herunterladen '
      'oder für Vollbild schon.';

  /// Je Abschnitt ein Aufruf; Seiten, deren Rahmen mehr Rechte haben, für sich,
  /// damit die rote Warnung von moocp nicht über den übrigen steht.
  Future<void> seiten(List<Seite> seiten) async {
    final buendel = <(int?, bool), List<Seite>>{};
    for (final s in seiten) {
      final mehrRechte = s.aufgaben.any((a) => a.$1.mehrRechte);
      (buendel[(s.abschnitt, mehrRechte)] ??= []).add(s);
    }
    for (final MapEntry(key: (_, mehrRechte), value: teil) in buendel.entries) {
      await _schreibe(_Seitenweg(this, mehrRechte: mehrRechte), teil);
    }
  }

  Future<void> kategorien(List<Fragenkategorie> kategorien) async {
    for (final k in kategorien) {
      await _schreibe(_Fragenweg(this, k), k.fragen);
    }
  }

  Future<void> _schreibe<E>(_Weg<E> weg, List<E> einheiten) async {
    void alle(Iterable<E> welche, String grund) =>
        _melde(welche.expand(weg.eintraege), grund);

    final halt = _halt ?? (weg.sindFragen ? _haltFragen : null);
    if (halt != null) return alle(einheiten, halt);
    final Schreibantwort antwort;
    final List<E> bereit;
    try {
      _moocp.pruefe();
      bereit = weg.bereiteVor(einheiten);
      if (bereit.isEmpty) return;
      try {
        antwort = await weg.rufe(bereit);
      } on LaufEnde {
        weg.verwirf(bereit);
        rethrow;
      }
    } on LaufEnde catch (e) {
      _ende = e.grund;
      _halt = 'Nicht mehr geschrieben: ${e.grund}';
      return alle(einheiten, _halt!);
    }
    final stand = await weg.liesNeu(bereit);
    for (final rest in _werteAus(weg, bereit, antwort, stand)) {
      await _schreibe(weg, rest);
    }
  }

  /// Nennt auch die Testfragen: moocp lässt sie nach einer durchgefallenen
  /// Probe aus.
  static const _speichernUngeprueft =
      'Die neue Fassung steht in Moodle. Nicht geprüft ist das Speichern des '
      'Bearbeitungsformulars: Ein Schutzdienst vor Moodle hat es in der '
      'Rundlaufprobe von moocp angehalten. Die Testfälle der Frage hat moocp '
      'danach nicht mehr laufen lassen (nachholen mit stack_testen).';

  /// Trägt ein, was feststeht, und gibt die Aufrufe zurück, die noch folgen.
  List<List<E>> _werteAus<E>(
    _Weg<E> weg,
    List<E> bereit,
    Schreibantwort antwort,
    Map<E, (_Stand, String)> stand,
  ) {
    final (:text, :meldung, :fehlgeschlagen, :unklar) = antwort;
    List<E> mit(_Stand s) => [
      for (final e in bereit)
        if (stand[e]!.$1 == s) e,
    ];
    void melde(Iterable<E> welche, String grund) =>
        _melde(welche.expand(weg.eintraege), grund);

    final (neu, alt, unbekannt) = (
      mit(_Stand.neu),
      mit(_Stand.alt),
      mit(_Stand.unbekannt),
    );
    final sauber =
        !fehlgeschlagen && !unklar && !text.abgelehnt && !text.bemaengelt;
    final gemeldet = sauber ? '' : ' moocp meldet: $meldung';
    for (final e in unbekannt) {
      melde(
        [e],
        'Ob die neue Fassung in Moodle steht, ist offen. ${stand[e]!.$2}$gemeldet',
      );
    }

    final aktionen = text.aktionen(bereit.length);
    final gescheitert = _gescheitert(aktionen, text);
    final bemaengelt = <E>{
      if (!sauber)
        if (gescheitert != null)
          bereit[gescheitert]
        else
          // Nicht zu erkennen, wen der Mangel betrifft: Er steht bei allen.
          ...bereit,
    };
    // Die eine Frage, an der moocp nur dieses Speichern bemängelt; im Zweifel
    // keine.
    final sachnummer = fehlgeschlagen || unklar || text.abgelehnt
        ? null
        : text.nurSpeichernAngehalten;
    final stelle = bereit.length == 1 ? 0 : gescheitert;
    final nurSpeichern =
        sachnummer != null &&
            stelle != null &&
            weg.sachnummer(bereit[stelle]) == sachnummer
        ? bereit[stelle]
        : null;
    for (final e in neu) {
      if (e == nurSpeichern) {
        for (final eintrag in weg.eintraege(e)) {
          eintrag.aktualisiert(_speichernUngeprueft);
        }
      } else if (bemaengelt.contains(e)) {
        melde([
          e,
        ], 'Die neue Fassung steht in Moodle, moocp meldet aber: $meldung');
      } else {
        for (final eintrag in weg.eintraege(e)) {
          eintrag.aktualisiert();
        }
      }
    }
    if (alt.isEmpty) return const [];

    if (text.abgelehnt) {
      melde(
        alt,
        'Die Freigabe wurde in der App abgelehnt oder nicht rechtzeitig '
        'erteilt.',
      );
      _halt =
          'Nicht mehr zur Freigabe vorgelegt, weil die Lehrkraft vorher eine '
          'Freigabe abgelehnt oder nicht rechtzeitig erteilt hat.';
      return const [];
    }
    if (unklar || unbekannt.isNotEmpty) {
      melde(
        alt,
        'In Moodle steht noch die alte Fassung, der Ausgang ist aber unklar. '
        'Nicht wiederholt; die Lehrkraft sieht in Moodle nach.$gemeldet',
      );
      return const [];
    }
    if (text.versionPluginFehlt) {
      _haltFragen =
          'In diesem Moodle fehlt das Plugin „Import question as new version“ '
          '(qbank_importasversion), oder es ist abgeschaltet. Ohne es bekommt '
          'keine Frage eine neue Version; die Moodle-Administration kann es '
          'einrichten.';
      melde(alt, _haltFragen!);
      return const [];
    }
    if (neu.isEmpty && bereit.length > 1) {
      return [
        for (final e in alt) [e],
      ];
    }
    // Ist die gescheiterte schon geschrieben, steht sie oben; dann hat moocp die
    // übrigen nur nicht mehr versucht.
    final schuld = gescheitert == null || alt.contains(bereit[gescheitert])
        ? (gescheitert == null ? alt.first : bereit[gescheitert])
        : null;
    if (schuld != null) {
      melde(
        [schuld],
        sauber
            ? 'moocp meldet keinen Fehler, in Moodle steht aber noch die alte '
                  'Fassung.'
            : 'Nicht geschrieben.$gemeldet',
      );
    }
    final rest = [
      for (final e in alt)
        if (e != schuld) e,
    ];
    return [if (rest.isNotEmpty) rest];
  }

  /// Die Stelle, an der moocp aufgehört hat; `null`, wenn die Antwort keine
  /// nennt. Eine Frage, deren neue Version durch die Probe fiel, führt moocp als
  /// ausgeführt; danach kommt nichts mehr.
  static int? _gescheitert(List<String>? aktionen, Schreibtext text) {
    if (aktionen == null) return null;
    final stelle = aktionen.indexWhere(
      (a) => a == 'gescheitert' || a == 'unklar',
    );
    if (stelle >= 0) return stelle;
    if (!aktionen.contains('nicht versucht') && !text.nichtAlles) return null;
    final letzte = aktionen.lastIndexOf('ausgeführt');
    return letzte < 0 ? null : letzte;
  }

  static void _melde(Iterable<Eintrag> eintraege, String grund) {
    for (final e in eintraege) {
      e.nichtMoeglich(grund);
    }
  }
}

/// Wie eine Art von Einheit ([E]) geschrieben und nachgelesen wird. Kein
/// unerwarteter Fehler verlässt einen Weg: Der Bericht über das, was schon
/// geschrieben ist, ginge sonst verloren.
abstract interface class _Weg<E> {
  bool get sindFragen;

  Iterable<Eintrag> eintraege(E einheit);

  /// Die Sachnummer, unter der moocp die Einheit nennt; nur Fragen haben eine.
  String? sachnummer(E einheit);

  /// Tauscht die Engine auf der Platte und gibt zurück, was sich schreiben
  /// lässt; bei den übrigen steht der Grund am Eintrag.
  List<E> bereiteVor(List<E> einheiten);

  Future<Schreibantwort> rufe(List<E> einheiten);

  /// Nimmt [bereiteVor] zurück, wenn der Aufruf nicht hinausging.
  void verwirf(List<E> einheiten);

  /// Liest nach dem Aufruf neu, was in Moodle steht, je Einheit; dazu der Grund,
  /// wenn es unbekannt bleibt. Wirft nicht.
  Future<Map<E, (_Stand, String)>> liesNeu(List<E> einheiten);
}

const _unbekanntOhneLesen = 'Das Neulesen ist gescheitert: ';

final class _Seitenweg implements _Weg<Seite> {
  final Schreiber _schreiber;
  final bool mehrRechte;

  _Seitenweg(this._schreiber, {required this.mehrRechte});

  @override
  bool get sindFragen => false;

  @override
  Iterable<Eintrag> eintraege(Seite einheit) =>
      einheit.aufgaben.map((a) => a.$2);

  @override
  String? sachnummer(Seite einheit) => null;

  @override
  List<Seite> bereiteVor(List<Seite> einheiten) => [
    for (final s in einheiten)
      if (_tausche(s)) s,
  ];

  /// Entweder alle Aufgaben der Seite oder keine: Der Ordner ist sonst wieder
  /// wie gelesen.
  bool _tausche(Seite seite) {
    if (seite.ordner.hatUngespeichertes) {
      Schreiber._melde(
        eintraege(seite),
        'Seit dem Lesen hat sich der Arbeitsordner geändert.',
      );
      return false;
    }
    try {
      for (final (fund, eintrag) in seite.aufgaben) {
        final grund = fund.tausche();
        if (grund == null) continue;
        seite.ordner.stelleWiederHer();
        Schreiber._melde(
          eintraege(seite),
          'Eine andere Aufgabe derselben Seite ließ sich nicht tauschen.',
        );
        eintrag.brauchtKi(grund);
        return false;
      }
      return true;
    } on Object {
      _stelleWiederHer(seite.ordner);
      Schreiber._melde(
        eintraege(seite),
        'Die neue Fassung ließ sich nicht erzeugen oder nicht in den '
        'Arbeitsordner schreiben.',
      );
      return false;
    }
  }

  @override
  Future<Schreibantwort> rufe(List<Seite> einheiten) {
    final namen = [for (final s in einheiten) s.ordner.name];
    final ausnahme = {if (mehrRechte) 'code_ausnahme': Schreiber._codeAusnahme};
    return namen.length == 1
        ? _schreiber._moocp.schreibe('aendern', {
            'ordner': namen.single,
            ...ausnahme,
          })
        : _schreiber._moocp.schreibe('aendern_mehrere', {
            'ordner': namen,
            ...ausnahme,
          });
  }

  @override
  void verwirf(List<Seite> einheiten) {
    for (final s in einheiten) {
      _stelleWiederHer(s.ordner);
    }
  }

  @override
  Future<Map<Seite, (_Stand, String)>> liesNeu(List<Seite> einheiten) async => {
    for (final s in einheiten) s: await _liesNeu(s),
  };

  Future<(_Stand, String)> _liesNeu(Seite seite) async {
    try {
      await _schreiber._moocp.lies('aktivitaet_lesen', {
        'cmid': seite.ordner.cmid,
      }, nachlesen: true);
      final jetzt = [
        for (final (alt, _) in seite.aufgaben)
          for (final fund in alt.art.elemente(seite.ordner.pfad))
            if (fund.dateiname == alt.dateiname) fund.traegtNeueEngine,
      ];
      if (jetzt.length != seite.aufgaben.length || jetzt.toSet().length != 1) {
        return (
          _Stand.unbekannt,
          'Nach dem Neulesen sind nicht alle Aufgaben der Seite zu finden.',
        );
      }
      return (jetzt.first ? _Stand.neu : _Stand.alt, '');
    } on Lesefehler catch (f) {
      // Sonst hielte der nächste Lauf den Austausch für ungespeicherte Arbeit
      // der KI.
      _stelleWiederHer(seite.ordner);
      return (_Stand.unbekannt, '$_unbekanntOhneLesen${f.grund}');
    } on LaufEnde catch (e) {
      _stelleWiederHer(seite.ordner);
      return (_Stand.unbekannt, '$_unbekanntOhneLesen${e.grund}');
    } on Object {
      _stelleWiederHer(seite.ordner);
      return (
        _Stand.unbekannt,
        '${_unbekanntOhneLesen}Eine Datei ist nicht lesbar.',
      );
    }
  }

  static void _stelleWiederHer(AktivitaetOrdner ordner) {
    try {
      ordner.stelleWiederHer();
    } on FileSystemException {
      // Der Ordner gilt dann als ungespeichert und wird nicht mehr angerührt.
    }
  }
}

final class _Fragenweg implements _Weg<Frage> {
  final Schreiber _schreiber;
  final Fragenkategorie _kategorie;

  _Fragenweg(this._schreiber, this._kategorie);

  @override
  bool get sindFragen => true;

  @override
  Iterable<Eintrag> eintraege(Frage einheit) => [einheit.eintrag];

  @override
  String? sachnummer(Frage einheit) => einheit.fund.idnummer;

  File get _datei => File(
    p.join(
      _schreiber._ordner.eigener,
      'engine-${_kategorie.sammlung}-kategorie-${_kategorie.id}.xml',
    ),
  );

  @override
  List<Frage> bereiteVor(List<Frage> einheiten) {
    final bereit = <Frage>[];
    final neue = <({int? frageId, String xml})>[];
    for (final f in einheiten) {
      final NeueFrage neueFrage;
      try {
        neueFrage = f.fund.tausche();
      } on Object {
        f.eintrag.nichtMoeglich(
          'Beim Erzeugen der neuen Version ist ein unerwarteter Fehler '
          'aufgetreten.',
        );
        continue;
      }
      final (:xml, :grund) = neueFrage;
      if (xml == null) {
        f.eintrag.brauchtKi(grund ?? 'Der Austausch ist gescheitert.');
        continue;
      }
      neue.add((frageId: f.fund.frageId, xml: xml));
      bereit.add(f);
    }
    if (bereit.isEmpty) return bereit;
    try {
      _datei.writeAsStringSync(fragenAlsQuiz(neue));
      return bereit;
    } on FileSystemException {
      Schreiber._melde(
        bereit.map((f) => f.eintrag),
        'Die Datei mit den neuen Versionen ließ sich nicht schreiben.',
      );
      return const [];
    }
  }

  @override
  Future<Schreibantwort> rufe(List<Frage> einheiten) =>
      _schreiber._moocp.schreibe('fragen_version_importieren', {
        'sammlung': _kategorie.sammlung,
        'kategorie': '${_kategorie.id}',
        'datei': _schreiber._ordner.fuerAntwort(_datei.path),
      });

  /// Die Datei liegt im Ordner des Plugins; niemand hält sie für Arbeit der KI.
  @override
  void verwirf(List<Frage> einheiten) {}

  @override
  Future<Map<Frage, (_Stand, String)>> liesNeu(List<Frage> einheiten) async {
    Map<Frage, (_Stand, String)> unbekannt(String grund) => {
      for (final f in einheiten)
        f: (_Stand.unbekannt, '$_unbekanntOhneLesen$grund'),
    };
    try {
      final gelesen = leseKategorien(
        await _schreiber._moocp.lies('fragen_lesen', {
          'sammlung': _kategorie.sammlung,
          'kategorie': '${_kategorie.id}',
        }, nachlesen: true),
        sammlung: _kategorie.sammlung,
        nurKategorie: _kategorie.id,
      ).gelesen;
      if (gelesen.isEmpty) return unbekannt('Die Kategorie ist leer.');
      final funde = leseFragen(
        _schreiber._ordner.wurzel,
        _schreiber._arten,
        sammlung: _kategorie.sammlung,
        kategorie: _kategorie.id,
        anzahl: gelesen.single.fragen,
      ).aufgaben;
      return {for (final f in einheiten) f: _vergleiche(f, funde)};
    } on Lesefehler catch (f) {
      return unbekannt(f.grund);
    } on LaufEnde catch (e) {
      return unbekannt(e.grund);
    } on Object {
      return unbekannt('Eine Datei ist nicht lesbar.');
    }
  }

  static (_Stand, String) _vergleiche(Frage frage, List<FrageFund> funde) {
    final treffer = [
      for (final f in funde)
        if (f.idnummer == frage.fund.idnummer) f,
    ];
    if (treffer.length != 1) {
      return (
        _Stand.unbekannt,
        'Nach dem Neulesen ist die Frage nicht eindeutig zu finden.',
      );
    }
    frage.fund = treffer.single;
    return (treffer.single.traegtNeueEngine ? _Stand.neu : _Stand.alt, '');
  }
}
