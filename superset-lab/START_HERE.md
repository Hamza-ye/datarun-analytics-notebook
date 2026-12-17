# Superset Lab Start Here

This lab has Apache Superset MCP enabled for local agent use.

## Dashboards: Superset Owns Them

Owner, 2026-12-14.

- A dashboard built from this repository is a first version. After that it is
  edited, replaced or deleted in Superset. Which dashboards exist, are
  published or are used is known only there: look it up, never quote it from
  here.
- This repository owns what dashboards read: the relations, their checks, and
  the datasets' columns, descriptions and metrics.
- Specifications, guides and asset registries under `activities/*/dashboards/`
  describe a first version on the date they carry. They are not a current path
  and are not updated when the dashboard changes.
- A script that writes charts or layout is for creating a first version. On an
  existing dashboard it erases people's edits, so run it there only when asked
  to.
- Before renaming or removing a relation, column or metric, look up in Superset
  which charts use it.

## Current State

- Superset image: `apache/superset:6.1.0`
- Latest upstream release checked: `6.1.0`, published 2026-05-13
- Superset UI: `https://analytics.nmcpye.org`
- Kubernetes host: `ssh nmcp@k8s-api.lab`
- Namespace: `superset`
- MCP Deployment: `superset-mcp`
- MCP Service: `superset-mcp`, type `ClusterIP`, port `5008`
- Local MCP URL for agents on this workstation: `http://127.0.0.1:5008/mcp`

## Current Auth Mode

```text
MCP_AUTH_ENABLED=false
MCP_DEV_USERNAME=admin
MCP_RBAC_ENABLED=true
```

All MCP requests currently run as the existing Superset `admin` user. This is
an internal lab tunnel flow.

## Key Files

- [`superset-lab/MCP_ENABLEMENT_STATUS.md`](MCP_ENABLEMENT_STATUS.md): live operational state and restart commands
- [`superset-lab/SUPERSET_MCP_K8S_CONTEXT.md`](SUPERSET_MCP_K8S_CONTEXT.md): Kubernetes and bootstrap context
- [`superset-lab/USER_MCP_PLAYBOOK.md`](USER_MCP_PLAYBOOK.md): what agents can and cannot do through MCP
- [`superset-lab/DATASET_METADATA_WORKFLOW.md`](DATASET_METADATA_WORKFLOW.md): current workflow for creating
  virtual datasets and adding column descriptions/metrics
- [`superset-lab/superset-mcp.yaml`](superset-mcp.yaml): current MCP Deployment/Service manifest
- [`.mcp.json`](../.mcp.json): local agent MCP URL config

## Quick Health Check

```sh
curl -sS -N \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"health_check","arguments":{}}}' \
  http://127.0.0.1:5008/mcp
```

If that fails, start with [`MCP_ENABLEMENT_STATUS.md`](MCP_ENABLEMENT_STATUS.md).
