/// Wie ein geöffneter Editor endet. Genau eines davon liefert
/// `EditorDienst.oeffne`.
sealed class EditorErgebnis {
  const EditorErgebnis();
}

/// „Fertig“ in der Seite: [stand] ist, was die Seite gesendet hat (JSON).
final class EditorFertig extends EditorErgebnis {
  const EditorFertig(this.stand);

  final Object? stand;
}

/// „Abbrechen“ in der Seite; kein Stand.
final class EditorAbbruchSeite extends EditorErgebnis {
  const EditorAbbruchSeite();
}

/// Die KI hat den Aufruf abgebrochen; kein Stand.
final class EditorAbbruchKi extends EditorErgebnis {
  const EditorAbbruchKi();
}

/// Ein neuer Aufruf hat diesen Editor abgelöst; kein Stand.
final class EditorErsetzt extends EditorErgebnis {
  const EditorErsetzt();
}
