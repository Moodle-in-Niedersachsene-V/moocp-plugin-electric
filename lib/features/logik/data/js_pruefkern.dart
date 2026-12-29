import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/js/js_engine.dart';
import '../../../core/web/gemeinsame_quellen.dart';
import '../domain/ausdruck.dart';
import '../domain/bericht.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import '../domain/pruefkern.dart';
import '../domain/schaltung.dart';
import '../domain/teilloesung.dart';
import 'kern_klebstoff.dart';
import 'stack_quellen.dart' show kalenderDatei, zeitPruefDateien;
import 'web_ordner.dart';

/// Der Prüfkern des Baukastens (`ausdruck.js`, `auswertung.js`, `logo-sim.js`, `logo-pruef.js`, `logo-teil.js` und für
/// Aufgaben mit Zeit `kalender.js`, `logo-zeit.js`, `erkundung.js`, `zeitablauf.js`, `logo-zeitpruef.js`), ausgeführt
/// in einer eigenen [JsEngine].
///
/// Eine Instanz besitzt ihre Engine; wer sie anlegt, ruft [freigeben]. Die
/// Engine ist nicht für nebenläufigen Zugriff gedacht, die Aufrufe laufen
/// nacheinander.
class JsPruefkern implements Pruefkern {
  final JsEngine _engine;

  JsPruefkern._(this._engine);

  /// Lädt den Prüfkern aus `web/logik/kern/` im Ordner [webOrdner]; ohne Angabe
  /// wird der Ordner neben dem Programm gesucht ([findeWebOrdner]).
  ///
  /// Wirft [PruefkernFehler], wenn der Ordner oder eine Datei fehlt oder der
  /// Kern sich nicht laden lässt.
  static Future<JsPruefkern> laden({Directory? webOrdner}) async {
    final web = webOrdner ?? await findeWebOrdner();
    final engine = JsEngine();
    try {
      // Erst lesen, dann auswerten: Fehlt der ganze Ordner, nennt die Meldung
      // die Datei des Prüfkerns und nicht die gemeinsame.
      String kernDatei(String datei) =>
          _dateiLesen(p.join(web.path, 'logik', 'kern', datei));
      String gemeinsameDatei(String datei) =>
          _dateiLesen(p.normalize(p.join(web.path, datei)));
      final sim = kernDatei('logo-sim.js');
      final pruefung = [kernDatei('logo-pruef.js'), kernDatei('logo-teil.js')];
      final gemeinsam = [
        for (final datei in gemeinsameKernDateien) gemeinsameDatei(datei),
      ];
      final zeit = [gemeinsameDatei(kalenderDatei), kernDatei('logo-zeit.js')];
      final zeitPruefung = [
        for (final datei in zeitPruefDateien) gemeinsameDatei(datei),
        kernDatei('logo-zeitpruef.js'),
      ];
      for (final code in [
        ...gemeinsam,
        sim,
        ...zeit,
        ...pruefung,
        ...zeitPruefung,
      ]) {
        _auswerten(engine, code);
      }
      _auswerten(engine, kernKlebstoff);
      return JsPruefkern._(engine);
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
  }

  @override
  List<Bericht> bewerte(
    Logikaufgabe aufgabe,
    List<Schaltung> schaltungen, {
    bool abgabe = false,
  }) {
    final antwort = _rufe('bewerte', [
      aufgabe.alsJson(),
      [for (final s in schaltungen) s.alsJson()],
      abgabe,
    ]);
    if (antwort is! List) {
      throw const PruefkernFehler('Der Prüfkern lieferte keine Berichte.');
    }
    return [
      for (final (i, b) in antwort.indexed)
        _alsAntwort(() => Bericht.ausJson(JsonObjekt.von(b, 'Bericht $i'))),
    ];
  }

  @override
  List<String> zeitMeldungen(Logikaufgabe aufgabe) =>
      _texte(_rufe('zeitMeldungen', [aufgabe.alsJson()]));

  @override
  List<String> uebersetzungsfehler(Logikaufgabe aufgabe, Schaltung schaltung) =>
      _texte(
        _rufe('uebersetzungsfehler', [aufgabe.alsJson(), schaltung.alsJson()]),
      );

  @override
  List<String> rueckfuehrungsfehler(Map<String, Object?> schaltung) =>
      _texte(_rufe('rueckfuehrungsfehler', [schaltung]));

  @override
  String? aufgabeFehler(Logikaufgabe aufgabe) {
    final antwort = _rufe('aufgabeFehler', [aufgabe.alsJson()]);
    return antwort is String ? antwort : null;
  }

  @override
  Set<int> steigendeAusgaenge(Logikaufgabe aufgabe, String ausdruck) {
    final antwort = _rufe('steigendeAusgaenge', [aufgabe.alsJson(), ausdruck]);
    return {
      if (antwort is List)
        for (final k in antwort)
          if (k is int) k,
    };
  }

  @override
  Ausdruck ausdruck(Logikaufgabe aufgabe, String ausdruck) {
    final antwort = _rufe('ausdrucksbaum', [aufgabe.alsJson(), ausdruck]);
    _wirfFehlerDesKerns(antwort);
    return _alsAntwort(
      () => Ausdruck.ausJson(
        JsonObjekt.von((antwort as Map)['baum'], 'Ausdrucksbaum'),
      ),
    );
  }

  @override
  Antwortliste antwortliste(
    Logikaufgabe aufgabe,
    Schaltung schaltung, {
    bool abgabe = false,
  }) {
    final antwort = _rufe('antwortliste', [
      aufgabe.alsJson(),
      schaltung.alsJson(),
      abgabe,
    ]);
    _wirfFehlerDesKerns(antwort);
    final liste = (antwort as Map)['liste'];
    if (liste is! List || liste.length != 2) {
      throw const PruefkernFehler('Der Prüfkern lieferte keine Antwortliste.');
    }
    return Antwortliste(
      [
        for (final baustein in liste[0] as List)
          [for (final q in baustein as List) q as int],
      ],
      [for (final a in liste[1] as List) a as int],
    );
  }

  @override
  ({String antwort, String auswertung}) auswertung(
    Logikaufgabe aufgabe,
    Schaltung schaltung, {
    required int kennung,
    required int schluessel,
  }) {
    final antwort = _rufe('auswertung', [
      aufgabe.alsJson(),
      schaltung.alsJson(),
      kennung,
      schluessel,
    ]);
    _wirfFehlerDesKerns(antwort);
    if (antwort is! Map ||
        antwort['antwort'] is! String ||
        antwort['auswertung'] is! String) {
      throw const PruefkernFehler('Der Prüfkern lieferte keine Auswertung.');
    }
    return (
      antwort: antwort['antwort'] as String,
      auswertung: antwort['auswertung'] as String,
    );
  }

  @override
  String kuerzeAuswertung(
    String auswertung,
    String antwort, {
    required int kennung,
    required int schluessel,
    required int maxBytes,
  }) {
    final ergebnis = _rufe('kuerzeAuswertung', [
      auswertung,
      antwort,
      kennung,
      schluessel,
      maxBytes,
    ]);
    _wirfFehlerDesKerns(ergebnis);
    if (ergebnis is! Map || ergebnis['auswertung'] is! String) {
      throw const PruefkernFehler('Der Prüfkern lieferte keine Auswertung.');
    }
    return ergebnis['auswertung'] as String;
  }

  @override
  int kennzeichen({
    required int schluessel,
    required int kennung,
    required List<int> zahlen,
    required int punkte,
    required String text,
  }) {
    final z = _rufe('kennzeichen', [schluessel, kennung, zahlen, punkte, text]);
    if (z is! int) {
      throw const PruefkernFehler('Der Prüfkern lieferte kein Kennzeichen.');
    }
    return z;
  }

  @override
  Verhaltensvergleich vergleiche(
    Logikaufgabe aufgabe,
    Schaltung alt,
    Schaltung neu,
  ) {
    final antwort = _rufe('vergleiche', [
      aufgabe.alsJson(),
      alt.alsJson(),
      neu.alsJson(),
    ]);
    if (antwort is! Map) {
      throw const PruefkernFehler('Der Prüfkern lieferte keinen Vergleich.');
    }
    if (antwort['unbestimmt'] is String) {
      return VerhaltenUnbestimmt(antwort['unbestimmt'] as String);
    }
    if (antwort['gleich'] == true) return const VerhaltenGleich();
    final folge = antwort['folge'];
    if (antwort['gleich'] != false ||
        folge is! List ||
        antwort['alt'] is! String ||
        antwort['neu'] is! String) {
      throw const PruefkernFehler('Der Prüfkern lieferte keinen Vergleich.');
    }
    return VerhaltenVerschieden(
      [for (final f in folge) '$f'],
      alt: antwort['alt'] as String,
      neu: antwort['neu'] as String,
    );
  }

  @override
  List<Teilloesung> teilloesungen(Logikaufgabe aufgabe) {
    final antwort = _rufe('teilloesungen', [aufgabe.alsJson()]);
    _wirfFehlerDesKerns(antwort);
    if (antwort is! List) {
      throw const PruefkernFehler('Der Prüfkern lieferte keine Teillösungen.');
    }
    return [
      for (final (i, t) in antwort.indexed)
        _alsAntwort(
          () => Teilloesung.ausJson(JsonObjekt.von(t, 'Teillösung $i')),
        ),
    ];
  }

  /// Der Kern meldet erwartbare Fehler (ungültiger Ausdruck, ungültige
  /// Schaltung) als `{fehler: text}`; sie gehören in die Meldung an die
  /// Lehrkraft, nicht in eine Panne des Kerns.
  static void _wirfFehlerDesKerns(Object? antwort) {
    if (antwort is Map && antwort['fehler'] is String) {
      throw LogikFormatFehler(antwort['fehler'] as String);
    }
  }

  @override
  void freigeben() => _engine.freigeben();

  Object? _rufe(String funktion, List<Object?> argumente) {
    // Die Argumente gehen als JSON-Text durch einen JS-Zeichenkettenliteral
    // hinein: jsonEncode eines Textes ist ein gültiges Literal.
    final literal = jsonEncode(jsonEncode(argumente));
    final ergebnis = _engine.auswerten(
      'JSON.stringify(ElektroKern.$funktion(...JSON.parse($literal)))'
      ' ?? "null"',
    );
    if (ergebnis.istFehler) {
      throw PruefkernFehler('Der Prüfkern ist gescheitert: ${ergebnis.text}');
    }
    return jsonDecode(ergebnis.text);
  }

  static List<String> _texte(Object? antwort) => [
    if (antwort is List)
      for (final t in antwort) '$t',
  ];

  static T _alsAntwort<T>(T Function() lesen) {
    try {
      return lesen();
    } on LogikFormatFehler catch (e) {
      throw PruefkernFehler(
        'Der Prüfkern lieferte etwas Unerwartetes: ${e.meldung}',
      );
    }
  }

  static String _dateiLesen(String pfad) {
    try {
      return File(pfad).readAsStringSync();
    } on FileSystemException catch (e) {
      throw PruefkernFehler(
        'Die Datei des Prüfkerns lässt sich nicht lesen: $pfad (${e.message}).',
      );
    }
  }

  static void _auswerten(JsEngine engine, String code) {
    final ergebnis = engine.auswerten(code);
    if (ergebnis.istFehler) {
      throw PruefkernFehler(
        'Der Prüfkern lässt sich nicht laden: ${ergebnis.text}',
      );
    }
  }
}
