import 'dart:io';

import 'package:elektro/core/web/gemeinsame_quellen.dart';

import 'js_zugriff.dart';

/// Die gemeinsamen Editor-Dateien in QuickJS mit dem Ersatz-DOM aus
/// `test/support/fake_dom.js`: zum Testen der Teile, die eine Oberfläche
/// anfassen.
class GemeinsamZugriff extends JsZugriff {
  GemeinsamZugriff._(super.engine);

  static Future<GemeinsamZugriff> laden() async => GemeinsamZugriff._(
    await JsZugriff.ladeEngine([
      for (final datei in gemeinsameEditorDateien) datei.split('/'),
    ], zusatz: File('test/support/fake_dom.js').readAsStringSync()),
  );
}
