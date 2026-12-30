/// Die nächste Version einer Frage mit neu erzeugter Aufgabe: Ob sie die
/// gespeicherten Auswertungen der bisherigen Version annimmt (ADR 0031).
library;

import '../../../core/engine/engine_liste.dart';
import '../../../core/engine/engine_stand.dart';
import '../../../core/json/json_lesen.dart';
import '../../../core/stack/auswertung_text.dart';
import '../../../core/stack/editorcode.dart';
import '../../../core/stack/frage_tausch.dart';
import '../../../core/stack/stack_xml.dart';
import '../../../core/text/zitat.dart';
import 'einordnung.dart';

/// Die nächste Version einer Frage; [neueZahlenWeil] sagt in Sätzen, warum sie
/// neue Zahlen trägt und alte Versuche beim Neubewerten 0 Punkte bekämen,
/// `null`: Sie behält die Zahlen und nimmt gespeicherte Auswertungen an.
typedef NaechsteVersion = ({StackFrage frage, String? neueZahlenWeil});

/// Erzeugt die nächste Version von [alt] mit der Aufgabe [aufgabe] (ihr JSON).
/// Kennung und Schlüssel bleiben nur, wenn sich nichts geändert hat, was die
/// Bewertung lesen kann, und die neue Version nachweislich gleich abnimmt; im
/// Zweifel bekommt sie neue. Bei einer anderen Engine gelten dafür dieselben
/// Bedingungen wie beim Austausch ([ordneEin]), auch der [trockenlauf] (leer:
/// bestanden).
///
/// [editorcode] ist der unverpackte Code, den das Plugin zu einer Aufgabe (ihrem
/// JSON) und Zahlen in den Fragetext schreibt. [erzeuge] bekommt die Zahlen von
/// [alt] oder `null` für neue; seine Fehler zur neuen Aufgabe gehen an den
/// Aufrufer.
NaechsteVersion erzeugeNaechsteVersion({
  required StackFrageExport alt,
  required Map<String, Object?> aufgabe,
  required StackFrage Function(Fragenkennung? fragenkennung) erzeuge,
  required Editorcode editorcode,
  required List<String> Function() trockenlauf,
  List<EngineEintrag> liste = engineListe,
}) {
  final Fragenkennung kennung;
  try {
    kennung = fragenkennungVon(alt);
    final grund = _andereBewertung(
      alt,
      kennung,
      aufgabe,
      editorcode,
      trockenlauf,
      liste,
    );
    if (grund != null) return (frage: erzeuge(null), neueZahlenWeil: grund);
  } on FormatFehler catch (e) {
    return (
      frage: erzeuge(null),
      neueZahlenWeil:
          'Die bisherige Frage ist nicht sicher lesbar: '
          '${zitat(e.meldung, hoechstens: 400)}',
    );
  }
  final frage = erzeuge(kennung);
  final grund = andereAbnahme(alt, frage);
  return grund == null
      ? (frage: frage, neueZahlenWeil: null)
      : (frage: erzeuge(null), neueZahlenWeil: grund);
}

String? _andereBewertung(
  StackFrageExport alt,
  Fragenkennung kennung,
  Map<String, Object?> aufgabe,
  Editorcode editorcode,
  List<String> Function() trockenlauf,
  List<EngineEintrag> liste,
) {
  final bisher = jsonDecodeOderFehler(
    zerlegeKommentar(alt.marke, alt.variablen).json,
  );
  if (bisher is! Map<String, Object?>) {
    throw const FormatFehler('Die Aufgabe ist kein JSON-Objekt.');
  }
  final felder = geaenderteBewertung(bisher, aufgabe);
  if (felder.isNotEmpty) {
    return 'Geändert ist etwas, das zur Bewertung oder ihrer Rückmeldung '
        'gehören kann: ${felder.map(zitat).join(', ')}.';
  }
  final einordnung = ordneEin(
    stand: EngineStand.ausFragenvariablen(alt.variablen),
    trockenlauf: trockenlauf,
    liste: liste,
  );
  final aktuelleEngine = einordnung.gruppe == Gruppe.schonAktuell;
  if (!aktuelleEngine && einordnung.gruppe != Gruppe.aktualisierbar) {
    return einordnung.gruende.join(' ');
  }

  final inMoodle = editorcodeAus(
    alt.frage.element('questiontext')?.element('text')?.text ?? '',
    aktuelleEngine: aktuelleEngine,
  );
  final erwartet = editorcode(bisher, kennung);
  if (!(aktuelleEngine
      ? codezeilen(inMoodle) == codezeilen(erwartet)
      : Editoraufgabe.aus(inMoodle).gleicht(Editoraufgabe.aus(erwartet)))) {
    return codePasstNicht;
  }
  if (Editoraufgabe.aus(erwartet).rest !=
      Editoraufgabe.aus(editorcode(aufgabe, kennung)).rest) {
    return 'Mit der geänderten Aufgabe trägt die Frage einen anderen Prüfkern '
        'als bisher (mit oder ohne LOGO!).';
  }
  return null;
}
