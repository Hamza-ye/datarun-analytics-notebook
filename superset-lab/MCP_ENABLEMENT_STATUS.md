# Superset MCP Enablement Status

Date: 2026-06-29
Status: running, local tunnel access

## Current Endpoint

Local MCP URL:

```text
http://127.0.0.1:5008/mcp
```

This is available through an SSH-backed local tunnel. It is not exposed through
a Kubernetes LoadBalancer or public HTTPS endpoint.

Current tunnel processes observed when this file was updated:

- Local SSH tunnel PID: `142334`
- Remote `kubectl port-forward` PID on `k8s-api.lab`: `101700`

These PIDs are only current-state notes and may change after restart.

## What Changed

Remote files changed on `k8s-api.lab`:

- `/home/nmcp/superset/superset_config.py`
- `/home/nmcp/superset/superset_bootstrap.sh`

Backups were created before editing:

```text
/home/nmcp/superset/mcp-backups/2026-06-29-before-mcp/
```

Kubernetes objects added:

- Deployment: `superset-mcp`
- Service: `superset-mcp`, `ClusterIP`, port `5008`

Local lab file added:

- `superset-lab/superset-mcp.yaml`

## Runtime Behavior

MCP auth mode for this first lab pass:

```text
MCP_AUTH_ENABLED=false
MCP_DEV_USERNAME=admin
MCP_RBAC_ENABLED=true
```

The MCP pod uses `apache/superset:6.1.0`, mounts the existing
`superset-config-full` secret at `/app/pythonpath`, and reads `superset-env`.

The bootstrap now tries PyPI first with short pip timeout/retry settings, then
falls back to the local wheelhouse at:

```text
http://192.168.1.100:8000
```

Because pod DNS still cannot reach PyPI reliably, MCP dependencies were seeded
into:

```text
/home/nmcp/wheelhouse/
```

`fastmcp` is installed as `fastmcp==3.4.2`, which is inside Superset's official
`fastmcp>=3.2.4,<4.0` range. The MCP dependency install is exact-version and
`--no-deps` to avoid pip resolver backtracking against the existing Superset
runtime.

## Validation

Kubernetes status:

```text
deployment.apps/superset-mcp   1/1 available
service/superset-mcp           ClusterIP 10.101.33.151:5008
```

Runtime import:

```text
fastmcp 3.4.2
```

Health check through the local tunnel returned:

```json
{
  "status": "healthy",
  "service": "Datarun analytics MCP Service",
  "version": "6.1.0",
  "python_version": "3.10.20",
  "platform": "Linux"
}
```

`tools/list` returns the expected tool-search surface:

- `health_check`
- `get_instance_info`
- `search_tools`
- `call_tool`

## Client Config

For this workspace or any local MCP client that supports URL MCP servers:

```json
{
  "mcpServers": {
    "superset": {
      "type": "url",
      "url": "http://127.0.0.1:5008/mcp"
    }
  }
}
```

This config is also saved in:

```text
.mcp.json
```

Hosted ChatGPT connectors cannot reach this local-only URL. That is the only
feature difference from public exposure: the MCP tool surface is the same, but
remote hosted clients cannot connect to the tunnel.

## Restart Tunnel

From this workstation:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "nohup kubectl -n superset port-forward svc/superset-mcp 5008:5008 --address 127.0.0.1 >/tmp/superset-mcp-port-forward.log 2>&1 &"

ssh -fN -o BatchMode=yes -o ExitOnForwardFailure=yes \
  -L 5008:127.0.0.1:5008 nmcp@k8s-api.lab
```

## Stop Tunnel

Stop the local SSH tunnel:

```sh
kill 142334
```

Stop the remote Kubernetes port-forward:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab "kill 101700"
```

If the PIDs have changed, use `pgrep -af` first and kill the matching
`ssh -fN ... 5008:127.0.0.1:5008` and
`kubectl -n superset port-forward svc/superset-mcp` processes.

## Kubernetes Rollback

MCP is isolated from the existing Superset web and worker deployments:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset delete svc superset-mcp; kubectl -n superset delete deploy superset-mcp"
```

To fully restore pre-MCP config, copy the backup files from:

```text
/home/nmcp/superset/mcp-backups/2026-06-29-before-mcp/
```

back into `/home/nmcp/superset/`, then recreate `superset-config-full`.
