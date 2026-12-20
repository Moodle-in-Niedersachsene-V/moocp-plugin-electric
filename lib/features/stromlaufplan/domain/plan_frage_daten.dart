import 'stromlaufplanaufgabe.dart';

/// Was eine STACK-Frage dieses Plugins über sich weiß: die Stromlaufplanaufgabe
/// und die drei Zahlen, die nur die Frage kennt und mit denen sie die
/// Auswertung einer Antwort abnimmt (`lk_kennung`, `lk_schluessel`,
/// `lk_hoechst`).
class FrageDaten {
  final Stromlaufplanaufgabe aufgabe;
  final int kennung;
  final int schluessel;

  /// Höchstpunkte der Frage.
  final int hoechst;

  const FrageDaten({
    required this.aufgabe,
    required this.kennung,
    required this.schluessel,
    required this.hoechst,
  });
}
