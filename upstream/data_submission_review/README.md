# Data Submission Review

This folder owns the reusable, source-anchored export and future import path for
reviewing existing DataRun submissions.

## Files

- `submission_review.py`: the command to generate a review workbook. This is
  the only user-facing entry point.
- `export_source.sql`: the read-only source extract executed internally by the
  Python command. It does not generate a second workbook or provide an
  alternative export path.
- `.gitignore`: keeps generated workbooks and temporary files out of Git
  because they can contain submitted personal data.

An exported file is named
`<template_code>_<activity_uid>_data_submission_review.xlsx`. By default it is
written to the directory where the command is run. Use `--output` only when a
different file or directory is wanted.

## Workbook Result

The export is intentionally one Excel sheet:

- one root row per active submission;
- one row per source repeat object;
- exact `data_submission` header names;
- source-derived event identity columns;
- normalized common dimensions repeated on every row; and
- one wide column per non-repeat canonical element.

Airbyte sync metadata (`_airbyte_*`) is excluded because it is not part of the
DataRun source submission.

The workbook does not propose corrections. Reviewers edit the canonical value
cells directly. Setting `deleted = true` means:

- on `event_type = root`, soft-delete the submission;
- on `event_type = repeat`, remove that repeat object by its source `_id`.

`event_id` is source-derived: it is the submission UID for a root row and the
raw repeat `_id` for a repeat row. `_index` is carried only as source ordering,
not identity.

Option fields are exported as option codes. Multi-select fields are JSON arrays
of codes in one cell.

## Generate a Workbook

The command requires `uv` and SSH access to `nmcp@postgresql.lab`. It reads the
template configuration, options, normalized context, and submissions from the
remote `public` source schema. It does not read `public.event`,
`public.tall_canonical`, or `pivot`.

From the repository root:

```bash
uv run upstream/data_submission_review/submission_review.py export \
  --template-uid Eelt7ZePvz0 \
  --activity-uid GipTtuKF85W
```

This writes the workbook in the repository root. To place it in this folder,
run the same command from here:

```bash
cd upstream/data_submission_review
uv run ./submission_review.py export \
  --template-uid Eelt7ZePvz0 \
  --activity-uid GipTtuKF85W
```

To choose an explicit destination:

```bash
uv run upstream/data_submission_review/submission_review.py export \
  --template-uid Eelt7ZePvz0 \
  --activity-uid GipTtuKF85W \
  --output /path/to/review.xlsx
```

`--activity-uid` is optional. Omitting it exports active submissions for the
template across all activities.

## Later Import Boundary

There is no import command yet. After the export format is audited, import work
will remain in this folder and the same Python entry point will receive an
`import` command. It will use `uid`, `event_type`, `event_id`,
`parent_event_id`, and `event_ce_id`, re-read the live source before applying
changes, update canonical answers or deletion state, and then rebuild affected
generated projections from the resulting source state.
