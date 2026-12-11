import 'json_lesen.dart';

/// Eine Größe in einem Anforderungsausdruck: ein Eingang oder ein Ausgang der
/// Aufgabe, gezählt ab 0.
class Groesse {
  final bool istEingang;
  final int index;

  const Groesse.eingang(this.index) : istEingang = true;
  const Groesse.ausgang(this.index) : istEingang = false;

  factory Groesse.ausJson(JsonObjekt j) {
    final art = j.text('art');
    return switch (art) {
      'e' => Groesse.eingang(j.ganzzahl('i')),
      'a' => Groesse.ausgang(j.ganzzahl('k')),
      _ => throw LogikFormatFehler('Unbekannte Art einer Größe: $art.'),
    };
  }
}

/// Der Ausdrucksbaum einer Anforderung, wie ihn der Parser des Prüfkerns
/// liefert (`LogoSim.parse`). Eingänge stehen für „betätigt“, Ausgänge für
/// ihren Wert; „vorher“ ist der Zustand vor dem Schritt, sonst danach.
sealed class Ausdruck {
  const Ausdruck();

  factory Ausdruck.ausJson(JsonObjekt j) {
    Ausdruck unter(String schluessel) => Ausdruck.ausJson(
      j.objektOderNull(schluessel, (o) => o) ??
          (throw LogikFormatFehler('Ausdrucksknoten: $schluessel fehlt.')),
    );
    Groesse groesse() => Groesse.ausJson(
      j.objektOderNull('v', (o) => o) ??
          (throw const LogikFormatFehler('Ausdrucksknoten: v fehlt.')),
    );

    final op = j.text('op');
    return switch (op) {
      'konst' => Konstante(j.ganzzahl('w') != 0),
      'var' => Wert(groesse()),
      'vorher' => Vorher(groesse()),
      'steigt' => Steigt(groesse()),
      'faellt' => Faellt(groesse()),
      'nicht' => Nicht(unter('x')),
      'und' => Und(unter('l'), unter('r')),
      'oder' => Oder(unter('l'), unter('r')),
      '->' => Folgt(unter('l'), unter('r')),
      _ => throw LogikFormatFehler('Unbekannter Ausdrucksknoten: $op.'),
    };
  }
}

class Konstante extends Ausdruck {
  final bool wert;
  const Konstante(this.wert);
}

/// Wert der Größe nach dem Schritt.
class Wert extends Ausdruck {
  final Groesse groesse;
  const Wert(this.groesse);
}

/// Wert der Größe vor dem Schritt.
class Vorher extends Ausdruck {
  final Groesse groesse;
  const Vorher(this.groesse);
}

class Steigt extends Ausdruck {
  final Groesse groesse;
  const Steigt(this.groesse);
}

class Faellt extends Ausdruck {
  final Groesse groesse;
  const Faellt(this.groesse);
}

class Nicht extends Ausdruck {
  final Ausdruck x;
  const Nicht(this.x);
}

class Und extends Ausdruck {
  final Ausdruck links;
  final Ausdruck rechts;
  const Und(this.links, this.rechts);
}

class Oder extends Ausdruck {
  final Ausdruck links;
  final Ausdruck rechts;
  const Oder(this.links, this.rechts);
}

/// Folgerung `links -> rechts`.
class Folgt extends Ausdruck {
  final Ausdruck links;
  final Ausdruck rechts;
  const Folgt(this.links, this.rechts);
}
