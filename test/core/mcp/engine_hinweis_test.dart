import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/mcp/engine_hinweis.dart';
import 'package:test/test.dart';

const _liste = [
  EngineEintrag(
    nummer: 1,
    aufgabendatenUnvertraeglich: false,
    oeffnetLoesungenAb: 0,
    neuLogik: 'Erstes.',
    neuStromlaufplan: 'Erstes.',
  ),
  EngineEintrag(
    nummer: 2,
    aufgabendatenUnvertraeglich: false,
    oeffnetLoesungenAb: 0,
    neuLogik: 'Zweites.',
  ),
];

String? _logik(int engine) =>
    engineHinweis(() => EngineStand(engine, 0), neu: _neuLogik, liste: _liste);

String? _neuLogik(EngineEintrag e) => e.neuLogik;

void main() {
  test('eine Aufgabe ohne Nummer nennt alles Neue und das Prüfen', () {
    final hinweis = _logik(0);
    expect(hinweis, contains('(ohne Nummer)'));
    expect(hinweis, contains('Erstes. Zweites.'));
    expect(hinweis, contains('elektro_engine_pruefen'));
  });

  test('genannt wird nur, was übersprungen ist', () {
    expect(_logik(1), isNot(contains('Erstes.')));
    expect(_logik(1), contains('Zweites.'));
  });

  test('kein Hinweis bei aktueller Engine', () {
    expect(_logik(2), isNull);
  });

  test('kein Hinweis, wenn die Liste für die Aufgabenart nichts nennt', () {
    expect(
      engineHinweis(
        () => const EngineStand(1, 0),
        neu: (e) => e.neuStromlaufplan,
        liste: _liste,
      ),
      isNull,
    );
  });

  test('bei neuerer Engine rät er zum Aktualisieren des Plugins', () {
    final hinweis = _logik(3);
    expect(hinweis, contains('zuerst das Plugin zu aktualisieren'));
    expect(hinweis, isNot(contains('elektro_engine_pruefen')));
  });

  test('kein Hinweis, wenn die Zahlen nicht lesbar sind', () {
    expect(
      engineHinweis(
        () => throw const FormatFehler('kaputt'),
        neu: _neuLogik,
        liste: _liste,
      ),
      isNull,
    );
  });
}
