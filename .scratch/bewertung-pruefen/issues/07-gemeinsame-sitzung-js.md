# 07 Sitzungsroutine der Editor-Seiten zusammenlegen

Status: needs-triage
Blocked by: –

`web/logik/editor/bewertung.html` wiederholt die Sitzungsroutine aus `erstellen.html` (etwa 60 Zeilen: Stand senden, Ende anzeigen, Status abfragen). Gemeinsam in eine `sitzung.js`, beide Seiten im Browser erproben.
