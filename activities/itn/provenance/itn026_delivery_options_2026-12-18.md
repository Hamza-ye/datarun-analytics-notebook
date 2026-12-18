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
