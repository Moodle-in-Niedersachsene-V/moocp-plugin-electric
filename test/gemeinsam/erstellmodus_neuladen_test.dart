// Der Erstellmodus beider Aufgabenarten nach F5 oder Absturz: Die Seite bekommt ihren letzten Stand wieder, und was nur das
// Plugin kennt, geht dabei nicht verloren. Die Seite spielt der Test nach.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/web/browser_oeffner.dart';
import 'package:elektro/core/web/editor_dienst.dart';
import 'package:elektro/features/logik/data/logik_editor.dart';
import 'package:elektro/features/stromlaufplan/data/plan_editor.dart';
import 'package:test/test.dart';

class _Browser implements BrowserOeffner {
  late Uri adresse;

  @override
  Future<void> oeffne(Uri adresse) async => this.adresse = adresse;

  Future<HttpClientResponse> _rufe(String api, {Object? sende}) async {
    final client = HttpClient();
    try {
      final uri = adresse.resolve('/${adresse.pathSegments.first}/api/$api');
      final anfrage = sende == null
          ? await client.getUrl(uri)
          : await client.postUrl(uri);
      if (sende != null) {
        anfrage.headers.contentType = ContentType.json;
        anfrage.write(jsonEncode(sende));
      }
      return await anfrage.close();
    } finally {
      client.close();
    }
  }

  /// Lädt die Seite: ihre erste Nummer und der Stand, den sie fortsetzt.
  Future<(int, Object?)> lade() async {
    final entwurf = await _rufe('entwurf');
    await entwurf.drain<void>();
    final nummer = int.parse(entwurf.headers.value('x-elektro-nummer')!);
    final stand = await _rufe('weiter?nummer=$nummer');
    return (nummer, jsonDecode(await utf8.decodeStream(stand)));
  }

  Future<void> melde(int nummer, Object? stand) async {
    final antwort = await _rufe(
      'stand',
      sende: {'nummer': nummer, 'stand': stand},
    );
    await antwort.drain<void>();
    expect(antwort.statusCode, 200);
  }
}

void main() {
  late _Browser seite;
  late EditorDienst dienst;

  setUp(() {
    seite = _Browser();
    dienst = EditorDienst(webOrdner: Directory('web'), browser: seite);
  });
  tearDown(() => dienst.beendeAlle());

  test('Logikaufgabe: der Anlaufschutz aus der Quelle bleibt', () async {
    final editor = LogikEditor(dienst);
    await editor.oeffne(
      quelle: {
        'titel': 'Alt',
        'ausgaenge': [
          {'id': 'Q1', 'name': 'M1', 'anlaufschutz': false},
        ],
      },
    );
    // Den Anlaufschutz kennt die Seite nicht und meldet ihn nicht.
    final arbeit = {
      'entwurf': true,
      'titel': 'Neu',
      'ausgaenge': [
        {'id': 'Q1', 'name': 'M1', 'text': ''},
      ],
    };
    final (nummer, anfang) = await seite.lade();
    expect(anfang, isNull);
    await seite.melde(nummer + 1, arbeit);

    final (neu, stand) = await seite.lade();
    expect(stand, arbeit);
    await seite.melde(neu, stand);
    final entwurf = (editor.lies() as LogikEditorOffen).entwurf;
    expect(entwurf['titel'], 'Neu');
    expect(
      (entwurf['ausgaenge']! as List).single,
      containsPair('anlaufschutz', false),
    );
  });

  test('Stromlaufplanaufgabe: der Stand kommt vollständig zurück', () async {
    final editor = PlanEditor(dienst);
    await editor.oeffne(
      quelle: {'titel': 'Alt', 'betriebsmittel': <Object?>[]},
    );
    final arbeit = {
      'entwurf': true,
      'titel': 'Neu',
      'betriebsmittel': <Object?>[],
      'anforderungen': [
        {'id': 'a'},
      ],
    };
    final (nummer, _) = await seite.lade();
    await seite.melde(nummer + 1, arbeit);

    final (_, stand) = await seite.lade();
    expect(stand, arbeit);
    expect((editor.lies() as PlanEditorOffen).entwurf, arbeit);
  });
}
