# ITN mass campaigns

Analytics for DataRun ITN (bednet) distribution campaigns. The 2026 campaign is
activity `xuWrotiHywD` (`ITNS2026`).

The `itn_work` surface is built from [scripts/](scripts/) by [scripts/itn.py](scripts/itn.py), whose docstring
lists its commands. It reads the tracked inputs in [inputs/](inputs/README.md); the refresh schedule and self-repair
are in [operations/](operations/README.md). Its outputs are the dashboard draft and review copy
([dashboards/](dashboards/README.md)), the live Excel workbooks ([workbooks/](workbooks/README.md)), the daily deck,
and the report links to the deck and workbooks without household names
([operations/](operations/README.md#report-links-w6)); files holding names are written outside the repository.

Besides `itn_work`, the database holds test and review copies built by the same SQL: `itn_rehearsal_src` and
`itn_rehearsal` for the rehearsal tests, `itn_review_src` and `itn_review` for past campaigns replayed on the 2026
route (to review the dashboard and deck), and `itn_dec2024_src` and `itn_dec2024` for Dec 2024 replayed on its own
configuration (to validate the analytics).

- [Operational analytics contract](ITN_OPERATIONAL_ANALYTICS_CONTRACT.md) (accepted
  2026-11-24): grains, the input interface, calendar, status rules, metric
  catalogue, checks, vague points and the physical surface.
- [Analytics roadmap](ITN_ANALYTICS_ROADMAP.md): the sequence, dependencies,
  deliverables and acceptance criteria for ITN 2026 analytics, dashboards, live
  Excel reports and presentations.
- [Readiness run, 2026-12-14](provenance/itn021_readiness_run_2026-12-14.md): the whole chain run on past campaigns'
  data, and the facts that syncs dropped, for every activity.
- [Team and supervisor assessment, 2026-12-14](provenance/itn022_team_supervisor_assessment_2026-12-14.md): what each
  supervisor form means, and which measures tell teams apart.
- [Submission journal, 2026-12-14](provenance/itn023_submission_journal_feasibility_2026-12-14.md): what analytics can
  use from DataRun's history of edits, and where the source could be switched.
- [Ways to deliver reports, 2026-12-18](provenance/itn026_delivery_options_2026-12-18.md): what the servers offer
  and the options beside live Excel, with a recommendation.
- [Plans against execution, 2026-12-18](provenance/itn025_plan_against_execution_2026-12-18.md): how accurate past
  plans were by village, route and day, what a route's running total shows early, and the 2026 plan against the past.
- [Household metrics from the questions, 2026-12-15](provenance/itn024_household_metrics_questions_2026-12-15.md): what
  matters about households, what past campaigns say, and the measures proposed.
- [Locality lineage, 2026-11-26](provenance/itn016_locality_lineage_2026-11-26.md): each past campaign's plan,
  execution and review per locality, how the 2026 lists trace to them, and the localities the 2026 route left out.
- [Past stock records, 2026-11-25](provenance/itn015_past_stock_records_2026-11-25.md): which past campaigns hold
  stock and supervision records, how they link, and what the stock analytics measure on Dec 2024 phase 3.
- [Household matching, 2026-11-25](provenance/itn014_household_matching_2026-11-25.md): what each household check
  catches, the name normalisation, and the duplicate-pair score's calibration.
- [Dec 2024 replayed against the operation room's outcomes, 2026-11-25](provenance/itn013_dec2024_replay_validation_2026-11-25.md):
  the analytics set against a finished campaign's own summary.
- [Past campaigns replayed on the 2026 route, 2026-11-25](provenance/itn012_past_campaign_replay_2026-11-25.md):
  the review data, flags against past reviewers' decisions, the nets and family-split rule changes, and the team
  forecast before uploads.
- [itn_work build, 2026-11-24](provenance/itn011_itn_work_build_2026-11-24.md):
  what each build step created and what its checks measured.
- [Synced configuration, 2026-11-24](provenance/itn009_itns2026_synced_configuration_2026-11-24.md):
  ITNS2026 teams, supervisors, assignments, plan fields, forms and household
  names as synced, measured by
  [scripts/00_profile_itns2026_topology.sql](scripts/00_profile_itns2026_topology.sql).
- [Configuration, time basis and past pace, 2026-11-24](provenance/itn010_configuration_time_basis_and_past_pace_2026-11-24.md):
  the configuration against the final route, with the items left for the owner;
  UTC storage and held uploads; and each district's past pace.
- [Operational context](ITN_OPERATIONAL_CONTEXT.md): how ITN campaigns are
  planned and run in the field, and how DataRun represents them.
- [Planning documents vs DataRun, 2026-11-19](provenance/itn002_planning_documents_vs_datarun_2026-11-19.md):
  the 2026 comparison and the current open questions.
- [Orientation checkpoint, 2026-11-18](provenance/itn001_orientation_checkpoint_2026-11-18.md):
  earlier evidence, candidate questions and measures.
- [Household history schema](HOUSEHOLD_HISTORY_SCHEMA.md): the draft common shape
  of the per-campaign household histories (households and locality visits).
- [Household history method and Dec 2024 lineage, 2026-11-21](provenance/itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md):
  the staged method for building one household history per campaign, the
  owner's decisions on review flags, parked notes, the Dec 2024 and Mar 2024
  lineage and conformed histories, the Dec 2023 lineage and conformed history, and the 2021–22 lineage and conformed history.
- [Dec 2024 validation, 2026-11-21](provenance/itn005_dec2024_validation_2026-11-21.md):
  the Dec 2024 household history against reviewer sums, paper totals, supply and plan.
- [Mar 2024 validation, 2026-11-21](provenance/itn006_mar2024_validation_2026-11-21.md):
  the Mar 2024 household history against report totals, warehouse movements and plan.
- [Dec 2023 validation, 2026-11-21](provenance/itn007_dec2023_validation_2026-11-21.md):
  the Dec 2023 household history against report totals, warehouse reports and plan.
- [2021–22 validation, 2026-11-21](provenance/itn008_dec2021_validation_2026-11-21.md):
  the 2021–22 household history against report totals, warehouse reports and plan.
- [Legacy sources, 2026-11-20](provenance/itn003_legacy_sources_2026-11-20.md):
  the 2018–2024 ITN sources and the 2026 planning workbooks: what each holds,
  how they relate, and where the cleaned TSV extracts live
  ([scripts/legacy/](scripts/legacy/)).
- [Staging test submissions, 2026-11-19](fixtures/staging_2026-11-19/README.md):
  a test round of the distribution form, fetched with
  [scripts/fetch_staging_test_submissions.sh](scripts/fetch_staging_test_submissions.sh).

Earlier ITN planned-scope evidence:
[supply task 19](../supply/provenance/task19_itn_phase3_campaign_planned_scope_2026-07-03.md).
