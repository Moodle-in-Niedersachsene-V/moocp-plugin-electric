# 0001 Dart ohne Flutter, JavaScript über eingebettetes QuickJS

Status: gilt.

## Entscheidung

Das Plugin ist ein Kommandozeilenprogramm in Dart (`dart build cli`), ohne Flutter. Der Prüfkern und die Simulation der Logikaufgaben sind JavaScript, weil sie auch im Browser der Lernenden laufen; im Plugin führt sie QuickJS-ng aus, eingebettet als C-Quelltext und über FFI angebunden.

Die Einbindung folgt dem Weg aus dart_couch, als Kopie ohne Abhängigkeit zu dart_couch: QuickJS-Quelltext unter `third_party/quickjs/`, C-Wrapper unter `native/`, Build-Hook `hook/build.dart` (mit der Umgehung für MSVC-Pfade mit Leerzeichen), Aktualisierung nur von Hand mit `update_quickjs.sh`, danach `dart test`. Die Dart-Seite (`JsEngine`) liegt unter `lib/core/js/`, nicht unter einer Funktion, damit spätere Funktionen sie mitnutzen.

Gründe: Dart-Pakete bleiben über Jahre verträglich; ein Node-Projekt bricht erfahrungsgemäß an inkompatiblen Paketänderungen. Mit QuickJS bleibt es bei einem JS-Prüfkern, der im Browser und im Plugin derselbe Code ist. Ein eigenes Fenster braucht das Plugin nicht (ADR 0002), also auch kein Flutter.

## Verworfen

Das Plugin in Node.js/TypeScript als einzelne Programmdatei (hätte den Baukasten unverändert übernommen, aber die Wartung hinge an npm-Paketen). Den JS-Prüfkern nach Dart portieren (ein dritter Kern mit derselben Bedeutung, dreifach zu pflegen und abzusichern). Node.js als Hilfsprozess mitliefern (zwei Laufzeiten, großer Installer). QuickJS als eigenes Repository oder gemeinsames Paket mit dart_couch (der Entwickler will die Projekte nicht verbinden). Flutter (keine eigene Oberfläche nötig).
