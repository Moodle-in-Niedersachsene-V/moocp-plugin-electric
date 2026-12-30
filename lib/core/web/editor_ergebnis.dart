/// Wie es um den Editor steht, den `EditorDienst.lies` meldet.
sealed class EditorErgebnis {
  const EditorErgebnis();
}

/// Der Editor ist offen. [stand] ist, was die Seite zuletzt gemeldet hat (JSON);
/// solange sie sich noch nicht gemeldet hat ([seiteHatGemeldet] ist `false`), ist
/// es der Entwurf, mit dem der Editor geöffnet wurde. [nummer] zählt jede
/// Änderung der Lehrkraft (nach einem Neuladen der Seite in einem neuen
/// Bereich, die Folge hat also Lücken) und dient `EditorDienst.aendere` als Beleg dafür,
/// worauf eine Änderung beruht.
final class EditorOffen extends EditorErgebnis {
  const EditorOffen({
    required this.stand,
    required this.nummer,
    required this.seiteAktiv,
    required this.seiteHatGemeldet,
  });

  final Object? stand;
  final int nummer;

  /// Hat sich die Seite in letzter Zeit beim Plugin gemeldet? `false`: Das
  /// Fenster ist wohl geschlossen oder der Browser ruht.
  final bool seiteAktiv;

  final bool seiteHatGemeldet;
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

/// moocp hat den Editor beendet, ohne dass die Lehrkraft „Fertig“ oder
/// „Abbrechen“ gedrückt hat: Das Instanzprofil, aus dem er geöffnet wurde, ist
/// abgemeldet oder das Plugin dort ausgeschaltet, oder moocp endet. Ein Stand ist
/// nicht bei der KI angekommen.
final class EditorGeschlossen extends EditorErgebnis {
  const EditorGeschlossen();
}

/// Wie `EditorDienst.aendere` ausging.
sealed class EditorAenderung {
  const EditorAenderung();
}

/// Die Seite hat die Änderung übernommen; [nummer] ist der neue Stand.
final class EditorAenderungUebernommen extends EditorAenderung {
  const EditorAenderungUebernommen(this.nummer);

  final int nummer;
}

/// Die Lehrkraft zieht gerade etwas; die Seite übernimmt die Änderung danach.
final class EditorAenderungAufgeschoben extends EditorAenderung {
  const EditorAenderungAufgeschoben();
}

/// Die Lehrkraft hat seit der genannten Nummer etwas geändert; [aktuelleNummer]
/// ist der Stand jetzt.
final class EditorAenderungVeraltet extends EditorAenderung {
  const EditorAenderungVeraltet(this.aktuelleNummer);

  final int aktuelleNummer;
}

/// Die Seite hat nicht rechtzeitig geantwortet (Fenster geschlossen, Browser
/// ruht); ob die Änderung ankam, steht nicht fest.
final class EditorAenderungNichtBestaetigt extends EditorAenderung {
  const EditorAenderungNichtBestaetigt();
}

/// Die Seite konnte die Änderung nicht übernehmen; [grund] ist ihr Satz dazu.
/// Es wurde nichts geändert.
final class EditorAenderungAbgelehnt extends EditorAenderung {
  const EditorAenderungAbgelehnt(this.grund);

  final String grund;
}

/// Es ist kein Editor offen.
final class EditorAenderungKeinEditor extends EditorAenderung {
  const EditorAenderungKeinEditor();
}

/// moocp hat den Editor beendet ([EditorGeschlossen]); die Änderung ging nicht
/// mehr an die Seite.
final class EditorAenderungGeschlossen extends EditorAenderung {
  const EditorAenderungGeschlossen();
}

/// Die Lehrkraft hat „Fertig“ ([fertig]) oder „Abbrechen“ gedrückt.
final class EditorAenderungBeendet extends EditorAenderung {
  const EditorAenderungBeendet({required this.fertig});

  final bool fertig;
}
