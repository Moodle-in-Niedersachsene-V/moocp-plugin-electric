// Die Werkzeuge der Logikaufgaben über die Werkzeugschicht: Aufruf mit
// Argumenten, Antwort als Text. Ohne moocp (ein Zugang, der einen Ordner
// nennt), ohne Browser (eine Seite, die der Test nachspielt) und ohne Maxima.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/mcp/logik_werkzeuge.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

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
}

/// Spielt die Seite des Editors nach: holt den Entwurf, lässt die echte
/// `Entwurf`-Klasse aus `editor.js` den Stand daraus machen und sendet ihn.
class _Seite implements BrowserOeffner {
  _Seite(this._engine);

  final JsEngine _engine;

  /// JavaScript, das mit dem Entwurf `e` arbeitet, bevor er exportiert wird
  /// (die Eingaben der Lehrkraft); `null`: „Abbrechen“; „offen“: nichts tun.
  String? aenderung = '';
  bool offenLassen = false;

  /// Der Entwurf, den die Seite vom Plugin bekommen hat.
  Object? entwurf;
  final geoeffnet = Completer<void>();

  @override
  Future<void> oeffne(Uri adresse) async {
    unawaited(_spiele(adresse));
  }

  Future<void> _spiele(Uri adresse) async {
    final client = HttpClient();
    try {
      Uri api(String name) => adresse.replace(
        pathSegments: [adresse.pathSegments.first, 'api', name],
      );
      final holen = await (await client.getUrl(api('entwurf'))).close();
      entwurf = jsonDecode(await utf8.decodeStream(holen));
      if (!geoeffnet.isCompleted) geoeffnet.complete();
      if (offenLassen) return;
      final String name;
      final Object? inhalt;
      final js = aenderung;
      if (js == null) {
        name = 'abbrechen';
        inhalt = null;
      } else {
        name = 'fertig';
        final r = _engine.auswerten(
          '(function(){ var e = new LogoEditor._modell.Entwurf('
          '${jsonEncode(entwurf)}); $js; '
          'return JSON.stringify(e.exportiere()); })()',
        );
        expect(r.istFehler, isFalse, reason: r.text);
        inhalt = jsonDecode(r.text);
      }
      final senden = await client.postUrl(api(name));
      senden.headers.contentType = ContentType.json;
      senden.write(jsonEncode(inhalt));
      await (await senden.close()).drain<void>();
    } finally {
      client.close(force: true);
    }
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
      '${quellen.logoSim}\n${quellen.editor}\n;typeof LogoEditor',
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

  tearDown(() => temp.deleteSync(recursive: true));

  Future<Antwort> rufe(
    Werkzeug w,
    Map<String, Object?> argumente, {
    bool ohneZugang = false,
    Future<void>? abbruch,
  }) => w.aufruf(
    Werkzeugaufruf(
      argumente: argumente,
      profil: 'moodle',
      appAdresse: null,
      appZugang: ohneZugang ? null : _Zugang(p.join(arbeit, 'plugin-elektro')),
      abbruch: abbruch,
    ),
  );

  test('die Werkzeuge heißen elektro_logik_… und beschreiben sich', () {
    expect(werkzeuge.alle.map((w) => w.name), [
      'elektro_logik_editor',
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
      expect(
        w.wirkung == Wirkung.lesend,
        {'pruefen', 'bewerten', 'lesen'}.contains(w.name.split('_').last),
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
      final datei = a.text.split('\n')[1];
      expect(datei, endsWith('.xml'));
      expect(
        p.isWithin(Directory(arbeit).resolveSymbolicLinksSync(), datei),
        isTrue,
      );
      expect(File(datei).readAsStringSync(), contains('2026101500'));

      final gelesen = await rufe(werkzeuge.lesen, {'datei': datei});
      expect(_ausAntwort(gelesen), _norm(aufgabe));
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
          '<iframe sandbox="allow-scripts" '
          'src="@@PLUGINFILE@@/muehle-mit-zufuehrband.html"',
        ),
      );
      expect(a.text, contains('Lernende können die Datei lesen'));

      final gelesen = await rufe(werkzeuge.lesen, {'datei': datei.path});
      expect(_ausAntwort(gelesen), _norm(aufgabe));
    });

    test('element ohne Ordner schreibt in den eigenen Ordner', () async {
      final a = await rufe(werkzeuge.element, {
        'aufgabe': _aufgabe('hauptschalter'),
      });
      expect(a.fehler, isFalse, reason: a.text);
      final dateien = Directory(p.join(arbeit, 'plugin-elektro', 'dateien'))
          .listSync();
      expect(dateien, hasLength(1));
      expect(dateien.single.path, endsWith('.html'));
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

    test('die Seite bekommt die Quelle; Fertig liefert die Aufgabe', () async {
      final q = quelle();
      final a = await rufe(werkzeuge.editor, {'aufgabe': q});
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
      // Der Editor ordnet die Bausteine der Musterlösung an, die noch keine
      // Positionen hat; was er einmal vergeben hat, bleibt bei jedem weiteren
      // Durchgang unverändert.
      final zweiter = _ausAntwort(
        await rufe(werkzeuge.editor, {'aufgabe': aufgabe}),
      );
      expect(zweiter, aufgabe);
      for (final b in (zweiter['musterloesung'] as Map)['bloecke'] as List) {
        expect((b as Map)['x'], isA<num>());
        expect(b['y'], isA<num>());
      }
    });

    test(
      'geänderte Ausgänge sagen, dass die Anforderungen neu durchzusehen sind',
      () async {
        seite.aenderung = "e.setzeDefinition('Q1', {name: 'Motor'})";
        final a = await rufe(werkzeuge.editor, {'aufgabe': quelle()});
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
        final a = await rufe(werkzeuge.editor, {'entwurf': entwurf});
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
      final a = await rufe(werkzeuge.editor, {});
      expect(seite.entwurf, isNull);
      expect(a.fehler, isFalse);
    });

    test('aufgabe und entwurf zugleich werden abgewiesen', () async {
      final a = await rufe(werkzeuge.editor, {'aufgabe': {}, 'entwurf': {}});
      expect(a.fehler, isTrue);
      expect(a.text, contains('nicht beide'));
    });

    test('Abbrechen in der Seite gibt keinen Stand', () async {
      seite.aenderung = null;
      final a = await rufe(werkzeuge.editor, {'aufgabe': quelle()});
      expect(a.fehler, isFalse);
      expect(a.text, contains('Abbrechen'));
      expect(a.text, isNot(contains(_marke)));
    });

    test('ein Abbruch durch die KI beendet den Aufruf ohne Stand', () async {
      seite.offenLassen = true;
      final abbruch = Completer<void>();
      final antwort = rufe(werkzeuge.editor, {
        'aufgabe': quelle(),
      }, abbruch: abbruch.future);
      await seite.geoeffnet.future;
      abbruch.complete();
      final a = await antwort.timeout(const Duration(seconds: 10));
      expect(a.fehler, isFalse);
      expect(a.text, contains('abgebrochen'));
      expect(a.text, isNot(contains(_marke)));
    });
  });
}
