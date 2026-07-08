-- Profile AMDD reference candidate shapes.
--
-- Read-only except for temporary tables. This script turns the AMDD
-- source-authority worksheet into executable candidate shapes without creating
-- persistent ref_core or supply_work objects.
--
-- It keeps these questions separate:
-- - campaign target-holder source rows;
-- - store-point source/context rows;
-- - selectable store-team -> distribution-team access rows;
-- - wh_stocktake_901 holder status;
-- - observed rows that validate or consume those candidate statuses.

\pset null 'NULL'
\pset pager off

DROP TABLE IF EXISTS amdd_ref_template_scope;
CREATE TEMP TABLE amdd_ref_template_scope AS
WITH amdd_activity AS (
    SELECT
        id AS activity_id,
        uid AS activity_uid,
        code AS activity_code,
        name AS activity_name
    FROM public.activity
    WHERE uid = 'JD0PHjVL1r5'
),
template_dict(template_uid, reference_lane, template_role_candidate) AS (
    VALUES
        ('z0xxGWenaov', 'target_holder_work', 'campaign_target_receipt'),
        ('m47cGQCkrKC', 'target_holder_work', 'damaged_expired_removal'),
        ('QBVcGxiko2q', 'mixed_holder_work', 'campaign_stocktake_snapshot'),
        ('KyX2QVNHAy5', 'store_team_work', 'store_team_issue_or_receipt'),
        ('PBPpagrcHRm', 'store_team_work', 'store_team_return'),
        ('TL8aYAW2SkP', 'parked_middle_work', 'campaign_invoice_or_issue'),
        ('c8cIacTgINs', 'parked_middle_work', 'campaign_inbound_receipt'),
        ('liQui5RJ2Lh', 'parked_middle_work', 'campaign_stock_transfer')
)
SELECT
    act.activity_id,
    act.activity_uid,
    act.activity_code,
    act.activity_name,
    td.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    td.reference_lane,
    td.template_role_candidate
FROM amdd_activity act
CROSS JOIN template_dict td
LEFT JOIN public.data_template dt
    ON dt.uid = td.template_uid;

CREATE INDEX amdd_ref_template_scope_uid_idx
    ON amdd_ref_template_scope (template_uid);

DROP TABLE IF EXISTS amdd_ref_org_unit_flags;
CREATE TEMP TABLE amdd_ref_org_unit_flags AS
SELECT
    ou.id AS org_unit_id,
    ou.uid AS org_unit_uid,
    ou.code AS org_unit_code,
    ou.name AS org_unit_name,
    ou.level AS org_unit_level,
    bool_or(lower(COALESCE(oug.code, '')) = 'amd_01_jan2026_hfs_target'
        OR lower(COALESCE(oug.name, '')) LIKE '%amd%jan%2026%hfs%target%'
    ) AS amdd_hfs_target_flag,
    bool_or(lower(COALESCE(oug.code, '')) = 'amd_01_jan2026_chvs_target'
        OR lower(COALESCE(oug.name, '')) LIKE '%amd%jan%2026%chv%target%'
    ) AS amdd_chv_target_flag,
    bool_or(lower(COALESCE(oug.code, '')) = 'health_facilities'
        OR lower(COALESCE(oug.name, '')) LIKE '%health%facilit%'
    ) AS generic_health_facility_flag,
    bool_or(lower(COALESCE(oug.code, '')) = 'chvs'
        OR lower(COALESCE(oug.name, '')) LIKE '%community%health%volunteer%'
    ) AS generic_chv_flag,
    bool_or(lower(COALESCE(oug.code, '')) = 'malaria_units'
        OR lower(COALESCE(oug.code, '')) LIKE 'oug_mu_%'
        OR lower(COALESCE(oug.name, '')) LIKE '%malaria unit%'
    ) AS malaria_unit_group_flag,
    string_agg(DISTINCT oug.code, ', ' ORDER BY oug.code)
        FILTER (WHERE oug.code IS NOT NULL) AS org_unit_group_codes
FROM public.org_unit ou
LEFT JOIN public.org_unit_group_members ougm
    ON ougm.org_unit_id = ou.id
LEFT JOIN public.org_unit_group oug
    ON oug.id = ougm.group_id
GROUP BY ou.id, ou.uid, ou.code, ou.name, ou.level;

CREATE INDEX amdd_ref_org_unit_flags_id_idx
    ON amdd_ref_org_unit_flags (org_unit_id);

CREATE INDEX amdd_ref_org_unit_flags_uid_idx
    ON amdd_ref_org_unit_flags (org_unit_uid);

DROP TABLE IF EXISTS amdd_ref_assignment_template;
CREATE TEMP TABLE amdd_ref_assignment_template AS
WITH assignment_form AS (
    SELECT
        ts.activity_id,
        ts.activity_uid,
        ts.activity_code,
        ts.template_uid,
        ts.template_code,
        ts.reference_lane,
        ts.template_role_candidate,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.org_unit_id AS assignment_target_org_unit_id,
        ou.org_unit_uid AS assignment_target_org_unit_uid,
        ou.org_unit_code AS assignment_target_org_unit_code,
        ou.org_unit_name AS assignment_target_org_unit_name,
        ou.org_unit_level AS assignment_target_org_unit_level,
        ou.amdd_hfs_target_flag,
        ou.amdd_chv_target_flag,
        ou.generic_health_facility_flag,
        ou.generic_chv_flag,
        ou.malaria_unit_group_flag,
        ou.org_unit_group_codes,
        ass.forms AS assignment_forms,
        ass.properties_map AS assignment_properties_map,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS assignment_wh_org_unit_uid,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_name'
            AS assignment_wh_org_unit_name,
        team.id AS team_id,
        team.uid AS team_uid,
        team.code AS team_code,
        team.name AS team_name,
        COALESCE(team.disabled, false) AS team_disabled,
        team.form_permissions AS team_form_permissions,
        team.properties_map AS team_properties_map,
        NULLIF(team.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS team_wh_org_unit_uid,
        NULLIF(team.properties_map, '')::jsonb ->> 'wh_org_unit_name'
            AS team_wh_org_unit_name
    FROM amdd_ref_template_scope ts
    JOIN public.assignment ass
        ON ass.activity_id = ts.activity_id
    JOIN public.team team
        ON team.id = ass.team_id
    LEFT JOIN amdd_ref_org_unit_flags ou
        ON ou.org_unit_id = ass.org_unit_id
    WHERE COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
          ? ts.template_uid
),
with_permission AS (
    SELECT
        af.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(af.team_form_permissions, '')::jsonb, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = af.template_uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM assignment_form af
)
SELECT
    wp.*,
    NOT wp.assignment_deleted
      AND wp.assignment_deleted_at IS NULL
      AND NOT wp.team_disabled AS active_assignment_team_flag,
    NOT wp.assignment_deleted
      AND wp.assignment_deleted_at IS NULL
      AND NOT wp.team_disabled
      AND wp.team_can_add_submission AS form_eligible_flag,
    CASE
        WHEN wp.assignment_target_org_unit_uid IS NULL
            THEN 'unresolved_target_org_unit'
        WHEN wp.amdd_hfs_target_flag AND wp.amdd_chv_target_flag
            THEN 'amdd_hfs_and_chv_target'
        WHEN wp.amdd_hfs_target_flag
            THEN 'amdd_hfs_target'
        WHEN wp.amdd_chv_target_flag
            THEN 'amdd_chv_target'
        WHEN wp.generic_health_facility_flag
            THEN 'generic_health_facility'
        WHEN wp.generic_chv_flag
            THEN 'generic_chv'
        WHEN wp.malaria_unit_group_flag
            THEN 'malaria_unit_group'
        WHEN wp.assignment_target_org_unit_level <= 2
            THEN 'admin_or_high_level_context'
        ELSE 'other_platform_org_unit'
    END AS target_context_candidate
FROM with_permission wp;

CREATE INDEX amdd_ref_assignment_template_assignment_idx
    ON amdd_ref_assignment_template (assignment_uid, template_uid);

CREATE INDEX amdd_ref_assignment_template_team_idx
    ON amdd_ref_assignment_template (team_id);

CREATE INDEX amdd_ref_assignment_template_target_idx
    ON amdd_ref_assignment_template (assignment_target_org_unit_uid);

DROP TABLE IF EXISTS amdd_ref_team_role_candidate;
CREATE TEMP TABLE amdd_ref_team_role_candidate AS
SELECT
    team_id,
    team_uid,
    team_code,
    team_name,
    bool_or(template_code IN ('hf_receipt_902', 'hf_return_904'))
        AS target_holder_team_role,
    bool_or(template_code IN ('wh_team_receipt_902', 'wh_team_returns_904'))
        AS store_point_team_role,
    bool_or(template_code = 'wh_stocktake_901')
        AS stocktake_team_role,
    bool_or(template_code IN (
        'disbursement_invoice_903',
        'inbound_receipt_902',
        'stock_transfer_905'
    )) AS parked_middle_team_role,
    string_agg(DISTINCT template_code, ',' ORDER BY template_code)
        AS eligible_templates
FROM amdd_ref_assignment_template
WHERE form_eligible_flag
GROUP BY team_id, team_uid, team_code, team_name;

CREATE INDEX amdd_ref_team_role_candidate_team_idx
    ON amdd_ref_team_role_candidate (team_id);

DROP TABLE IF EXISTS amdd_ref_store_template_assignment;
CREATE TEMP TABLE amdd_ref_store_template_assignment AS
SELECT DISTINCT
    at.activity_uid,
    at.activity_code,
    at.assignment_id,
    at.assignment_uid,
    at.template_uid,
    at.template_code,
    at.team_id AS store_team_id,
    at.team_uid AS store_team_uid,
    at.team_code AS store_team_code,
    at.team_name AS store_team_name,
    at.assignment_target_org_unit_id AS store_org_unit_id,
    at.assignment_target_org_unit_uid AS store_org_unit_uid,
    at.assignment_target_org_unit_code AS store_org_unit_code,
    at.assignment_target_org_unit_name AS store_org_unit_name,
    at.assignment_target_org_unit_level AS store_org_unit_level,
    at.target_context_candidate AS store_context_candidate,
    at.org_unit_group_codes AS store_org_unit_group_codes
FROM amdd_ref_assignment_template at
WHERE at.form_eligible_flag
  AND at.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904');

CREATE INDEX amdd_ref_store_template_assignment_team_idx
    ON amdd_ref_store_template_assignment (store_team_id);

CREATE INDEX amdd_ref_store_template_assignment_ou_idx
    ON amdd_ref_store_template_assignment (store_org_unit_uid);

DROP TABLE IF EXISTS amdd_ref_store_org_team_candidate;
CREATE TEMP TABLE amdd_ref_store_org_team_candidate AS
SELECT DISTINCT
    activity_uid,
    activity_code,
    store_team_id,
    store_team_uid,
    store_team_code,
    store_team_name,
    store_org_unit_id,
    store_org_unit_uid,
    store_org_unit_code,
    store_org_unit_name,
    store_org_unit_level,
    store_context_candidate,
    store_org_unit_group_codes
FROM amdd_ref_store_template_assignment;

CREATE INDEX amdd_ref_store_org_team_candidate_team_idx
    ON amdd_ref_store_org_team_candidate (store_team_id);

CREATE INDEX amdd_ref_store_org_team_candidate_ou_idx
    ON amdd_ref_store_org_team_candidate (store_org_unit_uid);

DROP TABLE IF EXISTS amdd_ref_stocktake_holder_status_candidate;
CREATE TEMP TABLE amdd_ref_stocktake_holder_status_candidate AS
WITH parked_targets AS (
    SELECT DISTINCT assignment_target_org_unit_uid
    FROM amdd_ref_assignment_template
    WHERE form_eligible_flag
      AND template_code IN (
          'disbursement_invoice_903',
          'inbound_receipt_902',
          'stock_transfer_905'
      )
),
classified AS (
    SELECT
        at.activity_uid,
        at.activity_code,
        at.assignment_id,
        at.assignment_uid,
        at.template_uid,
        at.template_code,
        at.team_id,
        at.team_uid,
        at.team_code,
        at.team_name,
        at.assignment_target_org_unit_id,
        at.assignment_target_org_unit_uid,
        at.assignment_target_org_unit_code,
        at.assignment_target_org_unit_name,
        at.assignment_target_org_unit_level,
        at.target_context_candidate,
        tr.target_holder_team_role,
        tr.store_point_team_role,
        tr.parked_middle_team_role,
        tr.eligible_templates,
        COALESCE(
            at.assignment_wh_org_unit_uid,
            at.team_wh_org_unit_uid
        ) AS candidate_store_org_unit_uid,
        EXISTS (
            SELECT 1
            FROM amdd_ref_store_template_assignment sta
            WHERE sta.store_org_unit_uid = at.assignment_target_org_unit_uid
        ) AS target_is_store_template_target,
        EXISTS (
            SELECT 1
            FROM parked_targets pt
            WHERE pt.assignment_target_org_unit_uid =
                  at.assignment_target_org_unit_uid
        ) AS target_is_parked_middle_target
    FROM amdd_ref_assignment_template at
    JOIN amdd_ref_team_role_candidate tr
        ON tr.team_id = at.team_id
    WHERE at.form_eligible_flag
      AND at.template_code = 'wh_stocktake_901'
)
SELECT
    c.*,
    CASE
        WHEN c.target_context_candidate IN (
                'amdd_hfs_target',
                'amdd_chv_target',
                'generic_health_facility',
                'generic_chv'
             )
         AND c.target_holder_team_role
            THEN 'target_holder_snapshot'
        WHEN c.target_is_store_template_target
         AND c.store_point_team_role
            THEN 'store_point_snapshot'
        WHEN c.target_is_store_template_target
            THEN 'store_point_snapshot_issue'
        WHEN c.target_is_parked_middle_target
            THEN 'parked_middle_context'
        WHEN c.target_context_candidate IN (
                'admin_or_high_level_context',
                'malaria_unit_group'
             )
            THEN 'admin_or_synthetic_context'
        ELSE 'classification_issue'
    END AS stocktake_holder_status
FROM classified c;

CREATE INDEX amdd_ref_stocktake_holder_status_assignment_idx
    ON amdd_ref_stocktake_holder_status_candidate (assignment_uid);

DROP TABLE IF EXISTS amdd_ref_campaign_target_holder_source;
CREATE TEMP TABLE amdd_ref_campaign_target_holder_source AS
SELECT
    at.activity_uid,
    at.activity_code,
    at.assignment_id,
    at.assignment_uid,
    at.template_uid,
    at.template_code,
    at.template_role_candidate,
    CASE
        WHEN at.template_code IN ('hf_receipt_902', 'hf_return_904')
            THEN 'target_holder_template_assignment'
        WHEN at.template_code = 'wh_stocktake_901'
            THEN 'target_holder_stocktake_assignment'
        ELSE 'not_target_holder_source'
    END AS target_holder_source_kind,
    at.team_id,
    at.team_uid,
    at.team_code,
    at.team_name,
    at.assignment_target_org_unit_id AS target_holder_org_unit_id,
    at.assignment_target_org_unit_uid AS target_holder_org_unit_uid,
    at.assignment_target_org_unit_code AS target_holder_org_unit_code,
    at.assignment_target_org_unit_name AS target_holder_org_unit_name,
    at.assignment_target_org_unit_level AS target_holder_org_unit_level,
    at.target_context_candidate,
    at.org_unit_group_codes,
    COALESCE(
        at.assignment_wh_org_unit_uid,
        at.team_wh_org_unit_uid
    ) AS candidate_store_org_unit_uid,
    st.stocktake_holder_status,
    CASE
        WHEN at.target_context_candidate IN (
                'amdd_hfs_target',
                'amdd_chv_target',
                'generic_health_facility',
                'generic_chv'
             )
         AND (
                at.template_code IN ('hf_receipt_902', 'hf_return_904')
             OR st.stocktake_holder_status = 'target_holder_snapshot'
             )
            THEN 'accepted_candidate'
        ELSE 'classification_issue'
    END AS target_holder_source_status
FROM amdd_ref_assignment_template at
LEFT JOIN amdd_ref_stocktake_holder_status_candidate st
    ON st.assignment_uid = at.assignment_uid
   AND st.template_uid = at.template_uid
WHERE at.form_eligible_flag
  AND (
        at.template_code IN ('hf_receipt_902', 'hf_return_904')
     OR (
            at.template_code = 'wh_stocktake_901'
        AND st.stocktake_holder_status IN (
                'target_holder_snapshot',
                'classification_issue'
            )
        )
  );

CREATE INDEX amdd_ref_campaign_target_holder_source_assignment_idx
    ON amdd_ref_campaign_target_holder_source (assignment_uid, template_uid);

CREATE INDEX amdd_ref_campaign_target_holder_source_ou_idx
    ON amdd_ref_campaign_target_holder_source (target_holder_org_unit_uid);

DROP TABLE IF EXISTS amdd_ref_campaign_target_holder_candidate;
CREATE TEMP TABLE amdd_ref_campaign_target_holder_candidate AS
SELECT
    activity_uid,
    activity_code,
    target_holder_org_unit_uid,
    target_holder_org_unit_code,
    target_holder_org_unit_name,
    target_holder_org_unit_level,
    target_context_candidate,
    bool_or(target_holder_source_status = 'accepted_candidate')
        AS has_accepted_source,
    count(*) AS source_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    string_agg(DISTINCT template_code, ',' ORDER BY template_code)
        AS source_templates,
    count(*) FILTER (
        WHERE target_holder_source_status = 'classification_issue'
    ) AS issue_source_rows,
    string_agg(DISTINCT candidate_store_org_unit_uid, ', '
        ORDER BY candidate_store_org_unit_uid)
        FILTER (WHERE candidate_store_org_unit_uid IS NOT NULL)
        AS candidate_store_org_unit_uids
FROM amdd_ref_campaign_target_holder_source
GROUP BY
    activity_uid,
    activity_code,
    target_holder_org_unit_uid,
    target_holder_org_unit_code,
    target_holder_org_unit_name,
    target_holder_org_unit_level,
    target_context_candidate;

CREATE INDEX amdd_ref_campaign_target_holder_candidate_ou_idx
    ON amdd_ref_campaign_target_holder_candidate (target_holder_org_unit_uid);

DROP TABLE IF EXISTS amdd_ref_store_point_source;
CREATE TEMP TABLE amdd_ref_store_point_source AS
WITH property_store AS (
    SELECT
        th.activity_uid,
        th.activity_code,
        th.assignment_uid AS source_assignment_uid,
        th.template_uid AS source_template_uid,
        th.template_code AS source_template_code,
        th.team_id AS target_team_id,
        th.team_uid AS target_team_uid,
        th.team_code AS target_team_code,
        th.target_holder_org_unit_uid,
        th.target_context_candidate AS target_holder_context_candidate,
        th.candidate_store_org_unit_uid AS store_org_unit_uid
    FROM amdd_ref_campaign_target_holder_source th
    WHERE th.candidate_store_org_unit_uid IS NOT NULL
)
SELECT
    sta.activity_uid,
    sta.activity_code,
    'store_template_assignment' AS store_point_source_kind,
    sta.assignment_uid AS source_assignment_uid,
    sta.template_uid AS source_template_uid,
    sta.template_code AS source_template_code,
    sta.store_team_id,
    sta.store_team_uid,
    sta.store_team_code,
    sta.store_team_name,
    NULL::text AS target_team_id,
    NULL::text AS target_team_uid,
    NULL::text AS target_team_code,
    NULL::text AS target_holder_org_unit_uid,
    NULL::text AS target_holder_context_candidate,
    sta.store_org_unit_id,
    sta.store_org_unit_uid,
    sta.store_org_unit_code,
    sta.store_org_unit_name,
    sta.store_org_unit_level,
    sta.store_context_candidate,
    sta.store_org_unit_group_codes,
    'resolved_store_uid' AS store_uid_status,
    'has_store_template_assignment' AS store_assignment_status,
    'not_applicable' AS managed_team_link_status
FROM amdd_ref_store_template_assignment sta

UNION ALL

SELECT
    ps.activity_uid,
    ps.activity_code,
    'target_holder_property_store_context' AS store_point_source_kind,
    ps.source_assignment_uid,
    ps.source_template_uid,
    ps.source_template_code,
    sta.store_team_id,
    sta.store_team_uid,
    sta.store_team_code,
    sta.store_team_name,
    ps.target_team_id::text AS target_team_id,
    ps.target_team_uid,
    ps.target_team_code,
    ps.target_holder_org_unit_uid,
    ps.target_holder_context_candidate,
    store_ou.org_unit_id AS store_org_unit_id,
    ps.store_org_unit_uid,
    store_ou.org_unit_code AS store_org_unit_code,
    store_ou.org_unit_name AS store_org_unit_name,
    store_ou.org_unit_level AS store_org_unit_level,
    CASE
        WHEN store_ou.org_unit_uid IS NULL THEN 'unresolved_store_org_unit'
        WHEN store_ou.amdd_hfs_target_flag THEN 'amdd_hfs_target'
        WHEN store_ou.amdd_chv_target_flag THEN 'amdd_chv_target'
        WHEN store_ou.generic_health_facility_flag THEN 'generic_health_facility'
        WHEN store_ou.generic_chv_flag THEN 'generic_chv'
        WHEN store_ou.malaria_unit_group_flag THEN 'malaria_unit_group'
        WHEN store_ou.org_unit_level <= 2 THEN 'admin_or_high_level_context'
        ELSE 'other_platform_org_unit'
    END AS store_context_candidate,
    store_ou.org_unit_group_codes AS store_org_unit_group_codes,
    CASE
        WHEN store_ou.org_unit_uid IS NULL THEN 'unresolved_store_uid'
        ELSE 'resolved_store_uid'
    END AS store_uid_status,
    CASE
        WHEN store_ou.org_unit_uid IS NULL THEN 'unresolved_store_uid'
        WHEN sta.store_org_unit_uid IS NOT NULL THEN 'has_store_template_assignment'
        ELSE 'synthetic_or_unmanaged_store_context'
    END AS store_assignment_status,
    CASE
        WHEN sta.store_org_unit_uid IS NULL THEN 'not_applicable'
        WHEN EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = sta.store_team_id
              AND tmt.managed_team_id = ps.target_team_id
        ) THEN 'store_team_manages_target_team'
        ELSE 'no_manager_link'
    END AS managed_team_link_status
FROM property_store ps
LEFT JOIN amdd_ref_org_unit_flags store_ou
    ON store_ou.org_unit_uid = ps.store_org_unit_uid
LEFT JOIN amdd_ref_store_org_team_candidate sta
    ON sta.store_org_unit_uid = ps.store_org_unit_uid;

CREATE INDEX amdd_ref_store_point_source_ou_idx
    ON amdd_ref_store_point_source (store_org_unit_uid);

CREATE INDEX amdd_ref_store_point_source_team_idx
    ON amdd_ref_store_point_source (store_team_id, target_team_id);

DROP TABLE IF EXISTS amdd_ref_store_point_candidate;
CREATE TEMP TABLE amdd_ref_store_point_candidate AS
SELECT
    activity_uid,
    activity_code,
    store_org_unit_uid,
    store_org_unit_code,
    store_org_unit_name,
    store_org_unit_level,
    store_context_candidate,
    bool_or(store_assignment_status = 'has_store_template_assignment')
        AS has_store_template_assignment,
    bool_or(store_assignment_status = 'synthetic_or_unmanaged_store_context')
        AS has_synthetic_or_unmanaged_evidence,
    count(*) AS source_rows,
    count(DISTINCT source_assignment_uid) AS source_assignments,
    count(DISTINCT store_team_uid) FILTER (WHERE store_team_uid IS NOT NULL)
        AS store_teams,
    count(DISTINCT target_team_uid) FILTER (WHERE target_team_uid IS NOT NULL)
        AS target_teams_linked_by_property,
    string_agg(DISTINCT store_point_source_kind, ', '
        ORDER BY store_point_source_kind) AS source_kinds,
    string_agg(DISTINCT store_assignment_status, ', '
        ORDER BY store_assignment_status) AS store_assignment_statuses,
    string_agg(DISTINCT managed_team_link_status, ', '
        ORDER BY managed_team_link_status) AS managed_team_link_statuses
FROM amdd_ref_store_point_source
GROUP BY
    activity_uid,
    activity_code,
    store_org_unit_uid,
    store_org_unit_code,
    store_org_unit_name,
    store_org_unit_level,
    store_context_candidate;

CREATE INDEX amdd_ref_store_point_candidate_ou_idx
    ON amdd_ref_store_point_candidate (store_org_unit_uid);

DROP TABLE IF EXISTS amdd_ref_selectable_distribution_team_candidate;
CREATE TEMP TABLE amdd_ref_selectable_distribution_team_candidate AS
WITH managed AS (
    SELECT
        sta.activity_uid,
        sta.activity_code,
        sta.store_team_id AS manager_team_id,
        sta.store_team_uid AS manager_team_uid,
        sta.store_team_code AS manager_team_code,
        sta.store_team_name AS manager_team_name,
        sta.store_org_unit_uid,
        sta.store_org_unit_code,
        sta.store_org_unit_name,
        mt.id AS managed_team_id,
        mt.uid AS managed_team_uid,
        mt.code AS managed_team_code,
        mt.name AS managed_team_name
    FROM amdd_ref_store_org_team_candidate sta
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = sta.store_team_id
    JOIN public.team mt
        ON mt.id = tmt.managed_team_id
    JOIN public.activity act
        ON act.id = mt.activity_id
       AND act.uid = 'JD0PHjVL1r5'
),
managed_target AS (
    SELECT
        team_id,
        count(*) FILTER (
            WHERE target_holder_source_status = 'accepted_candidate'
        ) AS accepted_target_holder_source_rows,
        count(DISTINCT target_holder_org_unit_uid) FILTER (
            WHERE target_holder_source_status = 'accepted_candidate'
        ) AS accepted_target_holder_org_units,
        count(*) FILTER (
            WHERE target_holder_source_status = 'classification_issue'
        ) AS issue_target_holder_source_rows
    FROM amdd_ref_campaign_target_holder_source
    GROUP BY team_id
)
SELECT
    m.*,
    COALESCE(mt.accepted_target_holder_source_rows, 0)
        AS accepted_target_holder_source_rows,
    COALESCE(mt.accepted_target_holder_org_units, 0)
        AS accepted_target_holder_org_units,
    COALESCE(mt.issue_target_holder_source_rows, 0)
        AS issue_target_holder_source_rows,
    CASE
        WHEN COALESCE(mt.accepted_target_holder_source_rows, 0) > 0
            THEN 'selectable_target_holder_distribution_team'
        WHEN EXISTS (
            SELECT 1
            FROM amdd_ref_assignment_template at
            WHERE at.form_eligible_flag
              AND at.team_id = m.managed_team_id
        ) THEN 'selectable_amdd_team_without_target_holder_status'
        ELSE 'selectable_team_without_eligible_amdd_assignment'
    END AS selectable_team_status
FROM managed m
LEFT JOIN managed_target mt
    ON mt.team_id = m.managed_team_id;

CREATE INDEX amdd_ref_selectable_distribution_team_manager_idx
    ON amdd_ref_selectable_distribution_team_candidate (manager_team_id);

CREATE INDEX amdd_ref_selectable_distribution_team_managed_idx
    ON amdd_ref_selectable_distribution_team_candidate (managed_team_id);

DROP TABLE IF EXISTS amdd_ref_observed_submission;
CREATE TEMP TABLE amdd_ref_observed_submission AS
SELECT
    ts.activity_uid,
    ts.activity_code,
    ts.template_uid,
    ts.template_code,
    ts.reference_lane,
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid AS submitting_team_uid,
    ds.team_code AS submitting_team_code,
    ds.org_unit_uid AS observed_org_unit_uid,
    ds.org_unit_code AS observed_org_unit_code,
    ds.org_unit_name AS observed_org_unit_name,
    ds.created_date,
    ds.last_modified_date
FROM public.data_submission ds
JOIN amdd_ref_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL;

CREATE INDEX amdd_ref_observed_submission_uid_idx
    ON amdd_ref_observed_submission (submission_uid);

\echo '0) AMDD reference candidate source selectors'
SELECT
    template_code,
    template_uid,
    reference_lane,
    template_role_candidate
FROM amdd_ref_template_scope
ORDER BY reference_lane, template_code;

\echo '1) Campaign target-holder source rows by status'
SELECT
    template_code,
    target_holder_source_kind,
    target_context_candidate,
    target_holder_source_status,
    count(*) AS source_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_holder_org_unit_uid) AS target_holder_org_units,
    count(*) FILTER (WHERE candidate_store_org_unit_uid IS NOT NULL)
        AS rows_with_candidate_store_uid
FROM amdd_ref_campaign_target_holder_source
GROUP BY
    template_code,
    target_holder_source_kind,
    target_context_candidate,
    target_holder_source_status
ORDER BY
    template_code,
    target_holder_source_status,
    target_context_candidate;

\echo '2) Campaign target-holder issue source rows'
SELECT
    template_code,
    assignment_uid,
    team_code,
    team_name,
    target_holder_org_unit_uid,
    target_holder_org_unit_code,
    target_holder_org_unit_name,
    target_holder_org_unit_level,
    target_context_candidate,
    stocktake_holder_status,
    candidate_store_org_unit_uid
FROM amdd_ref_campaign_target_holder_source
WHERE target_holder_source_status = 'classification_issue'
ORDER BY template_code, team_code, target_holder_org_unit_uid
LIMIT 100;

\echo '3) Campaign target-holder candidate grain'
SELECT
    target_context_candidate,
    has_accepted_source,
    count(*) AS candidate_org_units,
    sum(source_rows) AS source_rows,
    sum(assignments) AS assignments,
    sum(teams) AS teams,
    sum(issue_source_rows) AS issue_source_rows
FROM amdd_ref_campaign_target_holder_candidate
GROUP BY target_context_candidate, has_accepted_source
ORDER BY has_accepted_source DESC, target_context_candidate;

\echo '4) Store-point source rows by status'
SELECT
    store_point_source_kind,
    store_context_candidate,
    store_uid_status,
    store_assignment_status,
    managed_team_link_status,
    count(*) AS source_rows,
    count(DISTINCT source_assignment_uid) AS source_assignments,
    count(DISTINCT store_org_unit_uid) AS store_org_units,
    count(DISTINCT store_team_uid) FILTER (WHERE store_team_uid IS NOT NULL)
        AS store_teams,
    count(DISTINCT target_team_uid) FILTER (WHERE target_team_uid IS NOT NULL)
        AS target_teams
FROM amdd_ref_store_point_source
GROUP BY
    store_point_source_kind,
    store_context_candidate,
    store_uid_status,
    store_assignment_status,
    managed_team_link_status
ORDER BY
    store_point_source_kind,
    store_assignment_status,
    managed_team_link_status,
    store_context_candidate;

\echo '5) Store-point candidates by grain'
SELECT
    store_context_candidate,
    has_store_template_assignment,
    has_synthetic_or_unmanaged_evidence,
    count(*) AS store_org_units,
    sum(source_rows) AS source_rows,
    sum(store_teams) AS store_teams,
    sum(target_teams_linked_by_property) AS target_teams_linked_by_property,
    string_agg(DISTINCT store_assignment_statuses, ' | '
        ORDER BY store_assignment_statuses) AS store_assignment_statuses
FROM amdd_ref_store_point_candidate
GROUP BY
    store_context_candidate,
    has_store_template_assignment,
    has_synthetic_or_unmanaged_evidence
ORDER BY
    has_store_template_assignment DESC,
    has_synthetic_or_unmanaged_evidence DESC,
    store_context_candidate;

\echo '6) Selectable store-team to distribution-team candidates'
SELECT
    selectable_team_status,
    count(*) AS selectable_rows,
    count(DISTINCT manager_team_uid) AS manager_store_teams,
    count(DISTINCT store_org_unit_uid) AS store_org_units,
    count(DISTINCT managed_team_uid) AS managed_teams,
    sum(accepted_target_holder_source_rows)
        AS accepted_target_holder_source_rows,
    sum(issue_target_holder_source_rows)
        AS issue_target_holder_source_rows
FROM amdd_ref_selectable_distribution_team_candidate
GROUP BY selectable_team_status
ORDER BY selectable_team_status;

\echo '7) wh_stocktake_901 holder status candidates'
SELECT
    stocktake_holder_status,
    target_context_candidate,
    count(*) AS eligible_assignment_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT assignment_target_org_unit_uid) AS target_org_units
FROM amdd_ref_stocktake_holder_status_candidate
GROUP BY stocktake_holder_status, target_context_candidate
ORDER BY stocktake_holder_status, target_context_candidate;

\echo '8) Observed rows landing on reference statuses'
WITH observed_status AS (
    SELECT
        s.template_code,
        s.submission_uid,
        s.assignment_uid,
        CASE
            WHEN s.template_code IN ('hf_receipt_902', 'hf_return_904')
                THEN th.target_holder_source_status
            WHEN s.template_code = 'wh_stocktake_901'
                THEN st.stocktake_holder_status
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
             AND sta.assignment_uid IS NOT NULL
                THEN 'store_point_template_assignment'
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
                THEN 'store_point_assignment_issue'
            ELSE 'parked_or_not_in_first_reference_pass'
        END AS reference_status
    FROM amdd_ref_observed_submission s
    LEFT JOIN amdd_ref_campaign_target_holder_source th
        ON th.assignment_uid = s.assignment_uid
       AND th.template_uid = s.template_uid
    LEFT JOIN amdd_ref_stocktake_holder_status_candidate st
        ON st.assignment_uid = s.assignment_uid
       AND st.template_uid = s.template_uid
    LEFT JOIN amdd_ref_store_template_assignment sta
        ON sta.assignment_uid = s.assignment_uid
       AND sta.template_uid = s.template_uid
)
SELECT
    template_code,
    COALESCE(reference_status, 'missing_reference_status') AS reference_status,
    count(*) AS observed_submissions,
    count(DISTINCT assignment_uid) AS assignments
FROM observed_status
GROUP BY template_code, COALESCE(reference_status, 'missing_reference_status')
ORDER BY template_code, reference_status;

\echo '9) Observed Team fields against selectable-team candidates'
WITH team_field_values AS (
    SELECT
        s.template_code,
        s.submission_uid,
        s.assignment_uid,
        submit_team.id AS submitting_team_id,
        submit_team.uid AS submitting_team_uid,
        selected_team.id AS selected_team_id,
        selected_team.uid AS selected_team_uid
    FROM amdd_ref_observed_submission s
    JOIN public.tall_canonical tc
        ON tc.submission_uid = s.submission_uid
       AND tc.template_uid = s.template_uid
       AND tc.value_ref_type = 'Team'
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.semantic_type = 'Team'
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
       AND e.deleted_at IS NULL
    LEFT JOIN public.team submit_team
        ON submit_team.uid = s.submitting_team_uid
    LEFT JOIN public.team selected_team
        ON selected_team.uid = tc.value_ref_uid
    WHERE s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
)
SELECT
    tfv.template_code,
    count(*) AS team_value_rows,
    count(DISTINCT tfv.submission_uid) AS submissions,
    count(DISTINCT tfv.submitting_team_uid) AS submitting_store_teams,
    count(DISTINCT tfv.selected_team_uid) AS selected_teams,
    count(*) FILTER (WHERE tfv.selected_team_id IS NULL)
        AS unresolved_selected_team_rows,
    count(*) FILTER (WHERE sdt.managed_team_id IS NOT NULL)
        AS rows_matching_selectable_candidate,
    count(*) FILTER (WHERE sdt.managed_team_id IS NULL)
        AS rows_missing_selectable_candidate
FROM team_field_values tfv
LEFT JOIN amdd_ref_selectable_distribution_team_candidate sdt
    ON sdt.manager_team_id = tfv.submitting_team_id
   AND sdt.managed_team_id = tfv.selected_team_id
GROUP BY tfv.template_code
ORDER BY tfv.template_code;

\echo '10) Grain and stop-condition checks'
WITH checks AS (
    SELECT
        'target_holder_source_duplicate_assignment_template' AS check_name,
        count(*) AS issue_count
    FROM (
        SELECT assignment_uid, template_uid
        FROM amdd_ref_campaign_target_holder_source
        GROUP BY assignment_uid, template_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT
        'stocktake_duplicate_assignment_status' AS check_name,
        count(*) AS issue_count
    FROM (
        SELECT assignment_uid
        FROM amdd_ref_stocktake_holder_status_candidate
        GROUP BY assignment_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT
        'observed_target_holder_rows_on_issue_status' AS check_name,
        count(*) AS issue_count
    FROM amdd_ref_observed_submission s
    JOIN amdd_ref_campaign_target_holder_source th
        ON th.assignment_uid = s.assignment_uid
       AND th.template_uid = s.template_uid
    WHERE s.template_code IN ('hf_receipt_902', 'hf_return_904')
      AND th.target_holder_source_status <> 'accepted_candidate'
    UNION ALL
    SELECT
        'observed_stocktake_rows_on_classification_issue' AS check_name,
        count(*) AS issue_count
    FROM amdd_ref_observed_submission s
    JOIN amdd_ref_stocktake_holder_status_candidate st
        ON st.assignment_uid = s.assignment_uid
       AND st.template_uid = s.template_uid
    WHERE s.template_code = 'wh_stocktake_901'
      AND st.stocktake_holder_status IN (
          'classification_issue',
          'store_point_snapshot_issue'
      )
    UNION ALL
    SELECT
        'observed_wh_team_rows_without_store_assignment' AS check_name,
        count(*) AS issue_count
    FROM amdd_ref_observed_submission s
    LEFT JOIN amdd_ref_store_template_assignment sta
        ON sta.assignment_uid = s.assignment_uid
       AND sta.template_uid = s.template_uid
    WHERE s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
      AND sta.assignment_uid IS NULL
    UNION ALL
    SELECT
        'observed_team_field_rows_missing_selectable_candidate' AS check_name,
        count(*) AS issue_count
    FROM (
        SELECT
            submit_team.id AS submitting_team_id,
            selected_team.id AS selected_team_id
        FROM amdd_ref_observed_submission s
        JOIN public.tall_canonical tc
            ON tc.submission_uid = s.submission_uid
           AND tc.template_uid = s.template_uid
           AND tc.value_ref_type = 'Team'
        JOIN public.canonical_element ce
            ON ce.id = tc.canonical_element_id
           AND ce.semantic_type = 'Team'
        JOIN public.events e
            ON e.event_id = tc.instance_key
           AND e.submission_uid = tc.submission_uid
           AND e.deleted_at IS NULL
        LEFT JOIN public.team submit_team
            ON submit_team.uid = s.submitting_team_uid
        LEFT JOIN public.team selected_team
            ON selected_team.uid = tc.value_ref_uid
        WHERE s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
    ) tfv
    LEFT JOIN amdd_ref_selectable_distribution_team_candidate sdt
        ON sdt.manager_team_id = tfv.submitting_team_id
       AND sdt.managed_team_id = tfv.selected_team_id
    WHERE sdt.managed_team_id IS NULL
)
SELECT
    check_name,
    issue_count,
    CASE WHEN issue_count = 0 THEN 'pass' ELSE 'review' END AS check_status
FROM checks
ORDER BY check_name;

\echo '11) Observed reference issue detail rows'
WITH observed_status AS (
    SELECT
        s.template_code,
        s.submission_uid,
        s.assignment_uid,
        s.submitting_team_uid,
        s.submitting_team_code,
        s.observed_org_unit_uid,
        s.observed_org_unit_code,
        s.observed_org_unit_name,
        CASE
            WHEN s.template_code IN ('hf_receipt_902', 'hf_return_904')
                THEN th.target_holder_source_status
            WHEN s.template_code = 'wh_stocktake_901'
                THEN st.stocktake_holder_status
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
             AND sta.assignment_uid IS NOT NULL
                THEN 'store_point_template_assignment'
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
                THEN 'store_point_assignment_issue'
            ELSE 'parked_or_not_in_first_reference_pass'
        END AS reference_status
    FROM amdd_ref_observed_submission s
    LEFT JOIN amdd_ref_campaign_target_holder_source th
        ON th.assignment_uid = s.assignment_uid
       AND th.template_uid = s.template_uid
    LEFT JOIN amdd_ref_stocktake_holder_status_candidate st
        ON st.assignment_uid = s.assignment_uid
       AND st.template_uid = s.template_uid
    LEFT JOIN amdd_ref_store_template_assignment sta
        ON sta.assignment_uid = s.assignment_uid
       AND sta.template_uid = s.template_uid
)
SELECT
    os.template_code,
    COALESCE(os.reference_status, 'missing_reference_status')
        AS reference_status,
    os.submission_uid,
    os.assignment_uid,
    os.submitting_team_code,
    os.observed_org_unit_uid,
    os.observed_org_unit_code,
    os.observed_org_unit_name,
    at.assignment_target_org_unit_uid,
    at.assignment_target_org_unit_code,
    at.assignment_target_org_unit_name,
    at.assignment_target_org_unit_level,
    at.target_context_candidate,
    at.assignment_status,
    at.assignment_deleted,
    at.assignment_deleted_at,
    at.team_disabled,
    at.team_can_add_submission,
    at.active_assignment_team_flag,
    at.form_eligible_flag,
    th.target_holder_source_status,
    st.stocktake_holder_status
FROM observed_status os
LEFT JOIN amdd_ref_assignment_template at
    ON at.assignment_uid = os.assignment_uid
   AND at.template_code = os.template_code
LEFT JOIN amdd_ref_campaign_target_holder_source th
    ON th.assignment_uid = os.assignment_uid
   AND th.template_code = os.template_code
LEFT JOIN amdd_ref_stocktake_holder_status_candidate st
    ON st.assignment_uid = os.assignment_uid
   AND st.template_code = os.template_code
WHERE (
        os.template_code IN ('hf_receipt_902', 'hf_return_904')
    AND COALESCE(os.reference_status, 'missing_reference_status')
        <> 'accepted_candidate'
)
   OR (
        os.template_code = 'wh_stocktake_901'
    AND COALESCE(os.reference_status, 'missing_reference_status') IN (
            'classification_issue',
            'store_point_snapshot_issue',
            'missing_reference_status'
        )
)
   OR (
        os.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
    AND COALESCE(os.reference_status, 'missing_reference_status')
        <> 'store_point_template_assignment'
)
ORDER BY os.template_code, os.assignment_uid, os.submission_uid;
