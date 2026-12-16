# Packt einen fertigen Plugin-Ordner (bauen.ps1 baut ihn nach build\elektro) zum
# Archiv, aus dem moocp (Plugin-Schnittstelle 2) mit „Plugin aus Datei
# installieren“ installiert und das seine Update-Suche in den Releases findet:
# <kurzname>_windows_<arch>_<version>.zip mit dem INHALT des
# Plugin-Ordners an der Wurzel (plugin.json liegt also direkt in der Wurzel),
# dazu <...>.zip.sha256 mit einer Zeile "<64 Hexziffern klein>  <Dateiname>"
# (zwei Leerzeichen, Dateiname ohne Pfad, Zeilenende LF, UTF-8 ohne BOM).
# Nur Windows; das Plugin läuft dort als bin/elektro.exe.
#
#   powershell -ExecutionPolicy Bypass -File erstelle_archiv.ps1 [-Plugin <Plugin-Ordner>] [-Ausgabe <Ausgabeordner>]
#
# Kurzname und Version stehen in der plugin.json IM Plugin-Ordner, nicht im
# Projekt; das Skript bricht ab, wenn sie fehlt oder die Datei, die `programm`
# nennt, nicht im Ordner liegt. Die Architektur kommt aus dem Rechner, auf dem
# gebaut wurde: AMD64 ergibt x64, ARM64 ergibt arm64, alles andere bricht ab.
# Ein vorhandenes Archiv gleichen Namens wird ersetzt.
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
    # Der fertige Plugin-Ordner.
    [string]$Plugin = (Join-Path $PSScriptRoot 'build\elektro'),
    # Der Ordner, in den Archiv und Prüfsumme kommen.
    [string]$Ausgabe = (Join-Path $PSScriptRoot 'installer')
)

$ErrorActionPreference = 'Stop'

# Relative Pfade gelten zum Ort der Sitzung, nicht zum Arbeitsordner des Prozesses.
$Plugin = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Plugin).TrimEnd('\')
$Ausgabe = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Ausgabe).TrimEnd('\')

$jsonPfad = Join-Path $Plugin 'plugin.json'
if (-not (Test-Path -LiteralPath $jsonPfad -PathType Leaf)) {
    Write-Error "Im Plugin-Ordner fehlt plugin.json (erst bauen.ps1 ausführen?): $Plugin"
}
$beschreibung = Get-Content -LiteralPath $jsonPfad -Raw -Encoding UTF8 | ConvertFrom-Json
$kurzname = [string]$beschreibung.kurzname
$version = [string]$beschreibung.version
$programm = [string]$beschreibung.programm
if ($kurzname -cnotmatch '\A[a-z][a-z0-9]{0,11}\z') {
    Write-Error 'plugin.json: kurzname fehlt oder passt nicht.'
}
if ($version -notmatch '\A[0-9]+\.[0-9]+\.[0-9]+\z') {
    Write-Error 'plugin.json: version fehlt oder passt nicht.'
}
if (-not $programm -or $programm -match '\.\.' -or [IO.Path]::IsPathRooted($programm)) {
    Write-Error 'plugin.json: programm fehlt oder passt nicht.'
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
$name = "${kurzname}_windows_${arch}_${version}.zip"
$zipPfad = Join-Path $Ausgabe $name
$shaPfad = "$zipPfad.sha256"

# Das Archiv darf nicht im Plugin-Ordner landen, sonst packte es sich selbst ein.
if ($zipPfad.StartsWith($Plugin + '\', [StringComparison]::OrdinalIgnoreCase)) {
    Write-Error "Der Ausgabeordner liegt im Plugin-Ordner: $Ausgabe"
}
foreach ($pfad in $zipPfad, $shaPfad) {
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

Write-Host "Archiv: $zipPfad"
Write-Host "Prüfsumme: $shaPfad"
