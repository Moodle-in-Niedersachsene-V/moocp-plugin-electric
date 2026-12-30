// Die Werkzeuge der Logikaufgaben über die Werkzeugschicht: Aufruf mit
// Argumenten, Antwort als Text. Ohne moocp (ein Zugang, der einen Ordner
// nennt), ohne Browser (eine Seite, die der Test nachspielt) und ohne Maxima.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/mcp/stack_frage_ablegen.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:elektro/features/logik/mcp/logik_werkzeuge.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/kern_zugriff.dart';

const _beispiele = 'test/logik/beispiele';
const _marke = 'Logikaufgabe (JSON):\n';

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Map<String, Object?> _aufgabe(String name) =>
    (jsonDecode(_lies(p.join(_beispiele, name, 'aufgabe.json'))) as Map)
        .cast<String, Object?>();

Map<String, Object?> _loesung(String beispiel, String name) => (jsonDecode(
  _lies(p.join(_beispiele, beispiel, 'loesungen', '$name.json')),
) as Map).cast<String, Object?>();

/// Die Aufgabe, wie das Plugin sie liest und schreibt: Felder, die es nicht
/// kennt (etwa `erwartet` in den Beispielen), fallen weg.
Map<String, Object?> _norm(Map<String, Object?> j) =>
    Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe')).alsJson();

/// Die Logikaufgabe aus der Antwort eines Werkzeugs.
Map<String, Object?> _ausAntwort(Antwort a) {
  expect(a.fehler, isFalse, reason: a.text);
  final text = a.text;
  final anfang = text.indexOf(_marke);
  expect(anfang, isNonNegative, reason: text);
  return (jsonDecode(text.substring(anfang + _marke.length)) as Map)
      .cast<String, Object?>();
}

class _Zugang implements AppZugang {
  _Zugang(this.pfad);

  final String pfad;

  @override
  Future<String> arbeitsunterordner() async => pfad;

  @override
  Future<Werkzeugantwort> werkzeug(
    String name,
    Map<String, Object?> argumente,
  ) => throw UnsupportedError('Kein Werkzeug von moocp erwartet: $name');
}

/// Spielt die Seite des Editors nach: holt den Entwurf, lässt die echte
/// `Entwurf`-Klasse aus `editor.js` den Stand daraus machen, meldet ihn und
/// sendet ihn bei „Fertig“. Der Entwurf lebt in der Engine als `__e`.
class _Seite implements BrowserOeffner {
  _Seite(this._engine);

  final JsEngine _engine;

  /// JavaScript, das mit dem Entwurf `e` arbeitet, bevor er exportiert wird
  /// (die Eingaben der Lehrkraft); `null`: „Abbrechen“.
  String? aenderung = '';

  /// Macht aus dem Stand, den die Seite bei „Fertig“ sendet, einen anderen: So
  /// baut die „Lehrkraft“ eine Musterlösung um, ohne dass der Test Bausteine in
  /// der Seite verschieben muss. `null`: der Stand bleibt, wie er ist.
  Map<String, Object?> Function(Map<String, Object?> stand)? standAendern;

  /// Die Lehrkraft drückt weder „Fertig“ noch „Abbrechen“: Die Seite bleibt
  /// offen und fragt, wie die echte, einmal in kurzer Zeit nach Änderungen der KI.
  bool offenLassen = false;

  /// Die Seite lädt nicht: Sie holt den Entwurf nicht und meldet nichts.
  bool hinhalten = false;

  /// Der Entwurf, den die Seite vom Plugin bekommen hat.
  Object? entwurf;
  Uri? adresse;
  int nummer = 0;
  var geoeffnet = Completer<void>();
  var beendet = Completer<void>();
  var _halt = false;
  var _letzteAenderung = 0;
  Future<void> _fragen = Future.value();

  Uri _api(String name) => adresse!.replace(
    pathSegments: [adresse!.pathSegments.first, 'api', name],
  );

  /// Hält die Statusabfrage an und wartet, bis ihre letzte Anfrage beantwortet
  /// ist. Nötig vor allem, was den Server beendet: Er bricht dabei offene
  /// Verbindungen ab.
  Future<void> halte() {
    _halt = true;
    return _fragen;
  }

  @override
  Future<void> oeffne(Uri adresse) async {
    // Jeder Aufruf ist eine neue Seite mit eigenem Stand.
    await halte();
    _halt = false;
    this.adresse = adresse;
    geoeffnet = Completer<void>();
    beendet = Completer<void>();
    nummer = 0;
    _letzteAenderung = 0;
    unawaited(_spiele());
  }

  String _js(String js) {
    final r = _engine.auswerten(
      '(function(){ var e = globalThis.__e; $js })()',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return r.text;
  }

  Future<Object?> _sende(String name, Object? inhalt) async {
    final client = HttpClient();
    try {
      final senden = await client.postUrl(_api(name));
      senden.headers.contentType = ContentType.json;
      senden.write(jsonEncode(inhalt));
      final antwort = await senden.close();
      return jsonDecode(await utf8.decodeStream(antwort));
    } finally {
      client.close(force: true);
    }
  }

  Object? _stand() => jsonDecode(_js('return JSON.stringify(e.exportiere());'));

  /// Meldet den Stand mit der Nummer, wie die Seite es bei jeder Änderung tut.
  Future<void> meldeStand([Object? quittung]) async {
    await _sende('stand', {
      'nummer': nummer,
      'stand': _stand(),
      'quittung': ?quittung,
    });
  }

  /// Die Lehrkraft ändert etwas (JavaScript mit dem Entwurf `e`).
  Future<void> lehrkraftAendert(String js) async {
    _js('$js;');
    nummer++;
    await meldeStand();
  }

  /// Die Lehrkraft drückt „Fertig“.
  Future<void> fertigDruecken() async {
    await halte();
    final stand = (_stand() as Map).cast<String, Object?>();
    await _sende('fertig', standAendern?.call(stand) ?? stand);
    if (!beendet.isCompleted) beendet.complete();
  }

  /// „Fertig“ mit [stand], ohne zu erwarten, dass es angenommen wird: Status
  /// und Text der Antwort.
  Future<(int, String)> fertigVersuchen(Object? stand) async {
    final client = HttpClient();
    try {
      final senden = await client.postUrl(_api('fertig'));
      senden.headers.contentType = ContentType.json;
      senden.write(jsonEncode(stand));
      final antwort = await senden.close();
      return (antwort.statusCode, await utf8.decodeStream(antwort));
    } finally {
      client.close(force: true);
    }
  }

  Future<void> abbrechenDruecken() async {
    await halte();
    await _sende('abbrechen', null);
    if (!beendet.isCompleted) beendet.complete();
  }

  Future<void> _spiele() async {
    if (hinhalten) return;
    final client = HttpClient();
    try {
      final holen = await (await client.getUrl(_api('entwurf'))).close();
      entwurf = jsonDecode(await utf8.decodeStream(holen));
      _engine.auswerten(
        'globalThis.__e = new LogoEditor._modell.Entwurf(${jsonEncode(entwurf)});',
      );
      await meldeStand();
      if (!geoeffnet.isCompleted) geoeffnet.complete();
      if (offenLassen) {
        _fragen = _frageNachAenderungen(client);
        return;
      }
      final js = aenderung;
      if (js == null) {
        await abbrechenDruecken();
      } else {
        _js('$js;');
        await fertigDruecken();
      }
    } finally {
      if (!offenLassen) client.close(force: true);
    }
  }

  /// Wie die Seite: fragt den Status und übernimmt eine Änderung der KI mit
  /// `Entwurf.uebernimm`; die Nummer zählt einen Schritt weiter, wenn sich etwas
  /// geändert hat.
  Future<void> _frageNachAenderungen(HttpClient client) async {
    while (!_halt) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (_halt) break;
      final antwort = await (await client.getUrl(_api('status'))).close();
      final status = jsonDecode(await utf8.decodeStream(antwort)) as Map;
      final a = status['aenderung'];
      if (a is Map && (a['id'] as int) != _letzteAenderung) {
        _letzteAenderung = a['id'] as int;
        if (a['basis'] != nummer) {
          await meldeStand({'id': a['id'], 'ergebnis': 'veraltet'});
          continue;
        }
        final vorher = jsonEncode(_stand());
        _engine.auswerten(
          'globalThis.__e.uebernimm(${jsonEncode(a['entwurf'])});',
        );
        if (jsonEncode(_stand()) != vorher) nummer++;
        await meldeStand({'id': a['id'], 'ergebnis': 'uebernommen'});
      }
    }
    client.close(force: true);
  }
}

void main() {
  late JsEngine engine;
  late Directory temp;
  late String arbeit;
  late _Seite seite;
  late LogikWerkzeuge werkzeuge;

  setUpAll(() async {
    final quellen = await StackQuellen.ausWebOrdner();
    engine = JsEngine();
    final r = engine.auswerten(
      '${quellen.logoSim}\n${quellen.editor}\n;'
      '${File('web/$logikErstellDatei').readAsStringSync()}\n;typeof LogoEditor',
    );
    expect(r.istFehler, isFalse, reason: r.text);
  });
  tearDownAll(() => engine.freigeben());

  setUp(() {
    temp = Directory.systemTemp.createTempSync('elektro_werkzeuge_test');
    arbeit = p.join(temp.path, 'arbeit');
    Directory(p.join(arbeit, 'plugin-elektro')).createSync(recursive: true);
    seite = _Seite(engine);
    werkzeuge = LogikWerkzeuge(webOrdner: Directory('web'), browser: seite);
  });

  tearDown(() async {
    await seite.halte();
    temp.deleteSync(recursive: true);
  });

  Future<Antwort> rufe(
    Werkzeug w,
    Map<String, Object?> argumente, {
    bool ohneZugang = false,
  }) => w.aufruf(
    Werkzeugaufruf(
      argumente: argumente,
      profil: 'moodle',
      appAdresse: null,
      appZugang: ohneZugang ? null : _Zugang(p.join(arbeit, 'plugin-elektro')),
    ),
  );

  test('die Werkzeuge heißen elektro_logik_… und beschreiben sich', () {
    expect(werkzeuge.alle.map((w) => w.name), [
      'elektro_logik_editor',
      'elektro_logik_editor_lesen',
      'elektro_logik_editor_aendern',
      'elektro_logik_pruefen',
      'elektro_logik_bewerten',
      'elektro_logik_frage',
      'elektro_logik_element',
      'elektro_logik_lesen',
    ]);
    expect({
      for (final w in werkzeuge.alle) w.name: w.wirkung,
    }, containsPair('elektro_logik_pruefen', Wirkung.lesend));
    for (final w in werkzeuge.alle) {
      expect(w.beschreibung, isNotEmpty);
      // Lesend sind die Werkzeuge, die nur prüfen, bewerten oder lesen; wer
      // einen Editor öffnet oder ändert, schreibt.
      expect(
        w.wirkung == Wirkung.lesend,
        const {
          'elektro_logik_editor_lesen',
          'elektro_logik_pruefen',
          'elektro_logik_bewerten',
          'elektro_logik_lesen',
        }.contains(w.name),
        reason: w.name,
      );
    }
  });

  group('elektro_logik_pruefen', () {
    test('eine vollständige Aufgabe ist in Ordnung', () async {
      final a = await rufe(werkzeuge.pruefen, {
        'aufgabe': _aufgabe('muehle-band'),
      });
      expect(a.fehler, isFalse);
      expect(a.text, contains('in Ordnung'));
      expect(a.text, contains('elektro_logik_frage'));
    });

    test(
      'eine vollständige Aufgabe hat außer den Teillösungen keinen Zusatz',
      () async {
        for (final name in ['muehle-band', 'hauptschalter']) {
          final a = await rufe(werkzeuge.pruefen, {'aufgabe': _aufgabe(name)});
          expect(a.text, isNot(contains('Hinweis')), reason: name);
          final zeilen = a.text.split('\n');
          expect(zeilen.first, contains('in Ordnung'), reason: name);
          // Hauptschalter hat nur einen Ausgang: Seine Teillösung wäre die
          // leere Schaltung, die die Prüfung schon bewertet.
          if (name == 'hauptschalter') expect(zeilen, hasLength(1));
          for (final z in zeilen.skip(1)) {
            expect(z, isNot(startsWith('Meldung')), reason: name);
          }
        }
      },
    );

    test('unbemerkte Zeiten stehen als Hinweise in einer Aufgabe, die in '
        'Ordnung ist', () async {
      final aufgabe = (jsonDecode(
        File('test/logik/beispiele/treppenhaus/aufgabe.json')
            .readAsStringSync(),
      ) as Map).cast<String, Object?>();
      (aufgabe['anforderungen'] as List).removeWhere(
        (a) => (a as Map)['id'] == 'luefter',
      );
      final a = await rufe(werkzeuge.pruefen, {'aufgabe': aufgabe});
      final zeilen = a.text.split('\n');
      expect(zeilen.first, contains('in Ordnung'));
      expect(a.text, isNot(contains('Die Prüfung meldet')));
      expect(
        zeilen,
        containsAllInOrder([
          startsWith('Hinweise'),
          '- Keine Anforderung bemerkt eine andere Zeit bei B003 (TH)',
        ]),
      );
    });

    group('Schema-Prüfung an der Steinmühle', () {
      test('nennt die Teillösung ohne Förderband mit ihren Punkten und meldet '
          'nichts zur leeren Schaltung', () async {
        final a = await rufe(werkzeuge.pruefen, {
          'aufgabe': _aufgabe('steinmuehle'),
        });
        expect(a.fehler, isFalse);
        expect(a.text, contains('in Ordnung'));
        expect(a.text, contains('Teillösungen (Tatsachen, keine Meldungen'));
        expect(
          a.text,
          matches(RegExp(r'- Q1 [^\n]*: 14 von 32 Punkten \(angerechnet: ')),
        );
        expect(a.text, isNot(contains('leere Schaltung')));
      });

      test('ohne die Hilfsanforderungen bekommt die leere Schaltung Punkte, '
          'und die Prüfung meldet es', () async {
        final j = _aufgabe('steinmuehle');
        const hilfen = {'muehle_laeuft', 'band_laeuft'};
        j['anforderungen'] = [
          for (final x in (j['anforderungen'] as List).cast<Map>())
            if (!hilfen.contains(x['id']))
              {
                ...x.cast<String, Object?>(),
                if (x['setzt_voraus'] != null)
                  'setzt_voraus': [
                    for (final v in x['setzt_voraus'] as List)
                      if (!hilfen.contains(v)) v,
                  ],
              }..removeWhere(
                (k, v) => k == 'setzt_voraus' && (v as List).isEmpty,
              ),
        ];
        final a = await rufe(werkzeuge.pruefen, {'aufgabe': j});
        expect(a.fehler, isFalse);
        expect(a.text, isNot(contains('in Ordnung')));
        expect(
          a.text,
          contains(
            'Die leere Schaltung (kein Baustein, alle Ausgänge offen) bekommt',
          ),
        );
        expect(a.text, contains('„läuft überhaupt einmal“'));
      });
    });

    test(
      'eine Aufgabe mit betrifft (Altbestand) wird ohne Zusatz geprüft',
      () async {
        final j = _aufgabe('muehle-band');
        for (final a in j['anforderungen'] as List) {
          (a as Map)['betrifft'] = ['S1'];
        }
        final a = await rufe(werkzeuge.pruefen, {'aufgabe': j});
        expect(a.fehler, isFalse);
        expect(a.text, contains('in Ordnung'));
        expect(a.text, isNot(contains('Hinweis')));
      },
    );

    test('Meldungen kommen in Worten', () async {
      final j = _aufgabe('muehle-band')..remove('musterloesung');
      final a = await rufe(werkzeuge.pruefen, {'aufgabe': j});
      expect(a.fehler, isFalse);
      expect(a.text, contains('Keine Musterlösung hinterlegt.'));
    });

    test('eine unbrauchbare Aufgabe wird mit Stelle gemeldet', () async {
      final a = await rufe(werkzeuge.pruefen, {
        'aufgabe': {'titel': 'x'},
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('eingaenge fehlt'));
    });
  });

  group('elektro_logik_bewerten', () {
    test('eine richtige Lösung bekommt alle Punkte', () async {
      final a = await rufe(werkzeuge.bewerten, {
        'aufgabe': _aufgabe('muehle-band'),
        'schaltung': _loesung('muehle-band', 'richtig_selbsthaltung'),
      });
      expect(a.fehler, isFalse);
      final m = RegExp(r'(\d+) von (\d+) Punkten').firstMatch(a.text)!;
      expect(m[1], m[2]);
    });

    test('eine verletzte Anforderung kommt mit Gegenbeispiel', () async {
      final a = await rufe(werkzeuge.bewerten, {
        'aufgabe': _aufgabe('muehle-band'),
        'schaltung': _loesung('muehle-band', 'gefaehrlich_notaus_fehlt'),
      });
      expect(a.fehler, isFalse);
      expect(a.text, contains('✗'));
      expect(a.text, contains('0. '));
    });

    test('ein Einzelfehler wird mit Korrektur gemeldet, die Punkte zählen nur das Verhalten', () async {
      final a = await rufe(werkzeuge.bewerten, {
        'aufgabe': _aufgabe('muehle-band'),
        'schaltung': _loesung('muehle-band', 'fehler_negation_fehlt'),
      });
      expect(a.fehler, isFalse);
      expect(a.text, contains('Einzelfehler: Am Ausgang von B001 fehlt'));
      expect(
        a.text,
        contains(
          'Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl.',
        ),
      );
      expect(a.text, contains('7 von 12 Punkten'));
      expect(a.text, isNot(contains('trotzdem')));
    });

    group('Abgabe von Lernenden', () {
      Map<String, Object?> kopie(Map<String, Object?> s) =>
          (jsonDecode(jsonEncode(s)) as Map).cast<String, Object?>();

      List<Map<String, Object?>> bloeckeVon(Map<String, Object?> s) => [
        for (final b in s['bloecke'] as List)
          (b as Map).cast<String, Object?>(),
      ];

      // I5 und Q3 hat die Aufgabe nicht; I5 liegt am UND der Mühle, sie läuft nie.
      Map<String, Object?> mitFremden(Map<String, Object?> basis) {
        final s = kopie(basis);
        final bloecke = bloeckeVon(s);
        bloecke.firstWhere((b) => b['id'] == 'B002')['ein'] = [
          'B001',
          'I3',
          'I4',
          'I5',
        ];
        bloecke.add({
          'id': 'Q3',
          'typ': 'Q',
          'ein': ['B002'],
        });
        s['bloecke'] = bloecke;
        return s;
      }

      // Die Punkte, die die STACK-Frage für die Schaltung vergibt.
      Future<int> punkteDerFrage(Map<String, Object?> s) async {
        final kern = await KernZugriff.laden();
        try {
          kern.ladeAufgabe('w', _aufgabe('muehle-band'));
          final antwort = kern.antwortListe('w', s, fremde: true);
          return (kern.bewerteListe('w', antwort) as List)[0] as int;
        } finally {
          kern.freigeben();
        }
      }

      int punkteAus(Antwort a) {
        expect(a.fehler, isFalse, reason: a.text);
        return int.parse(
          RegExp(r'(\d+) von \d+ Punkten').firstMatch(a.text)![1]!,
        );
      }

      test('ohne abgabe ist ein Ein- oder Ausgang, den die Aufgabe nicht hat, ein Fehler', () async {
        final a = await rufe(werkzeuge.bewerten, {
          'aufgabe': _aufgabe('muehle-band'),
          'schaltung': mitFremden(
            _loesung('muehle-band', 'richtig_selbsthaltung'),
          ),
        });
        expect(a.fehler, isFalse);
        expect(a.text, startsWith('Schaltung ungültig:'));
      });

      test(
        'mit abgabe gibt es einen Bericht mit den Punkten der Frage',
        () async {
          final s = mitFremden(
            _loesung('muehle-band', 'richtig_selbsthaltung'),
          );
          final a = await rufe(werkzeuge.bewerten, {
            'aufgabe': _aufgabe('muehle-band'),
            'schaltung': s,
            'abgabe': true,
          });
          final erwartet = await punkteDerFrage(s);
          expect(erwartet, lessThan(12));
          expect(punkteAus(a), erwartet);
        },
      );

      test('ein Stand des Schülereditors mit Positionen und einstellungen wird bewertet', () async {
        final s = mitFremden(_loesung('muehle-band', 'richtig_selbsthaltung'));
        final bloecke = bloeckeVon(s);
        for (final (i, b) in bloecke.indexed) {
          b['x'] = 40 + 120 * i;
          b['y'] = 60 + 30 * (i % 3);
        }
        // Ein Eingangsbaustein für I5 und einer für I1, wie der Editor sie ablegt.
        bloecke.add({
          'id': 'B010',
          'typ': 'I',
          'eingang': 'I5',
          'x': 10,
          'y': 10,
        });
        bloecke.add({
          'id': 'B011',
          'typ': 'I',
          'eingang': 'I1',
          'x': 10,
          'y': 50,
        });
        bloecke.firstWhere((b) => b['id'] == 'B002')['ein'] = [
          'B001',
          'I3',
          'I4',
          'B010',
        ];
        bloecke.firstWhere((b) => b['id'] == 'B001')['ein'] = ['B011', 'Q1'];
        s['bloecke'] = bloecke;
        s['einstellungen'] = {
          'I5': {'name': 'Reserve', 'art': 'schalter'},
          'Q3': {'name': 'Meldeleuchte'},
        };
        final a = await rufe(werkzeuge.bewerten, {
          'aufgabe': _aufgabe('muehle-band'),
          'schaltung': s,
          'abgabe': true,
        });
        expect(punkteAus(a), await punkteDerFrage(s));
      });

      test('mit abgabe nennt die Antwort einen Einzelfehler', () async {
        // I5 an einem ODER-Pin zählt 0, Q3 ist ein fremder Ausgang.
        final s = kopie(_loesung('muehle-band', 'fehler_negation_fehlt'));
        final bloecke = bloeckeVon(s);
        (bloecke.firstWhere((b) => b['id'] == 'B004')['ein'] as List).add('I5');
        bloecke.add({
          'id': 'Q3',
          'typ': 'Q',
          'ein': ['B001'],
        });
        s['bloecke'] = bloecke;
        final a = await rufe(werkzeuge.bewerten, {
          'aufgabe': _aufgabe('muehle-band'),
          'schaltung': s,
          'abgabe': true,
        });
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('Einzelfehler: '));
      });

      test('abgabe, das kein Wahrheitswert ist, wird gemeldet', () async {
        final a = await rufe(werkzeuge.bewerten, {
          'aufgabe': _aufgabe('muehle-band'),
          'schaltung': _loesung('muehle-band', 'fehler_negation_fehlt'),
          'abgabe': 'ja',
        });
        expect(a.fehler, isTrue);
        expect(a.text, contains('abgabe muss wahr oder falsch sein.'));
      });
    });

    test('eine Schaltung, die nicht passt, wird gemeldet', () async {
      final a = await rufe(werkzeuge.bewerten, {
        'aufgabe': _aufgabe('muehle-band'),
        'schaltung': {
          'bloecke': [
            {'id': 'X', 'typ': 'GIBTSNICHT', 'ein': <String?>[]},
          ],
        },
      });
      expect(a.fehler, isFalse);
      expect(a.text, startsWith('Schaltung ungültig:'));
    });
  });

  group('Dateien nur im Arbeitsordner', () {
    test('ohne Zugang zu moocp legt kein Werkzeug Dateien an', () async {
      for (final (w, argumente) in [
        (werkzeuge.element, {'aufgabe': _aufgabe('muehle-band')}),
        (werkzeuge.lesen, {'datei': 'x.xml'}),
      ]) {
        final a = await rufe(w, argumente, ohneZugang: true);
        expect(a.fehler, isTrue, reason: w.name);
        expect(a.text, contains('Zugang'));
      }
    });

    test('lesen weist Dateien außerhalb des Arbeitsordners ab', () async {
      final fremd = File(p.join(temp.path, 'fremd.xml'))
        ..writeAsStringSync('<quiz/>');
      final a = await rufe(werkzeuge.lesen, {'datei': fremd.path});
      expect(a.fehler, isTrue);
      expect(a.text, contains('außerhalb'));
      final b = await rufe(werkzeuge.lesen, {
        'datei': p.join('..', 'fremd.xml'),
      });
      expect(b.fehler, isTrue);
      expect(b.text, contains('außerhalb'));
    });

    test(
      'element weist einen Ordner außerhalb ab und schreibt nichts',
      () async {
        final fremd = Directory(p.join(temp.path, 'fremd'))..createSync();
        final a = await rufe(werkzeuge.element, {
          'aufgabe': _aufgabe('muehle-band'),
          'ordner': fremd.path,
        });
        expect(a.fehler, isTrue);
        expect(a.text, contains('außerhalb'));
        expect(Directory(p.join(fremd.path, 'dateien')).existsSync(), isFalse);
      },
    );

    test('frage weist eine Vorlage außerhalb ab', () async {
      final fremd = File(p.join(temp.path, 'vorlage.xml'))
        ..writeAsStringSync('<stackversion><text>2026101500</text>');
      final a = await rufe(werkzeuge.frage, {
        'aufgabe': _aufgabe('muehle-band'),
        'vorlage': fremd.path,
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('außerhalb'));
    });
  });

  group('Prüfung vor dem Erzeugen', () {
    late String vorlage;

    setUp(() {
      vorlage =
          (File(p.join(arbeit, 'vorlage.xml'))..writeAsStringSync(
                '<quiz><question type="stack"><stackversion><text>2026101500'
                '</text></stackversion></question></quiz>',
              ))
              .path;
    });

    /// Eine Aufgabe, deren Musterlösung nicht die volle Punktzahl bekommt.
    Map<String, Object?> mitMangel() => _aufgabe('muehle-band')
      ..['musterloesung'] = _loesung('muehle-band', 'fehler_negation_fehlt');

    List<String> geschrieben() => [
      for (final f in Directory(
        p.join(arbeit, 'plugin-elektro'),
      ).listSync(recursive: true))
        p.basename(f.path),
    ];

    test('aus einer Aufgabe mit Mängeln entsteht weder Frage noch Element, '
        'und die Antwort nennt sie', () async {
      for (final (w, argumente) in [
        (werkzeuge.frage, {'vorlage': vorlage}),
        (werkzeuge.element, <String, Object?>{}),
      ]) {
        final a = await rufe(w, {'aufgabe': mitMangel(), ...argumente});
        expect(a.fehler, isTrue, reason: w.name);
        expect(a.text, contains('Die Prüfung meldet 1 Mangel'));
        expect(a.text, contains('Musterlösung erreicht nur'));
        expect(a.text, contains('elektro_logik_pruefen'));
      }
      expect(geschrieben(), isEmpty);
    });

    test('eine reine Übung ohne Musterlösung oder ohne Anforderungen wird ein '
        'Element, aber keine Frage', () async {
      for (final fehlt in ['musterloesung', 'anforderungen']) {
        final aufgabe = _aufgabe('muehle-band')
          ..remove(fehlt)
          ..['anzeige'] = {
            'feedback': false,
            'musterloesung': false,
            'export': false,
          };
        final e = await rufe(werkzeuge.element, {'aufgabe': aufgabe});
        expect(e.fehler, isFalse, reason: '$fehlt: ${e.text}');
        final f = await rufe(werkzeuge.frage, {
          'aufgabe': aufgabe,
          'vorlage': vorlage,
        });
        expect(f.fehler, isTrue, reason: fehlt);
        expect(f.text, contains('Die Prüfung meldet'), reason: fehlt);
      }
    });

    test('eine Übung ohne Musterlösung mit kaputtem Ausdruck oder unbekanntem '
        'Baustein in der Ausgangsstellung wird kein Element', () async {
      Map<String, Object?> uebung() => _aufgabe('muehle-band')
        ..remove('musterloesung')
        ..['anzeige'] = {
          'feedback': true,
          'musterloesung': false,
          'export': false,
        };
      final ausdruck = uebung();
      ((ausdruck['anforderungen']! as List).first as Map)['ausdruck'] =
          'gibtesnicht & (';
      final baustein = uebung()
        ..['ausgangsstellung'] = {
          'bloecke': [
            {'id': 'B1', 'typ': 'GIBTSNICHT'},
          ],
        };
      for (final (aufgabe, satz) in [
        (ausdruck, 'Unerwartetes Zeichen'),
        (baustein, 'Ausgangsstellung ungültig'),
      ]) {
        final a = await rufe(werkzeuge.element, {'aufgabe': aufgabe});
        expect(a.fehler, isTrue, reason: satz);
        expect(a.text, contains(satz));
        // Was der Übung absichtlich fehlt, ist kein Mangel.
        expect(a.text, isNot(contains('Keine Musterlösung')));
      }
      expect(geschrieben(), isEmpty);
    });
  });

  group('Rundwege', () {
    Map<String, Object?> mitGegenprobe() {
      final j = _aufgabe('muehle-band');
      j['gegenproben'] = [
        {
          'name': 'richtig_negiert',
          'schaltung': _loesung('muehle-band', 'richtig_negiert'),
        },
      ];
      return j;
    }

    test('frage, dann lesen ergibt dieselbe Logikaufgabe', () async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(
          '<quiz><question type="stack"><stackversion><text>2026101500'
          '</text></stackversion></question></quiz>',
        );
      final aufgabe = mitGegenprobe();
      final a = await rufe(werkzeuge.frage, {
        'aufgabe': aufgabe,
        'vorlage': vorlage.path,
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('fragen_importieren'));
      expect(a.text, isNot(contains('fragen_version_importieren')));
      expect(a.text, isNot(contains('lte Versuche')));
      final datei = a.text.split('\n')[1];
      expect(datei, endsWith('.xml'));
      // Relativ zum Arbeitsordner: ein absoluter Pfad trüge den Benutzernamen.
      expect(p.isRelative(datei), isTrue, reason: datei);
      final wurzel = Directory(arbeit).resolveSymbolicLinksSync();
      expect(a.text, isNot(contains(wurzel)));
      expect(
        File(p.join(wurzel, datei)).readAsStringSync(),
        contains('2026101500'),
      );

      final gelesen = await rufe(werkzeuge.lesen, {'datei': datei});
      expect(_ausAntwort(gelesen), _norm(aufgabe));
    });

    test('element: Rechte des Rahmens und Hinweis auf code_ausnahme', () async {
      Future<String> element(bool export, bool vollbild) async {
        final j = mitGegenprobe();
        j['anzeige'] = {
          'feedback': true,
          'musterloesung': false,
          'export': export,
          'vollbild': vollbild,
        };
        final ordner = Directory(p.join(arbeit, 'a-$export-$vollbild'))
          ..createSync();
        final a = await rufe(werkzeuge.element, {
          'aufgabe': j,
          'ordner': ordner.path,
        });
        expect(a.fehler, isFalse, reason: a.text);
        return a.text;
      }

      final keine = await element(false, false);
      expect(keine, contains('<iframe sandbox="allow-scripts" '));
      expect(keine, isNot(contains('code_ausnahme')));
      const ersetzen = 'Ersetze ihn immer durch genau diesen Ausschnitt';
      expect(keine, contains(ersetzen));
      expect(keine, contains('nie von Hand'));

      final nurVollbild = await element(false, true);
      expect(
        nurVollbild,
        contains('<iframe sandbox="allow-scripts" allowfullscreen '),
      );
      expect(nurVollbild, contains('code_ausnahme'));
      expect(nurVollbild, contains('Vollbild'));
      expect(nurVollbild, isNot(contains('Herunterladen')));
      expect(nurVollbild, contains('jede spätere Änderung'));
      expect(nurVollbild, contains(ersetzen));
      expect(nurVollbild, contains('export und vollbild auf false'));

      final beide = await element(true, true);
      expect(
        beide,
        contains(
          '<iframe sandbox="allow-scripts allow-downloads" allowfullscreen ',
        ),
      );
      expect(beide, contains('Herunterladen'));
      expect(beide, contains('Vollbild'));
    });

    test('mit_abgabe: das Element gibt ab und bleibt dabei', () async {
      Future<Antwort> erzeuge(
        Map<String, Object?> weitere, {
        String name = 'mit',
        bool zwischenablage = false,
        bool export = false,
      }) {
        final ordner = Directory(p.join(arbeit, name))..createSync();
        return rufe(werkzeuge.element, {
          'aufgabe': {
            ...mitGegenprobe(),
            'anzeige': {
              'feedback': true,
              'musterloesung': false,
              'export': export,
              'zwischenablage': zwischenablage,
            },
          },
          'ordner': ordner.path,
          ...weitere,
        });
      }

      final ohne = await erzeuge({}, name: 'ohne');
      expect(ohne.text, isNot(contains('abgabebaustein_setzen')));

      final mit = await erzeuge({'mit_abgabe': true});
      expect(mit.fehler, isFalse, reason: mit.text);
      expect(mit.text, contains('<iframe sandbox="allow-scripts" src='));
      expect(mit.text, contains('abgabebaustein_setzen'));
      expect(mit.text, contains('anzeige.zwischenablage ist aus'));

      // Wer nur die Aufgabe ändert, verliert das Abgeben nicht.
      final wieder = await erzeuge({}, zwischenablage: true);
      expect(wieder.text, contains('abgabebaustein_setzen'));
      expect(wieder.text, isNot(contains('anzeige.zwischenablage ist aus')));

      final export = await erzeuge({}, export: true);
      expect(export.fehler, isTrue);
      expect(export.text, contains('mit_abgabe: false'));

      final aus = await erzeuge({'mit_abgabe': false});
      expect(aus.text, isNot(contains('abgabebaustein_setzen')));

      final falsch = await erzeuge({'mit_abgabe': 'ja'});
      expect(falsch.fehler, isTrue);
      expect(falsch.text, contains('true oder false'));
    });

    test('frage: Hinweis, dass Vollbild nur im Element wirkt', () async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(
          '<quiz><question type="stack"><stackversion><text>2026101500'
          '</text></stackversion></question></quiz>',
        );
      Future<Antwort> frage(bool vollbild) {
        final j = _aufgabe('muehle-band');
        j['anzeige'] = {
          'feedback': true,
          'musterloesung': false,
          'export': true,
          'vollbild': vollbild,
        };
        return rufe(werkzeuge.frage, {'aufgabe': j, 'vorlage': vorlage.path});
      }

      final mit = await frage(true);
      expect(mit.fehler, isFalse, reason: mit.text);
      expect(mit.text, contains('anzeige.vollbild wirkt nur im Element'));
      final ohne = await frage(false);
      expect(ohne.text, isNot(contains('Vollbild')));
    });

    test('frage ohne STACK-Version in der Vorlage meldet es', () async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync('<quiz/>');
      final a = await rufe(werkzeuge.frage, {
        'aufgabe': _aufgabe('muehle-band'),
        'vorlage': vorlage.path,
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('STACK-Version'));
    });

    test('element in einen Ordner von moocp, dann lesen', () async {
      final ordner = Directory(p.join(arbeit, 'aktivitaet-1'))..createSync();
      final aufgabe = mitGegenprobe();
      final a = await rufe(werkzeuge.element, {
        'aufgabe': aufgabe,
        'ordner': ordner.path,
      });
      expect(a.fehler, isFalse, reason: a.text);
      final datei = File(
        p.join(ordner.path, 'dateien', 'muehle-mit-zufuehrband.html'),
      );
      expect(datei.existsSync(), isTrue, reason: a.text);
      expect(
        a.text,
        contains(
          '<iframe sandbox="allow-scripts allow-downloads" '
          'src="@@PLUGINFILE@@/muehle-mit-zufuehrband.html"',
        ),
      );
      // muehle-band schaltet export ein: Rahmen mit mehr Rechten.
      expect(a.text, contains('code_ausnahme'));
      expect(a.text, contains('Herunterladen'));
      expect(a.text, isNot(contains('Vollbild')));
      expect(a.text, contains('Lernende können die Datei lesen'));

      final gelesen = await rufe(werkzeuge.lesen, {'datei': datei.path});
      expect(_ausAntwort(gelesen), _norm(aufgabe));
    });

    test('der Text einer von moocp gelesenen Seite wird gefunden', () async {
      final ordner = Directory(p.join(arbeit, 'cm-1'))..createSync();
      final aufgabe = _aufgabe('hauptschalter');
      final neu = await rufe(werkzeuge.element, {
        'aufgabe': aufgabe,
        'ordner': ordner.path,
      });
      final ausschnitt = neu.text.substring(
        neu.text.indexOf('<iframe'),
        neu.text.indexOf('\nDer Rahmen im Text'),
      );
      File(p.join(ordner.path, 'page.html')).writeAsStringSync(
        '<p>Baue die Steuerung.</p>\n'
        '${ausschnitt.replaceAll('@@PLUGINFILE@@/', 'https://moodle.example/draftfile.php/5/user/draft/123/')}',
      );
      final gelesen = await rufe(werkzeuge.lesen, {
        'datei': p.join(ordner.path, 'dateien', 'pumpe-mit-hauptschalter.html'),
      });
      expect(gelesen.text, contains('Baue die Steuerung.'));
      final a = await rufe(werkzeuge.element, {
        'aufgabe': aufgabe,
        'ordner': ordner.path,
      });
      expect(a.text, contains('Baue die Steuerung.'));
      expect(a.text, contains('druckt Moodle aus dem Text über dem Rahmen'));
    });

    test('element ohne Ordner schreibt in den eigenen Ordner', () async {
      final a = await rufe(werkzeuge.element, {
        'aufgabe': _aufgabe('hauptschalter'),
      });
      expect(a.fehler, isFalse, reason: a.text);
      final dateien = Directory(p.join(arbeit, 'plugin-elektro', 'dateien'))
          .listSync();
      expect(dateien.map((d) => p.basename(d.path)).toList()..sort(), [
        'pumpe-mit-hauptschalter-bausteine.svg',
        'pumpe-mit-hauptschalter.html',
      ]);
      expect(a.text, contains('pumpe-mit-hauptschalter-bausteine.svg'));
      expect(a.text, contains('ab-nur-drucken'));
    });

    test('lesen kennt nur XML und HTML', () async {
      final datei = File(p.join(arbeit, 'x.txt'))..writeAsStringSync('x');
      final a = await rufe(werkzeuge.lesen, {'datei': datei.path});
      expect(a.fehler, isTrue);
      expect(a.text, contains('weder eine XML-Datei'));
    });

    test(
      'lesen meldet eine Datei, die nicht von diesem Plugin stammt',
      () async {
        final datei = File(p.join(arbeit, 'fremd.html'))
          ..writeAsStringSync('<html></html>');
        final a = await rufe(werkzeuge.lesen, {'datei': datei.path});
        expect(a.fehler, isTrue);
        expect(a.text, contains('nicht von diesem Plugin'));
      },
    );
  });

  group('elektro_logik_editor', () {
    Map<String, Object?> quelle() => _aufgabe('muehle-band')
      ..['notiz'] = 'bleibt'
      ..['ausgaenge'] = [
        {'id': 'Q1', 'name': 'M1', 'text': 'Mühle', 'anlaufschutz': false},
        {'id': 'Q2', 'name': 'M2', 'text': 'Zuführband'},
      ];

    /// Öffnet den Editor; die Seite tut, was `seite.aenderung` sagt, und
    /// drückt dann „Fertig“. Gibt zurück, was das Lesen danach liefert.
    Future<Antwort> bauen(Map<String, Object?> argumente) async {
      final geoeffnet = await rufe(werkzeuge.editor, argumente);
      expect(geoeffnet.fehler, isFalse, reason: geoeffnet.text);
      await seite.beendet.future.timeout(const Duration(seconds: 10));
      return rufe(werkzeuge.editorLesen, {});
    }

    test('der Aufruf kehrt sofort zurück, der Editor bleibt offen', () async {
      seite.offenLassen = true;
      final a = await rufe(werkzeuge.editor, {'aufgabe': quelle()});
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('geöffnet'));
      expect(a.text, contains('elektro_logik_editor_lesen'));
      expect(a.text, contains('elektro_logik_editor_aendern'));
      expect(a.text, isNot(contains(_marke)));
      await seite.geoeffnet.future;
      expect(seite.beendet.isCompleted, isFalse);
    });

    test('die Seite bekommt die Quelle; Fertig liefert die Aufgabe', () async {
      final q = quelle();
      final a = await bauen({'entwurf': q});
      expect(seite.entwurf, q);
      final aufgabe = _ausAntwort(a);
      expect(a.text, startsWith('Die Lehrkraft hat den Editor mit „Fertig“'));
      expect(aufgabe, isNot(contains('entwurf')));
      // Nichts geändert: Anforderungen, Gegenproben, unbekannte Felder und
      // Anlaufschutz bleiben, Positionen der Bausteine auch.
      expect(aufgabe['anforderungen'], q['anforderungen']);
      expect(aufgabe['notiz'], 'bleibt');
      expect(
        (aufgabe['ausgaenge'] as List).first,
        containsPair('anlaufschutz', false),
      );
      expect(
        (aufgabe['ausgangsstellung'] as Map)['bloecke'],
        (q['ausgangsstellung'] as Map)['bloecke'],
      );
      expect(a.text, isNot(contains('neu durch')));
    });

    test(
      'der fertige Stand bleibt lesbar, bis ein neuer Editor geöffnet wird',
      () async {
        final a = await bauen({'entwurf': quelle()});
        final nochmal = await rufe(werkzeuge.editorLesen, {});
        expect(_ausAntwort(nochmal), _ausAntwort(a));

        seite.offenLassen = true;
        await rufe(werkzeuge.editor, {});
        final b = await rufe(werkzeuge.editorLesen, {});
        expect(b.text, isNot(contains(_marke)));
        expect(b.text, contains('noch offen'));
      },
    );

    test(
      'der Editor ordnet die Bausteine der Musterlösung an; was er einmal '
      'vergeben hat, bleibt bei jedem weiteren Durchgang unverändert',
      () async {
        final aufgabe = _ausAntwort(await bauen({'entwurf': quelle()}));
        seite = _Seite(engine);
        werkzeuge = LogikWerkzeuge(webOrdner: Directory('web'), browser: seite);
        final zweiter = _ausAntwort(await bauen({'entwurf': aufgabe}));
        expect(zweiter, aufgabe);
        for (final b in (zweiter['musterloesung'] as Map)['bloecke'] as List) {
          expect((b as Map)['x'], isA<num>());
          expect(b['y'], isA<num>());
        }
      },
    );

    test(
      'geänderte Ausgänge sagen, dass die Anforderungen neu durchzusehen sind',
      () async {
        seite.aenderung = "e.setzeDefinition('Q1', {name: 'Motor'})";
        final a = await bauen({'aufgabe': quelle()});
        final aufgabe = _ausAntwort(a);
        expect(a.text, contains('sieh sie neu durch'));
        expect(
          (aufgabe['ausgaenge'] as List).first,
          containsPair('name', 'Motor'),
        );
        expect(
          (aufgabe['ausgaenge'] as List).first,
          containsPair('anlaufschutz', false),
        );
      },
    );

    test(
      'ein Entwurf der KI wird gebaut, ohne Anforderungen kommt der Hinweis',
      () async {
        final entwurf = {
          'entwurf': true,
          'titel': 'Neu',
          'aufgabentext': 'Text',
          'ausgangsstellung': {
            'bloecke': [
              {'id': 'E1', 'typ': 'I', 'eingang': 'I1', 'x': 10, 'y': 20},
            ],
          },
          'musterloesung': {
            'bloecke': [
              {'id': 'E1', 'typ': 'I', 'eingang': 'I1', 'x': 10, 'y': 20},
              {
                'id': 'Q1',
                'typ': 'Q',
                'ein': ['E1'],
                'x': 90,
                'y': 20,
              },
            ],
          },
        };
        final a = await bauen({'entwurf': entwurf});
        expect(seite.entwurf, entwurf);
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('noch keine Anforderungen'));
        final aufgabe = _ausAntwort(a);
        expect(aufgabe['titel'], 'Neu');
        expect(
          ((aufgabe['ausgangsstellung'] as Map)['bloecke'] as List).single,
          containsPair('x', isA<num>()),
        );
      },
    );

    test('ohne Angabe öffnet sich ein leerer Editor', () async {
      final a = await bauen({});
      expect(seite.entwurf, isNull);
      expect(a.fehler, isFalse);
    });

    test(
      'ein Entwurf mit einer Schleife ohne Merker öffnet keinen Editor',
      () async {
        final a = await rufe(werkzeuge.editor, {
          'entwurf': {
            'titel': 'Schleife',
            'musterloesung': {
              'bloecke': [
                {
                  'id': 'B001',
                  'typ': 'OR',
                  'ein': ['I1', 'B001'],
                },
              ],
            },
          },
        });
        expect(a.fehler, isTrue);
        expect(
          a.text,
          contains(
            'Abgewiesen, der Editor ist nicht geöffnet: Musterlösung: B001 '
            'liest seinen eigenen Ausgang',
          ),
        );
        expect(a.text, contains('Merker (typ M, id M1–M7)'));
        expect(seite.geoeffnet.isCompleted, isFalse);
      },
    );

    test('aufgabe und entwurf zugleich werden abgewiesen', () async {
      final a = await rufe(werkzeuge.editor, {'aufgabe': {}, 'entwurf': {}});
      expect(a.fehler, isTrue);
      expect(a.text, contains('nicht beide'));
    });

    test(
      'Fertig mit einer unbrauchbaren Aufgabe lässt den Editor offen',
      () async {
        // Der Server lehnt ab, die Seite zeigt es der Lehrkraft, und nichts
        // geht verloren.
        seite.offenLassen = true;
        await rufe(werkzeuge.editor, {});
        await seite.geoeffnet.future;

        final (status, text) = await seite.fertigVersuchen({
          'entwurf': true,
          'titel': 'x',
          'gegenproben': [
            {'name': 'ohne Schaltung'},
          ],
        });

        expect(status, 400);
        expect(text, contains('nicht brauchbar'));
        final a = await rufe(werkzeuge.editorLesen, {});
        expect(a.text, contains('noch offen'));
      },
    );
  });

  group('elektro_logik_editor_lesen und elektro_logik_editor_aendern', () {
    Map<String, Object?> quelle() => _aufgabe('muehle-band')
      ..['notiz'] = 'bleibt'
      ..['ausgaenge'] = [
        {'id': 'Q1', 'name': 'M1', 'text': 'Mühle', 'anlaufschutz': false},
        {'id': 'Q2', 'name': 'M2', 'text': 'Zuführband'},
      ];

    /// Der Entwurf aus der Antwort von editor_lesen und seine Standnummer.
    Future<Map<String, Object?>> lies() async {
      final a = await rufe(werkzeuge.editorLesen, {});
      expect(a.fehler, isFalse, reason: a.text);
      final text = a.text;
      final nummer = RegExp(r'Standnummer: (\d+)').firstMatch(text)!.group(1)!;
      const marke = 'Entwurf (JSON):\n';
      final entwurf = jsonDecode(
        text.substring(text.indexOf(marke) + marke.length),
      );
      return {
        'nummer': int.parse(nummer),
        'entwurf': (entwurf as Map).cast<String, Object?>(),
        'text': text,
      };
    }

    Future<Map<String, Object?>> oeffneOffen([Map<String, Object?>? q]) async {
      seite.offenLassen = true;
      final a = await rufe(werkzeuge.editor, {'aufgabe': q ?? quelle()});
      expect(a.fehler, isFalse, reason: a.text);
      await seite.geoeffnet.future;
      return lies();
    }

    Future<Antwort> aendere(Map<String, Object?> entwurf, int nummer) => rufe(
      werkzeuge.editorAendern,
      {'entwurf': entwurf, 'standnummer': nummer},
    );

    test('ohne Editor sagen beide, was zu tun ist', () async {
      final l = await rufe(werkzeuge.editorLesen, {});
      expect(l.fehler, isTrue);
      expect(l.text, contains('elektro_logik_editor'));
      final a = await aendere({}, 0);
      expect(a.fehler, isTrue);
      expect(a.text, contains('kein Editor offen'));
    });

    test(
      'Lesen zeigt den offenen Stand samt Änderungen der Lehrkraft',
      () async {
        final erst = await oeffneOffen();
        expect(erst['nummer'], 0);
        expect(erst['text'], contains('noch offen'));
        expect(erst['text'], contains('Fertig – an die KI geben'));
        expect(erst['text'], isNot(contains(_marke)));
        final entwurf = erst['entwurf']! as Map<String, Object?>;
        expect(entwurf['entwurf'], isTrue);
        expect(entwurf['notiz'], 'bleibt');
        expect(
          (entwurf['ausgaenge'] as List).first,
          containsPair('anlaufschutz', false),
          reason: 'was der Editor nicht kennt, kommt aus der Eingabe dazu',
        );

        await seite.lehrkraftAendert("e.titel = 'Von der Lehrkraft'");

        final jetzt = await lies();
        expect(jetzt['nummer'], 1);
        expect((jetzt['entwurf']! as Map)['titel'], 'Von der Lehrkraft');
      },
    );

    test('eine Änderung der KI ist im Editor, mit neuer Standnummer und einem Schritt zurück', () async {
      final erst = await oeffneOffen();
      final entwurf = erst['entwurf']! as Map<String, Object?>;
      final muster = entwurf['musterloesung']! as Map;
      final vorher = (muster['bloecke'] as List).length;
      final neu = {
        ...entwurf,
        'titel': 'Mit zweiter Leuchte',
        'musterloesung': {
          ...muster.cast<String, Object?>(),
          'bloecke': [
            ...(muster['bloecke'] as List),
            // Ohne Position: Der Editor sucht eine freie Stelle.
            {
              'id': 'B900',
              'typ': 'NOT',
              'ein': ['E1'],
            },
          ],
        },
      };

      final a = await aendere(neu, 0);

      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Neue Standnummer: 1'));
      expect(a.text, contains('Strg+Z'));
      final nach = await lies();
      expect(nach['nummer'], 1);
      final nachMuster = (nach['entwurf']! as Map)['musterloesung'] as Map;
      expect((nach['entwurf']! as Map)['titel'], 'Mit zweiter Leuchte');
      final bloecke = (nachMuster['bloecke'] as List).cast<Map>();
      expect(bloecke, hasLength(vorher + 1));
      final b900 = bloecke.firstWhere((b) => b['id'] == 'B900');
      expect(b900['x'], isA<num>());
      expect(b900['y'], isA<num>());
      // Kein anderer Baustein hat sich bewegt, und der neue liegt auf keinem.
      for (final b in bloecke) {
        if (b['id'] == 'B900') continue;
        final alt = (muster['bloecke'] as List).cast<Map>().firstWhere(
          (x) => x['id'] == b['id'],
        );
        expect([b['x'], b['y']], [alt['x'], alt['y']], reason: '${b['id']}');
        expect(
          b['x'] == b900['x'] && b['y'] == b900['y'],
          isFalse,
          reason: 'B900 liegt auf ${b['id']}',
        );
      }

      // Ein Rückgängig-Schritt macht den neuen Baustein weg.
      final zurueck = seite._js(
        'var m = e.seiten.finde("muster").modell; '
        'var n = m.bloecke.length; m.rueckgaengig(); '
        'return JSON.stringify([n, m.bloecke.length]);',
      );
      expect(jsonDecode(zurueck), [vorher + 1, vorher]);
    });

    test('eine Änderung mit einer Schleife ohne Merker wird abgewiesen, der '
        'Stand bleibt', () async {
      final erst = await oeffneOffen();
      final entwurf = erst['entwurf']! as Map<String, Object?>;
      final neu = {
        ...entwurf,
        'ausgangsstellung': {
          'bloecke': [
            {
              'id': 'B001',
              'typ': 'AND',
              'ein': ['B002', null],
            },
            {
              'id': 'B002',
              'typ': 'NOT',
              'ein': ['B001'],
            },
          ],
        },
      };

      final a = await aendere(neu, 0);

      expect(a.fehler, isTrue);
      expect(
        a.text,
        contains(
          'Abgewiesen, nichts wurde geändert: Ausgangsstellung: '
          'Rückführung über B001, B002',
        ),
      );
      final nach = await lies();
      expect(nach['nummer'], 0);
      expect(nach['entwurf'], entwurf);
    });

    test(
      'auf veraltetem Stand wird abgewiesen, die Arbeit der Lehrkraft bleibt',
      () async {
        final erst = await oeffneOffen();
        await seite.lehrkraftAendert("e.titel = 'Lehrkraft zuerst'");

        final a = await aendere({
          ...(erst['entwurf']! as Map<String, Object?>),
          'titel': 'KI',
        }, 0);

        expect(a.fehler, isTrue);
        expect(a.text, contains('Abgewiesen'));
        expect(a.text, contains('elektro_logik_editor_lesen'));
        expect(a.text, contains('jetzt 1'));
        final jetzt = await lies();
        expect((jetzt['entwurf']! as Map)['titel'], 'Lehrkraft zuerst');
      },
    );

    test(
      'nach der Änderung ändert die KI auf der neuen Nummer weiter',
      () async {
        final erst = await oeffneOffen();
        final entwurf = erst['entwurf']! as Map<String, Object?>;
        await aendere({...entwurf, 'titel': 'Eins'}, 0);

        final falsch = await aendere({...entwurf, 'titel': 'Zwei'}, 0);
        expect(falsch.fehler, isTrue);
        final richtig = await aendere({...entwurf, 'titel': 'Zwei'}, 1);
        expect(richtig.fehler, isFalse, reason: richtig.text);
        expect(richtig.text, contains('Standnummer: 2'));
      },
    );

    test(
      'anlaufschutz: Fehlt er im Entwurf, gilt der bisherige weiter',
      () async {
        final erst = await oeffneOffen();
        final entwurf = erst['entwurf']! as Map<String, Object?>;
        Map<String, Object?> mit(Map<String, Object?> q1) => {
          ...entwurf,
          'ausgaenge': [
            for (final a
                in (entwurf['ausgaenge']! as List).cast<Map<String, Object?>>())
              a['id'] == 'Q1'
                  ? ({...a}
                      ..remove('anlaufschutz')
                      ..addAll(q1))
                  : a,
          ],
        };
        Future<Object?> stand() async {
          final jetzt = (await lies())['entwurf']! as Map<String, Object?>;
          return (jetzt['ausgaenge']! as List)
              .cast<Map<String, Object?>>()
              .singleWhere((a) => a['id'] == 'Q1')['anlaufschutz'];
        }

        expect(await stand(), isFalse);
        final a = await aendere(mit({'name': 'Motor'}), 0);
        expect(a.fehler, isFalse, reason: a.text);
        expect(await stand(), isFalse);
        // Ausdrücklich angegeben, gilt der neue Wert.
        final b = await aendere(mit({'anlaufschutz': true}), 1);
        expect(b.fehler, isFalse, reason: b.text);
        expect(await stand(), isTrue);
      },
    );

    test('ändert die KI nichts, bleibt die Nummer', () async {
      final erst = await oeffneOffen();

      final a = await aendere(erst['entwurf']! as Map<String, Object?>, 0);

      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Standnummer: 0'));
    });

    test(
      'Felder, die der Editor nicht bearbeitet, wirken bis ins Ergebnis',
      () async {
        final erst = await oeffneOffen();
        final entwurf = erst['entwurf']! as Map<String, Object?>;
        await aendere({...entwurf, 'notiz': 'neu', 'anforderungen': []}, 0);

        await seite.fertigDruecken();

        final fertig = _ausAntwort(await rufe(werkzeuge.editorLesen, {}));
        expect(fertig['notiz'], 'neu');
        expect(fertig['anforderungen'], isEmpty);
      },
    );

    test(
      'nach Fertig liefert Lesen den fertigen Stand und Ändern wird abgewiesen',
      () async {
        final erst = await oeffneOffen();
        await seite.lehrkraftAendert(
          "e.setzeDefinition('Q1', {name: 'Motor'})",
        );
        await seite.fertigDruecken();

        final a = await rufe(werkzeuge.editorLesen, {});
        expect(a.text, startsWith('Die Lehrkraft hat den Editor mit „Fertig“'));
        expect(a.text, contains('sieh sie neu durch'));
        expect(
          (_ausAntwort(a)['ausgaenge'] as List).first,
          containsPair('name', 'Motor'),
        );

        final b = await aendere(erst['entwurf']! as Map<String, Object?>, 1);
        expect(b.fehler, isTrue);
        expect(b.text, contains('„Fertig“'));
        expect(b.text, contains('elektro_logik_editor_lesen'));
      },
    );

    test('nach Abbrechen sagt Lesen, dass es keinen Stand gibt', () async {
      final erst = await oeffneOffen();
      await seite.abbrechenDruecken();

      final a = await rufe(werkzeuge.editorLesen, {});
      expect(a.fehler, isFalse);
      expect(a.text, contains('Abbrechen'));
      expect(a.text, isNot(contains(_marke)));

      final b = await aendere(erst['entwurf']! as Map<String, Object?>, 0);
      expect(b.fehler, isTrue);
      expect(b.text, contains('Abbrechen'));
      expect(b.text, contains('elektro_logik_editor'));
    });

    group('moocp beendet den Editor', () {
      Future<void> oeffneAus(String? profil) async {
        seite.offenLassen = true;
        final a = await werkzeuge.editor.aufruf(
          Werkzeugaufruf(
            argumente: {'aufgabe': quelle()},
            profil: profil,
            appAdresse: null,
            appZugang: null,
          ),
        );
        expect(a.fehler, isFalse, reason: a.text);
        await seite.geoeffnet.future;
      }

      test('der Editor des Profils endet, Lesen und Ändern sagen es', () async {
        await oeffneAus('a');
        final erst = await lies();

        // Eine Änderung der KI wartet auf die Seite, die nicht mehr fragt.
        await seite.halte();
        final wartende = aendere(erst['entwurf']! as Map<String, Object?>, 0);
        await werkzeuge.profilEndet('a');

        final b = await wartende;
        expect(b.fehler, isTrue);
        expect(b.text, contains('Der Editor ist beendet'));
        final l = await rufe(werkzeuge.editorLesen, {});
        expect(l.fehler, isFalse);
        expect(l.text, contains('Der Editor ist beendet'));
        expect(l.text, contains('elektro_logik_editor'));
        expect(l.text, isNot(contains(_marke)));
        final c = await aendere({}, 0);
        expect(c.fehler, isTrue);
        expect(c.text, contains('Der Editor ist beendet'));
        final f = await rufe(werkzeuge.frage, {});
        expect(f.fehler, isTrue);
      });

      test('ein anderes Profil und appEndet', () async {
        await oeffneAus('a');
        await werkzeuge.profilEndet('b');
        expect(
          (await rufe(werkzeuge.editorLesen, {})).text,
          contains('noch offen'),
        );

        await seite.halte();
        await werkzeuge.appEndet();
        expect(
          (await rufe(werkzeuge.editorLesen, {})).text,
          contains('Der Editor ist beendet'),
        );
      });

      test('ohne geöffneten Editor geschieht nichts', () async {
        final ohneWeb = LogikWerkzeuge(webOrdner: Directory('gibt-es-nicht'));
        await ohneWeb.profilEndet('a');
        await ohneWeb.appEndet();
      });
    });

    test('ein neuer Editor beendet den alten ohne Stand', () async {
      await oeffneOffen();
      await rufe(werkzeuge.editor, {
        'entwurf': {'titel': 'Zweiter'},
      });
      await seite.geoeffnet.future;

      final jetzt = await lies();

      expect((jetzt['entwurf']! as Map)['titel'], 'Zweiter');
      expect(jetzt['nummer'], 0);
    });

    test(
      'ohne Meldung der Seite gilt der geöffnete Entwurf, mit Hinweis',
      () async {
        // Der Browser ist gestartet, die Seite hat sich noch nicht gemeldet.
        seite.hinhalten = true;
        await rufe(werkzeuge.editor, {
          'entwurf': {'titel': 'Eben'},
        });

        final a = await rufe(werkzeuge.editorLesen, {});

        expect(a.fehler, isFalse);
        expect(a.text, contains('noch nicht gemeldet'));
        expect(a.text, contains('Eben'));
      },
    );

    test('die Beschreibungen führen die KI durch den Ablauf', () {
      expect(
        werkzeuge.editor.beschreibung,
        contains('elektro_logik_editor_lesen'),
      );
      expect(
        werkzeuge.editor.beschreibung,
        contains('Fertig – an die KI geben'),
      );
      expect(werkzeuge.editorLesen.beschreibung, contains('Fertig'));
      expect(werkzeuge.editorAendern.beschreibung, contains('Standnummer'));
    });
  });

  group('Logikaufgabe ändern: Plugin ordnet die Änderung ein', () {
    const vorlageText =
        '<quiz><question type="stack"><stackversion><text>2026101500'
        '</text></stackversion></question></quiz>';

    Future<void> neueSeite() async {
      await seite.halte();
      seite = _Seite(engine);
      werkzeuge = LogikWerkzeuge(webOrdner: Directory('web'), browser: seite);
    }

    /// Öffnet den Editor und gibt zurück, was das Lesen nach „Fertig“ liefert.
    Future<Antwort> bauen(Map<String, Object?> argumente) async {
      final a = await rufe(werkzeuge.editor, argumente);
      expect(a.fehler, isFalse, reason: a.text);
      await seite.beendet.future.timeout(const Duration(seconds: 10));
      return rufe(werkzeuge.editorLesen, {});
    }

    /// Die Aufgabe, wie der Editor sie ausgibt (Bausteine angeordnet, Pins
    /// aufgefüllt): So steht sie in Moodle, wenn sie mit dem Plugin angelegt
    /// wurde.
    Future<Map<String, Object?>> normiert() async {
      final j = _aufgabe('muehle-band');
      j['gegenproben'] = [
        {
          'name': 'richtig_negiert',
          'schaltung': _loesung('muehle-band', 'richtig_negiert'),
        },
      ];
      final aufgabe = _ausAntwort(await bauen({'entwurf': j}));
      await neueSeite();
      return aufgabe;
    }

    /// Schreibt die XML einer Frage, wie moocp sie von Moodle liest (Kennung
    /// 18214, Sachnummer „alte-nummer“), in den Arbeitsordner.
    Future<String> frageXml(Map<String, Object?> aufgabe) async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(vorlageText);
      final a = await rufe(werkzeuge.frage, {
        'aufgabe': aufgabe,
        'vorlage': vorlage.path,
      });
      expect(a.fehler, isFalse, reason: a.text);
      final erzeugt = File(p.join(arbeit, a.text.split('\n')[1]));
      final idnummer = RegExp(r'<idnumber>([^<]+)</idnumber>')
          .firstMatch(erzeugt.readAsStringSync())![1]!;
      final export = File(p.join(arbeit, 'frage-gelesen.xml'))
        ..writeAsStringSync(
          erzeugt
              .readAsStringSync()
              .replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n')
              .replaceFirst(
                '<idnumber>$idnummer</idnumber>',
                '<idnumber>alte-nummer</idnumber>',
              ),
        );
      erzeugt.deleteSync();
      return export.path;
    }

    /// Schreibt das Element in `aktivitaet-1/dateien/` und gibt den Pfad zurück.
    Future<String> elementDatei(Map<String, Object?> aufgabe) async {
      final ordner = Directory(p.join(arbeit, 'aktivitaet-1'))..createSync();
      final a = await rufe(werkzeuge.element, {
        'aufgabe': aufgabe,
        'ordner': ordner.path,
      });
      expect(a.fehler, isFalse, reason: a.text);
      return p.join(ordner.path, 'dateien', 'muehle-mit-zufuehrband.html');
    }

    test('datei ohne Engine-Nummer: lesen und Editor nennen es', () async {
      final aufgabe = await normiert();
      final frage = File(await frageXml(aufgabe));
      final element = File(await elementDatei(aufgabe));
      for (final datei in [frage, element]) {
        final aktuell = await rufe(werkzeuge.lesen, {'datei': datei.path});
        expect(aktuell.text, isNot(contains('elektro_engine_pruefen')));
        final alt = datei.readAsStringSync().replaceFirst(
          RegExp(
            r'lk_engine: \d+;\s*lk_abgaben_ab: \d+;|'
            r'<script type="application/json" id="elektro-engine">.*?</script>',
            dotAll: true,
          ),
          '',
        );
        expect(alt, isNot(datei.readAsStringSync()));
        datei.writeAsStringSync(alt);

        final gelesen = await rufe(werkzeuge.lesen, {'datei': datei.path});
        expect(gelesen.text, contains('(ohne Nummer)'));
        expect(gelesen.text, contains('elektro_engine_pruefen'));
      }

      seite.offenLassen = true;
      final offen = await rufe(werkzeuge.editor, {'datei': element.path});
      expect(offen.text, contains('elektro_engine_pruefen'));
      await seite.geoeffnet.future;
    });

    test('datei: der Editor öffnet sich mit der Frage, ohne JSON', () async {
      final aufgabe = await normiert();
      final datei = await frageXml(aufgabe);
      seite.offenLassen = true;

      final a = await rufe(werkzeuge.editor, {'datei': datei});

      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Mühle mit Zuführband'));
      expect(a.text, contains('STACK-Frage'));
      expect(a.text, isNot(contains('{')));
      await seite.geoeffnet.future;
      expect((seite.entwurf! as Map)['titel'], 'Mühle mit Zuführband');
    });

    test('datei: der Editor öffnet sich mit einem Element', () async {
      final datei = await elementDatei(await normiert());
      seite.offenLassen = true;

      final a = await rufe(werkzeuge.editor, {'datei': datei});

      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Element'));
      await seite.geoeffnet.future;
      expect((seite.entwurf! as Map)['titel'], 'Mühle mit Zuführband');
    });

    test('zwei Quellen werden abgewiesen', () async {
      for (final zwei in [
        {'datei': 'x.xml', 'aufgabe': <String, Object?>{}},
        {'datei': 'x.xml', 'entwurf': <String, Object?>{}},
      ]) {
        final a = await rufe(werkzeuge.editor, zwei);
        expect(a.fehler, isTrue);
        expect(a.text, contains('höchstens eines'));
      }
    });

    test('datei außerhalb des Arbeitsordners wird abgewiesen', () async {
      final fremd = File(p.join(temp.path, 'fremd.xml'))
        ..writeAsStringSync('<quiz/>');
      final a = await rufe(werkzeuge.editor, {'datei': fremd.path});
      expect(a.fehler, isTrue);
      expect(a.text, contains('außerhalb'));
    });

    test('nur Form: kurze Antwort ohne JSON', () async {
      final datei = await frageXml(await normiert());
      seite.aenderung = "e.titel = 'Anderer Titel'";

      final a = await bauen({'datei': datei});

      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, isNot(contains(_marke)));
      expect(a.text, contains('nur Titel, Aufgabentext'));
      expect(a.text, contains('Anforderungen sind unverändert'));
      expect(a.text, contains('Gegenproben sind unverändert'));
      expect(a.text, contains('ohne „aufgabe“'));
    });

    test(
      'Ein- und Ausgänge: Antwort mit betroffenen Anforderungen und JSON',
      () async {
        final datei = await frageXml(await normiert());
        seite.aenderung = "e.setzeDefinition('Q1', {name: 'Motor'})";

        final a = await bauen({'datei': datei});

        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('sieh sie neu durch'));
        expect(a.text, contains('- muehle_laeuft:'));
        expect(a.text, contains('- notaus:'));
        expect(a.text, isNot(contains('- kein_wiederanlauf_band:')));
        expect(
          (_ausAntwort(a)['ausgaenge'] as List).first,
          containsPair('name', 'Motor'),
        );
      },
    );

    test('der Ausgangsstand bleibt nach editor_aendern derselbe', () async {
      final aufgabe = await normiert();
      seite.offenLassen = true;
      await rufe(werkzeuge.editor, {'aufgabe': aufgabe});
      await seite.geoeffnet.future;
      final lies = await rufe(werkzeuge.editorLesen, {});
      const marke = 'Entwurf (JSON):\n';
      final entwurf = (jsonDecode(
        lies.text.substring(lies.text.indexOf(marke) + marke.length),
      ) as Map).cast<String, Object?>();
      final ausgaenge = [
        for (final a in entwurf['ausgaenge']! as List)
          {...(a as Map).cast<String, Object?>()},
      ];
      ausgaenge.first['name'] = 'Motor';

      final geaendert = await rufe(werkzeuge.editorAendern, {
        'entwurf': {...entwurf, 'ausgaenge': ausgaenge},
        'standnummer': 0,
      });
      expect(geaendert.fehler, isFalse, reason: geaendert.text);
      await seite.fertigDruecken();

      final a = await rufe(werkzeuge.editorLesen, {});
      expect(a.text, contains('sieh sie neu durch'));
      expect(a.text, contains(_marke));
    });

    test('eine neue Version und ein neues Element führen den Stand eines '
        'Vorgängers ohne Engine-Nummer weiter', () async {
      final aufgabe = await normiert();
      final zahlen = neuerEngineStand(null).fragenvariablen;
      final frage = File(await frageXml(aufgabe));
      frage.writeAsStringSync(
        frage.readAsStringSync().replaceFirst('\n$zahlen', ''),
      );
      final a = await rufe(werkzeuge.frage, {
        'aufgabe': aufgabe,
        'vorlage': frage.path,
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(
        File(p.join(arbeit, a.text.split('\n')[1])).readAsStringSync(),
        contains('lk_engine: $aktuelleEngine;\nlk_abgaben_ab: 0;'),
      );

      final element = File(await elementDatei(aufgabe));
      element.writeAsStringSync(
        element.readAsStringSync().replaceFirst(
          '${neuerEngineStand(null).elementBlock}\n',
          '',
        ),
      );
      final neu = File(await elementDatei(aufgabe));
      expect(
        EngineStand.ausElement(neu.readAsStringSync()),
        EngineStand(aktuelleEngine, 0),
      );
    });

    for (final planZuerst in [true, false]) {
      test('Kategorie mit beiden Aufgabenarten, Stromlaufplanaufgabe '
          '${planZuerst ? 'zuerst' : 'zuletzt'}', () async {
        final aufgabe = await normiert();
        const plan =
            '<!-- question: 7  -->\n<question type="stack">'
            '<idnumber>plan</idnumber><questionvariables><text>'
            '/* ELEKTRO_STROMLAUFPLANAUFGABE {} */</text></questionvariables>'
            '</question>\n';
        final eigene = File(await frageXml(aufgabe)).readAsStringSync();
        final kategorie = File(p.join(arbeit, 'kategorie-3.xml'))
          ..writeAsStringSync(
            planZuerst
                ? eigene.replaceFirst('<quiz>\n', '<quiz>\n$plan')
                : eigene.replaceFirst('</quiz>', '$plan</quiz>'),
          );

        final gelesen = await rufe(werkzeuge.lesen, {'datei': kategorie.path});
        expect(_ausAntwort(gelesen), _norm(aufgabe));

        final a = await rufe(werkzeuge.frage, {
          'aufgabe': aufgabe,
          'vorlage': kategorie.path,
        });
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('nächste Version der Frage 18214'));
        expect(a.text, contains('Sachnummer alte-nummer'));

        final fertig = await bauen({'datei': kategorie.path});
        expect(fertig.fehler, isFalse, reason: fertig.text);
      });
    }

    test(
      'eine Datei nur mit einer Stromlaufplanaufgabe nennt deren Werkzeuge',
      () async {
        final xml = File(p.join(arbeit, 'plan.xml'))
          ..writeAsStringSync(
            '<quiz><question><questionvariables><text>'
            '/* ELEKTRO_STROMLAUFPLANAUFGABE {} */'
            '</text></questionvariables></question></quiz>',
          );
        for (final (w, argumente) in [
          (werkzeuge.lesen, {'datei': xml.path}),
          (werkzeuge.frage, {'aufgabe': await normiert(), 'vorlage': xml.path}),
        ]) {
          final a = await rufe(w, argumente);
          expect(a.fehler, isTrue, reason: '${w.name}: ${a.text}');
          expect(a.text, contains('elektro_stromlaufplan_'), reason: w.name);
        }
      },
    );

    test('ein in Moodle geänderter Abzug bleibt', () async {
      final aufgabe = await normiert();
      final datei = File(await frageXml(aufgabe));
      datei.writeAsStringSync(
        datei.readAsStringSync().replaceFirst(
          '<penalty>0.1</penalty>',
          '<penalty>0.2500000</penalty>',
        ),
      );
      for (final (neu, text) in [
        ({...aufgabe, 'titel': 'Neuer Titel'}, alteVersucheBleiben),
        ({...aufgabe, 'vorgabe_gesperrt': true}, 'Grund: Geändert ist'),
      ]) {
        final a = await rufe(werkzeuge.frage, {
          'aufgabe': neu,
          'vorlage': datei.path,
        });
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains(text));
        expect(
          File(p.join(arbeit, a.text.split('\n')[1])).readAsStringSync(),
          contains('<penalty>0.25</penalty>'),
        );
      }
    });

    test(
      'neue Version mit anderer Bewertung warnt vor dem Neubewerten',
      () async {
        final aufgabe = await normiert();
        final datei = await frageXml(aufgabe);
        final anforderungen = [
          for (final a in aufgabe['anforderungen']! as List)
            {...a as Map<String, Object?>, 'text': 'Anders gesagt.'},
        ];
        final a = await rufe(werkzeuge.frage, {
          'aufgabe': {...aufgabe, 'anforderungen': anforderungen},
          'vorlage': datei,
        });
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, isNot(contains(alteVersucheBleiben)));
        expect(
          a.text,
          contains(
            warnungAlteVersuche(
              'Geändert ist etwas, das zur Bewertung oder ihrer Rückmeldung '
              'gehören kann: „anforderungen“.',
            ),
          ),
        );
      },
    );

    test('frage ohne aufgabe und vorlage: neue Version der Frage', () async {
      final datei = await frageXml(await normiert());
      seite.aenderung = "e.titel = 'Mühle, geändert'";
      final fertig = await bauen({'datei': datei});
      expect(fertig.fehler, isFalse, reason: fertig.text);

      final a = await rufe(werkzeuge.frage, {});

      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('fragen_version_importieren'));
      // Der Titel geht nicht in die Bewertung ein.
      expect(a.text, contains(alteVersucheBleiben));
      expect(a.text, contains('Sachnummer alte-nummer'));
      final xml = File(p.join(arbeit, a.text.split('\n')[1]))
          .readAsStringSync();
      expect(xml, contains('<!-- question: 18214  -->'));
      expect(xml, contains('<idnumber>alte-nummer</idnumber>'));
      expect(xml, contains('Mühle, geändert'));
    });

    test(
      'ein in Moodle geänderter Fragetext bleibt in der neuen Version',
      () async {
        final aufgabe = await normiert();
        final datei = await frageXml({...aufgabe, 'aufgabentext': 'S1 < S2.'});
        final export = File(datei);
        expect(export.readAsStringSync(), contains('<p>S1 &lt; S2.</p>'));
        export.writeAsStringSync(
          export.readAsStringSync().replaceFirst(
            '<p>S1 &lt; S2.</p>',
            '<p>In Moodle geschrieben.</p>',
          ),
        );

        final a = await rufe(werkzeuge.frage, {
          'aufgabe': {...aufgabe, 'aufgabentext': 'Neu.'},
          'vorlage': datei,
        });

        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('unverändert übernommen'));
        final xml = File(p.join(arbeit, a.text.split('\n')[1]))
            .readAsStringSync();
        expect(xml, contains('<p>In Moodle geschrieben.</p>'));
        expect(xml, isNot(contains('<p>Neu.</p>')));
      },
    );

    test(
      'frage ohne aufgabe ohne Fertig oder bei Meldungen: Fehler mit Anleitung',
      () async {
        final datei = await frageXml(await normiert());
        final ohneEditor = await rufe(werkzeuge.frage, {});
        expect(ohneEditor.fehler, isTrue);
        expect(ohneEditor.text, contains('aufgabe'));

        seite.offenLassen = true;
        await rufe(werkzeuge.editor, {'datei': datei});
        await seite.geoeffnet.future;
        final offen = await rufe(werkzeuge.frage, {});
        expect(offen.fehler, isTrue);
        expect(offen.text, contains('Fertig'));
        await seite.fertigDruecken();
        // „Fertig“ gedrückt, aber noch nicht mit editor_lesen geprüft.
        final ungelesen = await rufe(werkzeuge.frage, {});
        expect(ungelesen.fehler, isTrue);
        expect(ungelesen.text, contains('elektro_logik_editor_lesen'));

        await neueSeite();
        seite.aenderung = "e.setzeDefinition('Q1', {name: 'Motor'})";
        await bauen({'datei': datei});
        final meldung = await rufe(werkzeuge.frage, {});
        expect(meldung.fehler, isTrue);
        expect(meldung.text, contains('elektro_logik_pruefen'));
      },
    );

    test(
      'frage ohne aufgabe, Editor mit Element geöffnet: vorlage bleibt Pflicht',
      () async {
        final datei = await elementDatei(await normiert());
        seite.aenderung = "e.titel = 'Anders'";
        final fertig = await bauen({'datei': datei});
        expect(fertig.text, isNot(contains(_marke)), reason: fertig.text);

        final a = await rufe(werkzeuge.frage, {});

        expect(a.fehler, isTrue);
        expect(a.text, contains('vorlage'));
      },
    );

    test('frage mit aufgabe verhält sich wie bisher', () async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(vorlageText);
      final ohneVorlage = await rufe(werkzeuge.frage, {
        'aufgabe': _aufgabe('muehle-band'),
      });
      expect(ohneVorlage.fehler, isTrue);
      expect(ohneVorlage.text, contains('vorlage'));
      final a = await rufe(werkzeuge.frage, {
        'aufgabe': _aufgabe('muehle-band'),
        'vorlage': vorlage.path,
      });
      expect(a.fehler, isFalse, reason: a.text);
    });

    test(
      'element ohne aufgabe und ordner schreibt nach <ordner>/dateien/',
      () async {
        final datei = await elementDatei(await normiert());
        seite.aenderung =
            "e.titel = 'Mühle mit Zuführband'; "
            "e.aufgabentext = 'Neuer Aufgabentext.'";
        final fertig = await bauen({'datei': datei});
        expect(fertig.text, isNot(contains(_marke)), reason: fertig.text);
        File(datei).deleteSync();

        final a = await rufe(werkzeuge.element, {});

        expect(a.fehler, isFalse, reason: a.text);
        expect(File(datei).existsSync(), isTrue);
        expect(File(datei).readAsStringSync(), contains('Neuer Aufgabentext.'));
        expect(a.text, contains('aktivitaet-1'));
      },
    );

    Map<String, Object?> schaltung(String name) => Schaltung.ausJsonText(
      File('$_beispiele/muehle-band/loesungen/$name.json').readAsStringSync(),
    ).alsJson();

    test(
      'Musterlösung nur umgebaut: kurze Antwort, Erzeugen ohne aufgabe geht',
      () async {
        final datei = await frageXml(await normiert());
        seite.standAendern = (stand) => {
          ...stand,
          'musterloesung': schaltung('richtig_negiert'),
        };

        final a = await bauen({'datei': datei});

        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, isNot(contains(_marke)));
        expect(a.text, contains('anders gebaut, verhält sich aber gleich'));
        expect(a.text, contains('Anforderungen sind unverändert'));
        final frage = await rufe(werkzeuge.frage, {});
        expect(frage.fehler, isFalse, reason: frage.text);
        expect(frage.text, contains('fragen_version_importieren'));
      },
    );

    test('Musterlösung mit neuem Verhalten: Folge und JSON, Erzeugen ohne aufgabe gesperrt', () async {
      final datei = await frageXml(await normiert());
      // Die neue Musterlösung lässt das Band auch ohne Mühle laufen; die
      // einzige Anforderung, die das prüft, fällt mit weg: Die Prüfung ist in
      // Ordnung, nur der Vergleich der Musterlösungen findet den Unterschied.
      seite.standAendern = (stand) => {
        ...stand,
        'musterloesung': schaltung('gefaehrlich_band_ohne_muehle'),
        'anforderungen': [
          for (final a in stand['anforderungen']! as List)
            if ((a as Map)['id'] != 'band_nur_mit_muehle') a,
        ],
      };

      final a = await bauen({'datei': datei});

      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('verhält sich anders als die bisherige'));
      expect(a.text, contains('Kürzeste Folge'));
      expect(a.text, contains('Einschalten'));
      expect(a.text, contains('M2=1'));
      expect(a.text, contains(_marke));
      final frage = await rufe(werkzeuge.frage, {});
      expect(frage.fehler, isTrue);
      expect(frage.text, contains('aufgabe'));
    });

    test(
      'von Hand geschriebene Aufgabe, unverändert fertig: verhält sich gleich',
      () async {
        // Der Editor ordnet die Bausteine an und ergänzt Eingangsbausteine: Die
        // Musterlösung sieht anders aus, verhält sich aber gleich.
        final a = await bauen({'aufgabe': _aufgabe('muehle-band')});

        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, isNot(contains(_marke)));
        expect(a.text, contains('verhält sich aber gleich'));
        final element = await rufe(werkzeuge.element, {});
        expect(element.fehler, isFalse, reason: element.text);
      },
    );

    test('element ohne aufgabe ohne Editor: Fehler mit Anleitung', () async {
      final a = await rufe(werkzeuge.element, {});
      expect(a.fehler, isTrue);
      expect(a.text, contains('aufgabe'));
    });
  });
}
