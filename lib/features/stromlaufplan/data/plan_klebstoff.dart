/// JavaScript, das die Funktionen des Prüfkerns des Stromlaufplans
/// (`web/stromlaufplan/kern/`) für Dart aufrufbar macht. Die Kerndateien selbst
/// bleiben unverändert, weil der Browser sie ebenfalls lädt.
///
/// Dart reicht Aufgabe und Pläne als JSON-Text hinein und bekommt JSON-Text
/// zurück, wie bei der Logikaufgabe (`kern_klebstoff.dart`). `PlanBibliothek`,
/// `PlanSim` und `PlanPruef` setzen sich in QuickJS selbst an das globale
/// Objekt, weil es dort kein `module` gibt. Eine Aufgabe oder ein Plan, die der
/// Kern nicht lesen kann, kommt als `{fehler: Satz}` zurück; sonst nur das
/// Ergebnis.
const planKlebstoff = r'''
var ElektroPlanKern = (function () {
  'use strict';
  // Die Aufgabe wird einmal gelesen und für alle Pläne wiederverwendet.
  function bewerte(aufgabe, plaene) {
    const daten = PlanPruef.aufgabeDaten(aufgabe);
    if (daten.fehler !== undefined) return { fehler: daten.fehler };
    return plaene.map((plan) => PlanPruef.bericht(aufgabe, plan, { daten }));
  }
  // Die Suche läuft in Scheiben des Kerns (starteBewertung, laufeSchritte) und höchstens `schritte` Zustände weit; ein
  // Plan, dessen Suche dann nicht fertig ist, ergibt null statt eines Berichts.
  function bewerteBegrenzt(aufgabe, plaene, schritte) {
    const daten = PlanPruef.aufgabeDaten(aufgabe);
    if (daten.fehler !== undefined) return { fehler: daten.fehler };
    return plaene.map((plan) => {
      const suche = PlanPruef.starteBewertung(aufgabe, plan, { daten });
      return suche.laufeSchritte(schritte) ? suche.bericht : null;
    });
  }
  function teilloesungen(aufgabe) {
    return PlanPruef.teilloesungen(aufgabe);
  }
  function schaltungsfehler(aufgabe, schaltung) {
    return PlanSim.uebersetze(aufgabe, schaltung).fehler;
  }
  function aufgabeFehler(aufgabe) {
    return PlanPruef.pruefeAufgabe(aufgabe);
  }
  function steigende(aufgabe, ausdruck) {
    return PlanPruef.steigende(aufgabe, ausdruck);
  }
  function formverstoesse(aufgabe, schaltung) {
    return PlanPruef.formregeln(aufgabe, schaltung);
  }
  function fingerabdruck(schaltung) {
    return PlanPruef.fingerabdruck(schaltung);
  }
  // antwort ist der Fingerabdruck als JSON-Text (das Antwortfeld ans1), auswertung das Feld ans3.
  function auswertung(aufgabe, schaltung, kennung, schluessel) {
    const auswerter = PlanPruef.auswerter(aufgabe, kennung, schluessel);
    if (auswerter.fehler !== undefined) return { fehler: auswerter.fehler };
    let ergebnis = null;
    const fehler = auswerter.aendere(schaltung, (abdruck, text) => {
      ergebnis = { antwort: JSON.stringify(abdruck), auswertung: text };
    });
    return fehler === null ? ergebnis : fehler;
  }
  // Der Hash kommt aus ElektroAuswertung.kennzeichen, damit es nur eine Rechnung gibt.
  function kuerzeAuswertung(auswertung, antwortText, kennung, schluessel, maxBytes) {
    return ElektroKuerzung.kuerze(auswertung, antwortText, kennung, schluessel, maxBytes, ElektroAuswertung.kennzeichen, ElektroAuswertung.formatiere);
  }
  function kennzeichen(schluessel, kennung, zahlen, punkte, text) {
    return ElektroAuswertung.kennzeichen(schluessel, kennung, zahlen, punkte, text);
  }
  function netzliste(schaltung) {
    return PlanSim.netze(schaltung);
  }
  function vergleiche(aufgabe, alt, neu) {
    return PlanPruef.vergleiche(aufgabe, alt, neu);
  }
  return {
    bewerte, bewerteBegrenzt, teilloesungen, schaltungsfehler, aufgabeFehler, steigende, formverstoesse, fingerabdruck, auswertung, kuerzeAuswertung,
    kennzeichen, netzliste, vergleiche,
  };
})();
''';
