import 'dart:async';

import 'package:elektro/core/mcp/lebenszyklus.dart';
import 'package:elektro/core/mcp/plugin_server.dart';
import 'package:elektro/core/mcp/startparameter.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/plugin_start.dart';
import 'package:elektro/werkzeuge.dart';
import 'package:test/test.dart';

import 'support/mcp_client.dart';

/// Zeichnet auf, was der Lebenszyklus zu hören bekommt.
final class _Aufzeichnung implements Lebenszyklus {
  _Aufzeichnung({this.wirft = false});

  final bool wirft;
  final profile = <String>[];
  var appEndeAufrufe = 0;

  @override
  Future<void> profilEndet(String profil) async {
    profile.add(profil);
    if (wirft) throw StateError('Fenster nicht zu schließen');
  }

  @override
  Future<void> appEndet() async {
    appEndeAufrufe++;
    if (wirft) throw StateError('Fenster nicht zu schließen');
  }
}

void main() {
  /// Startet das Plugin wie moocp es tut und zeichnet auf, mit welchem Code
  /// `beenden` gerufen wird.
  Future<({List<int> codes, StreamController<List<int>> eingabe})> starten(
    List<String> argumente,
    Map<String, String> umgebung, {
    List<Werkzeug>? werkzeuge,
    Lebenszyklus lebenszyklus = const OhneFenster(),
  }) async {
    final codes = <int>[];
    final eingabe = StreamController<List<int>>();
    addTearDown(() {
      // Ohne Zuhörer (der Start scheiterte) erfüllt sich close() nie.
      if (!eingabe.isClosed) unawaited(eingabe.close());
    });
    final server = await startePlugin(
      argumente,
      umgebung: umgebung,
      werkzeuge: werkzeuge ?? ausgelieferteWerkzeuge(),
      eingabe: eingabe.stream,
      beenden: codes.add,
      lebenszyklus: lebenszyklus,
    );
    if (server != null) addTearDown(server.stop);
    return (codes: codes, eingabe: eingabe);
  }

  group('Start', () {
    test('mit Port und Schlüssel bietet das Plugin MCP an', () async {
      final port = await freierPort();
      final lauf = await starten(
        ['--port', '$port'],
        {schluesselVariable: testSchluessel},
      );
      final verbindung = await TestVerbindung.verbinden(port);
      addTearDown(verbindung.schliessen);
      expect(
        (await verbindung.werkzeuge()).map((w) => w.name),
        contains('elektro_info'),
      );
      expect(lauf.codes, isEmpty);
    });

    test('ohne Schlüssel endet es mit Code 2 und bietet nichts an', () async {
      final port = await freierPort();
      final lauf = await starten(['--port', '$port'], {});
      expect(lauf.codes, [2]);
      await expectLater(TestVerbindung.verbinden(port), throwsA(anything));
    });

    test('mit leerem Schlüssel endet es mit Code 2', () async {
      final port = await freierPort();
      final lauf = await starten(['--port', '$port'], {schluesselVariable: ''});
      expect(lauf.codes, [2]);
    });

    test('ohne oder mit ungültigem Port endet es mit Code 2', () async {
      for (final argumente in [
        <String>[],
        ['--port'],
        ['--port', 'x'],
        ['--port', '70000'],
      ]) {
        final lauf = await starten(argumente, {
          schluesselVariable: testSchluessel,
        });
        expect(lauf.codes, [2], reason: '$argumente');
      }
    });

    test('mit falschem Schlüssel verbindet sich kein Client', () async {
      final port = await freierPort();
      await starten(['--port', '$port'], {schluesselVariable: 'richtig'});
      await expectLater(
        TestVerbindung.verbinden(port, schluessel: 'falsch'),
        throwsA(anything),
      );
    });
  });

  group('Mitteilungen von moocp', () {
    Future<void> warten(bool Function() bedingung) async {
      final frist = DateTime.now().add(const Duration(seconds: 5));
      while (!bedingung()) {
        if (DateTime.now().isAfter(frist)) {
          fail('Die Bedingung trat nicht ein.');
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    Future<
      ({
        List<int> codes,
        StreamController<List<int>> eingabe,
        TestVerbindung verbindung,
        _Aufzeichnung fenster,
      })
    >
    startenVerbunden(List<String> zusatz) async {
      final port = await freierPort();
      final fenster = _Aufzeichnung();
      final lauf = await starten(
        ['--port', '$port', ...zusatz],
        {schluesselVariable: testSchluessel},
        lebenszyklus: fenster,
      );
      final verbindung = await TestVerbindung.verbinden(port);
      addTearDown(verbindung.schliessen);
      return (
        codes: lauf.codes,
        eingabe: lauf.eingabe,
        verbindung: verbindung,
        fenster: fenster,
      );
    }

    test('ende schließt die Fenster und beendet mit Code 0', () async {
      final lauf = await startenVerbunden([]);
      await lauf.verbindung.benachrichtigen(PluginServer.methodeEnde);
      await warten(() => lauf.codes.isNotEmpty);
      expect(lauf.codes, [0]);
      expect(lauf.fenster.appEndeAufrufe, 1);
    });

    test('ende und Ende der Eingabe beenden nur einmal', () async {
      final lauf = await startenVerbunden([]);
      await lauf.verbindung.benachrichtigen(PluginServer.methodeEnde);
      unawaited(lauf.eingabe.close());
      await warten(() => lauf.codes.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(lauf.codes, [0]);
      expect(lauf.fenster.appEndeAufrufe, 1);
    });

    test('das Ende der Eingabe schließt auch die Fenster', () async {
      final lauf = await startenVerbunden([]);
      await lauf.eingabe.close();
      await warten(() => lauf.codes.isNotEmpty);
      expect(lauf.codes, [0]);
      expect(lauf.fenster.appEndeAufrufe, 1);
    });

    test('mit --entwicklung schließt ende nur die Fenster', () async {
      final lauf = await startenVerbunden(['--entwicklung']);
      await lauf.verbindung.benachrichtigen(PluginServer.methodeEnde);
      await warten(() => lauf.fenster.appEndeAufrufe > 0);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(lauf.fenster.appEndeAufrufe, 1);
      expect(lauf.codes, isEmpty);
      expect(await lauf.verbindung.werkzeuge(), isNotEmpty);
    });

    test('ein beendetes Profil erreicht den Lebenszyklus', () async {
      final lauf = await startenVerbunden([]);
      await lauf.verbindung.benachrichtigen(PluginServer.methodeProfil, {
        'profil': 'moodle',
        'zustand': 'abgemeldet',
      });
      await warten(() => lauf.fenster.profile.isNotEmpty);
      expect(lauf.fenster.profile, ['moodle']);
      expect(lauf.codes, isEmpty);
    });

    test('ein Fehler beim Schließen reißt das Programm nicht mit', () async {
      final port = await freierPort();
      final fenster = _Aufzeichnung(wirft: true);
      final lauf = await starten(
        ['--port', '$port'],
        {schluesselVariable: testSchluessel},
        lebenszyklus: fenster,
      );
      final verbindung = await TestVerbindung.verbinden(port);
      addTearDown(verbindung.schliessen);
      await verbindung.benachrichtigen(PluginServer.methodeProfil, {
        'profil': 'moodle',
        'zustand': 'entfernt',
      });
      await verbindung.benachrichtigen(PluginServer.methodeEnde);
      await warten(() => lauf.codes.isNotEmpty);
      expect(lauf.codes, [0]);
    });
  });

  group('Ende', () {
    test('es endet mit Code 0, wenn die Standardeingabe endet', () async {
      final port = await freierPort();
      final lauf = await starten(
        ['--port', '$port'],
        {schluesselVariable: testSchluessel},
      );
      await lauf.eingabe.close();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(lauf.codes, [0]);
      await expectLater(TestVerbindung.verbinden(port), throwsA(anything));
    });

    test('Eingegebenes beendet es nicht', () async {
      final port = await freierPort();
      final lauf = await starten(
        ['--port', '$port'],
        {schluesselVariable: testSchluessel},
      );
      lauf.eingabe.add([1, 2, 3]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(lauf.codes, isEmpty);
    });

    test('mit --entwicklung endet es nicht mit der Eingabe', () async {
      final port = await freierPort();
      final lauf = await starten(
        ['--port', '$port', '--entwicklung'],
        {schluesselVariable: testSchluessel},
      );
      // Niemand hört zu: close() erfüllt sich dann nie, daher nicht abwarten.
      unawaited(lauf.eingabe.close());
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(lauf.codes, isEmpty);
      final verbindung = await TestVerbindung.verbinden(port);
      addTearDown(verbindung.schliessen);
      expect(await verbindung.werkzeuge(), isNotEmpty);
    });
  });
}
