import 'dart:io';

/// Öffnet eine Adresse im Standardbrowser. Eine Schnittstelle, damit Tests
/// keinen Browser starten.
abstract interface class BrowserOeffner {
  /// Wirft [BrowserFehler], wenn sich kein Browser starten ließ.
  Future<void> oeffne(Uri adresse);
}

/// Der Browser konnte nicht geöffnet werden.
final class BrowserFehler implements Exception {
  BrowserFehler(this.meldung);

  final String meldung;

  @override
  String toString() => 'BrowserFehler: $meldung';
}

/// Programm und Argumente, die [adresse] auf dem Betriebssystem [os] (Werte von
/// `Platform.operatingSystem`) im Standardbrowser öffnen; `null` für ein
/// unbekanntes System.
///
/// Unter Windows `rundll32` statt `cmd /c start`: Die Adresse geht so nie
/// durch eine Shell, die Zeichen wie `&` deuten würde.
(String, List<String>)? browserKommando(String os, Uri adresse) => switch (os) {
  'windows' => ('rundll32', ['url.dll,FileProtocolHandler', '$adresse']),
  'linux' => ('xdg-open', ['$adresse']),
  'macos' => ('open', ['$adresse']),
  _ => null,
};

/// Öffnet den Standardbrowser des Betriebssystems.
final class StandardBrowser implements BrowserOeffner {
  @override
  Future<void> oeffne(Uri adresse) async {
    final kommando = browserKommando(Platform.operatingSystem, adresse);
    if (kommando == null) {
      throw BrowserFehler(
        'Auf ${Platform.operatingSystem} weiß das Plugin nicht, wie es den '
        'Browser öffnet.',
      );
    }
    try {
      // Abgekoppelt: xdg-open und open kehren erst zurück, wenn der Browser
      // übernommen hat, und ein Warten brächte nur Hänger.
      await Process.start(
        kommando.$1,
        kommando.$2,
        mode: ProcessStartMode.detached,
      );
    } on ProcessException catch (f) {
      throw BrowserFehler(
        'Der Browser ließ sich nicht öffnen (${kommando.$1}): ${f.message}',
      );
    }
  }
}
