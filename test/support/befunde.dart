import 'package:test/test.dart';

const _maxMeldungen = 8; // so viele Befunde je Prüfung in der Fehlermeldung
const _kurzLaenge = 240; // Ergebnisse in Meldungen auf so viele Zeichen kürzen

/// Kürzt [text] für Meldungen.
String kurz(String text) =>
    text.length > _kurzLaenge ? '${text.substring(0, _kurzLaenge)}…' : text;

/// Lässt den Test mit den ersten Befunden scheitern, wenn es welche gibt.
void keineBefunde(List<String> befunde, String was) {
  if (befunde.isEmpty) return;
  final anzahl = befunde.length < _maxMeldungen
      ? befunde.length
      : _maxMeldungen;
  fail(
    '$was: ${befunde.length} Befund(e), die ersten $anzahl:\n'
    '${befunde.take(_maxMeldungen).join('\n')}',
  );
}
