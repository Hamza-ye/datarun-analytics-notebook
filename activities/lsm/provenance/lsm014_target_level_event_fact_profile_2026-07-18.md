# LSM Target-Level Event-Fact Profile

Date: 2026-07-18

Status: accepted design evidence for Step 18

## Question

Can the current July 2026 LSM canonical source support a pay-once field and
supervision event layer plus a complete per-target/workday management report,
without relying on stale pivots, selecting only the latest repeated report, or
fabricating geography?

## Evidence

`pivot.fact_lsm` demonstrates the useful one-template wide-event shape but
contains only older LSM activities. It is design evidence, not a current source.
The accepted build source remains active `public.data_submission`,
`public.events`, and `public.tall_canonical` through canonical metadata and
accepted `ref_core` scope.

At profiling time the current activity contained:

- 8,971 targeted locations across 87 field teams;
- six configured workdays, producing 53,826 expected target/workday rows;
- 4,707 accepted production field submissions;
- 4,044 production breeding-source inspection events;
- 2,576 root submissions reporting no breeding sources;
- 2,159 root submissions reporting breeding sources;
- 146 source-present submissions without inspection events; and
- 213 team/target/workday groups with multiple submissions, with a maximum of
  12 submissions in one group.

The repeated-submission evidence rejects a latest-only target/workday fact.
Every active accepted submission remains part of the event fact, while the
management status aggregates all reports for its target/workday key.

The supervision source contained 115 production submissions and 205
reported-team detail events covering 73 selected field teams. No submission
selected the same team twice, while two supervisor/team/workday groups had two
separate submissions. The event layer must preserve both submissions; the
existing management metric may continue to apply its separately contracted
latest-report rule.

Every relevant team had current occupant identity: 66 teams had one occupant
and 31 had multiple occupants. Every recorded submission creator resolved
through `app_user.login`. Current occupants therefore remain delimiter-joined
team-position context, while the recorded creator's first name and login remain
separate submission identity.

## Geography Finding

Administrative geography belongs to each target org unit. Operational
responsibility belongs to supervisor/team relationships. Either a field team or
a supervisor team may validly span multiple districts or governorates.

Therefore:

- field event and village/workday rows carry target-derived Governorate,
  District, and Target Location;
- team identity never supplies a single inferred geography;
- supervision rows may preserve the submitting assignment's recorded org-unit
  context, but it is not the selected team's complete geography; and
- a supervisor/team report is never duplicated across managed targets merely
  to make a geographic filter apply.

## Accepted Shape

```text
canonical active source
-> materialized field event fact
-> complete village/workday operational status
-> field metric projections and target drill

canonical active source
-> materialized supervision event fact
-> submission-level reported-team projection
-> supervision metric projections and drill
```

The field event grain is submission UID + event ID, with root and inspection
roles explicit. The village/workday grain is field assignment + target +
configured workday and begins from accepted target-list membership. The
supervision event grain is submission UID + event ID, with root and
reported-team roles explicit.

No universal cross-form fact, pivot dependency, generic warning framework, or
cloud-backend change is accepted. Existing aggregates switch to the new facts
only after exact key/measure equivalence passes.
