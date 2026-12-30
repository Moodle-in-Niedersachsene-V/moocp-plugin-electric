/// Die Startcodes der beiden Blöcke einer STACK-Frage: JavaScript mit
/// Platzhaltern (`@@NAME@@`). Die Namen des Editors und des Auswerters setzen
/// [editorStart] und [musterStart] selbst ein; die übrigen Platzhalter ersetzt
/// der Aufrufer ([einsetzen]). Der Text ist der Code des Baukastens; die
/// Vergleichsdaten der Logikaufgabe enthalten ihn zeichengleich bis auf die
/// Fehleranzeige (siehe `test/logik/stack_frage_test.dart`).
library;

/// Die Fehleranzeige beider Blöcke. Lehrkräfte prüfen nach einem STACK-Update
/// nichts von sich aus: Ändert STACK seine JavaScript-Schnittstelle, soll der
/// Kasten die Lernenden um den Hinweis an die Lehrkraft bitten, statt stumm
/// leer zu bleiben; die technische Zeile ist für Lehrkraft und KI (Skill
/// `elektro-logikaufgabe`, „Wenn eine Logikaufgabe nicht mehr geht“).
///
/// Sie steht auch im Start des verpackten Blocks und hält sich deshalb an dessen
/// Regeln: kein `<`, `>` und `&`, Semikolon hinter jeder Anweisung.
const startFehler = r'''
  function zeigeStartFehler(fehler) {
    var text = (fehler || {}).message || String(fehler);
    if (window.console) window.console.error('Schaltungseditor:', fehler);
    var ziel = document.getElementById(divid) || document.body.appendChild(document.createElement('div'));
    ziel.textContent = '';
    ziel.style.cssText = 'height:auto;overflow:visible;padding:12px;border:1px solid #C0392B;background:#FDECEA;color:#333;font:14px/1.4 sans-serif';
    var hinweis = document.createElement('p');
    hinweis.style.margin = '0 0 6px';
    hinweis.textContent = 'Der Schaltungseditor konnte nicht starten. Bitte gib deiner Lehrkraft Bescheid.';
    var technik = document.createElement('p');
    technik.style.cssText = 'margin:0;font:12px/1.35 Consolas,monospace;color:#555';
    technik.textContent = 'Technische Angabe: ' + text;
    ziel.appendChild(hinweis);
    ziel.appendChild(technik);
  };''';

/// Start des Editors im Fragetext: Stil einbauen, `AUFGABE` setzen und den
/// Editor entweder in der Frage (an die Eingaben gebunden) oder als
/// eigenständige Seite starten. Eigenständig heißt: kein `divid`. Platzhalter
/// (die Vorlage ist in [editorStart] aus den Stücken `_vorlage…` zusammengesetzt):
/// CSS, AUFGABE, DIAGNOSE, DATEINAME, KENNUNG, SCHLUESSEL, STARTFEHLER.
///
/// Die Option `vollbild` des Editors gibt dieser Start nie mit, auch bei
/// `anzeige.vollbild`: STACK legt den Rahmen der Frage selbst an (ohne
/// `allowfullscreen`), der Browser lehnte die Anfrage ab und das Plugin kann den
/// Rahmen nicht ändern.
///
/// In der Frage bewertet der Editor selbst: Bei jeder Änderung schreibt
/// `schreibe` Zahlenliste (ans1), Schaltung (ans2) und die zugehörige
/// Auswertung (ans3) im selben Zug, nie die Schaltung ohne neue Auswertung.
/// Die Auswertung trägt immer die endgültigen Punkte; die Suche nach dem
/// Einzelfehler kann bei großen Aufgaben in Stücken weiterlaufen und ergänzt
/// danach nur die Zeile „Nur ein Fehler“.
/// Beim Stromlaufplan mit sehr großem Plan steht zuerst eine vorläufige
/// Auswertung mit höchstens den endgültigen Punkten im Feld, die endgültige
/// folgt, solange noch nicht abgegeben ist.
const _vorlageKopf = r'''

  var stil = document.createElement('style');
  stil.textContent = @@CSS@@;
  document.head.appendChild(stil);
  var AUFGABE = @@AUFGABE@@;
  var DIAGNOSE = @@DIAGNOSE@@;
''';

const _vorlageDateiname = r'''  var DATEINAME = @@DATEINAME@@;
''';

const _vorlageFrage = r'''  var FRAGE_NR = @@KENNUNG@@;
  var FRAGE_ZAHL = @@SCHLUESSEL@@;
  var @@EDITOR@@ = window.@@EDITOR@@;
''';

/// Die Quelle der heruntergeladenen Seite und die Optionen für den Export.
const _vorlageExport = r'''

  // Die eigene Quelle für den Download: der Text dieser Funktion; fehlt er, der Text des Skripts (currentScript).
  var skript = document.currentScript && document.currentScript.textContent ? document.currentScript.textContent : '';
  var quelle = null, quelleArt = 'fehlt';
  try {
    var funktionsText = Function.prototype.toString.call(logoHaupt);
    if (funktionsText.length > 1000 && funktionsText.indexOf('function logoHaupt') === 0) { quelle = '(' + funktionsText + ')();'; quelleArt = 'Funktionstext'; }
  } catch (fehler) { /* dann bleibt nur das Skript */ }
  if (!quelle && skript.indexOf('function logoHaupt') >= 0) { quelle = skript; quelleArt = 'currentScript'; }

  // Optionen für den Export (nur mit anzeige.export): ohne Quelle fehlt „Speichern“ im Menü „Datei“
  function exportOptionen() {
    var o = {};
    if (AUFGABE.anzeige && AUFGABE.anzeige.export === true) {
      o.dateiErzeugen = quelle ? function (stand) {
        return { name: DATEINAME, text: @@EDITOR@@.seiteAlsHtml(AUFGABE.titel, quelle, stand), mime: 'text/html;charset=utf-8' };
      } : null;
    }
    o.fuellen = true;
    return o;
  }
''';

/// Ohne heruntergeladene Seite gibt es keine Quelle zu sichern; was der Editor
/// beim Speichern schreibt, bestimmt er selbst. Die Diagnose nennt die Quelle
/// weiter, deshalb gibt es die beiden Variablen.
const _vorlageExportEinfach = r'''

  var quelle = null, quelleArt = 'nicht gesichert';
  function exportOptionen() {
    return { fuellen: true };
  }
''';

const _vorlageStartfehler = r'''

@@STARTFEHLER@@
''';

const _vorlageEigenstaendig = r'''  // Eigenständiger Betrieb: die heruntergeladene Seite (kein divid), Stand aus window.LOGO_STAND
  if (typeof divid === 'undefined') {
    var platzSeite = document.getElementById('logo-editor');
    if (!platzSeite) {
      platzSeite = document.createElement('div');
      platzSeite.id = 'logo-editor';
      platzSeite.style.height = '100vh';
      document.body.appendChild(platzSeite);
    }
    var o1 = exportOptionen();
    var s1 = window.LOGO_STAND;
    if (s1 && s1.schaltung && Array.isArray(s1.schaltung.@@STANDLISTE@@)) o1.stand = s1.schaltung;
    @@EDITOR@@.starte(platzSeite, AUFGABE, o1);
    return;
  }

''';

const _vorlageInDerFrage = r'''  // In der STACK-Frage
  var kasten = document.getElementById(divid);
  if (!kasten || typeof stack_js === 'undefined' || !stack_js || typeof stack_js.request_access_to_input !== 'function') {
    zeigeStartFehler(new Error('Die STACK-Schnittstelle stack_js.request_access_to_input fehlt oder hat sich geändert.'));
    return;
  }
  kasten.style.overflow = 'visible';
  var platz = kasten, diag = null;
  if (DIAGNOSE) {
    platz = document.createElement('div');
    platz.style.cssText = 'height:calc(100% - 46px)';
    diag = document.createElement('div');
    diag.style.cssText = 'height:46px;overflow:auto;box-sizing:border-box;padding:2px 6px;font:12px/1.35 Consolas,monospace;background:#FFFBE6;border:1px solid #E0D49A;color:#333';
    kasten.textContent = '';
    kasten.appendChild(platz);
    kasten.appendChild(diag);
  }
  // Der Umweg über Promise.resolve().then fängt auch eine Ausnahme beim Aufruf von request_access_to_input ab.
  Promise.resolve().then(function () {
    return Promise.all([stack_js.request_access_to_input(ans1Ref, true), stack_js.request_access_to_input(ans2Ref, true), stack_js.request_access_to_input(ans3Ref, true)]);
  }).then(function (ids) {
    var e1 = document.getElementById(ids[0]);
    var e2 = document.getElementById(ids[1]);
    var e3 = document.getElementById(ids[2]);
    // STACK sperrt die Felder nach der Abgabe: dann Lesemodus
    var gesperrt = function (e) { return !!(e.readOnly || e.disabled || e.hasAttribute('readonly') || e.hasAttribute('disabled')); };
    var lesen = gesperrt(e1) || gesperrt(e2) || gesperrt(e3);
    var editor = null, download = 'kein Versuch';
    var attr = function (e) { return (e.hasAttribute('readonly') ? 'readonly' : '') + (e.hasAttribute('disabled') ? ' disabled' : '') || 'keins'; };
    var zeigeDiag = function () {
      if (!diag) return;
      diag.textContent = 'Diagnose: readOnly=' + e1.readOnly + '/' + e2.readOnly + ', disabled=' + e1.disabled + '/' + e2.disabled
        + ', attr=' + attr(e1) + '/' + attr(e2) + ', Modus=' + (editor && editor.nurLesen() ? 'lesen' : 'bearbeiten') + ' (beim Start ' + (lesen ? 'lesen' : 'bearbeiten') + ')'
        + ', Quelle=' + quelleArt + (quelle ? ' (' + quelle.length + ' Zeichen)' : '') + ', Download=' + download;
    };
    var auswerter = window.@@AUSWERTER@@.auswerter(AUFGABE, FRAGE_NR, FRAGE_ZAHL);@@MELDEFUNKTION@@
    var schreibe = function (ed) {
      if (ed.nurLesen()) return;          // abgegeben: nichts mehr in ans1/ans2/ans3 schreiben
      var schaltung = ed.schaltung();
      try {
        // Schaltung und Auswertung gehen immer zusammen ins Antwortfeld: Wer jetzt abgibt, hat zu seiner Schaltung eine passende Auswertung.
        @@ERGEBNIS@@auswerter.aendere(schaltung, function (antwort, auswertung) {@@NOCHOFFEN@@
          e1.value = antwort;
          e2.value = JSON.stringify(schaltung);
          e3.value = auswertung;
          e1.dispatchEvent(new Event('change'));
          e2.dispatchEvent(new Event('change'));
          e3.dispatchEvent(new Event('change'));
        }@@SPAETER@@);@@ABGELEHNT@@
      } catch (fehler) {
        if (window.console && window.console.error) window.console.error('Schaltungseditor:', fehler);@@AUSNAHME@@
      }
    };
    var o2 = exportOptionen();@@STANDMELDUNG@@
    o2.nurLesen = lesen;
    if (e2.value) {
      try {
        var d = JSON.parse(e2.value);
        if (d && Array.isArray(d.@@STANDLISTE@@)) o2.stand = d;@@STANDLEER@@      // sonst (unlesbarer Stand) mit der Ausgangsstellung beginnen
      } catch (fehler) {@@STANDUNLESBAR@@ /* unlesbarer Stand */ }
    }
    o2.beiAenderung = function (ed) { schreibe(ed); };
    o2.beiDownload = function (r) { download = r.ok ? 'ok (keine Ausnahme)' : 'Ausnahme: ' + r.fehler; zeigeDiag(); };
    @@STARTE@@
    if (!lesen) schreibe(editor);
    // Sperrt STACK die Felder erst später (Abgabe ohne Neuladen), wechselt der Editor dann in den Lesemodus.
    var pruefeSperre = function () {
      if (!editor.nurLesen() && (gesperrt(e1) || gesperrt(e2) || gesperrt(e3))) editor.sperre();
      zeigeDiag();
    };
    if (window.MutationObserver) {
      var beobachter = new MutationObserver(pruefeSperre);
      beobachter.observe(e1, { attributes: true, attributeFilter: ['readonly', 'disabled'] });
      beobachter.observe(e2, { attributes: true, attributeFilter: ['readonly', 'disabled'] });
      beobachter.observe(e3, { attributes: true, attributeFilter: ['readonly', 'disabled'] });
    }
    if (DIAGNOSE) window.setInterval(pruefeSperre, 1000);
    zeigeDiag();
  }).catch(zeigeStartFehler);''';

/// Start des Blocks im allgemeinen Feedback: die Musterlösung im Lesemodus.
/// Platzhalter: CSS, AUFGABE, MUSTER, STARTFEHLER.
const _musterVorlage = r'''

  var stil = document.createElement('style');
  stil.textContent = @@CSS@@;
  document.head.appendChild(stil);
  var AUFGABE = @@AUFGABE@@;
  var MUSTER = @@MUSTER@@;
@@STARTFEHLER@@
  try {
    var kasten = document.getElementById(divid);
    kasten.style.overflow = 'visible';
    window.@@EDITOR@@.starte(kasten, AUFGABE, { nurLesen: true, fuellen: true, stand: MUSTER, lesenHinweis: 'Musterlösung – nur Ansicht und Simulation' });
  } catch (fehler) { zeigeStartFehler(fehler); }''';

const _meldefunktion = r'''

    // Was Lernende wissen müssen, sagt der Editor in seiner Statuszeile; die Konsole bekommt es auch.
    var sageFehler = function (ed, satz) {
      if (window.console && window.console.error) window.console.error('Schaltungseditor:', satz);
      if (ed && typeof ed.meldung === 'function') ed.meldung(satz, true);
    };
    var meldeAusnahme = function (ed, fehler) {
      sageFehler(ed, 'Die Auswertung ist fehlgeschlagen, dein letzter Stand bleibt gespeichert. Bitte gib deiner Lehrkraft Bescheid. Technische Angabe: ' + (fehler && fehler.message ? fehler.message : String(fehler)));
    };''';

const _abgelehnt = r'''

        // Ein Plan, den die Auswertung nicht lesen kann, schreibt nichts: Die Antwortfelder behalten den alten Stand.
        if (abgelehnt && abgelehnt.fehler) sageFehler(ed, 'Die Auswertung konnte deinen Plan nicht lesen, dein letzter Stand bleibt gespeichert: ' + abgelehnt.fehler);''';

const _nochOffen = r'''

          if (ed.nurLesen()) return;      // abgegeben, während noch gerechnet wurde''';

const _spaeter = r'''

        , function (fehler) {
          if (window.console && window.console.error) window.console.error('Schaltungseditor:', fehler);
          meldeAusnahme(ed, fehler);
        }''';

const _ausnahme = r'''

        meldeAusnahme(ed, fehler);''';

const _standMeldung = r'''

    var standMeldung = '';''';

const _standLeer = r'''

        else standMeldung = 'Deine gespeicherte Lösung war nicht lesbar, du beginnst mit der Ausgangsstellung.';''';

const _standUnlesbar = r'''

        standMeldung = 'Deine gespeicherte Lösung war nicht lesbar, du beginnst mit der Ausgangsstellung.';''';

const _starteEinfach = r'''editor = @@EDITOR@@.starte(platz, AUFGABE, o2);''';

// Lehnt der Editor den gespeicherten Stand ab (etwa weil die Aufgabe sich geändert hat), beginnt er mit der Ausgangsstellung.
const _starteMitRueckfall = r'''try {
      editor = @@EDITOR@@.starte(platz, AUFGABE, o2);
    } catch (fehler) {
      if (!o2.stand) throw fehler;
      if (window.console && window.console.error) window.console.error('Schaltungseditor:', fehler);
      delete o2.stand;
      standMeldung = 'Deine gespeicherte Lösung ließ sich nicht laden (' + (fehler && fehler.message ? fehler.message : String(fehler)) + '), du beginnst mit der Ausgangsstellung.';
      editor = @@EDITOR@@.starte(platz, AUFGABE, o2);
    }
    if (standMeldung) sageFehler(editor, standMeldung);''';

/// Ersetzt jeden Platzhalter `@@NAME@@` in [vorlage] durch seinen Wert in
/// [werte]. Ein Platzhalter ohne Wert ist ein Fehler des Aufrufers.
String einsetzen(String vorlage, Map<String, String> werte) =>
    vorlage.replaceAllMapped(RegExp(r'@@(\w+)@@'), (m) => werte[m[1]]!);

/// Der Startcode des Editors im Fragetext. [editor] ist der Name des globalen
/// Editor-Objekts, [auswerter] der des globalen Auswerters, der Punkte und
/// Auswertung für die Antwortfelder rechnet. [standListe] ist der Schlüssel der
/// Liste, an der der Start einen Stand der Lösung erkennt (`bloecke` der
/// Logikschaltung, `bauteile` des Stromlaufplans).
///
/// Mit [fehlerImEditor] sagt der Editor Lernenden, was sonst nur in der Konsole
/// stünde: Eine Auswertung, die scheitert oder einen Plan ablehnt, ließe die
/// Antwortfelder auf dem alten Stand, ohne dass es jemand merkt; und eine
/// gespeicherte Lösung, die sich nicht laden lässt, startet den Editor mit der
/// Ausgangsstellung und einer Meldung statt gar nicht. Der Editor braucht dazu
/// `meldung(text, fehler)`. Ohne [fehlerImEditor] bleibt der Start, wie ihn die
/// Logikaufgabe kennt.
///
/// Mit [eigenstaendig] (Vorgabe) kann die Frage auch als heruntergeladene Seite
/// laufen: Der Start sichert dann die eigene Quelle und kennt den Betrieb ohne
/// `divid`. Ein Editor, der keine solche Seite schreibt, setzt es auf `false`;
/// der Start bleibt dann auf die STACK-Frage beschränkt. Die übrigen
/// Platzhalter bleiben stehen (ohne [eigenstaendig] auch DATEINAME nicht).
String editorStart({
  required String editor,
  required String auswerter,
  String standListe = 'bloecke',
  bool eigenstaendig = true,
  bool fehlerImEditor = false,
}) =>
    [
          _vorlageKopf,
          if (eigenstaendig) _vorlageDateiname,
          _vorlageFrage,
          eigenstaendig ? _vorlageExport : _vorlageExportEinfach,
          _vorlageStartfehler,
          if (eigenstaendig) _vorlageEigenstaendig,
          _vorlageInDerFrage,
        ]
        .join()
        .replaceAll('@@MELDEFUNKTION@@', fehlerImEditor ? _meldefunktion : '')
        .replaceAll('@@ABGELEHNT@@', fehlerImEditor ? _abgelehnt : '')
        .replaceAll('@@AUSNAHME@@', fehlerImEditor ? _ausnahme : '')
        .replaceAll('@@NOCHOFFEN@@', fehlerImEditor ? _nochOffen : '')
        .replaceAll('@@SPAETER@@', fehlerImEditor ? _spaeter : '')
        .replaceAll('@@ERGEBNIS@@', fehlerImEditor ? 'var abgelehnt = ' : '')
        .replaceAll('@@STANDMELDUNG@@', fehlerImEditor ? _standMeldung : '')
        .replaceAll('@@STANDLEER@@', fehlerImEditor ? _standLeer : '')
        .replaceAll('@@STANDUNLESBAR@@', fehlerImEditor ? _standUnlesbar : '')
        .replaceAll(
          '@@STARTE@@',
          fehlerImEditor ? _starteMitRueckfall : _starteEinfach,
        )
        .replaceAll('@@EDITOR@@', editor)
        .replaceAll('@@AUSWERTER@@', auswerter)
        .replaceAll('@@STANDLISTE@@', standListe);

/// Der Startcode der Musterlösung im allgemeinen Feedback; [editor] wie bei
/// [editorStart].
String musterStart({required String editor}) =>
    _musterVorlage.replaceAll('@@EDITOR@@', editor);
