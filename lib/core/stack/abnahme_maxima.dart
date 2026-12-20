/// Die Abnahme (`logo-abnahme.mac`) ohne Kommentare und Leerzeilen, so wie sie
/// in die Fragenvariablen einer STACK-Frage kommt. Beide Aufgabenarten binden
/// dieselbe Datei unverändert ein; die Frage trägt nur ihren Text.
String abnahmeMaximaAus(String abnahmeMac) => abnahmeMac
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .split(RegExp(r'\r?\n'))
    .map((z) => z.trimRight())
    .where((z) => z.trim().isNotEmpty)
    .join('\n');
