import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Der Weg eines Werkzeugs zur Adresse der App für Plugins (moocp E35). Eine
/// Schnittstelle, damit Werkzeuge ohne laufendes moocp getestet werden können.
abstract interface class AppZugang {
  /// Der Pfad des Unterordners dieses Plugins im Arbeitsordner von moocp
  /// (`plugin-<Kurzname>`). moocp legt ihn an. Wirft [AppZugangFehler].
  Future<String> arbeitsunterordner();

  /// Ruft das eingebaute Werkzeug [name] von moocp im Profil dieses Aufrufs auf.
  /// Ohne Zeitgrenze, denn eine Freigabe durch die Lehrkraft kann lange dauern;
  /// das Ende des Aufrufs beendet das Warten. Wirft [AppZugangFehler], wenn keine
  /// Antwort des Werkzeugs kam.
  Future<Werkzeugantwort> werkzeug(String name, Map<String, Object?> argumente);
}

/// Die Antwort eines eingebauten Werkzeugs von moocp. Der Text ist für die KI
/// geschrieben und kann Inhalte aus Moodle enthalten.
typedef Werkzeugantwort = ({String text, bool fehlgeschlagen});

/// moocp war nicht erreichbar oder hat die Anfrage abgelehnt; [meldung] ist für
/// die KI bestimmt.
final class AppZugangFehler implements Exception {
  const AppZugangFehler(
    this.meldung, {
    this.endgueltig = false,
    this.nichtsGeschehen = false,
  });

  final String meldung;

  /// Jeder weitere Aufruf in diesem Auftrag scheiterte ebenso.
  final bool endgueltig;

  /// moocp hat die Anfrage sicher nicht ausgeführt. Sonst ist offen, ob das
  /// Werkzeug gelaufen ist.
  final bool nichtsGeschehen;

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
    this.abbruch,
  });

  final Uri adresse;
  final String schluessel;
  final String aufrufToken;

  /// Endet, wenn moocp den Aufruf abbricht; dann endet auch das Warten auf ein
  /// Werkzeug.
  final Future<void>? abbruch;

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

  @override
  Future<Werkzeugantwort> werkzeug(
    String name,
    Map<String, Object?> argumente,
  ) async {
    final anfrage = _post('/v1/werkzeug', {
      'name': name,
      'argumente': argumente,
    }, zeitgrenze: null);
    final antwort = await switch (abbruch) {
      null => anfrage,
      final ende => Future.any([
        anfrage,
        ende.then(
          (_) => throw const AppZugangFehler(
            'Der Aufruf ist abgebrochen.',
            endgueltig: true,
          ),
        ),
      ]),
    };
    if (antwort case {
      'text': final String text,
      'fehlgeschlagen': final bool fehlgeschlagen,
    }) {
      return (text: text, fehlgeschlagen: fehlgeschlagen);
    }
    throw const AppZugangFehler(
      'moocp hat unverständlich geantwortet: Die Antwort des Werkzeugs hat '
      'nicht die erwartete Form.',
    );
  }

  Future<Map<String, Object?>> _post(
    String pfad,
    Map<String, Object?> daten, {
    Duration? zeitgrenze = _zeitgrenze,
  }) async {
    Future<T> warte<T>(Future<T> auf) =>
        zeitgrenze == null ? auf : auf.timeout(zeitgrenze);
    final http = HttpClient()..connectionTimeout = _zeitgrenze;
    // Das Warten endet mit dem Abbruch; ohne das Schließen bliebe die Verbindung
    // bis zur Antwort offen.
    abbruch?.then((_) => http.close(force: true));
    var verbunden = false;
    try {
      final anfrage = await http.postUrl(adresse.resolve(pfad));
      verbunden = true;
      anfrage.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $schluessel')
        ..set('Moocp-Aufruf', aufrufToken)
        ..contentType = ContentType.json;
      anfrage.add(utf8.encode(jsonEncode(daten)));
      final antwort = await warte(anfrage.close());
      final text = await warte(utf8.decodeStream(antwort));
      final status = antwort.statusCode;
      final Object? json;
      try {
        json = jsonDecode(text);
      } on FormatException {
        throw AppZugangFehler(
          'moocp hat unverständlich geantwortet (Status $status).',
        );
      }
      if (status != HttpStatus.ok || json is! Map) {
        final grund = json is Map ? json['fehler'] : null;
        throw AppZugangFehler(
          grund is String
              ? 'moocp hat die Anfrage abgelehnt: $grund'
              : 'moocp hat die Anfrage abgelehnt (Status $status).',
          endgueltig: _aufrufVorbei.contains(status),
          nichtsGeschehen: _vorDemWerkzeug.contains(status),
        );
      }
      return json.cast<String, Object?>();
    } on IOException {
      throw verbunden
          ? const AppZugangFehler(
              'Die Verbindung zu moocp ist abgebrochen, bevor die Antwort da '
              'war.',
            )
          : const AppZugangFehler(
              'moocp ist unter seiner Adresse für Plugins nicht erreichbar.',
              endgueltig: true,
              nichtsGeschehen: true,
            );
    } on FormatException {
      throw const AppZugangFehler('moocp hat unverständlich geantwortet.');
    } on TimeoutException {
      throw const AppZugangFehler('moocp hat nicht rechtzeitig geantwortet.');
    } finally {
      http.close(force: true);
    }
  }

  // moocp, lib/plugin/app_adresse/endpunkte.dart: Schlüssel oder Token gelten
  // nicht (mehr), oder der Aufruf ist zu Ende.
  static const _aufrufVorbei = {
    HttpStatus.unauthorized,
    HttpStatus.forbidden,
    HttpStatus.conflict,
  };

  // Abgewiesen, bevor das Werkzeug lief. 409 gehört nicht dazu: Der Aufruf kann
  // enden, während es schreibt.
  static const _vorDemWerkzeug = {
    HttpStatus.badRequest,
    HttpStatus.unauthorized,
    HttpStatus.forbidden,
    HttpStatus.notFound,
    HttpStatus.methodNotAllowed,
    HttpStatus.requestEntityTooLarge,
    HttpStatus.unprocessableEntity,
  };
}
