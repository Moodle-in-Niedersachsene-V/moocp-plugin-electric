import 'werkzeug.dart';

/// Ein Aufruf ist nicht möglich; [meldung] sagt der KI, was sie tun soll.
final class Anleitung implements Exception {
  const Anleitung(this.meldung);

  final String meldung;
}

/// [wert] als JSON-Objekt, sonst `null`.
Map<String, Object?>? objektOderNull(Object? wert) =>
    wert is Map ? wert.cast<String, Object?>() : null;

/// Führt [arbeit] aus und macht die Fehler, die die KI beheben kann, zu einer
/// Antwort mit Meldung: eine [Anleitung] mit ihrer Meldung, jeden anderen
/// Fehler, den [uebersetze] kennt (mit dem Satz für die KI beantwortet). Jeder
/// andere Fehler geht an den Server (feste Meldung).
Future<Antwort> melde(
  Future<Antwort> Function() arbeit,
  Antwort? Function(Object fehler) uebersetze,
) async {
  try {
    return await arbeit();
  } on Anleitung catch (a) {
    return Antwort.fehler(a.meldung);
  } on Object catch (f) {
    final antwort = uebersetze(f);
    if (antwort == null) rethrow;
    return antwort;
  }
}
