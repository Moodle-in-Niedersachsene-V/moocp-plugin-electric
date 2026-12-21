// Die Abnahme in Maxima (`logo-abnahme.mac`): Maxima rechnet in der STACK-Frage
// nicht selbst, sondern prüft, dass die Auswertung im Antwortfeld zur Schaltung
// und zur Frage gehört (derselbe Hash wie `kennzeichen` in `logo-pruef.js`), und
// übernimmt Punkte und Rückmeldung. Mit Maxima als Prozess; ohne Maxima mit
// Hinweis übersprungen.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/kern_zugriff.dart';
import '../support/maxima.dart';
import '../support/steinmuehle_pruefbeispiel.dart';

const _kennung = 4711;
const _unbestaetigt =
    'Die Auswertung deiner Lösung konnte nicht bestätigt werden. '
    'Deine Lehrkraft sieht sie sich an.';

void main() {
  late KernZugriff kern;

  setUpAll(() async {
    kern = await KernZugriff.laden();
    kern.ladeAufgabe('ticket', pruefbeispielAufgabe);
  });
  tearDownAll(() => kern.freigeben());

  /// Ruft `lk_abnahme` für jeden Fall auf: (Kennung der Frage, ans1, ans3).
  Future<List<({int punkte, String text})>> abnahme(
    List<({int kennung, Object? ans1, Object? ans3})> faelle,
  ) async {
    final web = await findeWebOrdner();
    final datei = p
        .join(web.path, 'logik', 'kern', 'logo-abnahme.mac')
        .replaceAll(r'\', '/');
    final zeilen = ['load("stringproc")\$'];
    for (final (i, f) in faelle.indexed) {
      // jsonEncode einer Zeichenkette ist auch ein Maxima-Zeichenkettenliteral
      // (die Texte enthalten keinen Rückstrich und keine Anführungszeichen).
      zeilen.add(
        'lk_r: lk_abnahme(98765, ${f.kennung}, 25, ${jsonEncode(f.ans1)}, '
        '${f.ans3 is String ? jsonEncode(f.ans3) : f.ans3})\$',
      );
      zeilen.add('printf(true, "LKABN ~d ~d~%", $i, lk_r[1])\$');
      zeilen.add('printf(true, "LKTXT ~d ~a~%", $i, lk_r[2])\$');
    }
    final aus = await fuehreMaximaAus(zeilen.join('\n'), zusatz: [datei]);
    final punkte = RegExp(
      r'^LKABN (\d+) (\d+)\s*$',
      multiLine: true,
    ).allMatches(aus).map((m) => (int.parse(m[1]!), int.parse(m[2]!))).toList();
    // Der Text kann lang sein; Maxima bricht Zeilen bei der Ausgabe nicht um,
    // solange sie mit printf geschrieben werden.
    final texte = RegExp(r'^LKTXT (\d+) (.*)$', multiLine: true)
        .allMatches(aus)
        .map((m) => (int.parse(m[1]!), m[2]!.trimRight()))
        .toList();
    expect(punkte, hasLength(faelle.length), reason: aus);
    expect(texte, hasLength(faelle.length), reason: aus);
    return [
      for (var i = 0; i < faelle.length; i++)
        (punkte: punkte[i].$2, text: texte[i].$2),
    ];
  }

  test(
    'Maxima nimmt die Auswertung des Editors an und weist alles andere ab',
    () async {
      // Die Korrektur dieser Lösung steht weit hinten in der Suche: Mit
      // budgetMs 0 läuft sie in Stücken, und zuerst steht die Auswertung ohne
      // die Zeile „Nur ein Fehler“ im Feld.
      final fehler = kern.auswerten('ticket', pruefbeispielFehler);
      final muster = kern.auswerten('ticket', pruefbeispielMuster);
      final stuecke = kern.auswerten(
        'ticket',
        pruefbeispielFehler,
        budgetMs: 0,
      );
      expect(
        stuecke,
        hasLength(2),
        reason: 'erst ohne, dann mit der Zeile „Nur ein Fehler“',
      );
      final a1Fehler = jsonDecode(fehler.single[0] as String);
      final a3Fehler = fehler.single[1] as String;
      final a1Muster = jsonDecode(muster.single[0] as String);
      final a3Muster = muster.single[1] as String;
      final teile = a3Fehler.split(';');
      String mit(int i, String neu) => (teile.toList()..[i] = neu).join(';');
      final textFehler = teile.sublist(2).join(';');
      expect(
        textFehler,
        contains('Eingang 2 von B003'),
        reason: 'Umlaute und Text prüfen',
      );

      final faelle = <({String name, int kennung, Object? ans1, Object? ans3})>[
        (name: 'Fehlerfall', kennung: _kennung, ans1: a1Fehler, ans3: a3Fehler),
        (name: 'Muster', kennung: _kennung, ans1: a1Muster, ans3: a3Muster),
        (
          name: 'mehr Punkte',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: mit(0, '25'),
        ),
        (
          name: 'anderer Text',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: '$a3Fehler x',
        ),
        (
          name: 'andere Schaltung',
          kennung: _kennung,
          ans1: a1Muster,
          ans3: a3Fehler,
        ),
        (
          name: 'andere Frage',
          kennung: _kennung + 1,
          ans1: a1Fehler,
          ans3: a3Fehler,
        ),
        (
          name: 'Suche läuft noch',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: stuecke.first[1],
        ),
        (
          name: 'Suche fertig',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: stuecke.last[1],
        ),
        (name: 'leer', kennung: _kennung, ans1: a1Fehler, ans3: ''),
        (name: 'kein Hash', kennung: _kennung, ans1: a1Fehler, ans3: '23;;'),
        (
          name: 'zu wenige Teile',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: '23;5',
        ),
        (
          name: 'keine Ziffern',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: 'kill(all);1;',
        ),
        (
          name: 'Punkte zu groß',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: '99;1;',
        ),
        (
          name: 'keine Zeichenkette',
          kennung: _kennung,
          ans1: a1Fehler,
          ans3: 7,
        ),
        (name: 'ans1 keine Liste', kennung: _kennung, ans1: 5, ans3: a3Fehler),
      ];
      final r = await abnahme([
        for (final f in faelle)
          (kennung: f.kennung, ans1: f.ans1, ans3: f.ans3),
      ]);
      Map<String, ({int punkte, String text})> nach() => {
        for (final (i, f) in faelle.indexed) f.name: r[i],
      };
      final e = nach();
      expect(e['Fehlerfall'], (punkte: 23, text: textFehler));
      expect(e['Muster'], (punkte: 25, text: ''));
      expect(e['Suche fertig'], (punkte: 23, text: textFehler));
      expect(e['Suche läuft noch']!.punkte, 23);
      expect(e['Suche läuft noch']!.text, isNot(contains('Nur ein Fehler')));
      expect(e['Suche läuft noch']!.text, isNot(_unbestaetigt));
      for (final name in [
        'mehr Punkte',
        'anderer Text',
        'andere Schaltung',
        'andere Frage',
        'leer',
        'kein Hash',
        'zu wenige Teile',
        'keine Ziffern',
        'Punkte zu groß',
        'keine Zeichenkette',
        'ans1 keine Liste',
      ]) {
        expect(e[name], (punkte: 0, text: _unbestaetigt), reason: name);
      }
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );

  test(
    'Maxima nimmt die gekürzte Auswertung eines Testfalls an',
    () async {
      final fehler = kern.auswerten('ticket', pruefbeispielFehler).single;
      final a3 = fehler[1] as String;
      final pruefkern = await JsPruefkern.laden();
      addTearDown(pruefkern.freigeben);
      const grenze = 90;
      final gekuerzt = pruefkern.kuerzeAuswertung(
        a3,
        fehler[0] as String,
        kennung: _kennung,
        schluessel: 98765,
        maxBytes: grenze,
      );
      expect(gekuerzt, isNot(a3));
      expect(utf8.encode(gekuerzt).length, lessThanOrEqualTo(grenze));
      expect(gekuerzt, endsWith('…'));
      final ungekuerzt = a3.split(';').sublist(2).join(';');
      final r = await abnahme([
        (
          kennung: _kennung,
          ans1: jsonDecode(fehler[0] as String),
          ans3: gekuerzt,
        ),
        // Der Hash gehört zum gekürzten Text: mit dem alten Hash scheitert es.
        (
          kennung: _kennung,
          ans1: jsonDecode(fehler[0] as String),
          ans3:
              '${a3.split(';').take(2).join(';')};${gekuerzt.split(';').sublist(2).join(';')}',
        ),
      ]);
      expect(r[0].punkte, 23);
      expect(r[0].text, gekuerzt.split(';').sublist(2).join(';'));
      expect(ungekuerzt, startsWith(r[0].text.replaceAll('…', '')));
      expect(r[1], (punkte: 0, text: _unbestaetigt));
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );

  List<Object?> flach(List<Object?> l) => [
    for (final x in l) ...(x is List<Object?> ? flach(x) : [x]),
  ];

  test(
    'Maxima nimmt eine Auswertung mit „=“ und „\$\$“ im Text an',
    () async {
      final fehler = kern.auswerten('ticket', pruefbeispielFehler).single;
      final ans1 = jsonDecode(fehler[0] as String) as List<Object?>;
      final text = kern.rufe('ElektroAuswertung.bereinigeText', [
        'Kontakt = Q1 und \$\$ onclick=1',
      ]) as String;
      expect(text, 'Kontakt ＝ Q1 und ＄＄ onclick＝1');
      final z = kern.rufe('ElektroAuswertung.kennzeichen', [
        98765,
        _kennung,
        flach(ans1),
        23,
        text,
      ]);
      final r = await abnahme([
        (kennung: _kennung, ans1: ans1, ans3: '23;$z;$text'),
      ]);
      expect(r.single, (punkte: 23, text: text));
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );

  test('die Datei logo-abnahme.mac gehört zu den Quellen der Frage', () async {
    final web = await findeWebOrdner();
    expect(
      File(p.join(web.path, 'logik', 'kern', 'logo-abnahme.mac')).existsSync(),
      isTrue,
    );
  });
}
