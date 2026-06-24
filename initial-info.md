DB_NAME=datarun_meta
LINUX_AGENT_USER=dbverify
PG_ROLE=dbverify
dbverify schemas read access: analytics, public, gis, pivot, dims, external # those are all schemas names.
dbverify schemas write access: agent_work

db on vm: postgresql.lab, ip: 192.168.1.210
ssh: ssh nmcp@postgresql.lab.

tables we will work with: 
dims.dim_calendar
dims.dim_chv_list
dims.dim_health_facilities
dims.district_codes_mapping
dims.hfs_catchments
dims.m_villages_locations
--
"external".m_data_classes
"external".malaria_data_post_2023
"external".malaria_data_pre_2023
---
pivot.fact_chv_monthly_data_tfc
pivot.fact_iccm_awarness_sessions
pivot.fact_iccm_cases_register
pivot.fact_iccm_stock_consumption
pivot.fact_iccm_supervision_502
pivot.fact_iccm_supporting_supervision_501
---
public.activity
public."assignment"
public.data_template
public.org_unit
public.team
public.team_managed_teams
public.team_user
---
iccm.chv_malaria_data
iccm.dim_chv_list
---
