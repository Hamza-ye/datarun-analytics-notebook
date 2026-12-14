# LSM July 2026 Dashboard User Guide

Use this guide with `LSM July 2026 - Daily Operations`. It explains the
operational meaning of unfamiliar labels; it does not redefine the metrics or
set performance thresholds.

Written for dashboard `194` as accepted on 2026-07-17. That dashboard has since
been stopped; the meanings of the labels still hold for the data.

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
| `Campaign Start Locations` | Number of locations in the fixed target list accepted at campaign start. This is the denominator for headline progress. |
| `Campaign Locations Reached` | Campaign-start locations with at least one accepted field-work record by the displayed workday. It does not claim that every breeding source inside the location was covered. |
| `Campaign Locations Remaining` | Campaign-start locations not yet reached. It is not a behind-schedule classification. |
| `Campaign Locations Reached (%)` | Locations reached divided by campaign-start locations for the latest displayed workday. |
| `Latest Workday Locations Reached` | Distinct locations reached during the latest observed workday, or the selected `Workday`; not a cumulative total. |
| `Field Team Reporting Coverage` | Field teams with an accepted field-work report divided by configured field teams. This measures reporting visibility, not performance quality. |
| `Teams Covered By Supervisor Reports` | Field teams included in a supervisor report divided by configured field teams. It does not replace field-team reporting. |
| `Hours Since Latest Progress Report` | Elapsed hours since the newest field-team or supervisor report in scope. No stale/fresh threshold is applied. |
| `Latest Operational Report Time` | Exact creation times of the latest field-team report, supervisor report, and latest of either source. |
| `Daily Locations Reached And Campaign Progress` | Bars show daily locations reached; the line shows cumulative campaign progress. The axes are separate. |
| `Reporting Teams By Form And Workday` | Configured and reporting teams for the field-team, supervisor, and larvicide-movement forms on each workday. Missing reporting is visibility, not a performance grade. |

### Supervisor Progress

| Visual | Meaning |
| --- | --- |
| `Supervisor Reporting Coverage` | Expected, reported, and missing managed field teams for each supervisor and workday. |
| `Supervisor-Reported Breeding-Source Management` | Per-workday temporary, permanent, community-initiative, and local-authority source-management totals reported by supervisors. These are separate from inspection-level intervention types. |
| `Community Support Reported By Supervisor` | Field teams reporting community support, supporting community teams, and community participants. |
| `Tires Collected By Supervisor` | Tires collected during the workday as reported by supervisors. |
| `Supervisor Report And Field Team Progress` | Supervisor-reported coverage and field-team progress shown side by side at supervisor/workday level. The sources remain separate. |

### Team Progress

| Visual | Meaning |
| --- | --- |
| `Locations Reached By Team And Workday` | Distinct daily locations reached by each field team. Colour intensity is the count, not a performance grade. |
| `Field Workload And Reported Outputs` | Breeding-source inspections and field-team reported outputs by workday. Inspection records and the source total entered by the team remain separate measures. |
| `Team Progress For Management Feedback` | Full-width team drill showing campaign-start, reached, remaining and percentage, field-team reports and inspections, latest field-team/supervisor reports, and reconciliation context. No behind-target label is manufactured. |

### Breeding Sources And Field Interventions

| Visual | Meaning |
| --- | --- |
| `Breeding Sources Inspected` | Breeding-source inspection records by source type; not necessarily households or villages. |
| `Breeding Sources By Length And Width` | Inspection records by the categorical length and width bands selected in the form. The bands are not exact measurements and the chart does not calculate area, volume, or a “large source” class. Household water-storage containers and tires are absent only because their form branches do not ask these size questions; they remain in the other breeding-source visuals. |
| `Positive Sources By Supervisor And Type` | Larval-positive inspections by supervisor and breeding-source type. |
| `Positivity By Breeding Source` | Larval-positive inspections divided by inspections with a recorded larval result. |
| `Larval Positivity Counts By Breeding Source` | Shows the answered-result denominator and larval-positive numerator used by the positivity percentage. |
| `Positive Sources With Intervention (%)` | Larval-positive inspections with an intervention divided by all larval-positive inspections; operational coverage, not epidemiological impact. |
| `Intervention Counts By Breeding Source` | Shows inspected, intervention-recorded, larval-positive, and positive-with-intervention counts beside the ratio. |
| `Intervention Types By Workday` | Inspection counts for Temporary Source Management (Drainage), Permanent Source Management (Filling/Removal), and Larvicide Application. One inspection may contain more than one type. |
| `Product-Applied Inspections By Workday` | Comparable counts of inspections recording Temphos or growth-regulator application; not the product quantities. |
| `Field-Applied Temphos (mL)` | Field-applied Temphos volume in millilitres. |
| `Field-Applied Growth Regulator (g)` | Field-applied growth-regulator mass in grams. |

### Entomology Signals

| Visual | Meaning |
| --- | --- |
| `Entomology Visits And Observations` | Surveillance visits, habitat observations, and adult-mosquito observations with phase, form, and collection context. |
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
| `Data Quality Drill-Through` | Affected source records with operational role, form, dates, responsibility, target, identifiers, value, and source lineage. |

## Common Filters And Dimensions

| Term | Meaning |
| --- | --- |
| `Workday` | Operational calendar day derived from the campaign start date and the workday selected by the team in the form. It is not the submission time. |
| `Governorate` / `District` | Geography of the assigned or observed target. These are location dimensions, not responsibility dimensions. |
| `Operational Supervisor` | The supervisor responsible for the operational group of field teams. The readable value uses current occupant first names plus a stable team code. |
| `Team` / `Field Team` | The field team responsible for field work or selected in an applicable supervisor/movement record. It does not mean the supervisor's reporting persona. |
| `Reporting Team` | The team/persona that submitted a form. It normally aligns with the operational role but is retained separately where the source requires it. |
| `Target` | An assigned operational location or organizational target. It is not a daily quota. |
| `Station` | Entomology collection station or observation location where that form uses a station rather than a field target. |
| `Form` | The operational form family that produced the submission. |
| `Phase` | Explicit entomology period, such as pre-campaign or during campaign. It is not inferred as an intervention effect. |
| `Surveillance Type`, `Mode`, `Method` | The collection context required to compare compatible entomology observations. |
| `Breeding Source Type` | Resolved category of mosquito breeding source recorded in the field inspection. |

## Progress And Reporting Terms

| Term | Meaning |
| --- | --- |
| `Campaign Start Target List` | Fixed target-location list accepted at campaign start. It is the stable denominator for headline progress. |
| `Current Target List` | Current active target assignment at the latest rebuild. Later additions or removals do not silently change the campaign-start denominator. |
| `Daily Locations Reached` | Distinct locations with accepted field-team work during one workday. |
| `Campaign Locations Reached` | Distinct campaign-start locations reached at least once up to the displayed workday. Do not add this value across days. |
| `Campaign Locations Reached (%)` | Campaign locations reached divided by campaign-start locations for one displayed workday. |
| `Campaign Locations Remaining` | Campaign-start locations not yet reached; not a judgement of pace. |
| `Configured` / `Expected Teams` | Teams currently expected in the displayed operational scope. |
| `Observed` / `Reporting Teams` | Teams with applicable production reporting in the displayed scope. |
| `Not Yet Observed` | Configured team/workday with no applicable production observation. It does not by itself mean late, inactive, or poor performance. |
| `Reporting Coverage` | Reporting teams divided by expected/configured teams. It measures visibility of reports. |
| `Expected Managed Teams` | Current field teams assigned to an operational supervisor. |
| `Reported Managed Teams` | Expected managed teams for which a supervisor report is present. |
| `Missing Managed Teams` | Expected managed teams without a supervisor report in the displayed workday. A field-team report may still exist. |
| `Source-Reported Covered Ratio` | Cumulative coverage ratio entered in the supervisor form. |
| `Derived Covered Ratio` | Covered divided by covered plus remaining, calculated from supervisor-reported components. |
| `Field Team Progress` | Progress calculated from field-team work forms, not from the supervisor report. |
| `Production Submission` | Submission accepted as official operational evidence under the form-family date rules. |

## Inspection And Intervention Terms

| Term | Meaning |
| --- | --- |
| `Breeding-Source Inspection` | One recorded inspection of a breeding source. It is not automatically one household, village, or the total source count entered by the team. |
| `Reported Breeding Sources` | Numeric total entered by the field team, kept separate from inspection records. |
| `Length Band` / `Width Band` / `Depth Band` | Categorical range selected in the form, such as under 1 m, 1–10 m, or over 10 m; not an exact measurement. |
| `Inspection With Larval Result` | Inspection with an applicable recorded answer to larval presence; the positivity denominator. |
| `Larval-Positive Inspection` | Inspection recording larval presence. |
| `Larval Positivity (%)` | Larval-positive inspections divided by inspections with a larval result; calculated from summed counts. |
| `Intervention Type` | Selected field option: temporary management by drainage, permanent management by filling/removal, or larvicide application. One inspection may select several types. |
| `Intervention Recorded` | Inspection with a selected intervention type or a positive Temphos/growth-regulator quantity. This is broader than Intervention Type Selected. |
| `Positive Inspection With Intervention` | Larval-positive inspection with a recorded intervention. |
| `Positive Sources With Intervention (%)` | Positive inspections with intervention divided by all larval-positive inspections. |
| `Temphos (mL)` | Field-applied Temphos volume in millilitres. |
| `Growth Regulator (g)` | Field-applied growth-regulator mass in grams. It must not be combined with mL. |

## Entomology Terms

| Term | Meaning |
| --- | --- |
| `Entomology Visit` | One compatible surveillance visit represented by the relevant form context. |
| `Habitat Positivity Ratio` | Positive indoor habitats divided by explored indoor habitats in compatible groups. |
| `Entomology Larval Positivity Ratio` | Larval-positive outdoor observations divided by applicable outdoor observations with a larval-presence result. |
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
| `Movement Record` | One recorded larvicide movement row. |
| `Team Not Applicable` | Expected state for supervisor-level opening/closing rows, not a missing-team error. |

## Time, Quality, And Lineage Terms

| Term | Meaning |
| --- | --- |
| `Source Date` | Operational date recorded by the form or source event, used where applicable to classify and place the observation. |
| `Submission Created` | Time the submission was created in DataRun. This drives reporting recency when specified. |
| `Form Start` / `Form Finish` | Times the user started and finished form entry. They are not the campaign workday. |
| `Latest Field Team Report` | Most recent field-team report creation time in scope. |
| `Latest Supervisor Report` | Most recent supervision submission creation time in scope. |
| `Valid` | No visible issue was detected for the displayed analytical row under current checks. |
| `Valid With Warning` | The row remains usable, but one or more diagnostic conditions should be reviewed. |
| `Unresolved` | A required reference, classification, or value could not be resolved safely; the evidence remains visible. |
| `Issue Family` / `Issue Code` | Broad issue category and its precise machine-stable identifier. |
| `Issue Severity` | Investigation severity such as warning or unresolved. It is not a performance grade. |
| `Affected Submission` / `Affected Source Record` | Submission or source record linked to visible issue rows. |
| `Lineage Type` / `Lineage Key` | Type and stable identifier used to trace an issue back to the affected source record. |
| `Production Classification` | Whether a row qualifies as official production under the form-family date and activity rules. |
| `Zero` | A configured expected row exists and its observed count is zero. |
| Blank / `NULL` | The value is not applicable, was not recorded, or cannot be calculated from the available inputs. It is not automatically zero. |
| No data | No row matches the current filter and chart-specific scope. Clear filters and check whether the dimension applies to that tab. |

Airbyte sync columns and event/tall transformation timestamps are technical
pipeline metadata. They are intentionally not used as operational time,
freshness, ordering, or tie-breakers in this dashboard.
