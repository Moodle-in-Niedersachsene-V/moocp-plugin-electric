// Die Werkzeuge der Stromlaufplanaufgaben über die Werkzeugschicht: Aufruf mit
// Argumenten, Antwort als Text. Ohne moocp und ohne Browser: Eine Seite, die
// der Test nachspielt, spricht mit dem Editor-Dienst wie die echte
// `erstellen.html` (Entwurf holen, Stand melden, „Fertig“ senden, Änderungen
// der KI abholen). Was die echte Seite tut, zeigt die Prüfung im Browser.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/moodle/aufgabentext.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/mcp/stack_frage_ablegen.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_ablage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:elektro/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiele = 'test/stromlaufplan/beispiele';

Map<String, Object?> _lies(String pfad) =>
    (jsonDecode(File(pfad).readAsStringSync()) as Map).cast<String, Object?>();

Map<String, Object?> _aufgabe(String name) =>
    _lies('$_beispiele/$name/aufgabe.json');

Map<String, Object?> _loesung(String beispiel, String name) =>
    _lies('$_beispiele/$beispiel/loesungen/$name.json');

/// Der Entwurf der Seite für eine Aufgabe: dieselbe Aufgabe mit der Kennung.
Map<String, Object?> _entwurf(Map<String, Object?> aufgabe) => {
  'entwurf': true,
  ...aufgabe,
};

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

/// Spielt die Seite des Editors nach. Der Stand der Seite ist der Entwurf, den
/// sie vom Plugin bekommen hat, mit den Änderungen der „Lehrkraft“.
class _Seite implements BrowserOeffner {
  /// Ändert den Stand, bevor die Seite „Fertig“ sendet; `null`: „Abbrechen“.
  Map<String, Object?> Function(Map<String, Object?> stand)? aenderung = (s) =>
      s;

  /// Die Seite bleibt offen und fragt nach Änderungen der KI, statt „Fertig“
  /// oder „Abbrechen“ zu senden.
  bool offenLassen = false;

  Map<String, Object?> stand = {};
  Uri? adresse;
  int nummer = 0;
  var geoeffnet = Completer<void>();
  var beendet = Completer<void>();
  var _halt = false;
  Future<void> _fragen = Future.value();
  var _letzteAenderung = 0;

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

  Future<void> meldeStand([Object? quittung]) async {
    await _sende('stand', {
      'nummer': nummer,
      'stand': stand,
      'quittung': ?quittung,
    });
  }

  /// Die Lehrkraft ändert etwas.
  Future<void> lehrkraftAendert(
    void Function(Map<String, Object?> s) tu,
  ) async {
    tu(stand);
    nummer++;
    await meldeStand();
  }

  /// „Fertig“ mit [inhalt], ohne zu erwarten, dass es angenommen wird: Status
  /// und Text der Antwort.
  Future<(int, String)> fertigVersuchen(Object? inhalt) async {
    final client = HttpClient();
    try {
      final senden = await client.postUrl(_api('fertig'));
      senden.headers.contentType = ContentType.json;
      senden.write(jsonEncode(inhalt));
      final antwort = await senden.close();
      return (antwort.statusCode, await utf8.decodeStream(antwort));
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _spiele() async {
    final client = HttpClient();
    try {
      final holen = await (await client.getUrl(_api('entwurf'))).close();
      final entwurf = jsonDecode(await utf8.decodeStream(holen));
      stand = entwurf is Map
          ? entwurf.cast<String, Object?>()
          : {'entwurf': true};
      await meldeStand();
      if (!geoeffnet.isCompleted) geoeffnet.complete();
      if (offenLassen) {
        _fragen = _frageNachAenderungen(client);
        return;
      }
      final tu = aenderung;
      if (tu == null) {
        await _sende('abbrechen', null);
      } else {
        await _sende('fertig', tu(stand));
      }
      if (!beendet.isCompleted) beendet.complete();
    } finally {
      if (!offenLassen) client.close(force: true);
    }
  }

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
        final neu = (a['entwurf'] as Map).cast<String, Object?>();
        if (jsonEncode(neu) != jsonEncode(stand)) nummer++;
        stand = neu;
        await meldeStand({'id': a['id'], 'ergebnis': 'uebernommen'});
      }
    }
    client.close(force: true);
  }
}

void main() {
  late _Seite seite;
  late StromlaufplanWerkzeuge werkzeuge;
  late Directory temp;
  late String arbeit;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('elektro_plan_werkzeuge_test');
    arbeit = p.join(temp.path, 'arbeit');
    Directory(p.join(arbeit, 'plugin-elektro')).createSync(recursive: true);
    seite = _Seite();
    werkzeuge = StromlaufplanWerkzeuge(
      webOrdner: Directory('web'),
      browser: seite,
    );
  });

  tearDown(() async {
    await seite.halte();
    await werkzeuge.appEndet();
    temp.deleteSync(recursive: true);
  });

  Future<Antwort> rufe(
    Werkzeug w, [
    Map<String, Object?> argumente = const {},
    bool mitZugang = false,
  ]) => w.aufruf(
    Werkzeugaufruf(
      argumente: argumente,
      profil: 'moodle',
      appAdresse: null,
      appZugang: mitZugang ? _Zugang(p.join(arbeit, 'plugin-elektro')) : null,
    ),
  );

  /// Öffnet den Editor mit [quelle] als Entwurf und wartet, bis die Seite sich
  /// gemeldet hat. So ist der Editor ohne Ausgangsstand wie bei einer neuen
  /// Aufgabe; mit Ausgangsstand öffnet [oeffneBestehende] ihn.
  Future<void> oeffne(Map<String, Object?>? quelle) async {
    final a = await rufe(werkzeuge.editor, {'entwurf': ?quelle});
    expect(a.fehler, isFalse, reason: a.text);
    await seite.geoeffnet.future;
  }

  test('die Werkzeuge heißen elektro_stromlaufplan_… und beschreiben sich', () {
    expect(werkzeuge.alle.map((w) => w.name), [
      'elektro_stromlaufplan_editor',
      'elektro_stromlaufplan_editor_lesen',
      'elektro_stromlaufplan_editor_aendern',
      'elektro_stromlaufplan_pruefen',
      'elektro_stromlaufplan_bewerten',
      'elektro_stromlaufplan_frage',
      'elektro_stromlaufplan_element',
      'elektro_stromlaufplan_lesen',
    ]);
    for (final w in werkzeuge.alle) {
      expect(w.beschreibung.length, greaterThan(200), reason: w.name);
      expect(
        w.wirkung == Wirkung.lesend,
        const {
          'elektro_stromlaufplan_editor_lesen',
          'elektro_stromlaufplan_pruefen',
          'elektro_stromlaufplan_bewerten',
          'elektro_stromlaufplan_lesen',
        }.contains(w.name),
        reason: w.name,
      );
    }
  });

  group('Editor öffnen, lesen, ändern', () {
    test('ohne Editor sagen Lesen und Ändern, was zu tun ist', () async {
      final lesen = await rufe(werkzeuge.editorLesen);
      expect(lesen.fehler, isTrue);
      expect(lesen.text, contains('elektro_stromlaufplan_editor'));
      final aendern = await rufe(werkzeuge.editorAendern, {
        'entwurf': <String, Object?>{},
        'standnummer': 0,
      });
      expect(aendern.fehler, isTrue);
      expect(aendern.text, contains('kein Editor'));
    });

    test('der Entwurf kommt unverändert in die Seite, Standnummer 0', () async {
      seite.offenLassen = true;
      final entwurf = {'titel': 'Entwurf der KI', 'betriebsmittel': []};
      final a = await rufe(werkzeuge.editor, {'entwurf': entwurf});
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Standnummer 0'));
      await seite.geoeffnet.future;
      expect(seite.stand, entwurf);
    });

    test('ohne Angabe öffnet ein leerer Editor', () async {
      seite.offenLassen = true;
      await oeffne(null);
      expect(seite.stand, {'entwurf': true});
    });

    test('aufgabe und entwurf zusammen, und eine unlesbare Aufgabe', () async {
      final beide = await rufe(werkzeuge.editor, {
        'aufgabe': _aufgabe('selbsthaltung'),
        'entwurf': <String, Object?>{},
      });
      expect(beide.fehler, isTrue);
      expect(beide.text, contains('höchstens eines'));

      final unlesbar = await rufe(werkzeuge.editor, {
        'aufgabe': <String, Object?>{'titel': 'ohne Betriebsmittel'},
      });
      expect(unlesbar.fehler, isTrue);
      expect(unlesbar.text, contains('nicht brauchbar'));
      expect(seite.adresse, isNull, reason: 'es wurde nichts geöffnet');
    });

    /// Die Aufgabe mit zwei Leitungen, die nur einander als Ende nennen: Der
    /// Editor kann die Musterlösung nicht laden.
    Map<String, Object?> unladbar() {
      final aufgabe = _aufgabe('selbsthaltung');
      final muster = aufgabe['musterloesung']! as Map;
      final erstes = (muster['bauteile'] as List).cast<Map>().first['id'];
      (muster['leitungen'] as List).addAll([
        {'id': 'zz1', 'von': 'zz2', 'nach': '$erstes'},
        {'id': 'zz2', 'von': 'zz1', 'nach': '$erstes'},
      ]);
      return aufgabe;
    }

    test('eine Musterlösung, die der Editor nicht lädt, öffnet nichts und sagt '
        'warum', () async {
      final a = await rufe(werkzeuge.editor, {'aufgabe': unladbar()});
      expect(a.fehler, isTrue);
      expect(
        a.text,
        allOf(
          contains('nicht geöffnet'),
          contains('Die Musterlösung lässt sich im Editor nicht laden'),
          contains('nennen nur einander als Ende'),
        ),
      );
      expect(a.text, isNot(contains('ist im Browser')));
      expect(seite.adresse, isNull);
    });

    test('eine Änderung mit unladbarer Musterlösung wird abgewiesen', () async {
      seite.offenLassen = true;
      await oeffne(_aufgabe('selbsthaltung'));
      final a = await rufe(werkzeuge.editorAendern, {
        'entwurf': unladbar(),
        'standnummer': 0,
      });
      expect(a.fehler, isTrue);
      expect(
        a.text,
        allOf(
          contains('Nichts wurde geändert'),
          contains('im Editor nicht laden'),
        ),
      );
    });

    test('offener Editor: Stand und Standnummer', () async {
      seite.offenLassen = true;
      await oeffne(_aufgabe('selbsthaltung'));
      await seite.lehrkraftAendert((s) => s['titel'] = 'Neuer Titel');
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.fehler, isFalse);
      expect(a.text, contains('noch offen'));
      expect(a.text, contains('Standnummer: 1'));
      expect(a.text, contains('Neuer Titel'));
    });

    test('„Fertig“: die Aufgabe als JSON ohne die Kennung entwurf', () async {
      seite.aenderung = (s) => {...s, 'titel': 'Fertige Aufgabe'};
      await oeffne(_aufgabe('selbsthaltung'));
      await seite.beendet.future;
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.fehler, isFalse, reason: a.text);
      const marke = 'Stromlaufplanaufgabe (JSON):\n';
      final json = jsonDecode(
        a.text.substring(a.text.indexOf(marke) + marke.length),
      ) as Map<String, Object?>;
      expect(json['titel'], 'Fertige Aufgabe');
      expect(json, isNot(contains('entwurf')));
      expect(json['musterloesung'], _aufgabe('selbsthaltung')['musterloesung']);
      expect(a.text, contains('elektro_stromlaufplan_pruefen'));
      expect(a.text, isNot(contains('keine Anforderungen')));
    });

    test('eine fertige Aufgabe ohne Anforderungen sagt es', () async {
      seite.aenderung = (s) => {...s, 'anforderungen': <Object?>[]};
      await oeffne(_aufgabe('selbsthaltung'));
      await seite.beendet.future;
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.text, contains('noch keine Anforderungen'));
    });

    test('„Fertig“ mit unlesbarem Stand lehnt der Server ab', () async {
      seite.offenLassen = true;
      await oeffne(null);
      final (status, text) = await seite.fertigVersuchen({
        'entwurf': true,
        'betriebsmittel': 5,
      });
      expect(status, 400);
      expect(text, contains('nicht brauchbar'));
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.text, contains('noch offen'));
    });

    test('„Abbrechen“ steht in der Antwort', () async {
      seite.aenderung = null;
      await oeffne(null);
      await seite.beendet.future;
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.fehler, isFalse);
      expect(a.text, contains('Abbrechen'));
      expect(a.text, contains('unverändert'));
    });

    test('Ändern mit der Standnummer: übernommen, dann veraltet', () async {
      seite.offenLassen = true;
      await oeffne(_aufgabe('selbsthaltung'));
      final neu = {
        ..._entwurf(_aufgabe('selbsthaltung')),
        'titel': 'Von der KI',
      };
      final a = await rufe(werkzeuge.editorAendern, {
        'entwurf': neu,
        'standnummer': 0,
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Neue Standnummer: 1'));
      expect(seite.stand['titel'], 'Von der KI');

      // Die Lehrkraft ändert, die KI kennt die Nummer noch nicht.
      await seite.lehrkraftAendert(
        (s) => s['aufgabentext'] = 'Von der Lehrkraft',
      );
      final veraltet = await rufe(werkzeuge.editorAendern, {
        'entwurf': neu,
        'standnummer': 1,
      });
      expect(veraltet.fehler, isTrue);
      expect(veraltet.text, contains('Abgewiesen'));
      expect(veraltet.text, contains('jetzt 2'));
      expect(seite.stand['aufgabentext'], 'Von der Lehrkraft');
    });

    test(
      'anlaufschutz: Fehlt er im Entwurf, gilt der bisherige weiter',
      () async {
        seite.offenLassen = true;
        final aufgabe = _aufgabe('selbsthaltung');
        List<Map<String, Object?>> betriebsmittel(Map<String, Object?> j) =>
            (j['betriebsmittel']! as List).cast<Map<String, Object?>>();
        final gesetzt = betriebsmittel(aufgabe).first..['anlaufschutz'] = false;
        final kennzeichen = gesetzt['kennzeichen'];
        await oeffne(aufgabe);

        Future<Antwort> aendere(Map<String, Object?> felder, int nummer) {
          final entwurf = _entwurf(aufgabe);
          entwurf['betriebsmittel'] = [
            for (final b in betriebsmittel(entwurf))
              b['kennzeichen'] == kennzeichen
                  ? ({...b}
                      ..remove('anlaufschutz')
                      ..addAll(felder))
                  : b,
          ];
          return rufe(werkzeuge.editorAendern, {
            'entwurf': entwurf,
            'standnummer': nummer,
          });
        }

        Map<String, Object?> jetzt() =>
            betriebsmittel(seite.stand)
                .singleWhere((b) => b['kennzeichen'] == kennzeichen);

        final a = await aendere({'text': 'Von der KI'}, 0);
        expect(a.fehler, isFalse, reason: a.text);
        expect(jetzt(), containsPair('text', 'Von der KI'));
        expect(jetzt(), containsPair('anlaufschutz', false));
        // Die übrigen Betriebsmittel bleiben, wie der Entwurf sie nennt.
        List<Object?> uebrige(Map<String, Object?> j) => [
          for (final b in betriebsmittel(j))
            if (b['kennzeichen'] != kennzeichen) b,
        ];
        expect(uebrige(seite.stand), uebrige(aufgabe));
        // Auch beim zweiten Mal, und ausdrücklich angegeben gilt der neue Wert.
        final b = await aendere({'text': 'Noch einmal'}, 1);
        expect(b.fehler, isFalse, reason: b.text);
        expect(jetzt(), containsPair('anlaufschutz', false));
        final c = await aendere({'anlaufschutz': true}, 2);
        expect(c.fehler, isFalse, reason: c.text);
        expect(jetzt(), containsPair('anlaufschutz', true));
      },
    );

    test('Ändern ohne standnummer oder ohne entwurf', () async {
      final ohneNummer = await rufe(werkzeuge.editorAendern, {
        'entwurf': <String, Object?>{},
      });
      expect(ohneNummer.fehler, isTrue);
      expect(ohneNummer.text, contains('standnummer'));
      final ohneEntwurf = await rufe(werkzeuge.editorAendern, {
        'standnummer': 0,
      });
      expect(ohneEntwurf.fehler, isTrue);
      expect(ohneEntwurf.text, contains('entwurf'));
    });

    test('nach „Fertig“ weist Ändern ab und nennt den Weg', () async {
      await oeffne(_aufgabe('selbsthaltung'));
      await seite.beendet.future;
      final a = await rufe(werkzeuge.editorAendern, {
        'entwurf': <String, Object?>{},
        'standnummer': 0,
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('elektro_stromlaufplan_editor_lesen'));
    });

    test('das Ende des Profils schließt den Editor ohne Stand', () async {
      seite.offenLassen = true;
      await oeffne(null);
      await seite.halte();
      await werkzeuge.profilEndet('moodle');
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.fehler, isFalse);
      expect(a.text, contains('beendet'));
    });

    test('ein anderes Profil lässt den Editor offen', () async {
      seite.offenLassen = true;
      await oeffne(null);
      await werkzeuge.profilEndet('anderes');
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.text, contains('noch offen'));
    });
  });

  group('elektro_stromlaufplan_pruefen', () {
    for (final name in [
      'selbsthaltung',
      'wendeschuetz',
      'stern-dreieck',
      'wendeschuetz-logo',
    ]) {
      test('das Beispiel $name ist in Ordnung', () async {
        final a = await rufe(werkzeuge.pruefen, {'aufgabe': _aufgabe(name)});
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text.split('\n').first, contains('in Ordnung'));
        expect(a.text, contains('Teillösungen'));
      });
    }

    test(
      'eine Aufgabe ohne Musterlösung und ohne Schalter hat Meldungen',
      () async {
        final json = _aufgabe('selbsthaltung')
          ..remove('musterloesung')
          ..['anzeige'] = <String, Object?>{};
        final a = await rufe(werkzeuge.pruefen, {'aufgabe': json});
        expect(a.fehler, isFalse);
        expect(a.text, matches(RegExp(r'Die Prüfung meldet \d+ Mängel:')));
        expect(a.text, contains('Keine Musterlösung'));
        expect(a.text, contains('anzeige.feedback fehlt'));
        expect(a.text, contains('prüfe erneut'));
      },
    );

    test(
      'ohne Anforderung der Kategorie Sicherheit nennt es die Tatsache',
      () async {
        final json = _aufgabe('selbsthaltung');
        for (final z in (json['anforderungen'] as List).cast<Map>()) {
          if (z['kategorie'] == 'sicherheit') z['kategorie'] = 'funktion';
        }
        final a = await rufe(werkzeuge.pruefen, {'aufgabe': json});
        expect(
          a.text,
          contains('Keine Anforderung der Kategorie „Sicherheit“'),
        );
      },
    );

    test('eine Aufgabe mit zu vielen Betätigungen wird abgewiesen', () async {
      // Jeder Taster verdoppelt die Zustände; die Aufgabe nimmt höchstens zehn.
      // Der Satz „zu groß zum Prüfen“ (Haltekreise) hat seinen Test in
      // plan_bewertung_test.dart: Er braucht einen Kern, der eine Aufgabe mit
      // wenigen Quellen und sehr vielen Zuständen liefert.
      final json = _aufgabe('selbsthaltung');
      final muster = (json['musterloesung'] as Map).cast<String, Object?>();
      final bauteile = (muster['bauteile'] as List).cast<Map>();
      final vorlage = bauteile.firstWhere((b) => b['bmk'] == 'S1');
      final betriebsmittel = (json['betriebsmittel'] as List).cast<Map>();
      for (var i = 0; i < 12; i++) {
        betriebsmittel.add({
          'kennzeichen': 'S${10 + i}',
          'art': 'taster',
          'text': 'zusätzlich',
        });
        bauteile.add({
          ...vorlage,
          'id': 'z$i',
          'bmk': 'S${10 + i}',
          'x': 3000 + 100 * i,
        });
      }
      final a = await rufe(werkzeuge.pruefen, {'aufgabe': json});
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Mehr als 10 Betätigungen'));
    });

    test('ohne aufgabe: die fertige Aufgabe aus dem Editor', () async {
      await oeffne(_aufgabe('wendeschuetz'));
      await seite.beendet.future;
      final a = await rufe(werkzeuge.pruefen);
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('in Ordnung'));
    });

    test('ohne aufgabe und ohne fertigen Stand sagt es, was fehlt', () async {
      final keiner = await rufe(werkzeuge.pruefen);
      expect(keiner.fehler, isTrue);
      expect(keiner.text, contains('es gibt keine'));
      seite.offenLassen = true;
      await oeffne(_aufgabe('selbsthaltung'));
      final offen = await rufe(werkzeuge.pruefen);
      expect(offen.fehler, isTrue);
      expect(offen.text, contains('noch nicht gedrückt'));
    });

    test('eine unlesbare Aufgabe ist ein Fehler mit Stelle', () async {
      final a = await rufe(werkzeuge.pruefen, {
        'aufgabe': <String, Object?>{'titel': 'x'},
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('nicht brauchbar'));
    });
  });

  group('elektro_stromlaufplan_bewerten', () {
    Future<Antwort> bewerte(String beispiel, String loesung) => rufe(
      werkzeuge.bewerten,
      {'aufgabe': _aufgabe(beispiel), 'schaltung': _loesung(beispiel, loesung)},
    );

    test('die Musterlösung bekommt alle Punkte', () async {
      final a = await bewerte('selbsthaltung', 'muster');
      expect(a.fehler, isFalse, reason: a.text);
      final kopf = a.text.split('\n').first;
      final treffer = RegExp(r'^(\d+) von (\d+) Punkten').firstMatch(kopf)!;
      expect(treffer.group(1), treffer.group(2));
      expect(a.text, isNot(contains('✗')));
    });

    test(
      'eine Lösung ohne Selbsthaltung: verletzt, mit Gegenbeispiel',
      () async {
        final a = await bewerte('selbsthaltung', 'ohne-selbsthaltung');
        expect(a.fehler, isFalse);
        expect(a.text, contains('✗'));
        expect(a.text, contains('0. '));
        expect(a.text, contains('1. '));
      },
    );

    test('Formverstöße nennen die Stelle', () async {
      final a = await bewerte('selbsthaltung', 'beschriftung-falsch');
      expect(a.fehler, isFalse);
      expect(a.text, contains('✗'));
      expect(a.text, contains('        - '));
    });

    test('ein Plan mit unbekanntem Bauteil wird mit Grund gemeldet', () async {
      final plan = _loesung('selbsthaltung', 'muster');
      (plan['bauteile'] as List).add({
        'id': 'BX',
        'typ': 'gibt_es_nicht',
        'x': 0,
        'y': 0,
      });
      final a = await rufe(werkzeuge.bewerten, {
        'aufgabe': _aufgabe('selbsthaltung'),
        'schaltung': plan,
      });
      expect(a.fehler, isFalse);
      expect(a.text, startsWith('Plan ungültig:'));
      expect(a.text, contains('gibt_es_nicht'));
    });

    test('ohne aufgabe: die fertige Aufgabe aus dem Editor', () async {
      await oeffne(_aufgabe('selbsthaltung'));
      await seite.beendet.future;
      final a = await rufe(werkzeuge.bewerten, {
        'schaltung': _loesung('selbsthaltung', 'ohne-sicherung'),
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Punkten'));
    });

    test('das Schema nennt bmk und anschluesse, nicht kennzeichen', () {
      final schema = jsonEncode(werkzeuge.bewerten.eingabe.toJson());
      expect(schema, contains('bmk'));
      expect(schema, contains('anschluesse'));
      expect(schema, isNot(contains('kennzeichen?')));
    });

    test('ein Fehler in der Schaltung nennt die Schaltung', () async {
      final a = await rufe(werkzeuge.bewerten, {
        'aufgabe': _aufgabe('selbsthaltung'),
        'schaltung': {'bauteile': 'keine Liste', 'leitungen': []},
      });
      expect(a.fehler, isTrue);
      expect(a.text, startsWith('Die Schaltung ist nicht brauchbar'));
      expect(a.text, isNot(contains('Die Aufgabe')));
    });

    test('ohne schaltung ist es ein Fehler', () async {
      final a = await rufe(werkzeuge.bewerten, {
        'aufgabe': _aufgabe('selbsthaltung'),
      });
      expect(a.fehler, isTrue);
    });
  });

  group('elektro_stromlaufplan_frage', () {
    const vorlageText =
        '<quiz><question type="stack"><stackversion><text>2026101500'
        '</text></stackversion></question></quiz>';

    File vorlage([String text = vorlageText]) =>
        File(p.join(arbeit, 'vorlage.xml'))..writeAsStringSync(text);

    Future<Antwort> frage(Map<String, Object?> argumente) =>
        rufe(werkzeuge.frage, argumente, true);

    Map<String, Object?> normiert(Map<String, Object?> j) =>
        Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'a')).alsJson();

    test('die Frage liegt im Ordner des Plugins und trägt die Aufgabe', () async {
      final aufgabe = _aufgabe('selbsthaltung');
      final a = await frage({'aufgabe': aufgabe, 'vorlage': vorlage().path});
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('fragen_importieren'));
      expect(a.text, isNot(contains('fragen_version_importieren')));
      expect(a.text, isNot(contains('lte Versuche')));
      expect(a.text, contains('31 Punkte'));
      final datei = a.text.split('\n')[1];
      expect(datei, endsWith('.xml'));
      // Relativ zum Arbeitsordner: ein absoluter Pfad trüge den Benutzernamen.
      expect(p.isRelative(datei), isTrue, reason: datei);
      final wurzel = Directory(arbeit).resolveSymbolicLinksSync();
      expect(a.text, isNot(contains(wurzel)));
      final xml = File(p.join(wurzel, datei)).readAsStringSync();
      expect(xml, contains('2026101500'));
      expect(xml, contains('<name>ans1</name>'));
      expect(aufgabeAusStackXml(xml).alsJson(), normiert(aufgabe));
    });

    test(
      'eine Aufgabe mit Mängeln wird abgelehnt und nichts geschrieben',
      () async {
        final aufgabe = _aufgabe('selbsthaltung')..remove('musterloesung');
        aufgabe['anforderungen'] = [
          ...(aufgabe['anforderungen'] as List),
          {'id': 'stabil', 'art': 'immer', 'ausdruck': 'Q1', 'punkte': 1},
        ];
        final a = await frage({'aufgabe': aufgabe, 'vorlage': vorlage().path});
        expect(a.fehler, isTrue);
        expect(a.text, contains('Die Prüfung meldet'));
        expect(a.text, contains('stabil'));
        expect(
          Directory(p.join(arbeit, 'plugin-elektro'))
              .listSync()
              .whereType<File>(),
          isEmpty,
        );
      },
    );

    test('ohne aufgabe: die fertige Aufgabe aus dem Editor', () async {
      await oeffne(_aufgabe('selbsthaltung'));
      await seite.beendet.future;
      final a = await frage({'vorlage': vorlage().path});
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('fragen_importieren'));
    });

    test('ohne aufgabe und ohne Editor sagt es, was zu tun ist', () async {
      final a = await frage({'vorlage': vorlage().path});
      expect(a.fehler, isTrue);
      expect(a.text, contains('Gib stattdessen „aufgabe“ an.'));
    });

    test('der Aufgabentext kommt über den Editor', () async {
      final a = await frage({
        'aufgabe': _aufgabe('selbsthaltung'),
        'vorlage': vorlage().path,
        'aufgabentext': '<p>Zeichne die <b>Schaltung</b>.</p>',
      });
      final datei = File(
        p.join(
          Directory(arbeit).resolveSymbolicLinksSync(),
          a.text.split('\n')[1],
        ),
      );
      expect(
        datei.readAsStringSync(),
        contains('<p>Zeichne die <b>Schaltung</b>.</p>'),
      );
    });

    test('neue Version: Sachnummer und Bezug der Frage in Moodle', () async {
      final aufgabe = _aufgabe('selbsthaltung');
      final erste = await frage({
        'aufgabe': aufgabe,
        'vorlage': vorlage().path,
      });
      final wurzel = Directory(arbeit).resolveSymbolicLinksSync();
      // So exportiert Moodle über moocp: Kennung im Kommentar.
      final export = File(p.join(wurzel, erste.text.split('\n')[1]))
          .readAsStringSync()
          .replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n')
          .replaceFirst(
            RegExp(r'<idnumber>[^<]*</idnumber>'),
            '<idnumber>alte-nummer</idnumber>',
          )
          // In Moodle geändert; die neue Version behält ihn.
          .replaceFirst(
            '<penalty>0.1</penalty>',
            '<penalty>0.2500000</penalty>',
          );
      final neu = {...aufgabe, 'titel': 'Neuer Titel'};
      final a = await frage({'aufgabe': neu, 'vorlage': vorlage(export).path});
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Sachnummer alte-nummer'));
      expect(a.text, contains('fragen_version_importieren'));
      // Der Titel geht nicht in die Bewertung ein.
      expect(a.text, contains(alteVersucheBleiben));
      expect(a.text, contains('18214'));
      final xml = File(p.join(wurzel, a.text.split('\n')[1]))
          .readAsStringSync();
      expect(xml, contains('<!-- question: 18214  -->'));
      expect(aufgabeAusStackXml(xml).titel, 'Neuer Titel');
      expect(xml, contains('<penalty>0.25</penalty>'));

      final anders = await frage({
        'aufgabe': {
          ...aufgabe,
          'anforderungen': [
            for (final x in aufgabe['anforderungen']! as List)
              {...x as Map<String, Object?>, 'text': 'Anders gesagt.'},
          ],
        },
        'vorlage': vorlage(export).path,
      });
      expect(anders.fehler, isFalse, reason: anders.text);
      expect(anders.text, isNot(contains(alteVersucheBleiben)));
      expect(
        anders.text,
        contains(
          warnungAlteVersuche(
            'Geändert ist etwas, das zur Bewertung oder ihrer Rückmeldung '
            'gehören kann: „anforderungen“.',
          ),
        ),
      );
    });

    for (final logikZuerst in [true, false]) {
      test('Kategorie mit beiden Aufgabenarten, Logikaufgabe '
          '${logikZuerst ? 'zuerst' : 'zuletzt'}', () async {
        final aufgabe = _aufgabe('selbsthaltung');
        final erste = await frage({
          'aufgabe': aufgabe,
          'vorlage': vorlage().path,
        });
        final wurzel = Directory(arbeit).resolveSymbolicLinksSync();
        const logik =
            '<!-- question: 7  -->\n<question type="stack">'
            '<idnumber>logik</idnumber><questionvariables><text>'
            '/* ELEKTRO_LOGIKAUFGABE {} */</text></questionvariables>'
            '</question>\n';
        final eigene = File(p.join(wurzel, erste.text.split('\n')[1]))
            .readAsStringSync()
            .replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n');
        final kategorie = File(p.join(arbeit, 'kategorie-3.xml'))
          ..writeAsStringSync(
            logikZuerst
                ? eigene.replaceFirst('<quiz>\n', '<quiz>\n$logik')
                : eigene.replaceFirst('</quiz>', '$logik</quiz>'),
          );

        final gelesen = await rufe(werkzeuge.lesen, {
          'datei': kategorie.path,
        }, true);
        expect(gelesen.fehler, isFalse, reason: gelesen.text);
        expect(gelesen.text, contains(aufgabe['titel'] as String));

        final a = await frage({'aufgabe': aufgabe, 'vorlage': kategorie.path});
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('nächste Version der Frage 18214'));

        final offen = await rufe(werkzeuge.editor, {
          'datei': kategorie.path,
        }, true);
        expect(offen.fehler, isFalse, reason: offen.text);
        await seite.beendet.future;
      });
    }

    test('neue Version einer Frage ohne Engine-Nummer: Abgaben ab 0', () async {
      final aufgabe = _aufgabe('selbsthaltung');
      final erste = await frage({
        'aufgabe': aufgabe,
        'vorlage': vorlage().path,
      });
      final wurzel = Directory(arbeit).resolveSymbolicLinksSync();
      final export = File(p.join(wurzel, erste.text.split('\n')[1]))
          .readAsStringSync()
          .replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n')
          .replaceFirst('\n${neuerEngineStand(null).fragenvariablen}', '');
      final a = await frage({
        'aufgabe': aufgabe,
        'vorlage': vorlage(export).path,
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(
        File(p.join(wurzel, a.text.split('\n')[1])).readAsStringSync(),
        contains('lk_engine: $aktuelleEngine;\nlk_abgaben_ab: 0;'),
      );
    });

    test('weist eine Vorlage außerhalb ab und schreibt nichts', () async {
      final fremd = File(p.join(temp.path, 'fremd.xml'))
        ..writeAsStringSync(vorlageText);
      final a = await frage({
        'aufgabe': _aufgabe('selbsthaltung'),
        'vorlage': fremd.path,
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('außerhalb'));
      expect(Directory(p.join(arbeit, 'plugin-elektro')).listSync(), isEmpty);
    });

    test('ohne vorlage, ohne Zugang, ohne STACK-Version', () async {
      final ohne = await frage({'aufgabe': _aufgabe('selbsthaltung')});
      expect(ohne.fehler, isTrue);
      expect(ohne.text, contains('vorlage fehlt'));
      final keinZugang = await rufe(werkzeuge.frage, {
        'aufgabe': _aufgabe('selbsthaltung'),
        'vorlage': vorlage().path,
      });
      expect(keinZugang.fehler, isTrue);
      expect(keinZugang.text, contains('Zugang'));
      final keineVersion = await frage({
        'aufgabe': _aufgabe('selbsthaltung'),
        'vorlage': vorlage('<quiz/>').path,
      });
      expect(keineVersion.fehler, isTrue);
      expect(keineVersion.text, contains('STACK-Version'));
    });

    test(
      'eine Aufgabe, die keine Frage ergibt, wird mit Grund gemeldet',
      () async {
        final ohneMuster = _aufgabe('selbsthaltung')..remove('musterloesung');
        final a = await frage({
          'aufgabe': ohneMuster,
          'vorlage': vorlage().path,
        });
        expect(a.fehler, isTrue);
        expect(a.text, contains('Keine Musterlösung hinterlegt.'));
        expect(Directory(p.join(arbeit, 'plugin-elektro')).listSync(), isEmpty);
      },
    );

    test('Hinweis, dass Vollbild nur im Element wirkt', () async {
      Future<Antwort> mit(bool vollbild) => frage({
        'aufgabe': {
          ..._aufgabe('selbsthaltung'),
          'anzeige': {
            'feedback': true,
            'musterloesung': false,
            'export': true,
            'vollbild': vollbild,
          },
        },
        'vorlage': vorlage().path,
      });
      final a = await mit(true);
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('anzeige.vollbild wirkt nur im Element'));
      expect((await mit(false)).text, isNot(contains('Vollbild')));
    });
  });

  group('elektro_stromlaufplan_element', () {
    Future<Antwort> element(Map<String, Object?> argumente) =>
        rufe(werkzeuge.element, argumente, true);

    Map<String, Object?> mitAnzeige(Map<String, Object?> j, bool export) => {
      ...j,
      'anzeige': {
        'feedback': true,
        'musterloesung': false,
        'export': export,
        'zwischenablage': true,
      },
    };

    /// Die Dateien in `dateien/` eines Ordners.
    List<String> dateien(String ordner) => [
      for (final f in Directory(p.join(ordner, 'dateien')).listSync())
        p.basename(f.path),
    ]..sort();

    String eigener() =>
        Directory(p.join(arbeit, 'plugin-elektro')).resolveSymbolicLinksSync();

    test(
      'eine Aufgabe mit Mängeln wird abgelehnt und nichts geschrieben',
      () async {
        final aufgabe = _aufgabe('selbsthaltung');
        aufgabe['anforderungen'] = [
          ...(aufgabe['anforderungen'] as List),
          {'id': 'stabil', 'art': 'immer', 'ausdruck': 'Q1', 'punkte': 1},
        ];
        final a = await element({'aufgabe': aufgabe});
        expect(a.fehler, isTrue);
        expect(a.text, contains('Die Prüfung meldet'));
        expect(a.text, contains('stabil'));
        expect(
          Directory(p.join(arbeit, 'plugin-elektro', 'dateien')).existsSync(),
          isFalse,
        );
      },
    );

    test('die Dateien liegen im Ordner des Plugins, der Ausschnitt ist da', () async {
      final a = await element({'aufgabe': _aufgabe('selbsthaltung')});
      expect(a.fehler, isFalse, reason: a.text);
      expect(dateien(eigener()), [
        'motorsteuerung-mit-selbsthaltung-bauteile.svg',
        'motorsteuerung-mit-selbsthaltung-vorlage.svg',
        'motorsteuerung-mit-selbsthaltung.html',
      ]);
      // Relativ zum Arbeitsordner: ein absoluter Pfad trüge den Benutzernamen.
      expect(a.text, contains('insgesamt 3 Dateien'));
      expect(
        a.text,
        contains(
          p.join(
            'plugin-elektro',
            'dateien',
            'motorsteuerung-mit-selbsthaltung.html',
          ),
        ),
      );
      expect(
        a.text,
        isNot(contains(Directory(arbeit).resolveSymbolicLinksSync())),
      );
      expect(a.text, contains('<iframe sandbox="allow-scripts" '));
      expect(a.text, contains('ab-nur-drucken'));
      expect(a.text, contains('Die Datei liegt im eigenen Ordner des Plugins'));
      expect(
        a.text,
        contains(
          'Lernende können die Datei lesen, auch Musterlösung, Anforderungen '
          'und Gegenproben.',
        ),
      );
      expect(a.text, isNot(contains('code_ausnahme')));
      // Die Datei trägt die vollständige Aufgabe.
      final html = File(
        p.join(eigener(), 'dateien', 'motorsteuerung-mit-selbsthaltung.html'),
      ).readAsStringSync();
      expect(aufgabeAusElement(html).titel, 'Motorsteuerung mit Selbsthaltung');
      expect(html, contains('"gegenproben"'));
    });

    test(
      'mit ordner: in dateien/ dieses Ordners, eine Datei wird ersetzt',
      () async {
        final ziel = Directory(p.join(arbeit, 'kurs', 'seite'))
          ..createSync(recursive: true);
        File(
            p.join(
              ziel.path,
              'dateien',
              'motorsteuerung-mit-selbsthaltung.html',
            ),
          )
          ..createSync(recursive: true)
          ..writeAsStringSync('alt');
        final a = await element({
          'aufgabe': _aufgabe('selbsthaltung'),
          'ordner': p.join('kurs', 'seite'),
        });
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('Der Ordner ist „${p.join('kurs', 'seite')}“'));
        expect(dateien(ziel.path), hasLength(3));
        expect(
          File(
            p.join(
              ziel.path,
              'dateien',
              'motorsteuerung-mit-selbsthaltung.html',
            ),
          ).readAsStringSync(),
          startsWith('<!DOCTYPE html>'),
        );
        expect(Directory(p.join(arbeit, 'plugin-elektro')).listSync(), isEmpty);
      },
    );

    test(
      'ein genannter Ordner dateien steht für seinen Elternordner',
      () async {
        final ziel = Directory(p.join(arbeit, 'kurs', 'seite'))
          ..createSync(recursive: true);
        Directory(p.join(ziel.path, 'dateien')).createSync();
        final a = await element({
          'aufgabe': _aufgabe('selbsthaltung'),
          'ordner': p.join('kurs', 'seite', 'dateien'),
        });
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('Der Ordner ist „${p.join('kurs', 'seite')}“'));
        expect(dateien(ziel.path), hasLength(3));
        expect(
          Directory(p.join(ziel.path, 'dateien', 'dateien')).existsSync(),
          isFalse,
        );
      },
    );

    test(
      'ein Ordner außerhalb wird abgewiesen, nichts wird geschrieben',
      () async {
        final fremd = Directory(p.join(temp.path, 'fremd'))..createSync();
        final a = await element({
          'aufgabe': _aufgabe('selbsthaltung'),
          'ordner': fremd.path,
        });
        expect(a.fehler, isTrue);
        expect(a.text, contains('außerhalb'));
        expect(fremd.listSync(), isEmpty);
        expect(Directory(p.join(arbeit, 'plugin-elektro')).listSync(), isEmpty);
      },
    );

    test('export und vollbild: der Hinweis auf die Codeausnahme', () async {
      final a = await element({
        'aufgabe': {
          ...mitAnzeige(_aufgabe('selbsthaltung'), true),
          'anzeige': {
            'feedback': true,
            'musterloesung': false,
            'export': true,
            'zwischenablage': true,
            'vollbild': true,
          },
        },
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('allow-downloads'));
      expect(a.text, contains('allowfullscreen'));
      expect(a.text, contains('code_ausnahme'));
    });

    test('mit_abgabe: das Element gibt ab und bleibt dabei', () async {
      Future<Antwort> erzeuge(
        Map<String, Object?> weitere, {
        String name = 'mit',
        bool zwischenablage = false,
        bool export = false,
      }) {
        final ordner = Directory(p.join(arbeit, name))..createSync();
        return element({
          'aufgabe': {
            ..._aufgabe('selbsthaltung'),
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

    test('ohne aufgabe: die fertige Aufgabe aus dem Editor', () async {
      await oeffne(_aufgabe('selbsthaltung'));
      await seite.beendet.future;
      final a = await element({});
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Motorsteuerung mit Selbsthaltung'));
      expect(dateien(eigener()), hasLength(3));
    });

    test('ohne aufgabe und ohne Editor sagt es, was zu tun ist', () async {
      final a = await element({});
      expect(a.fehler, isTrue);
      expect(a.text, contains('Gib stattdessen „aufgabe“ an.'));
    });

    test('ohne Zugang zum Arbeitsordner wird nichts geschrieben', () async {
      final a = await rufe(werkzeuge.element, {
        'aufgabe': _aufgabe('selbsthaltung'),
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('Zugang'));
    });

    test(
      'eine Aufgabe, die kein Element ergibt, wird mit Grund gemeldet',
      () async {
        final ohneTitel = _aufgabe('selbsthaltung')..remove('titel');
        final b = await element({'aufgabe': ohneTitel});
        expect(b.fehler, isTrue);
        expect(b.text, contains('titel fehlt'));
        expect(Directory(p.join(arbeit, 'plugin-elektro')).listSync(), isEmpty);
      },
    );
  });

  group('der Text über dem Editor beim Ändern', () {
    const vorlageText =
        '<quiz><question type="stack"><stackversion><text>2026101500'
        '</text></stackversion></question></quiz>';
    const bisher = 'Erster Satz.\n\nZweiter Satz.';
    const geaendert = 'Erster Satz.\n\nEin anderer zweiter Satz.';

    String wurzel() => Directory(arbeit).resolveSymbolicLinksSync();

    Map<String, Object?> mitText(String text) => {
      ..._aufgabe('selbsthaltung'),
      'aufgabentext': text,
    };

    String lies(Antwort a) =>
        File(p.join(wurzel(), a.text.split('\n')[1])).readAsStringSync();

    Future<Antwort> frage(Map<String, Object?> argumente) async {
      final a = await rufe(werkzeuge.frage, argumente, true);
      expect(a.fehler, isFalse, reason: a.text);
      return a;
    }

    /// Die XML, wie moocp sie aus Moodle liest: mit der Kennung der Frage,
    /// der Text über dem Editor durch [ueber] verändert.
    Future<String> export(String feld, [String Function(String)? ueber]) async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(vorlageText);
      var xml = lies(
        await frage({'aufgabe': mitText(feld), 'vorlage': vorlage.path}),
      ).replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n');
      if (ueber != null) xml = ueber(xml);
      return (File(p.join(arbeit, 'frage.xml'))..writeAsStringSync(xml)).path;
    }

    String elementIn(String ordner) =>
        Directory(p.join(ordner, 'dateien'))
            .listSync()
            .map((f) => f.path)
            .singleWhere((f) => f.endsWith('.html'));

    String inMoodle(String xml) => xml.replaceFirst(
      '<p>Zweiter Satz.</p>',
      '<p>Zweiter Satz, in Moodle ergänzt.</p>',
    );

    test('unverändert: aus dem geänderten Feld neu geschrieben', () async {
      final datei = await export(
        bisher,
        // So speichert ein Editor von Moodle denselben Text.
        (x) => x.replaceFirst(
          '<p>Erster Satz.</p>\n',
          '<p dir="ltr">Erster&nbsp;Satz.</p>\r\n',
        ),
      );
      final gelesen = await rufe(werkzeuge.lesen, {'datei': datei}, true);
      expect(gelesen.text, contains('entspricht dem Feld aufgabentext'));
      final a = await frage({'aufgabe': mitText(geaendert), 'vorlage': datei});
      expect(a.text, contains('aus dem Feld neu geschrieben'));
      expect(
        lies(a),
        contains('<p>Erster Satz.</p>\n<p>Ein anderer zweiter Satz.</p>'),
      );
    });

    test('in Moodle geändert: bleibt, und die Antwort sagt es', () async {
      final datei = await export(bisher, inMoodle);
      final gelesen = await rufe(werkzeuge.lesen, {'datei': datei}, true);
      expect(gelesen.text, contains('weicht vom Feld aufgabentext ab'));
      expect(gelesen.text, contains('Zweiter Satz, in Moodle ergänzt.'));
      final a = await frage({'aufgabe': mitText(geaendert), 'vorlage': datei});
      expect(a.text, contains('unverändert übernommen'));
      expect(a.text, contains('Zweiter Satz, in Moodle ergänzt.'));
      expect(lies(a), contains('<p>Zweiter Satz, in Moodle ergänzt.</p>'));
      expect(lies(a), isNot(contains('<p>Ein anderer zweiter Satz.</p>')));
    });

    test('mit Parameter aufgabentext: ersetzt', () async {
      final datei = await export(bisher, inMoodle);
      final a = await frage({
        'aufgabe': mitText(geaendert),
        'vorlage': datei,
        'aufgabentext': '<p>Von der KI.</p>',
      });
      expect(a.text, contains('durch den Parameter aufgabentext ersetzt'));
      expect(a.text, contains('wich vom Feld ab'));
      expect(lies(a), contains('<p>Von der KI.</p>'));
      expect(lies(a), isNot(contains('in Moodle ergänzt')));
    });

    test('ältere Frage mit einem Absatz gilt als erzeugt', () async {
      final datei = await export(
        bisher,
        (x) => x.replaceFirst(
          '<p>Erster Satz.</p>\n<p>Zweiter Satz.</p>',
          '<p>$bisher</p>',
        ),
      );
      final a = await frage({'aufgabe': mitText(geaendert), 'vorlage': datei});
      expect(a.text, contains('aus dem Feld neu geschrieben'));
    });

    test(
      'Bilder des Texts wandern mit, Text unter dem Editor wird genannt',
      () async {
        final datei = await export(
          bisher,
          (x) => inMoodle(x)
              .replaceFirst(
                'ergänzt.</p>',
                'ergänzt.</p><p><img src="@@PLUGINFILE@@/anlage%201.png"></p>',
              )
              .replaceFirst(
                '[[/jsxgraph]]</div>',
                '[[/jsxgraph]]</div><p>Hinweis darunter</p>',
              )
              .replaceFirst(
                '</text>\n      <file ',
                '</text>\n      <file name="anlage 1.png" path="/" '
                    'encoding="base64">QUJD</file>\n      <file ',
              ),
        );
        final a = await frage({'aufgabe': mitText(bisher), 'vorlage': datei});
        expect(a.text, contains('Hinweis darunter'));
        expect(
          lies(a),
          contains('name="anlage 1.png" path="/" encoding="base64">QUJD'),
        );
      },
    );

    test('eigener Inhalt in der Papierfassung wird genannt, eine geänderte '
        'Aufgabe nicht', () async {
      final neu = {
        ...mitText(geaendert),
        'titel': 'Ganz andere Anlage',
        'betriebsmittel': [
          for (final (i, b)
              in (_aufgabe('selbsthaltung')['betriebsmittel'] as List)
                  .cast<Map<String, Object?>>()
                  .indexed)
            if (i == 0) {...b, 'text': 'Neue Bedeutung'} else b,
        ],
      };
      final ohne = await frage({
        'aufgabe': neu,
        'vorlage': await export(bisher),
      });
      expect(lies(ohne), contains('Neue Bedeutung'));
      expect(ohne.text, isNot(contains('Papierfassung')));
      final mit = await frage({
        'aufgabe': neu,
        'vorlage': await export(
          bisher,
          (x) => x.replaceFirst(
            '<p><strong>Bauteile</strong>',
            '<p>Name: ____</p><p><img src="@@PLUGINFILE@@/a.png"></p>'
                '<p><strong>Bauteile</strong>',
          ),
        ),
      });
      expect(
        mit.text,
        allOf(
          contains('Papierfassung'),
          contains('Name: ____'),
          contains('a.png'),
          isNot(contains('Bauteile')),
        ),
      );
    });

    test('Editor mit datei nennt den abweichenden Text', () async {
      final datei = await export(bisher, inMoodle);
      final a = await rufe(werkzeuge.editor, {'datei': datei}, true);
      expect(a.text, contains('Zweiter Satz, in Moodle ergänzt.'));
      await seite.geoeffnet.future;
      await seite.beendet.future;
    });

    /// Ein Element in einem Ordner, wie moocp eine Textseite liest.
    Future<String> legeSeite(String ueber) async {
      final ordner = Directory(p.join(arbeit, 'cm-1'))..createSync();
      final a = await rufe(werkzeuge.element, {
        'aufgabe': mitText(bisher),
        'ordner': ordner.path,
      }, true);
      final rahmen = a.text
          .split('\n')
          .skipWhile((z) => !z.startsWith('<iframe'))
          .takeWhile((z) => !z.startsWith('Der Rahmen im Text'))
          .join('\n');
      File(p.join(ordner.path, 'page.html'))
          .writeAsStringSync('$ueber\n$rahmen');
      return ordner.path;
    }

    test('Element: Text der Seite wird verglichen, nie geschrieben', () async {
      final ordner = await legeSeite('<p>Zeichne den Plan.</p>');
      final gelesen = await rufe(werkzeuge.lesen, {
        'datei': elementIn(ordner),
      }, true);
      expect(gelesen.text, contains('weicht vom Feld aufgabentext ab'));
      expect(gelesen.text, contains('Zeichne den Plan.'));
      expect(gelesen.text, isNot(contains('Druckfassung')));
      final a = await rufe(werkzeuge.element, {
        'aufgabe': mitText(geaendert),
        'ordner': ordner,
      }, true);
      expect(a.text, contains('schreibt das Plugin nicht'));
      expect(a.text, contains('druckt Moodle aus dem Text über dem Rahmen'));
      expect(a.text, contains('<p>Ein anderer zweiter Satz.</p>'));
    });

    test('Element: Text der Seite mit Adressen im Entwurfsbereich', () async {
      final ordner = await legeSeite('<p>Zeichne den Plan.</p>');
      // So liest moocp eine Seite aus dem Formular von Moodle.
      final page = File(p.join(ordner, 'page.html'));
      page.writeAsStringSync(
        page.readAsStringSync().replaceAll(
          '@@PLUGINFILE@@/',
          'https://moodle.example/draftfile.php/5/user/draft/123/',
        ),
      );
      final gelesen = await rufe(werkzeuge.lesen, {
        'datei': elementIn(ordner),
      }, true);
      expect(gelesen.text, isNot(contains('sehe ich nicht')));
      expect(gelesen.text, contains('Zeichne den Plan.'));
      final a = await rufe(werkzeuge.element, {
        'aufgabe': mitText(geaendert),
        'ordner': ordner,
      }, true);
      expect(a.text, isNot(contains('sehe ich nicht')));
      expect(a.text, contains('druckt Moodle aus dem Text über dem Rahmen'));
    });

    test('Element: geänderte Druckfassung bleibt, Parameter ersetzt', () async {
      final ordner = await legeSeite(aufgabentextAlsHtml(bisher));
      final datei = File(p.join(ordner, 'page.html'));
      datei.writeAsStringSync(
        datei.readAsStringSync().replaceFirst(
          'd-print-block">\n',
          'd-print-block">\n<p>Erster Satz für den Druck.</p>\n',
        ),
      );
      final a = await rufe(werkzeuge.element, {
        'aufgabe': mitText(geaendert),
        'ordner': ordner,
      }, true);
      expect(a.text, contains('Er weicht vom Feld aufgabentext ab'));
      expect(a.text, contains('unverändert übernommen'));
      final ausschnitt = a.text.split('Der Rahmen im Text').first;
      expect(ausschnitt, contains('<p>Erster Satz für den Druck.</p>'));
      expect(ausschnitt, isNot(contains('<p>Ein anderer zweiter Satz.</p>')));
      final b = await rufe(werkzeuge.element, {
        'aufgabe': mitText(geaendert),
        'ordner': ordner,
        'aufgabentext': '<p>Neu gedruckt.</p>',
      }, true);
      expect(b.text, contains('<p>Neu gedruckt.</p>'));
      expect(b.text, isNot(contains('für den Druck.</p>\n<p><strong>')));
    });

    test('Element: ein doppelt gedruckter Aufgabentext entfällt in der '
        'Druckfassung', () async {
      final text = aufgabentextAlsHtml(bisher);
      final ordner = await legeSeite('<h4>Auftrag</h4>\n$text');
      final page = File(p.join(ordner, 'page.html'));
      // So schrieben es frühere Fassungen des Plugins.
      page.writeAsStringSync(
        page.readAsStringSync().replaceFirst(
          'd-print-block">\n',
          'd-print-block">\n$text\n',
        ),
      );
      final a = await rufe(werkzeuge.element, {
        'aufgabe': mitText(bisher),
        'ordner': ordner,
      }, true);
      final ausschnitt = a.text.split('Der Rahmen im Text').first;
      expect(ausschnitt, isNot(contains('Erster Satz.')));
      expect(a.text, contains('druckt Moodle aus dem Text über dem Rahmen'));
      expect(a.text, isNot(contains('Fehlt er auf der Seite')));
    });

    test(
      'Element: steht der Aufgabentext nur im Druck, bleibt er dort',
      () async {
        final ordner = await legeSeite('');
        final page = File(p.join(ordner, 'page.html'));
        page.writeAsStringSync(
          page.readAsStringSync().replaceFirst(
            'd-print-block">\n',
            'd-print-block">\n${aufgabentextAlsHtml(bisher)}\n',
          ),
        );
        final a = await rufe(werkzeuge.element, {
          'aufgabe': mitText(geaendert),
          'ordner': ordner,
        }, true);
        final ausschnitt = a.text.split('Der Rahmen im Text').first;
        expect(ausschnitt, contains('<p>Ein anderer zweiter Satz.</p>'));
        expect(a.text, contains('nicht gleich über dem Rahmen'));
      },
    );

    test(
      'Element ohne Seite daneben: die Grenze steht in der Antwort',
      () async {
        final ordner = Directory(p.join(arbeit, 'cm-2'))..createSync();
        final neu = await rufe(werkzeuge.element, {
          'aufgabe': mitText(bisher),
          'ordner': ordner.path,
        }, true);
        expect(neu.text, isNot(contains('sehe ich nicht')));
        // Der Aufgabentext steht einmal da: als Text für die Seite.
        final text = aufgabentextAlsHtml(bisher);
        expect(text.allMatches(neu.text), hasLength(1));
        expect(neu.text, contains('setz ihn vor den Rahmen:\n$text'));
        final a = await rufe(werkzeuge.lesen, {
          'datei': elementIn(ordner.path),
        }, true);
        expect(a.text, contains('sehe ich nicht'));
      },
    );
  });

  group('elektro_stromlaufplan_lesen und Editor mit datei', () {
    const vorlageText =
        '<quiz><question type="stack"><stackversion><text>2026101500'
        '</text></stackversion></question></quiz>';

    String wurzel() => Directory(arbeit).resolveSymbolicLinksSync();

    /// Legt die Frage zu [aufgabe] ab und gibt den Pfad ihrer XML zurück,
    /// relativ zum Arbeitsordner.
    Future<String> frageDatei(Map<String, Object?> aufgabe) async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(vorlageText);
      final a = await rufe(werkzeuge.frage, {
        'aufgabe': aufgabe,
        'vorlage': vorlage.path,
      }, true);
      expect(a.fehler, isFalse, reason: a.text);
      return a.text.split('\n')[1];
    }

    Future<String> elementDatei(Map<String, Object?> aufgabe) async {
      final a = await rufe(werkzeuge.element, {'aufgabe': aufgabe}, true);
      expect(a.fehler, isFalse, reason: a.text);
      return Directory(p.join(wurzel(), 'plugin-elektro', 'dateien'))
          .listSync()
          .map((f) => f.path)
          .singleWhere((f) => f.endsWith('selbsthaltung.html'));
    }

    Future<Antwort> lesen(Map<String, Object?> argumente) =>
        rufe(werkzeuge.lesen, argumente, true);

    Map<String, Object?> json(Antwort a) {
      const marke = 'Stromlaufplanaufgabe (JSON):\n';
      return (jsonDecode(
        a.text.substring(a.text.indexOf(marke) + marke.length),
      ) as Map).cast();
    }

    Future<Antwort> editorMitDatei(
      String datei,
      Map<String, Object?> Function(Map<String, Object?>) aenderung,
    ) async {
      seite.aenderung = aenderung;
      final a = await rufe(werkzeuge.editor, {'datei': datei}, true);
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Standnummer 0'));
      await seite.geoeffnet.future;
      await seite.beendet.future;
      return rufe(werkzeuge.editorLesen);
    }

    test('ohne Engine-Nummer nennen lesen und Editor es', () async {
      final aufgabe = _aufgabe('selbsthaltung');
      final frage = File(p.join(wurzel(), await frageDatei(aufgabe)));
      final element = File(await elementDatei(aufgabe));
      for (final datei in [frage, element]) {
        final aktuell = await lesen({'datei': datei.path});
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

        final gelesen = await lesen({'datei': datei.path});
        expect(gelesen.text, contains('(ohne Nummer)'));
        expect(gelesen.text, contains('elektro_engine_pruefen'));
      }

      seite.offenLassen = true;
      final offen = await rufe(werkzeuge.editor, {'datei': element.path}, true);
      expect(offen.text, contains('elektro_engine_pruefen'));
      await seite.geoeffnet.future;
    });

    test('liest die Aufgabe aus der Frage und aus dem Element', () async {
      final aufgabe = _aufgabe('selbsthaltung');
      final normiert = Stromlaufplanaufgabe.ausJson(
        JsonObjekt.von(aufgabe, 'a'),
      ).alsJson();
      final frage = await lesen({'datei': await frageDatei(aufgabe)});
      expect(frage.fehler, isFalse, reason: frage.text);
      expect(frage.text, contains('STACK-Frage'));
      expect(json(frage), normiert);
      final element = await lesen({'datei': await elementDatei(aufgabe)});
      expect(element.fehler, isFalse, reason: element.text);
      expect(element.text, contains('Element'));
      expect(json(element), normiert);
    });

    test('eine Datei anderer Art, eine fehlende und eine fremde', () async {
      final txt = File(p.join(arbeit, 'x.txt'))..writeAsStringSync('x');
      final a = await lesen({'datei': txt.path});
      expect(a.fehler, isTrue);
      expect(a.text, contains('XML-Datei'));
      expect((await lesen({'datei': 'gibt-es-nicht.xml'})).fehler, isTrue);
      expect((await lesen({})).fehler, isTrue);
      final fremd = File(p.join(temp.path, 'fremd.xml'))
        ..writeAsStringSync(vorlageText);
      final b = await lesen({'datei': fremd.path});
      expect(b.fehler, isTrue);
      expect(b.text, contains('außerhalb'));
    });

    test('nur Form geändert: kurze Antwort, Frage ohne Vorlage', () async {
      final datei = await frageDatei(_aufgabe('selbsthaltung'));
      final a = await editorMitDatei(
        datei,
        (s) => {...s, 'titel': 'Anders benannt'},
      );
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('nur Titel'));
      expect(a.text, contains('Die Anforderungen sind unverändert'));
      expect(a.text, isNot(contains('Stromlaufplanaufgabe (JSON)')));
      final frage = await rufe(werkzeuge.frage, {}, true);
      expect(frage.fehler, isFalse, reason: frage.text);
      final neu = File(p.join(wurzel(), frage.text.split('\n')[1]));
      expect(
        aufgabeAusStackXml(neu.readAsStringSync()).titel,
        'Anders benannt',
      );
      expect(
        frage.text,
        contains('Sachnummer'),
        reason: 'die Frage ist eine neue Version der gelesenen',
      );
    });

    test('Musterlösung anders gelegt, gleiches Verhalten', () async {
      final datei = await frageDatei(_aufgabe('selbsthaltung'));
      final a = await editorMitDatei(datei, (s) {
        final neu = jsonDecode(jsonEncode(s)) as Map<String, Object?>;
        final m = (neu['musterloesung'] as Map).cast<String, Object?>();
        // Alles gleich weit nach rechts: dieselbe Schaltung, anders gelegt.
        for (final b in (m['bauteile'] as List).cast<Map>()) {
          b['x'] = (b['x'] as num) + 20;
        }
        for (final l in (m['leitungen'] as List).cast<Map>()) {
          l['punkte'] = [
            for (final pt in (l['punkte'] as List).cast<List>())
              [(pt[0] as num) + 20, pt[1]],
          ];
        }
        return neu;
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('anders gebaut oder gelegt'));
      expect(a.text, contains('verhält sich'));
      expect(a.text, isNot(contains('Stromlaufplanaufgabe (JSON)')));
    });

    test('Musterlösung mit anderem Verhalten: Ablauf, kein Freigabe', () async {
      final datei = await frageDatei(_aufgabe('selbsthaltung'));
      final falsch = _loesung('selbsthaltung', 'ohne-selbsthaltung');
      final a = await editorMitDatei(
        datei,
        (s) => {...s, 'musterloesung': falsch},
      );
      expect(a.fehler, isFalse, reason: a.text);
      final text = a.text;
      if (text.contains('Die Prüfung meldet')) {
        // Die Anforderungen lehnen die neue Musterlösung schon selbst ab.
        expect(text, contains('Stromlaufplanaufgabe (JSON)'));
      } else {
        expect(text, contains('verhält sich anders'));
        expect(text, contains('S1 drücken'));
      }
      final frage = await rufe(werkzeuge.frage, {}, true);
      expect(frage.fehler, isTrue);
      expect(frage.text, contains('nicht geprüft'));
    });

    test('Betriebsmittel geändert: die betroffenen Anforderungen', () async {
      final datei = await frageDatei(_aufgabe('selbsthaltung'));
      final a = await editorMitDatei(datei, (s) {
        final neu = jsonDecode(jsonEncode(s)) as Map<String, Object?>;
        for (final b in (neu['betriebsmittel'] as List).cast<Map>()) {
          if (b['kennzeichen'] == 'Q1') b['art'] = 'relais';
        }
        return neu;
      });
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Betriebsmittel haben sich'));
      expect(a.text, contains('- einschalten:'));
      expect(a.text, contains('Stromlaufplanaufgabe (JSON)'));
    });

    test(
      'das Element: der Editor mit seiner Datei, element ohne ordner',
      () async {
        final datei = await elementDatei(_aufgabe('selbsthaltung'));
        final a = await editorMitDatei(
          datei,
          (s) => {...s, 'titel': 'Neu im Element'},
        );
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('nur Titel'));
        final e = await rufe(werkzeuge.element, {}, true);
        expect(e.fehler, isFalse, reason: e.text);
        expect(
          e.text,
          contains('Neu im Element'.toLowerCase().replaceAll(' ', '-')),
        );
      },
    );

    test(
      'ohne Vorgänger: frage und element brauchen aufgabe und vorlage',
      () async {
        final f = await rufe(werkzeuge.frage, {}, true);
        expect(f.fehler, isTrue);
        final a = await rufe(werkzeuge.editor, {'datei': 'fehlt.xml'}, true);
        expect(a.fehler, isTrue);
        expect(seite.adresse, isNull);
      },
    );
  });

  group('falsche Eingaben', () {
    const vorlageText =
        '<quiz><question type="stack"><stackversion><text>2026101500'
        '</text></stackversion></question></quiz>';

    test('Parameter vom falschen Typ werden gemeldet', () async {
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(vorlageText);
      final faelle = <(Werkzeug, Map<String, Object?>, String)>[
        (werkzeuge.editor, {'aufgabe': 'text'}, 'aufgabe'),
        (
          werkzeuge.editor,
          {
            'entwurf': [1],
          },
          'entwurf',
        ),
        (werkzeuge.editor, {'datei': 5}, 'datei'),
        (
          werkzeuge.editorAendern,
          {'entwurf': 'text', 'standnummer': 0},
          'entwurf',
        ),
        (
          werkzeuge.frage,
          {'aufgabe': _aufgabe('selbsthaltung'), 'vorlage': 5},
          'vorlage',
        ),
        (
          werkzeuge.frage,
          {
            'aufgabe': _aufgabe('selbsthaltung'),
            'vorlage': vorlage.path,
            'aufgabentext': 5,
          },
          'aufgabentext',
        ),
        (
          werkzeuge.element,
          {'aufgabe': _aufgabe('selbsthaltung'), 'ordner': 5},
          'ordner',
        ),
        (werkzeuge.lesen, {'datei': 5}, 'datei'),
      ];
      for (final (w, argumente, name) in faelle) {
        final a = await rufe(w, argumente, true);
        expect(a.fehler, isTrue, reason: '${w.name} $name: ${a.text}');
        expect(a.text, contains('„$name“'), reason: '${w.name} $name');
      }
      expect(seite.adresse, isNull, reason: 'es wurde nichts geöffnet');
      expect(Directory(p.join(arbeit, 'plugin-elektro')).listSync(), isEmpty);
    });

    test('ein nicht lesbarer Stand der Seite wird gemeldet', () async {
      seite.offenLassen = true;
      await oeffne(_aufgabe('selbsthaltung'));
      await seite._sende('stand', {'nummer': 1, 'stand': 'kaputt'});
      final a = await rufe(werkzeuge.editorLesen);
      expect(a.fehler, isTrue, reason: a.text);
      expect(a.text, contains('kein JSON-Objekt'));
    });

    test(
      'eine Logikaufgabe bekommt den Hinweis auf die Logikwerkzeuge',
      () async {
        final logik = _lies('test/logik/beispiele/muehle-band/aufgabe.json');
        final vorlage = File(p.join(arbeit, 'vorlage.xml'))
          ..writeAsStringSync(vorlageText);
        final logikXml = File(p.join(arbeit, 'logik.xml'))
          ..writeAsStringSync(
            '<quiz><question><questionvariables><text>/* ELEKTRO_LOGIKAUFGABE {} */'
            '</text></questionvariables></question></quiz>',
          );
        final logikHtml = File(p.join(arbeit, 'logik.html'))
          ..writeAsStringSync(
            '<script type="application/json" id="elektro-logikaufgabe">{}</script>',
          );
        final faelle = <(Werkzeug, Map<String, Object?>)>[
          (werkzeuge.editor, {'aufgabe': logik}),
          (werkzeuge.editor, {'entwurf': logik}),
          (werkzeuge.editor, {'datei': logikXml.path}),
          (werkzeuge.pruefen, {'aufgabe': logik}),
          (werkzeuge.frage, {'aufgabe': logik, 'vorlage': vorlage.path}),
          (werkzeuge.element, {'aufgabe': logik}),
          (werkzeuge.lesen, {'datei': logikXml.path}),
          (werkzeuge.lesen, {'datei': logikHtml.path}),
        ];
        for (final (w, argumente) in faelle) {
          final a = await rufe(w, argumente, true);
          expect(a.fehler, isTrue, reason: '${w.name}: ${a.text}');
          expect(a.text, contains('elektro_logik_'), reason: w.name);
        }
        final frage = await rufe(werkzeuge.frage, {
          'aufgabe': _aufgabe('selbsthaltung'),
          'vorlage': logikXml.path,
        }, true);
        expect(frage.fehler, isTrue);
        expect(frage.text, contains('elektro_logik_'));
        expect(seite.adresse, isNull, reason: 'es wurde nichts geöffnet');
      },
    );
  });
}
