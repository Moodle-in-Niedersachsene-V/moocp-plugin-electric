// Schreibt `docs/images/ausprobieren.png`, das Bildschirmfoto der Seite zum
// Ausprobieren. Anders als die Szenen neben dieser Datei braucht die Seite das
// laufende Plugin: Es öffnet sie hier mit Chrome ohne Fenster statt im Browser
// der Lehrkraft. Aufgerufen von `bilder.ps1`.
//
//   dart run docs/images/quelle/ausprobieren.dart <Pfad zur chrome.exe>
import 'dart:io';

import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/core/web/editor_dienst.dart';
import 'package:elektro/features/ausprobieren/data/ausprobier_seite.dart';

final class _Foto implements BrowserOeffner {
  _Foto(this._chrome);

  final String _chrome;

  @override
  Future<void> oeffne(Uri adresse) async {
    // Ohne Rohre: Ein Hilfsprozess von Chrome hält sie nach dem Bild noch offen.
    final chrome = await Process.start(_chrome, [
      '--headless=new',
      '--hide-scrollbars',
      '--window-size=1400,850',
      // Kürzer als der Takt, in dem die Seite dem Plugin meldet (1 s): Auf eine
      // Anfrage daraus wartet Chrome sonst nach dem Bild.
      '--virtual-time-budget=900',
      '--screenshot=${File('docs/images/ausprobieren.png').absolute.path}',
      '$adresse',
    ], mode: ProcessStartMode.inheritStdio);
    final ende = await chrome.exitCode;
    if (ende != 0) throw BrowserFehler('Chrome endete mit $ende.');
  }
}

Future<void> main(List<String> argumente) async {
  final seite = AusprobierSeite(
    EditorDienst(webOrdner: Directory('web'), browser: _Foto(argumente.single)),
  );
  await seite.oeffne();
  await seite.appEndet();
}
