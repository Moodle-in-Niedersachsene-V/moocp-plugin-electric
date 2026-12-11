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
  function bewerte(aufgabe, schaltungen) {
    const daten = LogoPruef.aufgabeDaten(aufgabe);
    return schaltungen.map((s) => LogoPruef.bericht(aufgabe, s, daten));
  }
  function uebersetzungsfehler(aufgabe, schaltung) {
    return LogoSim.uebersetze(aufgabe, schaltung).fehler;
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
  function antwortliste(aufgabe, schaltung) {
    try {
      return { liste: LogoSim.antwortListe(aufgabe, schaltung) };
    } catch (fehler) {
      return { fehler: fehler.message };
    }
  }
  return {
    bewerte, uebersetzungsfehler, aufgabeFehler, steigendeAusgaenge,
    ausdrucksbaum, antwortliste,
  };
})();
''';
