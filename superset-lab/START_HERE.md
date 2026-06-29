# Superset Lab Minimal Context

## What Was Changed

No Kubernetes lab changes were applied in this session.

Only local documentation/manifests were created under:

```text
/home/hamza/datarun_analytics/superset-lab/
```

If these local files conflict with later work, remove only this folder:

```sh
rm -rf /home/hamza/datarun_analytics/superset-lab
```

## Environment

- Kubernetes access host: `ssh nmcp@k8s-api.lab`
- Kubernetes namespace: `superset`
- Helm release: `superset`
- Helm chart observed: `superset-0.15.2`
- Running Superset image: `apache/superset:6.1.0`
- Main Superset service: `superset`
- Main Superset service type: `LoadBalancer`
- Main Superset external IP observed: `192.168.1.232`
- Main Superset port: `8088`
- Config source directory on k8s node: `/home/nmcp/superset`
- Config secret name: `superset-config-full`
- Env secret name: `superset-env`

## Existing Config Pattern

The Superset web and worker pods mount:

```text
superset-config-full -> /app/pythonpath
```

The web and worker startup commands source:

```sh
. /app/pythonpath/superset_bootstrap.sh
```

The remote bootstrap file is:

```text
/home/nmcp/superset/superset_bootstrap.sh
```

It already installs Python runtime dependencies from a local wheelhouse first, then falls back to PyPI.

## MCP-Relevant Observations

- `superset mcp --help` exists in the running `apache/superset:6.1.0` image.
- `fastmcp` is not installed in the current image/runtime.
- Superset logs say MCP initialization is skipped until `fastmcp` is installed.
- Current MCP config keys checked in Superset were unset:
  - `MCP_AUTH_ENABLED`
  - `MCP_DEV_USERNAME`
  - `MCP_RBAC_ENABLED`
- Observed Superset usernames include `admin`.
