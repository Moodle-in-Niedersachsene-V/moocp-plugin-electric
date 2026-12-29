// Die Pfadprüfung: Das Plugin rührt nur an, was im Arbeitsordner von moocp liegt.
import 'dart:io';

import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/mcp/arbeitsordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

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

Matcher _pfadFehler(String teil) => throwsA(
  isA<PfadFehler>().having((f) => f.meldung, 'meldung', contains(teil)),
);

void main() {
  late Directory temp;
  late Arbeitsordner ordner;
  late String arbeit;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('elektro_arbeit_test');
    arbeit = p.join(temp.path, 'arbeit');
    Directory(arbeit).createSync();
    ordner = Arbeitsordner.ausUnterordner(p.join(arbeit, 'plugin-elektro'));
    File(p.join(arbeit, 'frage-1', 'frage.xml'))
      ..createSync(recursive: true)
      ..writeAsStringSync('<quiz/>');
    File(p.join(temp.path, 'geheim.txt')).writeAsStringSync('GEHEIM');
  });

  tearDown(() => temp.deleteSync(recursive: true));

  test('der Arbeitsordner ist der Elternordner des Unterordners', () async {
    final ermittelt = await Arbeitsordner.ermittle(
      _Zugang(p.join(arbeit, 'plugin-elektro')),
    );
    expect(p.basename(ermittelt.eigener), 'plugin-elektro');
    expect(p.basename(ermittelt.wurzel), 'arbeit');
    expect(Directory(ermittelt.eigener).existsSync(), isTrue);
  });

  test('ohne Zugang zu moocp gibt es keinen Arbeitsordner', () async {
    await expectLater(Arbeitsordner.ermittle(null), _pfadFehler('Zugang'));
  });

  test('eine Datei im Arbeitsordner, absolut und relativ', () {
    // Der Ordner steht aufgelöst da (unter Windows etwa ohne 8.3-Kurznamen).
    final erwartet = p.join(ordner.wurzel, 'frage-1', 'frage.xml');
    final absolut = p.join(arbeit, 'frage-1', 'frage.xml');
    expect(p.equals(ordner.vorhandeneDatei(absolut), erwartet), isTrue);
    expect(
      p.equals(
        ordner.vorhandeneDatei(p.join('frage-1', 'frage.xml')),
        erwartet,
      ),
      isTrue,
    );
  });

  test('ein Pfad außerhalb des Arbeitsordners wird abgewiesen', () {
    expect(
      () => ordner.vorhandeneDatei(p.join(temp.path, 'geheim.txt')),
      _pfadFehler('außerhalb'),
    );
  });

  test('ein Pfad mit .. aus dem Arbeitsordner heraus wird abgewiesen', () {
    expect(
      () => ordner.vorhandeneDatei(p.join('frage-1', '..', '..', 'geheim.txt')),
      _pfadFehler('außerhalb'),
    );
    expect(
      () => ordner.vorhandenerOrdner(p.join(arbeit, '..')),
      _pfadFehler('außerhalb'),
    );
  });

  test('der Arbeitsordner selbst ist kein zulässiges Ziel', () {
    expect(() => ordner.vorhandenerOrdner(arbeit), _pfadFehler('außerhalb'));
  });

  test('eine Verknüpfung, die hinausführt, wird abgewiesen', () {
    final verknuepfung = Link(p.join(arbeit, 'ausweg'));
    try {
      verknuepfung.createSync(temp.path);
    } on FileSystemException {
      // Verknüpfungen anzulegen ist unter Windows nicht jedem erlaubt.
      markTestSkipped('Verknüpfung nicht anlegbar.');
      return;
    }
    expect(
      () => ordner.vorhandeneDatei(p.join(arbeit, 'ausweg', 'geheim.txt')),
      _pfadFehler('außerhalb'),
    );
  });

  test('Fehlermeldungen nennen keinen absoluten Pfad', () {
    String meldung(void Function() aufruf) {
      try {
        aufruf();
      } on PfadFehler catch (f) {
        return f.meldung;
      }
      fail('kein PfadFehler');
    }

    final fehlt = meldung(
      () => ordner.vorhandenerOrdner(p.join(ordner.wurzel, 'neu-aufgabe')),
    );
    expect(fehlt, contains('„neu-aufgabe“ gibt es nicht'));
    expect(fehlt, isNot(contains(temp.path)));

    final draussen = meldung(
      () => ordner.vorhandeneDatei(p.join(temp.path, 'geheim.txt')),
    );
    expect(draussen, contains('außerhalb'));
    expect(draussen, isNot(contains(temp.path)));
  });

  test('Fehlendes und die falsche Art werden gemeldet', () {
    expect(
      () => ordner.vorhandeneDatei('gibt-es-nicht.xml'),
      _pfadFehler('gibt es nicht'),
    );
    expect(() => ordner.vorhandeneDatei('frage-1'), _pfadFehler('keine Datei'));
    expect(
      () => ordner.vorhandenerOrdner(p.join('frage-1', 'frage.xml')),
      _pfadFehler('kein Ordner'),
    );
  });
}
