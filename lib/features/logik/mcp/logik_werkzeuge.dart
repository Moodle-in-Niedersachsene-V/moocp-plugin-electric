import 'dart:convert';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show JsonSchema;
import 'package:path/path.dart' as p;

import '../../../core/mcp/arbeitsordner.dart';
import '../../../core/mcp/werkzeug.dart';
import '../../../core/web/browser_oeffner.dart';
import '../../../core/web/editor_dienst.dart';
import '../../../core/web/editor_ergebnis.dart';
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
    'anforderungen[{id, art, ausdruck, punkte, setzt_voraus?, betrifft?, '
    'text?}], '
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

  late final Future<LogikEditor> _logikEditor = _editorDienst.then(
    LogikEditor.new,
  );

  List<Werkzeug> get alle => [
    editor,
    editorLesen,
    editorAendern,
    pruefen,
    bewerten,
    frage,
    element,
    lesen,
  ];

  Werkzeug get editor => Werkzeug(
    name: 'elektro_logik_editor',
    titel: 'Editor für Logikaufgaben öffnen',
    beschreibung:
        'Öffnet den Editor für Logikaufgaben im Browser der Lehrkraft und kehrt '
        'sofort zurück; der Editor bleibt offen. Die Lehrkraft baut darin '
        'Ausgangsstellung und Musterlösung und legt die Ein- und Ausgänge fest. '
        'Nimm dieses Werkzeug, um eine Logikaufgabe neu anzulegen (leer oder '
        'mit einem Entwurf, den du nach dem Gespräch mit der Lehrkraft '
        'schreibst) und um eine bestehende zu ändern (vorher mit '
        'elektro_logik_lesen aus der Frage oder dem Element gewonnen). Ablauf: '
        '1. Öffne den Editor und sprich mit der Lehrkraft weiter, sie baut '
        'inzwischen. 2. Mit elektro_logik_editor_lesen siehst du, was sie '
        'gebaut hat; mit elektro_logik_editor_aendern baust du auf ihren '
        'Wunsch selbst etwas ein, sie sieht es sofort und kann es mit Strg+Z '
        'zurücknehmen. 3. Sagt die Lehrkraft, sie sei fertig, lies mit '
        'elektro_logik_editor_lesen; hat sie „Fertig – an die KI geben“ noch '
        'nicht gedrückt, bitte sie darum, erst dann gibt das Lesen die fertige '
        'Logikaufgabe. Danach: Anforderungen mit der Lehrkraft klären, mit '
        'elektro_logik_pruefen prüfen, dann elektro_logik_frage oder '
        'elektro_logik_element. Höchstens ein Editor ist offen; ein neuer '
        'Aufruf beendet den offenen ohne Stand. Anforderungen, Gegenproben, '
        'Anlaufschutz und alle anderen Felder, die der Editor nicht '
        'bearbeitet, bleiben aus deiner Eingabe erhalten. Gib entweder aufgabe '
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
      try {
        await (await _logikEditor).oeffne(quelle: aufgabe ?? entwurf);
      } on BrowserFehler catch (f) {
        return Antwort.fehler(
          'Der Editor ließ sich nicht öffnen: ${f.meldung} Die Lehrkraft '
          'braucht einen Standardbrowser auf diesem Rechner.',
        );
      }
      return const Antwort.text(
        'Der Editor ist im Browser der Lehrkraft geöffnet (Standnummer 0) und '
        'bleibt offen. Sprich mit der Lehrkraft weiter. Was sie gebaut hat, '
        'zeigt elektro_logik_editor_lesen; selbst ändern kannst du mit '
        'elektro_logik_editor_aendern. Sagt die Lehrkraft, sie sei fertig, '
        'lies mit elektro_logik_editor_lesen; ohne „Fertig – an die KI geben“ '
        'gibt es noch keine fertige Logikaufgabe.',
      );
    }),
  );

  Werkzeug get editorLesen => Werkzeug(
    name: 'elektro_logik_editor_lesen',
    titel: 'Stand des offenen Editors lesen',
    beschreibung:
        'Liest den Editor, den elektro_logik_editor geöffnet hat. Ist er noch '
        'offen: der Stand jetzt (auch alles, was die Lehrkraft inzwischen '
        'geändert hat) als Entwurf in JSON, dazu die Standnummer, die '
        'elektro_logik_editor_aendern verlangt. Hat die Lehrkraft „Fertig – an '
        'die KI geben“ gedrückt: die fertige Logikaufgabe als JSON-Text; '
        'Anforderungen, Gegenproben, Anlaufschutz und alle anderen Felder, die '
        'der Editor nicht bearbeitet, bleiben aus deiner Eingabe erhalten, und '
        'haben sich Ein- oder Ausgänge geändert, steht in der Antwort, dass die '
        'Anforderungen neu durchzusehen sind. Hat sie abgebrochen: das steht in '
        'der Antwort. Ruf es auf, wenn du wissen willst, was die Lehrkraft '
        'gebaut hat, vor jeder Änderung mit elektro_logik_editor_aendern und '
        'immer, wenn die Lehrkraft sagt, sie sei fertig. Ist „Fertig“ noch '
        'nicht gedrückt, bitte die Lehrkraft darum. Die fertige Logikaufgabe '
        'bleibt lesbar, bis du einen neuen Editor öffnest. Ändert nichts.',
    wirkung: Wirkung.lesend,
    aufruf: (aufruf) => _melde(() async {
      switch ((await _logikEditor).lies()) {
        case LogikEditorKeiner():
          return _keinEditor;
        case LogikEditorAbgebrochen():
          return const Antwort.text(
            'Die Lehrkraft hat den Editor mit „Abbrechen“ beendet. Es gibt '
            'keinen neuen Stand; die Logikaufgabe ist unverändert.',
          );
        case LogikEditorOffen(
          :final entwurf,
          :final nummer,
          :final seiteAktiv,
          :final seiteHatGemeldet,
        ):
          return Antwort.text(
            [
              'Der Editor ist noch offen: Die Lehrkraft hat „Fertig – an die '
                  'KI geben“ nicht gedrückt. Das hier ist der Stand jetzt, '
                  'keine fertige Logikaufgabe. Sagt die Lehrkraft, sie sei '
                  'fertig, bitte sie, „Fertig – an die KI geben“ zu drücken '
                  '(Menü „Datei“ oder Strg+S), und lies dann noch einmal.',
              if (!seiteHatGemeldet)
                'Die Seite hat sich noch nicht gemeldet (sie lädt noch); der '
                    'Stand ist der Entwurf, mit dem der Editor geöffnet wurde.'
              else if (!seiteAktiv)
                'Die Seite hat sich seit einiger Zeit nicht gemeldet: Das '
                    'Fenster ist wohl geschlossen oder ruht. Der Stand ist der '
                    'letzte, den sie gemeldet hat. Frag die Lehrkraft; zur Not '
                    'öffne mit elektro_logik_editor einen neuen Editor mit '
                    'diesem Entwurf.',
              'Standnummer: $nummer (für elektro_logik_editor_aendern)',
              'Entwurf (JSON):',
              jsonEncode(entwurf),
            ].join('\n'),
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

  Werkzeug get editorAendern => Werkzeug(
    name: 'elektro_logik_editor_aendern',
    titel: 'Offenen Editor ändern',
    beschreibung:
        'Ändert den Stand des offenen Editors, während die Lehrkraft ihn '
        'sieht: Du gibst einen vollständigen neuen Entwurf (im Aufbau der '
        'Eingabe von elektro_logik_editor, also auch alles, was bleiben soll; '
        'am besten der Entwurf aus elektro_logik_editor_lesen, den du '
        'änderst) und die Standnummer, auf der er beruht. Die Lehrkraft sieht '
        'die Änderung nach etwa einer Sekunde, neue und geänderte Bausteine '
        'sind kurz hervorgehoben, und mit Strg+Z nimmt sie alles zurück. '
        'Bausteine ohne Position (x, y) legt der Editor an eine freie Stelle. '
        'Hat die Lehrkraft seit dieser Standnummer selbst etwas geändert, wird '
        'die Änderung abgewiesen und nichts überschrieben: Lies dann mit '
        'elektro_logik_editor_lesen neu und ändere noch einmal. Ist kein '
        'Editor offen oder „Fertig“ oder „Abbrechen“ schon gedrückt, sagt die '
        'Antwort, was zu tun ist. Ändere nur, wenn die Lehrkraft es wünscht; '
        'sie baut im Editor selbst weiter. Das Ergebnis kommt erst, wenn der '
        'Editor die Änderung übernommen hat (höchstens ein paar Sekunden).',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'entwurf': JsonSchema.object(
          description:
              'Der vollständige neue Entwurf im Aufbau der Eingabe von '
              'elektro_logik_editor (aufgabe oder entwurf), Positionen der '
              'Bausteine eingeschlossen, soweit sie bleiben sollen.',
          additionalProperties: true,
        ),
        'standnummer': JsonSchema.integer(
          description:
              'Die Standnummer aus elektro_logik_editor_lesen (oder aus der '
              'letzten Änderung), auf der der Entwurf beruht.',
        ),
      },
      required: ['entwurf', 'standnummer'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final entwurf = _objektOderNull(aufruf.argumente['entwurf']);
      if (entwurf == null) {
        return const Antwort.fehler('„entwurf“ fehlt oder ist kein Objekt.');
      }
      final nummer = aufruf.argumente['standnummer'];
      if (nummer is! num || nummer != nummer.toInt()) {
        return const Antwort.fehler(
          '„standnummer“ fehlt: Sie steht in der Antwort von '
          'elektro_logik_editor_lesen.',
        );
      }
      final ergebnis = await (await _logikEditor).aendere(
        entwurf,
        basisNummer: nummer.toInt(),
      );
      return switch (ergebnis) {
        EditorAenderungUebernommen(:final nummer) => Antwort.text(
          'Die Änderung ist im Editor. Die Lehrkraft sieht sie hervorgehoben '
          'und kann sie mit Strg+Z zurücknehmen. Neue Standnummer: $nummer.',
        ),
        EditorAenderungAufgeschoben() => const Antwort.text(
          'Die Lehrkraft zieht gerade etwas im Editor. Die Änderung wird '
          'übernommen, sobald sie loslässt. Lies in ein paar Sekunden mit '
          'elektro_logik_editor_lesen nach, bevor du weiter änderst.',
        ),
        EditorAenderungVeraltet(:final aktuelleNummer) => Antwort.fehler(
          'Abgewiesen, nichts wurde geändert: Die Lehrkraft hat im Editor seit '
          'Standnummer $nummer etwas geändert (jetzt $aktuelleNummer). Lies mit '
          'elektro_logik_editor_lesen den aktuellen Stand, wende deine '
          'Änderung darauf an und ändere dann mit der neuen Standnummer.',
        ),
        EditorAenderungNichtBestaetigt() => const Antwort.fehler(
          'Der Editor hat die Änderung nicht rechtzeitig bestätigt: Das Fenster '
          'ist wohl geschlossen oder ruht im Hintergrund. Lies mit '
          'elektro_logik_editor_lesen, ob sie angekommen ist. Wenn nicht, bitte '
          'die Lehrkraft, das Fenster des Editors nach vorn zu holen, und '
          'versuche es noch einmal.',
        ),
        EditorAenderungKeinEditor() => _keinEditor,
        EditorAenderungBeendet(:final fertig) => Antwort.fehler(
          fertig
              ? 'Die Lehrkraft hat im Editor „Fertig“ gedrückt; er ist zu. Lies '
                    'den fertigen Stand mit elektro_logik_editor_lesen. Für '
                    'weitere Änderungen öffne mit elektro_logik_editor einen '
                    'neuen Editor (aufgabe = die gelesene Logikaufgabe).'
              : 'Die Lehrkraft hat den Editor mit „Abbrechen“ beendet. Öffne '
                    'bei Bedarf mit elektro_logik_editor einen neuen.',
        ),
      };
    }),
  );

  static const _keinEditor = Antwort.fehler(
    'Es ist kein Editor offen. Öffne einen mit elektro_logik_editor (leer, mit '
    'entwurf oder mit aufgabe).',
  );

  Werkzeug get pruefen => Werkzeug(
    name: 'elektro_logik_pruefen',
    titel: 'Logikaufgabe prüfen',
    beschreibung:
        'Prüft eine Logikaufgabe vor dem Einspielen: Anforderungen verständlich '
        'und ohne Doppelungen, Anzeige-Schalter entschieden, Anlauf-Regel je '
        'Ausgang, Schaltungen übersetzbar; eine leere Abgabe und die '
        'unveränderte Ausgangsstellung bekommen 0 Punkte, die Musterlösung die '
        'volle Punktzahl. Ruf es nach elektro_logik_editor_lesen (fertiger Stand) und vor '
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
      // Hinweise sind keine Fehler: Die Aufgabe lässt sich trotzdem einspielen.
      final (meldungen, hinweise) = await _mitKern((kern) {
        final bewertung = Bewertung(kern);
        return (bewertung.pruefeAufgabe(aufgabe), bewertung.hinweise(aufgabe));
      });
      final hinweisZeilen = [for (final h in hinweise) 'Hinweis: $h'];
      if (meldungen.isEmpty) {
        final hoechst = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
        return Antwort.text(
          [
            'Die Logikaufgabe „${aufgabe.titel ?? ''}“ ist in Ordnung '
                '($hoechst Punkte). Als Nächstes: elektro_logik_frage für einen '
                'Test oder elektro_logik_element für eine Seite.',
            ...hinweisZeilen,
          ].join('\n'),
        );
      }
      return Antwort.text(
        [
          'Die Prüfung meldet ${meldungen.length} '
              '${meldungen.length == 1 ? 'Punkt' : 'Punkte'}:',
          for (final m in meldungen) '- $m',
          'Behebe sie (bei fachlichen Fragen die Lehrkraft fragen) und prüfe '
              'erneut.',
          ...hinweisZeilen,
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
        'liegt im Arbeitsordner von moocp in:\n'
        '${arbeitsordner.fuerAntwort(datei.path)}\n$weiter',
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
          'Das Element „${aufgabe.titel}“ liegt im Arbeitsordner von moocp in:\n'
              '${arbeitsordner.fuerAntwort(datei.path)}',
          'Ausschnitt für den Text der Seite (so übernehmen, nichts ändern):',
          erzeugt.rahmen,
          if (ordner is String && ordner.isNotEmpty)
            'Der Ordner ist „$ordner“; mit aktivitaet_anlegen oder aendern '
                'wandert die Datei mit.'
          else
            'Die Datei liegt im eigenen Ordner des Plugins; gib moocp den Ordner '
                '„${arbeitsordner.fuerAntwort(ziel)}“ als Ordner mit dateien/ an.',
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
