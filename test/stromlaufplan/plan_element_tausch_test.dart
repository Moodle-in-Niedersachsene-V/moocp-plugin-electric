// Der Austausch der Engine eines Elements mit einer Stromlaufplanaufgabe, auch
// neben einer Logikaufgabe auf derselben Seite. Was für beide Aufgabenarten
// gleich ist, prüft `test/logik/element_tausch_test.dart`.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/moodle/druck_fassung.dart' show istPapierDatei;
import 'package:elektro/core/moodle/element_rahmen.dart' show jsonBlockInhalt;
import 'package:elektro/core/moodle/seiten_stelle.dart';
import 'package:elektro/features/logik/data/element_datei.dart' as logik;
import 'package:elektro/features/logik/data/element_tausch.dart'
    show logikElementTausch;
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_tausch.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _entwurf = 'https://moodle.example/draftfile.php/5/user/draft/123/';

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

void main() {
  late PlanElementErzeuger erzeuger;
  late logik.ElementErzeuger logikErzeuger;
  late ElementTausch<Stromlaufplanaufgabe> tausch;
  late Directory ordner;

  setUpAll(() async {
    erzeuger = PlanElementErzeuger(
      await PlanStackQuellen.ausWebOrdner(Directory('web')),
    );
    logikErzeuger = logik.ElementErzeuger(
      await StackQuellen.ausWebOrdner(Directory('web')),
    );
    tausch = planElementTausch(erzeuger);
  });
  setUp(() {
    ordner = Directory.systemTemp.createTempSync('elektro_tausch_');
    Directory(p.join(ordner.path, 'dateien')).createSync();
  });
  tearDown(() => ordner.deleteSync(recursive: true));

  Stromlaufplanaufgabe aufgabe(String name) => Stromlaufplanaufgabe.ausJsonText(
    _lies('test/stromlaufplan/beispiele/$name/aufgabe.json'),
  );

  String lege(ElementDatei element) {
    for (final MapEntry(key: name, value: text) in {
      element.dateiname: element.html,
      ...element.dateien,
    }.entries) {
      File(p.join(ordner.path, 'dateien', name)).writeAsStringSync(text);
    }
    return element.ausschnitt.replaceAll('@@PLUGINFILE@@/', _entwurf);
  }

  test('die eigene Papierfassung gilt nie als fremd', () {
    final aufgaben = [
      for (final o in Directory(
        'test/stromlaufplan/beispiele',
      ).listSync().whereType<Directory>())
        File(p.join(o.path, 'aufgabe.json')),
      for (final f in Directory(
        'test/engine/beispiele',
      ).listSync().whereType<File>())
        if (p.basename(f.path).startsWith('stromlaufplan')) f,
    ];
    expect(aufgaben, hasLength(7));
    for (final datei in aufgaben) {
      final element = erzeuger.erzeuge(
        Stromlaufplanaufgabe.ausJsonText(_lies(datei.path)),
        stamm: 'Mühle 1',
      );
      for (final html in [
        element.ausschnitt,
        element.ausschnitt.replaceAll('@@PLUGINFILE@@/', _entwurf),
      ]) {
        SeitenStelle.suche(
          {'page': html},
          element.dateiname,
          herunterladen: element.herunterladen,
          vollbild: element.vollbild,
        );
      }
      expect(
        papierAbweichung(element.papierfassung, null).fremde,
        isEmpty,
        reason: datei.path,
      );
    }
  });

  test('Logikaufgabe und Stromlaufplan auf einer Seite, je für sich', () {
    final plan = erzeuger.erzeuge(aufgabe('wendeschuetz-logo'), stamm: 'plan');
    final logo = logikErzeuger.erzeuge(
      Logikaufgabe.ausJsonText(
        _lies('test/logik/beispiele/treppenhaus/aufgabe.json'),
      ),
      stamm: 'logo',
    );
    final page = File(p.join(ordner.path, 'page.html'));
    final logoTeil = lege(logo);
    page.writeAsStringSync('A\n$logoTeil\nB\n${lege(plan)}\nC');

    expect(tausch.finde(ordner.path).single.dateiname, 'plan.html');
    final ergebnis = tausch.tausche(ordner.path, 'plan.html', schreiben: true);
    expect((ergebnis as Getauscht).hinweise, isEmpty);
    expect(page.readAsStringSync(), 'A\n$logoTeil\nB\n${plan.ausschnitt}\nC');
    final html = File(p.join(ordner.path, 'dateien', 'plan.html'))
        .readAsStringSync();
    expect(
      EngineStand.ausElement(html),
      EngineStand(aktuelleEngine, aktuelleEngine),
    );
    expect(
      jsonEncode(aufgabeAusElement(html).alsJson()),
      jsonEncode(aufgabe('wendeschuetz-logo').alsJson()),
    );

    logikElementTausch(logikErzeuger)
        .tausche(ordner.path, 'logo.html', schreiben: true);
    expect(
      page.readAsStringSync(),
      'A\n${logo.ausschnitt}\nB\n${plan.ausschnitt}\nC',
    );
  });

  test('unbekannte Felder der Aufgabe bleiben, auch verschachtelte', () {
    final element = erzeuger.erzeuge(aufgabe('selbsthaltung'), stamm: 'plan');
    File(p.join(ordner.path, 'page.html')).writeAsStringSync(lege(element));
    final datei = File(p.join(ordner.path, 'dateien', 'plan.html'));
    String block(String html) => jsonBlockInhalt(html, planElementBlock)!;
    final j = (jsonDecode(block(element.html)) as Map).cast<String, Object?>();
    j['notiz'] = 'https://example.org';
    j['anforderungen'] = [
      for (final a in j['anforderungen'] as List)
        {
          'notiz': [1, null],
          ...a as Map,
        },
    ];
    (j['musterloesung'] as Map)['quelle'] = {'seite': 3};
    datei.writeAsStringSync(
      element.html.replaceFirst(block(element.html), '\n${jsonEncode(j)}\n'),
    );

    expect(
      tausch.tausche(ordner.path, 'plan.html', schreiben: true),
      isA<Getauscht>(),
    );
    expect(
      jsonEncode(jsonDecode(block(datei.readAsStringSync()))),
      jsonEncode(j),
    );
  });

  test('die Bilder jeder Papierfassung sind an ihren Namen zu erkennen', () {
    for (final name in ['stern-dreieck', 'wendeschuetz', 'wendeschuetz-logo']) {
      final element = erzeuger.erzeuge(aufgabe(name), stamm: 'x-2');
      for (final svg in element.dateien.keys) {
        expect(istPapierDatei('x-2', svg), isTrue, reason: svg);
        expect(istPapierDatei('x', svg), isFalse, reason: svg);
      }
    }
  });
}
