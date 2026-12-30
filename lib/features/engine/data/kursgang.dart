import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/json/json_lesen.dart';
import '../../../core/stack/stack_xml.dart';
import '../../../core/text/zitat.dart';
import '../domain/aufgabenart.dart';
import '../domain/bericht.dart';
import '../domain/einordnung.dart';
import '../domain/umfang.dart';
import 'aktivitaet_ordner.dart';
import 'kursstand.dart';
import 'moocp_aufrufe.dart';
import 'moocp_texte.dart';

/// Eine Seite mit Aufgaben, die sich aktualisieren lassen: eine Einheit beim
/// Schreiben, denn moocp speichert sie als Ganzes.
final class Seite {
  final AktivitaetOrdner ordner;

  /// `null`, wenn nur diese eine Seite gelesen wurde.
  final int? abschnitt;
  final List<(ElementFund, Eintrag)> aufgaben;

  const Seite(this.ordner, this.abschnitt, this.aufgaben);
}

/// Eine Frage, die sich aktualisieren lässt.
final class Frage {
  /// Wie sie zuletzt gelesen wurde.
  FrageFund fund;
  final Eintrag eintrag;

  /// Die questionid vor dem Schreiben; jede Version hat eine eigene.
  final int? alteId;

  Frage(this.fund, this.eintrag) : alteId = fund.frageId;
}

/// Ein gelesener Test; [ort] nennt ihn im Bericht.
typedef _Test = ({int cmid, String ort, Testaufbau aufbau});

/// Die Fragen einer Kategorie, die sich aktualisieren lassen.
final class Fragenkategorie {
  final int sammlung;
  final int id;
  final List<Frage> fragen;

  const Fragenkategorie(this.sammlung, this.id, this.fragen);
}

/// Liest alles im Umfang und ordnet jede Aufgabe ein. Eine Stelle, die sich
/// nicht lesen lässt, steht im Bericht und hält die anderen nicht auf.
final class Kursgang {
  final MoocpAufrufe _moocp;

  /// Der Arbeitsordner von moocp.
  final String _wurzel;
  final List<Aufgabenart> _arten;
  final Bericht _bericht;

  Kursgang(this._moocp, this._wurzel, this._arten, this._bericht);

  final List<Seite> seiten = [];
  final List<Fragenkategorie> kategorien = [];

  /// questionid aller Fragen, die in einer gelesenen Kategorie stehen.
  final Set<int> _gesehen = {};

  /// Die Sammlungen, von denen jede Aufgabe im Bericht steht oder die Stelle,
  /// die nicht lesbar war.
  final Set<int> _ganzGelesen = {};

  final List<_Test> _tests = [];

  /// Die Arten von Aktivitäten, auf deren Seite ein Element stehen kann.
  static const _seitenarten = {
    'page': 'Textseite',
    'label': 'Textfeld',
    'assign': 'Aufgabe',
  };

  /// Wirft [LaufEnde].
  Future<void> gehe() => switch (_bericht.umfang) {
    KursUmfang(:final kurs) => _kurs(kurs),
    AktivitaetUmfang(:final cmid, :final trotzAbgaben) => _aktivitaet(
      cmid,
      trotzAbgaben: trotzAbgaben,
    ),
    SammlungUmfang(:final sammlung, :final frage) => _sammlungAllein(
      sammlung,
      frage,
    ),
  };

  Future<void> _kurs(int kurs) async {
    final aktivitaeten = await _versuche('Kurs $kurs', () async {
      await _moocp.lies('kurs_uebersicht', {'kurs': kurs});
      return leseKursstand(_json(File(p.join(_wurzel, 'kurs-$kurs.json'))));
    });
    for (final a in aktivitaeten ?? const <Kursaktivitaet>[]) {
      if (!_seitenarten.containsKey(a.modul)) continue;
      final ort = _seitenort(a.modul, a.name, a.cmid);
      await _versuche(ort, () async {
        final ordner = await _lies(a.cmid);
        await _seite(ordner, ort, a.abschnitt);
      });
    }
    for (final s in await _sammlungen(kurs)) {
      await _sammlung(s);
    }
    for (final a in aktivitaeten ?? const <Kursaktivitaet>[]) {
      if (a.modul != 'quiz') continue;
      final ort = _testort(a.name, a.cmid);
      await _versuche(
        ort,
        () async => _beurteile(await _liesTest(a.cmid, ort)),
      );
    }
  }

  /// Nennt nach dem Schreiben die Testplätze, die noch auf eine alte Version
  /// einer aktualisierten Frage zeigen. moocp sagt nicht, ob ein Platz eine
  /// feste Version hält; das zeigt erst seine questionid danach. Wirft nicht.
  Future<void> pruefeTestplaetze() async {
    final alte = {
      for (final k in kategorien)
        for (final f in k.fragen)
          if (f.fund.traegtNeueEngine) ?f.alteId,
    };
    if (alte.isEmpty) return;
    _bericht.andereTestsOffen = _bericht.umfang is! KursUmfang;
    bool alt(Platz p) => alte.contains(p.frage);
    for (final t in _tests.where((t) => t.aufbau.plaetze.any(alt))) {
      try {
        final fest = [
          for (final p in (await _leseAufbau(t.cmid)).plaetze)
            if (alt(p)) zitat(p.name),
        ];
        if (fest.isNotEmpty) {
          _bericht.festeVersion.add((test: t.ort, plaetze: fest));
        }
      } on Object {
        // Alles ist geschrieben; der Bericht darüber darf nicht verloren gehen.
        _bericht.nichtNachgelesen.add(t.ort);
      }
    }
  }

  Future<void> _aktivitaet(int cmid, {required bool trotzAbgaben}) =>
      _versuche('Aktivität cmid $cmid', () async {
        final ordner = await _lies(cmid);
        final (:modul, :kurs, :name, nichtGelesen: _) = ordner.uebersicht();
        if (_seitenarten.containsKey(modul)) {
          await _seite(
            ordner,
            _seitenort(modul, name, cmid),
            null,
            trotzAbgaben: trotzAbgaben,
          );
        } else if (modul == 'quiz') {
          await _test(cmid, name, kurs);
        } else {
          throw const Lesefehler(
            'Das ist weder eine Textseite noch ein Textfeld, eine Aufgabe oder '
            'ein Test. Anderswo sucht das Plugin keine Aufgaben.',
          );
        }
      });

  /// Die Fragen der eigenen Sammlung des Tests und die seiner Plätze. Die
  /// übrigen Sammlungen des Kurses werden nur gelesen, solange noch Plätze offen
  /// sind.
  Future<void> _test(int cmid, String name, int? kurs) async {
    if (kurs == null) {
      throw const Lesefehler('Der Kurs dieses Tests ist nicht zu erkennen.');
    }
    final test = await _liesTest(cmid, _testort(name, cmid));
    final gesucht = {
      for (final platz in test.aufbau.plaetze)
        if (platz.typ == 'stack') ?platz.frage,
    };
    final sammlungen = await _sammlungen(kurs);
    for (final s in sammlungen.where((s) => s.id == cmid)) {
      await _sammlung(s);
    }
    for (final s in sammlungen.where((s) => s.id != cmid)) {
      if (_gesehen.containsAll(gesucht)) break;
      await _sammlung(s, nimm: gesucht.contains);
    }
    _beurteile(test);
  }

  Future<void> _sammlungAllein(int sammlung, int? frage) async {
    final Benannt s = (id: sammlung, name: '');
    if (frage == null) return _sammlung(s);
    await _sammlung(s, nimm: (id) => id == frage);
    if (_bericht.eintraege.isNotEmpty) return;
    // Eine unlesbare Kategorie steht schon im Bericht; darin kann sie liegen.
    if (!_gesehen.contains(frage) && _bericht.unlesbar.isNotEmpty) return;
    _bericht.unlesbar.add((
      ort: 'Frage mit der questionid $frage',
      grund: _gesehen.contains(frage)
          ? 'Sie ist keine Aufgabe dieses Plugins.'
          : 'In der Sammlung steht sie nicht. Nach jeder Änderung hat eine '
                'Frage eine neue questionid.',
    ));
  }

  /// Führt [arbeit] für die Stelle [ort] aus; `null`, wenn sie nicht lesbar ist.
  Future<T?> _versuche<T>(String ort, Future<T> Function() arbeit) async {
    try {
      return await arbeit();
    } on Lesefehler catch (f) {
      _bericht.unlesbar.add((ort: ort, grund: f.grund));
    } on FileSystemException {
      _bericht.unlesbar.add((
        ort: ort,
        grund: 'Eine Datei im Arbeitsordner ließ sich nicht lesen.',
      ));
    } on LaufEnde {
      rethrow;
    } on Object {
      // Was hier nicht vorgesehen ist, darf den Bericht über die anderen
      // Stellen nicht kosten.
      _bericht.unlesbar.add((
        ort: ort,
        grund: 'Beim Lesen ist ein unerwarteter Fehler aufgetreten.',
      ));
    }
    return null;
  }

  Object? _json(File datei) {
    try {
      return jsonDecode(datei.readAsStringSync());
    } on FormatException {
      throw const Lesefehler('Die Datei von moocp ist kein gültiges JSON.');
    }
  }

  Future<AktivitaetOrdner> _lies(int cmid) async {
    final ordner = AktivitaetOrdner(_wurzel, cmid);
    if (ordner.hatUngespeichertes) {
      throw const Lesefehler(
        'Ungespeicherte Änderungen im Arbeitsordner. Erst mit aendern '
        'schreiben oder mit aktivitaet_lesen verwerfen, dann noch einmal.',
      );
    }
    await _moocp.lies('aktivitaet_lesen', {'cmid': cmid});
    return ordner;
  }

  Future<void> _seite(
    AktivitaetOrdner ordner,
    String ort,
    int? abschnitt, {
    bool trotzAbgaben = false,
  }) async {
    final fehlend = ordner.uebersicht().nichtGelesen;
    if (fehlend.isNotEmpty) {
      _bericht.nichtGelesen.add((
        ort: ort,
        dateien: [for (final f in fehlend) zitat(f)],
      ));
    }
    final bereit = <(ElementFund, Eintrag)>[];
    for (final art in _arten) {
      for (final fund in art.elemente(ordner.pfad)) {
        final eintrag = await _ordneEin(
          fund,
          '$ort, Datei ${zitat(fund.dateiname)}',
          () => fund.pruefe(trotzAbgaben: trotzAbgaben),
        );
        if (eintrag.gruppe == Gruppe.aktualisierbar) {
          bereit.add((fund, eintrag));
        }
      }
    }
    if (bereit.isNotEmpty) seiten.add(Seite(ordner, abschnitt, bereit));
  }

  Future<List<Benannt>> _sammlungen(int kurs) async =>
      await _versuche(
        'Fragensammlungen im Kurs $kurs',
        () async => leseSammlungen(
          await _moocp.lies('fragensammlungen', {'kurs': kurs}),
        ),
      ) ??
      const [];

  Future<Testaufbau> _leseAufbau(int cmid) async =>
      leseTest(await _moocp.lies('test_lesen', {'cmid': cmid}), cmid: cmid);

  Future<_Test> _liesTest(int cmid, String ort) async {
    final test = (cmid: cmid, ort: ort, aufbau: await _leseAufbau(cmid));
    _tests.add(test);
    return test;
  }

  /// Liest alle Kategorien der Sammlung [s] und ordnet ihre Aufgaben ein, mit
  /// [nimm] nur die, deren questionid es annimmt.
  Future<void> _sammlung(Benannt s, {bool Function(int? id)? nimm}) async {
    if (nimm == null) _ganzGelesen.add(s.id);
    final ort = [
      'Fragensammlung',
      if (s.name.isNotEmpty) zitat(s.name),
      '(cmid ${s.id})',
    ].join(' ');
    final gelesen = await _versuche(
      ort,
      () async => leseKategorien(
        await _moocp.lies('fragen_lesen', {'sammlung': s.id, 'alle': true}),
        sammlung: s.id,
      ),
    );
    if (gelesen == null) return;
    for (final k in gelesen.ohneDatei) {
      _bericht.unlesbar.add((
        ort: '$ort, Kategorie ${zitat(k.name)}',
        grund: 'moocp nennt die Kategorie mit Fragen, aber keine Datei dazu.',
      ));
    }
    for (final (:kategorie, :fragen) in gelesen.gelesen) {
      final kategorieOrt = '$ort, Kategorie ${zitat(kategorie.name)}';
      await _versuche(kategorieOrt, () async {
        final funde = leseFragen(
          _wurzel,
          _arten,
          sammlung: s.id,
          kategorie: kategorie.id,
          anzahl: fragen,
        );
        _gesehen.addAll(funde.ids);
        final bereit = <Frage>[];
        for (final fund in funde.aufgaben) {
          if (nimm != null && !nimm(fund.frageId)) continue;
          final eintrag = await _ordneEin(
            fund,
            'questionid ${fund.frageId ?? 'unbekannt'}, $kategorieOrt',
            fund.pruefe,
          );
          if (eintrag.gruppe != Gruppe.aktualisierbar) continue;
          if (fund.frageId == null) {
            eintrag.nichtMoeglich(
              'Der Export nennt die questionid der Frage nicht; moocp kann ihr '
              'keine neue Version zuordnen.',
            );
          } else {
            bereit.add(Frage(fund, eintrag));
          }
        }
        if (bereit.isNotEmpty) {
          kategorien.add(Fragenkategorie(s.id, kategorie.id, bereit));
        }
      });
    }
  }

  Future<Eintrag> _ordneEin(
    Aufgabenfund fund,
    String ort,
    Pruefung Function() pruefe,
  ) async {
    // Der Trockenlauf rechnet, ohne die Ereignisschleife abzugeben. Dazwischen
    // muss ein Abbruch ankommen können.
    await Future<void>.delayed(Duration.zero);
    _moocp.pruefe();
    Pruefung pruefung;
    try {
      pruefung = pruefe();
    } on Object {
      // Was hier nicht vorgesehen ist, darf den Bericht über die anderen nicht
      // kosten.
      pruefung = (
        einordnung: const Einordnung(Gruppe.nichtMoeglich, [
          'Beim Prüfen ist ein unerwarteter Fehler aufgetreten.',
        ]),
        hinweise: const [],
      );
    }
    final (:einordnung, :hinweise) = pruefung;
    final eintrag = Eintrag(
      art: fund.art,
      titel: fund.titel,
      ort: ort,
      stand: fund.stand,
      einordnung: einordnung,
      hinweise: hinweise,
      schaeden: fund is FrageFund ? fund.schaeden : const [],
    );
    _bericht.eintraege.add(eintrag);
    return eintrag;
  }

  /// Was an den Plätzen von [test] nicht geprüft ist.
  void _beurteile(_Test test) {
    final (cmid: _, :ort, :aufbau) = test;
    final fremd = [
      for (final platz in aufbau.plaetze)
        if (platz.typ == null)
          '${zitat(platz.name)} (Fragetyp nicht erkennbar)'
        else if (platz.typ == 'stack' && !_gesehen.contains(platz.frage))
          '${zitat(platz.name)} (questionid ${platz.frage ?? 'nicht genannt'})',
    ];
    if (fremd.isNotEmpty) _bericht.fremde.add((test: ort, plaetze: fremd));
    final zufall = aufbau.plaetze.where((p) => p.typ == 'random').length;
    final genannt = aufbau.zufallJeSammlung;
    final offen = zufall - genannt.values.fold(0, (s, n) => s + n);
    final ungeprueft = [
      for (final MapEntry(key: sammlung, value: zahl) in genannt.entries)
        if (!_ganzGelesen.contains(sammlung))
          '$zahl aus der Sammlung cmid $sammlung',
      if (offen > 0) '$offen aus einer Sammlung, die moocp nicht nennt',
    ];
    if (ungeprueft.isNotEmpty) {
      _bericht.zufall.add((test: ort, plaetze: ungeprueft));
    }
  }

  static String _seitenort(String modul, String name, int cmid) =>
      '${_seitenarten[modul]} ${zitat(name)} (cmid $cmid)';

  static String _testort(String name, int cmid) =>
      'Test ${zitat(name)} (cmid $cmid)';
}

/// Liest den Export der Kategorie, den `fragen_lesen` abgelegt hat: ihre
/// Aufgaben des Plugins und die questionid aller Fragen. [anzahl] Fragen hat
/// moocp darin genannt. Wirft [Lesefehler].
({List<FrageFund> aufgaben, Set<int> ids}) leseFragen(
  String wurzel,
  List<Aufgabenart> arten, {
  required int sammlung,
  required int kategorie,
  required int anzahl,
}) {
  final datei = File(
    p.join(wurzel, 'fragen-$sammlung', 'kategorie-$kategorie.xml'),
  );
  if (!datei.existsSync()) {
    throw const Lesefehler('Die Datei zu dieser Kategorie fehlt.');
  }
  final xml = datei.readAsStringSync();
  try {
    final alle = fragenInXml(xml);
    if (alle.length != anzahl) {
      throw Lesefehler(
        'Die Datei zu dieser Kategorie enthält ${alle.length} Fragen, moocp '
        'nennt $anzahl.',
      );
    }
    return (
      aufgaben: [for (final art in arten) ...art.fragen(xml)],
      ids: {for (final f in alle) ?f.id},
    );
  } on FormatFehler catch (f) {
    throw Lesefehler(
      'Die Datei zu dieser Kategorie ist nicht lesbar: '
      '${zitat(f.meldung, hoechstens: 400)}',
    );
  }
}
