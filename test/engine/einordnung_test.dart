// Die Tabelle der Einordnung vor dem Austausch der Engine (ADR 0031), je Zeile
// und in ihrer Rangfolge.
import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/features/engine/domain/einordnung.dart';
import 'package:test/test.dart';

List<EngineEintrag> _liste(
  int bis, {
  Set<int> unvertraeglich = const {},
  int oeffnetAb = 0,
}) => [
  for (var n = 1; n <= bis; n++)
    EngineEintrag(
      nummer: n,
      aufgabendatenUnvertraeglich: unvertraeglich.contains(n),
      oeffnetLoesungenAb: n == bis ? oeffnetAb : 0,
      neuLogik: 'neu',
    ),
];

List<String> _bestanden() => const [];
List<String> _darfNicht() => fail('Der Trockenlauf wird nicht gebraucht.');

void main() {
  test('eine neuere Engine als die des Plugins geht allem vor', () {
    final e = ordneEin(
      stand: const EngineStand(8, 0),
      grund: 'unlesbar',
      trockenlauf: _darfNicht,
      frageOhneSachnummer: true,
      elementMitAbgabe: true,
      liste: _liste(7, unvertraeglich: {7}, oeffnetAb: 7),
    );
    expect(e.gruppe, Gruppe.nichtMoeglich);
    expect(e.gruende.single, contains('Plugin aktualisieren'));
  });

  test('gleiche Engine ist schon aktuell, auch mit Grund', () {
    final e = ordneEin(
      stand: const EngineStand(7, 0),
      grund: 'unlesbar',
      trockenlauf: _darfNicht,
      liste: _liste(7),
    );
    expect(e.gruppe, Gruppe.schonAktuell);
    expect(e.gruende, isEmpty);
  });

  test('beschädigt ist auch mit der neuesten Engine nie aktuell', () {
    for (final (grund, gruppe) in [
      (null, Gruppe.aktualisierbar),
      ('unlesbar', Gruppe.brauchtKi),
    ]) {
      final e = ordneEin(
        stand: const EngineStand(7, 0),
        grund: grund,
        trockenlauf: _bestanden,
        beschaedigt: true,
        liste: _liste(7),
      );
      expect(e.gruppe, gruppe);
    }
  });

  test('nicht lesbar oder Stelle unklar braucht die KI mit dem Grund', () {
    final e = ordneEin(
      stand: EngineStand.ohneNummer,
      grund: 'Die Papierfassung steht zweimal da.',
      trockenlauf: _darfNicht,
      frageOhneSachnummer: true,
    );
    expect(e.gruppe, Gruppe.brauchtKi);
    expect(e.gruende, ['Die Papierfassung steht zweimal da.']);
  });

  test('ohne lesbare Nummer braucht die Aufgabe die KI', () {
    final e = ordneEin(stand: null, trockenlauf: _darfNicht);
    expect(e.gruppe, Gruppe.brauchtKi);
    expect(e.gruende.single, contains('nicht lesbar'));
  });

  test('ein unverträglicher Eintrag im Sprung führt zur KI', () {
    Gruppe ein(int bit) => ordneEin(
      stand: const EngineStand(3, 0),
      trockenlauf: _bestanden,
      liste: _liste(7, unvertraeglich: {bit}),
    ).gruppe;

    expect(ein(3), Gruppe.aktualisierbar);
    expect(ein(4), Gruppe.brauchtKi);
    expect(ein(5), Gruppe.brauchtKi);
    expect(ein(7), Gruppe.brauchtKi);
  });

  test('ein nicht bestandener Trockenlauf geht vor Sachnummer und Abgaben', () {
    final e = ordneEin(
      stand: EngineStand.ohneNummer,
      trockenlauf: () => ['a', 'b'],
      frageOhneSachnummer: true,
      elementMitAbgabe: true,
      liste: _liste(2, oeffnetAb: 1),
    );
    expect(e.gruppe, Gruppe.brauchtKi);
    expect(e.gruende, ['a', 'b']);
  });

  test('eine Frage ohne Sachnummer ist nicht möglich', () {
    final e = ordneEin(
      stand: EngineStand.ohneNummer,
      trockenlauf: _bestanden,
      frageOhneSachnummer: true,
    );
    expect(e.gruppe, Gruppe.nichtMoeglich);
    expect(e.gruende.single, contains('Sachnummer'));
  });

  test(
    'ein Element mit Abgaben wartet, wenn alte Lösungen nicht mehr öffnen',
    () {
      Einordnung ein({
        bool mitAbgabe = true,
        bool trotz = false,
        int abgabenAb = 0,
      }) => ordneEin(
        stand: EngineStand(1, abgabenAb),
        trockenlauf: _bestanden,
        elementMitAbgabe: mitAbgabe,
        trotzAbgaben: trotz,
        liste: _liste(3, oeffnetAb: 1),
      );

      expect(ein().gruppe, Gruppe.wartetAbgaben);
      expect(ein().gruende, [warnungAbgaben]);
      expect(ein(abgabenAb: 1).gruppe, Gruppe.aktualisierbar);
      expect(ein(mitAbgabe: false).gruppe, Gruppe.aktualisierbar);
      expect(ein(trotz: true).gruppe, Gruppe.aktualisierbar);
    },
  );

  test('sonst lässt sie sich aktualisieren, von 0 auf die aktuelle Engine', () {
    final e = ordneEin(
      stand: EngineStand.ohneNummer,
      trockenlauf: _bestanden,
      elementMitAbgabe: true,
    );
    expect(e.gruppe, Gruppe.aktualisierbar);
    expect(e.gruende, isEmpty);
  });
}
