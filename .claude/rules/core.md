---
template: rules/core
template-version: 1588c7d76ac6
---

# Project Rules

Copied from the project-rules template. Project-specific rules go into `project.md` next to this file; where the project deviates from a rule in a template module, change or delete it there, never leave both. Do not read the template unless the user asks to sync the project rules.

## Working style

- Ask when something is unclear or contradictory instead of guessing. When proceeding on an assumption, state it.
- Do what was asked. Propose unrequested features, refactorings or dependencies; don't implement them without agreement.
- Git only when the user asks for it; read-only commands (status, diff, log) are fine. Commit messages say what changed and why — git history is where the project's history lives.

## Where information lives

Each piece of information has exactly one home; other places link to it instead of repeating it.

| File | Content |
|---|---|
| README.md | Everything for humans: pitch, quickstart, user manual, developer guide |
| docs/requirements.md | What the software must do |
| docs/design.md | Current architecture and interaction design |
| docs/adr/ | Design decisions, including rejected options, each with its reasons |
| GLOSSARY.md | Domain language |
| docs/agents/ | How agent skills use the issue tracker, triage labels and domain docs |
| GitHub issues | Open items: specs and tickets; finished ones stay as closed issues |
| CHANGELOG.md | One headline per notable change, grouped by version; no details |
| Code comments | Implementation details: why the code is the way it is, non-obvious constraints |
| CLAUDE.md | Only what an agent needs beyond the above |

- Describe the current state, not how it came about. Keep a past fact only if it prevents a real mistake, and record it as a decision (e.g. a rejected approach that would otherwise be proposed again).
- A change is done when README, docs, GLOSSARY, CHANGELOG and comments match the new state, including screenshots.
- Keep CLAUDE.md short; it is loaded in every session.

## README structure

1. Project name and pitch: what it does and for whom. Subsections: description, license (link to LICENSE.md), screenshots (GUI) or usage example (non-GUI), quickstart.
2. User manual: what users need beyond the quickstart, scope agreed with the developer. The software should explain itself; describe what isn't obvious, with screenshots only where they help.
3. Developer guide: prerequisites, build, run, test, project structure, links to docs/.

## Conventions

- German with real umlauts for texts, docs, comments, messages and CHANGELOG.md. Identifiers are German without umlauts (`pruefeDatei`), Moodle identifiers stay English. No forced Germanisation (Version, Release, Installer, Skill). Commit messages are English. Files in `.claude/` and `docs/agents/` stay English.
- Markdown: never hard-wrap prose; one paragraph per line. Line breaks only where Markdown syntax requires them.
- Images in docs/images/. LICENSE.md holds the license the developer chose.

## Architecture

- Domain logic is independent of delivery (GUI, CLI, HTTP API) and infrastructure (database, files, network). Dependencies point inward; outer layers implement interfaces the domain defines.
- Structure by feature, layers inside each feature. The concrete structure is recorded in docs/design.md and followed.
- No duplicated logic: look for existing code before writing new helpers.
- Simplest design that meets the requirements: no speculative abstractions, options or extension points.

## Code

- Small units with one responsibility; names that make "what" comments unnecessary.
- Comments explain why, never what. No commented-out code. No change notes ("now uses X", "fixed …").
- Handle errors explicitly or let them propagate; never swallow them. Validate external input at the boundary.
- No secrets in code or repository.
- Don't reformat or refactor unrelated code in the same change.

## Tests and verification

- Domain logic has tests. Tests check behavior, not implementation details, with deterministic data (fixed ids, dates, seeds).
- Never weaken or delete a test to make it pass; fix the code or ask.
- Before reporting work as done: formatter applied, analyzer clean, tests pass. State plainly what could not be verified.

## Agents

- The main session works with the developer: clarifying, planning, design decisions, review. Planning stays here because subagents can't ask the developer.
- Implementation beyond small edits, as a clearly defined work package (goal, affected files, acceptance criteria) → `implementer`; it runs on a cheaper model.
- Fully specified mechanical changes where nothing is left to decide (every change named with place and target) → `simple-implementer` on Haiku; its description lists the areas it must not touch.
- Complex but self-contained investigation (root cause, options, impact) → `analyst`.
- Small changes directly; every delegation starts cold.
- Review delegated results against the plan before reporting them as done.
