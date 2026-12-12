# 0007 Der Schaltungseditor ist nicht für Sehbehinderte ausgelegt

Status: gilt.

## Entscheidung

Der Schaltungseditor und alles, was zu ihm gehört (Werkzeugleiste, Meldungen, Warnleisten der Auswertung, Rückmeldung), wird nicht für Sehbehinderte und nicht für Bildschirmleser ausgelegt. Neue Teile bekommen dafür keine eigenen Vorkehrungen (etwa `aria-live` für die Warnleisten); vorhandene Beschriftungen und ARIA-Rollen bleiben, wo sie ohnehin da sind. Die Bedienung mit der Tastatur (`.claude/rules/ui-pointer.md`) gilt weiter.

Gründe: Die Aufgabe ist das Zeichnen und Simulieren eines Funktionsplans auf einer Fläche; ihr Inhalt ist die grafische Anordnung von Bausteinen und Leitungen. Eine Bedienung ohne Sehen müsste eine andere Aufgabe sein, nicht eine zugänglichere Fassung dieser. Vorkehrungen nur an einzelnen Stellen würden eine Zugänglichkeit vortäuschen, die das Werkzeug nicht hat.

## Verworfen

Die Regel „Usable with assistive technology“ aus den Projektregeln für den Editor umsetzen: Aufwand ohne Nutzen für die Zielgruppe, siehe Gründe.
