/*
 * Die Rückmeldung im Stromlaufplan-Editor (global PlanRueckmeldungAnsicht): die Spalte rechts neben dem Plan, die Prüfung („Lösung
 * prüfen“, in Scheiben, abbrechbar) und die Formverstöße der Musterlösung, die die Lehrkraft live sieht. Was die Spalte zeigt, sagt
 * das Ansichtsmodell (editor/rueckmeldung.js), wie die Suche läuft, sagt editor/pruefung.js; hier stehen nur Oberfläche und Zustand.
 * Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanRueckmeldungAnsicht.baue(k)   gibt zurück:
 *     rahmen                die Spalte (null, wo der Editor keine Rückmeldung hat)
 *     kannPruefen()         gibt es „Lösung prüfen“? Im Lösungsmodus mit anzeige.feedback (ohne den Schalter nur im Lesemodus einer
 *                           abgegebenen Lösung, damit die Lehrkraft nachbewerten kann); im Erstellmodus auf den Seiten Musterlösung
 *                           und Ausprobieren, sobald die Aufgabe Anforderungen hat
 *     ohneAnforderungen     der Satz, warum es im Erstellmodus ohne Anforderungen kein „Lösung prüfen“ gibt
 *     pruefe()              prüft die angezeigte Seite und öffnet die Rückmeldung; gibt den Bericht zurück, null wenn die Suche noch
 *                           läuft (sie rechnet in Scheiben weiter, nach 0,4 s mit Fortschritt und Knopf zum Abbrechen)
 *     pruefeVomKnopf()      wie pruefe, sagt aber in der Statuszeile, warum nichts zu prüfen ist (Erstellmodus ohne Anforderungen)
 *     nachAenderung()       der Plan der angezeigten Seite oder die Aufgabe hat sich geändert: eine Prüfung der alten Lösung endet,
 *                           die Rückmeldung gilt als veraltet; auf der Musterlösung der Lehrkraft werden die Formverstöße neu gerechnet
 *     nachSeitenwechsel()   zeigt die Rückmeldung der neuen Seite
 *     zeige()               zeichnet die Spalte neu
 *
 * Jede Seite hat ihre eigene Rückmeldung (`seite.rueckmeldung`); ein Klick auf einen Verstoß oder auf eine Vermutung zu fehlenden
 * Betriebsmitteln wählt die Bauteile, die er nennt, und rückt sie ins Bild. Auf der Musterlösung der Lehrkraft steht über den Punkten der Prüfung immer die Liste der Formverstöße, die
 * den Änderungen folgt. Die Seite „Ausprobieren“ gehört nicht zur Aufgabe, wird aber geprüft, damit die Lehrkraft sieht, wie ein
 * Fehler bewertet wird. Jeder Zeitgeber läuft über die Liste `k.aufraeumer`.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const Modell = global.PlanRueckmeldung;
  const Pruefung = global.PlanPruefung;
  const Symbole = global.PlanSymbole;
  if (!EditorTeile || !EditorTeile.dom || !Modell || !Pruefung || !Symbole) {
    throw new Error('PlanRueckmeldungAnsicht: EditorTeile.dom, PlanRueckmeldung, PlanPruefung und PlanSymbole müssen vorher geladen sein.');
  }
  const { h } = EditorTeile.dom;

  const ZEICHEN = { ok: '✓', falsch: '✗', offen: '○' };
  /** So lange läuft eine Prüfung, bevor die Spalte Fortschritt und den Knopf zum Abbrechen zeigt. */
  const FORTSCHRITT_NACH_MS = 400;
  const TAKT_MS = 500;
  /** So lange wartet die Anzeige der Formverstöße nach der letzten Änderung. */
  const LIVE_MS = 250;
  /** Ein Verstoß, der näher als so viele Bildschirmpixel am Rand der Fläche liegt, wird in die Mitte gerückt. */
  const RAND_PX = 24;
  const MAX_HINWEISE = 5;
  const OHNE_ANFORDERUNGEN = 'Prüfen möglich, sobald die KI die Anforderungen ergänzt hat';

  const liste = (klasse, texte) => h('ul', { class: klasse }, ...texte.map((t) => h('li', { text: t })));
  const notiz = (text) => h('p', { class: 'sp-fb-notiz', text: text });

  // ==================================================================
  // Knoten der Spalte
  // ==================================================================
  /** Der Ablauf eines Gegenbeispiels als eingeklappte Liste. */
  function ablaufKnoten(titel, schritte) {
    return h('details', { class: 'sp-fb-ablauf' }, h('summary', { text: titel }), h('ol', { class: 'sp-fb-schritte' }, ...schritte.map((t) => h('li', { text: t }))));
  }

  /** Sätze, die Bauteile nennen, als Knöpfe; `nr` trennt die Listen einer Spalte. */
  function verstoesseKnoten(verstoesse, gesperrt, nr) {
    return h('ul', { class: 'sp-fb-verstoesse' }, ...verstoesse.map((v, i) => h('li', null, h('button', {
      type: 'button',
      class: 'sp-fb-verstoss',
      'data-bauteile': v.bauteile.join(' '),
      'data-nr': nr + ':' + i,
      disabled: gesperrt || v.bauteile.length === 0,
      title: 'Die genannten Bauteile im Plan zeigen',
      text: v.text,
    }))));
  }

  /** Was im Plan fehlt, als Warnung über allem anderen: ohne diese Betriebsmittel bleiben Zeilen unerfüllt. */
  function fehltKnoten(an, alt, kennung) {
    return h('div', { class: 'sp-fb-fehlt' },
      h('strong', { text: an.fehlt }),
      an.fehltHinweise.length ? verstoesseKnoten(an.fehltHinweise, alt, kennung + ':fehlt') : null,
      an.sperre ? h('span', { text: an.sperre }) : null);
  }

  function zeileKnoten(z, alt, kennung) {
    const grund = z.grund === null ? null : z.grundK === null
      ? h('span', { class: 'sp-fb-grund', text: z.grund })
      : h('button', { type: 'button', class: 'sp-fb-grund sp-fb-grundlink', 'data-grund': z.grundK, title: 'Zur genannten Anforderung springen', text: z.grund });
    const text = h('span', { class: 'sp-fb-zeilentext' },
      h('span', { class: 'sp-fb-text', text: z.text }),
      grund,
      z.verstoesse.length ? verstoesseKnoten(z.verstoesse, alt, kennung + ':' + z.k) : null,
      z.schritte.length ? ablaufKnoten('Gegenbeispiel: So wird die Anforderung verletzt', z.schritte) : null);
    const zeile = h('div', { class: 'sp-fb-zeile sp-fb-' + z.art + (alt ? ' sp-fb-alt' : '') },
      h('span', { class: 'sp-fb-zeichen', 'aria-hidden': 'true', text: ZEICHEN[z.art] }), text,
      z.punkte === null ? null : h('span', { class: 'sp-fb-pkt', text: z.punkte }));
    return h('li', { 'data-k': z.k }, zeile);
  }

  function gruppeKnoten(g, alt, kennung) {
    return h('section', { class: 'sp-fb-gruppe' },
      h('h3', { class: 'sp-fb-gruppentitel', text: g.titel }),
      h('ul', { class: 'sp-fb-liste' }, ...g.zeilen.map((z) => zeileKnoten(z, alt, kennung))));
  }

  /**
   * Der Inhalt der Spalte zu einer Ansicht des Ansichtsmodells; `alt`: die Lösung hat sich seither geändert; `kennung` trennt die
   * Verstöße zweier Ansichten in einer Spalte.
   */
  function ansichtKnoten(an, alt, kennung) {
    if (!an.gueltig) {
      return [h('div', { class: 'sp-fb-fehler' }, h('strong', { text: an.fehlerKopf }), liste('sp-fb-fehlerliste', an.fehler))];
    }
    if (an.schwingt) {
      return [h('div', { class: 'sp-fb-schwingt' },
        h('strong', { class: 'sp-fb-schwingt-kopf', text: an.schwingt.text }),
        an.schwingt.schritte.length ? ablaufKnoten('Ablauf, der zum Schwingen führt', an.schwingt.schritte) : null)];
    }
    const teile = [];
    if (an.fehlt) teile.push(fehltKnoten(an, alt, kennung));
    if (an.summe) teile.push(h('div', { class: 'sp-fb-summe' }, h('span', { class: 'sp-fb-punkte', text: an.summe })));
    an.gruppen.forEach((g) => teile.push(gruppeKnoten(g, alt, kennung)));
    if (an.hinweise.length) {
      const mehr = an.hinweise.length - MAX_HINWEISE;
      teile.push(h('div', { class: 'sp-fb-hinweise' }, h('strong', { text: 'Hinweise' }),
        liste('sp-fb-hinweisliste', an.hinweise.slice(0, MAX_HINWEISE).concat(mehr > 0 ? ['… und ' + mehr + ' weitere'] : []))));
    }
    return teile;
  }

  /** Der Fortschritt einer laufenden Prüfung; erst nach einer Weile mit Sekunden und dem Knopf zum Abbrechen. */
  function fortschrittKnoten(rm) {
    if (!rm.fortschritt) return h('div', { class: 'sp-fb-veraltet', text: 'Wird geprüft …' });
    return h('div', { class: 'sp-fb-fortschritt' },
      h('span', { text: 'Wird geprüft … ' + Math.floor(rm.lauf.vergangen() / 1000) + ' s' }),
      h('progress', { class: 'sp-fb-balken' }),
      h('button', { type: 'button', class: 'sp-fb-abbruch', 'data-abbruch': '1', title: 'Beendet die Prüfung, ohne ein Ergebnis zu zeigen', text: 'Prüfung abbrechen' }));
  }

  /** Der Stand der Prüfung über den Zeilen (bleibt beim Blättern sichtbar); leer, wenn es nichts zu sagen gibt. */
  function standKnoten(rm) {
    if (rm.abgebrochen) return [h('div', { class: 'sp-fb-veraltet', text: 'Die Prüfung wurde abgebrochen. Mit „Lösung prüfen“ startest du sie neu.' })];
    if (rm.rechnet) return [fortschrittKnoten(rm)];
    if (rm.veraltet) return [h('div', { class: 'sp-fb-veraltet', text: 'Lösung geändert – neu prüfen' })];
    return [];
  }

  // ==================================================================
  // Zeitgeber
  // ==================================================================
  /** Zeitgeber, die beim Abbau des Editors verschwinden: `plane(fn, ms)` gibt eine Funktion zurück, die den Aufruf zurücknimmt. */
  function zeitplanung(k) {
    const zeitgeber = new Set();
    let abgebaut = false;
    k.aufraeumer.push(() => {
      abgebaut = true;
      zeitgeber.forEach((id) => global.clearTimeout(id));
      zeitgeber.clear();
    });
    return function plane(fn, ms) {
      const id = global.setTimeout(() => { zeitgeber.delete(id); if (!abgebaut) fn(); }, ms);
      zeitgeber.add(id);
      return () => { global.clearTimeout(id); zeitgeber.delete(id); };
    };
  }

  // ==================================================================
  // Prüfung („Lösung prüfen“)
  // ==================================================================
  /** Die Prüfung in Scheiben; `zeichne` zeichnet die Spalte neu. */
  function pruefungen(k, plane, zeichne, stand) {
    function beendeLauf(rm) {
      if (rm.lauf) rm.lauf.bricheAb();
      rm.rechnet = false;
    }

    function fertigMit(s, rm, bericht) {
      if (s.rueckmeldung !== rm || rm.abgebrochen) return;
      rm.bericht = bericht;
      rm.rechnet = false;
      if (k.seite === s) zeichne();
    }

    /** Zeigt nach einer kurzen Zeit, dass noch gerechnet wird, und hält die Sekunden aktuell, solange die Suche läuft. */
    function fortschritt(s, rm) {
      if (!rm.rechnet || s.rueckmeldung !== rm) return;
      rm.fortschritt = true;
      if (k.seite === s) zeichne();
      plane(() => fortschritt(s, rm), TAKT_MS);
    }

    /** Startet die Prüfung der angezeigten Seite; gibt die Rückmeldung der Seite zurück. */
    function starte() {
      const s = k.seite;
      if (s.rueckmeldung) beendeLauf(s.rueckmeldung);
      const schaltung = k.modell.schaltung();
      const rm = { bericht: null, an: null, schaltung: schaltung, schluessel: stand(schaltung), veraltet: false, rechnet: true, abgebrochen: false, fortschritt: false, fbAktiv: null, lauf: null };
      s.rueckmeldung = rm;
      rm.lauf = Pruefung.starte(Pruefung.bewertung(k.aufgabe, schaltung), {
        jetzt: () => Date.now(),
        plane: (fn) => plane(fn, 0),
        beiFertig: (bericht) => fertigMit(s, rm, bericht),
      });
      if (rm.lauf.fertig) {
        rm.bericht = rm.lauf.bericht;
        rm.rechnet = false;
      } else {
        plane(() => fortschritt(s, rm), FORTSCHRITT_NACH_MS);
      }
      return rm;
    }

    function bricheAb() {
      const rm = k.seite.rueckmeldung;
      if (!rm || !rm.rechnet) return;
      beendeLauf(rm);
      rm.abgebrochen = true;
      zeichne();
    }

    return { starte, bricheAb, beendeLauf };
  }

  // ==================================================================
  // Formverstöße der Musterlösung (nur der Erstellmodus)
  // ==================================================================
  /** Rechnet die Formregeln der Musterlösung nach jeder Änderung neu, nach einer kurzen Pause. */
  function formLive(k, plane, zeichne) {
    let abbruch = null;

    function berechne() {
      abbruch = null;
      const s = k.seite;
      if (s.id !== 'muster') return;
      // Der Kern meldet eine Aufgabe, die er nicht lesen kann, als { fehler }; sonst kommt ein Ergebnis mit `gueltig`.
      const ergebnis = global.PlanPruef.formregeln(k.aufgabe, k.modell.schaltung());
      s.formen = ergebnis.regeln === undefined ? { gueltig: false, fehler: [ergebnis.fehler], regeln: {} } : ergebnis;
      s.formAn = Modell.formAnzeige(s.formen, global.PlanPruef.musterregeln(k.aufgabe));
      zeichne();
    }

    function plan() {
      if (abbruch) abbruch();
      abbruch = plane(berechne, LIVE_MS);
    }

    return { berechne, plan };
  }

  // ==================================================================
  // Bedienung der Spalte
  // ==================================================================
  /** Rückt die Bauteile in die Mitte der Fläche, wenn sie nicht ganz zu sehen sind. */
  function zeigeImBild(k, ids) {
    let x1 = Infinity;
    let y1 = Infinity;
    let x2 = -Infinity;
    let y2 = -Infinity;
    ids.forEach((id) => {
      const kb = Symbole.begrenzung(k.bauteilMitId(id));
      x1 = Math.min(x1, kb.x1);
      y1 = Math.min(y1, kb.y1);
      x2 = Math.max(x2, kb.x2);
      y2 = Math.max(y2, kb.y2);
    });
    const f = k.flaeche;
    const z = k.ansicht.zoom;
    const links = (k.masse.LINKS + x1) * z;
    const rechts = (k.masse.LINKS + x2) * z;
    const oben = (k.masse.OBEN + y1) * z;
    const unten = (k.masse.OBEN + y2) * z;
    if (links < f.scrollLeft + RAND_PX || rechts > f.scrollLeft + f.clientWidth - RAND_PX) f.scrollLeft = Math.max(0, (links + rechts) / 2 - f.clientWidth / 2);
    if (oben < f.scrollTop + RAND_PX || unten > f.scrollTop + f.clientHeight - RAND_PX) f.scrollTop = Math.max(0, (oben + unten) / 2 - f.clientHeight / 2);
  }

  /** Die Klicks in der Spalte: Prüfung abbrechen, zur genannten Zeile springen, die Bauteile eines Verstoßes wählen. */
  function bedienung(k, inhalt, plane, aktionen) {
    function markiereAktiven(nummern) {
      inhalt.querySelectorAll('.sp-fb-verstoss').forEach((knopf) => knopf.classList.toggle('sp-fb-aktiv', nummern.indexOf(knopf.getAttribute('data-nr')) >= 0));
    }

    function waehleVerstoss(knopf) {
      if (k.sim) { k.zeigeMeldung('Beende die Simulation, um die Bauteile im Plan zu zeigen.', false); return; }
      const ids = knopf.getAttribute('data-bauteile').split(' ').filter(k.bauteilMitId);
      if (!ids.length) { k.zeigeMeldung('Diese Bauteile gibt es im Plan nicht mehr.', true); return; }
      const nr = knopf.getAttribute('data-nr');
      aktionen.merkeAktiven(nr);
      k.waehle(ids);
      k.zeichne();
      zeigeImBild(k, ids);
      markiereAktiven([nr]);
    }

    /** Klick auf den Grund einer nicht angerechneten Zeile: zur genannten Anforderung blättern und sie kurz hervorheben. */
    function zeigeZeile(nr) {
      const eintrag = inhalt.querySelector('li[data-k="' + nr + '"]');
      if (!eintrag) return;
      eintrag.scrollIntoView({ block: 'nearest' });
      eintrag.classList.add('sp-fb-blitz');
      plane(() => eintrag.classList.remove('sp-fb-blitz'), 1600);
    }

    inhalt.addEventListener('click', (e) => {
      const ziel = (name) => (e.target.closest ? e.target.closest('[' + name + ']') : null);
      if (ziel('data-abbruch')) { aktionen.bricheAb(); return; }
      const grund = ziel('data-grund');
      if (grund) { zeigeZeile(Number(grund.getAttribute('data-grund'))); return; }
      const verstoss = ziel('data-bauteile');
      if (verstoss) waehleVerstoss(verstoss);
    });
    return { markiereAktiven };
  }

  // ==================================================================
  // Aufbau
  // ==================================================================
  function ohneRueckmeldung() {
    return { rahmen: null, kannPruefen: () => false, ohneAnforderungen: OHNE_ANFORDERUNGEN, pruefe: () => null, pruefeVomKnopf: () => null, nachAenderung() {}, nachSeitenwechsel() {}, zeige() {} };
  }

  function baue(k) {
    const erstellen = k.erstellen;
    if (!(k.mitFeedback || k.mitNachbewertung || k.mitFormLive || erstellen)) return ohneRueckmeldung();
    const hatAnforderungen = () => Array.isArray(k.aufgabe.anforderungen) && k.aufgabe.anforderungen.length > 0;
    const kannPruefen = () => (erstellen
      ? !!global.PlanPruef && hatAnforderungen() && k.seite.id !== 'eigen'
      : k.mitFeedback || (k.mitNachbewertung && k.lesen));
    // Was die Prüfung liest, ist der Plan und im Erstellmodus die Aufgabe, die sich unter ihr ändern kann.
    const stand = (schaltung) => Pruefung.schluessel(schaltung) + (erstellen
      ? '|' + JSON.stringify([k.entwurf.beschriftung, k.aufgabe.anforderungen, k.entwurf.betriebsmittel.map((b) => [b.kennzeichen, b.art, b.auch_zulaessig, b.zeit])])
      : '');
    /** Die Seite zeigt die Formverstöße der Musterlösung live (nur der Erstellmodus). */
    const liveSeite = (s) => k.mitFormLive && s.id === 'muster';
    let zu = false;

    const fbZu = h('button', { type: 'button', class: 'sp-fb-zu' });
    const inhalt = h('div', { class: 'sp-fb-inhalt' });
    const titel = h('span', { class: 'sp-fb-titel', text: 'Rückmeldung' });
    const rahmen = h('div', { class: 'sp-rueckmeldung', hidden: true }, h('div', { class: 'sp-fb-innen' }, h('div', { class: 'sp-fb-kopf' }, titel, fbZu), inhalt));

    const plane = zeitplanung(k);
    const lauf = pruefungen(k, plane, () => zeichneRueckmeldung(), stand);
    const live = formLive(k, plane, () => zeichneRueckmeldung());
    const klicks = bedienung(k, inhalt, plane, {
      bricheAb: () => lauf.bricheAb(),
      // Es ist höchstens ein Verstoß hervorgehoben: der der Formverstöße ('l') oder der der Prüfung ('p').
      merkeAktiven: (nr) => {
        k.seite.fbAktiv = nr.charAt(0) === 'l' ? nr : null;
        if (k.seite.rueckmeldung) k.seite.rueckmeldung.fbAktiv = nr.charAt(0) === 'p' ? nr : null;
      },
    });

    // ---------------- Zeichnen ----------------
    /** Die Teile der Spalte für die Musterlösung der Lehrkraft: Formverstöße, darunter (nach einer Prüfung) die Punkte. */
    function teileDerMusterloesung(s) {
      const rm = s.rueckmeldung;
      const teile = rm ? standKnoten(rm) : [];
      teile.push(notiz('Die Musterlösung darf gegen keine dieser Regeln verstoßen. Die Liste folgt deinen Änderungen.'));
      if (s.formAn) {
        teile.push(h('h2', { class: 'sp-fb-abschnitt', text: 'Formverstöße' }));
        ansichtKnoten(s.formAn, false, 'l').forEach((n) => teile.push(n));
      }
      if (!rm && kannPruefen()) {
        teile.push(h('h2', { class: 'sp-fb-abschnitt', text: 'Punkte der Musterlösung' }));
        teile.push(notiz('Noch nicht geprüft: „Lösung prüfen“ zeigt, wie viele Punkte die Musterlösung nach den Anforderungen bekommt. Sie soll alle bekommen.'));
      }
      if (rm && rm.bericht) {
        teile.push(h('h2', { class: 'sp-fb-abschnitt', text: 'Punkte der Musterlösung' }));
        const an = rm.an || (rm.an = Modell.anzeige(rm.bericht, rm.schaltung));
        if (!rm.veraltet && an.gueltig && !an.schwingt && rm.bericht.punkte < rm.bericht.hoechstpunkte) {
          teile.push(h('div', { class: 'sp-fb-fehler', text: 'Die Musterlösung bekommt nicht alle Punkte. Die Prüfung der Aufgabe verlangt die volle Punktzahl: Baue die Musterlösung fertig oder ändere die Anforderungen.' }));
        }
        ansichtKnoten(an, rm.veraltet, 'p').forEach((n) => teile.push(n));
      }
      return teile;
    }

    /** Die Teile der Spalte für eine Lösung, die geprüft wurde (nichts, solange nicht geprüft wurde). */
    function teileDerPruefung(s) {
      const rm = s.rueckmeldung;
      if (!rm) return [];
      const teile = standKnoten(rm);
      if (s.id === 'probe' && erstellen && k.aufgabe.anzeige.feedback !== true) {
        teile.push(notiz('Lernende sehen diese Rückmeldung nicht: „Lösung prüfen“ ist für sie nicht freigegeben.'));
      }
      if (rm.bericht) {
        const an = rm.an || (rm.an = Modell.anzeige(rm.bericht, rm.schaltung));
        ansichtKnoten(an, rm.veraltet, 'p').forEach((n) => teile.push(n));
      }
      return teile;
    }

    function zeichneRueckmeldung() {
      const s = k.seite;
      const istMuster = liveSeite(s);
      const teile = istMuster ? teileDerMusterloesung(s) : teileDerPruefung(s);
      rahmen.hidden = teile.length === 0 || (istMuster && !s.formAn && !s.rueckmeldung);
      if (rahmen.hidden) return;
      rahmen.classList.toggle('sp-zu', zu);
      fbZu.textContent = zu ? '◂' : '▸';
      fbZu.title = zu ? 'Rückmeldung ausklappen' : 'Rückmeldung einklappen';
      fbZu.setAttribute('aria-label', fbZu.title);
      titel.textContent = istMuster ? 'Prüfung der Musterlösung' : 'Rückmeldung';
      inhalt.replaceChildren(...teile);
      klicks.markiereAktiven([s.fbAktiv, s.rueckmeldung ? s.rueckmeldung.fbAktiv : null]);
    }

    // ---------------- Vom Editor aufgerufen ----------------
    function pruefe() {
      if (!kannPruefen() || k.sim) return null;
      const rm = lauf.starte();
      zu = false;
      k.status.meldung = '';
      k.zeichne();
      zeichneRueckmeldung();
      return rm.bericht;
    }

    function pruefeVomKnopf() {
      if (erstellen && !hatAnforderungen()) {
        k.zeigeMeldung(OHNE_ANFORDERUNGEN, false);
        return null;
      }
      return pruefe();
    }

    function nachAenderung() {
      const s = k.seite;
      if (liveSeite(s)) live.plan();
      // Eine Änderung von außen (Öffnen, die KI) ersetzt beide Seiten: Auch die nicht angezeigte hat eine Rückmeldung, die dann veraltet ist.
      k.satz.liste.forEach((seite) => {
        const rm = seite.rueckmeldung;
        if (!rm) return;
        rm.veraltet = stand(seite.modell.schaltung()) !== rm.schluessel;
        if (rm.veraltet && rm.rechnet) lauf.beendeLauf(rm);
      });
      zeichneRueckmeldung();
    }

    function nachSeitenwechsel() {
      if (liveSeite(k.seite)) live.berechne();
      else zeichneRueckmeldung();
    }

    fbZu.addEventListener('click', () => { zu = !zu; zeichneRueckmeldung(); });
    return {
      rahmen: rahmen, kannPruefen: kannPruefen, ohneAnforderungen: OHNE_ANFORDERUNGEN, pruefe: pruefe, pruefeVomKnopf: pruefeVomKnopf,
      nachAenderung: nachAenderung, nachSeitenwechsel: nachSeitenwechsel, zeige: zeichneRueckmeldung,
    };
  }

  global.PlanRueckmeldungAnsicht = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
