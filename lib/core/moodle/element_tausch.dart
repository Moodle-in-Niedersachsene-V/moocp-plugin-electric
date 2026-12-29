import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../engine/engine_liste.dart';
import '../engine/engine_stand.dart';
import '../json/json_lesen.dart';
import '../text/zitat.dart';
import 'druck_fassung.dart';
import 'element_datei.dart';
import 'element_rahmen.dart';
import 'element_regeln.dart';
import 'seiten_stelle.dart';

/// Die Editorfelder eines Ordners, wie moocp eine Aktivität ablegt: Name
/// (`page`, `introeditor` …) zu Quelltext, nach Namen geordnet.
Map<String, String> leseFelder(String ordner) {
  final verzeichnis = Directory(ordner);
  if (!verzeichnis.existsSync()) return const {};
  final dateien = [
    for (final f in verzeichnis.listSync().whereType<File>())
      if (p.extension(f.path).toLowerCase() == '.html') f,
  ]..sort((a, b) => a.path.compareTo(b.path));
  return {
    for (final f in dateien)
      p.basenameWithoutExtension(f.path): f.readAsStringSync(),
  };
}

/// Was der Austausch von einer Aufgabe wissen muss, gleich für beide
/// Aufgabenarten.
typedef ElementAngaben = ({
  String? titel,
  String? aufgabentext,
  bool herunterladen,
  bool vollbild,
});

/// Ein eigenes Element in einem gelesenen Ordner, wie es in Moodle steht.
final class GelesenesElement<A> {
  /// Name der Datei in `dateien/`.
  final String dateiname;

  /// Die Aufgabe; `null`, wenn sie nicht lesbar ist.
  final A? aufgabe;

  /// Ihr Titel, wenn sie einen hat.
  final String? titel;

  /// Die Zahlen der Engine; `null`, wenn sie nicht lesbar sind.
  final EngineStand? stand;

  /// Das Element gibt seinen Stand an den Abgabebaustein.
  final bool mitAbgabe;

  /// Der Rahmen trägt Herunterladen oder Vollbild: moocp schreibt eine
  /// geänderte Datei dahinter nur mit einer Codeausnahme.
  final bool mehrRechte;

  /// Warum das Plugin dieses Element nicht selbst tauschen kann, ein Satz;
  /// `null`, wenn es geht.
  final String? grund;

  const GelesenesElement({
    required this.dateiname,
    required this.aufgabe,
    required this.titel,
    required this.stand,
    required this.mitAbgabe,
    required this.mehrRechte,
    required this.grund,
  });
}

/// Ergebnis von [ElementTausch.tausche].
sealed class TauschErgebnis {
  const TauschErgebnis();
}

/// Das Element ist getauscht (oder ließe sich tauschen).
final class Getauscht extends TauschErgebnis {
  /// Die Zahlen der neuen Engine.
  final EngineStand stand;
  final List<TauschHinweis> hinweise;

  const Getauscht(this.stand, this.hinweise);
}

/// Das Element braucht die KI; am Ordner ist nichts geändert.
final class NichtGetauscht extends TauschErgebnis {
  final String grund;

  const NichtGetauscht(this.grund);
}

/// Tauscht die Engine der Elemente einer Aufgabenart [A] in einem Ordner, wie
/// moocp eine Aktivität ablegt (ADR 0031). Geschrieben werden nur `<feld>.html`
/// und `dateien/`, nie `.stand/`: Daran erkennt moocp, was sich geändert hat.
class ElementTausch<A> {
  /// Kennung des JSON-Blocks der Aufgabe; daran ist ein eigenes Element zu
  /// erkennen.
  final String blockId;

  /// Liest die Aufgabe aus der Element-Datei; wirft [FormatFehler].
  final A Function(String html) lies;

  final ElementAngaben Function(A aufgabe) angaben;

  /// Erzeugt das Element mit der Engine dieses Plugins; `json` ist der Block der
  /// Aufgabe aus Moodle und bleibt erhalten.
  final ElementDatei Function(
    A aufgabe, {
    required Object? json,
    required String stamm,
    required bool abgabe,
    required EngineStand engineStand,
  })
  erzeuge;

  final List<EngineEintrag> liste;

  const ElementTausch({
    required this.blockId,
    required this.lies,
    required this.angaben,
    required this.erzeuge,
    this.liste = engineListe,
  });

  /// Die eigenen Elemente in [ordner], nach Dateinamen geordnet. Eine Datei,
  /// auf die kein Feld verweist, fehlt: ein Rest früherer Fassungen.
  List<GelesenesElement<A>> finde(String ordner) {
    final dateien = Directory(p.join(ordner, 'dateien'));
    if (!dateien.existsSync()) return const [];
    final felder = leseFelder(ordner);
    final namen = [
      for (final f in dateien.listSync(followLinks: false).whereType<File>())
        if (RegExp(r'^\.html?$').hasMatch(p.extension(f.path).toLowerCase()))
          p.basename(f.path),
    ]..sort();
    return [
      for (final name in namen)
        if (_lies(ordner, name, felder) case final gelesen?) gelesen.element,
    ];
  }

  /// Ersetzt Datei, Rahmen und Papierfassung des Elements [dateiname] in
  /// [ordner]. Ohne [schreiben] sagt das Ergebnis nur, ob es ginge. Erst ist
  /// alles erkannt und erzeugt, dann wird geschrieben; scheitert das Schreiben
  /// ([FileSystemException]), steht der Ordner wieder wie vorher.
  TauschErgebnis tausche(
    String ordner,
    String dateiname, {
    required bool schreiben,
  }) {
    final gelesen = _lies(ordner, dateiname, leseFelder(ordner));
    if (gelesen == null) {
      return const NichtGetauscht(
        'Im Ordner bindet kein Feld eine Datei dieses Namens mit einer Aufgabe '
        'des Plugins ein.',
      );
    }
    final (:element, :stelle, :json) = gelesen;
    final grund = element.grund;
    if (grund != null) return NichtGetauscht(grund);
    final aufgabe = element.aufgabe as A;
    final stand = neuerEngineStand(element.stand, liste: liste);
    final ElementDatei neu;
    try {
      neu = erzeuge(
        aufgabe,
        json: json,
        stamm: p.basenameWithoutExtension(dateiname),
        abgabe: element.mitAbgabe,
        engineStand: stand,
      );
      stelle!.pruefeDateien(
        [neu.dateiname, ...neu.dateien.keys],
        [
          for (final f in Directory(p.join(ordner, 'dateien')).listSync())
            p.basename(f.path),
        ],
      );
    } on StelleUnklar catch (f) {
      return NichtGetauscht(f.grund);
    } on FormatFehler catch (f) {
      return NichtGetauscht(_nichtErzeugt(f.meldung));
    } on ElementFehler catch (f) {
      return NichtGetauscht(_nichtErzeugt(f.meldung));
    } on DruckFassungFehler catch (f) {
      return NichtGetauscht(_nichtErzeugt(f.meldung));
    }
    final (:html, :hinweise) = stelle.ersetze(
      neu,
      feldText: angaben(aufgabe).aufgabentext,
    );
    if (schreiben) {
      _schreibe({
        for (final MapEntry(key: name, value: inhalt) in {
          neu.dateiname: neu.html,
          ...neu.dateien,
        }.entries)
          p.join(ordner, 'dateien', name): inhalt,
        p.join(ordner, '${stelle.feld}.html'): html,
      });
    }
    return Getauscht(stand, hinweise);
  }

  /// `null`, wenn die Datei fehlt, keine Aufgabe dieser Art trägt oder kein Feld
  /// auf sie verweist. Ohne Grund am Element ist die Stelle bekannt.
  ({GelesenesElement<A> element, SeitenStelle? stelle, Object? json})? _lies(
    String ordner,
    String dateiname,
    Map<String, String> felder,
  ) {
    final datei = File(p.join(ordner, 'dateien', dateiname));
    if (!datei.existsSync()) return null;
    final bytes = datei.readAsBytesSync();
    final html = utf8.decode(bytes, allowMalformed: true);
    final block = jsonBlockInhalt(html, blockId);
    if (block == null || !verweistAuf(felder, dateiname)) return null;
    A? aufgabe;
    Object? json;
    ElementAngaben? a;
    EngineStand? stand;
    SeitenStelle? stelle;
    String? grund;
    // Getrennt gelesen: Der eine Teil sagt auch dann etwas, wenn der andere
    // nicht lesbar ist.
    try {
      stand = EngineStand.ausElement(html);
    } on FormatFehler catch (f) {
      grund = 'Die Nummer der Engine ist nicht lesbar: ${_zitiert(f.meldung)}';
    }
    try {
      aufgabe = lies(html);
      json = jsonDecodeOderFehler(block);
      a = angaben(aufgabe as A);
      if (!_istUtf8(bytes)) {
        throw const StelleUnklar('Die Datei des Elements ist beschädigt.');
      }
      if (p.extension(dateiname) != '.html') {
        throw const StelleUnklar(
          'Die Datei des Elements hat nicht die Endung „.html“.',
        );
      }
      stelle = SeitenStelle.suche(
        felder,
        dateiname,
        herunterladen: a.herunterladen,
        vollbild: a.vollbild,
      );
    } on FormatFehler catch (f) {
      grund ??= 'Die Aufgabe ist nicht lesbar: ${_zitiert(f.meldung)}';
    } on StelleUnklar catch (f) {
      grund ??= f.grund;
    }
    return (
      element: GelesenesElement(
        dateiname: dateiname,
        aufgabe: aufgabe,
        titel: a?.titel,
        stand: stand,
        mitAbgabe: gibtStandAb(html),
        mehrRechte: a != null && (a.herunterladen || a.vollbild),
        grund: grund,
      ),
      stelle: stelle,
      json: json,
    );
  }

  static String _nichtErzeugt(String meldung) =>
      'Mit der neuen Engine lässt sich das Element nicht erzeugen: '
      '${_zitiert(meldung)}';

  /// Eine Meldung kann Text aus der Aufgabe enthalten.
  static String _zitiert(String meldung) => zitat(meldung, hoechstens: 400);

  static bool _istUtf8(List<int> bytes) {
    try {
      utf8.decode(bytes);
      return true;
    } on FormatException {
      return false;
    }
  }

  static void _schreibe(Map<String, String> inhalte) {
    final vorher = {
      for (final pfad in inhalte.keys)
        pfad: File(pfad).existsSync() ? File(pfad).readAsBytesSync() : null,
    };
    try {
      for (final MapEntry(key: pfad, value: inhalt) in inhalte.entries) {
        File(pfad).writeAsStringSync(inhalt);
      }
    } on FileSystemException {
      for (final MapEntry(key: pfad, value: bytes) in vorher.entries) {
        final datei = File(pfad);
        if (bytes != null) {
          datei.writeAsBytesSync(bytes);
        } else if (datei.existsSync()) {
          datei.deleteSync();
        }
      }
      rethrow;
    }
  }
}
