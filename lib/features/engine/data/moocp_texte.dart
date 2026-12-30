/// Liest die Antworten der Werkzeuge von moocp, die es nur als Text gibt. Die
/// Muster sind eng: Eine Zeile, die nicht passt, ist ein [Lesefehler], nie eine
/// Aufgabe weniger im Bericht. Namen aus Moodle stehen in den Zeilen; ein
/// Anführungszeichen darin schadet nicht, weil das Ende der Zeile feststeht.
library;

import 'package:path/path.dart' as p;

/// Etwas aus Moodle ließ sich nicht lesen; [grund] steht im Bericht.
final class Lesefehler implements Exception {
  final String grund;

  const Lesefehler(this.grund);

  @override
  String toString() => 'Lesefehler: $grund';
}

/// Eine Fragensammlung oder eine Kategorie darin.
typedef Benannt = ({int id, String name});

/// Ein Platz in einem Test. [typ] ist `null`, wenn moocp ihn nicht erkennt,
/// [frage] die questionid, wenn der Platz eine nennt.
typedef Platz = ({String? typ, String name, int? frage});

/// Die Plätze eines Tests und wie viele Zufallsplätze aus welcher Sammlung
/// (cmid) ziehen, soweit moocp es nennt.
typedef Testaufbau = ({List<Platz> plaetze, Map<int, int> zufallJeSammlung});

List<String> _zeilen(String text) => text.replaceAll('\r\n', '\n').split('\n');

Never _unverstanden(String werkzeug) => throw Lesefehler(
  'Die Antwort von $werkzeug ist nicht verstanden: Eine Zeile hat nicht die '
  'erwartete Form.',
);

/// Die Sammlungen aus der Antwort von `fragensammlungen`
/// (moocp, `lib/mcp/bereiche/fragen.dart`).
List<Benannt> leseSammlungen(String text) {
  final zeilen = [
    for (final z in _zeilen(text))
      if (z.trim().isNotEmpty) z,
  ];
  if (zeilen.isNotEmpty &&
      zeilen.first == 'Keine Fragensammlung in diesem Kurs.') {
    return const [];
  }
  if (zeilen.isEmpty) _unverstanden('fragensammlungen');
  final muster = RegExp(
    r'^(\d+) „(.*)" \((?:geteilt|eigene Fragensammlung eines Tests)\)$',
  );
  return [
    for (final z in zeilen)
      if (muster.firstMatch(z) case final m?)
        (id: int.parse(m[1]!), name: m[2]!)
      else
        _unverstanden('fragensammlungen'),
  ];
}

/// Die Kategorien der Sammlung [sammlung], die `fragen_lesen` ausgegeben hat
/// (moocp, `lib/moodle/fragen/lesen.dart`), mit der Zahl der Fragen in der
/// Datei. Eine nicht leere Kategorie ohne Datei steht unter `ohneDatei`; mit
/// [nurKategorie] war nur diese verlangt.
({List<({Benannt kategorie, int fragen})> gelesen, List<Benannt> ohneDatei})
leseKategorien(String text, {required int sammlung, int? nurKategorie}) {
  final zeilen = _zeilen(text);
  if (zeilen.first !=
      'Sammlung cmid $sammlung, Kategorien (id „Name" (Anzahl)):') {
    _unverstanden('fragen_lesen');
  }
  final listenEnde = zeilen.indexOf('');
  if (listenEnde < 0) _unverstanden('fragen_lesen');
  final muster = RegExp(r'^  (?:  )*(\d+) „(.*)" \((\d+)\)$');
  final verlangt = <int, Benannt>{};
  for (final z in zeilen.sublist(1, listenEnde)) {
    final m = muster.firstMatch(z);
    if (m == null) _unverstanden('fragen_lesen');
    final id = int.parse(m[1]!);
    if (nurKategorie == null ? m[3] != '0' : id == nurKategorie) {
      verlangt[id] = (id: id, name: m[2]!);
    }
  }
  if (nurKategorie != null && verlangt.isEmpty) {
    throw const Lesefehler('Die Kategorie gibt es nicht mehr.');
  }
  final datei = RegExp(
    r'^Kategorie „.*" \((\d+) Fragen\) -> .*[\\/]kategorie-(\d+)\.xml$',
  );
  final fragen = <int, int>{};
  for (final z in zeilen.skip(listenEnde)) {
    if (!z.startsWith('Kategorie ')) continue;
    if (nurKategorie != null && z.endsWith('" ist leer.')) continue;
    final m = datei.firstMatch(z);
    final id = m == null ? null : int.parse(m[2]!);
    if (id == null || !verlangt.containsKey(id) || fragen.containsKey(id)) {
      _unverstanden('fragen_lesen');
    }
    fragen[id] = int.parse(m![1]!);
  }
  return (
    gelesen: [
      for (final k in verlangt.values)
        if (fragen[k.id] case final zahl?) (kategorie: k, fragen: zahl),
    ],
    ohneDatei: [
      for (final k in verlangt.values)
        if (!fragen.containsKey(k.id)) k,
    ],
  );
}

/// Die Plätze des Tests [cmid] aus der Antwort von `test_lesen`
/// (moocp, `lib/moodle/test/aufbau.dart`).
Testaufbau leseTest(String text, {required int cmid}) {
  final zeilen = _zeilen(text);
  final kopf = RegExp(r'^Test cmid (\d+): (\d+) Plätze auf \d+ Seite\(n\), ')
      .firstMatch(zeilen.first);
  if (kopf == null || int.parse(kopf[1]!) != cmid) _unverstanden('test_lesen');
  final muster = RegExp(
    r'^  S\.(?:\d+|\?) · \d+ · (\S+) · „(.*)" · \S+ P\.(?: · (\d+))?'
    r'(?: · erst nach der vorigen Frage)?$',
  );
  final plaetze = <Platz>[
    for (final z in zeilen)
      if (z.startsWith('  S.'))
        if (muster.firstMatch(z) case final m?)
          (
            typ: m[1] == '?' ? null : m[1],
            name: m[2]!,
            frage: m[3] == null ? null : int.parse(m[3]!),
          )
        else
          _unverstanden('test_lesen'),
  ];
  if (plaetze.length != int.parse(kopf[2]!)) _unverstanden('test_lesen');
  final herkunft = zeilen.where((z) => z.startsWith('Herkunft: ')).firstOrNull;
  final zufall = plaetze.where((p) => p.typ == 'random').length;
  return (
    plaetze: plaetze,
    zufallJeSammlung: {
      // Mit diesem Satz zieht jeder Zufallsplatz aus der Sammlung des Tests.
      if (zufall > 0 &&
          herkunft != null &&
          herkunft.startsWith(
            'Herkunft: Kein Platz zeigt das Abzeichen einer ',
          ))
        cmid: zufall
      else if (herkunft != null)
        for (final m in _zufallHerkunft.allMatches(herkunft))
          int.parse(m[2]!): int.parse(m[1]!),
    },
  );
}

final _zufallHerkunft = RegExp(
  r'(\d+) (?:Zufallsplatz zieht|Zufallsplätze ziehen) aus '
  r'(?:der Bank dieses Tests|Bank „.*?"|Bank nicht in der Bankliste dieses '
  r'Kurses) \(cmid (\d+)',
);

/// Was eine schreibende Antwort von moocp für den weiteren Ablauf bedeutet.
/// Namen aus Moodle im Text können hier nur zur vorsichtigeren Seite täuschen:
/// Dann unterbleibt eine Wiederholung.
extension type const Schreibtext(String text) {
  bool get ausgangUnklar => text.contains('Ausgang unklar');

  /// Die Lehrkraft hat abgelehnt oder nicht rechtzeitig entschieden
  /// (`nichtAusgefuehrt`, `lib/moodle/codeausnahme.dart`,
  /// `lib/mcp/werkzeug_aufrufe.dart`).
  bool get abgelehnt =>
      text.contains('Nicht ausgeführt: in der App abgelehnt') ||
      text.contains('Die Lehrkraft hat die Codeausnahme nicht erteilt') ||
      text.contains('Die Codeausnahme ist nicht erteilt') ||
      RegExp(r'Die Lehrkraft hat den Aufruf von .* nicht freigegeben')
          .hasMatch(text);

  /// Moodle hat das Plugin „Import question as new version“ nicht.
  bool get versionPluginFehlt => text.contains('qbank_importasversion');

  /// moocp nennt irgendeinen Mangel.
  bool get bemaengelt => RegExp(
    'verified: false|ABGEBROCHEN|Abgebrochen|NICHT alles eingespielt|'
    'NICHT bestanden|Nicht gespeichert|Nicht geschrieben',
  ).hasMatch(text);

  bool get nichtAlles => text.contains('NICHT alles eingespielt');

  /// Die Sachnummer der Frage, deren Rundlaufprobe allein daran durchfiel, dass
  /// ein Schutzdienst vor Moodle das Speichern des Bearbeitungsformulars
  /// angehalten hat; `null`, sobald die Antwort noch irgendetwas anderes
  /// bemängelt (moocp, `lib/moodle/fragen_version.dart` und
  /// `lib/moodle/rundlaufprobe.dart`).
  String? get nurSpeichernAngehalten {
    final zeilen = text.replaceAll('\r\n', '\n').split('\n');
    final befunde = [
      for (final (i, z) in zeilen.indexed)
        if (z.contains('Befund:')) i,
    ];
    if (befunde.length != 1) return null;
    final befund = befunde.single;
    if (befund == 0 || !zeilen[befund].startsWith(_speichernAngehalten)) {
      return null;
    }
    // Hinter dem Befund stünden weitere Zeilen der Probe: was nicht geprüft
    // ist oder eine stehen gebliebene Probeversion.
    final danach = befund + 1 < zeilen.length ? zeilen[befund + 1] : '';
    if (danach.isNotEmpty && !_uebrige.hasMatch(danach)) return null;
    final frage = _probeGescheitert.firstMatch(zeilen[befund - 1]);
    if (frage == null) return null;
    final sonst = [
      for (final (i, z) in zeilen.indexed)
        if (i != befund &&
            i != befund - 1 &&
            !_kopfNichtAlles.hasMatch(z) &&
            !z.startsWith('Aktion ') &&
            !_uebrige.hasMatch(z))
          z,
    ].join('\n');
    return Schreibtext(sonst).bemaengelt ? null : frage[1];
  }

  /// Der Stand jeder der [anzahl] Aufgaben („ausgeführt“, „gescheitert“,
  /// „unklar“, „nicht versucht“) in der Reihenfolge des Aufrufs; `null`, wenn
  /// die Zeilen fehlen oder nicht zur Zahl passen.
  List<String>? aktionen(int anzahl) {
    final zeilen = RegExp(
      r'^Aktion (\d+): (ausgeführt|gescheitert|unklar|nicht versucht) – ',
      multiLine: true,
    ).allMatches(text).toList();
    return zeilen.length == anzahl &&
            zeilen.indexed.every((e) => int.parse(e.$2[1]!) == e.$1 + 1)
        ? [for (final m in zeilen) m[2]!]
        : null;
  }
}

const _speichernAngehalten =
    '  Befund: Speichern des Bearbeitungsformulars abgelehnt: Der Schutzdienst '
    'vor Moodle hat das Formular angehalten: Er verlangt eine Prüfung, die nur '
    'ein Mensch im Browser bestehen kann. Nichts gespeichert.';

final _probeGescheitert = RegExp(
  r'^„.*" \(Sachnummer (.+)\): Rundlaufprobe NICHT bestanden\. Zurückgelesene '
  r'Version \d+ wurde weder gelöscht noch auf Entwurf gesetzt: Das Plugin '
  r'bestätigt ihre Herkunft nicht direkt\. Sie kann in Tests aktiv sein; die '
  r'Lehrkraft prüft sie in der Fragenbank\.$',
);

final _kopfNichtAlles = RegExp(
  r'^NICHT alles eingespielt: Sammlung cmid \d+, Kategorie „.*"\. '
  r'verified: false$',
);

final _uebrige = RegExp(
  r'^Abgebrochen: die übrigen \d+ Frage\(n\) wurden nicht angefasst\.$',
);

/// Der Anfang eines Pfads: Laufwerk, `file:`, eine Variable oder `~` davor, eine
/// Freigabe im Netz oder ein Schrägstrich am Anfang eines Worts. Davor steht
/// kein Zeichen, das den Schrägstrich zum Teil eines Worts oder einer Webadresse
/// macht („und/oder“, `https://…`).
///
/// Wo ein Pfad mit Leerzeichen endet, ist nicht zu erkennen. Er reicht deshalb
/// bis zum nächsten Zeichen, das in keinem steht: Lieber fehlt der Satz dahinter
/// als dass ein Name stehen bleibt. Adressen in Moodle nennen keinen Benutzer und
/// bleiben.
final _pfad = RegExp(
  r'(?:file:[\\/]|(?<![A-Za-z])[A-Za-z]:[\\/]|%\w+%[\\/]|\$[\w:]+[\\/]|'
  r'~[^\s\\/]*[\\/]|\\\\|(?<![\w:])//(?=[^\s/])|'
  r'(?<![\wäöüÄÖÜß.<\\/])(?!/(?:course|mod|question)/)[\\/](?=[^\s\\/]))'
  r'[^\n"„“”<>|]*',
);

/// [text] von moocp für den Bericht: ohne die Zeilen, die nur den Stand der
/// Reihe wiederholen, ohne absolute Pfade (sie nennen den Benutzer von Windows)
/// und gekürzt. Bei einem langen Text steht der Grund am Ende.
String kurzeMeldung(String text, Iterable<String> wurzeln) {
  var t = text
      .replaceAll('\r\n', '\n')
      .split('\n')
      .where(
        (z) => !RegExp(
          r'^(Aktion \d+: |Nicht geschrieben: |Abgebrochen: die übrigen )',
        ).hasMatch(z),
      )
      .join('\n');
  for (final w in wurzeln) {
    for (final s in {w, p.posix.joinAll(p.split(w)), w.replaceAll('\\', '/')}) {
      t = t.replaceAll(
        RegExp(
          '${RegExp.escape(s)}(?:[\\\\/]|(?![\\w-]))',
          caseSensitive: false,
        ),
        '',
      );
    }
  }
  t = t.replaceAll(_pfad, '(Pfad)').replaceAll(RegExp(r'\s+'), ' ').trim();
  final zeichen = t.runes.toList();
  return zeichen.length <= 600
      ? t
      : '${String.fromCharCodes(zeichen.take(180))} … '
            '${String.fromCharCodes(zeichen.skip(zeichen.length - 400))}';
}
