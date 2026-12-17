# Superset MCP Local Enablement Plan

Date: 2026-06-29
Status: implemented for local agent use

## Goal

Run Apache Superset's official MCP server beside the existing Superset 6.1 lab
with minimal disturbance, so agents can inspect datasets, run SQL Lab workflows,
preview charts, save reviewed charts, and assemble dashboards for the ICCM work.

This document covers the current local workflow only.

## Current State

- Kubernetes host: `ssh nmcp@k8s-api.lab`
- Namespace: `superset`
- Helm release: `superset`
- Running image: `apache/superset:6.1.0`
- Superset UI: `https://analytics.nmcpye.org`
- MCP deployment: `superset-mcp`
- MCP service: `superset-mcp`, type `ClusterIP`, port `5008`
- Local agent endpoint: `http://127.0.0.1:5008/mcp`
- Local client config: [`.mcp.json`](../.mcp.json)

The MCP server is a separate pod. The existing Superset web and worker
deployments remain separate.

## Official Baseline

- Latest upstream Superset release checked: `6.1.0`, published 2026-05-13.
- Superset MCP runs as a separate process:

  ```sh
  superset mcp run --host 0.0.0.0 --port 5008
  ```

- The endpoint path is `/mcp`.
- `fastmcp` is required.
- The lab uses `fastmcp==3.4.2`, inside the official MCP extra range
  `fastmcp>=3.2.4,<4.0`.
- Superset itself does not need an OpenAI API key.

References:

- https://github.com/apache/superset/releases/tag/6.1.0
- https://github.com/apache/superset/blob/master/docs/admin_docs/configuration/mcp-server.mdx
- https://github.com/apache/superset/blob/master/docs/user_docs_versioned_docs/version-6.1.0/using-superset/using-ai-with-superset.mdx

## Implemented Changes

Remote files changed on `k8s-api.lab`:

- `/home/nmcp/superset/superset_config.py`
- `/home/nmcp/superset/superset_bootstrap.sh`

Backups:

```text
/home/nmcp/superset/mcp-backups/2026-06-29-before-mcp/
```

Kubernetes objects added:

- Deployment: `superset-mcp`
- Service: `superset-mcp`

Local docs/manifests:

- [`superset-lab/superset-mcp.yaml`](superset-mcp.yaml)
- [`superset-lab/MCP_ENABLEMENT_STATUS.md`](MCP_ENABLEMENT_STATUS.md)
- [`superset-lab/SUPERSET_MCP_K8S_CONTEXT.md`](SUPERSET_MCP_K8S_CONTEXT.md)
- [`superset-lab/USER_MCP_PLAYBOOK.md`](USER_MCP_PLAYBOOK.md)

## Runtime Config

Current non-secret MCP env:

```text
MCP_SERVICE_HOST=0.0.0.0
MCP_SERVICE_PORT=5008
MCP_AUTH_ENABLED=false
MCP_DEV_USERNAME=admin
MCP_RBAC_ENABLED=true
```

Current auth mode maps MCP requests to Superset user `admin`. Keep this as a
local lab flow.

## Bootstrap Behavior

The bootstrap now:

1. Tries PyPI first with short timeout/retry settings.
2. Falls back to the local wheelhouse at `http://192.168.1.100:8000`.
3. Installs pinned MCP dependency wheels, including `fastmcp==3.4.2`.

Wheelhouse path on `k8s-api.lab`:

```text
/home/nmcp/wheelhouse/
```

## Local Startup Flow

1. Confirm the MCP deployment:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset rollout status deploy/superset-mcp"
```

2. Confirm or start the remote port-forward:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "pgrep -af 'kubectl.*port-forward.*superset-mcp' >/dev/null || nohup kubectl -n superset port-forward svc/superset-mcp 5008:5008 --address 127.0.0.1 >/tmp/superset-mcp-port-forward.log 2>&1 &"
```

3. Confirm or start the local tunnel:

```sh
pgrep -af 'ssh .*5008:127.0.0.1:5008' >/dev/null || \
  ssh -fN -o BatchMode=yes -o ExitOnForwardFailure=yes \
    -L 5008:127.0.0.1:5008 nmcp@k8s-api.lab
```

4. Check health:

```sh
curl -sS -N \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"health_check","arguments":{}}}' \
  http://127.0.0.1:5008/mcp
```

## First Dashboard Workflow

Start with the
[ICCM BI dashboard implementation brief](../activities/iccm/dashboards/ICCM_BI_DASHBOARD_IMPLEMENTATION_BRIEF_2026-07-06.md),
then build its **ICCM Reporting Visibility** dashboard first, because it
validates reporting coverage before leadership charts depend on it.

Suggested MCP order:

1. Confirm the dashboard contract: audience, source, grain, period, filters,
   drilldowns, and acceptance checks.
2. List datasets and confirm ICCM dataset IDs.
3. Fetch dataset metadata for the target ICCM surfaces.
4. Run small read-only SQL checks for expected, actual, and missing counts.
5. Generate preview links for KPI and trend charts.
6. Save reviewed charts.
7. Assemble the dashboard only after the core charts are accepted.

## Rollback

MCP is isolated from the existing web and worker deployments:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset delete svc superset-mcp; kubectl -n superset delete deploy superset-mcp"
```

To restore the pre-MCP config, copy the backed-up `superset_config.py` and
`superset_bootstrap.sh` into `/home/nmcp/superset/`, then recreate
`superset-config-full`.
