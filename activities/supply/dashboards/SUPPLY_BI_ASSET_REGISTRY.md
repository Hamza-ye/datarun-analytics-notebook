# Supply BI Asset Registry

Date updated: 2026-07-15

## Malaria Service and HF Stock Alignment

Status on that date: built unpublished, technically validated.

| asset | ID | title or source |
| --- | ---: | --- |
| dashboard | 192 | `Malaria Service and HF Stock Alignment` |
| dataset | 179 | `supply_work.supply_hf_malaria_service_alignment_semantic` |
| chart | 586 | `mRDT per reported RDT examination \| Latest ready month` |
| chart | 587 | `ACT courses per confirmed case \| Latest ready month` |
| chart | 588 | `Primaquine tablets per confirmed case \| Latest ready month` |
| chart | 589 | `HFs in latest comparison` |
| chart | 590 | `mRDT per reported RDT examination` |
| chart | 591 | `ACT courses per confirmed case` |
| chart | 592 | `Primaquine tablets per confirmed case` |
| chart | 593 | `Service and stock alignment \| +1 together, 0 no stable pattern, -1 opposite` |
| chart | 594 | `ACT20 courses per confirmed case under 5` |
| chart | 595 | `Primaquine 7.5 mg tablets per confirmed case under 5` |
| chart | 596 | `Artesunate ampoules per malaria inpatient admission` |
| chart | 597 | `Governorates \| Select a row to filter districts` |
| chart | 598 | `Districts \| Select a row to filter HFs` |
| chart | 599 | `Health facilities \| Result and exact comparison dates` |
| chart | 600 | `Excluded row details \| When needed` |
| chart | 601 | `Excluded from indicator \| Select a reason to see its effect` |
| chart | 602 | `Effect if available data were included \| Diagnostic only` |

Dashboard 192 consumes only dataset 179. Its strict ratios use exact HF code,
exact stock-interval coverage, and ratio-of-sums. Its separate diagnostic
metrics exist only to demonstrate the measurable impact of excluded rows under
cross-filter.

## HF Stock, Use & Reporting Coverage

Status on that date: built unpublished, technically validated.

| asset | ID | title or source |
| --- | ---: | --- |
| dashboard | 191 | `HF Stock, Use & Reporting Coverage` |
| dataset | 176 | `supply_work.supply_hf_inventory_latest_position_semantic` |
| dataset | 177 | `supply_work.supply_hf_inventory_monthly_change_semantic` |
| dataset | 178 | `supply_work.supply_hf_reporting_coverage_semantic` |
| chart | 579 | `HF Stock - Expected HFs | المرافق المتوقعة` |
| chart | 580 | `HF Stock - HFs Reporting | المرافق التي أرسلت` |
| chart | 581 | `HF Stock - Usable HF Reports | تقارير صالحة` |
| chart | 582 | `HF Stock - Usable Reporting Coverage % | نسبة التغطية` |
| chart | 569 | `HF Stock - RDT Apparent Use (Cassettes)` |
| chart | 570 | `HF Stock - ACT Apparent Use (Treatment Courses)` |
| chart | 571 | `HF Stock - Primaquine Apparent Use (Tablets)` |
| chart | 572 | `HF Stock - Artesunate Injection Apparent Use (Ampoules)` |
| chart | 583 | `HF Stock - Monthly Reporting Status | حالة التقارير` |
| chart | 584 | `HF Stock - Universal Product Reporting Coverage % | تغطية الأصناف` |
| chart | 567 | `HF Stock - Positions Still From Campaign Opening` |
| chart | 568 | `HF Stock - Latest Positions Reporting Zero` |
| chart | 575 | `HF Stock - Latest Position Source By Product` |
| chart | 576 | `HF Stock - Latest Zero Positions By Governorate` |
| chart | 585 | `HF Stock - Reporting Follow-up HF Detail | قائمة المتابعة` |
| chart | 577 | `HF Stock - Apparent Use HF Detail` |
| chart | 578 | `HF Stock - Latest Position HF Detail` |

Dashboard 191 consumes exactly datasets 176, 177, and 178. Dashboard 190 and
Task36/Task37/Task39 reporting surfaces are not inputs.

## AMDD/Routine Boundary Investigation

Status on that date: validated, investigative.

| asset | ID | title or source |
| --- | ---: | --- |
| dashboard | 190 | `AMDD/Routine Boundary Investigation` |
| dataset | 171 | `supply_work.supply_amdd_routine_boundary_reporting_projection` |
| dataset | 172 | `supply_work.supply_amdd_routine_boundary_issue_queue` |
| dataset | 173 | `supply_work.supply_amdd_routine_boundary_source_trace` |
| dataset | 174 | `supply_work.supply_amdd_boundary_stock_position_dashboard` |
| dataset | 175 | `supply_work.supply_amdd_boundary_mu_stock_summary_dashboard` |
| chart | 549 | `AMDD Boundary - Stock Positions Modeled` |
| chart | 550 | `AMDD Boundary - Current Stock Quantity` |
| chart | 539 | `AMDD Boundary - HFs With Stockout` |
| chart | 540 | `AMDD Boundary - HFs Near Stockout` |
| chart | 543 | `AMDD Boundary - First Look Summary` |
| chart | 544 | `AMDD Boundary - MU Stock Risk Summary` |
| chart | 545 | `AMDD Boundary - Issue Class Drilldown` |
| chart | 546 | `AMDD Boundary - Monthly Stock Risk Trend` |
| chart | 547 | `AMDD Boundary - HF Product Stock Queue` |
| chart | 548 | `AMDD Boundary - Stock Change Drilldown` |
| chart | 538 | `AMDD Boundary - Source Trace Coverage` |

Dashboard 190 is a separate investigative surface. It is not an input to the
HF inventory or malaria service-alignment dashboards.
