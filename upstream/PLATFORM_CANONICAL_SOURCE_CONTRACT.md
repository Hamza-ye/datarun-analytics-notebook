# Platform Canonical Source Contract

Date: 2026-07-01

This contract defines the generic upstream path for downstream analytics built
from the data collection platform. It applies to every current and future
domain surface in this repository, including supply, ICCM, surveillance, and
later work. Domain-specific rules may add interpretation, but they should not
replace this upstream contract.

## Contract Scope

The platform source has four layers:

| layer | tables | role |
| --- | --- | --- |
| Metadata contract | `public.data_template`, `public.data_template_version`, `public.canonical_element`, `public.canonical_element_config`, `public.option_set`, `public.option_value` | Defines templates, versions, stable field identity, field paths, types, repeat membership, pivot-compatible names, and option metadata. |
| Submission state | `public.data_submission` | Current submitted form record, submission state, team/org-unit/assignment/template/version identity, and raw payload for audit/debug only. |
| Canonical projections | `public.events`, `public.tall_canonical` | Standard downstream value and lineage source. `events` gives event/root/detail lineage. `tall_canonical` gives typed canonical values. |
| Denormalized references | `pivot.*` | Pivoted compatibility/provenance tables. Useful for field discovery and reconciliation, not authoritative source contracts. |

## Primary Rule

Build downstream contracts from the metadata layer first.

Use:

- `data_template.uid` for template identity.
- `data_template_version.uid` and `version_number` for version identity.
- `canonical_element.id` plus `canonical_element.canonical_path` for field
  identity.
- `canonical_element.data_type`, `semantic_type`, `parent_repeat_id`, and
  `json_data_paths` for field behavior.
- `canonical_element_config` for pivot-compatible output names only.

Then extract current values and event lineage from the canonical projections:
`public.tall_canonical` and `public.events`.

Do not start a durable downstream contract from a pivot table. Pivots may be
stale and may encode disabled or renamed output names. They are reference
artifacts, not the platform source contract.

This is a structural contract, not a contract for the current set of forms.
Any new template or template version synced into `public` should follow the
same rules without adding a domain-specific exception first.

## Source Precedence

Downstream work must use this precedence order:

```text
metadata dictionary + active tall/events projections + submission state
```

In concrete terms:

- Use `data_template`, `data_template_version`, and `canonical_element` to
  discover templates, fields, stable paths, and type semantics.
- Use `tall_canonical` as the standard typed value source.
- Use `events` as the standard event/root/detail lineage source.
- Use `data_submission` for active/deleted state and submission header context.
- Do not parse `data_submission.form_data` as the default downstream value
  source.

Reason:

- Directly parsing `data_submission.form_data` would require each downstream
  workflow to reimplement template-version parsing, repeat expansion,
  instance-key handling, type coercion, reference resolution, and deletion
  handling.
- `tall_canonical` and `events` are already the platform's canonical ETL
  projections over submissions and metadata.
- Current profiling shows active events and active tall instances reconcile
  exactly.
- A single projection-based path is more efficient, more stable for agents, and
  less confusing than mixing raw JSON parsing with canonical projection reads.

Allowed exceptions for raw `data_submission.form_data`:

- audit or debugging of a suspected projection issue.
- backfill/recovery when a canonical projection is unavailable or demonstrably
  wrong.
- one-off source investigation before the exception is either fixed upstream or
  formalized.

Any exception must be documented in the domain work area before it becomes part
of a durable downstream surface.

Rejected as primary approach:

```text
raw data_submission.form_data + metadata -> downstream contracts
```

This is useful for audit/debugging, but not as the standard downstream path.
It asks every downstream build to reimplement generic platform extraction and
repeat/type/reference semantics that already exist in `events` and
`tall_canonical`.

Rejected as primary approach:

```text
events/tall first -> infer metadata contract
```

This is useful for validation but weaker as the starting point. The field
dictionary should come from metadata, not from projection rows.

Rejected as primary approach:

```text
pivot first -> downstream contracts
```

This is unsafe because pivots are manually synced ETL outputs and can lag the
fresh public schema.

## Stable Identifiers

Use these identifiers in downstream lineage:

| concept | stable identifier |
| --- | --- |
| template | `public.data_template.uid` |
| template version | `public.data_template_version.uid` |
| submitted form | `public.data_submission.uid` |
| field | `public.canonical_element.id` |
| version-stable field path | `public.canonical_element.canonical_path` |
| current safe field name | `public.canonical_element.safe_name` |
| pivot-compatible name | `COALESCE(canonical_element_config.safe_name_override, canonical_element_config.safe_name)` |
| event/value instance | `public.events.event_id` and `public.tall_canonical.instance_key` |

Platform activity, template, team, assignment, submission, and org-unit
selection must use source UIDs or resolved internal foreign keys as described
in this contract. Codes and names may be carried as labels, diagnostics, and
profile evidence, but they are not durable selectors by default.

Use a code as a key only when a domain contract explicitly declares that code
system as source authority and records the bridge/versioning rule. For example,
platform `activity.code`, `data_template.code`, and `team.code` should not be
hard-coded to select platform source rows when the corresponding `uid` is
available.

`canonical_path` is the semantic field path that survives version changes such
as moving an element within same-level sections. It should be carried in every
generic downstream contract.

`element_path` in `tall_canonical` is not the stable field identifier. It can
include concrete repeat indexes, for example `invoice.invoiceDetails[0]...`.
Use it for debugging and source payload traceability, not for field identity.

## Template-Version Compatibility

A template version is a lineage and configuration snapshot, not by itself a
compatibility verdict. A submitted form must retain its recorded template
version, but a version-number difference alone must not exclude its values from
an operational or historical surface.

Assess compatibility field by field:

1. Inventory every observed version for the selected template and retain the
   submission-to-version lineage.
2. Resolve observed values through `tall_canonical.canonical_element_id` to
   `canonical_element.id`, and carry `canonical_path`, value types, and repeat
   parentage with the value.
3. Use the version's configured fields and sections to establish whether a
   field was available in that version. Field codes, `safe_name`, and
   `canonical_element_config` output names are discovery or naming aids, not a
   replacement for canonical identity.
4. Compare canonical identity and path, `data_type`, `semantic_type`, repeat
   parentage, reference or option meaning, unit meaning, and cardinality for
   every field consumed by a downstream metric.
5. Check conservation from active submissions through root/detail events and
   tall values into the downstream surface. Keep unresolved or delayed rows
   visible to data-quality inspection instead of silently discarding them.

An added or omitted field does not make the unaffected fields in a version
incompatible. Preserve a field that was not configured or not answered as
absent/null; do not convert absence to zero. Likewise, a field that has no
observed values in a version is not evidence by itself that its identity or
meaning changed.

Fields can be consumed across versions without a compatibility migration when
their canonical identity/path and metric-relevant semantics remain stable. A
targeted compatibility decision or migration is required when evidence shows
one of the following:

- a canonical identifier or path no longer resolves to the same field;
- a data type or semantic type changes;
- a field moves between root, repeat, or nested-repeat levels;
- option, reference, unit, quantity, or cardinality semantics change; or
- an existing field is repurposed to carry a different business meaning.

Equal field counts, matching display names, or matching output names are not
sufficient compatibility evidence. Conversely, a noncurrent-version warning
is a useful lineage diagnostic but not an exclusion rule. Current-version
metadata may define the live configuration or collection scope; it must not
erase otherwise compatible observations submitted under earlier versions.

## Platform Relationship Keys

Platform relationship tables commonly store internal primary keys rather than
public UIDs.

This is not org-unit specific. Relationship columns named `*_id`, such as
assignment targets, team relationships, and org-unit group membership keys,
should be treated as internal IDs unless the source column is explicitly named
`*_uid`.

`public.assignment.org_unit_id` is the foreign key to `public.org_unit.id`, not
to `public.org_unit.uid`.

Submission and projection context columns such as
`data_submission.org_unit_uid`, `events.org_unit_uid`, and reference
`value_ref_uid` columns carry public UIDs.

Therefore, do not compare `assignment.org_unit_id` directly to a submission or
projection org-unit UID. Resolve assignment targets through:

```sql
assignment.org_unit_id = org_unit.id
```

Then carry `org_unit.uid` as the platform org-unit entity key for downstream
reference relationships and target lists. Keep the raw `assignment.org_unit_id`
only as source lineage.

## Metadata Rules

1. Treat `canonical_element` as the field dictionary.
2. Treat `canonical_element_config` as output naming/configuration, not field
   identity.
3. Never key downstream facts by pivot column names alone.
4. Exclude disabled `canonical_element_config` rows from downstream output-name
   generation by default. Disabled config rows can collide with active names.
5. Use option metadata through `option_set` / `option_value` when interpreting
   option fields, but preserve raw submitted values too.

Observed evidence on 2026-07-01:

- `data_template`: 50 rows.
- `data_template_version`: 171 rows.
- `canonical_element`: 716 rows.
- `canonical_element_config`: 685 rows.
- Every canonical element resolves to a template.
- Every canonical element has `canonical_path` and `safe_name`.
- Every config row resolves to a canonical element.
- `canonical_path` and `safe_name` are unique per template.
- Two duplicate config output-name groups exist, both caused by disabled
  description fields sharing `category` with active category fields.

The counts above are a snapshot used to validate the contract. They are not
part of the fixed contract and should change as the platform receives new
templates, versions, submissions, or values.

## Element Type And Value Semantics

`canonical_element.data_type` and `canonical_element.semantic_type` define how
to interpret `tall_canonical` value columns.

Observed active tall value behavior on 2026-07-01:

| data type | semantic type | typed value behavior |
| --- | --- | --- |
| `INTEGER` | null | `value_text` and `value_number` are populated. |
| `DECIMAL` | null | `value_text` and `value_number` are populated. |
| `BOOLEAN` | null | `value_text` and `value_bool` are populated. |
| `TIMESTAMP` | null | `value_text` is populated. Parse date/time intentionally in domain contracts. |
| `TEXT` | null / `Name` / `Age` | `value_text` is populated. |
| `TEXT` | `Option` | `value_text`, `value_ref_type = 'Option'`, and `value_ref_uid` are populated. `value_ref_uid` resolves to `public.option_value.uid`. |
| `TEXT` | `Team` | `value_text`, `value_ref_type = 'Team'`, and `value_ref_uid` are populated. `value_ref_uid` resolves to `public.team.uid`. |
| `ARRAY` | `Repeat` | `value_json` contains the repeat instance payload. Use the instance keys for lineage, not the JSON object as a metric value. |
| `ARRAY` | `MultiSelectOption` | `value_text` and `value_json` are populated. Current rows do not use one `value_ref_uid` per selected option. |

Reference semantics:

- `value_ref_uid` is a system reference UID.
- Resolve `value_ref_uid` by `value_ref_type`:
  - `Option` resolves to `public.option_value.uid`.
  - `Team` resolves to `public.team.uid`.
  - `OrgUnit` resolves to `public.org_unit.uid`.
- Current active data validates `Option` and `Team` references. No active
  `OrgUnit` references were observed in this profile.
- Future reference entity types should preserve `value_ref_type` and
  `value_ref_uid` even if the downstream domain does not yet resolve them.
- Do not resolve reference values by `value_text` alone. Option codes can repeat
  across option sets.

Repeat semantics:

- Repeat container rows have `semantic_type = 'Repeat'`.
- Repeat child fields have `canonical_element.parent_repeat_id`.
- `instance_key` is the event/value instance key and matches
  `public.events.event_id` for active rows.
- For repeat child fields, `repeat_instance_id` identifies the repeated row.
  In current active data it matches the relevant detail event.
- If a field moves between root, repeat, or nested-repeat levels, treat that as
  a new semantic field for downstream contracts even if the textual path looks
  related.

## Submission And Active Data Rules

Default downstream analytics should use active submissions and active
projection rows:

```sql
COALESCE(public.data_submission.deleted, false) = false
AND public.data_submission.deleted_at IS NULL
AND public.events.deleted_at IS NULL
```

`data_submission.deleted` / `data_submission.deleted_at` is the submission
deletion source. `events.deleted_at` is a projection-row state used to exclude
deleted event instances after joining to the active submission source. Do not
infer submission deletion from a missing or delayed projection row.

`tall_canonical` can contain rows for deleted submissions/events. Join it to
`data_submission` and `events` before using it as an active value source.

Recommended active value join:

```sql
FROM public.tall_canonical tc
JOIN public.data_submission ds
  ON ds.uid = tc.submission_uid
JOIN public.events e
  ON e.event_id = tc.instance_key
 AND e.submission_uid = tc.submission_uid
JOIN public.canonical_element ce
  ON ce.id = tc.canonical_element_id
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL
  AND e.deleted_at IS NULL
```

Observed evidence on 2026-07-01:

- `data_submission`: 39,429 rows; 48 deleted.
- `events`: 190,264 rows; 70 deleted.
- `tall_canonical`: 1,128,241 rows.
- active `tall_canonical` rows after joining active submissions/events:
  1,127,781.
- active events and distinct active tall instances reconcile exactly:
  190,194 to 190,194.
- `submission_uid + canonical_element_id + instance_key` has no duplicates for
  active tall rows.

## Events And Tall Canonical Roles

`events` is the canonical event lineage projection:

- root row: `parent_event_id IS NULL`
- detail/repeat row: `parent_event_id IS NOT NULL`
- row identity: `event_id`
- root/detail parentage: `parent_event_id`

`tall_canonical` is the canonical typed value projection:

- row identity: `tall_id`
- event/value instance: `instance_key`
- submitted field: `canonical_element_id`
- stable field path through join to `canonical_element.canonical_path`
- repeat helpers: `repeat_index`, `parent_instance_id`, `repeat_instance_id`
- typed values: `value_text`, `value_number`, `value_bool`, `value_json`,
  `value_ref_uid`, `value_ref_type`

Use `events` when the downstream question needs row lineage, root/detail
structure, or event-level completeness. Use `tall_canonical` when the
downstream question needs field values.

The durable extraction pattern is metadata-first, projection-values-second:

1. Select relevant templates and fields from `data_template`,
   `data_template_version`, and `canonical_element`.
2. Extract active values from `tall_canonical`.
3. Join `events` for event/root/detail lineage.
4. Join `data_submission` for submission state and header context.
5. Use pivots only as reconciliation/provenance references.

## Pivot Status

Pivots are demoted to reference artifacts.

Allowed pivot uses:

- discover how legacy ETL named fields.
- compare row/event counts during migration.
- explain historical dashboards.
- validate whether a new canonical build reproduces old behavior.

Disallowed pivot uses:

- primary source of truth for current values.
- durable field contract.
- default fallback when current `tall_canonical`/submission values are missing.
- proof that no current data exists.

Observed representative pivot lag on 2026-07-01:

| pivot table | pivot events | public active events | public minus pivot |
| --- | ---: | ---: | ---: |
| `pivot.fact_hf_receipt_902` | 10,629 | 10,629 | 0 |
| `pivot.fact_iccm_awarness_sessions` | 1,247 | 1,252 | 5 |
| `pivot.fact_iccm_cases_register` | 4,194 | 4,206 | 12 |
| `pivot.fact_iccm_stock_consumption` | 1,406 | 1,967 | 561 |
| `pivot.fact_wh_stocktake_hf_901` | 40,254 | 41,207 | 953 |

This confirms the general rule: pivots may be current for one form and stale
for another. A downstream contract cannot depend on their freshness.

## Downstream Contract Requirements

Every downstream surface should preserve enough lineage to return to this
platform contract:

- `source_system`
- `source_layer` such as `public.tall_canonical` or `public.events`
- `submission_uid`
- `event_id` / `instance_key` when event-backed
- `template_uid`
- `template_version_uid`
- `canonical_element_id` when field-backed
- `canonical_path` when field-backed
- `activity_uid`
- `team_uid`
- `assignment_uid`
- `org_unit_uid`
- active/deleted filters used
- extraction timestamp or build timestamp

Domain marts may rename measures for users, but raw contract identifiers should
remain available in source/drilldown facts or support tables.

For future work, the default sequence is:

1. Discover templates and fields from metadata.
2. Decide domain semantics in a domain contract.
3. Extract active values through `tall_canonical`.
4. Join event/submission context for lineage and operational state.
5. Use pivots only to compare against legacy expectations.

If a future form cannot be handled by this sequence, document the gap as a
platform-contract exception before building the downstream surface.
