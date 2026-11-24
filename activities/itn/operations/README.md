# ITN analytics refresh: operations

The facts in `itn_work` are refreshed by one procedure, `itn_work.itn_refresh()` (roadmap A6, built by
[scripts/60_build_itn_refresh.sql](../scripts/60_build_itn_refresh.sql)). On each run it:

- skips if another run is going;
- does nothing if no source row is newer than the last refresh;
- waits while a sync from the last 10 minutes may still be landing;
- otherwise refreshes both facts concurrently, so readers keep the previous data meanwhile;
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

No credential is stored: the service logs in as `postgres` through the local socket.
