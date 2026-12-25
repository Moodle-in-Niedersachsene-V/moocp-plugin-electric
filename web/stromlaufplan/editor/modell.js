/*
 * Das Modell eines Stromlaufplans im Editor (global PlanModell, ohne Oberfläche): Bauteile, Leitungen und Strompfad-
 * nummern, Bearbeiten mit Rückgängig, Abfragen für Zeiger und Auswahl und das Schaltungsformat. Eine Seite des Editors
 * (EditorTeile.Seiten) hält ein PlanModell wie die Logik ein Modell: Das Modell hat `ladeFehler`, `lade`, `vergissVerlauf`,
 * `strukturSchluessel`, `schaltung` und `sperre`, dazu die Verlaufsmethoden von EditorTeile.Verlauf.
 *
 * Wird nach kern/plan-bibliothek.js, kern/plan-sim.js (die eine Definition einer gültigen Schaltung, `PlanSim.lies`, und
 * die Netze für den Strukturschlüssel), gemeinsam/editor/grund.js, verlauf.js, editor/leitungen.js, editor/beschriftung.js
 * und editor/symbole.js (der Körper eines Bauteils) geladen.
 *
 * Aufbau des Modells (nicht von außen ändern; Änderungen nur über die Methoden)
 *   bauteile    [{ id, typ, x, y, dreh, bmk, anschluesse, lage, … }] in Anlegereihenfolge. Anders als in der Datei stehen
 *               dreh (0), bmk (''), anschluesse ({}) und lage ({}) immer da; weitere Felder je Typ (text, zeit, leiter,
 *               laenge) nur, wenn sie gesetzt sind. Unbekannte Felder bleiben, wie sie geladen wurden.
 *   leitungen   [{ id, punkte, … }]; eine geladene Leitung mit `von` und `nach` statt `punkte` wird beim Laden verlegt
 *               (siehe `lade`), danach hat jede Leitung Punkte
 *   strompfade  [{ x, nr }] wie in der Datei
 *   verlauf     EditorTeile.Verlauf; nurLesen siehe `sperre`
 *
 * Ergebnisse der Bearbeitungen: { ok, … }. `ok` ist true, wenn etwas geändert wurde. `fehler` (ein deutscher Satz für die
 * Stelle neben dem Feld) steht nur, wenn das Modell etwas ablehnt, was die Lehrkraft oder die Lernenden erfahren sollen;
 * ein stilles Nichts (nichts bewegt, Lesemodus, unbekannte Kennung) hat `ok: false` ohne `fehler`. Keine Bearbeitung wirft.
 * Jede Bearbeitung ist ein Rückgängig-Schritt, auch wenn sie aus mehreren Bearbeitungen besteht, die einander aufrufen
 * (`buche`). Wer eine Ziehbewegung mit vielen Zwischenschritten führt, ruft am Anfang
 * `merke()`, übergibt den Text als `von` (dann rechnet die Bearbeitung vom Anfangszustand aus und trägt nichts ein) und
 * beendet mit `verbuche(vorher)`; ist am Ende nichts anders, entsteht kein Schritt.
 *
 * Lage, die nicht gelten darf: Ein Bauteil, das mit dem Inneren seines Körpers auf dem eines anderen liegt (die Anschlüsse
 * fielen zusammen und verbänden verdeckt), und eine Leitung, die beim Neu-Verlegen einen Anschluss berühren müsste, den sie
 * vorher nicht berührt hat (der Anschluss wäre verbunden). Ohne `von` lehnen legeAn, verschiebe, drehe und
 * verschiebeAbschnitt so eine Bearbeitung mit `fehler` ab und ändern nichts. Mit `von` (Ziehen) gilt die Lage trotzdem,
 * damit sie sich zeigen lässt; das Ergebnis trägt dann `ungueltig` (der Satz), und der Aufrufer verwirft den Zug beim
 * Loslassen mit `stelleWieder(von)`.
 *
 * Bearbeiten
 *   neuesBauteil(typ, x, y, felder)    { ok, bauteil }: das Bauteil, wie legeAn es anlegt, noch ohne Kennung (für die
 *                                      Vorschau beim Setzen); ändert nichts. Ob es dort liegen darf, sagt platzFehler.
 *   platzFehler(bauteil)               der Satz, warum legeAn ein Bauteil von neuesBauteil dort ablehnt, sonst null; ändert
 *                                      nichts
 *   legeAn(typ, x, y, felder)          neues Bauteil am Rasterpunkt; { ok, id }. Es darf nicht auf einem anderen liegen. `felder` (freiwillig) sind Anfangswerte:
 *                                      bmk, text, zeit, anschluesse, dreh, leiter, laenge. Fällt es mit zwei Anschlüssen
 *                                      auf eine Leitung, wird diese aufgeschnitten (siehe legeAb). Das Kennzeichen vergibt
 *                                      der Editor je nach Stufe der Beschriftung (automatisch, Auswahlliste, Freitext);
 *                                      das Modell setzt von sich aus keines.
 *   verschiebe(ids, dx, dy, von)       Bauteile und Schienen um (dx, dy) Pixel (auf das Raster gerundet, innerhalb der
 *                                      Zeichenfläche gehalten). Leitungen, deren beide Enden mit den bewegten Teilen
 *                                      gehen, wandern unverändert mit; alle anderen werden mit PlanLeitungen.legeNeu neu
 *                                      verlegt. Ohne `von` wird danach auch aufgeschnitten und alles ist ein Schritt; mit
 *                                      `von` ruft der Editor beim Loslassen legeAb.
 *   legeAb(ids)                        schneidet Leitungen auf, auf denen zwei Anschlüsse der Bauteile `ids` liegen. Ohne
 *                                      eigenen Verlaufseintrag (gehört in den offenen Schritt einer Ziehbewegung, sonst
 *                                      `buche(() => modell.legeAb(ids))`). Das vordere Stück behält die Kennung, das
 *                                      hintere bekommt eine neue; fällt eines weg, behält das andere die Kennung.
 *   drehe(ids, grad)                   dreht jedes Bauteil um 90 (Vorgabe), 180 oder 270 Grad im Uhrzeigersinn um seinen
 *                                      Ursprung; Leitungen an seinen Anschlüssen werden neu verlegt, und liegen danach zwei
 *                                      Anschlüsse auf einer Leitung, wird sie aufgeschnitten (wie beim Ablegen). Schienen
 *                                      und freie Texte drehen sich nicht.
 *   loesche(ids)                       Bauteile und Leitungen. Mit einem Bauteil gehen die Leitungen, die an einem seiner
 *                                      Anschlüsse enden. Eine Leitung, deren Ende auf einer gelöschten Leitung oder
 *                                      Schiene lag, bleibt mit freiem Ende (docs/adr/0014-leitungen-sind-geometrie.md).
 *   beschrifte(id, felder)             ändert Felder eines Bauteils in einem Schritt: bmk, text, zeit (Zahl > 0 oder null
 *                                      zum Entfernen; nur verzögerte Spulen), anschluesse ({ schlüssel: Text }, '' entfernt),
 *                                      bei Schienen auch leiter und laenge. '' bei text entfernt den Text. Lehnt ein
 *                                      zweites Hauptsymbol unter einem Kennzeichen ab (kennzeichenFehler).
 *   setzeInneres(id, daten, von)       ersetzt das Innenleben eines Bauteils der Rolle `inneres` (das Programm der LOGO!,
 *                                      `bauteil.inneres`) in einem Schritt; undefined oder null nimmt es weg. Auch bei
 *                                      einem festen Bauteil: Fest sind Lage und Beschriftung, nicht das Programm.
 *                                      Ein solches Bauteil dreht sich nicht, und legeAn lehnt ein zweites desselben Typs ab.
 *                                      Beim Laden fällt eine Drehung weg; zwei in einem geladenen Plan bleiben stehen.
 *   setzeZuordnung(id, zeilen, von)    ersetzt die Zuordnungsliste eines Bauteils, dessen Klemmen Adressen haben
 *                                      (`bauteil.zuordnung`, siehe PlanSim.lies), in einem Schritt. Zeilen ohne jeden Inhalt
 *                                      bleiben nur, wenn ihre Adresse mehrere Zeilen hat; ohne Zeilen fällt das Feld weg.
 *                                      Auch bei einem festen Bauteil, solange jede Zeile der Vorgabe bleibt, mit dem, was die
 *                                      Vorgabe darin ausgefüllt hat; sonst `fehler`. Ihre leeren Felder sind frei.
 *   festeZuordnung(id)                 die Zeilen der Liste, die die gesperrte Vorgabe an diesem Bauteil vorgibt; sonst []
 *   festeZeilenfelder(id)              je Zeile der jetzigen Liste die Felder, die die Vorgabe darin ausgefüllt hat, etwa
 *                                      ['bmk']; [] für eine Zeile, die sie nicht vorgibt
 *   verschiebeMarke(id, name, versatz, von)  setzt den Versatz [dx, dy] der Beschriftung `name` ('bmk', 'text' oder ein
 *                                      Anschlussschlüssel), absolut gegenüber dem Platz, den die Zeichnung vorsieht;
 *                                      [0, 0] oder null stellt diesen Platz wieder her.
 *   legeStrompfadAn(x, nr)             neue Strompfadnummer an der Stelle x (auf das Raster gerundet); { ok, index }.
 *                                      `nr` ist ein Text von höchstens 10 Zeichen ohne Leerraum am Rand, nicht leer.
 *   beschrifteStrompfad(index, nr)     ändert die Nummer Nr. `index` (Stelle in `strompfade`); '' entfernt sie.
 *   verlaengereSchiene(id, ende, x, von)  setzt das linke (`ende` 'anfang') oder rechte ('ende') Ende der Schiene auf die Stelle
 *                                      x (auf das Raster gerundet). Die Schiene bleibt mindestens ein Raster lang und
 *                                      endet höchstens dort, wo das letzte Ende einer Leitung oder ein Anschluss auf ihr
 *                                      sitzt (sie verlöre sonst die Verbindung); sie wächst höchstens bis vor das, was sie
 *                                      sonst neu berührte (ein Leitungsende, ein Anschluss, eine Leitung oder Schiene
 *                                      längs ihrer Linie). `ok` ist true, wenn sich die Länge geändert hat; x darüber
 *                                      hinaus wird auf diese Grenze gesetzt.
 *   zieheLeitung(von, nach)            neue Leitung zwischen zwei Enden, verlegt mit PlanLeitungen.verlegeMitUmweg;
 *                                      { ok, id }. Gibt es keinen Weg, der alle anderen Anschlüsse frei lässt, gibt es keine
 *                                      Leitung und `fehler` nennt den Grund (PlanModell.KEIN_WEG).
 *                                      Ein Ende ist { bauteil, key } (Anschluss), { schiene, punkt } (auf der Schiene,
 *                                      `punkt` wird auf sie projiziert), { leitung, punkt } (auf einer Leitung) oder
 *                                      { punkt } (freies Ende auf dem Raster). Die Ergebnisse von anschlussBei und
 *                                      leitungBei sind ohne Umbau solche Enden.
 *   vorschauLeitung(von, nach)         der Linienzug, den zieheLeitung mit denselben Enden legen würde, oder null; ändert
 *                                      nichts (auch im Lesemodus; für die Vorschau beim Ziehen einer Leitung)
 *   verschiebeAbschnitt(id, index, ziel, von)  verschiebt den Abschnitt `index` einer Leitung quer auf die Koordinate von
 *                                      `ziel` ([x, y]), auch einen Endabschnitt (siehe PlanLeitungen.verschiebeAbschnitt);
 *                                      Enden anderer Leitungen auf ihm gehen mit. Abgelehnt wird, was etwas anderes verbände
 *                                      oder trennte (die Netze bleiben immer dieselben), eine Leitung neu auf eine andere oder
 *                                      eine Schiene legte oder durch ein Bauteil führte. `stueck` ([Punkt, Punkt]) ist der
 *                                      Abschnitt der neuen Leitung, der an der Stelle des verschobenen liegt.
 *   kennzeichenFehler(bmk, typ, ausser)  Satz in der Sprache der Lernenden, warum das Kennzeichen unter dem Typ nicht geht
 *                                      (schon ein anderes Hauptsymbol), sonst null; `ausser` ist die Kennung des Bauteils, das es bekommen
 *                                      soll. Ändert nichts, auch im Lesemodus; der Editor prüft damit schon beim Tippen.
 *   Hauptsymbole, die sich ein Kennzeichen teilen dürfen: mehrere Hand- oder Sensorbetätigungen derselben Art
 *   (PlanBibliothek.HAND_UND_SENSOR; docs/adr/0017-ein-kennzeichen-ein-betriebsmittel.md). Eine geladene Schaltung mit
 *   einem Konflikt wird nicht abgelehnt; ihn meldet PlanSim.uebersetze.
 *
 * Abfragen (x, y und `toleranz` in Pixeln der Zeichenfläche, kein Raster nötig)
 *   anschlussBei(x, y, toleranz)       { bauteil, key, punkt } des nächsten Anschlusses oder null
 *   leitungBei(x, y, toleranz)         { leitung, punkt, abschnitt } der nächsten Leitung oder null; `punkt` ist der
 *                                      Rasterpunkt der Leitung beim Zeiger, `abschnitt` die Nummer des Abschnitts (für
 *                                      verschiebeAbschnitt, soweit er innen liegt)
 *   bauteilBei(x, y, toleranz)         Kennung des Bauteils (Körper oder Schiene) oder null; bei Gleichstand das später
 *                                      angelegte, Bauteile vor Schienen
 *   imRahmen(x1, y1, x2, y2)           { bauteile, leitungen }: Bauteile, deren Körper den Rahmen berührt (eine Schiene,
 *                                      wenn ihre Linie hindurchgeht), und Leitungen, die ganz darin liegen
 *   ausdehnung()                       { x1, y1, x2, y2 } um alles, oder null bei leerem Plan
 *
 * Körper der Bauteile: Für das Treffen mit dem Zeiger und für PlanLeitungen (Leitungen laufen nicht durch das Innere
 * eines Körpers) gibt es einen Körper je Bauteil, `PlanSymbole.begrenzung`: das Rechteck um das gezeichnete Symbol.
 * `new PlanModell(aufgabe, { koerper: fn })` ersetzt die Funktion `fn(bauteil) -> { x1, y1, x2, y2 } | null` (Tests
 * mit eigenen Körpern); liefert sie null, hat das Bauteil keinen. Schienen und freie Texte sind für Leitungen keine
 * Hindernisse.
 *
 * Format
 *   schaltung()          die Schaltung (docs: Architektur 1.1) als frische Kopie: Felder mit Vorgabewert (dreh 0, bmk '',
 *                        text '', leere anschluesse und lage, Versatz [0, 0]) fehlen; feste Reihenfolge der Felder (id,
 *                        typ, x, y, dreh, leiter, laenge, bmk, text, zeit, anschluesse in Reihenfolge der Bibliothek,
 *                        lage, dann unbekannte Felder in ihrer Reihenfolge) und Listen in Anlegereihenfolge
 *   lade(schaltung)      ersetzt den Inhalt, ein Rückgängig-Schritt; false im Lesemodus oder bei `ladeFehler`. Leitungen
 *                        mit `von` und `nach` statt `punkte` werden verlegt: von der Lage des Anschlusses (bei einer Schiene
 *                        oder Leitung vom nächsten Punkt darauf) zur Lage des anderen Endes, mit PlanLeitungen.verlege; danach
 *                        sind `von` und `nach` weg und die Netze (PlanSim.netze) dieselben. Ein Weg, der dafür einen fremden
 *                        Anschluss berühren müsste, gilt als Fehler der Schaltung.
 *   ladeFehler(schaltung)  die Sätze von PlanSim.lies als ein Text, null wenn die Schaltung gültig ist
 *   strukturSchluessel() Text, der sich genau ändert, wenn sich der Aufbau ändert, der Bewertung oder Anzeige betrifft:
 *                        die Netzliste (welche Anschlüsse und Schienen verbunden sind), je Bauteil Kennung, Typ,
 *                        Kennzeichen (ohne Leerraum und führendes „-“), Anschlussbezeichnungen, Zeit, Leiter einer
 *                        Schiene, das Innenleben und was an der Zuordnungsliste zählt (PlanSim.pruefformZuordnung, also
 *                        ohne Kommentare), und die Reihenfolge der Strompfadnummern von links nach rechts.
 *                        Nicht darin: Lage, Drehung, Verlauf und Länge von Leitungen und Schienen (soweit die Netze
 *                        gleich bleiben), freie Texte und Textbauteile, Versatz der Beschriftungen.
 *
 * Gesperrte Vorgabe: Hat die Aufgabe `vorgabe_gesperrt: true` (`new PlanModell(aufgabe)`), tragen die Bauteile und Leitungen
 * der Vorgabe in der Schaltung der Lernenden `fest: true`. Ein festes Teil lässt sich nicht verschieben, drehen, löschen,
 * umbeschriften, bei einer Schiene nicht verlängern und bei einer Leitung nicht im Abschnitt verschieben; die Bearbeitung
 * lehnt das mit `fehler` ab und ändert nichts. Leitungen dürfen an festen Anschlüssen, auf festen Schienen und festen Leitungen
 * enden, und der Versatz einer Beschriftung bleibt frei. Ein Bauteil, das eine feste Leitung aufschnitte, ist abgelehnt.
 * Ohne die Option liest das Modell `fest` nie (ein Entwurf der Lehrkraft ist immer frei).
 *   istFest(id)                        Ist das Bauteil oder die Leitung fest?
 *   festSatz(ids, tat)                 der Satz für Lernende, warum die festen unter `ids` nicht gehen (`tat`: 'verschieben',
 *                                      'drehen', 'löschen', 'verlängern' oder 'umbeschriften'); '' ohne feste Teile
 *   festBleibtSatz(ids, tat)           wie festSatz, dazu, dass die festen stehen bleiben (wenn die Handlung die übrigen trifft)
 *   vorgabeUnterschiede(schaltung)     Aufzählung dessen, was an den festen Teilen einer Schaltung fehlt oder anders ist (null: nichts);
 *                                      die Aufgabenprüfung fragt damit, ob die Musterlösung die Vorgabe enthält.
 *   vorgabeAbweichung(schaltung)       Satz, was an den festen Teilen einer Schaltung fehlt oder anders ist (Lage der
 *                                      Beschriftungen und freier Text zählen nicht), null wenn alles stimmt oder die Option fehlt
 *   pruefeVorgabe(schaltung)           { fehler } oder { schaltung }: die Schaltung mit `fest` genau an den Teilen der Vorgabe
 *                                      (für Datei und Zwischenablage; ein Stand, der die Vorgabe verändert, wird abgelehnt)
 *   PlanModell.KEIN_WEG                der Satz, wenn zwischen zwei Enden keine Leitung zu legen ist
 *   PlanModell.mitFestenTeilen(s)      Kopie der Schaltung, in der jedes Bauteil und jede Leitung `fest: true` trägt
 *   PlanModell.ohneFesteTeile(s)       Kopie der Schaltung ohne `fest` (für den Entwurf der Lehrkraft)
 *
 * Kennungen: Bauteile B1, B2 …, Leitungen V1, V2 …; ein Zähler je Art über den vorhandenen Kennungen, der im Rückgängig-
 * Verlauf mitläuft. Keine Uhr, kein Zufall, kein DOM.
 */
(function (global) {
  'use strict';

  const PlanBibliothek = global.PlanBibliothek;
  const PlanLeitungen = global.PlanLeitungen;
  const PlanBeschriftung = global.PlanBeschriftung;
  const EditorTeile = global.EditorTeile;
  if (!PlanBibliothek || !PlanLeitungen || !PlanBeschriftung || !EditorTeile || !EditorTeile.Verlauf) {
    throw new Error('PlanModell: PlanBibliothek, PlanLeitungen, PlanBeschriftung und EditorTeile.Verlauf müssen vorher geladen sein.');
  }
  const kennzeichenSchluessel = PlanBeschriftung.kennzeichenSchluessel;
  const { klon, klemme } = EditorTeile;
  const { istObjekt, hat } = PlanBibliothek;
  const { aufRaster: rund, kopie, gleich: gleichePunkte } = PlanLeitungen;

  const RASTER = PlanBibliothek.RASTER;
  const GRENZE = 100000;
  const STANDARD_LAENGE = 200;
  const STROMPFAD_ZEICHEN = 10;
  const KEIN_WEG = 'Zwischen diesen beiden Punkten ist kein Weg frei, der keinen Anschluss eines anderen Bauteils berührt und auf keiner fremden Leitung liegt. Zeichne die Leitung in zwei Teilen.';
  const BEKANNT_BAUTEIL = ['id', 'typ', 'x', 'y', 'dreh', 'leiter', 'laenge', 'bmk', 'text', 'zeit', 'anschluesse', 'lage'];
  const BEKANNT_LEITUNG = ['id', 'punkte', 'von', 'nach'];
  const BEKANNT_STROMPFAD = ['x', 'nr'];
  const KEIN_KOERPER = 'PlanModell: PlanSymbole (editor/symbole.js) und PlanSim (kern/plan-sim.js) müssen vorher geladen sein.';

  // ------------------------------------------------------------------
  // Hilfen
  // ------------------------------------------------------------------
  function begrenze(wert) {
    return klemme(wert, -GRENZE, GRENZE);
  }

  function aufRaster(wert) {
    return begrenze(rund(wert));
  }

  function vergleicheText(a, b) {
    return a < b ? -1 : a > b ? 1 : 0;
  }

  function hatLinienzug(leitung) {
    return Array.isArray(leitung.punkte) && leitung.punkte.length >= 2;
  }

  function punktSchluessel(p) {
    return p[0] + ',' + p[1];
  }

  function normalisiereBauteil(b) {
    const n = klon(b);
    if (n.dreh === undefined) n.dreh = 0;
    if (n.bmk === undefined) n.bmk = '';
    if (n.anschluesse === undefined) n.anschluesse = {};
    if (n.lage === undefined) n.lage = {};
    if (hatInnenleben(n.typ)) n.dreh = 0;
    return n;
  }

  /** Der Name des Bauteils für Meldungen: „Schließer S1“. */
  function bauteilTitel(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    const name = e ? e.name : b.typ;
    return typeof b.bmk === 'string' && b.bmk !== '' ? name + ' ' + b.bmk : name;
  }

  function istSchiene(b) {
    return b.typ === 'schiene';
  }

  /** Kopie der Schaltung, in der `fest` genau bei den Bauteilen und Leitungen mit den Kennungen steht (null: bei allen). */
  function markiereFest(schaltung, bauteilIds, leitungIds) {
    const aus = klon(schaltung);
    const setze = (liste, ids) => (Array.isArray(liste) ? liste : []).forEach((x) => {
      if (ids === null || ids.indexOf(x.id) >= 0) x.fest = true;
      else delete x.fest;
    });
    setze(aus.bauteile, bauteilIds);
    setze(aus.leitungen, leitungIds);
    return aus;
  }

  /** Das Bauteil ohne Beschriftungsversatz, freien Text und Sperre: das, was an einem festen Teil gleich bleiben muss. */
  function festeGestalt(b) {
    const o = ausgabeBauteil(b);
    delete o.lage;
    delete o.text;
    delete o.fest;
    // Programm und Zuordnungsliste sind die Lösung der Lernenden, auch in einer LOGO! der Vorgabe: Fest sind nur Lage und
    // Beschriftung, und von der Liste die Zeilen der Vorgabe (vorgabeUnterschiede).
    if (hatInnenleben(o.typ)) {
      delete o.inneres;
      delete o.zuordnung;
    }
    return JSON.stringify(o);
  }

  const ZEILENFELDER = ['bmk', 'verhalten', 'kommentar'];

  /** Die Zeilen einer Zuordnungsliste, wie sie gespeichert werden (siehe setzeZuordnung). */
  function saubereZuordnung(zeilen) {
    const anzahl = new Map();
    zeilen.forEach((z) => anzahl.set(z.adresse, (anzahl.get(z.adresse) || 0) + 1));
    return zeilen.map((z) => {
      const o = klon(z);
      ZEILENFELDER.forEach((f) => { if (o[f] === '' || o[f] === undefined) delete o[f]; });
      return o;
    }).filter((o) => anzahl.get(o.adresse) > 1 || ZEILENFELDER.some((f) => hat(o, f)));
  }

  /** Die Felder, die eine Zeile der Vorgabe ausfüllt. */
  const ausgefuellt = (z) => ZEILENFELDER.filter((f) => z[f]);

  /**
   * Ordnet jeder Zeile aus `soll` eine eigene aus `ist` zu, die an derselben Adresse hat, was sie ausfüllt; ihre leeren Felder
   * sind frei. Gibt je Zeile aus `ist` die Stelle in `soll` zurück, -1 ohne. Eine schon vergebene Zeile wird umgeordnet, wenn
   * ihre bisherige eine andere findet: Sonst nähme eine Zeile mit wenig Angaben einer genaueren die einzige passende weg.
   */
  function ordneZeilen(soll, ist) {
    const vergeben = ist.map(() => -1);
    const passt = (s, z) => z.adresse === s.adresse && ausgefuellt(s).every((f) => z[f] === s[f]);
    const finde = (i, besucht) => ist.some((z, j) => {
      if (besucht.has(j) || !passt(soll[i], z)) return false;
      besucht.add(j);
      if (vergeben[j] >= 0 && !finde(vergeben[j], besucht)) return false;
      vergeben[j] = i;
      return true;
    });
    soll.forEach((z, i) => finde(i, new Set()));
    return vergeben;
  }

  /** Wie viele Zeilen aus `soll` in `ist` fehlen. */
  function fehlendeZeilen(soll, ist) {
    return soll.length - ordneZeilen(soll, ist || []).filter((i) => i >= 0).length;
  }

  /** Die Zeilen der Liste eines Bauteils der Vorgabe, die etwas vorgeben. */
  function vorgabeZeilen(b) {
    return (b.zuordnung || []).filter((z) => ausgefuellt(z).length > 0);
  }

  function istText(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    return !!e && e.rolle === 'text';
  }

  /** Ein Bauteil mit Innenleben (die LOGO!): Es dreht nicht, und im Plan gibt es höchstens eines je Typ. */
  function hatInnenleben(typ) {
    const e = PlanBibliothek.eintrag(typ);
    return !!e && e.rolle === 'inneres';
  }

  function nichtDrehbar(typ) {
    return 'Die ' + PlanBibliothek.eintrag(typ).name + ' lässt sich nicht drehen.';
  }

  // ------------------------------------------------------------------
  // Körper
  // ------------------------------------------------------------------
  function abstandZumRechteck(x, y, k) {
    const dx = Math.max(k.x1 - x, 0, x - k.x2);
    const dy = Math.max(k.y1 - y, 0, y - k.y2);
    return Math.sqrt(dx * dx + dy * dy);
  }

  function abstandZurStrecke(x, y, a, b) {
    const qx = Math.max(Math.min(a[0], b[0]), Math.min(Math.max(a[0], b[0]), x));
    const qy = Math.max(Math.min(a[1], b[1]), Math.min(Math.max(a[1], b[1]), y));
    return Math.sqrt((qx - x) * (qx - x) + (qy - y) * (qy - y));
  }

  function abstandZumLinienzug(x, y, punkte) {
    let bester = Infinity;
    let abschnitt = -1;
    for (let i = 1; i < punkte.length; i++) {
      const d = abstandZurStrecke(x, y, punkte[i - 1], punkte[i]);
      if (d < bester) {
        bester = d;
        abschnitt = i - 1;
      }
    }
    return { abstand: bester, abschnitt: abschnitt };
  }

  function ueberlappenRechtecke(a, b) {
    return a.x1 <= b.x2 && b.x1 <= a.x2 && a.y1 <= b.y2 && b.y1 <= a.y2;
  }

  // ------------------------------------------------------------------
  // Ausgabe der Schaltung
  // ------------------------------------------------------------------
  function geordneteSchluessel(objekt, zuerst) {
    const aus = zuerst.filter((k) => hat(objekt, k));
    Object.keys(objekt).forEach((k) => {
      if (aus.indexOf(k) < 0) aus.push(k);
    });
    return aus;
  }

  function ausgabeBauteil(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    const schluessel = e ? e.anschluesse.map((a) => a.key) : [];
    const o = { id: b.id, typ: b.typ, x: b.x, y: b.y };
    if (b.dreh) o.dreh = b.dreh;
    if (b.leiter !== undefined) o.leiter = b.leiter;
    if (b.laenge !== undefined) o.laenge = b.laenge;
    if (typeof b.bmk === 'string' && b.bmk !== '') o.bmk = b.bmk;
    if (b.text !== undefined && b.text !== '') o.text = b.text;
    if (b.zeit !== undefined) o.zeit = b.zeit;
    const anschluesse = {};
    let anzahl = 0;
    geordneteSchluessel(b.anschluesse || {}, schluessel).forEach((k) => {
      if (b.anschluesse[k] !== '') {
        anschluesse[k] = b.anschluesse[k];
        anzahl++;
      }
    });
    if (anzahl > 0) o.anschluesse = anschluesse;
    const lage = {};
    let versetzt = 0;
    geordneteSchluessel(b.lage || {}, ['bmk', 'text'].concat(schluessel)).forEach((k) => {
      const v = b.lage[k];
      if (Array.isArray(v) && v.length === 2 && v[0] === 0 && v[1] === 0) return;
      lage[k] = klon(v);
      versetzt++;
    });
    if (versetzt > 0) o.lage = lage;
    Object.keys(b).forEach((k) => {
      if (BEKANNT_BAUTEIL.indexOf(k) < 0) o[k] = klon(b[k]);
    });
    return o;
  }

  function ausgabeMit(roh, bekannt) {
    const o = {};
    bekannt.forEach((k) => {
      if (hat(roh, k)) o[k] = klon(roh[k]);
    });
    Object.keys(roh).forEach((k) => {
      if (bekannt.indexOf(k) < 0) o[k] = klon(roh[k]);
    });
    return o;
  }

  // ------------------------------------------------------------------
  // Das Modell
  // ------------------------------------------------------------------
  class PlanModell {
    constructor(aufgabe, optionen) {
      const o = optionen || {};
      this.aufgabe = aufgabe;
      this.vorgabeGesperrt = !!aufgabe && aufgabe.vorgabe_gesperrt === true;
      if (!global.PlanSymbole || !global.PlanSim) throw new Error(KEIN_KOERPER);
      this._koerperFunktion = typeof o.koerper === 'function' ? o.koerper : global.PlanSymbole.begrenzung;
      this.bauteile = [];
      this.leitungen = [];
      this.strompfade = [];
      this.zaehlerB = 0;
      this.zaehlerV = 0;
      this.verlauf = new EditorTeile.Verlauf(
        () => this.momentaufnahme(),
        (text) => this.stelleWieder(text),
      );
      this.nurLesen = false;
      this._tiefe = 0;
    }

    /** Sperrt das Modell für immer gegen Änderungen; Abfragen und Simulation gehen weiter. */
    sperre() {
      this.nurLesen = true;
    }

    // ---------------- Verlauf ----------------
    momentaufnahme() {
      return JSON.stringify({ b: this.bauteile, l: this.leitungen, s: this.strompfade, z: [this.zaehlerB, this.zaehlerV] });
    }

    stelleWieder(text) {
      const d = JSON.parse(text);
      this.bauteile = d.b;
      this.leitungen = d.l;
      this.strompfade = d.s;
      this.zaehlerB = d.z[0];
      this.zaehlerV = d.z[1];
    }

    merke() {
      return this.verlauf.merke();
    }

    verbuche(vorher) {
      return this.verlauf.verbuche(vorher);
    }

    /** Führt `aenderung` als einen Rückgängig-Schritt aus; ruft sie weitere Bearbeitungen auf, gehören diese zu ihrem Schritt. */
    buche(aenderung) {
      if (this._tiefe > 0) return aenderung();
      this._tiefe++;
      try {
        return this.verlauf.buche(aenderung);
      } finally {
        this._tiefe--;
      }
    }

    vergissVerlauf() {
      this.verlauf.vergiss();
    }

    kannRueckgaengig() {
      return this.verlauf.kannRueckgaengig();
    }

    kannWiederholen() {
      return this.verlauf.kannWiederholen();
    }

    rueckgaengig() {
      return !this.nurLesen && this.verlauf.rueckgaengig();
    }

    wiederholen() {
      return !this.nurLesen && this.verlauf.wiederholen();
    }

    /** Führt eine Bearbeitung aus: mit `von` (Text von merke) vom Anfangszustand aus ohne Eintrag, sonst als ein Schritt. */
    _bearbeite(von, aenderung) {
      if (typeof von === 'string') {
        this.stelleWieder(von);
        return aenderung();
      }
      return this.buche(aenderung);
    }

    // ---------------- Kennungen und Suche ----------------
    _bauteil(id) {
      return this.bauteile.find((b) => b.id === id) || null;
    }

    _leitung(id) {
      return this.leitungen.find((l) => l.id === id) || null;
    }

    _kennungVergeben(id) {
      return this._bauteil(id) !== null || this._leitung(id) !== null;
    }

    _neueId(art) {
      for (;;) {
        const id = art === 'B' ? 'B' + ++this.zaehlerB : 'V' + ++this.zaehlerV;
        if (!this._kennungVergeben(id)) return id;
      }
    }

    /** Die Kennungen aus `ids`, die ein Bauteil bezeichnen, in der Reihenfolge der Bauteile. */
    _bauteilKennungen(ids) {
      const liste = typeof ids === 'string' ? [ids] : Array.isArray(ids) ? ids : [];
      return this.bauteile.filter((b) => liste.indexOf(b.id) >= 0).map((b) => b.id);
    }

    // ---------------- Körper ----------------
    _koerper(b) {
      return this._koerperFunktion(b);
    }

    /** Der Körper des Bauteils als Hindernis (für Leitungen und gegenseitiges Überdecken); null bei Text, Quelle und Schiene. */
    _hindernis(b) {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || e.rolle === 'text' || e.rolle === 'quelle') return null;
      return this._koerper(b);
    }

    /** Die Körper, die Leitungen nicht durchqueren dürfen. */
    _hindernisse() {
      return this._hindernisseVon(this.bauteile);
    }

    _hindernisseVon(bauteile) {
      return bauteile.map((b) => this._hindernis(b)).filter((k) => k !== null);
    }

    /** Die Lagen aller Anschlüsse als [x, y] mit dem Bauteil dazu: [{ punkt, bauteil }]. */
    _anschlussPunkte(bauteile) {
      const aus = [];
      bauteile.forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        if (!e || e.anschluesse.length === 0) return;
        PlanBibliothek.anschlussLagen(b).forEach((a) => aus.push({ punkt: [a.x, a.y], bauteil: b }));
      });
      return aus;
    }

    /** Die Leitungen der Bauteile `bauteile` und `leitungen` als Linienzüge, die einer neuen Leitung im Weg sind: Leitungen und Schienen. */
    _fremdeLinien(bauteile, leitungen) {
      const aus = leitungen.filter(hatLinienzug).map((l) => l.punkte);
      bauteile.forEach((b) => {
        if (!istSchiene(b)) return;
        const li = PlanBibliothek.schienenLinie(b);
        aus.push([ [li.x1, li.y1], [li.x2, li.y2] ]);
      });
      return aus;
    }

    /** Der Satz, wenn die Körper der Bauteile `ids` mit ihrem Inneren auf dem Körper eines anderen Bauteils liegen, sonst null. */
    _ueberdeckung(ids) {
      for (let i = 0; i < ids.length; i++) {
        const b = this._bauteil(ids[i]);
        const k = b ? this._hindernis(b) : null;
        if (!k) continue;
        const andere = this.bauteile.find((o) => {
          if (ids.indexOf(o.id) >= 0) return false;
          const q = this._hindernis(o);
          return q !== null && k.x1 < q.x2 && q.x1 < k.x2 && k.y1 < q.y2 && q.y1 < k.y2;
        });
        if (andere) return 'Das Bauteil läge auf „' + bauteilTitel(andere) + '“. Lege es an eine freie Stelle.';
      }
      return null;
    }

    // ---------------- Gesperrte Vorgabe ----------------
    istFest(id) {
      if (!this.vorgabeGesperrt) return false;
      const x = this._bauteil(id) || this._leitung(id);
      return !!x && x.fest === true;
    }

    _festeLeitung(l) {
      return this.vorgabeGesperrt && l.fest === true;
    }

    festSatz(ids, tat) {
      const liste = typeof ids === 'string' ? [ids] : Array.isArray(ids) ? ids : [];
      const fest = liste.filter((id) => this.istFest(id));
      if (fest.length === 0) return '';
      const b = this._bauteil(fest[0]);
      const erster = b ? '„' + bauteilTitel(b) + '“' : 'Die Leitung';
      const rest = fest.length - 1;
      if (rest === 0) return erster + ' gehört zur gesperrten Vorgabe und lässt sich nicht ' + tat + '.';
      return (b ? erster : 'Eine Leitung') + ' und ' + rest + ' weitere Teile gehören zur gesperrten Vorgabe und lassen sich nicht ' + tat + '.';
    }

    festBleibtSatz(ids, tat) {
      const satz = this.festSatz(ids, tat);
      if (satz === '') return '';
      const mehrere = (typeof ids === 'string' ? [ids] : ids).filter((id) => this.istFest(id)).length > 1;
      return satz + (mehrere ? ' Sie bleiben stehen.' : ' Es bleibt stehen.');
    }

    /** Die Bauteile und Leitungen der Vorgabe so, wie das Modell sie hält (Leitungen verlegt); null ohne Option oder Vorgabe. */
    _vorgabe() {
      const v = this.aufgabe.ausgangsstellung;
      if (!this.vorgabeGesperrt || !istObjekt(v) || this.ladeFehler(v) !== null) return null;
      return this._leseSchaltung(v);
    }

    /** Was an den festen Teilen von `schaltung` fehlt oder anders ist, als Aufzählung („„Spule Q1“ fehlt, …“); null, wenn nichts. */
    vorgabeUnterschiede(schaltung) {
      const soll = this._vorgabe();
      if (soll === null || this.ladeFehler(schaltung) !== null) return null;
      const ist = this._leseSchaltung(schaltung);
      const probleme = [];
      let leitungen = 0;
      soll.bauteile.forEach((b) => {
        const c = ist.bauteile.find((x) => x.id === b.id);
        if (!c) probleme.push('„' + bauteilTitel(b) + '“ fehlt');
        else {
          if (festeGestalt(c) !== festeGestalt(b)) probleme.push('„' + bauteilTitel(b) + '“ ist anders');
          if (hatInnenleben(b.typ) && fehlendeZeilen(vorgabeZeilen(b), c.zuordnung) > 0) {
            probleme.push('die Zuordnungsliste von ' + (kennzeichenSchluessel(b.bmk) || 'der ' + PlanBibliothek.eintrag(b.typ).name) + ' ist anders');
          }
        }
      });
      soll.leitungen.forEach((l) => {
        const c = ist.leitungen.find((x) => x.id === l.id);
        if (!c || JSON.stringify(c.punkte) !== JSON.stringify(l.punkte)) leitungen++;
      });
      const genannt = probleme.slice(0, 3);
      if (probleme.length > 3) genannt.push(probleme.length - 3 + ' weitere Bauteile');
      if (leitungen > 0) genannt.push(leitungen === 1 ? 'eine Leitung fehlt oder verläuft anders' : leitungen + ' Leitungen fehlen oder verlaufen anders');
      return genannt.length === 0 ? null : genannt.join(', ');
    }

    vorgabeAbweichung(schaltung) {
      const unterschiede = this.vorgabeUnterschiede(schaltung);
      return unterschiede === null ? null : 'Die gesperrte Vorgabe der Aufgabe ist darin verändert: ' + unterschiede + '.';
    }

    pruefeVorgabe(schaltung) {
      const soll = this._vorgabe();
      if (soll === null) return { schaltung: schaltung };
      const fehler = this.vorgabeAbweichung(schaltung);
      if (fehler) return { fehler: fehler };
      return { schaltung: markiereFest(schaltung, soll.bauteile.map((b) => b.id), soll.leitungen.map((l) => l.id)) };
    }

    /** Der Satz, wenn eines der Bauteile `ids` mit zwei Anschlüssen auf einer festen Leitung läge (sie würde aufgeschnitten), sonst null. */
    _schnittMitFesterLeitung(ids) {
      if (!this.vorgabeGesperrt) return null;
      const schneidet = ids.some((id) => {
        const b = this._bauteil(id);
        const e = b ? PlanBibliothek.eintrag(b.typ) : null;
        if (!e || e.rolle === 'quelle' || e.anschluesse.length === 0) return false;
        const lagen = PlanBibliothek.anschlussLagen(b).map((a) => [a.x, a.y]);
        return this.leitungen.some((l) => this._festeLeitung(l) && hatLinienzug(l) && PlanLeitungen.schneideLeitung(l.punkte, lagen) !== null);
      });
      return schneidet ? 'Das Bauteil läge auf einer Leitung der gesperrten Vorgabe und würde sie aufschneiden. Lege es an eine freie Stelle.' : null;
    }

    // ---------------- Kennzeichen ----------------
    kennzeichenFehler(bmk, typ, ausser) {
      const schluessel = kennzeichenSchluessel(bmk);
      const e = PlanBibliothek.eintrag(typ);
      if (schluessel === '' || !e || !e.antrieb) return null;
      for (let i = 0; i < this.bauteile.length; i++) {
        const o = this.bauteile[i];
        if (o.id === ausser || kennzeichenSchluessel(o.bmk) !== schluessel) continue;
        const f = PlanBibliothek.eintrag(o.typ);
        if (!f || !f.antrieb) continue;
        if (f.antrieb === e.antrieb && PlanBibliothek.HAND_UND_SENSOR.indexOf(e.antrieb) >= 0) continue;
        const vorschlag = PlanBeschriftung.vorschlagKennzeichen(this.bauteile, typ);
        return (
          schluessel + ' ist schon vergeben (' + f.name + '). „' + e.name + '“ braucht ein eigenes Kennzeichen' +
          (vorschlag !== '' ? ', zum Beispiel ' + vorschlag : '') + '.'
        );
      }
      return null;
    }

    // ---------------- Felder ----------------
    /** Setzt `felder` auf das Bauteil `b` (eine Kopie); gibt den Satz zurück, warum es nicht geht, sonst null. */
    _wendeFelderAn(b, felder) {
      const e = PlanBibliothek.eintrag(b.typ);
      const f = felder || {};
      if (f.bmk !== undefined) {
        if (typeof f.bmk !== 'string') return 'Das Kennzeichen muss ein Text sein.';
        b.bmk = f.bmk;
      }
      if (f.text !== undefined) {
        if (typeof f.text !== 'string') return 'Der Text muss ein Text sein.';
        if (f.text.length > PlanBibliothek.TEXT_ZEICHEN) return 'Der Text darf höchstens ' + PlanBibliothek.TEXT_ZEICHEN + ' Zeichen lang sein.';
        if (f.text === '') delete b.text;
        else b.text = f.text;
      }
      if (f.zeit !== undefined) {
        if (f.zeit === null) delete b.zeit;
        else {
          if (!e || e.rolle !== 'spule' || e.verzoegerung === null) return 'Eine Zeit gibt es nur bei einer verzögerten Spule.';
          if (typeof f.zeit !== 'number' || !isFinite(f.zeit) || f.zeit <= 0) return 'Die Zeit muss eine Zahl größer als 0 sein.';
          b.zeit = f.zeit;
        }
      }
      if (f.anschluesse !== undefined) {
        if (!istObjekt(f.anschluesse)) return 'Die Anschlussbezeichnungen müssen als Anschluss und Bezeichnung angegeben werden.';
        const schluessel = Object.keys(f.anschluesse);
        for (let i = 0; i < schluessel.length; i++) {
          const k = schluessel[i];
          const wert = f.anschluesse[k];
          if (!e || !e.anschluesse.some((a) => a.key === k)) return 'Dieses Bauteil hat keinen Anschluss „' + k + '“.';
          if (typeof wert !== 'string') return 'Jede Anschlussbezeichnung muss ein Text sein.';
          if (wert === '') delete b.anschluesse[k];
          else b.anschluesse[k] = wert;
        }
      }
      if (f.leiter !== undefined || f.laenge !== undefined) {
        if (!e || e.typ !== 'schiene') return 'Leiter und Länge gibt es nur bei einer Schiene.';
        if (f.leiter !== undefined) {
          if (PlanBibliothek.LEITER.indexOf(f.leiter) < 0) return 'Der Leiter muss L1, L2, L3, N oder PE sein.';
          b.leiter = f.leiter;
        }
        if (f.laenge !== undefined) {
          if (typeof f.laenge !== 'number' || !isFinite(f.laenge) || f.laenge <= 0) return 'Die Länge muss eine Zahl größer als 0 sein.';
          b.laenge = Math.max(RASTER, Math.min(GRENZE - Math.max(b.x, 0), rund(f.laenge)));
        }
      }
      return null;
    }

    // ---------------- Bearbeiten ----------------
    neuesBauteil(typ, x, y, felder) {
      const e = PlanBibliothek.eintrag(typ);
      if (!e) return { ok: false, fehler: 'Den Bauteiltyp „' + typ + '“ gibt es nicht.' };
      if (typeof x !== 'number' || typeof y !== 'number' || !isFinite(x) || !isFinite(y)) return { ok: false };
      const f = felder || {};
      const b = { id: '', typ: typ, x: aufRaster(x), y: aufRaster(y), dreh: 0, bmk: '', anschluesse: {}, lage: {} };
      if (e.typ === 'schiene') {
        b.leiter = 'L1';
        b.laenge = STANDARD_LAENGE;
      }
      if (f.dreh !== undefined) {
        if (PlanBibliothek.DREHUNGEN.indexOf(f.dreh) < 0) return { ok: false, fehler: 'Die Drehung muss 0, 90, 180 oder 270 Grad betragen.' };
        if (f.dreh !== 0 && (e.typ === 'schiene' || e.rolle === 'text')) {
          return { ok: false, fehler: 'Dieses Bauteil lässt sich nicht drehen.' };
        }
        if (f.dreh !== 0 && hatInnenleben(typ)) return { ok: false, fehler: nichtDrehbar(typ) };
        b.dreh = f.dreh;
      }
      const fehler = this._wendeFelderAn(b, f);
      if (fehler) return { ok: false, fehler: fehler };
      if (e.typ === 'schiene') b.x = Math.min(b.x, GRENZE - b.laenge);
      return { ok: true, bauteil: b };
    }

    platzFehler(b) {
      if (hatInnenleben(b.typ) && this.bauteile.some((o) => o.typ === b.typ)) {
        const art = global.PlanSim.artName(PlanBibliothek.eintrag(b.typ).antrieb);
        return 'Im Plan ist schon ' + art + '. Mehr als eine geht nicht.';
      }
      const konflikt = this.kennzeichenFehler(b.bmk, b.typ, null);
      if (konflikt) return konflikt;
      // Für die Rechnung steht es kurz in der Liste; ohne Kennung ist es das einzige mit ''.
      this.bauteile.push(b);
      try {
        return this._ueberdeckung([b.id]) || this._schnittMitFesterLeitung([b.id]);
      } finally {
        this.bauteile.pop();
      }
    }

    legeAn(typ, x, y, felder) {
      if (this.nurLesen) return { ok: false };
      const neu = this.neuesBauteil(typ, x, y, felder);
      if (!neu.ok) return neu;
      const b = neu.bauteil;
      const problem = this.platzFehler(b);
      if (problem) return { ok: false, fehler: problem };
      return this.buche(() => {
        b.id = this._neueId('B');
        this.bauteile.push(b);
        this._schneide([b.id]);
        return { ok: true, id: b.id };
      });
    }

    verschiebe(ids, dx, dy, von) {
      if (this.nurLesen) return { ok: false };
      if (typeof dx !== 'number' || typeof dy !== 'number' || !isFinite(dx) || !isFinite(dy)) return { ok: false };
      const ziehen = typeof von === 'string';
      const gesperrt = this.festSatz(this._bauteilKennungen(ids), 'verschieben');
      if (gesperrt !== '') return { ok: false, fehler: gesperrt };
      return this._bearbeite(von, () => {
        const kennungen = this._bauteilKennungen(ids);
        if (kennungen.length === 0) return { ok: false };
        const ausgang = this.momentaufnahme();
        const r = this._verschiebeUm(kennungen, rund(dx), rund(dy));
        if (!r.geaendert) return { ok: false };
        const problem = this._lageProblem(kennungen, r.beruehrt);
        if (problem && ziehen) return { ok: true, ungueltig: problem };
        if (problem) {
          this.stelleWieder(ausgang);
          return { ok: false, fehler: problem };
        }
        if (!ziehen) this._schneide(kennungen);
        return { ok: true };
      });
    }

    legeAb(ids) {
      if (this.nurLesen) return { ok: false };
      return { ok: this._schneide(this._bauteilKennungen(ids)) };
    }

    drehe(ids, grad) {
      if (this.nurLesen) return { ok: false };
      const winkel = grad === undefined ? 90 : grad;
      if (winkel !== 90 && winkel !== 180 && winkel !== 270) return { ok: false };
      return this._bearbeite(null, () => {
        const drehbar = this._bauteilKennungen(ids).filter((id) => {
          const b = this._bauteil(id);
          const e = PlanBibliothek.eintrag(b.typ);
          return e && e.rolle !== 'quelle' && e.anschluesse.length > 0;
        });
        const kennungen = drehbar.filter((id) => !hatInnenleben(this._bauteil(id).typ));
        if (kennungen.length === 0) {
          return drehbar.length === 0 ? { ok: false } : { ok: false, fehler: nichtDrehbar(this._bauteil(drehbar[0]).typ) };
        }
        const gesperrt = this.festSatz(kennungen, 'drehen');
        if (gesperrt !== '') return { ok: false, fehler: gesperrt };
        const ausgang = this.momentaufnahme();
        const anschluesse = [];
        const neueDrehung = {};
        let ausserhalb = false;
        kennungen.forEach((id) => {
          const b = this._bauteil(id);
          const alt = PlanBibliothek.anschlussLagen(b);
          const dreh = (b.dreh + winkel) % 360;
          const neu = PlanBibliothek.anschlussLagen(Object.assign({}, b, { dreh: dreh }));
          neueDrehung[id] = dreh;
          alt.forEach((a, i) => {
            if (Math.abs(neu[i].x) > GRENZE || Math.abs(neu[i].y) > GRENZE) ausserhalb = true;
            anschluesse.push({ alt: [a.x, a.y], neu: [neu[i].x, neu[i].y] });
          });
        });
        if (ausserhalb) return { ok: false, fehler: 'Das Bauteil läge nach dem Drehen außerhalb der Zeichenfläche.' };
        kennungen.forEach((id) => {
          this._bauteil(id).dreh = neueDrehung[id];
        });
        const beruehrt = this._legeNeu({ anschluesse: anschluesse, schienen: [] }, new Map());
        const problem = this._lageProblem(kennungen, beruehrt);
        if (problem) {
          this.stelleWieder(ausgang);
          return { ok: false, fehler: problem };
        }
        this._schneide(kennungen);
        return { ok: true };
      });
    }

    loesche(ids) {
      if (this.nurLesen) return { ok: false };
      const liste = typeof ids === 'string' ? [ids] : Array.isArray(ids) ? ids : [];
      const gesperrt = this.festSatz(liste, 'löschen');
      if (gesperrt !== '') return { ok: false, fehler: gesperrt };
      return this._bearbeite(null, () => {
        const bauteilWeg = this.bauteile.filter((b) => liste.indexOf(b.id) >= 0);
        const leitungWeg = this.leitungen.filter((l) => liste.indexOf(l.id) >= 0);
        if (bauteilWeg.length === 0 && leitungWeg.length === 0) return { ok: false };
        const anschlussPunkte = {};
        bauteilWeg.forEach((b) => {
          const e = PlanBibliothek.eintrag(b.typ);
          if (!e || e.anschluesse.length === 0) return;
          PlanBibliothek.anschlussLagen(b).forEach((a) => {
            anschlussPunkte[punktSchluessel([a.x, a.y])] = true;
          });
        });
        // Eine feste Leitung bleibt auch dann, wenn ein Bauteil an ihrem Ende gelöscht wird.
        const amBauteil = (l) =>
          hatLinienzug(l) &&
          !this._festeLeitung(l) &&
          (anschlussPunkte[punktSchluessel(l.punkte[0])] === true ||
            anschlussPunkte[punktSchluessel(l.punkte[l.punkte.length - 1])] === true);
        this.leitungen = this.leitungen.filter((l) => liste.indexOf(l.id) < 0 && !amBauteil(l));
        this.bauteile = this.bauteile.filter((b) => liste.indexOf(b.id) < 0);
        return { ok: true };
      });
    }

    beschrifte(id, felder) {
      if (this.nurLesen) return { ok: false };
      if (!istObjekt(felder)) return { ok: false };
      const vorhanden = this._bauteil(id);
      if (!vorhanden) return { ok: false };
      if (this.istFest(id)) return { ok: false, fehler: this.festSatz([id], 'umbeschriften') };
      const b = klon(vorhanden);
      const fehler = this._wendeFelderAn(b, felder);
      if (fehler) return { ok: false, fehler: fehler };
      if (b.bmk !== vorhanden.bmk) {
        const konflikt = this.kennzeichenFehler(b.bmk, b.typ, id);
        if (konflikt) return { ok: false, fehler: konflikt };
      }
      if (JSON.stringify(b) === JSON.stringify(vorhanden)) return { ok: false };
      return this._bearbeite(null, () => {
        this.bauteile[this.bauteile.indexOf(this._bauteil(id))] = b;
        return { ok: true };
      });
    }

    setzeInneres(id, daten, von) {
      if (this.nurLesen) return { ok: false };
      const b = this._bauteil(id);
      if (!b || !hatInnenleben(b.typ)) return { ok: false };
      const neu = daten === undefined || daten === null ? undefined : klon(daten);
      if (JSON.stringify(neu) === JSON.stringify(b.inneres)) return { ok: false };
      return this._bearbeite(von, () => {
        const ziel = this._bauteil(id);
        if (neu === undefined) delete ziel.inneres;
        else ziel.inneres = neu;
        return { ok: true };
      });
    }

    festeZuordnung(id) {
      if (!this.istFest(id)) return [];
      const soll = this._vorgabe();
      const b = soll && soll.bauteile.find((x) => x.id === id);
      return b ? klon(vorgabeZeilen(b)) : [];
    }

    festeZeilenfelder(id) {
      const b = this._bauteil(id);
      const vorgabe = this.festeZuordnung(id);
      return ordneZeilen(vorgabe, (b && b.zuordnung) || []).map((i) => (i < 0 ? [] : ausgefuellt(vorgabe[i])));
    }

    setzeZuordnung(id, zeilen, von) {
      if (this.nurLesen) return { ok: false };
      const b = this._bauteil(id);
      const e = b ? PlanBibliothek.eintrag(b.typ) : null;
      if (!e || !e.adressen || !Array.isArray(zeilen)) return { ok: false };
      const neu = saubereZuordnung(zeilen);
      if (global.PlanSim.pruefformZuordnung({ typ: b.typ, zuordnung: neu })[0] === 'ungueltig') {
        return { ok: false, fehler: 'So lässt sich die Zuordnungsliste nicht speichern: Sie hat höchstens 64 Zeilen, ein Kommentar höchstens ' + PlanBibliothek.TEXT_ZEICHEN + ' Zeichen.' };
      }
      const alt = b.zuordnung || [];
      if (JSON.stringify(neu) === JSON.stringify(alt)) return { ok: false };
      // Ein Stand mit einer früheren Vorgabe hat manche Zeile nicht; verlangt wird nur, keine zu verlieren.
      const vorhanden = this.festeZuordnung(id);
      if (fehlendeZeilen(vorhanden, neu) > fehlendeZeilen(vorhanden, alt)) {
        return { ok: false, fehler: 'Das ist von der Aufgabe vorgegeben und lässt sich nicht ändern oder löschen.' };
      }
      return this._bearbeite(von, () => {
        const ziel = this._bauteil(id);
        if (neu.length === 0) delete ziel.zuordnung;
        else ziel.zuordnung = neu;
        return { ok: true };
      });
    }

    verschiebeMarke(id, name, versatz, von) {
      if (this.nurLesen) return { ok: false };
      return this._bearbeite(von, () => {
        const b = this._bauteil(id);
        if (!b || typeof name !== 'string') return { ok: false };
        const e = PlanBibliothek.eintrag(b.typ);
        const bekannt = name === 'bmk' || name === 'text' || e.anschluesse.some((a) => a.key === name);
        if (!bekannt) return { ok: false };
        const lage = b.lage || {};
        let neu = null;
        if (Array.isArray(versatz) && versatz.length === 2 && isFinite(versatz[0]) && isFinite(versatz[1])) {
          neu = [Math.round(versatz[0]), Math.round(versatz[1])];
          if (neu[0] === 0 && neu[1] === 0) neu = null;
        }
        const alt = hat(lage, name) ? lage[name] : null;
        if (neu === null && alt === null) return { ok: false };
        if (neu !== null && alt !== null && alt[0] === neu[0] && alt[1] === neu[1]) return { ok: false };
        if (neu === null) delete lage[name];
        else lage[name] = neu;
        b.lage = lage;
        return { ok: true };
      });
    }

    zieheLeitung(von, nach) {
      if (this.nurLesen) return { ok: false };
      const a = this._ende(von);
      if (a.fehler) return { ok: false, fehler: a.fehler };
      const z = this._ende(nach);
      if (z.fehler) return { ok: false, fehler: z.fehler };
      if (gleichePunkte(a.punkt, z.punkt)) return { ok: false };
      return this._bearbeite(null, () => {
        const weg = this._weg(a.punkt, z.punkt);
        if (weg === null) return { ok: false, fehler: KEIN_WEG };
        const id = this._neueId('V');
        this.leitungen.push({ id: id, punkte: weg });
        return { ok: true, id: id };
      });
    }

    /** Der Linienzug, den zieheLeitung(von, nach) legen würde, ohne etwas zu ändern; null, wenn es keinen gäbe. */
    vorschauLeitung(von, nach) {
      const a = this._ende(von);
      const z = this._ende(nach);
      if (a.fehler || z.fehler || gleichePunkte(a.punkt, z.punkt)) return null;
      return this._weg(a.punkt, z.punkt);
    }

    _weg(von, nach) {
      return this._wegVon(von, nach, this.bauteile, this.leitungen);
    }

    _wegVon(von, nach, bauteile, leitungen) {
      return PlanLeitungen.verlegeMitUmweg(von, nach, {
        koerper: this._hindernisseVon(bauteile),
        leitungen: this._fremdeLinien(bauteile, leitungen),
        anschluesse: this._anschlussPunkte(bauteile).map((a) => a.punkt),
      });
    }

    verschiebeAbschnitt(id, index, ziel, von) {
      if (this.nurLesen) return { ok: false };
      if (!Array.isArray(ziel) || ziel.length !== 2 || !isFinite(ziel[0]) || !isFinite(ziel[1])) return { ok: false };
      const ziehen = typeof von === 'string';
      const gesperrt = this.festSatz([id], 'verschieben');
      if (gesperrt !== '') return { ok: false, fehler: gesperrt };
      return this._bearbeite(von, () => {
        const l = this._leitung(id);
        if (!l || !hatLinienzug(l)) return { ok: false };
        const alt = l.punkte.map(kopie);
        const nach = [begrenze(ziel[0]), begrenze(ziel[1])];
        const lagen = this._anschlussPunkte(this.bauteile).map((a) => a.punkt);
        const traeger = this._fremdeLinien(this.bauteile, this.leitungen.filter((o) => o !== l));
        const neu = PlanLeitungen.verschiebeAbschnitt(alt, index, nach, { anschluesse: lagen, traeger: traeger });
        if (neu === null || JSON.stringify(neu) === JSON.stringify(alt)) return { ok: false };
        const stueck = [alt[index], alt[index + 1] ];
        const achse = stueck[0][0] === stueck[1][0] ? 0 : 1;
        const verschoben = stueck.map((q) => {
          const r = kopie(q);
          r[achse] = aufRaster(nach[achse]);
          return r;
        });
        const linie = (paar) => ({ x1: paar[0][0], y1: paar[0][1], x2: paar[1][0], y2: paar[1][1] });
        const ausgang = this.momentaufnahme();
        const zuvor = { leitungen: this.leitungen.slice(), netze: JSON.stringify(this._verbindungen()) };
        const fest = new Map();
        fest.set(this.leitungen.indexOf(l), Object.assign({}, l, { punkte: neu }));
        // Zuerst das Stück selbst, damit ein Ende darauf senkrecht mitgeht und nicht zum nächstgelegenen Teil des neuen
        // Verlaufs; ein Ende an einem Anschluss bleibt an ihm.
        // Bleibt ein Ende der Leitung stehen, bleiben auch die Enden anderer Leitungen dort: Sie hängen weiter daran.
        const bleiben = [ [alt[0], neu[0] ], [alt[alt.length - 1], neu[neu.length - 1] ] ].filter((e) => gleichePunkte(e[0], e[1])).map((e) => e[0]);
        const schienen = [
          { alt: linie(stueck), neu: linie(verschoben), halt: lagen.concat(bleiben) },
          { alt: alt, neu: neu, halt: lagen },
        ];
        const beruehrt = this._legeNeu({ anschluesse: [], schienen: schienen }, fest);
        const problem = this._schubProblem(zuvor, beruehrt);
        if (problem && ziehen) return { ok: true, ungueltig: problem };
        if (problem) {
          this.stelleWieder(ausgang);
          return { ok: false, fehler: problem };
        }
        return { ok: true, stueck: this._stueckBei(id, verschoben, achse) };
      });
    }

    /** Der Satz, warum das Verschieben eines Leitungsstücks nicht gelten darf, sonst null; `zuvor` ist der Stand davor. */
    _schubProblem(zuvor, beruehrt) {
      const satz = (grund) => 'Dorthin lässt sich das Leitungsstück nicht schieben: ' + grund;
      if (this.leitungen.length !== zuvor.leitungen.length) return satz('Eine Leitung fiele auf einen Punkt zusammen.');
      if (beruehrt.length > 0) {
        return satz('Die Leitung liefe über einen Anschluss von „' + bauteilTitel(beruehrt[0].bauteil) + '“ und würde ihn verbinden.');
      }
      const alte = new Map(zuvor.leitungen.map((l) => [l.id, l]));
      const geaendert = this.leitungen.filter((l) => hatLinienzug(l) && JSON.stringify(l.punkte) !== JSON.stringify(alte.get(l.id).punkte));
      const schienen = this._fremdeLinien(this.bauteile, []);
      const laengsMehr = geaendert.some((l) => {
        const vorher = alte.get(l.id).punkte;
        return (
          this.leitungen.some((o) => o !== l && hatLinienzug(o) && PlanLeitungen.ueberlappung(l.punkte, o.punkte) > PlanLeitungen.ueberlappung(vorher, alte.get(o.id).punkte)) ||
          schienen.some((s) => PlanLeitungen.ueberlappung(l.punkte, s) > PlanLeitungen.ueberlappung(vorher, s))
        );
      });
      if (laengsMehr) return satz('Die Leitung läge auf einer anderen Leitung oder Schiene.');
      const durch = this.bauteile.find((b) => {
        const k = this._hindernis(b);
        return k !== null && geaendert.some((l) => PlanLeitungen.durchquertKoerper(l.punkte, k) && !PlanLeitungen.durchquertKoerper(alte.get(l.id).punkte, k));
      });
      if (durch) return satz('Die Leitung liefe durch „' + bauteilTitel(durch) + '“.');
      if (JSON.stringify(this._verbindungen()) !== zuvor.netze) return satz('Danach wäre anderes verbunden als vorher.');
      return null;
    }

    /** Der Abschnitt der Leitung auf der Linie von `verschoben`, der sich am weitesten mit diesem deckt. */
    _stueckBei(id, verschoben, achse) {
      const p = this._leitung(id).punkte;
      let bestes = null;
      let laengste = 0;
      for (let i = 1; i < p.length; i++) {
        if (p[i - 1][achse] !== verschoben[0][achse] || p[i][achse] !== verschoben[0][achse]) continue;
        const deckung = PlanLeitungen.ueberlappung([p[i - 1], p[i] ], verschoben);
        if (deckung > laengste) {
          laengste = deckung;
          bestes = [kopie(p[i - 1]), kopie(p[i])];
        }
      }
      return bestes;
    }

    verlaengereSchiene(id, ende, x, von) {
      if (this.nurLesen) return { ok: false };
      if (typeof x !== 'number' || !isFinite(x) || (ende !== 'anfang' && ende !== 'ende')) return { ok: false };
      const gesperrt = this.festSatz([id], 'verlängern');
      if (gesperrt !== '') return { ok: false, fehler: gesperrt };
      return this._bearbeite(von, () => {
        const b = this._bauteil(id);
        if (!b || !istSchiene(b)) return { ok: false };
        const li = PlanBibliothek.schienenLinie(b);
        const g = this._schienenGrenzen(b);
        const ziel = aufRaster(x);
        let anfang = li.x1;
        let schluss = li.x2;
        if (ende === 'anfang') anfang = Math.max(g.links, Math.min(ziel, g.haltLinks, li.x2 - RASTER));
        else schluss = Math.min(g.rechts, Math.max(ziel, g.haltRechts, li.x1 + RASTER));
        if (anfang === li.x1 && schluss === li.x2) return { ok: false };
        b.x = anfang;
        b.laenge = schluss - anfang;
        return { ok: true };
      });
    }

    /**
     * Wie weit sich die Schiene `b` verändern darf, ohne dass sich verbindet oder trennt, was nicht gemeint ist:
     * `haltLinks` und `haltRechts` sind die äußersten Stellen, an denen etwas an ihr hängt (Leitungsenden, Anschlüsse und
     * Stücke von Leitungen und Schienen längs ihrer Linie); `links` und `rechts` die Stellen, bis zu denen sie wachsen darf,
     * ohne dass sie so etwas neu berührt.
     */
    _schienenGrenzen(b) {
      const li = PlanBibliothek.schienenLinie(b);
      const g = { links: -GRENZE, rechts: GRENZE, haltLinks: li.x2, haltRechts: li.x1 };
      const merke = (x1, x2) => {
        // x1 <= x2 ist ein Stück oder Punkt auf der Höhe der Schiene
        if (x2 < li.x1) g.links = Math.max(g.links, x2 + RASTER);
        else if (x1 > li.x2) g.rechts = Math.min(g.rechts, x1 - RASTER);
        else {
          g.haltLinks = Math.min(g.haltLinks, Math.max(x1, li.x1));
          g.haltRechts = Math.max(g.haltRechts, Math.min(x2, li.x2));
        }
      };
      this._anschlussPunkte(this.bauteile).forEach((a) => {
        if (a.punkt[1] === li.y1) merke(a.punkt[0], a.punkt[0]);
      });
      const merkeEnde = (p) => {
        if (p[1] === li.y1) merke(p[0], p[0]);
      };
      const strecken = [];
      this.leitungen.filter(hatLinienzug).forEach((l) => {
        const z = l.punkte;
        merkeEnde(z[0]);
        merkeEnde(z[z.length - 1]);
        for (let i = 1; i < z.length; i++) strecken.push([z[i - 1], z[i] ]);
      });
      this.bauteile.forEach((o) => {
        if (o === b || !istSchiene(o)) return;
        const l2 = PlanBibliothek.schienenLinie(o);
        strecken.push([ [l2.x1, l2.y1], [l2.x2, l2.y2] ]);
      });
      strecken.forEach((st) => {
        if (st[0][1] !== li.y1 || st[1][1] !== li.y1) return;
        merke(Math.min(st[0][0], st[1][0]), Math.max(st[0][0], st[1][0]));
      });
      return g;
    }

    // ---------------- Strompfadnummern ----------------
    /** Der Text der Nummer, wie er gespeichert wird; { fehler }, wenn sie so nicht geht. */
    _strompfadText(nr) {
      const text = typeof nr === 'string' ? nr.trim() : '';
      if (text.length > STROMPFAD_ZEICHEN) return { fehler: 'Die Strompfadnummer darf höchstens ' + STROMPFAD_ZEICHEN + ' Zeichen lang sein.' };
      return { text: text };
    }

    legeStrompfadAn(x, nr) {
      if (this.nurLesen) return { ok: false };
      if (typeof x !== 'number' || !isFinite(x)) return { ok: false };
      const n = this._strompfadText(nr);
      if (n.fehler) return { ok: false, fehler: n.fehler };
      if (n.text === '') return { ok: false, fehler: 'Die Strompfadnummer darf nicht leer sein.' };
      return this.buche(() => {
        this.strompfade.push({ x: aufRaster(x), nr: n.text });
        return { ok: true, index: this.strompfade.length - 1 };
      });
    }

    beschrifteStrompfad(index, nr) {
      if (this.nurLesen) return { ok: false };
      if (!Number.isInteger(index) || index < 0 || index >= this.strompfade.length) return { ok: false };
      const n = this._strompfadText(nr);
      if (n.fehler) return { ok: false, fehler: n.fehler };
      if (n.text === String(this.strompfade[index].nr)) return { ok: false };
      return this._bearbeite(null, () => {
        if (n.text === '') this.strompfade.splice(index, 1);
        else this.strompfade[index].nr = n.text;
        return { ok: true };
      });
    }

    // ---------------- Bearbeiten: Bausteine ----------------
    /** Löst ein Ende von zieheLeitung auf: { punkt } oder { fehler }. */
    _ende(ende) {
      if (!istObjekt(ende)) return { fehler: 'Das Ende der Leitung ist nicht lesbar.' };
      const frei = Array.isArray(ende.punkt) && ende.punkt.length === 2 && isFinite(ende.punkt[0]) && isFinite(ende.punkt[1]);
      if (ende.bauteil !== undefined) {
        const b = this._bauteil(ende.bauteil);
        const lage = b && PlanBibliothek.eintrag(b.typ) ? PlanBibliothek.anschlussLagen(b).find((a) => a.key === ende.key) : null;
        if (!lage) return { fehler: 'Den Anschluss „' + ende.bauteil + '.' + ende.key + '“ gibt es nicht.' };
        return { punkt: [lage.x, lage.y] };
      }
      if (ende.schiene !== undefined) {
        const b = this._bauteil(ende.schiene);
        if (!b || !istSchiene(b)) return { fehler: 'Die Schiene „' + ende.schiene + '“ gibt es nicht.' };
        if (!frei) return { fehler: 'Das Ende auf der Schiene braucht einen Punkt.' };
        return { punkt: PlanLeitungen.projiziere(ende.punkt, PlanBibliothek.schienenLinie(b)) };
      }
      if (ende.leitung !== undefined) {
        const l = this._leitung(ende.leitung);
        if (!l || !hatLinienzug(l)) return { fehler: 'Die Leitung „' + ende.leitung + '“ gibt es nicht.' };
        if (!frei) return { fehler: 'Das Ende auf der Leitung braucht einen Punkt.' };
        return { punkt: PlanLeitungen.projiziere(ende.punkt, l.punkte) };
      }
      if (!frei) return { fehler: 'Das Ende der Leitung ist nicht lesbar.' };
      return { punkt: [aufRaster(ende.punkt[0]), aufRaster(ende.punkt[1])] };
    }

    /**
     * Verlegt die Leitungen nach `bewegung` (PlanLeitungen.legeNeu) neu und entfernt, die dabei zu einem Punkt werden.
     * `festeLeitungen` (Map: Platz → fertige Leitung) sind Leitungen, die schon ihre neue Gestalt haben und nicht neu verlegt
     * werden; dazu kommen die Leitungen der gesperrten Vorgabe.
     * Gibt die Anschlüsse zurück, die eine geänderte Leitung nun berührt und vorher nicht berührt hat: [{ leitung, bauteil }].
     */
    _legeNeu(bewegung, festeLeitungen) {
      // Feste Leitungen behalten ihre Gestalt, was an ihren Enden auch geschieht.
      const fest = new Map(festeLeitungen);
      this.leitungen.forEach((l, i) => {
        if (this._festeLeitung(l) && !fest.has(i)) fest.set(i, l);
      });
      const vorher = new Map();
      this.leitungen.forEach((l) => vorher.set(l.id, hatLinienzug(l) ? l.punkte : null));
      const rest = [];
      const plaetze = [];
      this.leitungen.forEach((l, i) => {
        if (fest.has(i)) return;
        rest.push(l);
        plaetze.push(i);
      });
      const lagen = this._anschlussPunkte(this.bauteile).map((a) => a.punkt);
      const neu = PlanLeitungen.legeNeu(rest, bewegung, this._hindernisse(), lagen);
      const aus = this.leitungen.map((l, i) => (fest.has(i) ? fest.get(i) : null));
      plaetze.forEach((platz, k) => {
        aus[platz] = neu[k];
      });
      this.leitungen = aus.filter((l) => !Array.isArray(l.punkte) || l.punkte.length >= 2);
      return this._neuBeruehrt(vorher);
    }

    _neuBeruehrt(vorher) {
      const lagen = this._anschlussPunkte(this.bauteile);
      const punkte = lagen.map((a) => a.punkt);
      const aus = [];
      this.leitungen.forEach((l) => {
        const alt = vorher.get(l.id);
        if (!hatLinienzug(l) || !alt || JSON.stringify(alt) === JSON.stringify(l.punkte)) return;
        const frueher = PlanLeitungen.beruehrteAnschluesse(alt, punkte).map(punktSchluessel);
        PlanLeitungen.beruehrteAnschluesse(l.punkte, punkte).forEach((p) => {
          if (frueher.indexOf(punktSchluessel(p)) >= 0) return;
          aus.push({ leitung: l.id, bauteil: lagen.find((a) => gleichePunkte(a.punkt, p)).bauteil });
        });
      });
      return aus;
    }

    /** Der Satz, warum die Lage der Bauteile `ids` (und der neu verlegten Leitungen) nicht gelten darf, sonst null. */
    _lageProblem(ids, beruehrt) {
      const ueberdeckt = this._ueberdeckung(ids) || this._schnittMitFesterLeitung(ids);
      if (ueberdeckt) return ueberdeckt;
      if (beruehrt.length === 0) return null;
      return 'Eine Leitung müsste über einen Anschluss von „' + bauteilTitel(beruehrt[0].bauteil) + '“ laufen und würde ihn verbinden. Lege das Bauteil an eine andere Stelle.';
    }

    /** Verschiebt die Bauteile `kennungen` um (dx, dy); gibt { geaendert, beruehrt } zurück (beruehrt wie bei _legeNeu). */
    _verschiebeUm(kennungen, dx0, dy0) {
      const bewegt = kennungen.map((id) => this._bauteil(id));
      const anschluesse = [];
      const alteAnschluesse = {};
      const schienen = [];
      let minX = Infinity;
      let minY = Infinity;
      let maxX = -Infinity;
      let maxY = -Infinity;
      const merkeGrenze = (x, y) => {
        minX = Math.min(minX, x);
        maxX = Math.max(maxX, x);
        minY = Math.min(minY, y);
        maxY = Math.max(maxY, y);
      };
      bewegt.forEach((b) => {
        merkeGrenze(b.x, b.y);
        const e = PlanBibliothek.eintrag(b.typ);
        if (istSchiene(b)) {
          const linie = PlanBibliothek.schienenLinie(b);
          merkeGrenze(linie.x2, linie.y2);
          schienen.push({ alt: linie, neu: null });
        } else if (e && e.anschluesse.length > 0) {
          PlanBibliothek.anschlussLagen(b).forEach((a) => {
            merkeGrenze(a.x, a.y);
            alteAnschluesse[punktSchluessel([a.x, a.y])] = true;
            anschluesse.push({ alt: [a.x, a.y], neu: null });
          });
        }
      });

      // Leitungen, deren beide Enden mit den bewegten Teilen gehen, wandern unverändert mit (auch eine Kette davon).
      const mitgefuehrt = [];
      const geht = (p) =>
        alteAnschluesse[punktSchluessel(p)] === true ||
        schienen.some((s) => PlanLeitungen.liegtAuf(p, s.alt)) ||
        mitgefuehrt.some((m) => PlanLeitungen.liegtAuf(p, m.alt));
      let gewachsen = true;
      while (gewachsen) {
        gewachsen = false;
        this.leitungen.forEach((l, i) => {
          if (!hatLinienzug(l) || this._festeLeitung(l) || mitgefuehrt.some((m) => m.platz === i)) return;
          if (geht(l.punkte[0]) && geht(l.punkte[l.punkte.length - 1])) {
            mitgefuehrt.push({ platz: i, alt: l.punkte.map(kopie), neu: null });
            gewachsen = true;
          }
        });
      }
      mitgefuehrt.forEach((m) => m.alt.forEach((p) => merkeGrenze(p[0], p[1])));

      const dx = Math.max(-GRENZE - minX, Math.min(GRENZE - maxX, dx0));
      const dy = Math.max(-GRENZE - minY, Math.min(GRENZE - maxY, dy0));
      if (dx === 0 && dy === 0) return { geaendert: false, beruehrt: [] };

      bewegt.forEach((b) => {
        b.x += dx;
        b.y += dy;
      });
      anschluesse.forEach((a) => {
        a.neu = [a.alt[0] + dx, a.alt[1] + dy];
      });
      schienen.forEach((s) => {
        s.neu = { x1: s.alt.x1 + dx, y1: s.alt.y1 + dy, x2: s.alt.x2 + dx, y2: s.alt.y2 + dy };
      });
      const fest = new Map();
      mitgefuehrt.forEach((m) => {
        m.neu = m.alt.map((p) => [p[0] + dx, p[1] + dy]);
        fest.set(m.platz, Object.assign({}, this.leitungen[m.platz], { punkte: m.neu }));
      });
      const beruehrt = this._legeNeu({ anschluesse: anschluesse, schienen: schienen.concat(mitgefuehrt) }, fest);
      return { geaendert: true, beruehrt: beruehrt };
    }

    /** Schneidet Leitungen auf, auf denen zwei Anschlüsse eines der Bauteile liegen; gibt zurück, ob etwas geschnitten wurde. */
    _schneide(kennungen) {
      let geschnitten = false;
      kennungen.forEach((id) => {
        const b = this._bauteil(id);
        const e = b ? PlanBibliothek.eintrag(b.typ) : null;
        if (!e || e.rolle === 'quelle' || e.anschluesse.length === 0) return;
        const lagen = PlanBibliothek.anschlussLagen(b).map((a) => [a.x, a.y]);
        this.leitungen.slice().forEach((l) => {
          if (!hatLinienzug(l)) return;
          const r = PlanLeitungen.schneideLeitung(l.punkte, lagen);
          if (r === null) return;
          geschnitten = true;
          const stuecke = [r.vorn, r.hinten].filter((z) => z !== null);
          const ersatz = stuecke.map((zug, i) => {
            const rest = Object.assign({}, l, { punkte: zug });
            if (i > 0) rest.id = this._neueId('V');
            return rest;
          });
          this.leitungen.splice.apply(this.leitungen, [this.leitungen.indexOf(l), 1].concat(ersatz));
        });
      });
      return geschnitten;
    }

    // ---------------- Abfragen ----------------
    anschlussBei(x, y, toleranz) {
      const grenze = toleranz || 0;
      let beste = null;
      let abstand = Infinity;
      this.bauteile.forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        if (!e || e.anschluesse.length === 0) return;
        PlanBibliothek.anschlussLagen(b).forEach((a) => {
          const d = Math.sqrt((a.x - x) * (a.x - x) + (a.y - y) * (a.y - y));
          if (d <= grenze && d < abstand) {
            abstand = d;
            beste = { bauteil: b.id, key: a.key, punkt: [a.x, a.y] };
          }
        });
      });
      return beste;
    }

    leitungBei(x, y, toleranz) {
      const grenze = toleranz || 0;
      let beste = null;
      let abstand = Infinity;
      this.leitungen.forEach((l) => {
        if (!hatLinienzug(l)) return;
        const r = abstandZumLinienzug(x, y, l.punkte);
        if (r.abstand <= grenze && r.abstand < abstand) {
          abstand = r.abstand;
          beste = { leitung: l.id, punkt: PlanLeitungen.projiziere([x, y], l.punkte), abschnitt: r.abschnitt };
        }
      });
      return beste;
    }

    bauteilBei(x, y, toleranz) {
      const grenze = toleranz || 0;
      let beste = null;
      let abstand = Infinity;
      this.bauteile.forEach((b) => {
        let d;
        if (istSchiene(b)) {
          const linie = PlanBibliothek.schienenLinie(b);
          d = abstandZurStrecke(x, y, [linie.x1, linie.y1], [linie.x2, linie.y2]) + 0.5;
        } else {
          const k = this._koerper(b);
          if (!k) return;
          d = abstandZumRechteck(x, y, k);
        }
        if (d <= grenze + 0.5 && d <= abstand) {
          abstand = d;
          beste = b.id;
        }
      });
      return beste;
    }

    imRahmen(x1, y1, x2, y2) {
      const r = { x1: Math.min(x1, x2), y1: Math.min(y1, y2), x2: Math.max(x1, x2), y2: Math.max(y1, y2) };
      const bauteile = [];
      this.bauteile.forEach((b) => {
        if (istSchiene(b)) {
          const l = PlanBibliothek.schienenLinie(b);
          if (ueberlappenRechtecke(r, { x1: l.x1, y1: l.y1, x2: l.x2, y2: l.y2 })) bauteile.push(b.id);
          return;
        }
        const k = this._koerper(b);
        if (k && ueberlappenRechtecke(r, k)) bauteile.push(b.id);
      });
      const leitungen = [];
      this.leitungen.forEach((l) => {
        if (!hatLinienzug(l)) return;
        if (l.punkte.every((p) => p[0] >= r.x1 && p[0] <= r.x2 && p[1] >= r.y1 && p[1] <= r.y2)) leitungen.push(l.id);
      });
      return { bauteile: bauteile, leitungen: leitungen };
    }

    ausdehnung() {
      let a = null;
      const nimm = (x1, y1, x2, y2) => {
        if (a === null) a = { x1: x1, y1: y1, x2: x2, y2: y2 };
        else a = { x1: Math.min(a.x1, x1), y1: Math.min(a.y1, y1), x2: Math.max(a.x2, x2), y2: Math.max(a.y2, y2) };
      };
      this.bauteile.forEach((b) => {
        if (istSchiene(b)) {
          const l = PlanBibliothek.schienenLinie(b);
          nimm(l.x1, l.y1, l.x2, l.y2);
          return;
        }
        const k = this._koerper(b);
        if (k) nimm(k.x1, k.y1, k.x2, k.y2);
        else nimm(b.x, b.y, b.x, b.y);
      });
      this.leitungen.forEach((l) => {
        if (!hatLinienzug(l)) return;
        l.punkte.forEach((p) => nimm(p[0], p[1], p[0], p[1]));
      });
      return a;
    }

    // ---------------- Format ----------------
    schaltung() {
      const s = {
        bauteile: this.bauteile.map(ausgabeBauteil),
        leitungen: this.leitungen.map((l) => ausgabeMit(l, BEKANNT_LEITUNG)),
      };
      if (this.strompfade.length > 0) s.strompfade = this.strompfade.map((p) => ausgabeMit(p, BEKANNT_STROMPFAD));
      return s;
    }

    ladeFehler(schaltung) {
      const fehler = global.PlanSim.lies(schaltung).fehler;
      if (fehler.length > 0) return fehler.join(' ');
      return this._leseSchaltung(schaltung).fehler || null;
    }

    /** Die Bauteile und Leitungen einer gültigen Schaltung für das Modell: { bauteile, leitungen } oder { fehler }. */
    _leseSchaltung(schaltung) {
      const bauteile = schaltung.bauteile.map(normalisiereBauteil);
      const r = this._verlegeEnden(bauteile, schaltung.leitungen.map(klon));
      return r.fehler ? { fehler: r.fehler } : { bauteile: bauteile, leitungen: r.leitungen };
    }

    /**
     * Verlegt die Leitungen, die nur `von` und `nach` haben, zu `punkte` und lässt `von` und `nach` weg. Ein Ende ist ein
     * Anschluss „Bauteil.Anschluss“ (seine Lage), eine Schiene oder eine Leitung (der Punkt darauf, der dem anderen Ende am
     * nächsten liegt). Leitungen, die sich gegenseitig als Ende nennen, ohne dass eine Lage feststeht, sind ein Fehler.
     */
    _verlegeEnden(bauteile, leitungen) {
      if (leitungen.every((l) => Array.isArray(l.punkte))) return { leitungen: leitungen };
      const lagen = this._anschlussPunkte(bauteile).map((a) => a.punkt);
      const koerper = this._hindernisseVon(bauteile);
      const ende = (wert) => {
        const trenner = String(wert).indexOf('.');
        if (trenner >= 0) {
          const b = bauteile.find((x) => x.id === String(wert).slice(0, trenner));
          const a = b ? PlanBibliothek.anschlussLagen(b).find((x) => x.key === String(wert).slice(trenner + 1)) : null;
          return a ? { punkt: [a.x, a.y] } : null;
        }
        const schiene = bauteile.find((x) => x.id === wert && istSchiene(x));
        if (schiene) {
          const li = PlanBibliothek.schienenLinie(schiene);
          return { id: wert, linie: [ [li.x1, li.y1], [li.x2, li.y2] ] };
        }
        const l = leitungen.find((x) => x.id === wert);
        return l && Array.isArray(l.punkte) ? { id: wert, linie: l.punkte } : null;
      };
      const mitte = (linie) => {
        const a = linie[0];
        const z = linie[linie.length - 1];
        return [Math.floor((a[0] + z[0]) / 2), Math.floor((a[1] + z[1]) / 2)];
      };
      const verlege = (l, von, ziel, zielId) => {
        const fremde = this._fremdeLinien(bauteile.filter((b) => b.id !== zielId), leitungen.filter((x) => x !== l && x.id !== zielId));
        return PlanLeitungen.suche(von, ziel, { koerper: koerper, leitungen: fremde, anschluesse: lagen });
      };
      let offen = leitungen.filter((l) => !Array.isArray(l.punkte));
      const entfallen = [];
      while (offen.length > 0) {
        const uebrig = [];
        let gescheitert = null;
        offen.forEach((l) => {
          const a = ende(l.von);
          const z = ende(l.nach);
          if (!a || !z) {
            uebrig.push(l);
            return;
          }
          delete l.von;
          delete l.nach;
          let weg;
          let punkte = null;
          if (a.punkt !== undefined) {
            const ziel = z.punkt !== undefined ? { punkt: z.punkt } : { linie: z.linie };
            weg = verlege(l, a.punkt, ziel, z.id);
          } else if (z.punkt !== undefined) {
            weg = verlege(l, z.punkt, { linie: a.linie }, a.id);
            if (weg !== null) weg.reverse();
          } else {
            const start = PlanLeitungen.projiziere(mitte(z.linie), a.linie);
            weg = verlege(l, start, { linie: z.linie }, z.id);
          }
          if (a.punkt !== undefined && z.punkt !== undefined && gleichePunkte(a.punkt, z.punkt)) {
            // Fallen beide Enden zusammen, verbindet schon die Lage; es gibt nichts zu verlegen.
            l.punkte = [a.punkt];
            entfallen.push(l);
            return;
          }
          if (weg === null) gescheitert = gescheitert || l;
          else l.punkte = weg;
        });
        if (gescheitert) {
          return { fehler: 'Die Leitung ' + gescheitert.id + ' lässt sich nicht verlegen: Zwischen ihren Enden gibt es keinen Weg, der nicht über einen Anschluss oder ein Leitungsende läuft.' };
        }
        if (uebrig.length === offen.length) {
          return { fehler: 'Die Leitungen ' + uebrig.map((l) => l.id).join(', ') + ' nennen nur einander als Ende; ihre Lage steht nicht fest.' };
        }
        offen = uebrig;
      }
      return { leitungen: leitungen.filter((l) => entfallen.indexOf(l) < 0) };
    }

    lade(schaltung) {
      if (this.nurLesen) return false;
      if (this.ladeFehler(schaltung) !== null) return false;
      const gelesen = this._leseSchaltung(schaltung);
      const vorher = this.merke();
      this.bauteile = gelesen.bauteile;
      this.leitungen = gelesen.leitungen;
      this.strompfade = Array.isArray(schaltung.strompfade) ? schaltung.strompfade.map(klon) : [];
      this.zaehlerB = 0;
      this.zaehlerV = 0;
      this.bauteile.concat(this.leitungen).forEach((x) => {
        const m = /^([BV])([0-9]+)$/.exec(x.id);
        if (!m) return;
        const n = parseInt(m[2], 10);
        if (m[1] === 'B') this.zaehlerB = Math.max(this.zaehlerB, n);
        else this.zaehlerV = Math.max(this.zaehlerV, n);
      });
      this.verbuche(vorher);
      return true;
    }

    strukturSchluessel() {
      const bauteile = this.bauteile
        .filter((b) => !istText(b))
        .slice()
        .sort((a, b) => vergleicheText(a.id, b.id))
        .map((b) => {
          const e = PlanBibliothek.eintrag(b.typ);
          const schluessel = e ? e.anschluesse.map((a) => a.key) : [];
          const bezeichnungen = [];
          geordneteSchluessel(b.anschluesse || {}, schluessel).forEach((k) => {
            if (b.anschluesse[k] !== '') bezeichnungen.push([k, b.anschluesse[k] ]);
          });
          const inneres = global.PlanSim.pruefformInneres(b);
          return [
            b.id,
            b.typ,
            kennzeichenSchluessel(b.bmk),
            bezeichnungen,
            b.zeit === undefined ? null : b.zeit,
            b.leiter === undefined ? null : b.leiter,
            inneres === undefined ? null : inneres,
            global.PlanSim.pruefformZuordnung(b),
          ];
        });
      const strompfade = this.strompfade
        .slice()
        .sort((a, b) => a.x - b.x || vergleicheText(String(a.nr), String(b.nr)))
        .map((p) => p.nr);
      return JSON.stringify({ b: bauteile, n: this._verbindungen(), s: strompfade });
    }

    /** Die Gruppen verbundener Anschlüsse und Schienen, sortiert. */
    _verbindungen() {
      const netze = global.PlanSim.netze(this.schaltung());
      const gruppen = {};
      const nimm = (schluessel, netz) => {
        if (!gruppen[netz]) gruppen[netz] = [];
        gruppen[netz].push(schluessel);
      };
      Object.keys(netze.anschluss).forEach((k) => nimm(k, netze.anschluss[k]));
      Object.keys(netze.schiene).forEach((k) => nimm(k, netze.schiene[k]));
      return Object.keys(gruppen)
        .map((n) => gruppen[n].sort(vergleicheText))
        .filter((g) => g.length > 1)
        .sort((a, b) => vergleicheText(a.join(' '), b.join(' ')));
    }
  }

  PlanModell.ueberlappenRechtecke = ueberlappenRechtecke;
  PlanModell.KEIN_WEG = KEIN_WEG;
  PlanModell.mitFestenTeilen = (schaltung) => markiereFest(schaltung, null, null);
  PlanModell.ohneFesteTeile = (schaltung) => markiereFest(schaltung, [], []);
  global.PlanModell = PlanModell;
})(typeof window !== 'undefined' ? window : globalThis);
