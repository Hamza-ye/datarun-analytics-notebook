# Dengue Superset Asset Registry

This file records saved Superset assets owned by the Al Jawf dengue campaign.
Preview-only work is not recorded.

## 2026-07-27

| asset | ID | title | source | status |
| --- | ---: | --- | --- | --- |
| virtual dataset | 207 | `dengue_campaign_event` | `SELECT * FROM dengue_work.dengue_event_fact` | ready; 179 columns and 10 managed metrics validated |
| virtual dataset | 208 | `dengue_indoor_target_cycle` | tracked target-cycle SQL | ready; 33 columns and 8 managed metrics validated |
| dashboard | 202 | `غرفة عمليات مكافحة الضنك - الجوف 2026` | datasets 207/208 | published; 18 charts, five tabs, and nine filters validated |
| entomology charts | 782–785 | `E01`–`E04` | dataset 207 | saved and query-validated |
| indoor fogging charts | 786–788 | `I01`–`I03` | dataset 208 | saved and query-validated |
| larval-control charts | 789–791 | `L01`–`L03` | dataset 207 | saved and query-validated |
| outdoor fogging charts | 792–793 | `O01`–`O02` | dataset 207 | saved and query-validated |
| campaign-summary charts | 794–799 | `S01`–`S06` | datasets 207/208 | saved and query-validated |

Published URL:
<https://analytics.nmcpye.org/superset/dashboard/dengue-aljawf-2026-operations/>
