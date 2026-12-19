// Die öffentliche Oberfläche `package:elektro/logik.dart`: Dieser Test
// importiert nichts anderes aus dem Paket und erreicht damit, was ein fremdes
// Programm braucht, um zu einer Antwort auf eine Frage dieses Plugins die
// Tatsachen der Bewertung zu rechnen. Die Frage kommt aus den Vergleichsdaten.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/logik.dart';
import 'package:test/test.dart';

String _entschluesselt(String s) =>
    s.replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');

void main() {
  late JsPruefkern kern;
  late String xml;

  String variablen() => _entschluesselt(
    RegExp(r'<questionvariables><text>([\s\S]*?)</text>').firstMatch(xml)![1]!,
  );

  setUpAll(() async {
    kern = await JsPruefkern.laden(webOrdner: Directory('web'));
    xml = File('test/logik/vergleich/muehle-band/aufgabe.stack.xml')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
  });
  tearDownAll(() => kern.freigeben());

  test('aus Fragenvariablen und Antwortfeldern zu den Tatsachen', () {
    final daten = frageDatenAusFragenvariablen(variablen());
    expect(daten.aufgabe.musterloesung, isNotNull);
    expect(daten.hoechst, greaterThan(0));
    expect(
      aufgabeAusFragenvariablen(variablen()).alsJson(),
      daten.aufgabe.alsJson(),
    );

    // Der Testfall der Musterlösung trägt ans1 und ans3, wie der Editor sie
    // schreibt.
    String eingabe(String name) => _entschluesselt(
      RegExp(
        '<description>Musterlösung: [\\s\\S]*?'
        '<name>$name</name><value>([^<]*)</value>',
      ).firstMatch(xml)![1]!,
    );
    final ans2 = jsonEncode(daten.aufgabe.musterloesung!.alsJson());
    final abnahme = rechneAbnahmeNach(
      kern,
      daten,
      ans1: eingabe('ans1'),
      ans2: ans2,
      ans3: eingabe('ans3'),
    );

    switch (abnahme) {
      case AbnahmeUnlesbar(:final grund):
        fail('unlesbar: $grund');
      case AbnahmeGerechnet(
        :final antwortPasst,
        :final bestaetigt,
        :final auswertung,
        :final bericht,
      ):
        expect(antwortPasst, isTrue);
        expect(bestaetigt, isTrue);
        expect(auswertung!.punkte, bericht.punkte);
        expect(bericht.punkte, daten.hoechst);
        expect(bericht.gueltig, isTrue);
        expect(bericht.ergebnisse, isNotEmpty);
        expect(
          Bericht.ausJson(JsonObjekt.von(bericht.alsJson(), 'Bericht')).punkte,
          bericht.punkte,
        );
    }
  });

  test('Bewertung über die Schnittstelle Pruefkern', () {
    final Pruefkern pruefkern = kern;
    final aufgabe = frageDatenAusFragenvariablen(variablen()).aufgabe;
    final berichte = Bewertung(pruefkern).bewerte(aufgabe, [Schaltung.leer]);
    expect(berichte.single.punkte, 0);
  });

  test('Netzliste und Aufbauvergleich einer Antwort', () {
    final aufgabe = frageDatenAusFragenvariablen(variablen()).aufgabe;
    final muster = aufgabe.musterloesung!;
    // ans2 einer Abgabe: dieselbe Schaltung, Bausteine in anderer Reihenfolge
    // und an anderer Stelle, dazu Freitext aus dem Editor.
    final ans2 = jsonEncode({
      'einstellungen': {
        'I1': {'name': 'Mein Taster'},
      },
      'bloecke': [
        for (final b in muster.bloecke.reversed) {...b.alsJson(), 'x': 1},
      ],
    });
    final abgabe = Schaltung.ausJsonText(ans2);

    final text = netzliste(abgabe, aufgabe: aufgabe);
    expect(text, netzliste(muster, aufgabe: aufgabe));
    expect(text, contains('Q1 = B004'));
    expect(text, isNot(contains('Mein Taster')));

    expect(
      vergleicheAufbau(abgabe, muster, aufgabe: aufgabe),
      isA<AufbauGleich>(),
    );
    final ohneNot = Schaltung(
      bloecke: [
        for (final b in muster.bloecke)
          b.id == 'B007'
              ? Baustein(id: b.id, typ: b.typ, ein: ['B003', 'B004'])
              : b,
      ],
    );
    switch (vergleicheAufbau(ohneNot, muster, aufgabe: aufgabe)) {
      case AufbauGleich():
        fail('gleich');
      case AufbauVerschieden(:final unterschiede, :final hinweise):
        expect(unterschiede, [
          'An einem Eingang des ODER am Eingang R des RS vor Q2 (B007) '
              'liegt ein RS (B004) statt eines NICHT.',
        ]);
        expect(hinweise, [
          'In der Schaltung ohne Verbindung zu einem Ausgang: B006.',
        ]);
    }
  });

  test('unlesbare Fragenvariablen sind ein klarer Fehler', () {
    expect(
      () => frageDatenAusFragenvariablen('x: 1;'),
      throwsA(isA<LogikFormatFehler>()),
    );
  });
}
