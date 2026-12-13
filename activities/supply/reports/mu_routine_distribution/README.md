# Routine malaria-unit distribution report (management, December 2026)

A one-off report requested by management: medicines redistributed through the malaria units in routine work (outside
the campaign), by product, year and unit, and the number of facilities each unit supplied, for 2025 and 2026. It sits
outside the supply contracts and creates no database object.

## Run

```bash
uv run --with openpyxl python3 activities/supply/reports/mu_routine_distribution/mu_routine_distribution.py
```

The workbook is written to `~/supply_outputs/mu_routine_distribution_<date>.xlsx` (`--out` to change). Rerun after
an Airbyte sync to pick up new forms. The three `SELECT` files run read-only over ssh and psql.

## Rules

- **Source:** monthly product rows of `health_facility_supply_301` (activity `malariaunits_hfs`) whose supply team is
  `malaria_unit`. Campaign supply has its own supply-team value and is not included.
- **Quantities:** "received" (`received_quantity`) and "redistributed" (`redistributed_quantity`) appear side by
  side. Units fill them inconsistently: some record their delivery to the facility in one field, some in the other,
  some in both.
- **Month:** `month_name` gives the month. `supply_date` gives the year, and a month later than `supply_date`'s month
  belongs to the previous year.
- **Duplicates:** for one facility, product and month, the latest form wins. Repeated lines inside that form are
  summed.
- **Unit:** the unit of the submitting team, through team user → MU staff user group → MU org-unit group, matched as
  in [the ref_core spine](../../../../upstream/04_build_ref_core_minimal_spine.sql). A team without an MU group takes
  its sibling teams' unit (same two-digit code prefix). The facility's catchment unit is shown beside it.
- **Facilities:** facilities with more than zero received, counted per unit and year.
- **Cross-check sheet:** `hf_receipt_902` and `disbursement_invoice_903` lines in their own categories and pack units.
  These are not added to the main tables, and the invoice's direction is unsettled
  ([ADR-001](../../stock_domain/decisions/ADR-001-ROUTINE-ACTIVITY-TEMPLATE-SEMANTIC-ROLES.md)).
