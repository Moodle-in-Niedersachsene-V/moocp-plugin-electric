import 'aufbau.dart';
import 'logikaufgabe.dart';
import 'schaltung.dart';

/// Die Schaltung als kurzer Text, eine Zeile je Baustein, etwa
///
/// ```text
/// Q1 = B004
/// B004 = RS(S: I1, R: B003)
/// B003 = ODER(nicht I3, B002)
/// B002 = UND(I3, I4), Ausgang negiert
/// ```
///
/// Damit lesen ein Mensch oder ein Sprachmodell den Aufbau ohne JSON und
/// Positionen. Die Reihenfolge folgt dem Aufbau, nicht der Datei: erst die
/// Ausgänge (mit [aufgabe] in ihrer Reihenfolge), dann die Merker, dann die
/// Bausteine in der Reihenfolge, in der man sie von dort über die Eingänge
/// erreicht; Bausteine ohne Verbindung zu einem Ausgang oder Merker folgen in
/// einem eigenen Abschnitt nach Nummer. Dieselbe Schaltung ergibt denselben
/// Text, auch mit anderer Reihenfolge der Bausteine in der Datei.
///
/// Bei vertauschbaren Bausteinen (UND, ODER, …) stehen nur die beschalteten
/// Eingänge, weil ein offener nicht mitwirkt; bei NICHT, RS, Q und M steht
/// ein offener Eingang als `offen`. Ein Zeitbaustein steht mit den Namen seiner
/// Eingänge und seinen geprüften Parametern, etwa `EAV(Trg: I1; TH 5 s, TL 3 s)`;
/// lassen sie sich nicht lesen, steht `Parameter ungültig`. Auch eine ungültige oder unfertige
/// Schaltung, etwa eine Abgabe mit Ein- und Ausgängen, die die Aufgabe nicht
/// hat, ist darstellbar; ihre Fehler stehen am Ende.
///
/// Der Text enthält keinen Freitext der Schaltung: keine Lage, keine
/// `beschreibung`, keine Namen oder Texte aus `einstellungen`, keinen
/// unbekannten Bausteintyp und keine Id, die nicht dem Muster ihres Typs
/// folgt (B001, Q1, M1, I1). Statt einer solchen Id steht eine Ersatzkennung
/// X1, X2 …; ein Fehler würde die übrige Schaltung verbergen, die man gerade
/// lesen will. Wer Abgaben durchsieht, gibt den Text womöglich an ein
/// Sprachmodell weiter, und eine Abgabe darf ihm nichts unterschieben. Namen
/// und Texte der Ein- und Ausgänge kommen nur aus [aufgabe], also von der
/// Lehrkraft.
String netzliste(Schaltung schaltung, {Logikaufgabe? aufgabe}) {
  final aufbau = Aufbau.lies(
    schaltung,
    eingaenge: {...?aufgabe?.eingaenge.map((e) => e.id)},
    zeitbausteine: aufgabe?.zeitbausteine ?? true,
  );
  final zeilen = <String>[];

  final anker = aufbau.anker;
  final ankerFolge = <Knoten>[];
  if (aufgabe != null) {
    zeilen.add('Eingänge: ${aufgabe.eingaenge.map(_eingangName).join(', ')}');
    zeilen.add('Ausgänge: ${aufgabe.ausgaenge.map(_ausgangName).join(', ')}');
    final ids = {for (final a in aufgabe.ausgaenge) a.id};
    final fehlend = <String>[];
    for (final a in aufgabe.ausgaenge) {
      final k = anker.where((k) => k.kennung == a.id).toList();
      if (k.isEmpty) fehlend.add(a.id);
      ankerFolge.addAll(k);
    }
    ankerFolge.addAll(anker.where((k) => !ids.contains(k.kennung)));
    final fremdeAusgaenge = [
      for (final k in anker)
        if (k.typ == Bausteintyp.ausgang &&
            !ids.contains(k.kennung) &&
            !k.kennung.startsWith('X'))
          k.kennung,
    ];
    final bekannt = {for (final e in aufgabe.eingaenge) e.id};
    final fremdeEingaenge = <String>{
      for (final k in aufbau.knoten)
        for (final p in k.pins)
          if (p.quelle case QuelleEingang(:final id) when !bekannt.contains(id))
            id,
    }.toList()..sort((a, b) => kennungsNummer(a).compareTo(kennungsNummer(b)));
    if (fehlend.isNotEmpty) {
      zeilen.add('In der Schaltung fehlen: ${fehlend.join(', ')}');
    }
    if (fremdeAusgaenge.isNotEmpty) {
      zeilen.add(
        'Ausgänge, die die Aufgabe nicht hat: ${fremdeAusgaenge.join(', ')}',
      );
    }
    if (fremdeEingaenge.isNotEmpty) {
      zeilen.add(
        'Eingänge, die die Aufgabe nicht hat (nie betätigt): '
        '${fremdeEingaenge.join(', ')}',
      );
    }
    zeilen.add('');
  } else {
    ankerFolge.addAll(anker);
  }

  final folge = <Knoten>[...ankerFolge];
  final drin = <Knoten>{...ankerFolge};
  void besuche(Knoten k) {
    for (final p in k.pins) {
      final q = p.quelle;
      if (q is QuelleKnoten && !q.knoten.istAnker && drin.add(q.knoten)) {
        folge.add(q.knoten);
        besuche(q.knoten);
      }
    }
  }

  for (final k in ankerFolge) {
    besuche(k);
  }
  if (aufbau.knoten.isEmpty) zeilen.add('Keine Bausteine.');
  zeilen.addAll(folge.map(_zeile));

  final ohne = [
    for (final k in aufbau.knoten)
      if (!drin.contains(k)) k,
  ]..sort(_nachNummer);
  if (ohne.isNotEmpty) {
    zeilen
      ..add('')
      ..add('Ohne Verbindung zu einem Ausgang:')
      ..addAll(ohne.map(_zeile));
  }
  if (aufbau.fehler.isNotEmpty) {
    zeilen
      ..add('')
      ..add('Fehler im Aufbau:')
      ..addAll(aufbau.fehler);
  }
  return zeilen.join('\n');
}

String _eingangName(Eingang e) => _mitName(e.id, e.name, e.text);
String _ausgangName(Ausgang a) => _mitName(a.id, a.name, a.text);

String _mitName(String id, String? name, String? text) {
  final teile = [
    for (final t in [name, text])
      if (t != null && t.isNotEmpty) t,
  ];
  return teile.isEmpty ? id : '$id (${teile.join(', ')})';
}

int _nachNummer(Knoten a, Knoten b) {
  final ea = a.kennung.startsWith('X');
  final eb = b.kennung.startsWith('X');
  if (ea != eb) return ea ? 1 : -1;
  if (ea) return a.stelle.compareTo(b.stelle);
  final n = kennungsNummer(a.kennung).compareTo(kennungsNummer(b.kennung));
  return n != 0 ? n : a.stelle.compareTo(b.stelle);
}

String _zeile(Knoten k) {
  final typ = k.typ;
  final pins = k.pins.map(_pin).toList();
  final beschaltet = k.wirksamePins.map(_pin).toList();
  final rechts = switch (typ) {
    null => 'unbekannter Baustein(${pins.join(', ')})',
    Bausteintyp.ausgang || Bausteintyp.merker =>
      pins.length == 1 ? pins.single : '(${pins.join(', ')})',
    Bausteintyp.rs => 'RS(S: ${pins[0]}, R: ${pins.skip(1).join(', ')})',
    final Bausteintyp t when t.vertauschbar =>
      '${t.wort}(${beschaltet.isEmpty ? 'offen' : beschaltet.join(', ')})',
    final Bausteintyp t when t.istZeit => _zeit(t, pins, k),
    final Bausteintyp t => '${t.wort}(${pins.join(', ')})',
  };
  return '${k.kennung} = $rechts${k.negAus ? ', Ausgang negiert' : ''}';
}

String _zeit(Bausteintyp typ, List<String> pins, Knoten k) {
  final parameter = k.parameter!;
  final angaben = parameter.fehler.isNotEmpty
      ? 'Parameter ungültig'
      : [for (final a in parameter.angaben) ?a.kurz].join(', ');
  final eingaenge = [
    for (final (i, p) in pins.indexed)
      i < typ.anschluesse.length ? '${typ.anschluesse[i]}: $p' : p,
  ].join(', ');
  return '${typ.kuerzel}(${[if (eingaenge.isNotEmpty) eingaenge, if (angaben.isNotEmpty) angaben].join('; ')})';
}

String _pin(Pin p) {
  final q = switch (p.quelle) {
    QuelleOffen() => 'offen',
    QuelleEingang(:final id) => id,
    QuelleKnoten(:final knoten) => knoten.kennung,
    QuelleUnbekannt() => 'unbekannte Quelle',
  };
  return p.negiert ? 'nicht $q' : q;
}
