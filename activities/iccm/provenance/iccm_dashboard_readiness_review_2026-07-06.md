# ICCM Dashboard Readiness Review

Date: 2026-07-06
Status: readiness review and work classification, not a contract.

This note reviews the current ICCM surface for dashboard readiness after the
upstream/reference-layer reconciliation. It uses current repository contracts,
active ICCM scripts, and live database checks. Superset was checked only to
confirm that no current-path dataset is already accepted for reuse.

## Authority Used

- [../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md](../../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
- [../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md](../../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
- [../../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md](../../../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md)
- [../../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md](../../../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md)
- [../README.md](../README.md)
- active ICCM scripts `26` through `38`.

Archived pre-contract ICCM dashboard notes and `chv_*` build scripts are
historical context only. They must not be used as active BI instructions.

## Current Live Database Surface

Live `iccm_work` contains exactly four candidate tables:

| object | lane | current standing |
| --- | --- | --- |
| `iccm_work.iccm_chv_scope_input` | `reference_candidate` | Checked CHV team-position identity and active catchment/work-area scope candidate. Not final CHV registry or dashboard fact. |
| `iccm_work.iccm_tfc_chv_authority_input` | `reference_candidate` | Checked TFC assignment target responsibility evidence. Not CHV observed work or final admin truth. |
| `iccm_work.iccm_chv_admin_district_input` | `reference_candidate` | Checked candidate CHV admin-district evidence from legacy/code-prefix policy. Not catchment scope or TFC responsibility. |
| `iccm_work.iccm_observed_work_overlay` | `observed_work_candidate` | Transitional observed root-event overlay with joined reference/admin context. Useful evidence, but not accepted durable observed extraction. |

The old `iccm_work.chv_*` path is removal-bound and absent from the live
database. Dependency checks found no live dependencies on those removed objects.

## Live Check Results

`iccm_chv_scope_input`:

| measure | value |
| --- | ---: |
| rows | 2,695 |
| CHV teams | 2,048 |
| active assignments | 2,666 |
| catchments | 2,403 |
| assignment districts | 75 |
| unresolved CHVs without active assignment | 29 |
| duplicate key or assignment issues | 0 |

`iccm_tfc_chv_authority_input`:

| measure | value |
| --- | ---: |
| rows / TFC assignments | 1,699 |
| TFC teams | 71 |
| target CHV org units | 1,699 |
| matched CHV teams | 1,680 |
| unresolved target rows | 19 |
| valid with warning rows | 15 |
| duplicate or missing eligible assignment issues | 0 |

`iccm_chv_admin_district_input`:

| measure | value |
| --- | ---: |
| CHV code rows | 2,689 |
| legacy codes | 2,450 |
| current CHV codes | 2,048 |
| TFC target codes | 1,699 |
| target-only codes | 19 |
| valid rows | 2,643 |
| valid with warning rows | 46 |
| unresolved or ambiguous rows | 0 |

`iccm_observed_work_overlay`:

| measure | value |
| --- | ---: |
| rows / root events / submissions | 7,261 |
| direct CHV observed rows | 5,959 |
| TFC monthly support rows | 1,302 |
| observed CHV actor teams | 237 |
| bridged TFC target CHV teams | 334 |
| duplicate/invariant issues | 0 |

Important freshness gap:

| lane | work type | active root events missing from overlay |
| --- | --- | ---: |
| direct CHV | awareness | 18 |
| direct CHV | case register | 29 |
| direct CHV | stock consumption | 4 |
| TFC monthly support | monthly report | 133 |

This means the overlay is not current enough to use directly for a new
decision-facing dashboard. It should be rebuilt or replaced by a split observed
surface before BI work consumes it.

## Ref Core Status

`ref_core.source_authority_registry` has ICCM candidate declarations for:

- `iccm_chv_admin_district`
- `iccm_chv_catchment_scope`
- `iccm_tfc_chv_target_scope`

There are currently no ICCM rows in `ref_core.target_list`, and no ICCM/CHV/TFC
relationship rows in `ref_core.relationship`. Therefore ICCM reference work has
not yet been promoted into the shared reference-layer relationship/target-list
surfaces.

## Superset Status

Existing Superset ICCM-like assets are not used as evidence or design input for
the resumed ICCM dashboard path. They predate the current upstream/reference
contracts or reference removed/legacy surfaces.

Read-only inventory found:

| asset class | status |
| --- | --- |
| Superset datasets referencing current candidate path | 0 |
| accepted current ICCM dashboard assets | none |
| existing ICCM-like assets | exclusion evidence only |

No existing Superset dataset is accepted for the resumed ICCM dashboard path.
New datasets/charts should be created only after the database surface they
consume is accepted.

## What Is Ready

Ready for reference/QA review:

- CHV active scope and assignment warning profile.
- TFC target responsibility and unresolved target review.
- CHV admin-district candidate and warning profile.
- Observed root-event participation counts after rebuild.

Ready for a limited technical QA dashboard after refresh:

- active CHV teams, active assignments, unassigned CHVs.
- TFC target bridge status and unresolved target list.
- admin district valid/warning counts.
- observed submissions/root events by lane and work type.
- projection/freshness gaps.

Not ready for a service delivery or epidemiological dashboard:

- case counts, tested, positive, positivity, treatment, referral.
- awareness sessions and beneficiaries.
- stock consumption, RDT/ACT position, stock pressure, stockout.
- monthly reporting completeness/readiness.
- CHV/HF catchment support grouping.

Those metrics were available only in the old removed `chv_*` path or legacy
pivot/public/analytics assets. They need to be rebuilt from the accepted
platform source contract before being used in the new dashboard path.

## Classification For Resuming Work

| surface/front | classification | required progress before BI use |
| --- | --- | --- |
| CHV scope | resume reference promotion | Collapse `iccm_chv_scope_input` into reviewed relationship/target-list pattern or explicitly accept it as the current candidate input for the first dashboard QA pass. |
| TFC target responsibility | resume reference promotion | Collapse `iccm_tfc_chv_authority_input` into reviewed TFC/CHV relationship pattern or explicitly accept it as the current candidate input for the first dashboard QA pass. |
| CHV admin district | resume reference promotion | Collapse `iccm_chv_admin_district_input` into reviewed admin relationship/profile pattern or explicitly accept it as the current candidate input for the first dashboard QA pass. |
| Observed participation | must be split/refreshed | Replace or split `iccm_observed_work_overlay` into source-faithful observed participation without joined reference context, then build projection views on top. |
| Service metrics | missing durable surface | Profile canonical fields and build a minimal observed detail/value extraction for case, awareness, and stock metrics from `events`/`tall_canonical`. |
| Completeness/readiness | missing downstream contract | Rebuild only after target-list/observed participation semantics are accepted. Do not reuse old `chv_reporting_readiness_month_fact`. |
| Superset datasets/charts | no accepted current-path assets | Create new datasets after the database surface is accepted. Treat existing ICCM-like assets as exclusion evidence only. |

## Minimal Safe Path

1. Rebuild/check the current four ICCM candidate tables so source freshness is
   restored.
2. Create or accept an ICCM observed participation surface that carries only
   active submission/root-event/tall lineage and lane/work-type context.
3. Build a small authority/context projection over observed participation using
   the checked CHV scope, TFC target, and admin-district candidates.
4. Profile canonical field mappings for the three direct CHV templates:
   awareness, case register, and stock consumption.
5. Build the first minimal BI-facing service metric candidate from canonical
   values, not pivots or removed `chv_*` tables.
6. Only then create new Superset datasets/charts. Leave old ICCM Superset
   assets untouched and outside the resumed dashboard design.

## Recommendation

Do not build the new ICCM dashboard from current Superset assets or old
`chv_*` table names.

The useful immediate dashboard, if needed before service metrics are rebuilt,
is a narrow ICCM source/scope QA dashboard. For a management-facing service
dashboard, resume the database work first and create a minimal accepted service
metric surface from the platform canonical source contract.
