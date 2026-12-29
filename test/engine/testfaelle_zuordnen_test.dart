// Die Zuordnung gespeicherter Testfälle zu den Lösungen der Aufgabe.
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/features/engine/domain/testfaelle_zuordnen.dart';
import 'package:test/test.dart';

const _hoechst = 17;

GespeicherterTestfall _fall(String name, int punkte, {bool einzel = false}) => (
  beschreibung: testfallBeschreibung(
    name,
    punkte,
    _hoechst,
    einzelfehler: einzel,
  ),
  anteil: ((punkte / _hoechst) * 10000).round() / 10000,
);

List<String> _ordne(
  List<(String, int)> soll,
  List<GespeicherterTestfall> gespeichert,
) => ordneTestfaelleZu(
  [for (final (name, punkte) in soll) (name: name, punkte: punkte)],
  gespeichert,
  hoechst: _hoechst,
);

void main() {
  const soll = [('Musterlösung', 17), ('leere Abgabe', 0), ('A: ohne B', 4)];

  test('passende, auch mit Einzelfehler und Doppelpunkt im Namen', () {
    expect(
      _ordne(soll, [
        _fall('Musterlösung', 17),
        _fall('leere Abgabe', 0),
        _fall('A: ohne B', 4, einzel: true),
      ]),
      isEmpty,
    );
  });

  test('weggelassene Testfälle stören nicht', () {
    expect(_ordne(soll, [_fall('A: ohne B', 4)]), isEmpty);
    expect(_ordne(soll, []), isEmpty);
  });

  test('andere Punkte werden genannt', () {
    expect(
      _ordne([('X', 6)], [_fall('X', 4)]).single,
      contains('bekam bisher 4 von 17 Punkten, jetzt 6'),
    );
  });

  test('ein Testfall, den keine Lösung erklärt', () {
    for (final fremd in [
      _fall('von Hand', 4),
      (beschreibung: 'leere', anteil: 0.0),
      (beschreibung: '', anteil: 0.0),
    ]) {
      expect(
        _ordne(soll, [fremd]).single,
        contains('erklärt keine Lösung'),
        reason: fremd.beschreibung,
      );
    }
  });

  test('ein krummer oder fehlender Anteil', () {
    final krumm = _fall('A: ohne B', 4);
    for (final anteil in [0.25, null]) {
      expect(
        _ordne(soll, [
          (beschreibung: krumm.beschreibung, anteil: anteil),
        ]).single,
        contains('keine ganze Punktzahl'),
      );
    }
  });

  test('zwei Lösungen gleichen Namens, auch wenn eine fehlt', () {
    const doppelt = [('X', 2), ('X', 4)];
    expect(_ordne(doppelt, [_fall('X', 2), _fall('X', 4)]), isEmpty);
    expect(_ordne(doppelt, [_fall('X', 4)]), isEmpty);
    expect(_ordne(doppelt, [_fall('X', 2)]), isEmpty);
  });

  test('ein geänderter Testfall verschiebt die folgenden nicht', () {
    expect(
      _ordne(
        [('A', 2), ('B', 1), ('A', 4)],
        [_fall('A', 4), _fall('B', 1)],
      ).single,
      contains('bisher 4 von 17 Punkten, jetzt 2'),
    );
  });

  test('gekürzte Beschreibungen zählen über den gemeinsamen Anfang', () {
    final lang = 'Selbsthaltung ohne Aus-Taster ' * 10;
    GespeicherterTestfall gekuerzt(int punkte, [String anhang = '']) {
      final t = _fall(lang, punkte);
      return (
        beschreibung: '${t.beschreibung.substring(0, 231)}$anhang',
        anteil: t.anteil,
      );
    }

    expect(_ordne([(lang, 4)], [gekuerzt(4)]), isEmpty);
    expect(_ordne([(lang, 4)], [gekuerzt(4, '...')]), isEmpty);
    expect(_ordne([(lang, 6)], [gekuerzt(4)]).single, contains('jetzt 6'));
    expect(
      _ordne([('anders $lang', 4)], [gekuerzt(4)]).single,
      contains('erklärt keine Lösung'),
    );
    // Gleicher Anfang: Die Reihenfolge entscheidet.
    expect(
      _ordne(
        [('$lang eins', 2), ('$lang zwei', 4)],
        [gekuerzt(2), gekuerzt(4)],
      ),
      isEmpty,
    );
    // Gekürzt erst hinter dem Namen.
    final name = 'x' * 215;
    final t = _fall(name, 4);
    expect(
      _ordne(
        [(name, 4)],
        [(beschreibung: t.beschreibung.substring(0, 231), anteil: t.anteil)],
      ),
      isEmpty,
    );
  });
}
