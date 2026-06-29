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
