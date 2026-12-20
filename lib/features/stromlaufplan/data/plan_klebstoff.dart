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
  // Der Kern legt den Namensraum einer Aufgabe nicht offen; der Ausdruck wird deshalb als einzige Anforderung einer
  // Aufgabe gelesen, die sonst dieselbe ist, und der Baum in der Leserichtung der Betriebsmittel durchsucht.
  function steigende(aufgabe, ausdruck) {
    const daten = PlanPruef.aufgabeDaten(Object.assign({}, aufgabe, {
      anforderungen: [{ id: 'ausdruck', art: 'erreichbar', ausdruck }],
    }));
    if (daten.fehler !== undefined) return [];
    const gefunden = [];
    (function lauf(n) {
      if (!n) return;
      if (n.op === 'steigt') {
        const kennzeichen = daten.slots[n.v.k].kennzeichen;
        if (gefunden.indexOf(kennzeichen) < 0) gefunden.push(kennzeichen);
      }
      for (const t of [n.l, n.r, n.x]) lauf(t);
    })(daten.zeilen[0].baum);
    return gefunden;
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
  // Länge in UTF-8-Bytes; nach bereinigeText (auswertung.js) gibt es nur Zeichen der Grundebene.
  function utf8Laenge(text) {
    let n = 0;
    for (let i = 0; i < text.length; i++) {
      const c = text.charCodeAt(i);
      n += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
    }
    return n;
  }
  // Der Hash kommt aus ElektroAuswertung.kennzeichen, damit es nur eine Rechnung gibt; die Kürzung gehört nicht in
  // auswertung.js, weil dieser Kern in jede Frage eingebettet wird und Lernende sie nie brauchen.
  function kuerzeAuswertung(auswertung, antwortText, kennung, schluessel, maxBytes) {
    if (utf8Laenge(auswertung) <= maxBytes) return { auswertung };
    const p1 = auswertung.indexOf(';');
    const p2 = auswertung.indexOf(';', p1 + 1);
    if (p1 < 0 || p2 < 0) return { fehler: 'Die Auswertung hat nicht die Form punkte;z;text.' };
    const punkte = Number(auswertung.slice(0, p1));
    const zahlen = JSON.parse(antwortText).flat(Infinity);
    const text = auswertung.slice(p2 + 1);
    // Das neue Kennzeichen kann mehr Ziffern haben als das alte; ist das Ergebnis dann zu lang, wird mit dem Überschuss weniger Text noch einmal gekürzt.
    let rest = maxBytes - utf8Laenge(auswertung.slice(0, p2 + 1)) - utf8Laenge('…');
    for (;;) {
      if (!(rest >= 0)) return { fehler: 'Die Auswertung lässt sich nicht kürzen.' };
      let ende = 0;
      for (let bytes = 0; ende < text.length; ende++) {
        bytes += utf8Laenge(text[ende]);
        if (bytes > rest) break;
      }
      const gekuerzt = text.slice(0, ende).trimEnd() + '…';
      const z = ElektroAuswertung.kennzeichen(schluessel, kennung, zahlen, punkte, gekuerzt);
      const ergebnis = ElektroAuswertung.formatiere(punkte, z, gekuerzt);
      const zuviel = utf8Laenge(ergebnis) - maxBytes;
      if (zuviel <= 0) return { auswertung: ergebnis };
      rest -= zuviel;
    }
  }
  function kennzeichen(schluessel, kennung, zahlen, punkte, text) {
    return ElektroAuswertung.kennzeichen(schluessel, kennung, zahlen, punkte, text);
  }
  function netzliste(schaltung) {
    return PlanSim.netze(schaltung);
  }
  return {
    bewerte, bewerteBegrenzt, teilloesungen, schaltungsfehler, aufgabeFehler, steigende, formverstoesse, fingerabdruck, auswertung, kuerzeAuswertung,
    kennzeichen, netzliste,
  };
})();
''';
