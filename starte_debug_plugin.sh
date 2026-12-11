#!/usr/bin/env bash
# Startet moocp-plugin-electric zum Entwickeln und hängt es an moocp an (README
# von moocp, Teil 4, „Ein Plugin entwickeln“). Auf dem Mac und unter Linux; unter
# Windows tut starte_debug_plugin.ps1 dasselbe.
#
#   bash starte_debug_plugin.sh [Pfad zum Programm von moocp]
#
# Auf dem Mac gibt es moocp nur aus dem Entwicklungsbau (tool/mac_bau.sh in
# moocp); Vorgabe ist deshalb das Programm in dessen Bau im Nachbarordner
# ../moocp.
#
# Was das Skript tut, siehe starte_debug_plugin.ps1: einen zufälligen Schlüssel
# in MOOCP_PLUGIN_SCHLUESSEL legen, das Plugin mit `dart run bin/elektro.dart
# --port <entwicklungsPort> --entwicklung` starten und moocp mit
# `--plugin-entwicklung <dieser Ordner>`. Enter startet das Plugin mit
# demselben Schlüssel neu; Strg+C beendet das Plugin und das Skript.
set -euo pipefail

ORDNER="$(cd "$(dirname "$0")" && pwd)"
MOOCP="${1:-$ORDNER/../moocp/build/macos/Build/Products/Debug/moocp.app/Contents/MacOS/moocp}"

if [[ ! -x "$MOOCP" ]]; then
  echo "moocp ist nicht zu finden: $MOOCP (erster Parameter)" >&2
  exit 2
fi
# Ohne jq: Die Zahl hinter "entwicklungsPort" in plugin.json.
PORT="$(sed -n 's/.*"entwicklungsPort"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$ORDNER/plugin.json" | head -n 1)"
if [[ -z "$PORT" ]]; then
  echo 'plugin.json nennt keinen entwicklungsPort.' >&2
  exit 2
fi

# 32 Bytes aus dem sicheren Zufall, Base64url ohne Auffüllung -- wie moocp es
# für ein gestartetes Plugin tut.
MOOCP_PLUGIN_SCHLUESSEL="$(head -c 32 /dev/urandom | base64 | tr -d '\n=' | tr '+/' '-_')"
export MOOCP_PLUGIN_SCHLUESSEL

# Im Projektordner: dart run findet dort pubspec.yaml und holt beim ersten
# Mal die Pakete und übersetzt QuickJS.
cd "$ORDNER"
PLUGIN=""
trap '[[ -n "$PLUGIN" ]] && kill "$PLUGIN" 2>/dev/null; exit 130' INT TERM
trap '[[ -n "$PLUGIN" ]] && kill "$PLUGIN" 2>/dev/null || true' EXIT
MOOCP_GESTARTET=""
while true; do
  dart run bin/elektro.dart --port "$PORT" --entwicklung &
  PLUGIN=$!
  if [[ -z "$MOOCP_GESTARTET" ]]; then
    echo "moocp-plugin-electric läuft auf 127.0.0.1:$PORT. moocp startet und fragt, ob es das Plugin anhängen soll."
    "$MOOCP" --plugin-entwicklung "$ORDNER" >/dev/null 2>&1 &
    MOOCP_GESTARTET=1
  else
    echo "moocp-plugin-electric läuft wieder auf 127.0.0.1:$PORT, mit demselben Schlüssel; moocp verbindet sich von selbst."
  fi
  wait "$PLUGIN" || true
  PLUGIN=""
  # Nur Enter startet neu; Strg+C hier beendet das Skript.
  read -r -p 'Das Plugin ist beendet. Enter startet es mit demselben Schlüssel neu, Strg+C beendet: ' || exit 0
done
