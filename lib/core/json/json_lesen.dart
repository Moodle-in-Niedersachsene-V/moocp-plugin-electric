import 'dart:convert';

/// Fehler beim Lesen einer Aufgabe, einer Schaltung oder eines Plans aus JSON.
///
/// Die Meldung nennt die Stelle (z. B. `anforderungen[2].punkte`), damit
/// Lehrkraft und KI den Fehler im Text finden.
class FormatFehler implements Exception {
  final String meldung;

  const FormatFehler(this.meldung);

  @override
  String toString() => 'FormatFehler: $meldung';
}

/// Liest JSON-Text; Syntaxfehler kommen als [FormatFehler].
Object? jsonDecodeOderFehler(String text) {
  try {
    return jsonDecode(text);
  } on FormatException catch (e) {
    throw FormatFehler('Kein gültiges JSON: ${e.message}');
  }
}

/// Lesehilfen für JSON-Objekte mit Stellenangabe in den Fehlermeldungen.
class JsonObjekt {
  final Map<String, Object?> _daten;
  final String _pfad;

  JsonObjekt._(this._daten, this._pfad);

  /// Erwartet ein JSON-Objekt; [pfad] benennt die Stelle für Fehlermeldungen.
  factory JsonObjekt.von(Object? wert, String pfad) {
    if (wert is! Map) {
      throw FormatFehler('$pfad muss ein Objekt sein.');
    }
    return JsonObjekt._(wert.cast<String, Object?>(), pfad);
  }

  String _stelle(String schluessel) =>
      _pfad.isEmpty ? schluessel : '$_pfad.$schluessel';

  bool hat(String schluessel) => _daten[schluessel] != null;

  /// Alle Einträge, deren Schlüssel nicht in [bekannt] steht, unverändert.
  Map<String, Object?> ohne(Set<String> bekannt) => {
    for (final e in _daten.entries)
      if (!bekannt.contains(e.key)) e.key: e.value,
  };

  String text(String schluessel) =>
      textOderNull(schluessel) ??
      (throw FormatFehler('${_stelle(schluessel)} fehlt.'));

  String? textOderNull(String schluessel) {
    final wert = _daten[schluessel];
    if (wert == null) return null;
    if (wert is! String) {
      throw FormatFehler('${_stelle(schluessel)} muss ein Text sein.');
    }
    return wert;
  }

  int ganzzahl(String schluessel, {int? vorgabe}) {
    final wert = _daten[schluessel];
    if (wert == null && vorgabe != null) return vorgabe;
    return _zahl(schluessel, wert);
  }

  int? ganzzahlOderNull(String schluessel) {
    final wert = _daten[schluessel];
    return wert == null ? null : _zahl(schluessel, wert);
  }

  num? zahlOderNull(String schluessel) {
    final wert = _daten[schluessel];
    if (wert == null) return null;
    if (wert is! num) {
      throw FormatFehler('${_stelle(schluessel)} muss eine Zahl sein.');
    }
    return wert;
  }

  int _zahl(String schluessel, Object? wert) {
    if (wert is int) return wert;
    if (wert is double && wert == wert.truncateToDouble()) return wert.toInt();
    throw FormatFehler('${_stelle(schluessel)} muss eine ganze Zahl sein.');
  }

  bool? wahrheitswertOderNull(String schluessel) {
    final wert = _daten[schluessel];
    if (wert is bool) return wert;
    if (wert == null) return null;
    throw FormatFehler('${_stelle(schluessel)} muss wahr oder falsch sein.');
  }

  /// Liste von Objekten; fehlt sie, ist sie leer (außer mit [pflicht]).
  List<T> objekte<T>(
    String schluessel,
    T Function(JsonObjekt objekt) lesen, {
    bool pflicht = false,
  }) {
    if (pflicht && _daten[schluessel] == null) {
      throw FormatFehler('${_stelle(schluessel)} fehlt.');
    }
    final liste = _liste(schluessel);
    return List.unmodifiable([
      for (var i = 0; i < liste.length; i++)
        lesen(JsonObjekt.von(liste[i], '${_stelle(schluessel)}[$i]')),
    ]);
  }

  List<String> texte(String schluessel) => List.unmodifiable([
    for (final (i, wert) in _liste(schluessel).indexed)
      wert is String
          ? wert
          : throw FormatFehler(
              '${_stelle(schluessel)}[$i] muss ein Text sein.',
            ),
  ]);

  /// Liste von Texten, in der einzelne Einträge fehlen (`null`) dürfen.
  List<String?>? textlisteOderNull(String schluessel) {
    if (_daten[schluessel] == null) return null;
    return List.unmodifiable([
      for (final (i, wert) in _liste(schluessel).indexed)
        wert == null || wert is String
            ? wert as String?
            : throw FormatFehler(
                '${_stelle(schluessel)}[$i] muss ein Text oder null sein.',
              ),
    ]);
  }

  List<int> ganzzahlen(String schluessel) => List.unmodifiable([
    for (final (i, wert) in _liste(schluessel).indexed)
      _zahl('$schluessel[$i]', wert),
  ]);

  /// Liste von Zahlenpaaren (ein Ablauf: Eingang und neuer Wert).
  List<(int, int)> ganzzahlPaare(String schluessel) => List.unmodifiable([
    for (final (i, wert) in _liste(schluessel).indexed)
      if (wert is List && wert.length == 2)
        (
          _zahl('$schluessel[$i][0]', wert[0]),
          _zahl('$schluessel[$i][1]', wert[1]),
        )
      else
        throw FormatFehler('${_stelle(schluessel)}[$i] muss ein Paar sein.'),
  ]);

  /// Liste von Zahlenlisten verschiedener Länge.
  List<List<int>> ganzzahlListen(String schluessel) => List.unmodifiable([
    for (final (i, wert) in _liste(schluessel).indexed)
      if (wert is List)
        List<int>.unmodifiable([
          for (final (k, zahl) in wert.indexed)
            _zahl('$schluessel[$i][$k]', zahl),
        ])
      else
        throw FormatFehler('${_stelle(schluessel)}[$i] muss eine Liste sein.'),
  ]);

  List<Object?> _liste(String schluessel) {
    final wert = _daten[schluessel];
    if (wert == null) return const [];
    if (wert is! List) {
      throw FormatFehler('${_stelle(schluessel)} muss eine Liste sein.');
    }
    return wert;
  }

  /// Untergeordnetes Objekt, falls vorhanden.
  T? objektOderNull<T>(String schluessel, T Function(JsonObjekt objekt) lesen) {
    final wert = _daten[schluessel];
    if (wert == null) return null;
    return lesen(JsonObjekt.von(wert, _stelle(schluessel)));
  }
}
