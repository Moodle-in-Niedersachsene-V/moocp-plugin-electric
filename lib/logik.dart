/// Bewertung von Logikaufgaben als Bibliothek: aus einer STACK-Frage dieses
/// Plugins und einer Antwort die Tatsachen rechnen (Punkte nach Verhalten,
/// verletzte Anforderungen mit Gegenbeispiel, Einzelfehler, Abnahme der
/// Auswertung), ohne das Plugin zu starten. Dazu die Schaltung als kurzer
/// Text ([netzliste]) und der Vergleich zweier Schaltungen im Aufbau
/// ([vergleicheAufbau]), beides rein in Dart ohne Prüfkern.
///
/// Die Bibliothek bekommt nur Zeichenketten (Fragenvariablen, Antwortfelder) und
/// gibt Werte zurück; sie liest weder Moodle noch Versuche. Wer daraus einen
/// Punktevorschlag macht, liegt außerhalb (`docs/adr/0009-…` und
/// `docs/adr/0012-…`). Stabil gemeint sind genau die hier exportierten Namen; alles
/// andere unter `lib/` ist Innenleben des Plugins.
///
/// Der Prüfkern ist JavaScript aus `web/logik/kern/`: [JsPruefkern.laden]
/// braucht dessen `web/`-Ordner ausdrücklich (`webOrdner`), weil ein fremdes
/// Programm nicht neben dem Plugin liegt. Wer einen [JsPruefkern] anlegt, gibt
/// ihn wieder frei.
library;

export 'features/logik/data/js_pruefkern.dart' show JsPruefkern;
export 'features/logik/data/stack_ablage.dart'
    show aufgabeAusFragenvariablen, frageDatenAusFragenvariablen;
export 'features/logik/domain/abnahme.dart';
export 'features/logik/domain/aufbauvergleich.dart';
export 'features/logik/domain/ausdruck.dart';
export 'features/logik/domain/bericht.dart';
export 'features/logik/domain/bewertung.dart';
export 'features/logik/domain/frage_daten.dart';
export 'features/logik/domain/json_lesen.dart'
    show JsonObjekt, LogikFormatFehler;
export 'features/logik/domain/logikaufgabe.dart';
export 'features/logik/domain/netzliste.dart';
export 'features/logik/domain/pruefkern.dart';
export 'features/logik/domain/schaltung.dart';
export 'features/logik/domain/teilloesung.dart';
