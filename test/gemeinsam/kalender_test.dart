import 'package:test/test.dart';

import '../support/js_zugriff.dart';

class _Kalender extends JsZugriff {
  _Kalender(super.engine);

  static Future<_Kalender> laden() async => _Kalender(
    await JsZugriff.ladeEngine([
      ['gemeinsam', 'kern', 'kalender.js'],
    ]),
  );
}

void main() {
  late _Kalender k;
  setUpAll(() async => k = await _Kalender.laden());
  tearDownAll(() => k.freigeben());

  int? aus(String text) => k.rufe('ElektroKalender.ausText', [text]) as int?;

  test('Hin- und Rückweg jedes Tages von 2000 bis 2099 mit Wochentag', () {
    // Dart rechnet in UTC dieselben Tage unabhängig vom geprüften Code.
    final erwartet = <Object>[];
    for (
      var d = DateTime.utc(2000);
      d.year < 2100;
      d = d.add(const Duration(days: 1))
    ) {
      erwartet.add([d.year, d.month, d.day, d.weekday]);
    }
    final ist = k.wert('''(function () {
      const K = ElektroKalender, tage = [];
      for (let ms = 0; ms <= K.MAX; ms += 86400000) {
        const zeit = ms + 45296000, t = K.teile(zeit);
        if (K.ausTeilen(t) !== zeit || K.ausText(K.alsText(zeit)) !== zeit) return ms;
        if (t.stunde !== 12 || t.minute !== 34 || t.sekunde !== 56) return ms;
        tage.push([t.jahr, t.monat, t.tag, t.wochentag]);
      }
      return tage;
    })()''');
    expect(ist, erwartet);
  });

  test('Grenzen: MIN und MAX', () {
    expect(k.wert('ElektroKalender.MIN'), 0);
    expect(aus('2000-01-01T00:00:00'), 0);
    expect(aus('1999-12-31T23:59:59'), isNull);
    expect(aus('2100-01-01T00:00:00'), isNull);
    expect(
      aus('2099-12-31T23:59:59'),
      (k.wert('ElektroKalender.MAX') as int) - 999,
    );
  });

  test('Ungültige Angaben ergeben null', () {
    for (final text in [
      '2026-02-31T00:00:00',
      '2027-02-29T00:00:00',
      '2026-04-31T00:00:00',
      '2026-13-01T00:00:00',
      '2026-00-01T00:00:00',
      '2026-03-02T24:00:00',
      '2026-03-02T00:60:00',
      '2026-03-02T00:00:60',
      '2026-03-02 00:00:00',
      '2026-03-02',
      '',
    ]) {
      expect(aus(text), isNull, reason: text);
    }
    expect(aus('2028-02-29T00:00:00'), isNotNull);
    expect(k.rufe('ElektroKalender.ausTeilen', [null]), isNull);
    expect(
      k.rufe('ElektroKalender.ausTeilen', [
        {'jahr': 2026, 'monat': 3, 'tag': 2},
      ]),
      isNull,
    );
  });

  test('Teile, Text und Anzeige', () {
    final ms = aus('2026-03-02T07:59:50')!;
    expect(k.rufe('ElektroKalender.teile', [ms + 999]), {
      'jahr': 2026,
      'monat': 3,
      'tag': 2,
      'stunde': 7,
      'minute': 59,
      'sekunde': 50,
      'wochentag': 1,
    });
    expect(k.rufe('ElektroKalender.alsText', [ms]), '2026-03-02T07:59:50');
    expect(k.rufe('ElektroKalender.anzeige', [ms]), 'Mo 02.03.2026 07:59:50');
    expect(
      k.rufe('ElektroKalender.anzeige', [aus('2026-03-08T00:00:00')]),
      'So 08.03.2026 00:00:00',
    );
  });

  test('Ortszeit: die Zeigerstellung des Rechners ohne Zeitzone', () {
    expect(
      k.wert(
        'ElektroKalender.vonOrtszeit(new Date(2026, 2, 2, 7, 59, 50, 250))',
      ),
      aus('2026-03-02T07:59:50')! + 250,
    );
    expect(k.wert('ElektroKalender.vonOrtszeit(new Date(1990, 0, 1))'), 0);
  });
}
