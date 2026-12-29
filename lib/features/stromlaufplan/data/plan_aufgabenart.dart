import 'dart:io';

import '../../../core/engine/engine_liste.dart';
import '../../engine/data/aufgabenart_aus_tausch.dart';
import '../../engine/domain/aufgabenart.dart';
import '../domain/plan_trockenlauf.dart';
import 'js_plan_pruefkern.dart';
import 'plan_element_datei.dart';
import 'plan_element_tausch.dart';
import 'plan_frage_tausch.dart';
import 'plan_quellen.dart';
import 'plan_stack_frage.dart';

/// Die Stromlaufplanaufgaben für den Austausch der Engine. Lädt den Prüfkern;
/// wer sie holt, gibt sie frei. Wirft `PlanPruefkernFehler`.
Future<Aufgabenart> planAufgabenart({
  Directory? webOrdner,
  List<EngineEintrag> liste = engineListe,
}) async {
  final web = webOrdner ?? await findePlanWebOrdner();
  final quellen = await PlanStackQuellen.ausWebOrdner(web);
  final kern = await JsStromlaufplanPruefkern.laden(webOrdner: web);
  final frageErzeuger = PlanStackFrageErzeuger(kern, quellen);
  return AufgabenartAusTausch(
    einzahl: 'Stromlaufplanaufgabe',
    mehrzahl: 'Stromlaufplanaufgaben',
    neu: (e) => e.neuStromlaufplan,
    elemente: planElementTausch(PlanElementErzeuger(quellen), liste: liste),
    trockenlaufElement: (a) => planTrockenlaufElement(kern, a),
    fragen: planFragenAusStackXml,
    trockenlaufFrage: (f) {
      final daten = frageDatenAusFragenvariablen(f.variablen);
      return planTrockenlaufFrage(
        kern,
        daten.aufgabe,
        f.tests,
        hoechst: daten.hoechst,
      );
    },
    tauscheFrage: (f) => tauschePlanFrage(frageErzeuger, f),
    freigeben: kern.freigeben,
  );
}
