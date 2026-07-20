# LSM Operational Refresh Control

This directory retains the replayable host control for the materialized field
and supervision event facts, the field intervention-selection companion, the
target/workday status, and seven current operational dashboard projections.
The tracked timer checks hourly from 06:00 through 19:00 Asia/Aden time and
runs only when the source signature advances after the settle window. It does
not run missed daytime checks as night catch-up runs. The data-quality
projection is excluded and retains its last successful materialization pending
a separate optimization pass.

Run `scripts/11_refresh_lsm_serving_projections.sql` after a completed Airbyte
source advance. It refreshes the small current team-identity dimension, the
field and supervision event facts, the intervention-selection companion, the
target/workday status, and the seven operational projections sequentially. The
manual operator verifies its row-count footer before opening the dashboard.

`Completed` means the Airbyte job has finished applying `data_submission`,
`events`, and `tall_canonical`; matching record totals alone do not prove that
their values are settled. If the post-refresh conservation checks show that
those inputs advanced during the refresh, wait for the Airbyte job to finish
and replay this same full repository script. Do not patch individual dashboard
tables on the host.

The refresh computes the supporting identity dimension, facts, companions,
and seven operational projections sequentially so only one layered
calculation consumes PostgreSQL memory at a time. Each concurrent replacement
keeps its previous successful rows readable until the new exact result is
ready.

The refresh retains a five-minute statement guard. The command prints each
projection name and elapsed time; an error therefore identifies the exact step
that stopped. A timeout still fails the run and does not acknowledge the
source advance.

Airbyte extraction metadata is private controller input only. Dashboard time,
freshness, ordering, and tie-breaking continue to use the operational columns
defined by the LSM contract. Reference/configuration changes outside the three
canonical observation tables use their owning refresh before the tracked
serving refresh.

## Target-List Refresh

Assignment, team-form permission, and form-eligibility metadata changes much
less often than submissions. After such a change has settled, refresh only the
dynamic reference target list first:

```bash
ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < upstream/12_refresh_ref_core_target_list.sql
```

Then run the ordinary LSM serving refresh below. Do not add the target-list
refresh to the hourly field-data path. The fixed campaign-start membership is
not changed by this command.

## Manual Campaign Refresh

1. Confirm the hourly Airbyte job has finished, not merely that its three table
   totals look equal.
2. From the repository checkout on the operator workstation, stream the tracked
   SQL to `postgresql.lab` (use `192.168.1.210` if hostname resolution fails):

```bash
ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/11_refresh_lsm_serving_projections.sql
```

3. Run the current management-story and target/workday acceptance checks:

```bash
ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/20_check_lsm_management_story.sql

ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/25_check_lsm_village_workday_status.sql

ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/27_check_lsm_field_intervention_selection.sql

ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/34_check_lsm_supervision_event_fact.sql
```

4. Reload the dashboard after all four commands pass. If a check reports that
   source and serving totals differ, wait for the Airbyte job to finish and
   replay the full refresh; do not refresh one serving table independently.

## PostgreSQL OOM Recovery

Use this only when a refresh or dashboard request fails because PostgreSQL is
shutting down. Close dashboard tabs and stop retrying the refresh first.

Check the unit, readiness, and kernel evidence:

```bash
ssh nmcp@postgresql.lab '
systemctl --no-pager --full status postgresql@18-main
sudo -u postgres pg_isready -d datarun_meta
sudo journalctl -k --since "15 minutes ago" --no-pager \
  | grep -E "oom-kill|Out of memory: Killed process"
free -h
'
```

If the unit is merely `failed` or `inactive`, try the normal recovery first:

```bash
ssh nmcp@postgresql.lab '
sudo systemctl reset-failed postgresql@18-main
sudo systemctl start postgresql@18-main
'
```

If it remains stuck in `deactivating (stop-sigterm)` after an OOM and
`pg_isready` reports that the database is shutting down, terminate only the
already-stuck PostgreSQL unit and start it cleanly:

```bash
ssh nmcp@postgresql.lab '
sudo systemctl kill --kill-who=all --signal=SIGKILL postgresql@18-main
sudo systemctl reset-failed postgresql@18-main
sudo systemctl start postgresql@18-main
sudo -u postgres pg_isready -d datarun_meta
sudo -u postgres psql -X -d datarun_meta -Atqc \
  "SELECT current_database(), pg_is_in_recovery();"
systemctl --no-pager --full status postgresql@18-main
'
```

Acceptance is `accepting connections`, `datarun_meta|f`, and
`active (running)`. Use `nmcp@192.168.1.210` if the hostname is unavailable.
Do not reboot the VM for this known stuck-unit state. Do not use the kill path
when PostgreSQL is still serving normally, and do not rerun the refresh until
the service is accepted and dashboard query pressure has stopped.

## Optional Scheduled Refresh

The simplest campaign schedule is the existing source-signature wrapper. Its
timer checks hourly from 06:00 through 19:00 Asia/Aden time, skips unchanged
source state, waits at least 10 minutes after the latest Airbyte extraction
timestamp, runs the same sequential
refresh, and accepts it with `20_check_lsm_management_story.sql`,
`25_check_lsm_village_workday_status.sql`, and
`27_check_lsm_field_intervention_selection.sql` before saving the source
signature.
A refresh that overlaps advancing source fails acceptance without acknowledging
that signature and is retried on a later timer run. This gives one controlled
refresh per settled hourly source advance without coupling dashboard time
semantics to Airbyte metadata.

From a repository checkout on `postgresql.lab`, install the tracked files and
enable the timer:

```bash
sudo activities/lsm/operations/install_lsm_quality_refresh_timer.sh
```

Check status and recent results:

```bash
systemctl status datarun-lsm-quality-refresh.timer
systemctl list-timers datarun-lsm-quality-refresh.timer
journalctl -u datarun-lsm-quality-refresh.service -n 30 --no-pager
```

Run the source-aware refresher immediately, without waiting for the timer:

```bash
sudo systemctl start datarun-lsm-quality-refresh.service
```

Disable and re-enable the schedule without removing its files:

```bash
sudo systemctl disable --now datarun-lsm-quality-refresh.timer
sudo systemctl enable --now datarun-lsm-quality-refresh.timer
```

The systemd service/timer files remain replayable artifacts, but they are not
the active campaign control and must not be installed or enabled without a new
explicit operating decision. No credential or secret is stored by either
path.
