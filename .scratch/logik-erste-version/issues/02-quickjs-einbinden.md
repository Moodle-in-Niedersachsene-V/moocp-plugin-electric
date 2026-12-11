# 02 QuickJS einbinden

Status: resolved
Blocked by: 01

Wie in `../dart_couch/packages/dart_couch` (ADR 0001), als Kopie, dart_couch nicht ändern: `third_party/quickjs/` (QuickJS-ng-Quelltext), `native/quickjs_wrapper.c/.h`, `hook/build.dart` (samt MSVC-Umgehung), `update_quickjs.sh` (dasselbe Skript), Bindings und `JsEngine` unter `lib/core/js/` (nur die native Fassung, keine Web-Fassung). Abhängigkeiten wie dort (`ffi`, `hooks`, `code_assets`, `native_toolchain_c`, `logging`) in verträglichen Versionen. Lizenz von QuickJS (MIT) in den Lizenzhinweisen.

Messung: Bringt `dart build cli` die übersetzte Bibliothek neben das Programm, und startet das gebaute Programm auf einem Rechner ohne Build Tools? Ergebnis als Kommentar unten.

Akzeptanz: Tests für `JsEngine` (Ausdruck auswerten, Zustand über mehrere Aufrufe, Fehler als Ergebnis statt Absturz, Unicode hin und zurück); `dart analyze` ohne Befund.

## Comments

Messung (Windows 11 x64, Dart 3.14.2, Visual Studio 2022 Community, hooks 2.2.0, native_toolchain_c 0.19.6): `dart build cli` übersetzt QuickJS über den Hook und legt die Bibliothek ins Bündel, aber nicht direkt neben die Programmdatei, sondern in `lib/` neben `bin/`. Ausgabebaum: `build/cli/windows_x64/bundle/bin/elektro.exe` (6,2 MB) und `build/cli/windows_x64/bundle/lib/quickjs_wrapper.dll` (1,1 MB). Die Bibliothek wird auch dann gebündelt, wenn `bin/elektro.dart` sie nicht benutzt (leeres `main`). Bündel und Pfad sind nicht fest verdrahtet: Dart findet die Bibliothek über die Asset-Kennung relativ zum Programm.

Lauf: Mit einem vorübergehenden `bin/elektro.dart`, das `"Größe ✓ 漢字 😀".length + 1` in `JsEngine` auswertet, gab das gebaute `elektro.exe` `14` aus (Exit-Code 0), sowohl aus dem Bündel als auch aus einer Kopie des Bündels in einem anderen Ordner. `bin/elektro.dart` ist danach wieder auf dem Stand aus Ticket 01 (leeres `main`).

Abhängigkeiten der DLL (`dumpbin /dependents`): `quickjs_wrapper.dll` importiert nur `KERNEL32.dll`; weder `VCRUNTIME140.dll` noch `MSVCP140.dll` noch `api-ms-win-crt-*` oder `ucrtbase.dll`. Die C-Laufzeit ist also statisch eingebunden (Standard von native_toolchain_c mit `/MT`), und es muss keine MSVC-Laufzeit mitgeliefert werden. `elektro.exe` selbst hängt nur an Windows-Systembibliotheken (ole32, ws2_32, bcrypt, crypt32, shell32 u. a.), nichts aus Visual Studio.

Nicht geprüft: der tatsächliche Start auf einem Rechner ohne Visual Studio Build Tools (kein solcher Rechner verfügbar; der Schluss beruht nur auf den Abhängigkeiten) sowie Linux und macOS (dort gilt Windows-Messung nicht). Zum Bauen sind die Build Tools weiterhin nötig, nur zum Ausführen nicht.

Hook-Abhängigkeiten: dart_couch hat zusätzlich `hook/pubspec.yaml`; hier nicht übernommen, die Pakete `hooks`, `code_assets`, `native_toolchain_c`, `logging` stehen als normale Abhängigkeiten in der `pubspec.yaml` des Pakets, und der Hook läuft damit (getestet mit `dart test` und `dart build cli`). Die Versionen sind neuer als in dart_couch (hooks ^2.2.0, code_assets ^2.2.0, native_toolchain_c ^0.19.6; die alten Versionen aus dart_couch lassen sich mit Dart 3.14 nicht auflösen); die MSVC-Umgehung in `hook/build.dart` funktioniert unverändert damit.
