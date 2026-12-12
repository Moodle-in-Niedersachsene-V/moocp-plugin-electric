import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;

const _standardPfad = r'C:\maxima-5.50.0\bin\maxima.bat';

/// Pfad zu `maxima.bat` bzw. `maxima`: Umgebungsvariable `MAXIMA`, sonst der
/// Standardpfad des Baukastens; `null`, wenn es kein Maxima gibt.
///
/// Eine Angabe in `MAXIMA` mit Verzeichnis, die es nicht gibt, zählt als
/// „kein Maxima“ und nicht als Pfad: Die Tests werden dann mit Hinweis
/// übersprungen, statt an einem Prozessfehler zu scheitern. Ein bloßer Name
/// (`maxima`) wird über `PATH` aufgelöst und so übernommen.
String? maximaPfad() {
  final umgebung = Platform.environment['MAXIMA'];
  if (umgebung != null && umgebung.isNotEmpty) {
    final hatVerzeichnis = umgebung.contains('/') || umgebung.contains(r'\');
    return !hatVerzeichnis || File(umgebung).existsSync() ? umgebung : null;
  }
  return File(_standardPfad).existsSync() ? _standardPfad : null;
}

/// Für `skip:` bei Tests mit Maxima: `null`, wenn Maxima da ist, sonst der
/// Hinweis, der beim Überspringen erscheint.
String? get maximaFehlt => maximaPfad() == null
    ? 'Maxima nicht gefunden (Umgebungsvariable MAXIMA auf maxima bzw. '
          'maxima.bat setzen oder $_standardPfad installieren).'
    : null;

/// Liest die Zeilen `<marke> <nr> <ms> <wert>` aus einer Maxima-Ausgabe.
/// Der Wert ist eine Maxima-Liste aus ganzen Zahlen (als JSON lesbar) oder
/// `false`. Wirft [StateError], wenn Ergebnisse fehlen.
List<({Object? ergebnis, int ms})> leseErgebnisse(
  String ausgabe,
  String marke,
  int anzahl,
) {
  final muster = RegExp('^$marke (\\d+) (\\d+) (.*)\$');
  final ergebnisse = <int, ({Object? ergebnis, int ms})>{};
  for (final zeile in const LineSplitter().convert(ausgabe)) {
    final m = muster.firstMatch(zeile.trim());
    if (m == null) continue;
    ergebnisse[int.parse(m[1]!)] = (
      ergebnis: jsonDecode(m[3]!),
      ms: int.parse(m[2]!),
    );
  }
  if (ergebnisse.length != anzahl ||
      [for (var i = 0; i < anzahl; i++) ergebnisse[i]].contains(null)) {
    throw StateError('Maxima lieferte nicht alle Ergebnisse:\n$ausgabe');
  }
  return [for (var i = 0; i < anzahl; i++) ergebnisse[i]!];
}

/// Eine Antwort für [maximaErgebnisse]; mit [grenze] gilt `lk_grenze` nur für
/// diese Antwort.
typedef MaximaEintrag = ({String name, Object? antwort, int? grenze});

/// Ergebnisse von `lk_bewerte` für eine Aufgabe ([aufgabeMaxima], erstes
/// Argument) und viele Antworten in einem einzigen Maxima-Lauf, mit der
/// Rechenzeit je Antwort. Die Antwort darf beliebiges JSON sein, auch eine
/// ungültige Antwort.
Future<List<({Object? ergebnis, int ms})>> maximaErgebnisse(
  String aufgabeMaxima,
  List<MaximaEintrag> eintraege,
) async {
  final zeilen = ['lk_a: $aufgabeMaxima\$', 'lk_grenze0: lk_grenze\$'];
  for (final (i, e) in eintraege.indexed) {
    if (e.grenze != null) zeilen.add('lk_grenze: ${e.grenze}\$');
    zeilen.add('lk_t0: elapsed_real_time()\$');
    zeilen.add('lk_r: lk_bewerte(lk_a, ${jsonEncode(e.antwort)})\$');
    zeilen.add('lk_grenze: lk_grenze0\$');
    zeilen.add(
      'printf(true, "LKERG ~d ~d ~a~%", $i, '
      'round(1000*(elapsed_real_time() - lk_t0)), string(lk_r))\$',
    );
  }
  return leseErgebnisse(
    await fuehreMaximaAus(zeilen.join('\n')),
    'LKERG',
    eintraege.length,
  );
}

/// Ergebnisse von `lk_suche` (der beste Hinweis oder `false`) für eine Aufgabe
/// und viele Antworten `[bl, aus]` in einem Maxima-Lauf.
Future<List<({Object? ergebnis, int ms})>> maximaSuchen(
  String aufgabeMaxima,
  List<MaximaEintrag> eintraege,
) async {
  final zeilen = ['lk_a: $aufgabeMaxima\$'];
  for (final (i, e) in eintraege.indexed) {
    zeilen.add('lk_t0: elapsed_real_time()\$');
    zeilen.add('lk_r: lk_suche(lk_a, ${jsonEncode(e.antwort)})\$');
    zeilen.add(
      'printf(true, "LKSUCHE ~d ~d ~a~%", $i, '
      'round(1000*(elapsed_real_time() - lk_t0)), string(lk_r))\$',
    );
  }
  return leseErgebnisse(
    await fuehreMaximaAus(zeilen.join('\n')),
    'LKSUCHE',
    eintraege.length,
  );
}

/// Führt Maxima-Code aus, nachdem der Prüfkern (`logo-kern.mac`) und die
/// Dateien in [zusatz] geladen sind, und gibt die Standardausgabe zurück.
/// Wirft [StateError] bei Fehlern oder nach 15 Minuten.
Future<String> fuehreMaximaAus(
  String code, {
  List<String> zusatz = const [],
}) async {
  final exe = maximaPfad();
  if (exe == null) throw StateError(maximaFehlt!);
  final kern = p.join(
    (await findeWebOrdner()).path,
    'logik',
    'kern',
    'logo-kern.mac',
  );

  // Maxima versteht unter Windows nur Pfade mit „/“. Die äußere Datei wird per
  // -b ausgeführt (mit Echo), der eigentliche Code per batchload (ohne Echo).
  String mit(String pfad) => p.absolute(pfad).replaceAll(r'\', '/');
  final ordner = Directory.systemTemp.createTempSync('lk-');
  try {
    final innen = File(p.join(ordner.path, 'code.mac'));
    final aussen = File(p.join(ordner.path, 'lauf.mac'));
    final laden = [
      kern,
      ...zusatz,
    ].map((d) => 'batchload("${mit(d)}")\$').join('\n');
    innen.writeAsStringSync('$laden\n$code\n');
    aussen.writeAsStringSync('batchload("${mit(innen.path)}")\$\n');

    // .bat-Dateien lassen sich unter Windows nur über cmd starten.
    final (programm, argumente) = Platform.isWindows
        ? ('cmd.exe', ['/d', '/c', exe, '--very-quiet', '-b', mit(aussen.path)])
        : (exe, ['--very-quiet', '-b', aussen.path]);
    // Zeitlimit, damit ein Endlosfehler im Kern die Tests nicht hängen lässt;
    // großzügig, weil ein Lauf viele Schaltungen bewerten kann.
    final prozess = await Process.start(programm, argumente);
    final aus = utf8.decodeStream(prozess.stdout);
    final fehler = utf8.decodeStream(prozess.stderr);
    final exitCode = await prozess.exitCode.timeout(
      const Duration(minutes: 15),
      onTimeout: () {
        prozess.kill();
        throw StateError('Maxima-Lauf nach 15 Minuten abgebrochen.');
      },
    );
    final text = await aus;
    if (exitCode != 0) {
      throw StateError('Maxima-Fehler:\n$text${await fehler}');
    }
    return text;
  } finally {
    ordner.deleteSync(recursive: true);
  }
}
