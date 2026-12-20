import 'dart:io';

import 'package:elektro/core/web/web_ordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('findeWebOrdner', () {
    late Directory plugin;
    setUp(() => plugin = Directory.systemTemp.createTempSync('elektro_web_'));
    tearDown(() => plugin.deleteSync(recursive: true));

    String programm() => p.join(plugin.path, 'bin', 'elektro.exe');

    test('erkennt web/ an der Kerndatei der Aufgabenart', () async {
      final kern = Directory(p.join(plugin.path, 'web', 'andere', 'kern'))
        ..createSync(recursive: true);
      File(p.join(kern.path, 'sim.js')).writeAsStringSync('');
      final gefunden = await findeWebOrdner(
        kennDatei: 'andere/kern/sim.js',
        programm: programm(),
        paketAdresse: () async => null,
      );
      expect(gefunden.path, p.join(plugin.path, 'web'));
    });

    test('nennt die Kerndatei der Aufgabenart in der Meldung', () async {
      await expectLater(
        findeWebOrdner(
          kennDatei: 'andere/kern/sim.js',
          programm: programm(),
          paketAdresse: () async => null,
        ),
        throwsA(
          isA<WebOrdnerFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('web/andere/kern/'),
          ),
        ),
      );
    });
  });
}
