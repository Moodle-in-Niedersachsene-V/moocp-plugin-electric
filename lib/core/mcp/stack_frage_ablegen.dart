import 'dart:io';

import 'package:path/path.dart' as p;

import '../stack/stack_xml.dart';
import 'arbeitsordner.dart';
import 'werkzeug.dart';

/// Antwort, wenn die Vorlage keine STACK-Version nennt ([stackVersionAusVorlage]).
const keineStackVersion = Antwort.fehler(
  'Die Vorlage nennt keine STACK-Version: Nimm eine Datei, die '
  'stack_xml gebaut hat.',
);

/// Zu einer neuen Version, die Kennung und Schlüssel behält (ADR 0031).
const alteVersucheBleiben =
    'Alte Versuche: An der Bewertung hat sich nichts geändert. Bewertet die '
    'Lehrkraft den Test in Moodle neu, sollten Versuche mit der bisherigen '
    'Version Punkte und Rückmeldung behalten. Das ist nachgerechnet, in '
    'Moodle selbst aber noch nicht erprobt. Versuche mit noch älteren '
    'Versionen, deren Auswertungen schon die bisherige nicht annimmt, bekämen '
    'dabei weiter 0 Punkte.';

/// Zu einer neuen Version mit neuen Zahlen; [grund] sind ganze Sätze.
String warnungAlteVersuche(String grund) =>
    'Vor dem Einspielen: Alte Versuche bekämen bei dieser Frage 0 Punkte, wenn '
    'die Lehrkraft den Test danach in Moodle neu bewertet, denn die neue '
    'Version nimmt ihre gespeicherten Auswertungen nicht an. Grund: $grund '
    'Gibt es im Test schon Versuche, sag das der Lehrkraft und warte auf ihr '
    'Ja. Die Versuche behalten ihre Punkte, solange niemand neu bewertet: Also '
    'nach dem Einspielen für vorhandene Versuche nicht „Neu bewerten“ drücken '
    'oder vorher am Platz im Test die bisherige Version fest einstellen.';

/// Schreibt [frage] als `<dateiStamm>.xml` in den Ordner des Plugins im
/// [arbeitsordner] und antwortet mit dem Pfad und dem nächsten Schritt. Mit
/// [vorgaenger] ist die Frage dessen nächste Version, und die Antwort sagt, was
/// beim Neubewerten aus alten Versuchen wird: [neueZahlenWeil] ist der Grund,
/// aus dem die Frage neue Zahlen trägt, `null`, wenn sie die bisherigen behält.
/// [vollbild] sagt, dass die Aufgabe `anzeige.vollbild` freigibt, was in einer
/// STACK-Frage nichts bewirkt. Eine Datei gleichen Namens wird ersetzt.
Antwort legeStackFrageAb({
  required StackFrage frage,
  required Arbeitsordner arbeitsordner,
  required String dateiStamm,
  required String version,
  required Vorgaenger? vorgaenger,
  required String? neueZahlenWeil,
  required bool vollbild,
  String? textHinweis,
}) {
  final datei = File(p.join(arbeitsordner.eigener, '$dateiStamm.xml'))
    ..writeAsStringSync(frage.alsXml(version, vorgaenger: vorgaenger));
  final sachnummer = vorgaenger?.idnummer ?? frage.idnummer;
  final weiter = vorgaenger == null
      ? 'Als Nächstes: die Frage mit fragen_importieren (sammlung, '
            'kategorie, datei) anlegen. Danach stack_testen.'
      : 'Sie ist die nächste Version der Frage ${vorgaenger.frageId}. Als '
            'Nächstes: fragen_version_importieren (sammlung, kategorie, '
            'datei). Danach stack_testen.\n'
            '${neueZahlenWeil == null ? alteVersucheBleiben : warnungAlteVersuche(neueZahlenWeil)}';
  final vollbildHinweis = vollbild
      ? '\nHinweis: anzeige.vollbild wirkt nur im Element, nicht in der '
            'STACK-Frage: STACK legt den Rahmen selbst an, und der '
            'Browser lehnt Vollbild darin ab. Die Frage hat keinen '
            'Vollbild-Knopf; Herunterladen (anzeige.export) geht.'
      : '';
  final fehlende = frage.ausgelasseneTests == 0
      ? ''
      : '\nHinweis: ${frage.ausgelasseneTests} Testfall/Testfälle '
            'fehlen, weil ihre Eingabe für die Schaltung länger als '
            '$testEingabeHoechstlaenge Zeichen wäre; Moodle prüft diese '
            'Fälle beim Import nicht.';
  return Antwort.text(
    'Die STACK-Frage „${frage.name}“ (Sachnummer $sachnummer, '
    '${frage.punkte} Punkte, ${frage.tests.length} Testfälle) '
    'liegt im Arbeitsordner von moocp in:\n'
    '${arbeitsordner.fuerAntwort(datei.path)}\n$weiter'
    '$fehlende$vollbildHinweis'
    '${textHinweis == null ? '' : '\n$textHinweis'}',
  );
}
