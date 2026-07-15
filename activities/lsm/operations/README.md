# LSM Operational Refresh Control

This directory owns the replayable host control that keeps all six exact public
LSM dashboard serving projections aligned with advancing canonical data. The
existing `datarun-lsm-quality-refresh` unit name is retained as the stable
deployed control identity; its service description and refresh SQL cover every
declared serving projection.

The timer checks every 15 minutes. It refreshes only when the relevant
`data_submission`, `events`, or `tall_canonical` source signature changes and
the latest extraction has settled for ten minutes. This naturally follows the
hourly campaign sync and the six-hour normal sync without hardcoding campaign
duration or running a costly refresh on every timer tick.

When advancement is accepted, the refresh computes the six projections
sequentially so only one layered calculation consumes PostgreSQL memory at a
time. Each concurrent replacement keeps its previous successful rows readable
until the new exact result is ready.

Airbyte extraction metadata is private controller input only. Dashboard time,
freshness, ordering, and tie-breaking continue to use the operational columns
defined by the LSM contract. Reference/configuration changes outside the three
canonical observation tables must explicitly run the tracked serving refresh
as part of their owning deployment.

Install or replay from a repository checkout on `postgresql.lab`:

```bash
sudo activities/lsm/operations/install_lsm_quality_refresh_timer.sh
sudo systemctl start datarun-lsm-quality-refresh.service
systemctl --no-pager status datarun-lsm-quality-refresh.timer
journalctl -u datarun-lsm-quality-refresh.service --since today
```

The service runs as `postgres` over the local Unix socket. It stores only the
last successfully applied source signature under the systemd-managed state
directory. If the machine is rebuilt or the state file is absent, the first
settled run performs an exact refresh and recreates the state. No credential or
secret is stored by this control.
