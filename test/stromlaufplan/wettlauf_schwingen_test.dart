// Schwingen, das an der Reihenfolge der Betriebsmittel hängt, und Schritte mit
// zu vielen Reihenfolgen (docs/adr/0021-wettlauf.md): was der Simulationskern
// findet, was der Bericht dazu sagt und was ein Vergleich daraus macht. Die
// Schaltungen sind Beispiele; die Regeln kennen sie nicht.
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bericht.dart';
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import 'schaltungen.dart';

/// K1 schwingt nur weiter, wenn K3 oder K2 so spät schaltet, dass K1 seinen
/// Grund wieder hat: Schalten alle gemeinsam, kommt die Schaltung zur Ruhe.
final _nurEinzelnSchwingend = Relaisschaltung([
  'K1 = S1 & !K2 & !K3',
  'K2 = S1 & (!K2 | !K3)',
  'K3 = S1 & K1',
]);

/// K1 schaltet sich selbst ab, bis K2 einmal schnell genug angezogen hat.
final _k2BeendetEs = Relaisschaltung([
  'K1 = S1 & (K2 | !K1 & !K2)',
  'K2 = S1 & (K1 | K2)',
]);

/// Q1 und Q2 sperren sich; K9 schaltet sich selbst ab, sobald Q2 angezogen ist.
final _summerHinterQ2 = Relaisschaltung([
  'Q1 = S1 & !Q2',
  'Q2 = S1 & !Q1',
  'K9 = S1 & Q2 & !K9',
]);

final _summerNebenan = Relaisschaltung([
  'Q1 = S1 & !Q2',
  'Q2 = S1 & !Q1',
  'K9 = S1 & !K9',
]);

final _zweiKreise = Relaisschaltung([
  'K1 = S1 & !K1',
  'K2 = S1 & !K3',
  'K3 = S1 & K2',
]);

/// Der Gewinner bestimmt, welches Relais sich ständig selbst abschaltet.
final _jederSeinenKreis = Relaisschaltung([
  'Q1 = S1 & !Q2',
  'Q2 = S1 & !Q1',
  'K8 = S1 & Q1 & !K8',
  'K9 = S1 & Q2 & !K9',
]);

/// K2 schaltet sich ständig selbst ab, außer K3 zieht so spät an, dass K1 sich
/// vorher halten konnte.
final _k3KannEsBeenden = Relaisschaltung([
  'K1 = S1 & K2 & !K3 | S1 & K1 & K3',
  'K2 = S1 & !K1 & !K2',
  'K3 = S1',
]);

/// So viele Paare, die sich je gegenseitig sperren, an einem Schalter.
Relaisschaltung _paare(int anzahl) => Relaisschaltung([
  for (var i = 1; i <= anzahl; i++) ...['A$i = S1 & !B$i', 'B$i = S1 & !A$i'],
]);

/// Eine Aufgabe mit S1 als Schalter und [schuetze]; [anforderungen] sind
/// `immer`-Ausdrücke nach id.
Map<String, Object?> _aufgabe(
  List<String> schuetze, {
  Map<String, String> anforderungen = const {},
  List<String> zeitrelais = const [],
}) => {
  'titel': 'Test',
  'betriebsmittel': [
    {'kennzeichen': 'S1', 'art': 'schalter'},
    for (final k in schuetze) {'kennzeichen': k, 'art': 'schuetz'},
    for (final k in zeitrelais)
      {'kennzeichen': k, 'art': 'zeitrelais_anzug', 'zeit': 3},
  ],
  'anforderungen': [
    {'id': 'an', 'art': 'erreichbar', 'ausdruck': schuetze.first, 'punkte': 1},
    for (final e in anforderungen.entries)
      {'id': e.key, 'art': 'immer', 'ausdruck': e.value, 'punkte': 1},
  ],
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> einschalten(Relaisschaltung s) =>
      kern.einschalten(kern.uebersetze(null, s.plan)).alleEndstaende('S1');

  group('Simulation', () {
    test('ein Kreis, den es nur gibt, wenn die Einheiten einzeln schalten, ist '
        'Schwingen', () {
      final r = einschalten(_nurEinzelnSchwingend);
      expect(r['endstaende'], isNotEmpty);
      final schwingen = r['schwingen'] as Map;
      expect(schwingen['immer'], isFalse);
      expect(schwingen['kreise'], [
        ['K1', 'K2', 'K3'],
      ]);
    });

    test('schwingt es nur nach einem der Endstände, bleibt der andere', () {
      final r = einschalten(_summerHinterQ2);
      expect(r['endstaende'], hasLength(1));
      final schwingen = r['schwingen'] as Map;
      expect((schwingen['immer'], schwingen['abHier']), (false, true));
      expect(schwingen['kreise'], [
        ['K9'],
      ]);
      final ordnung = (schwingen['ordnung'] as List).single as Map;
      expect(((ordnung['einheiten'] as List).single as Map)['name'], 'Q2');
      expect((ordnung['vor'] as Map)['name'], 'Q1');
    });

    test('zwei Kreise ohne Verbindung: beide sind genannt', () {
      final r = einschalten(_zweiKreise);
      expect((r['schwingen'] as Map)['immer'], isTrue);
      final l = kern.einschalten(kern.uebersetze(null, _zweiKreise.plan))
        ..kippe('S1');
      expect(l.schwingend, ['K1', 'K2', 'K3']);
    });

    test('jeder Gewinner führt in einen anderen Kreis: beide sind genannt', () {
      final schwingen = einschalten(_jederSeinenKreis)['schwingen'] as Map;
      expect(schwingen['immer'], isTrue);
      expect(schwingen['kreise'], [
        ['K8'],
        ['K9'],
      ]);
    });

    test(
      'zwei Kreise, die es nur einzeln schaltend gibt: beide sind genannt',
      () {
        final schwingen =
            einschalten(
                  Relaisschaltung([
                    for (final n in ['1', '2']) ...[
                      'K$n = S1 & !L$n & !M$n',
                      'L$n = S1 & (!L$n | !M$n)',
                      'M$n = S1 & K$n',
                    ],
                  ]),
                )['schwingen']
                as Map;
        expect(schwingen['kreise'], [
          ['K1', 'L1', 'M1'],
          ['K2', 'L2', 'M2'],
        ]);
      },
    );

    test('kommt es bei sehr verschiedenen Schaltzeiten doch zur Ruhe, schwingt '
        'es nicht immer', () {
      final schwingen = einschalten(_k3KannEsBeenden)['schwingen'] as Map;
      expect((schwingen['immer'], schwingen['abHier']), (false, false));
    });

    test('ein Schritt mit zu vielen Reihenfolgen ist zu groß: kein Endstand, '
        'kein Schwingen, der Zustand bleibt stehen', () {
      expect(einschalten(_paare(3))['endstaende'], hasLength(8));
      final r = einschalten(_paare(6));
      expect(r['zuGross'], isTrue);
      expect(r['endstaende'], isEmpty);
      expect(r['schwingen'], isNull);
      final l = kern.einschalten(kern.uebersetze(null, _paare(6).plan))
        ..kippe('S1');
      expect(l.stabil, isFalse);
      expect(l.letztes['zuGross'], isTrue);
      expect(l.zustand['an'], everyElement(0));
      expect(l.zustand['bet'], [1]);
    });
  });

  group('Bericht', () {
    ({String satz, String ablauf, Map<String, Object?> bericht}) stabil(
      Relaisschaltung s, [
      List<String>? genannt,
    ]) {
      final b = kern.bericht(
        _aufgabe(genannt ?? [for (final r in s.relais) r.name]),
        s.plan,
      );
      expect(b['schwingt'], isTrue);
      expect(b['punkte'], 0);
      final z = zeile(b, 'stabil');
      return (
        satz: z['text'] as String,
        ablauf: (z['gegenbeispiel'] as List).last as String,
        bericht: b,
      );
    }

    test('schwingt es in jeder Reihenfolge, ist es eine Tatsache', () {
      for (final (s, wer) in [
        (_summerNebenan, 'K9 schaltet'),
        (_zweiKreise, 'K1, K2, K3 schalten'),
      ]) {
        final r = stabil(s);
        expect(
          r.satz,
          'Die Schaltung schwingt, es gibt 0 Punkte: $wer ständig hin und her.',
        );
        expect(
          r.ablauf,
          'Einschalten (S1 ist eingeschaltet) → Schaltung schwingt',
        );
        expect(
          zeile(r.bericht, 'an')['grund'],
          'Die Schaltung schwingt, deshalb ist nichts sicher prüfbar.',
        );
      }
    });

    test(
      'schwingt es immer, aber je nach Gewinner anders, steht beides da',
      () {
        expect(
          stabil(_jederSeinenKreis).satz,
          'Die Schaltung schwingt, es gibt 0 Punkte: Je nachdem, was zuerst '
          'schaltet: K8 oder K9 schaltet ständig hin und her.',
        );
      },
    );

    test('hängt es an der Reihenfolge, sagt der Satz, an welcher', () {
      final k2 = stabil(_k2BeendetEs);
      expect(
        k2.satz,
        'Die Schaltung kann schwingen, es gibt 0 Punkte: K1 schaltet ständig '
        'hin und her, wenn K1 jedes Mal abfällt, bevor K2 anzieht.',
      );
      expect(
        k2.ablauf,
        'Einschalten (S1 ist eingeschaltet) → Schaltung kann schwingen',
      );
      expect(
        zeile(k2.bericht, 'an')['grund'],
        'Die Schaltung kann schwingen, deshalb ist nichts sicher prüfbar.',
      );
      final q2 = stabil(_summerHinterQ2);
      expect(
        q2.satz,
        'Die Schaltung kann schwingen, es gibt 0 Punkte: K9 schaltet ständig '
        'hin und her, wenn Q2 anzieht, bevor Q1 anzieht.',
      );
      expect(
        q2.ablauf,
        'Einschalten (S1 ist eingeschaltet) → Q2 zieht zuerst an, Schaltung '
        'schwingt',
      );
    });

    test('ist keine kurze Regel möglich, bleibt es bei „je nachdem“', () {
      expect(
        stabil(_nurEinzelnSchwingend).satz,
        'Die Schaltung kann schwingen, es gibt 0 Punkte: K1, K2, K3 schalten '
        'ständig hin und her, je nachdem, was zuerst schaltet.',
      );
    });

    test('auch Geräte, die die Aufgabe nicht nennt, stehen mit Namen da', () {
      final r = stabil(_summerHinterQ2, ['Q1']);
      expect(r.satz, contains('K9 schaltet'));
      expect(r.satz, contains('wenn Q2 anzieht, bevor Q1 anzieht'));
      expect(r.ablauf, contains('Q2 zieht zuerst an'));
    });

    test('ein zu großer Schritt gibt keine Punkte und einen klaren Satz', () {
      final aufgabe = _aufgabe(
        ['A1', 'B1'],
        anforderungen: {'nie': 'nicht (A1 und B1)'},
      );
      final b = kern.bericht(aufgabe, _paare(6).plan);
      expect(b['gueltig'], isFalse);
      expect(b['punkte'], 0);
      expect(
        (b['fehler'] as List).single,
        contains(
          'Bei einem einzigen Schritt schalten so viele Schütze und Relais '
          'zugleich, dass es mehr als 1000 mögliche Zustände gibt. Das lässt '
          'sich nicht prüfen.',
        ),
      );
      expect(
        PlanBericht.ausJson(JsonObjekt.von(b, 'Bericht')).zuGrossZumPruefen,
        isTrue,
      );
    });
  });

  group('Vergleich', () {
    final aufgabe = _aufgabe(['Q1']);
    final ruhig = Relaisschaltung([
      'Q1 = S1 & !Q2',
      'Q2 = S1 & !Q1',
      'K9 = S1 & Q2',
    ]);

    Map<String, Object?> vergleiche(
      Relaisschaltung a,
      Relaisschaltung b, [
      Map<String, Object?>? andere,
    ]) => (kern.rufe('PlanPruef.vergleiche', [
      andere ?? aufgabe,
      a.plan,
      b.plan,
    ]) as Map).cast();

    test('kann nur ein Plan schwingen, ist das der Unterschied', () {
      final r = vergleiche(_summerHinterQ2, ruhig);
      expect(r['ergebnis'], 'verschieden');
      expect(r['alt'], contains('„der Plan schwingt“'));
      expect(
        r['unterschiede'],
        contains('Der bisherige Plan kann schwingen, der andere nicht.'),
      );
      expect(
        vergleiche(ruhig, _summerHinterQ2)['unterschiede'],
        contains('Der neue Plan kann schwingen, der andere nicht.'),
      );
    });

    test('immer schwingen und schwingen können sind verschieden, obwohl beide '
        '0 Punkte bekommen', () {
      final r = vergleiche(_summerNebenan, _summerHinterQ2);
      expect(r['ergebnis'], 'verschieden');
      expect(r['unterschiede'], [
        'Der bisherige Plan schwingt immer, der andere kann auch zur Ruhe '
            'kommen.',
      ]);
      expect(vergleiche(_summerNebenan, ruhig)['unterschiede'], [
        'Der bisherige Plan schwingt, der andere nicht.',
      ]);
      for (final s in [_summerNebenan, _summerHinterQ2]) {
        expect(vergleiche(s, s)['ergebnis'], 'gleich');
      }
    });

    test('ein Ereignis, das es nur nach einem der Endstände gibt, lässt die '
        'anderen stehen', () {
      // H1 und H2 nennt die Aufgabe nicht. K3 läuft einmal nur, wenn H1
      // gewinnt, einmal immer.
      Relaisschaltung plan(String k3) => Relaisschaltung([
        'H1 = S1 & !H2',
        'H2 = S1 & !H1',
        'K3:anzug = S1$k3',
        'Q1 = K3',
      ]);
      final mitZeit = _aufgabe(['Q1'], zeitrelais: ['K3']);
      final r = vergleiche(plan(' & H1'), plan(''), mitZeit);
      expect(r['ergebnis'], 'verschieden');
      expect((r['folge'] as List).last, startsWith('Die Zeit von K3 läuft ab'));
      expect(
        r['alt'],
        'je nachdem, was zuerst schaltet: „alles aus“ oder „Q1 angezogen, K3 '
        'angezogen“',
      );
      expect(
        vergleiche(plan(''), plan(' & H1'), mitZeit)['ergebnis'],
        'verschieden',
      );
    });

    test('ein zu großer Schritt ist unbestimmt, nie gleich', () {
      final s = _paare(6);
      final r = vergleiche(s, s, _aufgabe(['A1']));
      expect(r['ergebnis'], 'unbestimmt');
      expect(r['grund'], contains('mehr als 1000 mögliche Zustände'));
    });
  });
}
