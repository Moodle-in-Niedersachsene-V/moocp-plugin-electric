import 'dart:convert';

import '../json/json_lesen.dart';
import '../moodle/element_rahmen.dart';
import 'engine_liste.dart';

/// Kennung des Blocks mit den beiden Zahlen in der Element-Datei.
const _blockId = 'elektro-engine';

/// Was die Lehrkraft wissen muss, bevor die Engine einer Aufgabe getauscht
/// wird, die vorhandene Abgaben nicht mehr öffnet.
const warnungAbgaben =
    'Vorhandene Abgaben lassen sich danach eventuell nicht mehr öffnen, besser '
    'erst nach Kursende aktualisieren.';

/// Die zwei Zahlen, die eine Aufgabe in Moodle neben sich trägt (ADR 0031): in
/// der Frage als Zeilen der Fragenvariablen, im Element als eigener JSON-Block.
/// Sie gehören nicht zum JSON der Aufgabe.
final class EngineStand {
  /// Die Engine der Aufgabe.
  final int engine;

  /// „Abgaben ab“: die älteste Engine, aus der noch Abgaben stammen können.
  final int abgabenAb;

  const EngineStand(this.engine, this.abgabenAb);

  /// Der Stand einer Aufgabe ohne Zahlen.
  static const ohneNummer = EngineStand(0, 0);

  /// Liest die Zeilen `lk_engine: n;` und `lk_abgaben_ab: n;` aus den
  /// Fragenvariablen; eine fehlende zählt 0. Wirft [FormatFehler], wenn eine
  /// Zeile mehrfach vorkommt oder keine ganze Zahl ≥ 0 trägt.
  factory EngineStand.ausFragenvariablen(String variablen) {
    int zeile(String name) {
      final treffer = RegExp(
        '^lk_$name[ \\t]*:(.*)\$',
        multiLine: true,
      ).allMatches(variablen).toList();
      if (treffer.isEmpty) return 0;
      if (treffer.length > 1) {
        throw FormatFehler(
          'Die Fragenvariablen enthalten „lk_$name“ mehrfach.',
        );
      }
      final text = treffer.single[1]!.trim();
      final wert = text.endsWith(';')
          ? int.tryParse(text.substring(0, text.length - 1).trim())
          : null;
      return _zahl(wert, 'lk_$name in den Fragenvariablen', text);
    }

    return EngineStand(zeile('engine'), zeile('abgaben_ab'));
  }

  /// Liest den Block der Element-Datei; fehlt er oder eine seiner Angaben,
  /// zählt sie 0. Wirft [FormatFehler], wenn er kein JSON-Objekt oder etwas
  /// anderes als ganze Zahlen ≥ 0 trägt.
  factory EngineStand.ausElement(String html) {
    final inhalt = jsonBlockInhalt(html, _blockId);
    if (inhalt == null) return ohneNummer;
    final Object? json;
    try {
      json = jsonDecode(inhalt);
    } on FormatException {
      throw const FormatFehler('Der Block „$_blockId“ ist kein gültiges JSON.');
    }
    if (json is! Map) {
      throw const FormatFehler('Der Block „$_blockId“ ist kein JSON-Objekt.');
    }
    final felder = json;
    int feld(String name) {
      if (!felder.containsKey(name)) return 0;
      final wert = felder[name];
      return _zahl(
        wert is int ? wert : null,
        '$name im Block „$_blockId“',
        '$wert',
      );
    }

    return EngineStand(feld('engine'), feld('abgaben_ab'));
  }

  static int _zahl(int? wert, String wo, String text) {
    if (wert == null || wert < 0) {
      throw FormatFehler('$wo ist keine ganze Zahl ab 0: „$text“.');
    }
    return wert;
  }

  /// Die Zeilen für das Ende der Fragenvariablen.
  String get fragenvariablen =>
      'lk_engine: $engine;\nlk_abgaben_ab: $abgabenAb;';

  /// Der Block für die Element-Datei.
  String get elementBlock =>
      jsonBlockElement(_blockId, {'engine': engine, 'abgaben_ab': abgabenAb});

  @override
  bool operator ==(Object other) =>
      other is EngineStand &&
      other.engine == engine &&
      other.abgabenAb == abgabenAb;

  @override
  int get hashCode => Object.hash(engine, abgabenAb);

  @override
  String toString() => 'EngineStand($engine, $abgabenAb)';
}

/// Der Stand einer neu erzeugten Aufgabe mit dem bisherigen Stand
/// [vorgaenger] (`null`, wenn es sie noch nicht gab), gleich beim Erzeugen und
/// beim Austausch der Engine: „Abgaben ab“ bleibt, solange die neueste Engine
/// aus [liste] Lösungen von dort öffnet; sonst beginnt es mit ihr neu.
EngineStand neuerEngineStand(
  EngineStand? vorgaenger, {
  List<EngineEintrag> liste = engineListe,
}) {
  final aktuell = liste.last.nummer;
  final bisher = vorgaenger?.abgabenAb;
  return EngineStand(
    aktuell,
    bisher != null && oeffnetLoesungenAus(bisher, liste: liste)
        ? bisher
        : aktuell,
  );
}

/// Der Stand des Vorgängers beim Erzeugen: Sind seine Zahlen nicht lesbar
/// ([lesen] wirft [FormatFehler]), gilt er als Aufgabe ohne Nummer. So bleibt
/// „Abgaben ab“ vorsichtig bei 0, und das Erzeugen scheitert nicht daran.
EngineStand vorgaengerStand(EngineStand Function() lesen) {
  try {
    return lesen();
  } on FormatFehler {
    return EngineStand.ohneNummer;
  }
}
