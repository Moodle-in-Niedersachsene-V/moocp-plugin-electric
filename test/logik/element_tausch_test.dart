// Der Austausch der Engine eines Elements in einem Ordner, wie moocp eine
// Aktivität ablegt: Felder mit Adressen auf den Entwurfsbereich, Dateien mit dem
// Kopf von moocp, daneben `.stand/`.
import 'dart:io';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/moodle/druck_fassung.dart' show istPapierDatei;
import 'package:elektro/core/moodle/element_regeln.dart' show gibtStandAb;
import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/element_tausch.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _entwurf = 'https://moodle.example/draftfile.php/5/user/draft/123/';

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Logikaufgabe _aufgabe({bool export = false, bool vollbild = false}) {
  final j = Logikaufgabe.ausJsonText(
    _lies('test/logik/beispiele/hauptschalter/aufgabe.json'),
  ).alsJson();
  j['anzeige'] = {'feedback': true, 'export': export, 'vollbild': vollbild};
  return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

void main() {
  late ElementErzeuger erzeuger;
  late ElementTausch<Logikaufgabe> tausch;
  late Directory ordner;

  setUpAll(() async {
    erzeuger = ElementErzeuger(
      await StackQuellen.ausWebOrdner(Directory('web')),
    );
    tausch = logikElementTausch(erzeuger);
  });
  setUp(() {
    ordner = Directory.systemTemp.createTempSync('elektro_tausch_');
    Directory(p.join(ordner.path, 'dateien')).createSync();
    Directory(p.join(ordner.path, '.stand')).createSync();
  });
  tearDown(() => ordner.deleteSync(recursive: true));

  File datei(String name) => File(p.join(ordner.path, 'dateien', name));
  File feld(String name) => File(p.join(ordner.path, '$name.html'));

  /// Legt [element] so ab, wie moocp es aus Moodle liest, und gibt seinen
  /// Ausschnitt zurück. [alt] macht aus der Datei eine frühere Fassung.
  String lege(ElementDatei element, {String Function(String html)? alt}) {
    final html = element.html.replaceFirst(
      '<head>\n',
      '<head>\n${_lies('test/logik/element/moocp-kopf.html')}',
    );
    datei(element.dateiname).writeAsStringSync((alt ?? (h) => h)(html));
    for (final MapEntry(key: name, value: svg) in element.dateien.entries) {
      datei(name).writeAsStringSync('$svg<!-- alt -->');
    }
    return element.ausschnitt.replaceAll('@@PLUGINFILE@@/', _entwurf);
  }

  String ohneNummer(String html) => html.replaceFirst(
    RegExp(
      r'<script type="application/json" id="elektro-engine">[\s\S]*?</script>\n',
    ),
    '',
  );

  Map<String, String> inhalt() => {
    for (final f in ordner.listSync(recursive: true).whereType<File>())
      p.relative(f.path, from: ordner.path): f.readAsStringSync(),
  };

  test('tauscht Datei, Rahmen und Papierfassung und behält den Namen', () {
    final alt = erzeuger.erzeuge(_aufgabe(), stamm: 'alter-name');
    final ausschnitt = lege(alt, alt: ohneNummer)
        .replaceFirst('height="900"', 'height="1200"')
        .replaceFirst(' ab-nicht-drucken', '');
    feld('page').writeAsStringSync('<p>vor</p>$ausschnitt<p>nach</p>');
    File(p.join(ordner.path, '.stand', 'page.html')).writeAsStringSync('stand');

    final gelesen = tausch.finde(ordner.path).single;
    expect(gelesen.dateiname, 'alter-name.html');
    expect(gelesen.titel, 'Pumpe mit Hauptschalter');
    expect(gelesen.stand, EngineStand.ohneNummer);
    expect(gelesen.grund, isNull);
    expect(gelesen.mitAbgabe, isFalse);
    expect(gelesen.mehrRechte, isFalse);

    final vorher = inhalt();
    final probe = tausch.tausche(
      ordner.path,
      'alter-name.html',
      schreiben: false,
    );
    expect(probe, isA<Getauscht>());
    expect(inhalt(), vorher);

    final ergebnis = tausch.tausche(
      ordner.path,
      'alter-name.html',
      schreiben: true,
    );
    expect(ergebnis, isA<Getauscht>());
    ergebnis as Getauscht;
    expect(ergebnis.hinweise, isEmpty);
    expect(ergebnis.stand, EngineStand(aktuelleEngine, 0));
    final html = datei('alter-name.html').readAsStringSync();
    expect(EngineStand.ausElement(html), ergebnis.stand);
    expect(aufgabeAusElement(html).alsJson(), _aufgabe().alsJson());
    expect(
      datei('alter-name-bausteine.svg').readAsStringSync(),
      alt.dateien['alter-name-bausteine.svg'],
    );
    expect(
      feld('page').readAsStringSync(),
      '<p>vor</p>'
      '${alt.ausschnitt.replaceFirst('height="900"', 'height="1200"')}'
      '<p>nach</p>',
    );
    // Neu ist keine Datei, und `.stand/` ist unberührt.
    expect(inhalt().keys, vorher.keys);
    expect(
      File(p.join(ordner.path, '.stand', 'page.html')).readAsStringSync(),
      'stand',
    );
  });

  test('ein Element, das die KI braucht, hält die anderen nicht auf', () {
    final a = lege(erzeuger.erzeuge(_aufgabe(), stamm: 'a'));
    final b = lege(erzeuger.erzeuge(_aufgabe(), stamm: 'b'));
    lege(erzeuger.erzeuge(_aufgabe(), stamm: 'rest'));
    datei('fremd.html').writeAsStringSync('<html></html>');
    feld('page')
        .writeAsStringSync('$a\n$a\n$b <a href="${_entwurf}fremd.html">');

    final gelesen = tausch.finde(ordner.path);
    expect([for (final e in gelesen) e.dateiname], ['a.html', 'b.html']);
    expect(gelesen.first.grund, contains('2-mal'));
    expect(gelesen.last.grund, isNull);

    final vorher = inhalt();
    expect(
      tausch.tausche(ordner.path, 'a.html', schreiben: true),
      isA<NichtGetauscht>(),
    );
    expect(
      tausch.tausche(ordner.path, 'rest.html', schreiben: true),
      isA<NichtGetauscht>(),
    );
    expect(inhalt(), vorher);
    expect(
      tausch.tausche(ordner.path, 'b.html', schreiben: true),
      isA<Getauscht>(),
    );
    expect(feld('page').readAsStringSync(), startsWith('$a\n$a\n<iframe'));
    expect(
      datei('b.html').readAsStringSync(),
      isNot(vorher[p.join('dateien', 'b.html')]),
    );
    expect(
      datei('a.html').readAsStringSync(),
      vorher[p.join('dateien', 'a.html')],
    );
  });

  test('Abgeben und „Abgaben ab“ bleiben', () {
    feld('introeditor').writeAsStringSync(
      lege(
        erzeuger.erzeuge(_aufgabe(), abgabe: true, stamm: 'a'),
        alt: ohneNummer,
      ),
    );
    expect(tausch.finde(ordner.path).single.mitAbgabe, isTrue);
    tausch.tausche(ordner.path, 'a.html', schreiben: true);
    final html = datei('a.html').readAsStringSync();
    expect(gibtStandAb(html), isTrue);
    expect(EngineStand.ausElement(html), EngineStand(aktuelleEngine, 0));
  });

  test('öffnet die neue Engine die Lösungen nicht mehr, beginnt „Abgaben ab“ '
      'neu', () {
    feld('page')
        .writeAsStringSync(lege(erzeuger.erzeuge(_aufgabe(), stamm: 'a')));
    final ergebnis = logikElementTausch(
      erzeuger,
      liste: const [
        EngineEintrag(
          nummer: 7,
          aufgabendatenUnvertraeglich: false,
          oeffnetLoesungenAb: 5,
          neuLogik: 'x',
        ),
      ],
    ).tausche(ordner.path, 'a.html', schreiben: false);
    expect((ergebnis as Getauscht).stand, const EngineStand(7, 7));
  });

  test('mehr Rechte am Rahmen nennt das gelesene Element', () {
    feld('page').writeAsStringSync(
      lege(erzeuger.erzeuge(_aufgabe(export: true), stamm: 'a')),
    );
    final gelesen = tausch.finde(ordner.path).single;
    expect(gelesen.mehrRechte, isTrue);
    expect(gelesen.grund, isNull);
  });

  group('Gründe an der Datei', () {
    GelesenesElement<Logikaufgabe> mit(String Function(String html) alt) {
      feld('page').writeAsStringSync(
        lege(erzeuger.erzeuge(_aufgabe(), stamm: 'a'), alt: alt),
      );
      return tausch.finde(ordner.path).single;
    }

    test('Zahlen der Engine nicht lesbar', () {
      final e = mit((h) => h.replaceFirst('"engine":1', '"engine":"x"'));
      expect(e.stand, isNull);
      expect(e.aufgabe, isNotNull);
      expect(e.grund, contains('Nummer der Engine'));
    });

    test('Aufgabe nicht lesbar', () {
      final e = mit((h) => h.replaceFirst('"eingaenge":[', '"eingaenge":'));
      expect(e.aufgabe, isNull);
      expect(e.stand, EngineStand(aktuelleEngine, aktuelleEngine));
      expect(e.grund, contains('Aufgabe ist nicht lesbar'));
    });

    test('Element lässt sich nicht erzeugen', () {
      mit((h) => h.replaceFirst('"titel":', '"ohne_titel":'));
      final vorher = inhalt();
      final ergebnis = tausch.tausche(ordner.path, 'a.html', schreiben: true);
      expect((ergebnis as NichtGetauscht).grund, contains('titel fehlt'));
      expect(inhalt(), vorher);
    });
  });

  test('scheitert das Schreiben, steht alles wie vorher', () {
    feld('page')
        .writeAsStringSync(lege(erzeuger.erzeuge(_aufgabe(), stamm: 'a')));
    datei('a-bausteine.svg').deleteSync();
    Directory(datei('a-bausteine.svg').path).createSync();
    final vorher = inhalt();
    expect(
      () => tausch.tausche(ordner.path, 'a.html', schreiben: true),
      throwsA(isA<FileSystemException>()),
    );
    expect(inhalt(), vorher);
  });

  test('die Bilder jeder Papierfassung sind an ihren Namen zu erkennen', () {
    for (final name in ['hauptschalter', 'muehle-band', 'treppenhaus']) {
      final element = erzeuger.erzeuge(
        Logikaufgabe.ausJsonText(
          _lies('test/logik/beispiele/$name/aufgabe.json'),
        ),
        stamm: 'x-2',
      );
      for (final svg in element.dateien.keys) {
        expect(istPapierDatei('x-2', svg), isTrue, reason: svg);
        expect(istPapierDatei('x', svg), isFalse, reason: svg);
      }
    }
  });
}
