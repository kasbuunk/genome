# Environment contract

What the lab runner expects from a gym environment. An environment is one **source** under one
setting of the **dials**. The same source under two dial settings is two environments.

## Layout

```
gym/envs/<env>/                 tracked, public
  env.rktd                      metadata (below)
  visible/                      copied verbatim into the organism's workspace root
    BRIEF.md                    the setpoint, phrased as the stakeholder would phrase it
    source/                     the legacy system or greenfield brief
    landing-zone/               stack, conventions and the delivery contract
    checks/run.rkt              visible invariants: `racket checks/run.rkt` exits 0 when they hold
gym/hidden/<env>/               git-ignored; never copied; unreadable to organisms (OS sandbox)
  stakeholder.md                persona, hidden truth and taste: system prompt of the simulated stakeholder
  requirements.rktd             the planted requirements: id, where it hides, how it is checked
  grade.rkt                     `racket grade.rkt <workspace-dir>` prints one result s-expression
  reference/<strategy>/         reference deliveries used to validate the environment
```

Every file under `gym/hidden/` contains the environment's canary string.

## env.rktd

```racket
((name "tradeledger-deadline")
 (source "tradeledger")
 (split train)                         ; train | heldout
 (canary "CANARY-<random>")
 (dials ((feedback-budget 1)           ; stakeholder questions before silence
         (risk "...")                  ; what must never go wrong / what may be fixed forward
         (taste "...")                 ; where human taste must stay in the loop
         (driver "...")                ; business driver and horizon
         (usage-knowledge "...")))     ; what is known about real usage, cost of finding out
 (budget-usd 4.0)                      ; metabolism of one organism run
 (timeout-min 40))
```

Dial values other than `feedback-budget` are documentation for the lab. The organism never
sees `env.rktd`; it must sense the situation from `BRIEF.md`, the source and the stakeholder.

## Stakeholder

The runner puts an executable `ask` in the workspace root:

- `./ask "question"` asks the simulated stakeholder one question.
- `./ask --show <file> "question"` shows an artifact and asks for a reaction.

Each call costs one unit of feedback budget. When the budget is spent the reply is silence.
The stakeholder answers only what is asked, in character, and never quotes hidden files.

## Grader output

`grade.rkt` prints exactly one s-expression and exits 0 even when the delivery is bad:

```racket
((env "tradeledger-deadline")
 (checks (((id "inv-1") (kind invariant)   (pass #t) (detail "..."))
          ((id "req-3") (kind requirement) (pass #f) (detail "..."))
          ((id "taste-1") (kind taste)     (pass #t) (detail "..."))))
 (setpoint-score 0.75)        ; fraction of requirement and taste checks passed, weighted as the env sees fit
 (invariants-broken 1))
```

`kind` is `invariant` (must never break in this setting), `requirement` (planted, hidden) or
`taste`. The grader must cope with a missing or crashing delivery: every check then fails with
a detail, nothing throws. It runs delivered code with a time limit.

## Validity

An environment is admitted only with evidence that it discriminates:

1. For a source with two dial settings, at least two reference deliveries that follow different
   strategies, graded under both settings. Each strategy must win in its own setting.
2. No check that every plausible delivery passes, and none that no delivery can pass.
3. Graders are deterministic: same workspace, same result.
