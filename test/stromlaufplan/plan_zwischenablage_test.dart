import 'dart:convert';

import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Das Menü „Datei“ des Erstellmodus (`editor/datei.js`): Kopieren und Laden
/// gelten der gezeigten Seite. Oberfläche und Editor sind durch Attrappen
/// ersetzt, Entwurf und Modelle sind die echten.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
  });
  tearDownAll(() => js.freigeben());

  /// Führt [tu] mit einem Entwurf aus, dessen Musterlösung gezeigt wird.
  /// `datei` ist das Menü, `k` sein Kontext; `k.kopiert` und `k.geladen` merken
  /// sich, was an die Zwischenablage und an den Editor ging.
  dynamic werte(String tu) => jsonDecode(
    js.wert('''(function () {
      var bauteil = {id: 'B1', typ: 'spule', bmk: 'Q1', x: 100, y: 100};
      var entwurf = new PlanEntwurf.Entwurf({titel: 'T',
        musterloesung: {bauteile: [bauteil], leitungen: []}});
      var k = {
        optionen: {}, erstellen: true, entwurf: entwurf, aufgabe: entwurf.aufgabe,
        eigen: entwurf.seiten.finde('eigen'), seite: entwurf.seiten.finde('muster'),
        mitExport: false, mitZwischenablage: false, lesen: false, sim: null, anKi: false,
        knoepfe: {}, aufraeumer: [], dateiKnopf: {addEventListener: function () {}},
        entwurfWahl: {addEventListener: function () {}}, zeigeMeldung: function () {},
      };
      k.modell = k.seite.modell;
      k.ablageUi = {
        kopiereText: function (text) { k.kopiert = text; },
        oeffneEinfuegeDialog: function (lade) { k.lade = lade; },
      };
      k.editor = {lade: function (schaltung, id) { k.geladen = {schaltung: schaltung, id: id}; }};
      var datei = PlanDatei.baue(k);
      var eintrag = function (text) { return datei.eintraege().filter(function (e) { return e.text === text; })[0]; };
      return JSON.stringify($tu);
    })()''') as String,
  );

  test('beide Einträge stehen ohne den Schalter im Menü', () {
    expect(
      werte('datei.eintraege().map(function (e) { return e.text || "-"; })'),
      [
        'Neu',
        'Öffnen …',
        '-',
        'Speichern',
        '-',
        'In Zwischenablage kopieren',
        'Aus Zwischenablage laden',
      ],
    );
  });

  test('kopiert wird die gezeigte Seite im Format der Lernenden', () {
    final r = werte('''(function () {
      eintrag('In Zwischenablage kopieren').tu();
      return PlanEntwurf.standLesen(k.kopiert).schaltung.bauteile.map(function (b) { return b.id; });
    })()''');
    expect(r, ['B1']);
  });

  test('geladen wird auf die gezeigte Seite, ohne die Sperrzeichen eines '
      'Stands aus der Aufgabe', () {
    final r = werte('''(function () {
      eintrag('Aus Zwischenablage laden').tu();
      var stand = PlanEntwurf.standErzeugen({titel: 'Fremd'}, {
        bauteile: [{id: 'B7', typ: 'spule', bmk: 'Q2', x: 100, y: 100, fest: true}], leitungen: []});
      var ergebnis = k.lade(JSON.stringify(stand));
      return [ergebnis.ok, k.geladen.id, k.geladen.schaltung.bauteile[0].id,
        'fest' in k.geladen.schaltung.bauteile[0]];
    })()''');
    expect(r, [true, 'muster', 'B7', false]);
  });

  test('Beliebiger Text wird mit einer Meldung abgewiesen', () {
    final r = werte('''(function () {
      var ergebnis = datei.ladeStand('Hallo Welt');
      return [ergebnis.ok, ergebnis.meldung, k.geladen === undefined];
    })()''');
    expect(r[0], isFalse);
    expect(r[1], contains('kein gültiges JSON'));
    expect(r[2], isTrue);
  });
}
