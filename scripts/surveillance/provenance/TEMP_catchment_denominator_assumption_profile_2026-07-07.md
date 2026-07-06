# Temporary Profile: Catchment Denominator Assumptions

Date: 2026-07-07

Status: Temporary provenance evidence for the catchment, population, and EPI
denominator decision pass. This file documents observed behavior and decision
boundaries before changing active SQL, contracts, or BI surfaces. It is not a
durable contract.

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

Operational and candidate evidence tables reviewed:

- `dims.hfs_catchments`
- `gis.yem_geo_hf_catchments`
- `gis.geo_hf_catchment`
- `dims.dim_health_facilities`
- `dims.m_villages_locations`
- `surveillance.malaria_hf_period_fact`
- current population denominator audit surfaces

The intended operational catchment membership table is `dims.hfs_catchments`.
Other GIS, village, and population tables should support QA or population
derivation, not replace the operational HF-PPC membership source without an
explicit migration decision.

## GIS Catchment Table Shape

`gis.yem_geo_hf_catchments` is an HF catchment geometry table. It does not carry
PPC membership.

Columns observed:

- `ogc_fid`
- `geom`
- `admin1name`
- `admin1pcod`
- `admin2pcod`
- `adm1code`
- `adm2code`
- `hfid`
- `hf_south_c`
- `hf_type`
- `hf_owner`
- `source`
- `layer`

Counts observed:

| source | rows | distinct `hfid` | distinct `hf_south_c` |
| --- | ---: | ---: | ---: |
| `North` / `Clipped` | 2,932 | 2,932 | 64 |
| `South` / `Clipped` | 1,367 | 1,367 | 1,367 |
| `adm2_cities` | 21 | 0 | 0 |
| `North_no_catchments` | 4 | 0 | 0 |

Total rows: `4,324`. Rows with blank `hfid`: `25`.

## GIS Key Linkage

For North/Sana'a-scope evidence, `gis.yem_geo_hf_catchments.hfid` aligns with
`dims.hfs_catchments.hf_code_link`:

| GIS source | distinct GIS HFs | match `hfs_catchments.hf_code_link` | match `hfs_catchments.hf_code` | match `dim_health_facilities.hf_code` | match `hf_code_eidews` | match `hf_code_mapped` | match `hf_code_link_south` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `North` | 2,932 | 2,932 | 2,800 | 2,908 | 1,290 | 1,367 | 64 |
| `South` | 1,376 | 9 | 9 | 1,302 | 4 | 4 | 1,306 |

Interpretation:

- North `hfid` is strong lineage evidence for the current
  `hfs_catchments.hf_code_link` convention.
- South uses a different coding convention; `hf_south_c` appears to relate to
  `dim_health_facilities.hf_code_link_south`.
- The GIS table cannot replace `dims.hfs_catchments` for denominator allocation
  because it does not contain `ppc_code`.

## Reporting HF Catchment Coverage

For reporting HFs in the 2022-2026 window:

| program scope | managing program | in `hfs_catchments.hf_code_link` | in GIS `hfid` | GIS source | HFs | first reported by 2021 | first reported 2025+ | confirmed cases |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: |
| current NMCP scope | `SANA'A` | no | no | null | 786 | 438 | 98 | 82,147 |
| current NMCP scope | `SANA'A` | no | yes | `South` | 2 | 0 | 0 | 23 |
| current NMCP scope | `SANA'A` | yes | no | null | 59 | 0 | 0 | 1,306 |
| current NMCP scope | `SANA'A` | yes | yes | `North` | 1,384 | 0 | 89 | 330,088 |
| current NMCP scope | `SANA'A` | yes | yes | `South` | 2 | 0 | 0 | 222 |
| outside current scope | `ADEN` | no | no | null | 18 | 11 | 1 | 173 |
| outside current scope | `ADEN` | yes | yes | `North` | 12 | 0 | 2 | 4,173 |

The `first reported by 2021` values above use all available reporting years to
establish continuity, then restrict case totals to the 2022-2026 reporting
window.

Important finding: the Sana'a denominator gap is not mostly a few late new HFs.
Among Sana'a-managed HFs missing both `hfs_catchments.hf_code_link` and GIS
`hfid`, `438` first reported in `2021` or earlier and account for `64,530`
confirmed cases in 2022-2026.

Sana'a-managed reporting HFs missing both `hfs_catchments.hf_code_link` and GIS
`hfid`, by first reporting year:

| first reporting year | HFs | confirmed cases, 2022-2026 |
| ---: | ---: | ---: |
| 2011 | 56 | 5,871 |
| 2012 | 36 | 3,053 |
| 2013 | 7 | 470 |
| 2014 | 8 | 962 |
| 2015 | 5 | 187 |
| 2016 | 7 | 2,401 |
| 2017 | 152 | 28,016 |
| 2018 | 37 | 2,602 |
| 2019 | 57 | 12,073 |
| 2020 | 22 | 1,676 |
| 2021 | 51 | 7,219 |
| 2022 | 30 | 6,122 |
| 2023 | 159 | 1,858 |
| 2024 | 61 | 8,071 |
| 2025 | 91 | 1,563 |
| 2026 | 7 | 3 |

Sana'a-managed reporting HFs missing both `hfs_catchments.hf_code_link` and GIS
`hfid`, by governorate:

| governorate | HFs | confirmed cases, 2022-2026 |
| --- | ---: | ---: |
| Hajjah | 106 | 31,969 |
| Al Hudaydah | 99 | 16,889 |
| Dhamar | 61 | 13,182 |
| Sa'ada | 28 | 8,302 |
| Taizz | 23 | 3,041 |
| Raymah | 16 | 2,741 |
| Ibb | 110 | 2,289 |
| Amanat Al Asimah | 122 | 935 |
| Amran | 32 | 840 |
| Al Jawf | 26 | 776 |
| Al Mahwit | 30 | 529 |
| Sana'a | 47 | 437 |
| Al Dhale'e | 28 | 136 |
| Al Bayda | 47 | 49 |
| Marib | 11 | 32 |

The largest case burden is concentrated in Hajjah, Al Hudaydah, Dhamar, and
Sa'ada. These should become staff QA targets in `dims.hfs_catchments`, not SQL
fallback targets.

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

The current denominator surfaces cover `2020-2026`. That makes pre-2020 EPI
classification structurally denominator-limited under the current contract.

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
2. Keep `gis.yem_geo_hf_catchments` as lineage/geometry evidence only unless a
   deliberate migration adds PPC membership.
3. Create a QA surface for reporting HFs missing
   `dims.hfs_catchments.hf_code_link`, including first/last reporting year,
   cases affected, governorate, district, owner/type, and any GIS/code-system
   evidence.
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
