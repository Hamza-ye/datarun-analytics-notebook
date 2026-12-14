# itn021: readiness run on the review copy, and the facts syncs dropped (2026-12-14)

The whole chain was run on past campaigns' data, as it will run on the campaign: refresh, checks, dashboard, workbooks
and briefing. It works. Windows Excel's own refresh is the one link not tested.

## Result

| Step | Result |
| --- | --- |
| Review copy | Rebuilt with `itn.py review-data`. The old copy predated the lineage steps, so check 47 stopped on it, and its "fourth day" was three weeks old. Now 96,474 households, phase 1 day 1 = 11 December |
| Refresh and checks | Refresh 48 s before the rebuild. All nine checks pass, no integrity row failing |
| Live surface | All 24 relations present; refresh succeeded at 19:50 UTC |
| Dashboards 209 and 210 | 19 charts and 73 metrics each, all running. 210 had been published on 5 December by the owner, to show management that the work is under way; unpublished on the owner's word on 14 December |
| Officer workbook (S1027) | 6 sheets: 74 villages, 6 teams, 24 team-days, 600 candidates, 21 pairs. Right to left, a note on every header, highlights in place, no error cells |
| Overview workbook | 43 districts, 153 supervisor rows |
| Workbooks' queries on live | All 9 relations read as `itn_reader`; a write was refused |
| Briefing | 6 slides, PowerPoint and PDF. Numbers agree with the dashboard's datasets |
| Not tested | Excel's refresh on Windows (driver, certificate prompt, saved login) |

Presentation findings went to [DESIGN_NOTES.md](../dashboards/DESIGN_NOTES.md).

## Facts that syncs dropped

A source table recreated by the sync takes every view built on it.

- **25 November:** `events` was recreated. ITN was rebuilt the same night. The same sync took the LSM facts (their
  refresh has failed since that day) and most likely the dengue fact, which has no scheduled refresh to date it by.
  What [itn011](itn011_itn_work_build_2026-11-24.md) then counted as surviving were one leftover relation in each schema.
- **14 December, about 16:15 UTC:** `data_submission` and `held_submission` were recreated, with new user-id columns.
  ITN's self-repair rebuilt everything at 16:20. The same sync brought `submission_revision`, the journal
  ([itn023](itn023_submission_journal_feasibility_2026-12-14.md)).

**What was broken for readers.** Every Superset dataset was tried with a zero-row query: 80 work, and 42 fail besides the
5 of the review copy, which was being rebuilt at that moment.

- **Published dashboards, from these drops:** dengue (202), LSM campaign performance (197), the LSM report (199), and one
  chart source of 74.
- **Older:** LSM drafts and copies (194, 195) on retired relations; dashboards on the retired `analytics` and `lsm`
  views (22, 51, 58, 71, 188, 193). These broke for other reasons and are not repaired here.

**Repair path:** [repair_surfaces.sh](../../../upstream/operations/repair_surfaces.sh). Each activity lists its
relations with the file that builds each, and only the missing ones are rebuilt.

- **First run, 14 December,** on the owner's go: the shared reference layer was whole; the dengue fact and seven LSM
  relations were rebuilt in 1 min 53 s, and all five of their checks passed.
- **Rows:** dengue 1,166; LSM field work 18,540, supervision 735, interventions 7,905, village days 54,798.
- **Readers:** the datasets of dashboards 202, 197, 199 and 74 answer again (96 datasets work, 31 older ones fail).
- **How much it matters:** little today. In the 90 days to 14 December, dashboards 197, 199 and 202 were opened on one
  or two days each, and 74 on none (Superset's log). So the repair is run by hand, not scheduled.
