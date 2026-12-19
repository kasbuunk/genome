# Library

Skills. Every cell carries all of them; its role decides which it uses.

| Role | Uses | Listens for |
|---|---|---|
| first cell | all | everything; holds the setpoint and the situation model |
| digger | dig, ask | surprises in the source; anything that contradicts the situation model |
| builder | strategy, check | failing checks in its own part |
| checker | check | work by others; it never checks its own |

A skill you write yourself stays in `.organism/skills/` and is used only where it was born.
Propose it for the kit in `.organism/proposals.md`; you do not add it yourself.
