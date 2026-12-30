import 'dart:convert';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show JsonSchema;
import 'package:path/path.dart' as p;

import '../../../core/json/json_lesen.dart';
import '../../../core/moodle/druck_fassung.dart' show DruckFassungFehler;
import '../../../core/engine/engine_stand.dart';
import '../../../core/mcp/arbeitsordner.dart';
import '../../../core/mcp/element_ablegen.dart';
import '../../../core/mcp/engine_hinweis.dart';
import '../../../core/mcp/lebenszyklus.dart';
import '../../../core/mcp/moodle_text.dart';
import '../../../core/mcp/stack_frage_ablegen.dart';
import '../../../core/mcp/werkzeug.dart';
import '../../../core/mcp/werkzeug_geruest.dart';
import '../../../core/stack/auswertung_text.dart' show Fragenkennung;
import '../../../core/stack/frage_tausch.dart' show abzugVon;
import '../../../core/stack/stack_xml.dart' show standardAbzug;
import '../../../core/web/browser_oeffner.dart';
import '../../../core/web/editor_dienst.dart';
import '../../../core/stack/stack_text.dart'
    show StackFrageFehler, dateinamenStammZu;
import '../../../core/web/editor_ergebnis.dart';
import '../../engine/domain/naechste_version.dart';
import '../data/plan_druck_fassung.dart';
import '../data/js_plan_pruefkern.dart';
import '../data/plan_editor.dart';
import '../data/plan_element_datei.dart';
import '../data/plan_quellen.dart';
import '../data/plan_stack_frage.dart';
import '../domain/plan_aenderung.dart';
import '../domain/plan_bewertung.dart';
import '../domain/plan_pruefkern.dart';
import '../domain/plan_trockenlauf.dart';
import '../domain/stromlaufplan.dart';
import '../../logik/domain/bewertung.dart' show hinweisZeilen;
import '../../logik/domain/zeitablauf.dart';
import '../../logik/mcp/zeit_beschreibung.dart';
import '../domain/stromlaufplanaufgabe.dart';

/// Das Format der Stromlaufplanaufgabe, wie jedes Werkzeug es in `aufgabe`
/// erwartet und zurückgibt.
const _aufgabeBeschreibung =
    'Die Stromlaufplanaufgabe als JSON-Objekt, genau so, wie ein Werkzeug '
    'dieses Plugins sie zurückgegeben hat (nichts weglassen, auch Positionen '
    'x und y der Bauteile nicht). Aufbau: titel, aufgabentext, '
    'betriebsmittel[{kennzeichen, art, auch_zulaessig?, text?, zeit?, '
    'anlaufschutz?}], '
    'anforderungen[{id, art, ausdruck?, regel?, punkte, kategorie?, '
    'setzt_voraus?, text?, beginn?, ein?, ablauf?, erwartet?}] (die letzten '
    'vier nur bei art „zeitablauf“: beschriebener Ablauf mit Zeitpunkten; '
    'Aufbau und Zeitbausteine bei elektro_stromlaufplan_pruefen), '
    'zeitbausteine?, beschriftung, vorgabe_gesperrt, anzeige{feedback, '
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

  Future<PlanEditor> get _planEditor => _editorFuture ??= _legeEditorAn();

  /// Findet der Aufruf `web/` nicht, bleibt der Fehlschlag nicht bis zum
  /// Neustart haften: Der nächste Aufruf sucht noch einmal.
  Future<PlanEditor> _legeEditorAn() async {
    try {
      final web = await _web();
      return PlanEditor(EditorDienst(webOrdner: web, browser: _browser));
    } catch (_) {
      _editorFuture = null;
      rethrow;
    }
  }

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

  /// Was das Plugin zum offenen Editor weiß; ein neuer Editor ersetzt es.
  _Sitzung _sitzung = _Sitzung();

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
        'dem Gespräch mit der Lehrkraft schreibst) und um eine bestehende zu '
        'ändern: Gib dafür „datei“ an, die Datei, die moocp von der Frage oder '
        'dem Element gelesen hat (frage_lesen, aktivitaet_lesen); das Plugin '
        'liest die Aufgabe selbst, sie geht nicht durch dich. Ablauf: '
        '1. Öffne den Editor, sag der Lehrkraft, dass sie dir im Chat '
        'schreibt, wenn sie fertig ist oder du etwas ändern sollst, und '
        'beende deine Antwort; warte nicht auf sie, sonst erreichen dich ihre '
        'Nachrichten nicht. 2. Mit elektro_stromlaufplan_editor_lesen siehst '
        'du, was sie gebaut hat; mit elektro_stromlaufplan_editor_aendern '
        'baust du auf ihren Wunsch selbst etwas ein, sie sieht es sofort; '
        'Strg+Z nimmt Änderungen an den Plänen zurück, an Titel, Texten und '
        'Einstellungen nicht. 3. Sagt die Lehrkraft, sie sei '
        'fertig, lies mit elektro_stromlaufplan_editor_lesen; hat sie '
        '„Fertig – an die KI geben“ noch nicht gedrückt, bitte sie darum, '
        'erst dann gibt das Lesen die fertige Aufgabe. Danach: Anforderungen '
        'mit der Lehrkraft klären und mit elektro_stromlaufplan_pruefen '
        'prüfen. Anforderungen und alle anderen Felder, die der Editor nicht '
        'bearbeitet, bleiben aus deiner Eingabe erhalten. Bei einer '
        'bestehenden Aufgabe (datei oder aufgabe) ordnet das Plugin die '
        'Änderung selbst ein und sagt in der Antwort von '
        'elektro_stromlaufplan_editor_lesen, wie es weitergeht. Gib höchstens '
        'eines von datei, aufgabe und entwurf an; ohne alle drei öffnet sich '
        'ein leerer Editor. Höchstens ein Editor für Stromlaufpläne ist offen; '
        'ein neuer Aufruf beendet den offenen ohne Stand.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'datei': JsonSchema.string(
          description:
              'Eine bestehende Aufgabe zum Ändern: Pfad der Datei im '
              'Arbeitsordner, die moocp gelesen hat (.xml: STACK-Frage, .html: '
              'Element). Der Normalfall beim Ändern.',
        ),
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
      final aufgabe = _keineLogikaufgabe(
        objektParameter(aufruf.argumente, 'aufgabe'),
      );
      final entwurf = _keineLogikaufgabe(
        objektParameter(aufruf.argumente, 'entwurf'),
      );
      final datei = textParameter(aufruf.argumente, 'datei');
      if ([aufgabe, entwurf, datei].nonNulls.length > 1) {
        return const Antwort.fehler(
          'Gib höchstens eines von „datei“, „aufgabe“ und „entwurf“ an, nicht '
          'beide oder alle.',
        );
      }
      var quelle = aufgabe ?? entwurf;
      Stromlaufplanaufgabe? ausgangsstand;
      var sitzung = _Sitzung();
      var herkunft = '';
      var moodleText = '';
      if (datei != null) {
        final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
        final pfad = arbeitsordner.vorhandeneDatei(datei);
        final (art, gelesen) = _leseAufgabeDatei(pfad);
        ausgangsstand = gelesen;
        quelle = gelesen.alsJson();
        sitzung = _Sitzung.ausDatei(pfad, art);
        moodleText =
            '\n${_textHinweis(pfad, art, gelesen)}'
            '${_engineZeilen(pfad, art)}';
        herkunft =
            ' mit der Aufgabe „${gelesen.titel ?? ''}“ aus dem Einsatzort '
            '${art.bezeichnung}';
      } else if (aufgabe != null) {
        ausgangsstand = Stromlaufplanaufgabe.ausJson(
          JsonObjekt.von(aufgabe, 'aufgabe'),
        );
      }
      await _verlangeLadbar(quelle, 'Der Editor wurde nicht geöffnet');
      _sitzung = sitzung;
      try {
        await (await _planEditor).oeffne(
          quelle: quelle,
          ausgangsstand: ausgangsstand,
          profil: aufruf.profil,
        );
      } on BrowserFehler catch (f) {
        return Antwort.fehler(
          'Der Editor ließ sich nicht öffnen: ${f.meldung} Die Lehrkraft '
          'braucht einen Standardbrowser auf diesem Rechner.',
        );
      }
      return Antwort.text(
        'Der Editor ist im Browser der Lehrkraft geöffnet$herkunft '
        '(Standnummer 0) und bleibt offen. Beende jetzt deine Antwort: Sag der Lehrkraft in ein, '
        'zwei Sätzen, was sie im Editor sieht und dass sie dir im Chat '
        'schreibt, wenn sie fertig ist oder du etwas ändern sollst. Warte '
        'nicht auf „Fertig“ (kein wiederholtes Lesen, kein Warte-Befehl): '
        'Solange deine Antwort läuft, erreichen dich ihre Nachrichten nicht. '
        'Was sie gebaut hat, zeigt elektro_stromlaufplan_editor_lesen; selbst '
        'ändern kannst du mit elektro_stromlaufplan_editor_aendern. Sagt die '
        'Lehrkraft, sie sei fertig, lies mit elektro_stromlaufplan_editor_lesen; '
        'ohne „Fertig – an die KI geben“ gibt es noch keine fertige Aufgabe.'
        '$moodleText',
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
        'nicht bearbeitet, bleiben aus deiner Eingabe erhalten. Hast du den '
        'Editor mit einer bestehenden Aufgabe geöffnet (datei oder aufgabe), '
        'ordnet das Plugin die Änderung gegen sie ein und prüft sie selbst; '
        'eine umgebaute Musterlösung vergleicht es im Verhalten mit der '
        'bisherigen: Hat sich nur die Form oder die Schaltung geändert, ist '
        'die Prüfung in Ordnung und verhält sich die Musterlösung gleich, kommt '
        'eine kurze Antwort ohne JSON, und elektro_stromlaufplan_frage oder '
        'elektro_stromlaufplan_element erzeugen danach ohne aufgabe. Sonst '
        '(Betriebsmittel geändert, Meldungen, neues Verhalten der '
        'Musterlösung) nennt die Antwort die betroffenen Anforderungen, die '
        'Meldungen oder den kürzesten Ablauf, nach dem sich die Pläne '
        'unterscheiden, und gibt die Aufgabe als JSON: Passe die '
        'Anforderungen an. Hat sie '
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
        case PlanEditorFertig(:final aufgabe, ausgangsstand: final alt?):
          return _fertigGegenAusgangsstand(aufgabe, alt);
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
        'nach etwa einer Sekunde; mit Strg+Z nimmt sie Änderungen an den Plänen '
        'zurück, an Titel, Texten und Einstellungen nicht. Hat '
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
      final entwurf = _keineLogikaufgabe(
        objektParameter(aufruf.argumente, 'entwurf'),
      );
      if (entwurf == null) {
        return const Antwort.fehler('„entwurf“ fehlt.');
      }
      final nummer = aufruf.argumente['standnummer'];
      if (nummer is! num || nummer != nummer.toInt()) {
        return const Antwort.fehler(
          '„standnummer“ fehlt: Sie steht in der Antwort von '
          'elektro_stromlaufplan_editor_lesen.',
        );
      }
      await _verlangeLadbar(entwurf, 'Nichts wurde geändert');
      final ergebnis = await (await _planEditor).aendere(
        entwurf,
        basisNummer: nummer.toInt(),
      );
      return switch (ergebnis) {
        EditorAenderungUebernommen(:final nummer) => Antwort.text(
          'Die Änderung ist im Editor. Die Lehrkraft sieht sie; Strg+Z nimmt '
          'Änderungen an den Plänen zurück, an Titel, Texten und '
          'Einstellungen nicht. Neue Standnummer: $nummer.',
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
        EditorAenderungAbgelehnt(:final grund) => Antwort.fehler(
          'Der Editor hat die Änderung abgelehnt, nichts wurde geändert: '
          '$grund Korrigiere den Entwurf und ändere noch einmal (dieselbe '
          'Standnummer $nummer gilt weiter).',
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
        'gegebenenfalls „Hinweise“ (unbemerkte Zeiten; sie verhindern nichts, '
        'leg sie der Lehrkraft vor) und die Tatsachen; behebe die Meldungen, '
        'frage bei fachlichen Entscheidungen die Lehrkraft und prüfe erneut. '
        'Ändert nichts.',
    wirkung: Wirkung.lesend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Optional: die Stromlaufplanaufgabe. Ohne Angabe die fertige '
              'Aufgabe aus dem Editor (nach „Fertig“). $_aufgabeBeschreibung '
              '$zeitBeschreibung Im Stromlaufplan gilt zeitablauf auch ohne '
              'zeitbausteine für Zeitrelais (Zeit an der Spule oder am '
              'Betriebsmittel; ohne beides unerfüllt), beginn ist dann '
              'entbehrlich. Zeitbausteine stehen dort im Programm der LOGO! '
              '(inneres); eine Zufallszeit lässt sich in zeitablauf nicht '
              'nachrechnen.',
          additionalProperties: true,
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = await _aufgabeOderFertige(aufruf);
      final (meldungen, hinweise, fakten) = await _pruefeMitSchema(aufgabe);
      if (meldungen.isEmpty) {
        final hoechst = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
        return Antwort.text(
          [
            'Die Stromlaufplanaufgabe „${aufgabe.titel ?? ''}“ ist in '
                'Ordnung ($hoechst Punkte). Als Nächstes: der Lehrkraft die '
                'Anforderungen in Worten mit ihren Punkten vorlegen.',
            ...hinweisZeilen(hinweise),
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
          ...hinweisZeilen(hinweise),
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
        'Frage und lässt sich mit elektro_stromlaufplan_lesen '
        'zurückgewinnen. Vorher elektro_stromlaufplan_pruefen. Ohne aufgabe '
        'nimmt es die fertige Aufgabe aus dem Editor (nach „Fertig“; hast du '
        'den Editor mit einer bestehenden Aufgabe geöffnet, erst nachdem '
        'elektro_stromlaufplan_editor_lesen sie geprüft und für in Ordnung '
        'befunden hat); war die Quelle eine STACK-Frage (datei), ist sie dann '
        'auch die Vorlage und das Ergebnis die nächste Version der Frage. '
        'Vorlage: für eine neue '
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
              'Version – die von moocp gelesene XML der bestehenden Frage. '
              'Pflicht, außer ohne aufgabe nach dem Öffnen des Editors mit '
              'der XML einer Frage (datei).',
        ),
        'aufgabentext': JsonSchema.string(
          description:
              'Optional: Aufgabentext als HTML über dem Editor. Ohne '
              'Angabe: bei einer neuen Frage das Feld aufgabentext in '
              'Absätzen; bei einer neuen Version bleibt der Text in Moodle, '
              'wenn er vom Feld abweicht, sonst entsteht er neu aus dem Feld.',
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final ausEditor = aufruf.argumente['aufgabe'] == null;
      final aufgabe = await _aufgabeOderFertige(aufruf);
      await _verlangeGepruefte(aufgabe);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final vorlageArgument = textParameter(aufruf.argumente, 'vorlage');
      final aufgabentext = textParameter(aufruf.argumente, 'aufgabentext');
      final String vorlagePfad;
      if (vorlageArgument != null) {
        vorlagePfad = arbeitsordner.vorhandeneDatei(vorlageArgument);
      } else {
        final xmlDatei = ausEditor ? _sitzung.xmlDatei : null;
        if (xmlDatei == null) {
          throw const Anleitung(
            'vorlage fehlt: Nenne die Datei von stack_xml (neue Frage) oder '
            'die von moocp gelesene XML der Frage (neue Version). Nur ohne '
            'aufgabe nach dem Öffnen des Editors mit der XML einer Frage '
            '(datei) ist sie diese XML.',
          );
        }
        vorlagePfad = xmlDatei;
      }
      final vorlage = File(vorlagePfad).readAsStringSync();
      _verlangeStromlaufplanfrage(vorlage);
      final version = stackVersionAusVorlage(vorlage);
      if (version == null) return keineStackVersion;
      final vorgaenger = vorgaengerAusStackXml(vorlage);
      final quellen = await PlanStackQuellen.ausWebOrdner(await _web());
      // Nur eine Frage aus Moodle hat einen Text, den die neue Version
      // bewahren muss; eine Vorlage für die STACK-Version hat keinen.
      final bisher = vorgaenger == null ? null : frageTextAusStackXml(vorlage);
      final wahl = bisher == null
          ? null
          : waehleFragetext(
              text: bisher,
              altesFeld: () => aufgabeAusStackXml(vorlage).aufgabentext,
              altesPapier: () {
                final alt = aufgabeAusStackXml(vorlage);
                return PlanDruckFassungErzeuger(quellen)
                    .erzeuge(alt, dateinamenStammZu(alt.titel))
                    .html;
              },
              neu: aufgabentext,
            );
      final engineStand = neuerEngineStand(
        vorgaenger == null
            ? null
            : vorgaengerStand(() => engineStandAusStackXml(vorlage)),
      );
      final (frage: stackFrage, :neueZahlenWeil) = await _mitKern((kern) {
        final erzeuger = PlanStackFrageErzeuger(kern, quellen);
        final alt = vorgaenger == null
            ? null
            : planFragenAusStackXml(vorlage).single;
        final abzug = alt == null ? null : abzugVon(alt);
        StackFrage erzeuge(Fragenkennung? fragenkennung) => erzeuger.erzeuge(
          aufgabe,
          aufgabentextHtml: wahl == null ? aufgabentext : wahl.html,
          engineStand: engineStand,
          fragenkennung: fragenkennung,
          abzug: abzug ?? standardAbzug,
        );
        if (alt == null) {
          return (frage: erzeuge(null), neueZahlenWeil: null);
        }
        return erzeugeNaechsteVersion(
          alt: alt,
          aufgabe: aufgabe.alsJson(),
          erzeuge: erzeuge,
          editorcode: (json, zahlen) => planEditorCode(
            quellen,
            Stromlaufplanaufgabe.ausJson(JsonObjekt.von(json, 'Aufgabe')),
            kennung: zahlen.kennung,
            schluessel: zahlen.schluessel,
          ),
          trockenlauf: () {
            final daten = frageDatenAusFragenvariablen(alt.variablen);
            return planTrockenlaufFrage(
              kern,
              daten.aufgabe,
              alt.tests,
              hoechst: daten.hoechst,
            );
          },
        );
      });
      return legeStackFrageAb(
        frage: stackFrage.mitDateien(wahl?.dateien ?? const []),
        textHinweis: wahl?.hinweis,
        arbeitsordner: arbeitsordner,
        dateiStamm: dateinamenStammZu(aufgabe.titel),
        version: version,
        vorgaenger: vorgaenger,
        neueZahlenWeil: neueZahlenWeil,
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
        'die fertige Aufgabe aus dem Editor (nach „Fertig“; hast du den Editor '
        'mit einer bestehenden Aufgabe geöffnet, erst nachdem '
        'elektro_stromlaufplan_editor_lesen sie geprüft und für in Ordnung '
        'befunden hat); war die Quelle ein Element (datei in dateien/ eines '
        'Ordners), ist dessen Ordner dann das Ziel. Ein Element ist '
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
        '(siehe Antwort). Für die Beschreibung einer Aktivität Aufgabe, in '
        'der Lernende aus dem Editor abgeben, setze mit_abgabe.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Optional: die Stromlaufplanaufgabe. Ohne Angabe die fertige '
              'Aufgabe aus dem Editor (nach „Fertig“). $_aufgabeBeschreibung',
          additionalProperties: true,
        ),
        'aufgabentext': JsonSchema.string(
          description:
              'Optional und selten nötig: Aufgabentext als HTML, der nur in der '
              'Druckfassung steht. Der Aufgabentext gehört über den Rahmen und '
              'wird von dort gedruckt; hier angegeben stünde er zweimal auf dem '
              'Papier. Steht er in Moodle bisher nur in der Druckfassung, '
              'bleibt er dort.',
        ),
        'ordner': JsonSchema.string(
          description:
              'Optional: Ordner im Arbeitsordner, in dessen dateien/ die '
              'Datei kommt. Ohne aufgabe nach dem Öffnen des Editors mit einem '
              'Element (datei) dessen Ordner.',
        ),
        'mit_abgabe': JsonSchema.boolean(description: mitAbgabeBeschreibung),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final ausEditor = aufruf.argumente['aufgabe'] == null;
      final aufgabe = await _aufgabeOderFertige(aufruf);
      await _verlangeGepruefte(aufgabe);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final quellen = await PlanStackQuellen.ausWebOrdner(await _web());
      final neu = textParameter(aufruf.argumente, 'aufgabentext');
      final mitAbgabe = wahrheitswertParameter(aufruf.argumente, 'mit_abgabe');
      Druckwahl? wahl;
      var abgabenGefaehrdet = false;
      return legeElementAb(
        arbeitsordner: arbeitsordner,
        ordnerArgument: textParameter(aufruf.argumente, 'ordner'),
        sitzungsOrdner: ausEditor ? _sitzung.elementOrdner : null,
        titel: aufgabe.titel ?? '',
        erzeuge: (ziel) {
          wahl = waehleDrucktext(
            ordner: ziel,
            dateiname: '${dateinamenStammZu(aufgabe.titel)}.html',
            bisherigerName: ausEditor ? _sitzung.elementName : null,
            altesFeld: (html) => aufgabeAusElement(html).aufgabentext,
            feld: aufgabe.aufgabentext,
            neu: neu,
          );
          final engine = waehleEngineStand(
            ordner: ziel,
            dateiname: '${dateinamenStammZu(aufgabe.titel)}.html',
            bisherigerName: ausEditor ? _sitzung.elementName : null,
          );
          abgabenGefaehrdet = engine.abgabenGefaehrdet;
          return PlanElementErzeuger(quellen).erzeuge(
            aufgabe,
            engineStand: engine.stand,
            aufgabentextHtml: wahl?.html,
            abgabe: waehleAbgabe(
              gewuenscht: mitAbgabe,
              ordner: ziel,
              dateiname: '${dateinamenStammZu(aufgabe.titel)}.html',
              bisherigerName: ausEditor ? _sitzung.elementName : null,
            ),
          );
        },
        zwischenablage: aufgabe.anzeige.zwischenablage == true,
        textHinweis: () => wahl?.hinweis,
        abgabenGefaehrdet: () => abgabenGefaehrdet,
        lesbarHinweis:
            'Für die Lehrkraft: Lernende können die Datei lesen, auch '
            'Musterlösung, Anforderungen und Gegenproben.',
      );
    }),
  );

  Werkzeug get lesen => Werkzeug(
    name: 'elektro_stromlaufplan_lesen',
    titel: 'Stromlaufplanaufgabe aus Frage oder Element lesen',
    beschreibung:
        'Gewinnt die vollständige Stromlaufplanaufgabe aus einer Datei zurück, '
        'die moocp gelesen hat: die XML einer STACK-Frage (frage.xml von '
        'frage_lesen, kategorie-<id>.xml von fragen_lesen) oder die '
        'HTML-Datei eines Elements aus dateien/ (etwa von aktivitaet_lesen). '
        'Nimm es, um eine Stromlaufplanaufgabe zu bewerten oder zu '
        'reparieren, die in Moodle steht und als JSON durch dich gehen soll. '
        'Zum Ändern nimm elektro_stromlaufplan_editor mit datei: Dann geht die '
        'Aufgabe nicht durch dich. Antwort: die Stromlaufplanaufgabe als '
        'JSON-Text. Nur Dateien im Arbeitsordner von moocp. Ändert nichts.',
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
      final datei = textParameter(aufruf.argumente, 'datei');
      if (datei == null) throw const FormatFehler('datei fehlt.');
      final pfad = arbeitsordner.vorhandeneDatei(datei);
      final (art, aufgabe) = _leseAufgabeDatei(pfad);
      return Antwort.text(
        'Die Stromlaufplanaufgabe „${aufgabe.titel ?? ''}“ ist aus dem '
        'Einsatzort ${art.bezeichnung} gelesen.\n'
        '${_textHinweis(pfad, art, aufgabe)}'
        '${_engineZeilen(pfad, art)}\n'
        'Stromlaufplanaufgabe (JSON):\n${jsonEncode(aufgabe.alsJson())}',
      );
    }),
  );

  /// Die Aufgabe aus dem Parameter `aufgabe`; fehlt er, die fertige Aufgabe des
  /// Editors: bei einer neuen Aufgabe direkt, bei einer geänderten bestehenden
  /// (Editor mit `datei` oder `aufgabe` geöffnet), wenn das Plugin sie nach
  /// „Fertig“ geprüft hat (siehe [_fertigGegenAusgangsstand]). Wirft
  /// [FormatFehler] oder [Anleitung].
  Future<Stromlaufplanaufgabe> _aufgabeOderFertige(
    Werkzeugaufruf aufruf,
  ) async {
    final angegeben = aufruf.argumente['aufgabe'];
    if (angegeben != null) {
      if (angegeben is Map) {
        _keineLogikaufgabe(angegeben.cast<String, Object?>());
      }
      return Stromlaufplanaufgabe.ausJson(JsonObjekt.von(angegeben, 'aufgabe'));
    }
    const ausweg = ' Gib stattdessen „aufgabe“ an.';
    switch ((await _planEditor).lies()) {
      case PlanEditorFertig(ausgangsstand: final _?):
        final geprueft = _sitzung.gepruefteAufgabe;
        if (geprueft != null) return geprueft;
        throw const Anleitung(
          'Ohne „aufgabe“ nimmt das Werkzeug die fertige Aufgabe aus dem '
          'Editor, aber sie ist nicht geprüft oder die Prüfung hat '
          'Meldungen: Lies mit elektro_stromlaufplan_editor_lesen (das Plugin '
          'prüft dabei) und behebe, was die Antwort nennt.$ausweg',
        );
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

  /// Lehnt eine Vorgabe oder Musterlösung in [quelle] ab, die der Editor nicht
  /// laden kann ([Anleitung] mit [folge] und den Sätzen des Editors): Sonst
  /// meldete das Werkzeug Erfolg, und die Seite zeigte nur einen Startfehler.
  Future<void> _verlangeLadbar(
    Map<String, Object?>? quelle,
    String folge,
  ) async {
    if (quelle == null) return;
    Stromlaufplan? plan(String schluessel) {
      final wert = quelle[schluessel];
      return wert == null
          ? null
          : Stromlaufplan.ausJson(JsonObjekt.von(wert, schluessel));
    }

    final vorgabe = plan('ausgangsstellung');
    final muster = plan('musterloesung');
    final probleme = await _mitKern(
      (kern) =>
          PlanBewertung(kern).editorProbleme(vorgabe: vorgabe, muster: muster),
    );
    if (probleme.isEmpty) return;
    throw Anleitung(
      [
        '$folge: Der Editor kann den Stand nicht laden.',
        for (final m in probleme) '- $m',
      ].join('\n'),
    );
  }

  /// Lehnt eine Aufgabe mit Mängeln ab ([verlangeOhneMaengel]). Hat das Plugin
  /// genau diese Aufgabe nach „Fertig“ schon geprüft, entfällt die zweite
  /// Prüfung.
  Future<void> _verlangeGepruefte(Stromlaufplanaufgabe aufgabe) async {
    if (identical(aufgabe, _sitzung.gepruefteAufgabe)) return;
    final meldungen = await _mitKern(
      (kern) => PlanBewertung(kern).pruefeAufgabe(aufgabe),
    );
    verlangeOhneMaengel(
      meldungen,
      pruefwerkzeug: 'elektro_stromlaufplan_pruefen',
    );
  }

  /// Prüft [aufgabe] wie `elektro_stromlaufplan_pruefen`: die Meldungen, die
  /// Hinweise und die Tatsachen (auch die Punkte der Teillösungen), je Satz ein
  /// Eintrag.
  Future<(List<String>, List<String>, List<String>)> _pruefeMitSchema(
    Stromlaufplanaufgabe aufgabe,
  ) => _mitKern((kern) {
    final bewertung = PlanBewertung(kern);
    final tatsachen = bewertung.tatsachen(aufgabe);
    final teile = planTeilloesungenText(bewertung.teilloesungen(aufgabe));
    final (:maengel, :hinweise) = bewertung.pruefeMitHinweisen(aufgabe);
    return (
      maengel,
      hinweise,
      [...tatsachen, teile]..removeWhere((t) => t.isEmpty),
    );
  });

  /// Die Antwort von `elektro_stromlaufplan_editor_lesen` nach „Fertig“, wenn
  /// der Editor mit einer bestehenden Aufgabe ([ausgangsstand]) geöffnet
  /// wurde: Das Plugin ordnet die Änderung ein und prüft sie; eine geänderte
  /// Musterlösung vergleicht es im Verhalten mit der bisherigen. Nur wenn sich
  /// Form oder Schaltung geändert haben, die Prüfung ohne Meldung ist und die
  /// Musterlösung sich gleich verhält, kommt die kurze Antwort ohne JSON, und
  /// die fertige Aufgabe darf `elektro_stromlaufplan_frage` und
  /// `elektro_stromlaufplan_element` ohne `aufgabe` nehmen.
  Future<Antwort> _fertigGegenAusgangsstand(
    Map<String, Object?> fertig,
    Stromlaufplanaufgabe ausgangsstand,
  ) async {
    final aufgabe = Stromlaufplanaufgabe.ausJson(
      JsonObjekt.von(fertig, 'Aufgabe'),
    );
    // Der Vergleich der Musterlösungen lohnt erst, wenn die Prüfung nichts
    // meldet: Sonst muss die KI ohnehin eingreifen. Mit anderen
    // Betriebsmitteln gibt es nichts zu vergleichen.
    final (aenderung, meldungen, hinweise, fakten, vergleich) = await _mitKern((
      kern,
    ) {
      final aenderung = ordnePlanAenderungEin(kern, ausgangsstand, aufgabe);
      final bewertung = PlanBewertung(kern);
      final (maengel: meldungen, :hinweise) = bewertung.pruefeMitHinweisen(
        aufgabe,
      );
      final tatsachen = bewertung.tatsachen(aufgabe);
      final teile = planTeilloesungenText(bewertung.teilloesungen(aufgabe));
      final alt = ausgangsstand.musterloesung;
      final neu = aufgabe.musterloesung;
      final vergleich =
          meldungen.isEmpty &&
              aenderung is PlanSchaltungGeaendert &&
              aenderung.musterloesungGeaendert
          ? alt == null || neu == null
                ? const PlanVerhaltenUnbestimmt(
                    'Eine der beiden Fassungen hat keine Musterlösung.',
                  )
                : kern.vergleiche(aufgabe, alt, neu)
          : null;
      return (
        aenderung,
        meldungen,
        hinweise,
        [...tatsachen, teile]..removeWhere((t) => t.isEmpty),
        vergleich,
      );
    });
    const kopf = 'Die Lehrkraft hat den Editor mit „Fertig“ geschlossen.';
    final anzahl = aufgabe.anforderungen.length;

    final musterloesungOk =
        vergleich == null || vergleich is PlanVerhaltenGleich;
    if (aenderung is! PlanBetriebsmittelGeaendert &&
        meldungen.isEmpty &&
        musterloesungOk) {
      _sitzung.gepruefteAufgabe = aufgabe;
      return Antwort.text(
        [
          kopf,
          switch (aenderung) {
            PlanNurForm() =>
              'Geändert haben sich nur Titel, Aufgabentext, Texte, Anzeige, '
                  'freie Texte oder der Versatz von Beschriftungen; Vorgabe '
                  'und Musterlösung sind für die Bewertung gleich.',
            PlanSchaltungGeaendert(musterloesungGeaendert: true) =>
              'Die Musterlösung ist anders gebaut oder gelegt, verhält sich '
                  'aber gleich: Bei jeder Folge von Betätigungen zeigt sie '
                  'dasselbe wie die bisherige. Die Betriebsmittel sind '
                  'gleich, die Prüfung ist in Ordnung (die Musterlösung '
                  'erfüllt weiter alle $anzahl Anforderungen).',
            _ =>
              'Vorgabe, Beschriftungsstufen, Sperre der Vorgabe, Anlaufschutz '
                  'oder Anforderungen haben sich geändert, die Musterlösung '
                  'ist unverändert; die Betriebsmittel sind gleich. Die '
                  'Prüfung ist in Ordnung (die Musterlösung erfüllt weiter '
                  'alle $anzahl Anforderungen).',
          },
          if (aenderung.anforderungenGeaendert)
            'Die Anforderungen sind gegenüber dem Ausgangsstand geändert; '
                'lege der Lehrkraft die Änderung in Worten vor.'
          else
            'Die Anforderungen sind unverändert und gelten weiter.',
          if (aenderung.gegenprobenGeaendert)
            'Die Gegenproben sind geändert: Bewerte sie neu mit '
                'elektro_stromlaufplan_bewerten gegen die Anforderungen.'
          else
            'Die Gegenproben sind unverändert und gelten weiter.',
          'Als Nächstes, nach Zustimmung der Lehrkraft (siehe Skill): '
              'elektro_stromlaufplan_frage oder elektro_stromlaufplan_element '
              'ohne „aufgabe“ (bei einer Frage aus der XML und einem Element '
              'aus dateien/ auch ohne „vorlage“ bzw. „ordner“).',
          ...hinweisZeilen(hinweise),
          ...fakten,
        ].join('\n'),
      );
    }

    return Antwort.text(
      [
        kopf,
        if (aenderung is PlanBetriebsmittelGeaendert) ...[
          'Betriebsmittel haben sich gegenüber dem Ausgangsstand geändert '
              '(Kennzeichen, Art oder Sollzeit). Die Anforderungen, die ein '
              'geändertes oder weggefallenes Betriebsmittel ansprechen, sieh '
              'sie neu durch und lege sie der Lehrkraft vor:',
          if (aenderung.betroffeneAnforderungen.isEmpty) '- keine',
          for (final a in aenderung.betroffeneAnforderungen)
            '- ${a.id}: '
                '${a.art == artZeitablauf ? 'Zeitablauf' : a.ausdruck}',
        ] else if (meldungen.isNotEmpty)
          'Der Plan oder die Anforderungen haben sich geändert, aber die '
              'Prüfung meldet etwas:',
        ?switch (vergleich) {
          PlanVerhaltenVerschieden() =>
            'Die neue Musterlösung verhält sich anders als die bisherige. '
                'Kürzester Ablauf, nach dem sie sich unterscheiden: '
                '${vergleich.folge.join(' → ')}. Danach zeigt die bisherige '
                'Musterlösung: ${vergleich.alt}; die neue: ${vergleich.neu}. '
                'Unterschiede: ${vergleich.unterschiede.join('; ')}. Die '
                'bisherigen Anforderungen prüfen dieses Verhalten nicht: '
                'Lernende ohne es bekommen weiter volle Punkte. Lege es der '
                'Lehrkraft in Worten vor und ergänze mit ihr die '
                'Anforderungen, die es prüfen (oder ändere die Musterlösung '
                'zurück).',
          PlanVerhaltenUnbestimmt(:final grund) =>
            'Ob sich die Musterlösung gleich verhält wie die bisherige, '
                'ließ sich nicht entscheiden: $grund Sieh die Änderung mit '
                'der Lehrkraft durch und prüfe, ob die Anforderungen noch '
                'genügen.',
          _ => null,
        },
        if (meldungen.isNotEmpty) ...[
          'Die Prüfung meldet ${meldungen.length} '
              '${meldungen.length == 1 ? 'Mangel' : 'Mängel'}:',
          for (final m in meldungen) '- $m',
        ],
        ...hinweisZeilen(hinweise),
        if (aenderung.gegenprobenGeaendert)
          'Die Gegenproben sind geändert: Bewerte sie neu mit '
              'elektro_stromlaufplan_bewerten.',
        'Passe die Anforderungen an, prüfe mit elektro_stromlaufplan_pruefen '
            'und gib die Aufgabe dann als „aufgabe“ an '
            'elektro_stromlaufplan_frage oder elektro_stromlaufplan_element.',
        ...fakten,
        'Stromlaufplanaufgabe (JSON):',
        jsonEncode(fertig),
      ].join('\n'),
    );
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

const _logikHinweis =
    'Das ist eine Logikaufgabe (Verknüpfungssteuerung im Stil von LOGO!), '
    'keine Stromlaufplanaufgabe. Nimm dafür die Werkzeuge elektro_logik_… '
    '(Skill elektro-logikaufgabe).';

/// Kennungen einer Logikaufgabe in Frage und Element.
const _logikMarke = 'ELEKTRO_LOGIKAUFGABE';
const _logikBlock = 'elektro-logikaufgabe';

/// [json], wenn es keine Logikaufgabe ist; sonst eine [Anleitung] mit dem
/// Hinweis auf die richtigen Werkzeuge. Logikaufgaben haben `eingaenge` und
/// `ausgaenge`, Stromlaufplanaufgaben nie.
Map<String, Object?>? _keineLogikaufgabe(Map<String, Object?>? json) {
  if (json != null &&
      (json.containsKey('eingaenge') || json.containsKey('ausgaenge'))) {
    throw const Anleitung(_logikHinweis);
  }
  return json;
}

/// Lehnt die Moodle-XML [xml] ab, wenn sie nur Logikaufgaben enthält. Eine
/// Kategorie darf beide Aufgabenarten enthalten, die eigene geht vor.
void _verlangeStromlaufplanfrage(String xml) {
  if (xml.contains(_logikMarke) && planFragenAusStackXml(xml).isEmpty) {
    throw const Anleitung(_logikHinweis);
  }
}

/// Der Einsatzort, aus dem eine Stromlaufplanaufgabe gelesen wurde.
enum _Einsatzort {
  frage('STACK-Frage'),
  element('Element');

  const _Einsatzort(this.bezeichnung);

  final String bezeichnung;
}

/// Liest die Aufgabe aus der Datei [pfad] (XML einer STACK-Frage oder HTML eines
/// Elements); wirft [FormatFehler].
(_Einsatzort, Stromlaufplanaufgabe) _leseAufgabeDatei(String pfad) {
  final inhalt = File(pfad).readAsStringSync();
  final endung = p.extension(pfad).toLowerCase();
  if (endung == '.xml') {
    _verlangeStromlaufplanfrage(inhalt);
  } else if (inhalt.contains(_logikMarke) || inhalt.contains(_logikBlock)) {
    throw const Anleitung(_logikHinweis);
  }
  return switch (endung) {
    '.xml' => (_Einsatzort.frage, aufgabeAusStackXml(inhalt)),
    '.html' || '.htm' => (_Einsatzort.element, aufgabeAusElement(inhalt)),
    _ => throw FormatFehler(
      '„${p.basename(pfad)}“ ist weder eine XML-Datei (STACK-Frage) noch eine '
      'HTML-Datei (Element).',
    ),
  };
}

/// Der Hinweis zur Engine der Aufgabe in der Datei [pfad], als eigener Absatz
/// hinter dem zum Text; leer, wenn es nichts zu sagen gibt.
String _engineZeilen(String pfad, _Einsatzort art) {
  final inhalt = File(pfad).readAsStringSync();
  final hinweis = engineHinweis(
    () => switch (art) {
      _Einsatzort.frage => engineStandAusStackXml(inhalt),
      _Einsatzort.element => EngineStand.ausElement(inhalt),
    },
    neu: (e) => e.neuStromlaufplan,
  );
  return hinweis == null ? '' : '\n$hinweis';
}

/// Was zum Text über dem Editor in Moodle zu sagen ist, wenn [aufgabe] aus der
/// Datei [pfad] gelesen wurde.
String _textHinweis(
  String pfad,
  _Einsatzort art,
  Stromlaufplanaufgabe aufgabe,
) => switch (art) {
  _Einsatzort.frage => frageLeseHinweis(
    frageTextAusStackXml(File(pfad).readAsStringSync()),
    aufgabe.aufgabentext,
    'elektro_stromlaufplan_frage',
  ),
  _Einsatzort.element => elementLeseHinweis(pfad, aufgabe.aufgabentext),
};

/// Was das Plugin zum offenen Editor weiß, das die Werkzeuge danach brauchen:
/// die Datei, aus der er geöffnet wurde, und die fertige Aufgabe, nachdem das
/// Plugin sie geprüft hat.
final class _Sitzung {
  _Sitzung({this.xmlDatei, this.elementOrdner, this.elementName});

  /// Aus der [datei] eines Einsatzorts: Eine XML ist die Vorlage für die neue
  /// Version der Frage, der Ordner mit `dateien/<name>.html` das Ziel für das
  /// Element.
  factory _Sitzung.ausDatei(String datei, _Einsatzort art) => switch (art) {
    _Einsatzort.frage => _Sitzung(xmlDatei: datei),
    _Einsatzort.element => _Sitzung(
      elementOrdner: p.basename(p.dirname(datei)) == 'dateien'
          ? p.dirname(p.dirname(datei))
          : null,
      elementName: p.basename(datei),
    ),
  };

  final String? xmlDatei;
  final String? elementOrdner;
  final String? elementName;

  /// Die fertige Aufgabe, wenn die Prüfung nach „Fertig“ in Ordnung war.
  Stromlaufplanaufgabe? gepruefteAufgabe;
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
