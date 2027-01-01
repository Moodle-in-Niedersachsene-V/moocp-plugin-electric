# Baut die Dateien für ein Release des Plugins (Plugin-Schnittstelle 3 von
# moocp) nach release\:
#
# - <shortName>_windows_<arch>_<version>.moocp, ein Zip mit dem INHALT des
#   Plugin-Ordners an der Wurzel (plugin.json liegt also direkt in der Wurzel).
#   Aus ihm installiert moocp mit „Plugin aus Datei installieren“, und seine
#   Update-Suche findet es in den Releases.
# - <...>.moocp.sha256 mit einer Zeile "<64 Hexziffern klein>  <Dateiname>"
#   (zwei Leerzeichen, Dateiname ohne Pfad, Zeilenende LF, UTF-8 ohne BOM).
# - plugin.json einzeln: moocp liest sie im Release, ohne das Paket zu laden.
#
# Nur Windows; unter Linux und auf dem Mac tut erstelle_archiv.sh dasselbe.
#
#   powershell -ExecutionPolicy Bypass -File erstelle_archiv.ps1 [-Plugin <Plugin-Ordner>] [-Ausgabe <Ausgabeordner>]
#
# Es bricht ab, solange die aktuelle Engine nicht freigegeben ist (README,
# „Engine-Nummer“): Ausgeliefert würde sonst eine Engine, die sich danach noch
# ohne neue Nummer ändern ließe. -Fingerabdruecke nennt eine andere Datei, für
# Tests.
#
# Ohne -Plugin baut das Skript den Plugin-Ordner mit bauen.ps1 neu nach
# build\elektro und leert ihn davor: bauen.ps1 lässt in einem bestehenden
# Ordner stehen, was es nicht selbst hinlegt, und das Paket nimmt alles mit,
# was darin liegt. Mit -Plugin packt es den genannten Ordner, wie er ist.
#
# Kurzname und Version stehen in der plugin.json IM Plugin-Ordner; das Skript
# bricht ab, wenn sie fehlt oder die Datei, die `program` nennt, nicht im
# Ordner liegt. Die Architektur kommt aus dem Rechner, auf dem gebaut wurde:
# AMD64 ergibt x64, ARM64 ergibt arm64, alles andere bricht ab. Vorhandene
# Dateien gleichen Namens werden ersetzt.
#
# Warum nicht Compress-Archive: Windows PowerShell 5.1 schreibt damit
# Backslashes als Pfadtrenner in das Archiv, und andere Entpacker (auch moocp
# auf dem Mac und unter Linux) finden die Dateien dann nicht. Die Einträge
# werden deshalb selbst mit / benannt. Nach dem Schreiben prüft das Skript das
# Archiv: kein Eintrag mit \, kein Eintrag mit .. als Pfadteil,
# plugin.json als Eintrag der Wurzel; sonst bricht es ab und löscht das Archiv.
#
# Gespeichert als UTF-8 mit BOM: Windows PowerShell 5.1 liest eine Datei
# ohne BOM in der Codepage des Systems und zeigte die Umlaute falsch an.

param(
    # Ein fertiger Plugin-Ordner; ohne Angabe baut das Skript ihn selbst.
    [string]$Plugin,
    # Der Ordner für Paket, Prüfsumme und plugin.json.
    [string]$Ausgabe = (Join-Path $PSScriptRoot 'release'),
    # Die Fingerabdrücke je Engine-Nummer.
    [string]$Fingerabdruecke = (Join-Path $PSScriptRoot 'test\engine\fingerabdruecke.json')
)

$ErrorActionPreference = 'Stop'

# Die Klammern um ConvertFrom-Json: Windows PowerShell 5.1 gibt ein JSON-Feld
# sonst als ein einziges Objekt weiter.
$eintraege = @((Get-Content -LiteralPath $Fingerabdruecke -Raw -Encoding UTF8 | ConvertFrom-Json))
$letzter = $eintraege[$eintraege.Count - 1]
if ($letzter.freigegeben -ne $true) {
    Write-Error "Engine $($letzter.engine) ist nicht freigegeben: In test\engine\fingerabdruecke.json bei ihr `"freigegeben`": true eintragen (README, `"Engine-Nummer`"), sobald dart test grün ist."
}

if (-not $Plugin) {
    $Plugin = Join-Path $PSScriptRoot 'build\elektro'
    if (Test-Path -LiteralPath $Plugin) {
        Remove-Item -LiteralPath $Plugin -Recurse -Force
    }
    & (Join-Path $PSScriptRoot 'bauen.ps1') -Ziel $Plugin
}

# Relative Pfade gelten zum Ort der Sitzung, nicht zum Arbeitsordner des Prozesses.
$Plugin = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Plugin).TrimEnd('\')
$Ausgabe = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Ausgabe).TrimEnd('\')

$jsonPfad = Join-Path $Plugin 'plugin.json'
if (-not (Test-Path -LiteralPath $jsonPfad -PathType Leaf)) {
    Write-Error "Im Plugin-Ordner fehlt plugin.json (erst bauen.ps1 ausführen?): $Plugin"
}
# Get-ChildItem liefert lange Pfade, auch wenn der Ordner in der kurzen
# Schreibweise angegeben ist (RUNNER~1). Die Namen im Archiv entstehen durch
# Abschneiden des Ordners, deshalb muss auch er lang sein.
$Plugin = (Get-Item -LiteralPath $Plugin).FullName.TrimEnd('\')
$beschreibung = Get-Content -LiteralPath $jsonPfad -Raw -Encoding UTF8 | ConvertFrom-Json
$kurzname = [string]$beschreibung.shortName
$version = [string]$beschreibung.version
$programm = [string]$beschreibung.program
if ($kurzname -cnotmatch '\A[a-z][a-z0-9]{0,11}\z') {
    Write-Error 'plugin.json: shortName fehlt oder passt nicht.'
}
if ($version -notmatch '\A[0-9]+\.[0-9]+\.[0-9]+\z') {
    Write-Error 'plugin.json: version fehlt oder passt nicht.'
}
if (-not $programm -or $programm -match '\.\.' -or [IO.Path]::IsPathRooted($programm)) {
    Write-Error 'plugin.json: program fehlt oder passt nicht.'
}
if (-not (Test-Path -LiteralPath (Join-Path $Plugin ($programm -replace '/', '\')) -PathType Leaf)) {
    Write-Error "Im Plugin-Ordner fehlt das Programm $programm (erst bauen.ps1 ausführen?): $Plugin"
}

switch ($env:PROCESSOR_ARCHITECTURE) {
    'AMD64' { $arch = 'x64' }
    'ARM64' { $arch = 'arm64' }
    default { Write-Error "Nicht unterstützte Architektur: $env:PROCESSOR_ARCHITECTURE" }
}

New-Item -ItemType Directory -Force -Path $Ausgabe | Out-Null
$Ausgabe = (Get-Item -LiteralPath $Ausgabe).FullName.TrimEnd('\')
$name = "${kurzname}_windows_${arch}_${version}.moocp"
$zipPfad = Join-Path $Ausgabe $name
$shaPfad = "$zipPfad.sha256"
$jsonKopie = Join-Path $Ausgabe 'plugin.json'

# Das Archiv darf nicht im Plugin-Ordner landen, sonst packte es sich selbst ein.
if ($zipPfad.StartsWith($Plugin + '\', [StringComparison]::OrdinalIgnoreCase)) {
    Write-Error "Der Ausgabeordner liegt im Plugin-Ordner: $Ausgabe"
}
foreach ($pfad in $zipPfad, $shaPfad, $jsonKopie) {
    if (Test-Path -LiteralPath $pfad) {
        Remove-Item -LiteralPath $pfad -Force
    }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$archiv = [IO.Compression.ZipFile]::Open($zipPfad, [IO.Compression.ZipArchiveMode]::Create)
try {
    $dateien = Get-ChildItem -LiteralPath $Plugin -Recurse -File -Force | Sort-Object FullName
    foreach ($datei in $dateien) {
        $eintrag = $datei.FullName.Substring($Plugin.Length + 1).Replace('\', '/')
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archiv, $datei.FullName, $eintrag,
            [IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
}
finally {
    $archiv.Dispose()
}

# Prüfen: so liest moocp das Archiv.
$fehler = $null
$lesen = [IO.Compression.ZipFile]::OpenRead($zipPfad)
try {
    $namen = @($lesen.Entries | ForEach-Object { $_.FullName })
    if ($namen.Count -eq 0) {
        $fehler = 'Das Archiv ist leer.'
    }
    elseif ($namen -notcontains 'plugin.json') {
        $fehler = 'plugin.json ist kein Eintrag der Wurzel.'
    }
    else {
        foreach ($n in $namen) {
            if ($n.Contains('\')) { $fehler = "Eintrag mit Backslash: $n"; break }
            if ($n.StartsWith('/') -or ($n -split '/') -contains '..') { $fehler = "Eintrag führt aus dem Ordner: $n"; break }
        }
    }
}
finally {
    $lesen.Dispose()
}
if ($fehler) {
    Remove-Item -LiteralPath $zipPfad -Force
    Write-Error "Archivprüfung fehlgeschlagen: $fehler"
}

$hash = (Get-FileHash -LiteralPath $zipPfad -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText($shaPfad, "$hash  $name`n", (New-Object System.Text.UTF8Encoding($false)))

Copy-Item -LiteralPath $jsonPfad -Destination $jsonKopie

Write-Host "Paket: $zipPfad"
Write-Host "Prüfsumme: $shaPfad"
Write-Host "Beschreibungsdatei: $jsonKopie"
