// Der Modus „Bewertung prüfen“ ohne Browser: die Logik der Lösungen und
// Urteile (`editor/bewertung-pruefen.js`, in QuickJS) und das Werkzeug
// `elektro_logik_bewertung_pruefen` samt Ergebnis, mit einer Seite, die die
// Lehrkraft nachspielt. Die Oberfläche selbst (Knöpfe, Tastatur) prüft nur ein
// Browser; die Bildschirmfotos der README (`docs/images/quelle/bilder.ps1`)
// laufen durch sie. Kein Maxima nötig.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/bewertung_pruefen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/mcp/logik_werkzeuge.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/steinmuehle_pruefbeispiel.dart';

const _beispiel = 'test/logik/beispiele/muehle-band';
const _marke = 'Logikaufgabe (JSON):\n';

Map<String, Object?> _pruefbeispiel() => {
  ...pruefbeispielAufgabe,
  'musterloesung': pruefbeispielMuster,
  'ausgangsstellung': {'bloecke': <Object?>[]},
};

String _datei(String pfad) => File(pfad).readAsStringSync();

Map<String, Object?> _aufgabe() =>
    (jsonDecode(_datei(p.join(_beispiel, 'aufgabe.json'))) as Map)
        .cast<String, Object?>();

class _Zugang implements AppZugang {
  _Zugang(this.pfad);

  final String pfad;

  @override
  Future<String> arbeitsunterordner() async => pfad;
}

/// Die Seite `bewertung.html`, nachgespielt in QuickJS mit demselben Code wie
/// im Browser: Sie holt die Logikaufgabe, bildet die Lösungen wie
/// `startePruefen` und `probenKommen` des Editors, bewertet sie und gibt
/// Urteile, wie [urteile] (JavaScript) es sagt, bevor sie „Fertig“ sendet.
class _Seite implements BrowserOeffner {
  _Seite(this._engine);

  final JsEngine _engine;

  /// JavaScript mit den Lösungen `l` (Liste) und `offene`; setzt `l.urteil`.
  /// `null`: Die Lehrkraft urteilt nicht und drückt „Abbrechen“.
  String? urteile = 'for (const l of offene) l.urteil = { art: "passt" };';

  /// Die Seite urteilt und sendet nichts; sie meldet nur den Fortschritt.
  bool offenLassen = false;

  Object? entwurf;
  Uri? adresse;
  var geoeffnet = Completer<void>();
  var beendet = Completer<void>();

  /// Die Beschreibungen der Lösungen, die beim Start noch kein Urteil hatten.
  List<String> offeneBeimStart = const [];

  Uri _api(String name) => adresse!.replace(
    pathSegments: [adresse!.pathSegments.first, 'api', name],
  );

  @override
  Future<void> oeffne(Uri adresse) async {
    this.adresse = adresse;
    geoeffnet = Completer<void>();
    beendet = Completer<void>();
    unawaited(_spiele());
  }

  Object? _js(String js) {
    final r = _engine.auswerten(
      'JSON.stringify((function(){ $js })() ?? null)',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return jsonDecode(r.text);
  }

  Future<Object?> _sende(String name, Object? inhalt) async {
    final client = HttpClient();
    try {
      final senden = await client.postUrl(_api(name));
      senden.headers.contentType = ContentType.json;
      senden.write(jsonEncode(inhalt));
      final antwort = await senden.close();
      return jsonDecode(await utf8.decodeStream(antwort));
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _spiele() async {
    final client = HttpClient();
    try {
      final holen = await (await client.getUrl(_api('entwurf'))).close();
      entwurf = jsonDecode(await utf8.decodeStream(holen));
      _js('''
        globalThis.__A = ${jsonEncode(entwurf)};
        const BP = LogoBewertungPruefen;
        let l = BP.ausGegenproben(__A).map(BP.ausGespeicherter);
        l = BP.fuehreZusammen(LogoPruef.probeloesungen(__A), l).loesungen;
        for (const x of l) {
          // Wie der Editor: Der Bericht (mit der Korrektur) kommt für jede Lösung.
          const b = LogoPruef.bericht(__A, x.schaltung, undefined, undefined, true);
          x.korrektur = BP.korrekturAus(b);
          if (x.punkte === null) {
            x.punkte = b.punkte; x.hoechst = b.hoechstpunkte; x.angerechnet = BP.angerechnetAus(b);
          }
          BP.urteilNachBewertung(x);
        }
        globalThis.__L = l;
      ''');
      offeneBeimStart = [
        for (final b
            in _js(
                  'return LogoBewertungPruefen.offene(__L).map((l) => l.beschreibung);',
                )!
                as List)
          b as String,
      ];
      await _sende('stand', {
        'nummer': 1,
        'stand': {
          'fortschritt': {
            'gesamt': _js('return __L.length;'),
            'offen': offeneBeimStart.length,
            'berechnet': true,
          },
        },
      });
      if (!geoeffnet.isCompleted) geoeffnet.complete();
      if (offenLassen) return;
      final js = urteile;
      if (js == null) {
        await _sende('abbrechen', null);
      } else {
        _js(
          'const l = __L; const offene = LogoBewertungPruefen.offene(l); $js',
        );
        await _sende(
          'fertig',
          _js('return LogoBewertungPruefen.ergebnis(__A, __L);'),
        );
      }
      if (!beendet.isCompleted) beendet.complete();
    } finally {
      client.close(force: true);
    }
  }
}

void main() {
  late JsEngine engine;
  late Directory temp;
  late String arbeit;
  late _Seite seite;
  late LogikWerkzeuge werkzeuge;

  setUpAll(() {
    engine = JsEngine();
    final quellen = [
      'kern/logo-sim.js',
      'kern/logo-pruef.js',
      'kern/logo-probe.js',
      'editor/editor.js',
      'editor/bewertung-pruefen.js',
    ].map((d) => _datei(p.join('web', 'logik', d))).join('\n;\n');
    final r = engine.auswerten(
      '$quellen\n;typeof LogoEditor + typeof LogoBewertungPruefen',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    expect(r.text, 'objectobject');
  });
  tearDownAll(() => engine.freigeben());

  Object? js(String ausdruck) {
    final r = engine.auswerten(
      '(function(){ var BP = LogoBewertungPruefen;'
      ' var A = ${jsonEncode(_aufgabe())};'
      ' return JSON.stringify($ausdruck) ?? "null"; })()',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return jsonDecode(r.text);
  }

  group('Lösungen und Urteile', () {
    test('der Aufbau überlebt den Weg durch das Modell des Editors', () {
      // Daran erkennt das Wiederöffnen eine Probelösung in den gespeicherten
      // Lösungen: Die Seite speichert, was das Modell schreibt.
      final r = js('''LogoPruef.probeloesungen(A).map(function (p) {
        var m = LogoEditor._modell.neu(A);
        m.lade(p.schaltung);
        return BP.aufbau(p.schaltung) === BP.aufbau(m.schaltung());
      })''');
      expect(r, hasLength(5));
      expect(r, everyElement(isTrue));
    });

    test('Lage, Pins ohne Anschluss am Ende und Eingangsbausteine gehören '
        'nicht zum Aufbau', () {
      final r = js('''(function () {
        var a = { bloecke: [{ id: 'B1', typ: 'AND', ein: ['I1', null, null, null], x: 1, y: 2 }] };
        var b = { bloecke: [{ id: 'B1', typ: 'AND', ein: ['I1'], x: 90, y: 7 }] };
        var c = { bloecke: [{ id: 'B1', typ: 'AND', ein: ['I1'], neg_ein: [1] }] };
        var d = { bloecke: [{ id: 'E1', typ: 'I', eingang: 'I1', x: 0, y: 0 },
          { id: 'B1', typ: 'AND', ein: ['E1'], x: 5, y: 5 }] };
        return [BP.aufbau(a) === BP.aufbau(b), BP.aufbau(a) === BP.aufbau(c), BP.aufbau(a) === BP.aufbau(d)];
      })()''');
      expect(r, [true, false, true]);
    });

    test('der Name der Gegenprobe trägt Beschreibung, Urteil und Grund', () {
      final r = js('''(function () {
        var l = { beschreibung: 'Q2 Mühle fehlt – nur der Rest', punkte: 7 };
        var namen = [
          { art: 'passt' },
          { art: 'abweichung', soll: 1, grund: '' },
          { art: 'abweichung', soll: 3, grund: 'Das Band darf ohne Mühle nicht zählen: nie' },
        ].map(function (u) { l.urteil = u; return BP.gegenprobenName(l); });
        return { namen: namen, gelesen: namen.map(function (n) { return BP.liesGegenprobe({ name: n, punkte: 1 }); }) };
      })()''') as Map;
      expect(r['namen'], [
        'Q2 Mühle fehlt – nur der Rest – Punkte passen',
        'Q2 Mühle fehlt – nur der Rest – sollte 1 Punkt bekommen',
        'Q2 Mühle fehlt – nur der Rest – sollte 3 Punkte bekommen: Das Band '
            'darf ohne Mühle nicht zählen: nie',
      ]);
      expect(
        [
          for (final g in r['gelesen']! as List)
            [(g as Map)['beschreibung'], g['vorher'], g['grund']],
        ],
        [
          ['Q2 Mühle fehlt – nur der Rest', 'passt', ''],
          ['Q2 Mühle fehlt – nur der Rest', 'abweichung', ''],
          [
            'Q2 Mühle fehlt – nur der Rest',
            'abweichung',
            'Das Band darf ohne Mühle nicht zählen: nie',
          ],
        ],
      );
    });

    test('eine Gegenprobe der KI ist Beschreibung ohne Urteil', () {
      final r = js(
        "BP.liesGegenprobe({ name: 'richtig_negiert', punkte: 12 })",
      );
      expect(r, {
        'beschreibung': 'richtig_negiert',
        'vorher': null,
        'grund': '',
        'soll': 12,
      });
    });

    test('ein Urteil gilt nur mit Punkten, die dazu passen', () {
      final r = js('''(function () {
        var l = { punkte: 7, hoechst: 12 };
        return [null, { art: 'passt' }, { art: 'abweichung', soll: 1 },
          { art: 'abweichung', soll: null }, { art: 'abweichung', soll: 7 },
          { art: 'abweichung', soll: 13 }, { art: 'abweichung', soll: 1.5 }]
          .map(function (u) { l.urteil = u; return BP.urteilGilt(l); })
          .concat([BP.urteilGilt({ punkte: null, hoechst: 12, urteil: { art: 'passt' } })]);
      })()''');
      expect(r, [false, true, true, false, false, false, false, false]);
    });

    test('„Fertig“ braucht jedes Urteil; die Gegenproben der KI bleiben', () {
      final r = js('''(function () {
        var proben = LogoPruef.probeloesungen(A);
        var l = proben.map(BP.ausProbe);
        var aufgabe = Object.assign({}, A, { gegenproben: [{ name: 'KI', schaltung: { bloecke: [] } }] });
        var fehler = null;
        try { BP.ergebnis(aufgabe, l); } catch (e) { fehler = e.message; }
        l[0].urteil = { art: 'abweichung', soll: 1, grund: 'zu viel' };
        for (var i = 1; i < l.length; i++) l[i].urteil = { art: 'passt' };
        var e = BP.ergebnis(aufgabe, l);
        return { fehler: fehler,
          gegenproben: e.aufgabe.gegenproben.map(function (g) { return [g.name, g.punkte === undefined ? null : g.punkte]; }),
          erste: e.loesungen[0], punkte: l.map(function (x) { return x.punkte; }) };
      })()''') as Map;
      expect(r['fehler'], 'Nicht jede Lösung hat ein Urteil.');
      final gegenproben = r['gegenproben']! as List;
      expect(gegenproben, hasLength(6));
      expect(gegenproben.first, ['KI', null]);
      expect(
        (gegenproben[1] as List)[0],
        endsWith(
          'fehlt, nur der Rest ist gebaut – sollte 1 Punkt bekommen: '
          'zu viel',
        ),
      );
      expect((gegenproben[1] as List)[1], 1);
      final punkte = r['punkte']! as List;
      expect(
        [for (final g in gegenproben.skip(2)) (g as List)[1]],
        [for (final x in punkte.skip(1)) x],
      );
      expect(r['erste'], containsPair('soll', 1));
      expect(r['erste'], containsPair('urteil', 'abweichung'));
    });

    /// Das Ergebnis eines ersten Durchgangs: alle Probelösungen mit Urteil
    /// „passt“, die erste mit Soll 1; dazu eine eigene Lösung.
    const durchgang = '''
      var BP = LogoBewertungPruefen;
      function erster(A) {
        var l = LogoPruef.probeloesungen(A).map(BP.ausProbe);
        for (var x of l) x.urteil = { art: 'passt' };
        l[0].urteil = { art: 'abweichung', soll: 1, grund: 'viel zu viel' };
        var e = BP.eigene('Eigene Lösung 1', { bloecke: [] });
        e.punkte = 0; e.hoechst = 12; e.angerechnet = []; e.urteil = { art: 'passt' };
        l.push(e);
        return BP.ergebnis(A, l).aufgabe;
      }
      function wieder(A, neu) {
        var gespeichert = BP.ausGegenproben(A).map(BP.ausGespeicherter);
        var proben = LogoPruef.probeloesungen(neu);
        var l = BP.fuehreZusammen(proben, gespeichert).loesungen;
        for (var x of l) {
          if (x.punkte === null) {
            var b = LogoPruef.bericht(neu, x.schaltung, undefined, undefined, true);
            x.punkte = b.punkte; x.hoechst = b.hoechstpunkte; x.angerechnet = BP.angerechnetAus(b); x.korrektur = BP.korrekturAus(b);
          }
          BP.urteilNachBewertung(x);
        }
        return l;
      }
      function zusammen(l) {
        return l.map(function (x) {
          return [x.art, x.beschreibung, x.punkte, x.urteil ? x.urteil.art : null, x.frueher ? 'frueher' : null];
        });
      }
    ''';

    test('Wiederöffnen ohne Änderung: die Urteile bleiben, bis auf die '
        'abweichende Probelösung, die ihr Urteil neu braucht', () {
      final r =
          js('''(function () {
        $durchgang
        var A2 = erster(A);
        var gleich = Object.assign({}, A, { gegenproben: A2.gegenproben });
        return zusammen(wieder(A2, gleich));
      })()''')!
              as List;
      expect(r, hasLength(6));
      // Reihenfolge: Probelösungen, dann die eigene.
      expect(
        [for (final z in r) (z as List)[0]],
        [
          'probe', 'probe', 'probe', 'probe', 'probe', 'eigen', //
        ],
      );
      // Die abweichende (Soll 1, bekommt 3) behält ihr Urteil nicht; die
      // anderen schon, auch die eigene.
      expect(
        [for (final z in r) (z as List)[3]],
        [
          null, 'passt', 'passt', 'passt', 'passt', 'passt', //
        ],
      );
      expect((r.first as List)[4], 'frueher');
    });

    test('Wiederöffnen nach einer Schemaänderung: wer andere Punkte bekommt, '
        'verliert das Urteil', () {
      final r = js('''(function () {
        $durchgang
        var A2 = erster(A);
        var proben = LogoPruef.probeloesungen(A);
        // Die erste Anforderung, die die zweite Probelösung zählt, bekommt mehr Punkte.
        var id = proben[1].angerechnet[0];
        var neu = Object.assign({}, A2, { anforderungen: A2.anforderungen.map(function (a) {
          return a.id === id ? Object.assign({}, a, { punkte: a.punkte + 2 }) : a; }) });
        return { l: zusammen(wieder(A2, neu)), id: id,
          wer: proben.map(function (p) { return p.angerechnet.indexOf(id) >= 0; }) };
      })()''') as Map;
      final l = r['l']! as List;
      final wer = r['wer']! as List;
      for (final (i, probe) in wer.indexed) {
        final z = l[i] as List;
        // Beschreibungen können sich bei geänderten Punkten nicht ändern, die
        // Auswahl schon: Eine Lösung, die nicht mehr gewählt wird, steht als
        // eigene hinten. Hier genügt: Wer die Anforderung nicht zählt, behält
        // sein Urteil (außer der abweichenden an erster Stelle).
        if (i > 0 && !(probe as bool)) {
          expect(z[3], 'passt', reason: '${z[1]}');
        }
      }
      // Wer die Anforderung zählt, bekommt andere Punkte und fragt neu.
      final geaendert = [
        for (final (i, z) in l.indexed)
          if ((z as List)[3] == null) i,
      ];
      expect(geaendert, isNotEmpty);
      expect(geaendert, contains(0));
      expect(l.where((z) => (z as List)[0] == 'eigen'), isNotEmpty);
    });

    test(
      'die Probelösung wird auch erkannt, wenn die gespeicherte Lösung schon '
      'bewertet ist',
      () {
        // Der Editor bewertet die gespeicherten Lösungen sofort, die
        // Probelösungen kommen später.
        final r =
            js('''(function () {
        $durchgang
        var A2 = erster(A);
        var gespeichert = BP.ausGegenproben(A2).map(BP.ausGespeicherter);
        var proben = LogoPruef.probeloesungen(A);
        for (var x of gespeichert) {
          var b = LogoPruef.bericht(A, x.schaltung, undefined, undefined, true);
          x.punkte = b.punkte; x.hoechst = b.hoechstpunkte; x.angerechnet = BP.angerechnetAus(b); x.korrektur = BP.korrekturAus(b);
          BP.urteilNachBewertung(x);
        }
        return zusammen(BP.fuehreZusammen(proben, gespeichert).loesungen);
      })()''')!
                as List;
        expect(
          [for (final z in r) (z as List)[0]],
          [
            'probe', 'probe', 'probe', 'probe', 'probe', 'eigen', //
          ],
        );
        expect(
          [for (final z in r) (z as List)[3]],
          [
            null, 'passt', 'passt', 'passt', 'passt', 'passt', //
          ],
        );
      },
    );

    test('eine Lösung, die das neue Schema nicht mehr wählt, bleibt eine '
        'eigene Lösung mit ihrem Urteil', () {
      final r =
          js('''(function () {
        $durchgang
        var A2 = erster(A);
        // Ohne Anforderungen mit Punkten gibt es keine Probelösungen mehr.
        var gespeichert = BP.ausGegenproben(A2).map(BP.ausGespeicherter);
        var l = BP.fuehreZusammen([], gespeichert).loesungen;
        return l.map(function (x) { return [x.art, x.gespeichert.vorher]; });
      })()''')!
              as List;
      expect(r, hasLength(6));
      expect([for (final z in r) (z as List)[0]], everyElement('eigen'));
      expect(
        [for (final z in r) (z as List)[1]],
        [
          'abweichung', 'passt', 'passt', 'passt', 'passt', 'passt', //
        ],
      );
    });

    test('eine Gegenprobe der KI mit Punkten wird zur eigenen Lösung, die '
        'passt, wenn sie ihre Punkte bekommt', () {
      final r = js('''(function () {
        var l = BP.ausGegenproben({ gegenproben: [
          { name: 'richtig_negiert', punkte: 12, schaltung: { bloecke: [] } },
          { name: 'ohne Soll', schaltung: { bloecke: [] } }] }).map(BP.ausGespeicherter);
        l[0].punkte = 12;
        BP.urteilNachBewertung(l[0]);
        return l.map(function (x) { return [x.beschreibung, x.urteil ? x.urteil.art : null]; });
      })()''');
      expect(r, [
        ['richtig_negiert', 'passt'],
      ]);
    });
  });

  group('Erklärung unter dem Urteil', () {
    // Das Prüfbeispiel der Spec: Die Probelösungen werden wie im Editor
    // bewertet (mit Suche nach dem Einzelfehler); der Text unter dem Urteil
    // (`BP.erklaerung`) und der Kasten rechts (`rueckmeldungAnzeige`) kommen
    // aus demselben Bericht.
    late List<Map<String, Object?>> zeilen;

    setUpAll(() {
      final r = engine.auswerten(
        '(function(){ var BP = LogoBewertungPruefen;'
        ' var A = ${jsonEncode(_pruefbeispiel())};'
        ' var l = BP.fuehreZusammen(LogoPruef.probeloesungen(A), []).loesungen;'
        ' return JSON.stringify(l.map(function(x){'
        '   var b = LogoPruef.bericht(A, x.schaltung, undefined, undefined, true);'
        '   x.punkte = b.punkte; x.hoechst = b.hoechstpunkte; x.korrektur = BP.korrekturAus(b);'
        '   var neu = Object.assign({}, x, { punkte: null });'
        '   return { beschreibung: x.beschreibung, punkte: x.punkte, hoechst: x.hoechst,'
        '     korrektur: x.korrektur, erklaerung: BP.erklaerung(x), ohnePunkte: BP.erklaerung(neu),'
        '     kasten: LogoEditor._modell.rueckmeldungAnzeige(b).korrektur };'
        ' })); })()',
      );
      expect(r.istFehler, isFalse, reason: r.text);
      zeilen = [for (final z in jsonDecode(r.text) as List) (z as Map).cast()];
    });

    test('Einzelfehler und Teillösungen kommen beide vor', () {
      expect(
        zeilen.any((z) => z['korrektur'] != null),
        isTrue,
        reason: jsonEncode([
          for (final z in zeilen)
            [z['beschreibung'], z['punkte'], z['korrektur']],
        ]),
      );
      expect(zeilen.any((z) => z['korrektur'] == null), isTrue);
    });

    test('der Text steht bei jeder Lösung mit Korrektur und nur dort', () {
      for (final z in zeilen) {
        if (z['korrektur'] != null) {
          expect(
            z['erklaerung'],
            startsWith('Diese Lösung hat genau einen Fehler. '),
            reason: '${z['beschreibung']}',
          );
          expect(
            z['erklaerung'],
            endsWith('kannst Teilpunkte selbst eintragen.'),
          );
        } else {
          expect(z['erklaerung'], '', reason: '${z['beschreibung']}');
        }
      }
    });

    test('der Kasten „Nur ein Fehler“ rechts steht genau dann, wenn der Text '
        'darunter steht', () {
      for (final z in zeilen) {
        expect(
          z['kasten'] != null,
          z['erklaerung'] != '',
          reason: '${z['beschreibung']}',
        );
        if (z['kasten'] != null) {
          expect((z['kasten']! as Map)['text'], z['korrektur']);
        }
      }
    });

    test('ohne Punkte (Bewertung läuft oder fehlt) steht nichts da', () {
      for (final z in zeilen) {
        expect(z['ohnePunkte'], '', reason: '${z['beschreibung']}');
      }
    });
  });

  group('Lernende sehen den Modus nie', () {
    test('STACK-Frage und Element tragen den Code der Probelösungen nicht', () async {
      final aufgabe = Logikaufgabe.ausJson(
        JsonObjekt.von(
          _aufgabe()..['anzeige'] = {'feedback': true, 'musterloesung': true},
          'Aufgabe',
        ),
      );
      final quellen = await StackQuellen.ausWebOrdner();
      final kern = await JsPruefkern.laden();
      addTearDown(kern.freigeben);
      final frage = StackFrageErzeuger(
        kern,
        quellen,
        zufall: Random(7),
      ).erzeuge(aufgabe);
      final element = ElementErzeuger(quellen).erzeuge(aufgabe);
      for (final (was, text) in [
        ('STACK-Frage', frage.fragetext),
        ('Element', element.html),
      ]) {
        // Der Editor ist derselbe Code und kennt den Modus, aber Lernende
        // können ihn nicht anfordern, und die Rechnung der Probelösungen
        // (`logo-probe.js`) und die Logik der Urteile (`bewertung-pruefen.js`)
        // gehören nicht zu den Auslieferungen.
        for (final name in [
          'probeSchritte',
          'waehleProben',
          'ohneAusgang',
          'liesGegenprobe',
          'gegenprobenName',
        ]) {
          expect(text.contains(name), isFalse, reason: '$was: $name');
        }
        expect(text.contains("modus: 'bewertung'"), isFalse, reason: was);
      }
    });
  });

  group('elektro_logik_bewertung_pruefen', () {
    setUp(() {
      temp = Directory.systemTemp.createTempSync('elektro_bewertung_pruefen');
      arbeit = p.join(temp.path, 'arbeit');
      Directory(p.join(arbeit, 'plugin-elektro')).createSync(recursive: true);
      seite = _Seite(engine);
      werkzeuge = LogikWerkzeuge(webOrdner: Directory('web'), browser: seite);
    });
    tearDown(() => temp.deleteSync(recursive: true));

    Future<Antwort> rufe(Werkzeug w, Map<String, Object?> argumente) =>
        w.aufruf(
          Werkzeugaufruf(
            argumente: argumente,
            profil: 'moodle',
            appAdresse: null,
            appZugang: _Zugang(p.join(arbeit, 'plugin-elektro')),
          ),
        );

    /// Öffnet den Modus; die Seite urteilt und drückt „Fertig“. Gibt zurück,
    /// was das Lesen danach liefert.
    Future<Antwort> durchlaufen(Map<String, Object?> aufgabe) async {
      final a = await rufe(werkzeuge.bewertungPruefen, {'aufgabe': aufgabe});
      expect(a.fehler, isFalse, reason: a.text);
      await seite.beendet.future.timeout(const Duration(seconds: 60));
      return rufe(werkzeuge.editorLesen, {});
    }

    Map<String, Object?> ausAntwort(Antwort a) {
      expect(a.fehler, isFalse, reason: a.text);
      final anfang = a.text.indexOf(_marke);
      expect(anfang, isNonNegative, reason: a.text);
      return (jsonDecode(a.text.substring(anfang + _marke.length)) as Map)
          .cast<String, Object?>();
    }

    /// Setzt bei der ersten offenen Lösung „soll 1“ und lässt die übrigen passen.
    const abweichend = '''
      for (const l of offene) l.urteil = l === offene[0]
        ? { art: 'abweichung', soll: 1, grund: 'Das Band darf ohne Mühle nicht zählen.' }
        : { art: 'passt' };
    ''';

    test(
      'der Modus öffnet sich mit der Logikaufgabe und bleibt offen',
      () async {
        seite.offenLassen = true;
        final a = await rufe(werkzeuge.bewertungPruefen, {
          'aufgabe': _aufgabe(),
        });
        expect(a.fehler, isFalse, reason: a.text);
        expect(a.text, contains('Bewertung prüfen'));
        expect(a.text, contains('elektro_logik_editor_lesen'));
        await seite.geoeffnet.future;
        expect(seite.adresse!.pathSegments.last, 'bewertung.html');
        expect((seite.entwurf as Map)['titel'], _aufgabe()['titel']);
        expect(seite.beendet.isCompleted, isFalse);
      },
    );

    test('Lesen vor „Fertig“ sagt, wie viele Lösungen noch kein Urteil '
        'haben', () async {
      seite.offenLassen = true;
      await rufe(werkzeuge.bewertungPruefen, {'aufgabe': _aufgabe()});
      await seite.geoeffnet.future;
      final l = await rufe(werkzeuge.editorLesen, {});
      expect(l.fehler, isFalse, reason: l.text);
      expect(l.text, contains('Bewertung prüfen'));
      expect(l.text, contains('noch offen'));
      expect(l.text, contains('Von 5 Lösungen haben 5 noch kein Urteil'));
      expect(l.text, isNot(contains(_marke)));
    });

    test('der Editor im Modus lässt sich von der KI nicht ändern', () async {
      seite.offenLassen = true;
      await rufe(werkzeuge.bewertungPruefen, {'aufgabe': _aufgabe()});
      await seite.geoeffnet.future;
      final a = await rufe(werkzeuge.editorAendern, {
        'entwurf': _aufgabe(),
        'standnummer': 1,
      });
      expect(a.fehler, isTrue);
      expect(a.text, contains('Bewertung prüfen'));
    });

    test('ohne Musterlösung oder Anforderungen oder mit Meldungen der Prüfung '
        'öffnet sich nichts', () async {
      final ohneMuster = _aufgabe()..remove('musterloesung');
      final a = await rufe(werkzeuge.bewertungPruefen, {'aufgabe': ohneMuster});
      expect(a.fehler, isTrue);
      expect(a.text, contains('Musterlösung'));

      final ohneAnforderungen = _aufgabe()..['anforderungen'] = [];
      final b = await rufe(werkzeuge.bewertungPruefen, {
        'aufgabe': ohneAnforderungen,
      });
      expect(b.fehler, isTrue);

      final kaputt = _aufgabe();
      (kaputt['anforderungen'] as List).add({
        'id': 'neu',
        'art': 'immer',
        'ausdruck': 'S1 -> Q1',
        'punkte': 1,
        'setzt_voraus': ['gibt_es_nicht'],
      });
      final c = await rufe(werkzeuge.bewertungPruefen, {'aufgabe': kaputt});
      expect(c.fehler, isTrue, reason: c.text);
      expect(c.text, contains('elektro_logik_pruefen'));
      expect(seite.adresse, isNull);
    });

    test(
      'ohne aufgabe und ohne geprüfte Logikaufgabe sagt es, was fehlt',
      () async {
        final a = await rufe(werkzeuge.bewertungPruefen, {});
        expect(a.fehler, isTrue);
        expect(a.text, contains('elektro_logik_editor_lesen'));
      },
    );

    test('passen alle Urteile: kurze Antwort ohne JSON, die Urteile gehen '
        'als Testfälle in die Frage', () async {
      final a = await durchlaufen(_aufgabe());
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Bewertung prüfen'));
      expect(
        a.text,
        contains('Bei allen 5 Lösungen (5 Probelösungen, 0 eigene)'),
      );
      expect(a.text, contains('passen die Punkte'));
      expect(a.text, isNot(contains(_marke)));
      expect(a.text, contains('ohne „aufgabe“'));

      // Die Frage ohne aufgabe nimmt die Logikaufgabe mit den Urteilen: je
      // Probelösung ein Testfall mit Soll-Punkten.
      final vorlage = File(p.join(arbeit, 'vorlage.xml'))
        ..writeAsStringSync(
          '<quiz><question type="stack"><stackversion><text>2026101500'
          '</text></stackversion></question></quiz>',
        );
      final frage = await rufe(werkzeuge.frage, {'vorlage': vorlage.path});
      expect(frage.fehler, isFalse, reason: frage.text);
      // Musterlösung, leere Abgabe, die fünf Urteile und der Fall mit einer
      // Auswertung, die nicht zur Schaltung gehört.
      expect(frage.text, contains('8 Testfälle'));
      final datei = frage.text.split('\n')[1];
      final gelesen = await rufe(werkzeuge.lesen, {'datei': datei});
      final gegenproben = (ausAntwort(gelesen)['gegenproben'] as List)
          .cast<Map>();
      expect(gegenproben, hasLength(5));
      expect(gegenproben.map((g) => g['punkte']), everyElement(isA<int>()));
      expect(
        gegenproben.map((g) => g['name']),
        everyElement(endsWith('Punkte passen')),
      );
    });

    test('bei einer Abweichung: Lösung, angerechnete Anforderungen, Soll und '
        'Grund, dazu die Logikaufgabe mit allen Urteilen', () async {
      seite.urteile = abweichend;
      final a = await durchlaufen(_aufgabe());
      expect(a.fehler, isFalse, reason: a.text);
      expect(a.text, contains('Bei 1 von 5 Lösungen'));
      expect(
        a.text,
        contains(
          'Probelösung „Q2 (M2) Zuführband fehlt, nur der Rest ist gebaut“',
        ),
      );
      expect(
        a.text,
        contains('bekommt 3 Punkte von 12, die Lehrkraft will 1 Punkt'),
      );
      expect(a.text, contains('angerechnet: „'));
      expect(
        a.text,
        contains('Begründung: Das Band darf ohne Mühle nicht zählen.'),
      );
      expect(a.text, contains('Bei den übrigen 4 passen die Punkte.'));
      // Die Gegenproben mit Soll-Punkten sind die Urteile; die Prüfung meldet
      // die abweichende nicht noch einmal als eigenen Punkt.
      expect(a.text, isNot(contains('Die Prüfung meldet')));
      final aufgabe = ausAntwort(a);
      final gegenproben = (aufgabe['gegenproben'] as List).cast<Map>();
      expect(gegenproben, hasLength(5));
      expect(gegenproben.first['punkte'], 1);
      expect(gegenproben.first['name'], contains('sollte 1 Punkt bekommen'));

      // Erzeugen ohne aufgabe bleibt gesperrt, bis alles passt.
      final element = await rufe(werkzeuge.element, {});
      expect(element.fehler, isTrue);
    });

    test('erneut geöffnet mit der Logikaufgabe aus der Antwort: nur die '
        'abweichende Lösung ist wieder offen', () async {
      seite.urteile = abweichend;
      final aufgabe = ausAntwort(await durchlaufen(_aufgabe()));

      seite.urteile = 'for (const l of offene) l.urteil = { art: "passt" };';
      final b = await rufe(werkzeuge.bewertungPruefen, {'aufgabe': aufgabe});
      expect(b.fehler, isFalse, reason: b.text);
      expect(b.text, contains('5 Gegenproben mit Soll-Punkten'));
      await seite.beendet.future.timeout(const Duration(seconds: 60));
      expect(seite.offeneBeimStart, [
        'Q2 (M2) Zuführband fehlt, nur der Rest ist gebaut',
      ]);
    });

    // Die Lehrkraft will bei jeder Lösung mit Einzelfehler einen Punkt mehr,
    // bei den übrigen passen die Punkte.
    const einzelfehlerMehr = '''
      for (const l of offene) l.urteil = l.korrektur
        ? { art: 'abweichung', soll: l.punkte + 1, grund: 'nur ein kleiner Fehler' }
        : { art: 'passt' };
    ''';

    test('abweichende Lösung mit Einzelfehler: die Antwort nennt ihn und '
        'sagt, dass das Schema das Soll nicht erfüllen kann', () async {
      seite.urteile = einzelfehlerMehr;
      final a = await durchlaufen(_pruefbeispiel());
      final zeilen = a.text
          .split('\n')
          .where((z) => z.contains('Einzelfehler: '))
          .toList();
      expect(zeilen, isNotEmpty, reason: a.text);
      for (final z in zeilen) {
        expect(
          z,
          matches(
            RegExp(
              r'^  Einzelfehler: .+[^.]\. Liegt das Soll über den Punkten, '
              r'kann das Schema es nicht erfüllen \(siehe Skill\)\.$',
            ),
          ),
        );
      }
      final abweichende = RegExp(
        r'^- Probelösung',
        multiLine: true,
      ).allMatches(a.text).length;
      expect(zeilen, hasLength(abweichende));
    });

    test('abweichende Lösung ohne Einzelfehler: keine Zeile dazu', () async {
      seite.urteile = abweichend;
      final a = await durchlaufen(_aufgabe());
      expect(a.text, contains('Bei 1 von 5 Lösungen'));
      expect(a.text, isNot(contains('Einzelfehler')));
    });

    test('Abbrechen liefert keine Urteile', () async {
      seite.urteile = null;
      final a = await durchlaufen(_aufgabe());
      expect(a.text, contains('Abbrechen'));
      expect(a.text, isNot(contains(_marke)));
    });

    test('das Ergebnis der Seite trägt die Korrektur, wenn es sie gibt', () {
      Map<String, Object?> lsg(Map<String, Object?> mehr) => {
        'art': 'probe',
        'beschreibung': 'Q2 fehlt',
        'punkte': 3,
        'hoechstpunkte': 12,
        'soll': 3,
        'urteil': 'passt',
        'angerechnet': <String>[],
        ...mehr,
      };
      final e = BewertungPruefenErgebnis.ausJson({
        'aufgabe': _aufgabe(),
        'loesungen': [
          lsg({'korrektur': 'Am Eingang R von B1 fehlt eine Negation.'}),
          lsg({}),
        ],
      });
      expect(
        e.loesungen.first.korrektur,
        'Am Eingang R von B1 fehlt eine Negation.',
      );
      expect(e.loesungen.last.korrektur, isNull);
    });

    test('das Ergebnis der Seite wird gelesen', () {
      final e = BewertungPruefenErgebnis.ausJson({
        'aufgabe': _aufgabe(),
        'loesungen': [
          {
            'art': 'probe',
            'beschreibung': 'Q2 fehlt',
            'punkte': 3,
            'hoechstpunkte': 12,
            'soll': 1,
            'urteil': 'abweichung',
            'grund': 'zu viel',
            'angerechnet': ['a'],
          },
          {
            'art': 'eigen',
            'beschreibung': 'leer',
            'punkte': 0,
            'hoechstpunkte': 12,
            'soll': 0,
            'urteil': 'passt',
            'angerechnet': <String>[],
          },
        ],
      });
      expect(e.abweichungen.map((l) => l.beschreibung), ['Q2 fehlt']);
      expect(e.loesungen.last.eigene, isTrue);
      expect(e.loesungen.last.grund, isEmpty);
    });
  });
}
