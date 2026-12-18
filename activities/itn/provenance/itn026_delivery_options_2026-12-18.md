# itn026: ways to deliver reports beside live Excel (2026-12-18)

Roadmap W6. What the servers offer today, and the options compared on what readers get and what it costs to run.
Read-only checks; nothing was set up.

## What exists

- **Live Excel** ([workbooks](../workbooks/README.md)): refreshes from the database every 10 minutes, but needs
  WireGuard and the PostgreSQL driver on each Windows machine; not yet tried on one.
- **Superset** at analytics.nmcpye.org, behind the Proxmox nginx and Let's Encrypt, which IT manages. It runs a
  background worker. Its scheduled reports are switched off, no scheduler process runs, and its mail server is
  "localhost", so it cannot send anything today.
- **The generators** ([itn_workbook.py](../scripts/itn_workbook.py), [itn_briefing.py](../scripts/itn_briefing.py))
  build an officer's workbook or the overview in 10 to 20 seconds, and the deck as PowerPoint and PDF.
- **Files with household names** must stay behind a login: the workbooks hold them, the deck does not.

## Options

| Option | Readers get | Needs | Upkeep |
| --- | --- | --- | --- |
| A link that builds the workbook on each visit | The same workbook, filled at that moment, on any device, no driver or tunnel. It keeps its live queries, so where the driver exists it also refreshes | A small Python web service running the generators, behind a login, routed by IT through nginx | One service; a login per user or per officer |
| The deck at a link | Today's briefing as PDF, built on each visit | The same service | None beyond it |
| Superset itself | Interactive views, filters, drill-down, exports up to 50,000 rows | Nothing new; the design is W4 | Already run |
| Superset scheduled reports by email | A dashboard snapshot or table in a mailbox on a schedule | The feature switched on, a scheduler process, a browser in the worker image, a real mail server | Several moving parts; email may not be how the operation room reads |
| Generated web pages | A page per officer or district, refreshed with the data | A page generator and the same login | Pages to design and keep in step with the sheets |
| Another BI tool (Metabase, Evidence) | Similar to Superset | A second tool | Two tools to keep |

## Recommendation

1. **A link service for the workbooks and the deck.** It reuses what exists, removes the driver and tunnel from the
   operation room's path, and keeps one design for both uses. It needs: where it runs (the Superset cluster or a VM),
   the login (per officer, or one per room), and the route through nginx from IT.
2. **Superset for the interactive management view** (W4).
3. **Not now:** scheduled email reports and a second BI tool; their upkeep buys little over the two above.

## Decided and built, 2026-12-18

- **Decided (owner):**
  - no scheduled reports;
  - a link builds a report live for its audience, scoped by a code in the link;
  - no logins, so links without household names are public;
  - files that hold household names stay with the operation room, which decides later how to secure them.
- **Step 1 built:** the [report links](../operations/README.md#report-links-w6) serve the deck (PDF and PowerPoint), the
  overview, and workbooks for a district, warehouse, supervisor or team. They are snapshots without the household-name
  sheets. The service runs on the analytics server, since the cluster has no image registry or ingress.
- **Tried on the review copy:**
  - The service ran on this machine, reading through ssh.
  - Each scope's village and report counts equal a direct count:
    - district 1826: 103 villages and 61 reports;
    - its one warehouse: 103 villages;
    - supervisor S1001: 29 villages;
    - team 1: 10 villages.
  - No file holds a query, a database address or a household-name sheet.
  - Unknown codes and phases get 404 without a build.
  - Two readers asking for the deck at once got one build.
  - The live officer and overview workbooks are unchanged, except the colour legend, which no longer names green,
    since nothing is green.

| Link | First opening | Size |
| --- | --- | --- |
| overview.xlsx | 8 s | 132 KB |
| district.xlsx | 13 s | 234 KB |
| warehouse.xlsx | 11 s | 234 KB |
| supervisor.xlsx | 10 s | 217 KB |
| team.xlsx | 11 s | 209 KB |
| deck.pdf (6 pages, with the PowerPoint) | 14 s | 205 KB |

After the first opening, a link answers in under a second until the next refresh. That second is the refresh lookup
over ssh.
