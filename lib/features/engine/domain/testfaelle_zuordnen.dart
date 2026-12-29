/// Die Testfälle einer Frage: ihre Namen beim Erzeugen und die Zuordnung der
/// in Moodle gespeicherten zu den Lösungen der Aufgabe.
///
/// Ein gespeicherter Testfall trägt keine Schaltung, nur ihre Kurzform. Er wird
/// deshalb über den Namen in seiner Beschreibung und die Reihenfolge des
/// Erzeugers zugeordnet: Musterlösung, leere Abgabe, Gegenproben, fremde
/// Auswertung.
library;

import 'dart:math';

import '../../../core/stack/stack_xml.dart'
    show GespeicherterTestfall, testfallBeschreibung;

const testfallMusterloesung = 'Musterlösung';
const testfallLeereAbgabe = 'leere Abgabe';
const testfallFremdeAuswertung = 'Auswertung gehört nicht zur Schaltung';

/// Ein Testfall, wie die neue Engine ihn erzeugen würde.
typedef TestfallSoll = ({String name, int punkte});

/// Ab dieser Länge kann Moodle eine Beschreibung gekürzt haben (gemessen:
/// 231 Zeichen); der Abstand darunter deckt ab, dass Moodle Bytes zählen kann.
/// Kürzere Beschreibungen müssen vollständig passen.
const _gekuerztAb = 200;

/// Wie weit `expectedscore` × Höchstpunkte von einer ganzen Zahl abweichen
/// darf: Der Anteil steht auf 4 Stellen gerundet.
const _toleranz = 0.01;

final _vollstaendig = RegExp(
  r'^(.*): \d+ von \d+ Punkten(?: \(Einzelfehler\))?$',
  dotAll: true,
);

/// Warum die [gespeichert]en Testfälle nicht zu [soll] passen, je ein Satz;
/// leer, wenn jeder von einer Lösung mit denselben Punkten erklärt wird.
/// [hoechst] sind die Höchstpunkte der Frage. Fehlende Testfälle stören nicht:
/// Der Erzeuger lässt zu lange weg.
List<String> ordneTestfaelleZu(
  List<TestfallSoll> soll,
  List<GespeicherterTestfall> gespeichert, {
  required int hoechst,
}) {
  final gruende = <String>[];
  final ganze = <({String beschreibung, int punkte})>[];
  for (final t in gespeichert) {
    final produkt = t.anteil == null ? null : t.anteil! * hoechst;
    if (produkt == null || (produkt - produkt.round()).abs() > _toleranz) {
      gruende.add(
        'Der Testfall „${_kurz(t.beschreibung)}“ erwartet keine ganze '
        'Punktzahl. Er wurde in Moodle von Hand geändert.',
      );
    } else {
      ganze.add((beschreibung: t.beschreibung, punkte: produkt.round()));
    }
  }

  bool nennt(({String beschreibung, int punkte}) t, String name) {
    final text = t.beschreibung;
    final voll = _vollstaendig.firstMatch(text);
    if (voll != null && voll[1] == name) return true;
    if (text.length < _gekuerztAb) return false;
    return testfallBeschreibung(
      name,
      t.punkte,
      hoechst,
      einzelfehler: true,
    ).startsWith(text.replaceFirst(RegExp(r'(\.\.\.|…)$'), ''));
  }

  for (final (i, j) in _zuordnung(ganze.length, soll.length, (i, j) {
    if (!nennt(ganze[i], soll[j].name)) return 0;
    // Eine Zuordnung mehr wiegt schwerer als jede Zahl passender Punkte; die
    // Punkte entscheiden unter Testfällen gleichen Namens.
    return ganze.length + (ganze[i].punkte == soll[j].punkte ? 2 : 1);
  }).indexed) {
    final t = ganze[i];
    if (j == null) {
      gruende.add(
        'Den Testfall „${_kurz(t.beschreibung)}“ erklärt keine Lösung der '
        'Aufgabe. Er wurde in Moodle von Hand angelegt oder geändert und ginge '
        'verloren.',
      );
    } else if (soll[j].punkte != t.punkte) {
      gruende.add(
        'Der Testfall „${_kurz(soll[j].name)}“ bekam bisher ${t.punkte} von '
        '$hoechst Punkten, jetzt ${soll[j].punkte}.',
      );
    }
  }
  return gruende;
}

/// Je gespeichertem Testfall der zugeordnete Sollfall oder `null`: die
/// reihenfolgetreue Zuordnung mit der größten Summe der [gewicht]e
/// (0 = passt nicht), bei Gleichstand die früheste.
List<int?> _zuordnung(int n, int m, int Function(int i, int j) gewicht) {
  final g = [
    for (var i = 0; i < n; i++) [for (var j = 0; j < m; j++) gewicht(i, j)],
  ];
  // summe[i][j]: das Beste aus den gespeicherten ab i und den Sollfällen ab j.
  final summe = [for (var i = 0; i <= n; i++) List.filled(m + 1, 0)];
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      summe[i][j] = max(
        max(summe[i + 1][j], summe[i][j + 1]),
        g[i][j] > 0 ? g[i][j] + summe[i + 1][j + 1] : 0,
      );
    }
  }
  final aus = List<int?>.filled(n, null);
  for (var i = 0, j = 0; i < n && j < m;) {
    if (g[i][j] > 0 && summe[i][j] == g[i][j] + summe[i + 1][j + 1]) {
      aus[i++] = j++;
    } else if (summe[i][j] == summe[i][j + 1]) {
      j++;
    } else {
      i++;
    }
  }
  return aus;
}

String _kurz(String text) =>
    text.length > 80 ? '${text.substring(0, 80)}…' : text;
