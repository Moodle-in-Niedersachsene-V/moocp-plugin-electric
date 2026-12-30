// Die nächste Version einer Frage mit neu erzeugter Aufgabe: wann sie die
// gespeicherten Auswertungen der bisherigen annimmt (ADR 0031), für beide
// Aufgabenarten mit dem echten Erzeuger. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/stack/auswertung_text.dart';
import 'package:elektro/core/stack/block_verpackung.dart';
import 'package:elektro/core/stack/editorcode.dart';
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/features/engine/domain/naechste_version.dart';
import 'package:elektro/features/logik/data/frage_tausch.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart' as logik;
import 'package:elektro/features/logik/domain/abnahme.dart' as logik;
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/trockenlauf.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_frage_tausch.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart'
    as plan;
import 'package:elektro/features/stromlaufplan/domain/plan_abnahme.dart'
    as plan;
import 'package:elektro/features/stromlaufplan/domain/plan_trockenlauf.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/moodle_export.dart';

typedef Json = Map<String, Object?>;

/// Eine Abgabe mit den drei Antwortfeldern, wie der Editor sie schreibt.
typedef _Abgabe = ({String ans1, String ans2, String ans3});

/// Was der Test von einer Aufgabenart braucht.
abstract class _Art {
  String get beispiel;

  /// Änderungen, die es nur bei dieser Aufgabenart gibt.
  Map<String, void Function(Json)> get eigeneAenderungen;

  Future<void> lade();
  void freigeben();
  StackFrage erzeuge(Json aufgabe, [Fragenkennung? kennung]);
  Json normiert(Json aufgabe);
  StackFrageExport lies(String xml);
  String editorcode(Json aufgabe, Fragenkennung zahlen);
  FrageTausch tausche(StackFrageExport alt);
  List<String> trockenlauf(StackFrageExport alt);

  /// Die Listen, aus denen ein leerer Plan besteht.
  List<String> get planfelder;

  /// Ändert nur die Musterlösung, samt ihrem Verhalten.
  void aendereMuster(Json aufgabe);

  /// Die Musterlösung als Abgabe an die Frage [alt].
  _Abgabe gibAb(StackFrageExport alt);
  ({bool bestaetigt, int? punkte, int neuGerechnet}) nimmAb(
    String variablen,
    _Abgabe abgabe,
  );

  Json get aufgabe => normiert(
    jsonDecode(File('test/engine/beispiele/$beispiel.json').readAsStringSync())
        as Json,
  );
}

class _Logik extends _Art {
  late JsPruefkern _kern;
  late logik.StackFrageErzeuger _erzeuger;
  late logik.StackQuellen _quellen;

  @override
  String get beispiel => 'logik';

  @override
  List<String> get planfelder => ['bloecke'];

  @override
  Map<String, void Function(Json)> get eigeneAenderungen => {
    'Text eines Eingangs': (j) => _objekte(j, 'eingaenge')[0]['text'] = 'Los',
    'Anlaufschutz': (j) => _objekte(j, 'ausgaenge')[0]['anlaufschutz'] = false,
    'Lage eines Bausteins der Ausgangsstellung': (j) =>
        _objekte(j['ausgangsstellung']! as Json, 'bloecke')[0]['x'] = 5,
    'neue Gegenprobe': (j) => j['gegenproben'] = [
      {
        'name': 'leer',
        'schaltung': {'bloecke': <Object?>[]},
      },
    ],
  };

  @override
  FrageTausch tausche(StackFrageExport alt) =>
      tauscheLogikFrage(_erzeuger, alt);

  @override
  String editorcode(Json aufgabe, Fragenkennung zahlen) => logik.editorCode(
    _quellen,
    _lies(aufgabe),
    kennung: zahlen.kennung,
    schluessel: zahlen.schluessel,
  );

  @override
  void aendereMuster(Json aufgabe) => aufgabe['musterloesung'] = {
    'bloecke': [
      ..._objekte(aufgabe['musterloesung']! as Json, 'bloecke'),
      {
        'id': 'B090',
        'typ': 'NOT',
        'ein': ['I1'],
        'x': 5,
        'y': 5,
      },
    ],
  };

  @override
  Future<void> lade() async {
    _kern = await JsPruefkern.laden();
    _quellen = await logik.StackQuellen.ausWebOrdner();
    _erzeuger = logik.StackFrageErzeuger(_kern, _quellen);
  }

  @override
  void freigeben() => _kern.freigeben();

  Logikaufgabe _lies(Json j) =>
      Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

  @override
  StackFrage erzeuge(Json aufgabe, [Fragenkennung? kennung]) =>
      _erzeuger.erzeuge(_lies(aufgabe), fragenkennung: kennung);

  @override
  Json normiert(Json aufgabe) => _lies(aufgabe).alsJson();

  @override
  StackFrageExport lies(String xml) => logik.logikFragenAusStackXml(xml).single;

  @override
  List<String> trockenlauf(StackFrageExport alt) {
    final daten = logik.frageDatenAusFragenvariablen(alt.variablen);
    return trockenlaufFrage(
      _kern,
      daten.aufgabe,
      alt.tests,
      hoechst: daten.hoechst,
    );
  }

  @override
  _Abgabe gibAb(StackFrageExport alt) {
    final daten = logik.frageDatenAusFragenvariablen(alt.variablen);
    final loesung = daten.aufgabe.musterloesung!;
    final a = _kern.antwortliste(daten.aufgabe, loesung, abgabe: true);
    return (
      ans1: jsonEncode([a.bloecke, a.ausgaenge]),
      ans2: jsonEncode(loesung.alsJson()),
      ans3: _kern
          .auswertung(
            daten.aufgabe,
            loesung,
            kennung: daten.kennung,
            schluessel: daten.schluessel,
          )
          .auswertung,
    );
  }

  @override
  ({bool bestaetigt, int? punkte, int neuGerechnet}) nimmAb(
    String variablen,
    _Abgabe abgabe,
  ) {
    final a = logik.rechneAbnahmeNach(
      _kern,
      logik.frageDatenAusFragenvariablen(variablen),
      ans1: abgabe.ans1,
      ans2: abgabe.ans2,
      ans3: abgabe.ans3,
    ) as logik.AbnahmeGerechnet;
    return (
      bestaetigt: a.bestaetigt,
      punkte: a.auswertung?.punkte,
      neuGerechnet: a.bericht.punkte,
    );
  }
}

class _Plan extends _Art {
  late JsStromlaufplanPruefkern _kern;
  late plan.PlanStackFrageErzeuger _erzeuger;
  late plan.PlanStackQuellen _quellen;

  @override
  String get beispiel => 'stromlaufplan';

  @override
  List<String> get planfelder => ['bauteile', 'leitungen'];

  @override
  Map<String, void Function(Json)> get eigeneAenderungen => {
    'Stufe der Beschriftung': (j) =>
        (j['beschriftung']! as Json)['strompfade'] = 'von_hand',
    'Text eines Betriebsmittels': (j) =>
        _objekte(j, 'betriebsmittel')[0]['text'] = 'Halt',
    'weitere zulässige Art': (j) =>
        _objekte(j, 'betriebsmittel')[2]['auch_zulaessig'] = [
          'motorschutzschalter',
        ],
    'Anlaufschutz': (j) =>
        _objekte(j, 'betriebsmittel')[4].remove('anlaufschutz'),
    'Lage eines Bauteils der Vorgabe': (j) =>
        _objekte(j['ausgangsstellung']! as Json, 'bauteile')[0]['x'] = 60,
    'weniger Gegenproben': (j) =>
        (j['gegenproben']! as List<Object?>).removeLast(),
    'ein unbekanntes Feld': (j) => j['neu_x'] = 1,
    'ein unbekannter Schalter': (j) => (j['anzeige']! as Json)['neu_x'] = true,
  };

  @override
  void aendereMuster(Json aufgabe) =>
      _objekte(aufgabe['musterloesung']! as Json, 'bauteile')[4]['text'] =
          'neu';

  @override
  FrageTausch tausche(StackFrageExport alt) => tauschePlanFrage(_erzeuger, alt);

  @override
  String editorcode(Json aufgabe, Fragenkennung zahlen) => plan.planEditorCode(
    _quellen,
    _lies(aufgabe),
    kennung: zahlen.kennung,
    schluessel: zahlen.schluessel,
  );

  @override
  Future<void> lade() async {
    _kern = await JsStromlaufplanPruefkern.laden();
    _quellen = await plan.PlanStackQuellen.ausWebOrdner();
    _erzeuger = plan.PlanStackFrageErzeuger(_kern, _quellen);
  }

  @override
  void freigeben() => _kern.freigeben();

  Stromlaufplanaufgabe _lies(Json j) =>
      Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

  @override
  StackFrage erzeuge(Json aufgabe, [Fragenkennung? kennung]) =>
      _erzeuger.erzeuge(_lies(aufgabe), fragenkennung: kennung);

  @override
  Json normiert(Json aufgabe) => _lies(aufgabe).alsJson();

  @override
  StackFrageExport lies(String xml) => plan.planFragenAusStackXml(xml).single;

  @override
  List<String> trockenlauf(StackFrageExport alt) {
    final daten = plan.frageDatenAusFragenvariablen(alt.variablen);
    return planTrockenlaufFrage(
      _kern,
      daten.aufgabe,
      alt.tests,
      hoechst: daten.hoechst,
    );
  }

  @override
  _Abgabe gibAb(StackFrageExport alt) {
    final daten = plan.frageDatenAusFragenvariablen(alt.variablen);
    final loesung = daten.aufgabe.musterloesung!;
    return (
      ans1: jsonEncode(_kern.fingerabdruck(loesung)),
      ans2: jsonEncode(loesung.alsJson()),
      ans3: _kern
          .auswertung(
            daten.aufgabe,
            loesung,
            kennung: daten.kennung,
            schluessel: daten.schluessel,
          )
          .auswertung,
    );
  }

  @override
  ({bool bestaetigt, int? punkte, int neuGerechnet}) nimmAb(
    String variablen,
    _Abgabe abgabe,
  ) {
    final a = plan.rechneAbnahmeNach(
      _kern,
      plan.frageDatenAusFragenvariablen(variablen),
      ans1: abgabe.ans1,
      ans2: abgabe.ans2,
      ans3: abgabe.ans3,
    ) as plan.AbnahmeGerechnet;
    return (
      bestaetigt: a.bestaetigt,
      punkte: a.auswertung?.punkte,
      neuGerechnet: a.bericht.punkte,
    );
  }
}

List<Json> _objekte(Json j, String feld) =>
    (j[feld]! as List<Object?>).cast<Json>();

Json _kopie(Json j) => jsonDecode(jsonEncode(j)) as Json;

Json _anzeige(Json j) => j['anzeige']! as Json;

/// Die erste Anforderung mit Punkten.
Json _mitPunkten(Json j) =>
    _objekte(j, 'anforderungen').firstWhere((a) => (a['punkte']! as int) > 0);

final _ohneEinfluss = <String, void Function(Json)>{
  'nichts': (_) {},
  'Titel': (j) => j['titel'] = 'Neuer Titel',
  'Aufgabentext': (j) => j['aufgabentext'] = 'Neuer Text.',
  'Freigabe der Musterlösung': (j) =>
      _anzeige(j)['musterloesung'] = _anzeige(j)['musterloesung'] != true,
  'Speichern als Datei': (j) =>
      _anzeige(j)['export'] = _anzeige(j)['export'] != true,
  'Zwischenablage': (j) =>
      _anzeige(j)['zwischenablage'] = _anzeige(j)['zwischenablage'] != true,
  'Vollbild': (j) => _anzeige(j)['vollbild'] = true,
};

final _mitEinfluss = <String, void Function(Json)>{
  'Freigabe „Lösung prüfen“': (j) => _anzeige(j)['feedback'] = false,
  'Text einer Anforderung': (j) => _mitPunkten(j)['text'] = 'Anders gesagt.',
  'mehr Höchstpunkte': (j) =>
      _mitPunkten(j)['punkte'] = (_mitPunkten(j)['punkte']! as int) + 1,
  'Punkte verschoben, Summe gleich': (j) {
    final a = _objekte(
      j,
      'anforderungen',
    ).where((a) => (a['punkte']! as int) > 0).toList();
    a.first['punkte'] = (a.first['punkte']! as int) + 1;
    a.last['punkte'] = (a.last['punkte']! as int) - 1;
  },
  'Reihenfolge der Anforderungen': (j) =>
      j['anforderungen'] = _objekte(j, 'anforderungen').reversed.toList(),
  'Sperre der Vorgabe': (j) =>
      j['vorgabe_gesperrt'] = j['vorgabe_gesperrt'] != true,
};

void main() {
  for (final art in [_Logik(), _Plan()]) {
    group(art.beispiel, () {
      late String export;

      setUpAll(() async {
        await art.lade();
        export = moodleExport(art.erzeuge(art.aufgabe));
      });
      tearDownAll(art.freigeben);

      NaechsteVersion naechste(
        String xml,
        Json aufgabe, {
        List<EngineEintrag> liste = engineListe,
        Editorcode? editorcode,
        List<String> Function()? trockenlauf,
      }) {
        final alt = art.lies(xml);
        return erzeugeNaechsteVersion(
          alt: alt,
          aufgabe: art.normiert(aufgabe),
          erzeuge: (kennung) => art.erzeuge(aufgabe, kennung),
          editorcode: editorcode ?? art.editorcode,
          trockenlauf: trockenlauf ?? () => art.trockenlauf(alt),
          liste: liste,
        );
      }

      void bleibt(String xml, NaechsteVersion neu) {
        expect(neu.neueZahlenWeil, isNull);
        final abgabe = art.gibAb(art.lies(xml));
        final vorher = art.nimmAb(art.lies(xml).variablen, abgabe);
        expect(vorher.bestaetigt, isTrue);
        expect(vorher.punkte, neu.frage.punkte);
        expect(vorher.neuGerechnet, neu.frage.punkte);
        expect(art.nimmAb(neu.frage.variablen, abgabe), vorher);
      }

      void neueZahlen(String xml, NaechsteVersion neu, [String? grund]) {
        expect(neu.neueZahlenWeil, contains(grund ?? ''));
        expect(neu.neueZahlenWeil, isNotNull);
        final abgabe = art.gibAb(art.lies(export));
        expect(art.nimmAb(neu.frage.variablen, abgabe).bestaetigt, isFalse);
      }

      for (final MapEntry(key: name, value: aendere) in _ohneEinfluss.entries) {
        test('$name geändert: alte Auswertungen gelten weiter', () {
          final j = _kopie(art.aufgabe);
          aendere(j);
          bleibt(export, naechste(export, j));
        });
      }

      for (final MapEntry(key: name, value: aendere) in {
        ..._mitEinfluss,
        ...art.eigeneAenderungen,
      }.entries) {
        test('$name geändert: alte Auswertungen gelten nicht mehr', () {
          final j = _kopie(art.aufgabe);
          aendere(j);
          neueZahlen(export, naechste(export, j), 'Geändert ist');
        });
      }

      test('nur die Musterlösung geändert: alte Auswertungen gelten weiter, '
          'der Kern bewertet gleich', () {
        final j = _kopie(art.aufgabe);
        art.aendereMuster(j);
        final neu = naechste(export, j);
        bleibt(export, neu);
        expect(neu.frage.variablen, isNot(art.lies(export).variablen));
      });

      test('anderer Prüfkern in der Frage: neue Zahlen', () {
        neueZahlen(
          export,
          naechste(
            export,
            _kopie(art.aufgabe)..['titel'] = 'Neuer Titel',
            editorcode: (aufgabe, zahlen) =>
                art.editorcode(aufgabe, zahlen) +
                (aufgabe['titel'] == 'Neuer Titel' ? '\n;mehr();' : ''),
          ),
          'anderen Prüfkern',
        );
      });

      test(
        'Felder, die der Editor leer ergänzt, zählen nicht als geändert',
        () {
          final ohne = _kopie(art.aufgabe)..remove('ausgangsstellung');
          _anzeige(ohne).remove('feedback');
          for (final liste in ['eingaenge', 'ausgaenge']) {
            if (ohne[liste] == null) continue;
            for (final e in _objekte(ohne, liste)) {
              e.remove('text');
            }
          }
          final mit = _kopie(ohne)
            ..['ausgangsstellung'] = {
              for (final feld in art.planfelder) feld: <Object?>[],
            };
          _anzeige(mit)['feedback'] = false;
          for (final liste in ['eingaenge', 'ausgaenge']) {
            if (mit[liste] == null) continue;
            for (final e in _objekte(mit, liste)) {
              e['text'] = '';
            }
          }
          for (final (vorher, nachher) in [(ohne, mit), (mit, ohne)]) {
            final xml = moodleExport(art.erzeuge(vorher));
            bleibt(xml, naechste(xml, nachher));
          }
          // Ein leerer Text an anderer Stelle ist nicht dasselbe wie keiner.
          final leer = _kopie(ohne);
          _mitPunkten(leer)['text'] = '';
          neueZahlen(export, naechste(export, leer), 'anforderungen');
        },
      );

      group('Aufgabe in den Fragenvariablen und im Code des Editors', () {
        final zahlen = neuerEngineStand(null).fragenvariablen;
        const passtNicht = 'passt nicht zur Aufgabe in den Fragenvariablen';

        /// Punkte im Kommentar verschoben, die Summe bleibt.
        (String, Json) kommentarBearbeitet(String xml) {
          final j = _kopie(art.aufgabe);
          final meiste = _objekte(j, 'anforderungen').reduce(
            (a, b) => (b['punkte']! as int) > (a['punkte']! as int) ? b : a,
          );
          final andere = _objekte(
            j,
            'anforderungen',
          ).firstWhere((a) => a != meiste && (a['punkte']! as int) > 0);
          meiste['punkte'] = (meiste['punkte']! as int) - 1;
          andere['punkte'] = (andere['punkte']! as int) + 1;
          final alt = jsonEncode(art.aufgabe['anforderungen']);
          final ab = xml.indexOf('<questionvariables>');
          expect(xml.indexOf(alt, ab), isNonNegative);
          return (xml.replaceFirst(alt, jsonEncode(j['anforderungen']), ab), j);
        }

        String mitCode(String xml, String Function(String code) aendere) =>
            xml.replaceFirstMapped(
              RegExp(
                r'(\[\[jsxgraph[^\]]*input-ref-ans1[^\]]*\]\])([\s\S]*?)(\[\[/jsxgraph\]\])',
              ),
              (m) => '${m[1]}${aendere(m[2]!)}${m[3]}',
            );

        String aelter(String xml, String stand) =>
            xml.replaceFirst(zahlen, stand);
        final engine1 = EngineStand(1, 1).fragenvariablen;

        List<String> unbeschaedigte() => [
          export,
          aelter(export, engine1),
          export.replaceFirst('\n$zahlen', ''),
          aelter(mitCode(export, (c) => entpackterBlock(c)!), engine1),
        ];

        /// Wie nach dem Speichern im Frageformular.
        String beschaedigt(String xml) => mitCode(
          xml,
          (c) =>
              entpackterBlock(c)!
                  .replaceAll('&', '&amp;')
                  .replaceAll('>', '&gt;')
                  .replaceAll('\n', ' '),
        );

        test('der Kommentar ist in Moodle bearbeitet: neue Zahlen', () {
          for (final xml in unbeschaedigte()) {
            final (bearbeitet, j) = kommentarBearbeitet(xml);
            // Der Trockenlauf bemerkt es nur, wenn ein Testfall die Punkte trifft.
            neueZahlen(
              bearbeitet,
              naechste(bearbeitet, j, trockenlauf: () => const []),
              passtNicht,
            );
          }
        });

        test('der Code ist in Moodle bearbeitet: neue Zahlen', () {
          final xml = mitCode(
            export,
            (c) => verpackterBlock(
              entpackterBlock(c)!.replaceFirst("'use strict';", ''),
              Blockart.editor,
            ),
          );
          neueZahlen(xml, naechste(xml, art.aufgabe), passtNicht);
        });

        test('andere Zahlen im Code einer älteren Engine: neue', () {
          final xml = aelter(
            mitCode(
              export,
              (c) => entpackterBlock(c)!.replaceFirst(
                RegExp(r'var FRAGE_NR = \d+;'),
                'var FRAGE_NR = 5;',
              ),
            ),
            engine1,
          );
          neueZahlen(xml, naechste(xml, art.aufgabe), passtNicht);
        });

        test('unverpackter Code einer älteren Engine: Zahlen bleiben', () {
          final xml = aelter(
            mitCode(export, (c) => entpackterBlock(c)!),
            engine1,
          );
          bleibt(xml, naechste(xml, art.aufgabe));
        });

        test('Zeilentrenner im Text stören das Lesen des Codes nicht', () {
          final j = _kopie(art.aufgabe);
          _objekte(j, 'anforderungen')[0]['text'] = 'Eins\u2028Zwei\u2029Drei';
          final xml = aelter(moodleExport(art.erzeuge(j)), engine1);
          expect(naechste(xml, j).neueZahlenWeil, isNull);
          expect(
            art.tausche(art.lies(xml)),
            isA<FrageGetauscht>().having((g) => g.hinweise, '', isEmpty),
          );
        });

        test('beschädigter Code: neue Zahlen, auch bei älterer Engine', () {
          for (final xml in [
            mitCode(
              export,
              (c) => c.replaceFirst("var nutzlast = '", "var nutzlast = 'A"),
            ),
            mitCode(export, (c) => entpackterBlock(c)!),
            aelter(beschaedigt(export), engine1),
          ]) {
            neueZahlen(
              xml,
              naechste(xml, art.aufgabe),
              'Der Code des Editors ist beschädigt',
            );
          }
        });

        test('Austausch der Engine: nur, wenn beide zusammenpassen', () {
          for (final xml in unbeschaedigte()) {
            expect(
              art.tausche(art.lies(xml)),
              isA<FrageGetauscht>().having((g) => g.hinweise, '', isEmpty),
            );
            expect(
              art.tausche(art.lies(kommentarBearbeitet(xml).$1)),
              isA<FrageNichtTauschbar>().having(
                (g) => g.grund,
                'grund',
                contains(passtNicht),
              ),
            );
          }
        });

        test(
          'Austausch der Engine: Beschädigter Code wird ersetzt, der Bericht '
          'nennt ihn nicht verglichen',
          () {
            for (final xml in [
              aelter(beschaedigt(export), engine1),
              beschaedigt(export),
              beschaedigt(kommentarBearbeitet(export).$1),
            ]) {
              final g = art.tausche(art.lies(xml)) as FrageGetauscht;
              expect(g.hinweise.map((h) => h.satz), [
                contains('ist nicht geprüft'),
              ]);
            }
          },
        );
      });

      test('von der Zeile lk_muster zählt nur die Zuweisung selbst nicht', () {
        final zeile = RegExp(r'^lk_muster:.*;$', multiLine: true);
        expect(zeile.allMatches(export), hasLength(1));
        for (final zusatz in [
          ' lk_hoechst: 1;',
          ' lk_abnahme(a, b, c) := 1;',
        ]) {
          final xml = export.replaceFirstMapped(zeile, (m) => '${m[0]}$zusatz');
          neueZahlen(xml, naechste(xml, art.aufgabe), 'Die Fragenvariablen');
        }
      });

      test('ein Feld in Moodle, das diese Fassung nicht kennt, zählt', () {
        final xml = export.replaceFirst('{"titel":', '{"neu_x":1,"titel":');
        final j = art.aufgabe;
        neueZahlen(xml, naechste(xml, j), 'neu_x');
      });

      test('was in Moodle an der Wertung geändert wurde, zählt', () {
        String ersetzt(Pattern alt, String neu) {
          expect(export, contains(alt));
          return export.replaceFirst(alt, neu);
        }

        for (final (xml, grund) in [
          (
            ersetzt('<penalty>0.1000000<', '<penalty>0.3333333<'),
            'Der Abzug je weiterem Versuch',
          ),
          (
            ersetzt(RegExp('<defaultgrade>[^<]*<'), '<defaultgrade>99<'),
            'andere Punktzahl',
          ),
          (
            ersetzt('<truescore>1<', '<truescore>0.5<'),
            'Der Rückmeldebaum ist in Moodle geändert',
          ),
          (ersetzt('<decimals>.<', '<decimals>,<'), 'Dezimaltrennzeichen'),
          (
            ersetzt('<strictsyntax>1<', '<strictsyntax>0<'),
            'Die Eingabe ans1 ist in Moodle geändert',
          ),
          (
            ersetzt(RegExp(r'lk_hoechst: \d+;'), 'lk_hoechst: 99;'),
            'Die Fragenvariablen',
          ),
          (
            ersetzt(RegExp(r'lk_modul: \d+;'), 'lk_modul: 7;'),
            'Die Fragenvariablen',
          ),
        ]) {
          neueZahlen(xml, naechste(xml, art.aufgabe), grund);
        }
      });

      test('unlesbare Zahlen: neue', () {
        for (final (alt, neu) in [
          (RegExp(r'lk_kennung: \d+;'), 'lk_kennung: x;'),
          (RegExp(r'lk_schluessel: \d+;'), 'lk_schluessel: 0;'),
          (RegExp(r'lk_schluessel: \d+;\n'), ''),
          (RegExp(r'lk_engine: \d+;'), 'lk_engine: x;'),
        ]) {
          expect(export, contains(alt));
          final xml = export.replaceFirst(alt, neu);
          neueZahlen(
            xml,
            naechste(xml, art.aufgabe),
            'Die bisherige Frage ist nicht sicher lesbar',
          );
        }
      });

      group('andere Engine', () {
        final zahlen = neuerEngineStand(null).fragenvariablen;
        String mit(int engine) => export.replaceFirst(
          zahlen,
          EngineStand(engine, engine).fragenvariablen,
        );

        test('eine ältere, die gleich rechnet: Auswertungen gelten weiter', () {
          for (final xml in [mit(1), export.replaceFirst('\n$zahlen', '')]) {
            bleibt(xml, naechste(xml, art.aufgabe));
          }
        });

        test('eine ältere mit anderen Punkten eines Testfalls: neue', () {
          final xml = mit(1).replaceFirst(
            '<expectedscore>1.0000000<',
            '<expectedscore>0.0000000<',
          );
          neueZahlen(xml, naechste(xml, art.aufgabe), 'bekam bisher 0 von');
        });

        test('eine ältere mit unverträglichen Aufgabendaten: neue', () {
          final xml = mit(1);
          neueZahlen(
            xml,
            naechste(
              xml,
              art.aufgabe,
              liste: const [
                EngineEintrag(
                  nummer: 1,
                  aufgabendatenUnvertraeglich: false,
                  oeffnetLoesungenAb: 0,
                  neuLogik: '',
                ),
                EngineEintrag(
                  nummer: 2,
                  aufgabendatenUnvertraeglich: true,
                  oeffnetLoesungenAb: 0,
                  neuLogik: '',
                ),
              ],
            ),
            'passen nicht mehr zur neuen Engine',
          );
        });

        test('eine neuere: neue', () {
          final xml = mit(aktuelleEngine + 1);
          neueZahlen(xml, naechste(xml, art.aufgabe), 'neuere Engine');
        });
      });
    });
  }
}
