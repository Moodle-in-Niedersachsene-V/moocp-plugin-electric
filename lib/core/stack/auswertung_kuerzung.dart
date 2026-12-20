/// JavaScript, das die Auswertung (`punkte;z;text`) einer Frage auf eine
/// Höchstlänge in UTF-8-Bytes kürzt. Der Prüfkern eines Aufgabentyps ruft es
/// aus seinem Klebstoff und gibt Kennzeichenrechnung und Format mit; sie gehören
/// nicht in `auswertung.js`, weil dieser Kern in jede Frage eingebettet wird und
/// Lernende die Kürzung nie brauchen.
///
/// `ElektroKuerzung.kuerze(auswertung, antwortText, kennung, schluessel,
/// maxBytes, kennzeichen, formatiere)` liefert `{auswertung}` oder `{fehler}`.
/// `kennzeichen(schluessel, kennung, zahlen, punkte, text)` rechnet das neue
/// Kennzeichen, `formatiere(punkte, z, text)` setzt die Auswertung zusammen.
const auswertungKuerzung = r'''
var ElektroKuerzung = (function () {
  'use strict';
  // Länge in UTF-8-Bytes; nach bereinigeText (auswertung.js) gibt es nur Zeichen der Grundebene.
  function utf8Laenge(text) {
    let n = 0;
    for (let i = 0; i < text.length; i++) {
      const c = text.charCodeAt(i);
      n += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
    }
    return n;
  }
  function kuerze(auswertung, antwortText, kennung, schluessel, maxBytes, kennzeichen, formatiere) {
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
      const z = kennzeichen(schluessel, kennung, zahlen, punkte, gekuerzt);
      const ergebnis = formatiere(punkte, z, gekuerzt);
      const zuviel = utf8Laenge(ergebnis) - maxBytes;
      if (zuviel <= 0) return { auswertung: ergebnis };
      rest -= zuviel;
    }
  }
  return { kuerze };
})();
''';
