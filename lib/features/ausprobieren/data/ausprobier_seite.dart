import '../../../core/web/editor_dienst.dart';
import '../../../core/web/editor_ergebnis.dart';
import '../../../core/web/gemeinsame_quellen.dart';
import '../../logik/data/stack_quellen.dart';
import '../../stromlaufplan/data/plan_quellen.dart';
import 'ausprobier_aufgabe.dart';

/// Wie es um die Seite zum Ausprobieren steht.
sealed class AusprobierLage {
  const AusprobierLage();
}

/// Seit dem Start des Plugins wurde keine Seite geöffnet, oder moocp hat sie
/// beendet.
final class AusprobierKeine extends AusprobierLage {
  const AusprobierKeine({required this.beendet});

  final bool beendet;
}

/// Die Seite ist offen, zeigt aber noch nichts, oder sie lädt noch.
final class AusprobierOhneInhalt extends AusprobierLage {
  const AusprobierOhneInhalt({required this.laedt});

  final bool laedt;
}

/// Was die Seite zeigt, ist zu groß, um es zu melden.
final class AusprobierZuGross extends AusprobierLage {
  const AusprobierZuGross();
}

/// Die Seite zeigt [schaltung], mit [aufgabe] oder als geöffnete Lösung ohne
/// Aufgabe.
final class AusprobierOffen extends AusprobierLage {
  const AusprobierOffen({
    required this.art,
    required this.titel,
    required this.schaltung,
    required this.aufgabe,
    required this.loesungPruefen,
    required this.seiteAktiv,
  });

  final AufgabenArt art;

  /// Der Titel der Aufgabe, zu der die Lösung gehört; leer, wenn unbekannt.
  final String titel;
  final Map<String, Object?> schaltung;
  final AusprobierAufgabe? aufgabe;

  /// Gibt es den Knopf „Lösung prüfen“?
  final bool loesungPruefen;
  final bool seiteAktiv;
}

/// Die Seite `web/ausprobieren/`: Lehrkräfte arbeiten in der Ansicht der
/// Lernenden (ADR 0033). Der Editor läuft darin in einem eigenen Rahmen aus den
/// Dateien, die Frage und Element einbetten ([_dateien]); die Seite selbst geht
/// nie nach Moodle.
final class AusprobierSeite {
  AusprobierSeite(this._dienst);

  final EditorDienst _dienst;

  /// Die Seite unter `web/`.
  static const seite = 'ausprobieren/ausprobieren.html';

  AusprobierAufgabe? _eigene;
  List<AusprobierAufgabe> _beispiele = const [];

  /// Die Beispielaufgaben, die die Seite anbietet.
  List<AusprobierAufgabe> beispiele() => leseBeispiele(_dienst.webOrdner);

  /// Öffnet die Seite mit [aufgabe] (eine eigene oder ein Beispiel; `null`: mit
  /// der Auswahl der Beispiele). Eine offene Seite endet dabei.
  Future<void> oeffne({AusprobierAufgabe? aufgabe, String? profil}) {
    _beispiele = beispiele();
    _eigene = aufgabe?.beispiel == null ? aufgabe : null;
    return _dienst.oeffne(
      seite: seite,
      profil: profil,
      entwurf: {
        'dateien': _dateien,
        'beispiele': [
          for (final b in _beispiele)
            {
              'name': b.beispiel,
              'art': b.art.name,
              'titel': b.titel,
              'text': b.json['aufgabentext'],
            },
        ],
        'beispiel': ?aufgabe?.beispiel,
        'aufgabe': ?_eigene?.json,
      },
    );
  }

  Future<void> profilEndet(String profil) => _dienst.beendeProfil(profil);

  Future<void> appEndet() => _dienst.beendeAlle();

  AusprobierLage lies() {
    final ergebnis = _dienst.lies();
    if (ergebnis is! EditorOffen) {
      return AusprobierKeine(beendet: ergebnis != null);
    }
    final stand = ergebnis.stand;
    if (ergebnis.seiteHatGemeldet &&
        stand is Map &&
        stand['herkunft'] == 'zuGross') {
      return const AusprobierZuGross();
    }
    if (!ergebnis.seiteHatGemeldet ||
        stand is! Map ||
        stand['schaltung'] is! Map) {
      return AusprobierOhneInhalt(laedt: !ergebnis.seiteHatGemeldet);
    }
    return AusprobierOffen(
      art: AufgabenArt.values.byName(stand['art'] as String),
      titel: stand['titel'] as String,
      schaltung: (stand['schaltung'] as Map).cast<String, Object?>(),
      aufgabe: switch (stand['herkunft']) {
        'eigene' => _eigene,
        'beispiel' => _beispiele.singleWhere(
          (b) => b.beispiel == stand['beispiel'],
        ),
        _ => null,
      },
      loesungPruefen: stand['loesungPruefen'] == true,
      seiteAktiv: ergebnis.seiteAktiv,
    );
  }
}

/// Was der Rahmen des Editors lädt, Pfade unter `web/` in Ladereihenfolge, aus
/// denselben Listen wie Frage und Element. Die LOGO! steht für sich: Schon ihr
/// Kern bringt das Bauteil in die Leiste, und in Moodle fehlt es Lernenden in
/// einer Aufgabe ohne LOGO!. Zeitfunktionen zeigen die Editoren nur, wenn die
/// Aufgabe sie freigibt; ihre Dateien dürfen immer dabei sein.
final _dateien = {
  'logik': {
    'skripte': [
      ...gemeinsameKernDateien,
      'logik/kern/logo-sim.js',
      'logik/kern/logo-pruef.js',
      logikHilfeDatei,
      ...gemeinsameEditorDateien,
      ...zeitEditorDateien,
      planLogoZeitDatei,
      ...zeitPruefDateien,
      'logik/kern/logo-zeitpruef.js',
      ...planLogoZeitEditorDateien,
      'logik/editor/editor.js',
    ],
    'stile': [...gemeinsameEditorStile, uhrStil, ...planLogoStile],
  },
  'stromlaufplan': _planDateien(mitLogo: false),
  'stromlaufplanLogo': _planDateien(mitLogo: true),
};

Map<String, List<String>> _planDateien({required bool mitLogo}) => {
  // Eine Menge: Der Kalender steht bei den Kernen und bei den Editoren.
  'skripte': {
    ...gemeinsameKernDateien,
    erkundungDatei,
    kalenderDatei,
    planZeitablaufDatei,
    planBibliothekDatei,
    planSimDatei,
    if (mitLogo) ...planLogoZeitKernDateien,
    planPruefDatei,
    ...planEditorDateien,
    if (mitLogo) ...[...planLogoZeitEditorDateien, ...planLogoEditorDateien],
  }.toList(),
  'stile': [...planEditorStile, if (mitLogo) ...planLogoStile],
};
