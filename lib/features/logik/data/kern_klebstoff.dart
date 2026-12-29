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
    return LogoPruef.uebersetze(aufgabe, schaltung).fehler;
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
  // Länge in UTF-8-Bytes; nach bereinigeText (logo-pruef.js) gibt es nur Zeichen der Grundebene.
  function utf8Laenge(text) {
    let n = 0;
    for (let i = 0; i < text.length; i++) {
      const c = text.charCodeAt(i);
      n += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
    }
    return n;
  }
  // Der Hash kommt aus LogoPruef.kennzeichen, damit es nur eine Rechnung gibt; die Kürzung gehört nicht in logo-pruef.js,
  // weil dieser Kern in jede Frage eingebettet wird und Lernende sie nie brauchen.
  function kuerzeAuswertung(auswertung, antwortText, kennung, schluessel, maxBytes) {
    if (utf8Laenge(auswertung) <= maxBytes) return { auswertung };
    const p1 = auswertung.indexOf(';');
    const p2 = auswertung.indexOf(';', p1 + 1);
    if (p1 < 0 || p2 < 0) return { fehler: 'Die Auswertung hat nicht die Form punkte;z;text.' };
    const punkte = Number(auswertung.slice(0, p1));
    const rest = maxBytes - utf8Laenge(auswertung.slice(0, p2 + 1)) - utf8Laenge('…');
    if (!(rest >= 0)) return { fehler: 'Die Auswertung lässt sich nicht kürzen.' };
    const text = auswertung.slice(p2 + 1);
    let ende = 0;
    for (let bytes = 0; ende < text.length; ende++) {
      bytes += utf8Laenge(text[ende]);
      if (bytes > rest) break;
    }
    const gekuerzt = text.slice(0, ende).trimEnd() + '…';
    const zahlen = JSON.parse(antwortText).flat(Infinity);
    return { auswertung: `${punkte};${LogoPruef.kennzeichen(schluessel, kennung, zahlen, punkte, gekuerzt)};${gekuerzt}` };
  }
  // fremde: wie bei bewerte, die Antwortliste einer Abgabe mit Ein- und Ausgängen, die die Aufgabe nicht hat.
  function antwortliste(aufgabe, schaltung, fremde) {
    try {
      const netz = LogoPruef.uebersetze(aufgabe, schaltung, fremde);
      if (netz.fehler.length) return { fehler: 'Schaltung ungültig: ' + netz.fehler.join(' ') };
      return { liste: LogoSim.antwortAusNetz(netz) };
    } catch (fehler) {
      return { fehler: fehler.message };
    }
  }
  function kennzeichen(schluessel, kennung, zahlen, punkte, text) {
    return LogoPruef.kennzeichen(schluessel, kennung, zahlen, punkte, text);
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
  // Nur Aufgaben mit Zeitbausteinen haben Zeitparameter.
  function zeitMeldungen(aufgabe) {
    try {
      return aufgabe.zeitbausteine === true ? LogoPruef.zeit.mutationen(aufgabe) : [];
    } catch (fehler) {
      return [fehler.message];
    }
  }
  return {
    zeitMeldungen,
    teilloesungen,
    bewerte, vergleiche, uebersetzungsfehler, rueckfuehrungsfehler, aufgabeFehler, steigendeAusgaenge,
    ausdrucksbaum, antwortliste, auswertung, kuerzeAuswertung, kennzeichen,
  };
})();
''';
