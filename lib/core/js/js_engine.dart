import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'js_ergebnis.dart';
import 'quickjs_bindings.dart' as bindings;

export 'js_ergebnis.dart';

/// Eine JavaScript-Umgebung auf Basis von QuickJS (über FFI).
///
/// Der Zustand (Variablen, Funktionen) bleibt über mehrere [auswerten]-Aufrufe
/// erhalten. Nach Gebrauch [freigeben] aufrufen, sonst bleibt der native
/// Speicher belegt.
class JsEngine {
  Pointer<Void> _engine;

  JsEngine() : _engine = bindings.qjsNew() {
    if (_engine == nullptr) {
      throw StateError('QuickJS-Umgebung konnte nicht angelegt werden.');
    }
  }

  /// Wertet [code] als globales Skript aus.
  ///
  /// Fehler in [code] kommen als [JsErgebnis] mit `istFehler`; eine Ausnahme
  /// gibt es nur, wenn die Umgebung schon freigegeben ist.
  JsErgebnis auswerten(String code) {
    if (_engine == nullptr) {
      throw StateError('Die JavaScript-Umgebung ist schon freigegeben.');
    }
    // Die Länge in Bytes kommt aus dem nativen Puffer: QuickJS erwartet UTF-8
    // und keine nullterminierte Zeichenkette, die Zeichenanzahl wäre falsch.
    final codeUtf8 = code.toNativeUtf8();
    final outWert = calloc<Pointer<Char>>();
    final outFehler = calloc<Pointer<Char>>();
    try {
      final rc = bindings.qjsEval(
        _engine,
        codeUtf8.cast<Char>(),
        codeUtf8.length,
        outWert,
        outFehler,
      );
      if (rc != 0) {
        return JsErgebnis(
          text: _lesen(outFehler.value) ?? 'Unbekannter Fehler',
          istFehler: true,
        );
      }
      return JsErgebnis(text: _lesen(outWert.value) ?? '', istFehler: false);
    } finally {
      // Der C-Wrapper legt die Zeichenketten mit malloc an; wir geben sie frei.
      _freigeben(outWert.value);
      _freigeben(outFehler.value);
      calloc.free(outWert);
      calloc.free(outFehler);
      malloc.free(codeUtf8);
    }
  }

  /// Gibt die native Umgebung frei. Mehrfaches Aufrufen schadet nicht.
  void freigeben() {
    if (_engine == nullptr) return;
    bindings.qjsDispose(_engine);
    _engine = nullptr;
  }

  // QuickJS kodiert einzelne Surrogate (z. B. aus "\ud800") als ungültiges
  // UTF-8. Mit allowMalformed bekommen wir Ersatzzeichen statt einer Ausnahme.
  static String? _lesen(Pointer<Char> zeiger) {
    if (zeiger == nullptr) return null;
    final utf8Zeiger = zeiger.cast<Utf8>();
    final Uint8List bytes = utf8Zeiger.cast<Uint8>().asTypedList(
      utf8Zeiger.length,
    );
    return utf8.decode(bytes, allowMalformed: true);
  }

  static void _freigeben(Pointer<Char> zeiger) {
    if (zeiger != nullptr) malloc.free(zeiger);
  }
}
