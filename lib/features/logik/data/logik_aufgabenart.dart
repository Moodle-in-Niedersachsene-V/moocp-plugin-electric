import 'dart:io';

import '../../../core/engine/engine_liste.dart';
import '../../engine/data/aufgabenart_aus_tausch.dart';
import '../../engine/domain/aufgabenart.dart';
import '../domain/trockenlauf.dart';
import 'element_datei.dart';
import 'element_tausch.dart';
import 'frage_tausch.dart';
import 'js_pruefkern.dart';
import 'stack_frage.dart';
import 'web_ordner.dart';

/// Die Logikaufgaben für den Austausch der Engine. Lädt den Prüfkern; wer sie
/// holt, gibt sie frei. Wirft `PruefkernFehler`.
Future<Aufgabenart> logikAufgabenart({
  Directory? webOrdner,
  List<EngineEintrag> liste = engineListe,
}) async {
  final web = webOrdner ?? await findeWebOrdner();
  final quellen = await StackQuellen.ausWebOrdner(web);
  final kern = await JsPruefkern.laden(webOrdner: web);
  final frageErzeuger = StackFrageErzeuger(kern, quellen);
  return AufgabenartAusTausch(
    einzahl: 'Logikaufgabe',
    mehrzahl: 'Logikaufgaben',
    neu: (e) => e.neuLogik,
    elemente: logikElementTausch(ElementErzeuger(quellen), liste: liste),
    trockenlaufElement: (a) => trockenlaufElement(kern, a),
    fragen: logikFragenAusStackXml,
    trockenlaufFrage: (f) {
      final daten = frageDatenAusFragenvariablen(f.variablen);
      return trockenlaufFrage(
        kern,
        daten.aufgabe,
        f.tests,
        hoechst: daten.hoechst,
      );
    },
    tauscheFrage: (f) => tauscheLogikFrage(frageErzeuger, f),
    freigeben: kern.freigeben,
  );
}
