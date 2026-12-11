import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Der Weg eines Werkzeugs zur Adresse der App für Plugins (moocp E35). Eine
/// Schnittstelle, damit Werkzeuge ohne laufendes moocp getestet werden können.
abstract interface class AppZugang {
  /// Der Pfad des Unterordners dieses Plugins im Arbeitsordner von moocp
  /// (`plugin-<Kurzname>`). moocp legt ihn an. Wirft [AppZugangFehler].
  Future<String> arbeitsunterordner();
}

/// moocp war nicht erreichbar oder hat die Anfrage abgelehnt; [meldung] ist für
/// die KI bestimmt.
final class AppZugangFehler implements Exception {
  const AppZugangFehler(this.meldung);

  final String meldung;

  @override
  String toString() => 'AppZugangFehler: $meldung';
}

/// Die Adresse der App für Plugins über HTTP: JSON per `POST`, angemeldet mit
/// dem Schlüssel des Plugins und dem Token des laufenden Aufrufs (moocp prüft
/// beides; ohne laufenden Aufruf lehnt es ab).
final class HttpAppZugang implements AppZugang {
  HttpAppZugang({
    required this.adresse,
    required this.schluessel,
    required this.aufrufToken,
  });

  final Uri adresse;
  final String schluessel;
  final String aufrufToken;

  static const _zeitgrenze = Duration(seconds: 30);

  @override
  Future<String> arbeitsunterordner() async {
    final antwort = await _post('/v1/arbeitsordner', const {});
    final pfad = antwort['pfad'];
    if (pfad is! String || pfad.isEmpty) {
      throw const AppZugangFehler(
        'moocp hat den Arbeitsordner nicht genannt: Die Antwort enthält keinen Pfad.',
      );
    }
    return pfad;
  }

  Future<Map<String, Object?>> _post(
    String pfad,
    Map<String, Object?> daten,
  ) async {
    final http = HttpClient();
    try {
      final anfrage = await http.postUrl(adresse.resolve(pfad));
      anfrage.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $schluessel')
        ..set('Moocp-Aufruf', aufrufToken)
        ..contentType = ContentType.json;
      anfrage.add(utf8.encode(jsonEncode(daten)));
      final antwort = await anfrage.close().timeout(_zeitgrenze);
      final text = await utf8.decodeStream(antwort).timeout(_zeitgrenze);
      final Object? json;
      try {
        json = jsonDecode(text);
      } on FormatException {
        throw AppZugangFehler(
          'moocp hat unverständlich geantwortet (Status ${antwort.statusCode}).',
        );
      }
      if (antwort.statusCode != HttpStatus.ok || json is! Map) {
        final grund = json is Map ? json['fehler'] : null;
        throw AppZugangFehler(
          grund is String
              ? 'moocp hat die Anfrage abgelehnt: $grund'
              : 'moocp hat die Anfrage abgelehnt (Status ${antwort.statusCode}).',
        );
      }
      return json.cast<String, Object?>();
    } on IOException {
      throw const AppZugangFehler(
        'moocp ist unter seiner Adresse für Plugins nicht erreichbar.',
      );
    } on TimeoutException {
      throw const AppZugangFehler('moocp hat nicht rechtzeitig geantwortet.');
    } finally {
      http.close(force: true);
    }
  }
}
