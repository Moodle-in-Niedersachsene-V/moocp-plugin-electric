/// Die Adresse der App für Plugins aus `capabilities.experimental.moocp` beim
/// `initialize` ([moocp] ist das Objekt darunter), oder `null`.
///
/// Das Plugin schickt dorthin später seinen Schlüssel. Deshalb gilt nur eine
/// Adresse auf dem eigenen Rechner (`http`, `127.0.0.1` oder `localhost`, wie
/// moocp den Host auch selbst prüft): Nichts, was beim `initialize` kommt, soll
/// den Schlüssel an einen anderen Rechner lenken können.
Uri? appAdresse(Object? moocp) {
  if (moocp is! Map) return null;
  final text = moocp['adresse'];
  if (text is! String) return null;
  final adresse = Uri.tryParse(text);
  if (adresse == null ||
      adresse.scheme != 'http' ||
      !const {'127.0.0.1', 'localhost'}.contains(adresse.host) ||
      !adresse.hasPort ||
      adresse.userInfo.isNotEmpty) {
    return null;
  }
  return adresse;
}
