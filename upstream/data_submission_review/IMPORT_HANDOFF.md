# Import Handoff

Status: validated starting contract only; no importer exists yet.

## Scope

- Import edits only into existing submissions. New submissions continue
  through the app.
- Root identity is `uid = event_id`. Repeat identity is the source repeat
  `_id = event_id`; `_index` is ordering only.
- Root canonical values come from root rows. Repeat-member values come from
  repeat rows. Repeated parent answers and normalized dimensions are context.
- `deleted = true` soft-deletes a root submission or removes a repeat by `_id`.

## New Repeats

A row with `event_type = repeat` and both `event_id` and `_index` empty means a
new repeat. It needs:

- existing submission `uid`;
- `template_uid`, `template_version_uid`, and `lock_version` copied from that
  submission for validation;
- `parent_event_id` (the submission UID for current top-level repeats);
- the repeat container `event_ce_id`; and
- the repeat-member canonical values.

Preparation assigns a source-compatible 26-character ULID to `event_id`,
appends a 1-based `_index`, and writes both back to the prepared workbook before
the source update. The raw object receives `_id = event_id`,
`_parentId = parent_event_id`, and `_submissionUid = uid`. On retry, an assigned
ID with matching source content is already applied; different content is a
conflict. After repeat deletions, surviving repeats may be renumbered because
`_index` is not identity.

## Minimal Apply Path

1. Read the single `data_submission` sheet and load live template/version
   metadata.
2. Re-read each live submission by `uid`; require matching template version and
   `lock_version` before changing it.
3. Map canonical columns through `canonical_element` and the submission's
   `data_template_version` fields/sections. Convert workbook option codes back
   to that version's raw representation.
4. Update `form_data` in place, preserving existing repeat `_id` values; add or
   remove repeats under their version-specific JSON paths.
5. Apply the source update atomically, then replay generated events, canonical
   values, pivots, and analytics.

## Boundary to Resolve

`postgresql.lab` is an Airbyte-fed analytical mirror, not the writable source.
Choose the operational API or database write path before implementation. Never
write corrections directly to `public.event`, `public.tall_canonical`, `pivot`,
or any `_airbyte_*` field.
