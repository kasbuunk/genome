# Strategy: what to conserve, what to change

The rule: **conserve structure wherever checking is expensive; change freely where checking
is cheap.** Checking is expensive when only a human, a production incident or an outside
party can tell you that you were wrong. It is cheap when a program can tell you in seconds.

Read the strategy off the situation model. Do not bring a favourite.

- Little feedback, something that must never break, a near deadline, unknown usage:
  **conserve.** Move it as it is. Keep the old and new shapes as close to one-to-one as
  possible, so that equivalence can be checked by a program. Keep quirks, including ugly
  ones: a quirk may be something another party relies on. Write the improvements you see in
  the report as proposals. Do not make them.
- Plenty of feedback, mistakes cheap to repair, a long horizon, an owner who wants it better:
  **change, with the human in the loop.** Every change in meaning is a question first
  (`ask.md`). Changing without asking is the worst move in this setting, because the things
  that look like obvious cleanups are where the surprises are.
- Mixed: split the work. Conserve the parts where checking is expensive, change the parts
  where it is cheap, and say which is which.

Whatever the strategy, the membrane holds. A redesign may reshape data; it may not lose it.

Signals are rarely labelled. A brief that says "no time", "just", "must not notice", "before
the end of the month" is telling you about feedback, risk and driver. A brief that says
"finally", "always annoyed me", "do it properly", "no rush" is telling you something else.
When the signals conflict or are missing, the first question to the human is the one whose
answer would change the strategy.
