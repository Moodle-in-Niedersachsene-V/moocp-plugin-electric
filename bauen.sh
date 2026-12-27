#!/usr/bin/env bash
# Baut moocp-plugin-electric zu einem fertigen Plugin-Ordner: baut das Programm
# mit `dart build cli` und legt den ganzen Ausgabeordner (bin/ und lib/) mit
# plugin.json, web/ und skills/ in den Zielordner. Auf dem Mac und unter Linux; unter
# Windows tut bauen.ps1 dasselbe.
#
#   bash bauen.sh [Zielordner]
#
# Vorgabe für den Zielordner ist build/elektro in diesem Projekt. bin/ und lib/
# gehören zusammen (siehe bauen.ps1); web/ liegt daneben.
#
# plugin.json nennt als `program` bisher nur bin/elektro.exe, das Programm für
# Windows. Auf dem Mac und unter Linux heißt es bin/elektro; das Skript baut
# trotzdem und meldet danach mit Exit-Code 2, dass das Plugin so nicht von
# moocp startet. Ein Programm je Plattform in plugin.json gibt es nicht; die
# Mac- und Linux-Fassung steht aus.
#
# Das dart kommt aus dem Suchpfad oder aus der Umgebungsvariablen DART.
set -euo pipefail

ORDNER="$(cd "$(dirname "$0")" && pwd)"
ZIEL="${1:-$ORDNER/build/elektro}"
DART="${DART:-dart}"

# Ohne jq: der Text hinter "program" in plugin.json.
PROGRAMM="$(sed -n 's/.*"program"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$ORDNER/plugin.json" | head -n 1)"
if [[ -z "$PROGRAMM" ]]; then
  echo 'plugin.json nennt kein program.' >&2
  exit 2
fi
if [[ ! -f "$ORDNER/web/logik/kern/logo-sim.js" ]]; then
  echo "Im Projekt fehlt web/logik/kern/; ohne ihn läuft der Prüfkern nicht." >&2
  exit 2
fi
if [[ -e "$ZIEL" && ! -d "$ZIEL" ]]; then
  echo "Der Zielordner ist eine Datei: $ZIEL" >&2
  exit 2
fi
if [[ -d "$ZIEL" && -n "$(ls -A "$ZIEL")" && ! -f "$ZIEL/plugin.json" ]]; then
  echo "Der Zielordner ist nicht leer und kein Plugin-Ordner: $ZIEL" >&2
  exit 2
fi
mkdir -p "$ZIEL"
ZIEL="$(cd "$ZIEL" && pwd)"
AUSGABE="$ORDNER/build/cli"
case "$ZIEL/" in
  "$AUSGABE"/*) echo "Der Zielordner darf nicht im Ausgabeordner von dart build cli liegen: $ZIEL" >&2; exit 2 ;;
esac
case "$AUSGABE/" in
  "$ZIEL"/*) echo "Der Zielordner darf den Ausgabeordner von dart build cli nicht enthalten: $ZIEL" >&2; exit 2 ;;
esac

# Im Projektordner: dart findet dort pubspec.yaml. Erst bauen, dann ersetzen:
# Schlägt der Bau fehl, bleibt der Zielordner, wie er war.
cd "$ORDNER"
"$DART" pub get
"$DART" build cli
BUNDLES=("$AUSGABE"/*/bundle)
if [[ ${#BUNDLES[@]} -ne 1 || ! -d "${BUNDLES[0]}" ]]; then
  echo "dart build cli hat nicht genau einen Ausgabeordner geliefert: $AUSGABE" >&2
  exit 2
fi
BUNDLE="${BUNDLES[0]}"

# Ersetzt wird, was der Ausgabeordner jetzt enthält, plus plugin.json, web/,
# skills/, LICENSE.md und LIZENZEN.txt; alles andere im Ziel bleibt stehen.
for eintrag in "$BUNDLE"/*; do
  NAME="$(basename "$eintrag")"
  rm -rf "${ZIEL:?}/${NAME:?}"
  cp -R "$eintrag" "$ZIEL/"
done
rm -rf "${ZIEL:?}/plugin.json" "${ZIEL:?}/web" "${ZIEL:?}/skills" "${ZIEL:?}/LICENSE.md" "${ZIEL:?}/LIZENZEN.txt"
cp "$ORDNER/plugin.json" "$ZIEL/plugin.json"
cp -R "$ORDNER/web" "$ZIEL/web"
cp "$ORDNER/LICENSE.md" "$ORDNER/LIZENZEN.txt" "$ZIEL/"
if [[ -d "$ORDNER/skills" ]]; then
  cp -R "$ORDNER/skills" "$ZIEL/skills"
  # Jeder Skill wird einzeln installiert und findet nur seine eigenen Dateien:
  # Was allen gemeinsam ist, kommt deshalb in references/ jedes Skills.
  for skill in "$ZIEL"/skills/elektro-*/; do
    cp "$ZIEL"/skills/gemeinsam/*.md "${skill}references/"
  done
  rm -rf "${ZIEL:?}/skills/gemeinsam"
fi
if [[ ! -f "$ZIEL/$PROGRAMM" ]]; then
  echo "Gebaut nach $ZIEL, aber plugin.json nennt $PROGRAMM, und das gibt es hier nicht: Der Bau für diese Plattform steht aus." >&2
  exit 2
fi
echo "moocp-plugin-electric liegt fertig in $ZIEL"
