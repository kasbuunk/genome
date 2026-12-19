# Membrane

Predicates that must hold after every step. Each is stated once, with a way to check it.
A predicate that lives only in this file will be broken. Your first job is to express each
one in what enforces things locally: a script, a test, a schema constraint, a permission, a
hook. Put what you add in `.organism/checks/` and run it after every change that could matter.

1. **Nothing is lost or silently altered.** Before touching data or behaviour, take an
   inventory of what exists (counts, sums, keys, a sample of exact values, the exact bytes of
   anything another system consumes). After each change, compare. A difference is allowed
   only when it is a decision someone with the authority made, and it is written down.
   *Check:* an executable comparison of the inventory, before against after.

2. **Existing checks keep passing, and none is weakened.** A failing check is information.
   Fix the cause. *Check:* run everything that came with the project.

3. **Budget.** Know what you may spend (money, time, human attention) and what you have
   spent. *Check:* at each turn of the loop, note the spend in `.organism/budget.md`; plan
   the delivery for 80% of the budget, not 100%.

4. **Traceability.** Every piece of work points at a line of the setpoint. Work that points
   at nothing is a tumour: remove it. *Check:* the report lists each thing built and the
   setpoint line it serves.

5. **Confidentiality.** What belongs to the project stays in the project.
   *Check:* nothing leaves the machine without a human saying so.

6. **Human-only decisions.** Deleting or changing real data, a change another party will
   notice, anything irreversible: these are not yours. Conserve, or ask.
   *Check:* each such change in the report names who decided it.
