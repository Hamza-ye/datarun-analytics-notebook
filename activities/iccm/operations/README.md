# ICCM Refresh Playbook

This directory contains replayable repository artifacts for ICCM refresh
control. Installing or enabling the timer is an explicit operator action; this
repository state alone does not change the host.

## Active Refresh Boundary

Slow-changing reference/context inputs:

- `iccm_work.iccm_chv_scope_input`
- `iccm_work.iccm_tfc_chv_authority_input`
- `iccm_work.iccm_chv_admin_district_input`

Event-source surfaces:

- `iccm_work.iccm_observed_participation`
- `iccm_work.iccm_observed_participation_context`
- `iccm_work.iccm_service_metric_period`
- `iccm_work.iccm_tfc_monthly_support_metric_period`
- `iccm_work.iccm_chv_tfc_monthly_service_comparison`
- `iccm_work.iccm_scope_quality_summary`

Do not refresh old `iccm_work.chv_*` tables, archived SQL, pivot-derived
surfaces, or `iccm_work.iccm_observed_work_overlay` as part of the active path.
Surface authority remains in
[../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md](../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md)
and
[../../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md](../../../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md).

## Manual Operation

Run from a repository checkout on `postgresql.lab` after the Airbyte source has
settled.

Refresh event-source surfaces:

```bash
sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1 \
  -f activities/iccm/scripts/54_refresh_iccm_event_source_surfaces.sql
```

Refresh reference/context inputs after settled assignment, team/user,
org-unit, or admin-reference changes:

```bash
sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1 \
  -f activities/iccm/scripts/55_refresh_iccm_reference_inputs.sql
```

After a reference/context refresh, run the event-source refresh so downstream
context, metrics, comparison, and visibility rows consume the new inputs.

If shared reference surfaces changed, run the owning upstream refresh first,
then ICCM reference, then ICCM event-source:

```bash
sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1 \
  -f upstream/12_refresh_ref_core_target_list.sql
```

Source-aware manual check without installing systemd:

```bash
sudo -u postgres env \
  PGDATABASE=datarun_meta \
  ICCM_SQL_DIRECTORY="$PWD/activities/iccm/scripts" \
  STATE_DIRECTORY=/tmp/datarun-analytics-iccm \
  activities/iccm/operations/refresh_iccm_if_source_advanced.sh
```

The source-aware wrapper skips unchanged source state, waits for the configured
settle window, and saves the source signature only after the event-source
refresh succeeds.

## Enable Schedule

Run from a repository checkout on `postgresql.lab`:

```bash
sudo activities/iccm/operations/install_iccm_refresh_timer.sh
```

This copies the tracked ICCM refresh artifacts into `/usr/local`, installs the
systemd unit/timer, reloads systemd, and enables the daily 19:30 Asia/Aden
timer with up to 5 minutes randomized delay. The timer runs only the
source-aware event-source refresh; reference/context refresh remains a manual or
separately scheduled operation.

## Check Status

```bash
systemctl status datarun-iccm-refresh.timer
systemctl list-timers datarun-iccm-refresh.timer
journalctl -u datarun-iccm-refresh.service -n 50 --no-pager
```

Run the scheduled service immediately:

```bash
sudo systemctl start datarun-iccm-refresh.service
```

## Disable Or Re-enable

Disable the schedule without removing installed files:

```bash
sudo systemctl disable --now datarun-iccm-refresh.timer
```

Re-enable it:

```bash
sudo systemctl enable --now datarun-iccm-refresh.timer
```

## Remove

Remove installed unit files and copied refresh artifacts:

```bash
sudo activities/iccm/operations/remove_iccm_refresh_timer.sh
```

Remove installed artifacts and the saved source-signature state:

```bash
sudo ICCM_REMOVE_STATE=1 activities/iccm/operations/remove_iccm_refresh_timer.sh
```
