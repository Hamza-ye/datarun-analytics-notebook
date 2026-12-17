# Temporary Profile: Catchment Denominator Assumptions

Date: 2026-07-07

Status: Temporary provenance evidence for the catchment, population, and EPI
denominator decision pass. This file documents observed behavior and decision
boundaries before changing active SQL, contracts, or BI surfaces. It is not a
durable contract.

Superseded range note: this temporary profile describes the then-current
`2020-2026` denominator surface. Later on 2026-07-07, the accepted denominator
range was expanded to `2018-2026`; see
[`population_denominator_range_expansion_2026-07-07.md`](population_denominator_range_expansion_2026-07-07.md).

## Main Instruction

Treat existing docs, contracts, SQL, and database tables as evidence of intended
boundaries, not as unquestionable truth. If accepted wording conflicts with live
source behavior or the program profile below, update the assumption deliberately
instead of preserving the conflict.

## Current Goal

Keep all reported malaria cases in additive counts at levels where they remain
valid. Do not hide unresolved denominator or mapping problems. Surface them as
QA issues, and block them only from denominator, rate, EPI, or signal logic
where the entity context is not defensible.

For catchment and population work, the target model is:

- retain case rows;
- attach explicit denominator eligibility/status fields;
- use one operational HF catchment membership source;
- expose QA lists for staff to fix the source tables;
- avoid SQL fallbacks that silently merge different coding systems.

## Key-System Boundary

The valid operational HF catchment key is:

```text
dims.hfs_catchments.hf_code_link -> dims.dim_health_facilities.hf_code
```

Do not fallback or coalesce between `dims.hfs_catchments.hf_code_link` and
`dims.hfs_catchments.hf_code`. They represent different code systems. A match
through `hf_code` is evidence for QA review, not a valid denominator join.

This matters because a fallback can collide with a different facility identity:

- `120,982` catchment rows were profiled.
- `110,333` rows had both `hf_code_link` and `hf_code` matching
  `dims.dim_health_facilities`.
- `3,773` rows matched different facility identities between those two keys.
- Those conflicting rows affected `2,518` PPCs.
- In the current profile, the conflicting identities did not cross mapped
  district codes, but they are still different HFs and must not be merged by
  fallback.

## Tables Profiled

Current/remote operational evidence reviewed:

- `dims.hfs_catchments`
- `dims.dim_health_facilities`
- `dims.m_villages_locations`
- `surveillance.malaria_hf_period_fact`
- current population denominator audit surfaces

Local staging checkpoint reviewed:

- `public.health_facilities`
- `public.hfs_catchments`
- `public.villages_locations`
- `public.malaria_data_denormalized`

The intended operational catchment membership table is `dims.hfs_catchments`.
Other village and population tables may support QA or population derivation,
but they should not replace the operational HF-PPC membership source without an
explicit migration decision. GIS tables are spatial artifacts unless a future
migration explicitly adds PPC membership.

## Local Staging Cross-Check

The local Docker database `nmcpdb_staging` is a 2023-era staging checkpoint. Its
malaria source has only weeks `1-5` of 2023, so it is not a current reporting
surface. It is still useful for checking whether later remote dimension edits
created the code-system issue.

Local table shape:

| table | rows | relevant distinct keys |
| --- | ---: | --- |
| `public.health_facilities` | 6,809 | 6,809 `hf_code_link`; no `hf_code_eidews` |
| `public.hfs_catchments` | 120,982 | 3,027 `hf_code_link`; 2,964 `hf_code`; 106,103 `ppc_code` |
| `public.villages_locations` | 53,052 | 53,052 `ppc_code` |
| `public.malaria_data_denormalized` | 792,708 | 4,270 reporting `hf_code_link` |

Decision impact:

- The local `public.hfs_catchments` shape matches the current remote
  `dims.hfs_catchments` shape at the key-count level.
- The same no-fallback collision profile appears locally and remotely:
  `3,773` catchment rows would resolve to a different HF identity if
  `hf_code_link` and `hf_code` were coalesced; those rows affect `2,518` PPCs.
- The local `public.villages_locations` table is much smaller than the current
  remote `dims.m_villages_locations` table and should not be treated as the
  current universal village/population surface.
- The local snapshot changes confidence, not the strategy: it supports the
  no-fallback rule without depending on later remote HF-registry edits.

## Non-Operational GIS Note

`gis.yem_geo_hf_catchments` was checked as possible lineage evidence, but it is
an HF geometry table and does not contain `ppc_code`. It should not participate
in denominator allocation or reporting-HF catchment eligibility. If retained in
the database, it should be documented as a spatial artifact, not a denominator
or catchment membership authority.

## Reporting HF Catchment Coverage

Current remote profile, using only
`dims.hfs_catchments.hf_code_link -> dims.dim_health_facilities.hf_code` and no
GIS dependency, for reporting HFs in the 2022-2026 window:

| managing program | in `hfs_catchments.hf_code_link` | HFs | first reported by 2021 | first reported 2025+ | first year | last year | confirmed cases |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `ADEN` | yes | 12 | 10 | 1 | 2011 | 2026 | 4,173 |
| `ADEN` | no | 18 | 11 | 1 | 2011 | 2026 | 173 |
| `SANA'A` | yes | 1,445 | 1,343 | 34 | 2011 | 2026 | 331,616 |
| `SANA'A` | no | 788 | 439 | 98 | 2011 | 2026 | 82,170 |

The `first reported by 2021` values above use all available reporting years to
establish continuity, then restrict case totals to the 2022-2026 reporting
window.

Important finding: the Sana'a denominator gap is not mostly a few late new HFs.
Among Sana'a-managed HFs missing a valid `hfs_catchments.hf_code_link`
catchment, `439` first reported in `2021` or earlier and the group accounts for
`82,170` confirmed cases in 2022-2026.

Sana'a-managed reporting HFs missing `hfs_catchments.hf_code_link` catchments,
by governorate:

| governorate | HFs | first reported by 2021 | first reported 2025+ | confirmed cases, 2022-2026 |
| --- | ---: | ---: | ---: | ---: |
| Hajjah | 106 | 49 | 15 | 31,969 |
| Al Hudaydah | 99 | 62 | 11 | 16,889 |
| Dhamar | 61 | 39 | 6 | 13,182 |
| Sa'ada | 28 | 21 | 1 | 8,302 |
| Taizz | 23 | 12 | 5 | 3,041 |
| Raymah | 16 | 9 | 1 | 2,741 |
| Ibb | 110 | 71 | 5 | 2,289 |
| Amanat Al Asimah | 122 | 79 | 18 | 935 |
| Amran | 32 | 21 | 0 | 840 |
| Al Jawf | 26 | 14 | 4 | 776 |
| Al Mahwit | 30 | 13 | 1 | 529 |
| Sana'a | 47 | 19 | 0 | 437 |
| Al Dhale'e | 30 | 10 | 15 | 159 |
| Al Bayda | 47 | 19 | 13 | 49 |
| Marib | 11 | 1 | 3 | 32 |

The largest case burden is concentrated in Hajjah, Al Hudaydah, Dhamar, and
Sa'ada. These should become staff QA targets in `dims.hfs_catchments`, not SQL
fallback targets.

Local staging checkpoint, 2022 through week 5 of 2023:

| managing program | valid `hf_code_link` catchment | `hf_code` match only | HFs | first reported by 2021 | first reported 2023+ | confirmed cases |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| `ADEN` | yes | yes | 6 | 6 | 0 | 1,419 |
| `ADEN` | no | no | 6 | 6 | 0 | 85 |
| `SANA'A` | yes | yes | 882 | 878 | 0 | 89,119 |
| `SANA'A` | yes | no | 13 | 13 | 0 | 501 |
| `SANA'A` | no | yes | 12 | 11 | 0 | 2,395 |
| `SANA'A` | no | no | 288 | 258 | 1 | 24,914 |

The local confirmed-case counts above use non-overlapping confirmed-case class
rows: age-total classes through 2021 and sex-split age classes in 2022-2023.

The local staging profile does not support the assumption that the mid-2023
state had no Sana'a reporting HFs missing catchments. It shows `300`
Sana'a-managed reporting HFs without a valid `hf_code_link` catchment in 2022
through week 5 of 2023; `269` of those first reported in 2021 or earlier. The
`12` HFs with `hf_code` matches but no `hf_code_link` catchment remain
denominator-unresolved; the `hf_code` match is QA evidence only.

## PPC And Village Linkage

`dims.hfs_catchments` is the HF-PPC membership source:

- rows: `120,982`
- distinct `hf_code`: `2,964`
- distinct `hf_code_link`: `3,027`
- distinct `ppc_code`: `106,103`

PPC linkage to the universal village/location table is nearly complete:

| check | result |
| --- | ---: |
| catchment PPCs | 106,102 |
| catchment PPCs in `dims.m_villages_locations` | 106,101 |
| catchment PPCs missing from `dims.m_villages_locations` | 1 |
| universal village PPCs | 107,990 |
| universal village PPCs not in catchments | 1,889 |
| catchment PPCs missing 2004 or 2022 population anchors | 4,574 |

Interpretation:

- The safe linkage from catchments to villages is by `ppc_code`.
- The village/location table is a broader universal set.
- Catchments represent the PPCs assigned to reporting HFs at the time of the
  catchment work.
- Most catchment PPCs exist in the universal village/location table, so the
  main issue is not PPC join failure.

## Population Assumption Risk

At the time of this temporary profile, the denominator surfaces covered
`2020-2026`. That made pre-2020 EPI classification structurally
denominator-limited under the then-current contract.

The larger questionable issue is the all-or-nothing population completeness
gate:

- affected HF-years usually have only about `3.2%` to `3.35%` missing PPC
  memberships;
- most affected district-years have at most `5%` missing PPC memberships;
- current logic can still mark whole HF-years or district-years
  `counts_only`/unsafe.

Observed missing PPC population causes were mostly invalid or nonmatching
population inputs after fallback anchors, not catchment-to-village join failure.
This needs a separate population-source decision because the official population
count was around 2004 and later annual population fields are growth-rate
derived.

## Program Scope Assumption Risk

Current logic often treats `dims.dim_health_facilities.managing_program` as the
program-scope authority. That is useful evidence, but it should not be treated
as final without validation.

For the Sana'a continuity question, reporting behavior matters:

- HFs that kept reporting after 2021 may belong to the continuing Sana'a/NMCP
  operational scope even if dimension fields were not fully validated.
- ADEN/outside-scope reporting exists, but in the current profile it is small
  compared with Sana'a-scope reporting and is not the main denominator-loss
  driver.

Program scope should therefore be validated as an explicit rule, not inherited
silently from one current dimension column.

## Decisions To Make Next

1. Confirm `dims.hfs_catchments` as the only operational HF-PPC catchment
   membership source for surveillance denominators.
2. Keep GIS geometry tables out of denominator allocation and reporting-HF
   catchment eligibility. If retained, treat them as spatial artifacts only.
3. Create a QA surface for reporting HFs missing
   `dims.hfs_catchments.hf_code_link`, including first/last reporting year,
   cases affected, governorate, district, owner/type, and code-system evidence
   such as `hf_code` or south-code matches.
4. Do not fallback from `hf_code_link` to `hf_code`. Use `hf_code` matches only
   to identify code-system confusion for staff review.
5. Decide a denominator coverage tolerance. A small missing PPC share should
   likely be a warning or partial-quality status, not an automatic full
   exclusion, but the accepted threshold must be explicit.
6. Decide how annual population should be derived from the 2004 official count
   and growth assumptions, and demote conflicting derived population tables or
   CSVs to evidence unless accepted as sources.
7. Revalidate program scope using reporting continuity and effective ownership,
   not only `dim_health_facilities.managing_program`.
8. Revisit EPI baseline eligibility only after denominator coverage and program
   scope assumptions are corrected.

## Non-Decisions For This Pass

- No active SQL was changed.
- No contract was promoted or retired.
- No fallback between HF code systems is accepted.
- No unresolved or missing-catchment cases should be silently excluded from
  additive counts.
- No GIS geometry table should replace the PPC catchment table without a
  separate migration design.
