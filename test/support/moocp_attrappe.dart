/// Ein nachgebautes moocp mit einem kleinen Moodle dahinter: legt Dateien im
/// Arbeitsordner ab und antwortet mit denselben Texten. Die Texte sind aus dem
/// Quelltext von moocp abgeschrieben, die Fundstelle steht jeweils dabei.
library;

import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:path/path.dart' as p;

/// Was beim Schreiben einer Aufgabe schiefgeht.
enum Stoerung {
  /// Nicht geschrieben, moocp hört auf.
  gescheitert,

  /// Geschrieben oder nicht, moocp weiß es nicht und hört auf. Hier: nicht.
  unklar,

  /// Geschrieben, aber die Probe danach fällt durch; moocp hört auf.
  probeFaelltDurch,
}

final class MoodleAktivitaet {
  MoodleAktivitaet(
    this.modul,
    this.name,
    this.abschnitt, {
    this.felder = const {},
    this.dateien = const {},
    this.sichtbar = true,
    this.nichtGelesen = const [],
  });

  final String modul;
  final String name;
  final int abschnitt;
  Map<String, String> felder;
  Map<String, String> dateien;
  final bool sichtbar;
  final List<String> nichtGelesen;
}

final class MoodleFrage {
  MoodleFrage(this.id, this.idnummer, this.xml, {this.typ = 'stack'});

  int id;
  final String idnummer;

  /// Das `<question>`-Element.
  String xml;
  final String typ;
}

final class MoodleKategorie {
  MoodleKategorie(this.name, this.fragen);

  final String name;
  final List<MoodleFrage> fragen;
}

final class MoodleSammlung {
  MoodleSammlung(this.name, this.kategorien, {this.geteilt = true});

  final String name;
  final bool geteilt;
  final Map<int, MoodleKategorie> kategorien;
}

typedef Aufruf = ({String name, Map<String, Object?> argumente});

final class MoocpAttrappe implements AppZugang {
  MoocpAttrappe(this.wurzel);

  static const kurs = 12;

  final String wurzel;

  /// Abschnitt zu Elternabschnitt; oberste Ebene: 0.
  Map<int, int> abschnitte = {101: 0, 102: 0};
  final Map<int, MoodleAktivitaet> aktivitaeten = {};
  final Map<int, MoodleSammlung> sammlungen = {};

  /// Zeilen der Plätze je Test, ohne „S.…“ davor.
  final Map<int, List<String>> plaetze = {};

  /// Die Plätze mit fester Version, je als Zeile aus [plaetze]; die übrigen
  /// zeigen immer die neueste.
  final Set<String> festeVersion = {};

  /// Die Zeile „Herkunft“ je Test; ohne sie fehlt die Zeile wie bei moocp, wenn
  /// sich die Banken des Kurses nicht lesen ließen.
  final Map<int, String> herkunft = {};

  final List<Aufruf> aufrufe = [];

  /// Störungen je cmid oder Sachnummer.
  final Map<Object, Stoerung> stoerungen = {};

  /// Je Sachnummer die Zeilen der Rundlaufprobe unter einer Frage mit
  /// [Stoerung.probeFaelltDurch].
  final Map<String, List<String>> probezeilen = {};

  /// Antwortet statt des Werkzeugs, wenn es nicht `null` liefert; darf werfen.
  Werkzeugantwort? Function(Aufruf aufruf)? stattdessen;

  /// Ändert den Text der Antwort.
  String Function(Aufruf aufruf, String text)? verfaelscht;

  Iterable<Aufruf> get geschrieben => aufrufe.where(
    (a) => !const {
      'kurs_uebersicht',
      'aktivitaet_lesen',
      'fragensammlungen',
      'fragen_lesen',
      'test_lesen',
    }.contains(a.name),
  );

  @override
  Future<String> arbeitsunterordner() async => p.join(wurzel, 'plugin-elektro');

  @override
  Future<Werkzeugantwort> werkzeug(
    String name,
    Map<String, Object?> argumente,
  ) async {
    final aufruf = (name: name, argumente: argumente);
    aufrufe.add(aufruf);
    if (stattdessen?.call(aufruf) case final antwort?) return antwort;
    final (text, fehlgeschlagen) = switch (name) {
      'kurs_uebersicht' => (_kurs(), false),
      'aktivitaet_lesen' => (lies(argumente['cmid']! as int), false),
      'fragensammlungen' => (_sammlungen(), false),
      'fragen_lesen' => (_fragenLesen(argumente), false),
      'test_lesen' => (_test(argumente['cmid']! as int), false),
      'aendern' => _aendern([argumente['ordner']! as String]),
      'aendern_mehrere' => _aendern(
        (argumente['ordner']! as List).cast<String>(),
      ),
      'fragen_version_importieren' => _importiere(argumente),
      _ => throw StateError('Kein Werkzeug dieser Attrappe: $name'),
    };
    return (
      text: verfaelscht?.call(aufruf, text) ?? text,
      fehlgeschlagen: fehlgeschlagen,
    );
  }

  /// `core_courseformat_get_state`; Form wie in `test/kurs_test.dart` von moocp.
  String _kurs() {
    File(p.join(wurzel, 'kurs-$kurs.json')).writeAsStringSync(
      jsonEncode({
        'course': {'id': '$kurs', 'sectionlist': abschnitte.keys.toList()},
        'section': [
          for (final MapEntry(key: id, value: eltern) in abschnitte.entries)
            {
              'id': '$id',
              'number': id - 100,
              'title': 'Abschnitt $id',
              'visible': true,
              if (eltern != 0) 'component': 'mod_subsection',
              if (eltern != 0) 'parentsectionid': '$eltern',
              'cmlist': [
                for (final e in aktivitaeten.entries)
                  if (e.value.abschnitt == id) '${e.key}',
              ],
            },
        ],
        'cm': [
          for (final MapEntry(key: cmid, value: a) in aktivitaeten.entries)
            {
              'id': '$cmid',
              'module': a.modul,
              'modname': 'übersetzt',
              'name': a.name,
              'visible': a.sichtbar,
              'sectionid': '${a.abschnitt}',
            },
        ],
      }),
    );
    return 'Kurs $kurs: …';
  }

  /// Legt die Aktivität ab wie `lib/moodle/formular_lesen.dart`.
  String lies(int cmid) {
    final a = aktivitaeten[cmid]!;
    final ordner = Directory(p.join(wurzel, 'cm-$cmid'));
    if (ordner.existsSync()) ordner.deleteSync(recursive: true);
    for (final wo in [ordner.path, p.join(ordner.path, '.stand')]) {
      Directory(p.join(wo, 'dateien')).createSync(recursive: true);
      for (final MapEntry(key: feld, value: html) in a.felder.entries) {
        File(p.join(wo, '$feld.html')).writeAsStringSync(html);
      }
      for (final MapEntry(key: name, value: inhalt) in a.dateien.entries) {
        File(p.join(wo, 'dateien', name)).writeAsStringSync(inhalt);
      }
      File(p.join(wo, 'einstellungen.json')).writeAsStringSync('{}');
    }
    File(p.join(ordner.path, '.stand', 'formular.html')).writeAsStringSync(
      '<form class="mform"><input type="hidden" name="modulename" '
      'value="${a.modul}"><input type="hidden" name="course" value="$kurs">'
      '</form>',
    );
    File(p.join(ordner.path, 'uebersicht.json')).writeAsStringSync(
      jsonEncode({
        'ziel': {'art': 'aktivitaet', 'id': cmid},
        'kurs': kurs,
        'name': a.name,
        'modul': a.modul,
        'nichtGelesen': a.nichtGelesen,
      }),
    );
    return 'Gelesen: ${a.name} (${a.modul}, cmid $cmid, Kurs $kurs)\n'
        'Ordner: ${ordner.path}\n';
  }

  // lib/mcp/bereiche/fragen.dart:50
  String _sammlungen() => sammlungen.isEmpty
      ? 'Keine Fragensammlung in diesem Kurs.'
      : [
          for (final MapEntry(key: cmid, value: s) in sammlungen.entries)
            '$cmid „${s.name}" (${s.geteilt ? 'geteilt' : 'eigene Fragensammlung eines Tests'})',
        ].join('\n');

  // lib/moodle/fragen/lesen.dart:124
  String _fragenLesen(Map<String, Object?> argumente) {
    final cmid = argumente['sammlung']! as int;
    final alle = argumente['alle'] == true;
    final kategorien = sammlungen[cmid]!.kategorien;
    final ordner = Directory(p.join(wurzel, 'fragen-$cmid'))
      ..createSync(recursive: true);
    final b = StringBuffer(
      'Sammlung cmid $cmid, Kategorien (id „Name" (Anzahl)):\n',
    );
    for (final MapEntry(key: id, value: k) in kategorien.entries) {
      b.writeln('  $id „${k.name}" (${k.fragen.length})');
    }
    for (final MapEntry(key: id, value: k) in kategorien.entries) {
      if (alle ? k.fragen.isEmpty : '$id' != argumente['kategorie']) continue;
      final datei = File(p.join(ordner.path, 'kategorie-$id.xml'));
      datei.writeAsStringSync(
        '<?xml version="1.0" encoding="UTF-8"?>\n<quiz>\n'
        '${[for (final f in k.fragen) '<!-- question: ${f.id}  -->\n  ${f.xml}\n'].join()}'
        '</quiz>\n',
      );
      b.writeln(
        '\nKategorie „${k.name}" (${k.fragen.length} Fragen) -> ${datei.path}',
      );
      for (final f in k.fragen) {
        b.writeln(
          '  ${f.id} [${f.typ}] „Name" (Sachnummer ${f.idnummer}), 1 P. -- Text',
        );
      }
    }
    b.writeln(
      '\nEine Frage bearbeiten: frage_lesen(sammlung, frage_id), dann aendern.',
    );
    return b.toString();
  }

  // lib/moodle/test/aufbau.dart:106
  String _test(int cmid) {
    final zeilen = plaetze[cmid] ?? const [];
    return [
      'Test cmid $cmid: ${zeilen.length} Plätze auf 1 Seite(n), Summe der Punkte '
          '${zeilen.length}, Beste Bewertung 10',
      'Zeilen: Seite · slotid · Typ · „Name" · Punkte · questionid',
      for (final (i, z) in zeilen.indexed) '  S.1 · ${70 + i} · $z',
      if (herkunft[cmid] case final h?) 'Herkunft: $h',
      'Fragen mischen: aus (Testabschnitt 5)',
      '',
    ].join('\n');
  }

  (String, bool) _aendern(List<String> ordner) {
    String kopf(int cmid) {
      final a = aktivitaeten[cmid]!;
      return '${{'page': 'Textseite', 'label': 'Textfeld', 'assign': 'Aufgabe'}[a.modul]} „${a.name}" (cmid $cmid)';
    }

    void speichere(int cmid) {
      final pfad = p.join(wurzel, 'cm-$cmid');
      final a = aktivitaeten[cmid]!;
      a.felder = {
        for (final f in a.felder.keys)
          f: File(p.join(pfad, '$f.html')).readAsStringSync(),
      };
      a.dateien = {
        for (final f in Directory(
          p.join(pfad, 'dateien'),
        ).listSync().whereType<File>())
          p.basename(f.path): f.readAsStringSync(),
      };
    }

    final cmids = [for (final o in ordner) int.parse(o.substring(3))];
    if (cmids.length == 1) {
      final cmid = cmids.single;
      // lib/moodle/ordner_aendern/ablauf.dart:160, schreiben.dart:329
      switch (stoerungen[cmid]) {
        case null:
          speichere(cmid);
          return (
            'Gespeichert: ${kopf(cmid)}. 9 von 9 Prüfungen gleich. verified: true',
            false,
          );
        case Stoerung.gescheitert:
          return ('Nicht gespeichert: ${kopf(cmid)}. Moodle lehnt ab.', true);
        case Stoerung.unklar:
          return ('Ausgang unklar: ${kopf(cmid)}. verified: false', true);
        case Stoerung.probeFaelltDurch:
          speichere(cmid);
          return (
            'Gespeichert: ${kopf(cmid)}. 8 von 9 Prüfungen gleich. verified: false',
            false,
          );
      }
    }
    // lib/moodle/ordner_aendern/mehrere.dart:415
    final status = List.filled(cmids.length, 'nicht versucht');
    String? abbruch;
    for (final (i, cmid) in cmids.indexed) {
      final stoerung = stoerungen[cmid];
      if (stoerung != Stoerung.gescheitert && stoerung != Stoerung.unklar) {
        speichere(cmid);
      }
      status[i] = switch (stoerung) {
        null => 'ausgeführt',
        Stoerung.unklar => 'unklar',
        _ => 'gescheitert',
      };
      if (stoerung != null) {
        abbruch =
            '${kopf(cmid)}: ${stoerung == Stoerung.unklar ? 'Ausgang unklar (verified: false).' : 'Moodle lehnt ab.'}';
        break;
      }
    }
    if (abbruch == null) {
      return (
        'Gespeichert: ${cmids.length} Seiten in Abschnitt „A", jede mit Rückleseprobe (verified: true).',
        false,
      );
    }
    return (
      [
        'ABGEBROCHEN nach ${status.where((s) => s == 'ausgeführt').length} von ${cmids.length} Seiten in Abschnitt „A".',
        [
          for (final (i, cmid) in cmids.indexed)
            'Aktion ${i + 1}: ${status[i]} – ${kopf(cmid)} speichern',
        ].join('\n'),
        abbruch,
      ].join('\n\n'),
      // moocp gibt den Abbruch als gewöhnlichen Text zurück.
      false,
    );
  }

  // lib/moodle/fragen_version.dart:145
  (String, bool) _importiere(Map<String, Object?> argumente) {
    final cmid = argumente['sammlung']! as int;
    final kategorie = sammlungen[cmid]!
        .kategorien[int.parse(argumente['kategorie']! as String)]!;
    final xml = File(p.join(wurzel, argumente['datei']! as String))
        .readAsStringSync();
    final neu = [
      for (final marke in const [
        'ELEKTRO_LOGIKAUFGABE',
        'ELEKTRO_STROMLAUFPLANAUFGABE',
      ])
        ...eigeneFragenAusXml(marke, xml),
    ];
    final status = List.filled(neu.length, 'nicht versucht');
    final texte = <String>[];
    var unklar = false, alleOk = true;
    for (final (i, f) in neu.indexed) {
      final alt = kategorie.fragen.singleWhere((x) => x.idnummer == f.idnummer);
      if (alt.id != f.frageId) throw StateError('Falsche Ausgangsversion.');
      final stoerung = stoerungen[f.idnummer];
      if (stoerung == null || stoerung == Stoerung.probeFaelltDurch) {
        final bisher = alt.id;
        alt
          ..id += 1000
          ..xml = f.frage.roh;
        for (final zeilen in plaetze.values) {
          for (final (i, z) in zeilen.indexed) {
            if (festeVersion.contains(z)) continue;
            zeilen[i] = z.replaceFirst(
              RegExp(' P\\. · $bisher(?!\\d)'),
              ' P. · ${alt.id}',
            );
          }
        }
      }
      final kopf = '„${f.name}" (Sachnummer ${f.idnummer})';
      if (stoerung == null) {
        status[i] = 'ausgeführt';
        texte.add('$kopf: Neue Version ${alt.id}, Rundlaufprobe bestanden.');
        continue;
      }
      alleOk = false;
      unklar = stoerung == Stoerung.unklar;
      status[i] = switch (stoerung) {
        Stoerung.gescheitert => 'gescheitert',
        Stoerung.unklar => 'unklar',
        Stoerung.probeFaelltDurch => 'ausgeführt',
      };
      texte.add(switch (stoerung) {
        Stoerung.gescheitert => '$kopf: Moodle lehnt ab.',
        Stoerung.unklar => '$kopf: Ausgang unklar.',
        // lib/moodle/fragen_version.dart:468
        Stoerung.probeFaelltDurch => [
          '$kopf: Rundlaufprobe NICHT bestanden. Zurückgelesene Version '
              '${alt.id} wurde weder gelöscht noch auf Entwurf gesetzt: Das '
              'Plugin bestätigt ihre Herkunft nicht direkt. Sie kann in Tests '
              'aktiv sein; die Lehrkraft prüft sie in der Fragenbank.',
          ...?probezeilen[f.idnummer],
        ].join('\n'),
      });
      final rest = neu.length - i - 1;
      if (rest > 0) {
        texte.add(
          'Abgebrochen: die übrigen $rest Frage(n) wurden nicht angefasst.',
        );
      }
      break;
    }
    final wo = 'Sammlung cmid $cmid, Kategorie „${kategorie.name}"';
    return (
      [
        if (alleOk)
          'Neue Version(en) eingespielt: $wo. verified: true'
        else if (unklar)
          'Ausgang unklar beim Einspielen neuer Version(en): $wo. verified: false'
        else
          'NICHT alles eingespielt: $wo. verified: false',
        if (neu.length > 1)
          for (final (i, f) in neu.indexed)
            'Aktion ${i + 1}: ${status[i]} – „${f.name}" (Sachnummer ${f.idnummer}) als neue Version einspielen',
        ...texte,
      ].join('\n'),
      false,
    );
  }
}
