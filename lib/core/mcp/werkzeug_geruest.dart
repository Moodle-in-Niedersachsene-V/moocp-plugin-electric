import 'werkzeug.dart';

/// Ein Aufruf ist nicht möglich; [meldung] sagt der KI, was sie tun soll.
final class Anleitung implements Exception {
  const Anleitung(this.meldung);

  final String meldung;
}

/// Lehnt eine Aufgabe ab, zu der die Aufgabenprüfung [maengel] meldet, bevor
/// Frage oder Element aus ihr entstehen ([Anleitung] mit den Meldungen): Eine
/// Frage aus einer fehlerhaften Aufgabe kann Lernenden Punkte verwehren oder
/// schenken. [pruefwerkzeug] ist das Werkzeug, mit dem die KI erneut prüft.
void verlangeOhneMaengel(
  List<String> maengel, {
  required String pruefwerkzeug,
}) {
  if (maengel.isEmpty) return;
  throw Anleitung(
    [
      'Die Prüfung meldet ${maengel.length} '
          '${maengel.length == 1 ? 'Mangel' : 'Mängel'}; aus dieser '
          'Aufgabe wird nichts erzeugt:',
      for (final m in maengel) '- $m',
      'Behebe sie (bei fachlichen Fragen die Lehrkraft fragen) und prüfe '
          'mit $pruefwerkzeug erneut.',
    ].join('\n'),
  );
}

/// [wert] als JSON-Objekt, sonst `null`.
Map<String, Object?>? objektOderNull(Object? wert) =>
    wert is Map ? wert.cast<String, Object?>() : null;

/// Der Parameter [name] als JSON-Objekt; `null`, wenn er fehlt. Hat er einen
/// anderen Typ, ist das eine [Anleitung]: Still übergangen bekäme die KI die
/// Antwort auf eine andere Frage als die, die sie gestellt hat.
Map<String, Object?>? objektParameter(
  Map<String, dynamic> argumente,
  String name,
) {
  final wert = argumente[name];
  if (wert == null) return null;
  if (wert is Map) return wert.cast<String, Object?>();
  throw Anleitung('„$name“ muss ein JSON-Objekt sein, nicht ${_art(wert)}.');
}

/// Der Parameter [name] als Text; `null`, wenn er fehlt oder leer ist. Hat er
/// einen anderen Typ, ist das eine [Anleitung] (siehe [objektParameter]).
String? textParameter(Map<String, dynamic> argumente, String name) {
  final wert = argumente[name];
  if (wert == null) return null;
  if (wert is String) return wert.isEmpty ? null : wert;
  throw Anleitung('„$name“ muss ein Text sein, nicht ${_art(wert)}.');
}

/// Der Parameter [name] als Wahrheitswert; `null`, wenn er fehlt. Hat er einen
/// anderen Typ, ist das eine [Anleitung] (siehe [objektParameter]).
bool? wahrheitswertParameter(Map<String, dynamic> argumente, String name) {
  final wert = argumente[name];
  if (wert == null) return null;
  if (wert is bool) return wert;
  throw Anleitung('„$name“ muss true oder false sein, nicht ${_art(wert)}.');
}

/// Der Parameter [name] als Nummer aus Moodle, eine ganze Zahl ab 1; `null`,
/// wenn er fehlt. Alles andere ist eine [Anleitung] (siehe [objektParameter]).
int? nummerParameter(Map<String, dynamic> argumente, String name) {
  final wert = argumente[name];
  if (wert == null) return null;
  if (wert is int && wert > 0) return wert;
  throw Anleitung('„$name“ muss eine ganze Zahl ab 1 sein.');
}

String _art(Object wert) => switch (wert) {
  String() => 'ein Text',
  num() => 'eine Zahl',
  bool() => 'ein Wahrheitswert',
  List() => 'eine Liste',
  _ => 'etwas anderes',
};

/// Führt [arbeit] aus und macht die Fehler, die die KI beheben kann, zu einer
/// Antwort mit Meldung: eine [Anleitung] mit ihrer Meldung, jeden anderen
/// Fehler, den [uebersetze] kennt (mit dem Satz für die KI beantwortet). Jeder
/// andere Fehler geht an den Server (feste Meldung).
Future<Antwort> melde(
  Future<Antwort> Function() arbeit,
  Antwort? Function(Object fehler) uebersetze,
) async {
  try {
    return await arbeit();
  } on Anleitung catch (a) {
    return Antwort.fehler(a.meldung);
  } on Object catch (f) {
    final antwort = uebersetze(f);
    if (antwort == null) rethrow;
    return antwort;
  }
}
