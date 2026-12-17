# ITNS2026 staging test submissions, 2026-11-19

These are distribution-form (`Tcf3Ks9ZRpB`) submissions made with the staging
test account `staging-field`. They were fetched read-only from the DataRun
staging database on 2026-11-19 by
[fetch_staging_test_submissions.sh](../../scripts/fetch_staging_test_submissions.sh).
Every rehearsal re-clones staging from production, so these files are the only
copy of this test round.

| File | Content |
| --- | --- |
| [`data_submission.json`](data_submission.json) | The 13 submissions, all columns, including `form_data` |
| [`data_template_version.json`](data_template_version.json) | The form version they used (v30) |
| [`tall_canonical.csv`](tall_canonical.csv), [`events.csv`](events.csv) | The same submissions as staging's analytics transform stored them |
| [`submission_keys.csv`](submission_keys.csv) | Header only; the transform wrote no keys for these |
| [`reference_entry.csv`](reference_entry.csv) | The 6 household entries they reference, without names |

What the round covers:

- **Locality `17062211709`:** 10 submissions, one for each status: IN_PROGRESS, DONE with FULL, DONE with PARTIAL (90%), RESCHEDULED, MERGED, REASSIGNED, and CANCELLED with each reason (displaced twice, does not exist, other).
  - All 10 reached the server in one sync at 05:42:28.
  - `start_entry_time` and `finished_entry_time` hold the phone's entry times.
- **Locality `17062211903`:** 3 earlier submissions (2026-11-18 23:22). They hold only a household reference and card number, with no status or workday.
- **Households:** all 6 were added as new entries by `staging-field`; none was picked from the imported list.

Timestamps are exactly as the server stored them. Free-text fields hold whatever was typed during the test.
