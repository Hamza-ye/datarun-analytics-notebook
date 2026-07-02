-- Drop iccm_work objects that are explicitly removal-bound.
--
-- This intentionally uses plain DROP TABLE without CASCADE. If any database
-- dependency remains, the command must fail instead of silently removing
-- dependent objects.

BEGIN;

DROP TABLE IF EXISTS
    iccm_work.chv_assignment_roster,
    iccm_work.chv_submitted_work_fact,
    iccm_work.chv_service_volume_month_fact,
    iccm_work.chv_stock_pressure_month_fact,
    iccm_work.chv_reporting_readiness_month_fact,
    iccm_work.chv_supervision_visit_fact,
    iccm_work.chv_monthly_tfc_support_fact,
    iccm_work.chv_hf_catchment_support_slice,
    iccm_work.chv_admin_context;

COMMIT;
