import 'dart:convert';
import 'dart:io';

import '../../../core/js/js_engine.dart';
import '../../../core/stack/auswertung_kuerzung.dart';
import '../../../core/json/json_lesen.dart';
import '../domain/plan_bericht.dart';
import '../domain/plan_netzliste.dart';
import '../domain/plan_pruefkern.dart';
import '../domain/plan_zuordnung.dart';
import '../domain/stromlaufplan.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_klebstoff.dart';
import 'plan_quellen.dart';

/// Der Prüfkern des Stromlaufplans (`ausdruck.js`, `auswertung.js`,
/// `erkundung.js`, `plan-bibliothek.js`, `plan-sim.js`, `logo-sim.js`,
/// `plan-logo.js`, `plan-pruef.js`),
/// ausgeführt in einer eigenen [JsEngine].
///
/// Eine Instanz besitzt ihre Engine; wer sie anlegt, ruft [freigeben]. Die
/// Engine ist nicht für nebenläufigen Zugriff gedacht, die Aufrufe laufen
/// nacheinander.
class JsStromlaufplanPruefkern implements StromlaufplanPruefkern {
  final JsEngine _engine;

  JsStromlaufplanPruefkern._(this._engine);

  /// Lädt den Prüfkern aus [quellen]; ohne Angabe aus `web/` neben dem Programm
  /// ([PlanQuellen.ausWebOrdner]).
  ///
  /// Wirft [PlanPruefkernFehler], wenn der Ordner oder eine Datei fehlt oder
  /// der Kern sich nicht laden lässt.
  static Future<JsStromlaufplanPruefkern> laden({
    PlanQuellen? quellen,
    Directory? webOrdner,
  }) async {
    final q = quellen ?? await PlanQuellen.ausWebOrdner(webOrdner);
    final engine = JsEngine();
    try {
      for (final code in [
        ...q.kern,
        ...q.modell,
        auswertungKuerzung,
        planKlebstoff,
      ]) {
        final ergebnis = engine.auswerten(code);
        if (ergebnis.istFehler) {
          throw PlanPruefkernFehler(
            'Der Prüfkern lässt sich nicht laden: ${ergebnis.text}',
          );
        }
      }
      return JsStromlaufplanPruefkern._(engine);
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
  }

  // Die Suche läuft in einem Zug wie bei der Logikaufgabe: Die Zustandsgrenze
  // des Kerns (`PlanPruef.GRENZE`) bricht eine zu große Suche mit einem
  // ungültigen Bericht ab. Wer nicht einfrieren darf, nimmt [bewerteBegrenzt].
  @override
  List<PlanBericht> bewerte(
    Stromlaufplanaufgabe aufgabe,
    List<Stromlaufplan> plaene,
  ) {
    final antwort = _rufe('bewerte', [
      aufgabe.alsJson(),
      [for (final p in plaene) p.alsJson()],
    ]);
    _wirfFehlerDesKerns(antwort);
    if (antwort is! List) {
      throw const PlanPruefkernFehler('Der Prüfkern lieferte keine Berichte.');
    }
    return [
      for (final (i, b) in antwort.indexed)
        _alsAntwort(() => PlanBericht.ausJson(JsonObjekt.von(b, 'Bericht $i'))),
    ];
  }

  @override
  List<PlanBericht?> bewerteBegrenzt(
    Stromlaufplanaufgabe aufgabe,
    List<Stromlaufplan> plaene, {
    required int hoechstZustaende,
  }) {
    final antwort = _rufe('bewerteBegrenzt', [
      aufgabe.alsJson(),
      [for (final p in plaene) p.alsJson()],
      hoechstZustaende,
    ]);
    _wirfFehlerDesKerns(antwort);
    if (antwort is! List) {
      throw const PlanPruefkernFehler('Der Prüfkern lieferte keine Berichte.');
    }
    return [
      for (final (i, b) in antwort.indexed)
        if (b == null)
          null
        else
          _alsAntwort(
            () => PlanBericht.ausJson(JsonObjekt.von(b, 'Bericht $i')),
          ),
    ];
  }

  @override
  List<PlanOhneHauptsymbol> teilloesungsplaene(Stromlaufplanaufgabe aufgabe) {
    final antwort = _rufe('teilloesungen', [aufgabe.alsJson()]);
    if (antwort is! List) {
      throw const PlanPruefkernFehler(
        'Der Prüfkern lieferte keine Teillösungen.',
      );
    }
    return [
      for (final (i, t) in antwort.indexed)
        _alsAntwort(() {
          final j = JsonObjekt.von(t, 'Teillösung $i');
          return PlanOhneHauptsymbol(
            kennzeichen: j.text('kennzeichen'),
            art: j.text('art'),
            bauteile: j.texte('bauteile'),
            ohneInneres: j.wahrheitswertOderNull('ohneInneres') ?? false,
            plan:
                j.objektOderNull('schaltung', Stromlaufplan.ausJson) ??
                (throw const FormatFehler('Die Teillösung hat keinen Plan.')),
          );
        }),
    ];
  }

  @override
  List<String> schaltungsfehler(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung,
  ) => _texte(
    _rufe('schaltungsfehler', [aufgabe.alsJson(), schaltung.alsJson()]),
  );

  @override
  String? editorLadefehler(Stromlaufplan schaltung) {
    final antwort = _rufe('editorLadefehler', [schaltung.alsJson()]);
    return antwort is String ? antwort : null;
  }

  @override
  List<String> aufgabeFehler(Stromlaufplanaufgabe aufgabe) =>
      _texte(_rufe('aufgabeFehler', [aufgabe.alsJson()]));

  @override
  List<String> offeneEntscheidungen(Stromlaufplanaufgabe aufgabe) =>
      _texte(_rufe('offeneEntscheidungen', [aufgabe.alsJson()]));

  @override
  List<String> zeitmutationen(Stromlaufplanaufgabe aufgabe) =>
      _texte(_rufe('zeitmutationen', [aufgabe.alsJson()]));

  @override
  ({int belegt, int hoechstens}) quellenZahl(Stromlaufplanaufgabe aufgabe) {
    final antwort = _rufe('quellenZahl', [aufgabe.alsJson()]);
    if (antwort case {'belegt': final int belegt, 'hoechstens': final int h}) {
      return (belegt: belegt, hoechstens: h);
    }
    throw const PlanPruefkernFehler('Der Prüfkern lieferte keine Quellenzahl.');
  }

  @override
  String? vorgabeUnterschiede(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung,
  ) {
    final antwort = _rufe('vorgabeUnterschiede', [
      aufgabe.alsJson(),
      schaltung.alsJson(),
    ]);
    _wirfFehlerDesKerns(antwort);
    return antwort is String ? antwort : null;
  }

  @override
  Set<String> steigende(Stromlaufplanaufgabe aufgabe, String ausdruck) =>
      _texte(_rufe('steigende', [aufgabe.alsJson(), ausdruck])).toSet();

  @override
  PlanFormregeln formverstoesse(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung,
  ) {
    final antwort = _rufe('formverstoesse', [
      aufgabe.alsJson(),
      schaltung.alsJson(),
    ]);
    _wirfFehlerDesKerns(antwort);
    return _alsAntwort(
      () => PlanFormregeln.ausJson(JsonObjekt.von(antwort, 'Formregeln')),
    );
  }

  @override
  List<int> fingerabdruck(Stromlaufplan schaltung) {
    final antwort = _rufe('fingerabdruck', [schaltung.alsJson()]);
    _wirfFehlerDesKerns(antwort);
    if (antwort is! List || antwort.any((z) => z is! int)) {
      throw const PlanPruefkernFehler(
        'Der Prüfkern lieferte keinen Fingerabdruck.',
      );
    }
    return List.unmodifiable(antwort.cast<int>());
  }

  @override
  ({String antwort, String auswertung}) auswertung(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung, {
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
      throw const PlanPruefkernFehler(
        'Der Prüfkern lieferte keine Auswertung.',
      );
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
      throw const PlanPruefkernFehler(
        'Der Prüfkern lieferte keine Auswertung.',
      );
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
      throw const PlanPruefkernFehler(
        'Der Prüfkern lieferte kein Kennzeichen.',
      );
    }
    return z;
  }

  @override
  PlanNetze netzliste(Stromlaufplan schaltung) {
    final antwort = _rufe('netzliste', [schaltung.alsJson()]);
    _wirfFehlerDesKerns(antwort);
    return _alsAntwort(() {
      final j = JsonObjekt.von(antwort, 'Netze');
      return PlanNetze(
        anzahl: j.ganzzahl('anzahl'),
        fehler: j.hat('fehler') ? j.texte('fehler') : const [],
        anschluss: _netzNummern(j, 'anschluss'),
        leitung: _netzNummern(j, 'leitung'),
        schiene: _netzNummern(j, 'schiene'),
        innenleben: _texteNachKennung(j, 'innenleben'),
        leiter: List.unmodifiable([
          for (final l in (antwort as Map)['leiter'] as List)
            List<String>.unmodifiable((l as List).cast<String>()),
        ]),
      );
    });
  }

  @override
  List<PlanZuordnung> zuordnung(Stromlaufplan schaltung) {
    final antwort = _rufe('zuordnung', [schaltung.alsJson()]);
    if (antwort case {'gueltig': false, 'fehler': final List<Object?> fehler}) {
      // Die Sätze des Kerns zitieren den Plan; sie bleiben drinnen.
      throw FormatFehler(
        'Der Plan lässt sich nicht lesen (${fehler.length} Fehler).',
      );
    }
    final symbole = planSymbole(schaltung);
    return _alsAntwort(
      () => JsonObjekt.von(antwort, 'Zuordnung').objekte(
        'bauteile',
        (j) => PlanZuordnung.ausJson(
          j,
          kennung: symbole[j.text('kennung')]?.kennung ?? '?',
        ),
        pflicht: true,
      ),
    );
  }

  @override
  PlanVerhaltensvergleich vergleiche(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan alt,
    Stromlaufplan neu,
  ) {
    final antwort = _rufe('vergleiche', [
      aufgabe.alsJson(),
      alt.alsJson(),
      neu.alsJson(),
    ]);
    _wirfFehlerDesKerns(antwort);
    return _alsAntwort(() {
      final j = JsonObjekt.von(antwort, 'Vergleich');
      switch (j.text('ergebnis')) {
        case 'gleich':
          return const PlanVerhaltenGleich();
        case 'unbestimmt':
          return PlanVerhaltenUnbestimmt(j.text('grund'));
        case 'verschieden':
          return PlanVerhaltenVerschieden(
            folge: j.texte('folge'),
            alt: j.text('alt'),
            neu: j.text('neu'),
            unterschiede: j.texte('unterschiede'),
            quellen: j.objekte('quellen', PlanQuelle.ausJson),
            start: j.ganzzahlen('start'),
            ablauf: [
              for (final paar in j.ganzzahlPaare('ablauf'))
                PlanSchritt(paar.$1, paar.$2),
            ],
          );
        default:
          throw const FormatFehler(
            'Der Vergleich hat ein unbekanntes Ergebnis.',
          );
      }
    });
  }

  static Map<String, int> _netzNummern(JsonObjekt j, String schluessel) {
    final roh = j.objektOderNull(schluessel, (o) => o.ohne(const {}));
    return Map.unmodifiable({
      for (final e in (roh ?? const <String, Object?>{}).entries)
        e.key: e.value is int
            ? e.value as int
            : throw FormatFehler('$schluessel.${e.key} muss eine Zahl sein.'),
    });
  }

  static Map<String, String> _texteNachKennung(
    JsonObjekt j,
    String schluessel,
  ) {
    final roh = j.objektOderNull(schluessel, (o) => o.ohne(const {}));
    return Map.unmodifiable({
      for (final e in (roh ?? const <String, Object?>{}).entries)
        e.key: e.value is String
            ? e.value as String
            : throw FormatFehler('$schluessel.${e.key} muss ein Text sein.'),
    });
  }

  /// Der Kern meldet erwartbare Fehler (eine Aufgabe oder ein Plan, die sich
  /// nicht lesen lassen) als `{fehler: text}`; sie gehören in die Meldung an die
  /// Lehrkraft, nicht in eine Panne des Kerns. Ein Feld `fehler` mit einer Liste
  /// gehört zum Ergebnis.
  static void _wirfFehlerDesKerns(Object? antwort) {
    if (antwort is Map && antwort['fehler'] is String) {
      throw FormatFehler(antwort['fehler'] as String);
    }
  }

  @override
  void freigeben() => _engine.freigeben();

  Object? _rufe(String funktion, List<Object?> argumente) {
    // Die Argumente gehen als JSON-Text durch einen JS-Zeichenkettenliteral
    // hinein: jsonEncode eines Textes ist ein gültiges Literal.
    final literal = jsonEncode(jsonEncode(argumente));
    final ergebnis = _engine.auswerten(
      'JSON.stringify(ElektroPlanKern.$funktion(...JSON.parse($literal)))'
      ' ?? "null"',
    );
    if (ergebnis.istFehler) {
      throw PlanPruefkernFehler(
        'Der Prüfkern ist gescheitert: ${ergebnis.text}',
      );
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
    } on FormatFehler catch (e) {
      throw PlanPruefkernFehler(
        'Der Prüfkern lieferte etwas Unerwartetes: ${e.meldung}',
      );
    }
  }
}
