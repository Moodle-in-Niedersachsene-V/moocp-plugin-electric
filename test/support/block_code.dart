import 'package:elektro/core/stack/block_verpackung.dart';
import 'package:elektro/core/stack/editor_stelle.dart';

/// [html] (Fragetext, allgemeines Feedback) mit dem Code der Blöcke, wie er im
/// Browser läuft, statt der verpackten Fassung.
String mitEntpacktemCode(String html) {
  var aus = html;
  for (final b in zeichenbloecke(html)!.reversed) {
    if (!istVerpackt(b.code)) continue;
    aus = aus.replaceFirst(b.code, '\n${entpackterBlock(b.code)!}\n', b.start);
  }
  return aus;
}

/// Der Code des einzigen Blocks in [html], wie er in Moodle steht.
String blockCode(String html) => zeichenbloecke(html)!.single.code;

/// [html] mit dem Code an der Stelle der Nutzlast jedes verpackten Blocks; der
/// Start um sie bleibt stehen.
String mitLesbarerNutzlast(String html) {
  var aus = html;
  for (final b in zeichenbloecke(html)!.reversed) {
    final code = entpackterBlock(b.code)!;
    aus = aus.replaceFirstMapped(
      RegExp("(?<=nutzlast = ')[^']*"),
      (_) => code,
      b.start,
    );
  }
  return aus;
}
