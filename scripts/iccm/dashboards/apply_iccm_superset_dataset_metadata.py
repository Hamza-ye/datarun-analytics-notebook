from superset.app import create_app


DATASETS = {
    169: {
        "name": "iccm_service_metric_period",
        "description": (
            "Current-path ICCM direct CHV service metric period dataset. Use for "
            "direct CHV awareness and case-register service metrics. It is not a "
            "TFC monthly source, completeness/readiness contract, stock "
            "ledger/custody surface, or denominator surface."
        ),
        "main_dttm_col": "period_start_date",
        "metrics": [
            {
                "name": "direct_chvs",
                "expression": "COUNT(DISTINCT COALESCE(observed_chv_team_uid, observed_chv_code_norm, observed_chv_team_code))",
                "description": "CHVs with direct service rows in the selected data.",
            },
            {
                "name": "direct_source_work_items",
                "expression": "SUM(source_work_item_count)",
                "description": "Direct CHV submitted service work items.",
            },
            {
                "name": "direct_awareness_sessions",
                "expression": "SUM(awareness_session_count)",
                "description": "Direct CHV awareness sessions.",
            },
            {
                "name": "direct_awareness_beneficiaries",
                "expression": "SUM(awareness_beneficiaries_total)",
                "description": "People reached through direct CHV awareness sessions.",
            },
            {
                "name": "direct_case_rows",
                "expression": "SUM(case_row_count)",
                "description": "Direct CHV case-register rows.",
            },
            {
                "name": "direct_tested_cases",
                "expression": "SUM(case_tested_count)",
                "description": "Direct CHV case rows with a test performed.",
            },
            {
                "name": "direct_positive_cases",
                "expression": "SUM(case_positive_count)",
                "description": "Direct CHV positive malaria cases.",
            },
            {
                "name": "direct_test_positivity",
                "expression": "SUM(case_positive_count)::numeric / NULLIF(SUM(case_tested_count), 0)",
                "description": "Share of tested direct CHV cases that were positive.",
                "d3format": ".2%",
            },
            {
                "name": "direct_treated_cases",
                "expression": "SUM(case_managed_treatment_count)",
                "description": "Direct CHV cases recorded as managed by treatment.",
            },
            {
                "name": "direct_referred_cases",
                "expression": "SUM(case_referral_count)",
                "description": "Direct CHV cases referred.",
            },
            {
                "name": "direct_warning_items",
                "expression": "SUM(warning_work_item_count)",
                "description": "Direct service items with warning status.",
            },
            {
                "name": "direct_warning_item_rate",
                "expression": "SUM(warning_work_item_count)::numeric / NULLIF(SUM(source_work_item_count), 0)",
                "description": "Share of direct service work items carrying warning status.",
                "d3format": ".2%",
            },
        ],
    },
    170: {
        "name": "iccm_tfc_monthly_support_metric_period",
        "description": (
            "Current-path ICCM TFC monthly support metric period dataset. Use for "
            "TFC-reported monthly support and reconciliation values. It is not "
            "direct CHV service truth, final completeness/readiness, or stock "
            "ledger/custody."
        ),
        "main_dttm_col": "period_start_date",
        "metrics": [
            {
                "name": "tfc_reporting_chvs",
                "expression": "COUNT(DISTINCT COALESCE(target_chv_team_uid, target_chv_code_norm, target_chv_org_unit_uid))",
                "description": "Target CHVs appearing in TFC monthly support reports.",
            },
            {
                "name": "tfc_report_rows",
                "expression": "SUM(source_work_item_count)",
                "description": "TFC monthly report source rows.",
            },
            {
                "name": "tfc_probable_cases",
                "expression": "SUM(tfc_reported_probable_cases)",
                "description": "Cases reported by TFC monthly reports as probable.",
            },
            {
                "name": "tfc_tested_cases",
                "expression": "SUM(tfc_reported_mrdt_tested_cases)",
                "description": "Cases reported by TFC monthly reports as tested by mRDT.",
            },
            {
                "name": "tfc_confirmed_positive_cases",
                "expression": "SUM(tfc_reported_confirmed_positive_cases)",
                "description": "TFC-reported PF/PV/mixed positives.",
            },
            {
                "name": "tfc_test_positivity",
                "expression": "SUM(tfc_reported_confirmed_positive_cases)::numeric / NULLIF(SUM(tfc_reported_mrdt_tested_cases), 0)",
                "description": "Share of TFC-reported tested cases that were positive.",
                "d3format": ".2%",
            },
            {
                "name": "tfc_treated_cases",
                "expression": "SUM(tfc_reported_treated_cases)",
                "description": "TFC-reported treated cases.",
            },
            {
                "name": "tfc_referred_cases",
                "expression": "SUM(tfc_reported_referred_cases)",
                "description": "TFC-reported referred cases.",
            },
            {
                "name": "tfc_education_sessions",
                "expression": (
                    "SUM(tfc_reported_lsm_education_sessions) + "
                    "SUM(tfc_reported_itns_usage_education_sessions) + "
                    "SUM(tfc_reported_malaria_transmission_education_sessions)"
                ),
                "description": "TFC-reported education sessions across LSM, ITN usage, and malaria transmission.",
            },
            {
                "name": "tfc_mrdt_received",
                "expression": "SUM(tfc_reported_mrdt_received)",
                "description": "TFC-reported mRDT quantities received by CHVs.",
            },
            {
                "name": "tfc_act_received",
                "expression": "SUM(tfc_reported_act_received)",
                "description": "TFC-reported ACT quantities received by CHVs.",
            },
            {
                "name": "tfc_mrdt_stockout_reports",
                "expression": "SUM(tfc_reported_mrdt_stockout_reports)",
                "description": "TFC reports where mRDT stockout was reported.",
            },
            {
                "name": "tfc_act_stockout_reports",
                "expression": "SUM(tfc_reported_act_stockout_reports)",
                "description": "TFC reports where ACT stockout was reported.",
            },
            {
                "name": "tfc_warning_item_rate",
                "expression": "SUM(warning_work_item_count)::numeric / NULLIF(SUM(source_work_item_count), 0)",
                "description": "Share of TFC monthly support rows carrying warning status.",
                "d3format": ".2%",
            },
        ],
    },
    168: {
        "name": "iccm_chv_tfc_monthly_service_comparison",
        "description": (
            "Current-path ICCM CHV/month direct-vs-TFC source comparison dataset. "
            "Use for source presence, side-by-side values, and comparable deltas. "
            "It is not a single source of truth, generated target-list "
            "completeness, stock ledger/custody, or denominator surface."
        ),
        "main_dttm_col": "period_start_date",
        "metrics": [
            {
                "name": "comparison_chv_months",
                "expression": "COUNT(*)",
                "description": "CHV/month rows where at least one source exists.",
            },
            {
                "name": "comparison_chvs",
                "expression": "COUNT(DISTINCT comparison_chv_join_key)",
                "description": "CHVs appearing in direct or TFC monthly source streams.",
            },
            {
                "name": "both_source_rows",
                "expression": "SUM(CASE WHEN source_presence_status = 'both_sources' THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with both direct and TFC source present.",
            },
            {
                "name": "direct_only_rows",
                "expression": "SUM(CASE WHEN source_presence_status = 'direct_chv_only' THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with direct CHV source only.",
            },
            {
                "name": "tfc_only_rows",
                "expression": "SUM(CASE WHEN source_presence_status = 'tfc_monthly_only' THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with TFC monthly source only.",
            },
            {
                "name": "rows_with_value_difference",
                "expression": "SUM(CASE WHEN has_comparable_metric_difference THEN 1 ELSE 0 END)",
                "description": "CHV/month rows where comparable values differ.",
            },
            {
                "name": "value_difference_rate",
                "expression": "SUM(CASE WHEN has_comparable_metric_difference THEN 1 ELSE 0 END)::numeric / NULLIF(COUNT(*), 0)",
                "description": "Share of comparison rows where comparable values differ.",
                "d3format": ".2%",
            },
            {
                "name": "abs_case_row_delta",
                "expression": "SUM(ABS(delta_case_rows_vs_tfc_probable_cases))",
                "description": "Absolute gap between direct case rows and TFC probable cases.",
            },
            {
                "name": "abs_positive_delta",
                "expression": "SUM(ABS(delta_confirmed_positive_cases))",
                "description": "Absolute gap between direct positives and TFC confirmed positives.",
            },
            {
                "name": "abs_treated_delta",
                "expression": "SUM(ABS(delta_treated_cases))",
                "description": "Absolute gap between direct managed-treatment cases and TFC treated cases.",
            },
        ],
    },
    167: {
        "name": "iccm_scope_quality_summary",
        "description": (
            "Current-path ICCM CHV/month reporting visibility dataset. Use for "
            "no-source rows, missing TFC responsibility, and management QA by "
            "TFC/district. It is not final completeness/readiness, an official "
            "due calendar, stock ledger/custody, or denominator surface."
        ),
        "main_dttm_col": "period_start_date",
        "metrics": [
            {
                "name": "visibility_chvs",
                "expression": "COUNT(DISTINCT visibility_chv_join_key)",
                "description": "CHVs in the current visibility universe.",
            },
            {
                "name": "visibility_chv_months",
                "expression": "COUNT(*)",
                "description": "CHV/month visibility rows.",
            },
            {
                "name": "current_scope_chvs",
                "expression": "COUNT(DISTINCT CASE WHEN in_current_chv_scope THEN visibility_chv_join_key END)",
                "description": "CHVs in current CHV scope.",
            },
            {
                "name": "missing_tfc_responsibility_chvs",
                "expression": "COUNT(DISTINCT CASE WHEN missing_tfc_responsibility THEN visibility_chv_join_key END)",
                "description": "Current-scope CHVs with no checked TFC responsibility.",
            },
            {
                "name": "missing_tfc_responsibility_rate",
                "expression": (
                    "COUNT(DISTINCT CASE WHEN missing_tfc_responsibility THEN visibility_chv_join_key END)::numeric / "
                    "NULLIF(COUNT(DISTINCT CASE WHEN in_current_chv_scope THEN visibility_chv_join_key END), 0)"
                ),
                "description": "Share of current-scope CHVs with no checked TFC responsibility.",
                "d3format": ".2%",
            },
            {
                "name": "app_activity_attention_chvs",
                "expression": "COUNT(DISTINCT CASE WHEN app_activity_attention_needed THEN visibility_chv_join_key END)",
                "description": "Current-scope CHVs whose app user activity needs management attention.",
            },
            {
                "name": "app_activity_attention_rate",
                "expression": (
                    "COUNT(DISTINCT CASE WHEN app_activity_attention_needed THEN visibility_chv_join_key END)::numeric / "
                    "NULLIF(COUNT(DISTINCT CASE WHEN in_current_chv_scope THEN visibility_chv_join_key END), 0)"
                ),
                "description": "Share of current-scope CHVs whose app user activity needs management attention.",
                "d3format": ".2%",
            },
            {
                "name": "app_user_never_seen_chvs",
                "expression": "COUNT(DISTINCT CASE WHEN in_current_chv_scope AND app_user_never_seen THEN visibility_chv_join_key END)",
                "description": "Current-scope CHVs with an assigned app user that has never been seen in the system.",
            },
            {
                "name": "app_user_inactive_30d_chvs",
                "expression": "COUNT(DISTINCT CASE WHEN in_current_chv_scope AND app_user_inactive_30d THEN visibility_chv_join_key END)",
                "description": "Current-scope CHVs whose latest assigned-user interaction is older than 30 days.",
            },
            {
                "name": "app_user_seen_recently_30d_chvs",
                "expression": "COUNT(DISTINCT CASE WHEN in_current_chv_scope AND app_user_seen_recently_30d THEN visibility_chv_join_key END)",
                "description": "Current-scope CHVs with an assigned app user seen in the last 30 days.",
            },
            {
                "name": "no_app_user_assigned_chvs",
                "expression": "COUNT(DISTINCT CASE WHEN in_current_chv_scope AND no_app_user_assigned THEN visibility_chv_join_key END)",
                "description": "Current-scope CHVs with no app user assigned to the CHV team.",
            },
            {
                "name": "no_source_chv_months",
                "expression": "SUM(CASE WHEN no_source_observed_for_month THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with no direct or TFC source observed.",
            },
            {
                "name": "no_source_chv_month_rate",
                "expression": "SUM(CASE WHEN no_source_observed_for_month THEN 1 ELSE 0 END)::numeric / NULLIF(COUNT(*), 0)",
                "description": "Share of CHV/month visibility rows with no source observed.",
                "d3format": ".2%",
            },
            {
                "name": "direct_source_chv_months",
                "expression": "SUM(CASE WHEN direct_source_present THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with direct CHV source observed.",
            },
            {
                "name": "tfc_source_chv_months",
                "expression": "SUM(CASE WHEN tfc_source_present THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with TFC monthly source observed.",
            },
            {
                "name": "both_source_chv_months",
                "expression": "SUM(CASE WHEN direct_source_present AND tfc_source_present THEN 1 ELSE 0 END)",
                "description": "CHV/month rows where both sources are present.",
            },
            {
                "name": "direct_only_chv_months",
                "expression": "SUM(CASE WHEN direct_source_present AND NOT tfc_source_present THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with direct CHV source only.",
            },
            {
                "name": "tfc_only_chv_months",
                "expression": "SUM(CASE WHEN tfc_source_present AND NOT direct_source_present THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with TFC monthly source only.",
            },
            {
                "name": "source_difference_chv_months",
                "expression": "SUM(CASE WHEN has_comparable_metric_difference THEN 1 ELSE 0 END)",
                "description": "CHV/month rows with direct-vs-TFC comparable value differences.",
            },
            {
                "name": "source_difference_chv_month_rate",
                "expression": "SUM(CASE WHEN has_comparable_metric_difference THEN 1 ELSE 0 END)::numeric / NULLIF(COUNT(*), 0)",
                "description": "Share of visibility rows with comparable value differences.",
                "d3format": ".2%",
            },
            {
                "name": "direct_cases_visible",
                "expression": "SUM(direct_case_row_count)",
                "description": "Direct CHV case rows visible through this visibility surface.",
            },
            {
                "name": "tfc_probable_cases_visible",
                "expression": "SUM(tfc_reported_probable_cases)",
                "description": "TFC probable cases visible through this visibility surface.",
            },
        ],
    },
}


COLUMN_OVERRIDES = {
    "period_type": "Reporting period grain used by this dataset.",
    "period_start_date": "Start date of the reporting period; primary time column in Superset.",
    "period_end_date": "End date of the reporting period.",
    "built_at": "Timestamp when the database surface was built.",
    "greg_year": "Gregorian calendar year for the reporting period.",
    "greg_month": "Gregorian calendar month number for the reporting period.",
    "iso_year": "ISO week-year for weekly rollups.",
    "iso_week_no": "ISO week number for weekly rollups.",
    "iso_week_start_date": "Start date of the ISO week.",
    "iso_week_end_date": "End date of the ISO week.",
    "metric_date_source_field": "Source field used as the metric period date.",
    "metric_date_source_policy": "Policy used to choose the metric period date.",
    "reporting_month_source_policy": "Policy used to choose the reporting month.",
    "source_work_item_count": "Number of source work items represented by the row.",
    "source_submission_count": "Number of source submissions represented by the row.",
    "unresolved_work_item_count": "Number of source work items that remain unresolved.",
    "warning_work_item_count": "Number of source work items carrying warning status.",
    "metric_value_work_item_count": "Number of source work items contributing metric values.",
    "source_presence_status": "Whether direct CHV source, TFC monthly source, or both are present.",
    "direct_source_present": "True when a direct CHV source is present for this CHV/month.",
    "tfc_source_present": "True when a TFC monthly source is present for this CHV/month.",
    "has_comparable_metric_difference": "True when comparable direct and TFC values differ.",
    "has_source_warning_context": "True when source warning context is present.",
    "has_source_unresolved_context": "True when unresolved source context is present.",
    "scope_visibility_status": "Visibility status of the CHV in the current scope universe.",
    "reporting_visibility_status": "Reporting visibility status for the CHV/month.",
    "management_attention_status": "Management follow-up category for the CHV/month.",
    "reporting_visibility_quality_status": "Quality status for the reporting visibility row.",
    "seeded_by_current_chv_scope": "True when the row is seeded from the current CHV scope.",
    "seeded_by_tfc_target_responsibility": "True when the row is seeded from checked TFC target responsibility.",
    "seeded_by_observed_source": "True when the row is seeded from observed source activity.",
    "in_current_chv_scope": "True when the CHV is in the current accepted CHV scope.",
    "in_tfc_target_responsibility": "True when checked TFC target responsibility exists.",
    "has_observed_source_history": "True when the CHV has observed source history.",
    "has_any_source_for_month": "True when any accepted source is observed for the month.",
    "no_source_observed_for_month": "True when no direct or TFC source is observed for the CHV/month.",
    "missing_tfc_responsibility": "True when a current-scope CHV has no checked TFC responsibility.",
    "app_activity_visibility_status": "Current app user activity category for the CHV team. This is login/interaction evidence, not service reporting truth.",
    "no_app_user_assigned": "True when no app user is assigned to the CHV team.",
    "app_user_never_seen": "True when the CHV team has an assigned app user that has never appeared in user_last_seen.",
    "app_user_inactive_30d": "True when the CHV team's latest assigned-user interaction is older than 30 days.",
    "app_user_seen_recently_30d": "True when the CHV team has an assigned app user seen in the last 30 days.",
    "app_activity_attention_needed": "True when current app activity status needs management follow-up.",
    "app_user_assigned_count": "Number of app users assigned to the CHV team.",
    "app_user_seen_count": "Number of assigned app users that appear in user_last_seen.",
    "app_user_never_seen_count": "Number of assigned app users that have never appeared in user_last_seen.",
    "latest_user_seen_at": "Most recent interaction timestamp from assigned CHV app users.",
    "days_since_latest_user_seen": "Days since the most recent assigned-user interaction; null when no user was seen.",
    "app_activity_snapshot_policy": "Policy describing how app activity visibility was captured.",
}


COLUMN_LABEL_OVERRIDES = {
    "period_start_date": "Period",
    "period_end_date": "Period End",
    "period_type": "Period Type",
    "built_at": "Built At",
    "greg_year": "Year",
    "greg_month": "Month",
    "iso_year": "ISO Year",
    "iso_week_no": "ISO Week",
    "iso_week_start_date": "Week Start",
    "iso_week_end_date": "Week End",
    "metric_date_source_field": "Date Source",
    "metric_date_source_policy": "Date Policy",
    "reporting_month_source_policy": "Month Policy",
    "source_work_item_count": "Work Items",
    "source_submission_count": "Submissions",
    "metric_value_work_item_count": "Metric Items",
    "unresolved_work_item_count": "Unresolved Items",
    "warning_work_item_count": "Warning Items",
    "source_presence_status": "Source Presence",
    "direct_source_present": "Direct Source",
    "tfc_source_present": "TFC Source",
    "has_comparable_metric_difference": "Has Difference",
    "has_source_warning_context": "Has Warning",
    "has_source_unresolved_context": "Has Unresolved",
    "scope_visibility_status": "Scope Status",
    "reporting_visibility_status": "Reporting Status",
    "management_attention_status": "Attention",
    "reporting_visibility_quality_status": "Visibility Quality",
    "seeded_by_current_chv_scope": "Seeded By Scope",
    "seeded_by_tfc_target_responsibility": "Seeded By TFC",
    "seeded_by_observed_source": "Seeded By Source",
    "in_current_chv_scope": "In Scope",
    "in_tfc_target_responsibility": "In TFC Responsibility",
    "has_observed_source_history": "Has Source History",
    "has_any_source_for_month": "Has Source This Month",
    "no_source_observed_for_month": "No Source This Month",
    "missing_tfc_responsibility": "Missing TFC",
    "app_activity_visibility_status": "App Activity Status",
    "no_app_user_assigned": "No App User Assigned",
    "app_user_never_seen": "App User Never Seen",
    "app_user_inactive_30d": "App User Inactive 30d",
    "app_user_seen_recently_30d": "App User Seen 30d",
    "app_activity_attention_needed": "App Activity Attention",
    "app_user_assigned_count": "Assigned App Users",
    "app_user_seen_count": "Seen App Users",
    "app_user_never_seen_count": "Never-seen App Users",
    "latest_user_seen_at": "Latest App Seen",
    "days_since_latest_user_seen": "Days Since App Seen",
    "app_activity_snapshot_policy": "App Activity Policy",
    "latest_any_source_month": "Latest Source Month",
    "latest_direct_source_month": "Latest Direct Month",
    "latest_tfc_source_month": "Latest TFC Month",
    "visibility_chv_code_norm": "CHV Code",
    "visibility_chv_name": "CHV",
    "visibility_chv_user_name": "CHV User",
    "visibility_tfc_team_name": "TFC",
    "visibility_district_name": "District",
    "visibility_governorate_name": "Governorate",
    "visibility_chv_team_uid": "CHV UID",
    "visibility_chv_team_code": "CHV Team Code",
    "visibility_tfc_team_uid": "TFC UID",
    "visibility_tfc_team_code": "TFC Code",
    "visibility_district_code": "District Code",
    "visibility_governorate_code": "Governorate Code",
    "comparison_chv_code_norm": "CHV Code",
    "comparison_chv_name": "CHV",
    "comparison_chv_user_or_team_name": "CHV User/Team",
    "comparison_tfc_team_name": "TFC",
    "comparison_district_name": "District",
    "comparison_governorate_name": "Governorate",
    "direct_case_row_count": "Direct Cases",
    "direct_case_tested_count": "Direct Tested",
    "direct_case_positive_count": "Direct Positive",
    "direct_case_managed_treatment_count": "Direct Treated",
    "direct_case_referral_count": "Direct Referred",
    "direct_awareness_session_count": "Direct Sessions",
    "direct_awareness_beneficiaries_total": "Direct Reach",
    "tfc_reported_probable_cases": "TFC Probable",
    "tfc_reported_mrdt_tested_cases": "TFC Tested",
    "tfc_reported_confirmed_positive_cases": "TFC Positive",
    "tfc_reported_treated_cases": "TFC Treated",
    "tfc_reported_referred_cases": "TFC Referred",
    "tfc_reported_education_sessions_total": "TFC Education Sessions",
    "tfc_reported_education_beneficiaries_total": "TFC Education Reach",
    "tfc_reported_mrdt_received": "mRDT Received",
    "tfc_reported_act_received": "ACT Received",
    "delta_case_rows_vs_tfc_probable_cases": "Case Delta",
    "delta_tested_cases": "Tested Delta",
    "delta_confirmed_positive_cases": "Positive Delta",
    "delta_treated_cases": "Treated Delta",
    "delta_referred_cases": "Referred Delta",
    "delta_awareness_vs_tfc_education_sessions": "Education Session Delta",
    "delta_awareness_vs_tfc_education_beneficiaries": "Education Reach Delta",
    "observed_chv_code_norm": "CHV Code",
    "observed_chv_team_name": "CHV",
    "observed_chv_app_user_first_names": "CHV User",
    "observed_assignment_district_name": "Assignment District",
    "assignment_governorate_name": "Assignment Governorate",
    "observed_chv_admin_district_name": "Admin District",
    "tfc_team_name": "TFC",
    "tfc_app_user_first_names": "TFC User",
    "observed_status": "Observed Status",
    "observed_quality_status": "Observed Quality",
    "context_status": "Context Status",
    "context_quality_status": "Context Quality",
    "service_metric_status": "Service Status",
    "service_metric_quality_status": "Service Quality",
    "support_metric_status": "Support Status",
    "support_metric_quality_status": "Support Quality",
    "awareness_session_count": "Awareness Sessions",
    "awareness_beneficiaries_total": "Awareness Reach",
    "case_row_count": "Cases",
    "case_tested_count": "Tested",
    "case_positive_count": "Positive",
    "case_managed_treatment_count": "Treated",
    "case_referral_count": "Referred",
    "target_chv_code_norm": "CHV Code",
    "target_chv_team_name": "CHV",
    "target_chv_admin_district_name": "Admin District",
    "target_parent_district_org_unit_name": "Parent District",
    "target_governorate_name": "Governorate",
    "tfc_authority_status": "TFC Authority Status",
    "tfc_bridge_quality_status": "TFC Bridge Quality",
}


METRIC_LABELS = {
    "direct_chvs": "Direct CHVs",
    "direct_source_work_items": "Direct Work Items",
    "direct_awareness_sessions": "Awareness Sessions",
    "direct_awareness_beneficiaries": "Awareness Reach",
    "direct_case_rows": "Direct Cases",
    "direct_tested_cases": "Direct Tested",
    "direct_positive_cases": "Direct Positive",
    "direct_test_positivity": "Direct Positivity",
    "direct_treated_cases": "Direct Treated",
    "direct_referred_cases": "Direct Referred",
    "direct_warning_items": "Direct Warnings",
    "direct_warning_item_rate": "Direct Warning Rate",
    "tfc_reporting_chvs": "TFC Reporting CHVs",
    "tfc_report_rows": "TFC Report Rows",
    "tfc_probable_cases": "TFC Probable",
    "tfc_tested_cases": "TFC Tested",
    "tfc_confirmed_positive_cases": "TFC Positive",
    "tfc_test_positivity": "TFC Positivity",
    "tfc_treated_cases": "TFC Treated",
    "tfc_referred_cases": "TFC Referred",
    "tfc_education_sessions": "TFC Education Sessions",
    "tfc_mrdt_received": "mRDT Received",
    "tfc_act_received": "ACT Received",
    "tfc_mrdt_stockout_reports": "mRDT Stockouts",
    "tfc_act_stockout_reports": "ACT Stockouts",
    "tfc_warning_item_rate": "TFC Warning Rate",
    "comparison_chv_months": "Compared CHV Months",
    "comparison_chvs": "Compared CHVs",
    "both_source_rows": "Both Sources",
    "direct_only_rows": "Direct Only",
    "tfc_only_rows": "TFC Only",
    "rows_with_value_difference": "Rows With Difference",
    "value_difference_rate": "Difference Rate",
    "abs_case_row_delta": "Absolute Case Delta",
    "abs_positive_delta": "Absolute Positive Delta",
    "abs_treated_delta": "Absolute Treated Delta",
    "visibility_chvs": "Visible CHVs",
    "visibility_chv_months": "Visibility CHV Months",
    "current_scope_chvs": "Current Scope CHVs",
    "missing_tfc_responsibility_chvs": "Missing TFC CHVs",
    "missing_tfc_responsibility_rate": "Missing TFC Rate",
    "app_activity_attention_chvs": "App Activity Attention CHVs",
    "app_activity_attention_rate": "App Activity Attention Rate",
    "app_user_never_seen_chvs": "App User Never Seen CHVs",
    "app_user_inactive_30d_chvs": "App User Inactive 30d CHVs",
    "app_user_seen_recently_30d_chvs": "App User Seen 30d CHVs",
    "no_app_user_assigned_chvs": "No App User Assigned CHVs",
    "no_source_chv_months": "No Source Months",
    "no_source_chv_month_rate": "No Source Rate",
    "direct_source_chv_months": "Direct Source Months",
    "tfc_source_chv_months": "TFC Source Months",
    "both_source_chv_months": "Both Source Months",
    "direct_only_chv_months": "Direct Only Months",
    "tfc_only_chv_months": "TFC Only Months",
    "source_difference_chv_months": "Source Difference Months",
    "source_difference_chv_month_rate": "Source Difference Rate",
    "direct_cases_visible": "Visible Direct Cases",
    "tfc_probable_cases_visible": "Visible TFC Probable",
}


PREFIX_PHRASES = {
    "observed_chv": "observed CHV",
    "assignment": "CHV assignment",
    "tfc_target": "TFC target CHV",
    "target_chv": "target CHV",
    "target_parent": "target parent district",
    "target_governorate": "target governorate",
    "tfc_reported": "TFC-reported value",
    "direct_observed_chv": "direct-source observed CHV",
    "direct_tfc": "direct-source TFC responsibility",
    "direct_awareness": "direct-source awareness",
    "direct_case": "direct-source case",
    "direct_source": "direct-source",
    "direct_metric": "direct-source metric",
    "direct_assignment": "direct-source assignment",
    "direct_catchment": "direct-source catchment",
    "direct_rollup": "direct-source rollup",
    "comparison_chv": "comparison CHV",
    "comparison_tfc": "comparison TFC",
    "comparison_district": "comparison district",
    "comparison_governorate": "comparison governorate",
    "comparison": "comparison",
    "visibility_chv": "visibility CHV",
    "visibility_tfc": "visibility TFC",
    "visibility_district": "visibility district",
    "visibility_governorate": "visibility governorate",
    "scope_assignment": "scope assignment",
    "scope_catchment": "scope catchment",
    "scope": "scope",
    "admin": "admin context",
    "tfc": "TFC",
}


def humanize(name):
    return name.replace("_", " ")


def title_label(name):
    words = []
    acronym_map = {
        "act": "ACT",
        "chv": "CHV",
        "epi": "EPI",
        "greg": "Year",
        "hf": "HF",
        "iso": "ISO",
        "itns": "ITN",
        "lsm": "LSM",
        "mrdt": "mRDT",
        "pf": "PF",
        "pv": "PV",
        "qa": "QA",
        "tfc": "TFC",
        "uid": "UID",
    }
    skip = {"observed", "reported", "metric"}
    for raw_word in name.split("_"):
        if raw_word in skip:
            continue
        words.append(acronym_map.get(raw_word, raw_word.capitalize()))
    return " ".join(words)


def label_for_column(name):
    if name in COLUMN_LABEL_OVERRIDES:
        return COLUMN_LABEL_OVERRIDES[name]
    for prefix in (
        "visibility_",
        "comparison_",
        "direct_",
        "target_",
        "observed_",
        "tfc_reported_",
        "tfc_target_",
        "tfc_",
        "scope_",
    ):
        if name.startswith(prefix):
            return title_label(name[len(prefix):])
    if name.startswith("delta_"):
        return title_label(name)
    if name.endswith("_quality_status"):
        return f"{title_label(name[:-15])} Quality"
    if name.endswith("_status"):
        return f"{title_label(name[:-7])} Status"
    if name.endswith("_count"):
        return title_label(name[:-6])
    if name.endswith("_total"):
        return title_label(name[:-6])
    if name.endswith("_name"):
        return title_label(name[:-5])
    if name.endswith("_code_norm"):
        return f"{title_label(name[:-10])} Code"
    if name.endswith("_code"):
        return f"{title_label(name[:-5])} Code"
    if name.endswith("_uid"):
        return f"{title_label(name[:-4])} UID"
    return title_label(name)


def label_for_metric(name):
    return METRIC_LABELS.get(name, title_label(name))


def description_for_column(name):
    if name in COLUMN_OVERRIDES:
        return COLUMN_OVERRIDES[name]
    if name.endswith("_key"):
        return f"Technical row key for {humanize(name[:-4])}."
    if name.endswith("_uid"):
        return f"Unique identifier for {humanize(name[:-4])}."
    if name.endswith("_code"):
        return f"Code for {humanize(name[:-5])}."
    if name.endswith("_code_norm"):
        return f"Normalized code for {humanize(name[:-10])}."
    if name.endswith("_name"):
        return f"Display name for {humanize(name[:-5])}."
    if name.endswith("_status"):
        return f"Status/category value for {humanize(name[:-7])}."
    if name.endswith("_quality_status"):
        return f"Quality status for {humanize(name[:-15])}."
    if name.endswith("_count"):
        return f"Count of {humanize(name[:-6])}."
    if name.endswith("_total"):
        return f"Total {humanize(name[:-6])}."
    if name.endswith("_any"):
        return f"Boolean flag indicating whether any {humanize(name[:-4])} is present."
    if name.endswith("_present"):
        return f"Boolean flag indicating whether {humanize(name[:-8])} is present."
    if name.endswith("_flag"):
        return f"Boolean/category flag for {humanize(name[:-5])}."
    if name.startswith("has_"):
        return f"Boolean flag indicating whether {humanize(name[4:])} exists."
    if name.startswith("is_"):
        return f"Boolean flag for {humanize(name[3:])}."
    if name.startswith("in_"):
        return f"Boolean flag indicating membership in {humanize(name[3:])}."
    if name.startswith("seeded_by_"):
        return f"Boolean flag showing the row was seeded by {humanize(name[10:])}."
    if name.startswith("missing_"):
        return f"Boolean flag indicating missing {humanize(name[8:])}."
    if name.startswith("no_"):
        return f"Boolean flag indicating no {humanize(name[3:])}."
    if name.startswith("min_"):
        return f"Minimum {humanize(name[4:])} represented by the row."
    if name.startswith("max_"):
        return f"Maximum {humanize(name[4:])} represented by the row."
    if name.startswith("delta_"):
        return f"Difference between comparable source values for {humanize(name[6:])}."

    for prefix, phrase in sorted(PREFIX_PHRASES.items(), key=lambda item: len(item[0]), reverse=True):
        if name.startswith(prefix + "_"):
            return f"{phrase} field: {humanize(name[len(prefix) + 1:])}."

    return f"ICCM dashboard field: {humanize(name)}."


def set_if_present(obj, attr, value):
    if hasattr(obj, attr):
        setattr(obj, attr, value)


app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable, SqlMetric

    for dataset_id, spec in DATASETS.items():
        dataset = db.session.get(SqlaTable, dataset_id)
        if dataset is None:
            raise SystemExit(f"Dataset {dataset_id} not found")
        if dataset.table_name != spec["name"]:
            raise SystemExit(f"Dataset {dataset_id} is {dataset.table_name}, expected {spec['name']}")

        dataset.fetch_metadata()
        dataset.description = spec["description"]
        dataset.main_dttm_col = spec["main_dttm_col"]

        missing_column_descriptions = []
        missing_column_labels = []
        for column in dataset.columns:
            column.description = description_for_column(column.column_name)
            set_if_present(column, "verbose_name", label_for_column(column.column_name))
            column.is_dttm = column.column_name in {
                "period_start_date",
                "period_end_date",
                "iso_week_start_date",
                "iso_week_end_date",
                "built_at",
                "min_metric_date",
                "max_metric_date",
                "min_report_month",
                "max_report_month",
                "min_root_event_start_time",
                "max_root_event_start_time",
                "min_submission_created_date",
                "max_submission_created_date",
                "min_submission_last_modified_date",
                "max_submission_last_modified_date",
                "direct_min_metric_date",
                "direct_max_metric_date",
                "direct_min_submission_created_date",
                "direct_max_submission_created_date",
                "direct_min_submission_last_modified_date",
                "direct_max_submission_last_modified_date",
                "tfc_min_report_month",
                "tfc_max_report_month",
                "tfc_min_submission_created_date",
                "tfc_max_submission_created_date",
                "tfc_min_submission_last_modified_date",
                "tfc_max_submission_last_modified_date",
                "latest_any_source_month",
                "latest_direct_source_month",
                "latest_tfc_source_month",
                "latest_user_seen_at",
            }
            if not column.description:
                missing_column_descriptions.append(column.column_name)
            if hasattr(column, "verbose_name") and not column.verbose_name:
                missing_column_labels.append(column.column_name)

        existing_metrics = {metric.metric_name: metric for metric in dataset.metrics}
        metric_labels_applied = 0
        for metric_spec in spec["metrics"]:
            metric = existing_metrics.get(metric_spec["name"])
            if metric is None:
                metric = SqlMetric(metric_name=metric_spec["name"], table_id=dataset.id)
                db.session.add(metric)
            metric.expression = metric_spec["expression"]
            metric.description = metric_spec["description"]
            metric.d3format = metric_spec.get("d3format", "")
            if hasattr(metric, "verbose_name"):
                metric.verbose_name = label_for_metric(metric_spec["name"])
                metric_labels_applied += 1

        db.session.flush()
        print(
            f"{dataset.id}|{dataset.table_name}|columns={len(dataset.columns)}|"
            f"missing_col_desc={len(missing_column_descriptions)}|"
            f"missing_col_label={len(missing_column_labels)}|"
            f"metrics={len(spec['metrics'])}|metric_labels={metric_labels_applied}"
        )
        if missing_column_descriptions:
            print(f"missing_columns={','.join(missing_column_descriptions)}")
        if missing_column_labels:
            print(f"missing_labels={','.join(missing_column_labels)}")

    db.session.commit()
