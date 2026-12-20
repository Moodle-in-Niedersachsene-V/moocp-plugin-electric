import 'dart:convert';

import 'element_regeln.dart';

/// Höhe des Rahmens in Pixel; der Rahmen passt sich nicht an, und der Editor
/// füllt ihn ganz aus (gemessen, Ticket 11: 900 reichen).
const hoeheElement = 900;

/// Maskiert [s] für den Einsatz in einem HTML-Attribut oder Text.
String htmlMaskiert(String s) =>
    const HtmlEscape(HtmlEscapeMode.attribute).convert(s);

/// Der Rahmen für eine Element-Datei nach den Regeln von moocp: standardmäßig
/// nur `allow-scripts`, ein `title` für Screenreader, feste Höhe.
/// `ab-nicht-drucken` nimmt ihn aus dem Druck; dort steht die Papierfassung.
/// [herunterladen] fügt `allow-downloads` hinzu, [vollbild] das Attribut
/// `allowfullscreen`; beides weist moocp ohne Codeausnahme ab (E22, E43).
/// Nie `allow-same-origin`.
String rahmenFuer(
  String dateiname,
  String titel, {
  bool herunterladen = false,
  bool vollbild = false,
}) =>
    '<iframe sandbox="allow-scripts${herunterladen ? ' allow-downloads' : ''}" '
    '${vollbild ? 'allowfullscreen ' : ''}'
    'src="@@PLUGINFILE@@/${htmlMaskiert(dateiname)}" '
    'title="${htmlMaskiert(titel)}" class="w-100 border-0 ab-nicht-drucken" height="$hoeheElement">'
    '</iframe>';

/// [json] als Text für ein Skriptelement: jedes `<` als `\u003c` (gültiges
/// JSON), damit weder `</script` noch `<!--` im Text das Element stört.
String jsonFuerSkriptelement(Object? json) =>
    jsonEncode(json).replaceAll('<', '\\u003c');

/// Das Skriptelement mit der Kennung [blockId], das [json] trägt.
String jsonBlockElement(String blockId, Object? json) =>
    '<script type="application/json" id="$blockId">\n'
    '${jsonFuerSkriptelement(json)}\n'
    '</script>';

/// Der Text des Skriptelements mit der Kennung [blockId] in [html], mit oder
/// ohne den Kopf von moocp; `null`, wenn es fehlt.
String? jsonBlockInhalt(String html, String blockId) {
  final block = RegExp(
    '<script\\b[^>]*\\bid="${RegExp.escape(blockId)}"[^>]*>([\\s\\S]*?)</script\\s*>',
    caseSensitive: false,
  );
  return block.firstMatch(ohneMoocpKopf(html))?[1];
}
