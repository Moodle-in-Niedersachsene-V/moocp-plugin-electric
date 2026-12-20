import 'dart:convert';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show JsonSchema;

import '../../../core/json/json_lesen.dart';
import '../../../core/moodle/druck_fassung.dart' show DruckFassungFehler;
import '../../../core/mcp/arbeitsordner.dart';
import '../../../core/mcp/element_ablegen.dart';
import '../../../core/mcp/lebenszyklus.dart';
import '../../../core/mcp/stack_frage_ablegen.dart';
import '../../../core/mcp/werkzeug.dart';
import '../../../core/mcp/werkzeug_geruest.dart';
import '../../../core/web/browser_oeffner.dart';
import '../../../core/web/editor_dienst.dart';
import '../../../core/stack/stack_text.dart'
    show StackFrageFehler, dateinamenStammZu;
import '../../../core/web/editor_ergebnis.dart';
import '../data/js_plan_pruefkern.dart';
import '../data/plan_editor.dart';
import '../data/plan_element_datei.dart';
import '../data/plan_quellen.dart';
import '../data/plan_stack_frage.dart';
import '../domain/plan_bewertung.dart';
import '../domain/plan_pruefkern.dart';
import '../domain/stromlaufplan.dart';
import '../domain/stromlaufplanaufgabe.dart';

/// Das Format der Stromlaufplanaufgabe, wie jedes Werkzeug es in `aufgabe`
/// erwartet und zurückgibt.
const _aufgabeBeschreibung =
    'Die Stromlaufplanaufgabe als JSON-Objekt, genau so, wie ein Werkzeug '
    'dieses Plugins sie zurückgegeben hat (nichts weglassen, auch Positionen '
    'x und y der Bauteile nicht). Aufbau: titel, aufgabentext, '
    'betriebsmittel[{kennzeichen, art, text?, zeit?, anlaufschutz?}], '
    'anforderungen[{id, art, ausdruck?, regel?, punkte, kategorie?, '
    'setzt_voraus?, text?}], beschriftung, vorgabe_gesperrt, anzeige{feedback, '
    'musterloesung, export, zwischenablage, vollbild?}, ausgangsstellung '
    '{bauteile, leitungen}, musterloesung{bauteile, leitungen}, '
    'gegenproben[{name, schaltung, punkte?}].';

/// Die Werkzeuge der Stromlaufplanaufgaben (`elektro_stromlaufplan_…`), im
/// Aufbau und mit demselben Standnummer-Protokoll wie die der Logikaufgaben.
/// Die Aufgabe geht als JSON-Objekt in `aufgabe` hinein und als JSON-Text
/// heraus, weil die KI in manchen Umgebungen (Claude Desktop) keine Dateien
/// bearbeiten oder kopieren kann.
final class StromlaufplanWerkzeuge implements Lebenszyklus {
  /// [webOrdner] (`web/`) und [browser] ersetzt ein Test; ohne Angabe sucht das
  /// Plugin `web/` neben dem Programm und öffnet den Standardbrowser.
  StromlaufplanWerkzeuge({this._webOrdner, this._browser});

  final Directory? _webOrdner;
  final BrowserOeffner? _browser;

  Future<Directory> _web() async => _webOrdner ?? await findePlanWebOrdner();

  // Ein Dienst für alle Aufrufe: Es ist höchstens ein Editor offen. Erst der
  // erste Aufruf legt ihn an; [profilEndet] und [appEndet] sollen nicht allein
  // dafür den Webordner suchen.
  Future<PlanEditor>? _editorFuture;

  Future<PlanEditor> get _planEditor => _editorFuture ??= _web().then(
    (web) => PlanEditor(EditorDienst(webOrdner: web, browser: _browser)),
  );

  @override
  Future<void> profilEndet(String profil) async {
    final editor = await _bisherigerEditor();
    await editor?.profilEndet(profil);
  }

  @override
  Future<void> appEndet() async {
    final editor = await _bisherigerEditor();
    await editor?.appEndet();
  }

  /// Der Editor, falls schon einmal einer geöffnet wurde; sonst `null`. Scheiterte
  /// das Anlegen (kein Webordner), gab es nie ein Fenster, das zu schließen wäre.
  Future<PlanEditor?> _bisherigerEditor() async {
    final future = _editorFuture;
    if (future == null) return null;
    try {
      return await future;
    } on PlanPruefkernFehler {
      return null;
    }
  }

  List<Werkzeug> get alle => [
    editor,
    editorLesen,
    editorAendern,
    pruefen,
    bewerten,
    frage,
    element,
  ];

  Werkzeug get editor => Werkzeug(
    name: 'elektro_stromlaufplan_editor',
    titel: 'Editor für Stromlaufplanaufgaben öffnen',
    beschreibung:
        'Öffnet den Editor für Stromlaufplanaufgaben im Browser der Lehrkraft '
        'und kehrt sofort zurück; der Editor bleibt offen. Eine '
        'Stromlaufplanaufgabe lässt Lernende einen Stromlaufplan '
        '(Hauptstromkreis und Steuerstromkreis aus Tastern, Schützen, '
        'Leuchten, Motoren und mehr) zeichnen; bewertet wird, was der Plan '
        'tut, und seine Form (Kennzeichen, Anschlüsse, Strompfade, '
        'Absicherung). Die Lehrkraft baut im Editor die Vorgabe (womit '
        'Lernende beginnen) und die Musterlösung. Nimm dieses Werkzeug, um '
        'eine Aufgabe neu anzulegen (leer oder mit einem Entwurf, den du nach '
        'dem Gespräch mit der Lehrkraft schreibst) und um eine bestehende, '
        'die du als JSON hast, zu ändern. Ablauf: '
        '1. Öffne den Editor, sag der Lehrkraft, dass sie dir im Chat '
        'schreibt, wenn sie fertig ist oder du etwas ändern sollst, und '
        'beende deine Antwort; warte nicht auf sie, sonst erreichen dich ihre '
        'Nachrichten nicht. 2. Mit elektro_stromlaufplan_editor_lesen siehst '
        'du, was sie gebaut hat; mit elektro_stromlaufplan_editor_aendern '
        'baust du auf ihren Wunsch selbst etwas ein, sie sieht es sofort und '
        'kann es mit Strg+Z zurücknehmen. 3. Sagt die Lehrkraft, sie sei '
        'fertig, lies mit elektro_stromlaufplan_editor_lesen; hat sie '
        '„Fertig – an die KI geben“ noch nicht gedrückt, bitte sie darum, '
        'erst dann gibt das Lesen die fertige Aufgabe. Danach: Anforderungen '
        'mit der Lehrkraft klären und mit elektro_stromlaufplan_pruefen '
        'prüfen. Anforderungen und alle anderen Felder, die der Editor nicht '
        'bearbeitet, bleiben aus deiner Eingabe erhalten. Gib höchstens eines '
        'von aufgabe und entwurf an; ohne beide öffnet sich ein leerer '
        'Editor. Höchstens ein Editor für Stromlaufpläne ist offen; ein neuer '
        'Aufruf beendet den offenen ohne Stand.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Eine bestehende Aufgabe zum Ändern, wenn du sie schon als JSON '
              'hast. $_aufgabeBeschreibung',
          additionalProperties: true,
        ),
        'entwurf': JsonSchema.object(
          description:
              'Ein Entwurf von dir für eine neue Aufgabe, im Aufbau der '
              'Stromlaufplanaufgabe, meist nur mit titel, aufgabentext und '
              'betriebsmittel (und, wenn du sie schon kennst, Vorgabe und '
              'Musterlösung). Die Lehrkraft ergänzt ihn im Editor.',
          additionalProperties: true,
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = objektOderNull(aufruf.argumente['aufgabe']);
      final entwurf = objektOderNull(aufruf.argumente['entwurf']);
      if (aufgabe != null && entwurf != null) {
        return const Antwort.fehler(
          'Gib höchstens eines von „aufgabe“ und „entwurf“ an, nicht beide.',
        );
      }
      if (aufgabe != null) {
        Stromlaufplanaufgabe.ausJson(JsonObjekt.von(aufgabe, 'aufgabe'));
      }
      try {
        await (await _planEditor).oeffne(
          quelle: aufgabe ?? entwurf,
          profil: aufruf.profil,
        );
      } on BrowserFehler catch (f) {
        return Antwort.fehler(
          'Der Editor ließ sich nicht öffnen: ${f.meldung} Die Lehrkraft '
          'braucht einen Standardbrowser auf diesem Rechner.',
        );
      }
      return const Antwort.text(
        'Der Editor ist im Browser der Lehrkraft geöffnet (Standnummer 0) und '
        'bleibt offen. Beende jetzt deine Antwort: Sag der Lehrkraft in ein, '
        'zwei Sätzen, was sie im Editor sieht und dass sie dir im Chat '
        'schreibt, wenn sie fertig ist oder du etwas ändern sollst. Warte '
        'nicht auf „Fertig“ (kein wiederholtes Lesen, kein Warte-Befehl): '
        'Solange deine Antwort läuft, erreichen dich ihre Nachrichten nicht. '
        'Was sie gebaut hat, zeigt elektro_stromlaufplan_editor_lesen; selbst '
        'ändern kannst du mit elektro_stromlaufplan_editor_aendern. Sagt die '
        'Lehrkraft, sie sei fertig, lies mit elektro_stromlaufplan_editor_lesen; '
        'ohne „Fertig – an die KI geben“ gibt es noch keine fertige Aufgabe.',
      );
    }),
  );

  Werkzeug get editorLesen => Werkzeug(
    name: 'elektro_stromlaufplan_editor_lesen',
    titel: 'Stand des offenen Plan-Editors lesen',
    beschreibung:
        'Liest den Editor, den elektro_stromlaufplan_editor geöffnet hat. Ist '
        'er noch offen: der Stand jetzt (auch alles, was die Lehrkraft '
        'inzwischen geändert hat) als Entwurf in JSON, dazu die Standnummer, '
        'die elektro_stromlaufplan_editor_aendern verlangt. Hat die Lehrkraft '
        '„Fertig – an die KI geben“ gedrückt: die fertige Aufgabe als '
        'JSON-Text; Anforderungen und alle anderen Felder, die der Editor '
        'nicht bearbeitet, bleiben aus deiner Eingabe erhalten. Hat sie '
        'abgebrochen: das steht in der Antwort. Ruf es auf, wenn du wissen '
        'willst, was die Lehrkraft gebaut hat, vor jeder Änderung mit '
        'elektro_stromlaufplan_editor_aendern und immer, wenn die Lehrkraft '
        'sagt, sie sei fertig. Ist „Fertig“ noch nicht gedrückt, bitte die '
        'Lehrkraft darum. Die fertige Aufgabe bleibt lesbar, bis du einen '
        'neuen Editor öffnest. Ändert nichts.',
    wirkung: Wirkung.lesend,
    aufruf: (aufruf) => _melde(() async {
      switch ((await _planEditor).lies()) {
        case PlanEditorKeiner():
          return _keinEditor;
        case PlanEditorAbgebrochen():
          return const Antwort.text(
            'Die Lehrkraft hat den Editor mit „Abbrechen“ beendet. Es gibt '
            'keinen neuen Stand; die Aufgabe ist unverändert.',
          );
        case PlanEditorGeschlossen():
          return const Antwort.text(_editorGeschlossen);
        case PlanEditorOffen(
          :final entwurf,
          :final nummer,
          :final seiteAktiv,
          :final seiteHatGemeldet,
        ):
          return Antwort.text(
            [
              'Der Editor ist noch offen: Die Lehrkraft hat „Fertig – an die '
                  'KI geben“ nicht gedrückt. Das hier ist der Stand jetzt, '
                  'keine fertige Aufgabe. Sagt die Lehrkraft, sie sei fertig, '
                  'bitte sie, „Fertig – an die KI geben“ zu drücken (Menü '
                  '„Datei“ oder Strg+S), und lies dann noch einmal.',
              if (!seiteHatGemeldet)
                'Die Seite hat sich noch nicht gemeldet (sie lädt noch); der '
                    'Stand ist der Entwurf, mit dem der Editor geöffnet wurde.'
              else if (!seiteAktiv)
                'Die Seite hat sich seit einiger Zeit nicht gemeldet: Das '
                    'Fenster ist wohl geschlossen oder ruht. Der Stand ist der '
                    'letzte, den sie gemeldet hat. Frag die Lehrkraft; zur Not '
                    'öffne mit elektro_stromlaufplan_editor einen neuen Editor '
                    'mit diesem Entwurf.',
              'Standnummer: $nummer (für elektro_stromlaufplan_editor_aendern)',
              'Entwurf (JSON):',
              jsonEncode(entwurf),
            ].join('\n'),
          );
        case PlanEditorFertig(:final aufgabe):
          final anforderungen = aufgabe['anforderungen'];
          return Antwort.text(
            [
              'Die Lehrkraft hat den Editor mit „Fertig“ geschlossen.',
              if (anforderungen is! List || anforderungen.isEmpty)
                'Die Aufgabe hat noch keine Anforderungen: Leite sie mit '
                    'Punkten ab und lege sie der Lehrkraft in Worten vor.',
              'Als Nächstes: elektro_stromlaufplan_pruefen (ohne aufgabe prüft '
                  'es diesen fertigen Stand).',
              'Stromlaufplanaufgabe (JSON):',
              jsonEncode(aufgabe),
            ].join('\n'),
          );
      }
    }),
  );

  Werkzeug get editorAendern => Werkzeug(
    name: 'elektro_stromlaufplan_editor_aendern',
    titel: 'Offenen Plan-Editor ändern',
    beschreibung:
        'Ändert den Stand des offenen Plan-Editors, während die Lehrkraft ihn '
        'sieht: Du gibst einen vollständigen neuen Entwurf (im Aufbau der '
        'Eingabe von elektro_stromlaufplan_editor, also auch alles, was '
        'bleiben soll; am besten der Entwurf aus '
        'elektro_stromlaufplan_editor_lesen, den du änderst) und die '
        'Standnummer, auf der er beruht. Die Lehrkraft sieht die Änderung '
        'nach etwa einer Sekunde, und mit Strg+Z nimmt sie alles zurück. Hat '
        'die Lehrkraft seit dieser Standnummer selbst etwas geändert, wird die '
        'Änderung abgewiesen und nichts überschrieben: Lies dann mit '
        'elektro_stromlaufplan_editor_lesen neu und ändere noch einmal. Ist '
        'kein Editor offen oder „Fertig“ oder „Abbrechen“ schon gedrückt, sagt '
        'die Antwort, was zu tun ist. Ändere nur, wenn die Lehrkraft es '
        'wünscht; sie baut im Editor selbst weiter. Das Ergebnis kommt erst, '
        'wenn der Editor die Änderung übernommen hat (höchstens ein paar '
        'Sekunden).',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'entwurf': JsonSchema.object(
          description:
              'Der vollständige neue Entwurf im Aufbau der Eingabe von '
              'elektro_stromlaufplan_editor (aufgabe oder entwurf), Positionen '
              'der Bauteile eingeschlossen, soweit sie bleiben sollen.',
          additionalProperties: true,
        ),
        'standnummer': JsonSchema.integer(
          description:
              'Die Standnummer aus elektro_stromlaufplan_editor_lesen (oder '
              'aus der letzten Änderung), auf der der Entwurf beruht.',
        ),
      },
      required: ['entwurf', 'standnummer'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final entwurf = objektOderNull(aufruf.argumente['entwurf']);
      if (entwurf == null) {
        return const Antwort.fehler('„entwurf“ fehlt oder ist kein Objekt.');
      }
      final nummer = aufruf.argumente['standnummer'];
      if (nummer is! num || nummer != nummer.toInt()) {
        return const Antwort.fehler(
          '„standnummer“ fehlt: Sie steht in der Antwort von '
          'elektro_stromlaufplan_editor_lesen.',
        );
      }
      final ergebnis = await (await _planEditor).aendere(
        entwurf,
        basisNummer: nummer.toInt(),
      );
      return switch (ergebnis) {
        EditorAenderungUebernommen(:final nummer) => Antwort.text(
          'Die Änderung ist im Editor. Die Lehrkraft sieht sie und kann sie '
          'mit Strg+Z zurücknehmen. Neue Standnummer: $nummer.',
        ),
        EditorAenderungAufgeschoben() => const Antwort.text(
          'Die Lehrkraft zieht gerade etwas im Editor. Die Änderung wird '
          'übernommen, sobald sie loslässt. Lies in ein paar Sekunden mit '
          'elektro_stromlaufplan_editor_lesen nach, bevor du weiter änderst.',
        ),
        EditorAenderungVeraltet(:final aktuelleNummer) => Antwort.fehler(
          'Abgewiesen, nichts wurde geändert: Die Lehrkraft hat im Editor seit '
          'Standnummer $nummer etwas geändert (jetzt $aktuelleNummer). Lies mit '
          'elektro_stromlaufplan_editor_lesen den aktuellen Stand, wende deine '
          'Änderung darauf an und ändere dann mit der neuen Standnummer.',
        ),
        EditorAenderungNichtBestaetigt() => const Antwort.fehler(
          'Der Editor hat die Änderung nicht rechtzeitig bestätigt: Das Fenster '
          'ist wohl geschlossen oder ruht im Hintergrund. Lies mit '
          'elektro_stromlaufplan_editor_lesen, ob sie angekommen ist. Wenn '
          'nicht, bitte die Lehrkraft, das Fenster des Editors nach vorn zu '
          'holen, und versuche es noch einmal.',
        ),
        EditorAenderungKeinEditor() => _keinEditor,
        EditorAenderungGeschlossen() => const Antwort.fehler(
          _editorGeschlossen,
        ),
        EditorAenderungBeendet(:final fertig) => Antwort.fehler(
          fertig
              ? 'Die Lehrkraft hat im Editor „Fertig“ gedrückt; er ist zu. Lies '
                    'den fertigen Stand mit elektro_stromlaufplan_editor_lesen. '
                    'Für weitere Änderungen öffne mit '
                    'elektro_stromlaufplan_editor einen neuen Editor (aufgabe = '
                    'die gelesene Aufgabe).'
              : 'Die Lehrkraft hat den Editor mit „Abbrechen“ beendet. Öffne '
                    'bei Bedarf mit elektro_stromlaufplan_editor einen neuen.',
        ),
      };
    }),
  );

  static const _editorGeschlossen =
      'Der Editor ist beendet: moocp hat das Instanzprofil abgemeldet oder das '
      'Plugin dort ausgeschaltet, oder moocp endet. Der Stand der Lehrkraft ist '
      'nicht bei dir angekommen. Öffne bei Bedarf mit '
      'elektro_stromlaufplan_editor einen neuen Editor.';

  static const _keinEditor = Antwort.fehler(
    'Es ist kein Editor offen. Öffne einen mit elektro_stromlaufplan_editor '
    '(leer, mit entwurf oder mit aufgabe).',
  );

  Werkzeug get pruefen => Werkzeug(
    name: 'elektro_stromlaufplan_pruefen',
    titel: 'Stromlaufplanaufgabe prüfen',
    beschreibung:
        'Prüft eine Stromlaufplanaufgabe, bevor sie eingesetzt wird: '
        'Anforderungen eindeutig und lesbar (Ids, Voraussetzungen, '
        'Formregeln), Anzeige-Schalter entschieden, Vorgabe und Musterlösung '
        'vorhanden, gültig und frei von Formverstößen, Anlauf-Regel je Leuchte '
        'und Motor; der leere Plan, die unveränderte Vorgabe und die Musterlösung ohne '
        'Leitungen bekommen 0 Punkte, die Musterlösung die volle Punktzahl, Gegenproben mit punkte '
        'genau diese. Dazu nennt es als Tatsachen (keine Meldungen), was '
        'auffällt: fehlt jede Anforderung der Kategorie Sicherheit, und welche '
        'Punkte Teillösungen bekommen (die Musterlösung ohne das Hauptsymbol '
        'eines Schützes, eines Zeitrelais, einer Leuchte oder eines Motors). Ist '
        'die Aufgabe so '
        'groß, dass die Prüfung sie nicht in vernünftiger Zeit durchrechnet, '
        'sagt die Antwort das und was zu verkleinern ist. Ruf es nach '
        'elektro_stromlaufplan_editor_lesen (fertiger Stand) auf. Ohne '
        'aufgabe nimmt es die fertige Aufgabe aus dem Editor. Antwort: „in '
        'Ordnung“ mit der Höchstpunktzahl oder die Meldungen in Worten, danach '
        'die Tatsachen; behebe die Meldungen, frage bei fachlichen '
        'Entscheidungen die Lehrkraft und prüfe erneut. Ändert nichts.',
    wirkung: Wirkung.lesend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Optional: die Stromlaufplanaufgabe. Ohne Angabe die fertige '
              'Aufgabe aus dem Editor (nach „Fertig“). $_aufgabeBeschreibung',
          additionalProperties: true,
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = await _aufgabeOderFertige(aufruf);
      final (meldungen, tatsachen, teile) = await _mitKern((kern) {
        final bewertung = PlanBewertung(kern);
        return (
          bewertung.pruefeAufgabe(aufgabe),
          bewertung.tatsachen(aufgabe),
          bewertung.teilloesungen(aufgabe),
        );
      });
      final fakten = [...tatsachen, planTeilloesungenText(teile)]
        ..removeWhere((t) => t.isEmpty);
      if (meldungen.isEmpty) {
        final hoechst = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
        return Antwort.text(
          [
            'Die Stromlaufplanaufgabe „${aufgabe.titel ?? ''}“ ist in '
                'Ordnung ($hoechst Punkte). Als Nächstes: der Lehrkraft die '
                'Anforderungen in Worten mit ihren Punkten vorlegen.',
            ...fakten,
          ].join('\n'),
        );
      }
      return Antwort.text(
        [
          'Die Prüfung meldet ${meldungen.length} '
              '${meldungen.length == 1 ? 'Mangel' : 'Mängel'}:',
          for (final m in meldungen) '- $m',
          'Behebe sie (bei fachlichen Fragen die Lehrkraft fragen) und prüfe '
              'erneut.',
          ...fakten,
        ].join('\n'),
      );
    }),
  );

  Werkzeug get bewerten => Werkzeug(
    name: 'elektro_stromlaufplan_bewerten',
    titel: 'Stromlaufplan bewerten',
    beschreibung:
        'Bewertet einen Stromlaufplan gegen die Anforderungen einer '
        'Stromlaufplanaufgabe, etwa eine Lösung zum Erproben oder einen '
        'gesammelten Schülerfehler. Antwort: Punkte und je Anforderung '
        'erfüllt oder nicht; bei einer verletzten Verhaltensanforderung mit '
        'kürzestem Gegenbeispiel (Betätigungen der Reihe nach, in Worten), bei '
        'einer Formregel mit den Verstößen am Bauteil; fehlt dem Plan ein '
        'Betriebsmittel der Aufgabe, steht es dabei. Ein Plan, der nicht zur '
        'Aufgabe passt, wird mit dem Grund gemeldet. Ohne aufgabe nimmt es die '
        'fertige Aufgabe aus dem Editor. Ändert nichts und liest nichts aus '
        'Moodle.',
    wirkung: Wirkung.lesend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Optional: die Stromlaufplanaufgabe. Ohne Angabe die fertige '
              'Aufgabe aus dem Editor (nach „Fertig“). $_aufgabeBeschreibung',
          additionalProperties: true,
        ),
        'schaltung': JsonSchema.object(
          description:
              'Der Plan: {bauteile: [{id, typ, x, y, bmk? (das Kennzeichen), anschluesse?, …}], '
              'leitungen: […]}, im Format der Pläne in der Aufgabe '
              '(ausgangsstellung, musterloesung, gegenproben[].schaltung).',
          additionalProperties: true,
        ),
      },
      required: ['schaltung'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = await _aufgabeOderFertige(aufruf);
      final Stromlaufplan plan;
      try {
        plan = Stromlaufplan.ausJson(
          JsonObjekt.von(aufruf.argumente['schaltung'], 'schaltung'),
        );
      } on FormatFehler catch (f) {
        throw Anleitung(
          'Die Schaltung ist nicht brauchbar: ${f.meldung} Erwartet ist '
          '{bauteile: [...], leitungen: [...]}, wie die Pläne in der Aufgabe.',
        );
      }
      final bericht = await _mitKern(
        (kern) => PlanBewertung(kern).bewerte(aufgabe, [plan]).single,
      );
      return Antwort.text(berichtText(bericht));
    }),
  );

  Werkzeug get frage => Werkzeug(
    name: 'elektro_stromlaufplan_frage',
    titel: 'STACK-Frage erzeugen',
    beschreibung:
        'Erzeugt aus einer Stromlaufplanaufgabe eine STACK-Frage als '
        'Moodle-XML-Datei im Arbeitsordner von moocp (mit Editor, '
        'Rückmeldebaum und Testfällen: Musterlösung, leere Abgabe, jede '
        'Gegenprobe). Die Stromlaufplanaufgabe steckt danach vollständig in der '
        'Frage. Vorher elektro_stromlaufplan_pruefen. Ohne aufgabe nimmt es die '
        'fertige Aufgabe aus dem Editor (nach „Fertig“). Vorlage: für eine neue '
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
          description:
              'Optional: die Stromlaufplanaufgabe. Ohne Angabe die fertige '
              'Aufgabe aus dem Editor (nach „Fertig“). $_aufgabeBeschreibung',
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
              'der aufgabentext der Stromlaufplanaufgabe als ein Absatz.',
        ),
      },
      required: ['vorlage'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = await _aufgabeOderFertige(aufruf);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final vorlageArgument = aufruf.argumente['vorlage'];
      if (vorlageArgument is! String || vorlageArgument.isEmpty) {
        throw const Anleitung(
          'vorlage fehlt: Nenne die Datei von stack_xml (neue Frage) oder die '
          'von moocp gelesene XML der Frage (neue Version).',
        );
      }
      final vorlage = File(arbeitsordner.vorhandeneDatei(vorlageArgument))
          .readAsStringSync();
      final version = stackVersionAusVorlage(vorlage);
      if (version == null) return keineStackVersion;
      final vorgaenger = vorgaengerAusStackXml(vorlage);
      final quellen = await PlanStackQuellen.ausWebOrdner(await _web());
      final text = aufruf.argumente['aufgabentext'];
      final stackFrage = await _mitKern(
        (kern) => PlanStackFrageErzeuger(
          kern,
          quellen,
        ).erzeuge(aufgabe, aufgabentextHtml: text is String ? text : null),
      );
      return legeStackFrageAb(
        frage: stackFrage,
        arbeitsordner: arbeitsordner,
        dateiStamm: dateinamenStammZu(aufgabe.titel),
        version: version,
        vorgaenger: vorgaenger,
        vollbild: aufgabe.anzeige.vollbild == true,
      );
    }),
  );

  Werkzeug get element => Werkzeug(
    name: 'elektro_stromlaufplan_element',
    titel: 'Element für eine Seite erzeugen',
    beschreibung:
        'Erzeugt aus einer Stromlaufplanaufgabe ein Element (eine HTML-Datei '
        'mit dem Editor für Lernende) und gibt den <iframe>-Ausschnitt '
        'zurück, der es in den Text einer Textseite, eines Textfelds oder '
        'einer Aufgabe bindet. Die Datei kommt nach dateien/ des Ordners '
        '„ordner“, den moocp beim Lesen angelegt hat oder den du für '
        'aktivitaet_anlegen oder aendern vorbereitet hast (er muss im '
        'Arbeitsordner liegen); ohne „ordner“ in den eigenen Ordner des '
        'Plugins. Vorher elektro_stromlaufplan_pruefen. Ohne aufgabe nimmt es '
        'die fertige Aufgabe aus dem Editor (nach „Fertig“). Ein Element ist '
        'unbewertet: Lernende zeichnen, simulieren und sehen mit '
        'anzeige.feedback, was ihr Plan erfüllt. Ein Element ist für Lernende '
        'lesbar, auch Musterlösung, Anforderungen und Gegenproben: Sag das '
        'der Lehrkraft; für eine Bewertung nimm eine STACK-Frage '
        '(elektro_stromlaufplan_frage). Antwort: Pfade der Dateien (HTML und '
        'die SVG-Bilder der Papierfassung: Bauteilbogen und Vorgabe, nie die '
        'Lösung) und der Ausschnitt (Rahmen und Papierfassung für den Druck); '
        'danach moocp (aktivitaet_anlegen oder aendern) mit dem Ausschnitt im '
        'Text. Eine Datei gleichen Namens wird ersetzt. Schaltet die Aufgabe '
        'anzeige.export (Herunterladen) oder anzeige.vollbild frei, trägt der '
        'Rahmen mehr Rechte; moocp schreibt ihn dann nur mit code_ausnahme '
        '(siehe Antwort).',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Optional: die Stromlaufplanaufgabe. Ohne Angabe die fertige '
              'Aufgabe aus dem Editor (nach „Fertig“). $_aufgabeBeschreibung',
          additionalProperties: true,
        ),
        'ordner': JsonSchema.string(
          description:
              'Optional: Ordner im Arbeitsordner, in dessen dateien/ die '
              'Datei kommt.',
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = await _aufgabeOderFertige(aufruf);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final quellen = await PlanStackQuellen.ausWebOrdner(await _web());
      return legeElementAb(
        arbeitsordner: arbeitsordner,
        ordnerArgument: aufruf.argumente['ordner'],
        sitzungsOrdner: null,
        titel: aufgabe.titel ?? '',
        erzeuge: () => PlanElementErzeuger(quellen).erzeuge(aufgabe),
        lesbarHinweis:
            'Für die Lehrkraft: Lernende können die Datei lesen, auch '
            'Musterlösung, Anforderungen und Gegenproben.',
      );
    }),
  );

  /// Die Aufgabe aus dem Parameter `aufgabe`; fehlt er, die fertige Aufgabe des
  /// Editors. Wirft [FormatFehler] oder [Anleitung].
  Future<Stromlaufplanaufgabe> _aufgabeOderFertige(
    Werkzeugaufruf aufruf,
  ) async {
    final angegeben = aufruf.argumente['aufgabe'];
    if (angegeben != null) {
      return Stromlaufplanaufgabe.ausJson(JsonObjekt.von(angegeben, 'aufgabe'));
    }
    const ausweg = ' Gib stattdessen „aufgabe“ an.';
    switch ((await _planEditor).lies()) {
      case PlanEditorFertig(:final aufgabe):
        return Stromlaufplanaufgabe.ausJson(JsonObjekt.von(aufgabe, 'Aufgabe'));
      case PlanEditorOffen():
        throw const Anleitung(
          'Ohne „aufgabe“ nimmt das Werkzeug die fertige Aufgabe aus dem '
          'Editor, aber die Lehrkraft hat „Fertig – an die KI geben“ noch '
          'nicht gedrückt. Bitte sie darum und lies mit '
          'elektro_stromlaufplan_editor_lesen.$ausweg',
        );
      case PlanEditorKeiner() ||
          PlanEditorAbgebrochen() ||
          PlanEditorGeschlossen():
        throw const Anleitung(
          'Ohne „aufgabe“ nimmt das Werkzeug die fertige Aufgabe aus dem '
          'Editor, aber es gibt keine.$ausweg',
        );
    }
  }

  /// Lädt den Prüfkern für einen Aufruf und gibt ihn danach frei.
  Future<T> _mitKern<T>(T Function(StromlaufplanPruefkern kern) arbeit) async {
    final kern = await JsStromlaufplanPruefkern.laden(webOrdner: await _web());
    try {
      return arbeit(kern);
    } finally {
      kern.freigeben();
    }
  }
}

/// Die Fehler, die die KI beheben kann, als Antwort; alles andere bleibt ein
/// Fehler des Servers.
Future<Antwort> _melde(Future<Antwort> Function() arbeit) => melde(
  arbeit,
  (fehler) => switch (fehler) {
    FormatFehler(:final meldung) => Antwort.fehler(
      'Die Aufgabe ist nicht brauchbar: $meldung',
    ),
    PlanPruefkernFehler(:final meldung) => Antwort.fehler(
      'Der Prüfkern ist gescheitert: $meldung',
    ),
    PfadFehler(:final meldung) => Antwort.fehler(meldung),
    StackFrageFehler(:final meldung) => Antwort.fehler(
      'Die STACK-Frage lässt sich nicht erzeugen: $meldung',
    ),
    ElementFehler(:final meldung) => Antwort.fehler(
      'Das Element lässt sich nicht erzeugen: $meldung',
    ),
    DruckFassungFehler(:final meldung) => Antwort.fehler(
      'Die Papierfassung lässt sich nicht erzeugen: $meldung',
    ),
    FileSystemException(:final message) => Antwort.fehler(
      'Eine Datei ließ sich nicht lesen oder schreiben: $message',
    ),
    _ => null,
  },
);
