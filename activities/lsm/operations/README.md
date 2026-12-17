# LSM Operational Refresh Control

The single operational refresh door is
[`scripts/11_refresh_lsm_serving_projections.sql`](../scripts/11_refresh_lsm_serving_projections.sql). It refreshes exactly four
active, finalized materialized surfaces:

```text
lsm_field_event_fact
lsm_supervision_event_fact
lsm_field_intervention_selection
lsm_village_workday_status
```

They refresh sequentially in dependency order. Regular views evaluate live and
need no refresh. Every other existing LSM materialization is deliberately
outside this door and retains its last accepted rows until it is separately
migrated or removed.

Run the door after the source state you want to serve has settled. Each
concurrent replacement keeps its previous successful rows readable until the
new exact result is ready. Do not patch or refresh one of the four objects
independently.

The refresh retains a five-minute statement guard. The command prints each
surface name and elapsed time; an error therefore identifies the exact step
that stopped. A timeout still fails the run and does not acknowledge the
source advance.

The optional scheduled controller may use transport metadata only to detect
and settle a source advance. Dashboard time, ordering, and tie-breaking use the
operational source columns defined by the LSM contract.

## When A Surface Is Missing

Run by hand when needed; it is not scheduled. A DataRun sync can recreate a source table and drop every relation built on it; the refresh then fails with
`relation ... does not exist`. Rebuild what is missing with the shared
[repair_surfaces.sh](../../../upstream/operations/repair_surfaces.sh), which reads [surfaces.tsv](surfaces.tsv).

## Configuration-Time Reference Refreshes

After settled activity, assignment, permission, template, or canonical-field
configuration changes, refresh the shared activity/template family first:

```bash
ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < upstream/16_refresh_ref_core_activity_template_semantics.sql
```

Assignment, team-form permission, and form-eligibility metadata changes much
less often than submissions. When an accepted LSM target-list rule is affected,
refresh the dynamic target list next:

```bash
ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < upstream/12_refresh_ref_core_target_list.sql
```

Then run the ordinary four-surface LSM refresh below. Neither shared reference
refresh belongs in the routine observation-data path. The fixed campaign-start
membership is not changed by the target-list refresh.

## Manual Campaign Refresh

1. Confirm the source rows you want served have settled in
   `data_submission`, `events`, and `tall_canonical`.
2. From the repository checkout on the operator workstation, stream the tracked
   SQL to `postgresql.lab` (use `192.168.1.210` if hostname resolution fails):

```bash
ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/11_refresh_lsm_serving_projections.sql
```

3. Run the four owning acceptance checks:

```bash
ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/23_check_lsm_field_event_fact.sql

ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/34_check_lsm_supervision_event_fact.sql

ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/27_check_lsm_field_intervention_selection.sql

ssh nmcp@postgresql.lab \
  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" \
  < activities/lsm/scripts/25_check_lsm_village_workday_status.sql
```

4. Reload the dashboard after all four commands pass. If a check reports that
   source and serving totals differ, wait for the source state to settle and
   replay the full four-surface refresh. The field-event check also prints
   source-review contradictions separately. Those findings preserve conflicting
   submitted statements for investigation and do not rewrite or reject an
   otherwise source-faithful fact.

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

The optional source-signature wrapper checks hourly from 06:00 through 19:00
Asia/Aden time, skips unchanged source state, waits for its configured settle
window, runs the same four-surface refresh, and accepts it with
[`23_check_lsm_field_event_fact.sql`](../scripts/23_check_lsm_field_event_fact.sql),
[`34_check_lsm_supervision_event_fact.sql`](../scripts/34_check_lsm_supervision_event_fact.sql),
[`27_check_lsm_field_intervention_selection.sql`](../scripts/27_check_lsm_field_intervention_selection.sql), and
[`25_check_lsm_village_workday_status.sql`](../scripts/25_check_lsm_village_workday_status.sql) before saving the source signature.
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
