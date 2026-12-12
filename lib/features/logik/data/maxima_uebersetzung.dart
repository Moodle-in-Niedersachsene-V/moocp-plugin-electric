import 'dart:convert';

import '../domain/ausdruck.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import '../domain/pruefkern.dart';
import '../domain/schaltung.dart';

/// Übersetzt Logikaufgabe und Antwort in Maxima-Daten für `lk_bewerte`
/// (`web/logik/kern/logo-kern.mac`), ohne Maxima zu starten. STACK bekommt
/// dieselben Texte in die Frage geschrieben.
///
/// Was den Ausdruck zerlegt (Parser) und die Schaltung in Zahlen übersetzt,
/// ist Teil des JS-Kerns, den auch der Browser benutzt; dafür fragt die
/// Übersetzung den [Pruefkern], damit es nur einen Parser gibt.
class MaximaUebersetzung {
  final Pruefkern _kern;

  const MaximaUebersetzung(this._kern);

  /// Eingangsarten und ihre Nummer im Maxima-Kern (wie `ARTEN` in
  /// `logo-sim.js`; die Nummern stehen auch in `logo-kern.mac`).
  static const _eingangsarten = {
    'taster_schliesser': 0,
    'taster_oeffner': 1,
    'schalter': 2,
  };

  /// Maxima-Ausdruck für das erste Argument von `lk_bewerte`. Wirft
  /// [LogikFormatFehler] bei unbekannter Art, unbekannter Voraussetzung oder
  /// ungültigem Ausdruck.
  String aufgabeZuMaxima(Logikaufgabe aufgabe) {
    final anforderungen = aufgabe.anforderungen;
    final index = {for (final (k, a) in anforderungen.indexed) a.id: k + 1};
    final arten = [
      for (final e in aufgabe.eingaenge)
        _eingangsarten[e.art] ??
            (throw LogikFormatFehler(
              'Eingang ${e.id}: unbekannte Art ${e.art}',
            )),
    ];
    final liste = [
      for (final a in anforderungen) _anforderung(aufgabe, a, index),
    ];
    return '[[${arten.join(', ')}], ${aufgabe.ausgaenge.length}, [\n'
        '  ${liste.join(',\n  ')}]]';
  }

  String _anforderung(
    Logikaufgabe aufgabe,
    Anforderung a,
    Map<String, int> index,
  ) {
    final typ = switch (a.art) {
      'immer' => 1,
      'erreichbar' => 2,
      _ => throw LogikFormatFehler(
        'Anforderung ${a.id}: unbekannte Art ${a.art}',
      ),
    };
    final voraus = [
      for (final v in a.setztVoraus)
        index[v] ??
            (throw LogikFormatFehler(
              'Anforderung ${a.id}: unbekannte Voraussetzung $v',
            )),
    ];
    final baum = _kern.ausdruck(aufgabe, a.ausdruck);
    final bedingung = ausdruckZuMaxima(baum);
    // Eine Implikation auf oberster Ebene zählt nur, wenn ihre Bedingung in
    // der Schaltung eintreten kann; der Kern braucht sie dazu einzeln.
    final eintritt = switch (baum) {
      Folgt(:final links) when typ == 1 =>
        'lambda([betV, ausV, betN, ausN], '
            'is(${ausdruckZuMaxima(links)}))',
      _ => 'false',
    };
    final betrifft = {
      for (final name in a.betrifft)
        _eingangsnummer(aufgabe, name) ??
            (throw LogikFormatFehler(
              'Anforderung ${a.id}: betrifft nennt „$name“, das ist kein '
              'Eingang der Aufgabe.',
            )),
    }.toList()..sort();
    return '[$typ, lambda([betV, ausV, betN, ausN], is($bedingung)), '
        '${a.punkte}, [${voraus.join(', ')}], [${betrifft.join(', ')}], '
        '$eintritt]';
  }

  /// Nummer (ab 1) des Eingangs mit dieser Id oder diesem Namen, sonst `null`.
  static int? _eingangsnummer(Logikaufgabe aufgabe, String name) {
    for (final (i, e) in aufgabe.eingaenge.indexed) {
      if (e.id == name || e.name == name) return i + 1;
    }
    return null;
  }

  /// Maxima-Bedingung über `betV`, `ausV`, `betN`, `ausN` (Eingänge als
  /// „betätigt“, Ausgänge als Wert; V vor, N nach dem Schritt).
  static String ausdruckZuMaxima(Ausdruck baum) {
    String ref(Groesse g, {required bool nachher}) {
      final liste = g.istEingang
          ? (nachher ? 'betN' : 'betV')
          : (nachher ? 'ausN' : 'ausV');
      return '$liste[${g.index + 1}]';
    }

    return switch (baum) {
      Konstante(:final wert) => wert ? 'true' : 'false',
      Wert(:final groesse) => '(${ref(groesse, nachher: true)} = 1)',
      Vorher(:final groesse) => '(${ref(groesse, nachher: false)} = 1)',
      Steigt(:final groesse) =>
        '(${ref(groesse, nachher: false)} = 0 and '
            '${ref(groesse, nachher: true)} = 1)',
      Faellt(:final groesse) =>
        '(${ref(groesse, nachher: false)} = 1 and '
            '${ref(groesse, nachher: true)} = 0)',
      Nicht(:final x) => '(not ${ausdruckZuMaxima(x)})',
      Und(:final links, :final rechts) =>
        '(${ausdruckZuMaxima(links)} and ${ausdruckZuMaxima(rechts)})',
      Oder(:final links, :final rechts) =>
        '(${ausdruckZuMaxima(links)} or ${ausdruckZuMaxima(rechts)})',
      Folgt(:final links, :final rechts) =>
        '((not ${ausdruckZuMaxima(links)}) or ${ausdruckZuMaxima(rechts)})',
    };
  }

  /// Maxima-Ausdruck `[bl, aus]` für das zweite Argument von `lk_bewerte`
  /// (dasselbe schreibt der Editor), mit [hinweis] als drittem Eintrag: die
  /// vermutete Ein-Schritt-Korrektur. Wirft [LogikFormatFehler] bei ungültiger
  /// Schaltung.
  String antwortZuMaxima(
    Logikaufgabe aufgabe,
    Schaltung schaltung, {
    List<int>? hinweis,
  }) {
    final antwort = _kern.antwortliste(aufgabe, schaltung);
    return jsonEncode([antwort.bloecke, antwort.ausgaenge, ?hinweis]);
  }
}
