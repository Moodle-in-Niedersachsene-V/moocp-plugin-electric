/// Die Parameter (`par`) der Zeitbausteine der LOGO!: Grenzen und Texte.
///
/// `par` einer Abgabe kann alles sein. Heraus kommen nur geprüfte Zahlen,
/// Zeiten und Daten, nie ein Wert oder Feldname aus `par`, denn wer Abgaben
/// durchsieht, gibt den Text womöglich an ein Sprachmodell weiter.
library;

import 'aufbau.dart';

/// Zeiten sind ganze Millisekunden in diesem Raster.
const zeitRasterMs = 10;

/// 99 h 59 min.
const hoechsteZeitMs = (99 * 60 + 59) * 60 * 1000;

/// Die kürzeste Zeit, die ein Impulsgeber oder ein Lichtschalter laufen kann.
const _mindestZeitMs = 100;

/// Ein geprüfter Parameter.
class Zeitangabe {
  const Zeitangabe(this.name, this.wert, this.kurz);

  /// Etwa `TH`.
  final String name;

  /// Etwa `5 s`; gleiche Texte heißen gleiche Wirkung.
  final String wert;

  /// Wie die Angabe in der Netzliste steht; `null`, wenn sie dort nichts sagt
  /// (inaktiver Nocken, abgeschaltete Option).
  final String? kurz;
}

/// Was sich aus `par` lesen lässt.
class Zeitparameter {
  const Zeitparameter._(this.fehler, this.angaben);

  /// Sätze, die die Stelle nennen (`par.th …`), ohne Kennung des Bausteins.
  final List<String> fehler;

  /// In fester Reihenfolge je Typ; leer, sobald es Fehler gibt.
  final List<Zeitangabe> angaben;
}

/// Prüft [par] eines Zeitbausteins. Unbekannte Felder stören nicht.
Zeitparameter pruefeZeitparameter(Bausteintyp typ, Object? par) {
  final p = _Pruefer();
  if (par is! Map) {
    p.fehler.add(par == null ? 'par fehlt.' : 'par muss ein Objekt sein.');
  } else {
    switch (typ) {
      case Bausteintyp.eav || Bausteintyp.zufall:
        p.zeit(par, 'th', 'TH');
        p.zeit(par, 'tl', 'TL');
      case Bausteintyp.takt:
        p.zeit(par, 'th', 'TH', mindestens: _mindestZeitMs);
        p.zeit(par, 'tl', 'TL', mindestens: _mindestZeitMs);
      case Bausteintyp.treppe:
        final t = p.zeit(par, 't', 'T', mindestens: _mindestZeitMs);
        p.vorwarnung(par, t);
      case Bausteintyp.komfort:
        final t = p.zeit(par, 't', 'T', mindestens: _mindestZeitMs);
        final tl = p.zeit(par, 'tl', 'TL');
        if (t != null && tl != null && tl >= t) {
          p.fehler.add('par.tl muss kleiner als par.t sein.');
        }
        p.vorwarnung(par, t);
      case Bausteintyp.woche:
        p.nocken(par['nocken']);
        p.schalter(par, 'impuls', 'Impulsausgabe');
      case Bausteintyp.jahr:
        p.datum(par, 'ein', 'Ein-Datum', 'Ein');
        p.datum(par, 'aus', 'Aus-Datum', 'Aus');
        p.schalter(par, 'jaehrlich', 'jährlich');
        p.schalter(par, 'monatlich', 'monatlich');
        if (par['monatlich'] == true && par['jaehrlich'] == false) {
          p.fehler.add('par.monatlich geht nur mit par.jaehrlich: true.');
        }
        p.schalter(par, 'impuls', 'Impulsausgabe');
      default:
        throw ArgumentError.value(typ, 'typ', 'kein Zeitbaustein');
    }
  }
  return Zeitparameter._(
    List.unmodifiable(p.fehler),
    p.fehler.isEmpty ? List.unmodifiable(p.angaben) : const [],
  );
}

/// Eine Dauer in der größten Einheit, die sie ohne Bruch nennt.
String zeitText(int ms) {
  if (ms > 0 && ms % 3600000 == 0) return '${ms ~/ 3600000} h';
  if (ms > 0 && ms % 60000 == 0) return '${ms ~/ 60000} min';
  if (ms % 1000 == 0) return '${ms ~/ 1000} s';
  if (ms < 1000) return '$ms ms';
  final bruch = (ms % 1000).toString().padLeft(3, '0');
  return '${ms ~/ 1000},${bruch.replaceFirst(RegExp(r'0+$'), '')} s';
}

final _datumsForm = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final _zeitpunktForm = RegExp(
  r'^(\d{4}-\d{2}-\d{2})T([01]\d|2[0-3]):[0-5]\d:[0-5]\d$',
);

/// Ein Datum `JJJJ-MM-TT`, das es gibt, im Bereich 2000 bis 2099.
bool istKalenderDatum(String text) {
  final m = _datumsForm.firstMatch(text);
  if (m == null) return false;
  final (jahr, monat, tag) = (
    int.parse(m[1]!),
    int.parse(m[2]!),
    int.parse(m[3]!),
  );
  final d = DateTime.utc(jahr, monat, tag);
  return jahr >= 2000 && jahr <= 2099 && d.month == monat && d.day == tag;
}

/// Ein Zeitpunkt `JJJJ-MM-TTTHH:MM:SS` mit gültigem Datum.
bool istKalenderZeitpunkt(String text) {
  final m = _zeitpunktForm.firstMatch(text);
  return m != null && istKalenderDatum(m[1]!);
}

final _uhrzeitForm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

const _wochentage = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

/// Tage (1 = Montag) als „Mo–Fr“ oder „Mo, Mi“.
String _tageText(Set<int> tage) {
  if (tage.isEmpty) return 'ohne Tage';
  final sortiert = tage.toList()..sort();
  final teile = <String>[];
  for (var i = 0; i < sortiert.length;) {
    var j = i;
    while (j + 1 < sortiert.length && sortiert[j + 1] == sortiert[j] + 1) {
      j++;
    }
    if (j - i >= 2) {
      teile.add(
        '${_wochentage[sortiert[i] - 1]}–${_wochentage[sortiert[j] - 1]}',
      );
    } else {
      teile.addAll([for (var k = i; k <= j; k++) _wochentage[sortiert[k] - 1]]);
    }
    i = j + 1;
  }
  return teile.join(', ');
}

class _Pruefer {
  final fehler = <String>[];
  final angaben = <Zeitangabe>[];

  int? zeit(Map par, String feld, String name, {int mindestens = 0}) {
    final wert = par[feld];
    final ms = wert is num && wert.isFinite && wert == wert.truncate()
        ? wert.toInt()
        : null;
    if (ms == null ||
        ms < mindestens ||
        ms > hoechsteZeitMs ||
        ms % zeitRasterMs != 0) {
      fehler.add(
        'par.$feld muss eine Zeit in Millisekunden von '
        '${zeitText(mindestens)} bis 99 h 59 min im Raster '
        '$zeitRasterMs ms sein.',
      );
      return null;
    }
    angaben.add(Zeitangabe(name, zeitText(ms), '$name ${zeitText(ms)}'));
    return ms;
  }

  void vorwarnung(Map par, int? t) {
    final tv = zeit(par, 'tv', 'T!');
    final tvl = zeit(par, 'tvl', 'T!L');
    if (t != null && tv != null && tv > t) {
      fehler.add('par.tv darf nicht größer als par.t sein.');
    }
    if (tv != null && tvl != null && tvl > tv) {
      fehler.add('par.tvl darf nicht größer als par.tv sein.');
    }
  }

  void schalter(Map par, String feld, String name) {
    final wert = par[feld];
    if (wert is! bool) {
      fehler.add('par.$feld muss wahr oder falsch sein.');
      return;
    }
    angaben.add(Zeitangabe(name, wert ? 'an' : 'aus', wert ? name : null));
  }

  void datum(Map par, String feld, String name, String kurz) {
    final wert = par[feld];
    if (wert is! String || !istKalenderDatum(wert)) {
      fehler.add('par.$feld muss ein Datum JJJJ-MM-TT von 2000 bis 2099 sein.');
      return;
    }
    final text = wert.split('-').reversed.join('.');
    angaben.add(Zeitangabe(name, text, '$kurz $text'));
  }

  void nocken(Object? liste) {
    if (liste is! List || liste.length != 3) {
      fehler.add('par.nocken muss eine Liste mit drei Einträgen sein.');
      return;
    }
    for (final (i, n) in liste.indexed) {
      final name = 'Nocken ${i + 1}';
      final stelle = 'par.nocken[$i]';
      if (n == null) {
        angaben.add(Zeitangabe(name, 'inaktiv', null));
        continue;
      }
      if (n is! Map) {
        fehler.add('$stelle muss ein Objekt oder null sein.');
        continue;
      }
      final tage = n['tage'];
      final tageGut =
          tage is List &&
          tage.every(
            (t) => t is num && t >= 1 && t <= 7 && t == t.truncate(),
          ) &&
          tage.toSet().length == tage.length;
      if (!tageGut) {
        fehler.add(
          '$stelle.tage muss eine Liste verschiedener Wochentage von 1 '
          '(Montag) bis 7 sein.',
        );
      }
      String? uhrzeit(String feld) {
        final wert = n[feld];
        // Eine inaktive Zeit steht als null da; fehlen darf sie nicht.
        if (wert == null && n.containsKey(feld)) return null;
        if (wert is String && _uhrzeitForm.hasMatch(wert)) return wert;
        fehler.add('$stelle.$feld muss eine Uhrzeit HH:MM oder null sein.');
        return null;
      }

      final ein = uhrzeit('ein');
      final aus = uhrzeit('aus');
      if (!tageGut) continue;
      final zeiten = switch ((ein, aus)) {
        (null, null) => null,
        (final e?, null) => 'ein $e',
        (null, final a?) => 'aus $a',
        (final e?, final a?) => '$e–$a',
      };
      final wert = zeiten == null
          ? 'inaktiv'
          : '${_tageText({for (final t in tage.cast<num>()) t.toInt()})} $zeiten';
      angaben.add(
        Zeitangabe(name, wert, zeiten == null ? null : '$name $wert'),
      );
    }
  }
}
