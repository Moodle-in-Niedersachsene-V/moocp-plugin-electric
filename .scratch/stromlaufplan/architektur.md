# Architektur: Stromlaufplanaufgabe

Arbeitsunterlage für die Tickets unter `issues/`, auf Englisch, weil sie sich an die umsetzenden Agenten richtet. Sie beschreibt den Entwurf, nicht den Stand: Was gebaut ist, steht mit der Umsetzung in `docs/design.md` und `docs/adr/`. Die Entscheidungen des Entwicklers stehen in [spec.md](spec.md) und gehen vor. Pfade sind relativ zum Repository.


Scope of evidence: read-only design. Nothing was changed, no tests, analyzer or builds were run. Read in full: the spec, project rules, `docs/design.md`, `docs/requirements.md`, ADRs 0008/0009/0012, GLOSSARY, both JS cores, `logo-abnahme.mac`, `erstellen.html`, the STACK/element/print generators, `pruefkern.dart`, `js_pruefkern.dart`, `kern_klebstoff.dart`, `logikaufgabe.dart`, `abnahme.dart`, `bewertung.dart`, `test/support/kern_zugriff.dart`, the skill's `format.md`. Read only in part or as outline: `editor.js` (lines 2670–2930, 3144–3644, 3988–4298 only via outline), `logik_werkzeuge.dart` (structure + `frage`), `editor_dienst.dart` (outline), `aenderung.dart` (first 80 lines). Not opened: ADRs 0004/0005/0010/0011 individually, `aufbauvergleich.dart`, `netzliste.dart`, `web_ordner.dart`, `SKILL.md`. Where a statement rests on the unread parts it is marked "to verify".

The later constraint (split view plan + LOGO! program, editors as components, inner-behaviour seam, cross-reference data) is folded into sections 2, 3 and 7 (7.0 and 7.6).

## 0. File map (every file is introduced here with its absolute path; later sections use the bare name)

Root: `(Repository)`

New shared JS (kern, run in browser and QuickJS):
- `web\gemeinsam\kern\ausdruck.js` – global `ElektroAusdruck` (requirements language)
- `web\gemeinsam\kern\auswertung.js` – global `ElektroAuswertung` (hash `kennzeichen`, `bereinigeText`, `punkte;z;text`, `huelle`, `angerechnet`)
- `web\gemeinsam\kern\erkundung.js` – global `ElektroErkundung` (generic state-space search; used only by the Stromlaufplan in v1)

New shared JS/CSS (editor parts, global namespace `EditorTeile`):
- `web\gemeinsam\editor\grund.js`, `dom.js`, `verlauf.js`, `seiten.js`, `debug.js`, `ablage.js`, `menue.js`, `dialog.js`, `ansicht.js`, `auswahl.js`, `leiste.js`, `teile.css`
- `web\gemeinsam\editor\erstellseite.js` – the Standnummer protocol of today's `erstellen.html` (only loaded by local pages, never embedded)

New Stromlaufplan JS:
- `web\stromlaufplan\kern\plan-bibliothek.js` – `PlanBibliothek`
- `web\stromlaufplan\kern\plan-sim.js` – `PlanSim`
- `web\stromlaufplan\kern\plan-pruef.js` – `PlanPruef`
- `web\stromlaufplan\editor\symbole.js`, `modell.js`, `leitungen.js`, `editor.js` (`PlanEditor`), `plan.css`, `hilfe.js`, `erstellen.html`

Existing files that matter most:
- `web\logik\editor\editor.js` (4651 lines, one IIFE, `starte` is a 2260-line closure)
- `web\logik\kern\logo-sim.js`, `logo-pruef.js`, `logo-abnahme.mac`
- `lib\features\logik\data\stack_quellen.dart`, `stack_bloecke.dart`, `stack_frage.dart`, `stack_vorlagen.dart`, `stack_ablage.dart`, `element_datei.dart`, `element_regeln.dart`, `druck_fassung.dart`, `js_pruefkern.dart`, `kern_klebstoff.dart`, `logik_editor.dart`
- `lib\features\logik\mcp\logik_werkzeuge.dart`
- `lib\werkzeuge.dart`, `lib\logik.dart`
- `test\support\kern_zugriff.dart`

New Dart: `lib\features\stromlaufplan\{domain,data,mcp}\…`, `lib\stromlaufplan.dart`, new core folders `lib\core\json\`, `lib\core\stack\`, `lib\core\moodle\` (section 8).

---

## 1. Formats

### 1.1 Schaltung (the plan)

```json
{
  "bauteile": [
    { "id": "B1", "typ": "schiene", "leiter": "L1", "x": 40, "y": 40, "laenge": 600 },
    { "id": "B2", "typ": "ls1", "x": 120, "y": 80, "dreh": 0, "bmk": "F1", "text": "Steuersicherung",
      "anschluesse": { "o1": "1", "u1": "2" }, "lage": { "bmk": [-30, 0], "text": [-30, 14] } },
    { "id": "B7", "typ": "spule_anzug", "x": 300, "y": 400, "bmk": "K1", "zeit": 5,
      "anschluesse": { "o": "A1", "u": "A2" } },
    { "id": "B9", "typ": "text", "x": 500, "y": 60, "text": "Rechtslauf" }
  ],
  "leitungen": [
    { "id": "V1", "punkte": [[120, 40], [120, 80]] },
    { "id": "V2", "von": "B2.u1", "nach": "B7.o" }
  ],
  "strompfade": [ { "x": 120, "nr": "1" } ]
}
```

- `x`,`y`: origin of the symbol on the 10-px grid (origin = first terminal of the unrotated symbol); `dreh` 0/90/180/270 clockwise, default 0. No mirroring in v1.
- `bmk`: Betriebsmittelkennzeichen as typed (string, may be empty). `text`: free text of the component. `anschluesse`: map terminal key (from the library, never a label) to the Anschlussbezeichnung as typed. `lage`: offsets `[dx,dy]` of moved labels, keys `bmk`, `text` or a terminal key; absent = default place.
- `zeit` (seconds, number) only on `spule_anzug`/`spule_abfall`. `laenge`,`leiter` only on `schiene`. `fest: true` marks a part that came from a locked Vorgabe (section 7.5).
- Unknown fields pass through unchanged (as `Anzeige.weitere` does today).
- `strompfade` exists only at level "von Hand"; at "automatisch" numbers are derived, never stored.

**What a wire is.** Decision: a `Leitung` is a stored orthogonal polyline (`punkte`, grid points); connectivity is derived from geometry by one rule, used identically by the core and by the drawing code:

> A point connects to a line it lies on. Points are component terminals and the two end points of every Leitung. Lines are the segments of every Leitung and the line of a Schiene. Two terminals at the same grid point are connected. Two Leitungen that only cross (no end point at the crossing) are not connected. Two Leitungen that overlap along a stretch are connected.

Auto-junction is therefore not an object: ending a wire on an existing wire makes that end point lie on it; the editor draws a dot wherever three or more directions meet (same idea as `verzweigungen` today). There is no Verbindungspunkt component and no node list.

Reason: what is drawn is what is graded and printed; a learner's stand is self-contained; print needs no router; locked wires stay stable by id; nothing dangles when a wire is deleted (the other wire just has a free end). Rejected: (a) logical wires with computed routes as in the logic editor – all routes jump whenever anything moves, and the user-chosen junction point (spec 15) cannot be stored; (b) explicit junction nodes that split wires – ids change on split, which breaks locking by id and needs bookkeeping.

**Input convenience `von`/`nach`.** A wire may be given without `punkte` as `"von": "<bauteilId>.<anschluss>"`, `"nach": …`; an end may also be `"<schienenId>"` or `"<leitungsId>"`. The core connects these logically; the editor routes them on load and from then on writes only `punkte`. Reason: the KI writes drafts and Gegenproben; netlist-style ends are robust, coordinates of bends are not. Component positions must always be given (no auto-layout in v1; the skill's format file documents a column convention).

Validity (`PlanSim.lies(schaltung)` returns `fehler[]`; an invalid plan gets 0 points with the message, like an invalid logic circuit): unknown `typ`, duplicate `id`, non-orthogonal or off-grid `punkte`, `von`/`nach` naming something missing, an id with other characters than letters, digits, `_` and `-`, a coordinate beyond ±100000, a rotated Schiene. The Betriebsmittel conflicts of section 2.3 are reported by `uebersetze` (in `anlage.fehler`), because only the translation groups symbols.

### 1.2 Stromlaufplanaufgabe

```json
{
  "titel": "Wendeschützschaltung",
  "aufgabentext": "…",
  "betriebsmittel": [
    { "kennzeichen": "S0", "art": "taster", "text": "Aus" },
    { "kennzeichen": "F2", "art": "motorschutzrelais" },
    { "kennzeichen": "Q1", "art": "schuetz", "text": "Rechtslauf" },
    { "kennzeichen": "K1", "art": "zeitrelais_anzug", "zeit": 5 },
    { "kennzeichen": "M1", "art": "motor3", "anlaufschutz": false }
  ],
  "anforderungen": [
    { "id": "laeuft", "art": "erreichbar", "ausdruck": "rechts(M1)", "punkte": 0, "kategorie": "funktion", "text": "…" },
    { "id": "verriegelt", "art": "immer", "ausdruck": "nicht (Q1 und Q2)", "punkte": 2, "kategorie": "sicherheit", "setzt_voraus": ["laeuft"], "text": "…" },
    { "id": "form_kennzeichen", "art": "form", "regel": "kennzeichen", "punkte": 2, "setzt_voraus": ["laeuft"], "text": "Betriebsmittelkennzeichen nach Norm" }
  ],
  "beschriftung": { "kennzeichen": "freitext", "anschluesse": "auswahlliste", "strompfade": "automatisch" },
  "vorgabe_gesperrt": false,
  "anzeige": { "feedback": true, "musterloesung": false, "export": false, "zwischenablage": true },
  "ausgangsstellung": { "bauteile": [], "leitungen": [] },
  "musterloesung": { … },
  "gegenproben": [ { "name": "ohne Schützverriegelung", "schaltung": { … }, "punkte": 4 } ]
}
```

Decisions:
- `betriebsmittel` replaces `eingaenge`/`ausgaenge`: it declares every Kennzeichen that requirements mention, with its `art` (one of `taster`, `schalter`, `not_halt`, `grenztaster`, `naeherungsschalter`, `sicherung`, `leitungsschutzschalter`, `motorschutzschalter`, `motorschutzrelais`, `schuetz`, `zeitrelais_anzug`, `zeitrelais_abfall`, `leuchte`, `motor3`, `motor6`). Reason: requirements must be parsable without a circuit, and the state space must be fixed by the task, not by what a learner draws. Rejected: deriving names from the Musterlösung (two homes; the grader would then read the Musterlösung).
- Form-rule categories are rows of `anforderungen` with `art: "form"` and `regel` instead of `ausdruck` (`absicherung`, `kennzeichen`, `anschluesse`, `strompfade`, `zeitrelais`). Reason: points, `setzt_voraus`, "nicht angerechnet", report rows, Teillösungen and the 0-points checks for empty plan and unchanged Vorgabe all work unchanged; no second points mechanism. Rejected: a separate `formregeln` object (needs its own prerequisite mechanism, otherwise an empty plan earns full form points).
- `kategorie` (`funktion` | `sicherheit`) on behaviour rows is display grouping only.
- Time target: `betriebsmittel[].zeit` (seconds). It is checked by rule `zeitrelais` only when present.
- `beschriftung`: values `automatisch` | `auswahlliste` | `freitext` for `kennzeichen` and `anschluesse`, `automatisch` | `von_hand` for `strompfade`; missing = `freitext`/`freitext`/`automatisch` (spec 12).
- `vorgabe_gesperrt`: default false. The logic task gets the same field name.
- `anzeige`, `ausgangsstellung` (UI name "Vorgabe"), `musterloesung`, `gegenproben`, Entwurf with `entwurf: true`: exactly as in the logic task.

---

## 2. Component library

Decision: one declarative table in `plan-bibliothek.js` (kern, no DOM) holds everything electrical and normative; `symbole.js` (editor) holds one draw function per `symbol` key. Reason: the core needs terminals, roles and rules; the STACK question needs the same table; drawing is not needed for grading. Rejected: one table including SVG paths in the kern (drags drawing code into QuickJS grading and the Dart library).

Entry shape: `{ typ, gruppe, name, symbol, pole, anschluesse: [{key, x, y}], rolle, ruhe, verzoegerung, antrieb, buchstaben, anschlussregel, auswahl }`.

Terminal keys: two-terminal symbols `o`/`u` (top/bottom of the unrotated symbol); n-pole symbols `o1,u1 … o3,u3` (poles left to right, pitch 20); `motor3`: `u1,v1,w1`; `motor6`: `u1,v1,w1` top, `w2,u2,v2` bottom (terminal-board order); a `schiene` has no terminal key; a wire end names it by its id alone (`von: "B1"`).

### 2.1 Table for v1

| typ | Gruppe | Pole | rolle | antrieb | Buchstaben | anschlussregel |
|---|---|---|---|---|---|---|
| `schiene` (`leiter` L1/L2/L3/N/PE) | Versorgung | – | `quelle` | – | none (name is the leiter) | none |
| `sicherung1` / `sicherung3` | Schutz | 1 / 3 | `schutz` (trennt, kurzschlussschutz) | `sicherung` | F | `haupt` |
| `ls1` / `ls3` | Schutz | 1 / 3 | `schutz` (trennt, kurzschlussschutz) | `ls` | F | `haupt` |
| `motorschutzschalter` | Schutz | 3 | `schutz` (trennt, kurzschlussschutz) | `motorschutzschalter` | Q, F | `haupt` |
| `motorschutzrelais` | Schutz | 3 | `schutz` (main paths always conducting, no kurzschlussschutz) | `motorschutzrelais` | F | `haupt` |
| `schliesser` / `oeffner` | Kontakte | 1 | `kontakt` ruhe s / oe | – | from the Betriebsmittel | `hilfs` |
| `hauptkontakt3` | Kontakte | 3 | `kontakt` ruhe s | – | from the Betriebsmittel | `haupt` |
| `schliesser_anzug`, `oeffner_anzug`, `schliesser_abfall`, `oeffner_abfall` | Kontakte | 1 | `kontakt`, `verzoegerung` anzug/abfall | – | from the Betriebsmittel | `hilfs_verzoegert` |
| `taster_s` / `taster_oe` | Betätigung | 1 | `kontakt` | `taster` | S | `hilfs` |
| `schalter_s` / `schalter_oe` | Betätigung | 1 | `kontakt` | `schalter` | S | `hilfs` |
| `nothalt_s` / `nothalt_oe` | Betätigung | 1 | `kontakt` | `not_halt` | S | `hilfs` |
| `grenztaster_s` / `grenztaster_oe` | Sensoren | 1 | `kontakt` | `grenztaster` | B | `hilfs` |
| `naeherung_s` / `naeherung_oe` | Sensoren | 1 | `kontakt` | `naeherungsschalter` | B | `hilfs` |
| `spule` | Spulen | – | `spule` | `schuetz` | Q, K | `spule` |
| `spule_anzug` (box with cross) | Spulen | – | `spule`, verzoegerung anzug | `zeitrelais_anzug` | K | `spule` |
| `spule_abfall` (filled box) | Spulen | – | `spule`, verzoegerung abfall | `zeitrelais_abfall` | K | `spule` |
| `leuchte` | Verbraucher | – | `verbraucher` leuchte | `leuchte` | P, E | none (not checked) |
| `motor3` | Verbraucher | – | `verbraucher` motor3 | `motor3` | M | fixed, printed U1 V1 W1 |
| `motor6` | Verbraucher | – | `verbraucher` motor6 | `motor6` | M | fixed, printed U1 V1 W1 / W2 U2 V2 |
| `text` | Sonstiges | – | `text` | – | – | never graded |

Actuation kind in simulation follows `antrieb`: `taster` held while the pointer is down; `schalter`, `not_halt`, `grenztaster`, `naeherungsschalter` toggle per click; all `schutz` types toggle "ausgelöst"/"zurückgesetzt" per click.

### 2.2 Terminal-label rules (decision 10), as data

- `spule`: the two labels are `A1` and `A2`.
- `haupt`: pole 1 `1`/`2`, pole 2 `3`/`4`, pole 3 `5`/`6`; one-pole: `1`/`2`.
- `hilfs`: two digits; second digits `1`/`2` for an Öffner, `3`/`4` for a Schließer; the first digit (Ordnungsziffer 1–9) equal on both terminals and unique among all `hilfs`/`hilfs_verzoegert` symbols of the same Betriebsmittel. Exception read from the Betriebsmittel's `antrieb`: if it is `motorschutzrelais`, an Öffner must be `95`/`96` and a Schließer `97`/`98`. Second exception, also read from the `antrieb`: on a hand-operated or sensor Betriebsmittel (`taster`, `schalter`, `not_halt`, `grenztaster`, `naeherungsschalter`) the Ordnungsziffer may be missing, so `1`/`2` (Öffner) and `3`/`4` (Schließer) are right, as in the developer's example plans (`1S2` with `1`-`2`, and `1S2` with `3`-`4` next to `11`-`12`). A missing Ordnungsziffer counts as one value of its own for the uniqueness check: at most one symbol of a Betriebsmittel may do without. On a contactor or time relay one-digit labels stay wrong (they name main contacts).
- `hilfs_verzoegert`: as `hilfs` with function digits `5`/`6` (Öffner) and `7`/`8` (Schließer).
- Which terminal carries the lower number is not checked (both practices exist); see open question 10.4.

`auswahl` holds the fixed option list for level "Auswahlliste" per rule, right and wrong mixed (for a one-pole contact: 11-12, 13-14, 21-22, 23-24, 31-32, 33-34, 15-16, 17-18, 95-96, 97-98, 1-2, 3-4, A1-A2). Palette symbols draw no terminal labels.

### 2.3 One Kennzeichen, one Betriebsmittel (decision 7)

All symbols with the same non-empty `bmk` (after trimming) form one Betriebsmittel. Its **Hauptsymbol** is the symbol with an `antrieb`; plain contacts are dependents and take the position of the Betriebsmittel. Rules, all generic:
- Several symbols with the same hand or sensor `antrieb` under one Kennzeichen are allowed (several contacts of one Taster – Tasterverriegelung).
- Any other second Hauptsymbol under one Kennzeichen (two coils `Q1`, coil plus Taster, two lamps `P1`) is a validity error naming the symbols. Reason: there is no defensible simulation of "two coils, one contactor"; the editor refuses the entry at once, the core rejects it for hand-written files. Rejected: OR of both coils (invents physics).
- A contact whose Kennzeichen has no Hauptsymbol stays in rest position forever (not an error; like an input the task does not have).
- A Hauptsymbol without a Kennzeichen is a Betriebsmittel of its own (anonymous, identified by its component id, never matched with the task, always foreign): an unlabelled lamp lights, an unlabelled coil pulls in (it has no contacts), an unlabelled fuse trips, an unlabelled Taster can be pressed in the simulation. Reason: what a learner has drawn and wired must work in the simulation before it is labelled; labelling is the business of the form rules. Requirements cannot name it, so it earns nothing. A contact without a Kennzeichen belongs to nothing and stays at rest.
- A plan may hold Betriebsmittel the task does not declare (typically the fuses, which no requirement names), in the Musterlösung as well as in a learner's plan. They are simulated and can trip by a short circuit, but the search never actuates them by hand, so they do not enlarge the state space. A task declares a protective device only when a requirement speaks about it.
- A Betriebsmittel of the task counts as present only if the plan has a Hauptsymbol with that Kennzeichen whose `antrieb` equals the task's `art`. Otherwise it is treated as absent (input never acts, observable stays 0) and the report says so ("S1 ist in der Aufgabe ein Taster, im Plan ein Schalter"). Reason: never more generous than a teacher, who would mark the wrong device; no special case per task.

### 2.4 Näherungsschalter

Decision: a two-terminal contact (Schließer or Öffner) with the proximity actuator drawn on it (diamond), Kennbuchstabe B, terminal rule `hilfs`, toggled by click. Reason: v1 has only AC rails and no DC supply; a three-wire sensor (BN/BU/BK) would need a supply model nobody asked for. Rejected: three-wire symbol with supply terminals (later, as a new library row; no core change needed because consumers and contacts are already separate roles).

### 2.5 Seam: component with inner behaviour (spec 23 to 25) – interface only

A library row may carry `inneres: '<name>'`; the component stores opaque data in `bauteil.inneres` (for the LOGO! later: the logic `Schaltung`). The core knows only this interface, registered at load time:

```js
PlanSim.registriereInneres(name, {
  erzeuge(daten)        // -> { fehler: [], zustand }   once per component when the plan is translated
  schritt(zustand, ein) // ein[i] = 0/1 "input terminal i is energised" -> { zustand, aus: [0/1…], stabil }
  schluessel(zustand)   // -> string, part of the state key of the search
  ereignisse(zustand)   // -> pending time events, [] in v1
});
```

The library row declares which terminals are supply, which are inputs (index i) and which terminal pairs are output contacts (index k, closed when `aus[k]` is 1). The plan's pass (section 3.4) calls `schritt` together with the coils; the output contacts behave like contacts of a Betriebsmittel. The inner state is stored in the plan state under `inneres[bauteilId]` and is returned by `PlanSim.anzeige(...)` untouched, so a viewer (later: a read-only logic editor instance) can render it. Cross-reference: the translated plan keeps the tables terminal → net and net → terminals with `bmk` and `text`; "which Betriebsmittel is wired to input I3" is a pure query on them (not built in v1). In v1 the seam is exercised only by a test double.

---

## 3. Simulation core (`plan-sim.js`)

Public functions: `lies`, `netze`, `uebersetze(aufgabe, schaltung) -> anlage`, `auswerten(anlage, stellung)`, `einschalten(anlage, start)`, `schritt(anlage, zustand, ereignis)`, `ereignisse(anlage, zustand)`, `anzeige(anlage, zustand)`, `zustandsSchluessel(anlage, zustand)`, `registriereInneres`. The exact shapes are documented in the head of `plan-sim.js`; this document gives the rules. An `anlage` is not changed after translation; results of `auswerten` are read-only. Every public function answers a malformed state or position with an error value instead of throwing. All pure and deterministic: no clock, no random, no dependence on array order of the input (every result that names components sorts by `id`).

### 3.1 Net building

Union-find over all terminals and wire ends by the rule of 1.1 (plus `von`/`nach` unions). Result: `netz` number per terminal; a Schiene contributes its `leiter` as the potential of its net. Integer arithmetic only. Done once per plan in `uebersetze`.

### 3.2 State

`zustand = { bet[], ausg[], an[], ks, inneres{} }`: positions of hand/sensor Betriebsmittel, "ausgelöst" per protective Betriebsmittel, "angezogen" per coil-driven Betriebsmittel (contactor, time relay), short-circuit flag of the last step, and per component with inner behaviour `inneres[id] = { zustand, aus }` (its opaque state and its outputs).

Contact position: the "betätigt" value of a Betriebsmittel is `bet`, `an` or `ausg` according to its Hauptsymbol; a Schließer is closed when it is 1, an Öffner when it is 0. Poles of `sicherung*`, `ls*`, `motorschutzschalter` conduct while not ausgelöst; poles of `motorschutzrelais` always conduct (it only moves its auxiliary contacts). Auxiliary contacts of a protective device follow what the library row declares: for `sicherung*`, `ls*` and `motorschutzschalter` they follow the main contacts ("betätigt" = switched on, so a Schließer 13-14 is closed while the device is on and opens when it trips); for `motorschutzrelais` they follow the tripping (95-96 opens, 97-98 closes). Reason: that is how the real devices are built; a contactor coil wired through 13-14 of the Motorschutzschalter must drop when it trips.

### 3.3 Evaluation of one position (`auswerten`, memoised by the position key)

1. **Potentialknoten**: union of nets over all closed contacts and conducting poles. Each node has a set of potentials from the rails in it.
2. **Kurzschluss**: a node with two different potentials out of {L1, L2, L3, N, PE}, except the pair N+PE.
3. **Which protective device trips**: a device with `kurzschlussschutz` trips if one of its closed poles carries short-circuit current: with that one pole removed, its two ends reach rails of two different potentials (end A reaches potential P, end B reaches potential Q, P ≠ Q). Poles whose two ends are the same net are ignored. If a short exists and no device trips, it is an unprotected short (flag stays set, see 5).
   Reason: order-independent, about fifteen lines, both fuses of a parallel pair trip, a device in a dead branch does not. Rejected: "devices on a shortest path" (depends on drawing order), exact simple-path test via biconnected components (more code; differs only for a loop hanging on a single net, which school circuits do not have). The over-approximation is recorded in the ADR, together with two more simplifications of this rule: fuses in series both trip (no selectivity), and a three-pole Schmelzsicherung trips as one unit. The per-pole test runs only when the position has a short.
4. **Energised two-terminal consumers** (coil, Leuchte): energised iff one terminal's node has exactly one potential and it is a phase, and the other's has exactly N. A node with two potentials has no defined potential, so nothing on a shorted node is energised.
5. **Diagnosis for the display and the report** (no effect on behaviour): treat consumers as conducting in a second union; a non-energised consumer whose terminals then reach a phase and N is "in Reihe mit …" (names the consumers between); phase but no N: "Rückleiter fehlt"; PE instead of N: "PE ist kein Rückleiter"; two phases: "liegt zwischen zwei Außenleitern"; N joined with PE: "Der Rückleiter N ist mit PE verbunden". Diagnoses are not part of the memoised evaluation (the search never needs them); a function of their own computes them for the display.
6. **motor3**: runs iff `u1,v1,w1` lie on three different single phases. Direction: (L1,L2,L3), (L2,L3,L1), (L3,L1,L2) = rechts, the other three = links.
7. **motor6** (windings u1-u2, v1-v2, w1-w2): Stern iff `u1,v1,w1` on three different phases and `u2,v2,w2` in one node whose potential set is empty or {N}. Dreieck iff all six terminals have exactly one phase, `u1,v1,w1` differ, `u2,v2,w2` differ, and each winding has different phases at its ends. Direction as in 6 from `u1,v1,w1`. Both contactors closed joins three phases in one node, which rule 2 already reports as Kurzschluss – no special case.

### 3.4 Step semantics (`einschwingen`)

```
ks := 0
repeat until stable or a state repeats:
  A := auswerten(position of zustand)
  if A names tripping devices: set their ausg := 1, ks := 1, continue      (protection acts first)
  if A has an unprotected short: ks := 1
  soll per coil-driven Betriebsmittel:
      Schütz:            erregt
      anzugverzögert:    erregt ? an : 0          (pull-in only by the time event)
      abfallverzögert:   erregt ? 1 : an          (drop-out only by the time event)
      inner components:  schritt(zustand, ein)
  AN := those with soll 1 and an 0;  AB := those with soll 0 and an 1
  if AN and AB are empty: stable, return
  if AN and AB are both non-empty (Überlappungsprobe):
      evaluate the position with AN applied and AB not yet applied, for Kurzschluss only;
      a short there trips devices and sets ks := 1
  units := every coil of AN and AB, every inner component that switches (as a whole)
  u races v iff v is no longer pending after u alone has switched; v also races the units that jointly take its cause
      iff v is no longer pending after all others have switched
  no race:  apply AN and AB together
  a race:   branch: per racing unit "this one first, with all non-racing units"; and the tie "all together"
endstaende: every stable state reached. schwingt: a cycle of states without a tie edge is reachable, in which no unit is pending
  throughout without ever switching (weak fairness; checked per strongly connected component); for cycles only, a second graph
  follows every order in which one unit switches alone
zuGross: more than MAX_ZUSTAENDE states beyond the first path, in both graphs together
  (names what switches on any such cycle)
```

- All coils are judged from the same contact positions and switch together unless they race (ADR 0021). Reason: the result does not depend on drawing order or ids. Rejected: sequential update in plan order (as the logic core does; here there is no plan order, any order would be arbitrary).
- Überlappungsprobe: when one contactor pulls in during the pass in which another drops out, the core checks the moment in which both are closed for a short. Reason: without it a reversing or star-delta circuit without Schützverriegelung is graded as safe whenever one contact switches both coils – more generous than a teacher. A circuit in which the new contactor waits for the old one to drop out never has both in the same pass during a changeover, so the check raises no false alarm there (example: Schützverriegelung, whose Öffner needs one pass). Two contactors that pull in together from rest are a race, not a changeover (ADR 0021). Rejected: exploring every switching order, also where the order does not matter (state-space blow-up, settling circuits reported as oscillating); only races branch (ADR 0021). This is a domain rule the developer should confirm (10.1).
- `einschaltenAlle` / `schrittAlle` return every outcome `{endstaende, schwingen, zuGross}` for the search; `einschalten` / `schritt` reduce that to one result for the editor simulation (oscillation if possible, else the first Endstand, with the racing units).
- `einschalten(anlage, start)`: all `an` and `ausg` 0, inputs as given, then `einschwingen`.
- `schritt(zustand, ereignis)`: `{art:'eingang', liste:'bet'|'ausg', i}` toggles one hand/sensor position or one device's `ausg` (trip/reset); `{art:'zeit', k}` is allowed only while pending and sets `an[k]` to 1 (anzug) or 0 (abfall); then `einschwingen`. Exactly one event per step.
- Manual trip: the same toggle for Motorschutzrelais, Motorschutzschalter, Sicherung, Leitungsschutzschalter; a tripped device stays tripped until toggled back.
- Latching: `schalter`, `not_halt`, sensors and protective devices keep their position; `taster` is pressed and released as two events (grading) or held with the pointer (simulation, like `gehalten` today).
- Oscillation (Flatterschaltung): the core remembers the state key of every pass; the circuit oscillates exactly when it can enter a cycle of states that does not need a tie and that no permanently pending change would end → `stabil: false`; grading ends there with 0 points as in the logic task. Reason: a fixed pass limit reports large circuits that do settle as oscillating. A guard of 10000 passes remains for a component with inner behaviour that never repeats.
- Known limit of the Überlappungsprobe: it checks only the position "everything of AN applied, nothing of AB". With two contactors pulling in and one dropping in the same pass, a short that exists only in another intermediate position is not seen. Recorded in the ADR.

---

## 4. Time

- A delay relay has no extra state: "läuft" is derived – anzug: erregt and not an; abfall: not erregt and an. `PlanSim.ereignisse(anlage, zustand)` lists these pending expiries.
- **Grading**: a pending expiry is one more event of the search, like a key press; any order of events is explored; seconds are never compared. `steigt(K1)` is the moment an anzugverzögertes relay switches, `faellt(K1)` the moment an abfallverzögertes one releases – no new language element.
- **Simulation** (`SimSteuerung` in the editor, one per editor instance): after every step it compares the pending set with the previous one; a newly pending expiry gets the deadline `jetzt() + zeit·1000`, one that is no longer pending is cancelled; a single 100-ms tick fires due expiries as `schritt({art:'zeit'})` and updates the countdown shown at the coil. `jetzt` and the tick are injectable, so QuickJS tests drive time by hand. Inner components never own timers: their pending events come through `ereignisse` and are scheduled by the same controller – one clock for plan and embedded program.
- **Reuse by later logic timer blocks**: the generic part is the machine interface of `erkundung.js` (section 5.1): a machine reports its pending time events per state. A logic core with timers would implement that interface; nothing is built for it now, and `logo-pruef.js` keeps its own search.
- Known limit, stated in the ADR: two relays started together are explored in both expiry orders even if their times differ, so a circuit that is only correct because 3 s < 5 s fails. Smallest later fix: order constraint for timers started in the same step.

---

## 5. Grading core (`plan-pruef.js` + `erkundung.js`)

### 5.1 Behaviour requirements

**Inputs (event sources)**, in the order of `betriebsmittel`: every entry of art `taster` (press/release), `schalter`, `not_halt`, `grenztaster`, `naeherungsschalter` (toggle), every protective art of the task (trip/reset), then one time source per `zeitrelais_*`. Start states: Taster released, devices not tripped, every combination of Schalter, Not-Halt and sensors. Foreign Betriebsmittel (not named by the task) count as sources too when they can change a net: a foreign taster, switch, Not-Halt, sensor or time relay with a contact whose two terminals lie in different nets that both have something else attached (at least two terminals or a rail) is actuated or expires like a task one, named by its designation, without one by kind and path number ("Taster in Strompfad 3"). Foreign protective devices are not hand-tripped (the Musterlösungen carry foreign F1 and Q2 that the task does not name; hand-tripping them would make `einschalten` fail for every correct plan); they still trip on a short circuit. A Betriebsmittel of the task missing in the plan does nothing.

**Observables** (the name is the `kennzeichen`):

| art | `X` means | functions |
|---|---|---|
| taster, schalter, not_halt, grenztaster, naeherungsschalter | betätigt | `oeffner(X)`, `schliesser(X)` |
| sicherung, leitungsschutzschalter, motorschutzschalter, motorschutzrelais | ausgelöst | – |
| schuetz, zeitrelais_* | angezogen (contacts switched) | – |
| leuchte | leuchtet | – |
| motor3 | läuft | `rechts(X)`, `links(X)`, `spannung(X)` |
| motor6 | läuft | `rechts`, `links`, `stern(X)`, `dreieck(X)`, `spannung(X)` |
| reserved name `kurzschluss` | a short occurred in this step or persists | – |

`spannung(X)` is 1 when at any terminal of the motor's main symbol (u1 v1 w1, with six terminals also u2 v2 w2) the node carries at least one of L1, L2, L3 (one phase at one terminal is enough); N and PE alone give 0, an absent motor gives 0. It exposes bridged poles at a dropped contactor (`spannung(M1) -> Q1`). `oeffner(X)`/`schliesser(X)` are constant per plan: X has at least one contact symbol with both terminals connected, and all such symbols are Öffner (Schließer). They carry "Aus-Taster als Öffner" (spec 20), which behaviour alone cannot observe.

**Language**: the existing one, unchanged for the logic task: `nicht`, `und`, `oder`, `->`, `vorher()`, `steigt()`, `faellt()`, `0/1/wahr/falsch`, arts `immer`/`erreichbar`, `setzt_voraus`, and "Bedingung muss eintreten" for a top-level `A -> B` (result 2). Two extensions live in `ausdruck.js` behind an optional third argument of `parse(text, namen, optionen)`: `optionen.funktionen` (name → resolver of the argument to a namespace entry, resolved at parse time to an ordinary variable node, so `werte` is untouched) and `optionen.muster` (identifier pattern; the plan allows a leading Anlagenziffer such as `1Q1`, which today's pattern cannot read). `LogoSim` passes neither.

**Search** (`ElektroErkundung.erkunde(maschine, pruefungen, grenze)`): breadth-first, level by level, shortest counterexample, as `bewerteListe` does. The machine interface: `quellen`, `starts()`, `moegliche(z)`, `schritt(z, e)` (null = schwingt; every outcome of a race is an event of its own), `schluessel(z)`, `beobachte(z)` (integer vector; before switching on: all 0). `PlanPruef` wraps `PlanSim` as such a machine. The search object is resumable (`laufe(bisMs)`), so the STACK evaluation can run in slices as today (150 ms budget, `warte` callback).

**Size and limits**: state = positions + trip flags + `an` bits + `ks`. `GRENZE` 100000 states as today; the task check rejects more than 10 input sources of the task ("Mehr als 10 Betätigungen und Schutzorgane: Die Prüfung wird zu langsam."); the 10 count the plan's sources too, foreign ones included: above 10 the plan is not checkable (0 points, the report carries one sentence naming the foreign ones and saying to remove actuations and time relays the task does not ask for). Typical tasks (Selbsthaltung, Wendeschütz, Stern-Dreieck) have 4–6 sources and a few hundred states. `auswerten` is memoised per contact position, so cost is dominated by distinct positions, not steps. The number 10 is an estimate; ticket K3 includes a measurement with the three example tasks and a worst-case plan.

**Counterexample**: `start` (sources that are on at switch-on) and `ablauf` as `[quelle, wert]` pairs (with a third number, the Endstand counted from 1, only where a race leaves several; at switch-on `start_endstand`), plus `gegenbeispiel` lines written by the core: "S1 betätigen", "S1 loslassen", "F2 auslösen", "Die Zeit von K1 läuft ab", each followed by what changed ("Q1 zieht an, M1 läuft rechts", "Kurzschluss: F1 löst aus"). A protective device that trips is named even when the task does not name it, later steps say "F1 ist noch ausgelöst"; a taster that stays pressed reads "S0 drücken und halten" and the later step "S1 drücken (S0 ist noch gedrückt)". A violated row whose expression reads only `oeffner`/`schliesser` has no sequence but a sentence ("S0 ist im Plan als Schließer gezeichnet."). The report has `quellen` (name, kennzeichen, bauteil, art, ort, fremd) in the numbering of `start`/`ablauf`; it has no `ms`.

### 5.2 Form rules (never look at the Musterlösung)

Common: each rule returns `verstoesse: [{ bauteile: [ids], text }]`. Points of a form row: `max(0, punkte − Anzahl Verstöße)`, credited only if its `setzt_voraus` hull is fulfilled (same `huelle`/`angerechnet` as behaviour rows). Reason for "one point off per violation": integer, deterministic, what a teacher does, and with `punkte: 1` it is all-or-nothing. Rejected: all-or-nothing (one wrong label of thirty costs everything; tells the learner nothing about progress), proportional (rounding rules to explain). `rails` and `text` components are never judged.

- **`kennzeichen`** – unit: one symbol. Violation if the `bmk` is empty; if it does not have the form optional digits, one capital letter, digits (`Q1`, `1Q1`); if its letter is not in `buchstaben` of the Betriebsmittel's Hauptsymbol; if a dependent contact's Kennzeichen has no Hauptsymbol in the plan. Message e.g. "Q3 (Schließer): Zu diesem Kennzeichen gibt es keine Spule." / "T1: Ein Taster trägt den Kennbuchstaben S."
- **`anschluesse`** – unit: one symbol. Violation if the labels of a symbol do not satisfy its `anschlussregel` (2.2), including a missing label and a repeated Ordnungsziffer within one Betriebsmittel (reported at the second symbol in id order). Message e.g. "Q1, Öffner: 13-14 bezeichnet einen Schließer; ein Öffner endet auf 1-2."
- **`strompfade`** – a Zweig is a cluster of components whose horizontal terminal extents overlap (a three-pole symbol is one extent; closure of overlap; rails and text excluded). This needs component positions only, no wire geometry. Clusters are ordered by their left edge. A marker belongs to the cluster whose extent ±10 px contains its `x`. Violations, one each: cluster without marker; cluster with more than one; marker over no cluster; marker whose number is not greater than its left neighbour's (covers duplicates and descending). Message e.g. "Der Zweig mit Q1 hat keine Strompfadnummer."
- **`absicherung`** – unit: one consumer Betriebsmittel (coil, Leuchte, motor). Take all contacts as closed, remove the poles of every device with `kurzschlussschutz`; if a terminal of the consumer is still connected to a phase rail, it is a violation: "Q1 (Spule) ist nicht abgesichert: Von L1 führt ein Weg ohne Schutzorgan dorthin." A consumer with no connection to any phase is no violation (behaviour rows cover it).
- **`zeitrelais`** – unit: one symbol. Violations: a delayed-contact symbol whose Betriebsmittel is not a time relay of the same kind (anzug/abfall); a plain contact on a time relay; if the task names `zeit` for that Kennzeichen, a coil whose `zeit` differs. Simulation always follows the coil; the contact symbol is form only.

Task check (`pruefen`) additions specific to form rows: a form row with points while its group is at level `automatisch` (free points); a `setzt_voraus` that points at a form row; unknown `regel`; the Musterlösung must have no violation of any of the five rules, whether or not the task scores them (spec 14).

### 5.3 Points, report, single-fault search

- Total = sum of credited points of all rows, behaviour and form alike.
- Report: the logic report shape, plus per row `art`, `kategorie`, `regel`, `verstoesse`; plus top-level `hinweise` (missing or mismatching Betriebsmittel, diagnoses of 3.3.5). First row stays the built-in `stabil`.
- Feedback text for learners: `rueckmeldungAnzeige`-style list grouped by `kategorie`; a form row lists its violations, clicking one selects the symbols.
- Single-fault search (Einzelfehler): **no in v1**. Reason: the mutation space (contact kind, wire ends, Kennzeichen) is far larger than in the logic task and each candidate needs a full search; ADR 0009's "named, not scored" hint has no cheap counterpart. The report field `korrektur` is simply absent.
- `PlanPruef.vergleiche(aufgabe, a, b)`: product search of two machines over the same sources, result gleich / verschieden with a trace / unbestimmt at the limit. Needed for "Änderung einordnen" exactly as today.
- Teillösungen: the Musterlösung without the Hauptsymbol of one `schuetz`/`leuchte`/`motor*` of the task at a time, graded as a submission; facts, not messages.

---

## 6. Sharing of the logic cores

**Becomes shared (moved verbatim, re-exported under the old names):**
- from `logo-sim.js` to `ausdruck.js`: `zerlege`, `parse`, `wert`, `werte`. `LogoSim.parse`/`LogoSim.werte` stay as re-exports; `namensraum` stays in `logo-sim.js` (it knows `eingaenge`/`ausgaenge`).
- from `logo-pruef.js` to `auswertung.js`: `kennzeichen`, `bereinigeText`, the `punkte;z;text` formatter, `huelle`, `angerechnet`. `LogoPruef.kennzeichen` etc. stay as re-exports.

**Stays logic-only:** `uebersetze`, `einschwingen`, `rechner`, `bewerteListe`, `gueltig`, Einzelfehler search, `korrekturText`, `gegenbeispielText`, `vergleiche`, `praedikat` (its signature is LOGO-specific), `logo-teil.js`, `logo-kern.mac`.

**New and generic, not used by the logic task:** `erkundung.js`.

Wiring: the UMD head of `logo-sim.js`/`logo-pruef.js` takes the shared module from `require('../../gemeinsam/kern/…')` under Node and from the global otherwise (the pattern `logo-pruef.js` already uses for `logo-sim.js`). Every loader must load the shared file first: `StackQuellen` (decision: its fields `logoSim` and `logoPruef` return the shared file followed by the logic file, so every consumer and test that concatenates `quellen.logoSim` keeps working), `JsPruefkern.laden`, `erstellen.html`, `docs/images/quelle/szene.html`, and the load list in `test/support/kern_zugriff.dart`.

**Honest note on "tests unchanged":** no test file under `test/logik/` needs an edit; the two recorded questions `test/logik/vergleich/{muehle-band,hauptschalter}/aufgabe.stack.xml` embed the kern text and are regenerated (everything outside the embedded kern text stays identical), and the three-name load list in `test/support/kern_zugriff.dart` does (two more file names). There is no way around that short of leaving the code where it is. Fallback if even that edit is unwanted: do not extract; the Stromlaufplan core loads `logo-sim.js` for `parse`/`werte` and duplicates the 40 hash lines. Rejected as default because it puts 14 kB of unused LOGO code into every Stromlaufplan question and makes the new feature depend on the old one's folder.

**Tests that prove logic results are bit-identical** (all existing, none edited): `test/logik/kern_vergleich_test.dart` and `orakel_test.dart` (tag `maxima`, JS against the Maxima core), `pruefkern_test.dart`, `bedingung_test.dart`, `verhalten_test.dart`, `korrektur_test.dart`, `rueckfuehrung_test.dart`, `freie_pins_test.dart`, `fremde_ein_ausgaenge_test.dart`, `teilloesungen_test.dart`, `gegenproben_punkte_test.dart`, `frage_abnahme_test.dart` and `abnahme_test.dart` (the hash against `lk_abnahme`), `stack_frage_test.dart` and `element_datei_test.dart` (embedded code), `bibliothek_test.dart`. Without Maxima on the machine the first two and `abnahme_test.dart` do not run; that must be reported, not assumed.

**Second Maxima core: not needed – confirmed from code.** The question's PRT calls only `lk_abnahme(lk_schluessel, lk_kennung, lk_hoechst, ans1, ans3)`; it requires `listp(ans1)` and integers in `flatten(ans1)` and checks the hash over those numbers, the points and the text. `logo-kern.mac` is not in the grading path. The Stromlaufplan question embeds `logo-abnahme.mac` unchanged. The file stays where it is (`abnahme_test.dart` reads it by path); a move to `web\gemeinsam\kern\` can follow when that test may change.

**What `ans1` is:** `PlanPruef.fingerabdruck(schaltung)` = `[2, anzahlBauteile, anzahlLeitungen, h1, h2]`: format version, two counts, two 31-bit hashes (multipliers 1000003 and 1299709, so they are independent) over the **Prüfform** – a canonical text of everything the grader reads: components sorted by id with typ, x, y, dreh, trimmed bmk, anschluesse, zeit, laenge, leiter, inneres and, since version 2, `text`, `lage` and `zeit` by their type (missing and correctly typed read the same, a wrong type differs because the grading reads it differently); text components with id and position (the count is still without them); wires sorted by id; strompfade sorted by x; without the content of `text` and `lage` and without `fest`. Reason: a full integer encoding of a plan never fits the 255-character limit of STACK test inputs (every test case would be dropped); the fingerprint always fits. `ans2` is the Schaltung as JSON, `ans3` is `punkte;z;text` with `z` over the fingerprint numbers. `rechneAbnahmeNach` recomputes the fingerprint from `ans2` ("antwortPasst"), exactly the role the Antwortliste has today. Rejected: hashing the raw `ans2` text (breaks on any re-serialisation). Hash collisions are not a security matter: the secret is `lk_schluessel`, as today.

---

## 7. Editor

### 7.0 Editors as components (split-view constraint) – what violates it today

`LogoEditor.starte(container, aufgabe, optionen)` already builds into a given container, numbers its ids per instance (`instanzZaehler`, `fid()`, `rasterId`, `le-menue-<kennung>`) and has its key handler on `wurzel`, not on `document`. What is not instance-clean:

| Place in `editor.js` | Problem | Fix, done during extraction |
|---|---|---|
| line 2285: `global.addEventListener('error' / 'unhandledrejection')` at load, with module state `letzteFehler` | page-wide by nature, installed once per load of the file | stays page-wide on purpose, moves to `debug.js`, guarded so that two editor files do not install it twice |
| line 3670: `document.addEventListener('securitypolicyviolation', …)` per instance | every instance reports every violation | the instance that started a download sets a short-lived flag; only it shows the message |
| lines 3056, 3981, 3901: `document` `pointerdown` (menu), `fullscreenchange`, `beforeunload` | removed only on menu close or when `wurzel` leaves the DOM; `beforeunload` only in `beende` | every document/window listener is registered through an instance list `aufraeumer`; `editor.beende()` runs it. `beforeunload` becomes an option the host page sets |
| line 1400: module-level `let nummernDaten` | shared mutable state between instances | move into the instance or the `Entwurf` (to verify what it caches) |
| line 2369: `instanzZaehler` in the logic file | a second editor file would start its own counter at 1 and collide on `le-…` ids | one counter in `grund.js` (`EditorTeile.naechsteKennung()`) used by both editors |
| `editor.css` line 168: `.le-flaeche { height: 62vh; min-height: 440px }` | size from the viewport, not the container | already solved by option `fuellen` (`.le-fuellen`); embedded panes must use it; the new editor has no viewport units at all |
| `erstellen.html` and `stack_vorlagen.dart`: `window.logoEditor` | page glue, one editor per page | stays glue; editor code itself never reads a global instance |
| `svgNs`, `ohneDom` (module level) | a cache and a synchronous mode switch | harmless; move with `dom.js` |

Rules for both editors from now on: no ids without the instance number; no listener outside `wurzel` except through `aufraeumer`; no module-level mutable state except the id counter and the debug log; layout from the container; keyboard shortcuts on `wurzel` (the pane that has focus gets them – `wurzel` or the drawing surface must take focus on pointer-down; to verify for the logic editor in the unread pointer code); undo is per model, hence per pane. Acceptance for this: a dev page with two logic editors and, later, a logic and a plan editor side by side, each working independently.

### 7.1 Extraction from `editor.js` – target files, contents, order

All files are IIFEs `(function (global) { … })(window|globalThis)` that add to `global.EditorTeile`; `editor.js` takes its helpers from there at the top (`const { h, s, bauen } = global.EditorTeile.dom;`), so its body barely changes. `StackQuellen.editor` returns the shared files in order followed by `editor.js`, `StackQuellen.editorCss` returns `teile.css` followed by `editor.css`; therefore `stack_bloecke.dart`, `element_datei.dart`, `druck_fassung.dart` and all tests that use `quellen.editor` need no change. The list of shared files exists once in Dart (section 8); the two HTML pages list them as script tags.

| Step | File | Moves there | Proven by |
|---|---|---|---|
| E0 | plumbing + `grund.js` | `raster`, `begrenze`, `klemme`, `textBreite`, `klon`, `einzeilig`, `formatiereJson`, `dateiname`, id counter | all `test/logik/editor_*_test.dart`, `stack_frage_test`, `element_datei_test`, `druck_fassung_test` |
| E1 | `dom.js` | `SVG_NS`, `ohneDom`, `ohneBrowser`, `xmlText`, `DruckKnoten`, `bauen`, `h`, `s`, `fange`, `pfad`, `druckSvg` (style as parameter) | `druck_fassung_test` |
| E2 | `verlauf.js`, `seiten.js` | class `Verlauf` (`merke`, `verbuche`, `buche`, `vergiss`, `rueckgaengig`, `wiederholen`, `kann…`, `MAX_VERLAUF`) working on two callbacks `momentaufnahme`/`stelleWieder`; `Modell` keeps its method names as one-line delegations. Class `Seiten` without the `schalter` methods, which stay in a logic subclass | `editor_stand_test`, `editor_nummern_test`, `werkzeuge_test` |
| E3 | `debug.js` | `letzteFehler`, `merkeFehler`, `schwaerzeSchluessel`, `debugJson`, `versuche`, `debugKnopfSichtbar`, the constants | `editor_debug_test` (it reads `editor.js` as text at line 175 – check what it asserts before moving) |
| E4 | `ablage.js` (pure part) | `standAlsText`, `standAlsSkript`, `seiteAlsHtml` with the markers as parameters; `standErzeugen`/`standLesen` stay in the logic file | `editor_stand_test` |
| E5 | `menue.js`, `dialog.js` | `baueMenue`, `oeffneMenue`, `schliesseMenue`, `kontextmenue` as class `Menue(wurzel, kennung, aufraeumer)`; `oeffneDialog`, `schliesseDialog`, `frage` as class `Dialog(wurzel)` | browser checklist |
| E6 | `ansicht.js`, `auswahl.js`, `leiste.js`, `ablage.js` (UI part), `teile.css` | zoom and pan (`punkt`, `setzeZoom`, `einpassen`, wheel handler, zoom constants) as class `Ansicht`; selection set, frame selection, Shift/Ctrl as class `Auswahl`; `symbolKnopf`, `knoepfe`, `gruppe`, `werkzeugleiste`, bands, status line and `zeigeMeldung`; `ladeHerunter`, `waehleDatei`, `kopiereText`, `kopiereMitMarkierung`, copy/paste dialogs, CSP notice, `dateiEintraege` | browser checklist |
| E7 | instance cleanliness | the table of 7.0, `aufraeumer`, two-editor dev page | browser checklist |
| E8 | `erstellseite.js` | the inline script of `erstellen.html` (Standnummer protocol) with the editor factory as parameter | `werkzeuge_test`, `test/core/web/editor_dienst_test.dart` |

Not extracted: routing (`wegBerechnen`, `Haufen`, `routeLeitungen`, `verzweigungen`) – spec 17 says wires are new, and the logic router hard-wires "leave right, enter left"; `Modell`, `Entwurf`, figures, `standLesen`, `rueckmeldungAnzeige`.

After each step the logic editor works: every step is "move code, re-import under the same local names"; E0–E4 are covered by QuickJS tests; E5–E7 are not testable without a browser, so each needs the same written checklist run in the real Erstellmodus and in a generated element (place, wire, undo/redo, zoom, menu by mouse and keyboard, dialog, file, clipboard, simulation, Lösung prüfen, Seitenwechsel, Fertig). The checklist is written once in E0 and lives with the tickets.

### 7.2 Stromlaufplan editor – structure

- `symbole.js`: `SYMBOLE[symbol](bauteil, zustand) -> Knoten` built with `EditorTeile.dom.bauen`, so the same code draws in the browser and into `DruckKnoten`. Delay coils carry the box with cross (anzug) or filled box (abfall); delayed contacts the matching arc symbol.
- `modell.js`: `class PlanModell` – `bauteile`, `leitungen`, `strompfade`, a `Verlauf`; editing (`legeAn`, `verschiebe`, `drehe`, `loesche`, `beschrifte`, `verschiebeMarke`, `zieheLeitung`, `verschiebeAbschnitt`), queries (`anschlussBei`, `leitungBei`, `bauteilBei`, `imRahmen`, `ausdehnung`), format (`schaltung()`, `lade`, `ladeFehler`, `strukturSchluessel`). Same interface towards `Seiten` as `Modell`. No DOM; tested in QuickJS.
- `leitungen.js` (pure): 
  - `verlege(von, nach, hindernisse)`: tries in fixed order: straight; the two L-shapes; the Z-shapes with the bend at the midpoint (vertical-first, then horizontal-first); takes the first that crosses no component body and runs along no foreign wire; if none, the vertical-first L. Reason: predictable, twenty lines, and the user can correct. Rejected: A* as in the logic editor (routes that surprise; not needed once segments can be dragged).
  - The user may drag an inner segment sideways (`verschiebeAbschnitt`), which only shifts that segment and stretches its neighbours.
  - Ending on a wire or rail: the end point is the grid point under the pointer projected onto that line. Dropping a component onto a wire so that two of its terminals lie on it cuts the wire between them.
  - Moving a component: at drag start the model works out which wire ends sit on its terminals and which other ends sit on those wires; wires attached to the component are re-laid from the new terminal to their far end; ends that sat on a re-laid wire are projected onto its new course. Nothing else moves.
  - `verzweigungspunkte(leitungen)`: where a dot is drawn.
- `editor.js` (`PlanEditor.starte(container, aufgabe, optionen)`): palette by `gruppe`, layers (wires, components, labels, preview, Strompfad strip above the plan), using `Ansicht`, `Auswahl`, `Menue`, `Dialog`, toolbar and file/clipboard parts. Public object as today's (`schaltung`, `antwort`, `stand`, `ladeStand`, `nurLesen`, `sperre`, `lade`, `modus`, `seite`, `zoom`, `einpassen`, `pruefe`, `entwurf`, `veraendert`, `zieht`, `uebernimmEntwurf`, `meldung`, `beende`). Options as today plus `fuellen`.
- **Labels**: every label (Kennzeichen, free text, each Anschlussbezeichnung, Strompfad number) is its own draggable text; the offset goes to `lage`. Double-click on a component opens "Eigenschaften" (Kennzeichen, freier Text, Anschlüsse, for delay coils the time).
- **Three levels per group** (from `aufgabe.beschriftung`; the Erstellmodus pages always behave as "Auswahlliste, vorbelegt", spec 14):
  - Kennzeichen `automatisch`: a Hauptsymbol gets first allowed letter + next free number; a dependent contact asks "gehört zu" with the Hauptsymbole in the plan. `auswahlliste`: letter list B, E, F, K, M, P, Q, S plus number field (wrong letters are in the list by construction). `freitext`: text field.
  - Anschlüsse `automatisch`: the editor writes the rule's labels (next free Ordnungsziffer). `auswahlliste`: the `auswahl` list of the rule. `freitext`: one field per terminal.
  - Strompfade `automatisch`: clusters of 5.2 from left to right, numbers 1…n drawn above each; nothing stored. `von_hand`: double-click in the strip above a branch creates a number field; stored in `strompfade`.
- **Simulation mode**: `SimSteuerung` (section 4) + `PlanSim.anzeige`: wires coloured by potential (phase, N, none), closed contacts drawn closed, energised coils and lamps highlighted, motor with direction arrow and Y/Δ, countdown at delay coils, tripped devices marked, a band for Kurzschluss with the diagnosis text. Click behaviour as in 2.1.
- **Pages** for the teacher: "Vorgabe", "Musterlösung", "Ausprobieren" through `Seiten`, with a plan `Entwurf` class (fields the page edits: `titel`, `aufgabentext`, `betriebsmittel` texts, `anzeige`, `beschriftung`, `vorgabe_gesperrt`, `ausgangsstellung`, `musterloesung`; everything else passes through). The Musterlösung page shows form-rule violations live when `PlanPruef` is loaded.
- **Student mode, read-only mode, Nachbewerten**: same option logic as today (`nurLesen`, `sperre()`, feedback only with `anzeige.feedback` or when locked for the teacher).
- **Print without browser**: `PlanEditor.druckBauteile(aufgabe)` (the symbols with their names) and `PlanEditor.druckVorlage(aufgabe)` (the Vorgabe on the sheet, never the solution), both through `ohneBrowser` and `druckSvg`.

### 7.3 Constraints from moocp element rules and STACK (apply to every new JS file from the first commit)

- No multi-line string or template literal; only whole-line comments and the whitespace at both ends of each line are stripped (`ohneKommentareUndEinzug`).
- None of: an address with `http`, the words `import` or `fetch` as whole words (also in strings and trailing comments), `XMLHttpRequest`, `WebSocket`, `EventSource`, `sendBeacon`, `importScripts`, `localStorage`, `sessionStorage`, `indexedDB`, `cookie`, `parent`/`top`/`opener.` access, `{@`, `{#`, `[[`, `]]`, `<script`, `</script`, `<!--`. The SVG namespace is never written out; it comes from `SVG_NS()`.
- No second file loaded at run time; everything is concatenated into one function.
- A test (`test/stromlaufplan/einbettung_test.dart`) runs `pruefeCode(ohneKommentareUndEinzug(…))` and `elementFehler` over every new JS file from milestone 1 on, so a violation fails the day it is written.
- `erstellseite.js` and the `erstellen.html` pages are the only places that talk to the plugin; they are never embedded.
- STACK test inputs: `ans1` is the fingerprint (about 40 characters), `ans2` in test cases stays `"{}"`, `ans3` is shortened with a recomputed hash as today – no test case is dropped.

### 7.4 Dry run without Moodle (spec 26)

A dev scene `docs\images\quelle\stromlaufplan-szene.html` (next to today's `szene.html`, not shipped) loads the files by script tags with an inline example task: this is the first joint review (milestone 2) without any Dart. From milestone 3 the real Erstellmodus through `elektro_stromlaufplan_editor`.

### 7.5 "Vorgabe sperren" in both editors

- Plan editor: when a learner's page starts from the Vorgabe and `vorgabe_gesperrt` is true, every Bauteil and Leitung of it gets `fest: true`, stored in the stand. A `fest` part cannot be moved, deleted, rotated or relabelled; wires may end on its terminals and on a `fest` wire (no split is needed in the geometry model, so the flag never has to be inherited).
- Logic editor: nothing is stored. A block is locked iff the flag is set and its id is in `ausgangsstellung.bloecke`; a pin of it is locked iff the Vorgabe has a source there; negations of a locked block are locked; free pins may be wired. The logic `Schaltung` format and the grading path do not change.
- Loading a stand (file, clipboard) with the flag set: if a locked part of the Vorgabe is missing or altered, the editor refuses the stand with a message. Locking is guidance for the learner, not a grading criterion; grading never reads `fest`.
- Erstellmodus: a check box "Vorgabe sperren" next to the `anzeige` switches.

### 7.6 Seams for the later split view (nothing built now)

- Both `starte` functions are components (7.0) and fill a given container with `fuellen`; each has its own `Ansicht` (zoom), `Auswahl`, `Verlauf`.
- The logic editor gets no change now. Later it needs one method "show these signal values, read-only" and the plan editor one option "host this container next to me"; both are additions, not rewrites, because of 7.0.
- One clock: `SimSteuerung` of the plan editor is the only timer owner (section 4); inner state comes out of `PlanSim.anzeige`.
- Labels such as "I3 – S1 Start" come from the terminal/net tables of the translated plan (2.5).

---

## 8. Dart side

### 8.1 Structure

`lib\features\stromlaufplan\domain\` (pure): `stromlaufplanaufgabe.dart` (`Stromlaufplanaufgabe`, `Betriebsmittel`, `PlanAnforderung`, `Beschriftung`, `PlanGegenprobe`), `stromlaufplan.dart` (`Stromlaufplan` = the Schaltung; keeps unknown fields), `plan_bericht.dart`, `plan_pruefkern.dart`, `plan_bewertung.dart` (`pruefeAufgabe`, `teilloesungen`, `berichtText`), `plan_aenderung.dart`, `plan_abnahme.dart`, `plan_netzliste.dart`, `plan_aufbauvergleich.dart`, `plan_frage_daten.dart`.

`…\data\`: `plan_quellen.dart`, `js_plan_pruefkern.dart`, `plan_klebstoff.dart` (JS glue `ElektroPlanKern`), `plan_editor.dart` (counterpart of `LogikEditor`, page `stromlaufplan/editor/erstellen.html`), `plan_stack_bloecke.dart`, `plan_stack_frage.dart`, `plan_stack_ablage.dart` (marker `ELEKTRO_STROMLAUFPLANAUFGABE`), `plan_element_datei.dart` (block id `elektro-stromlaufplanaufgabe`), `plan_druck_fassung.dart`.

`…\mcp\stromlaufplan_werkzeuge.dart`: `StromlaufplanWerkzeuge implements Lebenszyklus`.

### 8.2 `StromlaufplanPruefkern` (interface in domain, `JsStromlaufplanPruefkern` in data)

`bewerte(aufgabe, schaltungen, {abgabe})`, `schaltungsfehler(aufgabe, schaltung)`, `aufgabeFehler(aufgabe)`, `steigende(aufgabe, ausdruck)` (for the Anlauf rule on `leuchte`/`motor*`), `formverstoesse(schaltung)`, `fingerabdruck(schaltung)`, `auswertung(…)`, `kuerzeAuswertung(…)`, `kennzeichen(…)`, `vergleiche(aufgabe, a, b)`, `teilloesungen(aufgabe)`, `netzliste(schaltung)`, `strukturSchluessel(schaltung)`, `freigeben()`. Loads `ausdruck.js`, `auswertung.js`, `erkundung.js`, `plan-bibliothek.js`, `plan-sim.js`, `plan-pruef.js`; calls go through the same JSON round trip as `JsPruefkern._rufe`.

### 8.3 Tools, one-to-one

`elektro_stromlaufplan_editor`, `…_editor_lesen`, `…_editor_aendern`, `…_pruefen`, `…_bewerten`, `…_frage`, `…_element`, `…_lesen` – same parameters, same Arbeitsordner handling, same Standnummer protocol, same "ohne aufgabe nimmt es den fertigen Stand aus dem Editor". `lib\werkzeuge.dart` returns both tool lists and a combined lifecycle (`MehrereLebenszyklen` in `lib\core\mcp\lebenszyklus.dart`, calls both).

Editor service: each feature owns its own `EditorDienst` instance. Reason: no change to the logic tools or the core service; a shared instance would need every session tagged with its page so that `LogikEditor.lies()` does not read a plan stand. Consequence: one editor per feature may be open at once. Rejected: one shared service (touches logic code for no user benefit).

`pruefen` mirrors `Bewertung.pruefeAufgabe`: ids unique, `stabil` reserved, `setzt_voraus` known, `anzeige` switches decided, Vorgabe and Musterlösung present and valid, empty plan 0 points, unchanged Vorgabe 0 points, Musterlösung full points and free of form violations, Gegenproben with `punkte` exact, Anlauf rule per `leuchte`/`motor*` unless `anlaufschutz: false`, the form-row checks of 5.2, and as a fact (not a block) "keine Anforderung der Kategorie Sicherheit".

### 8.4 STACK question, element, Papierfassung

- Question: first line of the question variables `/* ELEKTRO_STROMLAUFPLANAUFGABE json */`, then the text of `logo-abnahme.mac`, then `lk_schluessel`, `lk_kennung`, `lk_hoechst`, `lk_muster` (the fingerprint of the Musterlösung). Same variable names as the logic question on purpose: the generic reader and the PRT text are shared. Inputs `ans1` (algebraic, fingerprint list), `ans2` (string, Schaltung JSON), `ans3` (string, `punkte;z;text`). Maxima accepts only `ans1` and `ans3`; the test cases therefore carry `"{}"` in `ans2`. Test cases: Musterlösung, "leere Abgabe", every Gegenprobe (with the teacher's `punkte` where set, otherwise the kern's result), and "Auswertung gehört nicht zur Schaltung" (the empty plan with the evaluation of the Musterlösung, 0 points).
- What reaches learners (`editorAufgabe`, positive list): title, text, `betriebsmittel`, `beschriftung`, `vorgabe_gesperrt`, `anzeige`, Vorgabe, requirement rows with expressions/rules and points (texts only with feedback), Musterlösung only with its switch, Gegenproben never.
- Element: JSON block `<script type="application/json" id="elektro-stromlaufplanaufgabe">` with the COMPLETE task (ADR 0004, as the logic element; learners can read it, accepted for exercises; the round trip is lossless), frame rules as today (`allow-downloads` with export, `allowfullscreen` with `vollbild`).
- Papierfassung: `<stamm>-bauteile.svg`, `<stamm>-vorlage.svg`, same HTML skeleton and print-only classes; in the element and, as in the logic question, in the question text between the task text and the editor block (which sits in `ab-nicht-drucken`), the SVG files as `<file>`.
- Change classification (`ordnePlanAenderungEin`): `NurForm` (title, texts, `anzeige`, positions that leave `strukturSchluessel` equal, label offsets, free text), `SchaltungGeaendert` (Vorgabe/Musterlösung structure, requirement rows, Gegenproben, `beschriftung`, `vorgabe_gesperrt`), `BetriebsmittelGeaendert` (list changed; with the requirement rows that mention a changed entry). `strukturSchluessel` comes from the kern: net list, Kennzeichen, Anschlüsse, times, Strompfad order.

### 8.5 Public library `lib\stromlaufplan.dart`

Exports: `JsStromlaufplanPruefkern`, `aufgabeAusFragenvariablen`, `frageDatenAusFragenvariablen`, `rechneAbnahmeNach` (ans1 fingerprint, ans2 plan, ans3 evaluation → `AbnahmeUnlesbar` | `AbnahmeGerechnet{antwortPasst, bestaetigt, auswertung, bericht}`), `netzliste`, `vergleicheAufbau` ("im Zweifel verschieden": equal only if both plans have the same symbols by typ, Kennzeichen and labels and the same partition of their terminals into nets, with terminals identified by Kennzeichen, typ, key; any ambiguity from two identical symbols means verschieden), and the domain types. Only strings in for the answer, as ADR 0012 demands (the kern is passed in; `rechneAbnahmeNach(kern, frage, ans1:, ans2:, ans3:)` takes a `FrageDaten`). `AbnahmeGerechnet` carries two separate flags: `antwortPasst` (`ans1` is the fingerprint of the plan in `ans2`; Maxima does not check this) and `bestaetigt` (the question accepts `ans3`: form, maximum and Kennzeichen fit `ans1`), plus `auswertung`, `bericht` and `neueAuswertung`. `frageDatenAusFragenvariablen` and `aufgabeAusFragenvariablen` throw `FormatFehler` if the text is not a question of this plugin or the task, `lk_kennung`, `lk_schluessel` or `lk_hoechst` is missing or unreadable, and return null for a logic question. `rechneAbnahmeNach` throws `FormatFehler` if the kern cannot read the task of the `frage` and `PlanPruefkernFehler` if the kern fails; unreadable answer strings are `AbnahmeUnlesbar`, not exceptions. The function names equal those of `lib\logik.dart`; a program using both imports them with prefixes. Each reader returns null for the other feature's marker, which is how a caller tells the two apart.

### 8.6 What moves to `lib\core\` (each as a move with a re-export left in the logic file, so no import in logic code or tests changes)

| New home | From | Content |
|---|---|---|
| `lib\core\json\json_lesen.dart` | `logik\domain\json_lesen.dart` | `JsonObjekt`, `jsonDecodeOderFehler`, `FormatFehler`; the logic file keeps `typedef LogikFormatFehler = FormatFehler` (public API unchanged) |
| `lib\core\moodle\element_regeln.dart` | `logik\data\element_regeln.dart` | `ohneMoocpKopf`, `elementFehler` |
| `lib\core\moodle\element_rahmen.dart` | `logik\data\element_datei.dart` | `rahmenFuer`, the JSON-block writer/reader with the block id as parameter |
| `lib\core\stack\stack_text.dart` | `logik\data\stack_bloecke.dart` | `ohneKommentareUndEinzug`, `fuerStack`, `pruefeCode`, `dateinamenStammZu`, `dateinameZu` |
| `lib\core\stack\stack_xml.dart` | `logik\data\stack_frage.dart`, `stack_ablage.dart` | `StackFrage`, `StackTestfall`, `alsXml`, the comment store with the marker as parameter, `stackVersionAusVorlage`, `Vorgaenger`, XML text helpers |
| `lib\core\stack\stack_vorlagen.dart` | `logik\data\stack_vorlagen.dart` | `editorStart`/`musterStart` with the editor and evaluator names as parameters; output for the logic task must stay byte-identical |
| `lib\core\stack\auswertung_text.dart` | `logik\domain\abnahme.dart` | parsing `punkte;z;text`, stripping quotes |
| `lib\core\web\web_ordner.dart`, `lib\core\web\gemeinsame_quellen.dart` | `logik\data\web_ordner.dart`, new | `findeWebOrdner`; the one list of shared kern and editor files in load order |

Stays in the logic feature: everything with LOGO knowledge. Stays per feature although similar: `Bericht`, `Abnahme`, `Verhaltensvergleich`, `Anzeige` (small; sharing them would couple two public libraries).

---

## 9. Work packages

Marks: **[P]** can run in parallel with its neighbours, **[L]** touches the logic feature, **[R]** risky. "Logic suite" = all of `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart` green, analyzer and formatter clean. Every ticket ends with that suite unless it says more.

### Milestone 1 – data model and simulation core

| # | Goal | Files | Acceptance | Tests to write |
|---|---|---|---|---|
| 01 [P] | ADR drafts 0013–0020, GLOSSARY entries (Stromlaufplanaufgabe, Betriebsmittel, Hauptsymbol, Vorgabe, Formregel, Strompfad, Prüfform, Fingerabdruck) | `docs\adr\`, `GLOSSARY.md` | terms used below are defined once | – |
| 02 | Library table and format reader | `plan-bibliothek.js`, `plan-sim.js` (`lies`), `test\support\plan_kern_zugriff.dart` | every typ of 2.1 present; terminal positions for all four rotations; all validity errors of 1.1 | `test\stromlaufplan\bibliothek_test.dart`, `format_test.dart`, `einbettung_test.dart` (7.3) |
| 03 [P after 02] | Example fixtures | `test\stromlaufplan\beispiele\{selbsthaltung,wendeschuetz,stern-dreieck}\aufgabe.json` + `loesungen\*.json` (right, wrong, empty, flattering, without interlock) | plans load without error | used by later tickets |
| 04 | Net building | `plan-sim.js` (`netze`) | every case of the rule in 1.1, `von`/`nach`, rails | `netze_test.dart` (end on terminal, end on wire, crossing, overlap, terminal on terminal, terminal on rail) |
| 05 | Translation and Betriebsmittel | `plan-sim.js` (`uebersetze`) | grouping, Hauptsymbol, conflicts, art matching with the task, foreign and missing Betriebsmittel | `betriebsmittel_test.dart` |
| 06 | Evaluation of one position | `plan-sim.js` (`auswerten`) | 3.3 items 1, 4, 5, 6, 7 | `verbraucher_test.dart`, `motor_test.dart` (all six phase orders; Stern, Dreieck, wrong bridges) |
| 07 | Short circuit and tripping | `plan-sim.js` | 3.3 items 2, 3; parallel fuses both trip; dead branch does not; unprotected short | `kurzschluss_test.dart` |
| 08 [R] | Settle, step, events, time, Überlappungsprobe, oscillation | `plan-sim.js` | 3.4 and 4 exactly; determinism: result independent of the order of `bauteile` and `leitungen` in the input | `schritt_test.dart`, `zeit_test.dart`, `reihenfolge_test.dart` (shuffled input, same result) |
| 09 [P after 08] | Inner-behaviour seam | `plan-sim.js` (`registriereInneres`) | a test double (toggle relay) is driven by the pass and its state appears in `anzeige` | `inneres_test.dart` |

### Milestone 2 – shared editor parts and plan editor (first joint review)

| # | Goal | Files | Acceptance | Tests |
|---|---|---|---|---|
| 10 [L][R] | E0: plumbing, `grund.js`, browser checklist | `web\gemeinsam\editor\grund.js`, `stack_quellen.dart`, `erstellen.html`, `szene.html`, checklist in `.scratch\stromlaufplan\` | embedded code of a logic question still passes `pruefeCode`; checklist run once as baseline | logic suite |
| 11 [L] | E1 `dom.js` | as table 7.1 | print files byte-identical | `druck_fassung_test` unchanged |
| 12 [L] | E2 `verlauf.js`, `seiten.js` | | `LogoEditor._modell` API unchanged | `editor_stand_test`, `editor_nummern_test`, `werkzeuge_test` unchanged |
| 13 [L] | E3 `debug.js`, E4 `ablage.js` pure part | | | `editor_debug_test`, `editor_stand_test` unchanged |
| 14 [L][R] | E5 `menue.js`, `dialog.js` | | checklist | – |
| 15 [L][R] | E6 `ansicht.js`, `auswahl.js`, `leiste.js`, `ablage.js` UI part, `teile.css` | | checklist; CSS of a generated element visually unchanged | – |
| 16 [L][R] | E7 instance cleanliness (7.0), E8 `erstellseite.js` | | dev page with two logic editors: independent zoom, undo, menus, shortcuts; `beende()` leaves no listener | `werkzeuge_test`, `editor_dienst_test` unchanged |
| 17 [P with 11–16, needs 11] | Symbols and print | `symbole.js`, `plan.css` | every typ draws in browser and in `DruckKnoten`; delay coils and contacts as in spec 6 | `test\stromlaufplan\druck_test.dart` (SVG well-formed, one group per typ) |
| 18 [P with 12–16, needs 12] | `PlanModell` | `modell.js` | editing, undo, format round trip, `strukturSchluessel` | `modell_test.dart` |
| 19 [P with 18] | Wires | `leitungen.js` | 7.2 wire rules: candidates, end on wire, cut on drop, re-lay on move, dots | `leitungen_test.dart` |
| 20 | Editor shell | `web\stromlaufplan\editor\editor.js`, `stromlaufplan-szene.html` | place, move, rotate, delete, wire, select, zoom, undo in the dev scene | – (checklist for the plan editor) |
| 21 | Labels, three levels, Strompfade | `editor.js`, `modell.js` | 7.2 label rules; automatic numbering equals the clusters of 5.2 | `strompfad_test.dart` (clusters, automatic numbers) |
| 22 | Simulation mode | `editor.js` (`SimSteuerung`) | 7.2 simulation; time driven by injected clock | `sim_steuerung_test.dart` |
| 23 | Review 1 | – | developer walks through the dev scene | – |

### Milestone 3 – grading core and tools (second joint review)

| # | Goal | Files | Acceptance | Tests |
|---|---|---|---|---|
| 24 [L][R] | Shared `ausdruck.js` | `ausdruck.js`, `logo-sim.js`, loaders incl. `test\support\kern_zugriff.dart` (load list only) | logic results identical | the list in section 6; with Maxima if present, otherwise say so |
| 25 [P] | `erkundung.js` | | search and product search on a toy machine; resumable | `test\gemeinsam\erkundung_test.dart` |
| 26 | Behaviour grading | `plan-pruef.js` | 5.1; report rows; counterexample lines; measurement of search time for the fixtures and a 10-source plan, limit confirmed or corrected | `verhalten_test.dart`, `bedingung_test.dart` |
| 27 [P with 26] | Form rules | `plan-pruef.js` | 5.2 for every rule, messages, points | `formregeln_test.dart` (one case per violation kind, plus a clean plan) |
| 28 [L][R] | Shared `auswertung.js`, plan `auswerter`, fingerprint | `auswertung.js`, `logo-pruef.js`, `plan-pruef.js` | logic hash identical; fingerprint stable against field order and label offsets | section 6 list; `fingerabdruck_test.dart` |
| 29 | Dart domain + `JsStromlaufplanPruefkern` | 8.1, 8.2; core move `json_lesen` [L] | JSON round trip without loss of unknown fields | `stromlaufplanaufgabe_test.dart`, `plan_pruefkern_test.dart` |
| 30 | Task check and Teillösungen | `plan_bewertung.dart` | 8.3 `pruefen` list | `plan_bewertung_test.dart` |
| 31 | Editor tools | `plan_editor.dart`, `stromlaufplan_werkzeuge.dart`, `web\stromlaufplan\editor\erstellen.html`, `lib\werkzeuge.dart`, `lebenszyklus.dart` | open, read, change with Standnummer; both features end cleanly with the profile | `test\stromlaufplan\werkzeuge_test.dart`, `test\werkzeuge_test.dart` extended |
| 32 | `pruefen`, `bewerten` | tools | text reports as for the logic task | `werkzeuge_test.dart` |
| 33 | Editor: Lösung prüfen, Rückmeldung, Ausprobieren, form violations on the Musterlösung page | `editor.js` | feedback list selects symbols; Ausprobieren not part of the task | `rueckmeldung_test.dart` (view model) |
| 34 | Review 2 | – | developer builds a task end to end in the Erstellmodus | – |

### Milestone 4 – question, element, paper, skill, locking

| # | Goal | Marks |
|---|---|---|
| 35 | Core moves of 8.6 for STACK and element code, logic output byte-identical (`stack_frage_test`, `element_datei_test`, `frage_abnahme_test`) | [L][R] |
| 36 | STACK question (`plan_stack_*`, tool `frage`); tests `plan_stack_frage_test.dart`, `plan_frage_abnahme_test.dart` (tag `maxima`: `lk_abnahme` accepts the fingerprint list) | |
| 37 | Element (tool `element`); `plan_element_datei_test.dart` incl. `elementFehler` | [P with 36] |
| 38 | Papierfassung; `plan_druck_fassung_test.dart` (never contains the Musterlösung) | [P with 36] |
| 39 | Tool `lesen`, change classification, `vergleiche`; `plan_aenderung_test.dart` | |
| 40 | "Vorgabe sperren" in the plan editor | |
| 41 | "Vorgabe sperren" in the logic editor and logic task format (`vorgabe_gesperrt`), docs of the logic skill | [L] – the only intended behaviour change of the logic editor; new tests `test\logik\vorgabe_sperren_test.dart`, existing ones unchanged |
| 42 | Skill `elektro-stromlaufplanaufgabe` (`SKILL.md`, `references\format.md`, `anforderungen.md`, `einsatzort.md`), `plugin.json`, `test\skills_test.dart` | [P] |
| 43 | README, `docs\requirements.md`, `docs\design.md`, ADRs final, GLOSSARY, CHANGELOG, `.claude\rules\project.md` (grading-core rule now names both kern folders) | [P] |
| 44 | Probe in the Testkurs with invented data: sizes of `ans2` and of the question text measured; then the final review "nach Aktenlage" | [R] |

### Milestone 5 – library

| 45 | `lib\stromlaufplan.dart`, `rechneAbnahmeNach`, `netzliste`, `vergleicheAufbau`; `test\stromlaufplan\bibliothek_test.dart` (only strings in; works without the plugin running) | |

### Milestone 6 – LOGO! in the plan

| 46 | Evaluation note only: split view inside a fixed frame, what the logic editor needs (read-only signal display, embedding option), what the seam of 2.5 lacks. No code. | |

---

## 10. Risks and open questions (with recommended defaults)

1. **Überlappungsprobe** (3.4) is a domain rule beyond the spec's wording. Default: keep it; without it missing Schützverriegelung can go unnoticed. Needs the developer's yes.
2. **Editor extraction steps E5–E7 have no automated proof.** Default: written checklist after each step; if a step turns out entangled with closure state (the unread parts of `starte`), stop and split the ticket rather than push through.
3. **Size in STACK**: `ans2` of 8–15 kB through a string input, and the editor code embedded in question text and general feedback. Default: measure in ticket 44; if too large, drop default-valued fields from the stored plan and leave the simulation core out of the Musterlösung view.
4. **Order of terminal labels** (A1 top, lower number top) is not checked. Default: not checked (both practices exist). Decide if the Musterlösung should be held to one.
5. **Leading "-"** of a Kennzeichen (`-Q1`, the full norm form) is not mentioned in spec 9. Default: accept and ignore it in the form rule and when matching the task's names.
6. **Consumer between two phases** (400 V coil) counts as not energised, per spec 18 ("nach N"). Default: keep, with the diagnosis text.
7. **Lamp terminals** (X1/X2) are not in spec 10. Default: fields exist, nothing is checked.
8. **Timer order** (section 4): both expiry orders are explored. Default: accept for v1, document in the skill ("Anforderungen dürfen nicht davon abhängen, welches von zwei gleichzeitig gestarteten Zeitrelais zuerst abläuft").
9. **Strompfad clusters** use terminal extents; a component rotated by 90° can bridge two branches and merge them. Default: accept; the message names the components of the merged branch.
10. **Limit of 10 input sources** is an estimate. Default: confirm by the measurement in ticket 26.
11. **`test/support/kern_zugriff.dart`** needs its load list extended (section 6). Default: do it; fallback described there.
12. **Same function names in both public libraries.** Default: keep them equal, prefix imports.
13. **Short-circuit rule** over-approximates for a loop hanging on one net. Default: accept, record in the ADR.
14. **No product decision was found that cannot be built as written.** Two that needed interpretation: Kennzeichen "automatisch" still needs the learner to say which Betriebsmittel a contact belongs to (handled as "gehört zu", 7.2), and "Aus-Taster als Öffner" is not observable by behaviour alone (handled by `oeffner(X)`, 5.1).

---

## 11. ADRs to write

- **0013 Formregeln mit eigenen Punkten** – form rules are rows of `anforderungen` with `art: "form"`, generic, one point off per violation, credited only with fulfilled `setzt_voraus`; deliberate addition to ADR 0009 for this feature. Rejected: separate points object; all-or-nothing; comparison with the Musterlösung.
- **0014 Leitungen sind Geometrie** – a wire is a stored polyline; "a point connects to a line it lies on"; no junction objects; `von`/`nach` only as input. Rejected: logical wires with computed routes; junction nodes.
- **0015 Elektrische Simulation ohne Ströme** – Potentialknoten, consumer rule phase–N, short-circuit rule and which device trips, synchronous settling with Überlappungsprobe. Rejected: current calculation; sequential update; exploring all switching orders.
- **0016 Zeit als Ereignis** – expiry is an event in grading, real seconds only in the simulation with one clock; generic machine interface. Rejected: timed search with clocks.
- **0017 Ein Kennzeichen, ein Betriebsmittel; Art aus der Aufgabe** – grouping by Kennzeichen, Hauptsymbol, conflicts are invalid, a Betriebsmittel counts only with matching art. Rejected: OR of two coils; grading by the task's art regardless of the symbol.
- **0018 Gemeinsame Kern- und Editorteile** – `web/gemeinsam/`, moved verbatim with re-exports, logic results bit-identical, proven by the named tests; routing and models stay per editor. Rejected: plan depends on the logic files; duplication.
- **0019 ans1 ist ein Fingerabdruck; keine zweite Abnahme in Maxima** – fingerprint of the Prüfform, `logo-abnahme.mac` reused unchanged. Rejected: integer encoding of the plan; second Maxima core.
- **0020 Editoren sind Komponenten; Bauteile mit Innenleben** – several instances per page, no globals, per-instance view/selection/undo, focus decides keyboard; the four-function inner-behaviour interface and the single clock. Rejected: building the split view now; inner components with own timers.

### Critical Files for Implementation
- web\logik\editor\editor.js
- web\logik\kern\logo-pruef.js
- web\logik\kern\logo-sim.js
- lib\features\logik\data\stack_quellen.dart
- .scratch\stromlaufplan\spec.md