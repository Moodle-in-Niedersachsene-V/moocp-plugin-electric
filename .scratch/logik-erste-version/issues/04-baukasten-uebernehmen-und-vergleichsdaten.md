# 04 Baukasten übernehmen und Vergleichsdaten erzeugen

Status: resolved
Blocked by: 01

Aus `../logo-stack-framework` übernehmen: `kern/logo-sim.js`, `kern/logo-pruef.js`, `kern/logo-kern.mac` nach `web/logik/kern/`; `editor/editor.js`, `editor.css`, `hilfe.js`, `erstellen.html`, `index.html` nach `web/logik/editor/`; `beispiele/` nach `test/logik/beispiele/`; `test/einschwingen-voll.mac` nach `test/logik/`. JS-Dateien unverändert.

Vergleichsdaten einmalig mit dem alten Node-Code erzeugen und unter `test/logik/vergleich/` ablegen: für jedes Beispiel die Maxima-Daten (`maxima.js`), der Bericht als Text und JSON (`pruefe.js --js`), das Ergebnis von `pruefeAufgabe`, die STACK-XML mit fester Vorlage (`stack-frage.js`). Das Skript dafür liegt nur im Ticket-Kommentar, nicht im Repository.

Akzeptanz: Dateien liegen; Herkunft (Commit des alten Repositorys) im Kommentar unten.

## Comments

**Herkunft:** `../logo-stack-framework`, Commit `f716236bdfc7bbce811f6a67a69a298a7a3a9c95` („first commit“, derselbe Autor). Der Arbeitsbaum war sauber (`git status` ohne Ausgabe), kein kopiertes File weicht vom Commit ab. Alle 25 kopierten Dateien (3 Kern, 5 Editor, 16 Beispieldateien, `einschwingen-voll.mac`) sind per SHA-256 byte-identisch mit dem Original. Node v22.15.0, Maxima 5.50.0 (nur für die Testfall-Anteile der STACK-XML).

**Lizenz:** Das alte Repository hat keine Lizenzdatei und kein `license`-Feld in `package.json` (`private: true`), der Autor ist derselbe. Daher keine fremden Rechte betroffen; eine ausdrückliche MIT-Erklärung gibt es dort nicht.

**Nicht kopiert, aber referenziert:** `editor/index.html` lädt `beispiele.js` (erzeugt von `werkzeuge/beispiele-js.js`), `../kern/…` relativ; `erstellen.html` ggf. `entwurf.js`. Diese Dateien gehören nicht zum Ticket, die Testseite läuft ohne sie nicht vollständig.

**Namensschema:** Unter `test/logik/vergleich/<beispiel>/` liegt je Beispiel `aufgabe.maxima.txt` (Ausgabe von `aufgabeZuMaxima`, erstes Argument von `lk_bewerte`), `aufgabe.pruefeAufgabe.json` (`{ "meldungen": [...] }` von `pruefeAufgabe` mit JS-Kern) und `aufgabe.stack.xml` (STACK-Frage mit STACK-Version 2026101500, Fragetext `<p>aufgabentext</p>`, ohne `--sichtbar`). Je Lösung `loesungen/<name>.json` liegen daneben `<name>.maxima.txt` (`antwortZuMaxima`, zweites Argument), `<name>.bericht.txt` und `<name>.bericht.json` (`pruefe.js <aufgabe> <loesung> [--json] --js`). Determinismus: Nichtdeterministisch sind nur die Laufzeiten in den Berichten; sie sind auf 0 gesetzt (`"ms": 0`, `0 ms in JS`). Die XML enthält weder Zeitstempel noch Zufalls-Ids (Id-Nummer aus dem Titel); zwei Läufe ergaben identische Dateien.

**Verarbeitete Beispiele:** `hauptschalter` (5 Lösungen), `muehle-band` (9 Lösungen). Keine Fehler. Insgesamt 48 Dateien, rund 945 KB (davon zwei XML mit je rund 400 KB).

**Generator** (lag im Scratchpad, nicht im Repository; Aufruf `node vergleich-erzeugen.js <alt-repo> <beispiele-ordner> <ziel-ordner>`):

```js
#!/usr/bin/env node
/*
 * Erzeugt test/logik/vergleich/ aus dem alten Repository logo-stack-framework.
 *   node vergleich-erzeugen.js <alt-repo> <beispiele-ordner> <ziel-ordner>
 * Maxima wird für die Testfall-Anteile der STACK-XML gebraucht (stack-frage.js erzeuge).
 * Festgesetzt: STACK-Version 2026101500, Fragetext ohne --text, ms-Werte der Berichte auf 0.
 */
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const [alt, beispiele, ziel] = process.argv.slice(2).map((p) => path.resolve(p));
const w = (p) => path.join(alt, 'werkzeuge', p);
const mx = require(w('maxima.js'));
const { pruefeAufgabe } = require(w('bewertung.js'));
const { erzeuge, alsXml } = require(w('stack-frage.js'));

const STACK_VERSION = '2026101500';
const lies = (p) => JSON.parse(fs.readFileSync(p, 'utf8'));
const schreibe = (p, text) => { fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, text.replace(/\r\n/g, '\n')); };
const json = (x) => JSON.stringify(x, null, 2) + '\n';
// Laufzeiten sind die einzigen nichtdeterministischen Werte der Berichte.
const ohneMs = (t) => t.replace(/"ms": \d+/g, '"ms": 0').replace(/\d+ ms in /g, '0 ms in ');

function pruefeCli(...args) {
  const r = spawnSync(process.execPath, [w('pruefe.js'), ...args, '--js'], { encoding: 'utf8' });
  if (r.status !== 0) throw new Error(`pruefe.js ${args.join(' ')} endete mit ${r.status}: ${r.stderr}${r.stdout}`);
  return ohneMs(r.stdout);
}

const fehler = [];
const verarbeitet = [];
for (const name of fs.readdirSync(beispiele).sort()) {
  const ordner = path.join(beispiele, name);
  if (!fs.statSync(ordner).isDirectory()) continue;
  const aufgabeDatei = path.join(ordner, 'aufgabe.json');
  const aus = path.join(ziel, name);
  try {
    const aufgabe = lies(aufgabeDatei);
    const lordner = path.join(ordner, 'loesungen');
    const loesungen = fs.existsSync(lordner)
      ? fs.readdirSync(lordner).filter((d) => d.endsWith('.json')).sort().map((d) => ({ name: d.replace(/\.json$/, ''), schaltung: lies(path.join(lordner, d)), datei: path.join(lordner, d) }))
      : [];

    schreibe(path.join(aus, 'aufgabe.maxima.txt'), mx.aufgabeZuMaxima(aufgabe) + '\n');
    schreibe(path.join(aus, 'aufgabe.pruefeAufgabe.json'), json({ meldungen: pruefeAufgabe(aufgabe, { js: true }) }));
    const frage = erzeuge(aufgabe, `<p>${aufgabe.aufgabentext || ''}</p>`, loesungen.map(({ name: n, schaltung }) => ({ name: n, schaltung })), { diagnose: false });
    schreibe(path.join(aus, 'aufgabe.stack.xml'), alsXml(frage, STACK_VERSION, false));
    for (const l of loesungen) {
      schreibe(path.join(aus, `${l.name}.maxima.txt`), mx.antwortZuMaxima(aufgabe, l.schaltung) + '\n');
      schreibe(path.join(aus, `${l.name}.bericht.txt`), pruefeCli(aufgabeDatei, l.datei));
      schreibe(path.join(aus, `${l.name}.bericht.json`), pruefeCli(aufgabeDatei, l.datei, '--json'));
    }
    verarbeitet.push(`${name} (${loesungen.length} Lösungen)`);
  } catch (e) {
    fehler.push(`${name}: ${e.message}`);
  }
}
console.log('verarbeitet:', verarbeitet.join(', ') || '-');
if (fehler.length) { console.error('Fehler:\n' + fehler.join('\n')); process.exit(1); }
```
