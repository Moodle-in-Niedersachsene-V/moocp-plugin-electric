import 'bericht.dart';
import 'logikaufgabe.dart';
import 'pruefkern.dart';
import 'schaltung.dart';

/// Größte Zahl Eingänge, für die die Prüfung in STACK noch schnell genug ist.
const hoechstzahlEingaenge = 8;

/// Bewertet Schaltungen und prüft Aufgaben; die Rechnung selbst macht der
/// [Pruefkern].
class Bewertung {
  final Pruefkern _kern;

  Bewertung(this._kern);

  /// Ein Bericht je Schaltung.
  List<Bericht> bewerte(Logikaufgabe aufgabe, List<Schaltung> schaltungen) =>
      _kern.bewerte(aufgabe, schaltungen);

  /// Statische Prüfung der Aufgabe, dann leere Abgabe (muss 0 Punkte bekommen),
  /// unveränderte Ausgangsstellung (0 Punkte) und Musterlösung (volle Punkte).
  /// Leer = Aufgabe in Ordnung.
  List<String> pruefeAufgabe(Logikaufgabe aufgabe) {
    final meldungen = <String>[];
    final anforderungen = aufgabe.anforderungen;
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
    if (aufgabe.eingaenge.length > hoechstzahlEingaenge) {
      meldungen.add(
        'Mehr als $hoechstzahlEingaenge Eingänge: Die Prüfung wird für STACK zu langsam.',
      );
    }
    if (aufgabe.musterloesung == null) {
      meldungen.add('Keine Musterlösung hinterlegt.');
    }
    // Ausgangsstellung und Anzeige entscheidet die Lehrkraft beim Anlegen; es
    // gibt bewusst keine Vorgabewerte, damit niemand sie stillschweigend festlegt.
    if (aufgabe.ausgangsstellung == null) {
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
      if (wert == null) {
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
      if (!geschuetzt.contains(k) && q.anlaufschutz != false) {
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
    final aufgabeFehler = _kern.aufgabeFehler(aufgabe);
    if (aufgabeFehler != null) meldungen.add(aufgabeFehler);
    if (meldungen.isNotEmpty) return meldungen;

    // Wer nichts tut, bekommt nichts: weder eine leere Fläche noch die
    // unveränderte Ausgangsstellung darf Punkte bringen. Beide Schaltungen sind
    // hier gesetzt, sonst gäbe es oben eine Meldung.
    final ausgangsstellung = aufgabe.ausgangsstellung;
    final musterloesung = aufgabe.musterloesung;
    if (ausgangsstellung == null || musterloesung == null) return meldungen;
    final berichte = bewerte(aufgabe, [
      Schaltung.leer,
      ausgangsstellung,
      musterloesung,
    ]);
    final (leer, start, muster) = (berichte[0], berichte[1], berichte[2]);
    if (leer.punkte > 0) {
      meldungen.add(
        'Leere Abgabe bekommt ${leer.punkte} Punkte (${_ids(leer.ergebnisse.where((r) => r.erreicht > 0))}). '
        'Diesen Anforderungen fehlt „setzt_voraus“.',
      );
    }
    if (start.punkte > 0) {
      meldungen.add(
        'Die unveränderte Ausgangsstellung bekommt ${start.punkte} Punkte (${_ids(start.ergebnisse.where((r) => r.erreicht > 0))}). '
        'Ausgangsstellung kürzen oder Anforderungen anpassen.',
      );
    }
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
        meldungen.add(
          'Die Gegenprobe „${g.name}“ ist ungültig: ${bericht.fehler.join(' ')}',
        );
      } else if (bericht.punkte != soll) {
        meldungen.add(
          'Die Gegenprobe „${g.name}“ bekommt ${_punkte(bericht.punkte)}, '
          'die Lehrkraft hat ${_punkte(soll)} festgelegt.',
        );
      }
    }
    return meldungen;
  }

  static String _punkte(int n) => n == 1 ? '1 Punkt' : '$n Punkte';

  /// Hinweise zur Aufgabe, die keine Fehler sind: Anforderungen ohne
  /// `betrifft` zählen nie über eine vermutete Korrektur (ein einzelner Fehler
  /// in der Schaltung kostet dann alle Punkte, die an ihm hängen).
  List<String> hinweise(Logikaufgabe aufgabe) {
    final ohne = [
      for (final a in aufgabe.anforderungen)
        if (a.betrifft.isEmpty && a.punkte > 0) a.id,
    ];
    if (ohne.isEmpty) return const [];
    return [
      'Anforderungen ohne „betrifft“: ${ohne.join(', ')}. Sie zählen nie über '
          'eine vermutete Korrektur: Ein einzelner Fehler in der Schaltung, '
          'etwa eine fehlende Negation, kostet dann alle Punkte, die an ihm '
          'hängen. „betrifft“ nennt die Eingänge, deren Wirkung die '
          'Anforderung prüft (siehe references/anforderungen.md des Skills).',
    ];
  }

  static String _ids(Iterable<Anforderungsergebnis> ergebnisse) =>
      ergebnisse.map((r) => r.id).join(', ');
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
      '  Vermutlich ein einzelner Fehler: ${korrektur.text} '
      'Deshalb zählen trotzdem (+${korrektur.gewinn} Punkte): '
      '${korrektur.zaehltText.map((t) => '„$t“').join(', ')}.',
    );
  }
  for (final (k, r) in b.ergebnisse.indexed) {
    // Die eingebaute Anforderung „schwingt nicht“ nur zeigen, wenn sie
    // verletzt ist; dann ist keine Bewertung möglich, und die übrigen Zeilen
    // entfallen.
    if (k == 0 && r.erfuellt) continue;
    if (k > 0 && b.schwingt) break;
    final zeichen = !r.erfuellt ? '✗' : (r.nichtAngerechnet ? '○' : '✓');
    final zusatz = r.nichtAngerechnet
        ? ' – nicht angerechnet: ${r.grund}'
        : r.durchKorrektur
        ? ' – zählt trotzdem (vermutete Korrektur)'
        : '';
    zeilen.add('  $zeichen ${r.text ?? ''} (${r.erreicht}/${r.punkte})$zusatz');
    final gegenbeispiel = r.gegenbeispiel;
    if (gegenbeispiel != null) {
      for (final (i, s) in gegenbeispiel.indexed) {
        zeilen.add('        $i. $s');
      }
    }
  }
  return zeilen.join('\n');
}
