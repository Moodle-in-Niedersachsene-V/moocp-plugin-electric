import 'bericht.dart';
import 'logikaufgabe.dart';
import 'pruefkern.dart';
import 'schaltung.dart';
import 'teilloesung.dart';
import 'zeitablauf.dart';

/// Größte Zahl Eingänge, für die die Prüfung in STACK noch schnell genug ist.
const hoechstzahlEingaenge = 8;

/// Bewertet Schaltungen und prüft Aufgaben; die Rechnung selbst macht der
/// [Pruefkern].
class Bewertung {
  final Pruefkern _kern;

  Bewertung(this._kern);

  /// Ein Bericht je Schaltung. Mit [abgabe] sind fremde Ein- und Ausgänge
  /// erlaubt, siehe [Pruefkern.bewerte].
  List<Bericht> bewerte(
    Logikaufgabe aufgabe,
    List<Schaltung> schaltungen, {
    bool abgabe = false,
  }) => _kern.bewerte(aufgabe, schaltungen, abgabe: abgabe);

  /// Statische Prüfung der Aufgabe, dann leere Schaltung (muss 0 Punkte
  /// bekommen), unveränderte Ausgangsstellung (0 Punkte), Musterlösung (volle
  /// Punkte) und Gegenproben mit festgelegten Punkten. Leer = Aufgabe in
  /// Ordnung. Die Teillösungen der Schema-Prüfung sind keine Meldungen, sondern
  /// Tatsachen: [teilloesungen]. Was die Prüfung der Zeiten meldet, ist ein
  /// Hinweis und kein Mangel: [pruefeMitHinweisen].
  List<String> pruefeAufgabe(Logikaufgabe aufgabe) => _pruefe(aufgabe, null);

  /// Die Prüfung, bevor aus [aufgabe] ein Element entsteht. Mit Musterlösung
  /// und Anforderungen ist es [pruefeAufgabe]. Fehlt eines davon
  /// ([Logikaufgabe.bewertbar]), bleibt alles, was sich ohne das Fehlende
  /// prüfen lässt; dass es fehlt, was nur daraus folgt und eine nicht
  /// getroffene Entscheidung zu Ausgangsstellung oder Anzeige sind dann keine
  /// Mängel.
  List<String> pruefeElement(Logikaufgabe aufgabe) =>
      _pruefe(aufgabe, null, unvollstaendigErlaubt: !aufgabe.bewertbar);

  /// [pruefeAufgabe] und dazu die Hinweise an die Lehrkraft
  /// ([Pruefkern.zeitMeldungen]), die weder Frage noch Element verhindern.
  ({List<String> maengel, List<String> hinweise}) pruefeMitHinweisen(
    Logikaufgabe aufgabe,
  ) {
    final hinweise = <String>[];
    return (maengel: _pruefe(aufgabe, hinweise), hinweise: hinweise);
  }

  /// Die Prüfung der Zeiten rechnet nur, wenn jemand die [hinweise] will.
  /// Mit [unvollstaendigErlaubt] gilt die Regel von [pruefeElement].
  List<String> _pruefe(
    Logikaufgabe aufgabe,
    List<String>? hinweise, {
    bool unvollstaendigErlaubt = false,
  }) {
    final meldungen = <String>[];
    final anforderungen = aufgabe.anforderungen;
    // Ohne Anforderungen bewertet das Element nichts: Was nur die Bewertung
    // betrifft, entfällt.
    final ohneBewertung = unvollstaendigErlaubt && anforderungen.isEmpty;
    final ids = <String>{};
    for (final a in anforderungen) {
      if (a.id == 'stabil') {
        meldungen.add(
          'Die Id „stabil“ ist für die eingebaute Anforderung reserviert.',
        );
      }
      if (ids.contains(a.id)) meldungen.add('Anforderung ${a.id} doppelt.');
      ids.add(a.id);
    }
    for (final a in anforderungen) {
      for (final v in a.setztVoraus) {
        if (!ids.contains(v)) {
          meldungen.add('${a.id} setzt unbekanntes $v voraus.');
        }
      }
    }
    // Kreise in setzt_voraus sind erlaubt: Angerechnet wird über die Hülle der
    // Voraussetzungen.
    if (!ohneBewertung && aufgabe.eingaenge.length > hoechstzahlEingaenge) {
      meldungen.add(
        'Mehr als $hoechstzahlEingaenge Eingänge: Die Prüfung wird für STACK zu langsam.',
      );
    }
    if (!unvollstaendigErlaubt && aufgabe.musterloesung == null) {
      meldungen.add('Keine Musterlösung hinterlegt.');
    }
    // Ausgangsstellung und Anzeige entscheidet die Lehrkraft beim Anlegen; es
    // gibt bewusst keine Vorgabewerte, damit niemand sie stillschweigend festlegt.
    if (!unvollstaendigErlaubt && aufgabe.ausgangsstellung == null) {
      meldungen.add(
        'Keine Ausgangsstellung hinterlegt (leer ist { "bloecke": [] }).',
      );
    }
    final anzeige = aufgabe.anzeige;
    for (final (name, wert) in [
      ('feedback', anzeige.feedback),
      ('musterloesung', anzeige.musterloesung),
      ('export', anzeige.export),
    ]) {
      if (!unvollstaendigErlaubt && wert == null) {
        meldungen.add(
          'anzeige.$name fehlt (true oder false – entscheidet die Lehrkraft).',
        );
      }
    }
    // Anlauf-Regel: Jeder Ausgang braucht eine „immer“-Anforderung mit
    // steigt(Ausgang), also „läuft nur mit Befehl an“. Erst sie findet gesetzt
    // gebliebene Flipflops, die nach Abschaltung, Verriegelung oder Not-Aus
    // einen Antrieb wieder anlaufen lassen. Bewusst weggelassen wird sie nur auf
    // Entscheidung der Lehrkraft, festgehalten als anlaufschutz: false.
    final geschuetzt = <int>{};
    for (final a in anforderungen) {
      if (a.art == 'immer') {
        geschuetzt.addAll(_kern.steigendeAusgaenge(aufgabe, a.ausdruck));
      }
    }
    for (final (k, q) in aufgabe.ausgaenge.indexed) {
      if (!ohneBewertung &&
          !geschuetzt.contains(k) &&
          q.anlaufschutz != false) {
        meldungen.add(
          'Ausgang ${q.anzeigename}: Keine Anforderung „läuft nur mit Befehl an“ '
          '(steigt(${q.anzeigename}) -> …). Die Lehrkraft fragen; fehlt sie '
          'absichtlich, am Ausgang "anlaufschutz": false eintragen.',
        );
      }
    }
    for (final (name, schaltung) in [
      ('Ausgangsstellung', aufgabe.ausgangsstellung),
      ('Musterlösung', aufgabe.musterloesung),
    ]) {
      if (schaltung == null) continue;
      final fehler = _kern.uebersetzungsfehler(aufgabe, schaltung);
      if (fehler.isNotEmpty) {
        meldungen.add('$name ungültig: ${fehler.join(' ')}');
      }
    }
    if (!aufgabe.zeitbausteine &&
        anforderungen.any((a) => a.art == artZeitablauf)) {
      meldungen.add(
        'Eine Anforderung der Art „zeitablauf“ braucht an der Aufgabe '
        '"zeitbausteine": true.',
      );
    }
    final aufgabeFehler = _kern.aufgabeFehler(aufgabe);
    if (aufgabeFehler != null) meldungen.add(aufgabeFehler);
    if (ohneBewertung) {
      for (final g in aufgabe.gegenproben) {
        final fehler = _kern.uebersetzungsfehler(aufgabe, g.schaltung);
        if (fehler.isNotEmpty) meldungen.add(_ungueltig(g, fehler));
      }
    }
    if (ohneBewertung || meldungen.isNotEmpty) return meldungen;

    // Wer nichts tut, bekommt nichts: weder eine leere Fläche noch die
    // unveränderte Ausgangsstellung darf Punkte bringen.
    final musterloesung = aufgabe.musterloesung;
    final berichte = bewerte(aufgabe, [
      Schaltung.leer,
      // Fehlt sie, beginnt der Editor leer.
      aufgabe.ausgangsstellung ?? Schaltung.leer,
      ?musterloesung,
    ]);
    final (leer, start) = (berichte[0], berichte[1]);
    if (leer.punkte > 0) {
      meldungen.add(
        'Die leere Schaltung (kein Baustein, alle Ausgänge offen) bekommt '
        '${_punkte(leer.punkte)} (${_ids(leer.ergebnisse.where((r) => r.erreicht > 0))}). '
        'Diesen Anforderungen fehlt eine Voraussetzung, etwa „läuft überhaupt '
        'einmal“ (setzt_voraus auf eine Hilfsanforderung ohne Punkte).',
      );
    }
    if (aufgabe.ausgangsstellung != null && start.punkte > 0) {
      meldungen.add(
        'Die unveränderte Ausgangsstellung bekommt ${start.punkte} Punkte (${_ids(start.ergebnisse.where((r) => r.erreicht > 0))}). '
        'Ausgangsstellung kürzen oder Anforderungen anpassen.',
      );
    }
    if (musterloesung != null) {
      final muster = berichte[2];
      if (!muster.gueltig) {
        meldungen.add('Musterlösung ungültig: ${muster.fehler.join(' ')}');
      } else if (muster.punkte != muster.hoechstpunkte) {
        final verletzt = muster.ergebnisse.where(
          (r) => !r.erfuellt || r.nichtAngerechnet,
        );
        meldungen.add(
          'Musterlösung erreicht nur ${muster.punkte}/${muster.hoechstpunkte} (${_ids(verletzt)}).',
        );
      }
      if (muster.gueltig && muster.punkte == muster.hoechstpunkte) {
        hinweise?.addAll(_kern.zeitMeldungen(aufgabe));
      }
    }
    meldungen.addAll(_abweichendeGegenproben(aufgabe));
    return meldungen;
  }

  /// Jede Gegenprobe mit festgelegten Punkten, die andere Punkte bekommt.
  List<String> _abweichendeGegenproben(Logikaufgabe aufgabe) {
    final mitPunkten = [
      for (final g in aufgabe.gegenproben)
        if (g.punkte != null) g,
    ];
    if (mitPunkten.isEmpty) return const [];
    final berichte = bewerte(aufgabe, [
      for (final g in mitPunkten) g.schaltung,
    ]);
    final meldungen = <String>[];
    for (final (i, g) in mitPunkten.indexed) {
      final soll = g.punkte;
      final bericht = berichte[i];
      if (soll == null) continue;
      if (!bericht.gueltig) {
        meldungen.add(_ungueltig(g, bericht.fehler));
      } else if (bericht.punkte != soll) {
        // Gegenproben mit Punkten stehen in bestehenden Aufgaben; ändert sich
        // das Schema, darf die Meldung das Ändern nicht ohne Ausweg sperren.
        meldungen.add(
          'Die Gegenprobe „${g.name}“ bekommt ${_punkte(bericht.punkte)}, '
          'die Lehrkraft hat ${_punkte(soll)} festgelegt. Frag die Lehrkraft: '
          'Passen die neuen Punkte, setze punkte der Gegenprobe auf '
          '${bericht.punkte} oder entferne die Gegenprobe; sonst passe die '
          'Anforderungen an.',
        );
      }
    }
    return meldungen;
  }

  /// Die Teillösungen der Schema-Prüfung (siehe [Pruefkern.teilloesungen]):
  /// Tatsachen, keine Meldungen. Leer ohne Anforderungen und solange
  /// Musterlösung oder Anforderungen fehlerhaft sind; das meldet
  /// [pruefeAufgabe].
  List<Teilloesung> teilloesungen(Logikaufgabe aufgabe) {
    final muster = aufgabe.musterloesung;
    if (muster == null || aufgabe.anforderungen.isEmpty) return const [];
    if (_kern.uebersetzungsfehler(aufgabe, muster).isNotEmpty ||
        _kern.aufgabeFehler(aufgabe) != null) {
      return const [];
    }
    return _kern.teilloesungen(aufgabe);
  }

  static String _ungueltig(Gegenprobe g, List<String> fehler) =>
      'Die Gegenprobe „${g.name}“ ist ungültig: ${fehler.join(' ')}';

  static String _punkte(int n) => n == 1 ? '1 Punkt' : '$n Punkte';

  static String _ids(Iterable<Anforderungsergebnis> ergebnisse) =>
      ergebnisse.map((r) => r.id).join(', ');
}

/// Die Hinweise der Aufgabenprüfung in Worten für die KI, eigene Überschrift
/// und je Hinweis eine Zeile (leer, wenn es keine gibt).
List<String> hinweisZeilen(List<String> hinweise) => [
  if (hinweise.isNotEmpty) ...[
    'Hinweise (keine Mängel, sie verhindern weder Frage noch Element):',
    for (final h in hinweise) '- $h',
  ],
];

/// Die Teillösungen in Worten für die KI (leer, wenn es keine gibt): je
/// Teillösung Beschreibung, Punkte, Höchstpunkte und die angerechneten
/// Anforderungen.
String teilloesungenText(List<Teilloesung> teilloesungen) {
  if (teilloesungen.isEmpty) return '';
  return [
    'Teillösungen (Tatsachen, keine Meldungen: die Musterlösung ohne einen '
        'Ausgang, bewertet wie eine Abgabe):',
    for (final t in teilloesungen)
      '- ${t.beschreibung}: ${t.punkte} von ${t.hoechstpunkte} Punkten '
          '(${t.angerechnet.isEmpty ? 'keine Anforderung angerechnet' : 'angerechnet: ${t.angerechnet.join(', ')}'}).',
    'Bekommt eine Teillösung Punkte für Anforderungen des fehlenden Ausgangs, '
        'fehlt diesen eine Voraussetzung (setzt_voraus): Behebe das Schema und '
        'prüfe erneut.',
  ].join('\n');
}

/// Lesbarer Bericht für Kommandozeile und KI. [kern] nennt in der Kopfzeile
/// den Prüfkern („JS“ oder „Maxima“).
String berichtText(Bericht b, {String kern = 'JS'}) {
  if (!b.gueltig) {
    return ['Schaltung ungültig:', for (final f in b.fehler) '  $f'].join('\n');
  }
  final zeilen = [
    '${b.punkte} von ${b.hoechstpunkte} Punkten   [${b.zustaende} Zustände, ${b.ms} ms in $kern]',
  ];
  final korrektur = b.korrektur;
  if (korrektur != null) {
    zeilen.add(
      '  Einzelfehler: ${korrektur.text} '
      'Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl.',
    );
  }
  for (final (k, r) in b.ergebnisse.indexed) {
    // Die eingebaute Anforderung „schwingt nicht“ nur zeigen, wenn sie
    // verletzt ist; dann ist keine Bewertung möglich, und die übrigen Zeilen
    // entfallen.
    if (k == 0 && r.erfuellt) continue;
    if (k > 0 && b.schwingt) break;
    final zeichen = !r.erfuellt ? '✗' : (r.nichtAngerechnet ? '○' : '✓');
    final zusatz = r.nichtAngerechnet ? ' – nicht angerechnet: ${r.grund}' : '';
    zeilen.add('  $zeichen ${r.name} (${r.erreicht}/${r.punkte})$zusatz');
    final gegenbeispiel = r.gegenbeispiel;
    if (gegenbeispiel != null) {
      for (final (i, s) in gegenbeispiel.indexed) {
        zeilen.add('        $i. $s');
      }
    }
  }
  return zeilen.join('\n');
}
