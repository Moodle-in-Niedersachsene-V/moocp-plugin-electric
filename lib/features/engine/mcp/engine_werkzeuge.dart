import 'package:mcp_dart/mcp_dart.dart' show JsonSchema;

import '../../../core/mcp/arbeitsordner.dart';
import '../../../core/mcp/werkzeug.dart';
import '../../../core/mcp/werkzeug_geruest.dart';
import '../data/kursgang.dart';
import '../data/moocp_aufrufe.dart';
import '../data/schreiber.dart';
import '../domain/aufgabenart.dart';
import '../domain/bericht.dart';
import '../domain/umfang.dart';

/// Lädt eine Aufgabenart mit ihrem Prüfkern.
typedef AufgabenartLaden = Future<Aufgabenart> Function();

/// Die Werkzeuge, die die Engine vorhandener Aufgaben prüfen und austauschen
/// (ADR 0031). Welche Aufgabenarten es gibt, sagt der Aufrufer.
final class EngineWerkzeuge {
  final List<AufgabenartLaden> _arten;

  /// Die vergangene Zeit eines Aufrufs.
  final Duration Function() Function() _uhr;

  /// [uhr] startet je Aufruf eine Uhr; Tests geben eine eigene vor.
  EngineWerkzeuge(this._arten, {Duration Function() Function()? uhr})
    : _uhr = uhr ?? _stoppuhr;

  static Duration Function() _stoppuhr() {
    final uhr = Stopwatch()..start();
    return () => uhr.elapsed;
  }

  /// So lange wartet moocp auf die Antwort (die Wartezeit auf Freigaben zählt
  /// dort nicht mit); mehr erlaubt es nicht.
  static const zeitgrenze = Duration(hours: 1);

  /// Danach beginnt kein weiterer Aufruf: Nach Ablauf der [zeitgrenze] ginge der
  /// Bericht verloren. Die eigene Uhr sieht die Freigaben nicht und zählt das
  /// Warten auf sie mit; der Lauf endet dann früher als nötig, aber mit Bericht,
  /// und ein neuer Aufruf macht weiter.
  static const _genug = Duration(minutes: 50);

  List<Werkzeug> get alle => [pruefen, aktualisieren];

  static const _umfang =
      'Umfang: genau einer der Parameter kurs, cmid (Textseite, Textfeld, '
      'Aufgabe oder Test) oder sammlung (cmid der Fragensammlung oder des '
      'Tests, dem sie gehört), zu sammlung wahlweise frage.';

  late final pruefen = Werkzeug(
    name: 'elektro_engine_pruefen',
    titel: 'Engine der Aufgaben prüfen',
    beschreibung:
        'Sucht in Moodle Logik- und Stromlaufplanaufgaben mit einer älteren '
        'Engine (dem Code des Plugins, der in jeder Aufgabe steckt) und sagt '
        'je Aufgabe, ob sie sich automatisch aktualisieren lässt, dazu was neu '
        'ist. Findet auch Fragen, deren Code durch Speichern im Frageformular '
        'von Moodle beschädigt ist. Schreibt nichts nach Moodle. $_umfang Kann bei einem großen Kurs '
        'viele Minuten dauern.',
    // Der Arbeitsordner von moocp wird neu gefüllt; in Moodle ändert sich nichts.
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(properties: _parameter),
    zeitgrenze: zeitgrenze,
    aufruf: (a) => _melde(() => _laufe(a, schreibend: false)),
  );

  late final aktualisieren = Werkzeug(
    name: 'elektro_engine_aktualisieren',
    titel: 'Engine der Aufgaben aktualisieren',
    beschreibung:
        'Tauscht in Moodle die Engine der Logik- und Stromlaufplanaufgaben aus, '
        'bei denen das ohne inhaltliche Änderung geht, repariert damit auch '
        'Fragen, deren Code durch Speichern im Frageformular beschädigt ist, '
        'und berichtet je Aufgabe. Nur im Auftrag der Lehrkraft aufrufen, dann ohne weitere '
        'Rückfrage; die Freigaben holt moocp selbst ein. $_umfang Aufgaben, die '
        'schon aktuell sind, bleiben unberührt; ein zweiter Aufruf macht '
        'weiter, wo der erste aufhörte.',
    wirkung: Wirkung.zerstoerend,
    eingabe: JsonSchema.object(
      properties: {
        ..._parameter,
        'trotz_abgaben': JsonSchema.boolean(
          description:
              'Nur zusammen mit cmid und nur, wenn die Lehrkraft es nach der '
              'Warnung angeordnet hat: auch Aufgaben tauschen, deren '
              'vorhandene Abgaben sich danach eventuell nicht mehr öffnen '
              'lassen.',
        ),
      },
    ),
    zeitgrenze: zeitgrenze,
    aufruf: (a) => _melde(() => _laufe(a, schreibend: true)),
  );

  static final _parameter = {
    'kurs': JsonSchema.integer(
      minimum: 1,
      description: 'Der ganze Kurs mit dieser Nummer (id in der URL).',
    ),
    'cmid': JsonSchema.integer(
      minimum: 1,
      description:
          'Eine Aktivität: Textseite, Textfeld, Aufgabe oder Test. Bei einem '
          'Test die Fragen seiner eigenen Sammlung und seiner Plätze.',
    ),
    'sammlung': JsonSchema.integer(
      minimum: 1,
      description: 'Eine Fragensammlung (cmid).',
    ),
    'frage': JsonSchema.integer(
      minimum: 1,
      description: 'Nur zusammen mit sammlung: diese eine Frage (questionid).',
    ),
  };

  static Umfang _liesUmfang(
    Map<String, dynamic> argumente, {
    required bool schreibend,
  }) {
    final kurs = nummerParameter(argumente, 'kurs');
    final cmid = nummerParameter(argumente, 'cmid');
    final sammlung = nummerParameter(argumente, 'sammlung');
    final frage = nummerParameter(argumente, 'frage');
    final trotzAbgaben = wahrheitswertParameter(argumente, 'trotz_abgaben');
    if ([kurs, cmid, sammlung].nonNulls.length != 1) {
      throw const Anleitung(
        'Gib genau einen der Parameter kurs, cmid oder sammlung an.',
      );
    }
    if (frage != null && sammlung == null) {
      throw const Anleitung(
        '„frage“ geht nur zusammen mit „sammlung“, der cmid ihrer '
        'Fragensammlung.',
      );
    }
    if (trotzAbgaben == true && !schreibend) {
      throw const Anleitung(
        '„trotz_abgaben“ gibt es nur bei elektro_engine_aktualisieren.',
      );
    }
    if (trotzAbgaben == true && cmid == null) {
      throw const Anleitung(
        '„trotz_abgaben“ geht nur zusammen mit „cmid“: Die Lehrkraft '
        'entscheidet das für jede Aktivität einzeln.',
      );
    }
    if (kurs != null) return KursUmfang(kurs);
    if (cmid != null) {
      return AktivitaetUmfang(cmid, trotzAbgaben: trotzAbgaben ?? false);
    }
    return SammlungUmfang(sammlung!, frage: frage);
  }

  Future<Antwort> _laufe(Werkzeugaufruf a, {required bool schreibend}) async {
    final bericht = Bericht(
      _liesUmfang(a.argumente, schreibend: schreibend),
      schreibend: schreibend,
    );
    final ordner = await Arbeitsordner.ermittle(a.appZugang);
    var abgebrochen = false;
    a.abbruch?.then((_) => abgebrochen = true);
    final vergangen = _uhr();
    final moocp = MoocpAufrufe(
      a.appZugang!,
      schreibend: schreibend,
      abgebrochen: () => abgebrochen,
      zeitUm: () => vergangen() > _genug,
      wurzeln: [ordner.genannt, ordner.wurzel],
    );
    final arten = <Aufgabenart>[];
    try {
      for (final lade in _arten) {
        arten.add(await lade());
      }
      final gang = Kursgang(moocp, ordner.wurzel, arten, bericht);
      try {
        await gang.gehe();
        if (schreibend) {
          final schreiber = Schreiber(moocp, ordner, arten);
          await schreiber.seiten(gang.seiten);
          await schreiber.kategorien(gang.kategorien);
          await gang.pruefeTestplaetze();
          bericht.ende = schreiber.ende;
          moocp.pruefe(nachlesen: true);
        }
      } on LaufEnde catch (e) {
        bericht.ende = e.grund;
      }
    } finally {
      for (final art in arten) {
        art.freigeben();
      }
    }
    return bericht.gescheitert
        ? Antwort.fehler(bericht.text)
        : Antwort.text(bericht.text);
  }

  static Future<Antwort> _melde(Future<Antwort> Function() arbeit) => melde(
    arbeit,
    (fehler) => switch (fehler) {
      PfadFehler(:final meldung) => Antwort.fehler(meldung),
      _ => null,
    },
  );
}
