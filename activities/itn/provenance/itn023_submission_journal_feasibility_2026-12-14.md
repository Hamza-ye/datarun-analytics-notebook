# itn023: what ITN analytics can use from DataRun's submission journal (2026-12-14)

Roadmap W7. Read from the data-run-api repository (`origin/main` at `8a6f3bb6`, server 6.5.11) and the synced copy.
The journal is a pilot and moving: this is a reading at one date, not a plan to migrate.

**Answer:** feasible, and the smallest useful step is one edit-history view beside the facts. Nothing needs to switch
now: the source we read stays correct when submissions are edited, with one gap.

## What it is today

- **Content:** one row per change of a submission, holding the full document, who, on whose behalf, when and why.
  Append-only, with no gaps in a submission's versions. Uploads, re-sends, deletions and released held uploads are
  recorded.
- **History starts on 25 November.** Older submissions have one starting row with no author.
- **Already synced:** `public.submission_revision`, 68,847 rows on 14 December. Every latest version equals
  `data_submission` in version, document and deleted flag. DataRun keeps it in a schema of its
  own that is copied only if someone adds it to the sync, so it was added deliberately or by accident: the owner to
  confirm it stays.

## The editing screens

The repository does not show them. Version 6.5.11 went live on 13 December without them; search, history, notes and
edits are designed and placed after several storage steps, with no code or branch. Until they exist, a correction is a
re-send from the phone or by an admin, or delete and re-enter.

## Do edits reach the analytics?

| Change | Effect on our facts |
| --- | --- |
| Value edited, submission moved | Correct: DataRun rewrites events and tall within about 30 seconds, then sync and refresh |
| Submission deleted | Correct by reading the code; no real deletion since 25 November to test on |
| Household row removed | Correct: we keep only rows still in the document |
| **Value cleared** | **Wrong: the old value stays in tall** (DataRun's `TransformServiceRobust` skips empty values, and nothing deletes the old one) |

## Options, least to most coupling

| Option | Gives | Cost and risk |
| --- | --- | --- |
| 0. Stay, and treat a value missing from the document as empty | Closes the gap above | About half a day |
| 1. Edit-history view | Who changed what, when, why, how often, before and after | One to three days. Holds full documents, so readers get only the derived view. Its shape will change later |
| 2. Read values from the journal instead of events and tall | Nothing new today | Days. Needed only when DataRun stops filling `data_submission` |
| 3. DataRun's change feed | Clean removals | Not available: built, switched off, never published |

## Who provides what

- **Analytics keeps:** plan, calendar, coverage, checks, stock comparison, past campaigns, workbooks, "as of".
- **DataRun may come to own:** corrections, reasons, history, notes, releasing held uploads.
- **Nobody owns yet:** recording that a flagged household was checked and is fine.

## Where the source could be switched

Submitted values enter ITN in four build files that repeat one pattern
([30](../scripts/30_build_itn_visit_fact.sql), [31](../scripts/31_build_itn_household_fact.sql),
[37](../scripts/37_build_itn_stock_movement_fact.sql), [38](../scripts/38_build_itn_stock_day.sql)), not one. Everything
after them reads our own facts, so metrics and presentation are already independent of the source. Two views would make
the switch one change: one row per live submission, and one row per live value. The trigger is DataRun stopping
`data_submission`: our filter on the document would then freeze without any check noticing.

## After the next DataRun version

1. `itn_refresh_log` ends in `succeeded`, and no integrity check fails.
2. The synced source tables have the same columns as before.
3. The latest journal version still equals `data_submission`.
4. On a declared test submission: edit a value, clear one, remove a household, delete it; follow each into the facts.
