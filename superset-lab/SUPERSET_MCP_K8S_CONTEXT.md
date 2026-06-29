# Superset 6.1 MCP Kubernetes Context

Purpose: preserve the local Superset-on-Kubernetes MCP enablement context so
future agent sessions do not rediscover the cluster shape or make unsafe
assumptions.

## Environment

- Kubernetes access host: `ssh nmcp@k8s-api.lab`
- Namespace: `superset`
- Helm release: `superset`
- Helm chart observed: `superset-0.15.2`
- Helm app version reported by chart metadata: `5.0.0`
- Running Superset image: `apache/superset:6.1.0`
- Main Superset service: `superset`, type `LoadBalancer`, port `8088`, observed external IP `192.168.1.232`
- Superset UI domain: `https://analytics.nmcpye.org`
- Superset config secret: `superset-config-full`
- Superset env secret: `superset-env`
- Config/bootstrap source directory on k8s node: `/home/nmcp/superset`
- MCP deployment: `superset-mcp`
- MCP service: `superset-mcp`, type `ClusterIP`, port `5008`

Do not print secret values. It is acceptable to list secret names and keys when
needed.

## Official MCP Baseline

Apache Superset 6.1.0 is the current upstream release checked for this lab.
Official docs describe MCP as a separate process:

```sh
superset mcp run --host 0.0.0.0 --port 5008
```

The HTTP MCP endpoint is `/mcp`. The runtime dependency is `fastmcp`. The lab
uses `fastmcp==3.4.2`, inside Superset's documented MCP extra range
`fastmcp>=3.2.4,<4.0`.

Official references:

- https://github.com/apache/superset/releases/tag/6.1.0
- https://github.com/apache/superset/blob/master/docs/admin_docs/configuration/mcp-server.mdx
- https://github.com/apache/superset/blob/master/docs/user_docs_versioned_docs/version-6.1.0/using-superset/using-ai-with-superset.mdx

## Existing Config Pattern

The web, worker, and MCP containers mount:

```text
superset-config-full -> /app/pythonpath
```

The startup commands source:

```sh
. /app/pythonpath/superset_bootstrap.sh
```

The remote bootstrap file is:

```text
/home/nmcp/superset/superset_bootstrap.sh
```

The bootstrap currently tries PyPI first with short timeout/retry settings, then
falls back to the local wheelhouse:

```text
http://192.168.1.100:8000
```

The wheelhouse directory is:

```text
/home/nmcp/wheelhouse/
```

The wheelhouse HTTP server should be listening on `0.0.0.0:8000` on
`k8s-api.lab` so pod restarts remain repeatable when pod DNS or PyPI is blocked.

## MCP Deployment

The MCP server is isolated from the web and worker deployments. The manifest is
stored locally at:

```text
superset-lab/superset-mcp.yaml
```

Current command:

```sh
. /app/pythonpath/superset_bootstrap.sh; superset mcp run --host 0.0.0.0 --port 5008
```

Current non-secret env:

```text
MCP_SERVICE_HOST=0.0.0.0
MCP_SERVICE_PORT=5008
MCP_AUTH_ENABLED=false
MCP_DEV_USERNAME=admin
MCP_RBAC_ENABLED=true
```

## Config Secret Refresh

If `/home/nmcp/superset/superset_config.py` or
`/home/nmcp/superset/superset_bootstrap.sh` changes, refresh
`superset-config-full` from the node. `kubectl apply` may fail because the
secret is large; `replace` avoids the oversized last-applied annotation issue.

Run from `k8s-api.lab` inside `/home/nmcp`:

```sh
kubectl create secret generic superset-config-full \
  --from-file=superset_config.py=./superset/superset_config.py \
  --from-file=superset_bootstrap.sh=./superset/superset_bootstrap.sh \
  --from-file=superset_init.sh=./superset/superset_init.sh \
  --from-file=custom-spinner.svg=./superset/custom_assets/custom-spinner.svg \
  --from-file=logo-blue.png=./superset/custom_assets/logo-blue.png \
  --from-file=logo-blue-dark.png=./superset/custom_assets/logo-blue-dark.png \
  --from-file=favicon.png=./superset/custom_assets/favicon.png \
  -n superset --dry-run=client -o yaml | kubectl replace -f -
```

Then restart only the MCP deployment if the change is MCP-specific:

```sh
kubectl -n superset rollout restart deploy/superset-mcp
kubectl -n superset rollout status deploy/superset-mcp
```
