import 'dart:convert';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show JsonSchema;
import 'package:path/path.dart' as p;

import '../../../core/mcp/arbeitsordner.dart';
import '../../../core/mcp/lebenszyklus.dart';
import '../../../core/mcp/werkzeug.dart';
import '../../../core/web/browser_oeffner.dart';
import '../../../core/web/editor_dienst.dart';
import '../../../core/web/editor_ergebnis.dart';
import '../data/element_datei.dart';
import '../data/js_pruefkern.dart';
import '../data/logik_editor.dart';
import '../data/stack_frage.dart';
import '../data/web_ordner.dart';
import '../domain/aenderung.dart';
import '../domain/bewertung.dart';
import '../domain/bewertung_pruefen.dart';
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
final class LogikWerkzeuge implements Lebenszyklus {
  /// [webOrdner] (`web/`) und [browser] ersetzt ein Test; ohne Angabe sucht das
  /// Plugin `web/` neben dem Programm und öffnet den Standardbrowser.
  LogikWerkzeuge({this._webOrdner, this._browser});

  final Directory? _webOrdner;
  final BrowserOeffner? _browser;

  Future<Directory> _web() async => _webOrdner ?? await findeWebOrdner();

  // Ein Dienst für alle Aufrufe: Es ist höchstens ein Editor offen. Erst der
  // erste Aufruf legt ihn an; [profilEndet] und [appEndet] sollen nicht allein
  // dafür den Webordner suchen.
  Future<LogikEditor>? _editorFuture;

  Future<LogikEditor> get _logikEditor => _editorFuture ??= _web().then(
    (web) => LogikEditor(EditorDienst(webOrdner: web, browser: _browser)),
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
  Future<LogikEditor?> _bisherigerEditor() async {
    final future = _editorFuture;
    if (future == null) return null;
    try {
      return await future;
    } on Object {
      return null;
    }
  }

  /// Was das Plugin zum offenen Editor weiß; ein neuer Editor ersetzt es.
  _Sitzung _sitzung = _Sitzung();

  List<Werkzeug> get alle => [
    editor,
    editorLesen,
    editorAendern,
    bewertungPruefen,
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
        'schreibst) und um eine bestehende zu ändern: Gib dafür „datei“ an, '
        'die Datei, die moocp von der Frage oder dem Element gelesen hat '
        '(frage_lesen, aktivitaet_lesen); das Plugin liest die Logikaufgabe '
        'selbst, sie geht nicht durch dich. Ablauf: '
        '1. Öffne den Editor und sprich mit der Lehrkraft weiter, sie baut '
        'inzwischen. 2. Mit elektro_logik_editor_lesen siehst du, was sie '
        'gebaut hat; mit elektro_logik_editor_aendern baust du auf ihren '
        'Wunsch selbst etwas ein, sie sieht es sofort und kann es mit Strg+Z '
        'zurücknehmen. 3. Sagt die Lehrkraft, sie sei fertig, lies mit '
        'elektro_logik_editor_lesen; hat sie „Fertig – an die KI geben“ noch '
        'nicht gedrückt, bitte sie darum, erst dann gibt das Lesen die fertige '
        'Logikaufgabe. Danach bei einer neuen Logikaufgabe: Anforderungen mit '
        'der Lehrkraft klären, mit elektro_logik_pruefen prüfen, dann '
        'elektro_logik_frage oder elektro_logik_element. Bei einer geänderten '
        '(datei oder aufgabe) ordnet das Plugin die Änderung selbst ein und '
        'sagt in der Antwort von elektro_logik_editor_lesen, wie es '
        'weitergeht. Höchstens ein Editor ist offen; ein neuer Aufruf beendet '
        'den offenen ohne Stand. Anforderungen, Gegenproben, Anlaufschutz und '
        'alle anderen Felder, die der Editor nicht bearbeitet, bleiben aus '
        'deiner Eingabe erhalten. Gib höchstens eines von datei, aufgabe und '
        'entwurf an; ohne alle drei öffnet sich ein leerer Editor.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'datei': JsonSchema.string(
          description:
              'Eine bestehende Logikaufgabe zum Ändern: Pfad der Datei im '
              'Arbeitsordner, die moocp gelesen hat (.xml: STACK-Frage, .html: '
              'Element). Der Normalfall beim Ändern.',
        ),
        'aufgabe': JsonSchema.object(
          description:
              'Eine bestehende Logikaufgabe zum Ändern, wenn du sie schon als '
              'JSON hast. $_aufgabeBeschreibung',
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
      final dateiArgument = aufruf.argumente['datei'];
      final datei = dateiArgument is String && dateiArgument.isNotEmpty
          ? dateiArgument
          : null;
      if ([aufgabe, entwurf, datei].nonNulls.length > 1) {
        return const Antwort.fehler(
          'Gib höchstens eines von „datei“, „aufgabe“ und „entwurf“ an, nicht '
          'beide oder alle.',
        );
      }
      var quelle = aufgabe ?? entwurf;
      Logikaufgabe? ausgangsstand;
      var sitzung = _Sitzung();
      var herkunft = '';
      if (datei != null) {
        final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
        final pfad = arbeitsordner.vorhandeneDatei(datei);
        final (art, gelesen) = _leseAufgabeDatei(pfad);
        ausgangsstand = gelesen;
        quelle = gelesen.alsJson();
        sitzung = _Sitzung.ausDatei(pfad, art);
        herkunft =
            ' mit der Logikaufgabe „${gelesen.titel ?? ''}“ aus dem '
            'Einsatzort ${art.bezeichnung}';
      } else if (aufgabe != null) {
        ausgangsstand = Logikaufgabe.ausJson(
          JsonObjekt.von(aufgabe, 'aufgabe'),
        );
      }
      _sitzung = sitzung;
      try {
        await (await _logikEditor).oeffne(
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
        '(Standnummer 0) und bleibt offen. Sprich mit der Lehrkraft weiter. '
        'Was sie gebaut hat, zeigt elektro_logik_editor_lesen; selbst ändern '
        'kannst du mit elektro_logik_editor_aendern. Sagt die Lehrkraft, sie '
        'sei fertig, lies mit elektro_logik_editor_lesen; ohne „Fertig – an die '
        'KI geben“ gibt es noch keine fertige Logikaufgabe.',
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
        'der Editor nicht bearbeitet, bleiben aus deiner Eingabe erhalten. Hast '
        'du den Editor mit einer bestehenden Logikaufgabe geöffnet (datei oder '
        'aufgabe), ordnet das Plugin die Änderung gegen sie ein und prüft sie '
        'selbst; eine umgebaute Musterlösung vergleicht es im Verhalten mit der '
        'bisherigen: Hat sich nur die Form oder die Schaltung geändert, ist die '
        'Prüfung in Ordnung und verhält sich die Musterlösung gleich, kommt eine '
        'kurze Antwort ohne JSON, und '
        'elektro_logik_frage oder elektro_logik_element erzeugen danach ohne '
        'aufgabe. Sonst (Ein- oder Ausgänge geändert, Meldungen, neues Verhalten '
        'der Musterlösung) nennt die Antwort die betroffenen Anforderungen, die '
        'Meldungen oder die kürzeste Folge, nach der sich die Ausgänge '
        'unterscheiden, und gibt die '
        'Logikaufgabe als JSON: Passe die Anforderungen an. Hat sie abgebrochen: das steht in '
        'der Antwort. Ruf es auf, wenn du wissen willst, was die Lehrkraft '
        'gebaut hat, vor jeder Änderung mit elektro_logik_editor_aendern und '
        'immer, wenn die Lehrkraft sagt, sie sei fertig. Ist „Fertig“ noch '
        'nicht gedrückt, bitte die Lehrkraft darum. Die fertige Logikaufgabe '
        'bleibt lesbar, bis du einen neuen Editor öffnest. Nach '
        'elektro_logik_bewertung_pruefen meldet es, wie viele Lösungen noch '
        'kein Urteil haben, und nach „Fertig“ je Lösung Punkte, Soll-Punkte und '
        'Begründung der Lehrkraft. Ändert nichts.',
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
        case LogikEditorGeschlossen():
          return const Antwort.text(_editorGeschlossen);
        case final LogikBewertungPruefenOffen offen:
          return _bewertungOffen(offen);
        case LogikBewertungPruefenFertig(:final ergebnis):
          return _bewertungFertig(ergebnis);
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
        case LogikEditorFertig(
          :final aufgabe,
          ausgangsstand: final ausgangsstand?,
        ):
          return _fertigGegenAusgangsstand(aufgabe, ausgangsstand);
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
      if ((await _logikEditor).istBewertungPruefen) {
        return const Antwort.fehler(
          'Der Editor ist im Modus „Bewertung prüfen“: Die Lehrkraft sieht '
          'Probelösungen durch, du kannst ihn nicht ändern. Warte auf „Fertig“ '
          'und lies mit elektro_logik_editor_lesen.',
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
        EditorAenderungGeschlossen() => const Antwort.fehler(
          _editorGeschlossen,
        ),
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

  static const _editorGeschlossen =
      'Der Editor ist beendet: moocp hat das Instanzprofil abgemeldet oder das '
      'Plugin dort ausgeschaltet, oder moocp endet. Der Stand der Lehrkraft ist '
      'nicht bei dir angekommen. Öffne bei Bedarf mit elektro_logik_editor '
      'einen neuen Editor.';

  static const _keinEditor = Antwort.fehler(
    'Es ist kein Editor offen. Öffne einen mit elektro_logik_editor (leer, mit '
    'entwurf oder mit aufgabe).',
  );

  Werkzeug get bewertungPruefen => Werkzeug(
    name: 'elektro_logik_bewertung_pruefen',
    titel: 'Bewertung an Probelösungen prüfen',
    beschreibung:
        'Öffnet im Browser der Lehrkraft den Modus „Bewertung prüfen“ des '
        'Editors und kehrt sofort zurück; der Editor bleibt offen. Das Plugin '
        '(nicht du) erzeugt aus der Musterlösung höchstens fünf Probelösungen '
        '(Teillösungen und Einzelfehler). Die Lehrkraft sieht jede mit Schaltung, '
        'Simulation und der Bewertung nach deinen Anforderungen, gibt ein Urteil '
        '(„Punkte passen“ oder „Sollte N Punkte bekommen“, mit Grund) und kann '
        'eigene Lösungen ausprobieren. So merkt sie, wenn das Schema eine '
        'unfertige Lösung zu hoch oder zu niedrig bewertet, was die Tabelle '
        'der Anforderungen in Worten nie zeigt. Nimm es nach '
        'elektro_logik_pruefen (in Ordnung), sobald Anforderungen, Punkte oder '
        'das Verhalten der Musterlösung neu oder geändert sind (bei einer '
        'Änderung nur der Form nicht). Ohne aufgabe gilt die fertige, geprüfte '
        'Logikaufgabe des Editors. Ablauf: 1. Öffne den Modus und sag der '
        'Lehrkraft, was sie tun soll: jede Lösung durchsehen, Urteil geben, '
        '„Fertig – an die KI geben“ (geht erst, wenn jede Lösung ein Urteil '
        'hat). 2. Lies mit elektro_logik_editor_lesen; vorher bitte die '
        'Lehrkraft um „Fertig“. 3. Weicht ein Urteil ab, besprich jede '
        'Abweichung mit ihr (Lösung, angerechnete Anforderungen, Soll-Punkte, '
        'was gemeint ist), schlage die Änderung am Schema in Worten vor und '
        'warte auf das Ja. 4. Ändere die Logikaufgabe, prüfe sie mit '
        'elektro_logik_pruefen und öffne diesen Modus noch einmal mit der '
        'geänderten Logikaufgabe: Die Urteile stehen darin als Gegenproben mit '
        'punkte (nichts davon entfernen). Lösungen, deren Punkte sich geändert '
        'haben oder nicht dem Soll entsprechen, sind dann wieder offen. '
        'Wiederhole, bis alle Urteile passen. elektro_logik_editor_aendern gilt '
        'für diesen Editor nicht; ein neuer Aufruf eines Editors beendet ihn '
        'ohne Ergebnis.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Optional: die fertige Logikaufgabe mit Musterlösung und '
              'Anforderungen. Beim erneuten Aufruf die geänderte aus der '
              'Antwort von elektro_logik_editor_lesen samt ihren Gegenproben '
              'mit punkte. Ohne Angabe die fertige Logikaufgabe aus dem Editor '
              '(siehe oben). $_aufgabeBeschreibung',
          additionalProperties: true,
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final roh = _objektOderNull(aufruf.argumente['aufgabe']);
      final Logikaufgabe aufgabe;
      final Map<String, Object?> json;
      if (roh != null) {
        aufgabe = _aufgabe(aufruf);
        json = roh;
      } else {
        final geprueft = _sitzung.gepruefteAufgabe;
        if (geprueft == null) {
          throw const _Anleitung(
            'Ohne „aufgabe“ nimmt das Werkzeug die fertige Logikaufgabe aus '
            'dem Editor, aber es gibt keine geprüfte: Lies zuerst mit '
            'elektro_logik_editor_lesen. Oder gib „aufgabe“ an (vorher mit '
            'elektro_logik_pruefen prüfen).',
          );
        }
        aufgabe = geprueft;
        json = geprueft.alsJson();
      }
      if (aufgabe.musterloesung == null || aufgabe.anforderungen.isEmpty) {
        throw const _Anleitung(
          'Die Logikaufgabe braucht eine Musterlösung und Anforderungen: Die '
          'Probelösungen entstehen aus der Musterlösung und werden nach den '
          'Anforderungen bewertet.',
        );
      }
      // Gegenproben mit Soll-Punkten sind beim erneuten Öffnen die Urteile von
      // früher; dass sie noch andere Punkte bekommen, ist der Grund für den
      // neuen Durchgang und keine Meldung.
      final ohneUrteile = aufgabe.alsJson()
        ..['gegenproben'] = [
          for (final g in aufgabe.gegenproben)
            if (g.punkte == null) g.alsJson(),
        ];
      final meldungen = await _pruefeAufgabe(
        Logikaufgabe.ausJson(JsonObjekt.von(ohneUrteile, 'aufgabe')),
      );
      if (meldungen.isNotEmpty) {
        throw _Anleitung(
          'Die Prüfung der Logikaufgabe meldet noch '
          '${meldungen.length} ${meldungen.length == 1 ? 'Punkt' : 'Punkte'}: '
          '${meldungen.join(' ')} Behebe sie und prüfe mit '
          'elektro_logik_pruefen; erst dann lohnt der Blick auf '
          'Probelösungen.',
        );
      }
      _sitzung.gepruefteAufgabe = null;
      try {
        await (await _logikEditor).oeffneBewertungPruefen(
          json,
          profil: aufruf.profil,
        );
      } on BrowserFehler catch (f) {
        return Antwort.fehler(
          'Der Editor ließ sich nicht öffnen: ${f.meldung} Die Lehrkraft '
          'braucht einen Standardbrowser auf diesem Rechner.',
        );
      }
      final urteile = aufgabe.gegenproben.where((g) => g.punkte != null).length;
      return Antwort.text(
        [
          'Der Editor ist im Modus „Bewertung prüfen“ im Browser der Lehrkraft '
              'geöffnet und bleibt offen. Das Plugin berechnet die Probelösungen '
              'dort (bei einer großen Aufgabe dauert es einige Sekunden).',
          if (urteile > 0)
            'Die $urteile Gegenproben mit Soll-Punkten sind Lösungen mit '
                'Urteil von früher; ihr Urteil bleibt nur, wenn sich ihre Punkte '
                'nicht geändert haben und zum Soll passen.',
          'Sag der Lehrkraft: Jede Lösung durchsehen (◀ ▶, Bild auf/ab), unter '
              'der Bewertung „Punkte passen“ oder „Sollte … Punkte bekommen“ '
              'wählen, bei Bedarf eigene Lösungen hinzufügen, dann „Fertig – an '
              'die KI geben“. Danach lies mit elektro_logik_editor_lesen.',
        ].join('\n'),
      );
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
      final meldungen = await _pruefeAufgabe(aufgabe);
      if (meldungen.isEmpty) {
        final hoechst = aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte);
        return Antwort.text(
          [
            'Die Logikaufgabe „${aufgabe.titel ?? ''}“ ist in Ordnung '
                '($hoechst Punkte). Als Nächstes: elektro_logik_frage für einen '
                'Test oder elektro_logik_element für eine Seite.',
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
        'verletzten mit kürzestem Gegenbeispiel (Eingänge, Ablauf in Worten), '
        'dazu ein Einzelfehler, wenn die Schaltung nach einer einzigen '
        'Änderung die volle Punktzahl erreicht. Eine Schaltung, die nicht '
        'zur Aufgabe passt, wird mit dem Grund gemeldet. Ändert nichts und '
        'liest nichts aus Moodle.',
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
        'abgabe': JsonSchema.boolean(
          defaultValue: false,
          description:
              '`true`, wenn die Schaltung die Lösung einer oder eines '
              'Lernenden ist: Ein- und Ausgänge, die die Aufgabe nicht hat, '
              'sind dann erlaubt und werden wie in der Testfrage bewertet. '
              'Ohne den Parameter ist so eine Schaltung ein Fehler.',
        ),
      },
      required: ['aufgabe', 'schaltung'],
    ),
    aufruf: (aufruf) => _melde(() async {
      final aufgabe = _aufgabe(aufruf);
      final schaltung = Schaltung.ausJson(
        JsonObjekt.von(aufruf.argumente['schaltung'], 'schaltung'),
      );
      final abgabe =
          JsonObjekt.von(
            aufruf.argumente,
            '',
          ).wahrheitswertOderNull('abgabe') ??
          false;
      final bericht = await _mitKern(
        (kern) =>
            Bewertung(kern)
                .bewerte(aufgabe, [schaltung], abgabe: abgabe)
                .single,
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
        'zurückgewinnen. Vorher elektro_logik_pruefen. Ohne aufgabe nimmt es die '
        'fertige Logikaufgabe aus dem Editor, wenn elektro_logik_editor_lesen '
        'sie nach „Fertig“ geprüft und für in Ordnung befunden hat; war die '
        'Quelle eine STACK-Frage (datei), ist sie dann auch die Vorlage und '
        'das Ergebnis die nächste Version der Frage. Vorlage: für eine neue '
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
              'Optional: die Logikaufgabe. Ohne Angabe die fertige '
              'Logikaufgabe aus dem Editor (siehe oben). '
              '$_aufgabeBeschreibung',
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
              'Optional: Aufgabentext als HTML über dem Editor; ohne Angabe '
              'der aufgabentext der Logikaufgabe als ein Absatz.',
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final ausEditor = aufruf.argumente['aufgabe'] == null;
      final aufgabe = await _aufgabeOderFertige(aufruf);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final vorlageArgument = aufruf.argumente['vorlage'];
      final String vorlagePfad;
      if (vorlageArgument is String && vorlageArgument.isNotEmpty) {
        vorlagePfad = arbeitsordner.vorhandeneDatei(vorlageArgument);
      } else {
        final xmlDatei = ausEditor ? _sitzung.xmlDatei : null;
        if (xmlDatei == null) {
          throw const _Anleitung(
            'vorlage fehlt: Nenne die Datei von stack_xml (neue Frage) oder '
            'die von moocp gelesene XML der Frage (neue Version). Nur ohne '
            'aufgabe nach dem Öffnen des Editors mit der XML einer Frage '
            '(datei) ist sie diese XML.',
          );
        }
        vorlagePfad = xmlDatei;
      }
      final vorlage = File(vorlagePfad).readAsStringSync();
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
        'elektro_logik_pruefen. Ohne aufgabe nimmt es die fertige '
        'Logikaufgabe aus dem Editor, wenn elektro_logik_editor_lesen sie nach '
        '„Fertig“ geprüft und für in Ordnung befunden hat; war die Quelle ein '
        'Element (datei in dateien/ eines Ordners), ist dessen Ordner dann das '
        'Ziel. Ein Element ist für Lernende lesbar, auch '
        'Musterlösung und Anforderungen: Sag das der Lehrkraft; für eine '
        'Bewertung nimm eine STACK-Frage (elektro_logik_frage). Antwort: Pfade '
        'der Dateien (HTML und die SVG-Bilder der Papierfassung) und der '
        'Ausschnitt (Rahmen und Papierfassung für den Druck); danach moocp (aktivitaet_anlegen oder '
        'aendern) mit dem Ausschnitt im Text. Eine Datei gleichen Namens wird '
        'ersetzt.',
    wirkung: Wirkung.schreibend,
    eingabe: JsonSchema.object(
      properties: {
        'aufgabe': JsonSchema.object(
          description:
              'Optional: die Logikaufgabe. Ohne Angabe die fertige '
              'Logikaufgabe aus dem Editor (siehe oben). '
              '$_aufgabeBeschreibung',
          additionalProperties: true,
        ),
        'ordner': JsonSchema.string(
          description:
              'Optional: Ordner im Arbeitsordner, in dessen dateien/ die '
              'Datei kommt. Ohne aufgabe nach dem Öffnen des Editors mit einem '
              'Element (datei) dessen Ordner.',
        ),
      },
    ),
    aufruf: (aufruf) => _melde(() async {
      final ausEditor = aufruf.argumente['aufgabe'] == null;
      final aufgabe = await _aufgabeOderFertige(aufruf);
      final arbeitsordner = await Arbeitsordner.ermittle(aufruf.appZugang);
      final ordnerArgument = aufruf.argumente['ordner'];
      final String? ordner;
      final String ziel;
      if (ordnerArgument is String && ordnerArgument.isNotEmpty) {
        ziel = arbeitsordner.vorhandenerOrdner(ordnerArgument);
        ordner = arbeitsordner.fuerAntwort(ziel);
      } else if (ausEditor && _sitzung.elementOrdner != null) {
        ziel = _sitzung.elementOrdner!;
        ordner = arbeitsordner.fuerAntwort(ziel);
      } else {
        ordner = null;
        ziel = arbeitsordner.eigener;
      }
      final quellen = await StackQuellen.ausWebOrdner(await _web());
      final erzeugt = ElementErzeuger(quellen).erzeuge(aufgabe);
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
          'Das Element „${aufgabe.titel}“ liegt im Arbeitsordner von moocp, '
              'dazu die Bilder der Papierfassung (insgesamt '
              '${geschrieben.length} Dateien):\n'
              '${geschrieben.map((d) => arbeitsordner.fuerAntwort(d.path)).join('\n')}',
          'Ausschnitt für den Text der Seite, Rahmen und Papierfassung (so '
              'übernehmen, nichts ändern; die Papierfassung erscheint nur im '
              'Druck der Seite, den Lernende im Notfall brauchen):',
          erzeugt.ausschnitt,
          if (ordner != null)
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
        'Logikaufgabe zu bewerten oder zu reparieren, die in Moodle steht und '
        'als JSON durch dich gehen soll. Zum Ändern nimm elektro_logik_editor '
        'mit datei: Dann geht die Logikaufgabe nicht durch dich. Antwort: die '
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
      final (art, aufgabe) = _leseAufgabeDatei(pfad);
      return Antwort.text(
        'Die Logikaufgabe „${aufgabe.titel ?? ''}“ ist aus dem Einsatzort '
        '${art.bezeichnung} gelesen.\n'
        'Logikaufgabe (JSON):\n${jsonEncode(aufgabe.alsJson())}',
      );
    }),
  );

  /// Die Logikaufgabe aus dem Parameter `aufgabe`; fehlt er, die fertige
  /// Logikaufgabe des Editors, wenn das Plugin sie nach „Fertig“ geprüft hat
  /// (siehe [_fertigGegenAusgangsstand]). Wirft [LogikFormatFehler] oder
  /// [_Anleitung].
  Future<Logikaufgabe> _aufgabeOderFertige(Werkzeugaufruf aufruf) async {
    if (aufruf.argumente['aufgabe'] != null) return _aufgabe(aufruf);
    final geprueft = _sitzung.gepruefteAufgabe;
    if (geprueft != null) return geprueft;
    const ausweg =
        ' Gib stattdessen „aufgabe“ an (vorher mit elektro_logik_pruefen '
        'prüfen).';
    throw _Anleitung(switch ((await _logikEditor).lies()) {
      LogikEditorKeiner() ||
      LogikEditorAbgebrochen() ||
      LogikEditorGeschlossen() =>
        'Ohne „aufgabe“ nimmt das Werkzeug die fertige Logikaufgabe aus dem '
            'Editor, aber es gibt keine.$ausweg',
      LogikEditorOffen() || LogikBewertungPruefenOffen() =>
        'Ohne „aufgabe“ nimmt das Werkzeug die fertige Logikaufgabe aus dem '
            'Editor, aber die Lehrkraft hat „Fertig – an die KI geben“ noch '
            'nicht gedrückt. Bitte sie darum und lies mit '
            'elektro_logik_editor_lesen.$ausweg',
      LogikEditorFertig() || LogikBewertungPruefenFertig() =>
        'Ohne „aufgabe“ nimmt das Werkzeug die fertige Logikaufgabe aus dem '
            'Editor, aber sie ist nicht geprüft oder die Prüfung hat '
            'Meldungen: Lies mit elektro_logik_editor_lesen (das Plugin prüft '
            'dabei) und behebe, was die Antwort nennt.$ausweg',
    });
  }

  /// Prüft [aufgabe] wie `elektro_logik_pruefen` und gibt die Meldungen.
  Future<List<String>> _pruefeAufgabe(Logikaufgabe aufgabe) =>
      _mitKern((kern) => Bewertung(kern).pruefeAufgabe(aufgabe));

  /// Die Antwort von `elektro_logik_editor_lesen`, solange der Modus „Bewertung
  /// prüfen“ offen ist.
  Antwort _bewertungOffen(LogikBewertungPruefenOffen lage) {
    final gesamt = lage.gesamt;
    final offen = lage.offen;
    return Antwort.text(
      [
        'Der Modus „Bewertung prüfen“ ist noch offen: Die Lehrkraft hat „Fertig '
            '– an die KI geben“ nicht gedrückt, es gibt noch keine Urteile. '
            'Sagt sie, sie sei fertig, bitte sie darum (der Knopf geht erst, '
            'wenn jede Lösung ein Urteil hat) und lies dann noch einmal.',
        if (!lage.seiteHatGemeldet)
          'Die Seite hat sich noch nicht gemeldet (sie lädt noch).'
        else if (!lage.seiteAktiv)
          'Die Seite hat sich seit einiger Zeit nicht gemeldet: Das Fenster ist '
              'wohl geschlossen oder ruht. Frag die Lehrkraft; zur Not öffne den '
              'Modus mit elektro_logik_bewertung_pruefen neu (ihre Urteile '
              'gehen dann verloren).'
        else if (!lage.berechnet)
          'Das Plugin berechnet im Browser noch die Probelösungen.'
        else if (gesamt != null && offen != null)
          gesamt == 0
              ? 'Es gibt keine Probelösungen und noch keine eigenen Lösungen.'
              : 'Von $gesamt Lösungen haben $offen noch kein Urteil.',
      ].join('\n'),
    );
  }

  /// Die Antwort von `elektro_logik_editor_lesen` nach „Fertig“ im Modus
  /// „Bewertung prüfen“: Passt jede Lösung, kurz und ohne JSON, und die fertige
  /// Logikaufgabe (mit den Urteilen als Gegenproben) darf `elektro_logik_frage`
  /// und `elektro_logik_element` ohne `aufgabe` nehmen. Sonst nennt sie jede
  /// Abweichung und gibt die Logikaufgabe als JSON.
  Future<Antwort> _bewertungFertig(BewertungPruefenErgebnis ergebnis) async {
    final aufgabe = ergebnis.aufgabe;
    final abweichungen = ergebnis.abweichungen;
    // Eine Gegenprobe, die andere Punkte bekommt, als die Lehrkraft will, ist
    // die Abweichung selbst und keine Meldung der Prüfung. Die Gegenproben mit
    // Soll-Punkten stehen am Ende, in der Reihenfolge der Lösungen.
    final mitSoll = [
      for (final g in aufgabe.gegenproben)
        if (g.punkte != null) g,
    ];
    final ohneAbweichung = mitSoll.length == ergebnis.loesungen.length
        ? [
            for (final (i, g) in mitSoll.indexed)
              if (ergebnis.loesungen[i].weicht) g,
          ]
        : const <Gegenprobe>[];
    final geprueft = aufgabe.alsJson()
      ..['gegenproben'] = [
        for (final g in aufgabe.gegenproben)
          if (!ohneAbweichung.contains(g)) g.alsJson(),
      ];
    final meldungen = await _pruefeAufgabe(
      Logikaufgabe.ausJson(JsonObjekt.von(geprueft, 'aufgabe')),
    );
    const kopf =
        'Die Lehrkraft hat im Modus „Bewertung prüfen“ „Fertig“ gedrückt.';
    final eigene = ergebnis.loesungen.where((l) => l.eigene).length;
    final zahl =
        '${ergebnis.loesungen.length} Lösungen '
        '(${ergebnis.loesungen.length - eigene} Probelösungen, $eigene eigene)';

    if (abweichungen.isEmpty && meldungen.isEmpty) {
      _sitzung.gepruefteAufgabe = aufgabe;
      return Antwort.text(
        [
          kopf,
          ergebnis.loesungen.isEmpty
              ? 'Es gab keine Lösungen zu beurteilen: Die Aufgabe hat keine '
                    'Probelösungen, und die Lehrkraft hat keine eigene '
                    'hinzugefügt.'
              : 'Bei allen $zahl passen die Punkte: Die Bewertung nach den '
                    'Anforderungen ist, was die Lehrkraft will. Die Urteile '
                    'stehen als Gegenproben mit Soll-Punkten in der '
                    'Logikaufgabe; die Prüfung ist in Ordnung.',
          'Die Anforderungen sind unverändert und gelten weiter.',
          'Als Nächstes, nach Zustimmung der Lehrkraft (siehe Skill): '
              'elektro_logik_frage oder elektro_logik_element ohne „aufgabe“ '
              '(die Urteile gehen nur so als Testfälle mit; bei einer neuen '
              'Frage mit „vorlage“).',
        ].join('\n'),
      );
    }

    final namen = {for (final a in aufgabe.anforderungen) a.id: a.name};
    String punkte(int n) => n == 1 ? '1 Punkt' : '$n Punkte';
    String zeile(BeurteilteLoesung l) {
      final angerechnet = l.angerechnet.isEmpty
          ? 'keine Anforderung angerechnet'
          : 'angerechnet: ${l.angerechnet.map((id) => '„${namen[id] ?? id}“').join(', ')}';
      final urteil =
          'bekommt ${punkte(l.punkte)} von ${l.hoechstpunkte}, die Lehrkraft '
          'will ${punkte(l.soll)}';
      final grund = l.grund.isEmpty ? '' : ' Begründung: ${l.grund}';
      final fehler = l.korrektur?.replaceFirst(RegExp(r'\.$'), '');
      final einzelfehler = fehler == null
          ? ''
          : '\n  Einzelfehler: $fehler. Liegt das Soll über den Punkten, '
                'kann das Schema es nicht erfüllen (siehe Skill).';
      return '- ${l.eigene ? 'Eigene Lösung' : 'Probelösung'} '
          '„${l.beschreibung}“: $urteil ($angerechnet).$grund$einzelfehler';
    }

    return Antwort.text(
      [
        kopf,
        if (abweichungen.isNotEmpty)
          'Bei ${abweichungen.length} von $zahl will die Lehrkraft andere '
              'Punkte, als die Bewertung gibt:',
        for (final l in abweichungen) zeile(l),
        if (abweichungen.isNotEmpty &&
            abweichungen.length < ergebnis.loesungen.length)
          'Bei den übrigen ${ergebnis.loesungen.length - abweichungen.length} '
              'passen die Punkte.',
        if (meldungen.isNotEmpty) ...[
          'Die Prüfung meldet ${meldungen.length} '
              '${meldungen.length == 1 ? 'Punkt' : 'Punkte'}:',
          for (final m in meldungen) '- $m',
        ],
        'Besprich jede Abweichung mit der Lehrkraft: Nenne die Lösung, die '
            'angerechneten Anforderungen und die Soll-Punkte und frag, was '
            'gemeint ist (etwa: „Bei ‚…‘ wolltest du 1 statt 7 Punkte. Soll '
            'das Band nur zählen, wenn es mit der Mühle zusammen läuft?“). '
            'Schlage dann die Änderung am Schema in Worten vor (Punkte, '
            'Voraussetzungen, neue Hilfsanforderung) und warte auf das Ja.',
        'Danach: Passe die Logikaufgabe an, behalte ihre Gegenproben mit '
            'punkte (das sind die Urteile), prüfe mit elektro_logik_pruefen '
            '(es meldet die Gegenproben, die noch andere Punkte bekommen, bis '
            'das Schema stimmt) und öffne elektro_logik_bewertung_pruefen noch '
            'einmal mit der geänderten Logikaufgabe. Wiederhole, bis alle '
            'Urteile passen.',
        'Logikaufgabe (JSON):',
        jsonEncode(ergebnis.aufgabeJson),
      ].join('\n'),
    );
  }

  /// Die Antwort von `elektro_logik_editor_lesen` nach „Fertig“, wenn der Editor
  /// mit einer bestehenden Logikaufgabe ([ausgangsstand]) geöffnet wurde: Das
  /// Plugin ordnet die Änderung ein und prüft sie; eine geänderte Musterlösung
  /// vergleicht es im Verhalten mit der bisherigen. Nur wenn sich Form oder
  /// Schaltung geändert haben, die Prüfung ohne Meldung ist und die
  /// Musterlösung sich gleich verhält, kommt die kurze Antwort ohne JSON, und die fertige Logikaufgabe darf `elektro_logik_frage`
  /// und `elektro_logik_element` ohne `aufgabe` nehmen.
  Future<Antwort> _fertigGegenAusgangsstand(
    Map<String, Object?> fertig,
    Logikaufgabe ausgangsstand,
  ) async {
    final aufgabe = Logikaufgabe.ausJson(JsonObjekt.von(fertig, 'Aufgabe'));
    final aenderung = ordneAenderungEin(ausgangsstand, aufgabe);
    // Der Vergleich der Musterlösungen lohnt erst, wenn die Prüfung nichts
    // meldet: Sonst muss die KI ohnehin eingreifen. Mit anderen Ein- oder
    // Ausgängen gibt es nichts zu vergleichen.
    final (meldungen, vergleich) = await _mitKern((kern) {
      final bewertung = Bewertung(kern);
      final meldungen = bewertung.pruefeAufgabe(aufgabe);
      final alt = ausgangsstand.musterloesung;
      final neu = aufgabe.musterloesung;
      final vergleich =
          meldungen.isEmpty &&
              aenderung is SchaltungGeaendert &&
              aenderung.musterloesungGeaendert
          ? alt == null || neu == null
                ? const VerhaltenUnbestimmt(
                    'Eine der beiden Fassungen hat keine Musterlösung.',
                  )
                : kern.vergleiche(aufgabe, alt, neu)
          : null;
      return (meldungen, vergleich);
    });
    const kopf = 'Die Lehrkraft hat den Editor mit „Fertig“ geschlossen.';
    final anforderungen = aufgabe.anforderungen.length;

    final musterloesungOk = vergleich == null || vergleich is VerhaltenGleich;
    if (aenderung is! EinUndAusgaengeGeaendert &&
        meldungen.isEmpty &&
        musterloesungOk) {
      _sitzung.gepruefteAufgabe = aufgabe;
      return Antwort.text(
        [
          kopf,
          switch (aenderung) {
            NurForm() =>
              'Geändert haben sich nur Titel, Aufgabentext, Beschriftungen, '
                  'Anzeige oder Anordnung der Bausteine; die Schaltungen sind '
                  'gleich.',
            SchaltungGeaendert(musterloesungGeaendert: true) =>
              'Die Musterlösung ist anders gebaut, verhält sich aber gleich: '
                  'Bei jeder Folge von Eingaben zeigt sie dieselben Ausgänge '
                  'wie die bisherige. Ein- und Ausgänge sind gleich, die '
                  'Prüfung ist in Ordnung (die Musterlösung erfüllt weiter '
                  'alle $anforderungen Anforderungen).',
            _ =>
              'Ausgangsstellung, Anlaufschutz oder Anforderungen haben sich '
                  'geändert, die Musterlösung ist unverändert; Ein- und '
                  'Ausgänge sind gleich. Die Prüfung ist in Ordnung (die '
                  'Musterlösung erfüllt weiter alle $anforderungen '
                  'Anforderungen).',
          },
          if (aenderung.anforderungenGeaendert)
            'Die Anforderungen sind gegenüber dem Ausgangsstand geändert; '
                'lege der Lehrkraft die Änderung in Worten vor.'
          else
            'Die Anforderungen sind unverändert und gelten weiter.',
          if (aenderung.gegenprobenGeaendert)
            'Die Gegenproben sind geändert: Bewerte sie neu mit '
                'elektro_logik_bewerten gegen die Anforderungen.'
          else
            'Die Gegenproben sind unverändert und gelten weiter.',
          'Als Nächstes, nach Zustimmung der Lehrkraft (siehe Skill): '
              'elektro_logik_frage oder elektro_logik_element ohne „aufgabe“'
              ' (bei einer Frage aus der XML und einem Element aus '
              'dateien/ auch ohne „vorlage“ bzw. „ordner“).',
        ].join('\n'),
      );
    }

    return Antwort.text(
      [
        kopf,
        if (aenderung is EinUndAusgaengeGeaendert) ...[
          'Ein- oder Ausgänge haben sich gegenüber dem Ausgangsstand geändert '
              '(Nummer, Name oder Schaltverhalten). Die Anforderungen, die '
              'einen geänderten oder weggefallenen Ein- oder Ausgang '
              'ansprechen, sieh sie neu durch und lege sie der Lehrkraft vor:',
          if (aenderung.betroffeneAnforderungen.isEmpty) '- keine',
          for (final a in aenderung.betroffeneAnforderungen)
            '- ${a.id}: ${a.ausdruck}',
        ] else if (meldungen.isNotEmpty)
          'Die Schaltung oder die Anforderungen haben sich geändert, aber die '
              'Prüfung meldet etwas:',
        switch (vergleich) {
          VerhaltenVerschieden() =>
            'Die neue Musterlösung verhält sich anders als die bisherige. '
                'Kürzeste Folge, nach der sich die Ausgänge unterscheiden: '
                '${vergleich.folge.join(' → ')}. Danach zeigt die bisherige '
                'Musterlösung ${vergleich.alt}, die neue ${vergleich.neu}. Die '
                'bisherigen Anforderungen prüfen dieses Verhalten nicht: '
                'Lernende ohne es bekommen weiter volle Punkte. Lege es der '
                'Lehrkraft in Worten vor und ergänze mit ihr die Anforderungen, '
                'die es prüfen (oder ändere die Musterlösung zurück).',
          VerhaltenUnbestimmt(:final grund) =>
            'Ob sich die Musterlösung gleich verhält wie die bisherige, '
                'ließ sich nicht entscheiden: $grund Sieh die Änderung mit der '
                'Lehrkraft durch und prüfe, ob die Anforderungen noch '
                'genügen.',
          _ => null,
        },
        if (meldungen.isNotEmpty) ...[
          'Die Prüfung meldet ${meldungen.length} '
              '${meldungen.length == 1 ? 'Punkt' : 'Punkte'}:',
          for (final m in meldungen) '- $m',
        ],
        if (aenderung.gegenprobenGeaendert)
          'Die Gegenproben sind geändert: Bewerte sie neu mit '
              'elektro_logik_bewerten.',
        'Passe die Anforderungen an, prüfe mit elektro_logik_pruefen und gib '
            'die Logikaufgabe dann als „aufgabe“ an elektro_logik_frage oder '
            'elektro_logik_element.',
        'Logikaufgabe (JSON):',
        jsonEncode(fertig),
      ].join('\n'),
    );
  }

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

/// Der Einsatzort, aus dem eine Logikaufgabe gelesen wurde.
enum _Einsatzort {
  frage('STACK-Frage'),
  element('Element');

  const _Einsatzort(this.bezeichnung);

  final String bezeichnung;
}

/// Liest die Logikaufgabe aus der Datei [pfad] (XML einer STACK-Frage oder HTML
/// eines Elements); wirft [LogikFormatFehler].
(_Einsatzort, Logikaufgabe) _leseAufgabeDatei(String pfad) {
  final inhalt = File(pfad).readAsStringSync();
  return switch (p.extension(pfad).toLowerCase()) {
    '.xml' => (_Einsatzort.frage, aufgabeAusStackXml(inhalt)),
    '.html' || '.htm' => (_Einsatzort.element, aufgabeAusElement(inhalt)),
    _ => throw LogikFormatFehler(
      '„${p.basename(pfad)}“ ist weder eine XML-Datei (STACK-Frage) noch '
      'eine HTML-Datei (Element).',
    ),
  };
}

/// Was das Plugin zum offenen Editor weiß, das die Werkzeuge danach brauchen:
/// die Datei, aus der er geöffnet wurde, und die fertige Logikaufgabe, nachdem
/// das Plugin sie geprüft hat.
final class _Sitzung {
  _Sitzung({this.xmlDatei, this.elementOrdner});

  /// Aus der [datei] eines Einsatzorts: Eine XML ist die Vorlage für die neue
  /// Version der Frage, der Ordner mit `dateien/<name>.html` das Ziel für das
  /// Element.
  factory _Sitzung.ausDatei(String datei, _Einsatzort art) => switch (art) {
    _Einsatzort.frage => _Sitzung(xmlDatei: datei),
    _Einsatzort.element => _Sitzung(
      elementOrdner: p.basename(p.dirname(datei)) == 'dateien'
          ? p.dirname(p.dirname(datei))
          : null,
    ),
  };

  final String? xmlDatei;
  final String? elementOrdner;

  /// Die fertige Logikaufgabe, wenn die Prüfung nach „Fertig“ in Ordnung war.
  Logikaufgabe? gepruefteAufgabe;
}

/// Ein Aufruf ist nicht möglich; [meldung] sagt der KI, was sie tun soll.
final class _Anleitung implements Exception {
  const _Anleitung(this.meldung);

  final String meldung;
}

Map<String, Object?>? _objektOderNull(Object? wert) =>
    wert is Map ? wert.cast<String, Object?>() : null;

/// Führt [arbeit] aus und macht die Fehler, die die KI beheben kann, zu einer
/// Antwort mit Meldung; jeder andere Fehler geht an den Server (feste Meldung).
Future<Antwort> _melde(Future<Antwort> Function() arbeit) async {
  try {
    return await arbeit();
  } on _Anleitung catch (a) {
    return Antwort.fehler(a.meldung);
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
