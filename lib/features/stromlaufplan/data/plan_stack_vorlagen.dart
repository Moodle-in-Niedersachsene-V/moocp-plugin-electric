import '../../../core/stack/stack_vorlagen.dart' as kern;

export '../../../core/stack/stack_vorlagen.dart' show einsetzen, startFehler;

/// Der Startcode des Plan-Editors im Fragetext: Editor `PlanEditor`, Auswerter
/// `PlanPruef`. Der Stand einer Lösung ist ein Plan mit der Liste `bauteile`.
/// Der Editor schreibt keine eigenständige Seite, die Frage läuft nur in STACK. Er sagt Lernenden, wenn ihre Auswertung scheitert oder ihre gespeicherte Lösung nicht lädt.
final editorStart = kern.editorStart(
  editor: 'PlanEditor',
  auswerter: 'PlanPruef',
  standListe: 'bauteile',
  eigenstaendig: false,
  fehlerImEditor: true,
);

/// Der Startcode der Musterlösung im allgemeinen Feedback.
final musterStart = kern.musterStart(editor: 'PlanEditor');
