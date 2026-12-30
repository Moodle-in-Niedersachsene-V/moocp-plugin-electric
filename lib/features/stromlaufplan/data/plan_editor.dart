import '../../../core/json/json_lesen.dart';
import '../../../core/web/anlaufschutz_erhalten.dart';
import '../../../core/web/editor_dienst.dart';
import '../../../core/web/editor_ergebnis.dart';
import '../domain/stromlaufplanaufgabe.dart';

/// Wie es um den Editor steht, den [PlanEditor.lies] meldet.
sealed class PlanEditorLage {
  const PlanEditorLage();
}

/// Es gibt keinen Editor: Seit dem Start des Plugins wurde keiner geöffnet.
final class PlanEditorKeiner extends PlanEditorLage {
  const PlanEditorKeiner();
}

/// Der Editor ist offen. [entwurf] ist der Stand der Seite als Entwurf (mit
/// `entwurf: true`, Positionen der Bauteile eingeschlossen) im Aufbau der
/// Eingabe von [PlanEditor.oeffne] und [PlanEditor.aendere]; er ist noch keine
/// geprüfte Aufgabe.
final class PlanEditorOffen extends PlanEditorLage {
  const PlanEditorOffen(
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

/// Die Lehrkraft hat „Fertig“ gedrückt: [aufgabe] ist die Aufgabe als
/// JSON-Objekt, Positionen der Bauteile eingeschlossen, und lässt sich lesen.
final class PlanEditorFertig extends PlanEditorLage {
  const PlanEditorFertig(this.aufgabe, {this.ausgangsstand});

  final Map<String, Object?> aufgabe;

  /// Die bestehende Aufgabe, mit der der Editor geöffnet wurde (so, wie sie in
  /// Moodle steht); `null` bei einer neuen. Sie bleibt über
  /// [PlanEditor.aendere] hinweg dieselbe.
  final Stromlaufplanaufgabe? ausgangsstand;
}

/// Die Lehrkraft hat mit „Abbrechen“ beendet; es gibt keinen Stand.
final class PlanEditorAbgebrochen extends PlanEditorLage {
  const PlanEditorAbgebrochen();
}

/// moocp hat den Editor beendet (Instanzprofil abgemeldet, Plugin dort
/// ausgeschaltet oder moocp endet), ohne dass die Lehrkraft „Fertig“ oder
/// „Abbrechen“ gedrückt hat; der Stand der Lehrkraft ist nicht angekommen.
final class PlanEditorGeschlossen extends PlanEditorLage {
  const PlanEditorGeschlossen();
}

/// Der Editor für Stromlaufplanaufgaben im Browser: der Erstellmodus unter
/// `web/stromlaufplan/editor/`. Entwurf und Stand sind JSON-Objekte im Aufbau
/// der Entwurfsdatei des Editors (`entwurf: true`, Titel, Aufgabentext,
/// Betriebsmittel, Vorgabe und Musterlösung mit Positionen).
///
/// Anders als beim Logikeditor hält die Seite alle Felder, die sie nicht
/// bearbeitet (Anforderungen, Gegenproben, unbekannte Felder), und exportiert
/// sie mit; zusammenzuführen gibt es hier nur, was ein Entwurf der KI auslässt
/// ([PlanEditor.aendere]).
final class PlanEditor {
  PlanEditor(this._dienst);

  final EditorDienst _dienst;

  /// Die bestehende Aufgabe, mit der der Editor geöffnet wurde. [aendere] rührt
  /// sie nicht an: Verglichen wird mit dem, was in Moodle steht, nicht mit dem
  /// letzten Entwurf der KI.
  Stromlaufplanaufgabe? _ausgangsstand;

  /// Die Seite unter `web/`.
  static const seite = 'stromlaufplan/editor/erstellen.html';

  /// Öffnet den Editor mit [quelle] (eine Aufgabe oder ein Entwurf der KI;
  /// `null`: leerer Editor) und kehrt zurück, sobald der Browser gestartet ist.
  /// Ein offener Editor endet dabei ohne Stand. [ausgangsstand] ist die
  /// bestehende Aufgabe, die [quelle] wiedergibt (`null` bei einem Entwurf oder
  /// leerem Editor). [profil] ist das Instanzprofil des Aufrufs.
  Future<void> oeffne({
    Map<String, Object?>? quelle,
    Stromlaufplanaufgabe? ausgangsstand,
    String? profil,
  }) {
    _ausgangsstand = ausgangsstand;
    return _dienst.oeffne(
      seite: seite,
      entwurf: quelle,
      profil: profil,
      standIstEntwurf: true,
      // „Fertig“ mit einer Aufgabe, die sich nicht lesen lässt, lehnt der
      // Server ab: Die Seite zeigt der Lehrkraft die Meldung und bleibt
      // offen, statt dass die KI später einen Stand bekommt, mit dem sie
      // nichts tun kann.
      pruefeStand: (stand) {
        if (stand is! Map) return 'Der Entwurf ist kein Objekt.';
        try {
          aufgabeAusStand(stand.cast<String, Object?>());
        } on FormatFehler catch (f) {
          return 'Die Aufgabe ist nicht brauchbar: ${f.meldung}';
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

  /// Der Stand des Editors; siehe [PlanEditorLage].
  PlanEditorLage lies() {
    switch (_dienst.lies()) {
      case null:
        return const PlanEditorKeiner();
      case EditorOffen(
        :final stand,
        :final nummer,
        :final seiteAktiv,
        :final seiteHatGemeldet,
      ):
        // Ein leerer Editor hat noch keinen Stand; was die Seite meldet, aber
        // kein Objekt ist, soll nicht als leerer Stand durchgehen.
        if (stand != null && stand is! Map) {
          throw const FormatFehler(
            'Der Stand, den der Editor meldet, ist kein JSON-Objekt. Öffne mit '
            'elektro_stromlaufplan_editor einen neuen Editor.',
          );
        }
        return PlanEditorOffen(
          stand is Map ? stand.cast<String, Object?>() : const {},
          nummer: nummer,
          seiteAktiv: seiteAktiv,
          seiteHatGemeldet: seiteHatGemeldet,
        );
      case EditorFertig(:final stand):
        return PlanEditorFertig(
          aufgabeAusStand((stand as Map).cast<String, Object?>()),
          ausgangsstand: _ausgangsstand,
        );
      case EditorAbbruchSeite():
        return const PlanEditorAbgebrochen();
      case EditorGeschlossen():
        return const PlanEditorGeschlossen();
    }
  }

  /// Gibt dem offenen Editor [entwurf] (vollständig, im Aufbau der Eingabe von
  /// [oeffne]) als neuen Stand, wenn er noch auf Standnummer [basisNummer]
  /// beruht. Nennt er zu einem Betriebsmittel `anlaufschutz` nicht, bleibt der
  /// des bisherigen Stands ([mitAnlaufschutz]).
  Future<EditorAenderung> aendere(
    Map<String, Object?> entwurf, {
    required int basisNummer,
  }) {
    final bisher = switch (_dienst.lies()) {
      EditorOffen(:final Map<Object?, Object?> stand) =>
        stand.cast<String, Object?>(),
      _ => const <String, Object?>{},
    };
    return _dienst.aendere(
      entwurf: mitAnlaufschutz(
        entwurf,
        bisher,
        liste: 'betriebsmittel',
        kennung: 'kennzeichen',
      ),
      basisNummer: basisNummer,
    );
  }
}

/// Die Aufgabe aus dem Stand des Editors ([stand], die Entwurfsdatei): ohne die
/// Kennung `entwurf`.
///
/// Wirft [FormatFehler], wenn das Ergebnis keine Stromlaufplanaufgabe ist: Ein
/// Fehler soll früh auffallen und nicht erst bei einem späteren Werkzeug.
Map<String, Object?> aufgabeAusStand(Map<String, Object?> stand) {
  final aufgabe = {...stand}..remove('entwurf');
  Stromlaufplanaufgabe.ausJson(JsonObjekt.von(aufgabe, 'Aufgabe'));
  return aufgabe;
}
