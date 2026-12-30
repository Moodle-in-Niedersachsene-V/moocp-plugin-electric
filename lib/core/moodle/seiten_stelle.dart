/// Die Stelle eines Elements im Quelltext einer Seite: der Rahmen, der seine
/// Datei einbindet, und die Papierfassung dahinter. Den Quelltext haben
/// Lehrkräfte und der Editor von Moodle bearbeitet; gesucht wird deshalb nach
/// der Bedeutung (Marken, Attribute, Dateinamen), ersetzt wird nur der erkannte
/// Teil, und alles andere bleibt Zeichen für Zeichen (ADR 0031).
library;

import 'dart:math';

import 'package:path/path.dart' as p;

import '../text/zitat.dart';
import 'aufgabentext.dart';
import 'druck_fassung.dart';
import 'element_datei.dart';

/// Die Stelle ist nicht sicher erkannt; [grund] ist ein Satz für den Bericht.
class StelleUnklar implements Exception {
  final String grund;

  const StelleUnklar(this.grund);

  @override
  String toString() => 'StelleUnklar: $grund';
}

/// Was beim Ersetzen verloren ging oder anders wurde: ein Satz und, wenn es
/// einer ist, der ersetzte Text ([ausMoodle], Inhalt aus Moodle).
typedef TauschHinweis = ({String satz, String? ausMoodle});

/// Der Rahmen eines Elements in einem Feld.
final class RahmenStelle {
  final _Marke _marke;

  RahmenStelle._(this._marke);

  /// Anfang der Marke `<iframe …>` und die Stelle dahinter.
  int get start => _marke.start;
  int get ende => _marke.ende;
}

/// Alle Rahmen in [html], die [dateiname] einbinden.
List<RahmenStelle> rahmenZu(String html, String dateiname) => [
  for (final m in _marken(html))
    if (m.name == 'iframe' && m.eigeneDatei('src') == dateiname)
      RahmenStelle._(m),
];

/// Ein Block `ab-nur-drucken`, der ein Bild der Aufgabe zeigt.
final class PapierStelle {
  /// Anfang des Blocks und das Ende seiner öffnenden Marke.
  final int start;
  final int offen;

  /// Ende hinter `</div>`; `null`, wenn der Block nicht geschlossen ist.
  final int? ende;

  /// Anfang der ersten Überschrift („Bausteine“, „Bauteile“) hinter dem
  /// Aufgabentext; `null`, wenn sie fehlt.
  final int? _abBildern;

  /// Die Marken im Block.
  final List<_Marke> _innen;

  PapierStelle._(
    this.start,
    this.offen,
    this.ende,
    this._abBildern,
    this._innen,
  );

  /// Der Aufgabentext aus [html] als ausgeglichenes HTML, leer, wenn keiner darin
  /// steht; `null`, wenn er sich nicht vom Rest trennen lässt.
  String? drucktext(String html) => _abBildern == null
      ? null
      : ausgeglichen(html.substring(offen, _abBildern).trim());
}

/// Allein im Absatz oder mit dem Bild darunter.
final _ueberschrift = RegExp(
  r'<p\b[^>]*>\s*<(strong|b)\b[^>]*>\s*(Bausteine|Bauteile)\s*</\1>\s*(?:</p>|<br\s*/?>)',
  caseSensitive: false,
);

/// Alle Papierfassungen in [html] zu dem Element, dessen Dateiname den Stamm
/// [stamm] hat.
List<PapierStelle> papierZu(String html, String stamm) {
  final marken = _marken(html);
  final aus = <PapierStelle>[];
  for (final (i, m) in marken.indexed) {
    if (m.name != 'div' || m.schliessend || !m.klassen.contains(_druckKlasse)) {
      continue;
    }
    var tiefe = 1;
    var k = i + 1;
    for (; k < marken.length; k++) {
      if (marken[k].name != 'div') continue;
      tiefe += marken[k].schliessend ? -1 : 1;
      if (tiefe == 0) break;
    }
    final innen = marken.sublist(i + 1, k);
    final bild = innen
        .where((b) => istPapierDatei(stamm, b.eigeneDatei('src')))
        .firstOrNull;
    if (bild == null) continue;
    // Die letzte Überschrift vor dem ersten Bild: Im Aufgabentext davor kann
    // die Lehrkraft dasselbe Wort als Überschrift benutzt haben.
    final ueberschrift = _ueberschrift
        .allMatches(html.substring(m.ende, bild.start))
        .lastOrNull;
    aus.add(
      PapierStelle._(
        m.start,
        m.ende,
        k < marken.length ? marken[k].ende : null,
        ueberschrift == null ? null : m.ende + ueberschrift.start,
        innen,
      ),
    );
  }
  return aus;
}

const _druckKlasse = 'ab-nur-drucken';

/// Entspricht der Aufgabentext [druck] einer Papierfassung dem, was das Feld
/// [feld] erzeugt?
bool druckAusFeld(String druck, String? feld) =>
    (druck.isEmpty && (feld == null || feld.isEmpty)) ||
    (druck.isNotEmpty && entsprichtFeld(druck, feld));

/// Elemente mit eigenem Inhalt, die das Plugin in keiner Papierfassung schreibt.
const _eingebettet = {
  'audio', 'canvas', 'embed', 'iframe', 'math', 'object', 'svg', 'video', //
};

/// Weitere Attribute, deren Wert eine Adresse ist.
const _bildAdressen = {'background', 'data', 'poster', 'srcset'};

final _dateiverweis = RegExp(
  r'(?:@@PLUGINFILE@@|/draftfile\.php|/pluginfile\.php)/[^\s"'
  "'"
  r'()<>,]*',
);
final _stilAdresse = RegExp(r'url\(\s*([^)]*)\)', caseSensitive: false);

/// Bringt [marke] in eine Papierfassung etwas anderes als ein Bild der Aufgabe
/// mit dem Dateinamenstamm [stamm]?
bool _bringtFremdes(_Marke marke, String? stamm) {
  if (marke.schliessend) return false;
  if (_eingebettet.contains(marke.name)) return true;
  bool eigenes(String adresse) =>
      stamm != null &&
      _eigeneAdresse.hasMatch(adresse) &&
      istPapierDatei(stamm, _dateiname(adresse));
  for (final (:name, start: _, ende: _, roh: _) in marke.attribute) {
    final wert = marke.wert(name)!.trim();
    if (name == 'src') {
      if (!eigenes(wert)) return true;
    } else if (name == 'href') {
      return true;
    } else {
      final adressen = [
        for (final m in _dateiverweis.allMatches(wert)) m[0]!,
        if (name == 'style')
          for (final m in _stilAdresse.allMatches(wert))
            m[1]!.replaceAll(RegExp('["\']'), '').trim(),
      ];
      if (!adressen.every(eigenes) ||
          adressen.isEmpty && _bildAdressen.contains(name) && wert != '') {
        return true;
      }
    }
  }
  return false;
}

/// Was eine Papierfassung aus Moodle vom Plugin unterscheidet: die [zeilen] ihres
/// Texts, die es nicht schreibt, das [fremde] ohne Text (Marken im Quelltext, die
/// etwas einbetten oder auf andere Dateien und Seiten zeigen), und ob Text des
/// Plugins [fehlt].
typedef PapierAbweichung = ({
  List<String> zeilen,
  List<String> fremde,
  bool fehlt,
});

/// Vergleicht [papier] mit [erzeugt], der Papierfassung, die das Plugin zu
/// derselben Aufgabe schreibt; ohne sie zählt der ganze Text als eigen. Die
/// Bilder der Aufgabe zählen nicht, auch nicht ihre Beschreibung: Sie ist je
/// nach Fassung des Plugins anders.
PapierAbweichung papierAbweichung(String papier, String? erzeugt) {
  final (:text, :fremde) = _papierInhalt(papier);
  final soll = erzeugt == null ? <String>[] : _papierInhalt(erzeugt).text;
  final eigene = [
    for (final z in text)
      if (!soll.remove(z)) z,
  ];
  return (zeilen: eigene, fremde: fremde, fehlt: soll.isNotEmpty);
}

({List<String> text, List<String> fremde}) _papierInhalt(String papier) {
  final marken = _marken(papier);
  final stamm = [
    for (final m in marken)
      ?RegExp(r'^(.+)-(?:bausteine|bauteile)\.svg$')
          .firstMatch(m.eigeneDatei('src') ?? '')?[1],
  ].firstOrNull;
  final ohneBilder = StringBuffer();
  var ab = 0;
  final fremde = <String>[];
  for (final m in marken) {
    if (_bringtFremdes(m, stamm)) {
      fremde.add(papier.substring(m.start, m.ende));
    } else if (m.name == 'img') {
      ohneBilder.write(papier.substring(ab, m.start));
      ab = m.ende;
    }
  }
  ohneBilder.write(papier.substring(ab));
  final text = htmlAlsLesetext('$ohneBilder', hoechstens: papier.length);
  return (
    text: [
      for (final z in text.split('\n'))
        if (z.isNotEmpty) z,
    ],
    fremde: fremde,
  );
}

/// Verweist eines der [felder] (Name zu Quelltext) auf die Datei [dateiname]
/// oder zeigt es ihre Papierfassung? Sonst ist die Datei ein Rest früherer
/// Fassungen.
bool verweistAuf(Map<String, String> felder, String dateiname) =>
    felder.values.any(
      (html) =>
          _marken(html)
              .any((m) => _adressen.any((a) => m.datei(a) == dateiname)) ||
          papierZu(html, p.basenameWithoutExtension(dateiname)).isNotEmpty,
    );

/// Die sicher erkannte Stelle eines Elements in den Feldern einer Aktivität.
final class SeitenStelle {
  /// Name des Felds (`page`, `introeditor` …), in dem Rahmen und Papierfassung
  /// stehen.
  final String feld;

  final Map<String, String> _felder;
  final String _dateiname;
  final _Marke _rahmen;
  final PapierStelle _papier;

  SeitenStelle._(
    this.feld,
    this._felder,
    this._dateiname,
    this._rahmen,
    this._papier,
  );

  String get _html => _felder[feld]!;

  /// Sucht die Stelle des Elements [dateiname] in den [felder]n (Name zu
  /// Quelltext) einer Aktivität. [herunterladen] und [vollbild] sind die Rechte,
  /// die die Schalter der Aufgabe dem Rahmen geben. Wirft [StelleUnklar], wenn
  /// die Stelle nicht genau einmal da ist oder ihr Ersetzen etwas verlöre, das
  /// nicht vom Plugin stammt.
  static SeitenStelle suche(
    Map<String, String> felder,
    String dateiname, {
    required bool herunterladen,
    required bool vollbild,
  }) {
    final stamm = p.basenameWithoutExtension(dateiname);
    final rahmen = [
      for (final MapEntry(key: feld, value: html) in felder.entries)
        for (final r in rahmenZu(html, dateiname)) (feld, r._marke),
    ];
    final papier = [
      for (final MapEntry(key: feld, value: html) in felder.entries)
        for (final s in papierZu(html, stamm)) (feld, s),
    ];
    if (rahmen.isEmpty && papier.isEmpty) {
      throw const StelleUnklar(
        'Die Aktivität bindet die Datei des Elements nicht mit einem Rahmen aus '
        'ihren eigenen Dateien ein.',
      );
    }
    if (rahmen.isEmpty) {
      throw const StelleUnklar(
        'Die Papierfassung steht auf der Seite, der Rahmen des Elements fehlt.',
      );
    }
    if (rahmen.length > 1) {
      throw StelleUnklar(
        'Der Rahmen des Elements steht ${rahmen.length}-mal in der Aktivität.',
      );
    }
    if (papier.isEmpty) {
      throw const StelleUnklar(
        'Die Papierfassung des Elements fehlt auf der Seite oder ist nicht '
        'mehr zu erkennen.',
      );
    }
    if (papier.length > 1) {
      throw StelleUnklar(
        'Die Papierfassung des Elements steht ${papier.length}-mal in der '
        'Aktivität.',
      );
    }
    final (feld, marke) = rahmen.single;
    final (papierFeld, stelle) = papier.single;
    if (feld != papierFeld) {
      throw const StelleUnklar(
        'Rahmen und Papierfassung des Elements stehen in verschiedenen Feldern '
        'der Aktivität.',
      );
    }
    _pruefeRahmen(marke, herunterladen: herunterladen, vollbild: vollbild);
    final html = felder[feld]!;
    _pruefePapier(html, stamm, stelle);
    if (marke.start >= stelle.start && marke.start < stelle.ende!) {
      throw const StelleUnklar(
        'Der Rahmen des Elements steht in seiner Papierfassung.',
      );
    }
    return SeitenStelle._(feld, felder, dateiname, marke, stelle);
  }

  static void _pruefeRahmen(
    _Marke rahmen, {
    required bool herunterladen,
    required bool vollbild,
  }) {
    final namen = [for (final a in rahmen.attribute) a.name];
    if (namen.toSet().length != namen.length || namen.contains('srcdoc')) {
      throw const StelleUnklar(
        'Der Rahmen des Elements hat Angaben, die das Plugin nicht erkennt.',
      );
    }
    final rechte = _woerter(rahmen.wert('sandbox')?.toLowerCase());
    final soll = {'allow-scripts', if (herunterladen) 'allow-downloads'};
    if (rechte.length != soll.length ||
        !rechte.containsAll(soll) ||
        namen.contains('allow') ||
        namen.contains('allowfullscreen') != vollbild) {
      throw const StelleUnklar(
        'Der Rahmen hat andere Rechte (Herunterladen, Vollbild), als die '
        'Schalter der Aufgabe vorsehen.',
      );
    }
  }

  static void _pruefePapier(String html, String stamm, PapierStelle papier) {
    if (papier.ende == null || papier._abBildern == null) {
      throw const StelleUnklar(
        'Die Papierfassung des Elements ist verändert; ihr Aufgabentext lässt '
        'sich nicht vom Rest trennen.',
      );
    }
    // Ein Bild oder ein Verweis der Lehrkraft ginge mit dem Block verloren, und
    // eine Seite hat in Moodle keine alten Versionen.
    final fremd = papier._innen.any(
      (m) => m.start >= papier._abBildern && _bringtFremdes(m, stamm),
    );
    if (fremd) {
      throw const StelleUnklar(
        'In der Papierfassung des Elements stehen Bilder, Verweise oder Rahmen, '
        'die nicht von ihm stammen.',
      );
    }
  }

  /// Wirft [StelleUnklar], wenn eine der [neuen] Dateien des Elements eine
  /// andere überschriebe, die schon in der Aktivität steht. Zum Element gehört
  /// nur, was sein Rahmen und seine alte Papierfassung zeigen. [vorhanden] sind
  /// die Dateien, die moocp mit der Aktivität gelesen hat.
  ///
  /// Verglichen wird ohne Groß- und Kleinschreibung, denn im Ordner unter
  /// Windows wären es dieselben Dateien, und über alle Felder: Im Ordner liegen
  /// die Dateien aller Felder zusammen, nur am Namen zu unterscheiden.
  void pruefeDateien(Iterable<String> neuen, Iterable<String> vorhanden) {
    final eigene = {
      _dateiname.toLowerCase(): _rahmen.dateiort('src'),
      for (final m in _papier._innen)
        if (m.start >= _papier._abBildern!)
          if (m.eigeneDatei('src') case final name?)
            name.toLowerCase(): m.dateiort('src'),
    };
    for (final name in neuen) {
      final klein = name.toLowerCase();
      final ort = eigene[klein];
      final fremd = [
        for (final MapEntry(key: feld, value: html) in _felder.entries)
          for (final m in _marken(html))
            for (final a in _adressen)
              if (m.datei(a) case final n? when n.toLowerCase() == klein)
                if (feld != this.feld || m.dateiort(a) != ort) n,
        for (final n in vorhanden)
          if (n.toLowerCase() == klein && (ort == null || n != name)) n,
      ].firstOrNull;
      if (fremd != null) {
        throw StelleUnklar(
          'In der Aktivität gibt es schon eine Datei ${zitat(fremd)}, die nicht sicher '
          'zu diesem Element gehört. Die neue Fassung bringt eine Datei mit '
          'demselben Namen mit und würde sie überschreiben.',
        );
      }
    }
  }

  /// Der Quelltext des Felds mit Rahmen und Papierfassung von [neu]. Vom Rahmen
  /// bleibt, was die Lehrkraft einstellt (Höhe, Titel, `style` …). Der
  /// Aufgabentext der Papierfassung bleibt, außer er steht auch über dem
  /// Element ([wirdDarueberGedruckt]). [feldText] ist das Feld `aufgabentext`
  /// der Aufgabe; ein Text, der davon abweicht, ist einen Hinweis wert.
  ({String html, List<TauschHinweis> hinweise}) ersetze(
    ElementDatei neu, {
    required String? feldText,
  }) {
    if (neu.dateiname != _dateiname) {
      throw ArgumentError.value(neu.dateiname, 'neu', 'nicht $_dateiname');
    }
    final stamm = p.basenameWithoutExtension(_dateiname);
    final druck = _papier.drucktext(_html)!;
    final darueber = _html.substring(0, min(_rahmen.start, _papier.start));
    final doppelt = wirdDarueberGedruckt(darueber, druck);
    final neuesPapier = papierZu(neu.papierfassung, stamm).single;
    final papier = neu.papierfassung.replaceRange(
      neuesPapier.offen,
      neuesPapier._abBildern,
      druck.isEmpty || doppelt ? '\n' : '\n$druck\n',
    );
    final edits = [
      ..._rahmenEdits(_marken(neu.rahmen).first),
      (_papier.start, _papier.ende!, papier),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    var html = _html;
    for (final (von, bis, text) in edits) {
      html = html.replaceRange(von, bis, text);
    }
    return (
      html: html,
      hinweise: [
        if (doppelt)
          (
            satz:
                'Der Aufgabentext steht über dem Element und wird von dort '
                'gedruckt; in der Papierfassung stand er ein zweites Mal und ist '
                'dort entfallen.',
            ausMoodle: null,
          )
        else if (druck.isNotEmpty) ...[
          (
            satz: stehtDarueber(darueber, druck)
                ? 'Der Aufgabentext der Papierfassung ist geblieben: Er steht '
                      'auch über dem Element, aber es ist nicht sicher, dass er '
                      'von dort gedruckt wird. Im Druck steht er vielleicht '
                      'doppelt; dann kann er in der Papierfassung entfallen.'
                : 'Der Aufgabentext der Papierfassung ist geblieben: Über dem '
                      'Element steht er nicht oder nicht mit diesen Worten. '
                      'Diese Fassung sehen Lernende nur im Druck. Besser steht er '
                      'einmal über dem Element, für Bildschirm und Druck.',
            ausMoodle: null,
          ),
          if (!druckAusFeld(druck, feldText))
            (
              satz:
                  'Der Aufgabentext der Papierfassung weicht vom Feld '
                  'aufgabentext ab und ist unverändert geblieben.',
              ausMoodle: null,
            ),
        ],
        ...ersetztePapierfassung(
          _html.substring(_papier._abBildern!, _papier.ende),
          neu.papierfassung.substring(neuesPapier._abBildern!),
        ),
      ],
    );
  }

  List<(int, int, String)> _rahmenEdits(_Marke neu) => [
    for (final name in const ['src', 'sandbox', 'class'])
      if (neu.attribut(name)?.roh case final wert?)
        switch (_rahmen.attribut(name)) {
          final alt? => (alt.start, alt.ende, '$name=$wert'),
          null => (
            _rahmen.start + '<iframe'.length,
            _rahmen.start + '<iframe'.length,
            ' $name=$wert',
          ),
        },
  ];
}

/// Was im ersetzten Teil der Papierfassung [alt] anders stand als in [neu]:
/// Text und Bildbeschreibungen, dazu der Platz zum Zeichnen.
List<TauschHinweis> ersetztePapierfassung(String alt, String neu) {
  String text(String html) => htmlAlsLesetext(html, hoechstens: html.length);
  int felder(String html) => [
    for (final m in _marken(html))
      if (m.klassen.any((k) => k.startsWith(zeichenplatzKlasse))) m,
  ].length;
  final (alteFelder, neueFelder) = (felder(alt), felder(neu));
  return [
    if (text(alt) != text(neu))
      (
        satz:
            'Die Papierfassung wich von der des Plugins ab und ist ersetzt. '
            'Vorher stand dort:',
        ausMoodle: htmlAlsLesetext(alt),
      ),
    if (alteFelder != neueFelder)
      (
        satz:
            'Der Platz zum Zeichnen in der Papierfassung hat jetzt '
            '$neueFelder statt $alteFelder Felder.',
        ausMoodle: null,
      ),
  ];
}

/// Die Attribute mit einer Adresse; dieselben, in denen moocp Dateien sucht.
const _adressen = ['src', 'href'];

Set<String> _woerter(String? wert) => {
  ...?wert?.split(RegExp(r'\s+')).where((w) => w.isNotEmpty),
};

typedef _Attribut = ({String name, int start, int ende, String? roh});

/// Eine Marke im Quelltext mit ihrer Lage.
final class _Marke {
  final String name;
  final bool schliessend;
  final int start;
  final int ende;

  /// Die Attribute in ihrer Reihenfolge, Namen klein geschrieben; [_Attribut.roh]
  /// ist der Wert, wie er dasteht, mit Anführungszeichen.
  final List<_Attribut> attribute;

  _Marke(this.name, this.schliessend, this.start, this.ende, this.attribute);

  _Attribut? attribut(String name) =>
      attribute.where((a) => a.name == name).firstOrNull;

  /// Der Wert eines Attributs ohne Anführungszeichen, Zeichenreferenzen
  /// aufgelöst; `null`, wenn es fehlt.
  String? wert(String name) {
    final a = attribut(name);
    if (a == null) return null;
    final roh = a.roh ?? '';
    final ohne = roh.startsWith('"') || roh.startsWith("'")
        ? roh.substring(1, roh.length - 1)
        : roh;
    return zeichenAufgeloest(ohne);
  }

  Set<String> get klassen => _woerter(wert('class'));

  /// Name der Datei von Moodle, auf die das Attribut zeigt.
  String? datei(String attribut) {
    final adresse = wert(attribut)?.trim();
    if (adresse == null || !_dateiadresse.hasMatch(adresse)) return null;
    return _dateiname(adresse);
  }

  /// Wo die Datei liegt, auf die das Attribut zeigt: gleich nur für dieselbe
  /// Datei, nicht für eine gleichnamige in einem anderen Bereich oder Ordner.
  String? dateiort(String attribut) {
    final adresse = wert(attribut)?.trim().split(RegExp('[?#]')).first;
    if (adresse == null) return null;
    final eigene = _eigeneAdresse.firstMatch(adresse);
    return _dekodiert(
      eigene == null ? adresse : adresse.substring(eigene.start),
    );
  }

  /// Wie [datei], aber nur für eine Datei des Felds selbst. Eine Adresse unter
  /// `pluginfile.php` gehört einer anderen Stelle in Moodle.
  String? eigeneDatei(String attribut) =>
      _eigeneAdresse.hasMatch(wert(attribut)?.trim() ?? '')
      ? datei(attribut)
      : null;
}

String _dateiname(String adresse) =>
    _dekodiert(adresse.split(RegExp('[?#]')).first.split('/').last);

String _dekodiert(String adresse) {
  try {
    return Uri.decodeComponent(adresse);
  } on ArgumentError {
    return adresse;
  } on FormatException {
    return adresse;
  }
}

// Im Quelltext aus dem Formular von Moodle stehen Dateien des Felds als Adresse
// im Entwurfsbereich, in frisch geschriebenen Texten als Platzhalter.
final _eigeneAdresse = RegExp(
  r'^@@PLUGINFILE@@/|/draftfile\.php/\d+/user/draft/\d+/',
);
final _dateiadresse = RegExp('${_eigeneAdresse.pattern}|/pluginfile\\.php/');

final _markeOderKommentar = RegExp(
  r'''<!--|<(/?)([a-zA-Z][^\s/>]*)((?:"[^"]*"|'[^']*'|[^'">])*)>''',
);
final _attribut = RegExp(
  r'''([^\s"'>/=]+)(?:\s*=\s*("[^"]*"|'[^']*'|[^\s"'>]+))?''',
);

/// Elemente, deren Inhalt der Browser als Text liest; `<iframe` darin ist kein
/// Rahmen.
const _nurText = {'script', 'style', 'textarea', 'title', 'iframe', 'xmp'};

/// Alle Marken in [html], ohne die in Kommentaren und in [_nurText].
List<_Marke> _marken(String html) {
  final aus = <_Marke>[];
  var ab = 0;
  while (true) {
    final m = _markeOderKommentar.allMatches(html, ab).firstOrNull;
    if (m == null) return aus;
    if (m[2] == null) {
      final ende = html.indexOf('-->', m.end);
      if (ende < 0) return aus;
      ab = ende + 3;
      continue;
    }
    final name = m[2]!.toLowerCase();
    final innen = m.end - 1 - m[3]!.length;
    aus.add(
      _Marke(name, m[1] == '/', m.start, m.end, [
        for (final a in _attribut.allMatches(m[3]!))
          (
            name: a[1]!.toLowerCase(),
            start: innen + a.start,
            ende: innen + a.end,
            roh: a[2],
          ),
      ]),
    );
    ab = m.end;
    if (m[1] == '' && _nurText.contains(name)) {
      final ende = html.indexOf(RegExp('</$name', caseSensitive: false), ab);
      if (ende < 0) return aus;
      ab = ende;
    }
  }
}
