# LSM Operational Refresh Control

This directory retains the replayable host control for all seven exact public LSM
dashboard serving projections. During the July 2026 campaign the timer is
parked and refresh is an explicit manual operation through repository SQL.

Run `scripts/11_refresh_lsm_serving_projections.sql` after a completed Airbyte
source advance. It refreshes the small current team-identity dimension once,
then the seven metric projections sequentially. The manual operator verifies its
row-count footer before opening the dashboard.

The refresh computes the supporting identity dimension and seven projections
sequentially so only one layered calculation consumes PostgreSQL memory at a
time. Each concurrent replacement keeps its previous successful rows readable
until the new exact result is ready.

Airbyte extraction metadata is private controller input only. Dashboard time,
freshness, ordering, and tie-breaking continue to use the operational columns
defined by the LSM contract. Reference/configuration changes outside the three
canonical observation tables must explicitly run the tracked serving refresh
as part of their owning deployment.

Run from a repository checkout against `postgresql.lab`:

```bash
sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1 \
  -f activities/lsm/scripts/11_refresh_lsm_serving_projections.sql
```

The systemd service/timer files remain replayable artifacts, but they are not
the active campaign control and must not be installed or enabled without a new
explicit operating decision. No credential or secret is stored by either
path.
