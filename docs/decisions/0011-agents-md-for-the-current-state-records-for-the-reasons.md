# 0011. AGENTS.md for the current state, records for the reasons

- Status: accepted
- Date: 2026-11-18

## Context

The driver went from an idea to a menu bar app in three days, and most of
its behaviour came from trying something, finding it wrong and changing it.
Those reasons were only in the conversation they came from. Markraw already
keeps its reasons in decision records and its unfinished work in plans.

## Decision

- `AGENTS.md` describes how the code is now and the rules to follow, and
  links to a decision record for the reasons.
- `docs/decisions/` holds numbered records (Context, Decision,
  Alternatives, Consequences). A record is never edited once accepted; a
  change of mind is a new record that supersedes it. `make decision
  TITLE="…"` creates the next one and adds it to the index.
- `docs/plans/` holds designed but unfinished work. A plan is deleted when
  it is done; its decisions move into records.
- `scripts/check-docs.sh`, run by `make test` and so by the pre-push hook,
  checks the records' numbering, headings, status and date lines, the
  index, and every plan's Status line and README row.

## Alternatives

- **Everything in `AGENTS.md`**: every agent session pays for the history.
- **Reasons in commit messages only**: hard to find, and there were no
  commits yet when the first decisions were made.

## Consequences

- Records 0001–0010 were written after the fact, on 2026-11-18, and dated
  by the day each decision was made.
- Markraw's wording check (`check-tone.pl`) was not brought over.
