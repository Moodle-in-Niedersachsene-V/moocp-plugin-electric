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
      if (!suche.laufeSchritte(schritte)) return null;
      // Zustände ohne gültige Bewertung heißt: zu groß zum Prüfen, hier an einem einzelnen Schritt.
      return !suche.bericht.gueltig && suche.bericht.zustaende > 0 ? null : suche.bericht;
    });
  }
  // Die Musterlösung, wie der Editor sie schreibt: Leitungen mit `von` und `nach` sind verlegt und haben Punkte. Ohne das
  // ließen die Teillösungen Leitungen auf ein Bauteil zeigen, das fehlt. Lässt sich der Plan nicht laden, bleibt er, wie er ist.
  function alsImEditor(schaltung) {
    if (schaltung === null || typeof schaltung !== 'object') return schaltung;
    const modell = new PlanModell({});
    return modell.ladeFehler(schaltung) === null && modell.lade(schaltung) ? modell.schaltung() : schaltung;
  }
  function teilloesungen(aufgabe) {
    if (aufgabe === null || typeof aufgabe !== 'object') return PlanPruef.teilloesungen(aufgabe);
    return PlanPruef.teilloesungen(Object.assign({}, aufgabe, { musterloesung: alsImEditor(aufgabe.musterloesung) }));
  }
  // Der Satz des Editors, warum er den Plan nicht laden kann (null: er lädt); lies-Fehler gehören zu schaltungsfehler.
  function editorLadefehler(schaltung) {
    return new PlanModell({}).ladeFehler(schaltung);
  }
  function schaltungsfehler(aufgabe, schaltung) {
    return PlanSim.uebersetze(aufgabe, schaltung).fehler;
  }
  function aufgabeFehler(aufgabe) {
    return PlanPruef.pruefeAufgabe(aufgabe);
  }
  function offeneEntscheidungen(aufgabe) {
    return PlanPruef.offeneEntscheidungen(aufgabe);
  }
  function zeitmutationen(aufgabe) {
    return PlanPruef.zeitmutationen(aufgabe);
  }
  // Die Rechnung der Sperre im Editor (PlanModell), nicht eine zweite: null, wenn die Vorgabe nicht gesperrt ist oder
  // in der Schaltung steckt.
  function vorgabeUnterschiede(aufgabe, schaltung) {
    return new PlanModell(aufgabe).vorgabeUnterschiede(schaltung);
  }
  function quellenZahl(aufgabe) {
    return { belegt: PlanPruef.quellen(aufgabe).length, hoechstens: PlanPruef.MAX_QUELLEN };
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
  // antwort ist der Fingerabdruck als Text, wie ihn der Auswerter in das Antwortfeld ans1 schreibt, auswertung das Feld ans3.
  function auswertung(aufgabe, schaltung, kennung, schluessel) {
    const auswerter = PlanPruef.auswerter(aufgabe, kennung, schluessel);
    if (auswerter.fehler !== undefined) return { fehler: auswerter.fehler };
    let ergebnis = null;
    const fehler = auswerter.aendere(schaltung, (antwort, text) => {
      ergebnis = { antwort, auswertung: text };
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
  // Je Bauteil mit Innenleben seine Prüfform als Text; die Lage der Bausteine eines Programms steht nicht darin.
  function innenlebenFormen(schaltung) {
    const formen = {};
    ((schaltung && schaltung.bauteile) || []).forEach((b) => {
      const e = b && PlanBibliothek.eintrag(b.typ);
      if (e && e.inneres !== null && typeof b.id === 'string') formen[b.id] = ElektroErkundung.kanonisch(PlanSim.pruefformInneres(b));
    });
    return formen;
  }
  function netzliste(schaltung) {
    // Was `lies` an dem Plan nicht lesen kann, gehört zu den Netzen: Wer sie vergleicht, muss wissen, ob der Plan vollständig gelesen ist.
    return Object.assign({}, PlanSim.netze(schaltung), { fehler: PlanSim.lies(schaltung).fehler, innenleben: innenlebenFormen(schaltung) });
  }
  function zuordnung(schaltung) {
    return PlanPruef.zuordnung(schaltung);
  }
  function vergleiche(aufgabe, alt, neu) {
    return PlanPruef.vergleiche(aufgabe, alt, neu);
  }
  return {
    bewerte, bewerteBegrenzt, teilloesungen, editorLadefehler, schaltungsfehler, aufgabeFehler, offeneEntscheidungen, zeitmutationen, vorgabeUnterschiede, quellenZahl, steigende, formverstoesse, fingerabdruck, auswertung, kuerzeAuswertung,
    kennzeichen, netzliste, zuordnung, vergleiche,
  };
})();
''';
