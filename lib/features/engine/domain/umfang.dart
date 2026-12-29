/// Welche Aufgaben ein Aufruf betrifft.
sealed class Umfang {
  const Umfang();

  /// Der Umfang, wie ihn der Bericht nennt.
  String get text;
}

/// Alle Seiten und Fragensammlungen eines Kurses.
final class KursUmfang extends Umfang {
  final int kurs;

  const KursUmfang(this.kurs);

  @override
  String get text => 'Kurs $kurs';
}

/// Eine Textseite, ein Textfeld, eine Aufgabe oder ein Test.
final class AktivitaetUmfang extends Umfang {
  final int cmid;

  /// Die Lehrkraft hat den Austausch trotz vorhandener Abgaben angeordnet.
  final bool trotzAbgaben;

  const AktivitaetUmfang(this.cmid, {this.trotzAbgaben = false});

  @override
  String get text => 'Aktivität cmid $cmid';
}

/// Eine Fragensammlung oder darin nur die Frage [frage] (questionid).
final class SammlungUmfang extends Umfang {
  final int sammlung;
  final int? frage;

  const SammlungUmfang(this.sammlung, {this.frage});

  @override
  String get text => [
    'Fragensammlung cmid $sammlung',
    if (frage != null) 'Frage mit der questionid $frage',
  ].join(', ');
}
