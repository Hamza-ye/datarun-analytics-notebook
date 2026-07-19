# LSM Superset MCP Work Registry

This registry records Superset assets created or updated for the July 2026 LSM
operational dashboard.

Preview-only charts are not listed. Every saved virtual dataset, chart,
dashboard, or saved SQL query must be added after Superset returns its ID or
UUID.

Current standing: Step 21 left the published daily-operations dashboard-owned
state unchanged. A separate unpublished campaign-performance dashboard uses
its selected charts over virtual datasets 200–202 and is owned by `admin`
and `adel`. Exact native query contexts preserve the gauge, `LAST_VALUE`,
mixed-axis, bubble, heatmap, server-paginated table, and unit-safe
presentations; no weaker chart or dashboard note/markdown replaced them. The
tracked validator keeps live dataset counts behind the explicit
`LSM_VALIDATE_LIVE_COUNTS=1` opt-in.

Step 22 added virtual dataset `204` over the exact supervision event fact.
Its submitting-assignment geography is explicit source context rather than
selected-team target geography. It has complete metadata, 12 source-grain
metrics, and no attached chart; no dashboard asset was changed.

Step 23 added shared organization-unit point reference data, virtual datasets
`205`–`206`, and three unattached target-location maps. Target coordinates do
not imply source-level GPS. The maps use the OpenStreetMap fallback because the
configured Yemen tile endpoint presented an expired TLS certificate during
acceptance. Existing dashboards remain unchanged.

Step 24 refined only dataset `205` metadata and draft charts `728`–`729`.
LM02 uses a four-class screening of submitted size bands for potential
large-source review without claiming an equipment requirement. LM03 uses flat
5-km Hex cells and keeps Breeding Source Type as a filter instead of an
aggregated-cell tooltip. All three map queries replay, and the charts remain
unattached with every dashboard unchanged.

Step 25 added scalar English/Arabic screening labels and rules to dataset
`205`, plus unattached bilingual glossary table `734` and inspection-share
donut `735`. Inspection counts conserve the map population; target-location
counts remain non-additive across categories. The companions emit a safe
category filter, LM02/LM03 receive category and Workday filters, and every
dashboard remains unchanged.

Runtime standing: the dashboard uses seven native deferred tabs; every retained
chart is present once, exactly five prominent native filters have checked
cross-dataset targets/cascades, and no markdown component exists. All seven
materialized metric names remain exact projections. A small one-row-per-team
identity dimension is paid once per manual refresh, and thin management views
add readable current occupants without changing metric rows or grains. The
bounded metadata/layout validator and sequential data acceptance for all 30
changed or newly created charts passed. Native heatmaps retain their required
presentation through readable saved-metric aliases with the same checked
expressions. Q02's exact raw query remains saved and metadata-checked. No
Superset/PostgreSQL resource or runtime setting changed. Browser visual review
and user polish remain. The installed editor normalizes Big Number and native
heatmap charts as compatible filter receivers; supported bar, mixed, and table
charts retain explicit global cross-filter emission.

Freshness standing: the timer is parked. During the campaign, operators run the
repository-owned manual refresh after a completed Airbyte source advance. It
refreshes the team-identity dimension, event facts, field companions, and seven
operational projections sequentially. The quality projection is excluded and
retains its last successful materialization pending a separate optimization
pass. `data_submission`, `events`, and `tall_canonical` advance in one Airbyte
job according to the current operator configuration.

| date | action | asset type | Superset ID/UUID | title/name | source | status | note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-15 | create | virtual dataset | 185 | `lsm_submission_status_workday` | `lsm_work.lsm_submission_status_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 186 | `lsm_field_progress_workday` | `lsm_work.lsm_field_progress_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 187 | `lsm_supervision_progress_workday` | `lsm_work.lsm_supervision_progress_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 188 | `lsm_larvicide_reported_workday` | `lsm_work.lsm_larvicide_reported_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 189 | `lsm_field_intervention_workday` | checked field-progress JSON derivation | active | owned by `admin`; valid empty state before intervention observations |
| 2026-07-15 | create | virtual dataset | 190 | `lsm_data_quality_issue` | `lsm_work.lsm_data_quality_issue` | active | owned by `admin`; complete checked metadata; exact materialized serving projection under the unchanged public name |
| 2026-07-15 | create | virtual dataset | 191 | `lsm_entomology_observation_summary` | `lsm_work.lsm_entomology_observation_summary` | active | owned by `admin`; registered through app-context fallback after MCP sampling stalled |
| 2026-07-15 | create | chart | 610 | Operational Freshness By Form And Team | dataset 185 / R01 | active | table |
| 2026-07-15 | create | chart | 611 | Configured And Observed Team-Workdays | dataset 185 / R02 | active | stacked bar; chart-data query passed |
| 2026-07-15 | create | chart | 612 | Production Submissions By Form And Workday | dataset 185 / R03 | active | grouped bar |
| 2026-07-15 | create | chart | 613 | Readiness And Reporting Matrix | dataset 185 / R04 | active | accepted table presentation |
| 2026-07-15 | create | chart | 614 | Snapshot And Live Cumulative Progress | dataset 186 / F01 | active | line; ratio-of-sums metrics |
| 2026-07-15 | create | chart | 615 | Daily Targets Worked | dataset 186 / F02 | active | bar |
| 2026-07-15 | create | chart | 616 | Field Team Progress Review | dataset 186 / F03 | active | table |
| 2026-07-15 | create | chart | 617 | Field Workload And Reported Outputs | dataset 186 / F04 | active | native mixed time series; live chart-data query passed |
| 2026-07-15 | create | chart | 618 | Intervention Mix | dataset 189 / F05 | active | stacked bar; live query confirmed the valid empty state |
| 2026-07-15 | create | chart | 619 | Form Entry Duration And Time Issues | dataset 186 / F06 | active | table |
| 2026-07-15 | create | chart | 620 | Supervisor Reporting Coverage | dataset 187 / S01 | active | grouped bar; live chart-data query passed |
| 2026-07-15 | create | chart | 621 | Supervisor And Direct Progress Comparison | dataset 187 / S02 | active | table |
| 2026-07-15 | create | chart | 622 | Supervisor Report Ratio Difference | dataset 187 / S03 | active | accepted table presentation; no threshold coloring |
| 2026-07-15 | create | chart | 623 | Team Progress For Management Feedback | dataset 187 / S04 | active | table |
| 2026-07-15 | create | chart | 624 | Reported Management Outputs | dataset 187 / S05 | active | table |
| 2026-07-15 | create | chart | 625 | Larvicide Reported Quantities | dataset 188 / L01 | active | unit-safe table; live query returned 84 kg / 84,000 g opening totals |
| 2026-07-15 | create | chart | 626 | Larvicide Movement Reporting Context | dataset 188 / L02 | active | table; not inventory balance |
| 2026-07-15 | create | chart | 627 | Larvicide Reporting Diagnostics | dataset 188 / L03 | active | accepted diagnostic table |
| 2026-07-15 | create | chart | 628 | Entomology Visits And Detail Activity | dataset 191 / E01 | active | grouped bar |
| 2026-07-15 | create | chart | 629 | Entomology Positivity Measures | dataset 191 / E02 | active | grouped bar; phase/form retained; live chart-data query passed |
| 2026-07-15 | create | chart | 630 | Entomology Observation Summary | dataset 191 / E03 | active | table |
| 2026-07-15 | create | chart | 631 | Collected Adults And Habitat Observations | dataset 191 / E04 | active | grouped bar |
| 2026-07-15 | create | chart | 632 | Open Data Quality Issues | dataset 190 / Q01 | active | grouped bar |
| 2026-07-15 | create | chart | 633 | Data Quality Drill-Through | dataset 190 / Q02 | active | exact raw table with stable lineage; native raw-table query context finalized on 2026-07-17 without aggregation |
| 2026-07-15 | create/update | dashboard | 194 | LSM July 2026 - Daily Operations | charts 610–633 | deferred layout active | unpublished; eight native tabs; metadata/filter scopes validated; no manuals, notes, or placeholders; default-tab browser load pending |
| 2026-07-16 | update | virtual datasets | 185–191 | seven LSM datasets | checked `*_dashboard` management views | active | same IDs and metric grains; readable occupant first names added; logins and app-user UIDs retained as dataset-only fields |
| 2026-07-16 | update | charts | 610–633 | 24 LSM charts | datasets 185–191 | active | chart types and metrics unchanged; management tables use occupant first names; all charts carry global cross-filter metadata and emit-filter configuration |
| 2026-07-16 | update | dashboard | 194 | LSM July 2026 - Daily Operations | charts 610–633 | active | unpublished; owner `admin`; exactly Workday, Governorate, District, Operational Supervisor, and Team native filters; District and Team cascades validated |
| 2026-07-17 | update | virtual datasets | 185, 190 | submission status and data quality | checked dashboard compositions | active | dataset 185 adds field-work-only field-team identity; dataset 190 adds derived operational workday date; existing SQL, metrics, owners, and primary datetime columns retained |
| 2026-07-17 | targeted update | dashboard | 194 | LSM July 2026 - Daily Operations | live dashboard metadata | active | published; Workday targets 185–190, Operational Supervisor targets 185–191, and Team uses field-team semantics on 185–189; 24 charts and live layout preserved |
| 2026-07-17 | create | virtual dataset | 192 | `lsm_field_risk_response_workday` | `lsm_work.lsm_field_risk_response_workday_dashboard` | active | checked risk/response grain; complete metadata and reusable ratio/unit metrics |
| 2026-07-17 | create | virtual dataset | 193 | `lsm_field_intervention_category_workday` | `lsm_work.lsm_field_intervention_category_workday_dashboard` | active | thin distinct-detail category counts; excludes multiplicable direct/product measures |
| 2026-07-17 | create | virtual dataset | 194 | `lsm_campaign_pulse_workday` | `lsm_work.lsm_campaign_pulse_workday_dashboard` | active | denominator-preserving campaign progress and reporting pulse; complete metadata |
| 2026-07-17 | create | chart | 635 | Campaign Snapshot Target Progress | dataset 194 / O01 | active | native Big Number trend; daily `LAST_VALUE`; 14.80% then 30.10% reconciled |
| 2026-07-17 | create | chart | 636 | Snapshot Targets Reached | dataset 194 / O02 | active | native Big Number trend; 1,328 then 2,700 cumulative snapshot targets |
| 2026-07-17 | create | chart | 637 | Latest Workday Targets Worked | dataset 194 / O03 | active | native Big Number trend; 1,373 on Day 2 |
| 2026-07-17 | create | chart | 638 | Field Team Reporting Coverage | dataset 194 / O04 | active | native Big Number trend; ratio of reporting to configured field teams |
| 2026-07-17 | create | chart | 639 | Teams Covered By Supervisor Reports | dataset 194 / O05 | active | native Big Number trend; managed-team supervision-report coverage |
| 2026-07-17 | create | chart | 640 | Hours Since Latest Progress Report | dataset 194 / O06 | active | latest direct-field/supervisor submission creation time; no stale/fresh grade |
| 2026-07-17 | create | chart | 641 | Daily Output And Cumulative Progress | dataset 194 / O07 | active | native mixed time series; daily targets and cumulative ratio on separate axes |
| 2026-07-17 | create | chart | 642 | Team Workday Output Heatmap | dataset 194 / T01 | active | native `heatmap_v2`; team × workday distinct target output |
| 2026-07-17 | create | chart | 643 | Breeding Sources Inspected | dataset 192 / FR01 | active | source-type inspected-detail bar |
| 2026-07-17 | create | chart | 644 | Positivity By Breeding Source | dataset 192 / FR02 | active | ratio-of-sums positivity by source type |
| 2026-07-17 | create | chart | 645 | Positive Source Response Coverage | dataset 192 / FR03 | active | positive-with-response / positive details |
| 2026-07-17 | create | chart | 646 | Positive Sources By Supervisor And Type | dataset 192 / FR04 | active | native `heatmap_v2` |
| 2026-07-17 | create | chart | 647 | Intervention Categories By Workday | dataset 193 / FR05 | active | non-stacked multi-select distinct-detail category bars |
| 2026-07-17 | create | chart | 648 | Field-Applied Temphos (mL) | dataset 192 / FR06 | active | field-applied volume only; Day 1/2 values reconciled |
| 2026-07-17 | create | chart | 649 | Field-Applied Growth Regulator (g) | dataset 192 / FR07 | active | field-applied mass only; Day 1/2 values reconciled |
| 2026-07-17 | create | chart | 650 | Reported Supply Movements - Grams | dataset 188 / L04 | active | fixed gram base unit; 234,000 g opening at current refresh; not inventory balance |
| 2026-07-17 | create | chart | 651 | Reported Supply Movements - mL | dataset 188 / L05 | active zero state | fixed mL base unit; no current normalized mL movement rows |
| 2026-07-17 | update | chart | 621 | Supervisor And Direct Progress Comparison | dataset 187 / S02 | active | full-width supervisor/workday aggregate drill; source/direct measures separate; latest timestamps readable |
| 2026-07-17 | bounded migration | dashboard | 194 | LSM July 2026 - Daily Operations | 29 target charts / datasets 185–188, 190–194 | active | published; owner `admin`; seven deferred tabs; five role-safe native filters; metadata and sequential chart-data validation passed |
| 2026-07-17 | update | virtual datasets | 185, 187, 192–194 | LSM management datasets | checked existing grains | active | operational presentation labels; campaign/team coverage and remaining; intervention/community metrics; readable native-heatmap aliases; no duplicate serving view |
| 2026-07-17 | update | charts | 611, 617, 621, 623, 628, 635–649 | management-story retained charts | datasets 185–187, 191–194 | active | technical Snapshot/Direct/Detail/Response presentation removed; exact operational labels and query contexts checked |
| 2026-07-17 | create | chart | 661 | Larval Positivity Counts By Breeding Source | dataset 192 / FR08 | active | answered-result denominator and larval-positive numerator; saved query passed |
| 2026-07-17 | create | chart | 662 | Intervention Counts By Breeding Source | dataset 192 / FR09 | active | inspected/intervention/positive numerator-denominator counts; saved query passed |
| 2026-07-17 | create | chart | 663 | Product-Applied Inspections By Workday | dataset 192 / FR10 | active | Temphos and growth-regulator inspection counts; product quantities remain separate |
| 2026-07-17 | create | chart | 664 | Campaign Start Locations | dataset 194 / O08 | active | stable denominator; 8,971 at current refresh |
| 2026-07-17 | create | chart | 665 | Campaign Locations Remaining | dataset 194 / O09 | active | 7,643 then 6,271; no behind-target grade |
| 2026-07-17 | create | chart | 666 | Latest Operational Report Time | dataset 194 / O10 | active | exact field-team, supervisor, and latest operational submission-creation times |
| 2026-07-17 | create | chart | 667 | Supervisor-Reported Breeding-Source Management | dataset 187 / S06 | active | temporary/permanent/initiative/local-authority per-workday outputs; separate from field intervention types |
| 2026-07-17 | create | chart | 668 | Community Support Reported By Supervisor | dataset 187 / S07 | active | field teams, supporting community teams, and participants; saved query passed |
| 2026-07-17 | create | chart | 669 | Tires Collected By Supervisor | dataset 187 / S08 | active | supervisor-reported per-workday output; saved query passed |
| 2026-07-17 | bounded migration | dashboard | 194 | LSM July 2026 - Daily Operations | 38 target charts / datasets 185–188, 190–194 | active | published; owner `admin`; same seven deferred tabs and five role-safe native filters; no markdown; metadata and 29-chart sequential acceptance passed |
| 2026-07-17 | manual presentation update | dashboard | 194 | LSM July 2026 - Daily Operations | live layout | active | user increased `Latest Operational Report Time` to height 22; no chart/query/filter semantic change |
| 2026-07-17 | bounded scope repair | dashboard | 194 | LSM July 2026 - Daily Operations | native-filter metadata only | active | restored role-compatible chart/tab scopes after the UI layout save expanded them; `position_json`, all chart state, and O10 height 22 preserved; final validator passed |
| 2026-07-17 | create | virtual dataset | 195 | `lsm_breeding_source_size_detail` | `lsm_work.lsm_breeding_source_size_detail_dashboard` | active | one size-applicable production inspection; complete checked metadata; no area, volume, estimate, or large-source classification |
| 2026-07-17 | create | chart | 670 | Breeding Sources By Length And Width | dataset 195 / FR11 | active | native `heatmap_v2`; ordered categorical length × width bands; saved query returned eight populated cells in 440 ms |
| 2026-07-17 | bounded additive update | dashboard | 194 | LSM July 2026 - Daily Operations | chart 670 / dataset 195 | active | one full-width heatmap row added to the existing breeding-source tab; all prior layout/chart state and horizontal filter orientation preserved |
| 2026-07-17 | bounded filter repair | dashboard | 194 | LSM July 2026 - Daily Operations | five native filters | active | restored exact compatible dataset/chart/tab targets after the horizontal UI save; horizontal orientation, O10 height 22, layout, charts, cross-filter configuration, ownership, and publication preserved; 39-chart validator passed |
| 2026-07-18 | create/update | physical dataset | 200 | `lsm_field_event_fact` | `lsm_work.lsm_field_event_fact` | active | direct exact field root/inspection fact; owned by `admin`; 133 physical plus 2 calculated size-axis columns and 25 curated metrics; field output/risk/product/size charts attached |
| 2026-07-18 | create/update | physical dataset | 201 | `lsm_village_workday_status` | `lsm_work.lsm_village_workday_status` | active | single complete target management/export surface; owned by `admin`; 73 fully described columns and 35 curated metrics; no stored ratios; target/progress charts attached |
| 2026-07-18 | create | physical dataset | 202 | `lsm_field_intervention_selection` | `lsm_work.lsm_field_intervention_selection` | active | multi-select intervention bridge; owned by `admin`; 56 fully described columns including operational display label and 2 curated metrics; intervention-type workday chart attached |
| 2026-07-18 | bounded rebase | charts | 617, 643-649, 661-663, 670 | field output, risk, intervention, product, and size charts | physical datasets 200 and 202 | active | exact old-value preservation; direct sources include fresher accepted events; chart types, axes, labels, units, query contexts, cross-filter behavior, and live layout preserved; sequential queries passed in 154-366 ms |
| 2026-07-18 | bounded rebase | dashboard | 194 | LSM July 2026 - Daily Operations | native-filter dataset targets only | active | obsolete field dataset targets replaced by 200/202; horizontal orientation, chart/tab scopes, layout, publication, Arabic Raw Data tab, and manual table retained |
| 2026-07-18 | bounded rebase | charts | 635-638, 641-642, 664-665 | campaign and team target progress | physical dataset 201 | active | exact old-value preservation; latest observed workday keeps complete zero-state denominators; chart types, axes, labels, and units retained |
| 2026-07-18 | create | charts | 677-679 | target status, planned/actual workdays, and target results | physical dataset 201 / TP02-TP04 | active | stacked status bar, native heatmap, and full-width target table; common filters and cross-filtering; all saved queries passed in 209-476 ms |
| 2026-07-18 | bounded additive update | dashboard | 194 | LSM July 2026 - Daily Operations | charts 677-679 / dataset 201 | active/frozen | appended only to Team Progress; five horizontal native filters, prior layout, owners, Raw Data, and all other charts preserved; final 41-chart metadata validator passed |
| 2026-07-18 | create | dashboard | 197 | `LSM July 2026 - Campaign Performance` | physical datasets 200–202 | draft/unpublished | owners `admin` and `adel`; three deferred tabs; five horizontal common filters; no Markdown or CSS; dashboard 194 isolated |
| 2026-07-18 | create | chart | 696 | `CP01 · Campaign Locations Reached (%)` | dataset 201 / CP01 | draft | native gauge; fixed 0–100% range; distinct-target curated ratio |
| 2026-07-18 | create | chart | 697 | `CP02 · Campaign Locations Reached` | dataset 201 / CP02 | draft | native Big Number; latest observed Workday through `LAST_VALUE` |
| 2026-07-18 | create | chart | 698 | `CP03 · Campaign Locations Remaining` | dataset 201 / CP03 | draft | native Big Number; no pace grade |
| 2026-07-18 | create | chart | 699 | `CP04 · Field Team Reporting Coverage` | dataset 201 / CP04 | draft | native Big Number; reporting/configured ratio |
| 2026-07-18 | create | chart | 700 | `CP05 · Daily Locations Reached And Campaign Progress` | dataset 201 / CP05 | draft | mixed time series; daily counts and cumulative percentage on separate axes |
| 2026-07-18 | create | chart | 701 | `CP06 · Target Reporting Status By Workday` | dataset 201 / CP06 | draft | stacked absolute status counts by observed Workday |
| 2026-07-18 | create | chart | 702 | `RA01 · Breeding Source Risk And Intervention` | dataset 200 / RA01 | draft | native bubble; positivity × intervention coverage; inspection-count size; receive-only |
| 2026-07-18 | create | chart | 703 | `RA02 · Breeding Sources By Length And Width` | dataset 200 / RA02 | draft | native heatmap; size-applicable categorical bands; receive-only |
| 2026-07-18 | create | chart | 704 | `RA03 · Intervention Types By Workday` | dataset 202 / RA03 | draft | native heatmap; non-exclusive intervention selections; receive-only |
| 2026-07-18 | create | chart | 705 | `RA04 · Field-Applied Larvicide By Workday` | dataset 200 / RA04 | draft | mixed time series; Temphos mL and growth-regulator g on separate axes |
| 2026-07-18 | create | chart | 706 | `RS01 · Supervisor Progress And Team Reporting` | dataset 201 / RS01 | draft | grouped horizontal progress/reporting comparison |
| 2026-07-18 | create | chart | 707 | `RS02 · Team Progress In Selected Scope` | dataset 201 / RS02 | draft | lowest-15 horizontal team comparison before Supervisor selection |
| 2026-07-18 | create | chart | 708 | `RS03 · Governorate Campaign Progress` | dataset 201 / RS03 | draft | horizontal campaign-progress comparison |
| 2026-07-18 | create | chart | 709 | `RS04 · District Campaign Progress` | dataset 201 / RS04 | draft | lowest-25 horizontal district comparison before Governorate selection |
| 2026-07-18 | create | chart | 710 | `RS05 · Planned And Actual Workdays` | dataset 201 / RS05 | draft | native planned × actual Workday heatmap; receive-only |
| 2026-07-18 | create | chart | 711 | `RS06 · Target Reporting And Field Results` | dataset 201 / RS06 | draft | only permanent table; full width; 100-row server pages; full-population filtered export limit |
| 2026-07-19 | update | virtual datasets | 200–202 | LSM field-management datasets | minimal `SELECT *` from the three materialized owners | active | IDs preserved; 135/74/57 columns and 26/39/2 curated metrics; all prior and user-created saved queries execute sequentially |
| 2026-07-19 | create | chart | 720 | `TL01 · Target Location Summary` | virtual dataset 201 | unattached | one row per target UID; observed-Workday default; server pagination, cross-filtering, and grouped export; user placement pending |
| 2026-07-19 | create | chart | 721 | `AR01 · Assignment Responsibility Summary` | virtual dataset 201 | unattached | one row per assignment UID; responsibility, planned day, reporting and field outputs; user placement pending |
| 2026-07-19 | create | virtual dataset | 204 | `lsm_supervision_event_fact` | `SELECT * FROM lsm_work.lsm_supervision_event_fact` | active/unattached | owned by `admin`; 89 described columns; 12 curated submitted-entry metrics; submitting-assignment organization unit and governorate exposed as source context; selected-team target geography absent; zero charts and no dashboard mutation |
| 2026-07-19 | create | virtual dataset | 205 | `lsm_field_observation_location_map` | production inspection rows from `lsm_work.lsm_field_event_fact` plus `ref_core.platform_org_unit_point` | active/unattached | one mapped inspection event; 36 physical columns; 5 curated metrics; target-location coordinates do not represent individual breeding-source GPS |
| 2026-07-19 | create | virtual dataset | 206 | `lsm_intervention_location_map` | `lsm_work.lsm_field_intervention_selection` plus `ref_core.platform_org_unit_point` | active/unattached | one inspection/intervention selection; 31 physical plus 1 calculated column; 3 curated metrics; no inspection quantities copied |
| 2026-07-19 | create | chart | 727 | `LM01 · Intervention Types By Target Location` | virtual dataset 206 | draft/unattached | Deck.gl Scatter; intervention category color and selection-count point size; OpenStreetMap base; receive-only |
| 2026-07-19 | create | chart | 728 | `LM02 · Submitted Breeding-Source Size Bands By Target Location` | virtual dataset 205 | draft/unattached | Deck.gl Scatter; submitted length-band color, width/depth tooltip and filtering; no inferred area, volume, or large-source class; OpenStreetMap base; receive-only |
| 2026-07-19 | create | chart | 729 | `LM03 · Breeding-Source-Type Concentration Across Target Locations` | virtual dataset 205 | draft/unattached | flat Deck.gl Hex; inspection-count weight; Breeding Source Type intended as a filter; OpenStreetMap base; receive-only |
| 2026-07-19 | update | virtual dataset | 205 | `lsm_field_observation_location_map` | Superset calculated metadata over the unchanged virtual SQL | active/unattached | one mutually exclusive large-source screening category derived from submitted size bands; review aid only, not an equipment requirement |
| 2026-07-19 | update | chart | 728 | `LM02 · Potential Large-Source Review By Target Location` | virtual dataset 205 | draft/unattached | Deck.gl Scatter; four-class screening color, exact submitted bands retained in tooltip; OpenStreetMap base; receive-only |
| 2026-07-19 | update | chart | 729 | `LM03 · Breeding-Source-Type Concentration Across Target Locations` | virtual dataset 205 | draft/unattached | flat Deck.gl Hex with 5-km cells; source type remains a filter and is removed from the aggregated-cell tooltip; receive-only |
| 2026-07-20 | update | virtual dataset | 205 | `lsm_field_observation_location_map` | Superset calculated metadata over unchanged virtual SQL | active/unattached | English/Arabic screening categories and rules; categories filterable, glossary rules groupable but not redundant filters |
| 2026-07-20 | create | chart | 734 | `LM04 · Potential Large-Source Screening Guide And Counts` | virtual dataset 205 | draft/unattached | four-row bilingual table; distinct mapped inspections and target locations; no misleading location total; emits safe category cross-filter |
| 2026-07-20 | create | chart | 735 | `LM05 · Potential Large-Source Inspection Share` | virtual dataset 205 | draft/unattached | inspection-only donut with category, count, and percentage labels; emits safe category cross-filter |
