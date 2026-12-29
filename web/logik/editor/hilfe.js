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
    EAV: {
      titel: 'Ein-/Ausschaltverzögerung',
      kurz: 'Bleibt Trg 1, wird der Ausgang nach der Zeit TH 1. Geht Trg auf 0 und bleibt dort, wird er nach der Zeit TL wieder 0. Wechselt Trg vor Ablauf einer Zeit zurück, bricht sie ab. Eine Zeit 0 wirkt sofort.',
      anschluesse: [['Trg', 'Auslöser'], ['Ausgang', 'verzögert ein und verzögert aus']],
    },
    WOCHE: {
      titel: 'Wochenschaltuhr',
      kurz: 'Schaltet an gewählten Wochentagen zur Einschaltzeit ein und zur Ausschaltzeit aus. Es gibt drei Nocken mit eigenen Tagen und Zeiten. Überlappen sich Nocken, schaltet die erste Ausschaltzeit aus: Bei Montag 8 bis 12 Uhr und Montag 9 bis 10 Uhr ist der Ausgang ab 10 Uhr 0. In derselben Minute gilt Nocken 3 vor 2 und 2 vor 1; hat ein Nocken dieselbe Ein- und Ausschaltzeit, gilt Aus. Ein- und Ausschalten gelten nur an den gewählten Tagen: Bei Montag bis Freitag, ein 22:00, aus 06:00, bleibt der Ausgang von Freitagabend bis Montag 06:00 eingeschaltet, weil Samstag und Sonntag nicht gewählt sind. Mit „Impulsausgabe“ ist der Ausgang zur Einschaltzeit nur kurz 1.',
      anschluesse: [['Ausgang', '1 zwischen Einschalt- und Ausschaltzeit']],
    },
    JAHR: {
      titel: 'Jahresschaltuhr',
      kurz: 'Schaltet um 00:00 Uhr am Ein-Datum ein und am Aus-Datum aus; am Aus-Datum ist der Ausgang schon aus. „jährlich“ wiederholt den Zeitraum in jedem Jahr vom Ein- bis zum Aus-Jahr; über Neujahr beginnt er zuletzt im Jahr davor. „monatlich“ schaltet in jedem Monat dieser Jahre von Tag bis Tag, die Monate der Daten zählen dann nicht. Mit „Impulsausgabe“ ist der Ausgang beim Einschalten nur kurz 1.',
      anschluesse: [['Ausgang', '1 im Zeitraum']],
    },
    KOMFORT: {
      titel: 'Komfortschalter',
      kurz: 'Ein Tipp auf Trg schaltet ein, nach der Zeit T wieder aus; ein weiterer Tipp schaltet früher aus. Bleibt Trg beim Einschalten mindestens die Zeit TL auf 1, bleibt das Licht dauerhaft an. Kurz vor dem Ende kann es für die Dauer T!L ausgehen (Vorwarnung, T! vor dem Ende).',
      anschluesse: [['Trg', 'Taster: ein, aus, Dauerlicht'], ['R', 'Rücksetzen: 1 schaltet aus, hat Vorrang'], ['Ausgang', 'Licht']],
    },
    TAKT: {
      titel: 'Asynchroner Impulsgeber',
      kurz: 'Solange En 1 ist, wechselt der Ausgang: TH lang 1, TL lang 0, und so fort, beginnend mit 1. Ist En 0, ist der Ausgang 0, und der Takt beginnt beim nächsten Mal von vorn. Inv kehrt den Takt um, solange En 1 ist.',
      anschluesse: [['En', 'Freigabe'], ['Inv', 'kehrt den Ausgang um'], ['Ausgang', 'Takt']],
    },
    ZUFALL: {
      titel: 'Zufallsgenerator',
      kurz: 'Wie die Ein-/Ausschaltverzögerung, aber die Zeit wird jedes Mal zufällig gewählt: zwischen 0 und TH beim Einschalten, zwischen 0 und TL beim Ausschalten.',
      anschluesse: [['En', 'Auslöser'], ['Ausgang', 'zufällig verzögert ein und aus']],
    },
    TREPPE: {
      titel: 'Treppenlichtschalter',
      kurz: 'Der Ausgang ist 1, sobald Trg 1 ist. Die Zeit T läuft ab dem Loslassen; danach geht das Licht aus. Kurz vor dem Ende kann es für die Dauer T!L ausgehen (Vorwarnung, T! vor dem Ende). Wird Trg während der Zeit erneut betätigt, beginnt sie beim Loslassen neu.',
      anschluesse: [['Trg', 'Taster'], ['Ausgang', 'Treppenlicht']],
    },
  };
  if (typeof module === 'object' && module.exports) module.exports = hilfe;
  else wurzel.LOGO_HILFE = hilfe;
})(typeof self !== 'undefined' ? self : this);
