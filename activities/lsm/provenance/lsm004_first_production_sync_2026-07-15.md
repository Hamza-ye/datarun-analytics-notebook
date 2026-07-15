# LSM 2026 First Production Sync

Date: 2026-07-15

Status: first operational production recognized; database reconciliation and
Superset draft validation passed

## Confirmed Production Boundary

Operations confirmed that activity start/end values are campaign dates; the
stored time component is not an operational boundary. Classification uses
`activity.start_date::date`.

- warehouse opening and closing balances recorded before 15 July are official;
- warehouse/field-team movements and field-team work start on 15 July;
- supervision follows the 15 July field-operations boundary;
- pre-campaign entomology before 15 July remains official baseline evidence;
- late reports use their form role and selected source/workday context rather
  than being rejected because they arrived later; and
- `last_modified_date` and Airbyte/event/tall times never change classification.

## Recognized First Production

The remote check recognized two official larvicide opening submissions:

| submission | submission creation | reported opening | normalized value | movement standing |
| --- | --- | ---: | ---: | --- |
| `GULNMwayfqu` | 2026-07-14 19:31:26 | 39 kg Limitor | 39,000 g | official warehouse opening; selected team not applicable |
| `LMbjncj7hEn` | 2026-07-15 09:18:39 | 45 kg Limitor | 45,000 g | official warehouse opening; selected team not applicable |

These are reported warehouse snapshots, not a reconciled inventory balance or
custody ledger. They remain separate from later team-directed journal/return
movements.

## Remote Check Result

`09_check_lsm_first_production_sync.sql` reported:

```text
first_production_status             operational_production_present
field production submissions       0
supervision production submissions 0
larvicide production submissions   2
entomology production submissions  37
```

All 15 database blocking invariants passed, including form-specific boundary
classification, movement-detail classification, selected workday, recorded
context, authority/metric reconciliation, entomology visit conservation, and
continued zero-state visibility. The daily operations suite also passed all
nine structural blocking checks. Fourteen pre-existing warnings remain visible
and none affects the two official warehouse rows.

## Superset Standing

The saved dashboard is `LSM July 2026 - Daily Operations` (ID `194`,
unpublished). Dataset/chart/dashboard ownership is assigned to `admin`. The
dashboard preserves native and normalized larvicide values and labels the
surface as reported quantities rather than inventory balance.

R02 chart-data validation returned the two observed Day-1 reporting teams.
After the remote PostgreSQL service recovered, the saved dashboard validator
and representative chart-data queries passed. L01 returned the two official
opening submissions as 84 kg Limitor and 84,000 normalized grams. Q02's exact
raw-lineage table remains in place with a visible instruction to overwrite-save
chart `633` once in the UI so Superset persists its query context.
