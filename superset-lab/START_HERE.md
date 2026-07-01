# Superset Lab Start Here

This lab has Apache Superset MCP enabled for local agent use.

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

- `superset-lab/MCP_ENABLEMENT_STATUS.md`: live operational state and restart commands
- `superset-lab/SUPERSET_MCP_K8S_CONTEXT.md`: Kubernetes and bootstrap context
- `superset-lab/USER_MCP_PLAYBOOK.md`: what agents can and cannot do through MCP
- `superset-lab/DATASET_METADATA_WORKFLOW.md`: current workflow for creating
  virtual datasets and adding column descriptions/metrics
- `superset-lab/superset-mcp.yaml`: current MCP Deployment/Service manifest
- `.mcp.json`: local agent MCP URL config

## Quick Health Check

```sh
curl -sS -N \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"health_check","arguments":{}}}' \
  http://127.0.0.1:5008/mcp
```

If that fails, start with `MCP_ENABLEMENT_STATUS.md`.
