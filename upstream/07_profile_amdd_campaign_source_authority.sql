-- Profile AMDD campaign source-authority questions.
--
-- This is read-only except for temporary tables. It profiles DataRun
-- operational/access evidence for AMDD before any AMDD reference-layer,
-- observed-stock, product, inventory, closeout, or routine-reconciliation work.
--
-- Purpose:
-- - start AMDD from source-authority questions, not downstream stock rows;
-- - profile activity/template/form eligibility through assignment.forms and
--   team.form_permissions;
-- - keep assignment target org units, Team-field selection, managed-team
--   reachability, org-unit groups, and workaround properties separate;
-- - treat current AMDD supply projections as evidence only.

\pset null 'NULL'

DROP TABLE IF EXISTS amdd_profile_template_scope;
CREATE TEMP TABLE amdd_profile_template_scope AS
WITH amdd_activity AS (
    SELECT id AS activity_id, uid AS activity_uid, code AS activity_code,
           name AS activity_name
    FROM public.activity
    WHERE uid = 'JD0PHjVL1r5'
),
assigned_forms AS (
    SELECT DISTINCT
        form_uid
    FROM amdd_activity act
    JOIN public.assignment ass
        ON ass.activity_id = act.activity_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(form_uid)
),
observed_forms AS (
    SELECT DISTINCT template_uid AS form_uid
    FROM public.data_submission
    WHERE activity_uid = 'JD0PHjVL1r5'
      AND COALESCE(deleted, false) = false
      AND deleted_at IS NULL
),
all_forms AS (
    SELECT form_uid FROM assigned_forms
    UNION
    SELECT form_uid FROM observed_forms
)
SELECT
    act.activity_id,
    act.activity_uid,
    act.activity_code,
    act.activity_name,
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number,
    COALESCE(dt.deleted, false) AS template_deleted,
    CASE dt.uid
        WHEN 'z0xxGWenaov' THEN 'campaign_target_receipt'
        WHEN 'QBVcGxiko2q' THEN 'campaign_stocktake_snapshot'
        WHEN 'm47cGQCkrKC' THEN 'damaged_expired_removal'
        WHEN 'KyX2QVNHAy5' THEN 'store_team_issue_or_receipt'
        WHEN 'PBPpagrcHRm' THEN 'store_team_return'
        WHEN 'TL8aYAW2SkP' THEN 'campaign_invoice_or_issue'
        WHEN 'c8cIacTgINs' THEN 'campaign_inbound_receipt'
        WHEN 'liQui5RJ2Lh' THEN 'campaign_stock_transfer'
        ELSE 'amdd_other_template'
    END AS template_role_candidate
FROM all_forms f
JOIN amdd_activity act
    ON true
LEFT JOIN public.data_template dt
    ON dt.uid = f.form_uid;

CREATE INDEX amdd_profile_template_scope_uid_idx
    ON amdd_profile_template_scope (template_uid);

DROP TABLE IF EXISTS amdd_profile_field_summary;
CREATE TEMP TABLE amdd_profile_field_summary AS
SELECT
    ts.template_uid,
    count(*) AS field_count,
    count(*) FILTER (WHERE ce.semantic_type = 'Team') AS team_field_count,
    count(*) FILTER (WHERE ce.semantic_type = 'OrgUnit') AS org_unit_field_count,
    count(*) FILTER (WHERE ce.semantic_type = 'Repeat') AS repeat_field_count,
    count(*) FILTER (WHERE ce.safe_name IN ('wh_category', 'wh_category_hf'))
        AS category_field_count,
    count(*) FILTER (WHERE ce.safe_name = 'wh_quantity')
        AS quantity_field_count,
    count(*) FILTER (WHERE ce.safe_name = 'wh_uom')
        AS uom_field_count,
    count(*) FILTER (WHERE ce.safe_name = 'wh_entry_type')
        AS entry_type_field_count
FROM amdd_profile_template_scope ts
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
GROUP BY ts.template_uid;

CREATE INDEX amdd_profile_field_summary_uid_idx
    ON amdd_profile_field_summary (template_uid);

DROP TABLE IF EXISTS amdd_profile_org_unit_flags;
CREATE TEMP TABLE amdd_profile_org_unit_flags AS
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

CREATE INDEX amdd_profile_org_unit_flags_id_idx
    ON amdd_profile_org_unit_flags (org_unit_id);

CREATE INDEX amdd_profile_org_unit_flags_uid_idx
    ON amdd_profile_org_unit_flags (org_unit_uid);

DROP TABLE IF EXISTS amdd_profile_assignment_template;
CREATE TEMP TABLE amdd_profile_assignment_template AS
WITH assignment_form AS (
    SELECT
        ts.activity_id,
        ts.activity_uid,
        ts.activity_code,
        ts.activity_name,
        ts.template_uid,
        ts.template_code,
        ts.template_role_candidate,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at,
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
    FROM amdd_profile_template_scope ts
    JOIN public.assignment ass
        ON ass.activity_id = ts.activity_id
    JOIN public.team team
        ON team.id = ass.team_id
    LEFT JOIN amdd_profile_org_unit_flags ou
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
    CASE
        WHEN team_code ~ '^[0-9]+$' THEN team_code::int
        ELSE NULL::int
    END AS team_code_number,
    CASE
        WHEN team_code ~ '^[0-9]+$' AND team_code::int < 800
            THEN 'code_lt_800'
        WHEN team_code ~ '^[0-9]+$' AND team_code::int >= 800
            THEN 'code_gte_800'
        WHEN team_code IS NULL THEN 'missing_code'
        ELSE 'non_numeric_code'
    END AS team_code_bucket,
    NOT assignment_deleted
      AND deleted_at IS NULL
      AND NOT team_disabled AS active_assignment_team_flag,
    NOT assignment_deleted
      AND deleted_at IS NULL
      AND NOT team_disabled
      AND team_can_add_submission AS form_eligible_flag,
    CASE
        WHEN assignment_target_org_unit_uid IS NULL
            THEN 'unresolved_target_org_unit'
        WHEN amdd_hfs_target_flag AND amdd_chv_target_flag
            THEN 'amdd_hfs_and_chv_target'
        WHEN amdd_hfs_target_flag
            THEN 'amdd_hfs_target'
        WHEN amdd_chv_target_flag
            THEN 'amdd_chv_target'
        WHEN generic_health_facility_flag
            THEN 'generic_health_facility'
        WHEN generic_chv_flag
            THEN 'generic_chv'
        WHEN malaria_unit_group_flag
            THEN 'malaria_unit_group'
        WHEN assignment_target_org_unit_level <= 2
            THEN 'admin_or_high_level_context'
        ELSE 'other_platform_org_unit'
    END AS target_context_candidate
FROM with_permission wp;

CREATE INDEX amdd_profile_assignment_template_template_idx
    ON amdd_profile_assignment_template (template_uid);

CREATE INDEX amdd_profile_assignment_template_team_idx
    ON amdd_profile_assignment_template (team_id);

DROP TABLE IF EXISTS amdd_profile_observed_submission;
CREATE TEMP TABLE amdd_profile_observed_submission AS
SELECT
    ts.activity_uid,
    ts.activity_code,
    ts.template_uid,
    ts.template_code,
    ts.template_role_candidate,
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid AS submitting_team_uid,
    ds.team_code AS submitting_team_code,
    ds.org_unit_uid AS observed_org_unit_uid,
    ds.org_unit_code AS observed_org_unit_code,
    ds.org_unit_name AS observed_org_unit_name,
    ds.created_date,
    ds.last_modified_date,
    ou.org_unit_level AS observed_org_unit_level,
    ou.amdd_hfs_target_flag AS observed_amdd_hfs_target_flag,
    ou.amdd_chv_target_flag AS observed_amdd_chv_target_flag,
    ou.generic_health_facility_flag AS observed_generic_health_facility_flag,
    ou.generic_chv_flag AS observed_generic_chv_flag,
    ou.malaria_unit_group_flag AS observed_malaria_unit_group_flag
FROM public.data_submission ds
JOIN amdd_profile_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
LEFT JOIN amdd_profile_org_unit_flags ou
    ON ou.org_unit_uid = ds.org_unit_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL;

CREATE INDEX amdd_profile_observed_submission_uid_idx
    ON amdd_profile_observed_submission (submission_uid);

\echo '0) AMDD activity and template dictionary'
SELECT
    ts.activity_code,
    ts.activity_uid,
    ts.template_code,
    ts.template_uid,
    ts.template_role_candidate,
    ts.version_number,
    ts.template_deleted,
    COALESCE(fs.field_count, 0) AS field_count,
    COALESCE(fs.team_field_count, 0) AS team_field_count,
    COALESCE(fs.org_unit_field_count, 0) AS org_unit_field_count,
    COALESCE(fs.repeat_field_count, 0) AS repeat_field_count,
    COALESCE(fs.category_field_count, 0) AS category_field_count,
    COALESCE(fs.quantity_field_count, 0) AS quantity_field_count,
    COALESCE(fs.uom_field_count, 0) AS uom_field_count,
    COALESCE(fs.entry_type_field_count, 0) AS entry_type_field_count
FROM amdd_profile_template_scope ts
LEFT JOIN amdd_profile_field_summary fs
    ON fs.template_uid = ts.template_uid
ORDER BY ts.template_code;

\echo '1) Planned form eligibility by template'
SELECT
    template_code,
    template_uid,
    template_role_candidate,
    count(*) AS assignment_form_rows,
    count(*) FILTER (WHERE active_assignment_team_flag)
        AS active_assignment_form_rows,
    count(*) FILTER (WHERE form_eligible_flag)
        AS form_eligible_assignment_rows,
    count(DISTINCT team_uid) FILTER (WHERE form_eligible_flag)
        AS form_eligible_teams,
    count(DISTINCT assignment_target_org_unit_uid) FILTER (WHERE form_eligible_flag)
        AS form_eligible_target_org_units,
    string_agg(DISTINCT assignment_target_org_unit_level::text, ', '
        ORDER BY assignment_target_org_unit_level::text)
        FILTER (WHERE form_eligible_flag) AS target_org_unit_levels,
    count(*) FILTER (WHERE form_eligible_flag AND assignment_target_org_unit_uid IS NULL)
        AS eligible_rows_without_target_uid,
    count(*) FILTER (WHERE form_eligible_flag AND assignment_wh_org_unit_uid IS NOT NULL)
        AS eligible_rows_with_assignment_wh_org_unit_uid,
    count(*) FILTER (WHERE form_eligible_flag AND team_wh_org_unit_uid IS NOT NULL)
        AS eligible_rows_with_team_wh_org_unit_uid
FROM amdd_profile_assignment_template
GROUP BY template_code, template_uid, template_role_candidate
ORDER BY template_code;

\echo '2) Planned eligible assignment target context by template'
SELECT
    template_code,
    template_role_candidate,
    target_context_candidate,
    assignment_target_org_unit_level,
    count(*) AS eligible_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT assignment_target_org_unit_uid) AS target_org_units
FROM amdd_profile_assignment_template
WHERE form_eligible_flag
GROUP BY
    template_code,
    template_role_candidate,
    target_context_candidate,
    assignment_target_org_unit_level
ORDER BY template_code, eligible_rows DESC, target_context_candidate;

\echo '3) Team code bucket by eligible template'
SELECT
    template_code,
    template_role_candidate,
    team_code_bucket,
    count(*) AS eligible_assignment_rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT assignment_target_org_unit_uid) AS target_org_units,
    min(team_code_number) AS min_numeric_team_code,
    max(team_code_number) AS max_numeric_team_code
FROM amdd_profile_assignment_template
WHERE form_eligible_flag
GROUP BY template_code, template_role_candidate, team_code_bucket
ORDER BY template_code, team_code_bucket;

\echo '4) AMDD managed-team graph touching eligible teams'
WITH eligible_team AS (
    SELECT DISTINCT
        team_id,
        team_uid,
        team_code,
        team_code_number,
        team_code_bucket
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
),
managed AS (
    SELECT
        manager.team_uid AS manager_team_uid,
        manager.team_code AS manager_team_code,
        manager.team_code_number AS manager_team_code_number,
        manager.team_code_bucket AS manager_team_code_bucket,
        managed_team.uid AS managed_team_uid,
        managed_team.code AS managed_team_code,
        CASE
            WHEN managed_team.code ~ '^[0-9]+$' THEN managed_team.code::int
            ELSE NULL::int
        END AS managed_team_code_number,
        CASE
            WHEN managed_team.code ~ '^[0-9]+$' AND managed_team.code::int < 800
                THEN 'code_lt_800'
            WHEN managed_team.code ~ '^[0-9]+$' AND managed_team.code::int >= 800
                THEN 'code_gte_800'
            WHEN managed_team.code IS NULL THEN 'missing_code'
            ELSE 'non_numeric_code'
        END AS managed_team_code_bucket
    FROM eligible_team manager
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = manager.team_id
    JOIN public.team managed_team
        ON managed_team.id = tmt.managed_team_id
    JOIN public.activity act
        ON act.id = managed_team.activity_id
       AND act.uid = 'JD0PHjVL1r5'
)
SELECT
    manager_team_code_bucket,
    managed_team_code_bucket,
    count(*) AS managed_team_rows,
    count(DISTINCT manager_team_uid) AS manager_teams,
    count(DISTINCT managed_team_uid) AS managed_teams,
    min(manager_team_code_number) AS min_manager_code,
    max(manager_team_code_number) AS max_manager_code,
    min(managed_team_code_number) AS min_managed_code,
    max(managed_team_code_number) AS max_managed_code
FROM managed
GROUP BY manager_team_code_bucket, managed_team_code_bucket
ORDER BY managed_team_rows DESC, manager_team_code_bucket, managed_team_code_bucket;

\echo '5) Eligible templates for manager and managed teams'
WITH eligible_template AS (
    SELECT DISTINCT
        template_code,
        team_id,
        team_uid,
        team_code
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
),
managed AS (
    SELECT
        manager.team_uid AS manager_team_uid,
        manager.team_code AS manager_team_code,
        mt.uid AS managed_team_uid,
        mt.code AS managed_team_code
    FROM eligible_template manager
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = manager.team_id
    JOIN public.team mt
        ON mt.id = tmt.managed_team_id
    JOIN public.activity act
        ON act.id = mt.activity_id
       AND act.uid = 'JD0PHjVL1r5'
)
SELECT
    manager.template_code AS manager_template_code,
    managed_et.template_code AS managed_team_eligible_template_code,
    count(*) AS rows,
    count(DISTINCT manager.team_uid) AS manager_teams,
    count(DISTINCT m.managed_team_uid) AS managed_teams
FROM eligible_template manager
JOIN managed m
    ON m.manager_team_uid = manager.team_uid
LEFT JOIN eligible_template managed_et
    ON managed_et.team_uid = m.managed_team_uid
GROUP BY manager.template_code, managed_et.template_code
ORDER BY manager.template_code, rows DESC, managed_et.template_code;

\echo '6) Observed active submissions by template'
SELECT
    s.template_code,
    s.template_role_candidate,
    count(*) AS active_submissions,
    count(DISTINCT s.assignment_uid) AS assignments,
    count(DISTINCT s.submitting_team_uid) AS submitting_teams,
    count(DISTINCT s.observed_org_unit_uid) AS observed_org_units,
    min(s.created_date::date) AS min_created_date,
    max(s.created_date::date) AS max_created_date,
    count(*) FILTER (
        WHERE s.assignment_uid IS NOT NULL
          AND at.assignment_uid IS NOT NULL
          AND at.assignment_target_org_unit_uid = s.observed_org_unit_uid
    ) AS submissions_assignment_target_matches_observed_org_unit
FROM amdd_profile_observed_submission s
LEFT JOIN amdd_profile_assignment_template at
    ON at.assignment_uid = s.assignment_uid
   AND at.template_uid = s.template_uid
GROUP BY s.template_code, s.template_role_candidate
ORDER BY s.template_code;

\echo '7) Observed submission org-unit context by template'
SELECT
    template_code,
    template_role_candidate,
    CASE
        WHEN observed_org_unit_uid IS NULL THEN 'unresolved_observed_org_unit'
        WHEN observed_amdd_hfs_target_flag AND observed_amdd_chv_target_flag
            THEN 'amdd_hfs_and_chv_target'
        WHEN observed_amdd_hfs_target_flag THEN 'amdd_hfs_target'
        WHEN observed_amdd_chv_target_flag THEN 'amdd_chv_target'
        WHEN observed_generic_health_facility_flag THEN 'generic_health_facility'
        WHEN observed_generic_chv_flag THEN 'generic_chv'
        WHEN observed_malaria_unit_group_flag THEN 'malaria_unit_group'
        WHEN observed_org_unit_level <= 2 THEN 'admin_or_high_level_context'
        ELSE 'other_platform_org_unit'
    END AS observed_context_candidate,
    observed_org_unit_level,
    count(*) AS submissions,
    count(DISTINCT observed_org_unit_uid) AS observed_org_units
FROM amdd_profile_observed_submission
GROUP BY
    template_code,
    template_role_candidate,
    observed_context_candidate,
    observed_org_unit_level
ORDER BY template_code, submissions DESC, observed_context_candidate;

\echo '8) Workaround property alignment by eligible template'
SELECT
    template_code,
    template_role_candidate,
    count(*) FILTER (WHERE form_eligible_flag) AS eligible_rows,
    count(*) FILTER (
        WHERE form_eligible_flag
          AND assignment_wh_org_unit_uid IS NOT NULL
    ) AS assignment_wh_present,
    count(*) FILTER (
        WHERE form_eligible_flag
          AND assignment_wh_org_unit_uid = assignment_target_org_unit_uid
    ) AS assignment_wh_matches_target_uid,
    count(*) FILTER (
        WHERE form_eligible_flag
          AND assignment_wh_org_unit_uid IS NOT NULL
          AND assignment_wh_org_unit_uid IS DISTINCT FROM assignment_target_org_unit_uid
    ) AS assignment_wh_differs_from_target_uid,
    count(*) FILTER (
        WHERE form_eligible_flag
          AND team_wh_org_unit_uid IS NOT NULL
    ) AS team_wh_present,
    count(*) FILTER (
        WHERE form_eligible_flag
          AND team_wh_org_unit_uid = assignment_target_org_unit_uid
    ) AS team_wh_matches_target_uid,
    count(*) FILTER (
        WHERE form_eligible_flag
          AND team_wh_org_unit_uid IS NOT NULL
          AND team_wh_org_unit_uid IS DISTINCT FROM assignment_target_org_unit_uid
    ) AS team_wh_differs_from_target_uid
FROM amdd_profile_assignment_template
GROUP BY template_code, template_role_candidate
ORDER BY template_code;

\echo '9) Observed Team-field selections and managed-team checks'
WITH team_field_values AS (
    SELECT
        s.template_code,
        s.template_role_candidate,
        s.submission_uid,
        s.assignment_uid,
        s.submitting_team_uid,
        submit_team.id AS submitting_team_id,
        submit_team.code AS submitting_team_code,
        ce.id AS canonical_element_id,
        ce.safe_name,
        ce.canonical_path,
        tc.value_ref_uid AS selected_team_uid,
        selected_team.id AS selected_team_id,
        selected_team.code AS selected_team_code
    FROM amdd_profile_observed_submission s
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
)
SELECT
    tfv.template_code,
    tfv.template_role_candidate,
    tfv.safe_name,
    tfv.canonical_path,
    count(*) AS team_value_rows,
    count(DISTINCT tfv.submission_uid) AS submissions,
    count(DISTINCT tfv.submitting_team_uid) AS submitting_teams,
    count(DISTINCT tfv.selected_team_uid) AS selected_teams,
    count(*) FILTER (WHERE tfv.selected_team_id IS NULL)
        AS unresolved_selected_team_rows,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = tfv.submitting_team_id
              AND tmt.managed_team_id = tfv.selected_team_id
        )
    ) AS rows_with_managed_team_link,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM public.assignment ass
            WHERE ass.team_id = tfv.selected_team_id
              AND ass.activity_id = (
                  SELECT activity_id FROM amdd_profile_template_scope LIMIT 1
              )
              AND COALESCE(ass.deleted, false) = false
              AND ass.deleted_at IS NULL
        )
    ) AS rows_selected_team_has_active_amdd_assignment
FROM team_field_values tfv
GROUP BY
    tfv.template_code,
    tfv.template_role_candidate,
    tfv.safe_name,
    tfv.canonical_path
ORDER BY tfv.template_code, tfv.safe_name;

\echo '10) AMDD target org-unit group metadata and assignment coverage'
WITH group_counts AS (
    SELECT
        g.id AS group_id,
        g.uid AS group_uid,
        g.code AS group_code,
        g.name AS group_name,
        g.created_by,
        g.created_date,
        g.last_modified_by,
        g.last_modified_date,
        count(gm.org_unit_id) AS member_count
    FROM public.org_unit_group g
    LEFT JOIN public.org_unit_group_members gm
        ON gm.group_id = g.id
    WHERE g.code IN (
        'amd_01_jan2026_hfs_target',
        'amd_01_jan2026_chvs_target'
    )
    GROUP BY
        g.id,
        g.uid,
        g.code,
        g.name,
        g.created_by,
        g.created_date,
        g.last_modified_by,
        g.last_modified_date
)
SELECT
    group_code,
    group_uid,
    group_name,
    created_by,
    created_date,
    last_modified_by,
    last_modified_date,
    member_count
FROM group_counts
ORDER BY group_code;

WITH group_members AS (
    SELECT
        g.code AS group_code,
        gm.org_unit_id
    FROM public.org_unit_group g
    JOIN public.org_unit_group_members gm
        ON gm.group_id = g.id
    WHERE g.code IN (
        'amd_01_jan2026_hfs_target',
        'amd_01_jan2026_chvs_target'
    )
)
SELECT
    gm.group_code,
    at.template_code,
    count(DISTINCT gm.org_unit_id) AS group_members_with_template_assignment
FROM group_members gm
JOIN amdd_profile_assignment_template at
    ON at.assignment_target_org_unit_id = gm.org_unit_id
WHERE at.form_eligible_flag
GROUP BY gm.group_code, at.template_code
ORDER BY gm.group_code, at.template_code;

\echo '11) Target-holder wh_org_unit_uid store-point and manager-link status'
WITH target_rows AS (
    SELECT
        at.template_code,
        at.target_context_candidate,
        at.assignment_uid,
        at.team_id AS target_team_id,
        COALESCE(
            at.assignment_wh_org_unit_uid,
            at.team_wh_org_unit_uid
        ) AS candidate_store_org_unit_uid
    FROM amdd_profile_assignment_template at
    WHERE at.form_eligible_flag
      AND at.template_code IN (
          'hf_receipt_902',
          'hf_return_904',
          'wh_stocktake_901'
      )
),
store_rows AS (
    SELECT DISTINCT
        at.team_id AS store_team_id,
        at.assignment_target_org_unit_uid AS store_org_unit_uid
    FROM amdd_profile_assignment_template at
    WHERE at.form_eligible_flag
      AND at.template_code IN (
          'wh_team_receipt_902',
          'wh_team_returns_904'
      )
),
link_status AS (
    SELECT
        tr.*,
        EXISTS (
            SELECT 1
            FROM store_rows sr
            WHERE sr.store_org_unit_uid = tr.candidate_store_org_unit_uid
        ) AS candidate_store_uid_has_store_assignment,
        EXISTS (
            SELECT 1
            FROM store_rows sr
            JOIN public.team_managed_teams tmt
                ON tmt.team_id = sr.store_team_id
               AND tmt.managed_team_id = tr.target_team_id
            WHERE sr.store_org_unit_uid = tr.candidate_store_org_unit_uid
        ) AS candidate_store_team_manages_target_team,
        EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            JOIN store_rows sr
                ON sr.store_team_id = tmt.team_id
            WHERE tmt.managed_team_id = tr.target_team_id
        ) AS any_manager_team_has_store_assignment
    FROM target_rows tr
)
SELECT
    template_code,
    target_context_candidate,
    count(*) AS eligible_rows,
    count(*) FILTER (WHERE candidate_store_org_unit_uid IS NOT NULL)
        AS rows_with_candidate_store_uid,
    count(*) FILTER (WHERE candidate_store_uid_has_store_assignment)
        AS candidate_store_uid_has_store_assignment,
    count(*) FILTER (WHERE candidate_store_team_manages_target_team)
        AS candidate_store_team_manages_target_team,
    count(*) FILTER (WHERE NOT candidate_store_team_manages_target_team)
        AS missing_store_manager_link,
    count(*) FILTER (
        WHERE NOT candidate_store_team_manages_target_team
          AND any_manager_team_has_store_assignment
    ) AS missing_but_any_manager_has_store_assignment
FROM link_status
GROUP BY template_code, target_context_candidate
ORDER BY template_code, target_context_candidate;

\echo '12) AMDD team role overlap and same-user cross-role evidence'
WITH role_team AS (
    SELECT
        at.team_id,
        bool_or(at.template_code IN (
            'wh_team_receipt_902',
            'wh_team_returns_904'
        )) AS store_role,
        bool_or(at.template_code IN (
            'hf_receipt_902',
            'hf_return_904'
        )) AS target_holder_role,
        bool_or(at.template_code = 'wh_stocktake_901') AS stocktake_role
    FROM amdd_profile_assignment_template at
    WHERE at.form_eligible_flag
      AND at.template_code IN (
          'hf_receipt_902',
          'hf_return_904',
          'wh_stocktake_901',
          'wh_team_receipt_902',
          'wh_team_returns_904'
      )
    GROUP BY at.team_id
),
team_users AS (
    SELECT rt.*, tu.user_id
    FROM role_team rt
    LEFT JOIN junction_relations.junction_team_user tu
        ON tu.team_id = rt.team_id
),
user_role AS (
    SELECT
        tu.user_id,
        count(DISTINCT tu.team_id) AS teams,
        count(DISTINCT tu.team_id) FILTER (WHERE tu.store_role)
            AS store_role_teams,
        count(DISTINCT tu.team_id) FILTER (WHERE tu.target_holder_role)
            AS target_holder_role_teams,
        count(DISTINCT tu.team_id) FILTER (WHERE tu.stocktake_role)
            AS stocktake_role_teams
    FROM team_users tu
    WHERE tu.user_id IS NOT NULL
    GROUP BY tu.user_id
)
SELECT
    'team_role_overlap' AS section,
    count(*) AS amdd_eligible_teams,
    count(*) FILTER (WHERE store_role) AS teams_with_store_role,
    count(*) FILTER (WHERE target_holder_role) AS teams_with_target_holder_role,
    count(*) FILTER (WHERE stocktake_role) AS teams_with_stocktake_role,
    count(*) FILTER (WHERE store_role AND target_holder_role)
        AS same_team_store_and_target_holder,
    count(*) FILTER (WHERE store_role AND stocktake_role)
        AS same_team_store_and_stocktake,
    count(*) FILTER (WHERE target_holder_role AND stocktake_role)
        AS same_team_target_holder_and_stocktake,
    count(*) FILTER (
        WHERE store_role AND target_holder_role AND stocktake_role
    ) AS same_team_all_three
FROM role_team
UNION ALL
SELECT
    'same_user_cross_role_overlap' AS section,
    count(*) AS amdd_eligible_teams,
    count(*) FILTER (WHERE store_role_teams > 0) AS teams_with_store_role,
    count(*) FILTER (WHERE target_holder_role_teams > 0)
        AS teams_with_target_holder_role,
    count(*) FILTER (WHERE stocktake_role_teams > 0)
        AS teams_with_stocktake_role,
    count(*) FILTER (
        WHERE store_role_teams > 0
          AND target_holder_role_teams > 0
    ) AS same_team_store_and_target_holder,
    count(*) FILTER (
        WHERE store_role_teams > 0
          AND stocktake_role_teams > 0
    ) AS same_team_store_and_stocktake,
    count(*) FILTER (
        WHERE target_holder_role_teams > 0
          AND stocktake_role_teams > 0
    ) AS same_team_target_holder_and_stocktake,
    count(*) FILTER (
        WHERE store_role_teams > 0
          AND target_holder_role_teams > 0
          AND stocktake_role_teams > 0
    ) AS same_team_all_three
FROM user_role;

\echo '13) Observed wh_team selected-team same-team and same-user checks'
WITH team_field_values AS (
    SELECT
        s.template_code,
        s.submission_uid,
        submit_team.id AS submitting_team_id,
        selected_team.id AS selected_team_id
    FROM amdd_profile_observed_submission s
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
    WHERE s.template_code IN (
        'wh_team_receipt_902',
        'wh_team_returns_904'
    )
),
same_user_flags AS (
    SELECT
        tfv.*,
        EXISTS (
            SELECT 1
            FROM junction_relations.junction_team_user submit_user
            JOIN junction_relations.junction_team_user selected_user
                ON selected_user.user_id = submit_user.user_id
            WHERE submit_user.team_id = tfv.submitting_team_id
              AND selected_user.team_id = tfv.selected_team_id
        ) AS same_user_on_submitting_and_selected_team
    FROM team_field_values tfv
)
SELECT
    template_code,
    count(*) AS observed_team_value_rows,
    count(*) FILTER (WHERE submitting_team_id = selected_team_id)
        AS selected_same_as_submitting_team_rows,
    count(*) FILTER (
        WHERE submitting_team_id IS DISTINCT FROM selected_team_id
          AND same_user_on_submitting_and_selected_team
    ) AS selected_different_team_same_user_rows,
    count(DISTINCT submitting_team_id) AS submitting_store_teams,
    count(DISTINCT selected_team_id) AS selected_teams
FROM same_user_flags
GROUP BY template_code
ORDER BY template_code;

\echo '14) hf_return_904 observed context and populated detail fields'
WITH store_rows AS (
    SELECT DISTINCT
        at.team_id AS store_team_id,
        at.assignment_target_org_unit_uid AS store_org_unit_uid
    FROM amdd_profile_assignment_template at
    WHERE at.form_eligible_flag
      AND at.template_code IN (
          'wh_team_receipt_902',
          'wh_team_returns_904'
      )
),
hf_return_context AS (
    SELECT
        s.submission_uid,
        s.assignment_uid,
        s.submitting_team_uid,
        submit_team.id AS submitting_team_id,
        at.assignment_target_org_unit_uid,
        s.observed_org_unit_uid,
        at.target_context_candidate,
        COALESCE(
            at.assignment_wh_org_unit_uid,
            at.team_wh_org_unit_uid
        ) AS candidate_store_org_unit_uid
    FROM amdd_profile_observed_submission s
    JOIN amdd_profile_assignment_template at
        ON at.assignment_uid = s.assignment_uid
       AND at.template_uid = s.template_uid
       AND at.form_eligible_flag
    LEFT JOIN public.team submit_team
        ON submit_team.uid = s.submitting_team_uid
    WHERE s.template_code = 'hf_return_904'
)
SELECT
    target_context_candidate,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT submitting_team_uid) AS submitting_teams,
    count(*) FILTER (
        WHERE observed_org_unit_uid = assignment_target_org_unit_uid
    ) AS observed_ou_matches_assignment_target,
    count(*) FILTER (WHERE candidate_store_org_unit_uid IS NOT NULL)
        AS rows_with_candidate_store_uid,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM store_rows sr
            WHERE sr.store_org_unit_uid =
                  hf_return_context.candidate_store_org_unit_uid
        )
    ) AS candidate_store_uid_has_store_assignment,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM store_rows sr
            JOIN public.team_managed_teams tmt
                ON tmt.team_id = sr.store_team_id
               AND tmt.managed_team_id = hf_return_context.submitting_team_id
            WHERE sr.store_org_unit_uid =
                  hf_return_context.candidate_store_org_unit_uid
        )
    ) AS candidate_store_team_manages_submitting_team
FROM hf_return_context
GROUP BY target_context_candidate
ORDER BY target_context_candidate;

SELECT
    ce.safe_name,
    count(*) AS detail_rows,
    count(*) FILTER (
        WHERE COALESCE(
            tc.value_text,
            tc.value_ref_uid,
            tc.value_number::text,
            tc.value_bool::text,
            tc.value_json
        ) IS NOT NULL
    ) AS populated_rows,
    count(DISTINCT COALESCE(
        tc.value_text,
        tc.value_ref_uid,
        tc.value_number::text,
        tc.value_bool::text,
        tc.value_json
    )) AS distinct_values
FROM public.tall_canonical tc
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
JOIN public.events e
    ON e.event_id = tc.instance_key
   AND e.submission_uid = tc.submission_uid
   AND e.deleted_at IS NULL
WHERE tc.activity_uid = 'JD0PHjVL1r5'
  AND tc.template_uid = 'm47cGQCkrKC'
  AND ce.safe_name IN (
      'wh_category',
      'wh_expirydate',
      'wh_quantity',
      'wh_uom',
      'wh_batchlotnumber',
      'wh_description',
      'wh_recievedby',
      'wh_supplier'
  )
GROUP BY ce.safe_name
ORDER BY ce.safe_name;

\echo '15) wh_stocktake_901 planned holder classification'
WITH team_roles AS (
    SELECT
        team_id,
        bool_or(template_code IN ('hf_receipt_902', 'hf_return_904'))
            AS target_holder_team_role,
        bool_or(template_code IN ('wh_team_receipt_902', 'wh_team_returns_904'))
            AS store_team_role,
        bool_or(template_code IN (
            'disbursement_invoice_903',
            'inbound_receipt_902',
            'stock_transfer_905'
        )) AS parked_middle_team_role,
        string_agg(DISTINCT template_code, ',' ORDER BY template_code)
            AS eligible_templates
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
    GROUP BY team_id
),
store_targets AS (
    SELECT DISTINCT assignment_target_org_unit_uid
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
      AND template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
),
parked_targets AS (
    SELECT DISTINCT assignment_target_org_unit_uid
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
      AND template_code IN (
          'disbursement_invoice_903',
          'inbound_receipt_902',
          'stock_transfer_905'
      )
),
observed_stocktake AS (
    SELECT assignment_uid, count(*) AS observed_submissions
    FROM amdd_profile_observed_submission
    WHERE template_code = 'wh_stocktake_901'
    GROUP BY assignment_uid
),
classified AS (
    SELECT
        at.assignment_uid,
        at.team_id,
        at.team_code,
        at.team_name,
        at.assignment_target_org_unit_uid,
        at.assignment_target_org_unit_code,
        at.assignment_target_org_unit_name,
        at.assignment_target_org_unit_level,
        at.target_context_candidate,
        tr.target_holder_team_role,
        tr.store_team_role,
        tr.parked_middle_team_role,
        tr.eligible_templates,
        COALESCE(
            at.assignment_wh_org_unit_uid,
            at.team_wh_org_unit_uid
        ) AS candidate_store_org_unit_uid,
        EXISTS (
            SELECT 1
            FROM store_targets st
            WHERE st.assignment_target_org_unit_uid =
                  at.assignment_target_org_unit_uid
        ) AS target_is_store_template_target,
        EXISTS (
            SELECT 1
            FROM parked_targets pt
            WHERE pt.assignment_target_org_unit_uid =
                  at.assignment_target_org_unit_uid
        ) AS target_is_parked_middle_target
    FROM amdd_profile_assignment_template at
    JOIN team_roles tr
        ON tr.team_id = at.team_id
    WHERE at.form_eligible_flag
      AND at.template_code = 'wh_stocktake_901'
),
classified_status AS (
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
             AND c.store_team_role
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
        END AS proposed_stocktake_status
    FROM classified c
)
SELECT
    cs.proposed_stocktake_status,
    cs.target_context_candidate,
    count(*) AS eligible_assignment_rows,
    count(DISTINCT cs.assignment_uid) AS assignments,
    count(DISTINCT cs.team_id) AS teams,
    count(DISTINCT cs.assignment_target_org_unit_uid) AS target_org_units,
    COALESCE(sum(obs.observed_submissions), 0) AS observed_submissions
FROM classified_status cs
LEFT JOIN observed_stocktake obs
    ON obs.assignment_uid = cs.assignment_uid
GROUP BY cs.proposed_stocktake_status, cs.target_context_candidate
ORDER BY cs.proposed_stocktake_status, cs.target_context_candidate;

\echo '16) wh_stocktake_901 classification issues to surface, not block'
WITH team_roles AS (
    SELECT
        team_id,
        bool_or(template_code IN ('hf_receipt_902', 'hf_return_904'))
            AS target_holder_team_role,
        bool_or(template_code IN ('wh_team_receipt_902', 'wh_team_returns_904'))
            AS store_team_role,
        bool_or(template_code IN (
            'disbursement_invoice_903',
            'inbound_receipt_902',
            'stock_transfer_905'
        )) AS parked_middle_team_role,
        string_agg(DISTINCT template_code, ',' ORDER BY template_code)
            AS eligible_templates
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
    GROUP BY team_id
),
store_targets AS (
    SELECT DISTINCT assignment_target_org_unit_uid
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
      AND template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
),
parked_targets AS (
    SELECT DISTINCT assignment_target_org_unit_uid
    FROM amdd_profile_assignment_template
    WHERE form_eligible_flag
      AND template_code IN (
          'disbursement_invoice_903',
          'inbound_receipt_902',
          'stock_transfer_905'
      )
),
observed_stocktake AS (
    SELECT assignment_uid, count(*) AS observed_submissions
    FROM amdd_profile_observed_submission
    WHERE template_code = 'wh_stocktake_901'
    GROUP BY assignment_uid
),
classified AS (
    SELECT
        at.assignment_uid,
        at.team_code,
        at.team_name,
        at.assignment_target_org_unit_uid,
        at.assignment_target_org_unit_code,
        at.assignment_target_org_unit_name,
        at.assignment_target_org_unit_level,
        at.target_context_candidate,
        tr.target_holder_team_role,
        tr.store_team_role,
        tr.parked_middle_team_role,
        tr.eligible_templates,
        COALESCE(
            at.assignment_wh_org_unit_uid,
            at.team_wh_org_unit_uid
        ) AS candidate_store_org_unit_uid,
        EXISTS (
            SELECT 1
            FROM store_targets st
            WHERE st.assignment_target_org_unit_uid =
                  at.assignment_target_org_unit_uid
        ) AS target_is_store_template_target,
        EXISTS (
            SELECT 1
            FROM parked_targets pt
            WHERE pt.assignment_target_org_unit_uid =
                  at.assignment_target_org_unit_uid
        ) AS target_is_parked_middle_target
    FROM amdd_profile_assignment_template at
    JOIN team_roles tr
        ON tr.team_id = at.team_id
    WHERE at.form_eligible_flag
      AND at.template_code = 'wh_stocktake_901'
),
classified_status AS (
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
             AND c.store_team_role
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
        END AS proposed_stocktake_status
    FROM classified c
)
SELECT
    cs.proposed_stocktake_status,
    cs.assignment_uid,
    cs.team_code,
    cs.team_name,
    cs.assignment_target_org_unit_uid,
    cs.assignment_target_org_unit_code,
    cs.assignment_target_org_unit_name,
    cs.assignment_target_org_unit_level,
    cs.target_context_candidate,
    cs.target_holder_team_role,
    cs.store_team_role,
    cs.parked_middle_team_role,
    cs.target_is_store_template_target,
    cs.target_is_parked_middle_target,
    cs.candidate_store_org_unit_uid,
    COALESCE(obs.observed_submissions, 0) AS observed_submissions,
    cs.eligible_templates
FROM classified_status cs
LEFT JOIN observed_stocktake obs
    ON obs.assignment_uid = cs.assignment_uid
WHERE cs.proposed_stocktake_status IN (
    'classification_issue',
    'store_point_snapshot_issue'
)
ORDER BY
    cs.proposed_stocktake_status,
    cs.team_code,
    cs.assignment_target_org_unit_uid;
