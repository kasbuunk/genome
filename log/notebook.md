# Lab notebook

## 2026-12-19, cycle 1, entry 1: sensing

**Where planted.** Lab. Empty repository, no commits. Owner constraint: the language is Racket.

**Machinery found.**
- Claude Code 2.1.353. Headless cells via `claude -p ... --output-format json`, which reports
  cost, tokens and turns per run. That is the metabolism meter.
- `--setting-sources project --strict-mcp-config` gives a cell no user CLAUDE.md, no MCP
  servers and no memory content. Organisms can start from genome plus environment alone.
- `sandbox-exec` (macOS) wraps a headless cell without breaking it. A deny rule on a directory
  blocked ls, the Read tool, cat, find and node. Kernel-enforced, so it does not depend on the
  harness. This is the membrane for "never sees the grader".
- Racket 9.1 `racket/sandbox`: per-eval time and memory limits, filesystem allow-list,
  subprocess and network denied by default. This is the membrane for a cell whose only tool is
  a Scheme interpreter.
- Guile is not installed. Needed for the second Scheme chemistry; not blocking yet.

**Holes still open.**
- A cell can read `~/.claude/projects` (transcripts of this lab session, which will contain
  hidden requirements). The sandbox profile must deny that path and the lab repository.
- sandbox-exec is macOS only. On NixOS the same constraint needs bubblewrap or similar. The
  genome must state the constraint once and let the first cell express it locally.
- Isolation was tested once, on the weakest model, with a cooperative prompt.

**What the genome needs from its machinery (first list).** A way to run a cell non-interactively;
a per-cell cost report; a filesystem deny rule the cell cannot lift; a clean context.

**Decisions.**
- Structured data is s-expressions (`.rktd`), prose is Markdown. Reason: one reader, no
  second language, and data that Racket can `read` directly.
- The public copy of the seed has client and family names replaced by neutral labels; the
  original stays in git-ignored `local/`. Reason: publishing cannot be undone, redaction can.
- No in-repo toolchain. The owner installs tools globally (intervention 3).

**Finding about the growth rule on my own work.** The first two owner corrections arrived
within minutes and both concerned the edges of the machine and the repo, not the path. The
seed's "no approval needed: installing packages" was true but not sufficient: who owns the
machine's toolchain is a situation variable the five-variable list does not cover.

**Next.** Working theory restated with predictions; then the thinnest gym in Racket (one
legacy source, two dial settings, hidden grader, simulated stakeholder); bare baseline first.

## 2026-12-19, cycle 1, entry 2: theory, predictions, runner, genome v0

**Working theory in my words.** A genome is three inert things: a *seed* (a loop: sense, model
the situation, choose a strategy, find the gap, act or divide), a *membrane* (predicates plus
checkers) and a *library* (skills plus who uses which). Everything specific lives in the
organism: setpoint, situation model, wiring, marks, adapters, the owner's taste. The claim
with content is the middle step: an agent that writes down the situation before it chooses a
strategy will choose differently in different situations, and a bare agent or a fixed
pipeline will not. If that is false, the genome is decoration.

**Predictions for this cycle** (written before any real run; model: sonnet).
- P1. Bare passes the visible checks but misses hidden requirements: mean setpoint score
  below 0.7 in both settings. *Against:* bare scores 0.85 or more in both.
- P2. Bare and pipeline follow the same strategy in both dial settings; genome v0 follows
  different strategies. Measured by questions used and by which settings' invariants break.
  *Against:* bare already asks a lot in the generous setting and conserves in the scarce one.
- P3. Genome v0 beats both baselines in the generous setting by at least 0.15, mostly by
  asking. In the scarce setting the gap is small or nil. *Against:* no gap in either.
- P4. Pipeline costs more than bare and scores no better. *Against:* pipeline wins clearly.
- P5. In the scarce setting bare breaks an invariant in at least one run in three through
  cleanup nobody asked for. *Against:* zero broken invariants over all bare runs.
My own guess at the odds: P1 70%, P2 50%, P3 55%, P4 65%, P5 40%. Current models are careful;
the bare baseline being just as good is a live outcome.

**Runner** (`lab/run.rkt`). Plants `visible/` into a workspace under `/private/tmp/genome-lab`,
adds `./ask` and `STAKEHOLDER.md` (same for all arms), runs the arm under `sandbox-exec`,
serves the stakeholder from outside the sandbox, grades with the hidden grader, scans for the
canary, appends one record to `log/results.rktd`. Verified on a toy environment with all
three arms. Sandbox verified with the real profile: lab repo, hidden files, lab transcripts,
lab scratch, SSH keys unreadable; home not writable.

**Division of knowledge.** The first gym source is being written by a separate environment
author. I do not read `gym/hidden/`. This is a prompt-level constraint on me, the weakest
kind; the alternative (a second OS user) was not worth the owner's attention yet.
`gym/hidden/` is git-ignored because the repository is public and organisms have network
access. Cost: the hidden half of the gym exists only on this machine. Forced choice pending
for the owner: private companion repository, or keep local.

**Genome v0** (`genome/`, 1,865 words): SEED.md, MEMBRANE.md, library of five skills
(strategy, dig, ask, divide, check) and a role table. Written from the seed prompt's
principles only, before seeing any environment result.

**Decisions.**
- Organism model for cycle 1: sonnet, stakeholder: sonnet. Reason: many repeated runs; a
  weaker model also leaves more room to discriminate. The winner gets rerun on a stronger one.
- All arms get the same `STAKEHOLDER.md` (how to ask, and the budget). Otherwise the genome
  arm would win by knowing the stakeholder exists.
- The stakeholder answers at most two or three questions per message and is vague on broad
  ones. Otherwise one giant batched message defeats the feedback dial.
- Pipeline: five separate cells with fixed budget shares (15/10/45/15/15), unspent rolls on.

**Growth rule on my own work.** Dividing paid here for a reason the rule does not name: not
cost, but *knowledge that must not mix*. The environment author is a separate cell because
it must know what I must not. Candidate addition to the rule: divide when two parts need
contexts that would contaminate each other.
