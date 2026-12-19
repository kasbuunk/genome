# AGENTS.md

This repository is the **lab** for a software genome: a small kit that is planted in a software
project with a goal and a budget, after which agents grow the project toward that goal. The one
number that matters is how often the human has to step in.

## Start of every session

1. Read `SEED.md` (the setpoint and the rules; it outranks this file where they differ).
2. Read `log/notebook.md` (what was found, decided and why), `log/interventions.rktd`
   (every human correction, classified) and `log/experiments.rktd` (registry and results).
3. Carry on from the last notebook entry. Do not stop to present a plan.

## Chemistry

- **Language: Racket.** Lab code, gym, graders and structured data are Racket (`.rkt`, `.rktd`
  s-expressions). Guile is the intended second Scheme chemistry. No Python. Elixir only where
  Lisp is impractical, with the argument logged.
- Toolchain is installed globally by the owner (nix). If a tool is missing, say which one in
  one line and continue with other work. Do not build an in-repo toolchain.
- Harness sensed so far: Claude Code CLI, headless cells via `claude -p`, OS isolation via
  `sandbox-exec`, in-language isolation via `racket/sandbox`. See the notebook for what each
  was verified to enforce.

## Layout

- `SEED.md`: the seed prompt (client names redacted; the original is in git-ignored `local/`).
- `genome/`: the kit itself. Inert files. Small enough to read in one sitting.
- `gym/`: environments (source, landing zone, setpoint, dials, visible checks) and, under
  `gym/hidden/`, graders and hidden requirements. Every hidden file carries a canary string.
- `lab/`: the runner that plants a genome in a workspace, runs cells, and grades.
- `log/`: notebook (prose), interventions, experiment registry and results (s-expressions).
- `runs/`, `local/`: git-ignored. Organism workspaces and anything that must not leave this machine.

## Edges

- Free: anything inside this repository or a sandbox; local commits.
- Push to `origin` of this repository: standing approval from the owner (2026-12-19).
  Anything else that leaves the machine still needs asking, naming the exact action.
- Never weaken a check to make something pass.
- An organism under test runs in a workspace outside this repository, under a sandbox profile
  that denies reads of this repository and of agent transcripts. It never sees `gym/hidden/`.
- An organism under test never edits `genome/`. It proposes; the lab tests.
- Gym data is synthetic. Host-project code, data and identifying names never enter this repo.
- This repository is public. Nothing personal or client-identifying goes into tracked files.

## Conventions

- Before an experiment: write the expectation and what would count against it in
  `log/experiments.rktd`. After: runs, spread, model, harness, tokens, time.
- Every reply from the owner is an intervention: log and classify it.
- Reports are read on a phone: result first, numbers first, short.
