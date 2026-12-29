/// Rechnet eine vorhandene Logikaufgabe mit der Engine des Plugins nach, bevor
/// diese ausgetauscht wird (ADR 0031). Die Ergebnisse sind Gründe in Worten;
/// leer heißt bestanden.
library;

import '../../../core/stack/stack_xml.dart' show GespeicherterTestfall;
import '../../../core/text/zitat.dart';
import '../../engine/domain/maengel_gruende.dart';
import '../../engine/domain/testfaelle_zuordnen.dart';
import 'bericht.dart';
import 'bewertung.dart';
import 'json_lesen.dart';
import 'logikaufgabe.dart';
import 'pruefkern.dart';
import 'schaltung.dart';

/// Die Lösungen, zu denen die STACK-Frage Testfälle trägt, in ihrer
/// Reihenfolge; dahinter folgt nur noch der Fall mit fremder Auswertung.
List<Gegenprobe> testfallLoesungen(Logikaufgabe aufgabe) => [
  Gegenprobe(testfallMusterloesung, aufgabe.musterloesung!),
  const Gegenprobe(testfallLeereAbgabe, Schaltung.leer),
  ...aufgabe.gegenproben,
];

/// Die Punkte, die der Testfall zu [fall] erwartet: Festgelegte Punkte der
/// Lehrkraft gelten, sonst das Ergebnis des Kerns.
int testfallPunkte(Gegenprobe fall, Bericht bericht) =>
    fall.punkte ?? (bericht.gueltig ? bericht.punkte : 0);

/// Der Trockenlauf eines Elements. Fehlt Musterlösung oder Anforderungen, gibt
/// es keine Punkte zu vergleichen, und ein Logikelement entsteht auch ohne
/// bestandene Aufgabenprüfung; ob es sich erzeugen lässt, zeigt der Austausch
/// selbst.
List<String> trockenlaufElement(Pruefkern kern, Logikaufgabe aufgabe) {
  if (aufgabe.musterloesung == null || aufgabe.anforderungen.isEmpty) {
    return const [];
  }
  return _rechne(() => _pruefe(kern, aufgabe));
}

/// Der Trockenlauf einer Frage mit den in Moodle gespeicherten [tests] und den
/// Höchstpunkten [hoechst] aus ihren Fragenvariablen (`lk_hoechst`).
List<String> trockenlaufFrage(
  Pruefkern kern,
  Logikaufgabe aufgabe,
  List<GespeicherterTestfall> tests, {
  required int hoechst,
}) => _rechne(() {
  final maengel = _pruefe(kern, aufgabe);
  if (maengel.isNotEmpty) return maengel;
  final neu = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
  if (neu != hoechst) {
    return [
      'Die Frage vergibt bisher $hoechst Höchstpunkte, die Anforderungen '
          'geben zusammen $neu.',
    ];
  }
  final faelle = testfallLoesungen(aufgabe);
  final berichte = kern.bewerte(aufgabe, [for (final f in faelle) f.schaltung]);
  return ordneTestfaelleZu(
    [
      for (final (i, f) in faelle.indexed)
        (name: f.name, punkte: testfallPunkte(f, berichte[i])),
      (name: testfallFremdeAuswertung, punkte: 0),
    ],
    tests,
    hoechst: hoechst,
  );
});

List<String> _rechne(List<String> Function() lauf) {
  try {
    return lauf();
  } on LogikFormatFehler catch (e) {
    return [
      'Die Aufgabe ist nicht lesbar: ${zitat(e.meldung, hoechstens: 400)}',
    ];
  } on PruefkernFehler catch (e) {
    return [
      'Die Aufgabe lässt sich mit der neuen Engine nicht prüfen: '
          '${zitat(e.meldung, hoechstens: 400)}',
    ];
  }
}

/// Die Aufgabenprüfung mit Gründen für die Lehrkraft.
List<String> _pruefe(Pruefkern kern, Logikaufgabe aufgabe) {
  final maengel = Bewertung(kern).pruefeAufgabe(aufgabe);
  if (maengel.isEmpty) return const [];
  final muster = aufgabe.musterloesung;
  final mitPunkten = [
    for (final g in aufgabe.gegenproben)
      if (g.punkte != null) g,
  ];
  final List<Bericht> berichte;
  try {
    berichte = kern.bewerte(aufgabe, [
      ?muster,
      for (final g in mitPunkten) g.schaltung,
    ]);
  } on LogikFormatFehler {
    return maengelGruende(maengel);
  }
  int? punkte(Bericht b) => b.gueltig ? b.punkte : null;
  final ab = muster == null ? 0 : 1;
  return maengelGruende(
    maengel,
    muster: muster == null
        ? null
        : (
            punkte: punkte(berichte.first),
            hoechst: aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte),
          ),
    gegenproben: [
      for (final (i, g) in mitPunkten.indexed)
        (name: g.name, punkte: punkte(berichte[ab + i]), soll: g.punkte!),
    ],
  );
}
