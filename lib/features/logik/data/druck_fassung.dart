import 'dart:convert';

import '../../../core/js/js_engine.dart';
import '../../../core/moodle/druck_fassung.dart';
import '../domain/logikaufgabe.dart';
import 'stack_quellen.dart';

export '../../../core/moodle/druck_fassung.dart'
    show DruckFassung, DruckFassungFehler;

const _schaltverhalten = {
  'taster_schliesser': 'Taster Schließer',
  'taster_oeffner': 'Taster Öffner',
  'schalter': 'Schalter',
};

String _html(String s) => const HtmlEscape(HtmlEscapeMode.attribute).convert(s);

/// Raum zum Zeichnen: so viele Karofelder von 2 cm (12 cm).
const _loesungsplatz = 6;

/// Erzeugt die Papierfassung (Bausteine, Ein- und Ausgänge, Ausgangsstellung,
/// Platz zum Zeichnen). Die Zeichnungen kommen aus den Figurfunktionen des
/// Editors, ausgeführt in einer eigenen [JsEngine] ohne Browser; so sehen
/// Papier und Bildschirm gleich aus. Die Lösung (Musterlösung, Anforderungen)
/// kommt nie hinein.
class DruckFassungErzeuger {
  final StackQuellen _quellen;

  const DruckFassungErzeuger(this._quellen);

  /// [stamm] ist der Dateiname ohne Endung ([dateinamenStammZu]). Mit
  /// [aufgabentextHtml] steht der Aufgabentext (HTML) vor den Bausteinen; die
  /// STACK-Frage hat ihn schon im Fragetext und lässt ihn weg.
  DruckFassung erzeuge(
    Logikaufgabe aufgabe,
    String stamm, {
    String? aufgabentextHtml,
  }) {
    final svg = _zeichne(aufgabe);
    final bausteinDatei = '$stamm-bausteine.svg';
    final vorlageDatei = '$stamm-vorlage.svg';
    final vorlage = svg.vorlage;
    String bild(String datei, String alt) =>
        '<p><img src="@@PLUGINFILE@@/${_html(datei)}" alt="${_html(alt)}" '
        'class="img-fluid"></p>';
    final html = [
      '<div class="ab-nur-drucken d-none d-print-block">',
      if (aufgabentextHtml != null && aufgabentextHtml.isNotEmpty)
        aufgabentextHtml,
      '<p><strong>Bausteine</strong></p>',
      bild(
        bausteinDatei,
        'Die Bausteine zum Zeichnen: Eingang, Ausgang, AND, OR, NOT, NAND, '
        'NOR, XOR und RS-Flipflop.',
      ),
      _tabelle(aufgabe),
      if (vorlage != null) ...[
        '<p><strong>Vorgabe</strong></p>',
        bild(
          vorlageDatei,
          'Die vorgegebene Schaltung, in der die Lösung weitergezeichnet wird.',
        ),
      ],
      for (var i = 0; i < _loesungsplatz; i++)
        '<div class="ab-loesungsplatz-2"></div>',
      '</div>',
    ].join('\n');
    return DruckFassung(
      html: html,
      dateien: {
        bausteinDatei: svgMitNamensraum(svg.bausteine),
        if (vorlage != null) vorlageDatei: svgMitNamensraum(vorlage),
      },
    );
  }

  String _tabelle(Logikaufgabe a) {
    String zeile(String nr, String? name, String? text, String verhalten) =>
        '<tr><td>${_html(nr)}</td><td>${_html(name ?? '')}</td>'
        '<td>${_html(text ?? '')}</td><td>${_html(verhalten)}</td></tr>';
    return [
      '<table class="table table-sm">',
      '<thead><tr><th>Nr.</th><th>Kennzeichen</th><th>Bedeutung</th>'
          '<th>Schaltverhalten</th></tr></thead>',
      '<tbody>',
      for (final e in a.eingaenge)
        zeile(e.id, e.name, e.text, _schaltverhalten[e.art] ?? e.art),
      for (final g in a.ausgaenge) zeile(g.id, g.name, g.text, ''),
      '</tbody>',
      '</table>',
    ].join('\n');
  }

  ({String bausteine, String? vorlage}) _zeichne(Logikaufgabe aufgabe) {
    final engine = JsEngine();
    try {
      final r = engine.auswerten(
        '${_quellen.logoSim}\n${_quellen.editor}\n;'
        'JSON.stringify({bausteine: LogoEditor.druckBausteine(), '
        'vorlage: LogoEditor.druckVorlage(${jsonEncode(aufgabe.alsJson())})})',
      );
      if (r.istFehler) {
        throw DruckFassungFehler(
          'Der Editor liefert die Zeichnung nicht: ${r.text}',
        );
      }
      final j = jsonDecode(r.text) as Map<String, Object?>;
      return (
        bausteine: j['bausteine'] as String,
        vorlage: j['vorlage'] as String?,
      );
    } finally {
      engine.freigeben();
    }
  }
}
