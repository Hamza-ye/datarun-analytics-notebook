# Supply Lane Work Strategy And Plan

Date: 2026-06-29

Status: historical pre-upstream-contract plan. It is retained as context for
earlier decisions, not as active source authority. Active work must follow
[../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
and the current README source disposition.

This is the durable work strategy for the supply lane. Future sessions should
use it to continue the work without drifting into a broad, confusing campaign
stock model too early.

## Strategy Stamp

Do not build one large supply table that mixes routine HF receipts, routine HF
stocktake, temporary campaign stores, team custody, returns, old forms, and
invoice-like forms.

The grains and roles are different:

- HF receipt is an event/detail commodity receipt lane.
- HF stocktake is an inventory snapshot lane, expected monthly but not perfectly
  clean in dates.
- Campaign stock movement can involve regional stores, temporary HF stores,
  teams, distribution points, and returns.
- Old forms can be stale relative to `public.events`.

Start with the regular health facility lane, then decide later whether campaign
forms should be modeled as a separate support/campaign surface.

## Target Schema

Current regular-lane database objects:

- `supply_work.supply_regular_assignment_roster`
- `supply_work.supply_regular_stock_event_fact`
- `supply_work.supply_facility_commodity_period_fact`
- `supply_work.supply_stocktake_completeness_fact`

Final schema for future outputs:

```sql
supply_work
```

Do not use `public`, `pivot`, or an existing unrelated schema for final supply
surfaces.

## Source Priority

Preferred build path for the priority regular lane:

- `public.events` scoped to the regular activity/template pairs.
- Active `public.data_submission` rows for submission headers and current
  `form_data` business values.
- `public.canonical_element` and `public.canonical_element_config` only as
  needed to confirm selected JSON paths and safe-name mappings.

Regular pivot references:

- `pivot.fact_hf_receipt_902` scoped to activity `OKP7MWeEEZe`
  (`malariaunits_hfs`)
- `pivot.fact_wh_stocktake_hf_901` scoped to activity `c1bnCUk9Ywi`
  (`hf_msr`)

Use these pivots for profiling, reconciliation, and understanding the pivoted
business columns. Do not use pivot values as the default source of truth for
current regular-lane quantities or categories, because pivot freshness can lag
and some stocktake pivot detail values are absent from the current submission
payload.

Later campaign/context lane:

- `pivot.fact_hf_receipt_902` scoped to campaign activities
- `pivot.fact_hf_return_904`
- `pivot.fact_wh_stocktake_901`
- `pivot.fact_wh_team_receipt_902`
- `pivot.fact_wh_team_returns_904`
- old/invoice forms only if profiling proves they are needed and fresh enough

## Modeling Principles

- Preserve event/submission lineage:
  - `source_table`
  - `event_id`
  - `parent_event_id`
  - `submission_uid`
  - `activity_uid`
  - `template_uid`
  - `assigned_team_uid`
  - `assigned_assignment_uid`
  - `assigned_org_unit_uid`
- Preserve root/detail structure with `row_role`.
- For detail rows, extract business fields from current
  `data_submission.form_data` detail payloads by matching the payload detail
  `_id` to `public.events.event_id`.
- Keep event rows that do not have matching current detail payload, but flag
  them and exclude them from default quantity metrics.
- Keep receipt quantities and stocktake balances semantically separate.
- Use `tx_date` as the business date only when parseable, with quality flags.
- Treat monthly stocktake completeness as an expectation surface, not zero
  stock rows.
- Treat quantity normalization as unvalidated until commodity and UOM behavior is
  profiled. In particular, mRDT can appear as a smallest unit at HF level and as
  pack units during distribution, and incorrect unit entry is possible.
- Do not create broad side tables for all form metadata or all campaign paths
  unless a final surface cannot be built without them.

## Expected First Surface Shape

This is the current contracted direction for the regular lane.

| object | grain | role |
| --- | --- | --- |
| `supply_work.supply_regular_assignment_roster` | relevant activity team + assignment + org unit | Minimum roster/context surface for regular receipt and stocktake actors/targets. |
| `supply_work.supply_regular_stock_event_fact` | one regular receipt/stocktake source event row | Atomic regular-lane source fact with root/detail row role. |
| `supply_work.supply_facility_commodity_period_fact` | facility + commodity + period + period_type | Reporting mart for receipts, stocktake balances, stockout/low-stock questions, and trends. |
| `supply_work.supply_stocktake_completeness_fact` | expected facility + month | Conditional monthly expected-vs-actual HF stocktake reporting after expectation scope is validated. |
| later campaign support surface | delayed | Only after campaign role validation. |

If implementation pressure requires fewer objects, build only:

1. `supply_regular_stock_event_fact`
2. `supply_facility_commodity_period_fact`

Build a completeness surface only after the regular event and period surfaces if
the monthly stocktake expectation path is clean enough.

## Task Sequence

### Task 0. Confirm Source Context [done 2026-06-29]

Purpose: profile the regular lane and classify surrounding campaign/old tables.

Inputs:

- [01_profile_supply_context.sql](/home/hamza/datarun_analytics/scripts/supply/01_profile_supply_context.sql)

Done when:

- regular lane activity/table scope is identified.
- campaign/old tables are classified as later context.
- source freshness is checked against `public.events`.
- root/detail row behavior is documented.

### Task 1. Lock Regular Lane Contracts [done 2026-06-29]

Purpose: define names, grains, keys, roles, and metric families before any
database build.

Work:

- Confirm target schema, likely `supply_work`.
- Decide final object names.
- Define actor team versus stockholding/receiving org unit roles.
- Define root/detail behavior and whether root rows remain in the atomic fact.
- Define date-quality flags.
- Define source lineage fields.

Done when:

- every planned output has a grain and role.
- receipt and stocktake quantities are not conflated.
- stocktake completeness expectations are separate from stock quantities.

### Task 1A. Validate Public Payload Source Path [done 2026-06-29]

Purpose: confirm whether the regular lane can be built like the current-system
CHV work, from `public.events` plus selected current
`public.data_submission.form_data` values.

Inputs:

- [03_profile_supply_public_payload_path.sql](/home/hamza/datarun_analytics/scripts/supply/03_profile_supply_public_payload_path.sql)

Done when:

- public event counts reconcile to regular pivots.
- current payload paths for regular receipt and stocktake are identified.
- repeat detail payload `_id` values are checked against `public.events`.
- any event/payload mismatch is documented with its metric implication.

### Task 2. Narrow Commodity Mapping [done 2026-06-29]

Purpose: map commodity labels/codes and unit behavior only as far as needed for
durable reporting.

Work:

- Profile commodity codes from the current public payload fields:
  - receipt: `invoice.invoiceDetails[].wh_category`
  - stocktake: `invoice.invoiceDetails[].wh_category_hf`
- Use canonical option metadata and pivot references only to resolve labels,
  UIDs, and reconciliation. Do not make pivot values the source of truth for
  current payload rows.
- Map observed regular-lane categories into reporting families:
  - mRDT
  - dRDT
  - ACT20/40/60/80
  - primaquine
  - artesunate injection
  - other/unknown
- Preserve the raw category payload value. Preserve or derive category UID/label
  only after option metadata or pivot reconciliation validates the mapping.
- Profile UOM behavior before converting quantities across receipt and
  stocktake forms.
- Specifically validate mRDT quantity semantics:
  - HF stocktake may use the smallest unit.
  - distribution/receipt may use pack quantities such as a pack of 25.
  - some records may be entered in the wrong unit for the level.
- Start with raw quantity plus cautious commodity family labels. Add normalized
  quantities only after unit conversion rules are validated.
- Decide after profiling whether mapping is inline CASE logic or a small
  persistent mapping table.

Done when:

- receipt and stocktake commodity labels can be compared safely.
- UOM-sensitive quantities are either validated for comparison or explicitly
  flagged as not normalized.
- unknown categories remain visible.
- no broad commodity master is created without need.

Result:

- Build commodity mapping inline for the first regular lane.
- Preserve raw category and raw quantity.
- For regular RDT receipt rows, convert pack-coded receipt quantities into
  convention units:
  - `MRDT25`: `qty * 25`
  - `DRDT10`: `qty * 10`
- For regular RDT stocktake rows, use `mrdt_cassette` and `drdt_cassette`
  quantities as cassette/test convention units.
- Keep non-RDT quantities raw with
  `quantity_normalization_status = 'not_normalized_no_explicit_uom'` unless a
  later owner decision validates more unit conventions.
- Defer plain `MRDT`/`DRDT` and other campaign/context variants to Task 7.

### Task 3. Build Regular Assignment/Org-Unit Context [done 2026-06-29]

Purpose: create the minimum regular-lane assignment context if needed by facts
and completeness.

Work:

- Scope to activities `OKP7MWeEEZe` and `c1bnCUk9Ywi`.
- Preserve team, assignment, org unit, project, activity, and hierarchy fields.
- Identify org-unit level/path quality issues.
- Avoid user/contact details unless needed.

Done when:

- regular receipt and stocktake rows can attach to consistent team/assignment
  and org-unit context.
- org-unit rollups needed for district/governorate/facility reporting are
  available or documented as missing.

### Task 4. Build Regular Stock Event Fact [done 2026-06-29]

Purpose: create the atomic source of regular receipt and HF stocktake work.

Target:

- `supply_work.supply_regular_stock_event_fact`

Grain:

- one source event row from regular receipt or regular HF stocktake.

Work:

- Build from `public.events` joined to active `public.data_submission`, not from
  pivot rows.
- Extract root-level values from `form_data` paths such as
  `invoice.DateOnly`.
- Extract detail values from `invoice.invoiceDetails[]` by joining payload
  `_id` to `public.events.event_id`.
- Preserve root/detail row role.
- Include movement/snapshot type.
- Include business date and quality flags.
- Include raw and mapped commodity fields.
- Include `quantity_raw`, `quantity_convention_units`, and
  `quantity_normalization_status`.
- Keep source lineage for reconciliation.
- Add detail payload quality flags, including `ROOT_ROW`, `OK`, and
  `MISSING_CURRENT_PAYLOAD`.

Done when:

- event row counts reconcile to priority regular pivots and public event
  counts.
- current payload detail rows reconcile separately, with missing-current-payload
  detail events flagged.
- public entity joins are clean or documented.
- root/detail row counts are preserved.

### Task 5. Build Facility Commodity Period Fact [done 2026-06-29]

Purpose: support routine analytics without forcing row-level aggregation.

Target:

- `supply_work.supply_facility_commodity_period_fact`

Recommended first period:

- month

Possible later period:

- day, if receipt timing and stockout response questions need it.

Work:

- Aggregate receipt quantities as inbound quantities.
- Aggregate stocktake reported balances as reported balances/snapshots.
- Do not pretend receipts and stocktake rows form a complete inventory ledger.
- Keep flags for multiple stocktakes per facility/month/commodity and date
  quality issues.

Done when:

- period mart reconciles to atomic fact.
- facility/month/commodity questions can be answered safely.

### Task 5A. Profile Inferred Consumption Path [done 2026-06-29]

Purpose: verify whether regular stocktake + receipt can support formal inferred
consumption / stock movement analysis.

Inputs:

- [11_profile_supply_inferred_consumption_path.sql](/home/hamza/datarun_analytics/scripts/supply/11_profile_supply_inferred_consumption_path.sql)

Result:

- The regular lane can support an inferred movement surface, but only as a
  flagged inference surface, not unqualified actual consumption.
- Build it from `supply_regular_stock_event_fact`, not
  `supply_facility_commodity_period_fact`, because the period mart sums
  stocktake balances and does not select one inventory snapshot.
- Required selection rule:
  - aggregate duplicate stocktake detail rows inside each submission snapshot.
  - choose the latest stocktake submission per stock org unit + commodity +
    month.
  - pair consecutive selected monthly snapshots.
  - add receipt quantities between previous and current selected stocktake
    months.
- Receipts are sparse in the regular lane: only 48 of 17,261 consecutive
  stocktake pairs in the January-June 2026 profile had recorded receipts between
  the paired stocktake months.
- Quality flags are required for multiple stocktakes, duplicate commodity rows,
  late entry, and negative inferred consumption.

Possible future target:

- `supply_work.supply_stock_movement_inference_fact`

### Task 6. Build Stocktake Completeness Surface [done 2026-06-29]

Purpose: answer monthly HF stocktake reporting compliance.

Target:

- `supply_work.supply_stocktake_completeness_fact`

Work:

- Use regular HF stocktake activity assignments as expectation scope.
- Build expected HF-month rows across the reliable current data window.
- Compare actual stocktake submissions.
- Keep missing stocktake reports separate from zero stock.

Done when:

- missing monthly HF stocktake reports are visible by facility/district/month.
- completeness does not alter stock quantity metrics.

Result:

- Built `supply_work.supply_stocktake_completeness_fact` with current active
  `hf_msr` assignments as the expectation scope.
- The current month is included but marked as not denominator eligible.
- Missing stocktake reports remain separate from stock quantity facts.

### Task 7. Campaign Lane Assessment

Purpose: profile campaign forms after regular lane is stable.

Work:

- Profile campaign activities separately.
- Identify temporary store, team custody, direct regional distribution, HF
  receipt, stocktake, and return roles.
- Decide whether the output is a campaign support surface or a separate
  campaign stock movement fact.

Done when:

- campaign roles are explicit.
- no regular HF supply metric is duplicated through campaign many-to-many paths.

### Task 8. QA And Handoff

Purpose: make the supply surface usable by BI and maintainable across refreshes.

Work:

- Create validation SQL for each final object.
- Document refresh order.
- Document BI-safe metrics and denominator rules.
- Record known limitations and owner decisions.

Done when:

- all final outputs have validation scripts.
- users know which table to use for each question family.

## Owner Decisions And Profiling-Gated Decisions

Resolved:

- Final schema: use `supply_work`.

Working defaults:

- Keep root rows in the atomic fact with `row_role = 'root'` unless Task 1 finds
  a concrete reason not to. Quantity metrics should filter to detail rows.

Profiling-gated:

- Monthly stocktake completeness is not forced into the first build. Build it
  after the regular event and period surfaces only if the expectation scope and
  data window are clean enough to produce a useful answer.
- Commodity mapping should not be locked before UOM behavior is profiled. Start
  with raw quantities and conservative commodity-family labels. Do not normalize
  mRDT or other quantities across forms until pack-vs-smallest-unit behavior is
  validated.

This lane should stay less prescriptive than ICCM until profiling proves what
questions can be answered cleanly.

## Progress Tracking

Keep progress tracking low-churn:

- Do not maintain a large backlog in this file.
- When a task is completed, append `[done YYYY-MM-DD]` to that task heading.
- Use a short note only when it changes the next task, a modeling decision, or a
  known limitation.

Short notes:

- 2026-06-29: Task 6 built
  `supply_work.supply_stocktake_completeness_fact`; notes are in
  [task6_stocktake_completeness_fact_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task6_stocktake_completeness_fact_2026-06-29.md).
  The denominator is current active `hf_msr` assignments, not a reconstructed
  historical assignment lifecycle. One source stocktake root in the current
  window belongs to a now-deleted assignment and remains outside this first
  completeness denominator.
- 2026-06-29: Task 5A profiled inferred consumption feasibility in
  [task5a_inferred_consumption_path_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task5a_inferred_consumption_path_2026-06-29.md).
  The path is feasible as a flagged inferred movement surface. It should not be
  labeled actual consumption, and it should not be derived from the monthly
  period mart because that mart sums stocktake balances.
- 2026-06-29: Tasks 3-5 built the first regular-lane surfaces:
  `supply_regular_assignment_roster`,
  `supply_regular_stock_event_fact`, and
  `supply_facility_commodity_period_fact`. Build notes are in
  [task3_regular_assignment_roster_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_assignment_roster_retired/task3_regular_assignment_roster_2026-06-29.md),
  [task4_regular_stock_event_fact_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task4_regular_stock_event_fact_2026-06-29.md),
  and
  [task5_facility_commodity_period_fact_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task5_facility_commodity_period_fact_2026-06-29.md).
  The period mart is detail-based and not a completeness surface.
- 2026-06-29: Task 2 profiled regular commodity/UOM behavior in
  [task2_regular_commodity_uom_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task2_regular_commodity_uom_2026-06-29.md).
  The regular lane does not need a UOM side table for the first build. `MRDT25`
  and `DRDT10` are pack-coded receipt categories and should get a separate
  convention-unit quantity; stocktake RDT categories are cassette/test-unit
  categories. Campaign and old-template category variants stay out of this lane.
- 2026-06-29: Task 1A validated the preferred source path through
  `public.events` and current `public.data_submission.form_data` in
  [task1a_public_payload_path_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task1a_public_payload_path_2026-06-29.md).
  Regular pivot event counts currently reconcile, but regular stocktake has 211
  public detail events absent from the current payload. Those rows should be
  flagged and excluded from default quantity metrics, not filled from pivot
  values.
- 2026-06-29: Task 1 regular-lane contracts were written in
  [task1_regular_lane_contracts_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task1_regular_lane_contracts_2026-06-29.md)
  after profiling with
  [02_profile_supply_regular_contracts.sql](/home/hamza/datarun_analytics/scripts/supply/02_profile_supply_regular_contracts.sql).
  The regular atomic grain is `source_table + event_id`; root rows remain in
  the atomic fact; commodity/UOM normalization remains Task 2.
- 2026-06-29: Task 0 profiled the supply sources with
  [01_profile_supply_context.sql](/home/hamza/datarun_analytics/scripts/supply/01_profile_supply_context.sql).
  Findings are in
  [task0_source_profile_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task0_source_profile_2026-06-29.md).
