import 'dart:async';

/// Ruft [beiEnde] auf, wenn [eingabe] endet, die Standardeingabe: Dann ist
/// moocp fort, auch wenn es sich nicht ordentlich beenden konnte, und kein
/// Plugin soll zurückbleiben. Auch ein Fehler der Eingabe heißt, dass moocp
/// fort ist. Eingegebenes wird verworfen.
void beiEndeDerEingabe(Stream<List<int>> eingabe, void Function() beiEnde) {
  eingabe.listen(
    (_) {},
    onDone: beiEnde,
    onError: (Object _) => beiEnde(),
    cancelOnError: true,
  );
}
