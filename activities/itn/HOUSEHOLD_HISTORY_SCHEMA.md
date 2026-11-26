# ITN household history schema (draft)

This is the common shape every campaign's household history is conformed to
(stage 5 in [itn004](provenance/itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)).
It is a draft: it was built from Dec 2024 and is extended as each campaign is
conformed. The data contains names, so it lives on the external drive under
`itns-campaign-legacy-dbs/history/<campaign>/`, not in this repository.

## Rules

- **One system of record per campaign or phase.** For Dec 2024 that is the three post-review files.
- **Every system-of-record row is kept.** Rows the review removed are kept with `removed_by_review = yes`.
- **Raw values sit next to conformed values** wherever a value was renamed, recoded or filled from another source.
- **Each row keeps its lineage** (`_src_file`, `_src_object`, `_src_row`) and its links to the raw record.
- **Household identifiers are campaign-local.** `household_row_id` and `card_number` identify a row within its campaign and never link campaigns ([ITN_OPERATIONAL_CONTEXT](ITN_OPERATIONAL_CONTEXT.md)).

## `households.tsv`

One row per household row of the system of record.

| Column | Meaning |
| --- | --- |
| `campaign`, `phase` | Campaign code (`2024-12`) and phase |
| `source_system`, `record_stage` | `datarun_v1` or `kobo`; `reviewed` or `raw` |
| `visit_key` | The locality visit (submission) the household belongs to; joins `visits.tsv` |
| `submission_uid`, `household_row_id` | Submission uid and household row id as in the system of record |
| `raw_item_id`, `raw_link_rule`, `raw_src_row` | Matching raw record and how it was matched: `id`, `submission+card`, `submission+name+counts`, `access only`, `unlinked` |
| `access_src_row` | Matching row in the Access snapshot, if any |
| `org_unit_code`, `org_unit_code_source` | 11–14 digit locality code. Taken from the review row where it has one (the most reliable link, per the owner), else from the assignment's org unit. Where the review re-coded a household to its subdistrict, the code is the subdistrict code followed by zeros and is not a DataRun org unit ([itn005](provenance/itn005_dec2024_validation_2026-11-21.md)). |
| `org_unit_matches_assignment` | Whether the row's locality is the assignment's (`no` = a household moved during review) |
| `assignment_uid`, `assignment_team_code` | DataRun assignment and its team code |
| `team_uid`, `team_code_raw` | Team on the row as submitted |
| `warehouse_id`, `warehouse_name` | Field warehouse as given on the review row; the unit of the paper totals |
| `workday`, `workday_source` | Planned day 1–6, from `review` or, when the review row is empty, the `raw` submission |
| `card_number` | Coupon (card) number of the campaign |
| `household_name`, `household_reference` | Head-of-household name; list entry uid when picked from the list |
| `input_method`, `input_method_raw` | `fromList` or `addNew`, and the value as stored |
| `population`, `male`, `female`, `pregnant`, `children_male`, `children_female`, `displaced`, `nets` | Counts as recorded |
| `removed_by_review`, `removal_marks` | `yes` when any review removal mark is set; the marks (`deleted`, `reviewer_subset_delete`, `suggested_removal`, `reviewer_delete_flag`) |
| `duplicate_flag`, `duplicate_group`, `duplicate_group_size` | Output of the review's Power BI duplicate matching. Information only, never a removal. |
| `review_category` | Recovered (`Lost_and_found`), re-sent, or late upload |
| `need_check`, `lost_and_found`, `new_added`, `source_batch` | Other review columns, as stored |
| `entered_at`, `entry_finished_at`, `created_at`, `modified_at` | ISO date-times. Excel serial numbers are converted. `created_at` and `modified_at` record the data's re-creation in Mongo (for example 2025-02-21), not the field entry. |
| `_src_file`, `_src_object`, `_src_row` | Lineage to the system-of-record row |

## `visits.tsv`

One row per locality visit (submission), including visits without households.

| Column | Meaning |
| --- | --- |
| `campaign`, `phase`, `source_system`, `record_stage`, `visit_key`, `submission_uid` | As above |
| `assignment_uid`, `assignment_team_code`, `org_unit_code`, `org_unit_codes`, `org_unit_code_source` | Assignment and locality. `org_unit_codes` > 1 means the visit's households carry several localities. |
| `workday` | Planned day |
| `visit_status`, `visit_status_raw`, `status_top_raw` | Conformed status: IN_PROGRESS, DONE, RESCHEDULED, MERGED, REASSIGNED or CANCELLED. Also the raw form status, and the submission's top-level `status` (which is not the visit status). |
| `completion_status`, `completion_percentage` | FULL or PARTIAL, and the percentage as recorded |
| `notargeting_reason`, `notargeting_other`, `merged_with`, `other_team_num`, `other_team_name`, `rescheduled_to_raw`, `settlement` | Details as recorded |
| `household_rows`, `household_rows_kept`, `nets_kept`, `population_kept` | Totals over the visit's households, excluding rows the review removed |
| `entered_at`, `modified_at` | First entry and last modification |
| `in_raw_export` | Whether the visit is in the raw export |
| `_src_file`, `_src_object`, `_src_row` | Lineage to the first system-of-record row of the visit |

## Status mapping

| Raw form status | Conformed `visit_status` | Phases |
| --- | --- | --- |
| `full` | DONE | Dec 2024 phases 1–2 |
| `inprogress` | IN_PROGRESS | Dec 2024 phases 1–2 |
| `notargeting` | CANCELLED, REASSIGNED or MERGED, from the reason fields, as the review assigned it | Dec 2024 phases 1–2 |
| Progress values | Same value | Dec 2024 phase 3 |

Kobo village reports (Mar 2024) carry a report type, a progress status and a reason. They map as follows:

| Kobo `reporttype` / `progress_status` / `reporttype_details` | Conformed `visit_status`, `completion_status`, reason |
| --- | --- |
| targeting / `full` | DONE, FULL |
| targeting / `partial` (with houses remaining and a reason) | DONE, PARTIAL |
| targeting / `ongoing` | IN_PROGRESS |
| not_targeting / `merged` | MERGED |
| not_targeting / `targetedbyotherteam` | REASSIGNED |
| not_targeting / `deserted`, `displaced`, `nosuchvillage`, `otherreason` | CANCELLED, with DESERTED, DISPLACED, DOESNOTEXIST or OTHER |

Six reports with `reporttype` "0" and a progress status are treated as targeting. This mapping is the default the data supports. The raw values stay in `status_top_raw` and `visit_status_raw`. That form offered an in-progress option, so its labels are kept as they are. [itn006](provenance/itn006_mar2024_validation_2026-11-21.md) records how often each label was followed by a later report.

Kobo village reports (Dec 2023) carry a report type (`targeting` or `not_targeting`), a status, and a reason (`other_report_type`, with free text in `othreason`). That form had no in-progress option. The mapping and the evidence for it are in [itn004](provenance/itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md):

| Kobo status | Conformed `visit_status`, `completion_status`, reason |
| --- | --- |
| `full` | DONE, FULL |
| `partial` | IN_PROGRESS (most were followed by the same team's `full` report) |
| `untargeted` (either report type) | CANCELLED, with DESERTED, DISPLACED or OTHER from `other_report_type` |
| `deserted` | CANCELLED, DESERTED |
| `nosuchname` | CANCELLED, DOESNOTEXIST |
| `stockout` | CANCELLED, OTHER |
| `otherteam` | REASSIGNED |
| `merged` | MERGED |
| none, with report type `not_targeting` | CANCELLED, with the reason from `other_report_type` |

The 2021–22 Kobo village reports use the same form family. Their status is `full` or `partial`, and a not-targeting report carries only a reason. The evidence is in [itn004](provenance/itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md):

| Kobo report type / status or reason | Conformed `visit_status`, `completion_status`, reason |
| --- | --- |
| targeting / `full` | DONE, FULL |
| targeting / `partial` | IN_PROGRESS |
| not_targeting / `displaced` | CANCELLED, DISPLACED |
| not_targeting / `war_zone` | CANCELLED, OTHER (`notargeting_other` = `war_zone`) |
| not_targeting / `by_another_team` | REASSIGNED |

Status meanings changed between campaigns (owner). The conformed value records the label, not a meaning that holds across campaigns.

## Campaign-specific columns

Columns that apply only to some campaigns are blank elsewhere.

- **Kobo campaigns have no DataRun assignments.** So `assignment_uid`, `team_uid` and `org_unit_matches_assignment` are blank, and `assignment_team_code` holds the planned team from the report. `input_method_raw` holds Kobo's `add_house`. A household's `org_unit_code` comes from its own row: `ppcc` in Mar 2024, `ucode` in Dec 2023, and `ucode` (else `ppcc`) in 2021–22.
- **2021–22** has campaign code `2021-12` (folder `dec2021/`) and phases 1 and 2. Its village reports carry no review flag, so `visit_removed_by_review` is blank.
- **Oct 2022 Hajjah and Amran** has campaign code `2022-10` (folder `oct2022/`) and one phase, 1. Its village reports
  carry no review flag; the sheet keeps only kept reports, so the reports the review removed appear as `households only`
  visits. Statuses map as for 2021–22.
- **Dec 2023 has a single phase**, so `phase` is blank. Reports and households imported twice into Access appear once. The kept copy is used, and a row counts as removed only when every copy is excluded.
- **Households (Dec 2024).** `visit_key_source` is `review`, or `raw item parent` when the review row has no submission id and its linked raw item supplies it. It is empty when neither has one.
- **Households (Mar 2024).**
  - `in_2026_planning_copy`: the household is in the 2026 planning workbook built from Mar 2024.
  - `planning_exclude`: that workbook's exclusion flag.
  - `in_2026_target_list`: the household is in the 2026 target list.
- **Visits (Mar 2024).**
  - `houses_remaining` and `not_complete_reason` (partial reports).
  - `reported_houses`, `reported_population` and `reported_nets`: the report's own totals. The house count is the form's count of the households submitted under the report ([itn006](provenance/itn006_mar2024_validation_2026-11-21.md)).
  - `visit_removed_by_review`.
  - `survey_type` (`actualreport` or `testreport`).
  - `plan_target_id`: the review's link to a plan target.
  - `in_monitoring_snapshot`.
  - `access_src_row`.
- **Households (Dec 2023).**
  - `ppcc_raw`: the row's second locality code.
  - `access_src_row` and `access_copies` (2 = imported twice).
  - `in_2026_planning_copy`, `planning_exclude` and `planning_targeted`: membership of the 2026 Hajjah planning workbook built from Dec 2023, with its `exclude` code and `TARGETED` flag.
- **Households (2021–22).**
  - `ppcc_raw` and `kobo_index` (Kobo's repeat index).
  - `house_uuid_rows`: phase 2 rows sharing the household id.
  - Phase 1's review annotations: `review_coverage_status`, `review_targeted`, `review_code_problem` and `review_target_type`.
  - `copy_2024_src_row`, `ppc2024` and `ppc2024target`: the matching row of the later working copy `houses_new_hamza` and its 2024 planning columns.
- **Households (Oct 2022).**
  - `ppcc_raw`, `kobo_index` and `house_uuid_rows`, as for 2021–22.
  - The review's columns: `review_team_code` (the corrected team), `review_coverage_status`, and `review_totals_flag`
    (1 = the report's totals did not equal the village totals).
  - `in_2026_planning_copy` and `planning_exclude`: membership of the Amran and Hajjah 2026 planning workbook, matched
    by household key and position among the key's rows, with its exclusion marks (`exclude`, `excluded = 1`,
    `excludefinal`).
- **Visits (2021–22).**
  - `visit_source`: `village report`, or `households only` for a submission that households reference but no village sheet holds.
  - `report_copies`, `submitted_at`, `houses_remaining`, `not_complete_reason` and `reported_*`.
- **Visits (Dec 2023).**
  - As for Mar 2024: `houses_remaining`, `not_complete_reason`, `reported_*`, `visit_removed_by_review`, `in_monitoring_snapshot`, `access_src_row`.
  - Plus `submitted_at` (server time), `access_copies`, `sent_raw` (Access `sent`), `in_system_db` and `system_db_src_row` (the system database's copy of the report).
