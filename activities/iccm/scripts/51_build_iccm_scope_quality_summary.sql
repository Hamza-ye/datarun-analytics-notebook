-- Build the ICCM scope quality / reporting visibility surface.
--
-- Grain:
-- - one CHV / reporting month visibility row.
--
-- Reporting months:
-- - distinct months present in the accepted CHV/TFC monthly comparison
--   surface. This is a visibility month set, not a final due-calendar or
--   completeness/readiness contract.
--
-- Source role:
-- - management reporting visibility and QA context.
-- - Not direct service truth, final completeness/readiness, stock ledger,
--   denominator, or BI mart.

\set ON_ERROR_STOP on

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_scope_quality_summary;

CREATE TABLE iccm_work.iccm_scope_quality_summary AS
WITH month_universe AS (
    SELECT
        period_start_date,
        period_end_date
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    GROUP BY period_start_date, period_end_date
),
district_context AS (
    SELECT
        ou.code AS district_code,
        min(ou.uid) AS district_org_unit_uid,
        min(ou.name) AS district_name,
        min(parent.uid) AS governorate_org_unit_uid,
        min(parent.code) AS governorate_code,
        min(parent.name) AS governorate_name
    FROM public.org_unit ou
    LEFT JOIN public.org_unit parent
        ON parent.id = ou.parent_id
    WHERE ou.level = 3
    GROUP BY ou.code
),
scope_prepared AS (
    SELECT
        CASE
            WHEN chv_team_uid IS NOT NULL THEN 'team:' || chv_team_uid
            WHEN chv_code_norm IS NOT NULL THEN 'code:' || chv_code_norm
        END AS chv_join_key,
        s.*
    FROM iccm_work.iccm_chv_scope_input s
    WHERE chv_team_uid IS NOT NULL
       OR chv_code_norm IS NOT NULL
),
scope_rollup AS (
    SELECT
        sp.chv_join_key,
        true AS in_current_chv_scope,
        min(sp.chv_team_uid) AS scope_chv_team_uid,
        min(sp.chv_team_code) AS scope_chv_team_code,
        min(sp.chv_code_norm) AS scope_chv_code_norm,
        min(sp.chv_team_name) AS scope_chv_team_name,
        min(sp.app_user_first_names) AS scope_app_user_first_names,
        min(sp.team_user_status) AS scope_team_user_status,
        count(*)::integer AS scope_row_count,
        count(*) FILTER (
            WHERE sp.scope_row_type = 'catchment_assignment'
        )::integer AS scope_catchment_assignment_row_count,
        count(*) FILTER (
            WHERE sp.scope_row_type = 'chv_without_active_assignment'
        )::integer AS scope_unassigned_row_count,
        count(DISTINCT sp.assignment_uid) FILTER (
            WHERE sp.assignment_uid IS NOT NULL
        )::integer AS scope_assignment_count,
        count(DISTINCT sp.catchment_org_unit_uid) FILTER (
            WHERE sp.catchment_org_unit_uid IS NOT NULL
        )::integer AS scope_catchment_count,
        count(DISTINCT sp.assignment_district_org_unit_code) FILTER (
            WHERE sp.assignment_district_org_unit_code IS NOT NULL
        )::integer AS scope_assignment_district_count,
        min(sp.assignment_district_org_unit_uid)
            AS scope_assignment_district_org_unit_uid,
        min(sp.assignment_district_org_unit_code)
            AS scope_assignment_district_code,
        min(sp.assignment_district_org_unit_name)
            AS scope_assignment_district_name,
        min(sp.assignment_governorate_org_unit_uid)
            AS scope_assignment_governorate_org_unit_uid,
        min(sp.assignment_governorate_org_unit_code)
            AS scope_assignment_governorate_code,
        min(sp.assignment_governorate_org_unit_name)
            AS scope_assignment_governorate_name,
        count(*) FILTER (
            WHERE sp.scope_quality_status LIKE 'unresolved%'
        )::integer AS scope_unresolved_row_count,
        count(*) FILTER (
            WHERE sp.scope_quality_status LIKE 'valid_with_warning%'
        )::integer AS scope_warning_row_count,
        CASE
            WHEN count(*) FILTER (
                WHERE sp.scope_quality_status LIKE 'unresolved%'
            ) > 0 THEN 'unresolved'
            WHEN count(*) FILTER (
                WHERE sp.scope_quality_status LIKE 'valid_with_warning%'
            ) > 0 THEN 'valid_with_warning'
            ELSE 'valid'
        END AS scope_status,
        CASE
            WHEN count(*) FILTER (
                WHERE sp.scope_quality_status LIKE 'unresolved%'
            ) > 0 THEN 'scope_contains_unresolved_rows'
            WHEN count(*) FILTER (
                WHERE sp.scope_quality_status LIKE 'valid_with_warning%'
            ) > 0 THEN 'scope_contains_warning_rows'
            ELSE 'valid'
        END AS scope_quality_status
    FROM scope_prepared sp
    WHERE sp.chv_join_key IS NOT NULL
    GROUP BY sp.chv_join_key
),
tfc_prepared AS (
    SELECT
        CASE
            WHEN chv_team_uid IS NOT NULL THEN 'team:' || chv_team_uid
            WHEN target_chv_code_norm IS NOT NULL
                THEN 'code:' || target_chv_code_norm
            WHEN target_chv_org_unit_uid IS NOT NULL
                THEN 'target_org:' || target_chv_org_unit_uid
        END AS chv_join_key,
        ai.*
    FROM iccm_work.iccm_tfc_chv_authority_input ai
    WHERE chv_team_uid IS NOT NULL
       OR target_chv_code_norm IS NOT NULL
       OR target_chv_org_unit_uid IS NOT NULL
),
tfc_rollup AS (
    SELECT
        tp.chv_join_key,
        true AS in_tfc_target_responsibility,
        min(tp.chv_team_uid) AS tfc_matched_chv_team_uid,
        min(tp.chv_team_code) AS tfc_matched_chv_team_code,
        min(tp.target_chv_code_norm) AS tfc_target_chv_code_norm,
        min(tp.chv_team_name) AS tfc_matched_chv_team_name,
        min(tp.chv_app_user_first_names)
            AS tfc_matched_chv_app_user_first_names,
        min(tp.target_chv_org_unit_uid) AS tfc_target_chv_org_unit_uid,
        min(tp.target_chv_org_unit_code) AS tfc_target_chv_org_unit_code,
        min(tp.target_chv_org_unit_name) AS tfc_target_chv_org_unit_name,
        count(*)::integer AS tfc_target_row_count,
        count(DISTINCT tp.tfc_team_uid) FILTER (
            WHERE tp.tfc_team_uid IS NOT NULL
        )::integer AS tfc_team_count,
        min(tp.tfc_team_uid) AS tfc_team_uid,
        min(tp.tfc_team_code) AS tfc_team_code,
        min(tp.tfc_team_name) AS tfc_team_name,
        min(tp.tfc_app_user_first_names) AS tfc_app_user_first_names,
        count(DISTINCT tp.target_parent_district_org_unit_code) FILTER (
            WHERE tp.target_parent_district_org_unit_code IS NOT NULL
        )::integer AS tfc_target_district_count,
        min(tp.target_parent_district_org_unit_uid)
            AS tfc_target_parent_district_org_unit_uid,
        min(tp.target_parent_district_org_unit_code)
            AS tfc_target_parent_district_code,
        min(tp.target_parent_district_org_unit_name)
            AS tfc_target_parent_district_name,
        min(dc.governorate_org_unit_uid)
            AS tfc_target_governorate_org_unit_uid,
        min(dc.governorate_code) AS tfc_target_governorate_code,
        min(dc.governorate_name) AS tfc_target_governorate_name,
        count(*) FILTER (
            WHERE tp.authority_status = 'valid'
        )::integer AS tfc_valid_target_row_count,
        count(*) FILTER (
            WHERE tp.authority_status = 'valid_with_warning'
        )::integer AS tfc_warning_target_row_count,
        count(*) FILTER (
            WHERE tp.authority_status = 'unresolved'
        )::integer AS tfc_unresolved_target_row_count,
        count(*) FILTER (
            WHERE tp.authority_status = 'ambiguous'
        )::integer AS tfc_ambiguous_target_row_count,
        min(tp.bridge_quality_status) AS tfc_bridge_quality_status_sample,
        CASE
            WHEN count(*) FILTER (
                WHERE tp.authority_status = 'unresolved'
            ) > 0 THEN 'unresolved'
            WHEN count(*) FILTER (
                WHERE tp.authority_status = 'ambiguous'
            ) > 0 THEN 'ambiguous'
            WHEN count(*) FILTER (
                WHERE tp.authority_status = 'valid_with_warning'
            ) > 0 THEN 'valid_with_warning'
            ELSE 'valid'
        END AS tfc_responsibility_status,
        CASE
            WHEN count(*) FILTER (
                WHERE tp.authority_status = 'unresolved'
            ) > 0 THEN 'tfc_responsibility_contains_unresolved_targets'
            WHEN count(*) FILTER (
                WHERE tp.authority_status = 'ambiguous'
            ) > 0 THEN 'tfc_responsibility_contains_ambiguous_targets'
            WHEN count(*) FILTER (
                WHERE tp.authority_status = 'valid_with_warning'
            ) > 0 THEN 'tfc_responsibility_contains_warning_targets'
            ELSE 'valid'
        END AS tfc_responsibility_quality_status
    FROM tfc_prepared tp
    LEFT JOIN district_context dc
        ON dc.district_code = tp.target_parent_district_org_unit_code
    WHERE tp.chv_join_key IS NOT NULL
    GROUP BY tp.chv_join_key
),
admin_prepared AS (
    SELECT
        CASE
            WHEN chv_team_uid IS NOT NULL THEN 'team:' || chv_team_uid
            WHEN chv_code_norm IS NOT NULL THEN 'code:' || chv_code_norm
        END AS chv_join_key,
        a.*
    FROM iccm_work.iccm_chv_admin_district_input a
    WHERE chv_team_uid IS NOT NULL
       OR chv_code_norm IS NOT NULL
),
admin_rollup AS (
    SELECT
        ap.chv_join_key,
        min(ap.chv_admin_input_key) AS admin_input_key,
        min(ap.chv_code_norm) AS admin_chv_code_norm,
        min(ap.chv_team_uid) AS admin_chv_team_uid,
        min(ap.chv_team_code) AS admin_chv_team_code,
        min(ap.chv_team_name) AS admin_chv_team_name,
        min(ap.app_user_first_names) AS admin_app_user_first_names,
        min(ap.identity_evidence_status) AS admin_identity_evidence_status,
        min(ap.admin_source_policy) AS admin_source_policy,
        min(ap.candidate_admin_district_code) AS admin_district_code,
        min(ap.candidate_admin_district_org_unit_uid)
            AS admin_district_org_unit_uid,
        min(ap.candidate_admin_district_org_unit_name)
            AS admin_district_name,
        min(dc.governorate_org_unit_uid) AS admin_governorate_org_unit_uid,
        min(dc.governorate_code) AS admin_governorate_code,
        min(dc.governorate_name) AS admin_governorate_name,
        min(ap.admin_status) AS admin_status,
        min(ap.admin_quality_status) AS admin_quality_status
    FROM admin_prepared ap
    LEFT JOIN district_context dc
        ON dc.district_code = ap.candidate_admin_district_code
    WHERE ap.chv_join_key IS NOT NULL
    GROUP BY ap.chv_join_key
),
app_activity_rollup AS (
    SELECT
        CASE
            WHEN t.uid IS NOT NULL THEN 'team:' || t.uid
            WHEN t.code IS NOT NULL THEN 'code:' || t.code
        END AS chv_join_key,
        min(t.uid) AS app_activity_chv_team_uid,
        min(t.code) AS app_activity_chv_team_code,
        count(DISTINCT tu.user_id) FILTER (
            WHERE tu.user_id IS NOT NULL
        )::integer AS app_user_assigned_count,
        count(DISTINCT uls.user_id) FILTER (
            WHERE uls.user_id IS NOT NULL
        )::integer AS app_user_seen_count,
        count(DISTINCT tu.user_id) FILTER (
            WHERE tu.user_id IS NOT NULL
              AND uls.user_id IS NULL
        )::integer AS app_user_never_seen_count,
        max(uls.last_seen) AS latest_user_seen_at,
        CASE
            WHEN count(DISTINCT tu.user_id) FILTER (
                WHERE tu.user_id IS NOT NULL
            ) = 0 THEN 'no_app_user_assigned'
            WHEN count(DISTINCT uls.user_id) FILTER (
                WHERE uls.user_id IS NOT NULL
            ) = 0 THEN 'assigned_app_user_never_seen'
            WHEN max(uls.last_seen) < now() - interval '30 days'
                THEN 'app_user_seen_but_inactive_30d'
            ELSE 'app_user_seen_recently_30d'
        END AS app_activity_visibility_status
    FROM public.team t
    LEFT JOIN junction_relations.junction_team_user tu
        ON tu.team_id = t.id
    LEFT JOIN public.user_last_seen uls
        ON uls.user_id = tu.user_id
    WHERE t.uid IS NOT NULL
       OR t.code IS NOT NULL
    GROUP BY
        CASE
            WHEN t.uid IS NOT NULL THEN 'team:' || t.uid
            WHEN t.code IS NOT NULL THEN 'code:' || t.code
        END
),
source_history AS (
    SELECT
        comparison_chv_join_key AS chv_join_key,
        true AS has_observed_source_history,
        count(*)::integer AS observed_month_row_count,
        count(*) FILTER (
            WHERE source_presence_status = 'both_sources'
        )::integer AS observed_both_source_month_count,
        count(*) FILTER (
            WHERE source_presence_status = 'direct_chv_only'
        )::integer AS observed_direct_only_month_count,
        count(*) FILTER (
            WHERE source_presence_status = 'tfc_monthly_only'
        )::integer AS observed_tfc_only_month_count,
        max(period_start_date) AS latest_any_source_month,
        max(period_start_date) FILTER (
            WHERE direct_source_present
        ) AS latest_direct_source_month,
        max(period_start_date) FILTER (
            WHERE tfc_source_present
        ) AS latest_tfc_source_month
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    GROUP BY comparison_chv_join_key
),
chv_universe AS (
    SELECT
        chv_join_key,
        bool_or(source_role = 'scope') AS seeded_by_current_chv_scope,
        bool_or(source_role = 'tfc') AS seeded_by_tfc_target_responsibility,
        bool_or(source_role = 'observed') AS seeded_by_observed_source
    FROM (
        SELECT chv_join_key, 'scope'::text AS source_role
        FROM scope_rollup
        UNION ALL
        SELECT chv_join_key, 'tfc'::text AS source_role
        FROM tfc_rollup
        UNION ALL
        SELECT chv_join_key, 'observed'::text AS source_role
        FROM source_history
    ) u
    GROUP BY chv_join_key
),
base AS (
    SELECT
        u.*,
        m.period_start_date,
        m.period_end_date
    FROM chv_universe u
    CROSS JOIN month_universe m
),
joined AS (
    SELECT
        b.period_start_date,
        b.period_end_date,
        b.chv_join_key,
        b.seeded_by_current_chv_scope,
        b.seeded_by_tfc_target_responsibility,
        b.seeded_by_observed_source,
        COALESCE(sr.in_current_chv_scope, false) AS in_current_chv_scope,
        COALESCE(tr.in_tfc_target_responsibility, false)
            AS in_tfc_target_responsibility,
        COALESCE(sh.has_observed_source_history, false)
            AS has_observed_source_history,
        sr.scope_chv_team_uid,
        sr.scope_chv_team_code,
        sr.scope_chv_code_norm,
        sr.scope_chv_team_name,
        sr.scope_app_user_first_names,
        sr.scope_team_user_status,
        sr.scope_row_count,
        sr.scope_catchment_assignment_row_count,
        sr.scope_unassigned_row_count,
        sr.scope_assignment_count,
        sr.scope_catchment_count,
        sr.scope_assignment_district_count,
        sr.scope_assignment_district_org_unit_uid,
        sr.scope_assignment_district_code,
        sr.scope_assignment_district_name,
        sr.scope_assignment_governorate_org_unit_uid,
        sr.scope_assignment_governorate_code,
        sr.scope_assignment_governorate_name,
        sr.scope_unresolved_row_count,
        sr.scope_warning_row_count,
        sr.scope_status,
        sr.scope_quality_status,
        tr.tfc_matched_chv_team_uid,
        tr.tfc_matched_chv_team_code,
        tr.tfc_target_chv_code_norm,
        tr.tfc_matched_chv_team_name,
        tr.tfc_matched_chv_app_user_first_names,
        tr.tfc_target_chv_org_unit_uid,
        tr.tfc_target_chv_org_unit_code,
        tr.tfc_target_chv_org_unit_name,
        tr.tfc_target_row_count,
        tr.tfc_team_count,
        tr.tfc_team_uid,
        tr.tfc_team_code,
        tr.tfc_team_name,
        tr.tfc_app_user_first_names,
        tr.tfc_target_district_count,
        tr.tfc_target_parent_district_org_unit_uid,
        tr.tfc_target_parent_district_code,
        tr.tfc_target_parent_district_name,
        tr.tfc_target_governorate_org_unit_uid,
        tr.tfc_target_governorate_code,
        tr.tfc_target_governorate_name,
        tr.tfc_valid_target_row_count,
        tr.tfc_warning_target_row_count,
        tr.tfc_unresolved_target_row_count,
        tr.tfc_ambiguous_target_row_count,
        tr.tfc_bridge_quality_status_sample,
        tr.tfc_responsibility_status,
        tr.tfc_responsibility_quality_status,
        ar.admin_input_key,
        ar.admin_chv_code_norm,
        ar.admin_chv_team_uid,
        ar.admin_chv_team_code,
        ar.admin_chv_team_name,
        ar.admin_app_user_first_names,
        ar.admin_identity_evidence_status,
        ar.admin_source_policy,
        ar.admin_district_code,
        ar.admin_district_org_unit_uid,
        ar.admin_district_name,
        ar.admin_governorate_org_unit_uid,
        ar.admin_governorate_code,
        ar.admin_governorate_name,
        ar.admin_status,
        ar.admin_quality_status,
        aar.app_activity_chv_team_uid,
        aar.app_activity_chv_team_code,
        aar.app_user_assigned_count,
        aar.app_user_seen_count,
        aar.app_user_never_seen_count,
        aar.latest_user_seen_at,
        CASE
            WHEN aar.app_activity_visibility_status IS NOT NULL
                THEN aar.app_activity_visibility_status
            WHEN COALESCE(
                sr.scope_chv_team_uid,
                tr.tfc_matched_chv_team_uid,
                ar.admin_chv_team_uid,
                c.comparison_chv_team_uid
            ) IS NULL THEN 'no_chv_team_uid_for_app_activity'
            ELSE 'no_app_activity_context'
        END AS app_activity_visibility_status,
        sh.observed_month_row_count,
        sh.observed_both_source_month_count,
        sh.observed_direct_only_month_count,
        sh.observed_tfc_only_month_count,
        sh.latest_any_source_month,
        sh.latest_direct_source_month,
        sh.latest_tfc_source_month,
        c.comparison_key,
        c.source_presence_status,
        c.comparison_status,
        c.comparison_quality_status,
        c.direct_source_present,
        c.tfc_source_present,
        c.comparable_metric_difference_count,
        c.has_comparable_metric_difference,
        c.has_source_warning_context,
        c.has_source_unresolved_context,
        c.direct_source_work_item_count,
        c.direct_metric_value_work_item_count,
        c.direct_unresolved_work_item_count,
        c.direct_warning_work_item_count,
        c.direct_case_row_count,
        c.direct_case_tested_count,
        c.direct_case_positive_count,
        c.direct_case_managed_treatment_count,
        c.direct_case_referral_count,
        c.direct_awareness_session_count,
        c.direct_awareness_beneficiaries_total,
        c.tfc_source_work_item_count,
        c.tfc_metric_value_work_item_count,
        c.tfc_unresolved_work_item_count,
        c.tfc_warning_work_item_count,
        c.tfc_reported_probable_cases,
        c.tfc_reported_mrdt_tested_cases,
        c.tfc_reported_confirmed_positive_cases,
        c.tfc_reported_treated_cases,
        c.tfc_reported_referred_cases,
        c.tfc_reported_education_sessions_total,
        c.tfc_reported_education_beneficiaries_total,
        c.tfc_reported_mrdt_received,
        c.tfc_reported_act_received,
        c.delta_case_rows_vs_tfc_probable_cases,
        c.delta_tested_cases,
        c.delta_confirmed_positive_cases,
        c.delta_treated_cases,
        c.delta_referred_cases,
        c.delta_awareness_vs_tfc_education_sessions,
        c.delta_awareness_vs_tfc_education_beneficiaries,
        c.comparison_chv_team_uid,
        c.comparison_chv_team_code,
        c.comparison_chv_code_norm,
        c.comparison_chv_name,
        c.comparison_tfc_team_uid,
        c.comparison_tfc_team_code,
        c.comparison_tfc_team_name,
        c.comparison_district_code,
        c.comparison_district_name,
        c.comparison_governorate_code,
        c.comparison_governorate_name
    FROM base b
    LEFT JOIN scope_rollup sr
        ON sr.chv_join_key = b.chv_join_key
    LEFT JOIN tfc_rollup tr
        ON tr.chv_join_key = b.chv_join_key
    LEFT JOIN admin_rollup ar
        ON ar.chv_join_key = b.chv_join_key
    LEFT JOIN app_activity_rollup aar
        ON aar.chv_join_key = b.chv_join_key
    LEFT JOIN source_history sh
        ON sh.chv_join_key = b.chv_join_key
    LEFT JOIN iccm_work.iccm_chv_tfc_monthly_service_comparison c
        ON c.comparison_chv_join_key = b.chv_join_key
       AND c.period_start_date = b.period_start_date
),
classified AS (
    SELECT
        j.*,
        j.comparison_key IS NOT NULL AS has_any_source_for_month,
        NOT (j.comparison_key IS NOT NULL) AS no_source_observed_for_month,
        COALESCE(j.app_user_assigned_count, 0) = 0
            AS no_app_user_assigned,
        j.app_activity_visibility_status = 'assigned_app_user_never_seen'
            AS app_user_never_seen,
        j.app_activity_visibility_status = 'app_user_seen_but_inactive_30d'
            AS app_user_inactive_30d,
        j.app_activity_visibility_status = 'app_user_seen_recently_30d'
            AS app_user_seen_recently_30d,
        j.in_current_chv_scope
            AND j.app_activity_visibility_status IN (
                'no_app_user_assigned',
                'assigned_app_user_never_seen',
                'app_user_seen_but_inactive_30d',
                'no_app_activity_context',
                'no_chv_team_uid_for_app_activity'
            ) AS app_activity_attention_needed,
        j.in_current_chv_scope
            AND NOT j.in_tfc_target_responsibility
            AS missing_tfc_responsibility,
        CASE
            WHEN j.in_current_chv_scope
             AND j.in_tfc_target_responsibility
                THEN 'current_scope_with_tfc_responsibility'
            WHEN j.in_current_chv_scope
             AND NOT j.in_tfc_target_responsibility
                THEN 'current_scope_without_tfc_responsibility'
            WHEN NOT j.in_current_chv_scope
             AND j.in_tfc_target_responsibility
                THEN 'tfc_target_without_current_chv_scope'
            ELSE 'observed_source_without_scope_or_tfc_responsibility'
        END AS scope_visibility_status,
        COALESCE(
            j.source_presence_status,
            'no_source_observed_for_month'
        ) AS reporting_visibility_status,
        CASE
            WHEN j.in_current_chv_scope
             AND NOT j.in_tfc_target_responsibility
             AND j.comparison_key IS NULL
                THEN 'missing_tfc_responsibility_and_no_source_observed'
            WHEN j.in_current_chv_scope
             AND NOT j.in_tfc_target_responsibility
                THEN 'missing_tfc_responsibility'
            WHEN NOT j.in_current_chv_scope
             AND j.in_tfc_target_responsibility
                THEN 'tfc_target_without_current_chv_scope'
            WHEN j.comparison_key IS NULL
                THEN 'no_source_observed_for_month'
            WHEN j.source_presence_status = 'direct_chv_only'
                THEN 'direct_chv_only'
            WHEN j.source_presence_status = 'tfc_monthly_only'
                THEN 'tfc_monthly_only'
            WHEN j.has_comparable_metric_difference
                THEN 'source_value_difference'
            WHEN j.has_source_unresolved_context
                THEN 'source_unresolved_context'
            WHEN j.has_source_warning_context
                THEN 'source_warning_context'
            ELSE 'no_attention_flag'
        END AS management_attention_status,
        CASE
            WHEN j.comparison_key IS NULL
                THEN 'generated_no_source_visibility_row'
            ELSE j.comparison_quality_status
        END AS reporting_visibility_quality_status
    FROM joined j
)
SELECT
    md5(
        concat_ws(
            '|',
            'iccm_scope_quality_summary',
            COALESCE(period_start_date::text, '__NULL__'),
            COALESCE(chv_join_key, '__NULL__')
        )
    ) AS scope_quality_summary_key,
    'month'::text AS period_type,
    period_start_date,
    period_end_date,
    chv_join_key AS visibility_chv_join_key,
    COALESCE(
        scope_chv_team_uid,
        tfc_matched_chv_team_uid,
        admin_chv_team_uid,
        comparison_chv_team_uid
    ) AS visibility_chv_team_uid,
    COALESCE(
        scope_chv_team_code,
        tfc_matched_chv_team_code,
        admin_chv_team_code,
        comparison_chv_team_code
    ) AS visibility_chv_team_code,
    COALESCE(
        scope_chv_code_norm,
        tfc_target_chv_code_norm,
        admin_chv_code_norm,
        comparison_chv_code_norm
    ) AS visibility_chv_code_norm,
    COALESCE(
        scope_chv_team_name,
        tfc_matched_chv_team_name,
        admin_chv_team_name,
        comparison_chv_name
    ) AS visibility_chv_name,
    COALESCE(
        scope_app_user_first_names,
        tfc_matched_chv_app_user_first_names,
        admin_app_user_first_names
    ) AS visibility_chv_user_name,
    COALESCE(tfc_team_uid, comparison_tfc_team_uid)
        AS visibility_tfc_team_uid,
    COALESCE(tfc_team_code, comparison_tfc_team_code)
        AS visibility_tfc_team_code,
    COALESCE(tfc_team_name, comparison_tfc_team_name)
        AS visibility_tfc_team_name,
    COALESCE(
        tfc_target_parent_district_code,
        admin_district_code,
        scope_assignment_district_code,
        comparison_district_code
    ) AS visibility_district_code,
    COALESCE(
        tfc_target_parent_district_name,
        admin_district_name,
        scope_assignment_district_name,
        comparison_district_name
    ) AS visibility_district_name,
    COALESCE(
        tfc_target_governorate_code,
        admin_governorate_code,
        scope_assignment_governorate_code,
        comparison_governorate_code
    ) AS visibility_governorate_code,
    COALESCE(
        tfc_target_governorate_name,
        admin_governorate_name,
        scope_assignment_governorate_name,
        comparison_governorate_name
    ) AS visibility_governorate_name,
    scope_visibility_status,
    reporting_visibility_status,
    management_attention_status,
    reporting_visibility_quality_status,
    seeded_by_current_chv_scope,
    seeded_by_tfc_target_responsibility,
    seeded_by_observed_source,
    in_current_chv_scope,
    in_tfc_target_responsibility,
    has_observed_source_history,
    app_activity_visibility_status,
    no_app_user_assigned,
    app_user_never_seen,
    app_user_inactive_30d,
    app_user_seen_recently_30d,
    app_activity_attention_needed,
    COALESCE(app_user_assigned_count, 0)::integer AS app_user_assigned_count,
    COALESCE(app_user_seen_count, 0)::integer AS app_user_seen_count,
    COALESCE(app_user_never_seen_count, 0)::integer
        AS app_user_never_seen_count,
    latest_user_seen_at,
    CASE
        WHEN latest_user_seen_at IS NULL THEN NULL::integer
        ELSE (current_date - latest_user_seen_at::date)::integer
    END AS days_since_latest_user_seen,
    'current_user_last_seen_snapshot'::text AS app_activity_snapshot_policy,
    has_any_source_for_month,
    no_source_observed_for_month,
    missing_tfc_responsibility,
    COALESCE(direct_source_present, false) AS direct_source_present,
    COALESCE(tfc_source_present, false) AS tfc_source_present,
    comparison_key,
    comparison_status,
    comparison_quality_status,
    comparable_metric_difference_count,
    COALESCE(has_comparable_metric_difference, false)
        AS has_comparable_metric_difference,
    COALESCE(has_source_warning_context, false)
        AS has_source_warning_context,
    COALESCE(has_source_unresolved_context, false)
        AS has_source_unresolved_context,
    scope_status,
    scope_quality_status,
    scope_team_user_status,
    scope_row_count,
    scope_catchment_assignment_row_count,
    scope_unassigned_row_count,
    scope_assignment_count,
    scope_catchment_count,
    scope_assignment_district_count,
    scope_assignment_district_code,
    scope_assignment_district_name,
    scope_assignment_governorate_code,
    scope_assignment_governorate_name,
    scope_unresolved_row_count,
    scope_warning_row_count,
    tfc_responsibility_status,
    tfc_responsibility_quality_status,
    tfc_target_row_count,
    tfc_team_count,
    tfc_target_district_count,
    tfc_valid_target_row_count,
    tfc_warning_target_row_count,
    tfc_unresolved_target_row_count,
    tfc_ambiguous_target_row_count,
    tfc_bridge_quality_status_sample,
    tfc_target_chv_org_unit_uid,
    tfc_target_chv_org_unit_code,
    tfc_target_chv_org_unit_name,
    tfc_target_parent_district_code,
    tfc_target_parent_district_name,
    admin_input_key,
    admin_identity_evidence_status,
    admin_source_policy,
    admin_status,
    admin_quality_status,
    admin_district_code,
    admin_district_name,
    observed_month_row_count,
    observed_both_source_month_count,
    observed_direct_only_month_count,
    observed_tfc_only_month_count,
    latest_any_source_month,
    latest_direct_source_month,
    latest_tfc_source_month,
    direct_source_work_item_count,
    direct_metric_value_work_item_count,
    direct_unresolved_work_item_count,
    direct_warning_work_item_count,
    direct_case_row_count,
    direct_case_tested_count,
    direct_case_positive_count,
    direct_case_managed_treatment_count,
    direct_case_referral_count,
    direct_awareness_session_count,
    direct_awareness_beneficiaries_total,
    tfc_source_work_item_count,
    tfc_metric_value_work_item_count,
    tfc_unresolved_work_item_count,
    tfc_warning_work_item_count,
    tfc_reported_probable_cases,
    tfc_reported_mrdt_tested_cases,
    tfc_reported_confirmed_positive_cases,
    tfc_reported_treated_cases,
    tfc_reported_referred_cases,
    tfc_reported_education_sessions_total,
    tfc_reported_education_beneficiaries_total,
    tfc_reported_mrdt_received,
    tfc_reported_act_received,
    delta_case_rows_vs_tfc_probable_cases,
    delta_tested_cases,
    delta_confirmed_positive_cases,
    delta_treated_cases,
    delta_referred_cases,
    delta_awareness_vs_tfc_education_sessions,
    delta_awareness_vs_tfc_education_beneficiaries,
    'observed_months_from_current_comparison_sources'::text
        AS reporting_month_source_policy,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    cal.iso_week_end_date,
    now() AS built_at
FROM classified cls
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = cls.period_start_date;

CREATE UNIQUE INDEX iccm_scope_quality_summary_key_idx
    ON iccm_work.iccm_scope_quality_summary (scope_quality_summary_key);

CREATE UNIQUE INDEX iccm_scope_quality_summary_grain_idx
    ON iccm_work.iccm_scope_quality_summary (
        period_start_date,
        visibility_chv_join_key
    );

CREATE INDEX iccm_scope_quality_summary_status_idx
    ON iccm_work.iccm_scope_quality_summary (
        management_attention_status,
        reporting_visibility_status
    );

CREATE INDEX iccm_scope_quality_summary_app_activity_idx
    ON iccm_work.iccm_scope_quality_summary (
        app_activity_visibility_status,
        period_start_date
    );

CREATE INDEX iccm_scope_quality_summary_tfc_idx
    ON iccm_work.iccm_scope_quality_summary (
        visibility_tfc_team_uid,
        period_start_date
    );

CREATE INDEX iccm_scope_quality_summary_district_idx
    ON iccm_work.iccm_scope_quality_summary (
        visibility_district_code,
        period_start_date
    );

CREATE INDEX iccm_scope_quality_summary_chv_idx
    ON iccm_work.iccm_scope_quality_summary (
        visibility_chv_team_uid,
        period_start_date
    );

COMMENT ON TABLE iccm_work.iccm_scope_quality_summary IS
    'Generated ICCM scope quality and reporting visibility surface at CHV/reporting-month grain. It crosses current CHV scope, TFC target responsibility, and observed-source CHV keys with observed months from the accepted comparison surface, exposing missing TFC responsibility, no-source rows, and current app-activity visibility from public.user_last_seen. App activity is user interaction/adoption context, not service reporting truth. This surface is not final completeness/readiness, an official due calendar, stock ledger/custody, denominator, or BI mart.';

ANALYZE iccm_work.iccm_scope_quality_summary;
