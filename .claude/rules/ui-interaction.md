---
template: rules/ui-interaction
template-version: 1588c7d76ac6
---

# Interaction Design

Design task flows before screens; record flows in docs/design.md and key decisions in docs/adr/.

## Structure

- Design around tasks, not features: organize around what users want to accomplish, not around the software's internal modules.
- Frequent tasks first: the most common task takes the fewest steps; rare and expert functions may live deeper.
- One primary action per screen: obvious, with secondary actions visually subordinate.
- Predictable navigation: users always know where they are, how they got there and how to get back.
- Progressive disclosure: show what the current step needs; reveal advanced options on demand.

## Interaction

- Sensible defaults: prefill what is known or can be inferred; don't ask what the system can find out; remember recent choices.
- Recognition over recall: show options, recent items and context instead of making users remember them.
- Act on the object: prefer direct manipulation over separate forms and dialogs.
- Don't interrupt: inline messages instead of modal dialogs; modals only for decisions that must be made now.
- Forgiveness over confirmation: make actions undoable instead of asking "Are you sure?"; confirm only irreversible actions, naming the consequence ("Delete 3 photos?").
- Prevent errors before reporting them: constrain input, validate inline, explain why an action is unavailable.
- Helpful errors: what happened and how to fix it, in the user's words, next to the cause.
- Immediate feedback: every action gets a visible response; longer operations show progress, can be cancelled and don't block unrelated work.
- Design every state: first use (with a way to start), loading, error, offline, lots of data.
- Never lose work: keep input and position across navigation, interruption and restart.
- Consistency: same thing, same name, same place, same behavior; platform conventions before inventions.
- Speak the user's language: no internal terms, IDs or technical states.

## Accessibility

- This project deviates: the circuit editor is not designed for visually impaired users or screen readers (docs/adr/0007-nicht-fuer-sehbehinderte.md). Keep logical focus order and keyboard operation; no extra assistive-technology work (e.g. aria-live) for new parts.

## Before calling a UI done

- Walk through each primary task as a first-time user: count the steps, look for dead ends and unclear next steps.
