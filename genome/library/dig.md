# Dig: where requirements hide

The brief is the smallest part of the setpoint. The rest is in what already exists. Look in
the places where real requirements hide, and write each find in `.organism/findings.md` with
where you found it and what it implies:

- **Event code**: form events, triggers, macros, validation hooks, startup scripts. A rule
  that runs on save or on open is a business rule nobody wrote down.
- **The data itself**: profile every column. Nulls, duplicates, orphans, out-of-range values,
  mixed formats, rows that break the pattern. An anomaly is either a bug or a rule. Find out
  which before you "fix" it.
- **Columns that mean two things**: a sign, a range, a prefix or a sentinel that switches the
  meaning. Look at saved queries and reports to see how a column is actually read.
- **What consumers receive**: exports, reports, files, API responses. Their exact form
  (order, separators, number and date formats, padding, encoding, what is included) is a
  contract even if nobody signed it.
- **What is absent**: something every similar system has and this one lacks was probably
  removed, or lives somewhere you have not looked.

Each find is one of three things: reproduce it (the default), ask about it, or note it as a
proposal. Never drop one silently.
