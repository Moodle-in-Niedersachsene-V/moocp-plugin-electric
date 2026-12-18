/// JavaScript, das die Funktionen des Prüfkerns (`web/logik/kern/`) für Dart
/// aufrufbar macht. Die Kerndateien selbst bleiben unverändert, weil der
/// Browser sie ebenfalls lädt.
///
/// Dart reicht Aufgabe und Schaltungen als JSON-Text hinein und bekommt JSON-Text
/// zurück: Der Kern rechnet mit Funktionen und Feldern, die sich nicht über die
/// FFI-Grenze reichen lassen. `LogoSim` und `LogoPruef` setzen sich in QuickJS
/// selbst an das globale Objekt, weil es dort kein `module` gibt.
const kernKlebstoff = r'''
var ElektroKern = (function () {
  'use strict';
  // abgabe: eine Schaltung von Lernenden, die Ein- und Ausgänge haben darf, die die Aufgabe nicht kennt (`fremde` im Kern).
  function bewerte(aufgabe, schaltungen, abgabe) {
    const daten = LogoPruef.aufgabeDaten(aufgabe);
    // Ohne vorgegebene Korrektur (undefined) sucht der Bericht den Einzelfehler selbst.
    return schaltungen.map((s) => LogoPruef.bericht(aufgabe, s, daten, undefined, abgabe));
  }
  function uebersetzungsfehler(aufgabe, schaltung) {
    return LogoSim.uebersetze(aufgabe, schaltung).fehler;
  }
  function rueckfuehrungsfehler(schaltung) {
    const bloecke = schaltung && Array.isArray(schaltung.bloecke) ? schaltung.bloecke : [];
    return LogoSim.rueckfuehrungenOhneMerker(bloecke).map((ids) => LogoSim.rueckfuehrungText(ids));
  }
  function aufgabeFehler(aufgabe) {
    try {
      LogoPruef.aufgabeDaten(aufgabe);
      return null;
    } catch (fehler) {
      return fehler.message;
    }
  }
  function steigendeAusgaenge(aufgabe, ausdruck) {
    const namen = LogoSim.namensraum(aufgabe);
    const gefunden = new Set();
    let baum;
    try {
      baum = LogoSim.parse(ausdruck, namen);
    } catch (fehler) {
      return [];
    }
    (function lauf(n) {
      if (!n) return;
      if (n.op === 'steigt' && n.v.art === 'a') gefunden.add(n.v.k);
      for (const t of [n.l, n.r, n.x]) lauf(t);
    })(baum);
    return [...gefunden];
  }
  function ausdrucksbaum(aufgabe, ausdruck) {
    try {
      return { baum: LogoSim.parse(ausdruck, LogoSim.namensraum(aufgabe)) };
    } catch (fehler) {
      return { fehler: fehler.message };
    }
  }
  function auswertung(aufgabe, schaltung, kennung, schluessel) {
    let ergebnis = null;
    try {
      // Ein unbegrenztes Budget: Bewertung und Suche in einem Zug, genau eine vollständige Auswertung.
      LogoPruef.auswerter(aufgabe, kennung, schluessel, { budgetMs: 1e12 })
        .aendere(schaltung, (antwort, text) => { ergebnis = { antwort, auswertung: text }; });
    } catch (fehler) {
      return { fehler: fehler.message };
    }
    return ergebnis;
  }
  function antwortliste(aufgabe, schaltung) {
    try {
      return { liste: LogoSim.antwortListe(aufgabe, schaltung) };
    } catch (fehler) {
      return { fehler: fehler.message };
    }
  }
  function vergleiche(aufgabe, alt, neu) {
    try {
      return LogoPruef.vergleiche(aufgabe, alt, neu);
    } catch (fehler) {
      return { unbestimmt: fehler.message };
    }
  }
  function teilloesungen(aufgabe) {
    try {
      return LogoPruef.teilloesungen(aufgabe);
    } catch (fehler) {
      return { fehler: fehler.message };
    }
  }
  return {
    teilloesungen,
    bewerte, vergleiche, uebersetzungsfehler, rueckfuehrungsfehler, aufgabeFehler, steigendeAusgaenge,
    ausdrucksbaum, antwortliste, auswertung,
  };
})();
''';
