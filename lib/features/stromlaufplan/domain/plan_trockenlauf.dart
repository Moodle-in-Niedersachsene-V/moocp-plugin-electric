/// Rechnet eine vorhandene Stromlaufplanaufgabe mit der Engine des Plugins nach,
/// bevor diese ausgetauscht wird (ADR 0031). Die Ergebnisse sind Gründe in
/// Worten; leer heißt bestanden.
library;

import '../../../core/json/json_lesen.dart';
import '../../../core/stack/stack_xml.dart' show GespeicherterTestfall;
import '../../../core/text/zitat.dart';
import '../../engine/domain/maengel_gruende.dart';
import '../../engine/domain/testfaelle_zuordnen.dart';
import 'plan_bericht.dart';
import 'plan_bewertung.dart';
import 'plan_pruefkern.dart';
import 'stromlaufplan.dart';
import 'stromlaufplanaufgabe.dart';

/// Die Pläne, zu denen die STACK-Frage Testfälle trägt, in ihrer Reihenfolge;
/// dahinter folgt nur noch der Fall mit fremder Auswertung.
List<PlanGegenprobe> planTestfallLoesungen(Stromlaufplanaufgabe aufgabe) => [
  PlanGegenprobe(testfallMusterloesung, aufgabe.musterloesung!),
  PlanGegenprobe(testfallLeereAbgabe, Stromlaufplan.leer),
  ...aufgabe.gegenproben,
];

/// Die Punkte, die der Testfall zu [fall] erwartet: Festgelegte Punkte der
/// Lehrkraft gelten, sonst das Ergebnis des Kerns.
int planTestfallPunkte(PlanGegenprobe fall, PlanBericht bericht) =>
    fall.punkte ?? (bericht.gueltig ? bericht.punkte : 0);

/// Der Trockenlauf eines Elements. Ohne Musterlösung und Anforderungen gibt es
/// keine Punkte zu vergleichen; ob sich das Element erzeugen lässt, zeigt der
/// Austausch selbst.
List<String> planTrockenlaufElement(
  StromlaufplanPruefkern kern,
  Stromlaufplanaufgabe aufgabe,
) {
  if (aufgabe.musterloesung == null && aufgabe.anforderungen.isEmpty) {
    return const [];
  }
  return _rechne(() => _pruefe(kern, aufgabe));
}

/// Der Trockenlauf einer Frage mit den in Moodle gespeicherten [tests] und den
/// Höchstpunkten [hoechst] aus ihren Fragenvariablen (`lk_hoechst`).
List<String> planTrockenlaufFrage(
  StromlaufplanPruefkern kern,
  Stromlaufplanaufgabe aufgabe,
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
  final faelle = planTestfallLoesungen(aufgabe);
  final berichte = kern.bewerte(aufgabe, [for (final f in faelle) f.schaltung]);
  return ordneTestfaelleZu(
    [
      for (final (i, f) in faelle.indexed)
        (name: f.name, punkte: planTestfallPunkte(f, berichte[i])),
      (name: testfallFremdeAuswertung, punkte: 0),
    ],
    tests,
    hoechst: hoechst,
  );
});

List<String> _rechne(List<String> Function() lauf) {
  try {
    return lauf();
  } on FormatFehler catch (e) {
    return [
      'Die Aufgabe ist nicht lesbar: ${zitat(e.meldung, hoechstens: 400)}',
    ];
  } on PlanPruefkernFehler catch (e) {
    return [
      'Die Aufgabe lässt sich mit der neuen Engine nicht prüfen: '
          '${zitat(e.meldung, hoechstens: 400)}',
    ];
  }
}

/// Die Aufgabenprüfung mit Gründen für die Lehrkraft.
List<String> _pruefe(
  StromlaufplanPruefkern kern,
  Stromlaufplanaufgabe aufgabe,
) {
  final maengel = PlanBewertung(kern).pruefeAufgabe(aufgabe);
  if (maengel.isEmpty) return const [];
  final muster = aufgabe.musterloesung;
  final mitPunkten = [
    for (final g in aufgabe.gegenproben)
      if (g.punkte != null) g,
  ];
  final List<PlanBericht?> berichte;
  try {
    berichte = kern.bewerteBegrenzt(aufgabe, [
      ?muster,
      for (final g in mitPunkten) g.schaltung,
    ], hoechstZustaende: hoechstZustaendeDerPruefung);
  } on FormatFehler {
    return maengelGruende(maengel);
  }
  // Ein zu großer Plan (`null`) ist nicht nachgerechnet; das sagt schon der
  // Mangel.
  int? punkte(PlanBericht b) => b.gueltig ? b.punkte : null;
  final ab = muster == null ? 0 : 1;
  final musterBericht = muster == null ? null : berichte.first;
  return maengelGruende(
    maengel,
    muster: musterBericht == null
        ? null
        : (
            punkte: punkte(musterBericht),
            hoechst: aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte),
          ),
    gegenproben: [
      for (final (i, g) in mitPunkten.indexed)
        if (berichte[ab + i] case final b?)
          (name: g.name, punkte: punkte(b), soll: g.punkte!),
    ],
  );
}
