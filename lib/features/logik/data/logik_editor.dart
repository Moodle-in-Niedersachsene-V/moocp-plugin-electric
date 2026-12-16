import '../../../core/web/editor_dienst.dart';
import '../../../core/web/editor_ergebnis.dart';
import '../domain/aenderung.dart';
import '../domain/bewertung_pruefen.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';

/// Wie es um den Editor steht, den [LogikEditor.lies] meldet.
sealed class LogikEditorLage {
  const LogikEditorLage();
}

/// Es gibt keinen Editor: Seit dem Start des Plugins wurde keiner geöffnet.
final class LogikEditorKeiner extends LogikEditorLage {
  const LogikEditorKeiner();
}

/// Der Editor ist offen. [entwurf] ist der Stand der Seite als Entwurf (mit
/// `entwurf: true`, Positionen der Bausteine eingeschlossen) im Aufbau der
/// Eingabe von [LogikEditor.oeffne] und [LogikEditor.aendere]; er ist noch keine
/// geprüfte Logikaufgabe.
final class LogikEditorOffen extends LogikEditorLage {
  const LogikEditorOffen(
    this.entwurf, {
    required this.nummer,
    required this.seiteAktiv,
    required this.seiteHatGemeldet,
  });

  final Map<String, Object?> entwurf;
  final int nummer;
  final bool seiteAktiv;
  final bool seiteHatGemeldet;
}

/// Die Lehrkraft hat „Fertig“ gedrückt: [aufgabe] ist die Logikaufgabe als
/// JSON-Objekt, Positionen der Bausteine eingeschlossen.
final class LogikEditorFertig extends LogikEditorLage {
  const LogikEditorFertig(
    this.aufgabe, {
    required this.einUndAusgaengeGeaendert,
    this.ausgangsstand,
  });

  final Map<String, Object?> aufgabe;

  /// Ob sich Nummer, Name oder Schaltverhalten der Ein- oder Ausgänge geändert
  /// haben: Anforderungen sprechen die Ein- und Ausgänge mit ihren Namen an.
  /// Der Vergleich gilt dem Entwurf, den die KI zuletzt in den Editor gegeben
  /// hat (beim Öffnen oder mit [LogikEditor.aendere]).
  final bool einUndAusgaengeGeaendert;

  /// Die bestehende Logikaufgabe, mit der der Editor geöffnet wurde (so, wie sie
  /// in Moodle steht); `null` bei einer neuen. Anders als der Vergleich oben
  /// bleibt er über [LogikEditor.aendere] hinweg derselbe.
  final Logikaufgabe? ausgangsstand;
}

/// Der Modus „Bewertung prüfen“ ist offen: Die Lehrkraft sieht Probelösungen
/// durch. [gesamt] und [offen] zählen die Lösungen und die ohne Urteil, wie die
/// Seite sie zuletzt gemeldet hat (`null`, solange sie sich nicht gemeldet hat);
/// [berechnet] sagt, ob die Probelösungen schon da sind.
final class LogikBewertungPruefenOffen extends LogikEditorLage {
  const LogikBewertungPruefenOffen({
    required this.gesamt,
    required this.offen,
    required this.berechnet,
    required this.seiteAktiv,
    required this.seiteHatGemeldet,
  });

  final int? gesamt;
  final int? offen;
  final bool berechnet;
  final bool seiteAktiv;
  final bool seiteHatGemeldet;
}

/// Die Lehrkraft hat im Modus „Bewertung prüfen“ „Fertig“ gedrückt: jede Lösung
/// hat ein Urteil.
final class LogikBewertungPruefenFertig extends LogikEditorLage {
  const LogikBewertungPruefenFertig(this.ergebnis);

  final BewertungPruefenErgebnis ergebnis;
}

/// Die Lehrkraft hat mit „Abbrechen“ beendet; es gibt keinen Stand.
final class LogikEditorAbgebrochen extends LogikEditorLage {
  const LogikEditorAbgebrochen();
}

/// moocp hat den Editor beendet (Instanzprofil abgemeldet, Plugin dort
/// ausgeschaltet oder moocp endet), ohne dass die Lehrkraft „Fertig“ oder
/// „Abbrechen“ gedrückt hat; der Stand der Lehrkraft ist nicht angekommen. Gilt
/// für beide Modi.
final class LogikEditorGeschlossen extends LogikEditorLage {
  const LogikEditorGeschlossen();
}

/// Der Editor für Logikaufgaben im Browser: der Erstellmodus unter
/// `web/logik/editor/`. Entwurf und Stand sind JSON-Objekte im Aufbau der
/// Entwurfsdatei des Editors (`entwurf: true`, Titel, Aufgabentext, Ein- und
/// Ausgänge, Schaltungen mit Positionen).
///
/// Die Umwandlung zwischen Entwurf und Logikaufgabe macht die Seite selbst:
/// Ihre Klasse `Entwurf` nimmt eine `aufgabe.json` entgegen, hält alle Felder,
/// die der Editor nicht bearbeitet (Anforderungen, Gegenproben, ...), und
/// exportiert sie wieder samt den Positionen der Bausteine. Hier bleibt nur,
/// was die Seite nicht kennt: der Entwurf der KI, auf dem der Stand beruht
/// ([aufgabeAusStand]).
final class LogikEditor {
  LogikEditor(this._dienst);

  final EditorDienst _dienst;

  /// Der Entwurf, den die KI dem offenen Editor zuletzt gegeben hat.
  Map<String, Object?> _quelle = const {};

  /// Die bestehende Logikaufgabe, mit der der Editor geöffnet wurde. [aendere]
  /// rührt sie nicht an: Verglichen wird mit dem, was in Moodle steht, nicht
  /// mit dem letzten Entwurf der KI.
  Logikaufgabe? _ausgangsstand;

  /// Ob der zuletzt geöffnete Editor der Modus „Bewertung prüfen“ ist.
  bool _bewertung = false;

  /// Die Seite unter `web/`.
  static const seite = 'logik/editor/erstellen.html';

  /// Die Seite des Modus „Bewertung prüfen“ unter `web/`.
  static const bewertungSeite = 'logik/editor/bewertung.html';

  /// Läuft der Modus „Bewertung prüfen“ (offen oder mit seinem Ergebnis)? Ihn
  /// kann `aendere` nicht ändern.
  bool get istBewertungPruefen => _bewertung;

  /// Öffnet den Editor mit [quelle] (eine Logikaufgabe oder ein Entwurf der KI;
  /// `null`: leere Aufgabe) und kehrt zurück, sobald der Browser gestartet ist.
  /// Ein offener Editor endet dabei ohne Stand.
  ///
  /// Was der Editor nicht bearbeitet, übernimmt [aufgabeAusStand] aus [quelle].
  /// [ausgangsstand] ist die bestehende Logikaufgabe, die [quelle] wiedergibt
  /// (`null` bei einem Entwurf oder leerem Editor). [profil] ist das
  /// Instanzprofil des Aufrufs.
  Future<void> oeffne({
    Map<String, Object?>? quelle,
    Logikaufgabe? ausgangsstand,
    String? profil,
  }) {
    _bewertung = false;
    _quelle = quelle ?? const {};
    _ausgangsstand = ausgangsstand;
    return _dienst.oeffne(
      seite: seite,
      entwurf: quelle,
      profil: profil,
      // „Fertig“ mit einer Aufgabe, die sich nicht lesen lässt, lehnt der
      // Server ab: Die Seite zeigt der Lehrkraft die Meldung und bleibt offen,
      // statt dass die KI später einen Stand bekommt, mit dem sie nichts tun
      // kann.
      pruefeStand: (stand) {
        if (stand is! Map) return 'Der Entwurf ist kein Objekt.';
        try {
          aufgabeAusStand(stand.cast<String, Object?>(), _quelle);
        } on LogikFormatFehler catch (f) {
          return 'Die Logikaufgabe ist nicht brauchbar: ${f.meldung}';
        }
        return null;
      },
    );
  }

  /// Öffnet den Modus „Bewertung prüfen“ mit der fertigen [aufgabe] (JSON,
  /// geprüft, mit Musterlösung und Anforderungen) und kehrt zurück, sobald der
  /// Browser gestartet ist. Die Seite rechnet die Probelösungen selbst; die
  /// Gegenproben mit `punkte` in [aufgabe] sind die Lösungen mit Urteil von
  /// früher. Ein offener Editor endet dabei ohne Stand. [profil] ist das
  /// Instanzprofil des Aufrufs.
  Future<void> oeffneBewertungPruefen(
    Map<String, Object?> aufgabe, {
    String? profil,
  }) {
    _bewertung = true;
    _quelle = const {};
    _ausgangsstand = null;
    return _dienst.oeffne(
      seite: bewertungSeite,
      entwurf: aufgabe,
      profil: profil,
      pruefeStand: (stand) {
        try {
          BewertungPruefenErgebnis.ausJson(stand);
        } on LogikFormatFehler catch (f) {
          return 'Das Ergebnis ist nicht brauchbar: ${f.meldung}';
        }
        return null;
      },
    );
  }

  /// moocp hat das Instanzprofil [profil] abgemeldet: Ein Editor aus diesem
  /// Profil endet ohne Stand.
  Future<void> profilEndet(String profil) => _dienst.beendeProfil(profil);

  /// moocp endet: Ein offener Editor endet ohne Stand.
  Future<void> appEndet() => _dienst.beendeAlle();

  /// Der Stand des Editors; siehe [LogikEditorLage].
  LogikEditorLage lies() {
    if (_bewertung) return _liesBewertungPruefen();
    switch (_dienst.lies()) {
      case null:
        return const LogikEditorKeiner();
      case EditorOffen(
        :final stand,
        :final nummer,
        :final seiteAktiv,
        :final seiteHatGemeldet,
      ):
        return LogikEditorOffen(
          mischeStand(
            stand is Map ? stand.cast<String, Object?>() : const {},
            _quelle,
          ),
          nummer: nummer,
          seiteAktiv: seiteAktiv,
          seiteHatGemeldet: seiteHatGemeldet,
        );
      case EditorFertig(:final stand):
        final aufgabe = aufgabeAusStand(
          (stand as Map).cast<String, Object?>(),
          _quelle,
        );
        return LogikEditorFertig(
          aufgabe,
          einUndAusgaengeGeaendert: einUndAusgaengeGeaendert(_quelle, aufgabe),
          ausgangsstand: _ausgangsstand,
        );
      case EditorAbbruchSeite():
        return const LogikEditorAbgebrochen();
      case EditorGeschlossen():
        return const LogikEditorGeschlossen();
    }
  }

  LogikEditorLage _liesBewertungPruefen() {
    switch (_dienst.lies()) {
      case null:
        return const LogikEditorKeiner();
      case EditorOffen(
        :final stand,
        :final seiteAktiv,
        :final seiteHatGemeldet,
      ):
        // Die Seite meldet {fortschritt: {gesamt, offen, berechnet}}; bis dahin
        // steht hier die Logikaufgabe, mit der sie geöffnet wurde.
        final fortschritt = stand is Map ? stand['fortschritt'] : null;
        final f = fortschritt is Map ? fortschritt : const <Object?, Object?>{};
        return LogikBewertungPruefenOffen(
          gesamt: f['gesamt'] is int ? f['gesamt'] as int : null,
          offen: f['offen'] is int ? f['offen'] as int : null,
          berechnet: f['berechnet'] == true,
          seiteAktiv: seiteAktiv,
          seiteHatGemeldet: seiteHatGemeldet,
        );
      case EditorFertig(:final stand):
        return LogikBewertungPruefenFertig(
          BewertungPruefenErgebnis.ausJson(stand),
        );
      case EditorAbbruchSeite():
        return const LogikEditorAbgebrochen();
      case EditorGeschlossen():
        return const LogikEditorGeschlossen();
    }
  }

  /// Gibt dem offenen Editor [entwurf] (vollständig, im Aufbau der Eingabe von
  /// [oeffne]) als neuen Stand, wenn er noch auf Standnummer [basisNummer]
  /// beruht.
  Future<EditorAenderung> aendere(
    Map<String, Object?> entwurf, {
    required int basisNummer,
  }) async {
    final ergebnis = await _dienst.aendere(
      entwurf: entwurf,
      basisNummer: basisNummer,
    );
    // Bei Aufgeschoben übernimmt die Seite ihn, sobald die Lehrkraft nicht
    // mehr zieht.
    if (ergebnis is EditorAenderungUebernommen ||
        ergebnis is EditorAenderungAufgeschoben) {
      _quelle = entwurf;
    }
    return ergebnis;
  }
}

/// Schaltverhalten eines Eingangs ohne Angabe, wie in `editor.js`.
const _artVorgabe = 'taster_schliesser';

/// Die Logikaufgabe aus dem Stand des Editors ([stand], die Entwurfsdatei) und
/// der [quelle], auf der er beruht.
///
/// Wirft [LogikFormatFehler], wenn das Ergebnis keine Logikaufgabe ist.
Map<String, Object?> aufgabeAusStand(
  Map<String, Object?> stand,
  Map<String, Object?> quelle,
) {
  final aufgabe = mischeStand(stand, quelle)..remove('entwurf');
  // Fehler früh melden: Eine Aufgabe, die sich nicht lesen lässt, soll nicht
  // erst bei einem späteren Werkzeug auffallen.
  Logikaufgabe.ausJson(JsonObjekt.von(aufgabe, 'Aufgabe'));
  return aufgabe;
}

/// Der Stand des Editors ([stand], die Entwurfsdatei) mit dem, was er nicht
/// kennt, aus der [quelle], auf der er beruht, ohne zu prüfen, ob eine
/// Logikaufgabe daraus wird.
///
/// Der Editor kennt je Ein- oder Ausgang nur Name, Beschreibung und
/// Schaltverhalten und von den Schaltern nur die vier für Lernende. Alles
/// andere, was die Quelle dazu enthielt (etwa `anlaufschutz`), bleibt erhalten.
/// Felder auf oberster Ebene, die er nicht bearbeitet, hält er selbst.
Map<String, Object?> mischeStand(
  Map<String, Object?> stand,
  Map<String, Object?> quelle,
) {
  final aufgabe = {...stand};
  for (final liste in const ['eingaenge', 'ausgaenge']) {
    final alt = {
      for (final e in _objekte(quelle[liste]))
        if (e['id'] is String) e['id'] as String: e,
    };
    aufgabe[liste] = [
      for (final e in _objekte(aufgabe[liste])) {...?alt[e['id']], ...e},
    ];
  }
  final anzeigeAlt = quelle['anzeige'];
  final anzeigeNeu = aufgabe['anzeige'];
  if (anzeigeAlt is Map && anzeigeNeu is Map) {
    aufgabe['anzeige'] = {...anzeigeAlt.cast<String, Object?>(), ...anzeigeNeu};
  }
  return aufgabe;
}

/// Haben sich die Ein- oder Ausgänge von [quelle] zu [aufgabe] geändert
/// (Nummer, Name, Schaltverhalten)? Die [quelle] kann ein Entwurf sein, der
/// noch keine Logikaufgabe ist; das Kriterium ist das der Domäne
/// ([geaenderteEinUndAusgaenge]).
bool einUndAusgaengeGeaendert(
  Map<String, Object?> quelle,
  Map<String, Object?> aufgabe,
) {
  List<Eingang> eingaenge(Map<String, Object?> j) => [
    for (final e in _objekte(j['eingaenge']))
      Eingang(
        id: '${e['id']}',
        name: e['name']?.toString(),
        art: '${e['art'] ?? _artVorgabe}',
      ),
  ];
  List<Ausgang> ausgaenge(Map<String, Object?> j) => [
    for (final e in _objekte(j['ausgaenge']))
      Ausgang(id: '${e['id']}', name: e['name'] as String?),
  ];
  return geaenderteEinUndAusgaenge(
        eingaenge(quelle),
        ausgaenge(quelle),
        eingaenge(aufgabe),
        ausgaenge(aufgabe),
      ) !=
      null;
}

Iterable<Map<String, Object?>> _objekte(Object? liste) => [
  if (liste is List)
    for (final e in liste)
      if (e is Map) e.cast<String, Object?>(),
];
