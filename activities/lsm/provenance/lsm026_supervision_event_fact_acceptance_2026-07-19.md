# LSM Supervision Event Fact Acceptance

Date: 2026-07-19

Status: remote Step 22 accepted

## Result

The supervision source now has one replayable, exact event projection:

```text
canonical submissions, events, and tall values
-> lsm_work.lsm_supervision_event_fact
-> virtual Superset dataset 204
```

The fact preserves submission roots and reported-team entries without choosing
a latest report, reconciling against field evidence, or collapsing repeated
reports. Field-team evidence remains canonical for every result that the field
form can calculate.

## Database Acceptance

The accepted source snapshot contained:

- 130 active production supervision submissions;
- 130 submission-root events;
- 268 submitted reported-team entries;
- 398 total fact rows;
- 9 submitting supervisors;
- 73 selected field teams; and
- 268 nonblank official/community supporting-party text values.

All 16 checks in
[the parity suite](../scripts/34_check_lsm_supervision_event_fact.sql) passed.
They prove exact event and typed-value conservation, unique event keys, one
root per submission, root-context propagation, selected-team role boundaries,
creator/person enrichment, repeated-report preservation, selector uniqueness,
and absence of forbidden JSON or downstream dependencies.

The build materialized the 398-row snapshot in approximately 12 seconds.
`REFRESH MATERIALIZED VIEW CONCURRENTLY` then completed successfully and
retained 398 rows. The
[manual serving refresh](../scripts/11_refresh_lsm_serving_projections.sql)
now refreshes the supervision fact after the field fact and before the
dependent supervision projection. Reference target-list refresh remains a
separate operation.

The current supervision template contains no SelectMany field, so this slice
does not add a selection bridge. `official_initiative_parties` is mandatory
free text and is preserved from its canonical text value rather than the
empty JSON representation used by the older detail projection.

## Geography Boundary

Two valid geography paths exist:

```text
supervision event
-> recorded submitting assignment
-> recorded organization-unit hierarchy
```

This path is single-valued for the event. The fact and dataset expose it as
the recorded `submission_org_unit_*` fields and
`submission_context_governorate_*`. Current supervision assignments are
governorate-level, so district and subdistrict are not attributes of this
source context and are not exposed.

```text
reported field team
-> eligible field assignments
-> target organization-unit hierarchies
```

This path is one-to-many: a team can span districts and governorates.
Flattening it onto a reported-team entry would duplicate the supervisor's
submitted counts. Therefore dataset `204` does not expose an unqualified
Governorate, District, Subdistrict, or Target Location dimension. A later
target-geography bridge, if needed, must keep its distinct exploration grain
and must not be used to sum supervisor outputs.

The conformed event dimensions remain Workday, Operational Supervisor, and
Team. The submitting-assignment organization unit and governorate are
available for direct analysis but are not presented as the selected team's
operational target geography.

## Superset Acceptance

Superset dataset `204`, `lsm_supervision_event_fact`, is virtual and reads:

```sql
SELECT * FROM lsm_work.lsm_supervision_event_fact
```

It is owned by `admin`, has `workday_date` as its primary datetime, and exposes
89 fully labelled and described columns. Twelve curated metrics cover:

- supervision submissions and submitted reported-team entries;
- reporting supervisors and reported field teams;
- temporary, permanent, community-initiative, and local-authority source
  management;
- sources requiring heavy equipment;
- tires collected; and
- supporting community teams and participants.

Cumulative covered, remaining, and source-reported performance remain
submission columns rather than default additive metrics. Supporting parties
remain exportable text.

The read-only metadata validator passed with zero missing descriptions, zero
built-in metrics, and zero charts attached to dataset `204`. Three bounded MCP
query families passed for Workday outputs, supporting-party text, and person
dimensions. The dataset installer and validators do not address charts,
dashboards, native filters, layouts, publication state, or dashboard owners.

Current dashboard fingerprints were recorded read-only after acceptance:

```text
194  bd84428fabe29a7f412a97bb5f16126c449bc81924b028cc7baf4208d6cd3f98
195  a4a8faf51bb6b85fe5b1030615f531dcd012d0a859bf714fa945d10e89f5681a
197  1b820a372a90ea11ea4cca4c5b9d62a5c413737b971902d7901a4e08abbf1a20
```

These values record the user-owned live state at this checkpoint; they do not
replace the earlier dashboard checkpoints.

## Replay

- [build](../scripts/33_build_lsm_supervision_event_fact.sql);
- [database acceptance](../scripts/34_check_lsm_supervision_event_fact.sql);
- [dataset installer](../dashboards/install_lsm_supervision_event_dataset.py);
- [metadata validator](../dashboards/validate_lsm_supervision_event_metadata.py);
  and
- [bounded MCP query validator](../dashboards/validate_lsm_supervision_event_dataset.py).
