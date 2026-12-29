import 'dart:io';

import 'package:path/path.dart' as p;

import '../engine/engine_liste.dart';
import '../engine/engine_stand.dart';
import '../moodle/element_datei.dart';
import '../moodle/element_regeln.dart';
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

/// Die Beschreibung des Parameters `mit_abgabe`, gleich für beide
/// Aufgabenarten.
const mitAbgabeBeschreibung =
    'Optional: `true` für die Beschreibung einer Aktivität Aufgabe, in der '
    'Lernende ihren Stand mit „Abgeben“ direkt aus dem Editor abgeben und beim '
    'nächsten Öffnen wiederfinden; danach in moocp abgabebaustein_setzen. Geht '
    'nicht zusammen mit anzeige.export oder anzeige.vollbild. An jeder anderen '
    'Stelle weglassen. Ohne Angabe bleibt es, wie es das bisherige Element '
    'gleichen Namens im Ordner hatte.';

/// Ob das neue Element abgibt: [gewuenscht] (der Parameter), sonst wie das
/// bisherige in `dateien/` von [ordner]. Wer nur die Aufgabe ändert, soll das
/// Abgeben nicht unbemerkt verlieren.
bool waehleAbgabe({
  required bool? gewuenscht,
  required String ordner,
  required String dateiname,
  required String? bisherigerName,
}) {
  if (gewuenscht != null) return gewuenscht;
  final alt = _bisherigesElement(ordner, dateiname, bisherigerName);
  return alt != null && gibtStandAb(alt);
}

/// Der Inhalt des bisherigen Elements in `dateien/` von [ordner], zuerst unter
/// [bisherigerName], dann unter [dateiname]; `null`, wenn es keines gibt.
String? _bisherigesElement(
  String ordner,
  String dateiname,
  String? bisherigerName,
) {
  for (final name in {?bisherigerName, dateiname}) {
    final alt = File(p.join(ordner, 'dateien', name));
    if (alt.existsSync()) return alt.readAsStringSync();
  }
  return null;
}

/// Die Zahlen der Engine für das neue Element, weitergeführt vom bisherigen
/// ([neuerEngineStand]), und ob Abgaben aus dessen Zeit sich damit eventuell
/// nicht mehr öffnen lassen.
({EngineStand stand, bool abgabenGefaehrdet}) waehleEngineStand({
  required String ordner,
  required String dateiname,
  required String? bisherigerName,
  List<EngineEintrag> liste = engineListe,
}) {
  final alt = _bisherigesElement(ordner, dateiname, bisherigerName);
  final vorgaenger = alt == null
      ? null
      : vorgaengerStand(() => EngineStand.ausElement(alt));
  return (
    stand: neuerEngineStand(vorgaenger, liste: liste),
    abgabenGefaehrdet:
        vorgaenger != null &&
        !oeffnetLoesungenAus(vorgaenger.abgabenAb, liste: liste),
  );
}

String _abgabeHinweis({required bool zwischenablage}) => [
  'Dieses Element gibt ab: Es gehört in die Beschreibung einer Aktivität '
      'Aufgabe, dort als einziges, das abgibt. Schreib zuerst die Beschreibung '
      'mit dem Ausschnitt, dann ruf in moocp abgabebaustein_setzen auf (aktion '
      'einfuegen); steht der Abgabebaustein schon in der Beschreibung, lass ihn '
      'unverändert stehen. Ohne ihn zeigt der Editor keinen Knopf „Abgeben“.',
  if (!zwischenablage)
    'anzeige.zwischenablage ist aus: Geht das Abgeben einmal nicht, etwa in '
        'der Moodle-App, kommen Lernende nicht an ihren Stand. Schalte es ein, '
        'wenn die Lehrkraft nichts anderes will.',
  'Haben Lernende schon abgegeben und ändert sich die Aufgabe, lädt ihr '
      'Stand nur, wenn er noch zu ihr passt; sonst sagt der Editor es ihnen. '
      'Sag das der Lehrkraft, bevor du die Aufgabe änderst.',
].join('\n');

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
/// [zwischenablage] sagt, ob die Aufgabe sie Lernenden freigibt.
/// [lesbarHinweis] sagt der Lehrkraft, was Lernende in der Datei lesen können;
/// `null`, wenn es nichts zu sagen gibt. [abgabenGefaehrdet] sagt nach
/// [erzeuge], ob die neue Engine vorhandene Abgaben eventuell nicht mehr öffnet
/// ([waehleEngineStand]).
Future<Antwort> legeElementAb({
  required Arbeitsordner arbeitsordner,
  required String? ordnerArgument,
  required String? sitzungsOrdner,
  required String titel,
  required ElementDatei Function(String ziel) erzeuge,
  required bool zwischenablage,
  String? Function()? textHinweis,
  bool Function()? abgabenGefaehrdet,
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
      if (erzeugt.abgabe) _abgabeHinweis(zwischenablage: zwischenablage),
      if (erzeugt.abgabe && (abgabenGefaehrdet?.call() ?? false))
        'Warne die Lehrkraft, bevor du das Element nach Moodle schreibst: '
            '„$warnungAbgaben“',
      ?textHinweis?.call(),
      ?lesbarHinweis,
    ].join('\n'),
  );
}
