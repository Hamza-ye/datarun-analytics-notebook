# RTN-001 Through RTN-004 Airbyte Dependency Audit

Date: 2026-07-13

Status: completed documentation and profile correction. No accepted RTN-001,
RTN-002, RTN-003, or RTN-004 business decision depended on Airbyte-added
metadata. No gate or ADR is reopened.

## Trigger

The program owner clarified that `_airbyte_*` columns:

- are added by synchronization into remote `datarun_meta.public`;
- do not exist in the operational DataRun database; and
- must not be treated as domain evidence.

The audit inspected every `_airbyte_*` reference in RTN-001 through RTN-004
profile SQL, assessments, assertion records, and ADRs before RTN-005 continued.

## Result

| activity | prior use | decision impact | correction |
| --- | --- | --- | --- |
| RTN-001 | displayed maximum extraction values in the environment header | none; configured scope, permissions, activity/template roles, current rows, and materialization comparisons used other fields and joins | removed extraction display and watermark wording |
| RTN-002 invoice | displayed two maximum extraction values in the header | none; activity window used operational `created_date`, entered dates, activity identity, and submitted values | replaced header with current platform-created range |
| RTN-002 holder/source | displayed submission/event/canonical extraction maxima | none; holder/source conclusions used assignment, team, target/reference, source field, and user-supplied operational meaning | replaced header with current platform row/time range |
| RTN-003 | displayed extraction maxima and a grouped fresh canonical maximum | none; product identity, option labels, units, bridge coverage, and applicability searches did not filter, rank, or infer from extraction time | removed extraction outputs; retained direct current-row comparison |
| RTN-004 | displayed extraction maxima; ordered a `DISTINCT ON (submission_uid)` current-row CTE by extraction time | none; the immediately preceding profile proved 6,467 physical rows for 6,467 distinct UIDs with zero duplicate UID groups, so the order selected no alternative row. Counts, duplicate analysis, competition, and timelines used source content plus operational created/modified time | removed extraction outputs and the unnecessary extraction-ordered deduplication |

No ADR contains an Airbyte-based rule. In particular:

- ADR-001 semantic roles rest on configuration plus reviewed business meaning;
- ADR-002 holder/source/month meaning rests on operational authority and source
  relationships;
- ADR-003 units rest on form labels, bridge evidence, and inventory-staff
  confirmation; and
- ADR-004 duplicate/correction policy rests on source row shapes, lack of
  operational correction lineage, and platform created/modified fields.

## Freshness Findings

Earlier statements that current source rows outnumber older materializations
remain valid because they compare direct current row/event keys and counts with
materialized keys/counts. Airbyte time was not used to include, exclude, or
order those rows.

The wording is corrected from “source watermark” to current replica snapshot,
platform-created/modified range, dataset state, or materialization build time
as applicable. Airbyte sync time may be used only for explicitly technical
replica diagnostics outside domain chronology.

## Verification Rule Going Forward

New stock-domain profiles must not:

- rank operational records by `_airbyte_*`;
- use `_airbyte_*` as event, submission, observation, movement, correction, or
  effective time;
- call an Airbyte value a domain source watermark; or
- use manual `pivot` freshness to override current `public` source evidence.

If the replicated `public` table ever contains multiple physical states for one
operational UID, the current-state/version rule must come from an accepted
operational key/version contract—not Airbyte extraction order.
