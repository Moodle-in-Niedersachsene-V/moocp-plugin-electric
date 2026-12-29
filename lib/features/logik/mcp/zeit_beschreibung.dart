/// Zeitbausteine und Anforderungen der Art `zeitablauf`, wie beide Werkzeugsätze
/// sie beschreiben. Sie steht je Satz nur beim Prüfen, weil jede Beschreibung
/// bei jeder Benutzung mitgeladen wird.
library;

const zeitBeschreibung =
    'LOGO!-Zeitbausteine gibt es nur mit zeitbausteine: true. Baustein '
    '{id, typ, ein, par}, Zeiten in ms (Raster 10 ms, höchstens 99 h 59 min): '
    'EAV Ein-/Ausschaltverzögerung, ein [Trg], par {th, tl}; ZUFALL '
    'Zufallsgenerator, [En], {th, tl}; TAKT Impulsgeber, [En, Inv], '
    '{th, tl} je ab 100; TREPPE Treppenlichtschalter, [Trg], {t, tv, tvl}; '
    'KOMFORT Komfortschalter, [Trg, R], {t, tl, tv, tvl} mit tl < t; bei '
    'beiden t ab 100, tvl <= tv <= t (Vorwarnzeit, Vorwarndauer; 0: ohne '
    'Vorwarnung); WOCHE Wochenschaltuhr, ein [], {nocken: [3 × null oder '
    '{tage: [1 (Mo) bis 7], ein: "HH:MM"|null, aus: "HH:MM"|null}], impuls}; '
    'JAHR Jahresschaltuhr, ein [], {ein, aus: "JJJJ-MM-TT", jaehrlich, '
    'monatlich, impuls}; monatlich nur mit jaehrlich, es zählen dann nur Tag '
    'und Jahr der Daten. '
    'Anforderung „zeitablauf“ (ohne ausdruck): {id, art, punkte, text?, '
    'setzt_voraus?, beginn: "JJJJ-MM-TTTHH:MM:SS" (Uhr beim Einschalten), '
    'ein?: [beim Einschalten betätigt], ablauf: [{bei: Sekunden seit dem '
    'Einschalten, ein?: [betätigen], aus?: [loslassen], uhr?: Uhr stellen}], '
    'erwartet: [{von, bis, gilt: Ausdruck ohne vorher/steigt/faellt, '
    'einmal?}]}. gilt muss in jedem Augenblick von [von, bis) gelten, mit '
    'einmal: true genügt einer (Impulse). Um jede Umschaltzeit eine Lücke '
    'lassen. Beispiel (S1 gedrückt, E1 läuft nach dem Loslassen 60 s nach): '
    '{"id":"nachlauf","art":"zeitablauf","punkte":3,'
    '"beginn":"2026-03-02T12:00:00","ablauf":[{"bei":1,"ein":["S1"]},'
    '{"bei":2,"aus":["S1"]}],"erwartet":[{"von":1,"bis":61.5,"gilt":"E1"},'
    '{"von":62.5,"bis":70,"gilt":"nicht E1"}]}. Mit zeitbausteine ist beginn '
    'Pflicht und „erreichbar“ nicht erlaubt.';
