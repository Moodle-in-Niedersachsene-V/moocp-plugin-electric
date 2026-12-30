// Die Engine ist der Code des Plugins, der in einer Aufgabe in Moodle steckt
// (ADR 0031). Ihre Liste sagt je Nummer, was der Schritt von der vorigen
// bedeutet. Wie man eine neue Engine anlegt, steht in der README
// („Engine-Nummer“).

/// Ein Eintrag der Engine-Liste: der Schritt von der vorigen Nummer zu
/// [nummer].
final class EngineEintrag {
  final int nummer;

  /// Die Aufgabendaten passen nicht mehr: Vorhandene Aufgaben lassen sich nicht
  /// ohne die KI aktualisieren.
  final bool aufgabendatenUnvertraeglich;

  /// Die älteste Engine, deren gespeicherte Lösungen diese Engine öffnet.
  final int oeffnetLoesungenAb;

  /// Was für Lehrkräfte neu ist, je Aufgabenart; `null`, wenn sich für sie
  /// nichts ändert.
  final String? neuLogik;
  final String? neuStromlaufplan;

  const EngineEintrag({
    required this.nummer,
    required this.aufgabendatenUnvertraeglich,
    required this.oeffnetLoesungenAb,
    this.neuLogik,
    this.neuStromlaufplan,
  }) : assert(neuLogik != null || neuStromlaufplan != null);
}

const _nummerInDerAufgabe =
    'Die Aufgabe trägt jetzt die Nummer ihrer Engine und lässt sich künftig '
    'automatisch aktualisieren. Aufgaben ohne Nummer können aus jeder früheren '
    'Version des Plugins stammen und bekommen dabei auch die Verbesserungen, '
    'die ihnen seitdem fehlen.';

const _codeVerpackt =
    'Der Code einer Testfrage steht verpackt in Moodle, damit ihn das Speichern '
    'im Frageformular nicht mehr beschädigt. Auf einer Seite druckt Moodle den '
    'Aufgabentext nur noch einmal, wenn er auch über dem Element steht. Im Druck '
    'steht keine Überschrift der Papierfassung mehr allein am Seitenende.';

/// Alle Engines seit der Einführung der Nummer, aufsteigend und lückenlos ab 1.
/// Die Funktionen, die die Liste lesen, nehmen sie als Parameter, damit Tests
/// andere Listen übergeben können.
const engineListe = <EngineEintrag>[
  EngineEintrag(
    nummer: 1,
    aufgabendatenUnvertraeglich: false,
    oeffnetLoesungenAb: 0,
    neuLogik: _nummerInDerAufgabe,
    neuStromlaufplan: _nummerInDerAufgabe,
  ),
  EngineEintrag(
    nummer: 2,
    aufgabendatenUnvertraeglich: false,
    oeffnetLoesungenAb: 0,
    neuLogik: _codeVerpackt,
    neuStromlaufplan: _codeVerpackt,
  ),
];

/// Die Engine, die das Plugin erzeugt: die letzte der Liste.
final int aktuelleEngine = engineListe.last.nummer;

/// Ob die neueste Engine aus [liste] gespeicherte Lösungen der Engine [engine]
/// öffnet.
bool oeffnetLoesungenAus(
  int engine, {
  List<EngineEintrag> liste = engineListe,
}) => engine >= liste.last.oeffnetLoesungenAb && engine <= liste.last.nummer;
