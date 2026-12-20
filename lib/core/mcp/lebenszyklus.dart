/// Was eine Funktion des Plugins tut, wenn moocp ein Ende meldet
/// (Plugin-Schnittstelle 2, moocp E42): eigene Fenster schließen. Der
/// MCP-Server kennt die Funktionen nicht; er ruft nur diese Schnittstelle.
abstract interface class Lebenszyklus {
  /// Das Instanzprofil [profil] (technischer Name wie in `moocp/profil`) ist
  /// abgemeldet, entfernt, oder das Plugin ist dort ausgeschaltet
  /// (`notifications/moocp/profil`). Fenster, die aus diesem Profil geöffnet
  /// wurden, schließen.
  Future<void> profilEndet(String profil);

  /// moocp endet oder beendet das Plugin (`notifications/moocp/ende`): alle
  /// Fenster schließen. Das Programm selbst beendet `startePlugin`.
  Future<void> appEndet();
}

/// Für ein Plugin ohne Fenster und für Tests.
final class OhneFenster implements Lebenszyklus {
  const OhneFenster();

  @override
  Future<void> profilEndet(String profil) async {}

  @override
  Future<void> appEndet() async {}
}

/// Mehrere Funktionen, die je eigene Fenster öffnen: Ein Ende geht an alle, auch
/// wenn eine beim Schließen scheitert; den ersten Fehler wirft der Aufruf erst,
/// nachdem alle fertig sind.
final class MehrereLebenszyklen implements Lebenszyklus {
  const MehrereLebenszyklen(this._lebenszyklen);

  final List<Lebenszyklus> _lebenszyklen;

  @override
  Future<void> profilEndet(String profil) async {
    await Future.wait([for (final l in _lebenszyklen) l.profilEndet(profil)]);
  }

  @override
  Future<void> appEndet() async {
    await Future.wait([for (final l in _lebenszyklen) l.appEndet()]);
  }
}
