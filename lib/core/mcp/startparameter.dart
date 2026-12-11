/// Der Name der Umgebungsvariablen, in der moocp den Schlüssel mitgibt. Der
/// Schlüssel kommt nicht über die Kommandozeile, weil er dort in jeder
/// Prozessliste stünde.
const schluesselVariable = 'MOOCP_PLUGIN_SCHLUESSEL';

/// Was moocp dem Programm beim Start mitgibt: den Port (`--port <Zahl>`) und
/// den Schlüssel (Umgebung), dazu der Schalter `--entwicklung` für den, der das
/// Plugin selbst startet.
final class Startparameter {
  const Startparameter({
    required this.port,
    required this.schluessel,
    required this.entwicklung,
  });

  /// Liest [argumente] und [umgebung]. Liefert `null`, wenn der Port oder der
  /// Schlüssel fehlt oder ungültig ist: Ohne beides gibt es nichts
  /// anzubieten, und ein Plugin ohne Schlüssel stünde jedem Programm auf dem
  /// Rechner offen.
  static Startparameter? lesen(
    List<String> argumente,
    Map<String, String> umgebung,
  ) {
    final stelle = argumente.indexOf('--port');
    if (stelle < 0 || stelle + 1 >= argumente.length) return null;
    final port = int.tryParse(argumente[stelle + 1]);
    if (port == null || port < 1 || port > 65535) return null;
    final schluessel = umgebung[schluesselVariable] ?? '';
    if (schluessel.isEmpty) return null;
    return Startparameter(
      port: port,
      schluessel: schluessel,
      entwicklung: argumente.contains('--entwicklung'),
    );
  }

  final int port;

  /// Geheim: steht nie in einem Protokoll und nie in einer Antwort.
  final String schluessel;

  /// Zum Entwickeln von Hand gestartet: Die Standardeingabe gehört dann nicht
  /// moocp, und das Plugin endet nicht mit ihr.
  final bool entwicklung;
}
