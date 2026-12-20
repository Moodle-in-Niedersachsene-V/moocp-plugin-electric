import '../../../core/json/json_lesen.dart';

export '../../../core/json/json_lesen.dart'
    show FormatFehler, JsonObjekt, jsonDecodeOderFehler;

/// Fehler beim Lesen einer Logikaufgabe oder Schaltung aus JSON. Der Name
/// bleibt für die öffentliche Bibliothek (`lib/logik.dart`) erhalten; der Typ
/// ist der gemeinsame [FormatFehler].
typedef LogikFormatFehler = FormatFehler;
