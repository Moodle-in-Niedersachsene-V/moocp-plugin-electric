# Baut moocp-plugin-electric zu einem fertigen Plugin-Ordner: baut das Programm
# mit `dart build cli` und legt den ganzen Ausgabeordner (bin\elektro.exe und
# lib\quickjs_wrapper.dll) mit plugin.json, web\ und skills\ in den Zielordner. Unter
# Windows; auf dem Mac und unter Linux tut bauen.sh dasselbe.
#
#   powershell -ExecutionPolicy Bypass -File bauen.ps1 [-Ziel <Zielordner>]
#
# bin\ und lib\ gehören zusammen: Das Programm sucht die QuickJS-Bibliothek in
# lib\ neben seinem Ordner bin\. Deshalb nennt `program` in plugin.json
# bin/elektro.exe, und der Zielordner ist der Ausgabeordner mit plugin.json
# daneben. web\ (JS des Prüfkerns und Editor) liegt ebenfalls neben bin\: Das
# Programm liest web\logik\kern\ zur Laufzeit von dort.
#
# Vorgabe für den Zielordner ist build\elektro in diesem Projekt. Installiert
# ist das Plugin, wenn der Ordner als plugins\elektro im Einstellungsordner von
# moocp liegt (%APPDATA%\moocp\plugins\elektro); dorthin schreibt das Skript nur,
# wenn er als Zielordner genannt ist, und es liest dort nichts. moocp vorher
# beenden: Ein geändertes Plugin braucht beim nächsten Start eine neue
# Zustimmung, und solange das Plugin läuft, sperrt Windows seine Dateien.
#
# Ein Zielordner, der nicht leer ist und keine plugin.json enthält, ist kein
# Plugin-Ordner; dann bricht das Skript ab, ohne etwas zu ändern, ebenso bei
# einer Datei als Ziel und bei einem Ziel, das den Ausgabeordner von
# `dart build cli` (build\cli) berührt oder enthält, also auch beim
# Projektordner selbst und bei build\. Gebaut wird vor dem Ersetzen: Schlägt der
# Bau fehl, bleibt der Zielordner, wie er war. Ersetzt werden bin\, lib\,
# plugin.json, web\, LICENSE.md, LIZENZEN.txt (Lizenz des Plugins und Hinweise auf
# fremden Code) und skills\ (skills\ nur wenn es den Ordner im Projekt gibt,
# sonst entfällt er auch im Ziel); alles andere im Ziel bleibt stehen.
#
# Gespeichert als UTF-8 mit BOM: Windows PowerShell 5.1 liest eine Datei
# ohne BOM in der Codepage des Systems und zeigte die Umlaute falsch an.

param(
    # Der fertige Plugin-Ordner.
    [string]$Ziel = (Join-Path $PSScriptRoot 'build\elektro'),
    # Das dart, mit dem gebaut wird.
    [string]$Dart = 'dart'
)

$ErrorActionPreference = 'Stop'

$ordner = $PSScriptRoot
$ausgabe = Join-Path $ordner 'build\cli'
$beschreibung = Get-Content -LiteralPath (Join-Path $ordner 'plugin.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$programm = [string]$beschreibung.program
if (-not $programm) {
    Write-Error 'plugin.json nennt kein program.'
}

if (-not (Test-Path -LiteralPath (Join-Path $ordner 'web\logik\kern\logo-sim.js') -PathType Leaf)) {
    Write-Error 'Im Projekt fehlt web\logik\kern; ohne ihn läuft der Prüfkern nicht.'
}

# Der Pfad wird vor dem Vergleichen aufgelöst: relativ zum Ort der Sitzung,
# nicht zum Arbeitsordner des Prozesses, und ohne dass es ihn schon geben muss.
$Ziel = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Ziel).TrimEnd('\')
function Innerhalb([string]$pfad, [string]$oberordner) {
    $pfad -eq $oberordner -or $pfad.StartsWith($oberordner + '\', [StringComparison]::OrdinalIgnoreCase)
}
if (Test-Path -LiteralPath $Ziel -PathType Leaf) {
    Write-Error "Der Zielordner ist eine Datei: $Ziel"
}
if ((Innerhalb $Ziel $ausgabe) -or (Innerhalb $ausgabe $Ziel)) {
    Write-Error "Der Zielordner darf den Ausgabeordner von dart build cli nicht berühren oder enthalten: $Ziel"
}
if ((Test-Path -LiteralPath $Ziel -PathType Container) -and
    (Get-ChildItem -LiteralPath $Ziel -Force | Select-Object -First 1) -and
    -not (Test-Path -LiteralPath (Join-Path $Ziel 'plugin.json') -PathType Leaf)) {
    Write-Error "Der Zielordner ist nicht leer und kein Plugin-Ordner: $Ziel"
}

# Im Projektordner: dart findet dort pubspec.yaml und holt beim ersten Mal die
# Pakete.
Push-Location $ordner
try {
    & $Dart pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) {
        Write-Error "dart pub get ist mit Exit-Code $LASTEXITCODE gescheitert."
    }
    & $Dart build cli
    if ($LASTEXITCODE -ne 0) {
        Write-Error "dart build cli ist mit Exit-Code $LASTEXITCODE gescheitert."
    }
}
finally {
    Pop-Location
}
$bundle = @(Get-ChildItem -LiteralPath $ausgabe -Directory | ForEach-Object { Join-Path $_.FullName 'bundle' } |
    Where-Object { Test-Path -LiteralPath $_ -PathType Container })
if ($bundle.Count -ne 1) {
    Write-Error "dart build cli hat nicht genau einen Ausgabeordner geliefert: $ausgabe"
}
$bundle = $bundle[0]
if (-not (Test-Path -LiteralPath (Join-Path $bundle $programm) -PathType Leaf)) {
    Write-Error "dart build cli hat $programm nicht geliefert: $bundle"
}

$eintraege = @(Get-ChildItem -LiteralPath $bundle -Force)
$ersetzt = @($eintraege.Name) + @('plugin.json', 'web', 'skills', 'LICENSE.md', 'LIZENZEN.txt')
foreach ($name in $ersetzt) {
    $pfad = Join-Path $Ziel $name
    if (Test-Path -LiteralPath $pfad) {
        Remove-Item -LiteralPath $pfad -Recurse -Force
    }
}
New-Item -ItemType Directory -Force -Path $Ziel | Out-Null
foreach ($eintrag in $eintraege) {
    Copy-Item -LiteralPath $eintrag.FullName -Destination $Ziel -Recurse -Force
}
Copy-Item -LiteralPath (Join-Path $ordner 'plugin.json') -Destination (Join-Path $Ziel 'plugin.json')
Copy-Item -LiteralPath (Join-Path $ordner 'web') -Destination (Join-Path $Ziel 'web') -Recurse
foreach ($datei in 'LICENSE.md', 'LIZENZEN.txt') {
    Copy-Item -LiteralPath (Join-Path $ordner $datei) -Destination (Join-Path $Ziel $datei)
}
if (Test-Path -LiteralPath (Join-Path $ordner 'skills') -PathType Container) {
    Copy-Item -LiteralPath (Join-Path $ordner 'skills') -Destination (Join-Path $Ziel 'skills') -Recurse
    # Jeder Skill wird einzeln installiert und findet nur seine eigenen Dateien:
    # Was allen gemeinsam ist, kommt deshalb in references\ jedes Skills.
    $gemeinsam = Join-Path $Ziel 'skills\gemeinsam'
    foreach ($skill in $beschreibung.skills) {
        Copy-Item -Path (Join-Path $gemeinsam '*.md') -Destination (Join-Path $Ziel "skills\$skill\references")
    }
    Remove-Item -LiteralPath $gemeinsam -Recurse -Force
}
Write-Host "moocp-plugin-electric liegt fertig in $Ziel"
