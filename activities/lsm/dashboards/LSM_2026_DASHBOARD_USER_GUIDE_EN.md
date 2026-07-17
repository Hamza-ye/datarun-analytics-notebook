# LSM July 2026 Dashboard User Guide

Use this guide with `LSM July 2026 - Daily Operations`. It explains the
operational meaning of unfamiliar labels; it does not redefine the metrics or
set performance thresholds.

Applies to published dashboard `194`, accepted on 2026-07-17.

## Read The Dashboard First

- With no `Workday` selected, the overview is campaign-to-date through the
  latest completed data refresh.
- `Governorate` and `District` describe where work happened.
- `Operational Supervisor` and `Team` describe responsibility. Selecting a
  supervisor narrows the available field teams.
- A filter affects only visuals that possess that same operational dimension.
  Entomology, for example, has no campaign `Workday` or field-team attribution.
- A chart or table selection can filter compatible visuals. Clear the
  cross-filter selection when returning to the full scope.
- Zero, blank, and no-data are different. See the glossary before interpreting
  an empty cell or chart.

## What Each Visual Means

### Campaign Overview

| Visual | Meaning |
| --- | --- |
| `Campaign Snapshot Target Progress` | Cumulative distinct go-live targets reached divided by the fixed go-live target scope, through the latest displayed workday. |
| `Snapshot Targets Reached` | Number of distinct targets from the fixed go-live scope that have been worked at least once by the displayed workday. |
| `Latest Workday Targets Worked` | Distinct targets worked during the latest observed workday, or the selected `Workday`. It is daily output, not a cumulative total. |
| `Field Team Reporting Coverage` | Field teams with direct production reporting divided by currently configured field teams. This measures reporting visibility, not performance quality. |
| `Teams Covered By Supervisor Reports` | Field teams included in a supervisor report divided by currently configured field teams. It does not prove that all direct field work was completed. |
| `Hours Since Latest Progress Report` | Elapsed hours since the newest direct-field or supervisor submission in the displayed scope, using submission creation time. No stale/fresh threshold is applied. |
| `Daily Output And Cumulative Progress` | Bars show daily distinct targets; the line shows cumulative snapshot progress. The two series use different axes and must not be added together. |
| `Configured And Observed Team-Workdays` | Compares expected team/workday reporting rows with those that have an observed production submission. A not-yet-observed row is not automatically late. |

### Supervisor Progress

| Visual | Meaning |
| --- | --- |
| `Supervisor Reporting Coverage` | Expected, reported, and missing managed field teams for each supervisor and workday. |
| `Supervisor And Direct Progress Comparison` | Supervisor-reported coverage and direct field evidence shown side by side at supervisor/workday level. The two sources are intentionally not blended into one score. |

### Team Progress

| Visual | Meaning |
| --- | --- |
| `Team Workday Output Heatmap` | Distinct daily targets by field team and workday. Colour intensity represents the displayed count, not a performance grade. |
| `Field Workload And Reported Outputs` | Direct field submissions and recorded field-output measures by workday. Detail events and source-reported habitat totals remain separate measures. |
| `Team Progress For Management Feedback` | Team-level drill-down combining direct progress, supervisor-report availability, latest operational report times, and visible reconciliation or quality context. |

### Field Risk And Larvicide Response

| Visual | Meaning |
| --- | --- |
| `Breeding Sources Inspected` | Recorded breeding-source detail events by resolved source type. It is not necessarily a count of households or villages. |
| `Positivity By Breeding Source` | Larval-positive details divided by details where larval presence had an applicable recorded answer, for each source type. |
| `Positive Source Response Coverage` | Larval-positive details with a reported intervention or positive product application divided by all larval-positive details. It measures recorded operational response, not epidemiological impact. |
| `Positive Sources By Supervisor And Type` | Heatmap of larval-positive details by supervisor and breeding-source type. |
| `Intervention Categories By Workday` | Distinct details reporting each intervention category. A detail may contain more than one category, so category counts are not parts of a single 100% total. |
| `Field-Applied Temphos (mL)` | Temphos quantity reported on field-work details, expressed only in millilitres. |
| `Field-Applied Growth Regulator (g)` | Growth-regulator quantity reported on field-work details, expressed only in grams. |

### Entomology Signals

| Visual | Meaning |
| --- | --- |
| `Entomology Visits And Detail Activity` | Surveillance visits and related indoor/outdoor observation activity, retaining phase, form, and collection context. |
| `Entomology Positivity Measures` | Habitat, larval, and adult positivity measures. Each uses its own applicable numerator and denominator; the measures are not interchangeable. |
| `Collected Adults And Habitat Observations` | Adult mosquito collections and habitat observations within compatible surveillance method and mode. |
| `Entomology Observation Summary` | Investigation table retaining phase, form, method/mode, station or target, counts, samples, density, species, and quality context. Observed differences do not prove campaign impact. |

### Larvicide Supply And Movements

| Visual | Meaning |
| --- | --- |
| `Reported Supply Movements - Grams` | Reported opening, closing, and movement quantities converted to grams for compatible products. It is not a reconciled inventory balance. |
| `Reported Supply Movements - mL` | The same reported movement view for quantities converted to millilitres. An empty chart means no compatible mL movement is currently reported in scope. |
| `Larvicide Movement Reporting Context` | Drill-down by supervisor, applicable field team, workday, product, submitted unit, normalized unit, movement, quantities, and quality context. |

### Data Quality And Lineage

| Visual | Meaning |
| --- | --- |
| `Open Data Quality Issues` | Counts of visible issue families and codes. Issues remain visible for investigation and are not converted into a team performance score. |
| `Data Quality Drill-Through` | Raw issue detail with operational role, form, dates, responsibility, target, submission/detail identifiers, affected value, and source lineage. |

## Common Filters And Dimensions

| Term | Meaning |
| --- | --- |
| `Workday` | Operational calendar day derived from the campaign start date and the workday selected by the team in the form. It is not the submission time. |
| `Governorate` / `District` | Geography of the assigned or observed target. These are location dimensions, not responsibility dimensions. |
| `Operational Supervisor` | The supervisor responsible for the operational group of field teams. The readable value uses current occupant first names plus a stable team code. |
| `Team` / `Field Team` | The field team responsible for direct work or selected in an applicable supervisor/movement record. It does not mean the supervisor's reporting persona. |
| `Reporting Team` | The team/persona that submitted a form. It normally aligns with the operational role but is retained separately where the source requires it. |
| `Target` | An assigned operational location or organizational target. It is not a daily quota. |
| `Station` | Entomology collection station or observation location where that form uses a station rather than a field target. |
| `Form` | The operational form family that produced the submission. |
| `Phase` | Explicit entomology period, such as pre-campaign or during campaign. It is not inferred as an intervention effect. |
| `Surveillance Type`, `Mode`, `Method` | The collection context required to compare compatible entomology observations. |
| `Breeding Source Type` | Resolved category of mosquito breeding source recorded on the field detail. |

## Progress And Reporting Terms

| Term | Meaning |
| --- | --- |
| `Go-Live Snapshot` / `Snapshot Target Scope` | Fixed list of campaign targets captured at go-live. It is the stable denominator for headline progress. |
| `Live Target Scope` | Current active target assignment at the latest rebuild. It may change after go-live and is shown as context, not substituted into the headline denominator. |
| `Daily Targets Worked` | Distinct targets with direct field evidence during one workday. |
| `Cumulative Snapshot Targets` | Distinct go-live snapshot targets worked at least once up to and including the displayed workday. Do not add this value across days. |
| `Snapshot Progress Ratio` | Cumulative snapshot targets divided by the fixed go-live target scope for one displayed workday. |
| `Configured` / `Expected Teams` | Teams currently expected in the displayed operational scope. |
| `Observed` / `Reporting Teams` | Teams with applicable production reporting in the displayed scope. |
| `Not Yet Observed` | Configured team/workday with no applicable production observation. It does not by itself mean late, inactive, or poor performance. |
| `Reporting Coverage` | Reporting teams divided by expected/configured teams. It measures visibility of reports. |
| `Expected Managed Teams` | Current field teams assigned to an operational supervisor. |
| `Reported Managed Teams` | Expected managed teams for which a supervisor report is present. |
| `Missing Managed Teams` | Expected managed teams without a supervisor report in the displayed workday. Direct field work may still exist. |
| `Source-Reported Covered Ratio` | Cumulative coverage ratio entered in the supervisor form. |
| `Derived Covered Ratio` | Covered divided by covered plus remaining, calculated from supervisor-reported components. |
| `Direct Snapshot Progress` | Progress calculated from direct field submissions, not from the supervisor report. |
| `Production Submission` | Submission accepted as official operational evidence under the form-family date rules. |

## Field Risk And Response Terms

| Term | Meaning |
| --- | --- |
| `Detail` / `Inspected Detail` | One recorded breeding-source detail event. It is the analytical observation unit, not automatically one household, village, or habitat count. |
| `Reported Breeding Habitats` | Numeric habitat total entered by the field team. It is kept separate from the number of detail events. |
| `Larval Presence Answered` | Detail where the larval-presence question was applicable and had a recorded answer. This is the positivity denominator. |
| `Larval Positive Detail` | Answered applicable detail recording larval presence. |
| `Larval Positivity Ratio` | Larval-positive details divided by applicable answered details. Ratios are calculated from summed numerators and denominators, not by averaging row percentages. |
| `Response Reported` | Detail with at least one intervention category or a positive Temphos/growth-regulator quantity. |
| `Positive With Response` | Larval-positive detail that also has a reported response. |
| `Positive Response Coverage` | Positive details with a reported response divided by all larval-positive details. |
| `Intervention Category` | Recorded type of field response. One detail may report several categories. |
| `Temphos (mL)` | Field-applied Temphos volume in millilitres. |
| `Growth Regulator (g)` | Field-applied growth-regulator mass in grams. It must not be combined with mL. |

## Entomology Terms

| Term | Meaning |
| --- | --- |
| `Entomology Visit` | One compatible surveillance visit represented by the relevant form context. |
| `Habitat Positivity Ratio` | Positive indoor habitats divided by explored indoor habitats in compatible groups. |
| `Entomology Larval Positivity Ratio` | Larval-positive outdoor details divided by applicable outdoor details with an answered larval-presence value. |
| `Adult Positivity Ratio` | Indoor visits recording adult mosquitoes divided by visits with an answered adult-presence value. |
| `Adult Mosquitoes Collected` | Reported number of adult mosquitoes collected in the displayed compatible method/mode. |
| `Density` / `Species` | Reported entomological observation attributes; interpretation must retain collection method, mode, phase, and location context. |

## Larvicide Movement Terms

| Term | Meaning |
| --- | --- |
| `Opening` / `Closing` | Supervisor-level reported product position at opening or closing. No field team is expected on these rows. |
| `Journal` | Team-directed movement record containing applicable delivered, consumed, and remaining values. |
| `Returned` | Quantity reported as returned from an applicable selected field team. |
| `Delivered`, `Consumed`, `Remaining` | Separate reported journal components. The dashboard does not infer an inventory equation from them. |
| `Native Unit` / `Native Quantity` | Unit and value submitted in the form, such as kg, gram, litre, or mL. |
| `Base Unit` / `Normalized Quantity` | Accepted product-specific conversion used for safe aggregation: Limitor to grams and Temphos to millilitres. Grams and mL remain separate. |
| `Movement Detail` | One recorded larvicide movement detail row. |
| `Team Not Applicable` | Expected state for supervisor-level opening/closing rows, not a missing-team error. |

## Time, Quality, And Lineage Terms

| Term | Meaning |
| --- | --- |
| `Source Date` | Operational date recorded by the form or source event, used where applicable to classify and place the observation. |
| `Submission Created` | Time the submission was created in DataRun. This drives reporting recency when specified. |
| `Form Start` / `Form Finish` | Times the user started and finished form entry. They are not the campaign workday. |
| `Latest Direct Field Report` | Most recent direct-field submission creation time in scope. |
| `Latest Supervisor Report` | Most recent supervision submission creation time in scope. |
| `Valid` | No visible issue was detected for the displayed analytical row under current checks. |
| `Valid With Warning` | The row remains usable, but one or more diagnostic conditions should be reviewed. |
| `Unresolved` | A required reference, classification, or value could not be resolved safely; the evidence remains visible. |
| `Issue Family` / `Issue Code` | Broad issue category and its precise machine-stable identifier. |
| `Issue Severity` | Investigation severity such as warning or unresolved. It is not a performance grade. |
| `Affected Submission` / `Affected Detail` | Distinct submission or detail event linked to visible issue rows. |
| `Lineage Type` / `Lineage Key` | Type and stable identifier used to trace an issue back to the affected source record. |
| `Production Classification` | Whether a row qualifies as official production under the form-family date and activity rules. |
| `Zero` | A configured expected row exists and its observed count is zero. |
| Blank / `NULL` | The value is not applicable, was not recorded, or cannot be calculated from the available inputs. It is not automatically zero. |
| No data | No row matches the current filter and chart-specific scope. Clear filters and check whether the dimension applies to that tab. |

Airbyte sync columns and event/tall transformation timestamps are technical
pipeline metadata. They are intentionally not used as operational time,
freshness, ordering, or tie-breakers in this dashboard.
