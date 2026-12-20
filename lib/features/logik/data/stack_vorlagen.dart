import '../../../core/stack/stack_vorlagen.dart' as kern;

export '../../../core/stack/stack_vorlagen.dart' show einsetzen, startFehler;

/// Der Startcode des Editors der Logikaufgabe im Fragetext: Editor
/// `LogoEditor`, Auswerter `LogoPruef`.
final editorStart = kern.editorStart(
  editor: 'LogoEditor',
  auswerter: 'LogoPruef',
);

/// Der Startcode der Musterlösung der Logikaufgabe im allgemeinen Feedback.
final musterStart = kern.musterStart(editor: 'LogoEditor');
