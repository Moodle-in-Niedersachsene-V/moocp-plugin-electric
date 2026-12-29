import '../../../core/moodle/aufgabentext.dart';
import 'moocp_texte.dart';

/// Eine Aktivität im Kurs. [abschnitt] ist der Abschnitt der obersten Ebene, in
/// dem sie liegt: moocp schreibt je Aufruf nur in einen davon.
typedef Kursaktivitaet = ({int cmid, String modul, String name, int abschnitt});

/// Die Aktivitäten aus dem Stand des Kurses (`core_courseformat_get_state`), in
/// der Reihenfolge der Abschnitte. Nummern kommen je nach Moodle als Zahl oder
/// Text, sonst ist jede Abweichung ein [Lesefehler]: Eine übergangene Aktivität
/// fehlte im Bericht.
List<Kursaktivitaet> leseKursstand(Object? json) {
  Never fremd() => throw const Lesefehler(
    'Der Stand des Kurses von kurs_uebersicht hat nicht die erwartete Form.',
  );
  int? nummer(Object? wert) => int.tryParse('${wert ?? ''}');
  if (json is! Map) fremd();
  final abschnitte = json['section'];
  final module = json['cm'];
  if (abschnitte is! List || module is! List) fremd();

  final eltern = <int, int>{};
  final reihenfolge = <int>[];
  for (final a in abschnitte) {
    if (a is! Map) fremd();
    final id = nummer(a['id']);
    final liste = a['cmlist'];
    if (id == null || liste is! List) fremd();
    if (nummer(a['parentsectionid']) case final e? when e > 0) eltern[id] = e;
    for (final c in liste) {
      reihenfolge.add(nummer(c) ?? fremd());
    }
  }
  final jeCmid = <int, ({String modul, String name, int abschnitt})>{};
  for (final c in module) {
    if (c is! Map) fremd();
    final cmid = nummer(c['id']);
    final abschnitt = nummer(c['sectionid']);
    final plugin = '${c['plugin'] ?? ''}';
    // `modname` ist der übersetzte Anzeigename und taugt nur als Notbehelf wie
    // in moocp (`lib/moodle/kurs.dart`).
    final modul =
        '${c['module'] ?? (plugin.startsWith('mod_') ? plugin.substring(4) : c['modname']) ?? ''}';
    if (cmid == null || abschnitt == null || modul.isEmpty) fremd();
    if (nummer(c['delegatesectionid']) case final unter? when unter > 0) {
      eltern.putIfAbsent(unter, () => abschnitt);
    }
    jeCmid[cmid] = (
      modul: modul,
      name: htmlAlsLesetext('${c['name'] ?? ''}'),
      abschnitt: abschnitt,
    );
  }
  int oben(int abschnitt) {
    final gesehen = <int>{};
    var a = abschnitt;
    while (gesehen.add(a) && eltern[a] != null) {
      a = eltern[a]!;
    }
    return a;
  }

  return [
    for (final cmid in {...reihenfolge, ...jeCmid.keys})
      if (jeCmid[cmid] case final m?)
        (
          cmid: cmid,
          modul: m.modul,
          name: m.name,
          abschnitt: oben(m.abschnitt),
        ),
  ];
}
