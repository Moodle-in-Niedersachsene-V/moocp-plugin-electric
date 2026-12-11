# 02 QuickJS einbinden

Status: ready-for-agent
Blocked by: 01

Wie in `../dart_couch/packages/dart_couch` (ADR 0001), als Kopie, dart_couch nicht ändern: `third_party/quickjs/` (QuickJS-ng-Quelltext), `native/quickjs_wrapper.c/.h`, `hook/build.dart` (samt MSVC-Umgehung), `update_quickjs.sh` (dasselbe Skript), Bindings und `JsEngine` unter `lib/core/js/` (nur die native Fassung, keine Web-Fassung). Abhängigkeiten wie dort (`ffi`, `hooks`, `code_assets`, `native_toolchain_c`, `logging`) in verträglichen Versionen. Lizenz von QuickJS (MIT) in den Lizenzhinweisen.

Messung: Bringt `dart build cli` die übersetzte Bibliothek neben das Programm, und startet das gebaute Programm auf einem Rechner ohne Build Tools? Ergebnis als Kommentar unten.

Akzeptanz: Tests für `JsEngine` (Ausdruck auswerten, Zustand über mehrere Aufrufe, Fehler als Ergebnis statt Absturz, Unicode hin und zurück); `dart analyze` ohne Befund.
