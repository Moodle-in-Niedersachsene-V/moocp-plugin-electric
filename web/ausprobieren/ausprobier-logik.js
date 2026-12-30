/*
 * Was die Seite zum Ausprobieren entscheidet, ohne Oberfläche (global AusprobierLogik; Tests: test/ausprobieren/). Welche
 * Aufgabe der Editor bekommt, was eine geöffnete Lösung ist und ob sie zur gewählten Aufgabe gehört. Nur diese Seite lädt die
 * Datei; Fragen und Elemente tragen sie nicht.
 */
(function (global) {
  'use strict';

  const istObjekt = (wert) => wert !== null && typeof wert === 'object' && !Array.isArray(wert);
  const klon = (wert) => JSON.parse(JSON.stringify(wert));
  const liste = (wert) => (Array.isArray(wert) ? wert : []);

  /** Die Aufgabenart, wie der Ordner der Beispiele heißt: Nur Stromlaufplanaufgaben haben `betriebsmittel`. */
  const artVon = (aufgabe) => ('betriebsmittel' in aufgabe ? 'stromlaufplan' : 'logik');

  const logos = (plan) => (istObjekt(plan) ? liste(plan.bauteile).filter((b) => istObjekt(b) && b.typ === 'logo') : []);

  /** Welche Dateiliste der Rahmen lädt: Die LOGO! bringt nur eine Aufgabe mit, die sie enthält (wie in Frage und Element). */
  function dateiliste(aufgabe) {
    if (artVon(aufgabe) === 'logik') return 'logik';
    const plaene = [aufgabe.ausgangsstellung, aufgabe.musterloesung].concat(liste(aufgabe.gegenproben).map((g) => g.schaltung));
    return plaene.some((plan) => logos(plan).length > 0) ? 'stromlaufplanLogo' : 'stromlaufplan';
  }

  const hatAnforderungen = (aufgabe) => liste(aufgabe.anforderungen).length > 0;
  const schalter = (aufgabe, name) => istObjekt(aufgabe.anzeige) && aufgabe.anzeige[name] === true;

  /** Die Aufgabe, wie der Editor der Lernenden sie bekommt; mit `pruefen` ist „Lösung prüfen“ an, auch wenn die Aufgabe es ausschaltet. */
  function fuerEditor(aufgabe, pruefen) {
    const a = klon(aufgabe);
    a.anzeige = Object.assign({}, a.anzeige, {
      feedback: hatAnforderungen(a) && (schalter(a, 'feedback') || pruefen),
      musterloesung: schalter(a, 'musterloesung') && istObjekt(a.musterloesung),
    });
    return a;
  }

  // Die Markierungen einer Lösung, die aus einem Test als HTML-Seite gespeichert wurde (web/logik/editor/editor.js).
  const SEITE_ANFANG = '/*LOGO-STAND-ANFANG*/';
  const SEITE_ENDE = '/*LOGO-STAND-ENDE*/';
  // Weit über jeder echten Lösung und weit unter dem, was das Plugin als Meldung der Seite annimmt (8 MB).
  const HOECHST_ZEICHEN = 1024 * 1024;
  const ZU_GROSS = 'Die Lösung ist zu groß (mehr als 1 MB); sie stammt wohl nicht aus dem Editor. Sie wurde nicht geöffnet.';
  const UNBEKANNT = 'Darin steckt keine gespeicherte Lösung. Gebraucht wird eine Datei, die im Editor gespeichert wurde, der Text aus „In Zwischenablage kopieren“ oder der Text einer Abgabe.';

  /**
   * Liest eine Lösung aus dem Text einer Datei, der Zwischenablage oder einer Abgabe: { art, titel, text, daten, schaltung } oder
   * { fehler }. `titel` ist der der Aufgabe, aus der sie stammt (leer, wenn er nicht dabeisteht), `text` das JSON für
   * `ladeStand` des Editors; ob die Schaltung brauchbar ist, prüft dieser.
   */
  function leseLoesung(text, leseAbgabe) {
    let json = String(text).replace(/^\uFEFF/, '').trim();
    if (!json) return { fehler: 'Es ist kein Text da. Kopiere eine Lösung und füge sie mit Strg+V ein, oder wähle eine Datei.' };
    const abgabe = leseAbgabe(json);
    if (abgabe && abgabe.fehler) return { fehler: abgabe.fehler };
    if (abgabe) json = abgabe.text;
    const von = json.indexOf(SEITE_ANFANG);
    if (von >= 0) {
      const bis = json.indexOf(SEITE_ENDE, von);
      if (bis < 0) return { fehler: 'Die Datei ist beschädigt: Das Ende der gespeicherten Lösung fehlt.' };
      json = json.slice(von + SEITE_ANFANG.length, bis);
    }
    if (json.length > HOECHST_ZEICHEN) return { fehler: ZU_GROSS };
    let daten;
    try {
      daten = JSON.parse(json);
    } catch (fehler) {
      return { fehler: /^\s*[{[]/.test(json) ? 'Die Lösung ist beschädigt oder nicht ganz kopiert.' : UNBEKANNT };
    }
    if (!istObjekt(daten)) return { fehler: UNBEKANNT };
    const art = 'logo_stand' in daten || Array.isArray(daten.bloecke) ? 'logik' : 'plan_stand' in daten || Array.isArray(daten.bauteile) ? 'stromlaufplan' : null;
    if (!art) return { fehler: UNBEKANNT };
    const schaltung = 'logo_stand' in daten || 'plan_stand' in daten ? daten.schaltung : daten;
    if (!istObjekt(schaltung)) return { fehler: 'Die Lösung ist beschädigt: Die Schaltung fehlt.' };
    return { art, titel: typeof daten.titel === 'string' ? daten.titel : '', text: json, daten, schaltung };
  }

  /** Kann die Lösung zu dieser Aufgabe gehören? Ohne Titel genügt dieselbe Aufgabenart. */
  function passt(aufgabe, loesung) {
    return artVon(aufgabe) === loesung.art && (loesung.titel === '' || loesung.titel === String(aufgabe.titel || ''))
      && (logos(loesung.schaltung).length === 0 || dateiliste(aufgabe) === 'stromlaufplanLogo');
  }

  /** Hat die Lösung einer Logikaufgabe andere Ein- oder Ausgänge als `aufgabe`? Dann lädt der Editor sie dort nicht. */
  function andereAnschluesse(aufgabe, loesung) {
    if (loesung.art !== 'logik' || !('logo_stand' in loesung.daten)) return false;
    const gleich = (feld) => JSON.stringify(liste(aufgabe[feld]).map((e) => e.id).sort()) === JSON.stringify(liste(loesung.daten[feld]).slice().sort());
    return !gleich('eingaenge') || !gleich('ausgaenge');
  }

  const OHNE_ZEIT = ['I', 'Q', 'M', 'AND', 'OR', 'NOT', 'XOR', 'NAND', 'NOR', 'RS'];
  const mitZeit = (schaltung) => istObjekt(schaltung) && liste(schaltung.bloecke).some((b) => istObjekt(b) && !OHNE_ZEIT.includes(b.typ));

  /**
   * Eine Aufgabe, in der sich `loesung` ohne ihre Aufgabe ansehen und weiterbauen lässt: ohne Anforderungen, mit den Ein- und
   * Ausgängen, die sie nennt.
   */
  function ohneAufgabe(loesung) {
    const { art, daten, schaltung } = loesung;
    const aufgabe = {
      titel: loesung.titel,
      anforderungen: [],
      anzeige: { feedback: false, musterloesung: false, export: true, zwischenablage: true },
    };
    if (art === 'stromlaufplan') {
      const geraete = logos(schaltung);
      return Object.assign(aufgabe, {
        betriebsmittel: [],
        zeitbausteine: geraete.some((b) => mitZeit(b.inneres)),
        // Die LOGO! der Lösung bestimmt über die Vorgabe, was der Rahmen lädt; die Lösung ersetzt sie sofort.
        ausgangsstellung: { bauteile: klon(geraete), leitungen: [] },
      });
    }
    const bloecke = liste(schaltung.bloecke).filter(istObjekt);
    const ids = (genannt, sonst) => Array.from(new Set(Array.isArray(genannt) ? genannt : sonst)).filter((id) => typeof id === 'string').map((id) => ({ id }));
    // Eine Schaltung ohne Eingangsbausteine nennt ihre Eingänge nur an den Pins.
    const anPins = bloecke.flatMap((b) => JSON.stringify(liste(b.ein)).match(/\bI\d+\b/g) || []);
    return Object.assign(aufgabe, {
      eingaenge: ids(daten.eingaenge, bloecke.filter((b) => b.typ === 'I').map((b) => b.eingang).concat(anPins).sort()),
      ausgaenge: ids(daten.ausgaenge, bloecke.filter((b) => b.typ === 'Q').map((b) => b.id)),
      zeitbausteine: mitZeit(schaltung),
      ausgangsstellung: { bloecke: [] },
    });
  }

  /** Die Absätze des Aufgabentexts wie in Moodle (aufgabentextAlsHtml in lib/core/moodle/aufgabentext.dart): Eine Leerzeile beginnt einen neuen. */
  const absaetze = (text) => String(text || '').replace(/\r\n?/g, '\n').split(/\n(?:[ \t]*\n)+/).map((a) => a.replace(/^\n+|\n+$/g, '')).filter((a) => a.trim() !== '');

  global.AusprobierLogik = { artVon, dateiliste, hatAnforderungen, schalter, fuerEditor, leseLoesung, passt, andereAnschluesse, ohneAufgabe, ZU_GROSS, absaetze };
})(typeof window !== 'undefined' ? window : globalThis);
