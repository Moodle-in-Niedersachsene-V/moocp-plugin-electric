// Orakeltests für den Maxima-Prüfkern (`logo-kern.mac`) an Zufallsschaltungen.
//
// Als Gegenprobe dient die unabhängige, einfache JS-Simulation (`logo-sim.js`,
// in QuickJS), die von Hand Schritt für Schritt durchspielt. Drei Prüfungen je
// Startwert:
//
//   a) Einschwingen gleich: Der optimierte Maxima-Kern (`lk_einschwingen`),
//      das volle Durchrechnen in Maxima (`einschwingen-voll.mac`) und die
//      JS-Simulation liefern auf zufälligen Bedienfolgen dieselben
//      Bausteinwerte, auch beim Schwingen.
//   b) Gegenbeispiele nachspielen: Start und Ablauf jeder verletzten
//      „stabil“- oder „immer“-Anforderung führen in der Simulation wirklich
//      zum Fehler, und der Ablauf ist nicht länger als nötig (Vorgänger-Schritte
//      sind in Ordnung).
//   c) Zufällige Bedienfolgen finden, was der Kern übersehen hätte: Verletzt
//      ein erreichter Schritt eine „immer“-Anforderung, muss der Kern sie als
//      verletzt melden (mit höchstens so langem Ablauf); erfüllt ein erreichter
//      Zustand eine „erreichbar“-Anforderung, muss der Kern sie als erfüllt
//      melden.
//
// Alles trägt den Tag `maxima` und wird ohne Maxima mit Hinweis übersprungen.
import 'dart:convert';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:test/test.dart';

import '../support/befunde.dart';
import '../support/kern_zugriff.dart';
import '../support/maxima.dart';
import '../support/maxima_bericht.dart';
import '../support/zufall.dart';

const _seeds = [1, 2, 3, 4];
const _schaltungen = 20;
const _eingaenge = 6;
const _bausteine = 15;

const _aFolgen = 3; // a) Bedienfolgen je Schaltung
const _aWechsel = 40; // a) Wechsel je Folge
const _cFolgen = 200; // c) Bedienfolgen je Schaltung
const _cSchritte = 30; // c) Schritte je Folge

const _vollMac = 'test/logik/einschwingen-voll.mac';

typedef _Json = Map<String, Object?>;

/// Maxima: Folge der Bausteinwerte (Einschalten, dann je Wechsel); endet mit
/// `false`, sobald die Schaltung schwingt.
const _maximaFolge = r'''
lk_test_folge(bl, art, p0, schritte, voll) := block([m, n, vb, ve, p, w, folge],
  bl: lk_intern(bl), m: length(bl), n: length(art),
  [vb, ve]: lk_verbraucher(bl, n),
  p: copylist(p0),
  w: if voll then lk_einschwingen_voll(bl, lk_sig(lk_oe(art), p), lk_startwerte(bl))
     else lk_einschwingen(bl, lk_sig(lk_oe(art), p), lk_startwerte(bl), makelist(j, j, 1, m), vb),
  folge: [w],
  for i in schritte do (
    if w = false then return(false),
    p[i]: 1 - p[i],
    w: if voll then lk_einschwingen_voll(bl, lk_sig(lk_oe(art), p), w)
       else lk_einschwingen(bl, lk_sig(lk_oe(art), p), w, ve[i], vb),
    folge: endcons(w, folge)),
  folge)$
''';

/// Eingangsnummern (ab 1) der gesetzten Bits einer Maske.
List<int> _maskeZuStart(int maske, int n) => [
  for (var i = 0; i < n; i++)
    if ((maske >> i) & 1 == 1) i + 1,
];

int _startZuMaske(List<int> start) =>
    start.fold(0, (m, i) => m | (1 << (i - 1)));

String _ablaufText(List<int> start, List<List<int>> ablauf) {
  final schritte = ablauf.map((s) => 'E${s[0]}=${s[1]}').join(' ');
  return 'Start Ein: [${start.join(',')}]; Schritte: '
      '${schritte.isEmpty ? '(nur Einschalten)' : schritte}';
}

String _kopf(int seed, int k) => 'Startwert $seed, Schaltung $k';

/// Index des ersten Unterschieds zweier Folgen, sonst -1.
int _erstesAbweichen(List<Object?> a, List<Object?> b) {
  final n = a.length > b.length ? a.length : b.length;
  for (var j = 0; j < n; j++) {
    final x = j < a.length ? jsonEncode(a[j]) : null;
    final y = j < b.length ? jsonEncode(b[j]) : null;
    if (x != y) return j;
  }
  return -1;
}

List<List<int>> _paare(Object? ablauf) => [
  for (final s in ablauf as List) [for (final x in s as List) x as int],
];

/// Schaltungen, Netze und Maxima-Berichte für einen Startwert; die Berichte
/// sind ein einziger Maxima-Lauf, den b) und c) teilen.
class _Lauf {
  final int seed;
  final String schluessel;
  final _Json aufgabe;
  final List<_Json> schaltungen;
  final List<int> netze;
  Future<List<_Json>>? _berichte;

  _Lauf._(
    this.seed,
    this.schluessel,
    this.aufgabe,
    this.schaltungen,
    this.netze,
  );

  factory _Lauf(KernZugriff kern, int seed) {
    final z = erzeugeZufallsschaltungen(
      _schaltungen,
      _eingaenge,
      _bausteine,
      seed,
    );
    final schluessel = 'orakel-$seed';
    kern.ladeAufgabe(schluessel, z.aufgabe);
    final netze = [
      for (final (k, s) in z.schaltungen.indexed)
        () {
          final u = kern.uebersetze(schluessel, s);
          if (u.fehler.isNotEmpty) {
            fail('${_kopf(seed, k)}: ungültige Zufallsschaltung');
          }
          return u.netz;
        }(),
    ];
    return _Lauf._(seed, schluessel, z.aufgabe, z.schaltungen, netze);
  }

  Future<List<_Json>> berichte(
    KernZugriff kern,
    MaximaUebersetzung uebersetzung,
  ) => _berichte ??= maximaBerichte(
    kern,
    uebersetzung,
    schluessel,
    aufgabe,
    schaltungen,
  );

  List<_Json> get anforderungen => [
    for (final a in aufgabe['anforderungen'] as List) (a as Map).cast(),
  ];
}

/// Wie `test`, aber mit Maxima: getaggt, ohne Maxima mit Hinweis übersprungen.
void _maximaTest(String name, Future<void> Function() rumpf) =>
    test(name, rumpf, tags: 'maxima', skip: maximaFehlt);

void main() {
  late KernZugriff kern;
  late JsPruefkern pruefkern;
  late MaximaUebersetzung uebersetzung;

  setUpAll(() async {
    kern = await KernZugriff.laden();
    pruefkern = await JsPruefkern.laden();
    uebersetzung = MaximaUebersetzung(pruefkern);
  });
  tearDownAll(() {
    kern.freigeben();
    pruefkern.freigeben();
  });

  for (final seed in _seeds) {
    // Die Zufallsschaltungen werden erst im ersten Test gebildet, damit ein
    // übersprungener Lauf nichts rechnet.
    _Lauf? gemeinsam;
    _Lauf holeLauf() => gemeinsam ??= _Lauf(kern, seed);

    // --------------------------------------------------------------------
    // a) Einschwingen: optimiert = voll = JS
    // --------------------------------------------------------------------

    _maximaTest(
      'Orakel Startwert $seed: a) Einschwingen optimiert = voll = JS',
      () async {
        final l = holeLauf();
        final n = _eingaenge;
        final art = kern.arten(l.schluessel);
        final masken = kern.startMasken(l.schluessel);

        // Folgen festlegen und den Maxima-Code für alle in einem Lauf bauen.
        final folgen =
            <({int k, int f, List<int> start, List<int> schritte})>[];
        final zeilen = [_maximaFolge, 'lk_art: ${jsonEncode(art)}\$'];
        for (final (k, s) in l.schaltungen.indexed) {
          final zufall = Zufall(seed * 1000003 + k * 7919 + 17);
          final bl = kern.antwortListe(l.schluessel, s)[0];
          zeilen.add('lk_bl: ${jsonEncode(bl)}\$');
          for (var f = 0; f < _aFolgen; f++) {
            final maske = zufall.wahl(masken);
            final start = _maskeZuStart(maske, n);
            final schritte = [
              for (var i = 0; i < _aWechsel; i++) 1 + zufall.ganz(n),
            ];
            final nr = folgen.length;
            folgen.add((k: k, f: f, start: start, schritte: schritte));
            final p0 = [for (var i = 0; i < n; i++) (maske >> i) & 1];
            for (final (marke, voll) in [
              ('LKOPT', 'false'),
              ('LKVOLL', 'true'),
            ]) {
              zeilen.add(
                'printf(true, "$marke ~d 0 ~a~%", $nr, string(lk_test_folge('
                'lk_bl, lk_art, ${jsonEncode(p0)}, ${jsonEncode(schritte)}, '
                '$voll)))\$',
              );
            }
          }
        }
        final aus = await fuehreMaximaAus(
          zeilen.join('\n'),
          zusatz: [_vollMac],
        );
        final opt = leseErgebnisse(aus, 'LKOPT', folgen.length);
        final voll = leseErgebnisse(aus, 'LKVOLL', folgen.length);

        final befunde = <String>[];
        var schwingend = 0;
        var zustaende = 0;
        for (final (nr, f) in folgen.indexed) {
          final js = kern.folge(l.netze[f.k], f.start, f.schritte);
          if (js.last == false) schwingend++;
          zustaende += js.length;
          for (final (name, folge) in [
            ('Maxima optimiert', opt[nr].ergebnis as List<Object?>),
            ('Maxima voll', voll[nr].ergebnis as List<Object?>),
          ]) {
            final j = _erstesAbweichen(folge, js);
            if (j >= 0) {
              befunde.add(
                '${_kopf(seed, f.k)}, Folge ${f.f}: $name weicht von JS ab im '
                'Zustand $j (Start Ein [${f.start.join(',')}], Wechsel '
                '${f.schritte.take(j).join(' ')}): $name '
                '${jsonEncode(j < folge.length ? folge[j] : null)}, JS '
                '${jsonEncode(j < js.length ? js[j] : null)}',
              );
            }
          }
        }
        printOnFailure(
          '${folgen.length} Folgen, $zustaende Zustände, davon $schwingend '
          'Folgen mit Schwingen',
        );
        keineBefunde(befunde, 'Startwert $seed, a) Einschwingen');
      },
    );

    // --------------------------------------------------------------------
    // b) Gegenbeispiele nachspielen
    // --------------------------------------------------------------------

    /// Prüft ein Gegenbeispiel (Start und Ablauf aus dem Kern) mit der
    /// Simulation; liefert einen Befund oder `null`. [idx] 0 ist „stabil“,
    /// sonst die Anforderung idx - 1.
    String? pruefeGegenbeispiel(_Lauf l, int k, int idx, _Json r) {
      final n = _eingaenge;
      final anf = idx == 0 ? null : l.anforderungen[idx - 1];
      final name = idx == 0 ? 'stabil' : '${anf!['id']} („${anf['ausdruck']}“)';
      String melde(String text, List<int> start, List<List<int>> ablauf) =>
          '${_kopf(l.seed, k)}, Anforderung $name: $text. '
          '${_ablaufText(start, ablauf)}';

      if (r['start'] is! List || r['ablauf'] is! List) {
        return melde('Start oder Ablauf fehlt', const [], const []);
      }
      final start = [for (final i in r['start'] as List) i as int];
      final ablauf = _paare(r['ablauf']);
      if (!start.every((i) => i >= 1 && i <= n)) {
        return melde('Start nennt einen unbekannten Eingang', start, ablauf);
      }
      if (!kern.startMasken(l.schluessel).contains(_startZuMaske(start))) {
        return melde(
          'Start ist kein möglicher Einschaltzustand',
          start,
          ablauf,
        );
      }
      for (final s in ablauf) {
        if (s[0] < 1 || s[0] > n) {
          return melde(
            'Ablauf nennt den unbekannten Eingang ${s[0]}',
            start,
            ablauf,
          );
        }
      }
      final z = kern.spiele(
        l.schluessel,
        l.netze[k],
        start,
        ablauf,
        anforderung: idx,
      );
      for (final (j, s) in ablauf.indexed) {
        if ((z.masken[j + 1] >> (s[0] - 1)) & 1 != s[1]) {
          return melde(
            'Schritt E${s[0]}=${s[1]} passt nicht zur Schaltstellung',
            start,
            ablauf,
          );
        }
      }
      final letzter = z.masken.length - 1;

      if (idx == 0) {
        final frueh = z.stabil.sublist(0, letzter).indexOf(false);
        if (frueh >= 0) {
          return melde(
            'schwingt schon im Zustand $frueh, der Ablauf ist zu lang',
            start,
            ablauf,
          );
        }
        if (z.stabil[letzter]) {
          return melde('der letzte Zustand schwingt nicht', start, ablauf);
        }
        return null;
      }

      final instabil = z.stabil.indexOf(false);
      if (instabil >= 0) {
        return melde(
          'schwingt im Zustand $instabil, obwohl die Anforderung verletzt '
          'sein soll',
          start,
          ablauf,
        );
      }
      for (var j = 0; j <= letzter; j++) {
        if (j < letzter && z.werte[j] == 0) {
          return melde(
            'schon im Schritt $j verletzt, der Ablauf ist zu lang',
            start,
            ablauf,
          );
        }
        if (j == letzter && z.werte[j] != 0) {
          return melde(
            'im letzten Schritt ist die Anforderung erfüllt',
            start,
            ablauf,
          );
        }
      }
      return null;
    }

    _maximaTest(
      'Orakel Startwert $seed: b) Gegenbeispiele lassen sich nachspielen',
      () async {
        final l = holeLauf();
        final befunde = <String>[];
        var geprueft = 0;
        for (final (k, b) in (await l.berichte(kern, uebersetzung)).indexed) {
          if (b['gueltig'] != true) {
            befunde.add(
              '${_kopf(seed, k)}: Prüfkern lehnt die Zufallsschaltung ab '
              '(${(b['fehler'] as List).join(' ')})',
            );
            continue;
          }
          for (final (idx, r) in (b['ergebnisse'] as List).indexed) {
            final ergebnis = (r as Map).cast<String, Object?>();
            final hatAblauf =
                idx == 0 || l.anforderungen[idx - 1]['art'] == 'immer';
            if (ergebnis['erfuellt'] == true || !hatAblauf) continue;
            geprueft++;
            final befund = pruefeGegenbeispiel(l, k, idx, ergebnis);
            if (befund != null) befunde.add(befund);
          }
        }
        printOnFailure('$geprueft Gegenbeispiele nachgespielt');
        keineBefunde(befunde, 'Startwert $seed, b) Gegenbeispiele');
      },
    );

    // --------------------------------------------------------------------
    // c) Zufällige Bedienfolgen
    // --------------------------------------------------------------------

    _maximaTest(
      'Orakel Startwert $seed: c) Zufällige Bedienfolgen widersprechen dem Kern nicht',
      () async {
        final l = holeLauf();
        final n = _eingaenge;
        final masken = kern.startMasken(l.schluessel);
        final anf = l.anforderungen;
        final befunde = <String>[];
        final gemeldet = <String>{};
        var schaltungenGeprueft = 0;
        var schritte = 0;
        var verletzungen = 0;
        var erreicht = 0;

        final berichte = await l.berichte(kern, uebersetzung);
        for (final (k, b) in berichte.indexed) {
          if (b['gueltig'] != true) {
            befunde.add(
              '${_kopf(seed, k)}: Prüfkern lehnt die Zufallsschaltung ab '
              '(${(b['fehler'] as List).join(' ')})',
            );
            continue;
          }
          final ergebnisse = [
            for (final r in b['ergebnisse'] as List)
              (r as Map).cast<String, Object?>(),
          ];
          // Schwingt die Schaltung, ist sonst nichts prüfbar.
          if (ergebnisse[0]['erfuellt'] != true) continue;
          schaltungenGeprueft++;
          final zufall = Zufall(seed * 1000003 + k * 7919 + 4711);

          /// Prüft den Zustand t einer Bedienfolge: Schritt vor → nach, erreicht
          /// durch [ablauf] von [start] (leer beim Einschalten).
          void pruefeSchritt(
            List<int> werte,
            List<int> start,
            List<List<int>> ablauf,
          ) {
            schritte++;
            for (final (j, a) in anf.indexed) {
              final r = ergebnisse[j + 1];
              final schluessel = '$k/${a['id']}';
              if (gemeldet.contains(schluessel)) continue;
              void melde(String text) {
                gemeldet.add(schluessel);
                befunde.add(
                  '${_kopf(seed, k)}, Anforderung ${a['id']} („${a['ausdruck']}“, '
                  '${a['art']}): $text. ${_ablaufText(start, ablauf)}',
                );
              }

              if (a['art'] == 'immer') {
                if (werte[j] != 0) continue;
                verletzungen++;
                final laenge = (r['ablauf'] as List?)?.length ?? 0;
                if (r['erfuellt'] == true) {
                  melde(
                    'Der Ablauf verletzt die Anforderung, der Kern meldet sie als erfüllt',
                  );
                } else if (laenge > ablauf.length) {
                  melde(
                    'Der Kern nennt einen längeren Ablauf ($laenge Schritte) '
                    'als diesen (${ablauf.length}); sein Gegenbeispiel ist '
                    'nicht kürzest',
                  );
                }
              } else if (werte[j] == 1) {
                erreicht++;
                if (r['erfuellt'] != true) {
                  melde(
                    'Dieser Zustand erfüllt die Anforderung, der Kern meldet sie als nicht erreichbar',
                  );
                }
              }
            }
          }

          for (var f = 0; f < _cFolgen; f++) {
            final start = _maskeZuStart(zufall.wahl(masken), n);
            final wechsel = [
              for (var s = 0; s < _cSchritte; s++) 1 + zufall.ganz(n),
            ];
            final folge = kern.bedienfolge(
              l.schluessel,
              l.netze[k],
              start,
              wechsel,
            );
            var schwingt = false;
            final ablauf = <List<int>>[];
            var maske = _startZuMaske(start);
            for (var t = 0; t < folge.stabil.length; t++) {
              if (t > 0) {
                final i = wechsel[t - 1];
                maske ^= 1 << (i - 1);
                ablauf.add([i, (maske >> (i - 1)) & 1]);
              }
              if (!folge.stabil[t]) {
                befunde.add(
                  '${_kopf(seed, k)}: Schwingt${t == 0 ? ' beim Einschalten' : ''}, '
                  'obwohl der Kern „stabil“ als erfüllt meldet. '
                  '${_ablaufText(start, ablauf)}',
                );
                schwingt = true;
                break;
              }
              pruefeSchritt(folge.werte[t], start, List.of(ablauf));
            }
            if (schwingt) break;
          }
        }

        printOnFailure(
          '$schaltungenGeprueft stabile Schaltungen, $schritte Schritte, '
          '$verletzungen Verletzungen und $erreicht Treffer für „erreichbar“ '
          'gefunden',
        );
        keineBefunde(befunde, 'Startwert $seed, c) Zufällige Bedienfolgen');
      },
    );
  }
}
