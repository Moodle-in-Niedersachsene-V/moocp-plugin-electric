import '../../../core/mcp/app_zugang.dart';
import '../../../core/text/zitat.dart';
import 'moocp_texte.dart';

/// Der Lauf ist zu Ende, bevor alles erledigt ist; [grund] steht im Bericht.
final class LaufEnde implements Exception {
  final String grund;

  const LaufEnde(this.grund);

  @override
  String toString() => 'LaufEnde: $grund';
}

/// Was ein schreibendes Werkzeug gemeldet hat.
typedef Schreibantwort = ({
  Schreibtext text,

  /// Die Meldung für den Bericht, schon als Zitat.
  String meldung,
  bool fehlgeschlagen,

  /// Es ist nicht zu sagen, ob moocp geschrieben hat.
  bool unklar,
});

/// Die Aufrufe eingebauter Werkzeuge von moocp. Andere als die hier
/// aufgezählten gibt es nicht: Das Plugin liest nichts, das Abgaben, Versuche
/// oder Teilnehmende betrifft (ADR 0006).
final class MoocpAufrufe {
  static const lesende = {
    'kurs_uebersicht',
    'aktivitaet_lesen',
    'fragensammlungen',
    'fragen_lesen',
    'test_lesen',
  };
  static const schreibende = {
    'aendern',
    'aendern_mehrere',
    'fragen_version_importieren',
  };

  final AppZugang _zugang;

  /// Ob dieser Auftrag schreiben darf.
  final bool _schreibend;
  final bool Function() _abgebrochen;
  final bool Function() _zeitUm;

  /// Pfade, die in keiner Meldung stehen sollen.
  final List<String> _wurzeln;

  LaufEnde? _ende;

  MoocpAufrufe(
    this._zugang, {
    required this._schreibend,
    required this._abgebrochen,
    required this._zeitUm,
    required this._wurzeln,
  });

  /// Wirft [LaufEnde], wenn kein weiterer Aufruf mehr geht. [nachlesen]: Die
  /// Probe nach dem Schreiben kommt noch, wenn die Zeit schon um ist; ohne sie
  /// wäre der Ausgang offen.
  void pruefe({bool nachlesen = false}) {
    if (_ende case final ende?) throw ende;
    if (_abgebrochen()) {
      throw _ende = const LaufEnde('Der Aufruf ist abgebrochen.');
    }
    if (_zeitUm() && !nachlesen) {
      throw const LaufEnde('Die Zeit für einen Aufruf reicht nicht für alles.');
    }
  }

  /// Der Text des lesenden Werkzeugs [name]. Wirft [Lesefehler], wenn es
  /// scheitert, und [LaufEnde].
  Future<String> lies(
    String name,
    Map<String, Object?> argumente, {
    bool nachlesen = false,
  }) async {
    _erlaube(name, lesende);
    pruefe(nachlesen: nachlesen);
    try {
      final (:text, :fehlgeschlagen) = await _zugang.werkzeug(name, argumente);
      if (!fehlgeschlagen) return text;
      throw Lesefehler('moocp meldet bei $name: ${_meldung(text)}');
    } on AppZugangFehler catch (f) {
      if (f.endgueltig) throw _beende(f);
      throw Lesefehler('$name ist gescheitert: ${_meldung(f.meldung)}');
    }
  }

  /// Ruft das schreibende Werkzeug [name] auf. Wirft [LaufEnde] nur, wenn der
  /// Aufruf gar nicht hinausging; danach sagt [Schreibantwort.unklar], ob der
  /// Ausgang offen ist.
  Future<Schreibantwort> schreibe(
    String name,
    Map<String, Object?> argumente,
  ) async {
    _erlaube(name, _schreibend ? schreibende : const {});
    pruefe();
    try {
      final (:text, :fehlgeschlagen) = await _zugang.werkzeug(name, argumente);
      return (
        text: Schreibtext(text),
        meldung: _meldung(text),
        fehlgeschlagen: fehlgeschlagen,
        unklar: Schreibtext(text).ausgangUnklar,
      );
    } on AppZugangFehler catch (f) {
      if (f.endgueltig) _beende(f);
      return (
        text: Schreibtext(f.meldung),
        meldung: _meldung(f.meldung),
        fehlgeschlagen: true,
        unklar: !f.nichtsGeschehen,
      );
    }
  }

  LaufEnde _beende(AppZugangFehler f) => _ende = LaufEnde(
    'Die Verbindung zu moocp ist zu Ende: ${_meldung(f.meldung)}',
  );

  String _meldung(String text) =>
      zitat(kurzeMeldung(text, _wurzeln), hoechstens: 600);

  static void _erlaube(String name, Set<String> erlaubt) {
    if (!erlaubt.contains(name)) {
      throw StateError('Dieser Auftrag darf $name nicht aufrufen.');
    }
  }
}
