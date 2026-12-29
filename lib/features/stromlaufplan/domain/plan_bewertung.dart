import 'plan_bericht.dart';
import 'plan_pruefkern.dart';
import 'stromlaufplan.dart';
import 'stromlaufplanaufgabe.dart';

/// Die größte Zahl Zustände, die eine einzelne Suche der Aufgabenprüfung
/// untersucht (je Plan: leer, Vorgabe, Musterlösung, Musterlösung ohne
/// Leitungen, jede Gegenprobe, jede Teillösung). Danach gilt die Aufgabe als zu groß zum Prüfen, statt dass die
/// Prüfung weiterrechnet.
///
/// Gemessen in QuickJS (dem Plugin; im Browser ist es etwa 20-mal schneller) am
/// ungünstigsten Plan aus `messung_suche_test.dart` (fünf Setz- und fünf
/// Rückschalter, dazu Haltekreise): 500 untersuchte Zustände dauern 0,5 bis
/// 1,8 s, 2000 Zustände 2,8 bis 5,6 s, 5000 Zustände 4 bis 12 s; vier
/// Haltekreise haben 625 Zustände und brauchen 0,6 s, fünf haben 3125 und
/// brauchen 4,1 s. Die Beispielaufgaben brauchen höchstens 38 Zustände. 1000
/// lässt also mehr als das 25-fache des größten Beispiels zu und hält eine
/// einzelne Suche im ungünstigsten Fall bei etwa 3 s; da eine Prüfung mehrere
/// Suchen macht, soll es nicht mehr sein.
const hoechstZustaendeDerPruefung = 1000;

/// Eine Teillösung als Tatsache: die Musterlösung ohne das Hauptsymbol eines
/// Betriebsmittels, bewertet wie eine Abgabe. Bekommt sie viele Punkte, obwohl
/// ein zentrales Betriebsmittel fehlt, verlangen dessen Anforderungen vielleicht
/// zu wenig.
class PlanTeilloesung {
  /// Kennzeichen des Betriebsmittels, dessen Hauptsymbol fehlt, etwa `Q1`.
  final String kennzeichen;

  /// In der Sprache der Lehrkraft, etwa „Q1 (Motorschütz): Das Hauptsymbol
  /// fehlt, der Rest der Musterlösung ist gebaut.“
  final String beschreibung;

  /// Die Musterlösung ohne das Hauptsymbol.
  final Stromlaufplan plan;

  final int punkte;
  final int hoechstpunkte;

  /// Die Ids der Anforderungen mit Punkten, die der Plan angerechnet bekommt,
  /// in der Reihenfolge der Aufgabe.
  final List<String> angerechnet;

  const PlanTeilloesung({
    required this.kennzeichen,
    required this.beschreibung,
    required this.plan,
    required this.punkte,
    required this.hoechstpunkte,
    required this.angerechnet,
  });
}

/// Bewertet Pläne und prüft Aufgaben; die Rechnung selbst macht der
/// [StromlaufplanPruefkern].
class PlanBewertung {
  final StromlaufplanPruefkern _kern;

  PlanBewertung(this._kern);

  /// Ein Bericht je Plan, siehe [StromlaufplanPruefkern.bewerte].
  List<PlanBericht> bewerte(
    Stromlaufplanaufgabe aufgabe,
    List<Stromlaufplan> plaene,
  ) => _kern.bewerte(aufgabe, plaene);

  /// Statische Prüfung der Aufgabe samt den Entscheidungen, die beim Erstellen
  /// noch fehlen ([StromlaufplanPruefkern.offeneEntscheidungen]; bewerten lässt
  /// sie sich auch ohne sie), dann leerer Plan (muss 0 Punkte bekommen),
  /// unveränderte Vorgabe (0 Punkte), Musterlösung ohne Leitungen (0 Punkte),
  /// Musterlösung (volle Punkte) und
  /// Gegenproben mit festgelegten Punkten. Leer = Aufgabe in Ordnung. Die
  /// Teillösungen und „keine Anforderung der Kategorie Sicherheit“ sind keine
  /// Meldungen, sondern Tatsachen: [teilloesungen], [tatsachen].
  ///
  /// Jede Suche untersucht höchstens [hoechstZustaendeDerPruefung] Zustände;
  /// eine Aufgabe, die mehr braucht, bekommt einen Satz, der sagt, was zu
  /// verkleinern ist.
  /// Was die Prüfung der Zeiten meldet, ist ein Hinweis und kein Mangel:
  /// [pruefeMitHinweisen].
  List<String> pruefeAufgabe(Stromlaufplanaufgabe aufgabe) =>
      _pruefe(aufgabe, null);

  /// [pruefeAufgabe] und dazu die Hinweise an die Lehrkraft
  /// ([StromlaufplanPruefkern.zeitmutationen]), die weder Frage noch Element
  /// verhindern.
  ({List<String> maengel, List<String> hinweise}) pruefeMitHinweisen(
    Stromlaufplanaufgabe aufgabe,
  ) {
    final hinweise = <String>[];
    return (maengel: _pruefe(aufgabe, hinweise), hinweise: hinweise);
  }

  /// Die Prüfung der Zeiten rechnet nur, wenn jemand die [hinweise] will.
  List<String> _pruefe(Stromlaufplanaufgabe aufgabe, List<String>? hinweise) {
    final meldungen = <String>[];
    if (aufgabe.anforderungen.any((a) => a.id == 'stabil')) {
      meldungen.add(
        'Die Id „stabil“ ist für die eingebaute Anforderung reserviert.',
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
    final vorgabe = aufgabe.ausgangsstellung;
    final muster = aufgabe.musterloesung;
    if (vorgabe == null) {
      meldungen.add(
        'Keine Vorgabe hinterlegt (leer ist { "bauteile": [], "leitungen": [] }).',
      );
    }
    if (muster == null) meldungen.add('Keine Musterlösung hinterlegt.');
    // Doppelte Ids, unbekannte und unzulässige Voraussetzungen, unbekannte
    // Formregeln, zu viele Quellen und Formverstöße der Musterlösung sagt der
    // Kern; er liest die Aufgabe ohnehin, und ohne lesbare Aufgabe lässt sich
    // kein Plan bewerten.
    final fehlerDerAufgabe = _kern.aufgabeFehler(aufgabe);
    meldungen.addAll(fehlerDerAufgabe);
    meldungen.addAll(_kern.offeneEntscheidungen(aufgabe));
    if (fehlerDerAufgabe.isEmpty) {
      final gueltig = <String, Stromlaufplan>{};
      for (final (name, plan) in [
        ('Vorgabe', vorgabe),
        ('Musterlösung', muster),
      ]) {
        if (plan == null) continue;
        final fehler = _kern.schaltungsfehler(aufgabe, plan);
        if (fehler.isNotEmpty) {
          meldungen.add('$name ungültig: ${fehler.join(' ')}');
        } else {
          gueltig[name] = plan;
        }
      }
      // Der Kern liest auch Leitungen, die der Editor nicht verlegen kann; Frage
      // und Element würden dann mit einer Musterlösung entstehen, die im Editor
      // nur den Startfehler zeigt.
      meldungen.addAll(
        editorProbleme(
          vorgabe: gueltig['Vorgabe'],
          muster: gueltig['Musterlösung'],
        ),
      );
      meldungen.addAll(_anlaufregel(aufgabe));
      // Eine gesperrte Vorgabe, die nicht in der Musterlösung steckt, lässt sich
      // in der Frage nie zusammen mit der Musterlösung abgeben: Die volle
      // Punktzahl wäre unerreichbar.
      if (muster != null && aufgabe.vorgabeGesperrt && vorgabe != null) {
        final unterschiede = _kern.vorgabeUnterschiede(aufgabe, muster);
        if (unterschiede != null) {
          meldungen.add(
            'Die Musterlösung enthält die gesperrte Vorgabe nicht unverändert: '
            '$unterschiede. Lernende können beides nicht zugleich erfüllen; '
            'die volle Punktzahl wäre unerreichbar.',
          );
        }
      }
    }
    if (meldungen.isNotEmpty || vorgabe == null || muster == null) {
      return meldungen;
    }

    // Wer nichts tut, bekommt nichts: weder eine leere Fläche noch die
    // unveränderte Vorgabe noch die Musterlösung ohne eine einzige Leitung darf
    // Punkte bringen (Symbole ohne Leitungen tun nichts).
    final berichte = _bewerteBegrenzt(aufgabe, [
      Stromlaufplan.leer,
      vorgabe,
      muster,
      Stromlaufplan(
        bauteile: muster.bauteile,
        leitungen: const [],
        strompfade: muster.strompfade,
        weitere: muster.weitere,
      ),
    ]);
    final (leer, start, bericht, ohneLeitungen) = (
      berichte[0],
      berichte[1],
      berichte[2],
      berichte[3],
    );
    if (bericht == null) {
      // Ist schon die Musterlösung zu groß, sind es die Gegenproben meist auch;
      // ein Satz genügt.
      return [_zuGross('Die Musterlösung')];
    }
    if (leer == null) meldungen.add(_zuGross('Der leere Plan'));
    if (start == null) meldungen.add(_zuGross('Die Vorgabe'));
    if (ohneLeitungen == null) {
      meldungen.add(_zuGross('Die Musterlösung ohne Leitungen'));
    }
    if (leer != null && leer.punkte > 0) {
      meldungen.add(_ohneVoraussetzung('Der leere Plan (kein Bauteil)', leer));
    }
    if (ohneLeitungen != null && ohneLeitungen.punkte > 0) {
      meldungen.add(
        _ohneVoraussetzung('Die Musterlösung ohne Leitungen', ohneLeitungen),
      );
    }
    if (start != null && start.punkte > 0) {
      meldungen.add(
        'Die unveränderte Vorgabe bekommt ${_punkte(start.punkte)} '
        '(${_ids(_mitPunkten(start))}). Vorgabe kürzen oder Anforderungen '
        'anpassen.',
      );
    }
    if (!bericht.gueltig) {
      meldungen.add('Musterlösung ungültig: ${bericht.fehler.join(' ')}');
    } else if (bericht.punkte != bericht.hoechstpunkte) {
      final verletzt = bericht.ergebnisse.where(
        (r) => !r.erfuellt || r.nichtAngerechnet,
      );
      meldungen.add(
        'Musterlösung erreicht nur ${bericht.punkte}/${bericht.hoechstpunkte} '
        '(${_ids(verletzt)}).',
      );
    } else {
      hinweise?.addAll(_kern.zeitmutationen(aufgabe));
    }
    meldungen.addAll(_abweichendeGegenproben(aufgabe));
    return meldungen;
  }

  /// Die Sätze, warum der Editor die [vorgabe] oder die [muster]lösung nicht
  /// laden kann (leer = beide laden, fehlende zählen nicht). Ein Plan, den
  /// schon der Kern nicht lesen kann, bleibt außen vor: das meldet
  /// [pruefeAufgabe] anders.
  List<String> editorProbleme({Stromlaufplan? vorgabe, Stromlaufplan? muster}) {
    final meldungen = <String>[];
    for (final (name, plan) in [
      ('Die Vorgabe', vorgabe),
      ('Die Musterlösung', muster),
    ]) {
      if (plan == null) continue;
      final fehler = _kern.editorLadefehler(plan);
      if (fehler == null) continue;
      meldungen.add(
        '$name lässt sich im Editor nicht laden: $fehler Der Editor zeigt '
        'dann nur einen Startfehler. Findet er für eine Leitung keinen Weg, '
        'zeichne sie in zwei Teilen oder lass sie von einer anderen Leitung '
        'abzweigen (ihre id als Ende).',
      );
    }
    return meldungen;
  }

  /// Anlauf-Regel: Jede Leuchte und jeder Motor braucht eine „immer“-Anforderung
  /// mit steigt(Kennzeichen), also „läuft nur mit Befehl an“. Bewusst
  /// weggelassen wird sie nur auf Entscheidung der Lehrkraft, festgehalten als
  /// anlaufschutz: false.
  List<String> _anlaufregel(Stromlaufplanaufgabe aufgabe) {
    final geschuetzt = <String>{};
    for (final a in aufgabe.anforderungen) {
      final ausdruck = a.ausdruck;
      if (a.art == 'immer' && ausdruck != null) {
        geschuetzt.addAll(_kern.steigende(aufgabe, ausdruck));
      }
    }
    return [
      for (final b in aufgabe.betriebsmittel)
        if (_hatAnlauf(b.art) &&
            b.anlaufschutz != false &&
            !geschuetzt.contains(b.kennzeichen))
          '${b.kennzeichen}: Keine Anforderung „läuft nur mit Befehl an“ '
              '(steigt(${b.kennzeichen}) -> …). Die Lehrkraft fragen; fehlt sie '
              'absichtlich, am Betriebsmittel "anlaufschutz": false eintragen.',
    ];
  }

  // `motorschutzrelais` ist ein Schutzorgan und kein Motor.
  static bool _hatAnlauf(String art) =>
      art == 'leuchte' || art == 'motor3' || art == 'motor6';

  /// Jede Gegenprobe mit festgelegten Punkten, die andere Punkte bekommt.
  List<String> _abweichendeGegenproben(Stromlaufplanaufgabe aufgabe) {
    final mitPunkten = [
      for (final g in aufgabe.gegenproben)
        if (g.punkte != null) g,
    ];
    if (mitPunkten.isEmpty) return const [];
    final berichte = _bewerteBegrenzt(aufgabe, [
      for (final g in mitPunkten) g.schaltung,
    ]);
    final meldungen = <String>[];
    for (final (i, g) in mitPunkten.indexed) {
      final soll = g.punkte;
      final bericht = berichte[i];
      if (soll == null) continue;
      if (bericht == null) {
        meldungen.add(_zuGross('Die Gegenprobe „${g.name}“'));
      } else if (!bericht.gueltig) {
        meldungen.add(
          'Die Gegenprobe „${g.name}“ ist ungültig: ${bericht.fehler.join(' ')}',
        );
      } else if (bericht.punkte != soll) {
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

  /// Was an der Aufgabe auffällt, ohne sie zu sperren: Tatsachen für die
  /// Lehrkraft, keine Meldungen von [pruefeAufgabe].
  List<String> tatsachen(Stromlaufplanaufgabe aufgabe) => [
    ..._quellenTatsache(aufgabe),
    ..._programmTatsachen(aufgabe),
    ..._zuordnungTatsache(aufgabe),
    if (!aufgabe.anforderungen.any((a) => a.kategorie == 'sicherheit'))
      'Keine Anforderung der Kategorie „Sicherheit“: Die Aufgabe prüft nichts '
          'wie „Aus-Taster als Öffner“, „nicht beide Richtungen zugleich“ oder '
          '„Motor nur mit Schütz“. Die Lehrkraft fragen, ob das so gewollt ist.',
  ];

  /// Bewertet die Aufgabe die Zuordnungsliste und erfüllt schon die Vorgabe die
  /// Regel, gibt es dafür Punkte ohne eigene Liste.
  List<String> _zuordnungTatsache(Stromlaufplanaufgabe aufgabe) {
    final vorgabe = aufgabe.ausgangsstellung;
    final bewertet = aufgabe.anforderungen.any(
      (a) => a.art == 'form' && a.regel == 'zuordnung',
    );
    if (!bewertet || vorgabe == null) return const [];
    final ergebnis = _kern.formverstoesse(aufgabe, vorgabe).regeln['zuordnung'];
    if (ergebnis == null ||
        ergebnis.beurteilt == 0 ||
        ergebnis.verstoesse.isNotEmpty) {
      return const [];
    }
    return const [
      'Die Vorgabe erfüllt die Regel Zuordnungsliste schon vollständig.',
    ];
  }

  /// Je LOGO! der Musterlösung, die auch mit leerem Programm die volle
  /// Punktzahl bekommt: Dann bewertet die Aufgabe das Programm nicht.
  List<String> _programmTatsachen(Stromlaufplanaufgabe aufgabe) {
    if (!aufgabe.enthaeltLogo) return const [];
    return [
      for (final (t, bericht) in _bewerteteTeilplaene(aufgabe))
        if (t.ohneInneres &&
            bericht.gueltig &&
            bericht.hoechstpunkte > 0 &&
            bericht.punkte == bericht.hoechstpunkte)
          'Musterlösung mit leerem Programm'
              '${t.kennzeichen.isEmpty ? '' : ' (${t.kennzeichen})'}: Sie '
              'bekommt die volle Punktzahl, die Anforderungen bewerten also '
              'nicht, was das Programm tut. Die Lehrkraft fragen, ob das so '
              'gewollt ist.',
    ];
  }

  /// Die Teilpläne des Kerns mit ihrem Bericht; leer ohne Anforderungen und
  /// solange Aufgabe oder Musterlösung fehlerhaft sind. Ein Plan, dessen Suche
  /// über [hoechstZustaendeDerPruefung] hinausgeht, fehlt.
  List<(PlanOhneHauptsymbol, PlanBericht)> _bewerteteTeilplaene(
    Stromlaufplanaufgabe aufgabe,
  ) {
    final muster = aufgabe.musterloesung;
    if (muster == null || aufgabe.anforderungen.isEmpty) return const [];
    if (_kern.aufgabeFehler(aufgabe).isNotEmpty ||
        _kern.schaltungsfehler(aufgabe, muster).isNotEmpty) {
      return const [];
    }
    final plaene = _kern.teilloesungsplaene(aufgabe);
    final berichte = _bewerteBegrenzt(aufgabe, [
      for (final t in plaene) t.plan,
    ]);
    return [
      for (final (i, t) in plaene.indexed)
        if (berichte[i] case final bericht?) (t, bericht),
    ];
  }

  /// Ab dieser Zahl belegter Quellen sagt [tatsachen] etwas zur Reserve.
  static const _quellenSchwelle = 8;

  List<String> _quellenTatsache(Stromlaufplanaufgabe aufgabe) {
    final zahl = _kern.quellenZahl(aufgabe);
    if (zahl.belegt < _quellenSchwelle) return const [];
    final reserve = zahl.hoechstens - zahl.belegt;
    return [
      'Die Aufgabe belegt ${zahl.belegt} von höchstens ${zahl.hoechstens} '
          'Quellen (Betätigungen, Schutzorgane und Zeitrelais). '
          '${reserve > 0 ? 'Lernende haben eine Reserve von $reserve für weitere Betätigungen in ihrem Plan' : 'Es ist keine Reserve mehr da'}'
          ': Mehr Quellen lassen sich nicht prüfen, ein Plan darüber bekommt '
          '0 Punkte. Verzichte auf Betätigungen, die die Aufgabe nicht braucht.',
    ];
  }

  /// Die Teillösungen: die Musterlösung ohne das Hauptsymbol je eines Schützes,
  /// Zeitrelais, einer Leuchte oder eines Motors der Aufgabe, als Abgabe bewertet. Tatsachen,
  /// keine Meldungen. Leer ohne Anforderungen und solange Aufgabe oder
  /// Musterlösung fehlerhaft sind; das meldet [pruefeAufgabe]. Eine Teillösung,
  /// die über [hoechstZustaendeDerPruefung] hinausgeht, fehlt in der Liste; die
  /// Musterlösung ist dann ohnehin zu groß, und das meldet [pruefeAufgabe].
  List<PlanTeilloesung> teilloesungen(Stromlaufplanaufgabe aufgabe) {
    final texte = {
      for (final b in aufgabe.betriebsmittel) b.kennzeichen: b.text,
    };
    return [
      for (final (t, bericht) in _bewerteteTeilplaene(aufgabe))
        // Ein leeres Programm ist kein fehlendes Hauptsymbol ([tatsachen]).
        if (!t.ohneInneres)
          PlanTeilloesung(
            kennzeichen: t.kennzeichen,
            beschreibung: _beschreibung(t.kennzeichen, texte[t.kennzeichen]),
            plan: t.plan,
            punkte: bericht.gueltig ? bericht.punkte : 0,
            hoechstpunkte: bericht.hoechstpunkte,
            angerechnet: bericht.gueltig
                ? [
                    for (final r in bericht.ergebnisse)
                      if (r.erreicht > 0) r.id,
                  ]
                : const [],
          ),
    ];
  }

  static String _beschreibung(String kennzeichen, String? text) {
    final name = (text == null || text.isEmpty)
        ? kennzeichen
        : '$kennzeichen ($text)';
    return '$name: Das Hauptsymbol fehlt, der Rest der Musterlösung ist gebaut.';
  }

  List<PlanBericht?> _bewerteBegrenzt(
    Stromlaufplanaufgabe aufgabe,
    List<Stromlaufplan> plaene,
  ) => _kern.bewerteBegrenzt(
    aufgabe,
    plaene,
    hoechstZustaende: hoechstZustaendeDerPruefung,
  );

  static String _zuGross(String wer) =>
      '$wer ist zu groß zum Prüfen: Die Suche braucht mehr als '
      '$hoechstZustaendeDerPruefung Zustände. Die Aufgabe verkleinern: weniger '
      'Betätigungen und Schutzorgane (Taster, Schalter, Sensoren, Schutzorgane, '
      'Zeitrelais), weniger Haltekreise (Schütze mit Selbsthaltung) oder '
      'weniger Schütze und Relais, die im selben Schritt um die Wette schalten; '
      'jedes davon vervielfacht die Zahl der Zustände.';

  static String _ohneVoraussetzung(String wer, PlanBericht bericht) =>
      '$wer bekommt ${_punkte(bericht.punkte)} '
      '(${_ids(_mitPunkten(bericht))}). Diesen Anforderungen fehlt eine '
      'Voraussetzung, etwa „läuft überhaupt einmal“ (setzt_voraus auf eine '
      'Hilfsanforderung ohne Punkte).';

  static String _punkte(int n) => n == 1 ? '1 Punkt' : '$n Punkte';

  static Iterable<PlanErgebnis> _mitPunkten(PlanBericht b) =>
      b.ergebnisse.where((r) => r.erreicht > 0);

  static String _ids(Iterable<PlanErgebnis> ergebnisse) =>
      ergebnisse.map((r) => r.id).join(', ');
}

/// Lesbarer Bericht für Lehrkräfte, Kommandozeile und KI.
String berichtText(PlanBericht b) {
  if (!b.gueltig) {
    return ['Plan ungültig:', for (final f in b.fehler) '  $f'].join('\n');
  }
  final zeilen = [
    '${b.punkte} von ${b.hoechstpunkte} Punkten   '
        '[${b.zustaende} ${b.zustaende == 1 ? 'Zustand' : 'Zustände'}]',
  ];
  for (final (k, r) in b.ergebnisse.indexed) {
    // Die eingebaute Anforderung „stabil“ nur zeigen, wenn sie verletzt ist;
    // dann ist keine Bewertung möglich, und die übrigen Zeilen entfallen.
    if (k == 0 && r.erfuellt) continue;
    if (k > 0 && b.schwingt) break;
    final zeichen = !r.erfuellt ? '✗' : (r.nichtAngerechnet ? '○' : '✓');
    final zusatz = r.nichtAngerechnet
        ? ' – nicht angerechnet: ${r.grund}'
        : (!r.erfuellt && r.art == 'erreichbar' && r.grund != null)
        ? ' – ${r.grund}'
        : '';
    zeilen.add('  $zeichen ${r.name} (${r.erreicht}/${r.punkte})$zusatz');
    final schwingend = r.schwingend;
    if (schwingend != null && schwingend.isNotEmpty) {
      zeilen.add('        schwingt: ${schwingend.join(', ')}');
    }
    final fehlt = r.fehlt;
    if (fehlt != null && fehlt.isNotEmpty) {
      zeilen.add('        fehlt im Plan: ${fehlt.join(', ')}');
    }
    for (final v in r.verstoesse ?? const <PlanVerstoss>[]) {
      zeilen.add('        - ${v.text}');
    }
    final gegenbeispiel = r.gegenbeispiel;
    if (gegenbeispiel != null) {
      for (final (i, s) in gegenbeispiel.indexed) {
        zeilen.add('        $i. $s');
      }
    }
  }
  // Eine Zeile, die ein fehlendes Betriebsmittel nennt, sagt „fehlt im Plan“
  // schon selbst; der Hinweis darauf wäre nur eine Wiederholung.
  final inZeilen = {for (final r in b.ergebnisse) ...?r.fehlt};
  for (final h in b.hinweise) {
    if (inZeilen.any((name) => h == '$name fehlt im Plan.')) continue;
    zeilen.add('  Hinweis: $h');
  }
  return zeilen.join('\n');
}

/// Die Teillösungen in Worten für die KI (leer, wenn es keine gibt): je
/// Teillösung Beschreibung, Punkte, Höchstpunkte und die angerechneten
/// Anforderungen.
String planTeilloesungenText(List<PlanTeilloesung> teilloesungen) {
  if (teilloesungen.isEmpty) return '';
  return [
    'Teillösungen (Tatsachen, keine Meldungen: die Musterlösung ohne das '
        'Hauptsymbol eines Betriebsmittels, bewertet wie eine Abgabe):',
    for (final t in teilloesungen)
      '- ${t.beschreibung} ${t.punkte} von ${t.hoechstpunkte} Punkten '
          '(${t.angerechnet.isEmpty ? 'keine Anforderung angerechnet' : 'angerechnet: ${t.angerechnet.join(', ')}'}).',
    'Bekommt eine Teillösung viele Punkte, obwohl ihr ein zentrales '
        'Betriebsmittel fehlt, verlangen die Anforderungen dieses '
        'Betriebsmittels vielleicht zu wenig (setzt_voraus): Frage die '
        'Lehrkraft, ob das so gewollt ist, und prüfe sonst die Anforderungen.',
  ].join('\n');
}
