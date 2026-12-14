# Dengue Superset Asset Registry

This file records saved Superset assets owned by the Al Jawf dengue campaign.
Preview-only work is not recorded. States are those of the date above each table.

## 2026-07-27

| asset | ID | title | source | status |
| --- | ---: | --- | --- | --- |
| virtual dataset | 207 | `dengue_campaign_event` | tracked atomic-event SQL | ready; 183 columns, source-derived bilingual lane names, and 10 managed metrics validated |
| virtual dataset | 208 | `dengue_indoor_target_cycle` | tracked target-cycle SQL | ready; 33 columns, no repeated population field, and 8 managed metrics validated |
| filter dataset | 211 | `dengue_campaign_filter_scope` | tracked assignment-domain SQL | ready; 28 columns, bilingual source-template lane label, no metrics, and non-empty filter values validated |
| virtual dataset | 213 | `dengue_campaign_target` | tracked campaign-target SQL | ready; 17 columns, 2 metrics, 68 target rows, and no planned-house field |
| dashboard | 202 | `غرفة عمليات مكافحة الضنك - الجوف 2026` | analytical datasets 207/208; filters from 211 | created unpublished; 18 charts, five tabs, and nine filters validated |
| entomology charts | 782–785 | `E01`–`E04` | dataset 207 | saved and query-validated |
| indoor fogging charts | 786–788 | `I01`–`I03` | dataset 208 | saved and query-validated |
| larval-control charts | 789–791 | `L01`–`L03` | dataset 207 | saved and query-validated |
| outdoor fogging charts | 792–793 | `O01`–`O02` | dataset 207 | saved and query-validated |
| campaign-summary charts | 794–799 | `S01`–`S06` | datasets 207/208 | saved and query-validated |
| campaign-target charts | 800–802 | `T01`–`T03` | dataset 213 | saved, query-validated, and intentionally unattached |

Dashboard route:
<https://analytics.nmcpye.org/superset/dashboard/dengue-aljawf-2026-operations/>
