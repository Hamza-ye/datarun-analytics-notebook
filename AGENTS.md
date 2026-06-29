# Agent Workspace Notes

## Superset MCP

This workspace has a local Apache Superset MCP connection configured in
`.mcp.json`:

```text
http://127.0.0.1:5008/mcp
```

Before Superset dashboard, chart, SQL Lab, or dataset work, read:

- `superset-lab/START_HERE.md`
- `superset-lab/MCP_ENABLEMENT_STATUS.md`
- `superset-lab/USER_MCP_PLAYBOOK.md`

Use the local MCP flow for agents running from this repo.

Current MCP auth is dev mode as Superset `admin`.

For ICCM/CHV Superset dashboard work, treat the repository documentation under
`scripts/iccm/` as the source of truth. Do not use legacy Superset dashboards or
charts to determine the target design unless the user explicitly asks for
migration. When saving Superset assets through MCP, follow the durable work
marking and registry convention in `superset-lab/USER_MCP_PLAYBOOK.md`.

## Durable Context Notes

Do not turn repository docs into chat logs. Add only notes that help a future
session start work quickly: decisions, current routing, source-of-truth rules,
repeatable checks, active object lists, asset IDs, and known blockers.

Use this placement convention:

- `AGENTS.md`: cross-workspace routing and conventions only.
- `superset-lab/USER_MCP_PLAYBOOK.md`: Superset MCP tool behavior, asset
  stamping, and reusable Superset workflow rules.
- `superset-lab/MCP_ENABLEMENT_STATUS.md`: live MCP deployment, tunnel, auth,
  and restart state.
- `scripts/<area>/README.md`: start-here guide for that work area.
- `scripts/<area>/WORK_STRATEGY_AND_PLAN.md`: durable modeling decisions, task
  sequence, and task completion notes.
- `scripts/<area>/SURFACE_GUIDE.md`: BI-facing table, metric, date, and join
  guidance.
- `scripts/<area>/dashboards/README.md`: dashboard-package scope, source docs,
  and dashboard-specific operating notes.
- `scripts/<area>/dashboards/MCP_WORK_REGISTRY.md`: saved Superset asset
  registry only, not discovery notes or command logs.

Keep durable notes short and dated when they describe current external state.
Do not record failed commands, exploratory dead ends, long inventories, or
snapshot counts unless they are needed for validation or handoff.
