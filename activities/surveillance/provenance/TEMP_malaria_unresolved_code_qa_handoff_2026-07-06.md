# Temporary Handoff: Malaria Unresolved Code QA

Date: 2026-07-06

Status: Temporary provenance anchor. This file records the current goal,
decisions, trace findings, and intended fix sequence before changing active SQL
or contracts. Treat this as working evidence for the next implementation pass,
not as a permanent product contract.

## Main Instruction

Treat contracts and accepted docs as evidence of intended boundaries, not as
unquestionable truth. If an accepted doc conflicts with live source behavior or
the stated goal below, surface the conflict and update the contract
deliberately.

## Goal

Keep all reported malaria cases in additive counts at any level where they are
still valid, especially national, governorate, and mapped district aggregates.
Do not hide unresolved source problems. Preserve the rows, label their
resolution status clearly, block them only from denominator, rate, and signal
logic where the entity context is not defensible, and expose QA surfaces for
staff cleanup.

The target pattern is "retain with eligibility flags", not quarantine or silent
exclusion.

## Source Coding Conventions

Pre-2023 source data:

- District code join:
  `external.malaria_data_pre_2023.district_id_nmcp =
  dims.district_codes_mapping.district_code_nmcp`
- Health facility code join:
  `external.malaria_data_pre_2023.hf_code_link =
  dims.dim_health_facilities.hf_code`
- Pre-2023 data is no longer changing and should have no unresolved HF joins.

Post-2023 source data:

- District code join:
  `trim(external.malaria_data_post_2023.dis_code) =
  dims.district_codes_mapping.district_code_heram_who_`
- Health facility code join:
  `external.malaria_data_post_2023.hf_code =
  dims.dim_health_facilities.hf_code_eidews`
- Raw post `gov_name` and `dis_name` may use different spellings from NMCP
  mapped names and must not drive BI-facing filters when a mapping exists.

## Core Model

Resolved and mapped rows:

- Included in additive counts.
- Included in rates, district/HF metrics, and signal logic where denominators
  qualify.
- BI-facing district and governorate labels use NMCP mapped labels.

HF unresolved but district mapped:

- Included in district, governorate, and national additive case counts.
- Excluded from HF denominator, HF rate, and HF alert signal logic.
- Surfaced in synthetic/unresolved HF QA.

District unresolved:

- Included in national additive case counts.
- Not merged into default district filters.
- Excluded from district denominator and district rate logic.
- Surfaced in unresolved district/source-code QA.
- Raw post district/governorate names stay audit-only.

Raw post names:

- Audit-only.
- Do not use as default BI-facing district or governorate filter labels where
  a source district code maps to NMCP.

## Separate Issue Classes

`post_hf_unresolved`:

- `post.hf_code` does not match `dim_health_facilities.hf_code_eidews`.
- This may mean a genuinely new facility, a changed external HF code, or a
  dimension maintenance gap.

`post_district_unresolved`:

- `trim(post.dis_code)` does not match
  `district_codes_mapping.district_code_heram_who_`.
- This may mean a genuinely new district code, a changed external code, a
  split district, or a mapping maintenance gap.

`post_source_name_variant`:

- Raw `dis_name` or `gov_name` differs by spelling, whitespace, or source
  convention, but the district source code maps.
- This should be exposed only in QA/audit and should not create duplicate
  user-facing filter labels.

`source_period_gap`:

- Whole missing years or full missing weeks are import coverage gaps, not
  disease zeroes and not algorithmic missingness.
- These should be surfaced softly as coverage exceptions and should disappear
  when the source import arrives.

`boundary_change`:

- New or split districts and changed HF codes are real administrative/source
  changes requiring dimension or mapping maintenance.
- Do not repair these with heuristic joins in the fact build.

## Inclusion Decision

Include synthetic/unresolved records in additive case and service totals:

- `confirmed_cases`
- `probable_cases`
- deaths
- admissions
- testing totals

Exclude unresolved rows only from logic that depends on defensible entity
context:

- Exclude HF-unresolved rows from HF rates and HF alert signals.
- Exclude district-unresolved rows from district rates and district denominator
  logic.
- Keep national aggregate counts valid.
- Keep mapped district/governorate aggregate counts valid when the unresolved
  issue is only at HF level.

This preserves reported burden while preventing invalid denominator/rate
interpretation.

## Trace Findings To Preserve

Active source SQL mostly matches the intended source conventions:

- [`activities/surveillance/scripts/07_build_malaria_period_source.sql`](../scripts/07_build_malaria_period_source.sql) post bridge joins
  post district codes through `district_code_heram_who_` and post HF codes
  through `hf_code_eidews`.
- The same build joins pre-2023 data through NMCP district and HF keys.
- For mapped post districts, active source logic uses NMCP names and only falls
  back to raw post names when the district code is unmapped.

Current active facts did not show duplicate displayed district/governorate names
per `district_code` during the latest trace:

- `surveillance.malaria_hf_period_fact` had zero district codes with multiple
  displayed `district_name` or `gov_name` values.
- Raw post rows had spelling/whitespace variants, but mapped rows were
  normalized by `dims.district_codes_mapping`.

Post source data currently includes 2023:

- Current traced row counts by year in external, period source, and HF fact:
  2023 = 96,839; 2024 = 73,162; 2025 = 94,153; 2026 = 53,369.
- [`07_build_malaria_period_source.sql`](../scripts/07_build_malaria_period_source.sql) comments still describe post data as
  2024-2026.
- [`08_check_malaria_period_source.sql`](../scripts/08_check_malaria_period_source.sql) currently validates post actuals with a
  `year >= 2024` assumption. This makes imported 2023 post rows look missing in
  the check even though they are present in the build.

Unresolved district QA is currently under-specified:

- Existing synthetic HF QA is real and should remain.
- `malaria_post_unmatched_district_summary` sounds like district-code QA, but
  the active SQL groups only rows where the HF is synthetic/unmatched.
- Current DB trace found 114 unresolved district rows and all were also
  synthetic HF rows, so the gap does not currently hide matched-HF/unmapped-
  district rows.
- Future matched-HF but unmapped-`dis_code` rows would need a separate
  district/source-code QA surface.

Downstream propagation is broad:

- `malaria_period_source` feeds [`02_refresh_surveillance_canonical.sql`](../scripts/02_refresh_surveillance_canonical.sql).
- `malaria_hf_period_fact` feeds district period/year facts, EPI status, HF
  alert signals, and Superset V2 datasets.
- District facts aggregate labels with `min(district_name)` / `min(gov_name)`,
  so any source display-label change can ripple downstream.
- Superset V2 documentation inherits names from `surveillance.malaria_hf_period_fact`.

Superset live MCP was unavailable during the latest trace:

- Local endpoint `http://127.0.0.1:5008/mcp` did not respond.
- File-based provenance and asset registry were used instead.

Bootstrap SQL is historical but risky if rerun:

- [`provenance/README.md`](README.md) says bootstrap is historical context.
- Some bootstrap SQL can still recreate older analytics surfaces using older
  fallback behavior and should not be treated as current production logic.
- Either mark this more explicitly or avoid changing it except to document the
  risk.

## Intended Fix Sequence

Pass 1: Stabilize source and QA semantics.

- Add separate post district/source-code QA surfaces, for example:
  `surveillance_audit.malaria_post_unresolved_district_rows` and
  `surveillance_audit.malaria_post_unresolved_district_summary`.
- These must include all unmapped post `dis_code` rows, regardless of whether
  the HF code maps.
- Keep raw post names and source codes in audit surfaces.
- Add or expose mapping status fields such as `district_mapping_status` and
  `hf_mapping_status`.
- Keep existing synthetic HF QA, but make wording clear that it is HF QA, not
  the whole unresolved-source QA story.

Pass 2: Fix current 2023 drift.

- Update comments/docs that imply post rows only cover 2024-2026.
- Fix [`08_check_malaria_period_source.sql`](../scripts/08_check_malaria_period_source.sql) so post parity follows actual
  imported post years from the external table, not a hard-coded `year >= 2024`
  assumption.
- Preserve the rule that missing full years/weeks are import coverage gaps, not
  disease zeroes.

Pass 3: Contain BI-facing labels.

- Ensure BI-facing facts keep NMCP mapped district/governorate labels when a
  post source district code maps.
- For unresolved district rows, use explicit unresolved status and neutral or
  synthetic identifiers rather than raw post names as normal filter labels.
- Expose raw post `dis_code`, `gov_code`, `dis_name`, and `gov_name` only in QA
  or audit datasets.

Pass 4: Align contracts and docs.

- Update the source metric contract to distinguish unresolved HF QA from
  unresolved district/source-code QA.
- Update the synthetic facility contract so it does not imply all unresolved
  post-source QA is HF-only.
- Update fact grain/layer guides if new audit tables are added.
- Update BI presentation docs so unresolved district/source-code QA is visible
  separately from synthetic facility context.
- Mark bootstrap SQL more explicitly as historical/risky if rerun, or retire it
  more strongly.

Pass 5: Validate behavior.

- Check additive parity to external post rows by all imported post years.
- Check that mapped district codes have one BI-facing mapped district and
  governorate label.
- Check that raw post name variants remain audit-only.
- Check that unresolved district rows are counted nationally but are not
  denominator-qualified for district rates.
- Check that HF-unresolved but district-mapped rows contribute to mapped
  district/governorate/national counts but not HF rates/signals.
- Check that matched-HF/unmapped-district rows, if present in future imports,
  appear in district/source-code QA.

## Files Likely In Scope

Primary SQL:

- [`activities/surveillance/scripts/07_build_malaria_period_source.sql`](../scripts/07_build_malaria_period_source.sql)
- [`activities/surveillance/scripts/08_check_malaria_period_source.sql`](../scripts/08_check_malaria_period_source.sql)
- [`activities/surveillance/scripts/02_refresh_surveillance_canonical.sql`](../scripts/02_refresh_surveillance_canonical.sql)
- [`activities/surveillance/scripts/09_build_malaria_district_period_fact.sql`](../scripts/09_build_malaria_district_period_fact.sql)
- [`activities/surveillance/scripts/11_build_malaria_district_year_fact.sql`](../scripts/11_build_malaria_district_year_fact.sql)
- [`activities/surveillance/scripts/13_build_malaria_epi_status.sql`](../scripts/13_build_malaria_epi_status.sql)
- [`activities/surveillance/scripts/17_build_malaria_hf_period_alert_signal.sql`](../scripts/17_build_malaria_hf_period_alert_signal.sql)

Likely documentation/contracts:

- [`activities/surveillance/README.md`](../README.md)
- [`activities/surveillance/CANONICAL_LAYER_GUIDE.md`](../CANONICAL_LAYER_GUIDE.md)
- [`activities/surveillance/SURFACE_GUIDE.md`](../SURFACE_GUIDE.md)
- [`activities/surveillance/contracts/MALARIA_SOURCE_METRIC_CONTRACT.md`](../contracts/MALARIA_SOURCE_METRIC_CONTRACT.md)
- [`activities/surveillance/contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md`](../contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md)
- [`activities/surveillance/contracts/MALARIA_FACT_GRAIN_CONTRACT.md`](../contracts/MALARIA_FACT_GRAIN_CONTRACT.md)
- [`activities/surveillance/contracts/MALARIA_BI_PRESENTATION_CONTRACT.md`](../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md)
- [`activities/surveillance/contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md`](../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md)
- [`activities/surveillance/contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md`](../contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md)

Historical/risk context:

- [`provenance/README.md`](README.md)
- [`provenance/merge_malaria_post_pre_2023.sql`](../../../provenance/merge_malaria_post_pre_2023.sql)
- [`provenance/build_malaria_analytics_fact_surface.sql`](../../../provenance/build_malaria_analytics_fact_surface.sql)

Superset context, if dataset/chart work is needed:

- Read [`superset-lab/START_HERE.md`](../../../superset-lab/START_HERE.md).
- Read [`superset-lab/MCP_ENABLEMENT_STATUS.md`](../../../superset-lab/MCP_ENABLEMENT_STATUS.md).
- Read [`superset-lab/USER_MCP_PLAYBOOK.md`](../../../superset-lab/USER_MCP_PLAYBOOK.md).
- Prefer local MCP if available; otherwise document that live Superset metadata
  could not be verified.

## Current Open Decision

Minimal-disruption default:

- Keep existing synthetic HF QA tables for compatibility.
- Add explicit unresolved district/source-code QA tables instead of renaming
  existing synthetic-HF-focused tables.
- Update docs to clarify each surface's purpose.

Changing or renaming existing audit tables may be cleaner long term, but it has
greater downstream disruption and should be a deliberate separate decision.
