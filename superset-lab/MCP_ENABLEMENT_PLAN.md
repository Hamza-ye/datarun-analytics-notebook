# Superset MCP Enablement Plan

Date: 2026-06-29
Status: proposed plan, no Kubernetes changes applied

## Goal

Enable the official Apache Superset MCP server for the existing Superset lab with
the smallest practical change set, so an MCP-capable AI client can inspect
datasets, queries, charts, and dashboards before we use it for the ICCM
dashboard build briefs under `scripts/iccm/dashboards/`.

The first pass should be internal-only and reversible. Do not expose an
unauthenticated MCP endpoint publicly.

## Verified Lab State

- Kubernetes host: `ssh nmcp@k8s-api.lab`
- Namespace: `superset`
- Helm release: `superset`, revision `11`
- Helm chart: `superset-0.15.2`, chart app version reports `5.0.0`
- Running image: `apache/superset:6.1.0` for both web and worker
- Main web service: `superset`, LoadBalancer `192.168.1.232:8088`
- Config secret: `superset-config-full`
- Env secret: `superset-env`
- Remote source directory: `/home/nmcp/superset`
- Current config secret includes `superset_config.py` and
  `superset_bootstrap.sh`
- Current env secret contains DB, Redis, and `SUPERSET_SECRET_KEY` keys. Secret
  values were not printed.

Runtime checks:

- `superset mcp --help` is present in the running 6.1.0 image.
- `fastmcp_present=False` in the running web pod.
- Superset startup logs currently say MCP initialization is skipped because
  `fastmcp` is not installed.
- `/home/nmcp/superset/superset_bootstrap.sh` already installs runtime Python
  dependencies through a local wheelhouse first, then PyPI fallback.

## Official Upstream Facts

- The latest official Apache Superset GitHub release is `6.1.0`, published
  2026-05-13. The lab is already on that image version.
- Superset includes a built-in MCP server. It runs as a separate process:

  ```sh
  superset mcp run --host 0.0.0.0 --port 5008
  ```

- The MCP endpoint is `/mcp`.
- `fastmcp` is a required runtime dependency for the MCP server.
- Upstream dependency metadata defines the MCP extra with
  `fastmcp>=3.2.4,<4.0`.
- Development auth is supported with:

  ```python
  MCP_AUTH_ENABLED = False
  MCP_DEV_USERNAME = "admin"
  ```

- Production auth supports JWT settings such as `MCP_JWKS_URI`,
  `MCP_JWT_PUBLIC_KEY`, or `MCP_JWT_SECRET`, plus `MCP_JWT_AUDIENCE`.
- `MCP_RBAC_ENABLED` defaults to `True`; keep it enabled for this lab.
- MCP clients can list datasets, list charts, get chart data, create virtual
  datasets, execute SQL, generate chart previews, save charts, and create or
  update dashboards, subject to Superset RBAC.
- ChatGPT support is through ChatGPT MCP connectors. Superset itself does not
  need an OpenAI API key.

Official references:

- https://github.com/apache/superset/releases/tag/6.1.0
- https://github.com/apache/superset/blob/master/docs/admin_docs/configuration/mcp-server.mdx
- https://github.com/apache/superset/blob/master/docs/user_docs_versioned_docs/version-6.1.0/using-superset/using-ai-with-superset.mdx
- https://github.com/apache/superset/blob/master/superset/cli/mcp.py
- https://github.com/apache/superset/blob/master/superset/mcp_service/mcp_config.py
- https://github.com/apache/superset/blob/master/pyproject.toml

## Minimal Implementation Plan

### 1. Snapshot Before Touching Anything

Create a local lab snapshot under `superset-lab/observed/`:

- Kubernetes object summaries for deploy/service/pod state.
- Checksums for `/home/nmcp/superset/superset_config.py` and
  `/home/nmcp/superset/superset_bootstrap.sh`.
- Sanitized copies of relevant non-secret config sections if needed.

Do not store secret values.

### 2. Add MCP Config as Env-Driven Defaults

Patch `/home/nmcp/superset/superset_config.py` with a small MCP block that can
be controlled from Kubernetes env without future file churn:

```python
import os

MCP_SERVICE_HOST = os.environ.get("MCP_SERVICE_HOST", "0.0.0.0")
MCP_SERVICE_PORT = int(os.environ.get("MCP_SERVICE_PORT", "5008"))
MCP_AUTH_ENABLED = os.environ.get("MCP_AUTH_ENABLED", "false").lower() == "true"
MCP_DEV_USERNAME = os.environ.get("MCP_DEV_USERNAME", "admin")
MCP_RBAC_ENABLED = os.environ.get("MCP_RBAC_ENABLED", "true").lower() == "true"
MCP_SERVICE_URL = os.environ.get("MCP_SERVICE_URL")
```

For the first internal test, use development auth with `admin` and keep RBAC on.
Before any public exposure, switch to JWT/API-key auth and stop using dev mode.

### 3. Add Only the Missing Runtime Dependency

Patch `/home/nmcp/superset/superset_bootstrap.sh` to install:

```text
fastmcp>=3.2.4,<4.0
```

Use the existing `install_with_fallback` pattern so it tries the local
wheelhouse before PyPI. Avoid changing the rest of the Python runtime setup.

### 4. Refresh the Existing Config Secret

Recreate only `superset-config-full` from the existing source directory, using
the established command pattern already documented in `START_HERE.md`.

This updates config/bootstrap material without changing DB, Redis, or Superset
secret values.

### 5. Add a Separate MCP Deployment

Create a new `superset-mcp` Deployment instead of changing the web Deployment:

- Image: `apache/superset:6.1.0`
- Replica count: `1`
- Mount `superset-config-full` at `/app/pythonpath`
- Use `envFrom` or equivalent existing env wiring from `superset-env`
- Add explicit non-secret env:
  - `MCP_SERVICE_HOST=0.0.0.0`
  - `MCP_SERVICE_PORT=5008`
  - `MCP_AUTH_ENABLED=false`
  - `MCP_DEV_USERNAME=admin`
  - `MCP_RBAC_ENABLED=true`
- Command:

  ```sh
  . /app/pythonpath/superset_bootstrap.sh
  superset mcp run --host 0.0.0.0 --port 5008
  ```

Create a ClusterIP service `superset-mcp` on port `5008`.

For the first test, access it with port-forward only:

```sh
kubectl -n superset port-forward svc/superset-mcp 5008:5008
```

Do not create an external LoadBalancer for MCP during the first pass.

### 6. Smoke Test

Verify the MCP pod before connecting any AI client:

```sh
kubectl -n superset logs deploy/superset-mcp
kubectl -n superset exec deploy/superset-mcp -- python -c 'import fastmcp; print("ok")'
curl -sS http://127.0.0.1:5008/mcp
```

Then connect an MCP client over the local port-forward and test only low-risk
tools first:

1. `health_check`
2. `get_instance_info`
3. `list_databases`
4. `list_datasets`
5. `get_dataset_info`
6. `list_dashboards`
7. `list_charts`

After read-only behavior is confirmed, test preview-first chart generation
against the ICCM datasets. Save charts only after reviewing the generated
Explore links.

### 7. Secret and Key Handling

No OpenAI key is needed by Superset MCP.

For ChatGPT's hosted MCP connector, the key/model side is handled by the
ChatGPT account. The Superset side needs an MCP URL and, once auth is enabled,
a token that maps to a Superset user.

For a local OpenAI-powered script or agent, keep client-side secrets outside the
Superset deployment. Use an ignored local file such as:

```text
superset-lab/.env.local
```

Suggested keys:

```sh
OPENAI_API_KEY=...
SUPERSET_MCP_URL=http://127.0.0.1:5008/mcp
SUPERSET_MCP_BEARER_TOKEN=...
```

For server-side MCP auth later, add only auth material to `superset-env`, then
read it from `superset_config.py` with `os.environ.get(...)`. Good candidates:

- `MCP_JWT_AUDIENCE`
- `MCP_JWT_ISSUER`
- `MCP_JWKS_URI`
- `MCP_JWT_PUBLIC_KEY`
- `MCP_JWT_SECRET`

Prefer JWKS or public-key auth over HS256 shared secrets when this leaves the
lab.

### 8. Hardening Before External Access

Before exposing MCP beyond port-forward/internal network:

- Set `MCP_AUTH_ENABLED=true`.
- Configure JWT or explicit MCP API-key behavior.
- Keep `MCP_RBAC_ENABLED=true`.
- Use a dedicated Superset service user or role with the minimum permissions
  needed for dashboard work.
- Put MCP behind HTTPS.
- Preserve `Authorization` headers through the reverse proxy.
- Add network policy/firewall restrictions.
- Confirm Superset action logs record MCP calls.

### 9. Rollback

Rollback should be simple because MCP is isolated:

```sh
kubectl -n superset delete svc superset-mcp
kubectl -n superset delete deploy superset-mcp
```

Then restore the previous `superset_config.py` and `superset_bootstrap.sh`,
recreate `superset-config-full`, and leave the existing web/worker deployment
unchanged.

No database migration is part of this plan.

## First Dashboard Workflow After MCP Works

Use `scripts/iccm/dashboards/02_reporting_completeness_chv_followup.md` as the
first practical dashboard target because it validates the datasets and reporting
coverage before leadership charts depend on them.

Suggested MCP build order:

1. List datasets and confirm ICCM dataset IDs.
2. Fetch dataset metadata for `iccm_work.chv_completeness_fact`.
3. Generate read-only SQL checks for expected/actual/missing counts.
4. Generate preview links for the KPI and completeness trend charts.
5. Save reviewed charts.
6. Assemble the dashboard only after the core charts are accepted.
