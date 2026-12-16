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
