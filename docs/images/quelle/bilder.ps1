# Erzeugt die Bildschirmfotos der README (docs/images/*.png) mit Chrome ohne Fenster:
# Die Editoren aus web/ laufen in szene.html (Logikaufgabe) und plan-szene.html (Stromlaufplanaufgabe),
# szene.js und plan-szene.js bringen sie in den Zustand der Szene. Die Seite zum Ausprobieren startet ausprobieren.dart.
# Nach einer Änderung an der Oberfläche neu ausführen und die Bilder ansehen:
#
#   powershell -ExecutionPolicy Bypass -File docs\images\quelle\bilder.ps1 [-Chrome <Pfad zur chrome.exe>]
#
# Die Aufgaben stammen aus web/beispiele/ (muehle-band, für die Szene „zeit“ treppenhaus, und selbsthaltung), die Lösungen aus
# test/logik/beispiele/ und test/stromlaufplan/beispiele/; daraus entstehen build\bilder\daten.js, zeit-daten.js und plan-daten.js
# (im Bauordner, nicht im Repository).
# Gespeichert als UTF-8 mit BOM, damit Windows PowerShell 5.1 die Umlaute richtig liest.
param(
    [string]$Chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
)
$ErrorActionPreference = 'Stop'
$projekt = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$aufgaben = Join-Path $projekt 'web\beispiele'
$beispiel = Join-Path $projekt 'test\logik\beispiele\muehle-band'
$ausgabe = Join-Path $projekt 'build\bilder'
New-Item -ItemType Directory -Force -Path $ausgabe | Out-Null

function Lies([string]$pfad) { (Get-Content -LiteralPath $pfad -Raw -Encoding UTF8).Trim() }
$loesungen = foreach ($name in 'richtig_selbsthaltung', 'gefaehrlich_notaus_fehlt', 'fehler_negation_fehlt') {
    '"' + $name + '":' + (Lies (Join-Path $beispiel "loesungen\$name.json"))
}
$daten = 'window.BILD_DATEN={aufgabe:' + (Lies (Join-Path $aufgaben 'logik\muehle-band.json')) + ',loesungen:{' + ($loesungen -join ',') + '}};'
[IO.File]::WriteAllText((Join-Path $ausgabe 'daten.js'), $daten, (New-Object Text.UTF8Encoding $false))

$zeitDaten = 'window.ZEIT_BILD_DATEN=' + (Lies (Join-Path $aufgaben 'logik\treppenhaus.json')) + ';'
[IO.File]::WriteAllText((Join-Path $ausgabe 'zeit-daten.js'), $zeitDaten, (New-Object Text.UTF8Encoding $false))

$planBeispiel = Join-Path $projekt 'test\stromlaufplan\beispiele\selbsthaltung'
$planLoesungen = foreach ($name in 'muster', 'beschriftung-falsch') {
    '"' + $name + '":' + (Lies (Join-Path $planBeispiel "loesungen\$name.json"))
}
$planDaten = 'window.PLAN_BILD_DATEN={aufgabe:' + (Lies (Join-Path $aufgaben 'stromlaufplan\selbsthaltung.json')) + ',loesungen:{' + ($planLoesungen -join ',') + '}};'
[IO.File]::WriteAllText((Join-Path $ausgabe 'plan-daten.js'), $planDaten, (New-Object Text.UTF8Encoding $false))

$bilder = Join-Path $projekt 'docs\images'
function Foto([string]$html, [string]$szene, [string]$png) {
    $seite = [Uri](Join-Path $PSScriptRoot $html)
    $pfad = Join-Path $bilder $png
    & $Chrome --headless=new --hide-scrollbars --window-size=1400,850 --virtual-time-budget=5000 "--screenshot=$pfad" "$($seite.AbsoluteUri)?szene=$szene" | Out-Null
    Write-Host "Geschrieben: $pfad"
}
foreach ($szene in 'simulation', 'pruefen', 'erstellen', 'ausprobieren', 'zeit') { Foto 'szene.html' $szene "editor-$szene.png" }
foreach ($szene in 'stromlaufplan-editor', 'stromlaufplan-simulation', 'stromlaufplan-pruefen', 'stromlaufplan-erstellen') { Foto 'plan-szene.html' $szene "$szene.png" }
Push-Location $projekt
try { dart run docs/images/quelle/ausprobieren.dart $Chrome } finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw 'Das Bild ausprobieren.png ist nicht entstanden.' }
Write-Host "Geschrieben: $(Join-Path $bilder 'ausprobieren.png')"
