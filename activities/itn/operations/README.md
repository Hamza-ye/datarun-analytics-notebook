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
[`refresh_itn.sh`](refresh_itn.sh) as `postgres` over the local socket every 10 minutes. It is the same pattern as LSM's timer.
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

**Self-repair.** A sync can recreate a source table with `DROP … CASCADE`, which drops every view built on it, as
happened on 2026-11-25 ([itn011](../provenance/itn011_itn_work_build_2026-11-24.md)). So before each run,
[`refresh_itn.sh`](refresh_itn.sh) checks that every ITN relation exists. If any is missing, it rebuilds that layer from the build files
the installer deploys to `/usr/local/share/datarun-analytics/activities/itn/scripts/`, logs a `rebuilt` row, and
forces a refresh. **Rerun the installer whenever a build file it lists changes**, so a repair never brings back an old
definition. To deploy from this machine (each deploy overwrites the staging folder `~/datarun-analytics-deploy` on
the server, so nothing needs deleting):

```bash
tar -czf - activities/itn/operations activities/itn/scripts \
  | ssh nmcp@postgresql.lab 'mkdir -p ~/datarun-analytics-deploy && tar -xzf - -C ~/datarun-analytics-deploy && sudo bash ~/datarun-analytics-deploy/activities/itn/operations/install_itn_refresh_timer.sh'
```

No credential is stored: the service logs in as `postgres` through the local socket.

## Matching extensions

[install_matching_extensions.sql](install_matching_extensions.sql) installed `fuzzystrmatch` and `pg_trgm` in schema
`extensions` on `datarun_meta` (owner's go, 2026-11-25). The duplicate pairs use `fuzzystrmatch`'s edit distance.

## Read-only login for Excel (B8) and the report links

[create_itn_reader_role.sql](create_itn_reader_role.sql) created `itn_reader` on 2026-11-24, on the owner's go. Its
random password is in `/home/nmcp/.config/datarun-analytics/itn_reader.password` on postgresql.lab (mode 600).

- Every session is read-only, with a 60-second statement timeout and a limit of 60 connections.
- It reads `itn_work` only. Its views run with their owner's rights, so the role needs no access to `public`.
- The password was set as a SCRAM hash, so it never appeared on a command line or in a log.
- The existing `pg_hba.conf` rules already allow password logins from the WireGuard range and the LAN.

## Report links (W6)

`datarun-itn-links` serves the deck and the workbooks at links, without household names. The service is
[itn_links.py](../scripts/itn_links.py), whose docstring lists the links. It listens on port 8090 of postgresql.lab,
so it is reachable from the LAN and over WireGuard at `http://192.168.1.210:8090/itn/`. Making it public means a
route from IT's nginx to that address; the service itself does not change.

- **Where, and why there:** beside the refresh and the database it reads. The Superset cluster has no image registry
  and no ingress, so running it there would need a hosted image, new cluster objects and a new address.
- **Login:** it runs as the OS user `itn_reader`. The local peer rule logs that user in as the read-only role of the
  same name (above), so no password is stored for it.
- **Load:** each file is built on its first opening after a refresh, then kept in memory until the next refresh.
  At most two builds run at once, the service uses at most one core and 1 GB, and the role's 60-second statement
  timeout still applies.

**Install or update** (installed on the owner's go), from this machine:

```bash
tar -czf - activities/itn/operations activities/itn/scripts \
  | ssh nmcp@postgresql.lab 'mkdir -p ~/datarun-analytics-deploy && tar -xzf - -C ~/datarun-analytics-deploy && sudo bash ~/datarun-analytics-deploy/activities/itn/operations/install_itn_links.sh'
```

Rerun it whenever `itn.py`, `itn_workbook.py`, `itn_briefing.py` or `itn_links.py` changes.
[install_itn_links.sh](install_itn_links.sh) adds the following:

- the packages `python3-venv`, `libreoffice-impress-nogui`, `fonts-noto-core` and `fonts-crosextra-carlito`;
- the system user `itn_reader`;
- the Python libraries in [links_requirements.txt](links_requirements.txt), in `/opt/datarun-itn-links/venv`;
- the four scripts in `/usr/local/share/datarun-analytics/activities/itn/scripts/`;
- the unit [datarun-itn-links.service](systemd/datarun-itn-links.service);
- the folder `/var/lib/datarun-itn-links`, which holds LibreOffice's profile.

**Check it:**

```bash
systemctl status datarun-itn-links.service
journalctl -u datarun-itn-links.service -n 30 --no-pager
curl -s http://192.168.1.210:8090/itn/health
```

**Stop it** (the files stay): `sudo systemctl disable --now datarun-itn-links.service`.

**Remove it.** The database role stays, since Excel uses it.

```bash
sudo systemctl disable --now datarun-itn-links.service
sudo rm /etc/systemd/system/datarun-itn-links.service && sudo systemctl daemon-reload
sudo rm -rf /opt/datarun-itn-links /var/lib/datarun-itn-links
sudo rm /usr/local/share/datarun-analytics/activities/itn/scripts/{itn.py,itn_workbook.py,itn_briefing.py,itn_links.py}
sudo userdel itn_reader
sudo apt-get remove libreoffice-impress-nogui fonts-noto-core fonts-crosextra-carlito python3-venv && sudo apt-get autoremove
```
