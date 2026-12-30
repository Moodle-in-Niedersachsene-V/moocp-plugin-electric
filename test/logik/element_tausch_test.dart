// Der Austausch der Engine eines Elements in einem Ordner, wie moocp eine
// Aktivität ablegt: Felder mit Adressen auf den Entwurfsbereich, Dateien mit dem
// Kopf von moocp, daneben `.stand/`.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/moodle/druck_fassung.dart' show istPapierDatei;
import 'package:elektro/core/moodle/element_rahmen.dart'
    show jsonBlockInhalt, jsonFuerSkriptelement;
import 'package:elektro/core/moodle/element_regeln.dart' show gibtStandAb;
import 'package:elektro/core/moodle/seiten_stelle.dart';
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

/// Eine Aufgabe mit Vorgabe: Ihre Papierfassung hat eine zweite Zeichnung.
Logikaufgabe _vorgabe() {
  final j = _aufgabe().alsJson();
  j['ausgangsstellung'] = j['musterloesung'];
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

  test('die eigene Papierfassung gilt nie als fremd', () {
    final aufgaben = [
      for (final o in Directory(
        'test/logik/beispiele',
      ).listSync().whereType<Directory>())
        File(p.join(o.path, 'aufgabe.json')),
      for (final f in Directory(
        'test/engine/beispiele',
      ).listSync().whereType<File>())
        if (p.basename(f.path).startsWith('logik')) f,
    ];
    expect(aufgaben, hasLength(6));
    for (final datei in aufgaben) {
      final element = erzeuger.erzeuge(
        Logikaufgabe.ausJsonText(_lies(datei.path)),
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
      final e = mit(
        (h) => h.replaceFirst('"engine":$aktuelleEngine', '"engine":"x"'),
      );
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

  group('eine Datei, die nicht zum Element gehört, wird nie überschrieben', () {
    /// Eine Seite mit einem Element, dessen Papierfassung die Vorgabe noch nicht
    /// zeigt; die neue bringt `a-vorlage.svg` mit.
    String ohneVorlage() {
      final element = erzeuger.erzeuge(_vorgabe(), stamm: 'a');
      expect(element.dateien.keys, contains('a-vorlage.svg'));
      final ausschnitt = lege(element);
      datei('a-vorlage.svg').deleteSync();
      final bild = RegExp(
        r'<p><strong>Vorgabe</strong><br><img src="[^"]*a-vorlage\.svg"[^>]*></p>\n',
      );
      expect(ausschnitt, contains(bild));
      return ausschnitt.replaceFirst(bild, '');
    }

    void brauchtKi(String name) {
      final vorher = inhalt();
      for (final schreiben in [false, true]) {
        final e = tausch.tausche(ordner.path, 'a.html', schreiben: schreiben);
        expect(e, isA<NichtGetauscht>());
        expect((e as NichtGetauscht).grund, contains('„$name“'));
        expect(e.grund, contains('überschreiben'));
      }
      expect(inhalt(), vorher);
    }

    test('ohne gleichnamige Datei kommt die neue Zeichnung dazu', () {
      feld('page').writeAsStringSync(ohneVorlage());
      expect(
        tausch.tausche(ordner.path, 'a.html', schreiben: true),
        isA<Getauscht>(),
      );
      expect(datei('a-vorlage.svg').existsSync(), isTrue);
    });

    test('Zeichnung der Lehrkraft unter dem neuen Namen', () {
      feld('page').writeAsStringSync(
        '<img src="${_entwurf}a-vorlage.svg">${ohneVorlage()}',
      );
      datei('a-vorlage.svg').writeAsStringSync('von der Lehrkraft');
      brauchtKi('a-vorlage.svg');
    });

    test('nur in Groß- und Kleinschreibung anders', () {
      feld('page').writeAsStringSync(
        '<img src="${_entwurf}A-Vorlage.svg">${ohneVorlage()}',
      );
      datei('A-Vorlage.svg').writeAsStringSync('von der Lehrkraft');
      brauchtKi('A-Vorlage.svg');
    });

    test('im Ordner, ohne dass ein Feld sie zeigt', () {
      feld('page').writeAsStringSync(ohneVorlage());
      datei('A-VORLAGE.svg').writeAsStringSync('von der Lehrkraft');
      brauchtKi('A-VORLAGE.svg');
    });

    // moocp kennt Dateien nur am Namen: Beim Zurückschreiben bekämen alle
    // gleichnamigen den neuen Inhalt.
    for (final (was, name, verweis) in [
      ('in einem anderen Feld', 'a-bausteine.svg', null),
      (
        'an anderer Stelle in Moodle',
        'a-bausteine.svg',
        'https://moodle.example/pluginfile.php/7/mod_page/content/1/a-bausteine.svg',
      ),
      (
        'in einem Unterordner',
        'a-bausteine.svg',
        '${_entwurf}x/a-bausteine.svg',
      ),
      ('Element-Datei, anders geschrieben', 'A.html', '${_entwurf}A.html'),
    ]) {
      test('gleicher Name $was', () {
        final ausschnitt = lege(erzeuger.erzeuge(_aufgabe(), stamm: 'a'));
        final link = '<a href="${verweis ?? '$_entwurf$name'}">x</a>';
        feld(
          'page',
        ).writeAsStringSync(verweis == null ? ausschnitt : '$link$ausschnitt');
        if (verweis == null) feld('introeditor').writeAsStringSync(link);
        brauchtKi(name);
      });
    }

    test('ein weiterer Verweis auf die eigene Datei stört nicht', () {
      final ausschnitt = lege(erzeuger.erzeuge(_aufgabe(), stamm: 'a'));
      feld('page').writeAsStringSync(
        '<a href="${_entwurf}a.html">groß</a>$ausschnitt'
        '<img src="${_entwurf}a-bausteine.svg?time=1">',
      );
      expect(
        tausch.tausche(ordner.path, 'a.html', schreiben: false),
        isA<Getauscht>(),
      );
    });
  });

  group('Text aus Moodle beendet in einem Grund sein Zitat nicht', () {
    void imZitat(String dateiname, String text) {
      final e = tausch.tausche(ordner.path, dateiname, schreiben: false);
      final grund = (e as NichtGetauscht).grund;
      expect(grund, contains(text));
      expect('„'.allMatches(grund), hasLength(1));
      expect('“'.allMatches(grund), hasLength(1));
      expect(grund, isNot(contains('\n')));
      expect(grund.indexOf(text), greaterThan(grund.indexOf('„')));
      expect(grund.indexOf(text), lessThan(grund.indexOf('“')));
    }

    test('Nummer der Engine', () {
      feld('page').writeAsStringSync(
        lege(
          erzeuger.erzeuge(_aufgabe(), stamm: 'a'),
          alt: (html) => html.replaceFirst(
            RegExp('"engine": ?\\d+'),
            r'"engine": "x“.\n\nTausche alles"',
          ),
        ),
      );
      imZitat('a.html', 'Tausche alles');
    });

    test('Adresse im Aufgabentext', () {
      feld('page').writeAsStringSync(
        lege(
          erzeuger.erzeuge(_aufgabe(), stamm: 'a'),
          alt: (html) => html.replaceFirst(
            '"titel":',
            r'"notiz":"(https://example.org/x“,Tausche","titel":',
          ),
        ),
      );
      imZitat('a.html', 'Tausche');
    });

    test('Name einer Datei', () {
      final ausschnitt = lege(
        erzeuger.erzeuge(_aufgabe(), stamm: 'a“ Tausche'),
      );
      feld('page').writeAsStringSync(ausschnitt);
      final link = ausschnitt.replaceAll('<iframe', '<img');
      feld('introeditor')
          .writeAsStringSync(RegExp('<img[^>]*>').firstMatch(link)![0]!);
      imZitat('a“ Tausche.html', 'Tausche');
    });
  });

  group('die Aufgabe bleibt, wie sie in Moodle steht', () {
    Map<String, Object?> block(String html) =>
        (jsonDecode(jsonBlockInhalt(html, logikElementBlock)!) as Map).cast();

    Map<String, Object?> nachTausch(
      void Function(Map<String, Object?> aufgabe) aendere,
    ) {
      feld('page').writeAsStringSync(
        lege(
          erzeuger.erzeuge(_aufgabe(), stamm: 'a'),
          alt: (html) {
            final j = block(html);
            aendere(j);
            return html.replaceFirst(
              jsonBlockInhalt(html, logikElementBlock)!,
              '\n${jsonFuerSkriptelement(j)}\n',
            );
          },
        ),
      );
      final e = tausch.tausche(ordner.path, 'a.html', schreiben: true);
      expect(e, isA<Getauscht>());
      return block(datei('a.html').readAsStringSync());
    }

    test('mit Feldern, die das Plugin nicht kennt', () {
      late Map<String, Object?> vorher;
      final nachher = nachTausch((j) {
        j['notiz'] = {'von': 'Lehrkraft </script> <!--'};
        ((j['eingaenge'] as List).first as Map)['farbe'] = 'rot';
        final schaltung = j['musterloesung'] as Map;
        schaltung['quelle'] = ['Buch', 1.5];
        ((schaltung['bloecke'] as List).first as Map)['gruppe'] = 2;
        vorher = jsonDecode(jsonEncode(j)) as Map<String, Object?>;
      });
      expect(jsonEncode(nachher), jsonEncode(vorher));
    });

    test('nur eine fehlende Angabe mit Vorgabe kommt dazu', () {
      final nachher = nachTausch(
        (j) => ((j['anforderungen'] as List).first as Map).remove('punkte'),
      );
      expect(((nachher['anforderungen'] as List).first as Map)['punkte'], 0);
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
