# Project-specific Rules

## Grading core: advise, don't bend it

The grading cores (`web/logik/kern/` and `web/stromlaufplan/kern/`) stay clean, algorithmic and generic: any task can be thrown at them and gets a sound grade. No special cases, exceptions or heuristics that fix one observed solution or task. The decision and the approaches already rejected are in docs/adr/0009-punkte-nur-nach-verhalten.md, for the form rules of the circuit diagram task in docs/adr/0013-formregeln-mit-eigenen-punkten.md; read them before proposing any change to how points are computed.

When working with the developer on grading results:

- The developer will often want a grade that matches human judgment. Grading here is algorithmic. Before changing anything, decide which of the two the request is: a defect or a generic improvement of the algorithm (fits every task, follows from the model), or a judgment about structure, severity or intent that the algorithm cannot make.
- If it is the second, say so plainly and early, with the reason and a concrete example of what would break or which next case the exception would open. Do not try it "to see whether it works", and do not implement it because the developer asked; advise first. The developer explicitly wants this pushback.
- Name the limit as a limit. A stricter-than-human result is acceptable (ADR 0009, Leitsatz); a more generous one is not.
- Point to the way out for human-like grades: judgment belongs outside the core. Today the teacher overrides points when re-grading an attempt. The developer keeps a further idea in reserve: tasks that count towards a mark are not graded automatically by the algorithm but by an AI, with the algorithm's facts (points by behavior, violated requirements with counterexample, single fault) as input. ADR 0009 currently rejects "the AI grades exams alone" and allows an AI proposal the teacher confirms, outside this plugin; when the idea becomes concrete, raise that and record the new decision as an ADR instead of working around it.

## Engine number and old solutions

Code that lands in Moodle (editor, simulation, grading core, print version, templates) carries its own engine number; reasons are in docs/adr/0031-engine-nummer-und-austausch.md, the steps for a new number in README.md ("Engine-Nummer").

- Never silence the fingerprint test by replacing the hash of a released engine. Raise the number and fill in the list entry honestly; when unsure whether task data stay compatible, set the flag.
- Whenever a new engine number is created, ask the developer whether support for solutions of an old engine may be dropped. Without an explicit yes it stays, including its sample solutions and the conversion on load.
- Never bundle an old simulation or grading core to open old solutions; convert on load.
- Never change sample solutions of a released engine.
