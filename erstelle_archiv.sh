#!/usr/bin/env bash
# Baut unter Linux und auf dem Mac die Dateien für ein Release nach release/:
# <shortName>_<linux|macos>_<x64|arm64>_<version>.moocp (ein Zip mit dem Inhalt
# des Plugin-Ordners an der Wurzel, Ausführungsrechte erhalten), seine Prüfsumme
# .sha256 und plugin.json einzeln. Das Gegenstück für Windows ist
# erstelle_archiv.ps1; was die Dateien für moocp bedeuten, steht dort.
#
#   bash erstelle_archiv.sh [--plugin <Plugin-Ordner>] [--ausgabe <Ordner>] [--fingerabdruecke <Datei>]
#
# Es bricht ab, solange die aktuelle Engine nicht freigegeben ist (README,
# „Engine-Nummer“). Ohne --plugin baut es den Plugin-Ordner mit bauen.sh neu
# nach build/elektro und leert ihn davor, weil das Paket alles mitnimmt, was
# darin liegt. --fingerabdruecke nennt eine andere Datei, für Tests.
#
# Braucht `zip`, `unzip` und das Dart-SDK. Läuft auch mit der bash 3.2 von macOS.
set -euo pipefail

ORDNER="$(cd "$(dirname "$0")" && pwd)"
PLUGIN=
AUSGABE="$ORDNER/release"
ABDRUECKE="$ORDNER/test/engine/fingerabdruecke.json"

abbruch() {
  echo "$1" >&2
  exit 2
}

while [[ $# -gt 0 ]]; do
  [[ $# -ge 2 ]] || abbruch "Nach $1 fehlt der Wert."
  case "$1" in
    --plugin) PLUGIN="$2" ;;
    --ausgabe) AUSGABE="$2" ;;
    --fingerabdruecke) ABDRUECKE="$2" ;;
    *) abbruch "Unbekannte Angabe: $1" ;;
  esac
  shift 2
done

# Ohne jq: der Text hinter der letzten { ist der Eintrag der letzten Engine.
[[ -f "$ABDRUECKE" ]] || abbruch "Die Fingerabdrücke fehlen: $ABDRUECKE"
LETZTER="$(tr -d '\r\n' <"$ABDRUECKE" | sed 's/.*{//')"
if ! grep -Eq '"freigegeben"[[:space:]]*:[[:space:]]*true' <<<"$LETZTER"; then
  abbruch 'Die letzte Engine ist nicht freigegeben: In test/engine/fingerabdruecke.json bei ihr "freigegeben": true eintragen (README, "Engine-Nummer"), sobald dart test grün ist.'
fi

case "$(uname -s)" in
  Linux) SYSTEM=linux ;;
  Darwin) SYSTEM=macos ;;
  *) abbruch 'Nur Linux und macOS; unter Windows: erstelle_archiv.ps1.' ;;
esac
case "$(uname -m)" in
  x86_64 | amd64) ARCH=x64 ;;
  arm64 | aarch64) ARCH=arm64 ;;
  *) abbruch "Nicht unterstützte Architektur: $(uname -m)" ;;
esac

if [[ -z "$PLUGIN" ]]; then
  PLUGIN="$ORDNER/build/elektro"
  rm -rf "${PLUGIN:?}"
  bash "$ORDNER/bauen.sh" "$PLUGIN"
fi
[[ -f "$PLUGIN/plugin.json" ]] || abbruch "Im Plugin-Ordner fehlt plugin.json (erst bauen.sh ausführen?): $PLUGIN"
PLUGIN="$(cd "$PLUGIN" && pwd -P)"

feld() { sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$PLUGIN/plugin.json" | head -n 1; }
KURZNAME="$(feld shortName)"
VERSION="$(feld version)"
PROGRAMM="$(feld program)"
[[ "$KURZNAME" =~ ^[a-z][a-z0-9]{0,11}$ ]] || abbruch 'plugin.json: shortName fehlt oder passt nicht.'
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || abbruch 'plugin.json: version fehlt oder passt nicht.'
case "$PROGRAMM" in
  '' | /* | *..*) abbruch 'plugin.json: program fehlt oder passt nicht.' ;;
esac
[[ -f "$PLUGIN/$PROGRAMM" ]] || abbruch "Im Plugin-Ordner fehlt das Programm $PROGRAMM (erst bauen.sh ausführen?): $PLUGIN"
[[ -x "$PLUGIN/$PROGRAMM" ]] || abbruch "Das Programm $PROGRAMM ist nicht ausführbar: $PLUGIN"

mkdir -p "$AUSGABE"
AUSGABE="$(cd "$AUSGABE" && pwd -P)"
# Das Archiv darf nicht im Plugin-Ordner landen, sonst packte es sich selbst ein.
case "$AUSGABE/" in
  "$PLUGIN"/*) abbruch "Der Ausgabeordner liegt im Plugin-Ordner: $AUSGABE" ;;
esac
NAME="${KURZNAME}_${SYSTEM}_${ARCH}_${VERSION}.moocp"
# zip ergänzt ein vorhandenes Archiv; deshalb zuerst das alte weg.
rm -f "${AUSGABE:?}/$NAME" "${AUSGABE:?}/$NAME.sha256" "${AUSGABE:?}/plugin.json"
(cd "$PLUGIN" && zip -q -r -X "$AUSGABE/$NAME" .)
if ! unzip -Z1 "$AUSGABE/$NAME" | grep -x 'plugin.json' >/dev/null; then
  rm -f "${AUSGABE:?}/$NAME"
  abbruch 'Archivprüfung fehlgeschlagen: plugin.json ist kein Eintrag der Wurzel.'
fi
cd "$AUSGABE"
if command -v sha256sum >/dev/null; then
  sha256sum "$NAME" | sed 's/ \*/  /' >"$NAME.sha256"
else
  shasum -a 256 "$NAME" >"$NAME.sha256"
fi
cp "$PLUGIN/plugin.json" plugin.json

echo "Paket: $AUSGABE/$NAME"
echo "Prüfsumme: $AUSGABE/$NAME.sha256"
echo "Beschreibungsdatei: $AUSGABE/plugin.json"
