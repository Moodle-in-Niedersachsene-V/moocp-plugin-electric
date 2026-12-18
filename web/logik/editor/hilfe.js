/*
 * Hilfetexte zu den Bausteinen, angezeigt im Editor über Rechtsklick → Hilfe.
 *
 * Je Baustein: kurz (ein, zwei Sätze), anschluesse (Tabelle: Anschluss,
 * Bedeutung) und optional zeitdiagramm (Signale über gleich lange Zeitschritte,
 * je Zeile Name und Folge aus 0/1). Bewusst keine Wahrheitstabellen. Eigene
 * Formulierungen, nicht aus Herstellerunterlagen übernommen.
 */
(function (wurzel) {
  'use strict';
  const offen = () => 'Ein nicht angeschlossener Eingang wirkt nicht mit, auch wenn er negiert ist.';
  const hilfe = {
    I: {
      titel: 'Eingang (I)',
      kurz: 'Ein Eingang bringt das Signal eines Tasters oder Schalters in die Schaltung. Ein Schließer liefert 1, solange er betätigt ist. Ein Öffner liefert 1, solange er nicht betätigt ist.',
      anschluesse: [['Ausgang', 'Signal des Tasters oder Schalters']],
    },
    Q: {
      titel: 'Ausgang (Q)',
      kurz: 'Ein Ausgang schaltet ein Gerät an der Anlage, zum Beispiel ein Schütz für einen Motor. Liegt am Eingang 1, ist das Gerät eingeschaltet.',
      anschluesse: [['Eingang', 'Signal, das den Ausgang schaltet']],
    },
    M: {
      titel: 'Merker (M)',
      kurz: 'Ein Merker gibt das Signal an seinem Eingang unverändert weiter, wie ein Ausgang, der kein Gerät schaltet. Man braucht ihn für eine Rückführung: Soll ein Baustein sein eigenes Ergebnis wieder lesen (zum Beispiel eine Selbsthaltung mit ODER und UND), muss die Leitung wie bei LOGO! über einen Merker oder einen Ausgang laufen. Eine direkte Rückführung lässt der Editor nicht zu. Es gibt die Merker M1 bis M7.',
      anschluesse: [['Eingang', 'Signal, das der Merker weitergibt'], ['Ausgang', 'dasselbe Signal, für andere Bausteine']],
    },
    AND: {
      titel: 'UND (AND)',
      kurz: `Der Ausgang ist 1, wenn alle Eingänge 1 sind. Sobald ein Eingang 0 ist, ist der Ausgang 0. ${offen()}`,
      anschluesse: [['Eingänge 1–4', 'Bedingungen, die alle erfüllt sein müssen'], ['Ausgang', '1, wenn alle Eingänge 1 sind']],
    },
    NAND: {
      titel: 'UND-NICHT (NAND)',
      kurz: `Wie UND, aber mit umgekehrtem Ausgang: Der Ausgang ist 0, wenn alle Eingänge 1 sind, sonst 1. ${offen()}`,
      anschluesse: [['Eingänge 1–4', 'Bedingungen'], ['Ausgang', '0, wenn alle Eingänge 1 sind, sonst 1']],
    },
    OR: {
      titel: 'ODER (OR)',
      kurz: `Der Ausgang ist 1, wenn mindestens ein Eingang 1 ist. Nur wenn alle Eingänge 0 sind, ist der Ausgang 0. ${offen()}`,
      anschluesse: [['Eingänge 1–4', 'Bedingungen, von denen eine genügt'], ['Ausgang', '1, wenn mindestens ein Eingang 1 ist']],
    },
    NOR: {
      titel: 'ODER-NICHT (NOR)',
      kurz: `Wie ODER, aber mit umgekehrtem Ausgang: Der Ausgang ist 1 nur dann, wenn alle Eingänge 0 sind. ${offen()}`,
      anschluesse: [['Eingänge 1–4', 'Bedingungen'], ['Ausgang', '1, wenn alle Eingänge 0 sind']],
    },
    XOR: {
      titel: 'Exklusiv-ODER (XOR)',
      kurz: `Der Ausgang ist 1, wenn die beiden Eingänge verschieden sind. Sind beide gleich, ist der Ausgang 0. ${offen()}`,
      anschluesse: [['Eingang 1', 'erstes Signal'], ['Eingang 2', 'zweites Signal'], ['Ausgang', '1, wenn die Eingänge verschieden sind']],
    },
    NOT: {
      titel: 'NICHT (NOT)',
      kurz: 'Der Ausgang ist immer das Gegenteil des Eingangs. Man nennt das auch Negation. Statt eines NICHT-Bausteins kann man auch einen Ein- oder Ausgang eines anderen Bausteins per Doppelklick negieren.',
      anschluesse: [['Eingang', 'Signal'], ['Ausgang', 'umgekehrtes Signal']],
    },
    RS: {
      titel: 'Selbsthalterelais (RS-Flipflop)',
      kurz: 'Das RS-Flipflop speichert. Eine 1 an S (Setzen) schaltet den Ausgang ein, und er bleibt eingeschaltet, auch wenn S wieder 0 wird. Eine 1 an R (Rücksetzen) schaltet ihn aus. Liegt an S und R gleichzeitig 1, gewinnt R: Der Ausgang ist 0. Beim Einschalten der Anlage ist der Ausgang 0.',
      anschluesse: [['S', 'Setzen: 1 schaltet den Ausgang ein'], ['R', 'Rücksetzen: 1 schaltet den Ausgang aus, hat Vorrang vor S'], ['Ausgang', 'gespeicherter Zustand']],
      // Ablauf: setzen, S los (Ausgang hält), rücksetzen, R los, setzen,
      // S und R gleichzeitig (R gewinnt), R los bei noch anliegendem S (setzt wieder), S los.
      // test/editor.test.js rechnet die Ausgangszeile mit der Simulation nach.
      zeitdiagramm: [
        ['S', [0, 1, 0, 0, 0, 0, 1, 1, 1, 0]],
        ['R', [0, 0, 0, 0, 1, 0, 0, 1, 0, 0]],
        ['Ausgang', [0, 1, 1, 1, 0, 0, 1, 0, 1, 1]],
      ],
      zeitdiagramm_text: 'S setzt, der Ausgang hält danach von selbst. R setzt zurück. Liegen S und R gleichzeitig an, ist der Ausgang 0; ist R wieder weg und S noch da, wird wieder gesetzt.',
    },
  };
  if (typeof module === 'object' && module.exports) module.exports = hilfe;
  else wurzel.LOGO_HILFE = hilfe;
})(typeof self !== 'undefined' ? self : this);
