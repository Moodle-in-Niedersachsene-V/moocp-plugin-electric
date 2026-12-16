/*
 * Die Lösungen des Modus „Bewertung prüfen“ (reine Logik ohne Oberfläche; die Oberfläche steckt in editor.js,
 * Option modus: 'bewertung'). Läuft in Browser, Node und im Plugin (QuickJS) unverändert.
 *
 * Eine Lösung ist eine Probelösung (vom Plugin erzeugt, gesperrt) oder eine eigene Lösung der Lehrkraft. Jede braucht
 * ein Urteil: „Punkte passen“ oder „Sollte N Punkte bekommen“ (mit einem Grund, der dem Gespräch dient). Alle Urteile
 * werden Gegenproben mit Soll-Punkten (`punkte`), und sie sind das Gedächtnis des Modus: Wird er nach einer Änderung
 * des Schemas wieder geöffnet, kommen die Lösungen aus den Gegenproben mit `punkte` zurück (siehe `ausGegenproben`
 * und `fuehreZusammen`).
 *
 * Lösung: { id, art ('probe' | 'eigen'), beschreibung, schaltung, punkte (null, solange nicht bewertet), hoechst,
 *   angerechnet (Ids der angerechneten Anforderungen mit Punkten), urteil (null | { art: 'passt' } |
 *   { art: 'abweichung', soll, grund }), gespeichert (null | die Gegenprobe, aus der sie stammt, bis ihre Bewertung
 *   da ist), ursprung (Aufbau der gespeicherten Schaltung, solange die Lösung unverändert ist), frueher (Text) }
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik();
  else wurzel.LogoBewertungPruefen = fabrik();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const punkteWort = (n) => `${n} ${n === 1 ? 'Punkt' : 'Punkte'}`;

  /**
   * Der Aufbau einer Schaltung ohne Lage: Bausteine nach Kennung, ihre Quellen (ohne unbeschaltete Pins am Ende) und
   * Negationen. Eingangsbausteine zählen nicht als Bausteine, sondern als der Eingang, den sie vertreten: Der Editor
   * legt sie an, wo eine Musterlösung den Eingang unmittelbar nennt. Zwei Schaltungen mit gleichem Aufbau sind
   * dieselbe Lösung.
   */
  function aufbau(schaltung) {
    const nummern = (liste) => (liste || []).slice().sort((a, b) => a - b);
    const alle = (schaltung && schaltung.bloecke) || [];
    const eingang = new Map(alle.filter((b) => b.typ === 'I').map((b) => [b.id, b.eingang]));
    const bloecke = alle.filter((b) => b.typ !== 'I').map((b) => {
      const ein = (b.ein || []).map((q) => (q === undefined || q === '' ? null : eingang.has(q) ? eingang.get(q) : q));
      while (ein.length && ein[ein.length - 1] === null) ein.pop();
      return [b.id, b.typ, ein, nummern(b.neg_ein), b.neg_aus ? 1 : 0];
    });
    bloecke.sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0));
    return JSON.stringify(bloecke);
  }

  /** Der Name der Gegenprobe zu einer Lösung: Beschreibung und Urteil, so dass sich beides wieder lesen lässt. */
  function gegenprobenName(l) {
    const u = l.urteil;
    if (!u) throw new Error('Die Lösung hat kein Urteil.');
    if (u.art === 'passt') return `${l.beschreibung} – Punkte passen`;
    return `${l.beschreibung} – sollte ${punkteWort(u.soll)} bekommen${u.grund ? ': ' + u.grund : ''}`;
  }

  const NAME = /^([\s\S]*) – (?:Punkte passen|sollte (\d+) Punkte? bekommen(?:: ([\s\S]*))?)$/;

  /**
   * Beschreibung und früheres Urteil aus einer Gegenprobe mit Soll-Punkten. Namen, die nicht von diesem Modus stammen
   * (die KI hat die Gegenprobe selbst festgelegt), sind die Beschreibung; ein Urteil gibt es dann nicht.
   */
  function liesGegenprobe(g) {
    const name = String(g.name || '');
    const m = NAME.exec(name);
    if (!m) return { beschreibung: name || 'Gegenprobe', vorher: null, grund: '', soll: g.punkte };
    return { beschreibung: m[1], vorher: m[2] === undefined ? 'passt' : 'abweichung', grund: m[3] || '', soll: g.punkte };
  }

  /** Die gespeicherten Lösungen einer Aufgabe: ihre Gegenproben mit Soll-Punkten, in der Reihenfolge der Aufgabe. */
  function ausGegenproben(aufgabe) {
    return (aufgabe.gegenproben || [])
      .filter((g) => Number.isInteger(g.punkte) && g.schaltung)
      .map((g) => ({ ...liesGegenprobe(g), schaltung: g.schaltung }));
  }

  let zaehler = 0;
  const neueId = () => `l${++zaehler}`;

  /** Eine gespeicherte Lösung als eigene Lösung; bis zur Bewertung (`urteilNachBewertung`) hat sie kein Urteil. */
  function ausGespeicherter(g) {
    return {
      id: neueId(), art: 'eigen', beschreibung: g.beschreibung, schaltung: g.schaltung, punkte: null, hoechst: null,
      angerechnet: null, urteil: null, gespeichert: g, frueher: null, ursprung: aufbau(g.schaltung),
    };
  }

  /** Eine Probelösung des Plugins als Lösung. */
  function ausProbe(p) {
    const { beschreibung: _weg, ...schaltung } = p.schaltung;
    return {
      id: neueId(), art: 'probe', beschreibung: p.beschreibung, schaltung, punkte: p.punkte, hoechst: p.hoechstpunkte,
      angerechnet: p.angerechnet, urteil: null, gespeichert: null, frueher: null,
    };
  }

  /** Eine neue eigene Lösung der Lehrkraft. */
  function eigene(beschreibung, schaltung) {
    return {
      id: neueId(), art: 'eigen', beschreibung, schaltung, punkte: null, hoechst: null, angerechnet: null,
      urteil: null, gespeichert: null, frueher: null,
    };
  }

  /**
   * Die Lösungen nach der Berechnung der Probelösungen: Probelösungen vorn (in der Reihenfolge der Auswahl), danach
   * die eigenen. Eine Probelösung, die einer gespeicherten Lösung im Aufbau gleicht, ist diese Lösung: Sie übernimmt ihr
   * Urteil (das `urteilNachBewertung` prüft). Alle anderen gespeicherten Lösungen bleiben eigene Lösungen: Ein Urteil
   * der Lehrkraft geht nicht verloren, auch wenn das geänderte Schema die frühere Probelösung nicht mehr wählt.
   * `bisher` sind die Lösungen vor der Berechnung; gleichende werden in `verbraucht` (Ids) gemeldet.
   */
  function fuehreZusammen(proben, bisher) {
    const verbraucht = new Set();
    const neu = proben.map((p) => {
      const l = ausProbe(p);
      const gleich = bisher.find((b) => !verbraucht.has(b.id) && b.art === 'eigen' && b.ursprung && !b.bearbeitet
        && b.ursprung === aufbau(l.schaltung));
      if (!gleich) return { lsg: l, alt: null };
      verbraucht.add(gleich.id);
      // Die gespeicherte Lösung wird zur Probelösung: Urteil, Seite und Bewertung (wenn schon da) bleiben.
      const bewertet = gleich.punkte !== null;
      return {
        lsg: {
          ...l, id: gleich.id, gespeichert: gleich.gespeichert, urteil: gleich.urteil, frueher: gleich.frueher,
          seite: gleich.seite, bewertetSchluessel: gleich.bewertetSchluessel,
          punkte: bewertet ? gleich.punkte : l.punkte, hoechst: bewertet ? gleich.hoechst : l.hoechst,
          angerechnet: bewertet ? gleich.angerechnet : l.angerechnet,
        },
        alt: gleich,
      };
    });
    const uebrige = bisher.filter((b) => !verbraucht.has(b.id));
    return { loesungen: neu.map((n) => n.lsg).concat(uebrige), neueIds: neu.filter((n) => !n.alt).map((n) => n.lsg.id) };
  }

  /**
   * Ein gespeichertes Urteil gilt nach der Neubewertung nur noch, wenn die Punkte gleich geblieben sind und zu den
   * Soll-Punkten passen: War es „Punkte passen“ (Punkte = Soll) und sind die Punkte jetzt immer noch das Soll. Alles
   * andere verliert das Urteil und fragt neu; `frueher` erinnert an das bisherige. Eine Gegenprobe, die die KI mit
   * Punkten festgelegt hat (ohne Urteil von diesem Modus), gilt als „Punkte passen“, wenn sie ihre Punkte bekommt.
   * Gibt zurück, ob sich etwas geändert hat.
   */
  function urteilNachBewertung(l) {
    const g = l.gespeichert;
    if (!g || l.punkte === null) return false;
    l.gespeichert = null;
    if (g.soll === l.punkte && g.vorher !== 'abweichung') {
      l.urteil = { art: 'passt' };
      return true;
    }
    const grund = g.grund ? ` (${g.grund})` : '';
    const jetzt = `Jetzt bekommt die Lösung ${punkteWort(l.punkte)}.`;
    l.frueher = g.vorher === 'abweichung'
      ? `Bisheriges Urteil: Sollte ${punkteWort(g.soll)} bekommen${grund}. ${jetzt}`
      : g.vorher === 'passt'
        ? `Bisheriges Urteil: Punkte passen (${punkteWort(g.soll)}). ${jetzt}`
        : `Festgelegte Punkte: ${punkteWort(g.soll)}. ${jetzt}`;
    return true;
  }

  /** Ist das Urteil vollständig und stimmt es mit den Punkten der Lösung überein? */
  function urteilGilt(l) {
    const u = l.urteil;
    if (!u || l.punkte === null) return false;
    if (u.art === 'passt') return true;
    return u.art === 'abweichung' && Number.isInteger(u.soll) && u.soll >= 0 && u.soll <= l.hoechst && u.soll !== l.punkte;
  }

  /** Die Soll-Punkte, die das Urteil festlegt. */
  const soll = (l) => (l.urteil.art === 'passt' ? l.punkte : l.urteil.soll);

  /** Die Lösungen, die noch kein gültiges Urteil haben. */
  const offene = (loesungen) => loesungen.filter((l) => !urteilGilt(l));

  /** Text zum Urteil für Übersicht und Bericht. */
  function urteilText(l) {
    if (!urteilGilt(l)) return 'offen';
    return l.urteil.art === 'passt' ? 'Punkte passen' : `Sollte ${punkteWort(l.urteil.soll)} bekommen`;
  }

  /**
   * Das Ergebnis von „Fertig“: die Aufgabe, deren Gegenproben mit Soll-Punkten genau die Lösungen mit ihren Urteilen
   * sind (Gegenproben ohne `punkte`, die die KI angelegt hat, bleiben), und je Lösung, was die KI zum Besprechen braucht.
   * Wirft, wenn eine Lösung noch kein gültiges Urteil hat.
   */
  function ergebnis(aufgabe, loesungen) {
    if (offene(loesungen).length) throw new Error('Nicht jede Lösung hat ein Urteil.');
    const behalten = (aufgabe.gegenproben || []).filter((g) => !Number.isInteger(g.punkte));
    const gegenproben = behalten.concat(loesungen.map((l) => ({
      name: gegenprobenName(l), schaltung: l.schaltung, punkte: soll(l),
    })));
    return {
      aufgabe: { ...aufgabe, gegenproben },
      loesungen: loesungen.map((l) => ({
        art: l.art,
        beschreibung: l.beschreibung,
        punkte: l.punkte,
        hoechstpunkte: l.hoechst,
        soll: soll(l),
        urteil: l.urteil.art,
        grund: l.urteil.art === 'abweichung' ? l.urteil.grund || '' : '',
        angerechnet: l.angerechnet || [],
        ...(l.korrektur ? { korrektur: l.korrektur } : {}),
      })),
    };
  }

  /** Aus dem Bericht einer Bewertung: die Ids der angerechneten Anforderungen mit Punkten. */
  function angerechnetAus(bericht) {
    if (!bericht || !bericht.gueltig) return [];
    return bericht.ergebnisse.filter((r) => r.punkte > 0 && r.erreicht > 0).map((r) => r.id);
  }

  /** Aus dem Bericht einer Bewertung: der Text der Korrektur („Nur ein Fehler“) oder null. */
  const korrekturAus = (bericht) => (bericht && bericht.gueltig && bericht.korrektur ? bericht.korrektur.text : null);

  const ERKLAERUNG_EINZELFEHLER = 'Diese Lösung hat genau einen Fehler. Die Punkte zeigen, was die Schaltung damit noch leistet, nicht wie nah sie an der Musterlösung ist. Mehr Punkte kann die Bewertung dafür nicht geben. In einer Prüfung siehst du den Fehler beim Nachbewerten und kannst Teilpunkte selbst eintragen.';

  /** Der feste Text unter dem Urteil: nur bei einer bewerteten Lösung mit Korrektur, sonst leer. */
  const erklaerung = (l) => (l && l.punkte !== null && l.korrektur ? ERKLAERUNG_EINZELFEHLER : '');

  return {
    korrekturAus, erklaerung,
    aufbau, gegenprobenName, liesGegenprobe, ausGegenproben, ausGespeicherter, ausProbe, eigene, fuehreZusammen,
    urteilNachBewertung, urteilGilt, soll, offene, urteilText, ergebnis, angerechnetAus, punkteWort,
  };
});
