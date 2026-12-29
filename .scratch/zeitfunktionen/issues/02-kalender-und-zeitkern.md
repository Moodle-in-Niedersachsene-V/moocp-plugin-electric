# 02 Kalender und Zeitkern

Status: ready-for-agent
Blocked by: keine
Merkmale: riskant

Grundlage: [Spezifikation](../spec.md)

## Ziel
Die sieben Bausteine rechnen als reine Funktionen im Kern.

## Umfang
- Neu: `web/gemeinsam/kern/kalender.js` (zuerst; Ticket 03 und 04 brauchen es), `web/logik/kern/logo-zeit.js`, `test/support/zeit_kern_zugriff.dart`.
- Ändern: `web/logik/kern/logo-sim.js`, nur `ergaenzeTypen` und `par` in `uebersetze` und `antwortAusNetz`.

## Abnahme
- `test/logik/zeitbausteine_test.dart`: je Zeitdiagramm und je Satz der Funktionsbeschreibung ein Test als Liste der Umschaltzeitpunkte. Treppenlicht T=60 s, T!=15 s, T!L=1 s, fallende Flanke bei 0: aus bei 45, ein bei 46, aus bei 60. Impulsgeber mit Inv und kurz unterbrochenem En. Zufall: Umschaltung in 0..TH, gleicher Keim gleiche Folge.
- Randfälle: Trg kürzer als TH; Trg kurz weg während Q=1; Zeit 0; Nachtriggern bei 59,9 s und in der Vorwarnung; Komfort 1,9 s gegen 2,0 s Druck bei TL=2 s; R und Trg gleichzeitig; Trg gehalten, R fällt; Inv=1 bei En=0; Trg=1 beim Einschalten; Schwingen über einen Merker.
- `test/logik/schaltuhren_test.dart`: 07:59:59→08:00:00; Nocken über Mitternacht; nur Ein; nur Aus; gleiche Minute in zwei Nocken; Beispiel des PDF (täglich 06:30–08:00, Di 03:10–04:15, Sa/So 16:30–23:10); 01.11.–01.03. über Neujahr; Aus-Tag 00:00; 29.2. in 2027 und 2028; 31. im April; Grenzen 2000 und 2099; Impuls beim Durchlaufen, genauen Stellen und Überspringen.
- `test/gemeinsam/kalender_test.dart`: Hin- und Rückweg jedes Tages 2000–2099, Wochentage, 31.02., 24:00:00.
- 500 Zufallsschaltungen mit festem Keim (`test/support/zufall.dart`): `rechne` zweimal gleich; ohne Zeitbausteine gleich `LogoSim`. Zahlenliste ohne Zeitbausteine zeichengleich.

## Comments
