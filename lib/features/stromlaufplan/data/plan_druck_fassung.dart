import 'dart:convert';

import '../../../core/js/js_engine.dart';
import '../../../core/moodle/druck_fassung.dart';
import '../../../core/moodle/element_rahmen.dart' show htmlMaskiert;
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_stack_bloecke.dart';
import 'plan_stack_quellen.dart';

/// Die Papierfassung einer Stromlaufplanaufgabe: Aufgabentext, der Bauteilbogen
/// (alle Bauteile der Leiste mit Namen), die Betriebsmittel der Aufgabe, die
/// Vorgabe als Zeichnung und Platz zum Zeichnen. Eine Aufgabe mit LOGO! hat
/// dahinter die Zuordnungsliste zum Ausfüllen und, wie die Logikaufgabe,
/// Bausteine, vorgegebenes Programm und eigenen Platz zum Zeichnen. Die
/// Zeichnungen kommen aus den Figurfunktionen der Editoren, ausgeführt in einer
/// eigenen [JsEngine] ohne Browser; so sehen Papier und Bildschirm gleich aus.
/// Die Lösung (Musterlösung, Anforderungen, Gegenproben) kommt nie hinein, auch
/// wenn die Aufgabe die Musterlösung am Bildschirm freigibt: Der Editor bekommt
/// für die Zeichnung nur die Vorgabe und die Stufen der Beschriftung.
class PlanDruckFassungErzeuger {
  final PlanStackQuellen _quellen;

  const PlanDruckFassungErzeuger(this._quellen);

  /// [stamm] ist der Dateiname ohne Endung (`dateinamenStammZu`). Mit
  /// [aufgabentextHtml] steht der Aufgabentext (HTML) vor den Bauteilen, sonst
  /// keiner: In der Regel steht er schon über dem Editor.
  DruckFassung erzeuge(
    Stromlaufplanaufgabe aufgabe,
    String stamm, {
    String? aufgabentextHtml,
  }) {
    final svg = _zeichne(aufgabe);
    final bauteileDatei = '$stamm-bauteile.svg';
    final vorlageDatei = '$stamm-vorlage.svg';
    final programmbausteineDatei = '$stamm-bausteine.svg';
    final vorlage = svg.vorlage;
    final logo = svg.logo;
    // Mehrere LOGO! kann nur eine geladene Vorgabe haben.
    String programmDatei(int i) =>
        '$stamm-programm${i == 0 ? '' : '-${i + 1}'}.svg';
    final html = druckBlock([
      druckBild(
        bauteileDatei,
        'Die Bauteile zum Zeichnen mit ihren Namen: Schienen, Schutzorgane, '
        'Kontakte, Taster und Schalter, Sensoren, Spulen, Verbraucher und '
        'freier Text.',
        titel: 'Bauteile',
      ),
      if (aufgabe.betriebsmittel.isNotEmpty) _tabelle(aufgabe),
      if (vorlage != null)
        druckBild(
          vorlageDatei,
          'Der vorgegebene Stromlaufplan, in dem die Lösung weitergezeichnet wird.',
          titel: 'Vorgabe',
        ),
      if (logo != null)
        for (final (i, g) in logo.geraete.indexed) ...[
          zeichenplatz,
          druckTabelle(
            _zuordnungsliste(g.zeilen),
            titel: 'Zuordnungsliste ${g.bezug}',
          ),
          druckBild(
            programmbausteineDatei,
            'Die Bausteine zum Zeichnen des Programms: Eingang, Ausgang, '
            'Merker und die Verknüpfungen mit ihren Namen.',
            titel: 'Programm ${g.bezug}',
          ),
          if (g.programm != null)
            druckBild(
              programmDatei(i),
              'Das vorgegebene Programm, das weitergezeichnet wird.',
            ),
        ],
    ], aufgabentextHtml: aufgabentextHtml);
    return DruckFassung(
      html: html,
      dateien: {
        bauteileDatei: svgMitNamensraum(svg.bauteile),
        if (vorlage != null) vorlageDatei: svgMitNamensraum(vorlage),
        if (logo != null) ...{
          programmbausteineDatei: svgMitNamensraum(logo.bausteine),
          for (final (i, g) in logo.geraete.indexed)
            if (g.programm case final programm?)
              programmDatei(i): svgMitNamensraum(programm),
        },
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

  /// Die Zuordnungsliste einer LOGO!; leere Zellen füllen die Lernenden aus.
  String _zuordnungsliste(List<List<String>> zeilen) => [
    '<table class="table table-sm">',
    '<thead><tr><th>Adresse</th><th>Kennzeichen</th><th>Schaltverhalten</th>'
        '<th>Kommentar</th></tr></thead>',
    '<tbody>',
    for (final z in zeilen)
      '<tr>${[for (final zelle in z) '<td>${htmlMaskiert(zelle)}</td>'].join()}</tr>',
    '</tbody>',
    '</table>',
  ].join('\n');

  /// Was der Editor zum Zeichnen der Vorgabe braucht, aus der Positivliste der
  /// Aufgabe ([planEditorAufgabe]): nie mehr als die Vorgabe und die Stufen.
  Map<String, Object?> _fuerZeichnung(Stromlaufplanaufgabe aufgabe) {
    final a = planEditorAufgabe(aufgabe);
    return {
      'beschriftung': a['beschriftung'],
      'ausgangsstellung': a['ausgangsstellung'],
    };
  }

  ({String bauteile, String? vorlage, _LogoDruck? logo}) _zeichne(
    Stromlaufplanaufgabe aufgabe,
  ) {
    final mitLogo = aufgabe.enthaeltLogo;
    final zeit = mitLogo && aufgabe.zeitbausteine;
    final fuerZeichnung = _fuerZeichnung(aufgabe);
    // Die LOGO! steht erst in der Bibliothek, wenn ihr Kern geladen ist.
    final quellen = mitLogo
        ? [
            _quellen.kernGemeinsam,
            if (zeit) _quellen.kalender,
            _quellen.sim,
            zeit ? _quellen.logoZeitKern : _quellen.logoKern,
            zeit ? _quellen.editorOhneKalender : _quellen.editor,
            _quellen.logoEditor,
            if (zeit) _quellen.logoZeitEditor,
          ]
        : [_quellen.sim, _quellen.editor];
    final logoAufruf = mitLogo
        ? 'PlanProgramm.druck(${jsonEncode(fuerZeichnung['ausgangsstellung'])})'
        : 'null';
    final engine = JsEngine();
    try {
      final r = engine.auswerten(
        '${quellen.join('\n')}\n;'
        'JSON.stringify({bauteile: PlanEditor.druckBauteile(), '
        'vorlage: PlanEditor.druckVorlage(${jsonEncode(fuerZeichnung)}), '
        'logo: $logoAufruf})',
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
        logo: switch (j['logo']) {
          final Map<String, Object?> logo => _LogoDruck.ausJson(logo),
          _ => null,
        },
      );
    } finally {
      engine.freigeben();
    }
  }
}

/// Was `PlanProgramm.druck` zu den LOGO! der Vorgabe liefert.
class _LogoDruck {
  final String bausteine;
  final List<({String bezug, List<List<String>> zeilen, String? programm})>
  geraete;

  _LogoDruck.ausJson(Map<String, Object?> j)
    : bausteine = j['bausteine'] as String,
      geraete = [
        for (final g in (j['geraete'] as List).cast<Map<String, Object?>>())
          (
            bezug: g['bezug'] as String,
            zeilen: [
              for (final z in g['zeilen'] as List) (z as List).cast<String>(),
            ],
            programm: g['programm'] as String?,
          ),
      ];
}
