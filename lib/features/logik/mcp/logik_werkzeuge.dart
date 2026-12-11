import 'dart:convert';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show JsonSchema;
import 'package:path/path.dart' as p;

import '../../../core/mcp/arbeitsordner.dart';
import '../../../core/mcp/werkzeug.dart';
import '../../../core/web/browser_oeffner.dart';
import '../../../core/web/editor_dienst.dart';
import '../data/element_datei.dart';
import '../data/js_pruefkern.dart';
import '../data/logik_editor.dart';
import '../data/stack_frage.dart';
import '../data/web_ordner.dart';
import '../domain/bewertung.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import '../domain/pruefkern.dart';
import '../domain/schaltung.dart';

/// Das Format der Logikaufgabe, wie jedes Werkzeug es in `aufgabe` erwartet und
/// zurückgibt.
const _aufgabeBeschreibung =
    'Die Logikaufgabe als JSON-Objekt, genau so, wie ein Werkzeug dieses '
    'Plugins sie zurückgegeben hat (nichts weglassen, auch Positionen x und y '
    'der Bausteine nicht). Aufbau: titel, aufgabentext, eingaenge[{id, name, '
    'art, text}], ausgaenge[{id, name, text, anlaufschutz?}], '
    'anforderungen[{id, art, ausdruck, punkte, setzt_voraus?, text?}], '
    'anzeige{feedback, musterloesung, export, zwischenablage}, '
    'ausgangsstellung{bloecke}, musterloesung{bloecke}, gegenproben[{name, '
    'schaltung}].';

/// Die Werkzeuge der Logikaufgaben (`elektro_logik_…`). Die Logikaufgabe geht
/// als JSON-Objekt in `aufgabe` hinein und als JSON-Text heraus, weil die KI in
/// manchen Umgebungen (Claude Desktop) keine Dateien bearbeiten oder kopieren
/// kann. Dateien gibt es nur, wo moocp sie braucht oder liefert: STACK-XML,
/// Element-HTML und das, was moocp gelesen hat.
final class LogikWerkzeuge {
  /// [webOrdner] (`web/`) und [browser] ersetzt ein Test; ohne Angabe sucht das
  /// Plugin `web/` neben dem Programm und öffnet den Standardbrowser.
  LogikWerkzeuge({this._webOrdner, this._browser});

  final Directory? _webOrdner;
  final BrowserOeffner? _browser;

  Future<Directory> _web() async => _webOrdner ?? await findeWebOrdner();

  // Ein Dienst für alle Aufrufe: Es ist höchstens ein Editor offen.
  late final Future<EditorDienst> _editorDienst = _web().then(
    (web) => EditorDienst(webOrdner: web, browser: _browser),
  );

  List<Werkzeug> get alle => [editor, pruefen, bewerten, frage, element, lesen];

  Werkzeug get editor => Werkzeug(
    name: 'elektro_logik_editor',
    titel: 'Logikaufgabe im Editor bauen',
    beschreibung:
        'Öffnet den Editor für Logikaufgaben im Browser der Lehrkraft und wartet, '
        'bis sie „Fertig“ drückt oder abbricht. Die Lehrkraft baut darin '
        'Ausgangsstellung und Musterlösung und legt die Ein- und Ausgänge fest. '
        'Nimm dieses Werkzeug, um eine Logikaufgabe neu anzulegen (leer oder mit '
        'einem Entwurf, den du nach dem Gespräch mit der Lehrkraft schreibst) '
        'und um eine bestehende zu ändern (vorher mit elektro_logik_lesen aus '
        'der Frage oder dem Element gewonnen). Antwort: die Logikaufgabe als '
        'JSON-Text. Anforderungen, Gegenproben, Anlaufschutz und alle anderen '
        'Felder, die der Editor nicht bearbeitet, bleiben aus deiner Eingabe '
        'erhalten; haben sich Ein- oder Ausgänge geändert, steht in der Antwort, '
        'dass die Anforderungen neu durchzusehen sind. Danach: Anforderungen '
        'mit der Lehrkraft klären, mit elektro_logik_pruefen prüfen, dann '
        'elektro_logik_frage oder elektro_logik_element. Höchstens ein Editor '
        'ist offen; ein neuer Aufruf beendet den offenen. Gib entweder aufgabe '
        'oder entwurf an, oder nichts für einen leeren Editor.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Eine bestehende Logikaufgabe zum Ändern. $_aufgabeBeschreibung',
          additionalProperties: true,
        ),
        'entwurf': JsonSchema.object(
          description:
              'Ein Entwurf von dir für eine neue Aufgabe, im Aufbau der '
              'Logikaufgabe, meist nur mit titel, aufgabentext, eingaenge, '
              'ausgaenge und den Schaltungen. Die Lehrkraft ergänzt ihn im '
              'Editor.',
          additionalProperties: true,
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = _objektOderNull(aufruf.argumente['aufgabe']);
      final entwurf = _objektOderNull(aufruf.argumente['entwurf']);
      if (aufgabe != null && entwurf != null) {
        return const Antwort.fehler(
          'Gib entweder „aufgabe“ oder „entwurf“ an, nicht beide.',
        );
      }
      final quelle = aufgabe ?? entwurf;
      final LogikEditorAntwort antwort;
      try {
        antwort = await LogikEditor(await _editorDienst)
            .bearbeite(quelle: quelle, abbruchDurchKi: aufruf.abbruch);
      } on BrowserFehler catch (f) {
        return Antwort.fehler(
          'Der Editor ließ sich nicht öffnen: ${f.meldung} Die Lehrkraft '
          'braucht einen Standardbrowser auf diesem Rechner.',
        );
      }
      switch (antwort) {
        case LogikEditorOhneStand(:final grund):
          return Antwort.text(
            '$grund Es gibt keinen neuen Stand; die Logikaufgabe ist '
            'unverändert.',
          );
        case LogikEditorFertig(:final aufgabe, :final einUndAusgaengeGeaendert):
          final hinweise = <String>[
            if (einUndAusgaengeGeaendert &&
                (aufgabe['anforderungen'] as List? ?? const []).isNotEmpty)
              'Ein- oder Ausgänge haben sich gegenüber der Eingabe geändert '
                  '(Nummer, Name oder Schaltverhalten): Die Anforderungen '
                  'sprechen sie mit ihren Namen an, sieh sie neu durch und '
                  'lege sie der Lehrkraft vor.',
            if ((aufgabe['anforderungen'] as List? ?? const []).isEmpty)
              'Die Logikaufgabe hat noch keine Anforderungen: Leite sie mit '
                  'Punkten ab und lege sie der Lehrkraft in Worten vor.',
          ];
          return Antwort.text(
            [
              'Die Lehrkraft hat den Editor mit „Fertig“ geschlossen.',
              ...hinweise,
              'Logikaufgabe (JSON):',
              jsonEncode(aufgabe),
            ].join('\n'),
          );
      }
    }),
  );

  Werkzeug get pruefen => Werkzeug(
    name: 'elektro_logik_pruefen',
    titel: 'Logikaufgabe prüfen',
    beschreibung:
        'Prüft eine Logikaufgabe vor dem Einspielen: Anforderungen verständlich '
        'und ohne Doppelungen, Anzeige-Schalter entschieden, Anlauf-Regel je '
        'Ausgang, Schaltungen übersetzbar; eine leere Abgabe und die '
        'unveränderte Ausgangsstellung bekommen 0 Punkte, die Musterlösung die '
        'volle Punktzahl. Ruf es nach elektro_logik_editor und vor '
        'elektro_logik_frage oder elektro_logik_element auf. Antwort: „in '
        'Ordnung“ oder die Meldungen in Worten; behebe sie, frage bei '
        'fachlichen Entscheidungen die Lehrkraft und prüfe erneut. Ändert '
        'nichts.',
    wirkung: Wirkung.lesend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description: _aufgabeBeschreibung,
          additionalProperties: true,
        ),
      },
      required: ['aufgabe'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = _aufgabe(aufruf);
      final meldungen = await _mitKern(
        (kern) => Bewertung(kern).pruefeAufgabe(aufgabe),
      );
      if (meldungen.isEmpty) {
        final hoechst = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
        return Antwort.text(
          'Die Logikaufgabe „${aufgabe.titel ?? ''}“ ist in Ordnung '
          '($hoechst Punkte). Als Nächstes: elektro_logik_frage für einen Test '
          'oder elektro_logik_element für eine Seite.',
        );
      }
      return Antwort.text(
        [
          'Die Prüfung meldet ${meldungen.length} '
              '${meldungen.length == 1 ? 'Punkt' : 'Punkte'}:',
          for (final m in meldungen) '- $m',
          'Behebe sie (bei fachlichen Fragen die Lehrkraft fragen) und prüfe '
              'erneut.',
        ].join('\n'),
      );
    }),
  );

  Werkzeug get bewerten => Werkzeug(
    name: 'elektro_logik_bewerten',
    titel: 'Schaltung bewerten',
    beschreibung:
        'Bewertet eine Schaltung gegen die Anforderungen einer Logikaufgabe, '
        'etwa eine Lösung zum Erproben oder einen gesammelten Schülerfehler. '
        'Antwort: Punkte und je Anforderung erfüllt oder nicht, bei einer '
        'verletzten mit kürzestem Gegenbeispiel (Eingänge, Ablauf in Worten). '
        'Eine Schaltung, die nicht zur Aufgabe passt, wird mit dem Grund '
        'gemeldet. Ändert nichts und liest nichts aus Moodle.',
    wirkung: Wirkung.lesend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description: _aufgabeBeschreibung,
          additionalProperties: true,
        ),
        'schaltung': JsonSchema.object(
          description:
              'Die Schaltung: {bloecke: [{id, typ, eingang?, ein, neg_ein?, '
              'neg_aus?}]}; typ ist AND, NAND, OR, NOR, XOR, NOT, RS, Q oder I.',
          additionalProperties: true,
        ),
      },
      required: ['aufgabe', 'schaltung'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = _aufgabe(aufruf);
      final schaltung = Schaltung.ausJson(
        JsonObjekt.von(aufruf.argumente['schaltung'], 'schaltung'),
      );
      final bericht = await _mitKern(
        (kern) => Bewertung(kern).bewerte(aufgabe, [schaltung]).single,
      );
      return Antwort.text(berichtText(bericht));
    }),
  );

  Werkzeug get frage => Werkzeug(
    name: 'elektro_logik_frage',
    titel: 'STACK-Frage erzeugen',
    beschreibung:
        'Erzeugt aus einer Logikaufgabe eine STACK-Frage als Moodle-XML-Datei im '
        'Arbeitsordner von moocp (mit Editor, Rückmeldebaum und Testfällen: '
        'Musterlösung, leere Abgabe, jede Gegenprobe). Die Logikaufgabe steckt '
        'danach vollständig in der Frage und lässt sich mit elektro_logik_lesen '
        'zurückgewinnen. Vorher elektro_logik_pruefen. Vorlage: für eine neue '
        'Frage eine mit dem moocp-Werkzeug stack_xml gebaute Datei derselben '
        'Instanz (nur für die STACK-Version; Frage mit einem Testfall genügt); '
        'für eine neue Version einer bestehenden Frage die XML, die '
        'frage_lesen oder fragen_lesen von ihr gelesen hat – dann behält die '
        'Frage Sachnummer und Bezug, auch bei geändertem Titel. Antwort: Pfad '
        'der Datei und der nächste Schritt (fragen_importieren bzw. '
        'fragen_version_importieren), danach stack_testen.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description: _aufgabeBeschreibung,
          additionalProperties: true,
        ),
        'vorlage': JsonSchema.string(
          description:
              'Pfad im Arbeitsordner: neue Frage – XML von stack_xml; neue '
              'Version – die von moocp gelesene XML der bestehenden Frage.',
        ),
        'aufgabentext': JsonSchema.string(
          description:
              'Optional: Aufgabentext als HTML über dem Editor; ohne Angabe '
              'der aufgabentext der Logikaufgabe als ein Absatz.',
        ),
      },
      required: ['aufgabe', 'vorlage'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = _aufgabe(aufruf);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final vorlage = File(
        arbeitsordner.vorhandeneDatei(_text(aufruf, 'vorlage')),
      ).readAsStringSync();
      final version = stackVersionAusVorlage(vorlage);
      if (version == null) {
        return const Antwort.fehler(
          'Die Vorlage nennt keine STACK-Version: Nimm eine Datei, die '
          'stack_xml gebaut hat.',
        );
      }
      final vorgaenger = vorgaengerAusStackXml(vorlage);
      final quellen = await StackQuellen.ausWebOrdner(await _web());
      final text = aufruf.argumente['aufgabentext'];
      final stackFrage = await _mitKern(
        (kern) => StackFrageErzeuger(
          kern,
          quellen,
        ).erzeuge(aufgabe, aufgabentextHtml: text is String ? text : null),
      );
      final datei = File(
        p.join(
          arbeitsordner.eigener,
          '${dateinamenStammZu(aufgabe.titel)}.xml',
        ),
      )..writeAsStringSync(stackFrage.alsXml(version, vorgaenger: vorgaenger));
      final sachnummer = vorgaenger?.idnummer ?? stackFrage.idnummer;
      final weiter = vorgaenger == null
          ? 'Als Nächstes: die Frage mit fragen_importieren (sammlung, '
                'kategorie, datei) anlegen. Danach stack_testen.'
          : 'Sie ist die nächste Version der Frage ${vorgaenger.frageId}. Als '
                'Nächstes: fragen_version_importieren (sammlung, kategorie, '
                'datei). Danach stack_testen.';
      return Antwort.text(
        'Die STACK-Frage „${stackFrage.name}“ (Sachnummer $sachnummer, '
        '${stackFrage.punkte} Punkte, ${stackFrage.tests.length} Testfälle) '
        'liegt in:\n${datei.path}\n$weiter',
      );
    }),
  );

  Werkzeug get element => Werkzeug(
    name: 'elektro_logik_element',
    titel: 'Element für eine Seite erzeugen',
    beschreibung:
        'Erzeugt aus einer Logikaufgabe ein Element (eine HTML-Datei mit dem '
        'Editor für Lernende) und gibt den <iframe>-Ausschnitt zurück, der es '
        'in den Text einer Textseite, eines Textfelds oder einer Aufgabe '
        'bindet. Die Datei kommt nach dateien/ des Ordners „ordner“, den moocp '
        'beim Lesen angelegt hat oder den du für aktivitaet_anlegen oder '
        'aendern vorbereitet hast (er muss im Arbeitsordner liegen); ohne '
        '„ordner“ in den eigenen Ordner des Plugins. Vorher '
        'elektro_logik_pruefen. Ein Element ist für Lernende lesbar, auch '
        'Musterlösung und Anforderungen: Sag das der Lehrkraft; für eine '
        'Bewertung nimm eine STACK-Frage (elektro_logik_frage). Antwort: Pfad '
        'der Datei und der Ausschnitt; danach moocp (aktivitaet_anlegen oder '
        'aendern) mit dem Ausschnitt im Text. Eine Datei gleichen Namens wird '
        'ersetzt.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description: _aufgabeBeschreibung,
          additionalProperties: true,
        ),
        'ordner': JsonSchema.string(
          description:
              'Optional: Ordner im Arbeitsordner, in dessen dateien/ die '
              'Datei kommt.',
        ),
      },
      required: ['aufgabe'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = _aufgabe(aufruf);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final ordner = aufruf.argumente['ordner'];
      final ziel = ordner is String && ordner.isNotEmpty
          ? arbeitsordner.vorhandenerOrdner(ordner)
          : arbeitsordner.eigener;
      final quellen = await StackQuellen.ausWebOrdner(await _web());
      final erzeugt = ElementErzeuger(quellen).erzeuge(aufgabe);
      final dateien = Directory(p.join(ziel, 'dateien'))
        ..createSync(recursive: true);
      final datei = File(p.join(dateien.path, erzeugt.dateiname))
        ..writeAsStringSync(erzeugt.html);
      return Antwort.text(
        [
          'Das Element „${aufgabe.titel}“ liegt in:\n${datei.path}',
          'Ausschnitt für den Text der Seite (so übernehmen, nichts ändern):',
          erzeugt.rahmen,
          if (ordner is String && ordner.isNotEmpty)
            'Der Ordner ist „$ordner“; mit aktivitaet_anlegen oder aendern '
                'wandert die Datei mit.'
          else
            'Die Datei liegt im eigenen Ordner des Plugins; gib diesen Ordner '
                'moocp als Ordner mit dateien/ an.',
          if (aufgabe.musterloesung != null || aufgabe.anforderungen.isNotEmpty)
            'Für die Lehrkraft: Lernende können die Datei lesen, auch '
                'Musterlösung und Anforderungen.',
        ].join('\n'),
      );
    }),
  );

  Werkzeug get lesen => Werkzeug(
    name: 'elektro_logik_lesen',
    titel: 'Logikaufgabe aus Frage oder Element lesen',
    beschreibung:
        'Gewinnt die vollständige Logikaufgabe aus einer Datei zurück, die moocp '
        'gelesen hat: die XML einer STACK-Frage (frage.xml von frage_lesen, '
        'kategorie-<id>.xml von fragen_lesen) oder die HTML-Datei eines '
        'Elements aus dateien/ (etwa von aktivitaet_lesen). Nimm es, um eine '
        'Logikaufgabe zu ändern oder zu bewerten, die in Moodle steht; danach '
        'elektro_logik_editor mit der Antwort als aufgabe. Antwort: die '
        'Logikaufgabe als JSON-Text. Nur Dateien im Arbeitsordner von moocp. '
        'Ändert nichts.',
    wirkung: Wirkung.lesend,
    eingabe: JsonSchema.object(
      properties: {
        'datei': JsonSchema.string(
          description:
              'Pfad der Datei im Arbeitsordner (.xml: STACK-Frage, .html: '
              'Element).',
        ),
      },
      required: ['datei'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final pfad = arbeitsordner.vorhandeneDatei(_text(aufruf, 'datei'));
      final endung = p.extension(pfad).toLowerCase();
      final inhalt = File(pfad).readAsStringSync();
      final (art, aufgabe) = switch (endung) {
        '.xml' => ('STACK-Frage', aufgabeAusStackXml(inhalt)),
        '.html' || '.htm' => ('Element', aufgabeAusElement(inhalt)),
        _ => throw LogikFormatFehler(
          '„${p.basename(pfad)}“ ist weder eine XML-Datei (STACK-Frage) noch '
          'eine HTML-Datei (Element).',
        ),
      };
      return Antwort.text(
        'Die Logikaufgabe „${aufgabe.titel ?? ''}“ ist aus dem Einsatzort '
        '$art gelesen.\n'
        'Logikaufgabe (JSON):\n${jsonEncode(aufgabe.alsJson())}',
      );
    }),
  );

  /// Die Logikaufgabe aus dem Parameter `aufgabe`; wirft [LogikFormatFehler].
  Logikaufgabe _aufgabe(Werkzeugaufruf aufruf) => Logikaufgabe.ausJson(
    JsonObjekt.von(aufruf.argumente['aufgabe'], 'aufgabe'),
  );

  String _text(Werkzeugaufruf aufruf, String name) {
    final wert = aufruf.argumente[name];
    if (wert is String && wert.isNotEmpty) return wert;
    throw LogikFormatFehler('$name fehlt.');
  }

  /// Lädt den Prüfkern für einen Aufruf und gibt ihn danach frei.
  Future<T> _mitKern<T>(T Function(Pruefkern kern) arbeit) async {
    final kern = await JsPruefkern.laden(webOrdner: await _web());
    try {
      return arbeit(kern);
    } finally {
      kern.freigeben();
    }
  }
}

Map<String, Object?>? _objektOderNull(Object? wert) =>
    wert is Map ? wert.cast<String, Object?>() : null;

/// Führt [arbeit] aus und macht die Fehler, die die KI beheben kann, zu einer
/// Antwort mit Meldung; jeder andere Fehler geht an den Server (feste Meldung).
Future<Antwort> _melde(Future<Antwort> Function() arbeit) async {
  try {
    return await arbeit();
  } on LogikFormatFehler catch (f) {
    return Antwort.fehler('Die Logikaufgabe ist nicht brauchbar: ${f.meldung}');
  } on PfadFehler catch (f) {
    return Antwort.fehler(f.meldung);
  } on StackFrageFehler catch (f) {
    return Antwort.fehler(
      'Die STACK-Frage lässt sich nicht erzeugen: ${f.meldung}',
    );
  } on ElementFehler catch (f) {
    return Antwort.fehler(
      'Das Element lässt sich nicht erzeugen: ${f.meldung}',
    );
  } on PruefkernFehler catch (f) {
    return Antwort.fehler('Der Prüfkern ist gescheitert: ${f.meldung}');
  } on FileSystemException catch (f) {
    return Antwort.fehler(
      'Eine Datei ließ sich nicht lesen oder schreiben: ${f.message}',
    );
  }
}
