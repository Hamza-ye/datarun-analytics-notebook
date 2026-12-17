# ITN live Excel workbooks (roadmap B8)

The operation room's Excel files, written on Linux by [itn_workbook.py](../scripts/itn_workbook.py) and refreshed by
Excel on Windows. Each sheet is an Excel table filled by its own Power Query query against PostgreSQL. This is the
structure the operation room's earlier monitoring workbooks used, with PostgreSQL in place of an Access file.

## The two workbooks

| Workbook | Sheets |
| --- | --- |
| Officer (`--officer CODE`) | Read me and "as of"; villages; team forecast; team by day; household candidates, those to check first (with their reasons); listed households not served in villages reported done, without record or beside a similar new name; duplicate pairs to check |
| Overview (`--overview`) | Read me and "as of"; districts; supervisors |

- **Officers:** an officer's workbook holds only that officer's teams. Until officers are set, a supervisor code
  works, since teams without an officer keep their supervisor's code.
- **Layout:** headers are Arabic, and hovering a header shows what the column means (from
  [inputs/itn_column_descriptions.csv](../inputs/README.md)). Sheets read right to left. Red marks late or short rows,
  green finished villages, amber candidates to look at: households to check, and listed households without record.
- **Pre-filled:** each file holds the rows its queries returned when it was written, so it reads before its first
  refresh.

## Making them

```bash
python3 activities/itn/scripts/itn.py workbook --officer S1027
python3 activities/itn/scripts/itn.py workbook --overview
```

- **Output:** saved outside the repository, since the candidates sheet holds household names: on the external drive
  (`itns-2026-outputs/workbooks`), else `~/itn_outputs/workbooks`.
- **Fallback:** each workbook's query code is saved beside it as a `.m` file, to paste into Power Query if Excel ever
  rejects the generated file.
- **Review copies:** `--target review` writes them from the replayed review data (`itn_review`), for a look only.
  The read-only login cannot read that schema, so those copies do not refresh.

## On the Windows machine

- **Driver:** Excel's PostgreSQL connector needs the Npgsql provider (4.0.x, installed with its GAC option), which
  takes administrator rights (roadmap B8.0).
- **Route:** the queries connect to `192.168.1.210:5432`, database `datarun_meta`, over WireGuard. The server offers
  TLS.
- **First refresh:** Excel asks for the database user and password once: `itn_reader`, whose password is in the
  private file on the server (see [operations](../operations/README.md)). Excel keeps them in the user's data source
  settings, never in the workbook. If Excel rejects the server's certificate, untick "Encrypt connection" in the data
  source settings; the WireGuard tunnel already encrypts the route.
- **Refresh:** on open and every 10 minutes; Data > Refresh All refreshes at once.
- **Filters** run in the database: the queries read plain views over the materialized views (`*_v`), so navigation
  and filtering work whether or not Power Query lists materialized views.
