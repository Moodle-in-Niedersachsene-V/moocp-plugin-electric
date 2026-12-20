import '../../../core/json/json_lesen.dart';

/// Ein Stromlaufplan, wie ihn der Plan-Editor schreibt und der Prüfkern liest
/// (die „Schaltung“ der Stromlaufplanaufgabe): Bauteile, Leitungen und bei der
/// Stufe „von Hand“ die Strompfadmarken.
///
/// Die Einträge bleiben als JSON, wie sie gelesen wurden: Welche Felder ein
/// Bauteil hat, entscheidet die Bauteilbibliothek des Kerns (`web/stromlaufplan/
/// kern/plan-bibliothek.js`), und ein Feld, das diese Fassung nicht kennt (etwa
/// `inneres` eines Bauteils mit Innenleben), darf beim Lesen und Schreiben nicht
/// verloren gehen. Ob ein Plan gültig ist, sagt der Prüfkern.
class Stromlaufplan {
  /// Die Bauteile, jedes ein unveränderliches JSON-Objekt.
  final List<Map<String, Object?>> bauteile;

  /// Die Leitungen, jede ein unveränderliches JSON-Objekt.
  final List<Map<String, Object?>> leitungen;

  /// Die Strompfadmarken; `null`, wenn der Plan keine speichert (Stufe
  /// „automatisch“).
  final List<Map<String, Object?>>? strompfade;

  /// Felder des Plans, die diese Fassung nicht kennt.
  final Map<String, Object?> weitere;

  Stromlaufplan({
    required List<Map<String, Object?>> bauteile,
    required List<Map<String, Object?>> leitungen,
    List<Map<String, Object?>>? strompfade,
    Map<String, Object?> weitere = const {},
  }) : bauteile = _einfrierenListe(bauteile),
       leitungen = _einfrierenListe(leitungen),
       strompfade = strompfade == null ? null : _einfrierenListe(strompfade),
       weitere = _einfrierenObjekt(weitere);

  /// Die leere Fläche.
  static final leer = Stromlaufplan(bauteile: const [], leitungen: const []);

  /// Liest einen Plan aus dem Text einer JSON-Datei. Wirft [FormatFehler] mit
  /// Stellenangabe, wenn der Text kein Plan ist.
  factory Stromlaufplan.ausJsonText(String text) => Stromlaufplan.ausJson(
    JsonObjekt.von(jsonDecodeOderFehler(text), 'Stromlaufplan'),
  );

  static const _bekannt = {'bauteile', 'leitungen', 'strompfade'};

  factory Stromlaufplan.ausJson(JsonObjekt j) {
    List<Map<String, Object?>> eintraege(
      String schluessel, {
      bool pflicht = false,
    }) => j.objekte(schluessel, (o) => o.ohne(const {}), pflicht: pflicht);
    return Stromlaufplan(
      bauteile: eintraege('bauteile', pflicht: true),
      leitungen: eintraege('leitungen', pflicht: true),
      strompfade: j.hat('strompfade') ? eintraege('strompfade') : null,
      weitere: j.ohne(_bekannt),
    );
  }

  /// Der Plan als JSON; eine Kopie, die der Aufrufer verändern darf.
  Map<String, Object?> alsJson() => {
    'bauteile': _kopie(bauteile),
    'leitungen': _kopie(leitungen),
    if (strompfade != null) 'strompfade': _kopie(strompfade),
    ..._kopie(weitere) as Map<String, Object?>,
  };
}

List<Map<String, Object?>> _einfrierenListe(List<Map<String, Object?>> liste) =>
    List.unmodifiable([for (final e in liste) _einfrierenObjekt(e)]);

Map<String, Object?> _einfrierenObjekt(Map<String, Object?> objekt) =>
    Map.unmodifiable({
      for (final e in objekt.entries) e.key: _einfrieren(e.value),
    });

Object? _einfrieren(Object? wert) => switch (wert) {
  Map() => _einfrierenObjekt(wert.cast<String, Object?>()),
  List() => List<Object?>.unmodifiable([for (final e in wert) _einfrieren(e)]),
  _ => wert,
};

Object? _kopie(Object? wert) => switch (wert) {
  Map() => {for (final e in wert.entries) e.key as String: _kopie(e.value)},
  List() => [for (final e in wert) _kopie(e)],
  _ => wert,
};
