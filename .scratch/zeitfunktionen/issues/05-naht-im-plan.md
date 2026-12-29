# 05 LOGO! mit Zeit im Stromlaufplan

Status: ready-for-agent
Blocked by: 02, 03
Merkmale: riskant

Grundlage: [Spezifikation](../spec.md)

## Ziel
Relais und Zeitbausteine laufen im Plan auf derselben Zeitbasis.

## Umfang
- Ändern: `web/stromlaufplan/kern/plan-sim.js`, `web/stromlaufplan/kern/plan-logo.js`, `web/stromlaufplan/editor/sim-steuerung.js`. `plan-logo.js` rechnet nur bei Programmen mit Zeitbausteinen über `LogoZeit`, sonst wie bisher.

## Abnahme
- `test/stromlaufplan/inneres_test.dart` um eine Attrappe mit Zeit ergänzen; neu `test/stromlaufplan/zeitbasis_plan_test.dart`: Relais 5 s und Verzögerung 5 s zusammen (Relais zuerst); 3 s und 5 s in beiden Zuordnungen; Kette Relais 2 s → LOGO! 3 s → Relais 4 s endet bei genau 9 s, auch wenn der einzige Takt bei 20 s kommt; Uhr vor und zurück, während beide laufen; Versorgung weg während der Laufzeit und Uhrwert nach Wiederkehr; zwei LOGO! in einem Plan.
- Zeitpunkte und Keim stehen nie im Schlüssel. Bestehende `berichte.json` bleiben gleich.

## Comments
- Aus Ticket 06: Der Planvergleich erkennt andere Zeiten nur, wenn die Prüfform des Kerns `par` enthält (`plan-logo.js` über `antwortAusNetz`).
- Aus Ticket 02: `logo-zeit.js` muss vor `plan-logo.js` geladen sein (`TYP_ZU_CODE` entsteht beim Laden). `bausteinAus` muss Parameter hinter `neg` lesen und `par` über `zahlenZuPar` herstellen. `LogoSim.einschalten` und `schritt` werfen bei Zeitbausteinen; dafür `LogoZeit` nehmen.
