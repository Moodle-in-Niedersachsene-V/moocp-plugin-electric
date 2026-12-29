/*
 * Hilfetexte zu den Bausteinen. Der Editor zeigt sie über Rechtsklick → Hilfe und im Fenster der Eigenschaften.
 *
 * Je Baustein:
 *   titel
 *   wofuer         wozu man ihn braucht, mit einem Beispiel
 *   kurz           was er tut, je Absatz ein Gedanke
 *   anschluesse    [Name, Bedeutung, Stichwort]; das Stichwort (darf fehlen) steht am Bild. „Ausgang“ steht dort rechts,
 *                  alles andere links, in der Reihenfolge der Pins
 *   einstellungen  [Name wie im Fenster der Eigenschaften, Bedeutung]
 *   diagramme      { titel, par, zeilen: [Name, Folge aus 0/1], text }; ein Kästchen ist bei Zeitfunktionen 1 Sekunde.
 *                  Ein Test rechnet sie mit der Simulation nach (test/logik/hilfe_test.dart); beim Zufallsgenerator nennt
 *                  `gezogen` die Zeiten des gezeigten Beispiels
 *   wissen         Einzelheiten, die man erst später braucht
 *
 * Die Texte sind für Lernende, die nicht gut lesen: kurze Sätze, ein Gedanke je Satz, keine Kürzel ohne Erklärung.
 * Eigene Formulierungen, nicht aus Herstellerunterlagen übernommen.
 */
(function (wurzel) {
  'use strict';
  const OFFEN = 'Ein Eingang ohne Leitung zählt nicht mit.';
  const WARNUNG = 'Die Warnung heißt: Das Licht geht kurz aus und dann wieder an. So weißt du: Gleich geht das Licht ganz aus.';
  const KEINE_WARNUNG = 'Steht T! oder T!L auf 0, gibt es keine Warnung.';
  const VORWARNZEIT = ['T! (Vorwarnzeit)', 'So lange vor dem Ende kommt die Warnung.'];
  const VORWARNDAUER = ['T!L (Vorwarndauer)', 'So lange ist das Licht bei der Warnung aus.'];
  const IMPULS = ['Impulsausgabe', 'Der Ausgang geht beim Einschalten nur ganz kurz an. An einer Lampe siehst du das nicht. Ein RS-Flipflop kann es sich merken.'];

  const hilfe = {
    I: {
      titel: 'Eingang (I)',
      wofuer: 'Ein Eingang bringt das Signal von einem Taster oder Schalter in die Schaltung.',
      kurz: [
        'Taster Schließer: Gedrückt gibt er 1. Losgelassen gibt er 0.',
        'Taster Öffner: Gedrückt gibt er 0. Losgelassen gibt er 1.',
        'Schalter: Eingeschaltet gibt er 1. Ausgeschaltet gibt er 0.',
        'Der Unterschied: Ein Taster springt beim Loslassen zurück. Ein Schalter bleibt stehen, bis du ihn wieder umschaltest.',
      ],
      anschluesse: [['Ausgang', 'das Signal vom Taster oder Schalter', 'Signal']],
    },
    Q: {
      titel: 'Ausgang (Q)',
      wofuer: 'Ein Ausgang schaltet ein Gerät. Das kann eine Lampe sein oder ein Schütz für einen Motor.',
      kurz: ['Kommt eine 1 an, ist das Gerät an.', 'Kommt eine 0 an, ist das Gerät aus.'],
      anschluesse: [['Eingang', 'schaltet das Gerät an oder aus', 'schaltet']],
    },
    M: {
      titel: 'Merker (M)',
      wofuer: 'Ein Merker hilft, wenn ein Baustein sein eigenes Ergebnis wieder lesen soll. Das nennt man Rückführung. Du brauchst sie zum Beispiel für eine Selbsthaltung mit ODER und UND.',
      kurz: [
        'Der Merker gibt sein Signal einfach weiter. Er schaltet kein Gerät.',
        'Die Leitung zurück muss über einen Merker oder einen Ausgang gehen. Ohne ihn erlaubt der Editor die Leitung nicht. Das ist bei der LOGO! auch so.',
      ],
      anschluesse: [['Eingang', 'dieses Signal gibt der Merker weiter', 'Signal'], ['Ausgang', 'das gleiche Signal für andere Bausteine', 'gleiches Signal']],
      wissen: ['Es gibt die Merker M1 bis M7.'],
    },
    AND: {
      titel: 'UND (AND)',
      wofuer: 'Für alles, was mehrere Bedingungen gleichzeitig braucht. Beispiel: Die Maschine läuft nur, wenn die Tür zu ist und du den Taster drückst.',
      kurz: ['Sind alle Eingänge 1, ist der Ausgang 1.', 'Ist nur einer davon 0, ist der Ausgang 0.'],
      anschluesse: [['Eingänge 1–4', 'die Bedingungen', 'alle nötig'], ['Ausgang', '1, wenn alle Eingänge 1 sind']],
      wissen: [OFFEN],
    },
    NAND: {
      titel: 'UND-NICHT (NAND)',
      wofuer: 'Das ist ein UND mit umgedrehtem Ausgang. Beispiel: Eine Warnlampe leuchtet, sobald eine von mehreren Türen offen ist.',
      kurz: ['Sind alle Eingänge 1, ist der Ausgang 0.', 'Ist nur einer davon 0, ist der Ausgang 1.'],
      anschluesse: [['Eingänge 1–4', 'die Bedingungen'], ['Ausgang', '0, wenn alle Eingänge 1 sind']],
      wissen: [OFFEN],
    },
    OR: {
      titel: 'ODER (OR)',
      wofuer: 'Für alles, was man von mehreren Stellen schalten kann. Beispiel: Die Klingel läutet, wenn jemand vorne oder hinten drückt.',
      kurz: ['Ist mindestens ein Eingang 1, ist der Ausgang 1.', 'Sind alle Eingänge 0, ist der Ausgang 0.'],
      anschluesse: [['Eingänge 1–4', 'die Bedingungen', 'einer genügt'], ['Ausgang', '1, wenn mindestens ein Eingang 1 ist']],
      wissen: [OFFEN],
    },
    NOR: {
      titel: 'ODER-NICHT (NOR)',
      wofuer: 'Das ist ein ODER mit umgedrehtem Ausgang. Beispiel: Eine Lampe zeigt an, dass kein Motor läuft.',
      kurz: ['Sind alle Eingänge 0, ist der Ausgang 1.', 'Ist mindestens ein Eingang 1, ist der Ausgang 0.'],
      anschluesse: [['Eingänge 1–4', 'die Bedingungen'], ['Ausgang', '1, wenn alle Eingänge 0 sind']],
      wissen: [OFFEN],
    },
    XOR: {
      titel: 'Exklusiv-ODER (XOR)',
      wofuer: 'Für „entweder das eine oder das andere“. Beispiel: Zwei Schalter schalten dieselbe Lampe. Jeder kann sie an- und ausschalten.',
      kurz: ['Sind die beiden Eingänge verschieden, ist der Ausgang 1.', 'Sind die beiden Eingänge gleich, ist der Ausgang 0.'],
      anschluesse: [['Eingang 1', 'erstes Signal'], ['Eingang 2', 'zweites Signal'], ['Ausgang', '1, wenn die Eingänge verschieden sind']],
      wissen: [OFFEN],
    },
    NOT: {
      titel: 'NICHT (NOT)',
      wofuer: 'Dreht ein Signal um. Das nennt man auch negieren. Beispiel: Eine Lampe leuchtet, wenn der Motor nicht läuft.',
      kurz: ['Ist der Eingang 1, ist der Ausgang 0.', 'Ist der Eingang 0, ist der Ausgang 1.'],
      anschluesse: [['Eingang', 'das Signal', 'Signal'], ['Ausgang', 'das umgedrehte Signal', 'umgedreht']],
      wissen: ['Es geht auch ohne diesen Baustein: Mach einen Doppelklick auf einen Anschluss an einem anderen Baustein. Der Punkt dort heißt: Das Signal wird umgedreht.'],
    },
    RS: {
      titel: 'Selbsthalterelais (RS-Flipflop)',
      wofuer: 'Dieser Baustein merkt sich etwas. Beispiel: Du drückst kurz auf „Ein“ und der Motor läuft weiter, bis jemand „Aus“ drückt.',
      kurz: [
        'Kommt an S eine 1, geht der Ausgang an. Er bleibt an, auch wenn S wieder 0 ist.',
        'Kommt an R eine 1, geht der Ausgang aus.',
        'Sind S und R beide 1, gewinnt R. Der Ausgang ist dann aus.',
      ],
      anschluesse: [['S', 'Setzen: Eine 1 schaltet den Ausgang an.', 'Setzen'], ['R', 'Rücksetzen: Eine 1 schaltet den Ausgang aus.', 'Rücksetzen'], ['Ausgang', 'bleibt an, bis R kommt', 'bleibt an']],
      diagramme: [{
        zeilen: [
          ['S', [0, 1, 0, 0, 0, 0, 1, 1, 1, 0]],
          ['R', [0, 0, 0, 0, 1, 0, 0, 1, 0, 0]],
          ['Ausgang', [0, 1, 1, 1, 0, 0, 1, 0, 1, 1]],
        ],
        text: 'S schaltet an. R schaltet aus. Rechts sind S und R kurz gleichzeitig 1: Der Ausgang geht aus. Danach ist nur noch S da: Der Ausgang geht wieder an.',
      }],
      wissen: ['Wenn die Anlage eingeschaltet wird, ist der Ausgang aus.'],
    },
    EAV: {
      titel: 'Ein-/Ausschaltverzögerung',
      wofuer: 'Für Geräte, die später angehen oder länger laufen sollen. Beispiel: Der Lüfter im Bad läuft weiter, wenn das Licht schon aus ist.',
      kurz: [
        'Trg wird 1: Die Zeit TH läuft. Danach geht der Ausgang an.',
        'Trg wird 0: Die Zeit TL läuft. Danach geht der Ausgang aus.',
        'Trg ändert sich, bevor die Zeit um ist: Die Zeit bricht ab. Der Ausgang bleibt, wie er ist.',
      ],
      anschluesse: [['Trg', 'Trigger, auf Deutsch: Auslöser. Er startet die Zeiten.', 'Auslöser'], ['Ausgang', 'geht später an und später aus']],
      einstellungen: [['TH (Einschaltzeit)', 'So lange dauert es, bis der Ausgang angeht.'], ['TL (Ausschaltzeit)', 'So lange dauert es, bis der Ausgang ausgeht.']],
      diagramme: [{
        par: { th: 2000, tl: 3000 },
        zeilen: [
          ['Trg', [0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 1, 0, 0]],
          ['Ausgang', [0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0]],
        ],
        text: 'Hier ist TH 2 Sekunden und TL 3 Sekunden. Rechts ist Trg nur 1 Sekunde lang 1. Das ist zu kurz: Der Ausgang geht nicht an.',
      }],
      wissen: ['Steht eine Zeit auf 0, schaltet der Ausgang sofort.'],
    },
    WOCHE: {
      titel: 'Wochenschaltuhr',
      wofuer: 'Schaltet an bestimmten Wochentagen zu bestimmten Uhrzeiten. Beispiel: Die Schulglocke oder das Licht im Schaufenster.',
      kurz: [
        'Du wählst Wochentage, eine Einschaltzeit und eine Ausschaltzeit.',
        'Zur Einschaltzeit geht der Ausgang an. Zur Ausschaltzeit geht er aus.',
        'So eine Schaltzeit heißt Nocken. Es gibt drei Nocken. So kannst du drei verschiedene Zeiten einstellen.',
      ],
      anschluesse: [['Ausgang', 'an von der Einschaltzeit bis zur Ausschaltzeit']],
      einstellungen: [
        ['Mo bis So', 'An diesen Tagen schaltet die Uhr.'],
        ['Einschaltzeit', 'Um diese Uhrzeit geht der Ausgang an.'],
        ['Ausschaltzeit', 'Um diese Uhrzeit geht der Ausgang aus.'],
        ['aktiv', 'Ohne diesen Haken gilt die Zeit nicht.'],
        IMPULS,
      ],
      wissen: [
        'Vorsicht über Nacht: Die Uhr schaltet auch das Ausschalten nur an den gewählten Tagen. Beispiel: Montag bis Freitag, an um 22:00, aus um 06:00. Am Samstag geht der Ausgang nicht aus. Er bleibt bis Montag um 06:00 an.',
        'Überschneiden sich zwei Nocken, schaltet die erste Ausschaltzeit aus. Beispiel: Nocken 1 geht von 8 bis 12 Uhr. Nocken 2 geht von 9 bis 10 Uhr. Dann ist der Ausgang ab 10 Uhr aus.',
        'Schalten zwei Nocken in derselben Minute, gilt der Nocken mit der höheren Nummer.',
        'Sind Einschaltzeit und Ausschaltzeit in einem Nocken gleich, gilt Aus.',
      ],
    },
    JAHR: {
      titel: 'Jahresschaltuhr',
      wofuer: 'Schaltet an bestimmten Tagen im Jahr. Beispiel: Die Heizung im Schwimmbad ist nur im Sommer an.',
      kurz: [
        'Am Ein-Datum geht der Ausgang um 00:00 Uhr an.',
        'Am Aus-Datum geht der Ausgang um 00:00 Uhr aus. An diesem Tag ist er also schon aus.',
        'Ohne Haken passiert das nur ein einziges Mal.',
      ],
      anschluesse: [['Ausgang', 'an vom Ein-Datum bis zum Aus-Datum']],
      einstellungen: [
        ['Ein-Datum', 'An diesem Tag geht der Ausgang an.'],
        ['Aus-Datum', 'An diesem Tag geht der Ausgang aus.'],
        ['jährlich', 'Die Uhr schaltet jedes Jahr. Sie beginnt im Jahr vom Ein-Datum. Sie endet im Jahr vom Aus-Datum.'],
        ['monatlich', 'Die Uhr schaltet jeden Monat. Vom Datum zählen dann nur der Tag und das Jahr. Der Monat zählt nicht.'],
        IMPULS,
      ],
      wissen: [
        'Beispiel für „monatlich“: Ein 10.01.2026, Aus 20.01.2026. Der Ausgang geht im Jahr 2026 in jedem Monat am 10. an und am 20. aus.',
        'Die Zeit darf über Neujahr gehen. Beispiel für „jährlich“: Ein 01.11.2026, Aus 01.03.2028. Der Ausgang geht im November 2026 und im November 2027 an. Im November 2028 geht er nicht mehr an.',
      ],
    },
    KOMFORT: {
      titel: 'Komfortschalter',
      wofuer: 'Für Licht mit einem Taster. Der Taster kann zwei Dinge: Licht für kurze Zeit und Licht auf Dauer. Beispiel: Das Licht im Flur.',
      kurz: [
        'Kurz drücken: Das Licht geht an. Nach der Zeit T geht es von selbst aus.',
        'Noch einmal drücken: Das Licht geht sofort aus.',
        'Lange drücken: Das Licht bleibt an, bis du wieder drückst. Das heißt Dauerlicht.',
      ],
      anschluesse: [['Trg', 'Trigger, auf Deutsch: Auslöser. Hier kommt der Taster dran.', 'Taster'], ['R', 'Rücksetzen: Eine 1 schaltet das Licht immer aus.', 'Licht aus'], ['Ausgang', 'das Licht', 'Licht']],
      einstellungen: [
        ['T (Ausschaltverzögerung)', 'So lange bleibt das Licht an. Die Zeit beginnt beim Drücken.'],
        ['TL (Dauerlicht)', 'So lange musst du für Dauerlicht drücken.'],
        VORWARNZEIT,
        VORWARNDAUER,
      ],
      diagramme: [
        {
          titel: 'Kurz drücken',
          par: { t: 6000, tl: 2000, tv: 2000, tvl: 1000 },
          zeilen: [['Trg', [0, 1, 0, 0, 0, 0, 0, 0, 0]], ['Ausgang', [0, 1, 1, 1, 1, 0, 1, 0, 0]]],
          text: 'Hier ist T 6 Sekunden. 2 Sekunden vor dem Ende kommt die Warnung. Sie dauert 1 Sekunde.',
        },
        {
          titel: 'Noch einmal drücken',
          par: { t: 6000, tl: 2000, tv: 2000, tvl: 1000 },
          zeilen: [['Trg', [0, 1, 0, 0, 1, 0, 0, 0, 0]], ['Ausgang', [0, 1, 1, 1, 0, 0, 0, 0, 0]]],
          text: 'Beim zweiten Drücken geht das Licht sofort aus.',
        },
        {
          titel: 'Lange drücken',
          par: { t: 6000, tl: 2000, tv: 2000, tvl: 1000 },
          zeilen: [['Trg', [0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 0]], ['Ausgang', [0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0]]],
          text: 'Hier ist TL 2 Sekunden. Du drückst 3 Sekunden lang. Das Licht bleibt an, bis du wieder drückst.',
        },
      ],
      wissen: [WARNUNG, KEINE_WARNUNG, 'Drückst du während der Warnung, geht das Licht ganz aus.'],
    },
    TAKT: {
      titel: 'Asynchroner Impulsgeber',
      wofuer: 'Für alles, was blinken soll. Beispiel: Eine Warnlampe.',
      kurz: [
        'En ist 1: Der Ausgang geht immer wieder an und aus.',
        'En ist 0: Der Ausgang ist aus.',
        'Wird En wieder 1, fängt der Takt von vorne an. Er beginnt immer mit „an“.',
      ],
      anschluesse: [['En', 'Enable, auf Deutsch: Freigabe. Eine 1 startet das Blinken.', 'Start'], ['Inv', 'Invertieren, auf Deutsch: umdrehen. Bei einer 1 ist alles umgekehrt: An wird aus. Aus wird an.', 'umdrehen'], ['Ausgang', 'blinkt', 'blinkt']],
      einstellungen: [['TH (Impulsdauer)', 'So lange ist der Ausgang an.'], ['TL (Pausendauer)', 'So lange ist der Ausgang aus.']],
      diagramme: [{
        par: { th: 2000, tl: 1000 },
        zeilen: [['En', [0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0]], ['Ausgang', [0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 0]]],
        text: 'Hier ist TH 2 Sekunden und TL 1 Sekunde.',
      }],
      wissen: ['Inv wirkt nur, solange En 1 ist.'],
    },
    ZUFALL: {
      titel: 'Zufallsgenerator',
      wofuer: 'Schaltet nach einer zufälligen Zeit. Beispiel: Im Urlaub geht das Licht im Haus an und aus. So sieht es aus, als wäre jemand da.',
      kurz: [
        'En wird 1: Der Ausgang geht nach einer zufälligen Zeit an.',
        'En wird 0: Der Ausgang geht nach einer zufälligen Zeit aus.',
        'En ändert sich, bevor die Zeit um ist: Die Zeit bricht ab. Der Ausgang bleibt, wie er ist.',
      ],
      anschluesse: [['En', 'Enable, auf Deutsch: Freigabe. En startet die Zeiten.', 'Start'], ['Ausgang', 'geht nach einer zufälligen Zeit an oder aus']],
      einstellungen: [['TH (höchstens)', 'So lange dauert es höchstens, bis der Ausgang angeht.'], ['TL (höchstens)', 'So lange dauert es höchstens, bis der Ausgang ausgeht.']],
      diagramme: [{
        par: { th: 4000, tl: 4000 },
        gezogen: { th: 2000, tl: 3000 },
        zeilen: [['En', [0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0]], ['Ausgang', [0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0]]],
        text: 'Das ist nur ein Beispiel. TH und TL sind hier 4 Sekunden. Es dauert 2 Sekunden bis „an“ und 3 Sekunden bis „aus“. Beim nächsten Mal sind es andere Zeiten.',
      }],
    },
    TREPPE: {
      titel: 'Treppenlichtschalter',
      wofuer: 'Für Licht, das von selbst wieder ausgeht. Beispiel: Das Licht im Treppenhaus.',
      kurz: [
        'Du drückst den Taster: Das Licht geht sofort an.',
        'Du lässt den Taster los: Jetzt läuft die Zeit T.',
        'Die Zeit ist um: Das Licht geht aus.',
        'Du drückst vorher noch einmal: Die Zeit beginnt nach dem Loslassen von vorne.',
      ],
      anschluesse: [['Trg', 'Trigger, auf Deutsch: Auslöser. Hier kommt der Taster dran.', 'Taster'], ['Ausgang', 'das Licht', 'Licht']],
      einstellungen: [['T (Ausschaltverzögerung)', 'So lange bleibt das Licht nach dem Loslassen an.'], VORWARNZEIT, VORWARNDAUER],
      diagramme: [{
        par: { t: 6000, tv: 2000, tvl: 1000 },
        zeilen: [['Trg', [0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0]], ['Ausgang', [0, 1, 1, 1, 1, 1, 1, 0, 1, 0, 0]]],
        text: 'Hier ist T 6 Sekunden. 2 Sekunden vor dem Ende kommt die Warnung. Sie dauert 1 Sekunde.',
      }],
      wissen: [WARNUNG, KEINE_WARNUNG],
    },
  };
  if (typeof module === 'object' && module.exports) module.exports = hilfe;
  else wurzel.LOGO_HILFE = hilfe;
})(typeof self !== 'undefined' ? self : this);
