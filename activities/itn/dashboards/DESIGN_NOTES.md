# ITN design notes: findings for the design pass (roadmap W4)

Findings that belong to presentation, noted when they turn up so the design pass starts from them. Each line points
to its evidence; the rules stay in the [contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md), the figures in the
provenance. The design pass can run on past campaigns' data and be reviewed at go-live (owner, 2026-11-26). Take an
item when the design reaches it; delete it once the design has settled it.

## Overall

- The drafts copy the legacy campaign reports. In other activities, management rejected the first designs and the
  dashboards were reshaped completely: design with the stakeholders, management included (roadmap W4).
- Management expects reporting that opens from the important figures down to the detail, across warehouse, district,
  governorate, team, village and household, with levels filtering each other (owner, 2026-12-14; roadmap W3, W4).
- Hover descriptions on every column and metric are approved; they come from
  [inputs/itn_column_descriptions.csv](../inputs/itn_column_descriptions.csv) and stay in any design (owner,
  2026-11-25).
- Test data for the design: the review copy (past campaigns on the 2026 route, phase 1 on its fourth day) and Dec 2024
  replayed on its own configuration, a finished campaign with all three stock forms.

## Households and duplicate pairs

- The checks differ widely in strength: same card and name, or same name with the same people and nets, are strong;
  the same name alone is weak ([itn014](../provenance/itn014_household_matching_2026-11-25.md)). Rank by strength
  rather than listing every flag alike.
- A duplicate pair can belong to two officers (side B rows): count pairs, not rows, and show both households side by
  side.

- "Father and son split" marks 17% of households on the review copy, about as many as all other checks together. At that rate it
  is a property of the area, not a thing to check; show it as a rate or drop it from the list
  ([itn021](../provenance/itn021_readiness_run_2026-12-14.md)).

## Teams and supervisors

- Supervisors' yes/no answers are 93% to 99.7% yes: never show them as a score. Compare teams within a district, and
  show the parts (reporting, progress, data quality, stock), not one number
  ([itn022](../provenance/itn022_team_supervisor_assessment_2026-12-14.md)).

## Stock

- A day with only one side recorded is normal for about a day: in Dec 2024 the two sides came a median 13 hours apart,
  more than 24 hours on a third of team days ([itn015](../provenance/itn015_past_stock_records_2026-11-25.md)). Show it
  as pending, not as a problem.
- A stock view per phase: opening counts, inflows from other parties, transfers out, issues to teams and returns,
  against planned nets. Dec 2024 phase 3 opened with more nets than its plan ([itn015](../provenance/itn015_past_stock_records_2026-11-25.md)).
- A warehouse can hold two or three supervisors' piles: show piles per supervisor within a warehouse ([itn015](../provenance/itn015_past_stock_records_2026-11-25.md)).
- Supervisor report gaps by type (issued, distributed, remaining) rather than one mismatch: in Dec 2024 issued agreed
  far more often than remaining ([itn015](../provenance/itn015_past_stock_records_2026-11-25.md)).
- Returns before a team's last day are possible exceptions, not errors (contract, Issues and returns).
- Most bale scans carry an SSCC, which names one bale; product-and-batch scans name none. Worth a field instruction:
  scan the bale's SSCC label ([itn015](../provenance/itn015_past_stock_records_2026-11-25.md)).

## Planning

- Exclusion impact (D3): cuts concentrate in some phase 2 and 3 districts, up to 96% of a locality's households; show
  the largest cuts beside the route plan and DataRun's list ([itn016](../provenance/itn016_locality_lineage_2026-11-26.md)).
- Locality lineage: a 2026 locality's past campaigns (plan, recorded, kept) beside its 2026 plan, list and progress;
  and per district, the past localities the route left out, with their households ([itn016](../provenance/itn016_locality_lineage_2026-11-26.md)).

## Deck and workbooks

- The deck's slide design is provisional, its numbers are not. The workbooks keep the operation room's Excel format.
- Lines that mix Arabic, English and numbers come out in a confusing order on the slides (behind plan, team pace): give
  each language its own line.
- The overview workbook cuts long district names when printed.

## From past campaigns

- The historical insights pass (roadmap D4): history per locality, pace, name and list-matching issues, data entry by
  user as codes. It reaches the design through the model, as context for each view.
