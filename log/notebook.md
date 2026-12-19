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
