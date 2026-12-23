import 'dart:io';

import 'package:path/path.dart' as p;

import '../moodle/element_datei.dart';
import 'arbeitsordner.dart';
import 'werkzeug.dart';

/// Was die Antwort über den Rahmen mit mehr Rechten sagt: welche Rechte, und
/// dass moocp den Ausschnitt nur mit `code_ausnahme` schreibt.
String codeausnahmeHinweis(ElementDatei element) {
  final rechte = [
    if (element.herunterladen)
      'Herunterladen (sandbox „allow-scripts allow-downloads“: der Editor '
          'bietet „Speichern“ an, Lernende laden ihren Stand als Datei auf '
          'ihren Rechner)',
    if (element.vollbild)
      'Vollbild (Attribut „allowfullscreen“: der Editor bietet den Knopf '
          '„Vollbild“ an)',
  ];
  return 'Achtung, der Rahmen trägt mehr Rechte als '
      'sandbox="allow-scripts": ${rechte.join(' und ')}. moocp schreibt '
      'diesen Ausschnitt nur mit dem Parameter code_ausnahme (eine '
      'Begründung als Text) des schreibenden moocp-Werkzeugs '
      '(aktivitaet_anlegen, aendern …). Die Lehrkraft sieht dann die '
      'rote Codewarnung von moocp und entscheidet; ihre Zustimmung gilt für '
      'diesen einen Schreibvorgang, jede spätere Änderung der Elementdatei '
      'fragt wieder. Fordere code_ausnahme nur an, wenn die Lehrkraft diese '
      'Rechte ausdrücklich will, und nenne sie vorher im Plan. Lehnt sie ab, '
      'erzeuge das Element neu, mit export und vollbild auf false, und ersetze '
      'den Rahmen im Text durch den neuen Ausschnitt; stutze den Rahmen '
      'nicht zurück.';
}

/// Legt das Element im Arbeitsordner ab und antwortet mit den Pfaden, dem
/// Ausschnitt für den Text der Seite und den Hinweisen für die KI.
///
/// Das Ziel ist der Ordner [ordnerArgument] (muss im Arbeitsordner liegen; ein
/// genannter Ordner `dateien` steht für seinen Elternordner),
/// sonst [sitzungsOrdner] (der Ordner, aus dem der Editor geöffnet wurde), sonst
/// der eigene Ordner des Plugins. [erzeuge] baut das Element erst, wenn das Ziel
/// feststeht: Ein falscher Ordner wird vor einem Fehler der Datei gemeldet.
/// [erzeuge] bekommt den Zielordner und darf vor dem Schreiben lesen, was dort
/// liegt; [textHinweis] liefert danach, was zum Text der Seite zu sagen ist.
/// [lesbarHinweis] sagt der Lehrkraft, was Lernende in der Datei lesen können;
/// `null`, wenn es nichts zu sagen gibt.
Future<Antwort> legeElementAb({
  required Arbeitsordner arbeitsordner,
  required String? ordnerArgument,
  required String? sitzungsOrdner,
  required String titel,
  required ElementDatei Function(String ziel) erzeuge,
  String? Function()? textHinweis,
  required String? lesbarHinweis,
}) async {
  final String? ordner;
  final String ziel;
  if (ordnerArgument != null) {
    // `<ordner>/dateien` und `<ordner>` meinen denselben Ordner: Die Dateien
    // kämen sonst nach `dateien/dateien`, wo moocp sie nicht findet.
    final genannt = arbeitsordner.vorhandenerOrdner(ordnerArgument);
    ziel = p.basename(genannt) == 'dateien' ? p.dirname(genannt) : genannt;
    ordner = arbeitsordner.fuerAntwort(ziel);
  } else if (sitzungsOrdner != null) {
    ziel = sitzungsOrdner;
    ordner = arbeitsordner.fuerAntwort(ziel);
  } else {
    ordner = null;
    ziel = arbeitsordner.eigener;
  }
  final erzeugt = erzeuge(ziel);
  final dateien = Directory(p.join(ziel, 'dateien'))
    ..createSync(recursive: true);
  final geschrieben = [
    for (final MapEntry(key: name, value: inhalt) in {
      erzeugt.dateiname: erzeugt.html,
      ...erzeugt.dateien,
    }.entries)
      File(p.join(dateien.path, name))..writeAsStringSync(inhalt),
  ];
  return Antwort.text(
    [
      'Das Element „$titel“ liegt im Arbeitsordner von moocp, '
          'dazu die Bilder der Papierfassung (insgesamt '
          '${geschrieben.length} Dateien):\n'
          '${geschrieben.map((d) => arbeitsordner.fuerAntwort(d.path)).join('\n')}',
      'Ausschnitt für den Text der Seite, Rahmen und Papierfassung (so '
          'übernehmen, nichts ändern; die Papierfassung erscheint nur im '
          'Druck der Seite, den Lernende im Notfall brauchen):',
      erzeugt.ausschnitt,
      'Der Rahmen im Text der Seite gehört zur Datei: Ersetze ihn immer '
          'durch genau diesen Ausschnitt, auch wenn die Datei gleich heißt '
          'und im Text schon ein Rahmen steht. Den Rahmen änderst du nie '
          'von Hand.',
      if (ordner != null)
        'Der Ordner ist „$ordner“; mit aktivitaet_anlegen oder aendern '
            'wandert die Datei mit.'
      else
        'Die Datei liegt im eigenen Ordner des Plugins; gib moocp den Ordner '
            '„${arbeitsordner.fuerAntwort(ziel)}“ als Ordner mit dateien/ an.',
      if (erzeugt.brauchtCodeausnahme) codeausnahmeHinweis(erzeugt),
      ?textHinweis?.call(),
      ?lesbarHinweis,
    ].join('\n'),
  );
}
