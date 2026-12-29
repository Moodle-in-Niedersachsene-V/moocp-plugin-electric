import 'package:mcp_dart/mcp_dart.dart';

import 'app_zugang.dart';

/// Höchstlänge eines Werkzeugnamens: Mit `mcp__<Profil>__` davor bleibt der
/// Name, den ein KI-Werkzeug sieht, in den 64 Zeichen, die Claude Code zulässt.
const werkzeugnameHoechstens = 40;

/// Warum [name] kein zulässiger Werkzeugname eines Plugins mit [kurzname] ist,
/// oder `null`. Es sind die Regeln, nach denen moocp die Werkzeugliste beim
/// Start prüft; ein Plugin, das eine verletzt, lädt nicht.
String? werkzeugnameFehler(String kurzname, String name) {
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(name)) {
    return 'enthält Zeichen, die nicht erlaubt sind '
        '(erlaubt sind Buchstaben, Ziffern, „_“ und „-“)';
  }
  if (!name.startsWith('${kurzname}_')) {
    return 'beginnt nicht mit „${kurzname}_“';
  }
  if (name.length > werkzeugnameHoechstens) {
    return 'ist länger als $werkzeugnameHoechstens Zeichen';
  }
  return null;
}

/// Was ein Werkzeug tut, als die Hinweise `readOnlyHint` und `destructiveHint`
/// von MCP: Mit ihnen entscheidet die KI, wie vorsichtig sie das Werkzeug
/// aufruft. `destructiveHint` hat nur Sinn, wo `readOnlyHint` falsch ist; die
/// drei Fälle machen widersprüchliche Angaben unmöglich.
enum Wirkung {
  /// Ändert nichts, weder in Moodle noch auf der Platte.
  lesend(readOnlyHint: true, destructiveHint: false),

  /// Fügt hinzu oder ändert, ohne etwas Bestehendes zu überschreiben.
  schreibend(readOnlyHint: false, destructiveHint: false),

  /// Überschreibt oder löscht etwas Bestehendes.
  zerstoerend(readOnlyHint: false, destructiveHint: true);

  const Wirkung({required this.readOnlyHint, required this.destructiveHint});

  final bool readOnlyHint;
  final bool destructiveHint;
}

/// Die Antwort eines Werkzeugs, so wie die KI sie bekäme: Text, nie mehr.
/// moocp gibt Bilder und andere Inhalte nicht weiter.
final class Antwort {
  const Antwort.text(this.text) : fehler = false;

  /// Ein Werkzeugfehler (MCP `isError`): [text] sagt der KI, was schiefging.
  const Antwort.fehler(this.text) : fehler = true;

  final String text;
  final bool fehler;
}

/// Ein laufender Aufruf eines Werkzeugs: seine Parameter, das Instanzprofil, über
/// das er kam, und die Adresse der App für Plugins.
final class Werkzeugaufruf {
  const Werkzeugaufruf({
    required this.argumente,
    required this.profil,
    required this.appAdresse,
    this.appZugang,
    this.abbruch,
  });

  /// Die Parameter, wie die KI sie geschickt hat, gegen das Schema des
  /// Werkzeugs geprüft.
  final Map<String, dynamic> argumente;

  /// Der technische Name des Instanzprofils (etwa `moodle`), `null`, wenn
  /// moocp ihn nicht mitgegeben hat.
  final String? profil;

  /// Die Adresse der App für Plugins aus dem `initialize` dieser Sitzung
  /// (`appAdresse`), `null`, wenn moocp keine genannt hat.
  final Uri? appAdresse;

  /// Der Weg zur Adresse der App für diesen Aufruf (Schlüssel und Token des
  /// Aufrufs eingeschlossen), `null`, wenn moocp keine Adresse oder kein Token
  /// des Aufrufs mitgegeben hat.
  final AppZugang? appZugang;

  /// Endet, sobald die KI diesen Aufruf abbricht; `null`, wenn es keine
  /// Verbindung dazu gibt. Wer lange wartet, hört darauf.
  final Future<void>? abbruch;
}

/// Ein Werkzeug des Plugins. Der Name beginnt mit dem Kurznamen aus
/// `plugin.json` und einem Unterstrich (`elektro_…`). Jede Funktion bringt ihre
/// Werkzeuge in einer Liste mit (`lib/features/<name>/mcp/`), die
/// `lib/werkzeuge.dart` zusammenführt; der Server kennt die Funktionen nicht.
///
/// Der Aufruf liefert nur eine [Antwort]; die fertige Antwort an die KI baut
/// allein der `PluginServer`.
final class Werkzeug {
  const Werkzeug({
    required this.name,
    required this.titel,
    required this.beschreibung,
    required this.wirkung,
    required this.aufruf,
    this.eingabe = const JsonObject(),
    this.zeitgrenze,
  });

  final String name;
  final String titel;
  final String beschreibung;
  final Wirkung wirkung;

  /// Das Schema der Parameter; ohne Angabe hat das Werkzeug keine.
  final ToolInputSchema eingabe;

  /// Wie lange moocp auf dieses Werkzeug wartet; ohne Angabe gilt seine übliche
  /// Grenze.
  final Duration? zeitgrenze;

  final Future<Antwort> Function(Werkzeugaufruf aufruf) aufruf;
}
