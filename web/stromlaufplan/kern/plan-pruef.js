/*
 * Prüfkern des Stromlaufplans: bewertet einen Plan nach seinem Verhalten und nach den Formregeln. Die Aufgabe nennt
 * Betriebsmittel und Anforderungen; die Suche (ElektroErkundung) geht über alle Zustände, die der Simulationskern
 * (PlanSim) erreicht, und der Bericht hat die Form des Berichts der Logikaufgabe. Punkte gibt es für das, was der Plan
 * tut (docs/adr/0009-punkte-nur-nach-verhalten.md), und für die Formregeln (docs/adr/0013-formregeln-mit-eigenen-punkten.md);
 * keine Regel kennt eine Lösung oder eine Aufgabe, keine liest die Musterlösung.
 *
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanPruef; dort müssen
 * kern/plan-bibliothek.js, kern/plan-sim.js, gemeinsam/kern/erkundung.js, gemeinsam/kern/ausdruck.js und
 * gemeinsam/kern/auswertung.js vorher geladen sein; für eine Aufgabe mit `zeitablauf` auch gemeinsam/kern/kalender.js
 * und gemeinsam/kern/zeitablauf.js, für Zeitbausteine die Dateien, die plan-logo.js nennt). Rein und deterministisch:
 * keine Uhr, kein Zufall, kein DOM.
 *
 * Zeit (docs/adr/0029-zeitbausteine-und-zeitablauf.md). `immer` und `erreichbar` kennen keine Dauern: Ein Zeitrelais
 * läuft in jeder Reihenfolge ab. Hat ein Programm im Plan Zeitbausteine (nur mit `zeitbausteine` der Aufgabe gültig),
 * ist auch jeder Ablauf eines Bausteins und jeder Wechsel der Schaltuhren ein Ereignis, der Zwischenstand während
 * eines Impulses zählt, und eingeschaltet wird in jeder Stellung der Schaltuhren; `erreichbar` gibt es in solchen
 * Aufgaben nicht. `zeitablauf` rechnet mit den wirklichen Zeiten: ElektroZeitablauf über `ablaufMaschine`, auch ohne
 * LOGO!; fremde Schalter, Not-Halt und Sensoren des Plans stehen dabei in jeder Stellung.
 *
 * Damit die Seite bedienbar bleibt, haben alle Abläufe eines Berichts zusammen EREIGNISSE_JE_BERICHT Ereignisse, jede
 * Anforderung `zeitablauf` gleich viele, und sie werden in den Scheiben der Suche nachgerechnet. Die Punkte hängen so
 * nie von Uhr, Rechner oder Reihenfolge ab.
 *
 * Fehlerarten wie in plan-sim.js: Eine Aufgabe, die sich nicht bewerten lässt, ist ein Eingabefehler und liefert
 * { fehler: 'Satz' } statt eines Ergebnisses; ein Plan mit Fehlern ist keiner, er bekommt einen Bericht mit
 * gueltig false und 0 Punkten. Ein Verhalten, das niemand angemeldet hat, wirft eine Ausnahme mit dem Präfix
 * `PlanPruef:`.
 *
 *   pruefeAufgabe(aufgabe) → [Satz]
 *       Was die Bewertung an der Aufgabe nicht lesen kann: Betriebsmittel ohne Kennzeichen oder Art, weitere
 *       zulässige Arten, die sich mit der geforderten nicht zusammen zulassen lassen (kombinierbareArten), doppelte oder
 *       unlesbare Kennzeichen, das reservierte Wort `kurzschluss` als Kennzeichen, mehr als 10 Quellen, keine
 *       Anforderungen, Anforderungen, die sich nicht lesen lassen (unbekannter Name, unbekannte Voraussetzung), eine
 *       Formzeile mit unbekannter Regel, mit Punkten für eine Regel, die der Editor selbst erfüllt (Stufe „automatisch“),
 *       oder als Voraussetzung einer anderen Zeile, und eine Musterlösung, die gegen eine Formregel verstößt
 *       (gleich ob die Aufgabe die Regel bewertet; motorschutz, geraeteart und zuordnung nur, wenn sie es tut, siehe
 *       musterregeln).
 *   offeneEntscheidungen(aufgabe) → [Satz]
 *       Was beim Erstellen noch zu entscheiden ist, obwohl sich die Aufgabe lesen und bewerten lässt: jedes Schutzorgan,
 *       das eine Anforderung nennt, wenn die Aufgabe nicht sagt, was ein entsprechendes an seiner Stelle wert ist
 *       (`auch_zulaessig` oder eine Zeile mit der Regel geraeteart und Punkten).
 *   formregeln(aufgabe, schaltung) → { gueltig, fehler, regeln } oder { fehler: 'Satz' }
 *       Die Formregeln (kennzeichen, anschluesse, strompfade, absicherung, motorschutz, zeitrelais, geraeteart,
 *       zuordnung) für einen Plan; je Regel
 *       { verstoesse: [{ bauteile: [Kennungen], text }], beurteilt }. Die Aufgabe liefert nur die Stufe der
 *       Strompfadnummern, die geforderten Zeiten und die geforderten Geräte. Ein Plan mit Fehlern hat gueltig false und keine Regeln.
 *   zeitmutationen(aufgabe) → [Satz]
 *       Zeiten der Musterlösung (Zeitrelais, Parameter der Zeitbausteine), die keine Anforderung `zeitablauf` mit Punkten
 *       bemerkt; leer ohne Zeitbausteine und ohne `zeitablauf`. Rechnet höchstens PRUEF_SCHRITTE Schritte und sagt sonst,
 *       ab welcher Zeit nichts geprüft ist.
 *   zuordnung(schaltung) → { gueltig, fehler, bauteile: [{ kennung, kennzeichen, adressen }] }
 *       Je Bauteil mit Innenleben, dessen Klemmen Adressen haben, was die Regel zuordnung liest: je Adresse, erst die der
 *       Eingänge, { adresse, eingang, angeschlossen (ein Eingang: Seine Klemme liegt an einer Schiene oder ein Weg führt
 *       über Kontakte dorthin; ein Ausgang: Er schaltet etwas), leiter (die Schienen, an denen ein Eingang unmittelbar
 *       liegt), verwendet (vom Programm; false auch, wenn das Verhalten seine Klemmen nicht beschreibt), unmittelbar,
 *       mittelbar (je [{ kennzeichen, verhalten }], nach Kennzeichen sortiert; verhalten ist 'schliesser' oder 'oeffner', null
 *       bei Ausgängen und wo die Verdrahtung es nicht eindeutig sagt), zeilen: [{ kennzeichen, verhalten, kommentar }] }.
 *       `zeilen` sind die der Liste ('' und null, was fehlt); `kommentar` ist freier Text aus der Abgabe und kommt sonst
 *       nirgends vor. Ein Plan mit Fehlern hat gueltig false und keine Bauteile.
 *   musterregeln(aufgabe) → [Regel]
 *       Die Formregeln, die die Musterlösung dieser Aufgabe einhalten muss.
 *   kombinierbareArten(art) → [Art]
 *       Die Arten, die neben dieser unter `auch_zulaessig` stehen dürfen: Die Bewertung betätigt und beobachtet sie gleich.
 *   quellen(aufgabe) → [{ kennzeichen, art, ort }]
 *       Die Ereignisquellen der Aufgabe in der Reihenfolge ihrer Betriebsmittel. `ort` ist 'bet' (Taster, Schalter,
 *       Not-Halt, Grenztaster, Näherungsschalter: umschalten), 'ausg' (Schutzorgan: auslösen oder zurücksetzen) oder
 *       'zeit' (Zeitrelais: Ablauf der Zeit). Bei einer Aufgabe mit Fehlern ist die Liste leer. Die Suche über einen Plan
 *       hängt an diese Quellen die fremden des Plans an (siehe Bericht, `quellen`).
 *   steigende(aufgabe, ausdruck) → [Kennzeichen]
 *       Die Betriebsmittel, deren Ausdruck `steigt(X)` liest, für die Anlaufregel der Leuchte und des Motors im Editor;
 *       leer, wenn sich Aufgabe oder Ausdruck nicht lesen lassen.
 *   aufgabeDaten(aufgabe) → daten oder { fehler }
 *       Die gelesene Aufgabe; sie darf für mehrere Pläne derselben Aufgabe wiederverwendet werden.
 *   bericht(aufgabe, schaltung, optionen) → bericht oder { fehler }
 *       Bewertet einen Plan in einem Zug (für QuickJS).
 *   starteBewertung(aufgabe, schaltung, optionen) → suche oder { fehler }
 *       Dieselbe Bewertung als Suche, die sich in Scheiben rechnen lässt: suche.laufe(bisMs, jetzt),
 *       suche.laufeSchritte(anzahl) (beide wie bei ElektroErkundung, sie liefern true, wenn die Suche fertig ist),
 *       suche.fertig und suche.bericht (null, bis die Suche fertig ist). Fertig ist sie, wenn auch die Abläufe
 *       `zeitablauf` nachgerechnet sind. suche.vorlaeufig() liefert den Bericht zum bisherigen Stand: Offene Zeilen
 *       (mit `offen`) sind nicht erfüllt; solange die Zustandssuche läuft, bringt keine Zeile Punkte.
 *       optionen: { daten (aus aufgabeDaten), grenze (größte Zahl verschiedener Zustände, Standard GRENZE) }.
 *   teilloesungen(aufgabe) → [{ kennzeichen, art, bauteile: [Kennungen], schaltung, ohneInneres? }]
 *       Je Betriebsmittel der Aufgabe von der Art schuetz, zeitrelais_anzug, zeitrelais_abfall, leuchte, motor3 oder motor6, dessen Hauptsymbol (das Bauteil, dessen
 *       `antrieb` die Art des Betriebsmittels ist und dessen Kennzeichen es trägt) die Musterlösung hat: die Musterlösung ohne
 *       dieses Hauptsymbol. Leitungen, abhängige Kontakte und alles andere bleiben, wie sie sind. Danach je Bauteil mit
 *       Innenleben der Musterlösung (auch wenn die Aufgabe es nicht als Betriebsmittel nennt) die Musterlösung, in der dessen
 *       Innenleben leer ist (`ohneInneres` true): Bekommt sie volle Punkte, bewertet die Aufgabe das Innenleben nicht. Bei einer Aufgabe mit Fehlern
 *       oder ohne Musterlösung ist die Liste leer. Die Pläne bewertet der Aufrufer wie eine Abgabe.
 *   fingerabdruck(schaltung) → [2, Zahl der Bauteile, Zahl der Leitungen, h1, h2] oder { fehler: 'Satz' }
 *       Das Antwortfeld ans1 der STACK-Frage: die Formatversion, zwei Zahlen und zwei 31-Bit-Prüfsummen über die
 *       Prüfform des Plans (alles, was die Bewertung liest: auch `text`, `lage` und `zeit` nach ihrem Typ, denn ein
 *       Feld mit falschem Typ liest die Bewertung anders als ein fehlendes, Zuordnungslisten in ihrer Prüfform
 *       (PlanSim.pruefformZuordnung) und Textbauteile mit Kennung und Lage; ohne den Inhalt freier Texte und
 *       Beschriftungslagen und ohne `fest`; die Zahl der Bauteile zählt Textbauteile nicht).
 *       Eine Schaltung, die sich nicht lesen lässt (kein Objekt, Listen fehlen, Einträge keine Objekte),
 *       ist ein Eingabefehler. Ein Plan mit Fehlern in seinen Werten bekommt trotzdem einen Fingerabdruck.
 *   vergleiche(aufgabe, a, b, optionen) → { ergebnis: 'gleich', zustaende } oder
 *       { ergebnis: 'verschieden', folge, alt, neu, unterschiede, quellen, start, ablauf } oder { ergebnis: 'unbestimmt', grund }
 *       oder { fehler: 'Satz' }
 *       Verhalten sich zwei Pläne derselben Aufgabe gleich? Gleich heißt: Bei jeder Folge von Betätigungen, beginnend
 *       beim Einschalten (jede Stellung der Schalter), zeigen beide nach jedem Schritt dasselbe an den Betriebsmitteln der
 *       Aufgabe, an deren Funktionen (rechts, links, stern, dreieck, spannung, oeffner, schliesser) und am Kurzschluss; es
 *       zählt nicht nur, was die Anforderungen lesen. Lässt ein Wettlauf mehrere Endstände zu (docs/adr/0021-wettlauf.md),
 *       müssen in beiden Plänen dieselben möglich sein und jeder für sich gleich weitergehen. Produktsuche über dieselben
 *       Quellen der Aufgabe (ElektroErkundung.vergleiche);
 *       eine Betätigung oder ein Zeitrelais, das nur einer der Pläne zusätzlich hat (fremd), gibt es nur in diesem Plan. Schwingen
 *       beide an derselben Stelle, ist das gleich; schwingt nur einer oder kommt der andere auch zur Ruhe, ist es ein Unterschied. `folge` ist der kürzeste Ablauf
 *       in Worten wie bei einem Gegenbeispiel („Einschalten …“, dann je Schritt ein Satz), `alt` und `neu` sagen, was danach in a
 *       und b an ist, `unterschiede` nennt die Größen, die sich unterscheiden; `quellen`, `start` und `ablauf` haben die Form wie
 *       im Bericht, damit sich der Ablauf nachspielen lässt (ein Schritt, den ein Plan nicht kennt, etwa das Ablaufen einer
 *       Zeit, die dort nicht läuft, bleibt für ihn ohne Wirkung); welchen Endstand eines Wettlaufs die Folge meint, sagt nur
 *       `folge` („dabei: …“). Unbestimmt: ein Plan ist ungültig, hat mehr als MAX_QUELLEN Quellen, ein einzelner Schritt ist
 *       zu groß zum Durchrechnen, oder die Suche erreicht die Grenze (optionen.grenze, Standard GRENZE); unbestimmt gilt nie
 *       als gleich. Mit Zeitbausteinen, oder bei einer Aufgabe mit Zeit und verschiedenen Zeiten der Relais, ist das
 *       Ergebnis nur gleich (dieselben Pläne bis auf die Lage, mit denselben Netzen) oder unbestimmt.
 *   auswertungText(aufgabe, bericht, fingerabdruck, kennung, schluessel) → "punkte;z;text"
 *       Das Antwortfeld ans3, mit z über die Zahlen des Fingerabdrucks. Ohne anzeige.feedback der Aufgabe bleibt der
 *       Text leer. Der Text sagt, was Punkte kostet, in 900 Zeichen: die nicht erfüllten Anforderungen mit ihrem Text, die
 *       Betriebsmittel, die im Plan fehlen, die Verstöße gegen die Formregeln mit dem Bauteil, das sie nennen, und ein
 *       Gegenbeispiel; bei einem Plan mit Fehlern deren Sätze, bei einem schwingenden Plan, was schwingt. Fehlt ein
 *       Betriebsmittel, das eine Anforderung nennt, stehen vorn die Sätze aus fehlBefund, und die betroffenen
 *       Anforderungen heißen „nicht prüfbar“ statt „nicht erfüllt“.
 *   fehlBefund(bericht) → { namen, fehltTeile, fehlt, hinweise, ursachen, sperre }
 *       Die Sätze zu den fehlenden Betriebsmitteln eines gültigen Berichts, für den Text der Auswertung und die Anzeige des
 *       Editors: namen (Kennzeichen, die Zeilen nennen), fehltTeile („Schütz Q1“), fehlt (der Satz darüber oder null),
 *       hinweise [{ text, bauteile }] (die Sätze zu `abweichung`, dann die Vermutungen aus `kandidaten`), ursachen (je Zeile
 *       von ergebnisse „Nicht prüfbar, …“ oder null), sperre (Satz, dass weitere Zeilen erst danach zählen, oder null).
 *   auswerter(aufgabe, kennung, schluessel, optionen) → { fehler } oder { aendere(schaltung, schreibe, scheitere) }
 *       Bewertet jede Änderung des Plans und ruft schreibe(antwort, auswertung) mit dem Fingerabdruck als Text
 *       („[2,16,…]“, das Antwortfeld ans1, wie bei der Logikaufgabe) und dem Text der Auswertung; bei einem
 *       Eingabefehler liefert aendere { fehler } und schreibt nichts, sonst null. Zustandssuche und Abläufe laufen
 *       zusammen höchstens budgetMs am Stück (500): Sind sie dann nicht fertig, geht sofort die vorläufige Auswertung
 *       hinaus (nie mehr Punkte als die endgültige), damit der Plan gespeichert ist, und nach dem Rest in Stücken von
 *       stueckMs (20) die endgültige. Eine neue Änderung verwirft die laufende Rechnung. Eine Ausnahme in einem
 *       späteren Stück bekommt scheitere(fehler). optionen auch: jetzt() (ms) und warte(fn); ohne Uhr oder Zeitgeber
 *       (QuickJS) wird in einem Zug gerechnet.
 *
 * Beobachtungsgrößen: der Name einer Größe ist das Kennzeichen des Betriebsmittels der Aufgabe.
 *   taster, schalter, not_halt, grenztaster, naeherungsschalter   betätigt; oeffner(X), schliesser(X)
 *   sicherung, leitungsschutzschalter, motorschutzschalter, motorschutzrelais   ausgelöst
 *   schuetz, zeitrelais_anzug, zeitrelais_abfall                  angezogen (Kontakte umgeschaltet)
 *   leuchte                                                       leuchtet
 *   motor3                                                        läuft; rechts(X), links(X), spannung(X)
 *   motor6                                                        läuft; rechts(X), links(X), stern(X), dreieck(X), spannung(X)
 *   ein Bauteil mit Innenleben (Rolle inneres)                    keine Größe: Eine Anforderung, die es nennt, ist ein Fehler
 *                                                                 der Aufgabe; bewertet wird, was es außen bewirkt
 *   kurzschluss (reserviert)                                      im Schritt trat ein Kurzschluss auf oder er besteht
 * oeffner(X) und schliesser(X) sind je Plan konstant: X hat mindestens ein Kontaktsymbol, dessen Anschlüsse alle
 * angeschlossen sind, und alle solchen Symbole sind Öffner (Schließer). spannung(X) ist 1, wenn an mindestens einer
 * Klemme des Motors ein Außenleiter liegt (L1, L2 oder L3, auch nur einer); N und PE allein zählen nicht. So fällt auf,
 * wenn ein Pol an einem abgefallenen Schütz überbrückt ist. Ein Betriebsmittel der Aufgabe, das der Plan nicht hat (oder
 * mit einer Art, die weder zulässig ist noch der geforderten entspricht), liefert immer 0. Eine Anforderung, die ein solches fehlendes Betriebsmittel nennt, ist nie
 * erfüllt (Bericht: `fehlt`): Was es nicht gibt, hält nichts ein, auch nicht, weil es immer 0 bleibt.
 *
 * Betriebsmittel, die der Plan zusätzlich hat (fremde), sehen die Anforderungen nicht, aber ein fremder Taster,
 * Schalter, Not-Halt, Grenztaster, Näherungsschalter oder ein fremdes Zeitrelais mit einem Kontakt, der zwei verschiedene
 * Netze trennt, die beide etwas anderes anschließen (mindestens zwei Anschlüsse oder eine Schiene), ist eine Quelle der
 * Suche wie die der Aufgabe: Sonst ließe sich eine Lösung mit einem Schalter am Ausgang, den keine Anforderung nennt,
 * nicht von einer richtigen unterscheiden. Fremde Schutzorgane löst die Suche nicht von Hand aus (viele richtige Pläne
 * haben eine Sicherung, die die Aufgabe nicht nennt); sie lösen nur bei einem Kurzschluss aus. Alle Quellen zusammen
 * dürfen höchstens MAX_QUELLEN sein; mehr lassen sich nicht prüfen (0 Punkte, der Satz sagt, was zu entfernen ist).
 * Ein Gegenbeispiel nennt ein fremdes Betriebsmittel mit seinem Kennzeichen, ohne eines nach Art und Strompfad.
 *
 * Bericht: { gueltig, fehler, punkte, hoechstpunkte, schwingt, zustaende, hinweise [Satz],
 *            quellen: [{ name, kennzeichen, bauteil, art, ort, fremd }],   // in der Zählung von start und ablauf
 *            fehlende: [{ kennzeichen, art,             // je Betriebsmittel der Aufgabe, das der Plan nicht (mit einer zulässigen Art) hat
 *              auch_zulaessig,                           // die weiteren zulässigen Arten, nur wenn die Aufgabe welche nennt
 *              abweichung,                               // Satz, wenn unter dem Kennzeichen etwas anderes steht, sonst null
 *              bauteile: [Kennungen],                    // die Symbole unter dem Kennzeichen (leer ohne)
 *              kandidaten: [{ bauteil, kennzeichen, art }] }], // Hauptsymbole zulässiger Art, die kein Betriebsmittel der Aufgabe sind
 *                                                        // ('' ohne Kennzeichen); Tatsachen, keine Zuordnung, ohne Punkte
 *            ergebnisse: [{ id, text, punkte, art, kategorie?, regel?, erfuellt, erreicht,
 *              nicht_angerechnet, grund, grund_id,        // erfüllt, aber 0 Punkte
 *                                                         // grund steht auch an einer Formzeile, die nichts beurteilt hat,
 *                                                         // und an einer verletzten „erreichbar“-Zeile: warum ein Motor,
 *                                                         // den sie verlangt, nie läuft, oder welcher Ausgang eines Bauteils
 *                                                         // mit Innenleben nie 1 ist, ohne den sie nicht eintreten kann
 *              erreicht_ohne_voraussetzung,               // nur bei nicht_angerechnet: was die Zeile ohne ihre
 *                                                         // Voraussetzung zählte (0, wenn der Plan schwingt oder die
 *                                                         // Bedingung der Zeile nie eintritt)
 *              start, ablauf, gegenbeispiel,              // nur bei verletzter „immer“-Anforderung
 *              start_endstand,                            // nur wenn das Einschalten mehrere Endstände hat
 *              fehlt, fehlt_arten,                        // nur wenn die Zeile ein Betriebsmittel nennt, das der Plan nicht hat
 *              offen,                                     // nur im vorläufigen Bericht: die Zeile ist noch nicht nachgerechnet
 *              verstoesse }] }                            // nur bei Formregeln: [{ bauteile, text }]
 *   Eine verletzte „immer“-Anforderung, deren Ausdruck nur oeffner/schliesser liest, hat keinen Ablauf, nur gegenbeispiel mit
 *   einem Satz je Größe („S0 ist im Plan als Schließer gezeichnet.“).
 *   ergebnisse[0] ist die eingebaute Anforderung „stabil“. start ist die Liste der Quellennummern (ab 1) der Schalter
 *   und Sensoren, die beim Einschalten auf Ein stehen, ablauf die Liste von [Quellennummer, Wert]: Wert 1 betätigt,
 *   eingeschaltet, ausgelöst oder abgelaufen, Wert 0 losgelassen, ausgeschaltet oder zurückgesetzt.
 *   Hat ein Schritt wegen eines Wettlaufs mehrere Endstände, hat sein Eintrag im Ablauf eine dritte Zahl: die Nummer des
 *   Endstands (ab 1) in `endstaende` von `PlanSim.schrittAlle`, beim Einschalten steht sie in start_endstand. Führt der letzte
 *   Schritt ins Schwingen, steht dort keine. Eine „immer“-Anforderung gilt nur, wenn sie bei jedem Endstand gilt, eine
 *   „erreichbar“-Anforderung, wenn sie bei einem erreicht wird; kann der Plan in irgendeinem Verlauf schwingen, ist `schwingt`
 *   true, und der Satz der Zeile „stabil“ sagt, ob er es immer tut oder worauf es ankommt.
 *   gueltig false mit `zustaende` über 0 heißt: Der Plan ist in Ordnung, aber zu groß zum Prüfen, weil die Suche ihre Grenze
 *   erreicht oder ein einzelner Schritt zu viele mögliche Zustände hat (PlanSim.MAX_ZUSTAENDE).
 *   Formregeln (art 'form'): Die Zeile bringt `max(0, punkte − Anzahl der Verstöße)`, aber nur, wenn die Regel im Plan
 *   etwas beurteilt hat (ein Plan ohne Bauteile bekommt keine Formpunkte), der Plan nicht schwingt und die Hülle der
 *   Voraussetzungen erfüllt ist. erfuellt heißt: beurteilt und kein Verstoß. Schienen und freie Texte beurteilt keine
 *   Regel. Die Regeln lesen den Plan und von der Aufgabe nur die Stufe der Strompfadnummern, die Zeiten und, für
 *   geraeteart, Kennzeichen und Arten der Schutzorgane.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) {
    module.exports = fabrik(
      require('./plan-bibliothek.js'),
      require('./plan-sim.js'),
      require('../../gemeinsam/kern/erkundung.js'),
      require('../../gemeinsam/kern/ausdruck.js'),
      require('../../gemeinsam/kern/auswertung.js'),
      {
        zeitablauf: () => require('../../gemeinsam/kern/zeitablauf.js'),
        kalender: () => require('../../gemeinsam/kern/kalender.js'),
      }
    );
  } else {
    wurzel.PlanPruef = fabrik(
      wurzel.PlanBibliothek, wurzel.PlanSim, wurzel.ElektroErkundung, wurzel.ElektroAusdruck, wurzel.ElektroAuswertung,
      { zeitablauf: () => wurzel.ElektroZeitablauf, kalender: () => wurzel.ElektroKalender }
    );
  }
})(typeof self !== 'undefined' ? self : this, function (PlanBibliothek, PlanSim, ElektroErkundung, ElektroAusdruck, ElektroAuswertung, zeitKerne) {
  'use strict';

  if (!PlanBibliothek) throw new Error('PlanPruef: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');
  if (!PlanSim) throw new Error('PlanPruef: PlanSim (kern/plan-sim.js) muss vorher geladen sein.');
  if (!ElektroErkundung) throw new Error('PlanPruef: ElektroErkundung (gemeinsam/kern/erkundung.js) muss vorher geladen sein.');
  if (!ElektroAusdruck) throw new Error('PlanPruef: ElektroAusdruck (gemeinsam/kern/ausdruck.js) muss vorher geladen sein.');
  if (!ElektroAuswertung) throw new Error('PlanPruef: ElektroAuswertung (gemeinsam/kern/auswertung.js) muss vorher geladen sein.');
  const huelle = ElektroAuswertung.huelle;

  /** Die Zeitkerne trägt nur, wer sie braucht (Frage und Element je Aufgabe); deshalb erst beim Aufruf. */
  function zeitKern(name, datei) {
    const kern = zeitKerne[name]();
    if (!kern) throw new Error('PlanPruef: gemeinsam/kern/' + datei + ' muss geladen sein.');
    return kern;
  }
  const zeitablaufKern = () => zeitKern('zeitablauf', 'zeitablauf.js');
  const kalenderKern = () => zeitKern('kalender', 'kalender.js');

  /** Höchstzahl untersuchter Zustände, wie bei der Logikaufgabe. */
  const GRENZE = 100000;
  /**
   * Mehr Quellen (Betätigungen, Schutzorgane und Zeitrelais, die der Aufgabe und die fremden des Plans zusammen) machen
   * den Zustandsraum zu groß und die Prüfung zu langsam: Bei 10 Quellen bleiben die ungünstigsten Pläne bei einigen
   * zehntausend Zuständen.
   */
  const MAX_QUELLEN = 10;
  /** Der Name der Größe „Kurzschluss“; kein Betriebsmittel darf so heißen. */
  const KURZSCHLUSS = 'kurzschluss';
  /** So viele Zwischenstände darf das gleichzeitige Betätigen in einem Ablauf haben. */
  const ZWEIGE_BEIM_BETAETIGEN = 1000;
  const SCHALTEND = ['schalter', 'not_halt', 'grenztaster', 'naeherungsschalter'];
  /**
   * So viele Ereignisse haben alle Abläufe `zeitablauf` eines Berichts zusammen, jede Anforderung gleich viele. Die Zahl
   * lässt acht Anforderungen mit je 1200 Ereignissen zu (ein Impulsgeber mit 1 s Ein- und Ausschaltzeit über 1200 s)
   * und begrenzt das Nachrechnen auch bei neun Impulsgebern auf wenige Sekunden im Browser. Sie zählt Ereignisse, nicht
   * Zeit: Die Punkte sind auf jedem Rechner dieselben.
   */
  const EREIGNISSE_JE_BERICHT = 12000;
  const GRUND_OFFEN = 'Das wird noch nachgerechnet.';
  /**
   * So lange rechnet `auswerter` höchstens am Stück. Wer abgibt, solange noch gerechnet wird, bekommt die niedrigere
   * vorläufige Bewertung; das soll nur bei wirklich großen Plänen vorkommen können.
   */
  const AM_STUECK_MS = 500;
  /** Namen in Anforderungen: Buchstabe mit Ziffern, davor darf eine Anlagenziffer stehen (`Q1`, `1Q1`). */
  const NAMENMUSTER = '[0-9]*[A-Za-z][A-Za-z0-9_]*';
  /**
   * Aus so vielen Zuständen (die ersten der Breitensuche) werden die Diagnosen der Verbraucher gesammelt: Sie sollen
   * den Aufbau erklären, nicht jeden Zustand untersuchen.
   */
  const MAX_DIAGNOSESTELLUNGEN = 200;
  const MELDUNG_ZU_VIELE_QUELLEN = 'Mehr als ' + MAX_QUELLEN + ' Betätigungen und Schutzorgane: Die Prüfung wird zu langsam.';

  const STABIL = { id: 'stabil', text: 'Die Schaltung schwingt nicht (kein Schütz und kein Relais schaltet ständig hin und her).', punkte: 0 };
  /** Grund einer „immer“-Anforderung `A -> B`, deren Bedingung A im Plan nie eintritt. */
  const GRUND_NIE = 'Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung nie vor.';

  // ------------------------------------------------------------------
  // Allgemeines
  // ------------------------------------------------------------------
  const { istObjekt, hat: hatEigenes } = PlanBibliothek;
  const aufzaehlung = PlanSim.undListe;

  function istText(v) {
    return typeof v === 'string' && v.trim() !== '';
  }

  function leererPlan() {
    return { bauteile: [], leitungen: [] };
  }

  /** Die Arten der Betriebsmittel (`antrieb` der Bibliothek), deren Zeile `passt`, ohne Doppelte. */
  function antriebe(passt) {
    const arten = [];
    PlanBibliothek.typen().forEach((e) => {
      if (typeof e.antrieb === 'string' && passt(e) && arten.indexOf(e.antrieb) < 0) arten.push(e.antrieb);
    });
    return arten;
  }

  /** Wo die Quelle einer Art im Zustand liegt: 'bet', 'ausg' oder 'zeit'; null bei einer Art ohne Quelle. */
  function ortDerArt(art) {
    if (PlanBibliothek.HAND_UND_SENSOR.indexOf(art) >= 0) return 'bet';
    if (antriebe((e) => e.rolle === 'schutz').indexOf(art) >= 0) return 'ausg';
    if (antriebe((e) => e.rolle === 'spule' && e.verzoegerung !== null).indexOf(art) >= 0) return 'zeit';
    return null;
  }

  /**
   * Ob eine Anforderung ein Betriebsmittel dieser Art nennen kann. Eines mit Innenleben hat keine Größe: Punkte gibt es für
   * das, was es außen bewirkt, und das zeigen die Betriebsmittel an seinen Klemmen.
   */
  function hatGroesse(art) {
    return antriebe((e) => e.rolle === 'inneres').indexOf(art) < 0;
  }

  /** Der Platz der Liste des Zustands, in der die Quelle eines Orts steht. */
  function listeDesOrts(ort) {
    return ort === 'zeit' ? 'an' : ort;
  }

  // ------------------------------------------------------------------
  // Aufgabe lesen
  // ------------------------------------------------------------------
  const MOTOREN = ['motor3', 'motor6'];
  const FUNKTIONEN = {
    oeffner: PlanBibliothek.HAND_UND_SENSOR,
    schliesser: PlanBibliothek.HAND_UND_SENSOR,
    rechts: MOTOREN,
    links: MOTOREN,
    stern: ['motor6'],
    dreieck: ['motor6'],
    spannung: MOTOREN,
  };

  /**
   * Woran die Bewertung eine Art unterscheidet: der Ort der Quelle, ob sie beim Einschalten in jeder Stellung steht, wie sie
   * betätigt wird und welche Funktionen eine Anforderung auf sie anwenden kann. null bei einer Art, deren Zustand nicht allein
   * das Ereignis bestimmt: Schütz, Zeitrelais, Leuchte und Motor folgen dem Plan nach Regeln ihrer Art.
   */
  function beobachtungVon(art) {
    const ort = ortDerArt(art);
    if (ort !== 'bet' && ort !== 'ausg') return null;
    const q = { name: '', ort: ort, art: art };
    return JSON.stringify([
      ort, SCHALTEND.indexOf(art) >= 0, ereignisText(q, { wert: 1 }), ereignisText(q, { wert: 0 }), startZustandWort(q),
      Object.keys(FUNKTIONEN).filter((f) => FUNKTIONEN[f].indexOf(art) >= 0),
    ]);
  }

  function kombinierbareArten(art) {
    const beobachtung = beobachtungVon(art);
    if (beobachtung === null) return [];
    return antriebe(() => true).filter((a) => a !== art && beobachtungVon(a) === beobachtung);
  }

  /** Die Fehler der weiteren zulässigen Arten des Eintrags `a`, dessen eigene Art es gibt. */
  function pruefeAuchZulaessig(a, wer, arten, fehler) {
    if (a.auch_zulaessig === undefined || a.auch_zulaessig === null) return;
    if (!Array.isArray(a.auch_zulaessig)) {
      fehler.push('Betriebsmittel ' + wer + ': auch_zulaessig muss eine Liste von Arten sein.');
      return;
    }
    const erlaubt = kombinierbareArten(a.art);
    PlanSim.zulaessigeArten(a).slice(1).forEach((art) => {
      if (arten.indexOf(art) < 0) fehler.push('Betriebsmittel ' + wer + ': Die Art „' + art + '“ gibt es nicht.');
      else if (erlaubt.indexOf(art) < 0) {
        fehler.push(
          'Betriebsmittel ' + wer + ': ' + grossAnfang(PlanSim.artName(a.art)) + ' und ' + PlanSim.artName(art) +
            ' lassen sich nicht zusammen zulassen. Die Bewertung betätigt oder beobachtet beide verschieden; ' +
            'eine Anforderung an ' + wer + ' hieße je nach Gerät etwas anderes.'
        );
      }
    });
  }

  function pruefeBetriebsmittelEintrag(a, nr, arten, fehler) {
    if (!istObjekt(a)) {
      fehler.push('Betriebsmittel Nr. ' + nr + ': Es fehlen Kennzeichen und Art.');
      return;
    }
    if (!istText(a.kennzeichen)) fehler.push('Betriebsmittel Nr. ' + nr + ': Es fehlt das Kennzeichen.');
    const wer = istText(a.kennzeichen) ? a.kennzeichen.trim() : 'Nr. ' + nr;
    if (arten.indexOf(a.art) >= 0) pruefeAuchZulaessig(a, wer, arten, fehler);
    else {
      fehler.push('Betriebsmittel ' + wer + ': Die Art „' + a.art + '“ gibt es nicht.');
    }
  }

  /** Die Betriebsmittel der Aufgabe, wie `uebersetze` sie nach Kennzeichen ordnet; `fehler` bekommt, was fehlt. */
  function liesBetriebsmittel(aufgabe, fehler) {
    const roh = Array.isArray(aufgabe.betriebsmittel) ? aufgabe.betriebsmittel : [];
    if (roh.length === 0) fehler.push('Die Aufgabe nennt keine Betriebsmittel.');
    const arten = antriebe(() => true);
    roh.forEach((a, i) => pruefeBetriebsmittelEintrag(a, i + 1, arten, fehler));
    if (fehler.length > 0) return [];
    const gelesen = PlanSim.uebersetze(aufgabe, leererPlan()).betriebsmittel.map((bm) => ({
      kennzeichen: bm.kennzeichen,
      art: bm.art,
    }));
    if (gelesen.length < roh.length) {
      fehler.push('Jedes Betriebsmittel braucht ein eigenes Kennzeichen: nicht leer und nicht doppelt.');
      return [];
    }
    return gelesen;
  }

  function quellenAus(betriebsmittel) {
    const liste = [];
    betriebsmittel.forEach((b) => {
      const ort = ortDerArt(b.art);
      if (ort !== null) liste.push({ kennzeichen: b.kennzeichen, art: b.art, ort: ort });
    });
    return liste;
  }

  /**
   * Der Namensraum der Aufgabe für den Parser und die Beobachtungsgrößen. `slots[k]` erklärt die Stelle k des
   * Beobachtungsvektors: { wie, kennzeichen, art }; wie ist 'wert' (die Größe des Betriebsmittels), 'kurzschluss' oder
   * der Name der Funktion (oeffner, rechts, …). Die ersten Stellen gehören den Betriebsmitteln in der Reihenfolge der
   * Aufgabe (ohne die, die keine Größe haben, siehe hatGroesse), danach kommt der Kurzschluss, danach die Funktionsaufrufe
   * in der Reihenfolge, in der der Parser sie liest. `ohneGroesse` sind die Kennzeichen, die kein Ausdruck nennen darf.
   */
  function baueNamensraum(betriebsmittel) {
    const namen = new Map();
    const slots = [];
    const nachName = new Map();
    betriebsmittel.filter((b) => hatGroesse(b.art)).forEach((b) => {
      nachName.set(b.kennzeichen, b);
      slots.push({ wie: 'wert', kennzeichen: b.kennzeichen, art: b.art });
      namen.set(b.kennzeichen, { art: 'a', k: slots.length - 1 });
    });
    const aufrufe = new Map();
    const slotFuer = (funktion, name) => {
      const schluessel = funktion + '(' + name + ')';
      if (!aufrufe.has(schluessel)) {
        slots.push({ wie: funktion, kennzeichen: name, art: nachName.get(name).art });
        aufrufe.set(schluessel, { art: 'a', k: slots.length - 1 });
      }
      return aufrufe.get(schluessel);
    };
    slots.push({ wie: 'kurzschluss', kennzeichen: KURZSCHLUSS, art: null });
    if (!namen.has(KURZSCHLUSS)) namen.set(KURZSCHLUSS, { art: 'a', k: slots.length - 1 });
    const funktionen = {};
    Object.keys(FUNKTIONEN).forEach((f) => {
      funktionen[f] = (arg) => (nachName.has(arg) && FUNKTIONEN[f].indexOf(nachName.get(arg).art) >= 0 ? slotFuer(f, arg) : null);
    });
    const ohneGroesse = betriebsmittel.filter((b) => !hatGroesse(b.art)).map((b) => b.kennzeichen);
    return { namen: namen, slots: slots, ohneGroesse: ohneGroesse, optionen: { funktionen: funktionen, muster: NAMENMUSTER } };
  }

  /**
   * Liest einen Ausdruck mit dem Parser: { baum } oder { fehler: Satz des Parsers }. Der Parser meldet einen Fehler im
   * Text mit einem einfachen Error; jede andere Ausnahme ist ein Fehler im Programm und geht weiter.
   */
  function parseAusdruck(text, raum) {
    try {
      return { baum: ElektroAusdruck.parse(text, raum.namen, raum.optionen) };
    } catch (e) {
      if (!(e instanceof Error) || e.constructor !== Error) throw e;
      return { fehler: e.message };
    }
  }

  /** Meldet jedes Kennzeichen, das der Parser nicht als genau diesen Namen liest (Stichwort, Funktion, falsche Zeichen). */
  function pruefeKennzeichen(betriebsmittel, raum, fehler) {
    betriebsmittel.forEach((b) => {
      if (b.kennzeichen === KURZSCHLUSS) {
        fehler.push('„' + KURZSCHLUSS + '“ ist ein reservierter Name und darf kein Kennzeichen sein.');
        return;
      }
      if (raum.ohneGroesse.indexOf(b.kennzeichen) >= 0) return;
      // Ein Kennzeichen, das der Parser ablehnt, ist die Meldung selbst; sein Satz sagt nichts Weiteres.
      const gelesen = parseAusdruck(b.kennzeichen, raum);
      const baum = gelesen.baum === undefined ? null : gelesen.baum;
      if (baum === null || baum.op !== 'var' || baum.v !== raum.namen.get(b.kennzeichen)) {
        fehler.push(
          'Betriebsmittel ' + b.kennzeichen + ': Das Kennzeichen lässt sich in Anforderungen nicht schreiben ' +
            '(ein Buchstabe mit Ziffern, davor darf eine Anlagenziffer stehen, und kein Stichwort der Sprache).'
        );
      }
    });
  }

  function zeilenName(a, nr) {
    return 'Anforderung ' + (istText(a.id) ? a.id : 'Nr. ' + nr);
  }

  function pruefePunkte(a, name, fehler) {
    if (a.punkte !== undefined && !(Number.isInteger(a.punkte) && a.punkte >= 0)) {
      fehler.push(name + ': Die Punkte müssen eine ganze Zahl ab 0 sein.');
    }
  }

  /** Die Kennzeichen der Betriebsmittel, die ein Ausdruck liest (ohne den Kurzschluss), ohne Doppelte, in Leserichtung. */
  function betriebsmittelIn(baum, slots) {
    const namen = [];
    const lies = (b) => {
      if (b === undefined || b === null) return;
      if (b.v !== undefined && slots[b.v.k].wie !== 'kurzschluss' && namen.indexOf(slots[b.v.k].kennzeichen) < 0) {
        namen.push(slots[b.v.k].kennzeichen);
      }
      [b.x, b.l, b.r].forEach(lies);
    };
    lies(baum);
    return namen;
  }

  /** Liest den Ausdruck einer Verhaltensanforderung; bei einem Fehler im Ausdruck null und ein Satz in `fehler`. */
  function liesAusdruck(a, name, raum, fehler) {
    if (typeof a.ausdruck !== 'string') {
      fehler.push(name + ': Es fehlt der Ausdruck.');
      return null;
    }
    const gelesen = parseAusdruck(a.ausdruck, raum);
    if (gelesen.fehler !== undefined) {
      fehler.push(name + ': ' + gelesen.fehler + naechsterSchritt(gelesen.fehler, raum));
      return null;
    }
    return gelesen.baum;
  }

  /** Was bei einem unbekannten Namen oder einer unbekannten Funktion zu tun ist (der Parser nennt nur das Problem). */
  function naechsterSchritt(satz, raum) {
    const innen = raum.ohneGroesse.find((name) => satz.indexOf('Unbekannter Name „' + name + '“') === 0);
    if (innen !== undefined) {
      return ' ' + innen + ' steht zwar unter „betriebsmittel“, hat aber keinen Zustand, den eine Anforderung lesen kann: ' +
        'Beschreibe, was die Betriebsmittel an seinen Klemmen tun sollen (Schütze, Leuchten, Motoren).';
    }
    if (satz.indexOf('Unbekannter Name') === 0) {
      return ' Gültig sind die Kennzeichen der Betriebsmittel der Aufgabe und „' + KURZSCHLUSS + '“: Fehlt das ' +
        'Betriebsmittel, trage es unter „betriebsmittel“ ein, sonst schreibe den Ausdruck um.';
    }
    if (satz.indexOf('Unbekannte Funktion') === 0) {
      return ' Gültig sind ' + Object.keys(FUNKTIONEN).map((f) => f + '(…)').join(', ') + '.';
    }
    return '';
  }

  /** Die Betriebsmittel, die ein Ablauf betätigt oder loslässt, ohne Doppelte; nur nach einer Formprüfung ohne Fehler. */
  function namenDesAblaufs(a) {
    const namen = [];
    const nimm = (liste) => (liste || []).forEach((n) => { if (namen.indexOf(n) < 0) namen.push(n); });
    nimm(a.ein);
    (a.ablauf || []).forEach((s) => {
      nimm(s.ein);
      nimm(s.aus);
    });
    return namen;
  }

  /** Liest eine Anforderung `zeitablauf` in die Zeile; die Ausdrücke in `gilt` belegen dabei ihre Stellen im Namensraum. */
  function liesAblauf(zeile, a, name, raum, kontext, fehler) {
    if (kontext.zeitbausteine && (a.beginn === undefined || a.beginn === null)) {
      fehler.push(name + ': beginn fehlt (Datum und Uhrzeit beim Einschalten, etwa 2026-03-02T08:00:00).');
    }
    const saetze = zeitablaufKern().pruefeForm(a, { bedienbar: kontext.bedienbar, groessen: raum.namen, optionen: raum.optionen });
    saetze.forEach((s) => fehler.push(name + ': ' + s));
    if (saetze.length > 0) return;
    zeile.ablauf = a;
    const genannt = namenDesAblaufs(a);
    a.erwartet.forEach((e) => {
      betriebsmittelIn(parseAusdruck(e.gilt, raum).baum, raum.slots).forEach((n) => { if (genannt.indexOf(n) < 0) genannt.push(n); });
    });
    zeile.genannt = genannt;
  }

  /** Die gelesene Zeile einer Anforderung (ohne die Voraussetzungen, die erst nach allen Zeilen aufgelöst werden). */
  function liesZeile(a, nr, raum, kontext, fehler) {
    const name = zeilenName(a, nr);
    if (!istText(a.id)) fehler.push(name + ': Es fehlt die Kennung (id).');
    if (['immer', 'erreichbar', 'form', 'zeitablauf'].indexOf(a.art) < 0) fehler.push(name + ': Die Art „' + a.art + '“ gibt es nicht.');
    // Ein Zeuge aus einer zeitlich unmöglichen Reihenfolge gäbe Punkte zu Unrecht (docs/adr/0029).
    if (a.art === 'erreichbar' && kontext.zeitbausteine) {
      fehler.push(name + ': „erreichbar“ gibt es in Aufgaben mit Zeitbausteinen nicht; dafür ist „zeitablauf“ da.');
    }
    pruefePunkte(a, name, fehler);
    const zeile = {
      id: a.id,
      art: a.art,
      text: typeof a.text === 'string' ? a.text : undefined,
      kategorie: typeof a.kategorie === 'string' ? a.kategorie : undefined,
      regel: a.art === 'form' ? a.regel : undefined,
      punkte: Number.isInteger(a.punkte) && a.punkte >= 0 ? a.punkte : 0,
      baum: null,
      bedingung: null,
      genannt: [],
      voraus: [],
      ablauf: null,
    };
    if (a.art === 'zeitablauf') liesAblauf(zeile, a, name, raum, kontext, fehler);
    if (a.art === 'form' && !istText(a.regel)) fehler.push(name + ': Es fehlt die Regel.');
    if (a.art === 'immer' || a.art === 'erreichbar') {
      zeile.baum = liesAusdruck(a, name, raum, fehler);
      if (zeile.baum !== null) zeile.genannt = betriebsmittelIn(zeile.baum, raum.slots);
      // Eine Implikation auf oberster Ebene zählt nur, wenn ihre Bedingung im Plan eintreten kann.
      if (zeile.baum !== null && a.art === 'immer' && zeile.baum.op === '->') zeile.bedingung = zeile.baum.l;
    }
    return zeile;
  }

  function loeseVoraussetzungen(roh, zeilen, fehler) {
    const index = new Map();
    zeilen.forEach((z, k) => {
      if (istText(z.id)) {
        if (index.has(z.id)) fehler.push('Die Kennung ' + z.id + ' kommt bei mehreren Anforderungen vor.');
        else index.set(z.id, k);
      }
    });
    roh.forEach((a, k) => {
      if (a.setzt_voraus === undefined) return;
      const name = zeilenName(a, k + 1);
      if (!Array.isArray(a.setzt_voraus)) {
        fehler.push(name + ': setzt_voraus muss eine Liste von Kennungen sein.');
        return;
      }
      a.setzt_voraus.forEach((v) => {
        if (!index.has(v)) fehler.push(name + ': Die Voraussetzung ' + v + ' gibt es nicht.');
        else if (zeilen[index.get(v)].art === 'form') {
          fehler.push(name + ': Die Voraussetzung ' + v + ' ist eine Formregel; Formregeln lassen sich nicht voraussetzen.');
        } else zeilen[k].voraus.push(index.get(v));
      });
    });
  }

  function liesAnforderungen(aufgabe, raum, umfeld, kontext, fehler) {
    const roh = Array.isArray(aufgabe.anforderungen) ? aufgabe.anforderungen : [];
    if (roh.length === 0) {
      fehler.push('Die Aufgabe hat keine Anforderungen.');
      return [];
    }
    if (!roh.every(istObjekt)) {
      fehler.push('Jede Anforderung muss ein Objekt sein.');
      return [];
    }
    const zeilen = roh.map((a, k) => liesZeile(a, k + 1, raum, kontext, fehler));
    roh.forEach((a, k) => {
      if (a.art === 'form') pruefeFormzeile(a, zeilenName(a, k + 1), umfeld, fehler);
    });
    loeseVoraussetzungen(roh, zeilen, fehler);
    return zeilen;
  }

  /**
   * Die Prüfungen der Suche: je Verhaltensanforderung eine, bei einer „immer“-Anforderung `A -> B` dazu eine
   * „erreichbar“-Prüfung der Bedingung. `stelle[k]` sagt, welche Prüfung zur Zeile k gehört: { haupt, bedingung }.
   * Eine „erreichbar“-Anforderung sieht den Zustand, in den der Schritt führt (vorher und nachher sind dort gleich).
   */
  function baueSuchpruefungen(zeilen) {
    const pruefungen = [];
    const stelle = zeilen.map((z) => {
      if (z.baum === null) return null;
      const s = { haupt: pruefungen.length, bedingung: null };
      pruefungen.push(sucheZu(z));
      if (z.bedingung !== null) {
        s.bedingung = pruefungen.length;
        pruefungen.push(bedingungZu(z.bedingung));
      }
      return s;
    });
    return { pruefungen: pruefungen, stelle: stelle };
  }

  function gilt(baum, vorher, nachher) {
    return ElektroAusdruck.werte(baum, { aus: vorher }, { aus: nachher }) === 1;
  }

  function sucheZu(zeile) {
    if (zeile.art === 'immer') return { art: 'immer', pruefe: (vorher, nachher) => gilt(zeile.baum, vorher, nachher) };
    return { art: 'erreichbar', pruefe: (vorher, nachher) => gilt(zeile.baum, nachher, nachher) };
  }

  function bedingungZu(baum) {
    return { art: 'erreichbar', pruefe: (vorher, nachher) => gilt(baum, vorher, nachher) };
  }

  /** Liest die Aufgabe: { fehler: [Satz], daten }; ohne Fehler ist `daten` die gelesene Aufgabe. */
  function liesAufgabe(aufgabe) {
    const fehler = [];
    if (!istObjekt(aufgabe)) return { fehler: ['Die Aufgabe ist kein Objekt.'], daten: null };
    const betriebsmittel = liesBetriebsmittel(aufgabe, fehler);
    const raum = baueNamensraum(betriebsmittel);
    pruefeKennzeichen(betriebsmittel, raum, fehler);
    const quellen = quellenAus(betriebsmittel);
    if (quellen.length > MAX_QUELLEN) fehler.push(MELDUNG_ZU_VIELE_QUELLEN);
    const umfeld = formUmfeld(aufgabe);
    const zeitbausteine = aufgabe.zeitbausteine === true;
    const bedienbar = new Set(quellen.filter((q) => q.ort !== 'zeit').map((q) => q.kennzeichen));
    const zeilen = liesAnforderungen(aufgabe, raum, umfeld, { zeitbausteine: zeitbausteine, bedienbar: bedienbar }, fehler);
    if (fehler.length > 0) return { fehler: fehler, daten: null };
    const such = baueSuchpruefungen(zeilen);
    return {
      fehler: [],
      daten: {
        betriebsmittel: betriebsmittel,
        quellen: quellen,
        slots: raum.slots,
        raum: raum,
        zeitbausteine: zeitbausteine,
        zeilen: zeilen,
        pruefungen: such.pruefungen,
        stelle: such.stelle,
        umfeld: umfeld,
        hoechstpunkte: zeilen.reduce((s, z) => s + z.punkte, 0),
      },
    };
  }

  function pruefeAufgabe(aufgabe) {
    const g = liesAufgabe(aufgabe);
    return g.fehler.concat(musterloesungSaetze(aufgabe));
  }

  /** Getrennt von pruefeAufgabe: Eine Frage, die es schon gibt, muss ohne diese Angaben lesbar und bewertbar bleiben. */
  function offeneEntscheidungen(aufgabe) {
    const g = liesAufgabe(aufgabe);
    return g.daten === null ? [] : offeneGeraete(g.daten);
  }

  /**
   * Je Schutzorgan, das eine Anforderung nennt, ein Satz, wenn ein entsprechendes Gerät als vorhanden gälte, ohne dass die
   * Aufgabe sagt, was das wert ist: Die Bewertung wäre sonst großzügiger als die Aufgabe, und niemand merkte es.
   */
  function offeneGeraete(daten) {
    if (daten.zeilen.some((z) => z.regel === 'geraeteart' && z.punkte > 0)) return [];
    const saetze = [];
    daten.umfeld.schutzorgane.forEach((arten, name) => {
      if (!daten.zeilen.some((z) => z.genannt.indexOf(name) >= 0)) return;
      const offen = antriebe((e) => PlanBibliothek.entspricht(e.antrieb, arten[0])).filter((art) => arten.indexOf(art) < 0);
      if (offen.length === 0) return;
      saetze.push(
        name + ' ist ' + PlanSim.oderListe(arten.map(PlanSim.artName)) + '; dieselbe Schutzfunktion erfüllt auch ' +
          PlanSim.oderListe(offen.map(PlanSim.artName)) + '. Legen Sie fest, was ein solches Gerät an dieser Stelle wert ist: ' +
          'als weitere zulässige Art (auch_zulaessig, volle Punkte) oder mit der Formregel „' + REGELNAMEN.geraeteart +
          '“ (geraeteart, eigene Punkte, mindestens 1).'
      );
    });
    return saetze;
  }

  function aufgabeDaten(aufgabe) {
    const g = liesAufgabe(aufgabe);
    return g.fehler.length > 0 ? { fehler: g.fehler.join(' ') } : g.daten;
  }

  function quellen(aufgabe) {
    const g = liesAufgabe(aufgabe);
    return g.fehler.length > 0 ? [] : g.daten.quellen.map((q) => ({ kennzeichen: q.kennzeichen, art: q.art, ort: q.ort }));
  }

  /**
   * Die Kennzeichen der Betriebsmittel, deren Anstieg `steigt(X)` in einem Ausdruck vorkommt, in Leserichtung ohne
   * Doppelte; [] für einen Ausdruck, den die Aufgabe nicht lesen kann.
   */
  function steigende(aufgabe, ausdruck) {
    if (!istObjekt(aufgabe)) return [];
    const fehler = [];
    const raum = baueNamensraum(liesBetriebsmittel(aufgabe, fehler));
    if (fehler.length > 0) return [];
    const baum = liesAusdruck({ ausdruck: ausdruck }, 'Ausdruck', raum, fehler);
    const gefunden = [];
    const lauf = (n) => {
      if (n === undefined || n === null) return;
      if (n.op === 'steigt') {
        const kennzeichen = raum.slots[n.v.k].kennzeichen;
        if (gefunden.indexOf(kennzeichen) < 0) gefunden.push(kennzeichen);
      }
      [n.l, n.r, n.x].forEach(lauf);
    };
    lauf(baum);
    return gefunden;
  }

  // ------------------------------------------------------------------
  // Beobachten
  // ------------------------------------------------------------------
  function bmIndexDerAufgabe(anlage, kennzeichen) {
    return anlage.betriebsmittel.findIndex((b) => !b.fremd && b.kennzeichen === kennzeichen);
  }

  /** Ob alle Anschlüsse des Bauteils b mit etwas anderem verbunden sind: einem weiteren Anschluss oder einer Schiene. */
  function alleAngeschlossen(anlage, b) {
    return PlanBibliothek.eintrag(b.typ).anschluesse.every((a) => {
      const netz = b.netze[a.key];
      return netz !== undefined && PlanSim.istAngeschlossen(anlage, netz);
    });
  }

  /** Die Kontaktsymbole des Betriebsmittels bmIndex, deren Anschlüsse alle angeschlossen sind. */
  function wirksameKontakte(anlage, bmIndex) {
    return anlage.bauteile.filter((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      return b.bm === bmIndex && e.rolle === 'kontakt' && alleAngeschlossen(anlage, b);
    });
  }

  /** 1, wenn es wirksame Kontakte gibt und alle die Ruhelage `ruhe` ('s' oder 'oe') haben, sonst 0. */
  function nurKontakteMit(anlage, bmIndex, ruhe) {
    const kontakte = wirksameKontakte(anlage, bmIndex);
    const alle = kontakte.every((b) => PlanBibliothek.eintrag(b.typ).ruhe === ruhe);
    return kontakte.length > 0 && alle ? 1 : 0;
  }

  /** Wie ein Motor läuft, als Zahl: 1, wenn er läuft und `passt` auf seine Lage zutrifft. */
  function motorLiest(index, passt) {
    return (z, a) => {
      const m = a.motor[index];
      return m !== null && m.laeuft && passt(m) ? 1 : 0;
    };
  }

  function leserDesBetriebsmittels(anlage, index, art) {
    const bm = anlage.betriebsmittel[index];
    if (bm.abwesend) return () => 0;
    if (bm.liste !== null) return (z) => (z[bm.liste][bm.platz] === 1 ? 1 : 0);
    if (art === 'leuchte') return (z, a) => (a.leuchtet[index] === 1 ? 1 : 0);
    return motorLiest(index, () => true);
  }

  /**
   * 1, wenn an mindestens einer Klemme des Motors (bei drei Klemmen U1, V1, W1, bei sechs auch U2, V2, W2) irgendein
   * Außenleiter liegt, gleich ob der Motor läuft: So fällt auf, wenn ein Pol des Schützes überbrückt ist. N und PE
   * allein sind keine Spannung am Motor.
   */
  function spannungLiest(anlage, bm) {
    const haupt = anlage.bauteile.find((b) => b.id === bm.haupt[0]);
    const klemmen = Object.keys(haupt.netze).map((k) => haupt.netze[k]);
    const liegtAn = (a, netz) => a.potentiale[netz].some((leiter) => PlanSim.PHASEN.indexOf(leiter) >= 0);
    return (z, a) => (klemmen.some((netz) => liegtAn(a, netz)) ? 1 : 0);
  }

  function leserDerFunktion(anlage, slot, index) {
    const bm = anlage.betriebsmittel[index];
    if (bm.abwesend) return () => 0;
    const wert = { oeffner: nurKontakteMit(anlage, index, 'oe'), schliesser: nurKontakteMit(anlage, index, 's') };
    if (slot.wie === 'oeffner' || slot.wie === 'schliesser') return () => wert[slot.wie];
    if (slot.wie === 'spannung') return spannungLiest(anlage, bm);
    if (slot.wie === 'rechts' || slot.wie === 'links') return motorLiest(index, (m) => m.richtung === slot.wie);
    return motorLiest(index, (m) => m.schaltung === slot.wie);
  }

  /** Je Stelle des Beobachtungsvektors eine Funktion (zustand, auswertung) → 0 oder 1. */
  function leserDerSlots(daten, anlage) {
    return daten.slots.map((slot) => {
      if (slot.wie === 'kurzschluss') return (z) => (z.ks === 1 ? 1 : 0);
      const index = bmIndexDerAufgabe(anlage, slot.kennzeichen);
      if (slot.wie === 'wert') return leserDesBetriebsmittels(anlage, index, slot.art);
      return leserDerFunktion(anlage, slot, index);
    });
  }

  /** Die Ausgänge aller Bauteile mit Innenleben hintereinander, wie PlanSim sie in der Stellung erwartet. */
  function ausgaengeFlach(anlage, z) {
    const aus = [];
    anlage.inneres.forEach((c) => {
      for (let k = 0; k < c.ausgaenge.length; k++) aus.push(z.inneres[c.id].aus[k]);
    });
    return aus;
  }

  function stellungVon(anlage, z) {
    return { bet: z.bet, ausg: z.ausg, an: z.an, aus: ausgaengeFlach(anlage, z) };
  }

  /** Gibt `wert` zurück, wirft aber bei einem Eingabefehler des Simulationskerns: Die Suche gibt ihm nur Gültiges. */
  function ohneFehler(wert) {
    if (wert !== null && typeof wert === 'object' && typeof wert.fehler === 'string') throw new Error('PlanPruef: ' + wert.fehler);
    return wert;
  }

  // ------------------------------------------------------------------
  // Die Maschine für die Suche
  // ------------------------------------------------------------------
  /**
   * Ob eine Betätigung oder ein Zeitablauf des Betriebsmittels bmIndex irgendein Netz anders verbinden kann: Ein Pol
   * eines Kontakts tut es nur, wenn seine beiden Anschlüsse in verschiedenen Netzen liegen und an beiden noch etwas
   * hängt (ein weiterer Anschluss oder eine Schiene). Sonst ändert das Umschalten nichts, was ein anderes Bauteil
   * sieht, und die Quelle würde die Suche nur vergrößern.
   */
  function kannNetzeAendern(anlage, bmIndex) {
    const hatAnderes = (netz) => PlanSim.istAngeschlossen(anlage, netz);
    return anlage.bauteile.some((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (b.bm !== bmIndex || (e.rolle !== 'kontakt' && e.rolle !== 'schutz')) return false;
      return PlanBibliothek.polPaare(b.typ).some((p) => {
        const oben = b.netze[p.o];
        const unten = b.netze[p.u];
        return oben !== undefined && unten !== undefined && oben !== unten && hatAnderes(oben) && hatAnderes(unten);
      });
    });
  }

  /**
   * Die Quellen der Suche für diesen Plan, nummeriert ab 1: erst die der Aufgabe in deren Reihenfolge (`vorhanden`: Der
   * Plan hat das Betriebsmittel mit der Art der Aufgabe), danach die fremden des Plans in der Reihenfolge der Anlage.
   * Fremd und Quelle sind die Betätigungen und Zeitrelais, die die Aufgabe nicht nennt, wenn sie ein Netz verändern
   * können. Fremde Schutzorgane sind keine Quellen: Eine Aufgabe nennt nur die, von denen ihre Anforderungen sprechen,
   * und jeder richtige Plan hat weitere (Sicherung, Motorschutzschalter), die niemand von Hand auslöst; sie lösen
   * weiter aus, wenn die Simulation einen Kurzschluss findet.
   */
  function quellenDerAnlage(daten, anlage) {
    const liste = daten.quellen.map((q, i) => {
      const bm = anlage.betriebsmittel[bmIndexDerAufgabe(anlage, q.kennzeichen)];
      return {
        nr: i + 1,
        kennzeichen: q.kennzeichen,
        name: q.kennzeichen,
        bauteil: bm.haupt.length > 0 ? bm.haupt[0] : null,
        art: q.art,
        ort: q.ort,
        bm: bm,
        vorhanden: bm.liste === listeDesOrts(q.ort),
        fremd: false,
      };
    });
    anlage.betriebsmittel.forEach((bm, index) => {
      if (!bm.fremd || bm.liste === null) return;
      const ort = ortDerArt(bm.art);
      if ((ort !== 'bet' && ort !== 'zeit') || !kannNetzeAendern(anlage, index)) return;
      liste.push({
        nr: liste.length + 1,
        kennzeichen: bm.kennzeichen,
        name: bm.name,
        bauteil: bm.haupt[0],
        art: bm.art,
        ort: ort,
        bm: bm,
        vorhanden: true,
        fremd: true,
      });
    });
    return liste;
  }

  /** Die Ereignisse eines Zustands in der Reihenfolge der Quellen: Umschalten, Auslösen, ablaufende Zeit. */
  function moeglicheEreignisse(anlage, quellen, z) {
    const ausstehend = new Set(ohneFehler(PlanSim.ereignisse(anlage, z)).map((e) => e.k));
    const liste = [];
    quellen.forEach((q) => {
      if (!q.vorhanden) return;
      if (q.ort === 'zeit') {
        if (ausstehend.has(q.bm.platz)) liste.push({ q: q.nr, art: 'zeit', k: q.bm.platz, wert: 1 });
      } else {
        liste.push({ q: q.nr, art: 'eingang', liste: q.ort, i: q.bm.platz, wert: 1 - z[q.ort][q.bm.platz] });
      }
    });
    return liste;
  }

  /** Das Ereignis der Suche als Ereignis von PlanSim; `z` ist der Zustand davor. */
  function simEreignis(z, e) {
    if (e.art === 'zeit') return { art: 'zeit', k: e.k };
    if (e.art === 'innen') return { art: 'innen', c: e.c, b: e.b };
    // Den Impuls gibt die Suche als zwei Ereignisse: erst die Pegel mit ihm, später die ohne ihn.
    if (e.art === 'uhr') return { art: 'uhr', werte: e.werte };
    if (e.art === 'pulsende') return { art: 'uhr', werte: z.puls };
    return { art: 'eingang', liste: e.liste, i: e.i };
  }

  // ------------------------------------------------------------------
  // Zeit der Bauteile mit Innenleben
  // ------------------------------------------------------------------
  /** Ob ein Programm im Plan Zeitbausteine oder Schaltuhren hat. */
  const hatInnereZeit = (anlage) => anlage.inneres.some((c) => c.zeit === true);

  const hatImpuls = (impuls) => Object.keys(impuls).some((id) => impuls[id].indexOf(1) >= 0);

  /** Die Pegel der Schaltuhren mit den Impulsen, die gerade anstehen. */
  function mitImpuls(werte, impuls) {
    const aus = {};
    Object.keys(werte).forEach((id) => { aus[id] = werte[id].map((w, k) => w | impuls[id][k]); });
    return aus;
  }

  /**
   * Die Stellungen der Schaltuhren beim Einschalten: { uhr (Pegel), puls (die Pegel nach dem Impuls) oder null, impuls
   * oder null }: jede mögliche Stellung, dazu jeder Zeitpunkt genau auf einem Impuls.
   */
  function uhrStarts(graph) {
    const starts = graph.starts.map((werte) => ({ uhr: werte, puls: null, impuls: null }));
    const bekannt = new Set();
    Object.keys(graph.folgen).forEach((von) => graph.folgen[von].forEach((f) => {
      const schluessel = ElektroErkundung.kanonisch([f.werte, f.impuls]);
      if (!hatImpuls(f.impuls) || bekannt.has(schluessel)) return;
      bekannt.add(schluessel);
      starts.push({ uhr: mitImpuls(f.werte, f.impuls), puls: f.werte, impuls: f.impuls });
    }));
    return starts;
  }

  /** Während eines Impulses trägt der Zustand der Suche in `puls` die Pegel, die nach ihm gelten. */
  function mitPuls(zustand, puls) {
    return puls ? Object.assign({}, zustand, { puls: puls }) : zustand;
  }

  /** Was die Schaltuhren der Bauteile bei einem Wechsel der Pegel tun, als Satz. */
  function uhrText(anlage, davor, werte, impuls) {
    const teile = [];
    anlage.inneres.forEach((c) => {
      if (c.zeit !== true) return;
      werte[c.id].forEach((w, k) => {
        const was = impuls[c.id][k] === 1 ? 'gibt einen Impuls' : w === davor[c.id][k] ? null : w === 1 ? 'schaltet ein' : 'schaltet aus';
        const satz = 'Die Schaltuhr in ' + c.bezeichnung + ' ' + was;
        if (was !== null && teile.indexOf(satz) < 0) teile.push(satz);
      });
    });
    return teile.length > 0 ? teile.join(', ') : 'Die Schaltuhren schalten';
  }

  /**
   * Die Startstellungen: Taster losgelassen, Schutzorgane nicht ausgelöst, jede Kombination der Schalter, des
   * Not-Halts und der Sensoren, der erste Schalter als niedrigstes Bit. Nummer k der Startstellung kennt die
   * Quellen, die bei ihr auf Ein stehen.
   */
  function startSchalter(quellen) {
    return quellen.filter((q) => q.vorhanden && SCHALTEND.indexOf(q.art) >= 0);
  }

  function eingeschalteteQuellen(schalter, k) {
    return schalter.filter((q, j) => Math.floor(k / Math.pow(2, j)) % 2 === 1);
  }

  function startBet(anlage, schalter, k) {
    const bet = anlage.bet.map(() => 0);
    eingeschalteteQuellen(schalter, k).forEach((q) => { bet[q.bm.platz] = 1; });
    return bet;
  }

  /**
   * Die Ergebnisse des Einschaltens (`PlanSim.einschaltenAlle`), Nummer k für die Startstellung k, mit den Schaltuhren auf
   * `uhr` (siehe uhrStarts, null ohne Zeit in den Bauteilen). Ist eines zu groß zum
   * Durchrechnen, steht es an letzter Stelle: Die Suche endet dort, und die übrigen kosteten nur Zeit.
   */
  function startErgebnisse(anlage, schalter, uhr) {
    const liste = [];
    for (let k = 0; k < Math.pow(2, schalter.length) && !(k > 0 && liste[k - 1].zuGross); k++) {
      const start = { bet: startBet(anlage, schalter, k) };
      if (uhr) start.umwelt = { uhr: uhr.uhr };
      liste.push(ohneFehler(PlanSim.einschaltenAlle(anlage, start)));
    }
    return liste;
  }

  /**
   * Die Fälle, die die Suche aus einem Ergebnis von `einschaltenAlle` oder `schrittAlle` macht: null für das Schwingen
   * (dann nur dieses, denn ein Plan, der schwingen kann, bekommt keine Punkte) und für einen Schritt, der zu groß zum
   * Durchrechnen ist, sonst die Nummern der Endstände ab 0.
   */
  function faelleVon(r) {
    return r.schwingen !== null || r.zuGross ? [null] : r.endstaende.map((x, i) => i);
  }

  const istMotor = (bm) => bm.art === 'motor3' || bm.art === 'motor6';

  /**
   * Was die Suche je Motor gesehen hat (Schlüssel: Platz in den Betriebsmitteln): ob er je lief, ob je ein Außenleiter an
   * U1, V1 oder W1 lag, und die Störung der Stellung, die dem Lauf am nächsten kommt (die erste mit dem höchsten Rang).
   */
  function motorBeobachter(anlage) {
    const motoren = new Map();
    anlage.betriebsmittel.forEach((bm, index) => {
      if (bm.abwesend || !istMotor(bm)) return;
      const haupt = anlage.bauteile.find((b) => b.id === bm.haupt[0]);
      const klemmen = ['u1', 'v1', 'w1'].map((k) => haupt.netze[k]).filter((n) => n !== undefined);
      motoren.set(index, { klemmen: klemmen, lief: false, spannung: false, stoerung: null });
    });
    return {
      beobachtet: (a) => motoren.forEach((m, index) => {
        if (a.motor[index] !== null && a.motor[index].laeuft) m.lief = true;
        if (m.klemmen.some((n) => a.potentiale[n].some((leiter) => PlanSim.PHASEN.indexOf(leiter) >= 0))) m.spannung = true;
        const s = a.stoerung[index];
        if (s !== null && (m.stoerung === null || s.rang > m.stoerung.rang)) m.stoerung = s;
      }),
      von: (index) => motoren.get(index) || null,
      alle: () => Array.from(motoren.keys()),
    };
  }

  /**
   * Was die Suche je Bauteil mit Innenleben gesehen hat, das seine Klemmen beschreibt (Schlüssel: Platz in `inneres`): ob es
   * je versorgt war, welche Werte seine Eingänge dabei hatten und welche Ausgänge je 1 waren, auch mitten in einem Schritt.
   */
  function innenBeobachter(anlage) {
    const innere = new Map();
    anlage.inneres.forEach((c, i) => {
      if (c.klemmen === undefined) return;
      innere.set(i, { versorgt: false, ein: c.eingaenge.map(() => [false, false]), aus: c.ausgaenge.map(() => false) });
    });
    const stellungen = [];
    const ausgaenge = (z) => innere.forEach((x, i) => (
      z.inneres[anlage.inneres[i].id].aus.forEach((v, k) => { if (v === 1) x.aus[k] = true; })));
    return {
      beobachtet: (z, a) => {
        ausgaenge(z);
        innere.forEach((x, i) => {
          if (a.innere[i].versorgt !== 1) return;
          x.versorgt = true;
          a.innere[i].ein.forEach((v, k) => { x.ein[k][v] = true; });
        });
      },
      schritt: (r) => { if (innere.size > 0) r.endstaende.forEach((x) => x.weg.forEach((w) => ausgaenge(w.zustand))); },
      stellung: (st) => { if (innere.size > 0) stellungen.push(st); },
      stellungen: () => stellungen,
      von: (i) => innere.get(i),
      alle: () => Array.from(innere.keys()),
    };
  }

  /**
   * Hält fest, welche Verbraucher je irgendwo aktiv waren, sammelt die Diagnosen der ersten Stellungen und beobachtet
   * die Motoren und die Bauteile mit Innenleben; für die Hinweise im Bericht und die Gründe an den Zeilen.
   */
  function neuerBeobachter(daten, anlage) {
    const aktiv = daten.slots.map(() => 0);
    const gesehen = new Set();
    const diagnosen = [];
    const motoren = motorBeobachter(anlage);
    const innere = innenBeobachter(anlage);
    return {
      motoren: motoren,
      innere: innere,
      beobachtet: (vektor, z, a) => {
        vektor.forEach((v, k) => { if (v === 1) aktiv[k] = 1; });
        motoren.beobachtet(a);
        innere.beobachtet(z, a);
      },
      stellung: (schluessel, z) => {
        if (gesehen.size >= MAX_DIAGNOSESTELLUNGEN || gesehen.has(schluessel)) return;
        gesehen.add(schluessel);
        const st = stellungVon(anlage, z);
        innere.stellung(st);
        const d = ohneFehler(PlanSim.diagnosen(anlage, st));
        // Zu den Motoren sagt `motoren` mehr: Es sieht alle Stellungen.
        d.filter((x) => x.bauteil === undefined).forEach((x) => diagnosen.push(x));
      },
      nieAktiv: (kennzeichen) => aktiv[daten.slots.findIndex((s) => s.wie === 'wert' && s.kennzeichen === kennzeichen)] === 0,
      diagnosen: () => diagnosen,
    };
  }

  /**
   * Die Maschine für ElektroErkundung (Schnittstelle dort beschrieben) über einer Anlage aus `PlanSim.uebersetze`.
   * Zustand der Maschine ist der Zustand von PlanSim; der Schlüssel enthält `ks`, weil `vorher(kurzschluss)` den
   * Schritt davor sieht. Jeder Endstand eines Schritts ist ein eigener Start und ein eigenes Ereignis (mit `endstand`, der
   * Nummer ab 0): So geht die Suche jedem nach. Zusätzlich: `quellenListe` (siehe quellenDerAnlage), `startQuellen(nr)` (die
   * Quellen, die beim Start nr auf Ein stehen), `startFall(nr)` ({ k, endstand, ergebnis } zum Start nr), `betaetigungen(z)`
   * (die Ereignisse ohne ihre Endstände), `ergebnis(z, e)` (alles, worin das Ereignis enden kann), `beobachter` (siehe
   * neuerBeobachter), `merkeZuGross(r)` und `zuGross()` (ob die Suche auf einen Schritt stieß, der zu groß zum Durchrechnen
   * ist: Dann sagt ihr Ergebnis nichts).
   */
  function maschine(daten, anlage) {
    const echte = quellenDerAnlage(daten, anlage);
    // Hinter den Quellen stehen in einem Plan mit Zeit in den Bauteilen die Ereignisse, die von selbst kommen (Ablauf
    // eines Zeitbausteins, Schaltuhr), damit ein Ablauf im Bericht sie nennen kann.
    const quellenListe = echte.slice();
    const zeit = hatInnereZeit(anlage);
    const graph = zeit ? ohneFehler(PlanSim.uhrGraph(anlage)) : null;
    const uhren = zeit ? uhrStarts(graph) : [null];
    const zusatz = new Map();
    const zusatzQuelle = (schluessel, quelle) => {
      if (!zusatz.has(schluessel)) {
        const nr = quellenListe.length + 1;
        quellenListe.push(Object.assign({ nr: nr, fremd: false }, quelle));
        zusatz.set(schluessel, nr);
      }
      return zusatz.get(schluessel);
    };
    const uhrQuelle = () => zusatzQuelle('uhr', { kennzeichen: '', name: 'Schaltuhr', bauteil: null, art: 'uhr', ort: 'uhr' });
    /** Die Ereignisse der Zeit in den Bauteilen nach denen der Quellen; während eines Impulses nur sein Ende und Abläufe. */
    const zeitEreignisse = (z, betaetigt) => {
      const ablaeufe = ohneFehler(PlanSim.ereignisse(anlage, z)).filter((e) => e.art === 'innen').map((e) => ({
        q: zusatzQuelle(e.c + '.' + e.b, { kennzeichen: e.kennzeichen, name: e.kennung, bauteil: e.id, art: 'logo', ort: 'innen' }),
        art: 'innen', c: e.c, b: e.b, wert: 1, text: 'Bei ' + e.kennung + ' in ' + e.kennzeichen + ' läuft die Zeit ab',
      }));
      if (z.puls) {
        const ende = { q: uhrQuelle(), art: 'pulsende', wert: 0, text: 'Der Impuls ist vorbei' };
        return [ende].concat(betaetigt.filter((e) => e.art === 'zeit'), ablaeufe);
      }
      const uhr = (graph.folgen[ohneFehler(PlanSim.uhrSchluessel(anlage, z.umwelt.uhr))] || []).map((f, i) => {
        const impuls = hatImpuls(f.impuls);
        return {
          q: uhrQuelle(), art: 'uhr', wert: i + 1, werte: impuls ? mitImpuls(f.werte, f.impuls) : f.werte,
          puls: impuls ? f.werte : null, text: uhrText(anlage, z.umwelt.uhr, f.werte, f.impuls),
        };
      });
      return betaetigt.concat(ablaeufe, uhr);
    };
    const ereignisseVon = (z) => {
      const betaetigt = moeglicheEreignisse(anlage, echte, z);
      return zeit ? zeitEreignisse(z, betaetigt) : betaetigt;
    };
    const schalter = startSchalter(echte);
    const leser = leserDerSlots(daten, anlage);
    const beobachter = neuerBeobachter(daten, anlage);
    let starts = null;
    const startFaelle = () => {
      if (starts === null) {
        starts = [];
        let zuGrossesEnde = false;
        uhren.forEach((uhr) => {
          if (zuGrossesEnde) return;
          startErgebnisse(anlage, schalter, uhr).forEach((r, k) => {
            zuGrossesEnde = zuGrossesEnde || r.zuGross;
            const faelle = faelleVon(r);
            faelle.forEach((nr) => starts.push({ k: k, endstand: faelle.length > 1 ? nr : undefined, ergebnis: r, uhr: uhr }));
          });
        });
      }
      return starts;
    };
    // Die Suche fragt zu einem Zustand erst die Ereignisse und dann jeden Schritt: Gemerkt wird nur der letzte Zustand.
    let gemerkt = { z: null, ergebnisse: null };
    let zuGross = false;
    const merkeZuGross = (r) => { zuGross = zuGross || r.zuGross; };
    /** Der Zustand eines Falls (siehe faelleVon; ohne `endstand` ist es der einzige), null beim Schwingen. */
    const zustandDesFalls = (r, endstand, puls) => {
      merkeZuGross(r);
      beobachter.innere.schritt(r);
      return r.schwingen !== null || r.zuGross ? null : mitPuls(r.endstaende[endstand || 0].zustand, puls);
    };
    const ergebnis = (z, e) => {
      if (gemerkt.z !== z) gemerkt = { z: z, ergebnisse: new Map() };
      const schluessel = e.q + ':' + e.wert;
      if (!gemerkt.ergebnisse.has(schluessel)) {
        gemerkt.ergebnisse.set(schluessel, ohneFehler(PlanSim.schrittAlle(anlage, z, simEreignis(z, e))));
      }
      return gemerkt.ergebnisse.get(schluessel);
    };
    /** Die Pegel, die nach einem Impuls gelten, der nach dem Ereignis noch ansteht. */
    const pulsNach = (z, e) => (e.art === 'uhr' ? e.puls : e.art === 'pulsende' ? null : z.puls);
    return {
      quellenListe: quellenListe,
      beobachter: beobachter,
      startQuellen: (nr) => eingeschalteteQuellen(schalter, startFaelle()[nr].k),
      startFall: (nr) => startFaelle()[nr],
      startZusatz: (nr) => (zeit ? uhrStandTeile(anlage, startFaelle()[nr].uhr) : []),
      betaetigungen: ereignisseVon,
      ergebnis: ergebnis,
      merkeZuGross: merkeZuGross,
      pulsNach: pulsNach,
      zuGross: () => zuGross,
      starts: () => startFaelle().map((s) => zustandDesFalls(s.ergebnis, s.endstand, s.uhr === null ? null : s.uhr.puls)),
      moegliche: (z) => {
        const liste = [];
        ereignisseVon(z).forEach((e) => {
          const faelle = faelleVon(ergebnis(z, e));
          faelle.forEach((nr) => liste.push(faelle.length > 1 ? Object.assign({ endstand: nr }, e) : e));
        });
        return liste;
      },
      schritt: (z, e) => zustandDesFalls(ergebnis(z, e), e.endstand, pulsNach(z, e)),
      schluessel: (z) => {
        const s = ohneFehler(PlanSim.zustandsSchluessel(anlage, z));
        beobachter.stellung(s, z);
        return s + '|' + z.ks + (z.puls ? '*' + ohneFehler(PlanSim.uhrSchluessel(anlage, z.puls)) : '');
      },
      beobachte: (z) => {
        const a = ohneFehler(PlanSim.auswerten(anlage, stellungVon(anlage, z)));
        const vektor = leser.map((l) => l(z, a));
        beobachter.beobachtet(vektor, z, a);
        return vektor;
      },
    };
  }

  // ------------------------------------------------------------------
  // Gegenbeispiel in Worten
  // ------------------------------------------------------------------
  /** Wie die Schaltuhren beim Einschalten stehen, als Satzteile. */
  function uhrStandTeile(anlage, start) {
    const teile = [];
    anlage.inneres.forEach((c) => {
      if (c.zeit !== true) return;
      const impuls = start.impuls !== null && start.impuls[c.id].indexOf(1) >= 0;
      if (impuls) teile.push('die Schaltuhr in ' + c.bezeichnung + ' gibt einen Impuls');
      else if (start.uhr[c.id].indexOf(1) >= 0) teile.push('die Schaltuhr in ' + c.bezeichnung + ' ist ein');
    });
    return teile;
  }

  function ereignisText(q, e) {
    if (e.text !== undefined) return e.text;
    if (e.art === 'zeit') return 'Die Zeit von ' + q.name + ' läuft ab';
    if (q.ort === 'ausg') return q.name + (e.wert === 1 ? ' auslösen' : ' zurücksetzen');
    if (q.art === 'schalter') return q.name + (e.wert === 1 ? ' einschalten' : ' ausschalten');
    if (q.art === 'not_halt') return q.name + (e.wert === 1 ? ' betätigen' : ' entriegeln');
    if (q.art === 'taster') return q.name + (e.wert === 1 ? ' drücken' : ' loslassen');
    return q.name + (e.wert === 1 ? ' betätigen' : ' nicht mehr betätigen');
  }

  function motorText(m) {
    if (m === null || !m.laeuft) return 'steht';
    return 'läuft ' + m.richtung + (m.schaltung === null ? '' : ' (' + (m.schaltung === 'stern' ? 'Stern' : 'Dreieck') + ')');
  }

  /**
   * Die Betriebsmittel, die ein Gegenbeispiel nennt, mit ihrer Anzeige: die der Aufgabe, die der Plan hat, und die
   * Schutzorgane des Plans, die die Aufgabe nicht nennt (Kurzschluss, F3 löst aus).
   */
  function sichtbare(anlage, anzeige) {
    const liste = [];
    anlage.betriebsmittel.forEach((bm, i) => {
      if (!bm.abwesend && (!bm.fremd || bm.liste === 'ausg')) liste.push({ index: i, bm: bm, jetzt: anzeige.betriebsmittel[i] });
    });
    return liste;
  }

  /**
   * Was in einem Zustand an ist, einzeln in Worten: angezogene Schütze (ohne die, von denen `gesagt` es schon sagt, siehe
   * verlaufVon), Leuchten, laufende Motoren, ausgelöste Schutzorgane.
   */
  function zustandTeile(anlage, anzeige, gesagt) {
    const teile = [];
    sichtbare(anlage, anzeige).forEach((s) => {
      const name = s.bm.name;
      if (s.jetzt.angezogen && gesagt.get(s.index) !== 'anziehen') teile.push(name + ' angezogen');
      if (s.jetzt.ausgeloest) teile.push(name + ' ausgelöst');
      if (s.jetzt.leuchtet) teile.push(name + ' leuchtet');
      if (s.jetzt.motor !== null && s.jetzt.motor.laeuft) teile.push(name + ' ' + motorText(s.jetzt.motor));
    });
    return teile;
  }

  function zustandText(anlage, anzeige) {
    const teile = zustandTeile(anlage, anzeige, new Map()).concat(anzeige.ks ? ['Kurzschluss'] : []);
    return teile.length > 0 ? teile.join(', ') : 'alles aus';
  }

  function verbVon(art) {
    if (art === 'umschalten') return { einer: 'schaltet', viele: 'schalten', dazu: 'um' };
    return art === 'anziehen' ? { einer: 'zieht', viele: 'ziehen', dazu: 'an' } : { einer: 'fällt', viele: 'fallen', dazu: 'ab' };
  }

  /**
   * Eine Entscheidung eines Wettlaufs in Worten: „Q2 zieht zuerst an“ oder „Q1 und Q2 ziehen gleichzeitig an“. Folgt sie im
   * selben Schritt auf eine, bei der auch schon einer zuerst schaltete (`davor`, sonst null), schaltet er „als Nächstes“.
   */
  function entscheidungText(x, davor) {
    if (!x.gleichzeitig) {
      const verb = verbVon(x.einheiten[0].art);
      const wann = davor !== null && !davor.gleichzeitig ? ' als Nächstes ' : ' zuerst ';
      return x.einheiten[0].name + ' ' + verb.einer + wann + verb.dazu;
    }
    const gruppen = ['anziehen', 'abfallen', 'umschalten']
      .map((art) => ({ verb: verbVon(art), namen: x.einheiten.filter((u) => u.art === art).map((u) => u.name) }))
      .filter((g) => g.namen.length > 0);
    const wort = (g) => (g.namen.length === 1 ? g.verb.einer : g.verb.viele);
    const satz = (g, i) => (i === 0
      ? aufzaehlung(g.namen) + ' ' + wort(g) + (gruppen.length === 1 ? ' gleichzeitig ' : ' ') + g.verb.dazu
      : 'gleichzeitig ' + wort(g) + ' ' + aufzaehlung(g.namen) + ' ' + g.verb.dazu);
    return gruppen.map(satz).join(', ');
  }

  /** Ob ein Schritt auf mehr als eine Weise enden kann: Nur dann entscheidet ein Wettlauf darin etwas, und der Satz nennt ihn. */
  function istOffen(r) {
    return r.endstaende.length + (r.schwingen === null ? 0 : 1) > 1;
  }

  /** Je Durchlauf des Falls (Endstand oder Schwingen, voran der Anfang) der Satzteil zum Wettlauf darin, sonst null. */
  function entscheidungenVon(r, fall) {
    let davor = null;
    return fall.weg.map((w) => {
      if (w.wettlauf === null || !istOffen(r)) return null;
      const text = entscheidungText(w.wettlauf, davor);
      davor = w.wettlauf;
      return text;
    });
  }

  /**
   * Wie ein Schritt verlaufen ist, für seinen Satz: { bilder (die Anzeige nach jedem Durchlauf, voran die gleich nach dem
   * Ereignis), entscheidungen (je Bild der Satzteil zum Wettlauf davor oder null), gesagt (Index des Betriebsmittels → was die
   * letzte Entscheidung, die es nennt, von ihm sagt) }.
   */
  function verlaufVon(anlage, r, fall) {
    const gesagt = new Map();
    if (istOffen(r)) fall.weg.forEach((w) => (w.wettlauf === null ? [] : w.wettlauf.einheiten).forEach((u) => { if (u.bm !== null) gesagt.set(u.bm, u.art); }));
    const bilder = fall.weg.map((w) => ohneFehler(PlanSim.anzeige(anlage, w.zustand)));
    return { bilder: bilder, entscheidungen: entscheidungenVon(r, fall), gesagt: gesagt };
  }

  /** Das letzte Bild, in dem sich ändert, was `lies` von ihm liest (`davor` ist die Anzeige vor dem Schritt); -1, wenn es gleich bleibt. */
  function letzteAenderung(bilder, davor, lies) {
    for (let i = bilder.length - 1; i >= 0; i--) {
      if (lies(bilder[i]) !== lies(i === 0 ? davor : bilder[i - 1])) return i;
    }
    return -1;
  }

  /** Was sich an einem Betriebsmittel über den ganzen Schritt geändert hat: [{ bild (wann zuletzt), text, schutz? }]. */
  function aenderungenVon(s, davor, verlauf, e) {
    const name = s.bm.name;
    const vorher = davor.betriebsmittel[s.index];
    const nachher = s.jetzt;
    const wann = (lies) => letzteAenderung(verlauf.bilder, davor, (a) => lies(a.betriebsmittel[s.index]));
    const teile = [];
    const gesagt = verlauf.gesagt.get(s.index);
    if (vorher.angezogen !== nachher.angezogen && gesagt !== (nachher.angezogen ? 'anziehen' : 'abfallen')) {
      teile.push({ bild: wann((b) => b.angezogen), text: name + (nachher.angezogen ? ' zieht an' : ' fällt ab') });
    }
    if (vorher.leuchtet !== nachher.leuchtet) {
      teile.push({ bild: wann((b) => b.leuchtet), text: name + (nachher.leuchtet ? ' leuchtet' : ' erlischt') });
    }
    if (motorText(vorher.motor) !== motorText(nachher.motor)) {
      teile.push({ bild: wann((b) => motorText(b.motor)), text: name + ' ' + motorText(nachher.motor) });
    }
    const selbst = e.art === 'eingang' && e.liste === 'ausg' && e.i === s.bm.platz;
    if (!vorher.ausgeloest && nachher.ausgeloest && !selbst) {
      teile.push({ bild: wann((b) => b.ausgeloest), schutz: true, text: name + ' löst aus' });
    }
    return teile;
  }

  /**
   * Die Klemmen eines Bauteils mit Innenleben, von denen ein Gegenbeispiel spricht: an denen etwas hängt oder die das
   * Programm benutzt.
   */
  const genannteEingaenge = (c) => c.klemmen.eingaenge.map((x, k) => k).filter((k) => c.klemmen.eingaenge[k].verwendet || c.klemmen.eingaenge[k].angeschlossen);
  const genannteAusgaenge = (c) => c.klemmen.ausgaenge.map((x, k) => k).filter((k) => c.klemmen.ausgaenge[k].angesteuert || c.klemmen.ausgaenge[k].angeschlossen > 0);

  /** Wie es an den Klemmen des Bauteils c steht (`bild` ist sein Eintrag in `innenleben`): was 1 ist, der Rest in einem Wort. */
  function klemmenText(c, bild) {
    if (!bild.versorgt) return c.bezeichnung + ' ist nicht versorgt';
    const eins = genannteEingaenge(c).filter((k) => bild.ein[k] === 1).map((k) => c.klemmen.eingaenge[k].name)
      .concat(genannteAusgaenge(c).filter((k) => bild.aus[k] === 1).map((k) => c.klemmen.ausgaenge[k].name));
    const alle = genannteEingaenge(c).length + genannteAusgaenge(c).length;
    if (eins.length === 0) return 'an ' + c.bezeichnung + ': alles 0';
    return 'an ' + c.bezeichnung + ': ' + eins.map((n) => n + ' = 1').join(', ') + (eins.length < alle ? ', sonst alles 0' : '');
  }

  /** Dass Ausgänge trotz geänderter Eingänge bleiben, wie sie sind: „Q1 bleibt 0“, „Q1 und Q2 bleiben 0“. */
  function bleibtText(c, bild) {
    return [1, 0].map((wert) => ({ wert: wert, namen: genannteAusgaenge(c).filter((k) => bild.aus[k] === wert).map((k) => c.klemmen.ausgaenge[k].name) }))
      .filter((g) => g.namen.length > 0)
      .map((g) => aufzaehlung(g.namen) + (g.namen.length === 1 ? ' bleibt ' : ' bleiben ') + g.wert).join(', ');
  }

  /**
   * Was sich an den Klemmen der Bauteile mit Innenleben über den ganzen Schritt geändert hat: { vorn, hinten }, Form wie bei
   * aenderungenVon. Ein Ausgang steht in seinem Durchlauf vor dem, was er bewirkt, ein Eingang nach dem, was ihn ändert.
   */
  function klemmenAenderungen(anlage, davor, verlauf) {
    const vorn = [];
    const hinten = [];
    const bilder = verlauf.bilder;
    anlage.inneres.filter((c) => c.klemmen !== undefined).forEach((c) => {
      const vorher = davor.innenleben[c.id];
      const nachher = bilder[bilder.length - 1].innenleben[c.id];
      const wann = (lies) => letzteAenderung(bilder, davor, (a) => lies(a.innenleben[c.id]));
      const geschaltet = c.klemmen.ausgaenge.map((x, k) => k).filter((k) => vorher.aus[k] !== nachher.aus[k]);
      if (vorher.versorgt !== nachher.versorgt) {
        const aus = geschaltet.map((k) => c.klemmen.ausgaenge[k].name);
        hinten.push({ bild: wann((x) => x.versorgt), text: nachher.versorgt
          ? c.bezeichnung + ' ist jetzt versorgt, ' + klemmenText(c, nachher)
          : c.bezeichnung + ' verliert die Versorgung' + (aus.length > 0 ? ' und schaltet ' + aufzaehlung(aus) + ' aus' : '') });
        return;
      }
      for (let i = 0; i < bilder.length; i++) {
        const hier = geschaltet.filter((k) => wann((x) => x.aus[k]) === i);
        const teile = [1, 0].map((wert) => ({ wert: wert, namen: hier.filter((k) => nachher.aus[k] === wert).map((k) => c.klemmen.ausgaenge[k].name) }))
          .filter((g) => g.namen.length > 0)
          .map((g) => (g.namen.length === 1 ? 'Ausgang ' : 'die Ausgänge ') + aufzaehlung(g.namen) + (g.wert === 1 ? ' ein' : ' aus'));
        if (teile.length > 0) vorn.push({ bild: i, text: c.bezeichnung + ' schaltet ' + teile.join(' und ') });
      }
      const ein = genannteEingaenge(c).filter((k) => vorher.ein[k] !== nachher.ein[k]);
      if (ein.length === 0) return;
      const bleibt = geschaltet.length === 0 ? bleibtText(c, nachher) : '';
      hinten.push({
        bild: Math.max.apply(null, ein.map((k) => wann((x) => x.ein[k]))),
        text: 'an ' + c.bezeichnung + ': ' + ein.map((k) => c.klemmen.eingaenge[k].name + ' = ' + nachher.ein[k]).join(', ') +
          (bleibt === '' ? '' : '; ' + bleibt),
      });
    });
    return { vorn: vorn, hinten: hinten };
  }

  /** Was eine Entscheidung offen lässt: Wer darin geschaltet hat, am Ende des Schritts aber wieder steht wie zuvor. Form wie bei aenderungenVon. */
  function zurueckgeschaltet(anlage, davor, verlauf) {
    const teile = [];
    const nachher = verlauf.bilder[verlauf.bilder.length - 1];
    verlauf.gesagt.forEach((art, index) => {
      const an = nachher.betriebsmittel[index].angezogen;
      if (an !== davor.betriebsmittel[index].angezogen || an === (art === 'anziehen')) return;
      teile.push({
        bild: letzteAenderung(verlauf.bilder, davor, (a) => a.betriebsmittel[index].angezogen),
        text: anlage.betriebsmittel[index].name + (an ? ' zieht wieder an' : ' fällt wieder ab'),
      });
    });
    return teile;
  }

  /**
   * Die Satzteile zu einem Schritt in der Reihenfolge des Geschehens: je Durchlauf die Entscheidung des Wettlaufs, dann was sich
   * in ihm zuletzt geändert hat. Ein Kurzschluss steht bei einem Wettlauf an seiner Stelle: vor dem, was der Durchlauf ändert,
   * denn er löst es aus, außer er besteht erst danach. Ohne Wettlauf steht er voran.
   */
  function erzaehle(verlauf, aenderungen) {
    const bilder = verlauf.bilder;
    const mitEntscheidung = verlauf.entscheidungen.some((x) => x !== null);
    const kurzschluss = bilder.findIndex((b) => b.ks);
    const besteht = kurzschluss >= 0 && bilder[kurzschluss].ungeschuetzt;
    const teile = [];
    bilder.forEach((bild, i) => {
      const hier = mitEntscheidung && i === kurzschluss ? ['Kurzschluss'] : [];
      const jetzt = aenderungen.filter((x) => x.bild === i);
      // Ein Schutzorgan löst aus, bevor in demselben Durchlauf etwas anderes geschaltet hat.
      const geaendert = jetzt.filter((x) => x.schutz).concat(jetzt.filter((x) => !x.schutz)).map((x) => x.text);
      const entschieden = verlauf.entscheidungen[i] === null ? [] : [ verlauf.entscheidungen[i] ];
      teile.push.apply(teile, entschieden.concat(besteht ? geaendert.concat(hier) : hier.concat(geaendert)));
    });
    if (kurzschluss < 0 || mitEntscheidung) return teile;
    return ['Kurzschluss' + (teile.length > 0 ? ': ' + teile.join(', ') : '')];
  }

  /** Was sich durch einen Schritt geändert hat, als Satzteil (siehe `erzaehle`). */
  function aenderungenText(anlage, davor, e, verlauf) {
    const nachher = verlauf.bilder[verlauf.bilder.length - 1];
    const sichtbar = sichtbare(anlage, nachher);
    const klemmen = klemmenAenderungen(anlage, davor, verlauf);
    const aenderungen = sichtbar.reduce((summe, s) => summe.concat(aenderungenVon(s, davor, verlauf, e)), klemmen.vorn)
      .concat(zurueckgeschaltet(anlage, davor, verlauf), klemmen.hinten);
    // Ein ausgelöstes Schutzorgan bleibt es, bis jemand es zurücksetzt: Spätere Schritte sagen es.
    const noch = sichtbar.filter((s) => davor.betriebsmittel[s.index].ausgeloest && s.jetzt.ausgeloest)
      .map((s) => s.bm.name + ' ist noch ausgelöst');
    const teile = erzaehle(verlauf, aenderungen).concat(noch);
    return teile.length === 0 ? 'nichts ändert sich' : teile.join(', ');
  }

  /** Wie das Einschalten endet: erst außen, dann an den Klemmen der Bauteile mit Innenleben. */
  function startText(anlage, verlauf) {
    const bild = verlauf.bilder[verlauf.bilder.length - 1];
    const klemmen = anlage.inneres.filter((c) => c.klemmen !== undefined).map((c) => klemmenText(c, bild.innenleben[c.id]));
    return [startTextAussen(anlage, verlauf)].concat(klemmen).join('; ');
  }

  /** Nach einem Wettlauf erst dessen Verlauf, dann was an ist. */
  function startTextAussen(anlage, verlauf) {
    const nachher = verlauf.bilder[verlauf.bilder.length - 1];
    if (verlauf.entscheidungen.every((x) => x === null)) return zustandText(anlage, nachher);
    const stromlos = { betriebsmittel: nachher.betriebsmittel.map(() => ({ angezogen: false })) };
    return erzaehle(verlauf, zurueckgeschaltet(anlage, stromlos, verlauf)).concat(zustandTeile(anlage, nachher, verlauf.gesagt)).join(', ');
  }

  /** Wie eine Quelle heißt, die beim Einschalten an ist: ein Schalter ist eingeschaltet, alles andere (Not-Halt, Sensor) betätigt. */
  function startZustandWort(q) {
    return q.art === 'schalter' ? 'eingeschaltet' : 'betätigt';
  }

  function einschaltenText(m, k) {
    const gruppen = new Map();
    m.startQuellen(k).forEach((q) => {
      const wort = startZustandWort(q);
      if (!gruppen.has(wort)) gruppen.set(wort, []);
      gruppen.get(wort).push(q.name);
    });
    const teile = Array.from(gruppen.keys()).map((wort) => {
      const namen = gruppen.get(wort);
      return aufzaehlung(namen) + (namen.length === 1 ? ' ist ' : ' sind ') + wort;
    }).concat(m.startZusatz === undefined ? [] : m.startZusatz(k));
    return 'Einschalten' + (teile.length > 0 ? ' (' + teile.join(', ') + ')' : '');
  }

  /** Ob der Taster der Quelle nach dem Schritt i des Ablaufs noch einmal losgelassen wird. */
  function wirdLosgelassen(ablauf, i) {
    return ablauf.some((e, k) => k > i && e.q === ablauf[i].q && e.wert === 0);
  }

  /**
   * Der Satzteil eines Schritts: das Ereignis, bei einem Taster, der danach gedrückt bleibt, „und halten“, und die
   * Taster, die noch gedrückt sind („S1 drücken (S0 ist noch gedrückt)“): So lässt sich der Ablauf in der Simulation
   * nachspielen.
   */
  function schrittText(m, ablauf, i, gedrueckt) {
    const e = ablauf[i];
    const q = m.quellenListe[e.q - 1];
    const taster = q.art === 'taster';
    const halten = taster && e.wert === 1 && i < ablauf.length - 1 && !wirdLosgelassen(ablauf, i);
    const andere = Array.from(gedrueckt.keys()).filter((nr) => nr !== q.nr).map((nr) => gedrueckt.get(nr));
    let text = ereignisText(q, e) + (halten ? ' und halten' : '');
    if (andere.length > 0) text += ' (' + aufzaehlung(andere) + (andere.length === 1 ? ' ist' : ' sind') + ' noch gedrückt)';
    if (taster) {
      if (e.wert === 1) gedrueckt.set(q.nr, q.name);
      else gedrueckt.delete(q.nr);
    }
    return text;
  }

  /** Was ständig schaltet, je Kreis die Namen (`kreise` von PlanSim), als Satz ohne Punkt. */
  function schaltetStaendig(kreise) {
    const einer = kreise.every((namen) => namen.length === 1);
    return kreise.map((namen) => namen.join(', ')).join(' oder ') + (einer ? ' schaltet' : ' schalten') + ' ständig hin und her';
  }

  /**
   * Das Schwingen am Ende eines Ablaufs in Worten: { namen, immer, satz }. `immer`: Die Schaltung schwingt nach diesem Ablauf
   * unausweichlich. Hing es an einem Wettlauf, im letzten Schritt oder davor (`frueher` ist die letzte Entscheidung in einem
   * Schritt davor, der auch anders enden konnte, oder null), sagt der Satz, worauf es ankommt.
   */
  function schwingenText(s, frueher) {
    const namen = [];
    s.kreise.forEach((k) => k.forEach((n) => { if (namen.indexOf(n) < 0) namen.push(n); }));
    if (s.immer && frueher === null) {
      const einer = s.kreise.length === 1 ? '' : 'Je nachdem, was zuerst schaltet: ';
      return { namen: namen.sort(), immer: true, satz: einer + schaltetStaendig(s.kreise) + '.' };
    }
    // Was in einem größeren Kreis ohnehin steht, sagt hier nichts Neues: Der Satz nennt eine Möglichkeit.
    const groesste = s.kreise.filter((k) => !s.kreise.some((g) => g.length > k.length && k.every((n) => g.indexOf(n) >= 0)));
    const was = schaltetStaendig(groesste);
    const bedingungen = (frueher === null ? [] : ['zuvor ' + PlanSim.bedingungText(frueher)]).concat(s.ordnung.map(PlanSim.bedingungText));
    const klar = s.immer || s.ordnung.length > 0;
    return { namen: namen.sort(), immer: false, satz: was + (klar ? ', wenn ' + bedingungen.join(', und ') : ', je nachdem, was zuerst schaltet') + '.' };
  }

  /**
   * Spielt Start und Ablauf eines Gegenbeispiels mit dem Simulationskern nach und beschreibt jeden Schritt. Das
   * Ergebnis: { zeilen, schwingen }; `schwingen` (siehe schwingenText) ist null, wenn der Ablauf nicht in ein Schwingen führt
   * (sonst endet er dort).
   */
  function spieleNach(anlage, m, spur) {
    const zeilen = [];
    const gedrueckt = new Map();
    let davor = null;
    let frueher = null;
    let schwingen = null;
    // Bucht den Schritt und liefert den Zustand danach, null beim Schwingen.
    const buche = (text, r, endstand, e) => {
      if (r.schwingen !== null) {
        const entschieden = [];
        entscheidungenVon(r, r.schwingen).forEach((x, i) => {
          if (x === null) return;
          if (r.schwingen.weg[i - 1].zustand.ks === 1 && entschieden.indexOf('Kurzschluss') < 0) entschieden.push('Kurzschluss');
          entschieden.push(x);
        });
        zeilen.push(text + ' → ' + entschieden.concat([r.schwingen.abHier ? 'Schaltung schwingt' : 'Schaltung kann schwingen']).join(', '));
        schwingen = schwingenText(r.schwingen, frueher);
        return null;
      }
      const fall = r.endstaende[endstand || 0];
      const verlauf = verlaufVon(anlage, r, fall);
      zeilen.push(text + ' → ' + (davor === null ? startText(anlage, verlauf) : aenderungenText(anlage, davor, e, verlauf)));
      if (istOffen(r)) fall.weg.forEach((w) => { if (w.wettlauf !== null) frueher = Object.assign({ vor: null }, w.wettlauf); });
      davor = verlauf.bilder[verlauf.bilder.length - 1];
      return fall.zustand;
    };
    const start = m.startFall(spur.startNr);
    let z = buche(einschaltenText(m, spur.startNr), start.ergebnis, start.endstand, null);
    if (z !== null && start.uhr !== null) z = mitPuls(z, start.uhr.puls);
    for (let i = 0; i < spur.ablauf.length && z !== null; i++) {
      const e = spur.ablauf[i];
      const puls = m.pulsNach(z, e);
      z = buche(schrittText(m, spur.ablauf, i, gedrueckt), m.ergebnis(z, e), e.endstand, e);
      if (z !== null) z = mitPuls(z, puls);
    }
    return { zeilen: zeilen, schwingen: schwingen };
  }

  // ------------------------------------------------------------------
  // Maschine für `zeitablauf` (mit Zeitpunkten)
  // ------------------------------------------------------------------
  /** Die Zeit eines Zeitrelais in Sekunden: die am Hauptsymbol im Plan, sonst die der Aufgabe, sonst null. */
  function relaisZeit(anlage, bm) {
    const haupt = anlage.bauteile.find((b) => b.id === bm.haupt[0]);
    if (haupt && typeof haupt.zeit === 'number') return haupt.zeit;
    return typeof bm.zeit === 'number' ? bm.zeit : null;
  }

  /**
   * Ob ein Bauteil mit Innenleben eine Zufallszeit gezogen hat: LogoZeit trägt sie als `d` am Stand des Bausteins. Einen
   * dritten Wert kennt die Simulation des Plans nicht, mit einer gezogenen Zeit ist ein Ablauf also nicht sicher.
   */
  function zufallGezogen(anlage, z) {
    return anlage.inneres.some((c) => {
      const p = z.inneres[c.id].zustand.p;
      return c.zeit === true && Array.isArray(p) && p.some((x) => x.d !== undefined);
    });
  }

  /**
   * Die Maschine für ElektroZeitablauf (Schnittstelle dort beschrieben) über einer Anlage mit allen Betriebsmitteln der
   * Anforderung. Zustand { z (PlanSim), fristen (je ausstehendem Zeitrelais k: { frist, verzoegerung }), puls (die Pegel
   * nach einem anstehenden Impuls oder null), uhrBis (die zuletzt abgearbeitete Kalenderzeit), versatz (Kalenderzeit
   * minus Laufzeit), ksBei (der Zeitpunkt, an dem in einem Schritt ein Kurzschluss auftrat, sonst null: `z.ks` kennt
   * nur den letzten Schritt), herkunft ({ fremd, rennen }: wie die fremden Schalter stehen und wie der letzte Wettlauf
   * ausging, als Satzteile) }. Fremde Schalter, Not-Halt und Sensoren nennt kein Ablauf; er gilt in jeder ihrer Stellungen, wie
   * `immer` in jeder gilt. `leser` wie leserDerSlots, `zaehle` wird je Schritt der Simulation gerufen.
   */
  function ablaufMaschine(daten, anlage, leser, zaehle) {
    const zeitInnen = hatInnereZeit(anlage);
    const zufall = {
      satz: 'Das Programm zieht eine Zufallszeit; im Stromlaufplan lässt sich ein solcher Ablauf nicht nachrechnen.',
    };

    /** Der Zustand der Maschine zum Zustand z der Simulation; `ohne` ist das Relais, dessen Zeit gerade ablief. */
    function nachher(fristenDavor, z, zeit, rest, ohne) {
      if (zeitInnen && zufallGezogen(anlage, z)) throw zufall;
      const fristen = {};
      ohneFehler(PlanSim.ereignisse(anlage, z)).forEach((e) => {
        if (e.art !== 'zeit') return;
        const alt = fristenDavor[e.k];
        if (alt !== undefined && e.k !== ohne && alt.verzoegerung === e.verzoegerung) fristen[e.k] = alt;
        else if (e.zeit === null) throw { satz: 'Für ' + e.kennzeichen + ' nennen weder Plan noch Aufgabe eine Zeit.' };
        else fristen[e.k] = { frist: zeit + Math.round(e.zeit * 1000), verzoegerung: e.verzoegerung };
      });
      const ksBei = z.ks === 1 || rest.ksBei === zeit ? zeit : null;
      return { z: z, fristen: fristen, puls: rest.puls, uhrBis: rest.uhrBis, versatz: rest.versatz, ksBei: ksBei, herkunft: rest.herkunft };
    }

    /** Die Zustände nach dem Ergebnis eines Schritts; [] heißt, die Schaltung schwingt. */
    function zustaende(r, fristen, zeit, rest, ohne) {
      if (r.zuGross) throw { satz: SCHRITT_ZU_GROSS };
      if (r.schwingen !== null) return [];
      return r.endstaende.map((e) => {
        const rennen = istOffen(r) ? entscheidungenVon(r, e).filter((x) => x !== null) : [];
        const herkunft = rennen.length > 0 ? { fremd: rest.herkunft.fremd, rennen: rennen } : rest.herkunft;
        return nachher(fristen, e.zustand, zeit, Object.assign({}, rest, { herkunft: herkunft }), ohne);
      });
    }

    function schritt(s, ereignis, zeit, rest, ohne) {
      zaehle();
      const r = ohneFehler(PlanSim.schrittAlle(anlage, s.z, Object.assign({ zeitpunkt: zeit }, ereignis)));
      return zustaende(r, s.fristen, zeit, rest, ohne);
    }

    /** Ein leeres Teilergebnis heißt, ein Zweig schwingt: Dann schwingt das Ganze, sonst ginge er unter. */
    const alle = (liste, tue) => {
      const teile = liste.map(tue);
      return teile.some((x) => x.length === 0) ? [] : [].concat(...teile);
    };
    const impulsEnde = (s, zeit) => (s.puls ? schritt(s, { art: 'uhr', werte: s.puls }, zeit, Object.assign({}, s, { puls: null })) : [s]);
    const bmVon = (name) => anlage.betriebsmittel[bmIndexDerAufgabe(anlage, name)];
    const kippe = (s, bm, zeit) => schritt(s, { art: 'eingang', liste: bm.liste, i: bm.platz }, zeit, s);

    /** Gleichzeitig Betätigtes wird in jeder Reihenfolge verfolgt; die Reihenfolge der Namen entscheidet nichts. */
    function stelleAlle(s, bms, wert, zeit) {
      let stufe = [{ s: s, offen: bms.filter((bm) => s.z[bm.liste][bm.platz] !== wert) }];
      const fertig = [];
      let schwingt = false;
      while (stufe.length > 0 && !schwingt) {
        const weiter = new Map();
        stufe.forEach((x) => {
          if (x.offen.length === 0) fertig.push(x.s);
          x.offen.forEach((bm) => {
            const offen = x.offen.filter((y) => y !== bm);
            const folge = kippe(x.s, bm, zeit);
            if (folge.length === 0) schwingt = true;
            folge.forEach((n) => {
              weiter.set(schluessel(n) + '|' + offen.map((y) => y.kennzeichen).join(), { s: n, offen: offen });
            });
          });
        });
        stufe = Array.from(weiter.values());
        if (stufe.length > ZWEIGE_BEIM_BETAETIGEN) throw { satz: 'Beim gleichzeitigen Betätigen gibt es mehr als 1000 mögliche Verläufe.' };
      }
      return schwingt ? [] : fertig;
    }

    /** Die Kalenderzeit uhr wird gestellt; genau auf einem Schaltpunkt gibt es dessen Impuls, übersprungene gibt es nicht. */
    function uhrPegel(uhr) {
      const werte = ohneFehler(PlanSim.uhren(anlage, uhr));
      const n = ohneFehler(PlanSim.naechsterSchaltpunkt(anlage, uhr - 1));
      return n !== null && n.bei === uhr && hatImpuls(n.impuls) ? { jetzt: mitImpuls(werte, n.impuls), danach: werte } : { jetzt: werte, danach: null };
    }

    function schluessel(s) {
      const innen = ohneFehler(PlanSim.ereignisse(anlage, s.z)).filter((e) => e.art === 'innen').map((e) => e.c + '.' + e.b + ':' + e.frist);
      const relais = Object.keys(s.fristen).map((k) => k + ':' + s.fristen[k].frist);
      return [ohneFehler(PlanSim.zustandsSchluessel(anlage, s.z)), s.ksBei, innen.join(), relais.join(), s.versatz, s.uhrBis,
        s.puls ? ohneFehler(PlanSim.uhrSchluessel(anlage, s.puls)) : ''].join('|');
    }

    return {
      einschalten(betaetigt, uhr) {
        const bet = anlage.bet.map(() => 0);
        const spaeter = [];
        Array.from(new Set(betaetigt)).map(bmVon).forEach((bm) => {
          if (bm.liste === 'bet') bet[bm.platz] = 1;
          else spaeter.push(bm);
        });
        const pegel = zeitInnen && uhr !== null ? uhrPegel(uhr) : { jetzt: {}, danach: null };
        const rest = { puls: pegel.danach, uhrBis: uhr, versatz: uhr };
        const fremde = quellenDerAnlage(daten, anlage).filter((q) => q.fremd && q.ort === 'bet' && SCHALTEND.indexOf(q.art) >= 0);
        let liste = [];
        for (let k = 0; k < Math.pow(2, fremde.length); k++) {
          const start = { bet: bet.slice(), umwelt: { zeit: 0, keim: 1, uhr: pegel.jetzt } };
          const stellungen = fremde.map((q, j) => {
            const an = Math.floor(k / Math.pow(2, j)) % 2 === 1;
            if (an) start.bet[q.bm.platz] = 1;
            const wort = startZustandWort(q);
            return q.name + ' ist ' + (an ? wort : wort === 'eingeschaltet' ? 'ausgeschaltet' : 'nicht ' + wort);
          });
          zaehle();
          const r = ohneFehler(PlanSim.einschaltenAlle(anlage, start));
          const n = zustaende(r, {}, 0, Object.assign({}, rest, { herkunft: { fremd: stellungen, rennen: [] } }));
          if (n.length === 0) return [];
          liste = liste.concat(n);
        }
        return spaeter.length > 0 ? alle(liste, (s) => stelleAlle(s, spaeter, 1, 0)) : liste;
      },
      stelle: (s, namen, wert, zeit) => alle(impulsEnde(s, zeit), (x) => stelleAlle(x, Array.from(new Set(namen)).map(bmVon), wert, zeit)),
      stelleUhr(s, uhr, zeit) {
        return alle(impulsEnde(s, zeit), (x) => {
          const rest = { puls: null, uhrBis: uhr, versatz: uhr - zeit, ksBei: x.ksBei, herkunft: x.herkunft };
          if (!zeitInnen) return [Object.assign({}, x, rest)];
          const pegel = uhrPegel(uhr);
          return schritt(x, { art: 'uhr', werte: pegel.jetzt }, zeit, Object.assign(rest, { puls: pegel.danach }));
        });
      },
      naechste(s, zeit) {
        const faellig = Object.keys(s.fristen).map((k) => ({ frist: s.fristen[k].frist, ereignis: { art: 'zeit', k: Number(k) } }));
        ohneFehler(PlanSim.ereignisse(anlage, s.z)).forEach((e) => {
          if (e.art === 'innen') faellig.push({ frist: e.frist, ereignis: { art: 'innen', c: e.c, b: e.b } });
        });
        if (zeitInnen && s.uhrBis !== null) {
          const n = ohneFehler(PlanSim.naechsterSchaltpunkt(anlage, s.uhrBis));
          if (n !== null) faellig.push({ frist: n.bei - s.versatz, ereignis: { art: 'uhr', punkt: n } });
        }
        if (s.puls) faellig.push({ frist: zeit, ereignis: { art: 'pulsende' } });
        if (faellig.length === 0) return null;
        const frist = Math.min.apply(null, faellig.map((f) => f.frist));
        return { frist: frist, ereignisse: faellig.filter((f) => f.frist === frist).map((f) => f.ereignis) };
      },
      fuehreAus(s, e, zeit) {
        if (e.art === 'pulsende') return impulsEnde(s, zeit);
        if (e.art === 'uhr') {
          const impuls = hatImpuls(e.punkt.impuls);
          const werte = impuls ? mitImpuls(e.punkt.werte, e.punkt.impuls) : e.punkt.werte;
          const rest = Object.assign({}, s, { puls: impuls ? e.punkt.werte : null, uhrBis: e.punkt.bei });
          return schritt(s, { art: 'uhr', werte: werte }, zeit, rest);
        }
        return schritt(s, e, zeit, s, e.art === 'zeit' ? e.k : undefined);
      },
      wert(s, ausdruck, zeit) {
        const a = ohneFehler(PlanSim.auswerten(anlage, stellungVon(anlage, s.z)));
        // Ein Kurzschluss zählt für den Zeitpunkt, an dem er auftrat; danach nur, wenn er andauert.
        const z = Object.assign({}, s.z, { ks: s.ksBei === zeit || a.ungeschuetzt ? 1 : 0 });
        const vektor = leser.map((l) => l(z, a));
        return ElektroAusdruck.werte(parseAusdruck(ausdruck, daten.raum).baum, { aus: vektor }, { aus: vektor });
      },
      zusatz: (s) => s.herkunft.fremd.concat(s.herkunft.rennen).join(', ') || null,
      schluessel: schluessel,
    };
  }

  /** Die Optionen für ElektroZeitablauf: der Anteil einer Anforderung an EREIGNISSE_JE_BERICHT. */
  function ablaufOptionen(daten) {
    const anzahl = daten.zeilen.filter((z) => z.art === 'zeitablauf').length;
    return { ereignisse: Math.floor(EREIGNISSE_JE_BERICHT / Math.max(1, anzahl)) };
  }

  // ------------------------------------------------------------------
  // Prüfung der Aufgabe: Bemerkt eine Anforderung eine andere Zeit?
  // ------------------------------------------------------------------
  /** So viele Schritte der Simulation darf die Prüfung der Zeiten insgesamt rechnen; so bleibt ihre Dauer begrenzt. */
  const PRUEF_SCHRITTE = 40000;
  const ANDERE_ZEIT = 'Keine Anforderung bemerkt eine andere Zeit bei';

  /**
   * Alle Zeiten der Musterlösung mit ihren Änderungen, wie ElektroZeitablauf.unbemerktSatz sie liest: je { meldung, wo,
   * kennung, varianten: [{ plan: geänderte Musterlösung, name }] }.
   */
  function zeitAenderungen(anlage, muster) {
    const liste = [];
    const mit = (id, aendere) => Object.assign({}, muster, {
      bauteile: muster.bauteile.map((b) => (b.id === id ? aendere(b) : b)),
    });
    anlage.betriebsmittel.forEach((bm) => {
      if (bm.abwesend || ortDerArt(bm.art) !== 'zeit') return;
      const zeit = relaisZeit(anlage, bm);
      if (zeit === null) return;
      // Im Raster 10 ms, wie die Zeiten der Bausteine.
      // Bei sehr kurzen Zeiten rundet der Faktor auf dieselbe Zeit zurück; dann ist es ein Schritt des Rasters.
      const zeiten = [1.2, 0.8].map((f) => {
        const x = Math.round(zeit * f * 100) / 100;
        return x !== zeit ? x : Math.round(zeit * 100 + Math.sign(f - 1)) / 100;
      }).filter((x) => x > 0 && x !== zeit);
      liste.push({ meldung: ANDERE_ZEIT, kennung: bm.name, wo: 'Zeit',
        varianten: zeiten.map((x) => ({ plan: mit(bm.haupt[0], (b) => Object.assign({}, b, { zeit: x })), name: null })) });
    });
    muster.bauteile.forEach((teil) => {
      PlanSim.zeitAenderungenInneres(teil).forEach((x) => liste.push({
        meldung: x.meldung, wo: x.wo, kennung: x.id + ' in ' + PlanBibliothek.kennzeichenSchluessel(teil.bmk),
        varianten: x.varianten.map((v) => ({ plan: mit(teil.id, (b) => Object.assign({}, b, { inneres: v.inneres })), name: v.name })),
      }));
    });
    return liste;
  }

  /**
   * Die Sätze zu Zeiten der Musterlösung, die keine Anforderung bemerkt: Sie ändert jede und prüft, ob eine Anforderung
   * `zeitablauf`, die Punkte bringt oder voraussetzt, dann nicht mehr erfüllt ist; `immer` kennt keine Dauer. Nur für
   * Aufgaben mit Zeitbausteinen oder `zeitablauf`. Setzt eine Musterlösung mit voller Punktzahl voraus.
   */
  function zeitmutationen(aufgabe) {
    const g = liesAufgabe(aufgabe);
    const muster = istObjekt(aufgabe) ? aufgabe.musterloesung : null;
    if (g.fehler.length > 0 || !istObjekt(muster)) return [];
    const daten = g.daten;
    if (!daten.zeitbausteine && !daten.zeilen.some((z) => z.art === 'zeitablauf')) return [];
    const anlage = PlanSim.uebersetze(aufgabe, muster);
    if (anlage.fehler.length > 0) return [];
    const voraus = daten.zeilen.map((z) => z.voraus);
    const zaehlt = new Set();
    daten.zeilen.forEach((z, k) => { if (z.punkte > 0) [k].concat(huelle(k, voraus)).forEach((x) => zaehlt.add(x)); });
    const relevant = daten.zeilen.filter((z, k) => z.art === 'zeitablauf' && zaehlt.has(k));

    let rest = PRUEF_SCHRITTE;
    const zaehle = () => {
      if (--rest < 0) throw { satz: 'Grenze der Prüfung' };
    };
    /** Ob alle Abläufe mit dem geänderten Plan erfüllt bleiben; ein ungültiger Plan (eine Zeit außer Bereich) zählt nicht. */
    const unbemerkt = (variante) => {
      const geaendert = PlanSim.uebersetze(aufgabe, variante.plan);
      if (geaendert.fehler.length > 0) return false;
      const leser = leserDerSlots(daten, geaendert);
      const optionen = ablaufOptionen(daten);
      const k = relevant.findIndex((z) => !zeitablaufKern()
        .pruefe(z.ablauf, ablaufMaschine(daten, geaendert, leser, zaehle), optionen).erfuellt);
      // Die Anforderung, die eine Änderung bemerkt, bemerkt oft auch die nächste: Sie kommt zuerst, das spart Läufe.
      if (k > 0) relevant.unshift(relevant.splice(k, 1)[0]);
      return k < 0;
    };
    const saetze = [];
    for (const x of zeitAenderungen(anlage, muster)) {
      const satz = zeitablaufKern().unbemerktSatz(x, x.kennung, unbemerkt);
      if (rest < 0) {
        return saetze.concat('Die Zeiten ließen sich nicht vollständig prüfen (ab ' + x.kennung + '): Die Abläufe haben zu viele Ereignisse.');
      }
      if (satz !== null) saetze.push(satz);
    }
    return saetze;
  }

  // ------------------------------------------------------------------
  // Formregeln
  // ------------------------------------------------------------------
  const FORMREGELN = ['kennzeichen', 'anschluesse', 'strompfade', 'absicherung', 'motorschutz', 'zeitrelais', 'geraeteart', 'zuordnung'];
  const REGELNAMEN = {
    kennzeichen: 'Betriebsmittelkennzeichen',
    anschluesse: 'Anschlussbezeichnungen',
    strompfade: 'Strompfadnummern',
    absicherung: 'Absicherung',
    motorschutz: 'Motorschutz',
    zeitrelais: 'Zeitrelais',
    geraeteart: 'Geforderte Geräte',
    zuordnung: 'Zuordnungsliste',
  };
  /**
   * Regeln, die nur für die Musterlösung einer Aufgabe gelten, die sie bewertet: Ob ein Motor einen Überlastschutz, ob ein
   * Betriebsmittel genau das geforderte Gerät und ob eine Zuordnungsliste geführt sein muss, legt erst die Aufgabe fest. Die
   * übrigen gelten für jeden Plan.
   */
  const REGELN_DER_AUFGABE = ['motorschutz', 'geraeteart', 'zuordnung'];
  /** Die Stufe der Beschriftung, auf der der Editor eine Regel selbst erfüllt: Punkte dafür wären geschenkt. */
  const STUFE_DER_REGEL = { kennzeichen: 'kennzeichen', anschluesse: 'anschluesse', strompfade: 'strompfade' };
  /** Wie weit eine Strompfadnummer seitlich vom Zweig stehen darf und noch zu ihm gehört (Pixel). */
  const MARKEN_SPIELRAUM = 10;
  const GRUND_NICHTS_ZU_BEURTEILEN = 'Im Plan gibt es nichts, was diese Regel beurteilen könnte.';

  function istFormregel(regel) {
    return FORMREGELN.indexOf(regel) >= 0;
  }

  function nachKennung(a, b) {
    return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
  }

  function grossAnfang(text) {
    return text.charAt(0).toUpperCase() + text.slice(1);
  }

  function verstoss(bauteile, text) {
    return { bauteile: bauteile, text: text };
  }

  /** Was die Formregeln von der Aufgabe lesen: Stufen, Zeiten und je Schutzorgan die zulässigen Arten, die geforderte zuerst; nie die Musterlösung. */
  function formUmfeld(aufgabe) {
    const zeiten = new Map();
    const schutzorgane = new Map();
    const roh = Array.isArray(aufgabe.betriebsmittel) ? aufgabe.betriebsmittel : [];
    roh.filter(istObjekt).forEach((b) => {
      const name = PlanBibliothek.kennzeichenSchluessel(b.kennzeichen);
      if (typeof b.zeit === 'number') zeiten.set(name, b.zeit);
      if (name !== '' && !schutzorgane.has(name) && PlanBibliothek.schutzfunktionen(b.art).length > 0) {
        schutzorgane.set(name, PlanSim.zulaessigeArten(b));
      }
    });
    return { stufen: PlanBibliothek.beschriftungsstufen(aufgabe.beschriftung), zeiten: zeiten, schutzorgane: schutzorgane };
  }

  function wirdBeurteilt(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    return e !== null && e.rolle !== 'quelle' && e.rolle !== 'text';
  }

  /**
   * Was die Regeln von einem Plan lesen: die Symbole außer Schienen und Text nach Kennung, je Kennzeichen das erste
   * Hauptsymbol, die Anlage (Netze) und die Fehler des Plans. Die Anlage ist ohne Aufgabe übersetzt: Die Regeln gelten
   * für jeden Plan gleich.
   */
  function formKontext(umfeld, schaltung) {
    const gelesen = PlanSim.lies(schaltung);
    const anlage = PlanSim.uebersetze(null, schaltung);
    const symbole = gelesen.bauteile.filter(wirdBeurteilt).sort(nachKennung);
    const haupt = new Map();
    symbole.forEach((b) => {
      const name = PlanBibliothek.kennzeichenSchluessel(b.bmk);
      if (PlanBibliothek.eintrag(b.typ).antrieb !== null && name !== '' && !haupt.has(name)) haupt.set(name, b);
    });
    return { umfeld: umfeld, schaltung: schaltung, gelesen: gelesen, anlage: anlage, symbole: symbole, haupt: haupt, fehler: anlage.fehler };
  }

  function symbolName(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    const name = PlanBibliothek.kennzeichenSchluessel(b.bmk);
    return name === '' ? e.name + ' ohne Kennzeichen' : name + ', ' + e.name;
  }

  /** Das Ergebnis einer Regel: die Verstöße und wie viele Einheiten sie beurteilt hat. */
  function ergebnisDerRegel(verstoesse, beurteilt) {
    return { verstoesse: verstoesse, beurteilt: beurteilt };
  }

  // --- kennzeichen ---
  /** Ein Zusatz, der gleich benannte Symbole unterscheidet: der Strompfad von links, in dem das Bauteil steht (leer, wenn es in keinem steht). */
  function ortVon(b, k) {
    if (k.zweigeDesPlans === undefined) k.zweigeDesPlans = PlanSim.zweige(k.schaltung);
    const i = k.zweigeDesPlans.findIndex((z) => z.bauteile.indexOf(b.id) >= 0);
    return i < 0 ? '' : ' (' + (i + 1) + '. Strompfad von links)';
  }

  /** `ort` ist der Zusatz von ortVon, wenn ein anderes Symbol denselben Satz bekäme. */
  function kennzeichenProblem(b, k, ort) {
    const e = PlanBibliothek.eintrag(b.typ);
    const name = PlanBibliothek.kennzeichenSchluessel(b.bmk);
    if (name === '') return e.name + ' ohne Kennzeichen' + ort + ': Jedes Bauteil braucht ein Betriebsmittelkennzeichen.';
    const wer = symbolName(b) + ort;
    const teile = PlanBibliothek.zerlegeKennzeichen(b.bmk);
    if (teile === null) {
      return wer + ': Ein Kennzeichen besteht aus einem Kennbuchstaben und einer Zählnummer (zum Beispiel K7).';
    }
    const haupt = e.antrieb !== null ? b : k.haupt.get(name);
    if (haupt === undefined) {
      return wer + ': Im Plan gibt es kein Betriebsmittel ' + name + ', zu dem dieser Kontakt gehört. ' +
        'Ein Kontakt trägt das Kennzeichen seiner Spule oder seines Schaltgeräts.';
    }
    const h = PlanBibliothek.eintrag(haupt.typ);
    if (Array.isArray(h.buchstaben) && h.buchstaben.length > 0 && h.buchstaben.indexOf(teile.buchstabe) < 0) {
      return wer + ': ' + grossAnfang(PlanSim.artName(h.antrieb)) + ' trägt den Kennbuchstaben ' + h.buchstaben.join(' oder ') + '.';
    }
    return null;
  }

  function kennzeichenRegel(k) {
    const verstoesse = [];
    const texte = k.symbole.map((b) => kennzeichenProblem(b, k, ''));
    k.symbole.forEach((b, i) => {
      if (texte[i] === null) return;
      // Zwei Symbole mit demselben Satz (zwei Schließer mit falschem Kennzeichen) sagt der Bericht nur unterscheidbar.
      const doppelt = texte.filter((t) => t === texte[i]).length > 1;
      verstoesse.push(verstoss([b.id], doppelt ? kennzeichenProblem(b, k, ortVon(b, k)) : texte[i]));
    });
    return ergebnisDerRegel(verstoesse, k.symbole.length);
  }

  // --- anschluesse ---
  function bezeichnungAn(b, schluessel) {
    const a = b.anschluesse;
    return a && typeof a[schluessel] === 'string' ? a[schluessel].trim() : '';
  }

  function paarAn(b, pol) {
    const o = bezeichnungAn(b, pol.o);
    const u = bezeichnungAn(b, pol.u);
    return o !== '' && u !== '' ? o + '-' + u : '';
  }

  function gleichePaare(a, b) {
    return (a[0] === b[0] && a[1] === b[1]) || (a[0] === b[1] && a[1] === b[0]);
  }

  /** Die Art des Betriebsmittels eines Symbols: sein eigener Antrieb, sonst der seines Hauptsymbols; null ohne beides. */
  function antriebDesSymbols(b, k) {
    const e = PlanBibliothek.eintrag(b.typ);
    if (e.antrieb !== null) return e.antrieb;
    const haupt = k.haupt.get(PlanBibliothek.kennzeichenSchluessel(b.bmk));
    return haupt === undefined ? null : PlanBibliothek.eintrag(haupt.typ).antrieb;
  }

  /** Ob die Bezeichnung für irgendeine Art von Betriebsmittel stimmen würde, deren Regel von der allgemeinen abweicht. */
  function stimmtFuerEineArt(b, paar) {
    const regel = PlanBibliothek.ANSCHLUSSREGELN[PlanBibliothek.eintrag(b.typ).anschlussregel];
    const arten = Object.keys(regel.besonders || {}).concat(regel.ohneOrdnungsziffer || []);
    return arten.some((art) => PlanBibliothek.paarRichtig(b.typ, paar, { antrieb: art }));
  }

  function hilfsKontaktText(b, e, paar, antrieb) {
    const regel = PlanBibliothek.ANSCHLUSSREGELN[e.anschlussregel];
    const kennzeichen = PlanBibliothek.kennzeichenSchluessel(b.bmk);
    // Ohne Hauptsymbol kennt die Regel die Art des Betriebsmittels nicht: Sie kann nicht sagen, welche Bezeichnung stimmt.
    if (antrieb === null && kennzeichen !== '' && stimmtFuerEineArt(b, paar)) {
      return paar + ' hängt von der Art des Betriebsmittels ab, und im Plan steht kein Hauptsymbol mit dem Kennzeichen ' +
        kennzeichen + ' (zum Beispiel die Spule, der Taster oder das Motorschutzrelais). Zeichne es, dann lässt sich die Bezeichnung beurteilen.';
    }
    const art = e.ruhe === 'oe' ? 'Öffner' : 'Schließer';
    const anderes = e.ruhe === 'oe' ? 's' : 'oe';
    const teile = paar.split('-');
    const endziffern = [teile[0].slice(-1), teile[1].slice(-1)];
    const eigene = hatEigenes(regel.besonders, antrieb) ? regel.besonders[antrieb][e.ruhe] : regel.funktion[e.ruhe];
    if (!hatEigenes(regel.besonders, antrieb) && gleichePaare(endziffern, regel.funktion[anderes])) {
      return paar + ' bezeichnet einen ' + (e.ruhe === 'oe' ? 'Schließer' : 'Öffner') + '; ein ' + art + ' endet auf ' +
        eigene.join('-') + '.';
    }
    const hinweis = hatEigenes(regel.besonders, antrieb)
      ? ' Ein ' + art + ' dieses Betriebsmittels trägt ' + eigene.join('-') + '.'
      : ' Ein ' + art + ' endet auf ' + eigene.join('-') + ' und trägt davor eine Ordnungsziffer (zum Beispiel ' +
        eigene.map((z) => '1' + z).join('-') + ' oder ' + eigene.map((z) => '2' + z).join('-') + ').';
    return paar + ' passt nicht zu einem ' + art + '.' + hinweis;
  }

  function falscheBezeichnung(b, e, paar, pol, antrieb) {
    const name = symbolName(b);
    if (e.anschlussregel === 'spule') return name + ': ' + paar + ' passt nicht zu den Anschlüssen einer Spule.';
    if (e.anschlussregel === 'haupt') return name + ': ' + paar + ' passt nicht zu Pol ' + pol.pol + ' eines Schaltgeräts.';
    return name + ': ' + hilfsKontaktText(b, e, paar, antrieb);
  }

  /** Das erste Problem der Bezeichnungen eines Symbols (fehlend oder falsch) als Satz, sonst null. */
  function bezeichnungsProblem(b, e, k) {
    const antrieb = antriebDesSymbols(b, k);
    const pole = PlanBibliothek.polPaare(b.typ);
    for (let i = 0; i < pole.length; i++) {
      const paar = paarAn(b, pole[i]);
      if (paar === '') {
        return symbolName(b) + ': Es fehlt eine Anschlussbezeichnung' + (pole.length > 1 ? ' an Pol ' + pole[i].pol : '') + '.';
      }
      if (!PlanBibliothek.paarRichtig(b.typ, paar, { pol: pole[i].pol, antrieb: antrieb })) {
        return falscheBezeichnung(b, e, paar, pole[i], antrieb);
      }
    }
    return null;
  }

  /** Was die Ordnungsziffer eines richtig bezeichneten Hilfskontakts im Betriebsmittel einmalig machen muss. */
  function ordnungsSchluessel(e, paar, antrieb) {
    const regel = PlanBibliothek.ANSCHLUSSREGELN[e.anschlussregel];
    if (hatEigenes(regel.besonders, antrieb)) return 'p' + paar.split('-').sort().join('-');
    const m = /^([1-9])[0-9]/.exec(paar);
    return m ? m[1] : 'ohne';
  }

  /** Die Bezeichnung desselben Kontakts mit der nächsten Ordnungsziffer (aus 13-14 wird 23-24), als Beispiel für den Satz. */
  function ordnungsBeispiel(paar) {
    const teile = paar.split('-');
    const weiter = (t) => (/^[1-9]/.test(t) ? String(Number(t.charAt(0)) % 9 + 1) + t.slice(1) : t);
    return weiter(teile[0]) + '-' + weiter(teile[1]);
  }

  function doppelterOrdnungsText(b, ordnung, paar) {
    const name = PlanBibliothek.kennzeichenSchluessel(b.bmk);
    if (ordnung === 'ohne') return symbolName(b) + ': An ' + name + ' darf nur ein Kontakt ohne Ordnungsziffer bezeichnet sein; jeder weitere braucht eine eigene, zum Beispiel 13-14, 23-24.';
    if (ordnung.charAt(0) === 'p') return symbolName(b) + ': ' + paar + ' trägt an ' + name + ' schon ein anderer Kontakt.';
    return symbolName(b) + ': Die Ordnungsziffer ' + ordnung + ' trägt an ' + name + ' schon ein anderer Kontakt. Jeder Kontakt von ' +
      name + ' braucht eine eigene (zum Beispiel ' + ordnungsBeispiel(paar) + ').';
  }

  function istHilfskontakt(e) {
    return e.anschlussregel === 'hilfs' || e.anschlussregel === 'hilfs_verzoegert';
  }

  function hatAnschlussregel(e) {
    return e.anschlussregel !== null && e.anschlussregel !== 'fest';
  }

  function anschluesseRegel(k) {
    const verstoesse = [];
    const vergeben = new Map();
    let beurteilt = 0;
    k.symbole.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!hatAnschlussregel(e)) return;
      beurteilt++;
      const text = bezeichnungsProblem(b, e, k);
      if (text !== null) {
        verstoesse.push(verstoss([b.id], text));
        return;
      }
      const name = PlanBibliothek.kennzeichenSchluessel(b.bmk);
      if (!istHilfskontakt(e) || name === '') return;
      const paar = paarAn(b, PlanBibliothek.polPaare(b.typ)[0]);
      const ordnung = ordnungsSchluessel(e, paar, antriebDesSymbols(b, k));
      if (!vergeben.has(name)) vergeben.set(name, new Set());
      if (vergeben.get(name).has(ordnung)) verstoesse.push(verstoss([b.id], doppelterOrdnungsText(b, ordnung, paar)));
      vergeben.get(name).add(ordnung);
    });
    return ergebnisDerRegel(verstoesse, beurteilt);
  }

  // --- strompfade ---
  /** Die Namen der Betriebsmittel eines Zweigs für einen Satz, höchstens drei. */
  function zweigName(zweig, k) {
    const nachId = new Map();
    k.symbole.forEach((b) => nachId.set(b.id, b));
    const namen = [];
    zweig.bauteile.forEach((id) => {
      const b = nachId.get(id);
      if (b === undefined) return;
      const name = PlanBibliothek.kennzeichenSchluessel(b.bmk);
      const zeigen = name === '' ? PlanBibliothek.eintrag(b.typ).name : name;
      if (namen.indexOf(zeigen) < 0) namen.push(zeigen);
    });
    return 'Der Zweig mit ' + namen.slice(0, 3).join(', ') + (namen.length > 3 ? ' u. a.' : '');
  }

  function abstandZumZweig(zweig, x) {
    if (x < zweig.x1) return zweig.x1 - x;
    return x > zweig.x2 ? x - zweig.x2 : 0;
  }

  /** Der Index des Zweigs, zu dem eine Nummer an der Stelle x gehört (der nächste innerhalb des Spielraums), sonst -1. */
  function zweigDerMarke(zweige, x) {
    let beste = -1;
    let abstand = MARKEN_SPIELRAUM + 1;
    zweige.forEach((z, i) => {
      const d = abstandZumZweig(z, x);
      if (d < abstand) {
        beste = i;
        abstand = d;
      }
    });
    return beste;
  }

  function sortiereMarken(strompfade) {
    return strompfade
      .filter((m) => typeof m.x === 'number' && typeof m.nr === 'string')
      .map((m) => ({ x: m.x, nr: m.nr.trim() }))
      .sort((a, b) => a.x - b.x || (a.nr < b.nr ? -1 : a.nr > b.nr ? 1 : 0));
  }

  function zahlDerNummer(nr) {
    return /^[0-9]+$/.test(nr) ? parseInt(nr, 10) : null;
  }

  /** Die Verstöße je Zweig: ohne Nummer, mit mehreren, die Nummer keine Zahl oder nicht größer als die links davon. */
  function zweigProbleme(zweige, marken, k) {
    const verstoesse = [];
    let links = null;
    zweige.forEach((z, i) => {
      const hier = marken[i];
      const name = zweigName(z, k);
      if (hier.length === 0) {
        verstoesse.push(verstoss(z.bauteile, name + ' hat keine Strompfadnummer.'));
        return;
      }
      if (hier.length > 1) {
        verstoesse.push(verstoss(z.bauteile, name + ' hat mehr als eine Strompfadnummer (' + hier.map((m) => m.nr).join(', ') + ').'));
      }
      const zahl = zahlDerNummer(hier[0].nr);
      if (zahl === null) {
        verstoesse.push(verstoss(z.bauteile, name + ': Die Strompfadnummer „' + hier[0].nr + '“ ist keine Zahl.'));
      } else if (links !== null && zahl <= links) {
        verstoesse.push(verstoss(z.bauteile, name + ': Die Nummer ' + zahl + ' ist nicht größer als die Nummer ' + links + ' des Zweigs links davon.'));
      }
      if (zahl !== null) links = zahl;
    });
    return verstoesse;
  }

  function strompfadeRegel(k) {
    const zweige = PlanSim.zweige(k.schaltung);
    // Auf der Stufe „automatisch“ vergibt der Editor die Nummern und speichert keine: Es gibt nichts zu beurteilen.
    if (k.umfeld.stufen.strompfade === 'automatisch') return ergebnisDerRegel([], zweige.length);
    const marken = zweige.map(() => []);
    const verstoesse = [];
    sortiereMarken(k.gelesen.strompfade).forEach((m) => {
      const i = zweigDerMarke(zweige, m.x);
      if (i >= 0) marken[i].push(m);
      else verstoesse.push(verstoss([], 'Die Strompfadnummer „' + m.nr + '“ steht über keinem Zweig.'));
    });
    return ergebnisDerRegel(zweigProbleme(zweige, marken, k).concat(verstoesse), zweige.length);
  }

  // --- absicherung ---
  /**
   * Wurzeln der Netze, die verbunden sind, wenn alles geschlossen ist (Kontakte, Schutzorgane, Ausgänge der Bauteile mit
   * Innenleben), was `trennt(e, b, k)` nicht nennt: e ist die Zeile der Bibliothek zu dem Bauteil b der Anlage, k der Ausgang
   * bei einem mit Innenleben.
   */
  function verbundeneNetze(anlage, trennt) {
    const eltern = [];
    for (let n = 0; n < anlage.netze.anzahl; n++) eltern.push(n);
    const finde = (x) => {
      let r = x;
      while (eltern[r] !== r) r = eltern[r];
      return r;
    };
    const vereine = (a, b) => {
      eltern[finde(a)] = finde(b);
    };
    anlage.bauteile.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if ((e.rolle === 'kontakt' || e.rolle === 'schutz') && !trennt(e, b)) {
        PlanBibliothek.polPaare(b.typ).forEach((p) => {
          if (b.netze[p.o] !== undefined && b.netze[p.u] !== undefined) vereine(b.netze[p.o], b.netze[p.u]);
        });
      }
      if (e.inneres !== null) {
        e.ausgaenge.forEach((paar, i) => {
          if (trennt(e, b, i)) return;
          const von = paar[0];
          const nach = paar[1];
          const a = b.netze[von];
          const z = b.netze[nach];
          if (a !== undefined && z !== undefined) vereine(a, z);
        });
      }
    });
    return finde;
  }

  /** Je Wurzel die Außenleiter, die in ihrem Verbund an einer Schiene liegen. */
  function phasenJeVerbund(anlage, finde) {
    const phasen = new Map();
    for (let n = 0; n < anlage.netze.anzahl; n++) {
      anlage.netze.leiter[n].forEach((leiter) => {
        if (PlanSim.PHASEN.indexOf(leiter) < 0) return;
        const w = finde(n);
        if (!phasen.has(w)) phasen.set(w, new Set());
        phasen.get(w).add(leiter);
      });
    }
    return phasen;
  }

  function istVerbraucher(b) {
    const rolle = PlanBibliothek.eintrag(b.typ).rolle;
    return rolle === 'spule' || rolle === 'verbraucher' || rolle === 'inneres';
  }

  /**
   * Die Netze, an denen der Verbraucher b der Anlage Strom aufnimmt. Bei einem Bauteil mit Innenleben sind es nur die der
   * Versorgung: Seine Eingänge fragen Spannung ab, seine Ausgänge sind Kontakte.
   */
  function verbraucherNetze(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    const klemmen = e.inneres === null ? Object.keys(b.netze) : [e.versorgung.leiter, e.versorgung.neutral];
    return klemmen.filter((key) => b.netze[key] !== undefined).map((key) => b.netze[key]);
  }

  /** „Zwischen L1 und L2 und M1“: die Außenleiter und das Bauteil b der Anlage, das sie ungeschützt erreichen. */
  function zwischen(leiter, b) {
    return 'Zwischen ' + aufzaehlung(Array.from(leiter).sort()) + ' und ' + (b.bmk || symbolName(b));
  }

  /** Die Arten der Schutzorgane, die einen Kurzschluss abschalten, für einen Satz. */
  function artenMitKurzschlussschutz() {
    const arten = PlanBibliothek.typen().filter((e) => e.kurzschlussschutz).map((e) => e.antrieb);
    return PlanSim.oderListe(arten.filter((art, i) => arten.indexOf(art) === i).map(artOhneArtikel));
  }

  function absicherungRegel(k) {
    const finde = verbundeneNetze(k.anlage, (e) => e.kurzschlussschutz);
    const phasen = phasenJeVerbund(k.anlage, finde);
    const verstoesse = [];
    let beurteilt = 0;
    k.anlage.bauteile.filter(istVerbraucher).forEach((b) => {
      beurteilt++;
      const erreicht = new Set();
      verbraucherNetze(b).forEach((netz) => {
        const menge = phasen.get(finde(netz));
        if (menge !== undefined) menge.forEach((p) => erreicht.add(p));
      });
      if (erreicht.size === 0) return;
      const text = symbolName(b) + ' ist nicht abgesichert: ' + zwischen(erreicht, b) + ' liegt kein Schutz gegen Kurzschluss (' + artenMitKurzschlussschutz() + ').';
      verstoesse.push(verstoss([b.id], text));
    });
    return ergebnisDerRegel(verstoesse, beurteilt);
  }

  // --- motorschutz ---
  /**
   * Die Wicklungen eines Motors als Listen ihrer herausgeführten Klemmen: beim Motor mit sechs Klemmen beide Enden (U1 und U2),
   * bei drei Klemmen das eine; das andere liegt am Sternpunkt im Motor.
   */
  function wicklungen(b) {
    const enden = new Map();
    PlanBibliothek.eintrag(b.typ).anschluesse.forEach((a) => {
      const wicklung = a.key.charAt(0);
      if (!enden.has(wicklung)) enden.set(wicklung, []);
      enden.get(wicklung).push(a.key);
    });
    return Array.from(enden.values());
  }

  /**
   * Die Außenleiter, die die Wicklungen des Motors ungeschützt speisen. Eine Wicklung ist geschützt, wenn kein Außenleiter ihre
   * Enden erreicht oder wenn an einem Ende nur ein Schutzorgan hängt: Dann fließt ihr ganzer Strom durch das Schutzorgan,
   * auch wenn das andere Ende daran vorbei an ein Schütz geht (Schutz im Wicklungsstrang).
   */
  function ungeschuetzteLeiter(b, finde, phasen, nurHinterSchutz) {
    const leiter = new Set();
    wicklungen(b).forEach((klemmen) => {
      const verbuende = klemmen.filter((key) => b.netze[key] !== undefined).map((key) => finde(b.netze[key]));
      if (verbuende.some(nurHinterSchutz)) return;
      verbuende.forEach((w) => (phasen.get(w) || []).forEach((p) => leiter.add(p)));
    });
    return leiter;
  }

  /** Ob an einem Verbund genau eine Klemme eines Verbrauchers, keine Schiene und mindestens ein Schutzorgan `schuetzt` hängt. */
  function einzelnHinterSchutz(anlage, finde, schuetzt) {
    const besetzung = new Map();
    const zaehle = (netz) => besetzung.set(finde(netz), (besetzung.get(finde(netz)) || 0) + 1);
    for (let n = 0; n < anlage.netze.anzahl; n++) anlage.netze.leiter[n].forEach(() => zaehle(n));
    anlage.bauteile.filter(istVerbraucher).forEach((b) => verbraucherNetze(b).forEach(zaehle));
    const anSchutz = new Set();
    anlage.bauteile.filter((b) => schuetzt(PlanBibliothek.eintrag(b.typ)))
      .forEach((b) => Object.keys(b.netze).forEach((key) => anSchutz.add(finde(b.netze[key]))));
    return (w) => besetzung.get(w) === 1 && anSchutz.has(w);
  }

  function motorschutzRegel(k) {
    const schuetzt = (e) => e.ueberlastschutz;
    const finde = verbundeneNetze(k.anlage, schuetzt);
    const phasen = phasenJeVerbund(k.anlage, finde);
    const nurHinterSchutz = einzelnHinterSchutz(k.anlage, finde, schuetzt);
    const motoren = k.anlage.bauteile.filter((b) => MOTOREN.indexOf(PlanBibliothek.eintrag(b.typ).antrieb) >= 0);
    const verstoesse = [];
    motoren.forEach((b) => {
      const leiter = ungeschuetzteLeiter(b, finde, phasen, nurHinterSchutz);
      if (leiter.size === 0) return;
      verstoesse.push(verstoss([b.id], symbolName(b) + ' hat keinen Motorschutz: ' + zwischen(leiter, b) +
        ' liegt kein Motorschutzrelais und kein Motorschutzschalter.'));
    });
    return ergebnisDerRegel(verstoesse, motoren.length);
  }

  // --- geraeteart ---
  /**
   * Die Schutzorgane der Aufgabe sind im Plan die geforderten Geräte. Nur bei ihnen gilt ein anderes Gerät als vorhanden und
   * braucht hier seinen Preis; jede andere falsche Art fehlt schon in den Anforderungen. Beurteilt sind die, zu deren
   * Kennzeichen der Plan ein Hauptsymbol hat. Ein fehlendes neben einem beurteilten ist auch ein Verstoß: Sonst stünde, wer es
   * weglässt, bei dieser Regel besser da als jemand, der ein entsprechendes einbaut.
   */
  function geraeteartRegel(k) {
    const verstoesse = [];
    let beurteilt = 0;
    k.umfeld.schutzorgane.forEach((arten, name) => {
      const gefordert = ' gefordert ist ' + PlanSim.oderListe(arten.map(PlanSim.artName)) + '.';
      const haupt = k.haupt.get(name);
      if (haupt === undefined) {
        verstoesse.push(verstoss([], name + ' fehlt,' + gefordert));
        return;
      }
      beurteilt++;
      const art = PlanBibliothek.eintrag(haupt.typ).antrieb;
      if (arten.indexOf(art) < 0) verstoesse.push(verstoss([haupt.id], name + ' ist ' + PlanSim.artName(art) + ',' + gefordert));
    });
    return ergebnisDerRegel(beurteilt === 0 ? [] : verstoesse, beurteilt);
  }

  // --- zeitrelais ---
  function verzoegerungsWort(art) {
    return art === 'anzug' ? 'anzugverzögert' : 'abfallverzögert';
  }

  function zeitProblem(b, e, k) {
    const name = PlanBibliothek.kennzeichenSchluessel(b.bmk);
    const haupt = k.haupt.get(name);
    const art = haupt === undefined ? null : PlanBibliothek.eintrag(haupt.typ).antrieb;
    const istRelais = art === 'zeitrelais_anzug' || art === 'zeitrelais_abfall';
    if (e.rolle === 'kontakt' && e.verzoegerung !== null && art !== 'zeitrelais_' + e.verzoegerung) {
      return symbolName(b) + ': Ein ' + verzoegerungsWort(e.verzoegerung) + 'er Kontakt gehört zu einem ' +
        verzoegerungsWort(e.verzoegerung) + 'en Zeitrelais; dieses Kennzeichen ist keines.';
    }
    if (e.rolle === 'kontakt' && e.verzoegerung === null && istRelais) {
      return symbolName(b) + ': Ein Zeitrelais hat verzögerte Kontakte; ein gewöhnlicher Kontakt passt nicht dazu.';
    }
    if (e.rolle === 'spule' && e.verzoegerung !== null && k.umfeld.zeiten.has(name) && b.zeit !== k.umfeld.zeiten.get(name)) {
      if (typeof b.zeit !== 'number') return symbolName(b) + ': Am Zeitrelais ist keine Zeit eingestellt.';
      return symbolName(b) + ': Die eingestellte Zeit passt nicht zur Aufgabe (eingestellt: ' + String(b.zeit).replace('.', ',') + ' s).';
    }
    return null;
  }

  function zeitrelaisRegel(k) {
    const verstoesse = [];
    let beurteilt = 0;
    k.symbole.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (e.rolle !== 'kontakt' && e.rolle !== 'spule') return;
      beurteilt++;
      const text = zeitProblem(b, e, k);
      if (text !== null) verstoesse.push(verstoss([b.id], text));
    });
    return ergebnisDerRegel(verstoesse, beurteilt);
  }

  // --- zuordnung ---
  /**
   * Die Schaltwege der Anlage: Knoten sind die Netze, wobei alle Netze mit einer Schiene, gleich mit welchem Leiter, ein
   * einziger sind; Kanten sind die Pole der Kontakte und Schutzorgane und die Ausgänge der Bauteile mit Innenleben. Verbraucher,
   * Versorgungs- und Eingangsklemmen verbinden nichts.
   *   pole             [{ a, z (Knoten), bauteil (aus der Anlage), ausgang (bei einem Ausgang seine Nummer, sonst null) }]
   *   amWeg(netz)      Menge der Nummern in `pole`, die auf einem Weg ohne Wiederholung vom Netz zu einer Schiene liegen
   *   dauernd(netz)    ob das Netz an einer Schiene liegt oder nur Schutzorgane dazwischen sind: Was dort hängt, schaltet
   *                    niemand, auch wenn ein Weg über einen zweiten Anschluss an das Netz zurückführt
   */
  function schaltwege(anlage) {
    const leiter = anlage.netze.leiter;
    const SCHIENE = anlage.netze.anzahl;
    const knoten = (netz) => (leiter[netz].length > 0 ? SCHIENE : netz);
    const pole = [];
    const nachbarn = [];
    for (let n = 0; n <= SCHIENE; n++) nachbarn.push([]);
    const nimm = (b, von, nach, ausgang) => {
      if (b.netze[von] === undefined || b.netze[nach] === undefined) return;
      const p = { a: knoten(b.netze[von]), z: knoten(b.netze[nach]), bauteil: b, ausgang: ausgang };
      pole.push(p);
      if (p.a === p.z) return;
      nachbarn[p.a].push(pole.length - 1);
      nachbarn[p.z].push(pole.length - 1);
    };
    anlage.bauteile.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (e.rolle === 'kontakt' || e.rolle === 'schutz') PlanBibliothek.polPaare(b.typ).forEach((p) => nimm(b, p.o, p.u, null));
      if (e.inneres !== null) e.ausgaenge.forEach((p, i) => nimm(b, p[0], p[1], i));
    });

    /**
     * Mit einer gedachten Kante vom Netz zur Schiene sind es die Kanten, die mit ihr auf einem Kreis liegen, also ihr Block
     * (zweifach zusammenhängende Komponente). Tiefensuche ohne Rekursion: Ein Plan darf beliebig lange Ketten haben.
     */
    const blockZu = (start) => {
      const nummer = new Map().set(SCHIENE, 0).set(start, 1);
      const tief = new Map().set(start, 1);
      const offen = [];
      const weg = [{ v: start, kante: -1, i: 0 }];
      while (weg.length > 0) {
        const hier = weg[weg.length - 1];
        const v = hier.v;
        if (hier.i < nachbarn[v].length) {
          const kante = nachbarn[v][hier.i++];
          if (kante === hier.kante) continue;
          const w = pole[kante].a === v ? pole[kante].z : pole[kante].a;
          if (!nummer.has(w)) {
            offen.push(kante);
            nummer.set(w, nummer.size);
            tief.set(w, nummer.get(w));
            weg.push({ v: w, kante: kante, i: 0 });
          } else if (nummer.get(w) < nummer.get(v)) {
            offen.push(kante);
            tief.set(v, Math.min(tief.get(v), nummer.get(w)));
          }
          continue;
        }
        weg.pop();
        if (weg.length === 0) break;
        const davor = weg[weg.length - 1].v;
        if (tief.get(v) >= nummer.get(davor)) offen.splice(offen.lastIndexOf(hier.kante));
        else tief.set(davor, Math.min(tief.get(davor), tief.get(v)));
      }
      return new Set(offen);
    };
    const gemerkt = new Map();
    const amWeg = (netz) => {
      const start = knoten(netz);
      if (!gemerkt.has(start)) gemerkt.set(start, start === SCHIENE ? new Set() : blockZu(start));
      return gemerkt.get(start);
    };
    const finde = verbundeneNetze(anlage, (e) => e.rolle !== 'schutz');
    const versorgte = new Set();
    leiter.forEach((liste, n) => { if (liste.length > 0) versorgte.add(finde(n)); });
    return { pole: pole, amWeg: amWeg, dauernd: (netz) => versorgte.has(finde(netz)) };
  }

  /**
   * Sammelt Betriebsmittel nach Kennzeichen: `nimm(b, nah, ruhe)` für ein Bauteil der Anlage; was einmal `nah` ist, ist
   * unmittelbar. Symbole ohne Kennzeichen lassen sich nicht nennen und fehlen.
   */
  function geraeteSammler() {
    const nachName = new Map();
    const liste = (nah) => Array.from(nachName.keys()).sort().filter((name) => nachName.get(name).nah === nah).map((name) => {
      const ruhen = nachName.get(name).ruhen;
      const ruhe = ruhen.size === 1 ? Array.from(ruhen)[0] : null;
      return { kennzeichen: name, verhalten: ruhe === 's' ? 'schliesser' : ruhe === 'oe' ? 'oeffner' : null };
    });
    return {
      nimm: (b, nah, ruhe) => {
        if (b.bmk === '') return;
        if (!nachName.has(b.bmk)) nachName.set(b.bmk, { nah: false, ruhen: new Set() });
        const x = nachName.get(b.bmk);
        x.nah = x.nah || nah;
        x.ruhen.add(ruhe);
      },
      ergebnis: () => ({ unmittelbar: liste(true), mittelbar: liste(false) }),
    };
  }

  /**
   * Was der Eingang am Netz `netz` liest: die Betriebsmittel mit einem Pol auf einem Weg zur Schiene, unmittelbar die, deren
   * Pol an der Klemme endet. Wer die Klemme nur berührt (die Rückseite eines Tasters an der gemeinsamen Zuleitung), schaltet
   * sie nicht und gehört nicht dazu.
   */
  function eingangsBezug(wege, anlage, netz) {
    const sammler = geraeteSammler();
    const am = wege.amWeg(netz);
    am.forEach((nr) => {
      const p = wege.pole[nr];
      sammler.nimm(p.bauteil, p.a === netz || p.z === netz, PlanBibliothek.eintrag(p.bauteil.typ).ruhe);
    });
    const leiter = anlage.netze.leiter[netz];
    return Object.assign({ angeschlossen: leiter.length > 0 || am.size > 0, leiter: leiter.slice() }, sammler.ergebnis());
  }

  /**
   * Was der Ausgang k des Bauteils `id` schaltet: Verbraucher, zu deren Klemme ein Weg von einer Schiene über ihn führt, unmittelbar
   * die, deren Klemme an ihm liegt. Ein Bauteil mit Innenleben, dessen Eingang er schaltet, zählt nur mittelbar: Es lässt
   * sich nennen, aber neben einem Verbraucher (eine Rückmeldung) muss es niemand.
   */
  function ausgangsBezug(wege, anlage, id, k) {
    const sammler = geraeteSammler();
    const nr = wege.pole.findIndex((p) => p.bauteil.id === id && p.ausgang === k);
    const pol = wege.pole[nr];
    let angeschlossen = false;
    const pruefe = (b, netz, istEingang) => {
      if (wege.dauernd(netz) || !wege.amWeg(netz).has(nr)) return;
      angeschlossen = true;
      sammler.nimm(b, !istEingang && (pol.a === netz || pol.z === netz), null);
    };
    anlage.bauteile.filter(istVerbraucher).forEach((b) => {
      verbraucherNetze(b).forEach((netz) => pruefe(b, netz, false));
      const e = PlanBibliothek.eintrag(b.typ);
      if (e.inneres !== null) e.eingaenge.forEach((key) => { if (b.netze[key] !== undefined) pruefe(b, b.netze[key], true); });
    });
    return Object.assign({ angeschlossen: angeschlossen, leiter: [] }, sammler.ergebnis());
  }

  function symbolZu(k, id) {
    return k.symbole.find((b) => b.id === id);
  }

  /**
   * Je Bauteil mit Innenleben, dessen Klemmen Adressen haben: { c (aus `anlage.inneres`), adressen }, Form siehe `zuordnung`;
   * jede Adresse hat dazu `klemmen`, die Netze ihrer Klemmen.
   */
  function bezuegeDesPlans(k) {
    const innere = k.anlage.inneres.filter((c) => PlanBibliothek.eintrag(symbolZu(k, c.id).typ).adressen !== null);
    if (innere.length === 0) return [];
    const wege = schaltwege(k.anlage);
    return innere.map((c) => {
      const b = symbolZu(k, c.id);
      const namen = PlanBibliothek.eintrag(b.typ).adressen;
      const zeilen = (adresse) => (b.zuordnung || []).filter((z) => z.adresse === adresse).map((z) => ({
        kennzeichen: PlanBibliothek.kennzeichenSchluessel(z.bmk),
        verhalten: z.verhalten === undefined ? null : z.verhalten,
        kommentar: z.kommentar === undefined ? '' : z.kommentar,
      }));
      const adresse = (name, eingang, klemmen, verwendet, bezug) => (
        Object.assign({ adresse: name, eingang: eingang, klemmen: klemmen, verwendet: verwendet }, bezug, { zeilen: zeilen(name) }));
      return {
        c: c,
        adressen: c.eingaenge.map((netz, i) => adresse(namen.eingaenge[i], true, [netz],
          c.klemmen !== undefined && c.klemmen.eingaenge[i].verwendet, eingangsBezug(wege, k.anlage, netz)))
          .concat(c.ausgaenge.map((paar, i) => adresse(namen.ausgaenge[i], false, paar,
            c.klemmen !== undefined && c.klemmen.ausgaenge[i].angesteuert, ausgangsBezug(wege, k.anlage, c.id, i)))),
      };
    });
  }

  const VERHALTENSWORT = { schliesser: 'Schließer', oeffner: 'Öffner' };

  /**
   * Warum eine Adresse als nicht angeschlossen gilt. Hängt an ihr etwas (derselbe Maßstab wie bei
   * PlanSim.programmHinweise), sagt der Satz, was fehlt: „nicht angeschlossen“ wäre im Plan sichtbar falsch.
   */
  function lueckeText(anlage, x) {
    if (!x.klemmen.some((netz) => PlanSim.istAngeschlossen(anlage, netz))) return 'im Plan ist ' + x.adresse + ' nicht angeschlossen.';
    return x.eingang ? 'im Plan führt von ' + x.adresse + ' kein Weg zu einer Schiene.' : 'im Plan schaltet der Ausgang nichts.';
  }

  /** Warum das Betriebsmittel `name` nicht an die angeschlossene Adresse x gehört, als Satz. */
  function falschesGeraetText(k, x, name) {
    const anfang = 'Die Liste nennt ' + name;
    if (!k.symbole.some((b) => PlanBibliothek.kennzeichenSchluessel(b.bmk) === name)) return anfang + '; im Plan gibt es kein ' + name + '.';
    if (!x.eingang) return anfang + ', der Ausgang schaltet ' + name + ' nicht.';
    if (x.leiter.length > 0) return anfang + ', ' + x.adresse + ' liegt aber direkt an ' + aufzaehlung(x.leiter) + '.';
    const beruehrt = k.anlage.bauteile.some((b) => b.bmk === name && Object.keys(b.netze).some((key) => b.netze[key] === x.klemmen[0]));
    return anfang + ', ' + (beruehrt ? name + ' schaltet ' + x.adresse + ' nicht.' : 'an ' + x.adresse + ' ist ' + name + ' nicht angeschlossen.');
  }

  /** Meldet mit `sagt(namen, text)`, was die Zeilen der Adresse x vom Plan unterscheidet; namen sind die genannten Betriebsmittel. */
  function pruefeAdresse(k, x, sagt) {
    const zeilen = [];
    x.zeilen.filter((z) => z.kennzeichen !== '').forEach((z) => {
      if (zeilen.some((y) => y.kennzeichen === z.kennzeichen)) sagt([z.kennzeichen], 'Die Liste nennt ' + z.kennzeichen + ' mehrfach.');
      else zeilen.push(z);
    });
    const genannt = (g) => zeilen.some((z) => z.kennzeichen === g.kennzeichen);
    if (!x.angeschlossen) {
      const luecke = lueckeText(k.anlage, x);
      if (x.verwendet) sagt([], 'Das Programm ' + (x.eingang ? 'verwendet ' + x.adresse : 'steuert ' + x.adresse + ' an') + ', ' + luecke);
      else zeilen.forEach((z) => sagt([z.kennzeichen], 'Die Liste nennt ' + z.kennzeichen + ', ' + luecke));
      return;
    }
    x.unmittelbar.filter((g) => !genannt(g)).forEach((g) => sagt([g.kennzeichen], x.eingang
      ? g.kennzeichen + ' ist angeschlossen, fehlt aber in der Liste.'
      : 'Der Ausgang schaltet ' + g.kennzeichen + ', in der Liste fehlt ' + g.kennzeichen + '.'));
    if (x.unmittelbar.length === 0 && x.mittelbar.length > 0 && !x.mittelbar.some(genannt)) {
      sagt([], 'In der Liste fehlt, was ' + (x.eingang ? 'an ' + x.adresse + ' angeschlossen ist.' : 'der Ausgang schaltet.'));
    }
    zeilen.forEach((z) => {
      const name = z.kennzeichen;
      const g = x.unmittelbar.concat(x.mittelbar).find((y) => y.kennzeichen === name);
      if (g === undefined) sagt([name], falschesGeraetText(k, x, name));
      else if (g.verhalten === null || g.verhalten === z.verhalten) return;
      else if (z.verhalten === null) sagt([name], 'Für ' + name + ' fehlt das Schaltverhalten.');
      else {
        sagt([name], name + ' ist als ' + VERHALTENSWORT[g.verhalten] + ' angeschlossen, die Liste sagt ' + VERHALTENSWORT[z.verhalten] + '.');
      }
    });
  }

  /**
   * Die Zuordnungsliste jedes Bauteils mit Innenleben stimmt mit Verdrahtung und Programm desselben Plans überein und ist
   * vollständig. Beurteilt sind die Adressen, die angeschlossen sind, die das Programm benutzt oder zu denen die Liste ein
   * Betriebsmittel nennt. Die Liste ist eine Erklärung der Lösung, kein Maß für sie: Welche Adresse wofür steht, ist frei.
   */
  function zuordnungRegel(k) {
    const verstoesse = [];
    let beurteilt = 0;
    const innere = bezuegeDesPlans(k);
    innere.forEach((i) => {
      i.adressen.filter((x) => x.angeschlossen || x.verwendet || x.zeilen.some((z) => z.kennzeichen !== '')).forEach((x) => {
        beurteilt++;
        pruefeAdresse(k, x, (namen, text) => {
          const symbole = k.symbole.filter((b) => b.id !== i.c.id && namen.indexOf(PlanBibliothek.kennzeichenSchluessel(b.bmk)) >= 0);
          const wo = innere.length > 1 ? i.c.bezeichnung + ', ' : '';
          verstoesse.push(verstoss([i.c.id].concat(symbole.map((b) => b.id)), wo + x.adresse + ': ' + text));
        });
      });
    });
    return ergebnisDerRegel(verstoesse, beurteilt);
  }

  const REGELFUNKTIONEN = {
    kennzeichen: kennzeichenRegel,
    anschluesse: anschluesseRegel,
    strompfade: strompfadeRegel,
    absicherung: absicherungRegel,
    motorschutz: motorschutzRegel,
    zeitrelais: zeitrelaisRegel,
    geraeteart: geraeteartRegel,
    zuordnung: zuordnungRegel,
  };

  /** Die Verstöße und die Zahl der beurteilten Einheiten je Regel für einen gelesenen Plan ohne Fehler. */
  function bewerteRegeln(regeln, k) {
    const aus = {};
    regeln.forEach((regel) => {
      aus[regel] = REGELFUNKTIONEN[regel](k);
    });
    return aus;
  }

  function musterregeln(aufgabe) {
    const zeilen = Array.isArray(aufgabe.anforderungen) ? aufgabe.anforderungen : [];
    const bewertet = (regel) => zeilen.some((a) => istObjekt(a) && a.art === 'form' && a.regel === regel);
    return FORMREGELN.filter((regel) => REGELN_DER_AUFGABE.indexOf(regel) < 0 || bewertet(regel));
  }

  /**
   * Die Sätze der Prüfung der Aufgabe zur Musterlösung: Sie muss gegen keine der musterregeln verstoßen. Die Regeln selbst
   * lesen die Musterlösung nie.
   */
  function musterloesungSaetze(aufgabe) {
    if (!istObjekt(aufgabe) || !istObjekt(aufgabe.musterloesung)) return [];
    const k = formKontext(formUmfeld(aufgabe), aufgabe.musterloesung);
    if (k.fehler.length > 0) return ['Die Musterlösung ist kein gültiger Plan: ' + k.fehler.join(' ')];
    const saetze = [];
    const regeln = musterregeln(aufgabe);
    const ergebnis = bewerteRegeln(regeln, k);
    regeln.forEach((regel) => {
      ergebnis[regel].verstoesse.forEach((v) => {
        saetze.push('Die Musterlösung verstößt gegen die Regel „' + REGELNAMEN[regel] + '“: ' + v.text);
      });
    });
    return saetze;
  }

  /** Die Fehler einer Formzeile an der Aufgabe: unbekannte Regel, geschenkte Punkte. */
  function pruefeFormzeile(a, name, umfeld, fehler) {
    if (!istFormregel(a.regel)) {
      if (istText(a.regel)) fehler.push(name + ': Die Regel „' + a.regel + '“ gibt es nicht.');
      return;
    }
    const stufe = STUFE_DER_REGEL[a.regel];
    const punkte = Number.isInteger(a.punkte) ? a.punkte : 0;
    if (stufe !== undefined && punkte > 0 && umfeld.stufen[stufe] === 'automatisch') {
      fehler.push(
        name + ': Die Regel „' + REGELNAMEN[a.regel] + '“ gibt keine Punkte, solange der Editor sie selbst erfüllt ' +
          '(Stufe „automatisch“): Die Punkte wären geschenkt.'
      );
    }
  }

  // ------------------------------------------------------------------
  // Punkte und Bericht
  // ------------------------------------------------------------------
  /** Die Art eines Betriebsmittels für einen Satz mit dem Kennzeichen davor („Leuchte“ für P1). */
  function artOhneArtikel(art) {
    return grossAnfang(PlanSim.artName(art).replace(/^eine? /, ''));
  }

  /** Die zulässigen Arten eines Betriebsmittels der Aufgabe für einen solchen Satz („Motorschutzrelais oder Motorschutzschalter“). */
  function artenOhneArtikel(bm) {
    return PlanSim.oderListe([bm.art].concat(bm.auchZulaessig || []).map(artOhneArtikel));
  }

  /** Die Betriebsmittel, die die Zeile nennt und die der Plan nicht (oder mit einer nicht zulässigen Art) hat. */
  function fehlendeBetriebsmittel(zeile, anlage) {
    return zeile.genannt.filter((name) => anlage.betriebsmittel[bmIndexDerAufgabe(anlage, name)].abwesend);
  }

  /**
   * Das Urteil über eine Verhaltenszeile: 0 verletzt, 1 erfüllt, 2 nicht verletzt, aber die Bedingung der Implikation
   * tritt nie ein (zählt nicht). Was ein Betriebsmittel nennt, das der Plan nicht hat, ist nie erfüllt: Ein
   * Betriebsmittel, das es nicht gibt, hält nichts ein, auch nicht zufällig (es bleibt immer 0).
   */
  function urteilVon(zeile, stelle, ergebnis, anlage) {
    if (fehlendeBetriebsmittel(zeile, anlage).length > 0) return 0;
    const haupt = ergebnis.pruefungen[stelle.haupt].erfuellt;
    if (zeile.art === 'erreichbar') return haupt ? 1 : 0;
    if (!haupt) return 0;
    return stelle.bedingung !== null && !ergebnis.pruefungen[stelle.bedingung].erfuellt ? 2 : 1;
  }

  /**
   * Das Urteil über alle Zeilen aus dem Ergebnis der Suche und den nachgerechneten Abläufen (`ablaeufe`, je Zeile
   * `zeitablauf` das Ergebnis von ElektroZeitablauf, sonst null); Formregeln wertet dieser Kern hier nicht aus (0).
   */
  function urteile(daten, anlage, ergebnis, ablaeufe) {
    return daten.zeilen.map((z, k) => {
      if (z.art === 'zeitablauf') return ablaeufe[k] !== null && ablaeufe[k].erfuellt ? 1 : 0;
      return daten.stelle[k] === null ? 0 : urteilVon(z, daten.stelle[k], ergebnis, anlage);
    });
  }

  /** Ein Ablauf, der noch nicht nachgerechnet ist: Er zählt nicht als erfüllt. */
  const OFFEN = { erfuellt: false, offen: true };

  /**
   * Rechnet die Abläufe nach, deren Betriebsmittel der Plan alle hat, auf Wunsch in Stücken: { ergebnisse (je Zeile das
   * Ergebnis von ElektroZeitablauf, OFFEN oder null), fertig, weiter(halt) }. weiter rechnet mindestens ein Stück und
   * dann, bis halt() wahr ist oder alles fertig; es liefert fertig. Ohne `rechnen` ist nichts zu tun.
   */
  function ablaeufeInStuecken(daten, anlage, rechnen) {
    const ergebnisse = daten.zeilen.map((z) => (
      rechnen && z.art === 'zeitablauf' && fehlendeBetriebsmittel(z, anlage).length === 0 ? OFFEN : null
    ));
    function* lauf() {
      const leser = leserDerSlots(daten, anlage);
      const optionen = ablaufOptionen(daten);
      for (let k = 0; k < ergebnisse.length; k++) {
        if (ergebnisse[k] !== OFFEN) continue;
        const maschine = ablaufMaschine(daten, anlage, leser, () => {});
        ergebnisse[k] = yield* zeitablaufKern().schritte(daten.zeilen[k].ablauf, maschine, optionen);
      }
    }
    const offene = ergebnisse.indexOf(OFFEN) >= 0 ? lauf() : null;
    const stand = {
      ergebnisse: ergebnisse,
      fertig: offene === null,
      weiter(halt) {
        while (!stand.fertig) {
          stand.fertig = offene.next().done === true;
          if (halt()) break;
        }
        return stand.fertig;
      },
    };
    return stand;
  }

  /** Der Ablauf bis zur verletzten Erwartung in Worten, mit Zeitpunkten. */
  function ablaufZeilen(ergebnis) {
    const zeitText = (s) => 'Bei ' + String(s.bei).replace('.', ',') + ' s' +
      (s.uhr === null ? '' : ' (' + kalenderKern().anzeige(s.uhr) + ')');
    const zeilen = ergebnis.spur.map((s, i) => (i === 0 || s.text === ergebnis.grund ? s.text : zeitText(s) + ': ' + s.text));
    if (!ergebnis.spur.some((s) => s.text === ergebnis.grund)) zeilen.push(ergebnis.grund);
    return zeilen;
  }

  function anfName(zeile) {
    return zeile.text || zeile.id;
  }

  /** Der Satz zur Störung des Motors mit dem Platz `index`. */
  function motorSatz(anlage, index, stoerung) {
    const bm = anlage.betriebsmittel[index];
    return PlanSim.diagnoseSatz({ kennzeichen: bm.name, text: stoerung.text, bauteil: bm.haupt[0] });
  }

  /**
   * Die Motoren (Plätze in den Betriebsmitteln), deren Lauf der Ausdruck verlangt: ohne die, die er nur verneint oder als
   * Bedingung liest, und ohne `spannung`, das auch ein stehender Motor erfüllt.
   */
  function verlangteMotoren(baum, slots, anlage) {
    const liste = [];
    const lies = (b, verlangt) => {
      if (b === undefined || b === null) return;
      if (b.v !== undefined) {
        const slot = slots[b.v.k];
        if (!verlangt || slot.wie === 'spannung' || slot.wie === 'kurzschluss') return;
        const index = bmIndexDerAufgabe(anlage, slot.kennzeichen);
        if (istMotor(anlage.betriebsmittel[index]) && liste.indexOf(index) < 0) liste.push(index);
        return;
      }
      lies(b.x, b.op === 'nicht' ? !verlangt : verlangt);
      lies(b.l, b.op === '->' ? !verlangt : verlangt);
      lies(b.r, verlangt);
    };
    lies(baum, true);
    return liste;
  }

  /**
   * Warum eine verletzte „erreichbar“-Anforderung an einem Motor scheitert, sonst null: Nur ein Motor, der in keiner
   * Stellung läuft, erklärt sie. Läuft er irgendwo, liegt es an etwas anderem, und eine Störung aus einer anderen
   * Stellung führte in die Irre.
   */
  function grundAmMotor(zeile, daten, anlage, m) {
    const saetze = [];
    verlangteMotoren(zeile.baum, daten.slots, anlage).forEach((index) => {
      const lage = m.beobachter.motoren.von(index);
      if (lage === null || lage.lief) return;
      if (lage.stoerung !== null) saetze.push(motorSatz(anlage, index, lage.stoerung));
      else if (!lage.spannung) saetze.push(anlage.betriebsmittel[index].name + ' bekommt in keinem Zustand Spannung.');
    });
    return saetze.length > 0 ? saetze.join(' ') : null;
  }

  /**
   * Ob das Auslösen eines Schutzorgans, das die Suche nicht betätigt (siehe quellenDerAnlage), dem Eingang k des Bauteils i
   * einen anderen Wert gäbe als `wert`: Dann ist er nur in der Suche immer gleich.
   */
  function haengtAnFremdemSchutz(anlage, m, i, k, wert) {
    const fremde = anlage.betriebsmittel.filter((bm) => bm.fremd && bm.liste === 'ausg').map((bm) => bm.platz);
    return fremde.some((platz) => m.beobachter.innere.stellungen().some((st) => {
      const ausg = st.ausg.slice();
      ausg[platz] = 1;
      const x = ohneFehler(PlanSim.auswerten(anlage, Object.assign({}, st, { ausg: ausg }))).innere[i];
      return x.versorgt === 1 && x.ein[k] !== wert;
    }));
  }

  /**
   * Was am Bauteil i mit Innenleben nach der vollständigen Suche nie geschieht: [{ text, ausgaenge }] wie bei
   * PlanSim.programmHinweise. Zu Klemmen, zu denen es schon dort einen Satz gibt, steht hier keiner.
   */
  function nieSaetze(anlage, m, i) {
    const c = anlage.inneres[i];
    const gesehen = m.beobachter.innere.von(i);
    if (!gesehen.versorgt) {
      return [{ text: c.bezeichnung + ' ist in keinem Zustand versorgt: Nötig sind ein Außenleiter und der Neutralleiter an den Versorgungsklemmen.',
        ausgaenge: c.ausgaenge.map((x, k) => k) }];
    }
    if (c.klemmen.leer) return [];
    const saetze = [];
    let unsicher = false;
    c.klemmen.eingaenge.forEach((x, k) => {
      const werte = gesehen.ein[k];
      if (!x.verwendet || !x.angeschlossen || (werte[0] && werte[1])) return;
      const wert = werte[1] ? 1 : 0;
      if (haengtAnFremdemSchutz(anlage, m, i, k, wert)) unsicher = true;
      else saetze.push({ text: 'Eingang ' + x.name + ' von ' + c.bezeichnung + ' ist immer ' + wert + '.', ausgaenge: [] });
    });
    // Mit einem Eingang, den die Suche nicht bewegt, steht nicht fest, was der Ausgang sonst täte.
    if (unsicher) return saetze;
    c.klemmen.ausgaenge.forEach((x, k) => {
      if (!x.angesteuert || x.angeschlossen < 2 || gesehen.aus[k]) return;
      saetze.push({ text: 'Ausgang ' + x.name + ' von ' + c.bezeichnung + ' ist in keinem Zustand 1.', ausgaenge: [k] });
    });
    return saetze;
  }

  /** Die Betriebsmittel, die in jedem Zustand an sind, in dem der Ausdruck wahr ist, als Stellen in `slots`. */
  function noetigeSlots(baum) {
    if (baum.op === 'var') return [baum.v.k];
    if (baum.op === 'und') return noetigeSlots(baum.l).concat(noetigeSlots(baum.r));
    if (baum.op === 'oder') {
      const rechts = noetigeSlots(baum.r);
      return noetigeSlots(baum.l).filter((k) => rechts.indexOf(k) >= 0);
    }
    return [];
  }

  /**
   * Die Betriebsmittel (Plätze), die nie an sein können, solange der Ausgang k des Bauteils i offen bleibt, gleich was sonst
   * geschlossen ist: Verbraucher, die ohne ihn keine Spannung erreicht, und was hinter den Schließern solcher Schütze liegt.
   */
  function totOhneAusgang(anlage, i, k) {
    const tot = new Set();
    const id = anlage.inneres[i].id;
    for (;;) {
      const vorher = tot.size;
      const finde = verbundeneNetze(anlage, (e, b, nr) => (nr === undefined ? e.ruhe === 's' && tot.has(b.bm) : b.id === id && nr === k));
      const mit = (passt) => {
        const wurzeln = new Set();
        for (let n = 0; n < anlage.netze.anzahl; n++) if (anlage.netze.leiter[n].some(passt)) wurzeln.add(finde(n));
        return (netz) => netz !== undefined && wurzeln.has(finde(netz));
      };
      const phase = mit((leiter) => PlanSim.PHASEN.indexOf(leiter) >= 0);
      const neutral = mit((leiter) => leiter === 'N');
      anlage.betriebsmittel.forEach((bm, index) => {
        if (bm.abwesend || tot.has(index)) return;
        const haupt = anlage.bauteile.find((b) => b.id === bm.haupt[0]);
        const n = haupt.netze;
        if (istMotor(bm)) {
          if (!['u1', 'v1', 'w1'].every((key) => phase(n[key]))) tot.add(index);
        } else if (istVerbraucher(haupt) && PlanBibliothek.eintrag(haupt.typ).inneres === null) {
          if (!(phase(n.o) && neutral(n.u)) && !(phase(n.u) && neutral(n.o))) tot.add(index);
        }
      });
      if (tot.size === vorher) return tot;
    }
  }

  /**
   * Warum eine verletzte „erreichbar“-Anforderung an einem Ausgang eines Bauteils mit Innenleben scheitert, sonst null: Sie
   * verlangt ein Betriebsmittel, das ohne ihn nie an sein kann, und er ist nie 1. Mehr als das sagt der Grund nicht, denn ob
   * das Programm oder die Verdrahtung zu ändern ist, folgt daraus nicht.
   */
  function grundAmInneren(zeile, daten, anlage, m) {
    const noetig = noetigeSlots(zeile.baum).filter((k) => daten.slots[k].wie !== 'spannung' && daten.slots[k].wie !== 'kurzschluss')
      .map((k) => bmIndexDerAufgabe(anlage, daten.slots[k].kennzeichen));
    const texte = [];
    m.beobachter.innere.alle().forEach((i) => {
      PlanSim.programmHinweise(anlage.inneres[i]).concat(nieSaetze(anlage, m, i)).forEach((s) => {
        const erklaert = s.ausgaenge.some((k) => {
          if (m.beobachter.innere.von(i).aus[k]) return false;
          const tot = totOhneAusgang(anlage, i, k);
          return noetig.some((index) => tot.has(index));
        });
        if (erklaert && texte.indexOf(s.text) < 0) texte.push(s.text);
      });
    });
    return texte.length > 0 ? texte.join(' ') : null;
  }

  /** Die Zeile des Berichts ohne Urteil: was die Aufgabe über die Anforderung sagt. */
  function basisZeile(zeile) {
    const r = { id: zeile.id, text: zeile.text, punkte: zeile.punkte, art: zeile.art };
    if (zeile.kategorie !== undefined) r.kategorie = zeile.kategorie;
    if (zeile.art === 'form') {
      r.regel = zeile.regel;
      r.verstoesse = [];
    }
    return r;
  }

  /** Warum eine erfüllte Zeile mit Punkten nichts zählt: die erste nicht erfüllte Voraussetzung, sonst die Zeile selbst. */
  function grundOhnePunkte(daten, k, erfl) {
    const voraus = daten.zeilen.map((z) => z.voraus);
    const fehlend = huelle(k, voraus).filter((v) => erfl[v] !== 1).sort((x, y) => x - y)[0];
    if (fehlend === undefined) return { grund: erfl[k] === 2 ? GRUND_NIE : 'Zählt erst, wenn die Voraussetzung erfüllt ist.' };
    const z = daten.zeilen[fehlend];
    const grund = erfl[fehlend] === 2
      ? 'Zählt erst, wenn die Situation eintritt, die „' + ohnePunkt(z) + '“ prüft; sie kommt in dieser Schaltung nie vor.'
      : 'Zählt erst, wenn „' + ohnePunkt(z) + '“ erfüllt ist.';
    return { grund: grund, grund_id: z.id };
  }

  /**
   * Die Größen eines Ausdrucks, wenn er nur Größen liest, die für den Plan fest stehen (`oeffner(X)`, `schliesser(X)`);
   * sonst null. Für so einen Ausdruck gibt es keinen Ablauf, der ihn verletzt: Der Plan ist so, wie er ist.
   */
  function festeGroessen(baum, slots) {
    const feste = [];
    let andere = false;
    const lies = (b) => {
      if (b === undefined || b === null) return;
      if (b.v !== undefined) {
        const slot = slots[b.v.k];
        if (slot.wie !== 'oeffner' && slot.wie !== 'schliesser') andere = true;
        else if (feste.indexOf(slot) < 0) feste.push(slot);
      }
      [b.x, b.l, b.r].forEach(lies);
    };
    lies(baum);
    return andere || feste.length === 0 ? null : feste;
  }

  /** Der Satz, wie der Plan das Betriebsmittel der festen Größe zeichnet. */
  function kontaktSatz(anlage, slot) {
    const index = bmIndexDerAufgabe(anlage, slot.kennzeichen);
    const name = slot.kennzeichen;
    if (anlage.betriebsmittel[index].abwesend) return name + ' fehlt im Plan.';
    const ruhen = wirksameKontakte(anlage, index).map((b) => PlanBibliothek.eintrag(b.typ).ruhe);
    const oeffner = ruhen.indexOf('oe') >= 0;
    const schliesser = ruhen.indexOf('s') >= 0;
    if (!oeffner && !schliesser) return name + ' hat im Plan keinen Kontakt, dessen Anschlüsse angeschlossen sind.';
    if (oeffner && schliesser) return name + ' ist im Plan teils als Öffner, teils als Schließer gezeichnet.';
    return name + ' ist im Plan als ' + (oeffner ? 'Öffner' : 'Schließer') + ' gezeichnet.';
  }

  function mitGegenbeispiel(r, anlage, m, spur) {
    const nachgespielt = spieleNach(anlage, m, spur);
    r.start = m.startQuellen(spur.startNr).map((q) => q.nr);
    const endstand = m.startFall(spur.startNr).endstand;
    if (endstand !== undefined) r.start_endstand = endstand + 1;
    r.ablauf = spur.ablauf.map((e) => (e.endstand === undefined ? [e.q, e.wert] : [e.q, e.wert, e.endstand + 1]));
    r.gegenbeispiel = nachgespielt.zeilen;
    return nachgespielt;
  }

  /**
   * Die Zeile der eingebauten Anforderung und, wenn sie verletzt ist, der Grund, aus dem die übrigen Zeilen keine Punkte
   * bringen (sonst null): { zeile, grund }.
   */
  function stabilZeile(anlage, m, schwingtSpur) {
    const r = Object.assign({ erfuellt: schwingtSpur === null, erreicht: 0 }, STABIL);
    if (schwingtSpur === null) return { zeile: r, grund: null };
    const s = mitGegenbeispiel(r, anlage, m, schwingtSpur).schwingen;
    const kopf = s.immer ? 'Die Schaltung schwingt' : 'Die Schaltung kann schwingen';
    r.schwingend = s.namen;
    r.text = kopf + ', es gibt 0 Punkte: ' + s.satz;
    return { zeile: r, grund: kopf + ', deshalb ist nichts sicher prüfbar.' };
  }

  /**
   * Trägt in die Zeile ein, was sie zählt: wert, wenn die Hülle ihrer Voraussetzungen erfüllt ist, sonst nichts. wert ist,
   * was die Zeile ohne Voraussetzung zählte; an beidem rechnet nur diese Stelle. Schwingt der Plan, ist nichts prüfbar,
   * und auch ohne Voraussetzung zählt nichts. Gibt den Wert ohne Voraussetzung zurück.
   */
  function rechneAn(r, daten, k, urteil, wert) {
    const ohne = urteil.schwingt === null ? wert : 0;
    const huelleErfuellt = huelle(k, daten.zeilen.map((z) => z.voraus)).every((v) => urteil.erfl[v] === 1);
    r.erreicht = huelleErfuellt ? ohne : 0;
    return ohne;
  }

  /** Trägt in die Zeile ein, was dem Plan für sie fehlt, und gibt die Kennzeichen zurück. */
  function merkeFehlende(r, zeile, anlage) {
    const fehlt = fehlendeBetriebsmittel(zeile, anlage);
    if (fehlt.length > 0) {
      r.fehlt = fehlt;
      r.fehlt_arten = fehlt.map((name) => artenOhneArtikel(anlage.betriebsmittel[bmIndexDerAufgabe(anlage, name)]));
    }
    return fehlt;
  }

  function verhaltensZeile(daten, k, urteil, ergebnis, anlage, m) {
    const zeile = daten.zeilen[k];
    const erfl = urteil.erfl;
    const r = basisZeile(zeile);
    r.erfuellt = erfl[k] !== 0;
    const ohne = rechneAn(r, daten, k, urteil, erfl[k] === 1 ? zeile.punkte : 0);
    const spur = daten.stelle[k] === null ? null : ergebnis.pruefungen[daten.stelle[k].haupt].spur;
    const ablauf = urteil.ablaeufe[k];
    if (ablauf === OFFEN) {
      r.offen = true;
      r.grund = GRUND_OFFEN;
    } else if (ablauf !== null && erfl[k] === 0) {
      r.gegenbeispiel = ablaufZeilen(ablauf);
    }
    if (zeile.art === 'immer' && erfl[k] === 0 && spur !== null) {
      const feste = festeGroessen(zeile.baum, daten.slots);
      if (feste !== null) r.gegenbeispiel = feste.map((slot) => kontaktSatz(anlage, slot));
      else mitGegenbeispiel(r, anlage, m, spur);
    }
    const fehlt = merkeFehlende(r, zeile, anlage);
    if (zeile.art === 'erreichbar' && !r.erfuellt && fehlt.length === 0) {
      const gruende = [grundAmMotor(zeile, daten, anlage, m), grundAmInneren(zeile, daten, anlage, m)].filter((g) => g !== null);
      if (gruende.length > 0) r.grund = gruende.join(' ');
    }
    if (r.erfuellt && r.erreicht === 0 && r.punkte > 0) {
      r.nicht_angerechnet = true;
      r.erreicht_ohne_voraussetzung = ohne;
      if (urteil.schwingt !== null) r.grund = urteil.grund;
      else Object.assign(r, grundOhnePunkte(daten, k, erfl));
    }
    return r;
  }

  /**
   * Die Zeile einer Formregel: Punkte `max(0, punkte − Verstöße)`, nur wenn die Regel etwas beurteilt hat, der Plan
   * nicht schwingt und die Hülle der Voraussetzungen erfüllt ist.
   */
  function formZeile(daten, k, urteil, formen) {
    const zeile = daten.zeilen[k];
    const f = formen[zeile.regel];
    const r = basisZeile(zeile);
    r.verstoesse = f.verstoesse;
    r.erfuellt = f.beurteilt > 0 && f.verstoesse.length === 0;
    const wert = f.beurteilt > 0 ? Math.max(0, zeile.punkte - f.verstoesse.length) : 0;
    const ohne = rechneAn(r, daten, k, urteil, wert);
    if (f.beurteilt === 0 && zeile.punkte > 0) r.grund = GRUND_NICHTS_ZU_BEURTEILEN;
    else if (wert > 0 && r.erreicht === 0) {
      r.nicht_angerechnet = true;
      r.erreicht_ohne_voraussetzung = ohne;
      if (urteil.schwingt !== null) r.grund = urteil.grund;
      else Object.assign(r, grundOhnePunkte(daten, k, urteil.erfl));
    }
    return r;
  }

  /** Das Urteil über alle Zeilen; schwingt der Plan, ist nichts prüfbar und jede Verhaltenszeile gilt als erfüllt ohne Punkte. */
  function gesamtUrteil(daten, anlage, ergebnis, nachgerechnet) {
    const schwingt = ergebnis.status === 'schwingt' ? ergebnis.schwingt : null;
    const ablaeufe = schwingt === null ? nachgerechnet : daten.zeilen.map(() => null);
    const erfl = schwingt === null
      ? urteile(daten, anlage, ergebnis, ablaeufe)
      : daten.zeilen.map((z) => (z.art === 'form' ? 0 : 1));
    return { schwingt: schwingt, erfl: erfl, ablaeufe: ablaeufe };
  }

  /**
   * Die Hinweise: was der Abgleich mit der Aufgabe und die Klemmen der Bauteile mit Innenleben melden, was an diesen nie
   * geschieht (nur nach einer vollständigen Suche), dazu Diagnosen von Verbrauchern und Motoren, die nie aktiv werden.
   */
  function hinweiseVon(anlage, m, vollstaendig) {
    const texte = anlage.hinweise.slice();
    if (vollstaendig) m.beobachter.innere.alle().forEach((i) => nieSaetze(anlage, m, i).forEach((s) => texte.push(s.text)));
    m.beobachter.diagnosen().forEach((d) => {
      const satz = d.kennzeichen + ': ' + d.text;
      if (m.beobachter.nieAktiv(d.kennzeichen) && texte.indexOf(satz) < 0) texte.push(satz);
    });
    m.beobachter.motoren.alle().forEach((index) => {
      const lage = m.beobachter.motoren.von(index);
      if (!anlage.betriebsmittel[index].fremd && !lage.lief && lage.stoerung !== null) texte.push(motorSatz(anlage, index, lage.stoerung));
    });
    return texte;
  }

  /** Die Betriebsmittel der Aufgabe, die dem Plan fehlen, mit dem, was er dazu hat (siehe Bericht.fehlende). */
  function fehlendeDesBerichts(anlage) {
    const fremde = anlage.betriebsmittel.filter((bm) => bm.fremd);
    return anlage.betriebsmittel.filter((bm) => !bm.fremd && bm.abwesend).map((bm) => {
      const weitere = bm.auchZulaessig || [];
      const passt = (f) => f.planArt === bm.art || weitere.indexOf(f.planArt) >= 0;
      return Object.assign({ kennzeichen: bm.kennzeichen, art: bm.art }, weitere.length > 0 ? { auch_zulaessig: weitere } : {}, {
        abweichung: bm.abweichung === undefined ? null : bm.abweichung,
        bauteile: bm.haupt.concat(bm.abhaengige),
        kandidaten: [].concat(...fremde.filter(passt)
          .map((f) => f.haupt.map((id) => ({ bauteil: id, kennzeichen: f.kennzeichen, art: f.planArt })))),
      });
    });
  }

  /** Die Quellen, wie der Bericht sie nennt: Nummer (ab 1) ist die Stelle in der Liste. */
  function quellenDesBerichts(liste) {
    return liste.map((q) => ({ name: q.name, kennzeichen: q.kennzeichen, bauteil: q.bauteil, art: q.art, ort: q.ort, fremd: q.fremd }));
  }

  function berichtUngueltig(daten, fehler, zustaende, quellen) {
    return {
      gueltig: false,
      fehler: fehler,
      punkte: 0,
      hoechstpunkte: daten.hoechstpunkte,
      schwingt: false,
      zustaende: zustaende,
      hinweise: [],
      quellen: quellen,
      fehlende: [],
      ergebnisse: [],
    };
  }

  function berichtAusErgebnis(daten, anlage, m, ergebnis, formen, ablaeufe) {
    const urteil = gesamtUrteil(daten, anlage, ergebnis, ablaeufe);
    const stabil = stabilZeile(anlage, m, urteil.schwingt);
    urteil.grund = stabil.grund;
    const zeilen = daten.zeilen.map((z, k) => (
      z.art === 'form' ? formZeile(daten, k, urteil, formen) : verhaltensZeile(daten, k, urteil, ergebnis, anlage, m)
    ));
    const ergebnisse = [stabil.zeile].concat(zeilen);
    return {
      gueltig: true,
      fehler: [],
      punkte: ergebnisse.reduce((s, r) => s + r.erreicht, 0),
      hoechstpunkte: daten.hoechstpunkte,
      schwingt: urteil.schwingt !== null,
      zustaende: ergebnis.zustaende,
      hinweise: hinweiseVon(anlage, m, urteil.schwingt === null),
      quellen: quellenDesBerichts(m.quellenListe),
      fehlende: fehlendeDesBerichts(anlage),
      ergebnisse: ergebnisse,
    };
  }

  function berichtZuGrosse(daten, satz, zustaende, m) {
    return berichtUngueltig(daten, ['Prüfkern: ' + satz], zustaende, quellenDesBerichts(m.quellenListe));
  }

  /**
   * Der Bericht, solange die Zustandssuche läuft. Ob der Plan schwingt oder zu groß ist, steht noch aus, und dann zählte
   * auch keine Formregel: Deshalb bringt keine Zeile Punkte. Verstöße gegen die Form und fehlende Betriebsmittel stehen
   * schon fest.
   */
  function berichtOffen(daten, anlage, m, formen) {
    const offen = (r, ist) => Object.assign(r, { erfuellt: false, erreicht: 0 }, ist ? { offen: true, grund: GRUND_OFFEN } : {});
    const zeilen = daten.zeilen.map((zeile) => {
      const r = basisZeile(zeile);
      if (zeile.art === 'form') {
        const f = formen[zeile.regel];
        r.verstoesse = f.verstoesse;
        return offen(r, f.beurteilt > 0 && f.verstoesse.length === 0);
      }
      return offen(r, merkeFehlende(r, zeile, anlage).length === 0);
    });
    return {
      gueltig: true,
      fehler: [],
      punkte: 0,
      hoechstpunkte: daten.hoechstpunkte,
      schwingt: false,
      zustaende: 0,
      hinweise: [],
      quellen: quellenDesBerichts(m.quellenListe),
      fehlende: fehlendeDesBerichts(anlage),
      ergebnisse: [offen(Object.assign({}, STABIL), true)].concat(zeilen),
    };
  }

  /** Der Satz zu einem einzelnen Schritt, der zu groß zum Durchrechnen ist. */
  const SCHRITT_ZU_GROSS = 'Bei einem einzigen Schritt schalten so viele Schütze und Relais zugleich, dass es mehr als ' +
    PlanSim.MAX_ZUSTAENDE + ' mögliche Zustände gibt. Das lässt sich nicht prüfen.';

  /** Der Satz zu einem Plan, dessen Quellen die Obergrenze überschreiten: was zu viel ist und was zu tun ist. */
  function meldungZuVieleQuellen(quellen) {
    const fremde = quellen.filter((q) => q.fremd).map((q) => q.name);
    const gezeigt = fremde.slice(0, 5).join(', ') + (fremde.length > 5 ? ' und ' + (fremde.length - 5) + ' weitere' : '');
    return 'Die Prüfung müsste ' + quellen.length + ' Betätigungen, Schutzorgane und Zeitrelais durchspielen; mehr als ' +
      MAX_QUELLEN + ' lassen sich nicht prüfen.' + (fremde.length > 0 ? ' Nicht in der Aufgabe: ' + gezeigt + '.' : '') +
      ' Betätigungen und Zeitrelais, die die Aufgabe nicht verlangt, müssen entfernt werden.';
  }

  // ------------------------------------------------------------------
  // Bewertung als Suche
  // ------------------------------------------------------------------
  /** Eine Suche, die schon fertig ist, mit diesem Bericht. */
  function fertigeSuche(bericht) {
    return {
      fertig: true,
      laufe: () => true,
      laufeSchritte: () => true,
      vorlaeufig: () => bericht,
      bericht: bericht,
    };
  }

  /** Erst die Zustandssuche, dann die Abläufe `zeitablauf`, beide in denselben Scheiben. */
  function laufendeSuche(daten, grenze, anlage, m, formen) {
    const s = ElektroErkundung.erkunde(m, daten.pruefungen, grenze);
    let ablaeufe = null;
    /** Die Abläufe zur fertigen Zustandssuche; schwingt der Plan oder ist er zu groß, werden keine gerechnet. */
    const dieAblaeufe = () => {
      if (ablaeufe === null) ablaeufe = ablaeufeInStuecken(daten, anlage, !m.zuGross() && s.ergebnis.status === 'fertig');
      return ablaeufe;
    };
    const baueBericht = () => {
      const ergebnis = s.ergebnis;
      if (m.zuGross()) return berichtZuGrosse(daten, SCHRITT_ZU_GROSS, ergebnis.zustaende + PlanSim.MAX_ZUSTAENDE, m);
      if (ergebnis.status === 'grenze') {
        return berichtZuGrosse(daten, 'Die Schaltung hat mehr als ' + grenze + ' Zustände und lässt sich nicht prüfen.', ergebnis.zustaende, m);
      }
      return berichtAusErgebnis(daten, anlage, m, ergebnis, formen, dieAblaeufe().ergebnisse);
    };
    const suche = {
      laufe(bisMs, jetzt) {
        // Jede Scheibe kommt voran, auch wenn die Uhr grob ist oder die Zeit schon um ist.
        s.laufeSchritte(1);
        if (!s.laufe(bisMs, jetzt)) return false;
        const befristet = typeof jetzt === 'function' && typeof bisMs === 'number';
        return dieAblaeufe().weiter(() => befristet && jetzt() >= bisMs);
      },
      laufeSchritte: (anzahl) => s.laufeSchritte(anzahl) && dieAblaeufe().weiter(() => false),
      vorlaeufig: () => (s.fertig ? baueBericht() : berichtOffen(daten, anlage, m, formen)),
    };
    let bericht = null;
    Object.defineProperty(suche, 'fertig', { get: () => s.fertig && dieAblaeufe().fertig });
    Object.defineProperty(suche, 'bericht', {
      get: () => {
        if (!suche.fertig) return null;
        if (bericht === null) bericht = baueBericht();
        return bericht;
      },
    });
    return suche;
  }

  function starteBewertung(aufgabe, schaltung, optionen) {
    const daten = optionen && optionen.daten ? optionen.daten : aufgabeDaten(aufgabe);
    if (daten.fehler !== undefined) return { fehler: daten.fehler };
    const grenze = optionen && Number.isInteger(optionen.grenze) ? optionen.grenze : GRENZE;
    const anlage = PlanSim.uebersetze(aufgabe, schaltung);
    if (anlage.fehler.length > 0) return fertigeSuche(berichtUngueltig(daten, anlage.fehler, 0, []));
    // Ohne Freigabe sind die Zeitbausteine unbekannt, auch wenn die Zeitkerne geladen sind.
    const gesperrt = daten.zeitbausteine ? [] : anlage.inneres.filter((c) => c.zeit === true)
      .map((c) => c.bezeichnung + ': Das Programm enthält Zeitbausteine, die diese Aufgabe nicht anbietet.');
    if (gesperrt.length > 0) return fertigeSuche(berichtUngueltig(daten, gesperrt, 0, []));
    const m = maschine(daten, anlage);
    if (m.quellenListe.length > MAX_QUELLEN) {
      return fertigeSuche(berichtUngueltig(daten, [meldungZuVieleQuellen(m.quellenListe)], 0, quellenDesBerichts(m.quellenListe)));
    }
    return laufendeSuche(daten, grenze, anlage, m, formenDerAufgabe(daten, schaltung));
  }

  /** Die Ergebnisse der Regeln, die die Zeilen der Aufgabe nennen, für diesen Plan (ohne Fehler). */
  function formenDerAufgabe(daten, schaltung) {
    const regeln = [];
    daten.zeilen.forEach((z) => {
      if (z.art === 'form' && regeln.indexOf(z.regel) < 0) regeln.push(z.regel);
    });
    return bewerteRegeln(regeln, formKontext(daten.umfeld, schaltung));
  }

  /**
   * Die Formregeln für einen Plan: { gueltig, fehler, regeln } mit je Regel { verstoesse: [{ bauteile, text }],
   * beurteilt }. `beurteilt` zählt die Einheiten, die die Regel gesehen hat; ohne sie gibt eine Formzeile keine Punkte.
   * Die Stufen und Zeiten liest die Funktion aus der Aufgabe, die Musterlösung nie.
   */
  function formregeln(aufgabe, schaltung) {
    if (!istObjekt(aufgabe)) return { fehler: 'Die Aufgabe ist kein Objekt.' };
    const k = formKontext(formUmfeld(aufgabe), schaltung);
    if (k.fehler.length > 0) return { gueltig: false, fehler: k.fehler, regeln: {} };
    return { gueltig: true, fehler: [], regeln: bewerteRegeln(FORMREGELN, k) };
  }

  function zuordnung(schaltung) {
    const k = formKontext(null, schaltung);
    if (k.fehler.length > 0) return { gueltig: false, fehler: k.fehler, bauteile: [] };
    return {
      gueltig: true,
      fehler: [],
      bauteile: bezuegeDesPlans(k).map((x) => ({
        kennung: x.c.id,
        kennzeichen: PlanBibliothek.kennzeichenSchluessel(symbolZu(k, x.c.id).bmk),
        adressen: x.adressen.map((a) => {
          const aus = Object.assign({}, a);
          delete aus.klemmen;
          return aus;
        }),
      })),
    };
  }

  /** Die Arten der Betriebsmittel, deren Hauptsymbol für eine Teillösung fehlt: was gebaut wird und etwas tut. */
  function fuerTeilloesung(art) {
    return art === 'schuetz' || art === 'zeitrelais_anzug' || art === 'zeitrelais_abfall' || art === 'leuchte' ||
      art === 'motor3' || art === 'motor6';
  }

  /** Das Hauptsymbol eines Betriebsmittels: das Bauteil, dessen Antrieb seine Art ist und dessen Kennzeichen es trägt. */
  function istHauptsymbolVon(b, betriebsmittel) {
    if (!istObjekt(b)) return false;
    const e = PlanBibliothek.eintrag(b.typ);
    return e !== null && e !== undefined && e.antrieb === betriebsmittel.art &&
      PlanBibliothek.kennzeichenSchluessel(b.bmk) === betriebsmittel.kennzeichen;
  }

  function teilloesungen(aufgabe) {
    const g = liesAufgabe(aufgabe);
    const muster = istObjekt(aufgabe) ? aufgabe.musterloesung : null;
    if (g.fehler.length > 0 || !istObjekt(muster) || !Array.isArray(muster.bauteile)) return [];
    const liste = [];
    g.daten.betriebsmittel.filter((bm) => fuerTeilloesung(bm.art)).forEach((bm) => {
      const haupt = muster.bauteile.filter((b) => istHauptsymbolVon(b, bm));
      if (haupt.length === 0) return;
      liste.push({
        kennzeichen: bm.kennzeichen,
        art: bm.art,
        bauteile: haupt.map((b) => b.id),
        schaltung: Object.assign({}, muster, { bauteile: muster.bauteile.filter((b) => haupt.indexOf(b) < 0) }),
      });
    });
    return liste.concat(mitLeeremInneren(muster));
  }

  /** Je Bauteil mit Innenleben die Musterlösung ohne dessen `inneres`: Das gilt bei jedem Verhalten als leer. */
  function mitLeeremInneren(muster) {
    return muster.bauteile.filter((b) => {
      const e = istObjekt(b) ? PlanBibliothek.eintrag(b.typ) : null;
      return e !== null && e.inneres !== null;
    }).map((b) => {
      const ohne = Object.assign({}, b);
      delete ohne.inneres;
      return {
        kennzeichen: PlanBibliothek.kennzeichenSchluessel(b.bmk),
        art: PlanBibliothek.eintrag(b.typ).antrieb,
        bauteile: [b.id],
        ohneInneres: true,
        schaltung: Object.assign({}, muster, { bauteile: muster.bauteile.map((x) => (x === b ? ohne : x)) }),
      };
    });
  }

  function bericht(aufgabe, schaltung, optionen) {
    const suche = starteBewertung(aufgabe, schaltung, optionen);
    if (suche.fehler !== undefined) return suche;
    suche.laufe();
    return suche.bericht;
  }

  // ------------------------------------------------------------------
  // Fingerabdruck und Auswertung für die STACK-Frage
  // ------------------------------------------------------------------
  /** Version der Prüfform; ändert sich, wenn sich ändert, was in den Fingerabdruck eingeht. */
  const FINGERABDRUCK_VERSION = 2;
  /** Die Multiplikatoren der beiden Prüfsummen; verschieden, damit die Prüfsummen voneinander unabhängig sind. */
  const MULTIPLIKATOR_1 = 1000003;
  const MULTIPLIKATOR_2 = 1299709;

  /** Eingabefehler beim Fingerabdruck: ein Satz, wenn die Schaltung sich nicht als Plan lesen lässt, sonst null. */
  function fingerabdruckFehler(schaltung) {
    if (!istObjekt(schaltung)) return 'Die Schaltung muss ein Objekt mit den Listen „bauteile“ und „leitungen“ sein.';
    if (!Array.isArray(schaltung.bauteile)) return 'Der Schaltung fehlt die Liste „bauteile“.';
    if (!Array.isArray(schaltung.leitungen)) return 'Der Schaltung fehlt die Liste „leitungen“.';
    if (schaltung.strompfade !== undefined && !Array.isArray(schaltung.strompfade)) {
      return 'Die Liste „strompfade“ der Schaltung ist keine Liste.';
    }
    const strompfade = schaltung.strompfade || [];
    const listen = [schaltung.bauteile, schaltung.leitungen, strompfade];
    if (!listen.every((l) => l.every(istObjekt))) return 'Jeder Eintrag der Schaltung muss ein Objekt sein.';
    return null;
  }

  function hatInnenleben(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    return e !== null && e.inneres !== null;
  }

  function istTextbauteil(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    return !!e && e.rolle === 'text';
  }

  /** Die Zeilen der Prüfform einer Liste, nach Kennung (dann nach Inhalt) sortiert, damit die Listenreihenfolge nichts ändert. */
  function sortiert(liste, kennung, zeile) {
    return liste.map((e) => ({ id: String(kennung(e)), text: ElektroErkundung.kanonisch(zeile(e)) }))
      .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : a.text < b.text ? -1 : a.text > b.text ? 1 : 0))
      .map((e) => e.text);
  }

  /**
   * Was die Bewertung von einem Feld liest, dessen Inhalt sie nie braucht (freier Text, Lage einer Beschriftung): nur ob
   * es gültig ist. Ein Feld, das fehlt, und eines mit dem richtigen Typ gelten gleich; null, eine Zahl und alles andere
   * machen den Plan ungültig (siehe `lies` in plan-sim.js).
   */
  function feldGueltig(w, typ) {
    if (w === undefined) return true;
    if (typ === 'text') return typeof w === 'string';
    if (typ === 'objekt') return istObjekt(w);
    return istObjekt(w) && Object.keys(w).every((k) => typeof w[k] === 'string');
  }

  /**
   * Was die Bewertung von einem Bauteil liest. Jedes Bauteil, auch ein Textbauteil, entscheidet mit seiner Kennung (die
   * Leitungen verweisen darauf, und eine doppelte macht den Plan ungültig), Lage und Drehung und damit, dass `text`, `lage`, `bmk` und `anschluesse` gültig sind, über die Gültigkeit des Plans; auch
   * eine `zeit` an einem Textbauteil macht ihn ungültig. Alles weitere liest sie nur bei einem Bauteil, das kein Text
   * ist: Dort gehen `bmk`, `anschluesse` und `zeit` mit ihrem Wert ein, und ein fehlendes Feld unterscheidet sich von
   * einem mit null. Von einem Innenleben zählt seine Prüfform (`PlanSim.pruefformInneres`), ebenso von seiner Zuordnungsliste
   * (`PlanSim.pruefformZuordnung`); Bauteile ohne Innenleben haben dafür keine Stelle.
   */
  function bauteilZeile(b) {
    const gemeinsam = [b.id, b.typ, b.x, b.y, b.dreh === undefined ? 0 : b.dreh, feldGueltig(b.text, 'text'), feldGueltig(b.lage, 'objekt')];
    if (istTextbauteil(b)) {
      return gemeinsam.concat([feldGueltig(b.bmk, 'text'), feldGueltig(b.anschluesse, 'anschluesse'), b.zeit === undefined]);
    }
    const bmk = typeof b.bmk === 'string' ? b.bmk.trim() : b.bmk;
    return gemeinsam.concat([bmk === undefined ? '' : bmk, b.anschluesse === undefined ? {} : b.anschluesse, b.zeit, b.laenge,
      b.leiter, PlanSim.pruefformInneres(b)], hatInnenleben(b) ? [PlanSim.pruefformZuordnung(b)] : []);
  }

  function fingerabdruck(schaltung) {
    const fehler = fingerabdruckFehler(schaltung);
    if (fehler !== null) return { fehler: fehler };
    const bauteile = sortiert(schaltung.bauteile, (b) => b.id, bauteilZeile);
    const leitungen = sortiert(schaltung.leitungen, (l) => l.id, (l) => [l.id, l.punkte, l.von, l.nach]);
    const strompfade = (schaltung.strompfade || []).map((s) => ElektroErkundung.kanonisch([s.x, s.nr])).sort();
    const form = 'b' + bauteile.join(';') + '|l' + leitungen.join(';') + '|s' + strompfade.join(';');
    return [
      FINGERABDRUCK_VERSION,
      schaltung.bauteile.filter((b) => !istTextbauteil(b)).length,
      leitungen.length,
      ElektroAuswertung.textHash(form, MULTIPLIKATOR_1),
      ElektroAuswertung.textHash(form, MULTIPLIKATOR_2),
    ];
  }

  /** So viele Zeichen lässt `bereinigeText` übrig. */
  const TEXT_PLATZ = 900;

  /**
   * Ein Satz aus `anfang`, den `teile` (durch `trenner` verbunden) und `ende`; passt nicht alles in `platz` Zeichen, bleiben die
   * ersten Teile und der Satz nennt, wie viele fehlen.
   */
  function satzMitListe(anfang, teile, trenner, ende, platz) {
    for (let n = teile.length; n >= 1; n--) {
      const rest = n < teile.length ? ' (und ' + (teile.length - n) + ' weitere)' : '';
      const satz = anfang + teile.slice(0, n).join(trenner) + rest + ende;
      if (satz.length <= platz) return satz;
    }
    return (anfang + teile[0]).slice(0, Math.max(0, platz - 1)) + '…';
  }

  /**
   * Der Ablauf eines Gegenbeispiels in `platz` Zeichen: Der erste Schritt sagt, womit es beginnt, die letzten, woran es
   * scheitert; fehlt Platz, fallen die in der Mitte weg und der Satz nennt, wie viele. Reicht es nicht einmal für den letzten
   * Schritt, bleibt dessen Ende.
   */
  function satzMitAblauf(anfang, schritte, trenner, ende, platz) {
    const ganz = anfang + schritte.join(trenner) + ende;
    if (ganz.length <= platz) return ganz;
    for (let n = schritte.length - 2; n >= 1; n--) {
      const luecke = '(' + (schritte.length - 1 - n) + (schritte.length - 1 - n === 1 ? ' weiterer Schritt)' : ' weitere Schritte)');
      const satz = anfang + [schritte[0], luecke].concat(schritte.slice(-n)).join(trenner) + ende;
      if (satz.length <= platz) return satz;
    }
    const letzter = schritte[schritte.length - 1] + ende;
    const rest = platz - anfang.length - 1;
    return rest >= letzter.length ? anfang + '…' + letzter : (anfang + '…' + letzter.slice(letzter.length - Math.max(0, rest))).slice(0, platz);
  }

  const mitPunkt = (satz) => (/[.!?]$/.test(satz) ? satz : satz + '.');
  /** Der Text einer Zeile ohne den Punkt am Ende, damit er in Anführungszeichen mitten im Satz stehen kann. */
  const ohnePunkt = (r) => anfName(r).replace(/\.$/, '');

  const SPERRE = 'Anforderungen, die darauf aufbauen, zählen erst, wenn das behoben ist.';

  /**
   * Die Vermutungen zu den fehlenden Betriebsmitteln `eintraege` (aus Bericht.fehlende), je zulässiger Art eine für die Bauteile ohne
   * Kennzeichen und eine je fremdem Kennzeichen. Sie behaupten nicht, dass ein Bauteil das gesuchte ist.
   */
  function vermutungen(eintraege) {
    const nachArt = new Map();
    eintraege.forEach((f) => {
      PlanSim.zulaessigeArten(f).forEach((art) => {
        if (!nachArt.has(art)) nachArt.set(art, []);
        nachArt.get(art).push(f);
      });
    });
    const liste = [];
    nachArt.forEach((gleiche, art) => {
      const namen = gleiche.map((f) => f.kennzeichen);
      const was = PlanSim.artName(art);
      const nachName = new Map();
      gleiche[0].kandidaten.filter((k) => k.art === art).forEach((k) => {
        if (!nachName.has(k.kennzeichen)) nachName.set(k.kennzeichen, []);
        nachName.get(k.kennzeichen).push(k.bauteil);
      });
      const ohne = nachName.get('');
      if (ohne !== undefined) {
        const eins = ohne.length === 1;
        liste.push({
          text: 'Im Plan steht ' + (eins ? '' : ohne.length + '-mal ') + was + ' ohne Kennzeichen. Soll ' + (eins ? 'das ' : 'eines davon ') +
            PlanSim.oderListe(namen) + ' sein, trag dort dieses Kennzeichen ein.',
          bauteile: ohne,
        });
      }
      nachName.forEach((bauteile, name) => {
        if (name === '') return;
        liste.push({ text: 'Im Plan heißt ' + was + ' ' + name + '; die Aufgabe nennt ' + aufzaehlung(namen) + '.', bauteile: bauteile });
      });
    });
    return liste;
  }

  /** Die Ursache in der Zeile: erst die Betriebsmittel, die schlicht fehlen, dann die Sätze zu dem, was anders dasteht. */
  function ursacheVon(r, abweichungen) {
    if (!Array.isArray(r.fehlt) || r.fehlt.length === 0 || r.erfuellt) return null;
    const schlicht = [];
    const saetze = [];
    r.fehlt.forEach((name, i) => {
      if (abweichungen.has(name)) saetze.push(abweichungen.get(name));
      else schlicht.push(r.fehlt_arten[i] + ' ' + name);
    });
    if (schlicht.length === 0) return 'Nicht prüfbar: ' + saetze.join(' ');
    const anfang = schlicht.length === 1 ? 'Nicht prüfbar, im Plan fehlt: ' : 'Nicht prüfbar, im Plan fehlen: ';
    return [anfang + aufzaehlung(schlicht) + '.'].concat(saetze).join(' ');
  }

  /** Hängen Punkte an Zeilen, die an fehlenden Betriebsmitteln scheitern: alle Punkte oder die meisten Zeilen? */
  function gesperrtDurchFehlendes(b) {
    const nachId = new Map(b.ergebnisse.map((r) => [r.id, r]));
    const ursprung = (r) => {
      const vorher = r.nicht_angerechnet ? nachId.get(r.grund_id) : undefined;
      return vorher !== undefined && vorher !== r ? ursprung(vorher) : r;
    };
    const wartende = b.ergebnisse.filter((r) => {
      if (!r.nicht_angerechnet) return false;
      const wurzel = ursprung(r);
      return !wurzel.erfuellt && Array.isArray(wurzel.fehlt) && wurzel.fehlt.length > 0;
    });
    const mitPunkten = b.ergebnisse.filter((r) => r.punkte > 0);
    return wartende.length > 0 && (b.punkte === 0 || wartende.length * 2 > mitPunkten.length);
  }

  function fehlBefund(b) {
    const arten = new Map();
    b.ergebnisse.forEach((r) => (r.fehlt || []).forEach((name, i) => {
      if (!arten.has(name)) arten.set(name, r.fehlt_arten[i]);
    }));
    const namen = Array.from(arten.keys());
    const eintraege = namen.map((name) => b.fehlende.find((f) => f.kennzeichen === name));
    const anders = eintraege.filter((f) => f.abweichung !== null);
    const abweichungen = new Map(anders.map((f) => [f.kennzeichen, f.abweichung]));
    const teile = namen.map((name) => arten.get(name) + ' ' + name);
    const eins = teile.length === 1;
    return {
      namen: namen,
      fehltTeile: teile,
      fehlt: teile.length === 0 ? null : (eins ? 'Im Plan fehlt: ' : 'Im Plan fehlen: ') + aufzaehlung(teile) +
        (eins ? ' (so nennt es die Aufgabe).' : ' (so nennt die Aufgabe sie).'),
      hinweise: anders.map((f) => ({ text: f.abweichung, bauteile: f.bauteile })).concat(vermutungen(eintraege)),
      ursachen: b.ergebnisse.map((r) => ursacheVon(r, abweichungen)),
      sperre: gesperrtDurchFehlendes(b) ? SPERRE : null,
    };
  }

  /** Platz für die Sätze zu fehlenden Betriebsmitteln: höchstens die Hälfte, damit für den Rest Platz bleibt. */
  const KOPF_PLATZ = TEXT_PLATZ / 2;
  /** Platz für den Satz, wie viele Hinweise fehlen. */
  const REST_PLATZ = ' (99 weitere Hinweise)'.length;

  /** Der Anfang der Rückmeldung zu fehlenden Betriebsmitteln ('' ohne): der Satz dazu, die Hinweise, die Folge. */
  function kopfText(befund) {
    if (befund.fehlt === null) return '';
    const platz = KOPF_PLATZ - (befund.sperre === null ? 0 : befund.sperre.length + 1);
    const eins = befund.fehltTeile.length === 1;
    const fehlt = befund.fehlt.length <= platz ? befund.fehlt : satzMitListe(eins ? 'Im Plan fehlt: ' : 'Im Plan fehlen: ',
      befund.fehltTeile, ', ', eins ? ' (so nennt es die Aufgabe).' : ' (so nennt die Aufgabe sie).', platz);
    const texte = [fehlt];
    let belegt = fehlt.length;
    const hinweise = befund.hinweise.map((h) => h.text);
    let n = 0;
    while (n < hinweise.length && belegt + 1 + hinweise[n].length + (n < hinweise.length - 1 ? REST_PLATZ : 0) <= platz) {
      texte.push(hinweise[n]);
      belegt += 1 + hinweise[n].length;
      n++;
    }
    const uebrig = hinweise.length - n;
    if (uebrig > 0) texte.push('(' + uebrig + (uebrig === 1 ? ' weiterer Hinweis)' : ' weitere Hinweise)'));
    if (befund.sperre !== null) texte.push(befund.sperre);
    return texte.join(' ');
  }

  /**
   * Die Sätze der Rückmeldung als { anfang, teile, trenner, ende, ablauf }, in der Reihenfolge ihrer Wichtigkeit; leere fehlen.
   * `ablauf`: Die Teile sind Schritte, von denen der letzte zählt.
   */
  function rueckmeldungsSaetze(b) {
    // Eine Zeile ohne Punkte, von der eine andere abhängt, kostet mittelbar Punkte und steht deshalb mit.
    const gebraucht = new Set(b.ergebnisse.map((r) => r.grund_id).filter((id) => id !== undefined));
    const zaehlend = b.ergebnisse.filter((r, k) => k > 0 && !r.erfuellt && (r.punkte > 0 || gebraucht.has(r.id)));
    const verletzt = zaehlend.filter((r) => !r.offen);
    const mitVerstoss = (r) => r.art === 'form' && r.verstoesse.length > 0;
    const verstoesseDer = (gehoertDazu) => [].concat(...verletzt.filter((r) => mitVerstoss(r) && gehoertDazu(r.regel))
      .map((r) => r.verstoesse.map((v) => mitPunkt(v.text))));
    // Was am Aufbau fehlt oder falsch ist, steht unter dem Namen seiner Regel, die Beschriftung unter „Formfehler“.
    const eigene = ['absicherung', 'motorschutz', 'geraeteart', 'zuordnung'];
    // Eine Anforderung, die ein fehlendes Betriebsmittel nennt, ist nicht prüfbar, und ein Gegenbeispiel zu ihr sagt nichts.
    const unpruefbar = (r) => Array.isArray(r.fehlt) && r.fehlt.length > 0;
    const genannt = (liste) => liste.map((r) => '„' + ohnePunkt(r) + '“');
    const beispiel = verletzt.filter((r) => Array.isArray(r.gegenbeispiel) && !unpruefbar(r))[0];
    const gruende = verletzt.filter((r) => r.art === 'erreichbar' && r.grund !== undefined).map((r) => r.grund);
    const saetze = [
      { anfang: 'Noch nicht nachgerechnet, dafür gibt es noch keine Punkte: ', teile: genannt(zaehlend.filter((r) => r.offen)), trenner: ', ', ende: '.' },
      { anfang: 'Nicht prüfbar, weil dafür im Plan etwas fehlt: ', teile: genannt(verletzt.filter(unpruefbar)), trenner: ', ', ende: '.' },
      { anfang: 'Nicht erfüllt: ', teile: genannt(verletzt.filter((r) => !mitVerstoss(r) && !unpruefbar(r))), trenner: ', ', ende: '.' },
      { anfang: '', teile: gruende.filter((g, i) => gruende.indexOf(g) === i), trenner: ' ', ende: '' },
    ].concat(eigene.map((regel) => (
      { anfang: REGELNAMEN[regel] + ': ', teile: verstoesseDer((r) => r === regel), trenner: ' ', ende: '' }
    ))).concat([
      { anfang: 'Formfehler: ', teile: verstoesseDer((r) => eigene.indexOf(r) < 0), trenner: ' ', ende: '' },
    ]);
    if (beispiel) saetze.push({ anfang: 'Gegenbeispiel zu „' + ohnePunkt(beispiel) + '“: ', teile: beispiel.gegenbeispiel, trenner: '; ', ende: '.', ablauf: true });
    return saetze.filter((x) => x.teile.length > 0);
  }

  /**
   * Die Rückmeldung als Text: vorn, was dem Plan an Betriebsmitteln fehlt (kopfText), dann, was nicht erfüllt ist, soweit es
   * Punkte kostet (die Punkte zeigt Maxima selbst), die Verstöße gegen die Formregeln mit dem Bauteil, das sie nennen, und ein
   * Gegenbeispiel. Es sind höchstens TEXT_PLATZ Zeichen; nach dem Kopf bekommt jeder Satz gleich viel vom Rest, was ein Satz
   * nicht braucht, bleibt für die folgenden.
   */
  function rueckmeldungsText(b) {
    if (!b.gueltig) return 'Die Lösung kann nicht geprüft werden: ' + b.fehler.join(' ');
    if (b.schwingt) return b.ergebnisse[0].text;
    const saetze = rueckmeldungsSaetze(b);
    const kopf = kopfText(fehlBefund(b));
    const texte = kopf === '' ? [] : [kopf];
    let rest = TEXT_PLATZ - (kopf === '' ? 0 : kopf.length + 1);
    saetze.forEach((x, i) => {
      const platz = Math.floor(rest / (saetze.length - i));
      const satz = (x.ablauf ? satzMitAblauf : satzMitListe)(x.anfang, x.teile, x.trenner, x.ende, platz);
      texte.push(satz);
      rest -= satz.length + 1;
    });
    return texte.join(' ');
  }

  function auswertungText(aufgabe, bericht, fingerabdruck, kennung, schluessel) {
    const punkte = bericht.gueltig ? bericht.punkte : 0;
    const mitText = istObjekt(aufgabe.anzeige) && aufgabe.anzeige.feedback === true;
    const text = mitText ? ElektroAuswertung.bereinigeText(rueckmeldungsText(bericht)) : '';
    return ElektroAuswertung.formatiere(
      punkte, ElektroAuswertung.kennzeichen(schluessel, kennung, fingerabdruck, punkte, text), text
    );
  }

  function auswerter(aufgabe, kennung, schluessel, optionen) {
    const daten = aufgabeDaten(aufgabe);
    if (daten.fehler !== undefined) return { fehler: daten.fehler };
    const o = optionen || {};
    const budget = o.budgetMs !== undefined ? o.budgetMs : AM_STUECK_MS;
    const stueck = o.stueckMs || 20;
    // Die Uhr teilt nur die Scheiben ein; über Punkte entscheidet sie nie.
    const jetzt = o.jetzt || (typeof performance !== 'undefined' && performance.now ? () => performance.now() : null);
    const warte = o.warte || (typeof setTimeout === 'function' ? (f) => setTimeout(f, 0) : null);
    let lauf = 0;
    return {
      aendere(schaltung, schreibe, scheitere) {
        const abdruck = fingerabdruck(schaltung);
        if (!Array.isArray(abdruck)) return abdruck;
        const meins = ++lauf;
        const befristet = jetzt !== null && warte !== null;
        const bis = befristet ? jetzt() + budget : 0;
        const suche = starteBewertung(aufgabe, schaltung, { daten: daten });
        const gib = (b) => schreibe(JSON.stringify(abdruck), auswertungText(aufgabe, b, abdruck, kennung, schluessel));
        if (!befristet) {
          suche.laufe();
          gib(suche.bericht);
          return null;
        }
        if (suche.laufe(bis, jetzt)) {
          gib(suche.bericht);
          return null;
        }
        // Der Plan ist gespeichert, auch wenn jemand abgibt, bevor alles nachgerechnet ist.
        gib(suche.vorlaeufig());
        const weiter = () => {
          if (meins !== lauf) return;
          try {
            if (suche.laufe(jetzt() + stueck, jetzt)) gib(suche.bericht);
            else warte(weiter);
          } catch (fehler) {
            if (!scheitere) throw fehler;
            scheitere(fehler);
          }
        };
        warte(weiter);
        return null;
      },
    };
  }

  // ------------------------------------------------------------------
  // Zwei Pläne im Verhalten vergleichen
  // ------------------------------------------------------------------
  /**
   * Was der Vergleich an jedem Schritt sieht: die Größe jedes Betriebsmittels der Aufgabe, das eine hat, der Kurzschluss und jede
   * Funktion, die es für die Art gibt. Die Anforderungen der Aufgabe bestimmen es nicht: Der Vergleich soll sagen, ob sich
   * ein Plan anders verhält, auch wo die jetzigen Anforderungen nicht hinsehen.
   */
  function vergleichsSlots(daten) {
    const slots = daten.betriebsmittel.filter((b) => hatGroesse(b.art)).map((b) => ({ wie: 'wert', kennzeichen: b.kennzeichen, art: b.art }));
    slots.push({ wie: 'kurzschluss', kennzeichen: KURZSCHLUSS, art: null });
    daten.betriebsmittel.forEach((b) => {
      Object.keys(FUNKTIONEN).forEach((f) => {
        if (FUNKTIONEN[f].indexOf(b.art) >= 0) slots.push({ wie: f, kennzeichen: b.kennzeichen, art: b.art });
      });
    });
    return slots;
  }

  function bitVon(zahl, stelle) {
    return Math.floor(zahl / Math.pow(2, stelle)) % 2 === 1;
  }

  /** Ein Plan für den Vergleich: seine Maschine, seine Schalter und die Startzustände zu allen Stellungen davon. */
  function vergleichsSeite(daten, aufgabe, schaltung) {
    const anlage = PlanSim.uebersetze(aufgabe, schaltung);
    const m = maschine(daten, anlage);
    const schalter = startSchalter(m.quellenListe);
    return {
      anlage: anlage,
      m: m,
      schalter: schalter,
      fremdeSchalter: schalter.filter((q) => q.fremd),
      fremde: m.quellenListe.filter((q) => q.fremd),
      starts: startErgebnisse(anlage, schalter).map((r) => neueSchar(m, [r])),
    };
  }

  // Der Vergleich folgt je Plan nicht einem Zustand, sondern allen, in denen er nach dem bisher Gesehenen sein kann (einer
  // Schar): Bei einem Wettlauf weiß niemand, welcher eintritt, bis er sich zeigt. Eine Schar ist { zustaende, schwingt,
  // offen }. `schwingt`: Der Plan kann bei diesem Schritt auch schwingen. `offen`: Der Schritt lässt Verschiedenes zu sehen
  // zu; dann trennt sie als Nächstes ein Ereignis { wahl: i } nach dem, was zu sehen ist, und danach geht jeder Teil für sich weiter.
  // Sähen die Pläne nur nach jedem Schritt dieselbe Auswahl, gälten auch Pläne als gleich, bei denen auf denselben Endstand
  // Verschiedenes folgt.
  function klassenVon(m, zustaende) {
    const klassen = new Map();
    zustaende.forEach((z) => {
      const vektor = m.beobachte(z);
      const s = vektor.join('');
      if (!klassen.has(s)) klassen.set(s, { vektor: vektor, zustaende: [] });
      klassen.get(s).zustaende.push(z);
    });
    return Array.from(klassen.keys()).sort().map((s) => klassen.get(s));
  }

  /** Die Schar aus Ergebnissen von PlanSim, null, wenn der Plan in jedem Fall schwingt (oder ein Schritt zu groß ist, siehe maschine). */
  function neueSchar(m, ergebnisse) {
    const nachSchluessel = new Map();
    ergebnisse.forEach(m.merkeZuGross);
    ergebnisse.forEach((r) => r.endstaende.forEach((a) => {
      const s = m.schluessel(a.zustand);
      if (!nachSchluessel.has(s)) nachSchluessel.set(s, a.zustand);
    }));
    if (nachSchluessel.size === 0 && ergebnisse.every((r) => r.zuGross || r.schwingen.immer)) return null;
    const zustaende = Array.from(nachSchluessel.keys()).sort().map((s) => nachSchluessel.get(s));
    const schwingt = ergebnisse.some((r) => r.schwingen !== null);
    return { zustaende: zustaende, schwingt: schwingt, offen: schwingt || klassenVon(m, zustaende).length > 1 };
  }

  function beobachteSchar(m, schar) {
    const klassen = klassenVon(m, schar.zustaende);
    return [schar.schwingt ? 1 : 0, klassen.length].concat(...klassen.map((k) => k.vektor));
  }

  /**
   * Die Maschine eines Plans für ElektroErkundung.vergleiche. Ihre Ereignisse haben keine Plätze der Anlage, sondern
   * Nummern der gemeinsamen Zählung (`versatz` schiebt die fremden Quellen dieses Plans hinter die des anderen) und bei
   * einer fremden Quelle die Seite: So heißt dasselbe Ereignis in beiden Maschinen gleich, und ein fremdes gibt es nur in einer.
   */
  function vergleichsMaschine(daten, s, seite, versatz, starts) {
    const kanonisch = ElektroErkundung.kanonisch;
    const uebersetze = (e) => {
      if (e.q <= daten.quellen.length) return { q: e.q, art: e.art, wert: e.wert };
      return { q: e.q + versatz, art: e.art, wert: e.wert, seite: seite };
    };
    return {
      quellen: daten.quellen.map((q) => ({ kennzeichen: q.kennzeichen, art: q.art, ort: q.ort })),
      starts: starts,
      moegliche: (schar) => {
        if (schar.offen) return klassenVon(s.m, schar.zustaende).map((k, i) => ({ wahl: i }));
        const nachText = new Map();
        schar.zustaende.forEach((z) => s.m.betaetigungen(z).map(uebersetze).forEach((e) => nachText.set(kanonisch(e), e)));
        return Array.from(nachText.values());
      },
      // Ein Ereignis, das nur ein Teil der Zustände kennt (eine Zeit, die nur dort läuft), lässt die übrigen, wo sie sind: Es
      // kommt dort nicht vor, sagt aber nicht, dass der Plan nicht dort steht.
      schritt: (schar, e) => {
        if (e.wahl !== undefined) {
          return { zustaende: klassenVon(s.m, schar.zustaende)[e.wahl].zustaende, schwingt: false, offen: false };
        }
        const ergebnisse = [];
        schar.zustaende.forEach((z) => {
          const eigenes = s.m.betaetigungen(z).find((x) => kanonisch(uebersetze(x)) === kanonisch(e));
          ergebnisse.push(eigenes !== undefined ? s.m.ergebnis(z, eigenes) : { endstaende: [{ zustand: z }], schwingen: null, zuGross: false });
        });
        return neueSchar(s.m, ergebnisse);
      },
      schluessel: (schar) => (schar.schwingt ? '~' : '') + (schar.offen ? '?' : '') + schar.zustaende.map((z) => s.m.schluessel(z)).join('&'),
      beobachte: (schar) => beobachteSchar(s.m, schar),
    };
  }

  /**
   * Spielt die Ereignisse einer Spur auf einer Seite nach und liefert die Schar am Ende; ein Ereignis, das sie nicht kennt,
   * ändert dort nichts.
   */
  function spieleVergleichsSeite(w, start, ablauf) {
    const kanonisch = ElektroErkundung.kanonisch;
    let z = start;
    ablauf.forEach((e) => {
      if (z !== null && w.moegliche(z).some((x) => kanonisch(x) === kanonisch(e))) z = w.schritt(z, e);
    });
    return z;
  }

  /** Was ein Plan nach dem Ablauf zeigt; bei mehreren möglichen Endständen alle, jeder in Anführungszeichen, denn er kann selbst eine Aufzählung sein. */
  function vergleichsZustandText(s, schar) {
    if (schar === null) return 'Der Plan schwingt';
    const texte = [];
    schar.zustaende.forEach((z) => {
      const text = zustandText(s.anlage, ohneFehler(PlanSim.anzeige(s.anlage, z)));
      if (texte.indexOf(text) < 0) texte.push(text);
    });
    if (schar.schwingt) texte.push('der Plan schwingt');
    return texte.length === 1 ? texte[0] : 'je nachdem, was zuerst schaltet: ' + texte.map((t) => '„' + t + '“').join(' oder ');
  }

  function groesseText(slot) {
    if (slot.wie === 'kurzschluss') return 'Kurzschluss';
    if (slot.wie !== 'wert') return slot.wie + '(' + slot.kennzeichen + ')';
    if (slot.art === 'leuchte') return slot.kennzeichen + ' leuchtet';
    if (slot.art === 'motor3' || slot.art === 'motor6') return slot.kennzeichen + ' läuft';
    const ort = ortDerArt(slot.art);
    if (ort === 'bet') return slot.kennzeichen + ' betätigt';
    if (ort === 'ausg') return slot.kennzeichen + ' ausgelöst';
    return slot.kennzeichen + ' angezogen';
  }

  /** Die Größen, in denen sich beide Pläne nach dem Ablauf unterscheiden, als Sätze; `a` und `b` sind die Scharen beider. */
  function unterschiedeText(slots, seiteA, a, seiteB, b) {
    if (a === null || b === null) {
      const wer = (a === null ? 'Der bisherige' : 'Der neue') + ' Plan schwingt';
      return [(a === null ? b : a).schwingt ? wer + ' immer, der andere kann auch zur Ruhe kommen.' : wer + ', der andere nicht.'];
    }
    const texte = [];
    if (a.schwingt !== b.schwingt) texte.push((a.schwingt ? 'Der bisherige' : 'Der neue') + ' Plan kann schwingen, der andere nicht.');
    const werte = (s, schar, k) => {
      const klassen = klassenVon(s.m, schar.zustaende);
      const wert = (v, wort) => (klassen.some((x) => x.vektor[k] === v) ? [wort] : []);
      return wert(1, 'ja').concat(wert(0, 'nein')).join(' oder ');
    };
    slots.forEach((slot, k) => {
      const bisher = werte(seiteA, a, k);
      const neu = werte(seiteB, b, k);
      if (bisher !== neu) texte.push(groesseText(slot) + ': bisher ' + bisher + ', neu ' + neu);
    });
    return texte.length > 0 ? texte : ['Je nachdem, was zuerst schaltet, sind andere Zusammenstellungen möglich.'];
  }

  /** Die Quellen beider Pläne in einer Zählung ab 1: die der Aufgabe, die fremden des ersten, die fremden des zweiten. */
  function gemeinsameQuellen(daten, a, b) {
    const liste = a.m.quellenListe.slice(0, daten.quellen.length)
      .concat(a.fremde.map((q) => Object.assign({}, q, { seite: 'A' })), b.fremde.map((q) => Object.assign({}, q, { seite: 'B' })));
    return liste.map((q, i) => Object.assign({}, q, { nr: i + 1 }));
  }

  /**
   * Die Folge in Worten: das Einschalten und je Schritt der Satz wie bei einem Gegenbeispiel, dazu bei einer fremden Quelle,
   * in welchem Plan es sie gibt, und nach einem Wettlauf, welcher Endstand gemeint ist (`endstandText(i)` nach dem Ereignis i).
   */
  function vergleichsFolge(quellenListe, spur, an, endstandText) {
    const gedrueckt = new Map();
    const folge = [einschaltenText({ startQuellen: () => an.map((nr) => quellenListe[nr - 1]) }, 0)];
    spur.ablauf.forEach((e, i) => {
      if (e.wahl !== undefined) {
        folge[folge.length - 1] += ' (dabei: ' + endstandText(i) + ')';
        return;
      }
      const seite = quellenListe[e.q - 1].seite;
      const zusatz = seite === undefined ? '' : ' (nur im ' + (seite === 'A' ? 'bisherigen' : 'neuen') + ' Plan)';
      folge.push(schrittText({ quellenListe: quellenListe }, spur.ablauf, i, gedrueckt) + zusatz);
    });
    return folge;
  }

  /** Die Zeiten der Zeitrelais eines Plans als Text. */
  function relaisZeiten(anlage) {
    return ElektroErkundung.kanonisch(anlage.betriebsmittel
      .filter((bm) => !bm.abwesend && ortDerArt(bm.art) === 'zeit')
      .map((bm) => bm.name + '=' + relaisZeit(anlage, bm))
      .sort());
  }

  /** Der Fingerabdruck ohne die Lage der Symbole und Leitungen: Verschoben ist ein Plan derselbe. */
  function fingerabdruckOhneLage(schaltung) {
    const ohne = (liste, felder) => liste.map((e) => {
      const kopie = Object.assign({}, e);
      felder.forEach((f) => delete kopie[f]);
      return kopie;
    });
    return fingerabdruck({
      bauteile: ohne(schaltung.bauteile, ['x', 'y', 'dreh', 'lage']),
      leitungen: ohne(schaltung.leitungen, ['punkte']),
    }).join();
  }

  /** Die Netze eines Plans als Text: welche Anschlüsse und Schienen zusammenhängen, ohne die Lage der Leitungen. */
  function netzBild(schaltung) {
    const n = PlanSim.netze(schaltung);
    const netze = new Map();
    const sammle = (art, feld) => Object.keys(feld).forEach((k) => {
      if (!netze.has(feld[k])) netze.set(feld[k], []);
      netze.get(feld[k]).push(art + k);
    });
    sammle('A', n.anschluss);
    sammle('S', n.schiene);
    return ElektroErkundung.kanonisch(Array.from(netze.values()).map((netz) => netz.sort()).sort());
  }

  /**
   * Warum sich zwei Pläne nicht vergleichen lassen, weil es auf Dauern ankommt, sonst null: Die Produktsuche kennt keine
   * Dauern, gleich hieße bei ihr nicht gleich.
   */
  function zeitHindernis(daten, aufgabe, schaltungA, schaltungB) {
    const a = PlanSim.uebersetze(aufgabe, schaltungA);
    const b = PlanSim.uebersetze(aufgabe, schaltungB);
    if (hatInnereZeit(a) || hatInnereZeit(b)) return 'Mit Zeitbausteinen lässt sich das Verhalten zweier Pläne nicht vergleichen.';
    const mitDauer = daten.zeitbausteine || daten.zeilen.some((z) => z.art === 'zeitablauf');
    return mitDauer && relaisZeiten(a) !== relaisZeiten(b)
      ? 'Die Zeitrelais haben verschiedene Zeiten, und der Vergleich rechnet keine Dauern.' : null;
  }

  function vergleiche(aufgabe, schaltungA, schaltungB, optionen) {
    const gelesen = aufgabeDaten(aufgabe);
    if (gelesen.fehler !== undefined) return { fehler: gelesen.fehler };
    const daten = Object.assign({}, gelesen, { slots: vergleichsSlots(gelesen) });
    const grenze = optionen && Number.isInteger(optionen.grenze) ? optionen.grenze : GRENZE;
    const unbestimmt = (grund) => ({ ergebnis: 'unbestimmt', grund: grund });
    const fehlerA = PlanSim.uebersetze(aufgabe, schaltungA).fehler;
    const fehlerB = PlanSim.uebersetze(aufgabe, schaltungB).fehler;
    if (fehlerA.length > 0) return unbestimmt('Der bisherige Plan ist ungültig: ' + fehlerA.join(' '));
    if (fehlerB.length > 0) return unbestimmt('Der neue Plan ist ungültig: ' + fehlerB.join(' '));
    const hindernis = zeitHindernis(gelesen, aufgabe, schaltungA, schaltungB);
    if (hindernis !== null) {
      // Alles, was die Bewertung liest, ist gleich, auch die Netze, die die Wege der Leitungen bilden: Dann verhalten sie
      // sich gleich.
      const gleich = fingerabdruckOhneLage(schaltungA) === fingerabdruckOhneLage(schaltungB) &&
        netzBild(schaltungA) === netzBild(schaltungB);
      return gleich ? { ergebnis: 'gleich', zustaende: 0 } : unbestimmt(hindernis);
    }
    const a = vergleichsSeite(daten, aufgabe, schaltungA);
    const b = vergleichsSeite(daten, aufgabe, schaltungB);
    // Zu den Startstellungen hinter der, die zu groß ist, gibt es keine Schar.
    if (a.m.zuGross() || b.m.zuGross()) return unbestimmt(SCHRITT_ZU_GROSS);
    const zuViele = [a, b].find((s) => s.m.quellenListe.length > MAX_QUELLEN);
    if (zuViele !== undefined) return unbestimmt(meldungZuVieleQuellen(zuViele.m.quellenListe));
    // Die Schalter der Aufgabe stehen in beiden Plänen gleich, die fremden Schalter jedes Plans für sich: Startnummer n
    // ist die Stellung der Schalter der Aufgabe (niedrigste Stellen), danach die fremden Schalter von a, dann die von b.
    const aufgabenSchalter = daten.quellen.map((q, i) => i + 1).filter((nr) => SCHALTEND.indexOf(daten.quellen[nr - 1].art) >= 0);
    const nAufgabe = Math.pow(2, aufgabenSchalter.length);
    const nFremdA = Math.pow(2, a.fremdeSchalter.length);
    const nFremdB = Math.pow(2, b.fremdeSchalter.length);
    const anzahlStarts = nAufgabe * nFremdA * nFremdB;
    if (anzahlStarts > grenze) return unbestimmt('Die Zahl der Stellungen der Schalter ist größer als ' + grenze + '.');
    const stellungen = (n) => {
      const rest = Math.floor(n / nAufgabe);
      return { c: n % nAufgabe, fa: rest % nFremdA, fb: Math.floor(rest / nFremdA) };
    };
    const startVon = (s, c, f) => {
      let k = 0;
      s.schalter.forEach((q, j) => {
        const an = q.fremd ? bitVon(f, s.fremdeSchalter.indexOf(q)) : bitVon(c, aufgabenSchalter.indexOf(q.nr));
        if (an) k += Math.pow(2, j);
      });
      return s.starts[k];
    };
    const startListe = (nimm) => {
      const liste = [];
      for (let n = 0; n < anzahlStarts; n++) liste.push(nimm(stellungen(n)));
      return liste;
    };
    const wa = vergleichsMaschine(daten, a, 'A', 0, () => startListe((x) => startVon(a, x.c, x.fa)));
    const wb = vergleichsMaschine(daten, b, 'B', a.fremde.length, () => startListe((x) => startVon(b, x.c, x.fb)));
    const suche = ElektroErkundung.vergleiche(wa, wb, grenze);
    suche.laufe();
    if (a.m.zuGross() || b.m.zuGross()) return unbestimmt(SCHRITT_ZU_GROSS);
    const ergebnis = suche.ergebnis;
    if (ergebnis.ergebnis === 'gleich') return { ergebnis: 'gleich', zustaende: ergebnis.zustaende };
    if (ergebnis.ergebnis === 'unbestimmt') return unbestimmt('Die Suche erreichte die Grenze von ' + grenze + ' Zuständen.');
    const spur = ergebnis.spur;
    const x = stellungen(spur.startNr);
    const nT = daten.quellen.length;
    const an = aufgabenSchalter.filter((nr, j) => bitVon(x.c, j))
      .concat(a.fremdeSchalter.filter((q, j) => bitVon(x.fa, j)).map((q) => nT + 1 + a.fremde.indexOf(q)))
      .concat(b.fremdeSchalter.filter((q, j) => bitVon(x.fb, j)).map((q) => nT + a.fremde.length + 1 + b.fremde.indexOf(q)));
    const quellenListe = gemeinsameQuellen(daten, a, b);
    const endeA = spieleVergleichsSeite(wa, spur.startA, spur.ablauf);
    const endeB = spieleVergleichsSeite(wb, spur.startB, spur.ablauf);
    const endstandText = (i) => vergleichsZustandText(a, spieleVergleichsSeite(wa, spur.startA, spur.ablauf.slice(0, i + 1)));
    return {
      ergebnis: 'verschieden',
      zustaende: ergebnis.zustaende,
      folge: vergleichsFolge(quellenListe, spur, an, endstandText),
      alt: vergleichsZustandText(a, endeA),
      neu: vergleichsZustandText(b, endeB),
      unterschiede: unterschiedeText(daten.slots, a, endeA, b, endeB),
      quellen: quellenDesBerichts(quellenListe),
      start: an,
      ablauf: spur.ablauf.filter((e) => e.wahl === undefined).map((e) => [e.q, e.wert]),
    };
  }

  /** Für die Kerntests: alle Abläufe nachgerechnet, auch wenn die Zustandssuche den Plan schwingen sieht. */
  function alleAblaeufe(aufgabe, schaltung) {
    const stand = ablaeufeInStuecken(aufgabeDaten(aufgabe), PlanSim.uebersetze(aufgabe, schaltung), true);
    stand.weiter(() => false);
    return stand.ergebnisse.filter((x) => x !== null);
  }

  return {
    intern: { ablaeufe: alleAblaeufe },
    GRENZE, MAX_QUELLEN, pruefeAufgabe, offeneEntscheidungen, quellen, aufgabeDaten, steigende, starteBewertung, bericht, teilloesungen, formregeln,
    zuordnung, musterregeln, kombinierbareArten, fingerabdruck, zeitmutationen,
    fehlBefund, auswertungText, auswerter, vergleiche,
  };
});
