# Superset MCP Enablement Status

Date: 2026-06-29
Status: running for local agent use through SSH tunnel

## Access

Local agent endpoint:

```text
http://127.0.0.1:5008/mcp
```

The repo-level MCP client config is:

```text
.mcp.json
```

Current [`.mcp.json`](../.mcp.json) entry:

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

## Live Kubernetes State

Observed on 2026-06-29:

```text
deployment/superset-mcp   1/1 available
service/superset-mcp      ClusterIP 10.101.33.151:5008
pod/superset-mcp-*        Running on k8s-worker-1
```

MCP is not currently exposed as a Kubernetes LoadBalancer.

## Current Tunnel

Observed processes on 2026-06-29:

- Local SSH tunnel: `ssh -fN ... -L 5008:127.0.0.1:5008 nmcp@k8s-api.lab`
- Remote port-forward: `kubectl -n superset port-forward svc/superset-mcp 5008:5008 --address 127.0.0.1`

PIDs are transient. Use `pgrep` instead of relying on old values:

```sh
pgrep -af 'ssh .*5008:127.0.0.1:5008'
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "pgrep -af 'kubectl.*port-forward.*superset-mcp'"
```

## Restart Local Access

1. Confirm the MCP pod is available:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset rollout status deploy/superset-mcp"
```

2. Start or verify the wheelhouse server on `k8s-api.lab`:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "ss -ltnp | grep ':8000' || (cd /home/nmcp/wheelhouse && nohup python3 -m http.server 8000 --bind 0.0.0.0 >/tmp/wheelhouse-http.log 2>&1 &)"
```

3. Start the remote Kubernetes port-forward if missing:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "pgrep -af 'kubectl.*port-forward.*superset-mcp' >/dev/null || nohup kubectl -n superset port-forward svc/superset-mcp 5008:5008 --address 127.0.0.1 >/tmp/superset-mcp-port-forward.log 2>&1 &"
```

4. Start the local SSH tunnel if missing:

```sh
pgrep -af 'ssh .*5008:127.0.0.1:5008' >/dev/null || \
  ssh -fN -o BatchMode=yes -o ExitOnForwardFailure=yes \
    -L 5008:127.0.0.1:5008 nmcp@k8s-api.lab
```

5. Check MCP health:

```sh
curl -sS -N \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"health_check","arguments":{}}}' \
  http://127.0.0.1:5008/mcp
```

## Runtime Behavior

MCP auth mode:

```text
MCP_AUTH_ENABLED=false
MCP_DEV_USERNAME=admin
MCP_RBAC_ENABLED=true
```

All accepted MCP requests run as Superset user `admin`. Superset RBAC checks are
enabled, but `admin` is effectively unrestricted.

Bootstrap behavior:

- Try PyPI first with short pip timeout/retry settings.
- Fall back to local wheelhouse at `http://192.168.1.100:8000`.
- Install `fastmcp==3.4.2` and pinned MCP dependency wheels with `--no-deps`.

Wheelhouse state observed on 2026-06-29:

- Directory: `/home/nmcp/wheelhouse/`
- Wheel count: `114`
- HTTP server: `python3` listening on `0.0.0.0:8000`

## Tool Surface

`tools/list` intentionally returns a small front door:

- `health_check`
- `get_instance_info`
- `search_tools`
- `call_tool`

Use `search_tools` to discover the real Superset operations, then call them via
`call_tool`. See [`USER_MCP_PLAYBOOK.md`](USER_MCP_PLAYBOOK.md) for the current live catalog.

## Rollback

MCP is isolated from the existing Superset web and worker deployments:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset delete svc superset-mcp; kubectl -n superset delete deploy superset-mcp"
```

Remote backups from before MCP edits:

```text
/home/nmcp/superset/mcp-backups/2026-06-29-before-mcp/
```
