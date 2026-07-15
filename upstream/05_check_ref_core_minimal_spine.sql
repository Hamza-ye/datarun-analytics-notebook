-- Check the first minimal ref_core spine.
--
-- This is read-only. It verifies that the generic views exist and that the
-- assignment-scope relationship can reproduce the current candidate target-list
-- counts without reading removal-bound work-schema objects.

\pset null 'NULL'

DROP TABLE IF EXISTS ref_core_supply_target_list_check_stage;

CREATE TEMP TABLE ref_core_supply_target_list_check_stage AS
SELECT *
FROM ref_core.target_list
WHERE domain_area = 'supply';

CREATE INDEX ref_core_supply_target_list_check_stage_key_idx
    ON ref_core_supply_target_list_check_stage (source_authority_key);

CREATE INDEX ref_core_supply_target_list_check_stage_assignment_idx
    ON ref_core_supply_target_list_check_stage (assignment_uid);

ANALYZE ref_core_supply_target_list_check_stage;

\echo '1) ref_core objects'
SELECT
    n.nspname AS schema_name,
    c.relname AS object_name,
    CASE c.relkind
        WHEN 'v' THEN 'view'
        WHEN 'r' THEN 'table'
        WHEN 'm' THEN 'materialized_view'
        ELSE c.relkind::text
    END AS object_type
FROM pg_class c
JOIN pg_namespace n
    ON n.oid = c.relnamespace
WHERE n.nspname = 'ref_core'
  AND c.relkind IN ('r', 'v', 'm', 'p')
ORDER BY c.relname;

\echo '2) row counts'
SELECT 'source_authority_registry' AS object_name, count(*) AS rows
FROM ref_core.source_authority_registry
UNION ALL
SELECT 'activity', count(*) FROM ref_core.activity
UNION ALL
SELECT 'app_user', count(*) FROM ref_core.app_user
UNION ALL
SELECT 'team_position', count(*) FROM ref_core.team_position
UNION ALL
SELECT 'team_user_occupancy', count(*) FROM ref_core.team_user_occupancy
UNION ALL
SELECT 'platform_org_unit', count(*) FROM ref_core.platform_org_unit
UNION ALL
SELECT 'admin_area', count(*) FROM ref_core.admin_area
UNION ALL
SELECT 'health_facility', count(*) FROM ref_core.health_facility
UNION ALL
SELECT 'identifier_bridge', count(*) FROM ref_core.identifier_bridge
UNION ALL
SELECT 'relationship', count(*) FROM ref_core.relationship
UNION ALL
SELECT 'target_list_snapshot_membership', count(*)
FROM ref_core.target_list_snapshot_membership
UNION ALL
SELECT 'target_list', count(*) FROM ref_core.target_list
ORDER BY object_name;

\echo '3) source authority declarations'
SELECT
    source_authority_key,
    domain_area,
    authority_slice,
    layer_role,
    target_entity_type,
    relationship_type,
    implementation_status
FROM ref_core.source_authority_registry
ORDER BY domain_area, source_authority_key;

\echo '4) assignment-scope parity with current candidate surfaces'
WITH form_eligible_ref_scope AS (
    SELECT
        s.slice_name,
        r.relationship_key,
        r.assignment_uid,
        r.target_org_unit_uid
    FROM (
        VALUES
            (
                'supply_routine_receipt_scope',
                'OKP7MWeEEZe',
                'z0xxGWenaov'
            ),
            (
                'supply_hf_stocktake_reporting_scope',
                'c1bnCUk9Ywi',
                'eKCIxhng48k'
            ),
            (
                'iccm_tfc_chv_target_scope',
                'XOfojOXGhhn',
                'uTociSCWOiK'
            )
    ) AS s(slice_name, activity_uid, template_uid)
    JOIN ref_core.relationship r
        ON r.relationship_type = 'assignment_scope'
       AND r.current_flag
       AND r.activity_uid = s.activity_uid
       AND COALESCE(r.assignment_forms_json, '[]'::jsonb) ? s.template_uid
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(
               COALESCE(r.team_form_permissions_json, '[]'::jsonb)
           ) AS fp(form_permission)
           WHERE fp.form_permission ->> 'form' = s.template_uid
             AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                 ? 'ADD_SUBMISSIONS'
       )
),
chv_catchment_ref_scope AS (
    SELECT
        'iccm_chv_catchment_scope'::text AS slice_name,
        r.relationship_key,
        r.assignment_uid,
        r.target_org_unit_uid
    FROM ref_core.relationship r
    WHERE r.relationship_type = 'assignment_scope'
      AND r.current_flag
      AND r.activity_uid = 'ukOZze4TzAU'
),
ref_counts AS (
    SELECT
        slice_name,
        count(*) AS ref_core_rows,
        count(DISTINCT assignment_uid) AS ref_core_assignments,
        count(DISTINCT target_org_unit_uid) AS ref_core_target_org_units
    FROM (
        SELECT * FROM form_eligible_ref_scope
        UNION ALL
        SELECT * FROM chv_catchment_ref_scope
    ) scoped
    GROUP BY slice_name
),
candidate_counts AS (
    SELECT
        'supply_routine_receipt_scope'::text AS slice_name,
        count(*) AS candidate_rows,
        count(DISTINCT assignment_uid) AS candidate_assignments,
        count(DISTINCT target_org_unit_uid) AS candidate_target_org_units
    FROM ref_core_supply_target_list_check_stage
    WHERE source_authority_key = 'supply_routine_receipt_scope'
    UNION ALL
    SELECT
        'supply_hf_stocktake_reporting_scope',
        count(*),
        count(DISTINCT assignment_uid),
        count(DISTINCT target_org_unit_uid)
    FROM ref_core_supply_target_list_check_stage
    WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
    UNION ALL
    SELECT
        'iccm_tfc_chv_target_scope',
        count(*),
        count(DISTINCT tfc_assignment_uid),
        count(DISTINCT target_chv_org_unit_uid)
    FROM iccm_work.iccm_tfc_chv_authority_input
    UNION ALL
    SELECT
        'iccm_chv_catchment_scope',
        count(*),
        count(DISTINCT assignment_uid),
        count(DISTINCT catchment_org_unit_uid)
    FROM iccm_work.iccm_chv_scope_input
    WHERE scope_row_type = 'catchment_assignment'
)
SELECT
    COALESCE(r.slice_name, c.slice_name) AS slice_name,
    r.ref_core_rows,
    c.candidate_rows,
    r.ref_core_assignments,
    c.candidate_assignments,
    r.ref_core_target_org_units,
    c.candidate_target_org_units,
    CASE
        WHEN r.ref_core_rows = c.candidate_rows
         AND r.ref_core_assignments = c.candidate_assignments
         AND r.ref_core_target_org_units = c.candidate_target_org_units
            THEN 'pass'
        ELSE 'review'
    END AS parity_status
FROM ref_counts r
FULL JOIN candidate_counts c
    ON c.slice_name = r.slice_name
ORDER BY slice_name;

\echo '5) supply HF bridge coverage through ref_core.identifier_bridge'
WITH supply_target_scope AS (
    SELECT
        s.slice_name,
        r.assignment_uid,
        r.target_org_unit_uid,
        r.target_org_unit_code
    FROM (
        VALUES
            (
                'supply_routine_receipt_scope',
                'OKP7MWeEEZe',
                'z0xxGWenaov'
            ),
            (
                'supply_hf_stocktake_reporting_scope',
                'c1bnCUk9Ywi',
                'eKCIxhng48k'
            )
    ) AS s(slice_name, activity_uid, template_uid)
    JOIN ref_core.relationship r
        ON r.relationship_type = 'assignment_scope'
       AND r.current_flag
       AND r.activity_uid = s.activity_uid
       AND COALESCE(r.assignment_forms_json, '[]'::jsonb) ? s.template_uid
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(
               COALESCE(r.team_form_permissions_json, '[]'::jsonb)
           ) AS fp(form_permission)
           WHERE fp.form_permission ->> 'form' = s.template_uid
             AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                 ? 'ADD_SUBMISSIONS'
       )
)
SELECT
    sts.slice_name,
    count(*) AS target_assignment_rows,
    count(*) FILTER (WHERE ib.bridge_key IS NOT NULL) AS exact_hf_bridge_rows,
    count(*) FILTER (WHERE ib.bridge_key IS NULL) AS missing_exact_hf_bridge_rows,
    count(DISTINCT sts.target_org_unit_uid)
        FILTER (WHERE ib.bridge_key IS NULL) AS missing_exact_hf_bridge_org_units
FROM supply_target_scope sts
LEFT JOIN ref_core.identifier_bridge ib
    ON ib.entity_type = 'health_facility'
   AND ib.source_table = 'public.org_unit'
   AND ib.source_identifier_type = 'org_unit_uid'
   AND ib.source_identifier_value = sts.target_org_unit_uid
GROUP BY sts.slice_name
ORDER BY sts.slice_name;

\echo '6) unresolved generic relationship keys'
SELECT
    relationship_type,
    quality_status,
    count(*) AS rows
FROM ref_core.relationship
WHERE quality_status <> 'valid'
GROUP BY relationship_type, quality_status
ORDER BY relationship_type, quality_status;

\echo '7) ref_core.target_list supply scope summary'
SELECT
    source_authority_key,
    target_list_name,
    count(*) AS target_list_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_entity_code) AS target_entity_codes,
    count(*) FILTER (WHERE target_bridge_method = 'dims_hf_code')
        AS exact_hf_bridge_rows,
    count(*) FILTER (
        WHERE target_bridge_method = 'platform_org_unit_code_warning_bridge'
    ) AS platform_code_bridge_warning_rows,
    count(*) FILTER (WHERE target_bridge_method = 'unresolved')
        AS unresolved_rows
FROM ref_core_supply_target_list_check_stage
GROUP BY source_authority_key, target_list_name
ORDER BY source_authority_key, target_list_name;

\echo '8) ref_core.target_list promoted routine receipt scope'
SELECT
    source_authority_key,
    target_list_name,
    count(*) AS ref_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_entity_code) AS target_entity_codes,
    count(*) FILTER (WHERE target_bridge_method = 'dims_hf_code')
        AS exact_hf_bridge_rows,
    count(*) FILTER (
        WHERE target_bridge_method = 'platform_org_unit_code_warning_bridge'
    ) AS platform_bridge_rows,
    count(*) FILTER (WHERE target_bridge_method = 'unresolved')
        AS unresolved_rows
FROM ref_core_supply_target_list_check_stage
WHERE source_authority_key = 'supply_routine_receipt_scope'
GROUP BY source_authority_key, target_list_name
ORDER BY source_authority_key, target_list_name;

\echo '9) ref_core.target_list promoted stocktake scope'
SELECT
    source_authority_key,
    target_list_name,
    count(*) AS ref_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_entity_code) AS target_entity_codes,
    count(*) FILTER (WHERE target_bridge_method = 'dims_hf_code')
        AS exact_hf_bridge_rows,
    count(*) FILTER (
        WHERE target_bridge_method = 'platform_org_unit_code_warning_bridge'
    ) AS platform_bridge_rows,
    count(*) FILTER (WHERE target_bridge_method = 'unresolved')
        AS unresolved_rows
FROM ref_core_supply_target_list_check_stage
WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
GROUP BY source_authority_key, target_list_name;

\echo '10) source-MU relationship summary'
SELECT
    relationship_type,
    source_authority,
    activity_uid,
    template_uid,
    quality_status,
    notes,
    count(*) AS rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS source_mu_org_units
FROM ref_core.relationship
WHERE relationship_type = 'team_position_source_mu_context'
GROUP BY
    relationship_type,
    source_authority,
    activity_uid,
    template_uid,
    quality_status,
    notes
ORDER BY rows DESC;

\echo '11) source-MU relationship coverage for routine receipt target-list teams'
WITH ref_rows AS (
    SELECT
        team_uid,
        CASE
            WHEN quality_status = 'valid' THEN 'valid'
            WHEN quality_status = 'ambiguous' THEN 'ambiguous'
            WHEN notes = 'no_team_user' THEN 'no_team_user'
            WHEN notes = 'no_mu_user_group' THEN 'no_mu_user_group'
            ELSE 'unresolved'
        END AS mu_context_status
    FROM ref_core.relationship
    WHERE relationship_type = 'team_position_source_mu_context'
      AND source_authority = 'supply_routine_receipt_source_mu_context'
),
target_list_teams AS (
    SELECT DISTINCT
        team_uid
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_routine_receipt_scope'
)
SELECT
    count(*) AS receipt_target_list_teams,
    count(*) FILTER (WHERE r.team_uid IS NOT NULL)
        AS teams_with_source_mu_relationship,
    count(*) FILTER (WHERE r.team_uid IS NULL)
        AS teams_missing_source_mu_relationship,
    count(*) FILTER (WHERE r.mu_context_status = 'valid')
        AS teams_with_valid_source_mu_context,
    count(*) FILTER (WHERE r.mu_context_status <> 'valid')
        AS teams_with_warning_or_unresolved_source_mu_context
FROM target_list_teams t
LEFT JOIN ref_rows r
    ON r.team_uid = t.team_uid;

\echo '12) target-HF route/group relationship summary'
SELECT
    relationship_type,
    source_authority,
    activity_uid,
    template_uid,
    quality_status,
    notes,
    count(*) AS rows,
    count(DISTINCT left_entity_key) AS target_org_units,
    count(DISTINCT target_org_unit_uid) AS route_mu_org_units
FROM ref_core.relationship
WHERE relationship_type = 'target_org_unit_mu_route_group_context'
GROUP BY
    relationship_type,
    source_authority,
    activity_uid,
    template_uid,
    quality_status,
    notes
ORDER BY rows DESC;

\echo '13) target-HF route/group coverage for routine receipt target list'
WITH route_group AS (
    SELECT
        left_entity_key AS target_org_unit_uid,
        count(DISTINCT right_entity_key) FILTER (
            WHERE right_entity_key IS NOT NULL
        ) AS route_mu_group_count
    FROM ref_core.relationship
    WHERE relationship_type = 'target_org_unit_mu_route_group_context'
      AND source_authority = 'supply_routine_receipt_target_mu_route_group'
      AND activity_uid = 'OKP7MWeEEZe'
      AND template_uid = 'z0xxGWenaov'
      AND quality_status = 'valid'
    GROUP BY left_entity_key
)
SELECT
    count(*) AS receipt_target_assignments,
    count(DISTINCT tl.target_org_unit_uid) AS receipt_target_org_units,
    count(*) FILTER (WHERE COALESCE(rg.route_mu_group_count, 0) = 0)
        AS rows_with_no_route_group,
    count(*) FILTER (WHERE rg.route_mu_group_count = 1)
        AS rows_with_one_route_group,
    count(*) FILTER (WHERE rg.route_mu_group_count > 1)
        AS rows_with_multiple_route_groups,
    count(DISTINCT tl.target_org_unit_uid) FILTER (
        WHERE COALESCE(rg.route_mu_group_count, 0) = 0
    ) AS target_org_units_with_no_route_group,
    count(DISTINCT tl.target_org_unit_uid) FILTER (
        WHERE rg.route_mu_group_count > 1
    ) AS target_org_units_with_multiple_route_groups
FROM ref_core.target_list tl
LEFT JOIN route_group rg
    ON rg.target_org_unit_uid = tl.target_org_unit_uid
WHERE tl.source_authority_key = 'supply_routine_receipt_scope';

\echo '14) LSM go-live snapshot and current live target-list summary'
SELECT
    source_authority_key,
    target_list_name,
    scope_time_perspective,
    snapshot_name,
    min(snapshot_effective_at) AS snapshot_effective_at,
    min(snapshot_captured_at) AS snapshot_captured_at,
    count(*) AS membership_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(*) FILTER (WHERE denominator_eligible_flag)
        AS denominator_eligible_rows,
    count(*) FILTER (WHERE quality_status <> 'valid')
        AS warning_or_unresolved_rows
FROM ref_core.target_list
WHERE source_authority_key IN (
    'lsm_2026_field_go_live_scope',
    'lsm_2026_field_live_scope'
)
GROUP BY
    source_authority_key,
    target_list_name,
    scope_time_perspective,
    snapshot_name
ORDER BY scope_time_perspective, target_list_name;

\echo '15) LSM snapshot versus live membership changes'
WITH snapshot AS (
    SELECT
        assignment_uid,
        target_org_unit_uid,
        team_uid
    FROM ref_core.target_list
    WHERE source_authority_key = 'lsm_2026_field_go_live_scope'
),
live AS (
    SELECT
        assignment_uid,
        target_org_unit_uid,
        team_uid
    FROM ref_core.target_list
    WHERE source_authority_key = 'lsm_2026_field_live_scope'
)
SELECT
    CASE
        WHEN snapshot.assignment_uid IS NOT NULL
         AND live.assignment_uid IS NOT NULL THEN 'in_snapshot_and_live'
        WHEN snapshot.assignment_uid IS NOT NULL
            THEN 'snapshot_removed_from_live'
        ELSE 'live_added_after_snapshot'
    END AS scope_change_status,
    count(*) AS rows,
    count(DISTINCT COALESCE(
        snapshot.target_org_unit_uid,
        live.target_org_unit_uid
    )) AS target_org_units,
    count(DISTINCT COALESCE(snapshot.team_uid, live.team_uid)) AS teams
FROM snapshot
FULL JOIN live
    ON live.assignment_uid = snapshot.assignment_uid
GROUP BY scope_change_status
ORDER BY scope_change_status;

\echo '16) LSM snapshot persistence and target-list invariants'
WITH invariant AS (
    SELECT
        (SELECT count(*)
         FROM ref_core.target_list_snapshot_membership
         WHERE snapshot_name = 'lsm_2026_field_go_live')
            AS snapshot_source_rows,
        (SELECT count(DISTINCT source_relationship_key)
         FROM ref_core.target_list_snapshot_membership
         WHERE snapshot_name = 'lsm_2026_field_go_live')
            AS snapshot_source_relationships,
        (SELECT count(*)
         FROM ref_core.target_list
         WHERE source_authority_key = 'lsm_2026_field_go_live_scope')
            AS snapshot_target_list_rows,
        (SELECT count(*)
         FROM ref_core.target_list
         WHERE source_authority_key = 'lsm_2026_field_go_live_scope'
           AND (
               scope_time_perspective <> 'go_live_snapshot'
               OR snapshot_name <> 'lsm_2026_field_go_live'
               OR snapshot_effective_at IS NULL
               OR snapshot_captured_at IS NULL
               OR NOT denominator_eligible_flag
           )) AS invalid_snapshot_rows,
        (SELECT count(DISTINCT snapshot_effective_at)
         FROM ref_core.target_list_snapshot_membership
         WHERE snapshot_name = 'lsm_2026_field_go_live')
            AS distinct_snapshot_effective_timestamps,
        (SELECT count(DISTINCT snapshot_captured_at)
         FROM ref_core.target_list_snapshot_membership
         WHERE snapshot_name = 'lsm_2026_field_go_live')
            AS distinct_snapshot_capture_timestamps,
        (SELECT count(*)
         FROM (
             SELECT target_list_key
             FROM ref_core.target_list
             GROUP BY target_list_key
             HAVING count(*) > 1
         ) duplicate_key) AS duplicate_target_list_keys
)
SELECT
    *,
    CASE
        WHEN snapshot_source_rows = snapshot_source_relationships
         AND snapshot_source_rows = snapshot_target_list_rows
         AND snapshot_source_rows > 0
         AND invalid_snapshot_rows = 0
         AND distinct_snapshot_effective_timestamps = 1
         AND distinct_snapshot_capture_timestamps = 1
         AND duplicate_target_list_keys = 0
            THEN 'pass'
        ELSE 'review'
    END AS invariant_status
FROM invariant;
