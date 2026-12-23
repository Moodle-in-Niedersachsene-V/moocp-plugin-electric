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

/// Schreibt [frage] als `<dateiStamm>.xml` in den Ordner des Plugins im
/// [arbeitsordner] und antwortet mit dem Pfad und dem nächsten Schritt. Mit
/// [vorgaenger] ist die Frage dessen nächste Version. [vollbild] sagt, dass die
/// Aufgabe `anzeige.vollbild` freigibt, was in einer STACK-Frage nichts bewirkt.
/// Eine Datei gleichen Namens wird ersetzt.
Antwort legeStackFrageAb({
  required StackFrage frage,
  required Arbeitsordner arbeitsordner,
  required String dateiStamm,
  required String version,
  required Vorgaenger? vorgaenger,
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
            'datei). Danach stack_testen.';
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
