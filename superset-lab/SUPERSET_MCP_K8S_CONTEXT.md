# Superset 6.1 MCP Kubernetes Context

Purpose: preserve the local Superset-on-Kubernetes MCP enablement context so future agent sessions do not rediscover the cluster shape or make unsafe assumptions.

## Environment

- Kubernetes access host: `ssh nmcp@k8s-api.lab`
- Namespace: `superset`
- Helm release: `superset`
- Helm chart observed: `superset-0.15.2`
- Helm app version reported by chart metadata: `5.0.0`
- Running Superset image: `apache/superset:6.1.0`
- Main Superset service: `superset`, type `LoadBalancer`, port `8088`, observed external IP `192.168.1.232`
- Superset config secret: `superset-config-full`
- Superset env secret: `superset-env`
- Config/bootstrap source directory on k8s node: `/home/nmcp/superset`

Do not print secret values. It is acceptable to list secret names and keys when needed.

## Existing Config Pattern

The deployment mounts `superset-config-full` at `/app/pythonpath`.

The existing web and worker containers start by sourcing:

```sh
. /app/pythonpath/superset_bootstrap.sh
```

The bootstrap script already installs Python runtime libraries into `/app/.venv`, preferring a local wheelhouse first and falling back to PyPI. MCP needs `fastmcp`; add it to the same runtime dependency install list.

The config secret is usually refreshed from the node with:

```sh
kubectl create secret generic superset-config-full \
  --from-file=superset_config.py=./superset/superset_config.py \
  --from-file=superset_bootstrap.sh=./superset/superset_bootstrap.sh \
  --from-file=superset_init.sh=./superset/superset_init.sh \
  --from-file=custom-spinner.svg=./superset/custom_assets/custom-spinner.svg \
  --from-file=logo-blue.png=./superset/custom_assets/logo-blue.png \
  --from-file=logo-blue-dark.png=./superset/custom_assets/logo-blue-dark.png \
  --from-file=favicon.png=./superset/custom_assets/favicon.png \
  -n superset --dry-run=client -o yaml | kubectl apply -f -
```

## MCP Enablement Strategy

Run MCP as a separate Deployment rather than modifying the web container:

- image: `apache/superset:6.1.0`
- command: `. /app/pythonpath/superset_bootstrap.sh; superset mcp run --host 0.0.0.0 --port 5008`
- mount the same `superset-config-full`
- use the same `superset-env`
- expose as `ClusterIP` service `superset-mcp:5008`

Keep the service internal by default. With dev-mode auth disabled, a public/LoadBalancer MCP service would let callers operate as the configured Superset dev user.

## Required Superset Config

For local lab-only MCP without JWT auth:

```python
MCP_AUTH_ENABLED = False
MCP_DEV_USERNAME = "admin"
MCP_RBAC_ENABLED = True
MCP_SERVICE_HOST = "0.0.0.0"
MCP_SERVICE_PORT = 5008
MCP_SERVICE_URL = "http://superset-mcp.superset.svc.cluster.local:5008"
```

Observed usernames include `admin`, so `MCP_DEV_USERNAME = "admin"` is valid.

The same snippet is stored in:

```text
superset-lab/superset_config_mcp_lab_snippet.py
```

This config was intentionally not applied automatically without explicit approval because it creates an unauthenticated MCP path that acts as the Superset `admin` user.

For production or exposed network access, switch to JWT auth before changing the Service to `LoadBalancer` or ingress:

```python
MCP_AUTH_ENABLED = True
MCP_JWT_ALGORITHM = "RS256"
MCP_JWKS_URI = "https://<issuer>/.well-known/jwks.json"
MCP_JWT_ISSUER = "https://<issuer>/"
MCP_JWT_AUDIENCE = "<audience>"
MCP_REQUIRED_SCOPES = ["mcp:read"]
```

## Commands

Apply the MCP deployment:

```sh
kubectl apply -f superset-lab/superset-mcp.yaml
kubectl rollout status deploy/superset-mcp -n superset
```

Check health from the cluster:

```sh
kubectl get pods,svc -n superset -l app=superset-mcp
kubectl logs -n superset deploy/superset-mcp --tail=100
kubectl run -n superset mcp-curl --rm -i --restart=Never --image=curlimages/curl -- \
  curl -sS http://superset-mcp:5008/health
```

List MCP tools through JSON-RPC:

```sh
kubectl run -n superset mcp-curl --rm -i --restart=Never --image=curlimages/curl -- \
  curl -sS -X POST http://superset-mcp:5008/mcp \
  -H 'Content-Type: application/json' \
  -d '{"jsonrpc":"2.0","method":"tools/list","id":1}'
```

For a local agent client, use a port-forward or SSH tunnel rather than exposing the service:

```sh
ssh -L 5008:127.0.0.1:5008 nmcp@k8s-api.lab \
  'kubectl port-forward -n superset svc/superset-mcp 5008:5008 --address 127.0.0.1'
```

Then configure the MCP client URL as:

```text
http://localhost:5008/mcp
```

## Important Findings

- `superset mcp --help` exists in `apache/superset:6.1.0`.
- Before installing `fastmcp`, the CLI logs: `fastmcp is not installed, skipping MCP initialization`.
- `python -m pip show fastmcp` returned not found in the current running web pod before bootstrap changes.
- The deployment runs containers as root, so bootstrap-time Python dependency installation is viable for this lab.
- The MCP docs recommend installing `apache-superset[fastmcp]`; in this lab image, adding `fastmcp` to the existing bootstrap runtime dependency install is the least invasive path.
