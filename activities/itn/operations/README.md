# ITN analytics refresh: operations

The facts in `itn_work` are refreshed by one procedure, `itn_work.itn_refresh()` (roadmap A6, built by
[scripts/60_build_itn_refresh.sql](../scripts/60_build_itn_refresh.sql)). On each run it:

- skips if another run is going;
- does nothing if no source row is newer than the last refresh, except refresh progress, whose late-start and
  overrunning flags move with the clock;
- waits while a sync from the last 10 minutes may still be landing;
- otherwise refreshes the two facts and the progress view concurrently, so readers keep the previous data meanwhile;
- rolls back if an integrity check fails, and logs every run to `itn_work.itn_refresh_log`.

**Run by hand** from this repository:

```bash
python3 activities/itn/scripts/itn.py refresh [--force]
```

**Schedule.** The owner chose a server-side timer on `postgresql.lab`, which needs no database restart. It runs
`refresh_itn.sh` as `postgres` over the local socket every 10 minutes. It is the same pattern as LSM's timer.
**Install it only on the owner's go,** from a repository checkout on the server:

```bash
sudo activities/itn/operations/install_itn_refresh_timer.sh
```

**Check it:**

```bash
systemctl list-timers datarun-itn-refresh.timer
journalctl -u datarun-itn-refresh.service -n 30 --no-pager
psql -d datarun_meta -c "SELECT run_id, outcome, finished_at, newest_source_at, message FROM itn_work.itn_refresh_log ORDER BY run_id DESC LIMIT 10"
```

**Stop it** (the files stay): `sudo systemctl disable --now datarun-itn-refresh.timer`.

**Self-repair.** A sync can recreate a source table with `DROP … CASCADE`, which drops every view built on it. On
2026-11-25 a recreated `public.events` dropped the facts and both progress views, and refreshes failed for 80 minutes.
So before each run, `refresh_itn.sh` checks that every ITN relation exists. If any is missing, it rebuilds that layer
from the build files the installer deploys to `/usr/local/share/datarun-analytics/activities/itn/scripts/`, logs a
`rebuilt` row, and forces a refresh. **Rerun the installer whenever those build files change** (20, 30, 31, 32, 40,
42), so a repair never brings back an old definition. To deploy from this machine:

```bash
tar -czf - activities/itn/operations activities/itn/scripts/{20,30,31,32,40,42}_build_*.sql \
  | ssh nmcp@postgresql.lab 'd=$(mktemp -d); tar -xzf - -C "$d"; sudo bash "$d/activities/itn/operations/install_itn_refresh_timer.sh"; rm -rf "$d"'
```

No credential is stored: the service logs in as `postgres` through the local socket.

## Matching extensions

[install_matching_extensions.sql](install_matching_extensions.sql) installed `fuzzystrmatch` and `pg_trgm` in schema
`extensions` on `datarun_meta` (owner's go, 2026-11-25). The duplicate pairs use `fuzzystrmatch`'s edit distance.

## Read-only login for Excel (B8)

[create_itn_reader_role.sql](create_itn_reader_role.sql) created `itn_reader` on 2026-11-24, on the owner's go. Its
random password is in `/home/nmcp/.config/datarun-analytics/itn_reader.password` on postgresql.lab (mode 600).

- Every session is read-only, with a 60-second statement timeout and a limit of 60 connections.
- It reads `itn_work` only. Its views run with their owner's rights, so the role needs no access to `public`.
- The password was set as a SCRAM hash, so it never appeared on a command line or in a log.
- The existing `pg_hba.conf` rules already allow password logins from the WireGuard range and the LAN.
