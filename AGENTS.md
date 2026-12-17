# Repository Agent Guide

## Working Rules

- Start with [`README.md`](README.md). Inspect `git status` and preserve unrelated changes.
- Keep changes scoped, review the diff, and stage explicit paths.
- Do not treat a file as authority only because it is current or under
  [`activities/`](activities/). Keep activity-specific routing inside its activity folder, not in this file.

## Documentation Maintenance

- Give each fact one authoritative home: contracts for durable rules, dated provenance/checkpoints for evidence or status, and code/SQL comments for non-obvious local rationale.
- Keep READMEs as concise orientation and routing indexes; do not use them as chronological logs or duplicate contracts and results.
- Link to the authority with brief local context instead of copying it; update only the authority and necessary indexes in the same change.
- Prefer present-state documents. Replace, archive, or delete stale text instead of stacking addenda, standing sections, or parallel plans.
- Document only what is needed to operate, validate, or understand a boundary; comments explain why, grain, and constraints, not readable code or SQL.
- Do not promote a one-off mistake or lesson into a standing `do`, `do not`, or `forbidden` rule. A durable rule requires a recurring or material need and explicit review of its scope, rationale, and consequences; if accepted, record it once in the repository guide or owning activity authority and link
  to it elsewhere.

## DataRun Authority

[`upstream/`](upstream/) defines the shared DataRun source and reference boundary. Follow the authority order in [`upstream/README.md`](upstream/README.md), beginning with:

- [`upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md`](upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
- [`upstream/REFERENCE_LIST_LAYERING_CONTRACT.md`](upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)

Contracts override checkpoints, provenance, and archived material unless a contract is deliberately patched. Treat those historical areas as evidence, not active authority.

## Database Environments

```text
operational DataRun database
-> periodic automatic Airbyte sync
-> postgresql.lab / 192.168.1.210 / datarun_meta (<-- upstream datarun analytics, downstream SQLs run env, and superset datasource)
   - public: automatic and advancing
   - pivot: manual and potentially stale
-> local Docker mirror: datarun_meta_mirror_pg18
   - 127.0.0.1:5456 / datarun_meta / postgres
```

Superset reads the remote `datarun_meta`. The local mirror is a disposable analytical lab, not a freshness-controlled replica or deployment target. Its purpose is current-enough schemas and table semantics, representative activity data for assessment/build/replay, and fallback access when SSH is unavailable.

The user decides when to refresh it. Agents must not investigate freshness or refresh it unless explicitly requested. A requested refresh is only: fresh remote archive -> drop/recreate local database -> restore -> schema/extension smoke check. Do not add a local rollback dump or deep freshness comparison.

The local mirror may be used for analytics builds and checks. Keep database
changes reproducible from repository SQL so they can be replayed and validated
against the intended remote environment when it is available.

## Superset MCP

Before dashboard, chart, SQL Lab, or dataset work, read:

- [`superset-lab/START_HERE.md`](superset-lab/START_HERE.md)
- [`superset-lab/MCP_ENABLEMENT_STATUS.md`](superset-lab/MCP_ENABLEMENT_STATUS.md)
- [`superset-lab/USER_MCP_PLAYBOOK.md`](superset-lab/USER_MCP_PLAYBOOK.md)

Use the repository MCP configuration in [`.mcp.json`](.mcp.json); the local endpoint is `http://127.0.0.1:5008/mcp`. Keep deployment state and other volatile Superset details in [`superset-lab/`](superset-lab/), not in this file.
