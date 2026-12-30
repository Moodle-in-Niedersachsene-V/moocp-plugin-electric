import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/lebenszyklus.dart';
import 'package:elektro/core/mcp/plugin_server.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/elektro.dart';
import 'package:elektro/features/ausprobieren/mcp/ausprobier_werkzeuge.dart';
import 'package:elektro/features/logik/mcp/logik_werkzeuge.dart';
import 'package:elektro/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart';
import 'package:elektro/werkzeuge.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:test/test.dart';

import 'support/mcp_client.dart';

void main() {
  silenceMcpLogs();

  late PluginServer server;
  late TestVerbindung verbindung;

  setUp(() async {
    server = PluginServer(
      kurzname: pluginKurzname,
      name: pluginName,
      version: pluginVersion,
      schluessel: testSchluessel,
      werkzeuge: ausgelieferteWerkzeuge(),
    );
    await server.start();
    addTearDown(server.stop);
    verbindung = await TestVerbindung.verbinden(server.port);
    addTearDown(verbindung.schliessen);
  });

  test('die Werkzeugliste enthält elektro_info', () async {
    final namen = (await verbindung.werkzeuge()).map((w) => w.name);
    expect(namen, contains('elektro_info'));
  });

  test('die Werkzeugliste enthält die Werkzeuge der Logikaufgaben', () async {
    final namen = (await verbindung.werkzeuge()).map((w) => w.name);
    expect(
      namen,
      containsAll([
        'elektro_logik_editor',
        'elektro_logik_pruefen',
        'elektro_logik_bewerten',
        'elektro_logik_frage',
        'elektro_logik_element',
        'elektro_logik_lesen',
      ]),
    );
  });

  test(
    'die Werkzeugliste enthält die Werkzeuge der Stromlaufplanaufgaben',
    () async {
      final namen = (await verbindung.werkzeuge()).map((w) => w.name);
      expect(
        namen,
        containsAll([
          'elektro_stromlaufplan_editor',
          'elektro_stromlaufplan_editor_lesen',
          'elektro_stromlaufplan_editor_aendern',
          'elektro_stromlaufplan_pruefen',
          'elektro_stromlaufplan_bewerten',
        ]),
      );
    },
  );

  test('die Werkzeugliste enthält die Werkzeuge zum Ausprobieren', () async {
    final namen = (await verbindung.werkzeuge()).map((w) => w.name);
    expect(
      namen,
      containsAll(['elektro_ausprobieren', 'elektro_ausprobieren_lesen']),
    );
  });

  test('das Ausprobieren lässt einen offenen Erstellmodus offen', () async {
    final logik = LogikWerkzeuge(
      webOrdner: Directory('web'),
      browser: _LeererBrowser(),
    );
    final ausprobieren = AusprobierWerkzeuge(
      webOrdner: Directory('web'),
      browser: _LeererBrowser(),
    );
    addTearDown(logik.appEndet);
    addTearDown(ausprobieren.appEndet);
    const aufruf = Werkzeugaufruf(
      argumente: {},
      profil: 'moodle',
      appAdresse: null,
      appZugang: null,
    );
    await logik.editor.aufruf(aufruf);
    final a = await ausprobieren.ausprobieren.aufruf(aufruf);
    expect(a.fehler, isFalse, reason: a.text);
    final lage = await logik.editorLesen.aufruf(aufruf);
    expect(lage.text, contains('noch offen'));
  });

  test('nur die Werkzeuge der Engine nennen eine Zeitgrenze', () async {
    final werkzeuge = await verbindung.werkzeuge();
    expect(
      {
        for (final w in werkzeuge)
          if (w.meta != null) w.name: w.meta,
      },
      {
        'elektro_engine_pruefen': {'moocp/zeitgrenze': 3600},
        'elektro_engine_aktualisieren': {'moocp/zeitgrenze': 3600},
      },
    );
  });

  test(
    'das Ende von Profil und App trifft den Editor jeder Funktion',
    () async {
      final logik = LogikWerkzeuge(
        webOrdner: Directory('web'),
        browser: _LeererBrowser(),
      );
      final plan = StromlaufplanWerkzeuge(
        webOrdner: Directory('web'),
        browser: _LeererBrowser(),
      );
      final lebenszyklus = MehrereLebenszyklen([logik, plan]);
      Future<void> oeffneBeide() async {
        for (final w in [logik.editor, plan.editor]) {
          final a = await w.aufruf(
            const Werkzeugaufruf(
              argumente: {},
              profil: 'moodle',
              appAdresse: null,
              appZugang: null,
            ),
          );
          expect(a.fehler, isFalse, reason: a.text);
        }
      }

      Future<List<String>> lagen() async => [
        for (final w in [logik.editorLesen, plan.editorLesen])
          (await w.aufruf(
            const Werkzeugaufruf(
              argumente: {},
              profil: 'moodle',
              appAdresse: null,
              appZugang: null,
            ),
          )).text,
      ];

      await oeffneBeide();
      expect(await lagen(), everyElement(contains('noch offen')));
      await lebenszyklus.profilEndet('anderes');
      expect(await lagen(), everyElement(contains('noch offen')));
      await lebenszyklus.profilEndet('moodle');
      expect(await lagen(), everyElement(contains('beendet')));

      await oeffneBeide();
      await lebenszyklus.appEndet();
      expect(await lagen(), everyElement(contains('beendet')));
    },
  );

  test('ein Fehler beim Schließen hindert die anderen nicht', () async {
    final gerufen = <String>[];
    final lebenszyklus = MehrereLebenszyklen([
      _Protokoll('a', gerufen, wirft: true),
      _Protokoll('b', gerufen),
    ]);
    await expectLater(lebenszyklus.appEndet(), throwsA(isA<StateError>()));
    await expectLater(
      lebenszyklus.profilEndet('x'),
      throwsA(isA<StateError>()),
    );
    expect(gerufen, ['a:ende', 'b:ende', 'a:x', 'b:x']);
  });

  test('elektro_logik_pruefen nimmt die Aufgabe als Objekt über MCP', () async {
    final aufgabe = jsonDecode(
      File('web/beispiele/logik/muehle-band.json').readAsStringSync(),
    );
    final ergebnis = await verbindung.aufrufen(
      'elektro_logik_pruefen',
      argumente: {'aufgabe': aufgabe},
    );
    expect(ergebnis.isError, isFalse, reason: antwortText(ergebnis));
    expect(antwortText(ergebnis), contains('in Ordnung'));
  });

  test('alle ausgelieferten Werkzeuge genügen den Regeln von moocp', () {
    for (final werkzeug in ausgelieferteWerkzeuge()) {
      expect(
        werkzeugnameFehler(pluginKurzname, werkzeug.name),
        isNull,
        reason: werkzeug.name,
      );
      expect(werkzeug.beschreibung, isNotEmpty, reason: werkzeug.name);
    }
  });

  test('elektro_info nennt Name und Version des Plugins', () async {
    final ergebnis = await verbindung.aufrufen('elektro_info');
    expect(ergebnis.isError, isFalse);
    expect(antwortText(ergebnis), '$pluginName $pluginVersion');
  });

  test('der Server nennt dieselbe Version beim initialize', () async {
    expect(server.version, pluginVersion);
    expect(pluginVersion, matches(RegExp(r'^\d+\.\d+\.\d+$')));
  });
}

/// Ein Browser, der nichts öffnet: Die Seite meldet sich nie, der Editor bleibt
/// mit seinem Entwurf offen.
final class _LeererBrowser implements BrowserOeffner {
  @override
  Future<void> oeffne(Uri adresse) async {}
}

final class _Protokoll implements Lebenszyklus {
  _Protokoll(this.name, this.gerufen, {this.wirft = false});

  final String name;
  final List<String> gerufen;
  final bool wirft;

  @override
  Future<void> profilEndet(String profil) async {
    gerufen.add('$name:$profil');
    if (wirft) throw StateError('x');
  }

  @override
  Future<void> appEndet() async {
    gerufen.add('$name:ende');
    if (wirft) throw StateError('x');
  }
}
