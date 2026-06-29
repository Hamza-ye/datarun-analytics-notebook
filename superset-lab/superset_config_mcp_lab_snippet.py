# Superset 6.1 MCP lab-only config.
#
# Security note:
# - This disables MCP authentication and maps every MCP request to the Superset
#   `admin` user.
# - Keep the `superset-mcp` Service as ClusterIP.
# - Do not expose this through LoadBalancer or ingress unless JWT auth is enabled.

MCP_AUTH_ENABLED = False
MCP_DEV_USERNAME = "admin"
MCP_RBAC_ENABLED = True
MCP_SERVICE_HOST = "0.0.0.0"
MCP_SERVICE_PORT = 5008
MCP_SERVICE_URL = "http://superset-mcp.superset.svc.cluster.local:5008"
