# LSM Breeding-Source Size Dashboard Completion

Date: 2026-07-17

## Accepted Scope

Step 17 is complete. The management addition is one categorical heatmap,
`Breeding Sources By Length And Width`, over one size-applicable production
breeding-source inspection per serving row. It does not calculate area,
volume, estimated size, or a large-source classification.

Household water-storage containers and tires remain in the existing
breeding-source visuals. They are absent from this heatmap only because their
active form branches do not ask the length, width, and depth questions.

The daily field-export request remains a separate future slice. It requires
operations to define `large` and clarify intervention follow-up date and
executing-party meaning. Behind/on-track also remains outside this slice.

## Database Acceptance

The remote sequential refresh completed before final acceptance. The optimized
rollback-only management check passed against a transaction-local snapshot of
2,574 production inspection rows.

The size materialization contained 2,196 unique applicable inspections and
conserved all 2,196 applicable source rows. It resolved three length, three
width, and three depth bands. The accepted length-by-width cells were:

| length band | width band | inspections |
| --- | --- | ---: |
| Under 1 m | Under 1 m | 497 |
| Under 1 m | 1–10 m | 21 |
| 1–10 m | Under 1 m | 183 |
| 1–10 m | 1–10 m | 1,392 |
| 1–10 m | Over 10 m | 2 |
| Over 10 m | Under 1 m | 13 |
| Over 10 m | 1–10 m | 72 |
| Over 10 m | Over 10 m | 16 |

The existing field-risk projection and its charts were not refined or
redefined. The narrow companion avoids changing the meaning of the
field-risk projection's non-additive per-group submission count.

## Superset Acceptance

The accepted live assets are registered in
[MCP_WORK_REGISTRY.md](../dashboards/MCP_WORK_REGISTRY.md). The additive patch:

- created the size dataset and native heatmap;
- appended one full-width row to `Breeding Sources And Field Interventions`;
- preserved every prior chart, query context, layout component, manual height,
  owner, publication state, and the horizontal native-filter orientation; and
- mapped Workday, Governorate, District, Operational Supervisor, and Team to
  the companion's conformed columns.

The saved heatmap query returned eight populated cells in 440 ms through
Superset MCP. The full metadata/layout validator passed with ten datasets, 39
charts, seven tabs, and five filters.

Read-only inspection also exposed a prior Superset UI-save rewrite: geography,
Team, and Workday scopes had expanded to every chart, while Operational
Supervisor had collapsed to two dataset targets and one chart. A rollback-only
repair passed before application. The bounded repair restored the exact
compatible targets and scopes while preserving the horizontal orientation,
all chart and layout state, cross-filter configuration, and the user-adjusted
height `22` for `Latest Operational Report Time`. The 39-chart validator then
passed.

## Replay Boundary

Repository SQL remains the database source of truth. The size projection is
part of the existing sequential manual refresh. The one-time Superset scripts
read and guard the live state; they do not rebuild the dashboard or overwrite
later presentation edits.
