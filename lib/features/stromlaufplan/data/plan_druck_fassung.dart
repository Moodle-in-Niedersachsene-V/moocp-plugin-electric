import 'dart:convert';

import '../../../core/js/js_engine.dart';
import '../../../core/moodle/druck_fassung.dart';
import '../../../core/moodle/element_rahmen.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_stack_bloecke.dart';
import 'plan_stack_quellen.dart';

/// Raum zum Zeichnen: so viele Karofelder von 2 cm (12 cm).
const _loesungsplatz = 6;

/// Ein Bild wird auf die Breite der Seite verkleinert (`img-fluid`) und darf
/// nicht höher werden als eine Seite, auch wenn die Zeichnung hoch ist: Beides
/// verkleinert, schneidet nie ab.
const _bildStil = 'max-height: 23cm; width: auto;';

/// Die Papierfassung einer Stromlaufplanaufgabe: Aufgabentext, der Bauteilbogen
/// (alle Bauteile der Leiste mit Namen), die Betriebsmittel der Aufgabe, die
/// Vorgabe als Zeichnung und Platz zum Zeichnen. Die Zeichnungen kommen aus den
/// Figurfunktionen des Editors, ausgeführt in einer eigenen [JsEngine] ohne
/// Browser; so sehen Papier und Bildschirm gleich aus. Die Lösung (Musterlösung,
/// Anforderungen, Gegenproben) kommt nie hinein, auch wenn die Aufgabe die
/// Musterlösung am Bildschirm freigibt: Der Editor bekommt für die Zeichnung
/// nur die Vorgabe und die Stufen der Beschriftung.
class PlanDruckFassungErzeuger {
  final PlanStackQuellen _quellen;

  const PlanDruckFassungErzeuger(this._quellen);

  /// [stamm] ist der Dateiname ohne Endung (`dateinamenStammZu`). Mit
  /// [aufgabentextHtml] steht der Aufgabentext (HTML) vor den Bauteilen; die
  /// STACK-Frage hat ihn schon im Fragetext und lässt ihn weg.
  DruckFassung erzeuge(
    Stromlaufplanaufgabe aufgabe,
    String stamm, {
    String? aufgabentextHtml,
  }) {
    final svg = _zeichne(aufgabe);
    final bauteileDatei = '$stamm-bauteile.svg';
    final vorlageDatei = '$stamm-vorlage.svg';
    final vorlage = svg.vorlage;
    String bild(String datei, String alt) =>
        '<p><img src="@@PLUGINFILE@@/${htmlMaskiert(datei)}" '
        'alt="${htmlMaskiert(alt)}" class="img-fluid" style="$_bildStil"></p>';
    final html = [
      '<div class="ab-nur-drucken d-none d-print-block">',
      if (aufgabentextHtml != null && aufgabentextHtml.isNotEmpty)
        aufgabentextHtml,
      '<p><strong>Bauteile</strong></p>',
      bild(
        bauteileDatei,
        'Die Bauteile zum Zeichnen mit ihren Namen: Schienen, Schutzorgane, '
        'Kontakte, Taster und Schalter, Sensoren, Spulen, Verbraucher und '
        'freier Text.',
      ),
      if (aufgabe.betriebsmittel.isNotEmpty) _tabelle(aufgabe),
      if (vorlage != null) ...[
        '<p><strong>Vorgabe</strong></p>',
        bild(
          vorlageDatei,
          'Der vorgegebene Stromlaufplan, in dem die Lösung weitergezeichnet wird.',
        ),
      ],
      for (var i = 0; i < _loesungsplatz; i++)
        '<div class="ab-loesungsplatz-2"></div>',
      '</div>',
    ].join('\n');
    return DruckFassung(
      html: html,
      dateien: {
        bauteileDatei: svgMitNamensraum(svg.bauteile),
        if (vorlage != null) vorlageDatei: svgMitNamensraum(vorlage),
      },
    );
  }

  /// Die Betriebsmittel der Aufgabe: Kennzeichen, Bedeutung und, wo die Aufgabe
  /// eine Zeit nennt, die Zeit in Sekunden.
  String _tabelle(Stromlaufplanaufgabe a) {
    final mitZeit = a.betriebsmittel.any((b) => b.zeit != null);
    String zeile(String kennzeichen, String? text, num? zeit) =>
        '<tr><td>${htmlMaskiert(kennzeichen)}</td>'
        '<td>${htmlMaskiert(text ?? '')}</td>'
        '${mitZeit ? '<td>${zeit == null ? '' : htmlMaskiert('$zeit s')}</td>' : ''}</tr>';
    return [
      '<table class="table table-sm">',
      '<thead><tr><th>Kennzeichen</th><th>Bedeutung</th>'
          '${mitZeit ? '<th>Zeit</th>' : ''}</tr></thead>',
      '<tbody>',
      for (final b in a.betriebsmittel) zeile(b.kennzeichen, b.text, b.zeit),
      '</tbody>',
      '</table>',
    ].join('\n');
  }

  /// Was der Editor zum Zeichnen der Vorgabe braucht, aus der Positivliste der
  /// Aufgabe ([planEditorAufgabe]): nie mehr als die Vorgabe und die Stufen.
  Map<String, Object?> _fuerZeichnung(Stromlaufplanaufgabe aufgabe) {
    final a = planEditorAufgabe(aufgabe);
    return {
      'beschriftung': a['beschriftung'],
      'ausgangsstellung': a['ausgangsstellung'],
    };
  }

  ({String bauteile, String? vorlage}) _zeichne(Stromlaufplanaufgabe aufgabe) {
    final engine = JsEngine();
    try {
      final r = engine.auswerten(
        '${_quellen.sim}\n${_quellen.editor}\n;'
        'JSON.stringify({bauteile: PlanEditor.druckBauteile(), '
        'vorlage: PlanEditor.druckVorlage(${jsonEncode(_fuerZeichnung(aufgabe))})})',
      );
      if (r.istFehler) {
        throw DruckFassungFehler(
          'Der Editor liefert die Zeichnung nicht: ${r.text}',
        );
      }
      final j = jsonDecode(r.text) as Map<String, Object?>;
      return (
        bauteile: j['bauteile'] as String,
        vorlage: j['vorlage'] as String?,
      );
    } finally {
      engine.freigeben();
    }
  }
}
