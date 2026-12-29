import 'dart:io';

import 'package:elektro/core/web/gemeinsame_quellen.dart';

import 'js_zugriff.dart';

/// Die gemeinsamen Editor-Dateien in QuickJS mit dem Ersatz-DOM aus
/// `test/support/fake_dom.js`: zum Testen der Teile, die eine Oberfläche
/// anfassen.
class GemeinsamZugriff extends JsZugriff {
  GemeinsamZugriff._(super.engine);

  /// [weitere] sind Dateien unter `web/`, die nach den gemeinsamen laden.
  static Future<GemeinsamZugriff> laden([
    List<String> weitere = const [],
  ]) async => GemeinsamZugriff._(
    await JsZugriff.ladeEngine([
      for (final datei in [...gemeinsameEditorDateien, ...weitere])
        datei.split('/'),
    ], zusatz: File('test/support/fake_dom.js').readAsStringSync()),
  );
}
