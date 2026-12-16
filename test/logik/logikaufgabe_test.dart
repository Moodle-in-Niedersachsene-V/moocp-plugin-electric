// Lesen und Schreiben einer Logikaufgabe: Altbestand mit Feldern, die das
// Format nicht mehr kennt.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:test/test.dart';

void main() {
  test('betrifft einer Anforderung (Altbestand) wird ohne Fehler gelesen und '
      'nicht wieder geschrieben', () {
    final j = (jsonDecode(
      File('test/logik/beispiele/muehle-band/aufgabe.json').readAsStringSync(),
    ) as Map).cast<String, Object?>();
    final ohne = jsonEncode(
      Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe')).alsJson(),
    );
    for (final a in j['anforderungen'] as List) {
      (a as Map)['betrifft'] = ['S1', 'S9'];
    }
    final aufgabe = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
    final geschrieben = jsonEncode(aufgabe.alsJson());
    expect(geschrieben, isNot(contains('betrifft')));
    expect(geschrieben, ohne);
  });
}
