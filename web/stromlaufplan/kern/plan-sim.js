/*
 * Simulation des Stromlaufplans: liest eine Schaltung, bildet Netze, wertet Stellungen aus und schwingt ein.
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanSim; dort muss
 * kern/plan-bibliothek.js vorher geladen sein). Rein und deterministisch: keine Uhr, kein Zufall, kein DOM.
 *
 * Fehlerarten, in der ganzen Datei mit denselben Wörtern:
 *   Eingabefehler     Die Eingabe passt nicht: eine Anlage, die nicht aus `uebersetze` stammt oder verändert wurde, ein
 *                     Zustand, eine Stellung, ein Start oder ein Ereignis, die nicht zur Anlage passen. Jede öffentliche
 *                     Funktion antwortet darauf mit { fehler: 'Satz' } statt mit ihrem Ergebnis und wirft nie. `fehler`
 *                     ist ein Text; kein Ergebnis hat dieses Feld, ein Array oder ein Text ist nie ein Fehlerwert.
 *                     Auch eine fehlerhafte Schaltung ist eine Eingabe, aber kein Eingabefehler: `lies` und `uebersetze`
 *                     liefern ihr Ergebnis und nennen die Fehler des Plans als Sätze in dessen Liste `fehler`.
 *   Programmierfehler Ein Verhalten, das niemand angemeldet hat, ein Innenleben, das ein fehlerhaftes Ergebnis liefert
 *                     oder wirft, eine doppelte oder unvollständige Anmeldung mit `registriereInneres`. Er wirft eine
 *                     Ausnahme mit dem Präfix `PlanSim:` (oder die der Komponente); niemand soll ihn abfangen.
 *
 *   lies(schaltung) → { fehler, bauteile, leitungen, strompfade }
 *       Die Schaltung mit Vorgabewerten (dreh 0, bmk leer, anschluesse und lage leer; unbekannte Felder bleiben
 *       unverändert) und die Fehler, die ohne Netzbildung erkennbar sind, als Sätze für Lehrkräfte und Lernende.
 *       Eine Schaltung mit Fehlern bekommt keine Punkte. Bei Fehlern enthalten die Listen, was sich lesen ließ.
 *   netze(schaltung) → { anzahl, anschluss, leitung, schiene, leiter }
 *       Die elektrischen Netze nach der einen Verbindungsregel (docs/adr/0014-leitungen-sind-geometrie.md). Netznummern
 *       0 bis anzahl-1, vergeben in der Reihenfolge, in der die Netze in den sortierten Schlüsseln zuerst vorkommen,
 *       also unabhängig von der Reihenfolge der Eingabe. Es gibt nur Einträge für lesbare Bauteile und Leitungen.
 *         anschluss  { '<bauteilId>.<anschluss>': Netz }   (anschluss, leitung und schiene haben keinen Prototyp:
 *         leitung    { '<leitungsId>': Netz }               Jede Kennung ist ein gültiger Schlüssel)
 *         schiene    { '<schienenId>': Netz }
 *         leiter     je Netz die Leiter der Schienen darin, sortiert (zum Beispiel ['L1'], oder ['L1', 'N'] im Kurzschluss)
 *   zweige(schaltung) → [{ nr, x1, x2, bauteile }]
 *       Die senkrechten Zweige (Strompfade) eines Plans von links nach rechts. Ein Zweig ist eine Gruppe von Bauteilen,
 *       deren waagerechte Anschlussausdehnungen sich überlappen (auch bei einem gemeinsamen Randpunkt, die Hülle der
 *       Überlappung): Ein dreipoliges Symbol ist eine einzige Ausdehnung und zählt einmal, ein paralleler Zweig
 *       (Selbsthaltung) hat andere Spalten und damit eigene Nummer. Schienen und freie Texte haben keine Anschlüsse und
 *       gehören nie zu einem Zweig, ebenso wenig ein Bauteil mit Innenleben: An seinen Klemmen enden mehrere Strompfade,
 *       und seine Breite fasste sie zu einem zusammen. Gebildet wird nur aus den Lagen der Bauteile, nie aus Leitungen (ein um 90° gedrehtes
 *       Bauteil kann deshalb zwei Spalten zu einem Zweig verbinden). `nr` ist die laufende Nummer ab „1“ als Text (so
 *       nummeriert die Stufe „automatisch“), `x1` und `x2` sind die äußeren Ränder der Ausdehnung, `bauteile` die
 *       Kennungen, sortiert. Hängt nicht von der Reihenfolge der Eingabe ab. Wie `lies` und `netze` nimmt die Funktion
 *       jede Schaltung an: Was sich nicht lesen lässt (kein Objekt, unbekannter Typ, Lage keine Zahl, ungültige
 *       Drehung, keine Kennung), zählt nicht mit; sie wirft nie. Ohne lesbare Bauteile ist das Ergebnis leer.
 *   artName(art) → Text
 *       Wie die Art eines Betriebsmittels in Sätzen heißt, mit unbestimmtem Artikel („ein Taster“).
 *   istAngeschlossen(anlage, netz) → true oder false
 *       Ob an dem Netz mehr hängt als ein einzelner Anschluss.
 *   oderListe(namen) → Text
 *       Mehrere Namen als Aufzählung mit „oder“.
 *   zulaessigeArten(eintrag) → [Art]
 *       Die Arten, mit denen ein Betriebsmittel der Aufgabe als vorhanden gilt: `art`, dann die aus `auch_zulaessig`.
 *   uebersetze(aufgabe, schaltung) → anlage
 *       Betriebsmittel (Symbole mit gleichem Kennzeichen, docs/adr/0017-ein-kennzeichen-ein-betriebsmittel.md),
 *       Abgleich mit der Aufgabe und Netze je Anschluss; die Form der Anlage steht an der Funktion. Betriebsmittel,
 *       die die Aufgabe nicht nennt, sind fremd und nie ein Fehler. Die Anlage darf danach nicht mehr verändert werden.
 *   auswerten(anlage, stellung) → ergebnis oder { fehler }
 *       Wertet eine Stellung aus (docs/adr/0015-elektrische-simulation-ohne-stroeme.md): Versorgung und Eingänge der
 *       Bauteile mit Innenleben, erregte Spulen, Leuchten, Motoren, Kurzschluss, auslösende Schutzorgane, ob ein
 *       Kurzschluss ungeschützt ist, und die Potentiale je Netz. Die Form von Stellung und Ergebnis steht an der
 *       Funktion. Das Ergebnis wird je Anlage und Stellung gehalten und ist eingefroren.
 *   diagnosen(anlage, stellung) → [{ kennzeichen, text }] oder { fehler }
 *       Hinweise zu nicht erregten Verbrauchern, nur für die Anzeige und den Bericht.
 *       `start` = { bet?, umwelt?: { zeit?, keim?, uhr? } }; `umwelt` zählt nur bei einem Innenleben mit Zeit (siehe unten).
 *   einschaltenAlle(anlage, start) → { endstaende, schwingen, zuGross } oder { fehler }
 *   schrittAlle(anlage, zustand, ereignis) → { endstaende, schwingen, zuGross } oder { fehler }
 *       Alles, worin das Einschalten oder ein Ereignis enden kann: Bei einem Wettlauf (docs/adr/0021-wettlauf.md) sind es
 *       mehrere Endstände. Die Form steht an `einschwingen`.
 *   einschalten(anlage, start), schritt(anlage, zustand, ereignis)
 *       → { zustand, stabil, schwingend, immer, ordnung, durchlaeufe, wettlauf, zuGross } oder { fehler }
 *       Ein einziges Ergebnis, für eine Simulation, die einem Verlauf folgt: das Schwingen, wenn die Anlage schwingen kann
 *       (`schwingend` nennt dann die Namen, `immer` und `ordnung` wie bei `einschwingen`), sonst der erste Endstand.
 *       `wettlauf` nennt die Einheiten, die um die Wette geschaltet haben, und ist leer, wenn das Ergebnis das einzig
 *       mögliche ist. Bei `zuGross` gibt es keins: `zustand` ist dann der gleich nach dem Ereignis.
 *   bedingungText(bedingung) → Text
 *       Ein Eintrag aus `ordnung` als Nebensatz nach „wenn“; die Form steht an der Funktion.
 *   ereignisse(anlage, zustand) → [{ art: 'zeit', k, kennzeichen, verzoegerung, zeit } oder { art: 'innen', c, b, … }]
 *       oder { fehler }
 *       Die ausstehenden Zeitabläufe (docs/adr/0016-zeit-als-ereignis.md): erst die der Relais nach k, dann die der
 *       Bauteile mit Innenleben nach ihrer Lage im Plan und dem Platz im Programm. Das ist die Reihenfolge, in der
 *       gleichzeitig Fälliges läuft (docs/adr/0030-eine-zeitbasis.md). `kennzeichen` ist der Name des Relais (`name`
 *       in der Anlage) oder die `bezeichnung` des Bauteils.
 *   uhren(anlage, kalenderMs) → { '<bauteilId>': [0 oder 1 je Schaltuhr] } oder { fehler }
 *       Die Pegel der Schaltuhren zur Kalenderzeit, wie `umwelt.uhr` sie trägt.
 *   naechsterSchaltpunkt(anlage, kalenderMs) → { bei, werte, impuls }, null oder { fehler }
 *       Der erste Zeitpunkt nach kalenderMs, an dem eine Schaltuhr des Plans umschaltet oder einen Impuls gibt; `werte`
 *       und `impuls` wie bei `uhren` und im Ereignis `uhr`.
 *   uhrGraph(anlage) → { starts: [werte], folgen: { '<uhrSchluessel>': [{ werte, impuls }] } } oder { fehler }
 *       Die Übergänge aller Schaltuhren des Plans ohne Zeitpunkte, für die Suche der Bewertung.
 *   uhrSchluessel(anlage, werte) → Text
 *       Der Schlüssel zu `werte` in `uhrGraph(anlage).folgen`.
 *   anzeige(anlage, zustand) → was eine Anzeige braucht, oder { fehler }; alles darin sind Kopien
 *   zustandsSchluessel(anlage, zustand) → Text oder { fehler }
 *       Der Zustand als Schlüssel für die Suche der Bewertung (ohne `ks`); die Form steht an der Funktion.
 *   pruefformInneres(bauteil) → JSON-Wert
 *       Was am Innenleben eines Bauteils für sein Verhalten zählt, für den Fingerabdruck und den Vergleich zweier Fassungen
 *       eines Plans: das Ergebnis von `pruefform` des angemeldeten Verhaltens, ohne eines `bauteil.inneres` unverändert.
 *   zeitAenderungenInneres(bauteil) → [{ id, wo, meldung, varianten: [{ inneres, name }] }]
 *       Die Änderungen der Zeiten im Innenleben, an denen die Prüfung der Aufgabe misst, ob eine Anforderung sie
 *       bemerkt: meldung ist der Anfang des Satzes; [] ohne Zeiten.
 *   pruefformZuordnung(bauteil) → JSON-Wert
 *       Was an der Zuordnungsliste eines Bauteils mit Innenleben zählt, für den Fingerabdruck und den Vergleich zweier
 *       Fassungen eines Plans: je Zeile mit Betriebsmittel [Adresse, Kennzeichen, Schaltverhalten oder null], sortiert. Die
 *       Reihenfolge der Zeilen, Kommentare und Zeilen ohne Betriebsmittel ändern sie nicht. Eine fehlende Liste gilt wie eine
 *       leere; eine, die den Plan ungültig macht, steht unverändert darin. Für andere Bauteile null.
 *   programmHinweise(c) → [{ text, ausgaenge: [Index] }]
 *       Wo Programm und Verdrahtung des Bauteils c aus `anlage.inneres` nicht zusammenpassen, als Tatsachen; `ausgaenge`
 *       sind die Ausgänge, von denen der Satz sagt, dass das Programm sie nicht ansteuert. Leer, wenn das Verhalten seine
 *       Klemmen nicht beschreibt. Dieselben Sätze stehen in `anlage.hinweise`.
 *   undListe(namen) → Text
 *       Mehrere Namen als Aufzählung mit „und“.
 *   umfangInneres(bauteil) → { lesbar, text }
 *       Wie groß das Innenleben des Bauteils ist, als Text für den Editor („leer“, „3 Bausteine“), und ob es sich lesen lässt;
 *       null, wenn das Verhalten seinen Umfang nicht nennt.
 *   werteInneres(bauteil, anzeige) → { name: 0 | 1 } oder null
 *       Die Signale im Innenleben eines Bauteils für eine Anzeige seines Programms: je Name eines Eingangs und je Baustein der
 *       Wert. `anzeige` ist die der laufenden Simulation (siehe `anzeige`), `bauteil` das des simulierten Plans. null, wenn das
 *       Bauteil nicht versorgt ist (dann läuft kein Programm) oder sein Verhalten keine Werte nennt.
 *   registriereInneres(name, { erzeuge, schritt, schluessel, ereignisse, pruefform?, klemmen?, umfang?, werte?,
 *                              laeuftAb?, uhren?, naechsterSchaltpunkt?, uhrGraph? })
 *       Meldet das Verhalten eines Bauteils mit Innenleben an (docs/adr/0020-editoren-sind-komponenten.md); die
 *       Verträge stehen an der Funktion. Die Bibliothek erklärt zu einem Typ mit `inneres: '<name>'` die Klemmen
 *       (siehe plan-bibliothek.js).
 *
 * Der Zustand, den `einschalten` und `schritt` liefern und `ereignisse`, `anzeige` und `zustandsSchluessel` nehmen:
 *   zustand = { bet[], ausg[], an[], ks, inneres{}, umwelt? }
 *     bet   je Hand- oder Sensorbetätigung der Anlage (Reihenfolge von `anlage.bet`) 1 = betätigt
 *     ausg  je Schutzorgan (`anlage.ausg`) 1 = ausgelöst
 *     an    je spulengetriebenes Betriebsmittel (`anlage.an`) 1 = angezogen
 *     ks    1, wenn in dem Schritt (oder beim Einschalten), der den Zustand erzeugt hat, ein Kurzschluss auftrat
 *           (auch einer, den ein Schutzorgan im selben Schritt beendet hat, und der in der Überlappungsprobe
 *           gefundene) oder ein ungeschützter im Endzustand besteht; sonst 0. Anforderungen lesen „Kurzschluss“
 *           genau so.
 *     inneres  je Bauteil mit Innenleben (Schlüssel: seine Kennung, ohne Prototyp) { zustand, aus }: `zustand` ist
 *           der undurchsichtige JSON-Wert des Innenlebens, `aus` seine Ausgänge 0/1 in der Reihenfolge der
 *           Bibliothek. Ohne solche Bauteile ist es leer. Für jedes Bauteil mit Innenleben der Anlage muss es einen
 *           Eintrag geben.
 *     umwelt  nur, wenn ein Bauteil der Anlage ein Innenleben mit Zeit hat: { zeit, keim, uhr }. `zeit` ist die
 *           Laufzeit in ms, zu der der Zustand entstanden ist, `keim` der Keim des Zufalls, `uhr` je Bauteil mit Zeit
 *           die Pegel seiner Schaltuhren { '<bauteilId>': [0 oder 1] }. `zeit` und `keim` gehören nicht zum Schlüssel,
 *           `uhr` schon.
 *   bet, ausg, an und aus der Stellung bestehen nur aus 0 und 1 (kein Text, kein Wahrheitswert).
 *   Alle Spulen werden aus derselben Stellung beurteilt; eine Reihenfolge in Plan oder Kennungen gibt es nicht. Sie
 *   schalten gemeinsam, außer das Schalten der einen nimmt einer anderen den Grund: Dann kann es verschieden enden.
 *   Verzögerte Relais brauchen keinen Zusatzzustand: Den Ablauf liefert `ereignisse`. Ihre Sekunden kennt nur der
 *   Aufrufer; die Fristen eines Innenlebens mit Zeit stehen in seinem Zustand.
 *
 * Bauteile mit Innenleben (die Verträge stehen an `registriereInneres`):
 *   - `uebersetze` ruft `erzeuge` einmal je Bauteil auf; dessen Fehler und ein Name, den niemand angemeldet hat, sind
 *     Fehler des Plans mit dem Namen des Bauteils. Der Anfangszustand liegt in `anlage.inneres[i].start`.
 *   - Elektrisch gilt dieselbe Regel wie bei jedem Verbraucher: Das Bauteil ist versorgt, wenn am Knoten seiner
 *     Leiterklemme genau ein Außenleiter und am Knoten seiner Neutralklemme genau N liegt. Eingang i ist erregt, wenn
 *     es versorgt ist und am Knoten der Eingangsklemme genau ein Außenleiter liegt. Versorgungs- und Eingangsklemmen
 *     leiten nie; ein Ausgangskontakt leitet genau dann, wenn sein Ausgang 1 ist.
 *   - Die Ausgänge gehören zur Stellung, die `auswerten` beurteilt (Feld `aus`, alle Ausgänge aller Bauteile in der
 *     Reihenfolge der Kennungen hintereinander) und stehen im Schlüssel des Zwischenspeichers. Im Zustand liegen sie
 *     mit dem inneren Zustand unter `inneres[bauteilId]`.
 *   - Im Durchlauf (docs/adr/0015-elektrische-simulation-ohne-stroeme.md) ruft der Kern `schritt` für jedes versorgte
 *     Bauteil aus derselben Auswertung wie die Beurteilung der Spulen auf; die neuen Ausgänge gelten zusammen mit AN
 *     und AB. Ein Ausgang, der auf 1 geht, zählt als AN, einer, der auf 0 geht, als AB, auch für die
 *     Überlappungsprobe. Ein Durchlauf „schaltet“ auch, wenn sich der Schlüssel des inneren Zustands ändert oder das
 *     Bauteil `stabil: false` meldet.
 *   - Ein Bauteil ohne Versorgung hat alle Ausgänge auf 0 und seinen Zustand wieder so, wie `erzeuge` ihn lieferte;
 *     kehrt die Versorgung zurück, beginnt es dort.
 *   - `einschalten` startet jedes Bauteil mit dem Zustand aus `erzeuge` und Ausgängen 0.
 *   - Ein Innenleben mit Zeit (`erzeuge` meldet `zeit: true`) bekommt in `schritt` und `laeuftAb` die Umwelt
 *     { zeit, keim, uhr: [0 oder 1] }. Der Kern liest nie selbst eine Uhr und zieht keinen Zufall: Alles kommt vom
 *     Aufrufer (`start.umwelt`, `zeitpunkt` eines Ereignisses). Die Uhr läuft weiter, wenn das Bauteil keine Versorgung
 *     hat.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik(require('./plan-bibliothek.js'));
  else wurzel.PlanSim = fabrik(wurzel.PlanBibliothek);
})(typeof self !== 'undefined' ? self : this, function (PlanBibliothek) {
  'use strict';

  if (!PlanBibliothek) throw new Error('PlanSim: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');

  const RASTER = PlanBibliothek.RASTER;
  const HAND_UND_SENSOR = PlanBibliothek.HAND_UND_SENSOR;
  /** Größter Betrag einer Koordinate oder Länge: Bei größeren Zahlen rechnet JavaScript Anschlüsse in einen Punkt zusammen. */
  const GRENZE = 100000;
  const KENNUNG_SYNTAX = /^[A-Za-z0-9_-]+$/;
  const RASTER_TEXT = 'auf dem Raster von ' + RASTER + ' Pixeln liegen (Beträge bis ' + GRENZE + ')';

  // ------------------------------------------------------------------
  // Allgemeines
  // ------------------------------------------------------------------
  /**
   * Ein Objekt, dessen Schlüssel Kennungen aus dem Plan sind. Ohne Prototyp: Eine Kennung wie `__proto__` oder
   * `constructor` ist ein Schlüssel wie jeder andere.
   */
  function ohnePrototyp() {
    return Object.create(null);
  }

  const { hat, istObjekt } = PlanBibliothek;

  function vergleiche(a, b) {
    return a < b ? -1 : a > b ? 1 : 0;
  }

  /** Die Werte ohne Doppelte, sortiert; die Liste selbst bleibt unverändert. */
  function eindeutigSortiert(liste) {
    return liste.filter((x, i) => liste.indexOf(x) === i).sort(vergleiche);
  }

  /** Das Kennzeichen, bei einem leeren die Kennung: so heißt ein Bauteil oder Betriebsmittel in Hinweisen und Namenslisten. */
  function kennzeichenOderId(kennzeichen, id) {
    return kennzeichen !== '' ? kennzeichen : id;
  }

  function keinKennungsText(id) {
    return typeof id !== 'string' || id === '';
  }

  /** Die Einträge mit Kennung nach Kennung; bei doppelter Kennung gilt der erste. */
  function nachKennung(eintraege) {
    const karte = new Map();
    eintraege.forEach((x) => {
      if (!keinKennungsText(x.id) && !karte.has(x.id)) karte.set(x.id, x);
    });
    return karte;
  }

  /**
   * Union-Find über Schlüssel, die sich mit `<` vergleichen lassen (Zahlen oder Texte). Die Wurzel einer Menge ist ihr
   * kleinster Schlüssel, die Wurzeln hängen also nicht von der Reihenfolge der Vereinigungen ab.
   */
  function neuerUnionFind() {
    const eltern = new Map();
    const finde = (k) => {
      let wurzelKnoten = k;
      while (eltern.get(wurzelKnoten) !== wurzelKnoten) wurzelKnoten = eltern.get(wurzelKnoten);
      let c = k;
      while (eltern.get(c) !== wurzelKnoten) {
        const weiter = eltern.get(c);
        eltern.set(c, wurzelKnoten);
        c = weiter;
      }
      return wurzelKnoten;
    };
    return {
      fuegeHinzu: (k) => {
        if (!eltern.has(k)) eltern.set(k, k);
      },
      hat: (k) => eltern.has(k),
      schluessel: () => Array.from(eltern.keys()),
      finde: finde,
      vereine: (a, b) => {
        const x = finde(a);
        const y = finde(b);
        if (x === y) return;
        if (x < y) eltern.set(y, x);
        else eltern.set(x, y);
      },
    };
  }

  // ------------------------------------------------------------------
  // Lesen und Prüfen
  // ------------------------------------------------------------------
  function aufRaster(v) {
    return Number.isInteger(v) && v % RASTER === 0 && Math.abs(v) <= GRENZE;
  }

  function istPunkt(p) {
    return Array.isArray(p) && p.length === 2 && Number.isInteger(p[0]) && Number.isInteger(p[1]);
  }

  /** Der Typname eines Bauteils der Bibliothek, „Bauteil“ bei einem unbekannten Typ. */
  function typName(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    return e ? e.name : 'Bauteil';
  }

  /** Ein Symbol mit Typname und Kennung: der Name, wenn das Kennzeichen es nicht von anderen unterscheidet. */
  function symbolName(b) {
    return typName(b) + ' ' + b.id;
  }

  /** Wie ein Bauteil in Meldungen heißt: sein Kennzeichen mit Typname, sonst Typname und Kennung. */
  function bauteilName(b, nr) {
    const bmk = typeof b.bmk === 'string' ? b.bmk.trim() : '';
    if (bmk) return bmk + ' (' + typName(b) + ')';
    if (typeof b.id === 'string' && b.id !== '') return symbolName(b);
    return 'Bauteil Nr. ' + nr;
  }

  function leitungName(l, nr) {
    return typeof l.id === 'string' && l.id !== '' ? 'Leitung ' + l.id : 'Leitung Nr. ' + nr;
  }

  function punktText(p) {
    return '(' + p[0] + ', ' + p[1] + ')';
  }

  function pruefeKennung(id, name, fehler) {
    if (!KENNUNG_SYNTAX.test(id)) {
      fehler.push(name + ': Die Kennung „' + id + '“ darf nur Buchstaben, Ziffern, „_“ und „-“ enthalten.');
    }
  }

  /** Prüft die Kennung eines Bauteils oder einer Leitung; `merke` zählt, dass sie vergeben ist. */
  function pruefeKennungVon(x, name, fehler, merke) {
    if (keinKennungsText(x.id)) {
      fehler.push(name + ': Es fehlt die Kennung (id).');
      return;
    }
    pruefeKennung(x.id, name, fehler);
    merke(x.id);
  }

  /** So viele Zeilen darf eine Zuordnungsliste haben. */
  const MAX_ZUORDNUNGEN = 64;
  const VERHALTEN_DER_ZUORDNUNG = ['schliesser', 'oeffner'];

  /**
   * Was die Zuordnungsliste des Bauteils b (`b.zuordnung`, e ist sein Eintrag in der Bibliothek) unlesbar macht, als Satz,
   * sonst null. Eine Zeile ist { adresse, bmk?, verhalten?, kommentar? }: Adresse des Bauteils, Kennzeichen des
   * Betriebsmittels daran ('' oder fehlend: Zeile ohne Betriebsmittel), nur bei Eingängen sein Schaltverhalten
   * ('schliesser', 'oeffner' oder fehlend: nicht angegeben) und freier Text. Nur Bauteile mit Innenleben haben eine.
   */
  function zuordnungFehler(b, e) {
    if (e === null || e.inneres === null || b.zuordnung === undefined) return null;
    const adressen = e.adressen === null ? [] : e.adressen.eingaenge.concat(e.adressen.ausgaenge);
    const textOderFehlt = (w) => w === undefined || typeof w === 'string';
    const lesbar = (z) => istObjekt(z) && adressen.indexOf(z.adresse) >= 0 && textOderFehlt(z.bmk) && textOderFehlt(z.kommentar) &&
      (z.verhalten === undefined || VERHALTEN_DER_ZUORDNUNG.indexOf(z.verhalten) >= 0);
    if (!Array.isArray(b.zuordnung) || !b.zuordnung.every(lesbar)) return 'Die Zuordnungsliste ist nicht lesbar.';
    if (b.zuordnung.length > MAX_ZUORDNUNGEN) return 'Die Zuordnungsliste darf höchstens ' + MAX_ZUORDNUNGEN + ' Zeilen haben.';
    if (b.zuordnung.some((z) => z.kommentar !== undefined && z.kommentar.length > PlanBibliothek.TEXT_ZEICHEN)) {
      return 'Ein Kommentar der Zuordnungsliste darf höchstens ' + PlanBibliothek.TEXT_ZEICHEN + ' Zeichen lang sein.';
    }
    return null;
  }

  function pruefeBauteil(b, nr, fehler) {
    const name = bauteilName(b, nr);
    const e = PlanBibliothek.eintrag(b.typ);
    if (!e) fehler.push(name + ': Den Bauteiltyp „' + b.typ + '“ gibt es nicht.');
    if (!aufRaster(b.x) || !aufRaster(b.y)) {
      fehler.push(name + ': Die Lage muss aus ganzen Zahlen bestehen, die ' + RASTER_TEXT + '.');
    }
    if (b.dreh !== undefined && PlanBibliothek.DREHUNGEN.indexOf(b.dreh) < 0) {
      fehler.push(name + ': Die Drehung muss 0, 90, 180 oder 270 Grad betragen.');
    }
    if (b.bmk !== undefined && typeof b.bmk !== 'string') fehler.push(name + ': Das Kennzeichen muss ein Text sein.');
    if (b.text !== undefined && typeof b.text !== 'string') fehler.push(name + ': Das Feld „text“ enthält keinen Text.');
    else if (b.text !== undefined && b.text.length > PlanBibliothek.TEXT_ZEICHEN) {
      fehler.push(name + ': Der Text darf höchstens ' + PlanBibliothek.TEXT_ZEICHEN + ' Zeichen lang sein.');
    }
    if (b.anschluesse !== undefined) {
      if (!istObjekt(b.anschluesse)) {
        fehler.push(name + ': Die Anschlussbezeichnungen müssen als Objekt mit Anschluss und Bezeichnung angegeben werden.');
      } else if (Object.keys(b.anschluesse).some((k) => typeof b.anschluesse[k] !== 'string')) {
        fehler.push(name + ': Jede Anschlussbezeichnung muss ein Text sein.');
      }
    }
    if (b.lage !== undefined && !istObjekt(b.lage)) {
      fehler.push(name + ': Die Verschiebung der Beschriftungen muss als Objekt angegeben werden.');
    }
    const zuordnung = zuordnungFehler(b, e);
    if (zuordnung !== null) fehler.push(name + ': ' + zuordnung);
    if (e && e.typ === 'schiene') {
      if (PlanBibliothek.LEITER.indexOf(b.leiter) < 0) {
        fehler.push(name + ': Der Leiter muss L1, L2, L3, N oder PE sein.');
      }
      if (!aufRaster(b.laenge) || b.laenge <= 0) {
        fehler.push(name + ': Die Länge muss eine positive ganze Zahl auf dem Raster von ' + RASTER + ' Pixeln sein (höchstens ' + GRENZE + ').');
      }
      if (b.dreh !== 0) fehler.push(name + ': Eine Schiene liegt waagerecht und lässt sich nicht drehen.');
    }
    if (b.zeit !== undefined && e) {
      if (e.rolle !== 'spule' || e.verzoegerung === null) {
        fehler.push(name + ': Eine Zeit gibt es nur bei einer verzögerten Spule.');
      } else if (typeof b.zeit !== 'number' || !isFinite(b.zeit) || b.zeit <= 0) {
        fehler.push(name + ': Die Zeit muss eine Zahl größer als 0 sein (Sekunden).');
      }
    }
  }

  function pruefePunkte(l, name, fehler) {
    if (!Array.isArray(l.punkte) || l.punkte.length < 2) {
      fehler.push(name + ': Eine Leitung braucht mindestens zwei Punkte.');
      return;
    }
    let heil = true;
    l.punkte.forEach((p, i) => {
      if (!istPunkt(p)) {
        fehler.push(name + ': Punkt Nr. ' + (i + 1) + ' muss aus zwei ganzen Zahlen bestehen.');
        heil = false;
      } else if (!aufRaster(p[0]) || !aufRaster(p[1])) {
        fehler.push(name + ': Der Punkt ' + punktText(p) + ' liegt nicht ' + RASTER_TEXT + '.');
      }
    });
    if (!heil) return;
    for (let i = 1; i < l.punkte.length; i++) {
      const a = l.punkte[i - 1];
      const b = l.punkte[i];
      if (a[0] !== b[0] && a[1] !== b[1]) {
        fehler.push(
          name + ': Die Leitung verläuft schräg von ' + punktText(a) + ' nach ' + punktText(b) +
            '; erlaubt sind nur waagerechte und senkrechte Stücke.'
        );
      }
    }
  }

  // ------------------------------------------------------------------
  // Knotenschlüssel und Enden der Leitungen
  // ------------------------------------------------------------------
  function anschlussSchluessel(id, key) {
    return 'A:' + id + '.' + key;
  }

  function leitungSchluessel(id) {
    return 'L:' + id;
  }

  function schieneSchluessel(id) {
    return 'S:' + id;
  }

  const ENDE_SYNTAX = /^[^.\s]+(\.[^.\s]+)?$/;

  /**
   * Löst ein Ende `von` oder `nach` einer Leitung auf: „Bauteil.Anschluss“, eine Schiene oder eine Leitung. Die
   * Maps sind die Bauteile und Leitungen nach Kennung (siehe `nachKennung`). Liefert { ziel } mit dem Knotenschlüssel
   * des Ziels oder { grund } mit dem Grund, warum es kein Ziel gibt:
   *   unlesbar     kein Text der Form „Name“ oder „Name.Anschluss“
   *   keineSchiene ein Bauteil ohne Anschluss, das keine Schiene ist
   *   unbekannt    weder Bauteil noch Leitung dieses Namens
   *   keinBauteil  das Bauteil vor dem Punkt gibt es nicht (mit `id`)
   *   ohneTyp      das Bauteil hat einen Typ, den die Bibliothek nicht kennt (dafür meldet `lies` schon den Typ)
   *   keinAnschluss das Bauteil hat den Anschluss nicht (mit `bauteil`, `anschluss`, `eintrag`)
   */
  function loeseEnde(wert, bauteileNachId, leitungenNachId) {
    if (typeof wert !== 'string' || !ENDE_SYNTAX.test(wert)) return { grund: 'unlesbar' };
    const punkt = wert.indexOf('.');
    if (punkt < 0) {
      const b = bauteileNachId.get(wert);
      if (b) return b.typ === 'schiene' ? { ziel: schieneSchluessel(wert) } : { grund: 'keineSchiene' };
      return leitungenNachId.has(wert) ? { ziel: leitungSchluessel(wert) } : { grund: 'unbekannt' };
    }
    const id = wert.slice(0, punkt);
    const anschluss = wert.slice(punkt + 1);
    const b = bauteileNachId.get(id);
    if (!b) return { grund: 'keinBauteil', id: id };
    const e = PlanBibliothek.eintrag(b.typ);
    if (!e) return { grund: 'ohneTyp' };
    if (!e.anschluesse.some((a) => a.key === anschluss)) {
      return { grund: 'keinAnschluss', bauteil: b, anschluss: anschluss, eintrag: e };
    }
    return { ziel: anschlussSchluessel(b.id, anschluss) };
  }

  /** Der Satz zu einem Grund aus `loeseEnde`, null wenn dafür an anderer Stelle schon ein Fehler gemeldet wird. */
  function endeSatz(grund, wert, seite, name) {
    const das = seite === 'Ende' ? 'Das Ende' : 'Der Anfang';
    switch (grund.grund) {
      case 'unlesbar':
        return name + ': ' + das + ' der Leitung ist nicht lesbar. Erwartet wird „Bauteil.Anschluss“, der Name einer ' +
          'Schiene oder der Name einer Leitung.';
      case 'keineSchiene':
        return name + ': ' + das + ' „' + wert + '“ ist keine Schiene; ein Bauteil wird mit seinem Anschluss ' +
          'angegeben, zum Beispiel „' + wert + '.o“.';
      case 'unbekannt':
        return name + ': ' + das + ' „' + wert + '“ ist weder ein Bauteil noch eine Leitung des Plans.';
      case 'keinBauteil':
        return name + ': ' + das + ' „' + wert + '“ nennt das Bauteil „' + grund.id + '“, das es im Plan nicht gibt.';
      case 'keinAnschluss': {
        const vorhanden = grund.eintrag.anschluesse.map((a) => a.key).join(', ');
        return name + ': Das Bauteil ' + bauteilName(grund.bauteil, 0) + ' hat keinen Anschluss „' + grund.anschluss + '“' +
          (vorhanden ? ' (vorhanden: ' + vorhanden + ').' : '.');
      }
      default:
        return null;
    }
  }

  /** Prüft ein Ende `von` oder `nach` einer Leitung. */
  function pruefeEnde(wert, seite, name, bauteileNachId, leitungenNachId, fehler) {
    const r = loeseEnde(wert, bauteileNachId, leitungenNachId);
    if (r.ziel !== undefined) return;
    const satz = endeSatz(r, wert, seite, name);
    if (satz !== null) fehler.push(satz);
  }

  function pruefeStrompfade(liste, fehler) {
    const aus = [];
    liste.forEach((s, i) => {
      if (!istObjekt(s)) {
        fehler.push('Strompfadnummer Nr. ' + (i + 1) + ': Es fehlen die Lage x und die Nummer.');
        return;
      }
      if (typeof s.x !== 'number' || !isFinite(s.x) || Math.abs(s.x) > GRENZE || typeof s.nr !== 'string') {
        fehler.push(
          'Strompfadnummer Nr. ' + (i + 1) + ': Die Lage x muss eine Zahl bis ' + GRENZE + ' und die Nummer ein Text sein.'
        );
      }
      aus.push(Object.assign({}, s));
    });
    return aus;
  }

  function normalisiere(b) {
    const n = Object.assign({}, b);
    if (n.dreh === undefined) n.dreh = 0;
    if (n.bmk === undefined) n.bmk = '';
    if (n.anschluesse === undefined) n.anschluesse = {};
    if (n.lage === undefined) n.lage = {};
    return n;
  }

  /** Die Bauteile als normalisierte Kopien; Einträge, die keine Objekte sind, fehlen in der Liste. */
  function liesBauteile(roh, fehler, merke) {
    const gelesen = [];
    roh.forEach((b, i) => {
      const nr = i + 1;
      if (!istObjekt(b)) {
        fehler.push('Bauteil Nr. ' + nr + ' ist kein gültiger Eintrag.');
        return;
      }
      const n = normalisiere(b);
      gelesen.push(n);
      pruefeKennungVon(b, bauteilName(b, nr), fehler, merke);
      pruefeBauteil(n, nr, fehler);
    });
    return gelesen;
  }

  /** Die Leitungen als Kopien; Einträge, die keine Objekte sind, fehlen in der Liste. */
  function liesLeitungen(roh, fehler, merke) {
    const gelesen = [];
    roh.forEach((l, i) => {
      const nr = i + 1;
      if (!istObjekt(l)) {
        fehler.push('Leitung Nr. ' + nr + ' ist kein gültiger Eintrag.');
        return;
      }
      gelesen.push(Object.assign({}, l));
      pruefeKennungVon(l, leitungName(l, nr), fehler, merke);
    });
    return gelesen;
  }

  /** Prüft Punkte oder Enden jeder Leitung; die Enden brauchen die Kennungen aller Bauteile und Leitungen. */
  function pruefeLeitungen(leitungen, bauteileNachId, leitungenNachId, fehler) {
    leitungen.forEach((l, i) => {
      const name = leitungName(l, i + 1);
      if (l.punkte !== undefined) pruefePunkte(l, name, fehler);
      else if (l.von === undefined || l.nach === undefined) {
        fehler.push(name + ': Eine Leitung braucht entweder Punkte oder Anfang und Ende (von und nach).');
      }
      if (l.von !== undefined) pruefeEnde(l.von, 'Anfang', name, bauteileNachId, leitungenNachId, fehler);
      if (l.nach !== undefined) pruefeEnde(l.nach, 'Ende', name, bauteileNachId, leitungenNachId, fehler);
    });
  }

  /**
   * Liest und prüft eine Schaltung.
   *
   *   schaltung  { bauteile: [...], leitungen: [...], strompfade?: [...] }; ein Bauteil hat id, typ, x, y und je nach
   *              Typ dreh, bmk, text, anschluesse, lage, zeit (Spule), leiter und laenge (Schiene) oder inneres und
   *              zuordnung (Bauteil mit Innenleben, siehe zuordnungFehler); eine Leitung hat
   *              id und entweder `punkte` oder `von` und `nach`; ein Strompfad hat x und nr.
   *   Ergebnis   { fehler, bauteile, leitungen, strompfade }
   *     fehler       Sätze zu allem, was ohne Netzbildung auffällt (Fehler des Plans); leer, wenn die Schaltung gültig ist
   *     bauteile     Kopien der Einträge, die Objekte sind, mit den Vorgabewerten dreh 0, bmk '', anschluesse {} und
   *                  lage {}; auch die mit Fehlern. Unbekannte Felder bleiben unverändert.
   *     leitungen    Kopien der Einträge, die Objekte sind
   *     strompfade   Kopien der Einträge, die Objekte sind (auch die mit Fehlern); [] ohne die Liste
   * Eine Kennung gilt über Bauteile und Leitungen hinweg; bei doppelter Kennung gilt für Verweise die erste.
   * Ist `schaltung` kein Objekt, sind alle Listen leer und `fehler` nennt es.
   */
  function lies(schaltung) {
    const fehler = [];
    const ergebnis = { fehler: fehler, bauteile: [], leitungen: [], strompfade: [] };
    if (!istObjekt(schaltung)) {
      fehler.push('Die Schaltung muss ein Objekt mit den Listen „bauteile“ und „leitungen“ sein.');
      return ergebnis;
    }
    if (!Array.isArray(schaltung.bauteile)) fehler.push('Der Schaltung fehlt die Liste „bauteile“.');
    if (!Array.isArray(schaltung.leitungen)) fehler.push('Der Schaltung fehlt die Liste „leitungen“.');
    if (schaltung.strompfade !== undefined && !Array.isArray(schaltung.strompfade)) {
      fehler.push('Die Liste „strompfade“ der Schaltung ist keine Liste.');
    }

    const gesehen = new Set();
    const merke = (id) => {
      if (gesehen.has(id)) fehler.push('Die Kennung „' + id + '“ kommt mehrfach vor.');
      gesehen.add(id);
    };
    ergebnis.bauteile = liesBauteile(Array.isArray(schaltung.bauteile) ? schaltung.bauteile : [], fehler, merke);
    ergebnis.leitungen = liesLeitungen(Array.isArray(schaltung.leitungen) ? schaltung.leitungen : [], fehler, merke);
    // Die Enden werden erst geprüft, wenn alle Kennungen bekannt sind: Eine Leitung darf auf Kennungen zeigen, die
    // weiter hinten in der Liste stehen.
    pruefeLeitungen(ergebnis.leitungen, nachKennung(ergebnis.bauteile), nachKennung(ergebnis.leitungen), fehler);
    if (Array.isArray(schaltung.strompfade)) ergebnis.strompfade = pruefeStrompfade(schaltung.strompfade, fehler);
    return ergebnis;
  }

  // ------------------------------------------------------------------
  // Netzbildung
  // ------------------------------------------------------------------
  function streckeVon(a, b, schluessel) {
    return {
      x1: Math.min(a[0], b[0]),
      y1: Math.min(a[1], b[1]),
      x2: Math.max(a[0], b[0]),
      y2: Math.max(a[1], b[1]),
      k: schluessel,
    };
  }

  function punktAufStrecke(p, s) {
    return p.x >= s.x1 && p.x <= s.x2 && p.y >= s.y1 && p.y <= s.y2;
  }

  /** Zwei Strecken auf derselben Geraden, die ein Stück gemeinsam haben (eine Berührung in einem Punkt zählt nicht). */
  function ueberlappen(s, t) {
    if (s.y1 === s.y2 && t.y1 === t.y2 && s.x1 < s.x2 && t.x1 < t.x2 && s.y1 === t.y1) {
      return Math.max(s.x1, t.x1) < Math.min(s.x2, t.x2);
    }
    if (s.x1 === s.x2 && t.x1 === t.x2 && s.y1 < s.y2 && t.y1 < t.y2 && s.x1 === t.x1) {
      return Math.max(s.y1, t.y1) < Math.min(s.y2, t.y2);
    }
    return false;
  }

  /**
   * Trägt die lesbaren Bauteile in `geo` { punkte, strecken, schienen } und als Knoten in `uf` ein: die Anschlüsse
   * als Punkte, die Schienen als Strecken.
   */
  function sammleBauteile(bauteile, uf, geo) {
    bauteile.forEach((b) => {
      if (keinKennungsText(b.id)) return;
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || !Number.isInteger(b.x) || !Number.isInteger(b.y)) return;
      if (e.typ === 'schiene') {
        if (!Number.isInteger(b.laenge) || b.laenge <= 0) return;
        const k = schieneSchluessel(b.id);
        uf.fuegeHinzu(k);
        geo.schienen.push(b);
        geo.strecken.push(Object.assign({ k: k }, PlanBibliothek.schienenLinie(b)));
        return;
      }
      if (PlanBibliothek.DREHUNGEN.indexOf(b.dreh) < 0) return;
      PlanBibliothek.anschlussLagen(b).forEach((a) => {
        const k = anschlussSchluessel(b.id, a.key);
        uf.fuegeHinzu(k);
        geo.punkte.push({ x: a.x, y: a.y, k: k });
      });
    });
  }

  /** Trägt die Leitungen als Knoten in `uf` ein und ihre Stücke und Endpunkte in `geo`, soweit sie lesbar sind. */
  function sammleLeitungen(leitungen, uf, geo) {
    leitungen.forEach((l) => {
      if (keinKennungsText(l.id)) return;
      const k = leitungSchluessel(l.id);
      uf.fuegeHinzu(k);
      if (!Array.isArray(l.punkte) || l.punkte.length < 2 || !l.punkte.every(istPunkt)) return;
      for (let i = 1; i < l.punkte.length; i++) {
        const a = l.punkte[i - 1];
        const b = l.punkte[i];
        if (a[0] === b[0] || a[1] === b[1]) geo.strecken.push(streckeVon(a, b, k));
      }
      const erster = l.punkte[0];
      const letzter = l.punkte[l.punkte.length - 1];
      geo.punkte.push({ x: erster[0], y: erster[1], k: k });
      geo.punkte.push({ x: letzter[0], y: letzter[1], k: k });
    });
  }

  /** Ein Punkt verbindet sich mit jeder Linie, auf der er liegt. */
  function vereinePunkteMitLinien(geo, uf) {
    geo.punkte.forEach((p) => {
      geo.strecken.forEach((s) => {
        if (punktAufStrecke(p, s)) uf.vereine(p.k, s.k);
      });
    });
  }

  /** Anschlüsse auf demselben Rasterpunkt sind verbunden. */
  function vereineAnschluesseAmPunkt(punkte, uf) {
    const amPunkt = new Map();
    punkte.forEach((p) => {
      if (p.k.charAt(0) !== 'A') return;
      const ort = p.x + ',' + p.y;
      if (amPunkt.has(ort)) uf.vereine(amPunkt.get(ort), p.k);
      else amPunkt.set(ort, p.k);
    });
  }

  /** Leitungen und Schienen, die ein Stück übereinanderliegen, sind verbunden; bloßes Kreuzen verbindet nicht. */
  function vereineUeberlappende(strecken, uf) {
    for (let i = 0; i < strecken.length; i++) {
      for (let j = i + 1; j < strecken.length; j++) {
        if (ueberlappen(strecken[i], strecken[j])) uf.vereine(strecken[i].k, strecken[j].k);
      }
    }
  }

  /** Die Enden `von` und `nach` einer Leitung verbinden logisch, auch ohne gemeinsame Geometrie. */
  function vereineEnden(bauteileNachId, leitungenNachId, uf) {
    leitungenNachId.forEach((l, id) => {
      [l.von, l.nach].forEach((wert) => {
        if (wert === undefined) return;
        const ziel = loeseEnde(wert, bauteileNachId, leitungenNachId).ziel;
        if (ziel !== undefined && uf.hat(ziel)) uf.vereine(leitungSchluessel(id), ziel);
      });
    });
  }

  /** Das Feld des Ergebnisses von `bildeNetze` zu der Art eines Knotenschlüssels. */
  const FELD_DER_ART = { A: 'anschluss', L: 'leitung', S: 'schiene' };

  /** Die Netznummern in der Reihenfolge der sortierten Schlüssel; `leiter` bleibt leer. */
  function nummeriere(uf) {
    const ergebnis = { anzahl: 0, anschluss: ohnePrototyp(), leitung: ohnePrototyp(), schiene: ohnePrototyp(), leiter: [] };
    const nummer = new Map();
    uf.schluessel().sort(vergleiche).forEach((k) => {
      const w = uf.finde(k);
      if (!nummer.has(w)) nummer.set(w, nummer.size);
      const feld = FELD_DER_ART[k.charAt(0)];
      ergebnis[feld][k.slice(2)] = nummer.get(w);
    });
    ergebnis.anzahl = nummer.size;
    return ergebnis;
  }

  /** Je Netz die Leiter der Schienen darin, sortiert und ohne Doppelte. */
  function leiterJeNetz(netze, schienen) {
    const leiter = [];
    for (let n = 0; n < netze.anzahl; n++) leiter.push([]);
    schienen.forEach((b) => {
      if (PlanBibliothek.LEITER.indexOf(b.leiter) < 0) return;
      const n = netze.schiene[b.id];
      leiter[n].push(b.leiter);
    });
    return leiter.map(eindeutigSortiert);
  }

  /**
   * Die Netze eines gelesenen Plans (Ergebnis von lies), Form wie bei `netze`. Hängt weder von der Reihenfolge der
   * Bauteile noch der Leitungen ab: Die Netznummern folgen der sortierten Reihenfolge der Schlüssel.
   */
  function bildeNetze(gelesen) {
    const uf = neuerUnionFind();
    const geo = { punkte: [], strecken: [], schienen: [] };
    sammleBauteile(gelesen.bauteile, uf, geo);
    sammleLeitungen(gelesen.leitungen, uf, geo);
    vereinePunkteMitLinien(geo, uf);
    vereineAnschluesseAmPunkt(geo.punkte, uf);
    vereineUeberlappende(geo.strecken, uf);
    vereineEnden(nachKennung(gelesen.bauteile), nachKennung(gelesen.leitungen), uf);
    const netze = nummeriere(uf);
    netze.leiter = leiterJeNetz(netze, geo.schienen);
    return netze;
  }

  function netze(schaltung) {
    return bildeNetze(lies(schaltung));
  }

  // ------------------------------------------------------------------
  // Zweige (Strompfade)
  // ------------------------------------------------------------------
  /** Die waagerechte Ausdehnung { id, x1, x2 } der Anschlüsse eines gelesenen Bauteils; null, wenn es zu keinem Zweig gehört. */
  function anschlussAusdehnung(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    if (!e || e.anschluesse.length === 0 || e.inneres !== null || keinKennungsText(b.id)) return null;
    if (typeof b.x !== 'number' || typeof b.y !== 'number' || !isFinite(b.x) || !isFinite(b.y)) return null;
    if (PlanBibliothek.DREHUNGEN.indexOf(b.dreh) < 0) return null;
    const xs = PlanBibliothek.anschlussLagen(b).map((a) => a.x);
    return { id: b.id, x1: Math.min.apply(null, xs), x2: Math.max.apply(null, xs) };
  }

  function zweige(schaltung) {
    const liste = lies(schaltung).bauteile.map(anschlussAusdehnung).filter((a) => a !== null);
    liste.sort((a, b) => a.x1 - b.x1 || a.x2 - b.x2 || vergleiche(a.id, b.id));
    const aus = [];
    liste.forEach((a) => {
      const letzter = aus.length > 0 ? aus[aus.length - 1] : null;
      if (letzter !== null && a.x1 <= letzter.x2) {
        letzter.x2 = Math.max(letzter.x2, a.x2);
        letzter.bauteile.push(a.id);
      } else {
        aus.push({ nr: String(aus.length + 1), x1: a.x1, x2: a.x2, bauteile: [a.id] });
      }
    });
    aus.forEach((z) => z.bauteile.sort(vergleiche));
    return aus;
  }

  // ------------------------------------------------------------------
  // Bauteile mit Innenleben
  // ------------------------------------------------------------------
  const INNERES = new Map();
  const FREIWILLIG = ['pruefform', 'zeitAenderungen', 'klemmen', 'umfang', 'werte', 'laeuftAb', 'uhren', 'naechsterSchaltpunkt', 'uhrGraph'];

  /** Innere Zustände sind JSON-Werte; eine Kopie hält sie von dem Wert fern, den die Komponente verändern darf. */
  function kopiereJson(wert) {
    return wert === undefined ? undefined : JSON.parse(JSON.stringify(wert));
  }

  function nullen(n) {
    const liste = [];
    for (let i = 0; i < n; i++) liste.push(0);
    return liste;
  }

  /**
   * Meldet das Verhalten eines Bauteils mit Innenleben an (docs/adr/0020-editoren-sind-komponenten.md). Die Bibliothek
   * nennt es mit dem Feld `inneres` einer Zeile. Alle Funktionen sind rein und sehen nie etwas anderes als ihre
   * Argumente: keine Uhr, kein Zufall. Zustände sind undurchsichtige JSON-Werte; der Kern gibt der Komponente immer
   * eine Kopie.
   *
   *   erzeuge(daten)         daten ist `bauteil.inneres` des Plans (zum Beispiel die Schaltung eines Logikprogramms).
   *                          Fehlt es (undefined), gilt das leere Innenleben, und das ist kein Fehler.
   *                          → { fehler?: [Sätze], zustand }. Einmal je Bauteil beim Übersetzen. Die Einträge von
   *                          `fehler` (darf fehlen) werden Fehler des Plans; der Kern setzt den Namen des Bauteils
   *                          davor und liest `fehler` vor `zustand`. Ohne Fehler muss `zustand` da sein. Eine Ausnahme
   *                          ist ein Programmierfehler der Komponente und wird nicht abgefangen.
   *                          Mit `zeit: true` im Ergebnis hat dieses Innenleben Zeit: Der Kern gibt `schritt` dann die Umwelt,
   *                          fragt `ereignisse` ab und braucht `laeuftAb`.
   *   schritt(zustand, ein, umwelt?)  ein[i] = 0 oder 1: „Eingangsklemme i ist erregt“. → { zustand, aus: [0 oder 1 je
   *                          Ausgang], stabil? }. Der Kern ruft es in jedem Durchlauf, solange das Bauteil versorgt ist,
   *                          auch wenn sich nichts geändert hat: Dieselben Eingänge im selben Zustand müssen
   *                          denselben Zustand und dieselben Ausgänge ergeben (was die Komponente sich merken muss,
   *                          etwa die letzten Eingänge für Flankenerkennung, liegt in ihrem Zustand), sonst kommt der
   *                          Plan nie zur Ruhe. Nur `stabil: false` zählt: Das Bauteil ist mit seiner Rechnung nicht
   *                          fertig; der Durchlauf zählt dann als „etwas hat geschaltet“. Ein Bauteil, das
   *                          `stabil: false` meldet, muss dabei seinen `schluessel` ändern: Der Kern erkennt Schwingen
   *                          daran, dass ein Zustand der Anlage (mit den Schlüsseln aller Bauteile) wiederkehrt; bleibt
   *                          der Schlüssel gleich, meldet er Schwingen. Ein Ergebnis ohne `zustand` oder mit einer
   *                          falschen Zahl von Ausgängen ist ein Programmierfehler.
   *   schluessel(zustand)    → Text; zwei Zustände mit gleichem Schlüssel sind für die Suche der Bewertung gleich.
   *   ereignisse(zustand)    → Liste ausstehender Zeitereignisse [{ b, kennung, frist (Laufzeit in ms), art }] in der
   *                          Reihenfolge der Bausteine, [] wenn es keine gibt. Der Kern ruft sie nur bei einem Innenleben
   *                          mit Zeit auf.
   *   laeuftAb(zustand, b, umwelt)   (nur mit Zeit) → { zustand }: das ausstehende Ereignis mit dem `b` läuft ab; was
   *                          daraus folgt, rechnet der nächste `schritt`.
   *   uhren(zustand, kalenderMs)     (darf fehlen) zustand ist der aus `erzeuge` → [0 oder 1 je Schaltuhr]; ohne diese
   *                          Funktion hat das Innenleben keine Schaltuhr.
   *   naechsterSchaltpunkt(zustand, kalenderMs)   (mit `uhren`) → { bei, werte, impuls } oder null.
   *   uhrGraph(zustaende)    (mit `uhren`) zustaende sind die aus `erzeuge` aller Bauteile mit diesem Verhalten →
   *                          { starts: [[Werte je Zustand]], folgen: { Schlüssel: [{ werte, impuls }] } }, alle wie
   *                          `starts` je Zustand eine Liste; Schlüssel: die Listen je `join('')`, mit „,“ verbunden.
   *   zeitAenderungen(daten) (darf fehlen) daten wie bei `erzeuge` → wie zeitAenderungenInneres
   *   pruefform(daten)       (darf fehlen) daten wie bei `erzeuge` → JSON-Wert, der für zwei Innenleben gleich ist, wenn
   *                          sie sich nur in etwas unterscheiden, was `erzeuge` nicht liest (die Lage eines Bausteins).
   *                          Muss auch zu Daten, die `erzeuge` ablehnt, einen Wert liefern; sie wirft nie.
   *   klemmen(zustand)       (darf fehlen) Für ein Bauteil mit einem Programm, das Lernende schreiben: wie die Klemmen darin
   *                          heißen und was es mit ihnen tut. zustand ist der aus `erzeuge`. → { leer, eingaenge: [{ name,
   *                          verwendet }], ausgaenge: [{ name, angesteuert }] }, in der Reihenfolge der Bibliothek. leer: Es
   *                          gibt kein Programm; verwendet: Es liest den Eingang; angesteuert: Etwas darin bestimmt den
   *                          Ausgang. Nur damit nennen Hinweise und Gegenbeispiele die Klemmen; am Verhalten ändert es nichts.
   *   umfang(daten)          (darf fehlen) daten wie bei `erzeuge` → { lesbar, text }: ein Text für den Editor, wie groß das
   *                          Innenleben ist, und ob `erzeuge` es überhaupt lesen kann; sie wirft nie.
   *   werte(daten, zustand, ein)  (darf fehlen) daten wie bei `erzeuge`, zustand ein Zustand dieses Innenlebens, ein die
   *                          Eingänge dazu → { name: 0 oder 1 }: die Signale darin, benannt wie im Programm, für eine Anzeige.
   *
   * Ein Name ohne Text, ein bereits angemeldeter Name, eine fehlende Pflichtfunktion, ein Feld `pruefform`, `klemmen`,
   * `umfang` oder `werte`, das keine Funktion ist, und eine Beschreibung mit einer falschen Zahl von Klemmen sind Programmierfehler.
   */
  function registriereInneres(name, verhalten) {
    if (typeof name !== 'string' || name === '') throw new Error('PlanSim: Der Name eines Innenlebens muss ein Text sein.');
    ['erzeuge', 'schritt', 'schluessel', 'ereignisse'].forEach((f) => {
      if (!verhalten || typeof verhalten[f] !== 'function') {
        throw new Error('PlanSim: Dem Innenleben „' + name + '“ fehlt die Funktion „' + f + '“.');
      }
    });
    FREIWILLIG.forEach((f) => {
      if (verhalten[f] !== undefined && typeof verhalten[f] !== 'function') {
        throw new Error('PlanSim: „' + f + '“ des Innenlebens „' + name + '“ muss eine Funktion sein.');
      }
    });
    if (INNERES.has(name)) throw new Error('PlanSim: Das Innenleben „' + name + '“ ist bereits angemeldet.');
    INNERES.set(name, {
      erzeuge: verhalten.erzeuge,
      schritt: verhalten.schritt,
      schluessel: verhalten.schluessel,
      ereignisse: verhalten.ereignisse,
      ...Object.fromEntries(FREIWILLIG.map((f) => [f, verhalten[f] ])),
    });
  }

  /** Das angemeldete Verhalten zum Typ eines Bauteils, undefined ohne Innenleben oder ohne Anmeldung. */
  function angemeldetesVerhalten(bauteil) {
    const e = PlanBibliothek.eintrag(bauteil.typ);
    return e !== null && e.inneres !== null ? INNERES.get(e.inneres) : undefined;
  }

  function umfangInneres(bauteil) {
    const v = angemeldetesVerhalten(bauteil);
    return v === undefined || v.umfang === undefined ? null : v.umfang(kopiereJson(bauteil.inneres));
  }

  function werteInneres(bauteil, anzeige) {
    const v = angemeldetesVerhalten(bauteil);
    const innen = anzeige.innenleben[bauteil.id];
    if (v === undefined || v.werte === undefined || innen === undefined || !innen.versorgt) return null;
    return v.werte(kopiereJson(bauteil.inneres), kopiereJson(anzeige.inneres[bauteil.id].zustand), innen.ein.slice());
  }

  function pruefformInneres(bauteil) {
    const v = angemeldetesVerhalten(bauteil);
    return v === undefined || v.pruefform === undefined ? bauteil.inneres : v.pruefform(kopiereJson(bauteil.inneres));
  }

  /**
   * Die Änderungen der Zeiten im Innenleben, an denen die Prüfung der Aufgabe misst, ob eine Anforderung sie bemerkt:
   * je { id, wo, meldung (Anfang des Satzes), varianten: [{ inneres (geändert), name }] } (siehe
   * ElektroZeitablauf.unbemerktSatz); [] ohne Zeiten.
   */
  function zeitAenderungenInneres(bauteil) {
    const v = angemeldetesVerhalten(bauteil);
    return v === undefined || v.zeitAenderungen === undefined ? [] : v.zeitAenderungen(kopiereJson(bauteil.inneres));
  }

  function pruefformZuordnung(bauteil) {
    const e = PlanBibliothek.eintrag(bauteil.typ);
    if (e === null || e.inneres === null) return null;
    if (zuordnungFehler(bauteil, e) !== null) return ['ungueltig', bauteil.zuordnung];
    // Das Schaltverhalten an einem Ausgang liest niemand.
    const verhalten = (z) => (z.verhalten !== undefined && e.adressen.eingaenge.indexOf(z.adresse) >= 0 ? z.verhalten : null);
    return (bauteil.zuordnung || []).filter((z) => PlanBibliothek.kennzeichenSchluessel(z.bmk) !== '')
      .map((z) => [z.adresse, PlanBibliothek.kennzeichenSchluessel(z.bmk), verhalten(z)])
      .sort((x, y) => vergleiche(JSON.stringify(x), JSON.stringify(y)));
  }

  /** Das Verhalten zu einem Bauteil der Anlage; fehlt es in dieser Umgebung, ist das ein Programmierfehler. */
  function verhaltenVon(c) {
    const v = INNERES.get(c.verhalten);
    if (!v) throw new Error('PlanSim: Das Innenleben „' + c.verhalten + '“ ist in dieser Umgebung nicht angemeldet.');
    return v;
  }

  function pruefeSchrittErgebnis(c, r) {
    const gut = istObjekt(r) && r.zustand !== undefined && Array.isArray(r.aus) && r.aus.length === c.ausgaenge.length;
    if (!gut) {
      throw new Error(
        'PlanSim: Das Innenleben von ' + c.bezeichnung + ' muss { zustand, aus } mit ' + c.ausgaenge.length +
          ' Ausgängen liefern.'
      );
    }
  }

  /** Die Bauteile mit gültiger Kennung und Bibliothekseintrag, auf deren Eintrag `passt` zutrifft. */
  function bauteileMit(bauteile, passt) {
    return bauteile.filter((b) => {
      if (keinKennungsText(b.id)) return false;
      const e = PlanBibliothek.eintrag(b.typ);
      return e !== null && passt(e);
    });
  }

  /**
   * Ruft `erzeuge` für das Bauteil b und prüft das Ergebnis. Liefert das Ergebnis oder null, wenn es Fehler des Plans
   * gibt (sie stehen dann in `fehler`).
   */
  function erzeugeInneres(verhalten, b, name, fehler) {
    const r = verhalten.erzeuge(kopiereJson(b.inneres));
    if (!istObjekt(r)) {
      fehler.push(name + ': Das Innenleben liefert kein Ergebnis mit fehler und zustand.');
      return null;
    }
    const meldungen = Array.isArray(r.fehler) ? r.fehler : [];
    meldungen.forEach((m) => fehler.push(name + ': ' + m));
    if (meldungen.length > 0) return null;
    if (r.zustand === undefined) {
      fehler.push(name + ': Das Innenleben liefert keinen Anfangszustand.');
      return null;
    }
    return r;
  }

  /** Ob an dem Netz mehr hängt als ein einzelner Anschluss: ein weiterer oder eine Schiene. -1 ist kein Netz. */
  function istAngeschlossen(anlage, netz) {
    return netz >= 0 && (anlage.netzAnschluesse[netz].length >= 2 || anlage.netze.leiter[netz].length > 0);
  }

  /** Trägt in den Eintrag c ein, was sein Verhalten über die Klemmen sagt, und was im Plan daran angeschlossen ist. */
  function beschreibeKlemmen(verhalten, c, anlage) {
    if (verhalten.klemmen === undefined) return;
    const k = verhalten.klemmen(kopiereJson(c.start));
    if (k.eingaenge.length !== c.eingaenge.length || k.ausgaenge.length !== c.ausgaenge.length) {
      throw new Error('PlanSim: Das Innenleben von ' + c.bezeichnung + ' beschreibt nicht jede seiner Klemmen.');
    }
    const belegt = (netz) => istAngeschlossen(anlage, netz);
    c.klemmen = {
      leer: k.leer,
      eingaenge: k.eingaenge.map((x, i) => ({ name: x.name, verwendet: x.verwendet, angeschlossen: belegt(c.eingaenge[i]) })),
      ausgaenge: k.ausgaenge.map((x, i) => ({ name: x.name, angesteuert: x.angesteuert, angeschlossen: c.ausgaenge[i].filter(belegt).length })),
    };
  }

  function programmHinweise(c) {
    if (c.klemmen === undefined) return [];
    const wer = c.bezeichnung;
    const alle = c.klemmen.ausgaenge.map((x, i) => i);
    if (c.klemmen.leer) return [{ text: 'Das Programm von ' + wer + ' ist leer.', ausgaenge: alle }];
    const saetze = [];
    const melde = (namen, satz, ausgaenge) => {
      if (namen.length > 0) saetze.push({ text: satz(undListe(namen), namen.length === 1), ausgaenge: ausgaenge });
    };
    const ein = (passt) => c.klemmen.eingaenge.filter(passt).map((x) => x.name);
    const aus = (passt) => alle.filter((i) => passt(c.klemmen.ausgaenge[i]));
    const namen = (liste) => liste.map((i) => c.klemmen.ausgaenge[i].name);
    melde(ein((x) => x.verwendet && !x.angeschlossen), (n) => (
      'Das Programm von ' + wer + ' verwendet ' + n + ', an ' + n + ' ist nichts angeschlossen.'), []);
    melde(ein((x) => !x.verwendet && x.angeschlossen), (n) => (
      'An ' + n + ' von ' + wer + ' ist etwas angeschlossen, das Programm verwendet ' + n + ' nicht.'), []);
    const ungesteuert = aus((x) => !x.angesteuert && x.angeschlossen > 0);
    melde(namen(ungesteuert), (n) => (
      'An ' + n + ' von ' + wer + ' ist etwas angeschlossen, das Programm steuert ' + n + ' nicht an.'), ungesteuert);
    melde(namen(aus((x) => x.angesteuert && x.angeschlossen === 0)), (n) => (
      'Das Programm von ' + wer + ' steuert ' + n + ' an, an ' + n + ' ist nichts angeschlossen.'), []);
    melde(namen(aus((x) => x.angesteuert && x.angeschlossen === 1)), (n, eins) => (
      'Das Programm von ' + wer + ' steuert ' + n + ' an, an ' + n + ' ist ' + (eins ? '' : 'jeweils ') +
        'nur eine der beiden Klemmen angeschlossen.'), []);
    return saetze;
  }

  /** Der Eintrag in `anlage.inneres` zu dem Bauteil b mit dem Eintrag e der Bibliothek; `erster` s. `uebersetze`. */
  function innenlebenDerAnlage(b, e, start, erster, anlage, zweigeDesPlans) {
    const kennzeichen = kennzeichenVon(b.bmk);
    const bt = anlage.bauteile.find((x) => x.id === b.id);
    const netz = (key) => (bt && bt.netze[key] !== undefined ? bt.netze[key] : -1);
    return {
      id: b.id,
      verhalten: e.inneres,
      bezeichnung: kennzeichen !== '' ? kennzeichen : nameOhneKennzeichen(e.name, b.id, zweigeDesPlans()),
      start: start,
      erster: erster,
      leiter: netz(e.versorgung.leiter),
      neutral: netz(e.versorgung.neutral),
      eingaenge: e.eingaenge.map(netz),
      ausgaenge: e.ausgaenge.map((p) => [netz(p[0]), netz(p[1])]),
    };
  }

  /**
   * Trägt die Bauteile mit Innenleben der Anlage, nach Kennung sortiert, in `anlage.inneres` ein. Ein unbekannter Name
   * und jeder Eintrag von `fehler` aus `erzeuge` ist ein Fehler des Plans.
   */
  function uebersetzeInneres(g, anlage, fehler, zweigeDesPlans) {
    let erster = 0;
    bauteileMit(g.bauteile, (e) => e.inneres !== null)
      .sort(nachId)
      .forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        const name = bauteilName(b, 0);
        const v = INNERES.get(e.inneres);
        if (!v) {
          fehler.push(name + ': Das Innenleben „' + e.inneres + '“ ist nicht bekannt.');
          return;
        }
        const r = erzeugeInneres(v, b, name, fehler);
        if (r === null) return;
        const c = innenlebenDerAnlage(b, e, r.zustand, erster, anlage, zweigeDesPlans);
        if (r.zeit === true) {
          if (v.laeuftAb === undefined) throw new Error('PlanSim: Dem Innenleben „' + e.inneres + '“ mit Zeit fehlt „laeuftAb“.');
          c.zeit = true;
          c.lage = [b.x, b.y];
        }
        beschreibeKlemmen(v, c, anlage);
        programmHinweise(c).forEach((s) => anlage.hinweise.push(s.text));
        anlage.inneres.push(c);
        erster += e.ausgaenge.length;
      });
  }

  /** Die Ausgänge aller Bauteile mit Innenleben hintereinander, 0/1, wie sie der (geprüfte) Zustand z hält. */
  function ausgaengeFlach(anlage, z) {
    const aus = [];
    anlage.inneres.forEach((c) => {
      const e = z.inneres[c.id];
      for (let k = 0; k < c.ausgaenge.length; k++) aus.push(e.aus[k]);
    });
    return aus;
  }

  // ------------------------------------------------------------------
  // Übersetzung in eine Anlage
  // ------------------------------------------------------------------
  const SCHUTZ = ['sicherung', 'leitungsschutzschalter', 'motorschutzschalter', 'motorschutzrelais'];
  const SPULENGETRIEBEN = ['schuetz', 'zeitrelais_anzug', 'zeitrelais_abfall'];

  /** Wie die Art eines Betriebsmittels in Hinweisen heißt, mit unbestimmtem Artikel. */
  const ARTNAMEN = {
    taster: 'ein Taster',
    schalter: 'ein Schalter',
    not_halt: 'ein Not-Halt',
    grenztaster: 'ein Grenztaster',
    naeherungsschalter: 'ein Näherungsschalter',
    sicherung: 'eine Sicherung',
    leitungsschutzschalter: 'ein Leitungsschutzschalter',
    motorschutzschalter: 'ein Motorschutzschalter',
    motorschutzrelais: 'ein Motorschutzrelais',
    schuetz: 'ein Schütz',
    zeitrelais_anzug: 'ein anzugverzögertes Zeitrelais',
    zeitrelais_abfall: 'ein abfallverzögertes Zeitrelais',
    leuchte: 'eine Leuchte',
    motor3: 'ein Drehstrommotor mit drei Klemmen',
    motor6: 'ein Drehstrommotor mit sechs Klemmen',
    logo: 'eine LOGO! 230RCE',
  };

  function artName(art) {
    return Object.prototype.hasOwnProperty.call(ARTNAMEN, art) ? ARTNAMEN[art] : 'ein Betriebsmittel „' + art + '“';
  }

  /** Mehrere Namen als Aufzählung mit „und“. */
  function undListe(namen) {
    return namen.length < 2 ? namen.join('') : namen.slice(0, -1).join(', ') + ' und ' + namen[namen.length - 1];
  }

  /** Mehrere Namen als Aufzählung mit „oder“. */
  function oderListe(namen) {
    return namen.length < 2 ? namen.join('') : namen.slice(0, -1).join(', ') + ' oder ' + namen[namen.length - 1];
  }

  /** Die Arten, mit denen ein Eintrag der Aufgabe als vorhanden gilt: die geforderte, dann die weiteren, ohne Doppelte. */
  function zulaessigeArten(eintrag) {
    const weitere = Array.isArray(eintrag.auch_zulaessig) ? eintrag.auch_zulaessig : [];
    return [eintrag.art].concat(weitere).filter((art, i, alle) => alle.indexOf(art) === i);
  }

  /** Die Art als Name in Sätzen, ohne Artikel und ohne die Verzögerung: „Schütz“, „Zeitrelais“. */
  function kurzName(art) {
    const text = artName(art).replace(/^eine? /, '').replace(/^(anzug|abfall)verzögertes /, '');
    return text.charAt(0).toUpperCase() + text.slice(1);
  }

  /** Wie das Bauteil mit der Kennung id ohne Kennzeichen in Sätzen heißt: was es ist und in welchem der Zweige es steht. */
  function nameOhneKennzeichen(was, id, zweigeDesPlans) {
    const zweig = zweigeDesPlans.find((z) => z.bauteile.indexOf(id) >= 0);
    return zweig === undefined ? was + ' ohne Kennzeichen' : was + ' in Strompfad ' + zweig.nr;
  }

  /** Das Kennzeichen ohne umgebende Leerzeichen und ohne ein führendes „-“ (DIN EN 81346 schreibt es so). */
  const kennzeichenVon = PlanBibliothek.kennzeichenSchluessel;

  function nachId(a, b) {
    return vergleiche(a.id, b.id);
  }

  /**
   * Ordnet die Symbole der Plan-Bauteile ihren Kennzeichen zu. Ein Kontakt ohne Kennzeichen gehört zu keinem
   * Betriebsmittel. Ein Hauptsymbol ohne Kennzeichen ist ein Betriebsmittel für sich (`anonym`):
   * Was gezeichnet und verdrahtet ist, muss wirken, bevor es beschriftet ist. Die namenlosen stehen nach ihrer Lage im Plan
   * von links nach rechts: Ihre Reihenfolge entscheidet über Texte des Berichts, und eine Kennung sagt dort niemandem etwas.
   * Liefert { gruppen: Map Kennzeichen → { kennzeichen, haupt: [Bauteile], abhaengige: [Bauteile] }, anonym: [Gruppen
   * mit anonymId] }; `haupt` und `abhaengige` sind nach id sortiert.
   */
  function gruppiere(bauteile) {
    const gruppen = new Map();
    const anonym = [];
    bauteile.slice().sort(nachId).forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || e.rolle === 'quelle' || e.rolle === 'text') return;
      const k = kennzeichenVon(b.bmk);
      if (k === '') {
        if (e.antrieb !== null) anonym.push({ kennzeichen: '', anonymId: b.id, haupt: [b], abhaengige: [] });
        return;
      }
      if (!gruppen.has(k)) gruppen.set(k, { kennzeichen: k, haupt: [], abhaengige: [] });
      const g = gruppen.get(k);
      if (e.antrieb !== null) g.haupt.push(b);
      else g.abhaengige.push(b);
    });
    const lage = (g) => g.haupt[0];
    anonym.sort((a, b) => lage(a).x - lage(b).x || lage(a).y - lage(b).y || nachId(lage(a), lage(b)));
    return { gruppen: gruppen, anonym: anonym };
  }

  /** Mehrere Hauptsymbole unter einem Kennzeichen sind nur bei gleicher Hand- oder Sensorbetätigung erlaubt. */
  function pruefeHauptsymbole(g, fehler) {
    if (g.haupt.length < 2) return;
    const antrieb = PlanBibliothek.eintrag(g.haupt[0].typ).antrieb;
    const gleich = g.haupt.every((b) => PlanBibliothek.eintrag(b.typ).antrieb === antrieb);
    if (gleich && HAND_UND_SENSOR.indexOf(antrieb) >= 0) return;
    fehler.push(
      g.kennzeichen + ': Dieses Kennzeichen steht an mehreren Betriebsmitteln (' + g.haupt.map(symbolName).join(', ') +
        '). Ein Kennzeichen darf nur ein Betriebsmittel bezeichnen; mehrere Kontakte eines Tasters sind erlaubt.'
    );
  }

  function listeFuer(antrieb) {
    if (HAND_UND_SENSOR.indexOf(antrieb) >= 0) return 'bet';
    if (SCHUTZ.indexOf(antrieb) >= 0) return 'ausg';
    if (SPULENGETRIEBEN.indexOf(antrieb) >= 0) return 'an';
    return null;
  }

  /** Der Antrieb des ersten Hauptsymbols einer Gruppe, null ohne Hauptsymbol. */
  function planArtVon(g) {
    return g.haupt.length > 0 ? PlanBibliothek.eintrag(g.haupt[0].typ).antrieb : null;
  }

  /** Das Betriebsmittel zu einer Gruppe; art ist die Art der Aufgabe oder bei einem fremden die des Plans. */
  function betriebsmittelVon(g, art, aufgabeEintrag, fremd, abwesend) {
    const erster = g.haupt.length > 0 ? PlanBibliothek.eintrag(g.haupt[0].typ) : null;
    const bm = {
      kennzeichen: g.kennzeichen,
      anonymId: g.anonymId === undefined ? null : g.anonymId,
      art: art,
      planArt: planArtVon(g),
      haupt: g.haupt.map((b) => b.id),
      abhaengige: g.abhaengige.map((b) => b.id),
      abwesend: abwesend,
      fremd: fremd,
      hilfskontakte: erster ? erster.hilfskontakte : null,
      liste: null,
      platz: -1,
    };
    if (aufgabeEintrag) {
      if (typeof aufgabeEintrag.text === 'string') bm.text = aufgabeEintrag.text;
      if (typeof aufgabeEintrag.zeit === 'number') bm.zeit = aufgabeEintrag.zeit;
    }
    return bm;
  }

  /** Der Hinweis, warum das Betriebsmittel der Aufgabe mit den zulässigen Arten `arten` im Plan nicht vorkommt (Gruppe g, Art planArt). */
  function abweichungsHinweis(kennzeichen, arten, g, planArt) {
    if (planArt !== null) {
      return kennzeichen + ' ist in der Aufgabe ' + oderListe(arten.map(artName)) + ', im Plan ' + artName(planArt) + '.';
    }
    if (g.abhaengige.length > 0) return kennzeichen + ' fehlt im Plan: Es gibt nur Kontakte mit diesem Kennzeichen.';
    return kennzeichen + ' fehlt im Plan.';
  }

  /**
   * Die Betriebsmittel, die die Aufgabe nennt, in der Reihenfolge der Aufgabe; ein Kennzeichen zählt nur einmal. Hat
   * der Plan kein Hauptsymbol mit dem Kennzeichen, dessen Art zulässig ist oder der geforderten entspricht
   * (PlanBibliothek.entspricht), ist das Betriebsmittel abwesend und `hinweise` nennt es. Die Kennzeichen kommen in `beruehrt`.
   */
  function betriebsmittelDerAufgabe(eintraege, gruppen, beruehrt, hinweise) {
    const liste = [];
    eintraege.forEach((a) => {
      const kennzeichen = kennzeichenVon(a && a.kennzeichen);
      if (kennzeichen === '' || beruehrt.has(kennzeichen)) return;
      beruehrt.add(kennzeichen);
      const g = gruppen.get(kennzeichen) || { kennzeichen: kennzeichen, haupt: [], abhaengige: [] };
      const planArt = planArtVon(g);
      const arten = zulaessigeArten(a);
      const passt = planArt !== null
        && (arten.indexOf(planArt) >= 0 || PlanBibliothek.entspricht(planArt, a.art));
      if (!passt) hinweise.push(abweichungsHinweis(kennzeichen, arten, g, planArt));
      const bm = betriebsmittelVon(g, a.art, a, false, !passt);
      if (arten.length > 1) bm.auchZulaessig = arten.slice(1);
      // Steht unter dem Kennzeichen etwas anderes, braucht die Rückmeldung den Satz dazu beim Betriebsmittel.
      if (!passt && (planArt !== null || g.abhaengige.length > 0)) bm.abweichung = hinweise[hinweise.length - 1];
      liste.push(bm);
    });
    return liste;
  }

  /**
   * Die Betriebsmittel des Plans, die die Aufgabe nicht nennt: erst die mit Kennzeichen, danach die namenlosen
   * (nach ihrer Lage). Sie gelten als fremd, wenn es eine Aufgabe gibt (`mitAufgabe`).
   */
  function fremdeBetriebsmittel(gruppen, anonym, beruehrt, mitAufgabe) {
    const benannt = Array.from(gruppen.keys())
      .filter((k) => !beruehrt.has(k))
      .sort(vergleiche)
      .map((k) => gruppen.get(k))
      // Kontakte allein, deren Kennzeichen niemand bezeichnet, bleiben in Ruhelage und sind kein Betriebsmittel.
      .filter((g) => g.haupt.length > 0);
    return benannt.concat(anonym).map((g) => betriebsmittelVon(g, planArtVon(g), null, mitAufgabe, false));
  }

  /**
   * Gleicht den Plan mit der Aufgabe ab (`aufgabe` darf null sein). Liefert die Liste der Betriebsmittel in fester
   * Reihenfolge: erst die der Aufgabe, dann die fremden nach Kennzeichen, dann die namenlosen. `hinweise` bekommt
   * Sätze für Lehrkräfte und Lernende. Betriebsmittel, die die Aufgabe nicht nennt, und Hauptsymbole ohne Kennzeichen
   * sind fremd (kein Fehler): Eine Aufgabe nennt eine Sicherung nur, wenn eine Anforderung von ihr spricht.
   */
  function gleicheAb(aufgabe, gruppen, anonym, hinweise) {
    const eintraege = aufgabe ? (Array.isArray(aufgabe.betriebsmittel) ? aufgabe.betriebsmittel : []) : null;
    const beruehrt = new Set();
    const genannte = eintraege ? betriebsmittelDerAufgabe(eintraege, gruppen, beruehrt, hinweise) : [];
    return genannte.concat(fremdeBetriebsmittel(gruppen, anonym, beruehrt, eintraege !== null));
  }

  /**
   * Trägt die wirkenden Betriebsmittel in die Listen `bet`, `ausg` und `an` der Anlage ein und merkt in ihnen `liste`
   * und `platz`. Liefert die Indizes der Betriebsmittel nach Kennzeichen und, bei namenlosen, nach der Kennung ihres
   * Hauptsymbols: Ein namenloses Betriebsmittel wird nie über ein leeres Kennzeichen gefunden.
   */
  function ordneListenZu(anlage) {
    const nachKennzeichen = new Map();
    const nachAnonymId = new Map();
    anlage.betriebsmittel.forEach((bm, i) => {
      if (bm.anonymId !== null) nachAnonymId.set(bm.anonymId, i);
      else nachKennzeichen.set(bm.kennzeichen, i);
      const liste = bm.abwesend || bm.haupt.length === 0 ? null : listeFuer(bm.art);
      if (liste !== null) {
        bm.liste = liste;
        bm.platz = anlage[liste].length;
        anlage[liste].push(i);
      }
    });
    return { nachKennzeichen: nachKennzeichen, nachAnonymId: nachAnonymId };
  }

  /** Der Index des Betriebsmittels, zu dem das Bauteil b mit dem Kennzeichen k gehört, sonst -1. */
  function betriebsmittelIndexVon(b, k, index) {
    if (index.nachAnonymId.has(b.id)) return index.nachAnonymId.get(b.id);
    if (k !== '' && index.nachKennzeichen.has(k)) return index.nachKennzeichen.get(k);
    return -1;
  }

  /** Trägt die Anschlüsse des Bauteils b in `eintrag.netze` und in die Tabellen `anschluesse` und `netzAnschluesse` ein. */
  function legeAnschluesseAn(b, e, k, netz, eintrag, anlage) {
    e.anschluesse.forEach((a) => {
      const n = netz.anschluss[b.id + '.' + a.key];
      if (n === undefined) return;
      eintrag.netze[a.key] = n;
      const zeile = {
        bauteil: b.id,
        anschluss: a.key,
        netz: n,
        bmk: k,
        text: typeof b.text === 'string' ? b.text : '',
      };
      anlage.anschluesse.push(zeile);
      anlage.netzAnschluesse[n].push(zeile);
    });
  }

  /** Trägt die Bauteile mit Bibliothekseintrag außer Text, nach Kennung sortiert, in die Anlage ein. */
  function uebersetzeBauteile(bauteile, netz, index, anlage) {
    bauteileMit(bauteile, (e) => e.rolle !== 'text')
      .sort(nachId)
      .forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        const k = kennzeichenVon(b.bmk);
        const eintrag = { id: b.id, typ: b.typ, bmk: k, bm: betriebsmittelIndexVon(b, k, index), netze: {} };
        if (e.typ === 'schiene') {
          eintrag.netze.s = netz.schiene[b.id];
          eintrag.leiter = b.leiter;
        } else {
          legeAnschluesseAn(b, e, k, netz, eintrag, anlage);
        }
        if (typeof b.zeit === 'number') eintrag.zeit = b.zeit;
        anlage.bauteile.push(eintrag);
      });
  }

  /**
   * Übersetzt einen Plan in die Anlage, mit der `auswerten` und `schritt` arbeiten. Die Prüfung des Plans (`lies`, die
   * Kennzeichen, die Bauteile mit Innenleben) füllt `fehler`; die Anlage entsteht auch dann, aus dem, was sich lesen ließ.
   * aufgabe darf null sein: Dann gilt alles im Plan, nichts ist fremd oder fehlt. Ein Betriebsmittel der Aufgabe gilt
   * nur, wenn der Plan ein Hauptsymbol mit seinem Kennzeichen und einer zulässigen Art hat (der geforderten oder einer aus
   * `auch_zulaessig`) oder einer, die der geforderten entspricht. Fremde Betriebsmittel (der Plan
   * hat mehr als die Aufgabe, auch Hauptsymbole ohne Kennzeichen) werden mitsimuliert und sind markiert; sie sind nie
   * ein Fehler. Eine Anlage darf nach der Übersetzung nicht mehr verändert werden: Auswertungen werden je Anlage
   * gemerkt.
   *
   * anlage = {
   *   fehler        Sätze: Fehler aus lies, Kennzeichenkonflikte, Fehler der Bauteile mit Innenleben
   *   hinweise      Sätze zu fehlenden oder falschen Betriebsmitteln der Aufgabe und zu Klemmen, an denen Programm und
   *                 Verdrahtung eines Bauteils mit Innenleben nicht zusammenpassen (keine Fehler)
   *   netze         Ergebnis von `netze`, siehe oben
   *   bauteile      je Bauteil mit Kennung und Bibliothekseintrag außer Text, nach id sortiert:
   *                 { id, typ, bmk (Kennzeichen ohne Leerraum und führendes -), bm (Index in betriebsmittel oder -1),
   *                   netze { Anschluss: Netz } (nur Anschlüsse mit Netz; bei einer Schiene { s: Netz }),
   *                   leiter? (nur Schiene), zeit? (nur wenn der Plan eine Zahl nennt) }
   *   betriebsmittel  Reihenfolge der Aufgabe, dann fremde nach Kennzeichen, dann namenlose nach ihrer Lage; je Eintrag
   *                 { name (wie es in Sätzen heißt, siehe `nameOhneKennzeichen`), kennzeichen ('' bei einem namenlosen), anonymId (id des Hauptsymbols eines namenlosen
   *                   Betriebsmittels, sonst null), art (der Aufgabe, bei fremden die des Plans), planArt (Antrieb des
   *                   ersten Hauptsymbols im Plan oder null), haupt [ids], abhaengige [ids], abwesend, fremd,
   *                   hilfskontakte (Feld der Bibliothek zum ersten Hauptsymbol, siehe plan-bibliothek.js, sonst null),
   *                   liste, platz, text? und zeit? (nur wenn der Eintrag der Aufgabe sie als Text und als Zahl nennt),
   *                   auchZulaessig? (die weiteren zulässigen Arten, nur wenn die Aufgabe welche nennt),
   *                   abweichung? (Satz; nur bei einem abwesenden, unter dessen Kennzeichen der Plan etwas anderes hat) }
   *                 abwesend: Der Plan hat kein passendes Hauptsymbol; das Betriebsmittel wirkt nie, seine Kontakte
   *                 bleiben in Ruhelage. fremd: Es gibt eine Aufgabe, und sie nennt das Betriebsmittel nicht.
   *                 liste ist 'bet', 'ausg', 'an' oder null, platz der Index darin (-1 bei null).
   *   bet, ausg, an   Indizes in betriebsmittel: Hand- und Sensorbetätigungen, Schutzorgane, spulengetriebene
   *                 (Schütz, Zeitrelais), jeweils nur die wirkenden. Der Zustand hält je Liste einen Wert pro Platz.
   *   anschluesse   Tabelle der Anschlüsse mit Netz: { bauteil, anschluss, netz, bmk, text ('' ohne Text) }, nach
   *                 Bauteil (id) und darin in der Reihenfolge der Bibliothek
   *   netzAnschluesse  Netz -> Liste derselben Einträge
   *   inneres       je Bauteil mit Innenleben, nach Kennung sortiert: { id, verhalten (Name bei registriereInneres),
   *                 bezeichnung (wie `name` bei einem Betriebsmittel), start (Zustand aus erzeuge), erster (Platz
   *                 des ersten Ausgangs in `aus` der Stellung), leiter, neutral (Netze der Versorgungsklemmen),
   *                 eingaenge [Netz je Eingang], ausgaenge [je Ausgang ein Paar Netz, Netz],
   *                 klemmen? (nur wenn das Verhalten sie beschreibt: { leer, eingaenge: [{ name, verwendet, angeschlossen }],
   *                 ausgaenge: [{ name, angesteuert, angeschlossen (0, 1 oder 2: wie viele Klemmen des Paars) }] }) };
   *                 ein fehlendes Netz ist -1. Nur bei einem Innenleben mit Zeit außerdem zeit: true und lage [x, y]
   * }
   */
  function uebersetze(aufgabe, schaltung) {
    const g = lies(schaltung);
    const fehler = g.fehler.slice();
    const hinweise = [];
    const netz = bildeNetze(g);
    const gruppiert = gruppiere(g.bauteile.filter((b) => !keinKennungsText(b.id)));
    gruppiert.gruppen.forEach((gr) => pruefeHauptsymbole(gr, fehler));

    let gemerkteZweige = null;
    const zweigeDesPlans = () => {
      if (gemerkteZweige === null) gemerkteZweige = zweige(schaltung);
      return gemerkteZweige;
    };
    const betriebsmittel = gleicheAb(aufgabe, gruppiert.gruppen, gruppiert.anonym, hinweise);
    betriebsmittel.forEach((bm) => {
      bm.name = bm.kennzeichen !== '' ? bm.kennzeichen : nameOhneKennzeichen(kurzName(bm.art), bm.anonymId, zweigeDesPlans());
    });
    const anlage = {
      fehler: fehler,
      hinweise: hinweise,
      netze: netz,
      bauteile: [],
      betriebsmittel: betriebsmittel,
      bet: [],
      ausg: [],
      an: [],
      anschluesse: [],
      netzAnschluesse: [],
      inneres: [],
    };
    for (let n = 0; n < netz.anzahl; n++) anlage.netzAnschluesse.push([]);
    uebersetzeBauteile(g.bauteile, netz, ordneListenZu(anlage), anlage);
    uebersetzeInneres(g, anlage, fehler, zweigeDesPlans);
    return anlage;
  }

  // ------------------------------------------------------------------
  // Auswertung einer Stellung
  // ------------------------------------------------------------------
  const PHASEN = ['L1', 'L2', 'L3'];

  /** Die einzige Phase, wenn die Potentialmenge genau ein Außenleiter ist, sonst null. */
  function einePhase(potentiale) {
    return potentiale.length === 1 && PHASEN.indexOf(potentiale[0]) >= 0 ? potentiale[0] : null;
  }

  function nurN(potentiale) {
    return potentiale.length === 1 && potentiale[0] === 'N';
  }

  /** Ob die Potentialmenge genau N und PE enthält. */
  function nUndPe(potentiale) {
    return potentiale.length === 2 && potentiale.indexOf('N') >= 0 && potentiale.indexOf('PE') >= 0;
  }

  /** Zwei verschiedene Potentiale in einem Knoten sind ein Kurzschluss, außer dem Paar N und PE. */
  function istKurzschluss(potentiale) {
    return potentiale.length >= 2 && !nUndPe(potentiale);
  }

  /** Ob zwischen den Potentialen zweier Enden ein Strom fließen kann: zwei verschiedene, aber nicht N und PE. */
  function treibtKurzschluss(pa, pb) {
    for (let i = 0; i < pa.length; i++) {
      for (let j = 0; j < pb.length; j++) {
        if (pa[i] === pb[j]) continue;
        const nUndPePaar = (pa[i] === 'N' && pb[j] === 'PE') || (pa[i] === 'PE' && pb[j] === 'N');
        if (nUndPePaar) continue;
        return true;
      }
    }
    return false;
  }

  /** Drehrichtung aus den Phasen an U1, V1, W1: L1-L2-L3 und seine zyklischen Drehungen laufen rechts. */
  function richtungVon(u, v, w) {
    const i = PHASEN.indexOf(u);
    return PHASEN[(i + 1) % 3] === v && PHASEN[(i + 2) % 3] === w ? 'rechts' : 'links';
  }

  function alleVerschieden(liste) {
    return liste.every((x, i) => x !== null && liste.indexOf(x) === i);
  }

  /**
   * Die Knoten der Netze: Netze, die durch eine der Kanten {a, b} (Netznummern) verbunden sind, bilden einen Knoten.
   * Es zählen alle `kanten` bis auf die Kante `ausser` und dazu die Kanten in `extra` (beide dürfen null sein).
   * Liefert { wurzel(n), potentiale(n) }: zu einem Netz seinen Knoten (-1 bei undefined) und die Potentiale der
   * Schienen im Knoten (sortiert, [] bei undefined). Die Listen gehören dem Knoten und werden nicht verändert.
   */
  function bildeKnoten(netze, kanten, ausser, extra) {
    const uf = neuerUnionFind();
    for (let i = 0; i < netze.anzahl; i++) uf.fuegeHinzu(i);
    kanten.forEach((k) => {
      if (k !== ausser) uf.vereine(k.a, k.b);
    });
    (extra || []).forEach((k) => uf.vereine(k.a, k.b));
    const proWurzel = [];
    for (let i = 0; i < netze.anzahl; i++) proWurzel.push([]);
    for (let n = 0; n < netze.anzahl; n++) {
      Array.prototype.push.apply(proWurzel[uf.finde(n)], netze.leiter[n] || []);
    }
    const potentiale = proWurzel.map(eindeutigSortiert);
    return {
      wurzel: (n) => (n === undefined ? -1 : uf.finde(n)),
      potentiale: (n) => (n === undefined ? [] : potentiale[uf.finde(n)]),
    };
  }

  function polSchluessel(e, k) {
    return e.anschluesse.some((a) => a.key === 'o') ? ['o', 'u'] : ['o' + k, 'u' + k];
  }

  /** Wie der Verbraucher b der Anlage in Sätzen heißt: wie sein Betriebsmittel. */
  function verbraucherName(anlage, b) {
    return b.bm >= 0 ? anlage.betriebsmittel[b.bm].name : kennzeichenOderId(b.bmk, b.id);
  }

  /**
   * Verbraucher, die ein nicht erregter Verbraucher c in Reihe vor sich hat: Von den Anschlüssen von c ohne Potential
   * aus wird über Verbraucher weitergegangen, solange der Knoten dahinter kein Potential hat. Liefert ihre Namen
   * (siehe `verbraucherName`), sortiert und ohne Doppelte.
   */
  function reihenPartner(anlage, c, verbraucher, ohneVerbraucher) {
    const besucht = new Set([c.id]);
    const knotenBesucht = new Set();
    const namen = [];
    const warteschlange = [];
    ['o', 'u'].forEach((key) => {
      const n = c.netze[key];
      if (n !== undefined && ohneVerbraucher.potentiale(n).length === 0) warteschlange.push(ohneVerbraucher.wurzel(n));
    });
    while (warteschlange.length > 0) {
      const wurzel = warteschlange.shift();
      if (knotenBesucht.has(wurzel)) continue;
      knotenBesucht.add(wurzel);
      verbraucher.forEach((d) => {
        if (besucht.has(d.id)) return;
        const keys = ['o', 'u'];
        const hier = keys.filter((k) => d.netze[k] !== undefined && ohneVerbraucher.wurzel(d.netze[k]) === wurzel);
        if (hier.length === 0) return;
        besucht.add(d.id);
        namen.push(verbraucherName(anlage, d));
        keys.forEach((k) => {
          const n = d.netze[k];
          if (n !== undefined && ohneVerbraucher.potentiale(n).length === 0) warteschlange.push(ohneVerbraucher.wurzel(n));
        });
      });
    }
    return eindeutigSortiert(namen);
  }

  /** Der „betätigt“-Wert (0/1) des Betriebsmittels mit Index bmIndex in der Stellung st; bmIndex -1 gibt 0. */
  function betaetigtIn(anlage, st, bmIndex) {
    const bm = bmIndex >= 0 ? anlage.betriebsmittel[bmIndex] : null;
    if (!bm || bm.abwesend || bm.liste === null) return 0;
    const feld = st[bm.liste];
    return feld && feld[bm.platz] ? 1 : 0;
  }

  /** Ob ein Pol eines Schutzorgans oder ein Kontakt in der Stellung st leitet (b: Bauteil der Anlage, e: sein Eintrag). */
  function polLeitet(anlage, st, b, e) {
    const wert = betaetigtIn(anlage, st, b.bm);
    if (e.rolle !== 'kontakt') return !e.kurzschlussschutz || wert === 0;
    const bm = b.bm >= 0 ? anlage.betriebsmittel[b.bm] : null;
    // Die Hilfskontakte eines Schutzorgans, das den Hauptpolen folgt, sind „betätigt“, solange es eingeschaltet ist.
    const folgtHauptpolen = bm !== null && !bm.abwesend && bm.liste === 'ausg' && bm.hilfskontakte === 'hauptpole';
    const betaetigt = folgtHauptpolen ? 1 - wert : wert;
    return e.ruhe === 's' ? betaetigt === 1 : betaetigt === 0;
  }

  /** Ob der Verbraucher b zwischen einem Außenleiter und N liegt. */
  function istErregt(knoten, b) {
    const pa = knoten.potentiale(b.netze.o);
    const pb = knoten.potentiale(b.netze.u);
    return (einePhase(pa) !== null && nurN(pb)) || (einePhase(pb) !== null && nurN(pa));
  }

  /**
   * Was die Stellung st im Netz bewirkt: die leitenden Kanten { a, b, schutz } (Pole, Kontakte, Ausgänge von Bauteilen
   * mit Innenleben; `schutz` ist das Bauteil eines Schutzorgans oder null), die Verbraucher (Spulen, Leuchten), die
   * Motoren und die Knoten, die die Kanten bilden.
   */
  function netzDerStellung(anlage, st) {
    const kanten = [];
    const verbraucher = [];
    const motoren = [];
    anlage.bauteile.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e) return;
      if (e.rolle === 'kontakt' || e.rolle === 'schutz') {
        const leitet = polLeitet(anlage, st, b, e);
        for (let k = 1; k <= e.pole; k++) {
          const keys = polSchluessel(e, k);
          const oben = keys[0];
          const unten = keys[1];
          const a = b.netze[oben];
          const z = b.netze[unten];
          if (a === undefined || z === undefined || a === z) continue;
          if (leitet) kanten.push({ a: a, b: z, schutz: e.rolle === 'schutz' ? b : null });
        }
      } else if (e.rolle === 'spule' || e.typ === 'leuchte') {
        verbraucher.push(b);
      } else if (e.typ === 'motor3' || e.typ === 'motor6') {
        motoren.push(b);
      }
    });
    anlage.inneres.forEach((c) => {
      c.ausgaenge.forEach((p, k) => {
        if (p[0] < 0 || p[1] < 0 || p[0] === p[1]) return;
        if (st.aus[c.erster + k]) kanten.push({ a: p[0], b: p[1], schutz: null });
      });
    });
    const knoten = bildeKnoten(anlage.netze, kanten, null, null);
    return { kanten: kanten, verbraucher: verbraucher, motoren: motoren, knoten: knoten };
  }

  /** Die Potentiale je Netz als Kopien. */
  function potentialeJeNetz(anzahl, knoten) {
    const potentiale = [];
    for (let n = 0; n < anzahl; n++) potentiale.push(knoten.potentiale(n).slice());
    return potentiale;
  }

  /**
   * Welche Schutzorgane auslösen: Ein Pol führt Kurzschlussstrom, wenn seine beiden Enden ohne ihn verschiedene
   * Potentiale erreichen. Ohne Kurzschluss im Knoten gibt es keinen solchen Pol. Liefert die Plätze in `ausg`,
   * aufsteigend.
   */
  function ausloesendeSchutzorgane(anlage, kanten, kurzschluss) {
    const ausloesend = new Set();
    if (kurzschluss) {
      kanten.forEach((kante) => {
        const g = kante.schutz;
        if (!g || !PlanBibliothek.eintrag(g.typ).kurzschlussschutz) return;
        const bm = g.bm >= 0 ? anlage.betriebsmittel[g.bm] : null;
        if (!bm || bm.abwesend || bm.liste !== 'ausg') return;
        const ohne = bildeKnoten(anlage.netze, kanten, kante, null);
        if (treibtKurzschluss(ohne.potentiale(kante.a), ohne.potentiale(kante.b))) ausloesend.add(bm.platz);
      });
    }
    return Array.from(ausloesend).sort((x, y) => x - y);
  }

  /** Je Bauteil mit Innenleben { versorgt (0/1), ein [0/1 je Eingang] }. */
  function innereDerStellung(anlage, knoten) {
    return anlage.inneres.map((c) => {
      const versorgt = c.leiter >= 0 && c.neutral >= 0 && einePhase(knoten.potentiale(c.leiter)) !== null &&
        nurN(knoten.potentiale(c.neutral));
      return {
        versorgt: versorgt ? 1 : 0,
        ein: c.eingaenge.map((n) => (versorgt && n >= 0 && einePhase(knoten.potentiale(n)) !== null ? 1 : 0)),
      };
    });
  }

  /** Das Betriebsmittel eines Bauteils, wenn es dessen maßgebliches Hauptsymbol ist, sonst null. */
  function massgeblichesBetriebsmittel(anlage, b) {
    const bm = b.bm >= 0 ? anlage.betriebsmittel[b.bm] : null;
    return bm && !bm.abwesend && bm.haupt[0] === b.id ? bm : null;
  }

  /** Trägt in `ergebnis` ein, welche Spulen erregt sind und welche Leuchten leuchten. */
  function bewerteVerbraucher(anlage, netz, ergebnis) {
    netz.verbraucher.forEach((b) => {
      const bm = massgeblichesBetriebsmittel(anlage, b);
      if (!bm) return;
      const erregt = istErregt(netz.knoten, b) ? 1 : 0;
      if (PlanBibliothek.eintrag(b.typ).rolle === 'spule') {
        if (bm.liste === 'an') ergebnis.erregt[bm.platz] = erregt;
      } else {
        ergebnis.leuchtet[b.bm] = erregt;
      }
    });
  }

  /** Die Schaltung eines Motors mit sechs Klemmen bei oben `oben` (Phasen an U1, V1, W1): 'stern', 'dreieck' oder null. */
  function schaltungDesMotors(b, knoten, oben) {
    const phase = (key) => einePhase(knoten.potentiale(b.netze[key]));
    const unten = [phase('u2'), phase('v2'), phase('w2')];
    const sternpunkt = b.netze.u2 !== undefined && knoten.wurzel(b.netze.u2) === knoten.wurzel(b.netze.v2) &&
      knoten.wurzel(b.netze.u2) === knoten.wurzel(b.netze.w2);
    const sternPotential = knoten.potentiale(b.netze.u2);
    if (sternpunkt && (sternPotential.length === 0 || nurN(sternPotential))) return 'stern';
    if (alleVerschieden(unten) && unten[0] !== oben[0] && unten[1] !== oben[1] && unten[2] !== oben[2]) return 'dreieck';
    return null;
  }

  /** Ob und wie der Motor b läuft: { laeuft, richtung, schaltung }. */
  function motorLage(b, knoten) {
    const phase = (key) => einePhase(knoten.potentiale(b.netze[key]));
    const oben = [phase('u1'), phase('v1'), phase('w1')];
    const aus = { laeuft: false, richtung: null, schaltung: null };
    if (!alleVerschieden(oben)) return aus;
    if (b.typ === 'motor6') {
      aus.schaltung = schaltungDesMotors(b, knoten, oben);
      if (aus.schaltung === null) return aus;
    }
    aus.laeuft = true;
    aus.richtung = richtungVon(oben[0], oben[1], oben[2]);
    return aus;
  }

  /**
   * Ob Strom durch den Motor b fließen kann: ob Wicklungen, einzeln oder hintereinander, zwei Knoten verbinden, zwischen
   * denen er fließen kann (`treibtKurzschluss`: verschiedene Leiter außer N und PE). Bei drei Klemmen liegen die anderen
   * Enden am Sternpunkt im Motor; eine Wicklung mit einem freien Ende führt nichts.
   */
  function fuehrtStrom(b, knoten) {
    const sternImMotor = -1;
    const uf = neuerUnionFind();
    const potentiale = new Map();
    const ende = (klemme) => {
      if (b.netze[klemme] === undefined) return null;
      const wurzel = knoten.wurzel(b.netze[klemme]);
      uf.fuegeHinzu(wurzel);
      potentiale.set(wurzel, knoten.potentiale(b.netze[klemme]));
      return wurzel;
    };
    uf.fuegeHinzu(sternImMotor);
    ['u', 'v', 'w'].forEach((wicklung) => {
      const anfang = ende(wicklung + '1');
      const schluss = b.typ === 'motor6' ? ende(wicklung + '2') : sternImMotor;
      if (anfang !== null && schluss !== null) uf.vereine(anfang, schluss);
    });
    const enden = Array.from(potentiale.keys());
    return enden.some((x) => enden.some((y) => uf.finde(x) === uf.finde(y) && treibtKurzschluss(potentiale.get(x), potentiale.get(y))));
  }

  /** „An U1, V1 und W1 liegt “: der Satzanfang zu den Klemmen. */
  function anKlemmen(namen) {
    const liste = namen.length < 2 ? namen.join('') : namen.slice(0, -1).join(', ') + ' und ' + namen[namen.length - 1];
    return 'An ' + liste + ' liegt ';
  }

  /**
   * Je verschiedener Belegung der Klemmen ein Satzteil („An U1 und V1 liegt derselbe Außenleiter (L1)“, „an W1 liegt N“),
   * in der Reihenfolge der Klemmen. `mehrfache`: nur die Außenleiter an mehreren Klemmen.
   */
  function klemmenSaetze(klemmen, potentiale, mehrfache) {
    const nachBelegung = new Map();
    klemmen.forEach((name, i) => {
      const belegung = potentiale[i].join(' und ');
      if (!nachBelegung.has(belegung)) nachBelegung.set(belegung, { phase: einePhase(potentiale[i]), namen: [] });
      nachBelegung.get(belegung).namen.push(name);
    });
    const saetze = [];
    nachBelegung.forEach((gruppe, belegung) => {
      if (mehrfache && gruppe.namen.length < 2) return;
      let was = belegung === '' ? 'kein Leiter' : belegung;
      if (gruppe.phase !== null && gruppe.namen.length > 1) was = 'derselbe Außenleiter (' + gruppe.phase + ')';
      saetze.push(anKlemmen(gruppe.namen) + was);
    });
    return saetze.map((x, i) => (i === 0 ? x : 'a' + x.slice(1)));
  }

  /** Was an den Wicklungsenden falsch ist, wenn an U1, V1 und W1 drei verschiedene Außenleiter liegen. */
  function wicklungsFehler(b, knoten) {
    const sternpunkt = b.netze.u2 !== undefined && knoten.wurzel(b.netze.u2) === knoten.wurzel(b.netze.v2) &&
      knoten.wurzel(b.netze.u2) === knoten.wurzel(b.netze.w2);
    if (sternpunkt) return 'Der Sternpunkt (U2, V2 und W2) liegt an ' + knoten.potentiale(b.netze.u2).join(' und ');
    return 'Die Wicklungsenden U2, V2 und W2 sind weder zum Stern noch zum Dreieck verbunden';
  }

  /**
   * Warum der Motor b nicht läuft, obwohl an U1, V1 oder W1 ein Außenleiter liegt oder Strom durch ihn fließt:
   * { text, gefahr, rang }, sonst null (er läuft, hat nichts davon, oder eine Klemme ist im Kurzschluss, den die Anzeige
   * selbst meldet). `gefahr`: Strom fließt durch den stehenden Motor, er wird heiß. `rang` ordnet die Stellungen danach,
   * wie nah sie am Lauf sind (größer ist näher, die gefährliche zuerst).
   */
  function motorStoerung(b, knoten) {
    const oben = ['U1', 'V1', 'W1'];
    const alle = b.typ === 'motor6' ? oben.concat(['U2', 'V2', 'W2']) : oben;
    const belegung = (namen) => namen.map((name) => knoten.potentiale(b.netze[name.toLowerCase()]));
    if (belegung(alle).some(istKurzschluss) || motorLage(b, knoten).laeuft) return null;
    const phasen = belegung(oben).map(einePhase);
    const versorgt = phasen.filter((x) => x !== null);
    const gefahr = fuehrtStrom(b, knoten);
    if (versorgt.length === 0 && !gefahr) return null;
    const verschiedene = eindeutigSortiert(versorgt);
    const rang = (gefahr ? 100 : 0) + 10 * verschiedene.length + versorgt.length;
    const antwort = (text) => ({ text: text, gefahr: gefahr, rang: rang });
    const heiss = gefahr ? '; es fließt Strom, ohne dass der Motor läuft: Er brummt und wird heiß.' : '.';
    if (alleVerschieden(phasen)) return antwort(wicklungsFehler(b, knoten) + heiss);
    // Ohne Außenleiter an U1, V1 und W1 kommt der Strom über die Wicklungsenden; dann gehören auch sie in den Satz.
    const klemmen = versorgt.length === 0 ? alle : oben;
    const potentiale = belegung(klemmen);
    const nurAussenleiter = potentiale.every((x) => einePhase(x) !== null);
    const text = klemmenSaetze(klemmen, potentiale, nurAussenleiter).join('; ');
    if (nurAussenleiter && verschiedene.length === 2) {
      return antwort(text + '; mit nur zwei Außenleitern entsteht kein Drehfeld' +
        (gefahr ? ', der Motor brummt und wird heiß.' : '.'));
    }
    if (nurAussenleiter) return antwort(text + '; ohne Spannung zwischen den Klemmen entsteht kein Drehfeld, der Motor steht.');
    return antwort(text + heiss);
  }

  /** Trägt in `ergebnis.motor` die Lage der Motoren ein und in `ergebnis.stoerung`, warum einer trotz Spannung oder Strom steht. */
  function bewerteMotoren(anlage, netz, ergebnis) {
    netz.motoren.forEach((b) => {
      if (!massgeblichesBetriebsmittel(anlage, b)) return;
      ergebnis.motor[b.bm] = motorLage(b, netz.knoten);
      ergebnis.stoerung[b.bm] = motorStoerung(b, netz.knoten);
    });
  }

  /** `auswerten` ohne Prüfung der Eingaben und ohne Zwischenspeicher; die Form des Ergebnisses steht an `auswerten`. */
  function rechne(anlage, st) {
    const netz = netzDerStellung(anlage, st);
    const potentiale = potentialeJeNetz(anlage.netze.anzahl, netz.knoten);
    const kurzschluss = potentiale.some(istKurzschluss);
    const loestAus = ausloesendeSchutzorgane(anlage, netz.kanten, kurzschluss);
    const ergebnis = {
      innere: innereDerStellung(anlage, netz.knoten),
      erregt: anlage.an.map(() => 0),
      leuchtet: anlage.betriebsmittel.map(() => 0),
      motor: anlage.betriebsmittel.map(() => null),
      stoerung: anlage.betriebsmittel.map(() => null),
      kurzschluss: kurzschluss,
      loestAus: loestAus,
      ungeschuetzt: kurzschluss && loestAus.length === 0,
      potentiale: potentiale,
    };
    bewerteVerbraucher(anlage, netz, ergebnis);
    bewerteMotoren(anlage, netz, ergebnis);
    return ergebnis;
  }

  /**
   * Der Text zu den Potentialen pa und pb an den beiden Seiten eines nicht erregten Verbrauchers, wenn er einen
   * erklärbaren Fehler zeigt, sonst null. `reihenNamen()` liefert die Verbraucher in Reihe davor.
   */
  function diagnoseText(art, pa, pb, reihenNamen) {
    const phaseA = einePhase(pa);
    const phaseB = einePhase(pb);
    if ((phaseA !== null && nurN(pb)) || (phaseB !== null && nurN(pa))) {
      const namen = reihenNamen();
      if (namen.length === 0) return null;
      return 'Liegt in Reihe mit ' + namen.join(', ') + ': Die Spannung teilt sich auf, keiner bekommt die volle.';
    }
    if (phaseA !== null && phaseB !== null) {
      if (phaseA === phaseB) return null;
      return 'Liegt zwischen zwei Außenleitern (' + [phaseA, phaseB].sort(vergleiche).join(' und ') +
        '); ' + art + ' gehört zwischen einen Außenleiter und N.';
    }
    if ((phaseA !== null && pb.length === 0) || (phaseB !== null && pa.length === 0)) {
      return 'Rückleiter fehlt: Auf der anderen Seite ist kein Neutralleiter N angeschlossen.';
    }
    if ((phaseA !== null && nUndPe(pb)) || (phaseB !== null && nUndPe(pa))) {
      return 'Der Rückleiter N ist mit PE verbunden.';
    }
    if ((phaseA !== null && pb[0] === 'PE' && pb.length === 1) || (phaseB !== null && pa[0] === 'PE' && pa.length === 1)) {
      return 'PE ist kein Rückleiter: Der Rückleiter gehört an N, nicht an PE.';
    }
    return null;
  }

  /**
   * Die Diagnosen der Stellung st: Jeder nicht erregte Verbraucher wird einzeln betrachtet, die anderen Verbraucher
   * leiten dabei; dazu jeder Motor mit Spannung oder Strom, der nicht läuft (siehe motorStoerung). [{ kennzeichen, text }], nach
   * Kennzeichen und Text sortiert; bei einem Verbraucher ohne Kennzeichen steht dort der Name seines Betriebsmittels
   * (`name` in der Anlage). Die Diagnose eines Motors trägt außerdem `bauteil` (die Kennung des Symbols) und `gefahr`;
   * den ganzen Satz bildet `diagnoseSatz`.
   */
  function diagnosenVon(anlage, st) {
    const netz = netzDerStellung(anlage, st);
    const verbraucher = netz.verbraucher;
    const diagnosen = [];
    verbraucher.forEach((c) => {
      if (istErregt(netz.knoten, c) || c.netze.o === undefined || c.netze.u === undefined) return;
      const andere = verbraucher.filter((d) => d !== c && d.netze.o !== undefined && d.netze.u !== undefined);
      const extra = andere.map((d) => ({ a: d.netze.o, b: d.netze.u }));
      const mit = bildeKnoten(anlage.netze, netz.kanten, null, extra);
      const pa = mit.potentiale(c.netze.o);
      const pb = mit.potentiale(c.netze.u);
      if (istKurzschluss(pa) || istKurzschluss(pb)) return;
      const text = diagnoseText(PlanBibliothek.eintrag(c.typ).name, pa, pb, () => reihenPartner(anlage, c, verbraucher, netz.knoten));
      if (text !== null) diagnosen.push({ kennzeichen: verbraucherName(anlage, c), text: text });
    });
    netz.motoren.forEach((m) => {
      const stoerung = motorStoerung(m, netz.knoten);
      if (stoerung !== null) {
        diagnosen.push({ kennzeichen: verbraucherName(anlage, m), text: stoerung.text, bauteil: m.id, gefahr: stoerung.gefahr });
      }
    });
    diagnosen.sort((x, y) => vergleiche(x.kennzeichen, y.kennzeichen) || vergleiche(x.text, y.text));
    return diagnosen;
  }

  /** Die Diagnose als ganzer Satz mit dem Namen davor. */
  function diagnoseSatz(d) {
    return d.kennzeichen + (d.bauteil === undefined ? ': ' : ' läuft nicht: ') + d.text;
  }

  /**
   * Das Ergebnis je Stellung wird je Anlage gemerkt: Die Suche der Bewertung besucht dieselben Stellungen sehr oft. Der
   * Speicher liegt neben der Anlage und nicht an ihr: Eine eingefrorene Anlage nimmt kein Feld an, und mit der Anlage
   * verschwindet auch ihr Speicher. Wird dieselbe Anlage verändert, stimmt er nicht mehr (siehe `uebersetze`).
   */
  const ZWISCHENSPEICHER = new WeakMap();

  function zwischenspeicher(anlage) {
    if (!ZWISCHENSPEICHER.has(anlage)) ZWISCHENSPEICHER.set(anlage, new Map());
    return ZWISCHENSPEICHER.get(anlage);
  }

  /** Friert den Wert und alles darin ein. */
  function friere(wert) {
    if (wert === null || typeof wert !== 'object' || Object.isFrozen(wert)) return wert;
    Object.freeze(wert);
    Object.keys(wert).forEach((k) => friere(wert[k]));
    return wert;
  }

  /** Die Stellung als Text; ihre Felder sind geprüft oder stammen aus einem geprüften Zustand. */
  function stellungsSchluessel(st) {
    return st.bet.join('') + '|' + st.ausg.join('') + '|' + st.an.join('') + '|' + st.aus.join('');
  }

  /** `auswerten` ohne Prüfung der Eingaben, für den Kern selbst. */
  function auswertenRoh(anlage, st) {
    const speicher = zwischenspeicher(anlage);
    const schluessel = stellungsSchluessel(st);
    if (!speicher.has(schluessel)) speicher.set(schluessel, friere(rechne(anlage, st)));
    return speicher.get(schluessel);
  }

  // ------------------------------------------------------------------
  // Prüfung der Eingaben der öffentlichen Funktionen
  // ------------------------------------------------------------------
  function istNullEins(feld, laenge) {
    return Array.isArray(feld) && feld.length === laenge && feld.every((x) => x === 0 || x === 1);
  }

  function ausgangsAnzahl(anlage) {
    return anlage.inneres.reduce((summe, c) => summe + c.ausgaenge.length, 0);
  }

  /** Ein Satz, wenn `anlage` keine Anlage aus `uebersetze` sein kann, sonst null. */
  function anlageFehler(anlage) {
    const satz = 'Die Anlage stammt nicht aus „uebersetze“ oder wurde verändert.';
    if (!istObjekt(anlage)) return satz;
    const listen = ['bet', 'ausg', 'an', 'betriebsmittel', 'bauteile', 'inneres'];
    if (!listen.every((n) => Array.isArray(anlage[n]))) return satz;
    const netz = anlage.netze;
    if (!istObjekt(netz) || !Number.isInteger(netz.anzahl) || netz.anzahl < 0) return satz;
    if (!Array.isArray(netz.leiter) || netz.leiter.length !== netz.anzahl) return satz;
    if (!anlage.betriebsmittel.every(istObjekt)) return satz;
    const index = (i) => Number.isInteger(i) && i >= 0 && i < anlage.betriebsmittel.length;
    if (!['bet', 'ausg', 'an'].every((n) => anlage[n].every(index))) return satz;
    const inneresGanz = (c) => istObjekt(c) && typeof c.id === 'string' && Array.isArray(c.ausgaenge) &&
      Array.isArray(c.eingaenge);
    if (!anlage.inneres.every(inneresGanz)) return satz;
    return null;
  }

  function stellungFehler(anlage, st) {
    if (!istObjekt(st)) return 'Die Stellung ist kein Objekt.';
    const gut = istNullEins(st.bet, anlage.bet.length) && istNullEins(st.ausg, anlage.ausg.length) &&
      istNullEins(st.an, anlage.an.length) && istNullEins(st.aus, ausgangsAnzahl(anlage));
    if (gut) return null;
    return 'Die Stellung passt nicht zur Anlage: bet, ausg, an und aus müssen Listen aus 0 und 1 sein, so lang wie in der Anlage.';
  }

  /** Ein Satz, wenn `z` kein vollständiger Zustand der Anlage ist, sonst null. */
  function zustandFehler(anlage, z) {
    if (!istObjekt(z)) return 'Der Zustand ist kein Objekt.';
    const gut = istNullEins(z.bet, anlage.bet.length) && istNullEins(z.ausg, anlage.ausg.length) &&
      istNullEins(z.an, anlage.an.length) && (z.ks === 0 || z.ks === 1);
    if (!gut) {
      return 'Der Zustand passt nicht zur Anlage: bet, ausg und an müssen Listen aus 0 und 1 sein, so lang wie in der Anlage, ks 0 oder 1.';
    }
    if (!istObjekt(z.inneres)) return 'Dem Zustand fehlt das Feld inneres.';
    const fehlt = anlage.inneres.find((c) => {
      if (!hat(z.inneres, c.id)) return true;
      const e = z.inneres[c.id];
      return !istObjekt(e) || e.zustand === undefined || !istNullEins(e.aus, c.ausgaenge.length);
    });
    if (fehlt) return 'Dem Zustand fehlt das Innenleben von ' + fehlt.bezeichnung + '.';
    if (hatZeit(anlage) && !istUmwelt(z.umwelt)) return 'Dem Zustand fehlt das Feld umwelt mit zeit, keim und uhr.';
    return null;
  }

  function istUhrWerte(uhr) {
    return istObjekt(uhr) && Object.keys(uhr).every((id) => Array.isArray(uhr[id]) && uhr[id].every((x) => x === 0 || x === 1));
  }

  function istUmwelt(u) {
    return istObjekt(u) && Number.isInteger(u.zeit) && Number.isInteger(u.keim) && istUhrWerte(u.uhr);
  }

  /**
   * Wertet eine Stellung aus (docs/adr/0015-elektrische-simulation-ohne-stroeme.md): rein; `auswerten` merkt sich das
   * Ergebnis je Anlage und Stellung. Dasselbe Ergebnis (dasselbe Objekt) kommt bei jedem Aufruf mit derselben Stellung;
   * es ist eingefroren. Bei einer fehlerhaften Anlage oder Stellung ist die Antwort { fehler: 'Satz' }.
   *
   * stellung = { bet, ausg, an, aus }   je ein Feld aus 0 und 1, so lang wie die Liste gleichen Namens in der Anlage:
   *                 bet: Hand- und Sensorbetätigung betätigt, ausg: Schutzorgan ausgelöst, an: Spule angezogen,
   *                 aus: Ausgang eines Bauteils mit Innenleben 1 (alle Ausgänge hintereinander, siehe Dateikopf).
   *
   * Ein Kontakt folgt dem „betätigt“ seines Betriebsmittels: Schließer geschlossen bei 1, Öffner bei 0. Ein Kontakt
   * ohne Betriebsmittel oder zu einem abwesenden bleibt in Ruhelage. Die Hilfskontakte eines Schutzorgans folgen
   * dem Feld `hilfskontakte` seiner Zeile in der Bibliothek: Bei 'hauptpole' ist „betätigt“ eingeschaltet (nicht
   * ausgelöst), bei 'ausloesung' ausgelöst. Die Pole eines Schutzorgans leiten, solange es nicht ausgelöst ist,
   * außer bei einem ohne `kurzschlussschutz` (Motorschutzrelais): Dessen Pole leiten immer. Ein abwesendes
   * Schutzorgan kann nicht auslösen und leitet immer; ein Schutzorgan ohne Kennzeichen ist ein namenloses
   * Betriebsmittel und löst aus wie jedes andere.
   *
   * Ergebnis = {
   *   innere        je Eintrag von `inneres` der Anlage { versorgt (0/1), ein [0/1 je Eingang] }
   *   erregt        je Eintrag von `an` der Anlage 0/1: Die Spule liegt zwischen einem Außenleiter und N
   *   leuchtet      je Betriebsmittel der Anlage 0/1 (0 bei allem, was keine Leuchte ist)
   *   motor         je Betriebsmittel der Anlage null oder { laeuft: true/false, richtung: 'rechts' | 'links' | null,
   *                 schaltung: 'stern' | 'dreieck' | null }; null bei allem, was kein Motor ist; schaltung nur beim
   *                 Motor mit sechs Klemmen, der läuft
   *   stoerung      je Betriebsmittel der Anlage null oder { text, gefahr, rang }: warum ein Motor trotz Spannung oder
   *                 Strom nicht läuft (siehe motorStoerung)
   *   kurzschluss   true, wenn irgendwo zwei verschiedene Potentiale (außer N und PE) in einem Knoten liegen
   *   loestAus      Indizes in `ausg` der Schutzorgane mit Kurzschlussschutz, die auslösen, aufsteigend
   *   ungeschuetzt  true bei Kurzschluss, wenn kein Schutzorgan auslöst
   *   potentiale    je Netz die Leiter (L1, L2, L3, N, PE, sortiert), die im Knoten des Netzes liegen
   * }
   * Die Diagnosen zu nicht erregten Verbrauchern gehören nicht dazu (siehe `diagnosen`).
   *
   * Hat ein Betriebsmittel mehrere Hauptsymbole (nur bei Hand- und Sensorbetätigung erlaubt), gilt für Spule,
   * Leuchte und Motor das erste nach id; die übrigen werden nicht ausgewertet.
   */
  function auswerten(anlage, stellung) {
    const f = anlageFehler(anlage) || stellungFehler(anlage, stellung);
    if (f !== null) return { fehler: f };
    return auswertenRoh(anlage, stellung);
  }

  function diagnosen(anlage, stellung) {
    const f = anlageFehler(anlage) || stellungFehler(anlage, stellung);
    if (f !== null) return { fehler: f };
    return diagnosenVon(anlage, stellung);
  }

  // ------------------------------------------------------------------
  // Einschwingen, Schritt, Ereignisse, Anzeige
  // ------------------------------------------------------------------
  /** Der Name des spulengetriebenen Betriebsmittels mit dem Platz k in `an`. */
  function spulenName(anlage, k) {
    const bmIndex = anlage.an[k];
    return anlage.betriebsmittel[bmIndex].name;
  }

  function stellungVon(anlage, z) {
    return { bet: z.bet, ausg: z.ausg, an: z.an, aus: ausgaengeFlach(anlage, z) };
  }

  /** Eine Kopie der inneren Zustände, die nur die Bauteile der Anlage enthält; ohne Prototyp wegen der Kennungen. */
  function kopiereInneres(anlage, z) {
    const inneres = ohnePrototyp();
    anlage.inneres.forEach((c) => {
      const e = z.inneres[c.id];
      inneres[c.id] = { zustand: kopiereJson(e.zustand), aus: e.aus.slice() };
    });
    return inneres;
  }

  /** Ob ein Bauteil der Anlage ein Innenleben mit Zeit hat; nur dann tragen ihre Zustände `umwelt`. */
  function hatZeit(anlage) {
    return anlage.inneres.some((c) => c.zeit === true);
  }

  /** Die Schaltuhren { id: [0|1] } nur der Bauteile mit Zeit, kopiert; ohne Prototyp wegen der Kennungen. */
  function kopiereUhr(anlage, uhr) {
    const aus = ohnePrototyp();
    anlage.inneres.forEach((c) => {
      if (c.zeit === true) aus[c.id] = hat(uhr, c.id) ? uhr[c.id].slice() : [];
    });
    return aus;
  }

  /** Eine Kopie, tief genug, dass kein Schritt den übergebenen Zustand berührt (innere Zustände sind JSON). */
  function kopiere(anlage, z) {
    const kopie = { bet: z.bet.slice(), ausg: z.ausg.slice(), an: z.an.slice(), ks: z.ks, inneres: kopiereInneres(anlage, z) };
    if (hatZeit(anlage)) kopie.umwelt = { zeit: z.umwelt.zeit, keim: z.umwelt.keim, uhr: kopiereUhr(anlage, z.umwelt.uhr) };
    return kopie;
  }

  /** Die Umwelt für das Bauteil i mit Zeit; jedes bekommt seinen eigenen Keim. */
  function umweltVon(anlage, z, i) {
    const id = anlage.inneres[i].id;
    return {
      zeit: z.umwelt.zeit,
      keim: (z.umwelt.keim + i) >>> 0,
      uhr: hat(z.umwelt.uhr, id) ? z.umwelt.uhr[id].slice() : [],
    };
  }

  /**
   * Die Regel eines spulengetriebenen Betriebsmittels der Art `art` bei dem Wert `erregt` (true/false) der Spule und
   * dem Wert `ist` (0/1) des Zustands. Liefert { soll, ausstehend }: `soll` ist der Wert (0/1), den der Zustand
   * annimmt, `ausstehend` 'anzug' oder 'abfall', wenn erst ein Zeitablauf das Anziehen oder Abfallen herbeiführt
   * (dann bleibt `soll` bei `ist`), sonst null.
   */
  function relaisRegel(art, erregt, ist) {
    if (art === 'zeitrelais_anzug') return { soll: erregt ? ist : 0, ausstehend: erregt && ist === 0 ? 'anzug' : null };
    if (art === 'zeitrelais_abfall') return { soll: erregt ? 1 : ist, ausstehend: !erregt && ist === 1 ? 'abfall' : null };
    return { soll: erregt ? 1 : 0, ausstehend: null };
  }

  /**
   * Was die Bauteile mit Innenleben in diesem Durchlauf täten: je Bauteil der neue Zustand, die neuen Ausgänge und ob
   * sich etwas geändert hat (ein Ausgang, der Schlüssel des Zustands oder `stabil: false`). Ohne Versorgung gilt der
   * Zustand von `erzeuge` mit allen Ausgängen 0.
   */
  function innereSoll(anlage, z, a) {
    return anlage.inneres.map((c, i) => {
      const v = verhaltenVon(c);
      const alt = z.inneres[c.id];
      const info = a.innere[i];
      let zustand;
      let aus;
      let unruhig = false;
      if (info.versorgt === 1) {
        const r = c.zeit === true
          ? v.schritt(kopiereJson(alt.zustand), info.ein.slice(), umweltVon(anlage, z, i))
          : v.schritt(kopiereJson(alt.zustand), info.ein.slice());
        pruefeSchrittErgebnis(c, r);
        zustand = r.zustand;
        aus = r.aus.map((x) => (x ? 1 : 0));
        unruhig = r.stabil === false;
      } else {
        zustand = kopiereJson(c.start);
        aus = nullen(c.ausgaenge.length);
      }
      const geaendert = unruhig || aus.some((x, k) => x !== (alt.aus[k] ? 1 : 0)) ||
        v.schluessel(zustand) !== v.schluessel(alt.zustand);
      return { zustand: zustand, aus: aus, geaendert: geaendert };
    });
  }

  /**
   * Welche spulengetriebenen Betriebsmittel (Indizes in `an`) in diesem Durchlauf anziehen und abfallen, und was die
   * Bauteile mit Innenleben tun (`innere`; `ausAn` und `ausAb` sind die Plätze der Ausgänge in `aus`, die auf 1 und auf
   * 0 gehen und wie anziehen und abfallen zählen). Alle werden aus derselben Stellung beurteilt, die Reihenfolge der
   * Liste spielt keine Rolle. `ruhig`: Nichts davon ändert etwas.
   */
  function sollAenderungen(anlage, z, a) {
    const anziehen = [];
    const abfallen = [];
    anlage.an.forEach((bmIndex, k) => {
      const ist = z.an[k] ? 1 : 0;
      const soll = relaisRegel(anlage.betriebsmittel[bmIndex].art, a.erregt[k] === 1, ist).soll;
      if (soll === 1 && ist === 0) anziehen.push(k);
      if (soll === 0 && ist === 1) abfallen.push(k);
    });
    const innere = innereSoll(anlage, z, a);
    const ausAn = [];
    const ausAb = [];
    anlage.inneres.forEach((c, i) => {
      innere[i].aus.forEach((soll, k) => {
        const ist = z.inneres[c.id].aus[k] ? 1 : 0;
        if (soll === 1 && ist === 0) ausAn.push(c.erster + k);
        if (soll === 0 && ist === 1) ausAb.push(c.erster + k);
      });
    });
    const ruhig = anziehen.length === 0 && abfallen.length === 0 && !innere.some((x) => x.geaendert);
    return { anziehen: anziehen, abfallen: abfallen, ausAn: ausAn, ausAb: ausAb, innere: innere, ruhig: ruhig };
  }

  /** Setzt die auslösenden Schutzorgane auf ausgelöst und meldet ihre Betriebsmittel in `geaendert`. */
  function loeseAus(anlage, z, loestAus, geaendert) {
    loestAus.forEach((platz) => {
      z.ausg[platz] = 1;
      const bmIndex = anlage.ausg[platz];
      geaendert.push(anlage.betriebsmittel[bmIndex].name);
    });
    z.ks = 1;
  }

  /** Obergrenze der Durchläufe; erreicht sie nur ein Bauteil mit Innenleben, dessen Schlüssel sich nie wiederholt. */
  const MAX_DURCHLAEUFE = 10000;

  /**
   * Überlappungsprobe: Zieht ein Schütz an, während ein anderes abfällt, wird der Augenblick geprüft, in dem beide
   * gleichzeitig angezogen sind; ebenso bei den Ausgängen eines Bauteils mit Innenleben.
   * Löst dabei ein Schutzorgan aus, wird es ausgelöst und in `geaendert` gemeldet; sonst zählt ein ungeschützter
   * Kurzschluss für `z.ks`.
   */
  function ueberlappungsprobe(anlage, z, w, geaendert) {
    const probe = { bet: z.bet, ausg: z.ausg, an: z.an.slice(), aus: ausgaengeFlach(anlage, z) };
    w.anziehen.forEach((k) => {
      probe.an[k] = 1;
    });
    w.ausAn.forEach((i) => {
      probe.aus[i] = 1;
    });
    const p = auswertenRoh(anlage, probe);
    if (p.loestAus.length > 0) loeseAus(anlage, z, p.loestAus, geaendert);
    else if (p.ungeschuetzt) z.ks = 1;
  }

  /** Setzt die beurteilten Änderungen w in den Zustand z und meldet die Namen der Betroffenen in `geaendert`. */
  function wendeAn(anlage, z, w, geaendert) {
    w.anziehen.forEach((k) => {
      z.an[k] = 1;
      geaendert.push(spulenName(anlage, k));
    });
    w.abfallen.forEach((k) => {
      z.an[k] = 0;
      geaendert.push(spulenName(anlage, k));
    });
    anlage.inneres.forEach((c, i) => {
      if (!w.innere[i].geaendert) return;
      z.inneres[c.id] = { zustand: w.innere[i].zustand, aus: w.innere[i].aus };
      geaendert.push(c.bezeichnung);
    });
  }

  // ---------------- Wettlauf ----------------
  /**
   * Die Änderungen eines Durchlaufs als Einheiten { art: 'anziehen' | 'abfallen' | 'umschalten', nr, name }: jede Spule für
   * sich (nr in `an`), jedes Bauteil mit Innenleben als Ganzes (nr in `inneres`). Nach Namen sortiert, bei gleichem Namen
   * nach der Lage im Plan, damit die Reihenfolge der Endstände weder von der Eingabe noch von Kennungen abhängt.
   */
  function einheitenVon(anlage, w) {
    const spulen = (art, liste) => liste.map((k) => ({ art: art, nr: k, name: spulenName(anlage, k) }));
    const innere = anlage.inneres.map((c, i) => ({ art: 'umschalten', nr: i, name: c.bezeichnung }))
      .filter((u) => w.innere[u.nr].geaendert);
    return spulen('anziehen', w.anziehen).concat(spulen('abfallen', w.abfallen), innere)
      .sort((a, b) => vergleiche(a.name, b.name) || vergleiche(a.art, b.art) || a.nr - b.nr);
  }

  function gleicheEinheit(a, b) {
    return a.art === b.art && a.nr === b.nr;
  }

  function enthaelt(einheiten, u) {
    return einheiten.some((x) => gleicheEinheit(x, u));
  }

  /** Die Änderungen w, beschränkt auf die genannten Einheiten. */
  function nurEinheiten(anlage, w, einheiten) {
    const dabei = (art, nr) => enthaelt(einheiten, { art: art, nr: nr });
    const ausgangDabei = (platz) => anlage.inneres.some((c, i) => (
      dabei('umschalten', i) && platz >= c.erster && platz < c.erster + c.ausgaenge.length
    ));
    return {
      anziehen: w.anziehen.filter((k) => dabei('anziehen', k)),
      abfallen: w.abfallen.filter((k) => dabei('abfallen', k)),
      ausAn: w.ausAn.filter(ausgangDabei),
      ausAb: w.ausAb.filter(ausgangDabei),
      innere: w.innere.map((x, i) => (dabei('umschalten', i) ? x : Object.assign({}, x, { geaendert: false }))),
      ruhig: einheiten.length === 0,
    };
  }

  // Wer auf wen wirken kann: Eine Einheit hat eine Nummer, die Spulen zuerst (Platz in `an`), dahinter die Bauteile mit
  // Innenleben. Ein Kontakt wirkt nur dann auf eine Spule, wenn er auf einem Weg von ihren Klemmen zu einer Schiene liegt; was
  // in diesem Schritt niemand bewegt, leitet fest oder ist fest offen.
  function einheitsNummer(anlage, u) {
    return u.art === 'umschalten' ? anlage.an.length + u.nr : u.nr;
  }

  /** Alle Kontaktpole und Ausgänge als { a, b, wer (Nummer der Einheit, die sie bewegt, oder -1), oeffner, leitet }. */
  function poleDerAnlage(anlage, z) {
    const st = stellungVon(anlage, z);
    const pole = [];
    anlage.bauteile.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || (e.rolle !== 'kontakt' && e.rolle !== 'schutz')) return;
      const bm = b.bm >= 0 ? anlage.betriebsmittel[b.bm] : null;
      const wer = e.rolle === 'kontakt' && bm !== null && bm.liste === 'an' ? bm.platz : -1;
      const leitet = polLeitet(anlage, st, b, e);
      for (let k = 1; k <= e.pole; k++) {
        const keys = polSchluessel(e, k);
        const a = b.netze[keys[0] ];
        const u = b.netze[keys[1] ];
        if (a !== undefined && u !== undefined && a !== u) pole.push({ a: a, b: u, wer: wer, oeffner: e.ruhe !== 's', leitet: leitet });
      }
    });
    anlage.inneres.forEach((c, i) => c.ausgaenge.forEach((p, k) => {
      if (p[0] < 0 || p[1] < 0 || p[0] === p[1]) return;
      pole.push({ a: p[0], b: p[1], wer: anlage.an.length + i, oeffner: true, leitet: st.aus[c.erster + k] === 1 });
    }));
    return pole;
  }

  /**
   * Die Netze, an deren Potential abliest, ob die Einheit mit der Nummer `nummer` schaltet: die Klemmen der Spule oder die
   * Versorgung und die Eingänge des Bauteils mit Innenleben.
   */
  function gelesenVon(anlage, nummer) {
    if (nummer >= anlage.an.length) {
      const c = anlage.inneres[nummer - anlage.an.length];
      return [c.leiter, c.neutral].concat(c.eingaenge).filter((n) => n >= 0);
    }
    const haupt = anlage.betriebsmittel[anlage.an[nummer] ].haupt[0];
    const b = anlage.bauteile.find((x) => x.id === haupt);
    return [b.netze.o, b.netze.u].filter((n) => n !== undefined);
  }

  /**
   * Zerlegt den Graphen der beweglichen Pole `kanten` ({ a, b } sind Knoten, SCHIENE steht für alle mit Potential) von der
   * Schiene aus in seine Blöcke: Zwei Pole liegen genau dann im selben Block, wenn sie auf einem gemeinsamen Ring liegen.
   * Liefert zu einem Knoten die Pole, die auf irgendeinem einfachen Weg von ihm zur Schiene liegen.
   */
  const SCHIENE = -1;
  function wegeZurSchiene(kanten) {
    const an = new Map();
    const merke = (x, kante) => {
      if (!an.has(x)) an.set(x, []);
      an.get(x).push(kante);
    };
    kanten.forEach((k) => {
      merke(k.a, k);
      merke(k.b, k);
    });
    const zeit = new Map([ [SCHIENE, 0] ]);
    const tief = new Map([ [SCHIENE, 0] ]);
    const block = new Map();
    const stapel = [];
    // Ohne Rekursion: Die Tiefe hinge sonst von der Größe des Plans ab.
    const pfad = [{ x: SCHIENE, her: null, i: 0 }];
    while (pfad.length > 0) {
      const f = pfad[pfad.length - 1];
      const nachbarn = an.get(f.x) || [];
      if (f.i < nachbarn.length) {
        const k = nachbarn[f.i];
        f.i += 1;
        if (k === f.her) continue;
        const y = k.a === f.x ? k.b : k.a;
        if (!zeit.has(y)) {
          stapel.push(k);
          zeit.set(y, zeit.size);
          tief.set(y, zeit.get(y));
          pfad.push({ x: y, her: k, i: 0 });
        } else if (zeit.get(y) < zeit.get(f.x)) {
          stapel.push(k);
          tief.set(f.x, Math.min(tief.get(f.x), zeit.get(y)));
        }
        continue;
      }
      pfad.pop();
      if (pfad.length === 0) break;
      const oben = pfad[pfad.length - 1].x;
      tief.set(oben, Math.min(tief.get(oben), tief.get(f.x)));
      if (tief.get(f.x) < zeit.get(oben)) continue;
      const pole = stapel.splice(stapel.indexOf(f.her));
      const b = { oben: oben, pole: pole };
      pole.forEach((k) => [k.a, k.b].forEach((x) => { if (x !== oben) block.set(x, b); }));
    }
    return (x) => {
      let liste = [];
      for (let y = x; block.has(y); y = block.get(y).oben) liste = liste.concat(block.get(y).pole);
      return liste;
    };
  }

  /**
   * Wer auf wen wirken kann, wenn sich nur die Einheiten `bewegt` (Nummern) bewegen: null, wenn dabei zwei Leiter
   * zusammenkommen können (dann ändert ein Pol das Potential an jeder Stelle, und Schutzorgane lösen aus), sonst eine Funktion
   * Nummer → bewegliche Pole, von denen diese Einheit abhängt.
   */
  function einflussVon(anlage, pole, bewegt) {
    const beweglich = pole.filter((p) => bewegt.has(p.wer));
    const fest = bildeKnoten(anlage.netze, pole.filter((p) => p.leitet && !bewegt.has(p.wer)), null, null);
    const alles = bildeKnoten(anlage.netze, pole.filter((p) => p.leitet || bewegt.has(p.wer)), null, null);
    const leiter = new Map();
    for (let n = 0; n < anlage.netze.anzahl; n++) {
      const p = fest.potentiale(n);
      if (istKurzschluss(p)) return null;
      if (p.length === 0) continue;
      const text = p.join('+');
      const wurzel = alles.wurzel(n);
      if (leiter.has(wurzel) && leiter.get(wurzel) !== text) return null;
      leiter.set(wurzel, text);
    }
    const knoten = (n) => (fest.potentiale(n).length > 0 ? SCHIENE : fest.wurzel(n));
    const kanten = beweglich.map((p) => Object.assign({}, p, { a: knoten(p.a), b: knoten(p.b) })).filter((k) => k.a !== k.b);
    const wege = wegeZurSchiene(kanten);
    return (nummer) => gelesenVon(anlage, nummer).reduce((liste, n) => liste.concat(wege(knoten(n))), []);
  }

  /**
   * Wer einer Einheit v den Grund nimmt, wenn alle anderen `andere` gemeinsam schalten: jede, ohne die v weiter anstünde. Kommt
   * es auf keine allein an, sind es alle, die auf v wirken können.
   */
  function nehmenGrund(anlage, z, v, andere, stehtNoch) {
    const noetig = andere.filter((u) => stehtNoch(andere.filter((x) => x !== u), v));
    if (noetig.length > 0 && !stehtNoch(noetig, v)) return noetig;
    const einfluss = einflussVon(anlage, poleDerAnlage(anlage, z), new Set(andere.map((u) => einheitsNummer(anlage, u))));
    if (einfluss === null) return andere;
    const wirkt = new Set(einfluss(einheitsNummer(anlage, v)).map((p) => p.wer));
    return andere.filter((u) => wirkt.has(einheitsNummer(anlage, u)));
  }

  /**
   * Welche Einheiten des Durchlaufs um die Wette schalten: u und v, wenn v nicht mehr aussteht, nachdem u allein geschaltet
   * hat; ebenso v und alle, die ihm gemeinsam den Grund nehmen, wenn v nicht mehr aussteht, nachdem alle anderen geschaltet
   * haben. Das folgt allein aus dem Modell; Typ und Namen der Bauteile spielen keine Rolle.
   */
  function amWettlauf(anlage, z, w, einheiten) {
    if (einheiten.length < 2) return [];
    // Bei vielen Einheiten fragt die Suche unten dieselbe Auswahl mehrfach.
    const bekannt = new Map();
    const offenNach = (wer) => {
      const schluessel = wer.map((u) => einheitsNummer(anlage, u)).join();
      if (!bekannt.has(schluessel)) bekannt.set(schluessel, rechneOffen(wer));
      return bekannt.get(schluessel);
    };
    const rechneOffen = (wer) => {
      const danach = kopiere(anlage, z);
      wendeAn(anlage, danach, nurEinheiten(anlage, w, wer), []);
      const a = auswertenRoh(anlage, stellungVon(anlage, danach));
      return einheitenVon(anlage, sollAenderungen(anlage, danach, a));
    };
    const beteiligt = new Set();
    const verloren = new Set();
    einheiten.forEach((u) => {
      const offen = offenNach([u]);
      einheiten.forEach((v) => {
        if (v === u || enthaelt(offen, v)) return;
        beteiligt.add(u);
        beteiligt.add(v);
        verloren.add(v);
      });
    });
    if (einheiten.length > 2) {
      einheiten.filter((v) => !verloren.has(v)).forEach((v) => {
        const andere = einheiten.filter((u) => u !== v);
        const stehtNoch = (wer, x) => enthaelt(offenNach(wer), x);
        if (stehtNoch(andere, v)) return;
        beteiligt.add(v);
        nehmenGrund(anlage, z, v, andere, stehtNoch).forEach((u) => beteiligt.add(u));
      });
    }
    return einheiten.filter((u) => beteiligt.has(u));
  }

  /**
   * Eine Einheit, wie ein Ergebnis sie nach außen nennt: `bm` ist der Index des Betriebsmittels, bei einem Bauteil mit
   * Innenleben null; dann ist `inneres` sein Index in `inneres` der Anlage (sonst null).
   */
  function nachAussen(anlage, u) {
    const innen = u.art === 'umschalten';
    return { art: u.art, bm: innen ? null : anlage.an[u.nr], inneres: innen ? u.nr : null, name: u.name };
  }

  /**
   * Was in einem Durchlauf geschehen kann: [{ w, einheiten (die dabei schalten), zuerst, wettlauf, gleichstand }]. Ohne
   * Wettlauf schalten alle gemeinsam. Sonst schaltet je Beteiligtem einmal dieser zuerst, zusammen mit allen Unbeteiligten
   * (über die übrigen urteilt der nächste Durchlauf), und am Ende steht der Gleichstand, in dem alle im selben Augenblick
   * schalten.
   */
  function moeglicheDurchlaeufe(anlage, z, w) {
    const einheiten = einheitenVon(anlage, w);
    const beteiligt = amWettlauf(anlage, z, w, einheiten);
    if (beteiligt.length === 0) return [{ w: w, einheiten: einheiten, zuerst: null, wettlauf: null, gleichstand: false }];
    const wettlauf = (gleichzeitig, wer) => ({
      gleichzeitig: gleichzeitig,
      beteiligte: beteiligt.map((u) => nachAussen(anlage, u)),
      einheiten: wer.map((u) => nachAussen(anlage, u)),
    });
    const unbeteiligt = einheiten.filter((u) => beteiligt.indexOf(u) < 0);
    const zuerst = beteiligt.map((u) => ({
      w: nurEinheiten(anlage, w, unbeteiligt.concat([u])),
      einheiten: unbeteiligt.concat([u]),
      zuerst: u,
      wettlauf: wettlauf(false, [u]),
      gleichstand: false,
    }));
    return zuerst.concat([{ w: w, einheiten: einheiten, zuerst: null, wettlauf: wettlauf(true, beteiligt), gleichstand: true }]);
  }

  // ---------------- Schwingen ----------------
  /** Von `start` aus die Zahl der Schritte (mindestens 1) zu jedem Knoten, den `nachbarn(nr)` erreicht, auch zu `start` selbst. */
  function abstaende(start, nachbarn) {
    const weit = new Map();
    let rand = [start];
    for (let n = 1; rand.length > 0; n++) {
      const naechste = [];
      rand.forEach((nr) => nachbarn(nr).forEach((ziel) => {
        if (weit.has(ziel)) return;
        weit.set(ziel, n);
        naechste.push(ziel);
      }));
      rand = naechste;
    }
    return weit;
  }

  /** Die Nummern der Knoten, von denen ein Weg ohne Ende ausgeht: was bleibt, wenn man Sackgassen nach und nach streicht. */
  function knotenOhneEnde(nach, von) {
    const wege = nach.map((liste) => liste.length);
    const bleibt = nach.map(() => true);
    const sackgassen = [];
    wege.forEach((n, nr) => { if (n === 0) sackgassen.push(nr); });
    while (sackgassen.length > 0) {
      const nr = sackgassen.pop();
      bleibt[nr] = false;
      von[nr].forEach((davor) => {
        wege[davor] -= 1;
        if (wege[davor] === 0) sackgassen.push(davor);
      });
    }
    return bleibt;
  }

  /**
   * Ob die Anlage in diesen zusammenhängenden Knoten bleiben kann (`kanten` sind die Durchläufe zwischen ihnen): nicht, wenn
   * eine Einheit in jedem ansteht und auf keinem Durchlauf schaltet. Jede anstehende Änderung geschieht nach endlicher Zeit,
   * solange ihr Grund besteht; ihr Schalten führt hier hinaus. Für alle Knoten zusammen zu fragen genügt: Was in allen
   * ansteht und nie schaltet, tut es auch auf jedem kleineren Kreis darin.
   */
  function kannBleiben(knoten, kanten) {
    return knoten[0].offen.every((u) => (
      knoten.some((x) => !enthaelt(x.offen, u)) || kanten.some((f) => enthaelt(f.einheiten, u))
    ));
  }

  /**
   * Sucht unter den Zuständen eines Einschwingens die Kreise, aus denen die Anlage nicht von selbst herausfindet: je
   * zusammenhängendem Teil { dabei (Menge der Knoten), schwingend (was darin schaltet, sortiert) }. Ein Gleichstand zählt
   * nicht als Weg: Er ist ein einzelner möglicher Augenblick, und ein Kreis, der nur besteht, wenn er sich jedes Mal
   * wiederholt, ist kein Dauerzustand. Ebenso wenig zählt ein Kreis, den eine anstehende Änderung beendet (siehe `kannBleiben`).
   */
  function sucheKreise(knoten) {
    const kanten = knoten.map((x) => x.folgen.filter((f) => !f.gleichstand));
    const nach = kanten.map((liste) => liste.map((f) => f.ziel));
    const von = knoten.map(() => []);
    nach.forEach((liste, nr) => liste.forEach((ziel) => von[ziel].push(nr)));
    const bleibt = knotenOhneEnde(nach, von);
    const erledigt = new Set();
    const kreise = [];
    knoten.forEach((x, nr) => {
      if (!bleibt[nr] || erledigt.has(nr)) return;
      const hin = abstaende(nr, (i) => nach[i].filter((ziel) => bleibt[ziel]));
      if (!hin.has(nr)) return;
      const zurueck = abstaende(nr, (i) => von[i]);
      const dabei = new Set(Array.from(hin.keys()).filter((i) => zurueck.has(i)));
      dabei.forEach((i) => erledigt.add(i));
      const innen = [];
      dabei.forEach((i) => kanten[i].forEach((f) => { if (dabei.has(f.ziel)) innen.push(f); }));
      if (!kannBleiben(Array.from(dabei).map((i) => knoten[i]), innen)) return;
      const namen = innen.reduce((summe, f) => summe.concat(f.geaendert), []);
      kreise.push({ dabei: dabei, schwingend: eindeutigSortiert(namen) });
    });
    return kreise;
  }

  /** Der kürzeste Kreis ohne Gleichstand durch den Knoten nr, der in der Menge `dabei` bleibt: [{ nr, folge }]. */
  function kreisDurch(knoten, dabei, nr) {
    const davor = new Map();
    const warte = [nr];
    for (let i = 0; i < warte.length && !davor.has(nr); i++) {
      knoten[warte[i] ].folgen.forEach((f) => {
        if (f.gleichstand || !dabei.has(f.ziel) || davor.has(f.ziel)) return;
        davor.set(f.ziel, { nr: warte[i], folge: f });
        warte.push(f.ziel);
      });
    }
    const kreis = [];
    let x = nr;
    do {
      kreis.push(davor.get(x));
      x = davor.get(x).nr;
    } while (x !== nr);
    return kreis.reverse();
  }

  /** Alle Knoten, von denen aus die Menge `ziele` erreichbar ist, sie selbst eingeschlossen. */
  function dieErreichen(knoten, ziele) {
    const von = knoten.map(() => []);
    knoten.forEach((x, nr) => x.folgen.forEach((f) => von[f.ziel].push(nr)));
    const dabei = new Set(ziele);
    const warte = Array.from(ziele);
    while (warte.length > 0) {
      von[warte.pop()].forEach((nr) => {
        if (dabei.has(nr)) return;
        dabei.add(nr);
        warte.push(nr);
      });
    }
    return dabei;
  }

  /**
   * Worauf es auf einem Weg ankommt, damit er in der Menge `bleibt` bleibt: je Schritt { nr, folge } des Weges, wer dort vor
   * wem schalten muss, weil der andere als Erster hinausführte. Die Form der Einträge steht an `einschwingen` (`ordnung`).
   */
  function entscheidend(anlage, knoten, weg, bleibt, immer) {
    const liste = [];
    weg.forEach((s) => {
      if (s.folge.gleichstand) {
        liste.push({ immer: immer, gleichzeitig: true, einheiten: s.folge.wettlauf.einheiten, vor: null });
      }
      if (!s.folge.zuerst) return;
      knoten[s.nr].folgen.forEach((f) => {
        if (!f.zuerst || f === s.folge || bleibt.has(f.ziel)) return;
        liste.push({
          immer: immer, gleichzeitig: false, einheiten: [nachAussen(anlage, s.folge.zuerst)], vor: nachAussen(anlage, f.zuerst),
        });
      });
    });
    return liste;
  }

  /** Mehr Bedingungen fasst kein Satz mehr verständlich. */
  const MAX_ORDNUNG = 2;

  /** Die Bedingungen ohne Doppelte; leer, wenn sie sich widersprechen oder zu viele sind: Dann hilft keine kurze Regel. */
  function knappeOrdnung(liste) {
    const text = (x) => JSON.stringify([x.immer, x.gleichzeitig, x.einheiten, x.vor]);
    const texte = liste.map(text);
    // „Jedes Mal“ schließt das eine Mal auf dem Weg in den Kreis ein.
    const jedesMal = (x) => !x.immer && texte.indexOf(text(Object.assign({}, x, { immer: true }))) >= 0;
    const einmal = liste.filter((x, i) => texte.indexOf(texte[i]) === i && !jedesMal(x));
    const gegenteil = (x) => x.vor !== null && texte.indexOf(text(Object.assign({}, x, { einheiten: [x.vor], vor: x.einheiten[0] }))) >= 0;
    return einmal.length > MAX_ORDNUNG || einmal.some(gegenteil) ? [] : einmal;
  }

  // ---------------- Einschwingen ----------------
  /**
   * So viele Zustände darf die Suche in einem Schritt über den ersten Weg hinaus betrachten: Ihre Zahl wächst mit jedem
   * unabhängigen Wettlauf auf ein Vielfaches. Darüber lässt sich der Plan nicht prüfen.
   */
  const MAX_ZUSTAENDE = 1000;

  function ausfuehren(anlage, z, d) {
    const danach = kopiere(anlage, z);
    const geaendert = [];
    if (d.w.anziehen.length + d.w.ausAn.length > 0 && d.w.abfallen.length + d.w.ausAb.length > 0) {
      ueberlappungsprobe(anlage, danach, d.w, geaendert);
    }
    wendeAn(anlage, danach, d.w, geaendert);
    return {
      zustand: danach, geaendert: geaendert, einheiten: d.einheiten, zuerst: d.zuerst, wettlauf: d.wettlauf, gleichstand: d.gleichstand,
    };
  }

  /**
   * Die Zustände, in die ein Durchlauf aus z führen kann: [{ zustand, geaendert, einheiten, zuerst, wettlauf, gleichstand }],
   * leer in Ruhe. `faelle(z, w)` sagt, was bei den Änderungen w geschehen kann (Form wie bei `moeglicheDurchlaeufe`).
   */
  function durchlauf(anlage, z, faelle) {
    const a = auswertenRoh(anlage, stellungVon(anlage, z));
    if (a.loestAus.length > 0) {
      // Der Schutz greift zuerst; danach wird neu beurteilt.
      const danach = kopiere(anlage, z);
      const geaendert = [];
      loeseAus(anlage, danach, a.loestAus, geaendert);
      return [{ zustand: danach, geaendert: geaendert, einheiten: [], zuerst: null, wettlauf: null, gleichstand: false }];
    }
    const w = sollAenderungen(anlage, z, a);
    if (w.ruhig) return [];
    return faelle(z, w).map((d) => ausfuehren(anlage, z, d));
  }

  function folgeZu(f, ziel) {
    return {
      ziel: ziel, geaendert: f.geaendert, einheiten: f.einheiten, zuerst: f.zuerst, wettlauf: f.wettlauf, gleichstand: f.gleichstand,
    };
  }

  /**
   * Alle Zustände, durch die das Einschwingen vom Zustand `anfang` aus gehen kann, als Breitensuche: { knoten, zuGross,
   * ohneEnde }. Ein Knoten ist { zustand, tiefe, offen (Einheiten, die dort anstehen), folgen (je möglichem Durchlauf { ziel,
   * geaendert, einheiten, zuerst, wettlauf, gleichstand }) }. `zuGross`: Die Suche überschritt MAX_ZUSTAENDE. `ohneEnde` ist
   * der Knoten, bei dem ein Weg MAX_DURCHLAEUFE erreichte, sonst null; in beiden Fällen ist der Graph unvollständig.
   */
  function einschwingGraph(anlage, anfang) {
    const knoten = [];
    const nummern = new Map();
    const nummerFuer = (zustand, tiefe) => {
      if (auswertenRoh(anlage, stellungVon(anlage, zustand)).ungeschuetzt) zustand.ks = 1;
      const schluessel = schrittSchluessel(anlage, zustand);
      if (nummern.has(schluessel)) return nummern.get(schluessel);
      nummern.set(schluessel, knoten.length);
      knoten.push({ zustand: zustand, tiefe: tiefe, offen: [], folgen: [] });
      return knoten.length - 1;
    };
    const faelle = (z, w) => moeglicheDurchlaeufe(anlage, z, w);
    nummerFuer(anfang, 0);
    for (let nr = 0; nr < knoten.length; nr++) {
      const x = knoten[nr];
      if (x.tiefe >= MAX_DURCHLAEUFE) return { knoten: knoten, zuGross: false, ohneEnde: nr };
      const folgen = durchlauf(anlage, x.zustand, faelle);
      // Der letzte Fall schaltet immer alles, was ansteht.
      if (folgen.length > 0) x.offen = folgen[folgen.length - 1].einheiten;
      x.folgen = folgen.map((f) => folgeZu(f, nummerFuer(f.zustand, x.tiefe + 1)));
      if (knoten.length - 1 - knoten[knoten.length - 1].tiefe > MAX_ZUSTAENDE) return { knoten: knoten, zuGross: true, ohneEnde: null };
    }
    return { knoten: knoten, zuGross: false, ohneEnde: null };
  }

  /**
   * Zu jedem Knoten der Weg vom Anfang mit den wenigsten Gleichständen, darunter der mit den wenigsten Durchläufen: Einen
   * Gleichstand nennt ein Weg nur, wenn es ohne ihn nicht dorthin geht. Je Knoten { gleichstaende, laenge, nr (davor), folge }.
   */
  function besteWege(knoten) {
    const wege = knoten.map(() => null);
    wege[0] = { gleichstaende: 0, laenge: 0, nr: null, folge: null };
    const warte = [0];
    for (let i = 0; i < warte.length; i++) {
      const nr = warte[i];
      const bis = wege[nr];
      knoten[nr].folgen.forEach((f) => {
        const neu = { gleichstaende: bis.gleichstaende + (f.gleichstand ? 1 : 0), laenge: bis.laenge + 1, nr: nr, folge: f };
        if (wege[f.ziel] !== null && nachWeg(neu, wege[f.ziel]) >= 0) return;
        wege[f.ziel] = neu;
        warte.push(f.ziel);
      });
    }
    return wege;
  }

  function nachWeg(a, b) {
    return a.gleichstaende - b.gleichstaende || a.laenge - b.laenge;
  }

  /** Die Schritte { nr, folge } vom Anfang bis zum Knoten nr. */
  function schritteBis(wege, nr) {
    const schritte = [];
    for (let w = wege[nr]; w.folge !== null; w = wege[w.nr]) schritte.push({ nr: w.nr, folge: w.folge });
    return schritte.reverse();
  }

  /** Von den Knoten `nummern` der mit dem besten Weg (siehe `besteWege`). */
  function bester(wege, nummern) {
    return nummern.reduce((x, nr) => ((nachWeg(wege[nr], wege[x]) || nr - x) < 0 ? nr : x));
  }

  /** Der Weg nach außen: je Durchlauf der Zustand danach und die Entscheidung, voran der Anfang. */
  function wegAussen(knoten, schritte) {
    return [{ zustand: knoten[0].zustand, wettlauf: null }]
      .concat(schritte.map((s) => ({ zustand: knoten[s.folge.ziel].zustand, wettlauf: s.folge.wettlauf })));
  }

  // --- Jede für sich ---
  // Der Graph oben lässt Unbeteiligte gemeinsam schalten und spart damit die meisten Reihenfolgen; für die Endstände genügt
  // das. Ein Kreis kann aber gerade daran hängen, dass eine von ihnen später schaltet. Deshalb sucht ein zweiter Graph, in dem
  // immer nur eine Einheit schaltet, nach weiteren Kreisen. Er betrachtet nur Einheiten, die im Kreis aufeinander wirken, und
  // die, die auf diese wirken: Alle übrigen können an einem Kreis nichts ändern, vervielfachten aber die Zahl der Reihenfolgen.
  /** Die Einheiten, die in diesem Schritt von z aus schalten können, mit ihrem Einfluss: null, wenn zwei Leiter zusammenkommen können. */
  function einflussImSchritt(anlage, z, anfangs) {
    const pole = poleDerAnlage(anlage, z);
    const alle = anlage.an.map((bm, k) => k).concat(anlage.inneres.map((c, i) => anlage.an.length + i));
    const bewegt = new Set(anfangs.map((u) => einheitsNummer(anlage, u)));
    for (;;) {
      const einfluss = einflussVon(anlage, pole, bewegt);
      if (einfluss === null) return null;
      const neu = alle.filter((v) => !bewegt.has(v) && einfluss(v).length > 0);
      if (neu.length === 0) return { bewegt: Array.from(bewegt), einfluss: einfluss };
      neu.forEach((v) => bewegt.add(v));
    }
  }

  /**
   * Die Gruppen von Einheiten (Mengen von Nummern), unter denen die Suche „jede für sich“ einen Kreis finden kann, den der erste
   * Graph nicht enthält: je Ring von Einheiten, die aufeinander wirken, dieser und alle, die auf ihn wirken. Eine Einheit, die nur auf sich
   * selbst wirkt, zählt, wenn sie sich über einen Öffner den eigenen Grund nehmen kann.
   */
  function gruppenFuerKreise(anlage, z, anfangs) {
    const schritt = einflussImSchritt(anlage, z, anfangs);
    if (schritt === null) {
      const wirkend = new Set(poleDerAnlage(anlage, z).map((p) => p.wer).filter((wer) => wer >= 0));
      return [wirkend];
    }
    const poleZu = new Map(schritt.bewegt.map((v) => [v, schritt.einfluss(v)]));
    const wirkenAuf = (v) => poleZu.get(v).map((p) => p.wer);
    const huellen = schritt.bewegt.map((v) => ({ v: v, huelle: abstaende(v, wirkenAuf) }))
      .filter((h) => h.huelle.has(h.v))
      .filter((h) => (
        wirkenAuf(h.v).some((u) => u !== h.v && abstaende(u, wirkenAuf).has(h.v))
        || h.v >= anlage.an.length || poleZu.get(h.v).some((p) => p.wer === h.v && p.oeffner)
      ))
      .map((h) => new Set(h.huelle.keys()));
    const teil = (a, b) => Array.from(a).every((v) => b.has(v));
    return huellen.filter((g, i) => !huellen.some((h, j) => j !== i && teil(g, h) && (g.size < h.size || j < i)));
  }

  /**
   * Der Graph, in dem immer nur eine Einheit aus `gruppe` schaltet, von allen Zuständen in `knoten` aus. Liefert { knoten,
   * zuGross, neu (Zahl der betrachteten Zustände) }; ein Knoten hat zusätzlich `her`: { samen: Nummer in `knoten` } oder { nr, folge }.
   */
  function graphJeFuerSich(anlage, knoten, gruppe, platz) {
    const dabei = (u) => gruppe.has(einheitsNummer(anlage, u));
    const schluesselDer = (z) => anlage.an.map((bm, k) => (gruppe.has(k) ? z.an[k] : '-')).join('') + '|' + z.ausg.join('') + '|'
      + JSON.stringify(anlage.inneres.map((c, i) => (gruppe.has(anlage.an.length + i)
        ? [z.inneres[c.id].aus, verhaltenVon(c).schluessel(kopiereJson(z.inneres[c.id].zustand))] : null)));
    const faelle = (z, w) => einheitenVon(anlage, w).filter(dabei)
      .map((u) => ({ w: nurEinheiten(anlage, w, [u]), einheiten: [u], zuerst: u, wettlauf: null, gleichstand: false }));
    const nummern = new Map();
    const liste = [];
    const nummerFuer = (zustand, her) => {
      const schluessel = schluesselDer(zustand);
      if (nummern.has(schluessel)) return nummern.get(schluessel);
      nummern.set(schluessel, liste.length);
      liste.push({ zustand: zustand, her: her, offen: [], folgen: [] });
      return liste.length - 1;
    };
    knoten.forEach((x, nr) => { if (x.folgen.length > 0) nummerFuer(x.zustand, { samen: nr }); });
    const samen = liste.length;
    for (let nr = 0; nr < liste.length; nr++) {
      const x = liste[nr];
      const folgen = durchlauf(anlage, x.zustand, faelle);
      x.offen = folgen.reduce((summe, f) => summe.concat(f.einheiten), []);
      x.folgen = folgen.map((f) => {
        const folge = folgeZu(f, -1);
        folge.ziel = nummerFuer(f.zustand, { nr: nr, folge: folge });
        return folge;
      });
      if (liste.length - samen > platz) return { knoten: liste, zuGross: true, neu: liste.length - samen };
    }
    return { knoten: liste, zuGross: false, neu: liste.length - samen };
  }

  // --- Ergebnis ---
  /**
   * Das Feld `ordnung` eines Schwingens (Form an `einschwingen`): `hin` sind die Bedingungen auf dem Weg zum Knoten nr, dazu
   * kommen die auf dem kürzesten Kreis durch ihn. Leer, wenn dieser Kreis allein kein Schwingen ist.
   */
  function ordnungVon(anlage, knoten, kreis, nr, hin) {
    const runde = kreisDurch(knoten, kreis.dabei, nr);
    const fair = kannBleiben(runde.map((s) => knoten[s.nr]), runde.map((s) => s.folge));
    return fair ? knappeOrdnung(hin.concat(entscheidend(anlage, knoten, runde, kreis.dabei, true))) : [];
  }

  /** Das Schwingen aus dem ersten Graphen: null oder die Form, die an `einschwingen` steht. */
  function schwingenImGraphen(anlage, knoten, wege, endstaende) {
    const kreise = sucheKreise(knoten);
    if (kreise.length === 0) return null;
    const nr = bester(wege, kreise.reduce((summe, k) => summe.concat(Array.from(k.dabei)), []));
    const kreis = kreise.find((k) => k.dabei.has(nr));
    const schritte = schritteBis(wege, nr);
    const immer = endstaende.length === 0;
    const vonHier = abstaende(nr, (i) => knoten[i].folgen.map((f) => f.ziel));
    const hin = entscheidend(anlage, knoten, schritte, dieErreichen(knoten, kreis.dabei), false);
    return {
      zustand: knoten[nr].zustand,
      durchlaeufe: schritte.length + kreisDurch(knoten, kreis.dabei, nr).length,
      weg: wegAussen(knoten, schritte),
      immer: immer,
      abHier: immer || !endstaende.some((e) => vonHier.has(e)),
      ordnung: immer ? [] : ordnungVon(anlage, knoten, kreis, nr, hin),
      kreise: kreise.map((k) => k.schwingend).filter((n, i, alle) => alle.findIndex((m) => m.join('|') === n.join('|')) === i),
    };
  }

  /** Das Schwingen aus dem Graphen g „jede für sich“, wenn der erste Graph keinen Kreis hat; null ohne Kreis. */
  function schwingenJeFuerSich(anlage, knoten, wege, g) {
    const kreise = sucheKreise(g.knoten);
    if (kreise.length === 0) return null;
    const nr = kreise.reduce((x, k) => Math.min(x, Math.min.apply(null, Array.from(k.dabei))), Infinity);
    const kreis = kreise.find((k) => k.dabei.has(nr));
    const allein = [];
    let her = g.knoten[nr].her;
    for (; her.samen === undefined; her = g.knoten[her.nr].her) allein.unshift(her);
    const schritte = schritteBis(wege, her.samen);
    const erster = g.knoten.reduce((summe, x, i) => (x.her.samen === undefined ? summe : summe.concat([ [x.her.samen, i] ])), []);
    const imKreis = dieErreichen(g.knoten, kreis.dabei);
    const samenBleibt = dieErreichen(knoten, erster.filter((p) => imKreis.has(p[1])).map((p) => p[0]));
    const hin = entscheidend(anlage, knoten, schritte, samenBleibt, false)
      .concat(entscheidend(anlage, g.knoten, allein, imKreis, false));
    return {
      zustand: g.knoten[nr].zustand,
      durchlaeufe: schritte.length + allein.length + kreisDurch(g.knoten, kreis.dabei, nr).length,
      weg: wegAussen(knoten, schritte).concat(allein.map((s) => ({ zustand: g.knoten[s.folge.ziel].zustand, wettlauf: null }))),
      immer: false,
      abHier: false,
      ordnung: ordnungVon(anlage, g.knoten, kreis, nr, hin),
      kreise: kreise.map((k) => k.schwingend),
    };
  }

  /** Das Schwingen, wenn ein Weg die Obergrenze der Durchläufe erreicht: Es schalten die Namen der letzten zwei. */
  function schwingenOhneEnde(knoten, wege, nr) {
    const schritte = schritteBis(wege, nr);
    const letzte = schritte.slice(-2).reduce((summe, s) => summe.concat(s.folge.geaendert), []);
    const einziger = knoten.length === schritte.length + 1;
    return {
      zustand: knoten[nr].zustand,
      durchlaeufe: schritte.length,
      weg: wegAussen(knoten, schritte),
      immer: einziger,
      abHier: einziger,
      ordnung: [],
      kreise: [eindeutigSortiert(letzte)],
    };
  }

  /**
   * Die Graphen „jede für sich“ zu den Gruppen, für die `zaehlt(gruppe)` gilt; null, wenn sie zusammen mit dem ersten Graphen
   * mehr als MAX_ZUSTAENDE Zustände haben. Steht nirgends mehr als eine Einheit an, gleichen sie dem ersten und es gibt keine.
   */
  function graphenJeFuerSich(anlage, knoten, zaehlt) {
    if (!knoten.some((x) => x.offen.length > 1)) return [];
    let platz = MAX_ZUSTAENDE - (knoten.length - 1 - knoten[knoten.length - 1].tiefe);
    const graphen = [];
    for (const gruppe of gruppenFuerKreise(anlage, knoten[0].zustand, knoten[0].offen).filter(zaehlt)) {
      const g = graphJeFuerSich(anlage, knoten, gruppe, platz);
      if (g.zuGross) return null;
      platz -= g.neu;
      graphen.push(g);
    }
    return graphen;
  }

  /** Weitere Kreise, wenn immer nur eine Einheit schaltet: { schwingen, zuGross }. */
  function sucheJeFuerSich(anlage, knoten, wege) {
    // Eine Einheit allein findet der erste Graph.
    const graphen = graphenJeFuerSich(anlage, knoten, (gruppe) => gruppe.size > 1);
    if (graphen === null) return { schwingen: null, zuGross: true };
    const funde = graphen.map((g) => schwingenJeFuerSich(anlage, knoten, wege, g)).filter((s) => s !== null);
    if (funde.length === 0) return { schwingen: null, zuGross: false };
    const kreise = funde.reduce((summe, s) => summe.concat(s.kreise), []);
    return { schwingen: Object.assign({}, funde[0], { kreise: kreise }), zuGross: false };
  }

  /**
   * Ob eine Anlage, die im ersten Graphen nie zur Ruhe kommt, es auch dann nicht tut, wenn jede Einheit für sich schaltet: Dafür
   * muss eine Gruppe in jeder Reihenfolge weiterschalten, oder alle zusammen, wenn je nach Verlauf eine andere nicht zur Ruhe
   * kommt. Lässt sich das nicht zu Ende suchen, gilt es nicht als sicher.
   */
  function schwingtImmer(anlage, knoten) {
    const rastlos = (g) => g.knoten.every((x) => x.folgen.length > 0);
    const graphen = graphenJeFuerSich(anlage, knoten, () => true);
    if (graphen === null) return false;
    if (graphen.length === 0 || graphen.some(rastlos)) return true;
    const alle = new Set();
    gruppenFuerKreise(anlage, knoten[0].zustand, knoten[0].offen).forEach((gruppe) => gruppe.forEach((x) => alle.add(x)));
    const g = graphJeFuerSich(anlage, knoten, alle, MAX_ZUSTAENDE);
    return !g.zuGross && rastlos(g);
  }

  /**
   * Schaltet von dem Zustand `anfang` (gehört danach dem Ergebnis) aus, bis nichts mehr schaltet
   * (docs/adr/0015-elektrische-simulation-ohne-stroeme.md), und folgt dabei jedem Verlauf eines Wettlaufs
   * (docs/adr/0021-wettlauf.md). Ohne Wettlauf ist das eine Kette.
   *
   * `ks` eines Endstands heißt genau: Auf dem Weg dorthin trat ein Kurzschluss auf (ungeschützt, auslösend oder in der
   * Überlappung) oder ein ungeschützter besteht im Endstand. Ein Kurzschluss, den ein Schutzorgan im selben Schritt
   * beendet hat, zählt; im Folgeschritt ist `ks` wieder 0. Zustände, die sich nur in `ks` unterscheiden, sind hier verschieden.
   *
   * Eine Einheit im Ergebnis ist { art: 'anziehen' | 'abfallen' | 'umschalten', bm (Index des Betriebsmittels, null bei einem
   * Bauteil mit Innenleben), inneres (dessen Index, sonst null), name }.
   *
   * Ergebnis { endstaende, schwingen, zuGross }:
   *   endstaende [{ zustand, durchlaeufe, weg }], jeder Zustand der Ruhe einmal, nach dem Weg dorthin sortiert: der mit den
   *              wenigsten Gleichständen zuerst, darunter der mit den wenigsten Durchläufen. `durchlaeufe` zählt die Durchläufe,
   *              in denen etwas geschaltet hat. `weg` ist die Folge [{ zustand, wettlauf }]: voran der Anfang, dann je Durchlauf
   *              der Zustand danach und, wenn in ihm ein Wettlauf entschieden wurde, { gleichzeitig, beteiligte: [Einheit],
   *              einheiten: [Einheit] }, sonst null. Ohne `gleichzeitig` ist die eine Einheit in `einheiten` die, die zuerst
   *              schaltet, sonst sind es alle, die im selben Augenblick schalten; `beteiligte` sind alle, die um die Wette schalten.
   *   schwingen  null oder { zustand, durchlaeufe, weg, immer, abHier, ordnung, kreise }: Die Anlage kann in einen Kreis geraten,
   *              in dem sich ihr Zustand wiederholt (siehe `sucheKreise`); `weg` führt bis dorthin.
   *                immer    true: Sie kommt in keinem Verlauf zur Ruhe.
   *                abHier   true: Nach diesem Weg kommt sie nicht mehr zur Ruhe.
   *                ordnung  worauf es ankommt, damit sie schwingt: [{ immer (jedes Mal, nicht nur auf dem Weg in den Kreis),
   *                         gleichzeitig, einheiten: [Einheit], vor: Einheit oder null }]. Mit `gleichzeitig` schalten die
   *                         Einheiten im selben Augenblick, sonst schaltet die eine vor `vor`. Leer bei `immer` und wenn
   *                         sich keine kurze Regel angeben lässt.
   *                kreise   je Kreis die sortierten Namen dessen, was darin schaltet.
   *              Schwingen heißt auch, wenn ein Weg die Obergrenze von 10000 Durchläufen erreicht; dann nennt `kreise` die Namen
   *              der letzten zwei Durchläufe.
   *   zuGross    true: Es gibt mehr mögliche Zustände, als sich betrachten lassen (MAX_ZUSTAENDE); dann ist `endstaende` leer
   *              und `schwingen` null, denn über den Rest ist nichts bekannt.
   */
  function einschwingen(anlage, anfang) {
    anfang.ks = 0;
    const g = einschwingGraph(anlage, anfang);
    const zuGross = { endstaende: [], schwingen: null, zuGross: true };
    if (g.zuGross) return zuGross;
    const wege = besteWege(g.knoten);
    const ruhend = g.knoten.map((x, nr) => nr).filter((nr) => (
      g.knoten[nr].folgen.length === 0 && (g.ohneEnde === null || nr < g.ohneEnde)
    )).sort((a, b) => nachWeg(wege[a], wege[b]) || a - b);
    const endstaende = ruhend.map((nr) => {
      const schritte = schritteBis(wege, nr);
      return { zustand: g.knoten[nr].zustand, durchlaeufe: schritte.length, weg: wegAussen(g.knoten, schritte) };
    });
    const ergebnis = (schwingen) => ({ endstaende: endstaende, schwingen: schwingen, zuGross: false });
    if (g.ohneEnde !== null) return ergebnis(schwingenOhneEnde(g.knoten, wege, g.ohneEnde));
    const schwingen = schwingenImGraphen(anlage, g.knoten, wege, ruhend);
    if (schwingen !== null) {
      const sicher = !schwingen.immer || schwingtImmer(anlage, g.knoten);
      return ergebnis(sicher ? schwingen : Object.assign(schwingen, { immer: false, abHier: false }));
    }
    const allein = sucheJeFuerSich(anlage, g.knoten, wege);
    return allein.zuGross ? zuGross : ergebnis(allein.schwingen);
  }

  /** Die Einheiten einer Liste, jedes Betriebsmittel und jedes Bauteil mit Innenleben einmal, nach Namen. */
  function einmalJeGeraet(einheiten) {
    const gleich = (a, b) => a.bm === b.bm && a.inneres === b.inneres;
    return einheiten.filter((u, i) => einheiten.findIndex((x) => gleich(x, u)) === i).sort((a, b) => vergleiche(a.name, b.name));
  }

  /**
   * Das eine Ergebnis für `einschalten` und `schritt` aus allen: das Schwingen, sonst der erste Endstand. Zu groß zum
   * Durchrechnen heißt: Der Zustand bleibt der vom Anfang des Schritts, und nichts ist über ihn hinaus bekannt.
   */
  function einErgebnis(r, anfang) {
    if (r.fehler !== undefined) return r;
    const fest = { stabil: false, schwingend: [], immer: false, ordnung: [], durchlaeufe: 0, wettlauf: [], zuGross: r.zuGross };
    if (r.zuGross) return Object.assign(fest, { zustand: anfang });
    if (r.schwingen !== null) {
      const s = r.schwingen;
      return Object.assign(fest, {
        zustand: s.zustand, schwingend: eindeutigSortiert(s.kreise.reduce((summe, k) => summe.concat(k), [])), immer: s.immer,
        ordnung: s.ordnung, durchlaeufe: s.durchlaeufe,
      });
    }
    const a = r.endstaende[0];
    if (a.zwischen !== undefined) fest.zwischen = a.zwischen;
    const beteiligte = r.endstaende.length < 2 ? [] : a.weg.reduce((summe, x) => summe.concat(x.wettlauf === null ? [] : x.wettlauf.beteiligte), []);
    return Object.assign(fest, { zustand: a.zustand, stabil: true, durchlaeufe: a.durchlaeufe, wettlauf: einmalJeGeraet(beteiligte) });
  }

  /**
   * Der Zustand nach dem Einschalten: alle Spulen abgefallen, nichts ausgelöst, Hand- und Sensorbetätigungen wie in
   * start.bet (Liste aus 0 und 1, so lang wie `bet` der Anlage; fehlt `start` oder `bet`, ist alles in Ruhelage),
   * jedes Bauteil mit Innenleben beginnt mit dem Zustand aus `erzeuge` und Ausgängen 0.
   * Liefert { zustand }, noch nicht eingeschwungen, oder { fehler: 'Satz' }.
   */
  function startZustand(anlage, start) {
    const f = anlageFehler(anlage);
    if (f !== null) return { fehler: f };
    let bet = anlage.bet.map(() => 0);
    if (start !== undefined && start !== null) {
      if (!istObjekt(start)) return { fehler: 'Der Start muss ein Objekt sein.' };
      if (start.bet !== undefined) {
        if (!istNullEins(start.bet, anlage.bet.length)) {
          return { fehler: 'Der Start passt nicht zur Anlage: bet muss eine Liste aus 0 und 1 sein, so lang wie in der Anlage.' };
        }
        bet = start.bet.slice();
      }
    }
    const inneres = ohnePrototyp();
    anlage.inneres.forEach((c) => {
      inneres[c.id] = { zustand: kopiereJson(c.start), aus: nullen(c.ausgaenge.length) };
    });
    const zustand = { bet: bet, ausg: anlage.ausg.map(() => 0), an: anlage.an.map(() => 0), ks: 0, inneres: inneres };
    if (hatZeit(anlage)) {
      const u = start && start.umwelt !== undefined ? start.umwelt : {};
      if (!istObjekt(u)) return { fehler: 'Die Umwelt des Starts muss ein Objekt sein.' };
      // Ohne Angabe stehen alle Schaltuhren auf 0; gleiche Zustände haben so gleiche Schlüssel.
      const aus = uhrenVon(anlage, 0);
      Object.keys(aus).forEach((id) => { aus[id] = aus[id].map(() => 0); });
      const umwelt = Object.assign({ zeit: 0, keim: 0, uhr: aus }, u);
      if (!istUmwelt(umwelt)) return { fehler: 'Die Umwelt des Starts braucht ganze Zahlen bei zeit und keim und Pegel bei uhr.' };
      zustand.umwelt = { zeit: umwelt.zeit, keim: umwelt.keim, uhr: kopiereUhr(anlage, umwelt.uhr) };
    }
    return { zustand: zustand };
  }

  /** Einschalten und einschwingen; Ergebnis wie bei `einschwingen`, bei einer Eingabe, die nicht passt, { fehler: 'Satz' }. */
  function einschaltenAlle(anlage, start) {
    const s = startZustand(anlage, start);
    return s.fehler !== undefined ? s : einschwingen(anlage, s.zustand);
  }

  const NEBENSATZVERBEN = { anziehen: 'anzieht', abfallen: 'abfällt', umschalten: 'umschaltet' };

  /**
   * Eine Bedingung aus `ordnung` (siehe `einschwingen`) als Nebensatz nach „wenn“: „K3 jedes Mal abfällt, bevor K2 anzieht“.
   * Auch eine Entscheidung eines Wettlaufs, ergänzt um `vor: null`, ist eine: „Q2 zuerst anzieht“.
   */
  function bedingungText(x) {
    const nebensatz = (u, wort) => u.name + wort + ' ' + NEBENSATZVERBEN[u.art];
    if (x.gleichzeitig) {
      const namen = x.einheiten.map((u) => u.name);
      return namen.slice(0, -1).join(', ') + ' und ' + namen[namen.length - 1] + ' im selben Augenblick schalten';
    }
    if (x.vor === null) return nebensatz(x.einheiten[0], ' zuerst');
    return nebensatz(x.einheiten[0], x.immer ? ' jedes Mal' : '') + ', bevor ' + nebensatz(x.vor, '');
  }

  function einschalten(anlage, start) {
    const s = startZustand(anlage, start);
    return s.fehler !== undefined ? s : einErgebnis(einschwingen(anlage, kopiere(anlage, s.zustand)), s.zustand);
  }

  function eingeschwungen(anlage, z) {
    const a = auswertenRoh(anlage, stellungVon(anlage, z));
    return a.loestAus.length === 0 && sollAenderungen(anlage, z, a).ruhig;
  }

  /** Die Zeit in Sekunden, die im Plan am Hauptsymbol der Spule steht, sonst die der Aufgabe, sonst null. */
  function zeitVon(anlage, bm) {
    const haupt = anlage.bauteile.find((b) => b.id === bm.haupt[0]);
    if (haupt && typeof haupt.zeit === 'number') return haupt.zeit;
    return typeof bm.zeit === 'number' ? bm.zeit : null;
  }

  /** `ereignisse` für einen geprüften Zustand. */
  function zeitEreignisse(anlage, zustand) {
    const a = auswertenRoh(anlage, stellungVon(anlage, zustand));
    const liste = [];
    anlage.an.forEach((bmIndex, k) => {
      const bm = anlage.betriebsmittel[bmIndex];
      const verzoegerung = relaisRegel(bm.art, a.erregt[k] === 1, zustand.an[k] ? 1 : 0).ausstehend;
      if (verzoegerung !== null) {
        liste.push({ art: 'zeit', k: k, kennzeichen: bm.name, verzoegerung: verzoegerung, zeit: zeitVon(anlage, bm) });
      }
    });
    return liste;
  }

  /**
   * Die Zeitabläufe der Relais, die gerade ausstehen, nach k sortiert: anzugverzögert, wenn erregt und nicht
   * angezogen, abfallverzögert, wenn nicht erregt und angezogen. „Erregt“ ist, was `auswerten` für den Zustand sagt.
   * Jeder Eintrag lässt sich unverändert an `schritt` geben:
   * { art: 'zeit', k (Platz in `an`), kennzeichen, verzoegerung ('anzug' oder 'abfall'), zeit (Sekunden aus dem Plan,
   * sonst aus der Aufgabe, sonst null) }.
   *
   * Dahinter die Ereignisse der Bauteile mit Zeit, in der Reihenfolge ihres Ablaufs bei gleicher Frist:
   * { art: 'innen', c (Platz in `inneres`), b (Platz im Programm), id (Kennung des Bauteils), kennzeichen, kennung
   * (Baustein), frist (Laufzeit in ms), was (Art der Schwelle) }. Auch sie gehen unverändert an `schritt`.
   *
   * Bei einer fehlerhaften Anlage oder einem fehlerhaften Zustand kommt statt der Liste { fehler: 'Satz' }: Eine
   * Liste ist ein Array, der Fehlerwert nicht.
   */
  function ereignisse(anlage, zustand) {
    const f = anlageFehler(anlage) || zustandFehler(anlage, zustand);
    if (f !== null) return { fehler: f };
    return zeitEreignisse(anlage, zustand).concat(innenEreignisse(anlage, zustand));
  }

  /** Die Ereignisse der Bauteile mit Zeit eines geprüften Zustands, siehe `ereignisse`. */
  function innenEreignisse(anlage, zustand) {
    const liste = [];
    anlage.inneres.forEach((c, i) => {
      if (c.zeit !== true) return;
      verhaltenVon(c).ereignisse(kopiereJson(zustand.inneres[c.id].zustand)).forEach((e) => {
        liste.push({
          art: 'innen', c: i, b: e.b, id: c.id, kennzeichen: c.bezeichnung, kennung: e.kennung, frist: e.frist, was: e.art,
        });
      });
    });
    const lage = (e) => anlage.inneres[e.c].lage;
    return liste.sort((x, y) => lage(x)[0] - lage(y)[0] || lage(x)[1] - lage(y)[1] || x.c - y.c || x.b - y.b);
  }

  // ------------------------------------------------------------------
  // Schaltuhren
  // ------------------------------------------------------------------
  const istZeitpunkt = (ms) => Number.isInteger(ms);
  const ZEITPUNKT_FEHLER = 'Die Kalenderzeit muss eine ganze Zahl von Millisekunden sein.';

  /** Die Bauteile mit Schaltuhren. */
  function mitUhren(anlage) {
    return anlage.inneres.filter((c) => c.zeit === true && verhaltenVon(c).uhren !== undefined);
  }

  function uhrenVon(anlage, kalenderMs) {
    const werte = ohnePrototyp();
    anlage.inneres.forEach((c) => {
      if (c.zeit !== true) return;
      const v = verhaltenVon(c);
      werte[c.id] = v.uhren === undefined ? [] : v.uhren(kopiereJson(c.start), kalenderMs);
    });
    return werte;
  }

  function uhren(anlage, kalenderMs) {
    const f = anlageFehler(anlage) || (istZeitpunkt(kalenderMs) ? null : ZEITPUNKT_FEHLER);
    return f !== null ? { fehler: f } : uhrenVon(anlage, kalenderMs);
  }

  function naechsterSchaltpunkt(anlage, kalenderMs) {
    const f = anlageFehler(anlage) || (istZeitpunkt(kalenderMs) ? null : ZEITPUNKT_FEHLER);
    if (f !== null) return { fehler: f };
    const punkte = mitUhren(anlage)
      .map((c) => ({ id: c.id, p: verhaltenVon(c).naechsterSchaltpunkt(kopiereJson(c.start), kalenderMs) }))
      .filter((x) => x.p !== null);
    if (punkte.length === 0) return null;
    const bei = Math.min.apply(null, punkte.map((x) => x.p.bei));
    const werte = uhrenVon(anlage, bei);
    const impuls = ohnePrototyp();
    Object.keys(werte).forEach((id) => { impuls[id] = werte[id].map(() => 0); });
    punkte.filter((x) => x.p.bei === bei).forEach((x) => { impuls[x.id] = x.p.impuls.slice(); });
    return { bei: bei, werte: werte, impuls: impuls };
  }

  function uhrSchluesselVon(anlage, werte) {
    return anlage.inneres.filter((c) => c.zeit === true)
      .map((c) => (hat(werte, c.id) ? werte[c.id].join('') : '')).join(',');
  }

  function uhrSchluessel(anlage, werte) {
    const f = anlageFehler(anlage) || (istUhrWerte(werte) ? null : 'Die Werte der Schaltuhren sind nicht lesbar.');
    return f !== null ? { fehler: f } : uhrSchluesselVon(anlage, werte);
  }

  function uhrGraph(anlage) {
    const f = anlageFehler(anlage);
    if (f !== null) return { fehler: f };
    const dabei = mitUhren(anlage);
    const alsWerte = (listen) => {
      const werte = ohnePrototyp();
      anlage.inneres.forEach((c) => { if (c.zeit === true) werte[c.id] = []; });
      dabei.forEach((c, i) => { werte[c.id] = listen[i].slice(); });
      return werte;
    };
    if (dabei.length === 0) {
      const leer = alsWerte([]);
      return { starts: [leer], folgen: { [uhrSchluesselVon(anlage, leer)]: [] } };
    }
    if (dabei.some((c) => c.verhalten !== dabei[0].verhalten)) {
      throw new Error('PlanSim: Schaltuhren verschiedener Verhalten lassen sich nicht gemeinsam schalten.');
    }
    const g = verhaltenVon(dabei[0]).uhrGraph(dabei.map((c) => kopiereJson(c.start)));
    const folgen = {};
    g.starts.forEach((start) => {
      const eigener = start.map((liste) => liste.join('')).join(',');
      folgen[uhrSchluesselVon(anlage, alsWerte(start))] = g.folgen[eigener].map((x) => (
        { werte: alsWerte(x.werte), impuls: alsWerte(x.impuls) }));
    });
    return { starts: g.starts.map(alsWerte), folgen: folgen };
  }

  /** Wendet ein Ereignis `eingang` an z an; liefert { fehler } bei einem unzulässigen Ereignis, sonst null. */
  function wendeEingangAn(z, ereignis) {
    if (ereignis.liste !== 'bet' && ereignis.liste !== 'ausg') {
      return { fehler: 'Ein Eingang gehört zu einer Betätigung oder zu einem Schutzorgan.' };
    }
    const i = ereignis.i;
    if (!Number.isInteger(i) || i < 0 || i >= z[ereignis.liste].length) {
      const was = ereignis.liste === 'bet' ? 'Betätigungen' : 'Schutzorgane';
      return { fehler: 'Den Eingang ' + i + ' gibt es bei den ' + was + ' nicht.' };
    }
    z[ereignis.liste][i] = z[ereignis.liste][i] ? 0 : 1;
    return null;
  }

  /** Wendet ein Ereignis `zeit` an z an (`zustand` ist der Zustand vor dem Schritt); liefert { fehler } oder null. */
  function wendeZeitAn(anlage, zustand, z, ereignis) {
    const offen = zeitEreignisse(anlage, zustand).find((e) => e.k === ereignis.k);
    if (!offen) {
      const k = ereignis.k;
      if (Number.isInteger(k) && k >= 0 && k < anlage.an.length) {
        return { fehler: 'Für ' + spulenName(anlage, k) + ' steht kein Zeitablauf aus.' };
      }
      return { fehler: 'Ein Zeitablauf mit der Nummer ' + k + ' gibt es nicht.' };
    }
    z.an[offen.k] = offen.verzoegerung === 'anzug' ? 1 : 0;
    return null;
  }

  /** Wendet ein Ereignis `innen` an z an (`zustand` ist der Zustand vor dem Schritt); liefert { fehler } oder null. */
  function wendeInnenAn(anlage, zustand, z, ereignis) {
    const offen = innenEreignisse(anlage, zustand).find((e) => e.c === ereignis.c && e.b === ereignis.b);
    if (!offen) return { fehler: 'Für diesen Baustein steht kein Zeitablauf aus.' };
    const c = anlage.inneres[offen.c];
    const r = verhaltenVon(c).laeuftAb(z.inneres[c.id].zustand, offen.b, umweltVon(anlage, z, offen.c));
    z.inneres[c.id].zustand = r.zustand;
    return null;
  }

  /**
   * Wendet ein Ereignis `uhr` an z an; liefert { fehler } oder { dann }: Bei einem Impuls stehen die Pegel zunächst mit
   * ihm da, und `dann` sind die Pegel, die nach dem Einschwingen gelten.
   */
  function wendeUhrAn(anlage, z, ereignis) {
    const impuls = ereignis.impuls === undefined ? {} : ereignis.impuls;
    if (!istUhrWerte(ereignis.werte) || !istUhrWerte(impuls)) return { fehler: 'Die Werte der Schaltuhren sind nicht lesbar.' };
    const werte = kopiereUhr(anlage, ereignis.werte);
    if (!Object.keys(impuls).some((id) => impuls[id].indexOf(1) >= 0)) {
      z.umwelt.uhr = werte;
      return { dann: null };
    }
    const mitImpuls = kopiereUhr(anlage, werte);
    Object.keys(mitImpuls).forEach((id) => {
      if (hat(impuls, id)) mitImpuls[id] = mitImpuls[id].map((w, k) => w | (impuls[id][k] || 0));
    });
    z.umwelt.uhr = mitImpuls;
    return { dann: werte };
  }

  /**
   * Der Impuls einer Schaltuhr: einschwingen, Impuls zurücknehmen, noch einmal einschwingen. Jeder Endstand trägt als
   * `zwischen` den Zustand mit dem Impuls; ein Schwingen oder zu viele Zustände gelten für den ganzen Schritt.
   */
  function einschwingenMitImpuls(anlage, anfang, dann) {
    const erst = einschwingen(anlage, anfang);
    if (erst.zuGross || erst.schwingen !== null) return erst;
    const zuGross = { endstaende: [], schwingen: null, zuGross: true };
    const gesehen = new Set();
    const endstaende = [];
    for (const a of erst.endstaende) {
      const z = kopiere(anlage, a.zustand);
      z.umwelt.uhr = kopiereUhr(anlage, dann);
      const zurueck = einschwingen(anlage, z);
      if (zurueck.zuGross || zurueck.schwingen !== null) return zurueck;
      for (const b of zurueck.endstaende) {
        if (a.zustand.ks === 1) b.zustand.ks = 1;
        const schluessel = schrittSchluessel(anlage, b.zustand);
        if (gesehen.has(schluessel)) continue;
        gesehen.add(schluessel);
        endstaende.push({
          zustand: b.zustand, durchlaeufe: a.durchlaeufe + b.durchlaeufe, weg: a.weg.concat(b.weg.slice(1)), zwischen: a.zustand,
        });
      }
      if (endstaende.length > MAX_ZUSTAENDE) return zuGross;
    }
    return { endstaende: endstaende, schwingen: null, zuGross: false };
  }

  function einschwingenNachEreignis(anlage, zustand, dann) {
    return dann === null ? einschwingen(anlage, zustand) : einschwingenMitImpuls(anlage, zustand, dann);
  }

  /**
   * Genau ein Ereignis, dann einschwingen. Der übergebene Zustand bleibt unverändert.
   *
   *   ereignis { art: 'eingang', liste: 'bet' | 'ausg', i }   kippt eine Hand- oder Sensorbetätigung oder löst ein
   *                 Schutzorgan aus beziehungsweise setzt es zurück; ein ausgelöstes bleibt es, bis es zurückgesetzt wird
   *   ereignis { art: 'zeit', k }   nur solange der Ablauf aussteht (siehe `ereignisse`): setzt an[k] auf 1
   *                 (anzugverzögert) oder 0 (abfallverzögert)
   * Nur bei einer Anlage mit Zeit (siehe `hatZeit`):
   *   ereignis { art: 'innen', c, b }   der ausstehende Ablauf eines Bausteins (siehe `ereignisse`)
   *   ereignis { art: 'uhr', werte, impuls? }   die Schaltuhren stehen auf `werte` (Form wie bei `uhren`); wo `impuls` 1
   *                 ist, war der Pegel dazwischen einen eingeschwungenen Schritt lang 1. Das Ergebnis trägt dann als
   *                 `zwischen` den Zustand mit dem Impuls.
   * Jedes Ereignis darf `zeitpunkt` (Laufzeit in ms) nennen: Zu ihm geschieht es, und Folgezeiten beginnen dort. Ohne
   * ihn bleibt die Zeit des Zustands.
   *
   * Ergebnis wie bei `einschwingen` (Zustand siehe Dateikopf). Ein Schritt aus einem nicht eingeschwungenen Zustand, mit
   * einer fehlerhaften Anlage oder einem fehlerhaften Zustand oder mit einem unzulässigen Ereignis ist ein Eingabefehler
   * und liefert { fehler: 'Satz' } ohne Zustand.
   */
  function schrittAlle(anlage, zustand, ereignis) {
    const s = nachEreignis(anlage, zustand, ereignis);
    return s.fehler !== undefined ? s : einschwingenNachEreignis(anlage, s.zustand, s.dann);
  }

  function schritt(anlage, zustand, ereignis) {
    const s = nachEreignis(anlage, zustand, ereignis);
    if (s.fehler !== undefined) return s;
    const r = einschwingenNachEreignis(anlage, kopiere(anlage, s.zustand), s.dann);
    // Bei einem zu großen Schritt bleibt der Zustand nach dem Ereignis; dort gilt kein Impuls mehr.
    if (s.dann !== null) s.zustand.umwelt.uhr = s.dann;
    return einErgebnis(r, s.zustand);
  }

  /** Der Zustand gleich nach dem Ereignis, noch nicht eingeschwungen: { zustand, dann (siehe `wendeUhrAn`) } oder { fehler }. */
  function nachEreignis(anlage, zustand, ereignis) {
    const f = anlageFehler(anlage) || zustandFehler(anlage, zustand);
    if (f !== null) return { fehler: f };
    if (!eingeschwungen(anlage, zustand)) {
      return { fehler: 'Der Zustand ist nicht eingeschwungen; ein Schritt geht nur von einem stabilen Zustand aus.' };
    }
    if (!istObjekt(ereignis)) return { fehler: 'Das Ereignis muss ein Objekt mit art sein.' };
    const mitZeit = hatZeit(anlage);
    const z = kopiere(anlage, zustand);
    if (mitZeit && ereignis.zeitpunkt !== undefined) {
      if (!istZeitpunkt(ereignis.zeitpunkt)) return { fehler: 'Der Zeitpunkt muss eine ganze Zahl von Millisekunden sein.' };
      z.umwelt.zeit = ereignis.zeitpunkt;
    }
    let abgelehnt;
    let dann = null;
    if (ereignis.art === 'eingang') abgelehnt = wendeEingangAn(z, ereignis);
    else if (ereignis.art === 'zeit') abgelehnt = wendeZeitAn(anlage, zustand, z, ereignis);
    else if (mitZeit && ereignis.art === 'innen') abgelehnt = wendeInnenAn(anlage, zustand, z, ereignis);
    else if (mitZeit && ereignis.art === 'uhr') {
      const r = wendeUhrAn(anlage, z, ereignis);
      abgelehnt = r.fehler !== undefined ? r : null;
      if (abgelehnt === null) dann = r.dann;
    } else {
      abgelehnt = { fehler: 'Die Art des Ereignisses muss ' + (mitZeit ? '„eingang“, „zeit“, „innen“ oder „uhr“' : '„eingang“ oder „zeit“') + ' sein.' };
    }
    return abgelehnt !== null ? abgelehnt : { zustand: z, dann: dann };
  }

  /** Je Kontakt, Schutzorgan und Hilfskontakt { '<bauteilId>': [geschlossen je Pol] }, ohne Prototyp. */
  function kontakteDerAnzeige(anlage, st) {
    const kontakte = ohnePrototyp();
    anlage.bauteile.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || (e.rolle !== 'kontakt' && e.rolle !== 'schutz')) return;
      const poleListe = [];
      const leitet = polLeitet(anlage, st, b, e);
      for (let k = 0; k < e.pole; k++) poleListe.push(leitet);
      kontakte[b.id] = poleListe;
    });
    return kontakte;
  }

  /** Je Betriebsmittel der Anlage, was die Anzeige davon braucht (siehe `anzeige`). */
  function betriebsmittelDerAnzeige(anlage, st, a) {
    return anlage.betriebsmittel.map((bm, i) => ({
      name: bm.name,
      art: bm.art,
      anwesend: !bm.abwesend,
      betaetigt: bm.liste === 'bet' && betaetigtIn(anlage, st, i) === 1,
      ausgeloest: bm.liste === 'ausg' && betaetigtIn(anlage, st, i) === 1,
      angezogen: bm.liste === 'an' && betaetigtIn(anlage, st, i) === 1,
      erregt: bm.liste === 'an' && a.erregt[bm.platz] === 1,
      leuchtet: a.leuchtet[i] === 1,
      motor: a.motor[i] === null ? null : Object.assign({}, a.motor[i]),
    }));
  }

  /** Je Bauteil mit Innenleben { versorgt, ein, aus } (siehe `anzeige`), ohne Prototyp. */
  function innenlebenDerAnzeige(anlage, st, a) {
    const innenleben = ohnePrototyp();
    anlage.inneres.forEach((c, i) => {
      innenleben[c.id] = {
        versorgt: a.innere[i].versorgt === 1,
        ein: a.innere[i].ein.slice(),
        aus: st.aus.slice(c.erster, c.erster + c.ausgaenge.length),
      };
    });
    return innenleben;
  }

  /**
   * Was eine Anzeige braucht, abgeleitet aus `auswerten` und dem Zustand; ohne Uhr, ohne Sekunden (der Ablauf der Zeit
   * gehört zum Editor). Alles darin gehört dem Aufrufer: Es sind Kopien, ihre Veränderung berührt weder Anlage noch
   * Zustand noch ein anderes Ergebnis.
   *
   * anzeige = {
   *   netze            je Netz die Leiter im Knoten (Potentiale, wie bei `auswerten`)
   *   kontakte         { '<bauteilId>': [geschlossen je Pol] } für Kontakte, Schutzorgane (Pole) und Hilfskontakte
   *   betriebsmittel   je Eintrag der Anlage: { name (wie in der Anlage), art, anwesend, betaetigt, ausgeloest,
   *                    angezogen, erregt, leuchtet (alles true/false), motor (null oder { laeuft, richtung, schaltung }) }
   *   ausgeloest       Namen der ausgelösten Schutzorgane, sortiert
   *   ereignisse       die ausstehenden Zeitabläufe der Relais (siehe `ereignisse`; die der Bauteile mit Zeit nicht)
   *   ks               true: In diesem Schritt trat ein Kurzschluss auf oder er besteht (wie `zustand.ks`)
   *   kurzschlussBleibt  true: In der Stellung des Zustands besteht ein Kurzschluss
   *   ungeschuetzt     true: Er besteht und kein Schutzorgan löst aus
   *   diagnosen        wie `diagnosen`
   *   inneres          Kopie von `zustand.inneres`
   *   innenleben       je Bauteil mit Innenleben (Schlüssel: Kennung) { versorgt (true/false), ein [0/1 je Eingang],
   *                    aus [0/1 je Ausgang] }
   * }
   * `kontakte`, `inneres` und `innenleben` haben keinen Prototyp: Jede Kennung ist ein gültiger Schlüssel.
   *
   * Bei einer fehlerhaften Anlage oder einem fehlerhaften Zustand kommt { fehler: 'Satz' } statt der Anzeige; eine
   * Anzeige hat kein Feld `fehler`.
   */
  function anzeige(anlage, zustand) {
    const f = anlageFehler(anlage) || zustandFehler(anlage, zustand);
    if (f !== null) return { fehler: f };
    const st = stellungVon(anlage, zustand);
    const a = auswertenRoh(anlage, st);
    const betriebsmittel = betriebsmittelDerAnzeige(anlage, st, a);
    return {
      netze: a.potentiale.map((liste) => liste.slice()),
      kontakte: kontakteDerAnzeige(anlage, st),
      betriebsmittel: betriebsmittel,
      ausgeloest: eindeutigSortiert(betriebsmittel.filter((b) => b.ausgeloest).map((b) => b.name)),
      ereignisse: zeitEreignisse(anlage, zustand),
      ks: zustand.ks === 1,
      kurzschlussBleibt: a.kurzschluss,
      ungeschuetzt: a.ungeschuetzt,
      diagnosen: diagnosenVon(anlage, st),
      inneres: kopiereInneres(anlage, zustand),
      innenleben: innenlebenDerAnzeige(anlage, st, a),
    };
  }

  /** Der Schlüssel eines geprüften Zustands, siehe `zustandsSchluessel`. */
  function schluesselVon(anlage, z) {
    const teile = [stellungsSchluessel(stellungVon(anlage, z))];
    anlage.inneres.forEach((c) => {
      teile.push(JSON.stringify(verhaltenVon(c).schluessel(kopiereJson(z.inneres[c.id].zustand))));
    });
    // Die Pegel der Schaltuhren bestimmen die Zukunft, Zeitpunkte und Keim nicht.
    if (hatZeit(anlage)) teile.push(uhrSchluesselVon(anlage, z.umwelt.uhr));
    return teile.join('|');
  }

  /**
   * Der Schlüssel, unter dem Zustände innerhalb eines Schritts eins werden: dazu `ks` und die Fristen der Zeitbausteine.
   * Zwei Verläufe eines Wettlaufs können eine Zeit verschieden neu gestartet haben; wer sie zusammenlegt, verliert einen.
   * (Die Fristen der Zeitrelais sind kein Teil des Zustands: Eine Unterbrechung der Spule nur während des Schaltens startet
   * ihre Zeit nicht neu, docs/adr/0030-eine-zeitbasis.md.)
   */
  function schrittSchluessel(anlage, z) {
    const fristen = innenEreignisse(anlage, z).map((e) => e.c + '.' + e.b + ':' + e.frist);
    return schluesselVon(anlage, z) + '|' + z.ks + '|' + fristen.join();
  }

  /**
   * Der Zustand als Schlüssel für die Suche der Bewertung: Zwei Zustände mit gleichem Schlüssel verhalten sich gleich.
   * Er enthält `bet`, `ausg`, `an`, die Ausgänge aller Bauteile mit Innenleben und je Bauteil dessen `schluessel`; `ks`
   * gehört nicht dazu (es beschreibt den Schritt, nicht den Zustand). Das Ergebnis ist ein Text; bei einer fehlerhaften
   * Anlage oder einem fehlerhaften Zustand ist es { fehler: 'Satz' }, ein Objekt statt eines Textes.
   */
  function zustandsSchluessel(anlage, zustand) {
    const f = anlageFehler(anlage) || zustandFehler(anlage, zustand);
    if (f !== null) return { fehler: f };
    return schluesselVon(anlage, zustand);
  }

  return {
    PHASEN, MAX_ZUSTAENDE, istKurzschluss, punktAufStrecke, ueberlappen, streckeVon,
    lies, netze, zweige, artName, undListe, oderListe, zulaessigeArten, uebersetze, auswerten, diagnosen, diagnoseSatz, einschaltenAlle, schrittAlle, einschalten, schritt, bedingungText,
    ereignisse, anzeige, zustandsSchluessel, uhren, naechsterSchaltpunkt, uhrGraph, uhrSchluessel,
    registriereInneres, pruefformInneres, zeitAenderungenInneres, umfangInneres, werteInneres, pruefformZuordnung, programmHinweise, istAngeschlossen,
  };
});
