# Erzeugt die Bildschirmfotos der README (docs/images/*.png) mit Chrome ohne Fenster:
# Der Editor aus web/ läuft in szene.html, szene.js bringt ihn in den Zustand der Szene.
# Nach einer Änderung an der Oberfläche neu ausführen und die Bilder ansehen:
#
#   powershell -ExecutionPolicy Bypass -File docs\images\quelle\bilder.ps1 [-Chrome <Pfad zur chrome.exe>]
#
# Die Daten (Aufgabe und Lösungen) stammen aus test/logik/beispiele/muehle-band; daraus entsteht
# build\bilder\daten.js (im Bauordner, nicht im Repository).
# Gespeichert als UTF-8 mit BOM, damit Windows PowerShell 5.1 die Umlaute richtig liest.
param(
    [string]$Chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
)
$ErrorActionPreference = 'Stop'
$projekt = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$beispiel = Join-Path $projekt 'test\logik\beispiele\muehle-band'
$ausgabe = Join-Path $projekt 'build\bilder'
New-Item -ItemType Directory -Force -Path $ausgabe | Out-Null

function Lies([string]$pfad) { (Get-Content -LiteralPath $pfad -Raw -Encoding UTF8).Trim() }
$loesungen = foreach ($name in 'richtig_selbsthaltung', 'gefaehrlich_notaus_fehlt', 'fehler_negation_fehlt') {
    '"' + $name + '":' + (Lies (Join-Path $beispiel "loesungen\$name.json"))
}
$daten = 'window.BILD_DATEN={aufgabe:' + (Lies (Join-Path $beispiel 'aufgabe.json')) + ',loesungen:{' + ($loesungen -join ',') + '}};'
[IO.File]::WriteAllText((Join-Path $ausgabe 'daten.js'), $daten, (New-Object Text.UTF8Encoding $false))

$seite = [Uri](Join-Path $PSScriptRoot 'szene.html')
$bilder = Join-Path $projekt 'docs\images'
foreach ($szene in 'simulation', 'pruefen', 'erstellen', 'ausprobieren') {
    $png = Join-Path $bilder "editor-$szene.png"
    & $Chrome --headless=new --hide-scrollbars --window-size=1400,850 --virtual-time-budget=5000 "--screenshot=$png" "$($seite.AbsoluteUri)?szene=$szene" | Out-Null
    Write-Host "Geschrieben: $png"
}
