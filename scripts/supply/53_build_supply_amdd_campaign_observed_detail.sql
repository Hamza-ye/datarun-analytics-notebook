-- Build the AMDD campaign observed detail and submission-status candidates.
--
-- This script rebuilds the same temporary reference/observed stages used by
-- the AMDD profile, then persists the checked AMDD observed surfaces. Product
-- readiness on the persistent detail surface is computed directly from the
-- current supply product/unit bridge.
--
-- Persistent outputs:
-- - supply_work.supply_amdd_campaign_observed_detail
-- - supply_work.supply_amdd_campaign_observed_submission_status
--
-- Separation of concerns:
-- - planned reference status comes from assignment/forms, team permissions,
--   assignment target org units, store/team selectable access, and AMDD
--   reference classification;
-- - observed values come from active public.data_submission + public.events +
--   public.tall_canonical;
-- - no-detail submissions stay at submission grain, not faked into detail rows;
-- - product bridge status is carried as readiness/status only. This is not an
--   inventory ledger, stock balance, campaign closeout, custody policy,
--   completeness surface, BI mart, or generic campaign contract.
--
-- In scope for this observed profile:
-- - hf_receipt_902
-- - hf_return_904
-- - wh_stocktake_901
-- - wh_team_receipt_902
-- - wh_team_returns_904
--
-- Parked:
-- - disbursement_invoice_903
-- - inbound_receipt_902
-- - stock_transfer_905

\pset null 'NULL'
\pset pager off

DROP TABLE IF EXISTS amdd_obs_template_scope;
CREATE TEMP TABLE amdd_obs_template_scope AS
SELECT *
FROM (
    VALUES
        (
            'JD0PHjVL1r5',
            'z0xxGWenaov',
            'hf_receipt_902',
            'target_holder_receipt',
            'movement_quantity'
        ),
        (
            'JD0PHjVL1r5',
            'm47cGQCkrKC',
            'hf_return_904',
            'target_holder_damaged_expired_removal',
            'movement_quantity'
        ),
        (
            'JD0PHjVL1r5',
            'QBVcGxiko2q',
            'wh_stocktake_901',
            'stocktake_snapshot',
            'stocktake_balance'
        ),
        (
            'JD0PHjVL1r5',
            'KyX2QVNHAy5',
            'wh_team_receipt_902',
            'store_team_issue_or_receipt',
            'movement_quantity'
        ),
        (
            'JD0PHjVL1r5',
            'PBPpagrcHRm',
            'wh_team_returns_904',
            'store_team_return',
            'movement_quantity'
        )
) AS v(
    activity_uid,
    template_uid,
    template_code,
    observed_lane,
    source_quantity_context
);

CREATE INDEX amdd_obs_template_scope_uid_idx
    ON amdd_obs_template_scope (activity_uid, template_uid);

DROP TABLE IF EXISTS amdd_obs_reference_template_scope;
CREATE TEMP TABLE amdd_obs_reference_template_scope AS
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

CREATE INDEX amdd_obs_reference_template_scope_uid_idx
    ON amdd_obs_reference_template_scope (template_uid);

DROP TABLE IF EXISTS amdd_obs_org_unit_flags;
CREATE TEMP TABLE amdd_obs_org_unit_flags AS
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

CREATE INDEX amdd_obs_org_unit_flags_id_idx
    ON amdd_obs_org_unit_flags (org_unit_id);

CREATE INDEX amdd_obs_org_unit_flags_uid_idx
    ON amdd_obs_org_unit_flags (org_unit_uid);

DROP TABLE IF EXISTS amdd_obs_assignment_template;
CREATE TEMP TABLE amdd_obs_assignment_template AS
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
        team.id AS team_id,
        team.uid AS team_uid,
        team.code AS team_code,
        team.name AS team_name,
        COALESCE(team.disabled, false) AS team_disabled,
        team.form_permissions AS team_form_permissions,
        team.properties_map AS team_properties_map,
        NULLIF(team.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS team_wh_org_unit_uid
    FROM amdd_obs_reference_template_scope ts
    JOIN public.assignment ass
        ON ass.activity_id = ts.activity_id
    JOIN public.team team
        ON team.id = ass.team_id
    LEFT JOIN amdd_obs_org_unit_flags ou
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

CREATE INDEX amdd_obs_assignment_template_assignment_idx
    ON amdd_obs_assignment_template (assignment_uid, template_uid);

CREATE INDEX amdd_obs_assignment_template_team_idx
    ON amdd_obs_assignment_template (team_id);

DROP TABLE IF EXISTS amdd_obs_team_role_candidate;
CREATE TEMP TABLE amdd_obs_team_role_candidate AS
SELECT
    team_id,
    team_uid,
    team_code,
    team_name,
    bool_or(template_code IN ('hf_receipt_902', 'hf_return_904'))
        AS target_holder_team_role,
    bool_or(template_code IN ('wh_team_receipt_902', 'wh_team_returns_904'))
        AS store_point_team_role,
    bool_or(template_code IN (
        'disbursement_invoice_903',
        'inbound_receipt_902',
        'stock_transfer_905'
    )) AS parked_middle_team_role
FROM amdd_obs_assignment_template
WHERE form_eligible_flag
GROUP BY team_id, team_uid, team_code, team_name;

DROP TABLE IF EXISTS amdd_obs_store_template_assignment;
CREATE TEMP TABLE amdd_obs_store_template_assignment AS
SELECT DISTINCT
    at.activity_uid,
    at.activity_code,
    at.assignment_uid,
    at.template_uid,
    at.template_code,
    at.team_id AS store_team_id,
    at.team_uid AS store_team_uid,
    at.team_code AS store_team_code,
    at.team_name AS store_team_name,
    at.assignment_target_org_unit_uid AS store_org_unit_uid,
    at.assignment_target_org_unit_code AS store_org_unit_code,
    at.assignment_target_org_unit_name AS store_org_unit_name,
    at.target_context_candidate AS store_context_candidate
FROM amdd_obs_assignment_template at
WHERE at.form_eligible_flag
  AND at.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904');

CREATE INDEX amdd_obs_store_template_assignment_assignment_idx
    ON amdd_obs_store_template_assignment (assignment_uid, template_uid);

CREATE INDEX amdd_obs_store_template_assignment_team_idx
    ON amdd_obs_store_template_assignment (store_team_id);

DROP TABLE IF EXISTS amdd_obs_store_org_team_candidate;
CREATE TEMP TABLE amdd_obs_store_org_team_candidate AS
SELECT DISTINCT
    activity_uid,
    activity_code,
    store_team_id,
    store_team_uid,
    store_team_code,
    store_team_name,
    store_org_unit_uid,
    store_org_unit_code,
    store_org_unit_name,
    store_context_candidate
FROM amdd_obs_store_template_assignment;

DROP TABLE IF EXISTS amdd_obs_stocktake_holder_status;
CREATE TEMP TABLE amdd_obs_stocktake_holder_status AS
WITH parked_targets AS (
    SELECT DISTINCT assignment_target_org_unit_uid
    FROM amdd_obs_assignment_template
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
        at.assignment_uid,
        at.template_uid,
        at.template_code,
        at.team_id,
        at.team_uid,
        at.team_code,
        at.assignment_target_org_unit_uid,
        at.assignment_target_org_unit_code,
        at.assignment_target_org_unit_name,
        at.assignment_target_org_unit_level,
        at.target_context_candidate,
        COALESCE(
            at.assignment_wh_org_unit_uid,
            at.team_wh_org_unit_uid
        ) AS candidate_store_org_unit_uid,
        tr.target_holder_team_role,
        tr.store_point_team_role,
        EXISTS (
            SELECT 1
            FROM amdd_obs_store_template_assignment sta
            WHERE sta.store_org_unit_uid = at.assignment_target_org_unit_uid
        ) AS target_is_store_template_target,
        EXISTS (
            SELECT 1
            FROM parked_targets pt
            WHERE pt.assignment_target_org_unit_uid =
                  at.assignment_target_org_unit_uid
        ) AS target_is_parked_middle_target
    FROM amdd_obs_assignment_template at
    JOIN amdd_obs_team_role_candidate tr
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

CREATE INDEX amdd_obs_stocktake_holder_status_assignment_idx
    ON amdd_obs_stocktake_holder_status (assignment_uid, template_uid);

DROP TABLE IF EXISTS amdd_obs_campaign_target_holder_source;
CREATE TEMP TABLE amdd_obs_campaign_target_holder_source AS
SELECT
    at.activity_uid,
    at.activity_code,
    at.assignment_uid,
    at.template_uid,
    at.template_code,
    at.team_id,
    at.team_uid,
    at.team_code,
    at.assignment_target_org_unit_uid AS target_holder_org_unit_uid,
    at.assignment_target_org_unit_code AS target_holder_org_unit_code,
    at.assignment_target_org_unit_name AS target_holder_org_unit_name,
    at.target_context_candidate,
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
FROM amdd_obs_assignment_template at
LEFT JOIN amdd_obs_stocktake_holder_status st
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

CREATE INDEX amdd_obs_campaign_target_holder_source_assignment_idx
    ON amdd_obs_campaign_target_holder_source (assignment_uid, template_uid);

DROP TABLE IF EXISTS amdd_obs_selectable_distribution_team;
CREATE TEMP TABLE amdd_obs_selectable_distribution_team AS
SELECT
    sta.activity_uid,
    sta.activity_code,
    sta.store_team_id AS manager_team_id,
    sta.store_team_uid AS manager_team_uid,
    sta.store_team_code AS manager_team_code,
    sta.store_org_unit_uid,
    mt.id AS managed_team_id,
    mt.uid AS managed_team_uid,
    mt.code AS managed_team_code
FROM amdd_obs_store_org_team_candidate sta
JOIN public.team_managed_teams tmt
    ON tmt.team_id = sta.store_team_id
JOIN public.team mt
    ON mt.id = tmt.managed_team_id
JOIN public.activity act
    ON act.id = mt.activity_id
   AND act.uid = 'JD0PHjVL1r5';

CREATE INDEX amdd_obs_selectable_distribution_team_idx
    ON amdd_obs_selectable_distribution_team (manager_team_id, managed_team_id);

DROP TABLE IF EXISTS amdd_obs_active_submission;
CREATE TEMP TABLE amdd_obs_active_submission AS
SELECT
    'datarun_public'::text AS source_system,
    'public.data_submission+public.events+public.tall_canonical'::text
        AS source_layer,
    ts.observed_lane,
    ts.source_quantity_context,
    ds.activity_uid,
    act.code AS activity_code,
    ds.template_uid,
    ts.template_code,
    dt.name AS template_name,
    ds.uid AS submission_uid,
    ds.status AS submission_status,
    ds.created_date AS submission_created_date,
    ds.last_modified_date AS submission_last_modified_date,
    ds.template_version_uid,
    ds.template_version_no,
    ds.assignment_uid,
    ds.team_uid AS submitting_team_uid,
    ds.team_code AS submitting_team_code,
    submit_team.id AS submitting_team_id,
    submit_team.name AS submitting_team_name,
    ds.org_unit_uid AS observed_org_unit_uid,
    ds.org_unit_code AS observed_org_unit_code,
    ds.org_unit_name AS observed_org_unit_name
FROM public.data_submission ds
JOIN amdd_obs_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
JOIN public.activity act
    ON act.uid = ds.activity_uid
JOIN public.data_template dt
    ON dt.uid = ds.template_uid
LEFT JOIN public.team submit_team
    ON submit_team.uid = ds.team_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL;

CREATE INDEX amdd_obs_active_submission_uid_idx
    ON amdd_obs_active_submission (submission_uid);

CREATE INDEX amdd_obs_active_submission_assignment_idx
    ON amdd_obs_active_submission (assignment_uid, template_uid);

DROP TABLE IF EXISTS amdd_obs_team_field_status;
CREATE TEMP TABLE amdd_obs_team_field_status AS
WITH team_field_values AS (
    SELECT
        s.template_code,
        s.submission_uid,
        s.assignment_uid,
        s.submitting_team_id,
        submit_team.uid AS submitting_team_uid,
        selected_team.id AS selected_team_id,
        selected_team.uid AS selected_team_uid,
        tc.tall_id
    FROM amdd_obs_active_submission s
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
    tfv.submission_uid,
    count(*) AS team_value_rows,
    count(*) FILTER (WHERE tfv.selected_team_id IS NULL)
        AS unresolved_selected_team_rows,
    count(*) FILTER (WHERE sdt.managed_team_id IS NOT NULL)
        AS rows_matching_selectable_candidate,
    count(*) FILTER (WHERE sdt.managed_team_id IS NULL)
        AS rows_missing_selectable_candidate,
    string_agg(DISTINCT tfv.selected_team_uid, ', '
        ORDER BY tfv.selected_team_uid)
        FILTER (WHERE tfv.selected_team_uid IS NOT NULL)
        AS selected_team_uids
FROM team_field_values tfv
LEFT JOIN amdd_obs_selectable_distribution_team sdt
    ON sdt.manager_team_id = tfv.submitting_team_id
   AND sdt.managed_team_id = tfv.selected_team_id
GROUP BY tfv.template_code, tfv.submission_uid;

CREATE INDEX amdd_obs_team_field_status_submission_idx
    ON amdd_obs_team_field_status (submission_uid);

DROP TABLE IF EXISTS amdd_obs_field_role;
CREATE TEMP TABLE amdd_obs_field_role AS
SELECT
    ts.observed_lane,
    ts.source_quantity_context,
    ts.activity_uid,
    ts.template_uid,
    ts.template_code,
    ce.id AS canonical_element_id,
    ce.safe_name,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type,
    ce.parent_repeat_id,
    CASE
        WHEN ce.safe_name IN ('wh_category', 'wh_category_hf')
            THEN 'category'
        WHEN ce.safe_name = 'wh_quantity'
            THEN 'quantity'
        WHEN ce.safe_name = 'wh_uom'
            THEN 'uom'
        WHEN ce.safe_name = 'consumed_quantity'
            THEN 'consumed_quantity'
        WHEN ce.safe_name = 'dateonly'
            THEN 'source_business_date'
        WHEN ce.safe_name = 'wh_voucherdate'
            THEN 'voucher_date'
        WHEN ce.safe_name = 'wh_entry_type'
            THEN 'stocktake_context'
        WHEN ce.safe_name = 'wh_expirydate'
            THEN 'expiry_date'
    END AS field_role
FROM amdd_obs_template_scope ts
JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
WHERE ce.safe_name IN (
    'wh_category',
    'wh_category_hf',
    'wh_quantity',
    'wh_uom',
    'consumed_quantity',
    'dateonly',
    'wh_voucherdate',
    'wh_entry_type',
    'wh_expirydate'
);

CREATE INDEX amdd_obs_field_role_idx
    ON amdd_obs_field_role (template_uid, canonical_element_id);

DROP TABLE IF EXISTS amdd_obs_active_event;
CREATE TEMP TABLE amdd_obs_active_event AS
SELECT
    s.*,
    e.event_id,
    e.parent_event_id,
    e.event_type,
    e.created_at AS event_created_at,
    CASE
        WHEN e.parent_event_id IS NULL THEN 'root'
        ELSE 'detail'
    END AS row_role
FROM amdd_obs_active_submission s
JOIN public.events e
    ON e.submission_uid = s.submission_uid
   AND e.activity_uid = s.activity_uid
   AND e.template_uid = s.template_uid
   AND e.deleted_at IS NULL;

CREATE INDEX amdd_obs_active_event_event_idx
    ON amdd_obs_active_event (event_id);

DROP TABLE IF EXISTS amdd_obs_ranked_value;
CREATE TEMP TABLE amdd_obs_ranked_value AS
SELECT
    ae.*,
    fr.field_role,
    fr.canonical_element_id,
    fr.safe_name,
    fr.canonical_path,
    fr.data_type,
    fr.semantic_type,
    tc.tall_id,
    tc.value_text,
    tc.value_number,
    tc.value_bool,
    tc.value_json,
    tc.value_ref_type,
    tc.value_ref_uid,
    ov.code AS option_code,
    ov.name AS option_name,
    row_number() OVER (
        PARTITION BY ae.submission_uid, ae.event_id, fr.field_role
        ORDER BY tc.tall_id DESC
    ) AS value_rank,
    count(*) OVER (
        PARTITION BY ae.submission_uid, ae.event_id, fr.field_role
    ) AS source_value_count
FROM amdd_obs_active_event ae
JOIN amdd_obs_field_role fr
    ON fr.activity_uid = ae.activity_uid
   AND fr.template_uid = ae.template_uid
JOIN public.tall_canonical tc
    ON tc.submission_uid = ae.submission_uid
   AND tc.activity_uid = ae.activity_uid
   AND tc.template_uid = ae.template_uid
   AND tc.instance_key = ae.event_id
   AND tc.canonical_element_id = fr.canonical_element_id
LEFT JOIN public.option_value ov
    ON tc.value_ref_type = 'Option'
   AND ov.uid = tc.value_ref_uid;

CREATE INDEX amdd_obs_ranked_value_event_field_idx
    ON amdd_obs_ranked_value (event_id, field_role);

DROP TABLE IF EXISTS amdd_obs_root_context;
CREATE TEMP TABLE amdd_obs_root_context AS
SELECT
    submission_uid,
    max(value_text) FILTER (
        WHERE field_role = 'source_business_date' AND value_rank = 1
    ) AS source_business_date_text,
    max(value_text) FILTER (
        WHERE field_role = 'voucher_date' AND value_rank = 1
    ) AS voucher_date_text,
    max(value_text) FILTER (
        WHERE field_role = 'stocktake_context' AND value_rank = 1
    ) AS stocktake_context_value,
    max(value_ref_uid) FILTER (
        WHERE field_role = 'stocktake_context' AND value_rank = 1
    ) AS stocktake_context_ref_uid,
    max(option_code) FILTER (
        WHERE field_role = 'stocktake_context' AND value_rank = 1
    ) AS stocktake_context_option_code
FROM amdd_obs_ranked_value
WHERE row_role = 'root'
GROUP BY submission_uid;

DROP TABLE IF EXISTS amdd_obs_detail_candidate;
CREATE TEMP TABLE amdd_obs_detail_candidate AS
WITH detail_pivot AS (
    SELECT
        ae.source_system,
        ae.source_layer,
        'public.events:' || ae.event_id AS source_row_id,
        ae.observed_lane,
        ae.source_quantity_context,
        ae.activity_uid,
        ae.activity_code,
        ae.template_uid,
        ae.template_code,
        ae.template_name,
        ae.template_version_uid,
        ae.template_version_no,
        ae.submission_uid,
        ae.submission_status,
        ae.submission_created_date,
        ae.submission_last_modified_date,
        ae.assignment_uid,
        ae.submitting_team_uid,
        ae.submitting_team_code,
        ae.submitting_team_id,
        ae.observed_org_unit_uid,
        ae.observed_org_unit_code,
        ae.observed_org_unit_name,
        ae.event_id,
        ae.parent_event_id,
        ae.event_type,
        ae.event_created_at,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_tall_id,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_value,
        max(rv.value_ref_type) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_ref_type,
        max(rv.value_ref_uid) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_ref_uid,
        max(rv.option_code) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_option_code,
        max(rv.option_name) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_option_name,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_value_count,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_tall_id,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_raw_text,
        max(rv.value_number) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_raw_number,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_source_value_count,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_tall_id,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_value_text,
        max(rv.value_ref_uid) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_value_ref_uid,
        max(rv.option_code) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_option_code,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_source_value_count,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'consumed_quantity' AND rv.value_rank = 1
        ) AS consumed_quantity_raw_text,
        max(rv.value_number) FILTER (
            WHERE rv.field_role = 'consumed_quantity' AND rv.value_rank = 1
        ) AS consumed_quantity_raw_number,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'expiry_date' AND rv.value_rank = 1
        ) AS expiry_date_text
    FROM amdd_obs_active_event ae
    LEFT JOIN amdd_obs_ranked_value rv
        ON rv.submission_uid = ae.submission_uid
       AND rv.event_id = ae.event_id
       AND rv.field_role IN (
           'category',
           'quantity',
           'uom',
           'consumed_quantity',
           'expiry_date'
       )
    WHERE ae.row_role = 'detail'
    GROUP BY
        ae.source_system,
        ae.source_layer,
        ae.observed_lane,
        ae.source_quantity_context,
        ae.activity_uid,
        ae.activity_code,
        ae.template_uid,
        ae.template_code,
        ae.template_name,
        ae.template_version_uid,
        ae.template_version_no,
        ae.submission_uid,
        ae.submission_status,
        ae.submission_created_date,
        ae.submission_last_modified_date,
        ae.assignment_uid,
        ae.submitting_team_uid,
        ae.submitting_team_code,
        ae.submitting_team_id,
        ae.observed_org_unit_uid,
        ae.observed_org_unit_code,
        ae.observed_org_unit_name,
        ae.event_id,
        ae.parent_event_id,
        ae.event_type,
        ae.event_created_at
),
parsed AS (
    SELECT
        dp.*,
        rc.source_business_date_text,
        rc.voucher_date_text,
        rc.stocktake_context_value,
        rc.stocktake_context_ref_uid,
        rc.stocktake_context_option_code,
        CASE
            WHEN dp.quantity_raw_number IS NOT NULL THEN dp.quantity_raw_number
            WHEN dp.quantity_raw_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN dp.quantity_raw_text::numeric
        END AS quantity_raw,
        CASE
            WHEN dp.consumed_quantity_raw_number IS NOT NULL
                THEN dp.consumed_quantity_raw_number
            WHEN dp.consumed_quantity_raw_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN dp.consumed_quantity_raw_text::numeric
        END AS consumed_quantity_raw
    FROM detail_pivot dp
    LEFT JOIN amdd_obs_root_context rc
        ON rc.submission_uid = dp.submission_uid
    WHERE dp.source_category_tall_id IS NOT NULL
       OR dp.quantity_tall_id IS NOT NULL
       OR dp.consumed_quantity_raw_text IS NOT NULL
       OR dp.consumed_quantity_raw_number IS NOT NULL
)
SELECT
    p.*,
    th.target_holder_org_unit_uid,
    th.target_context_candidate AS target_holder_context_candidate,
    th.candidate_store_org_unit_uid,
    th.target_holder_source_status,
    at.assignment_deleted,
    st.stocktake_holder_status,
    sta.store_org_unit_uid,
    sta.store_context_candidate,
    tfs.team_value_rows,
    tfs.unresolved_selected_team_rows,
    tfs.rows_matching_selectable_candidate,
    tfs.rows_missing_selectable_candidate,
    tfs.selected_team_uids,
    CASE
        WHEN p.template_code IN ('hf_receipt_902', 'hf_return_904')
            THEN COALESCE(
                th.target_holder_source_status,
                CASE
                    WHEN at.assignment_uid IS NOT NULL
                     AND at.assignment_deleted
                        THEN 'deleted_assignment_observed_issue'
                    ELSE 'missing_reference_status'
                END
            )
        WHEN p.template_code = 'wh_stocktake_901'
            THEN COALESCE(st.stocktake_holder_status, 'missing_reference_status')
        WHEN p.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
         AND sta.assignment_uid IS NULL
            THEN 'store_point_assignment_issue'
        WHEN p.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
         AND COALESCE(tfs.rows_missing_selectable_candidate, 0) > 0
            THEN 'selectable_team_issue'
        WHEN p.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
            THEN 'store_point_template_assignment'
        ELSE 'not_in_observed_profile'
    END AS reference_consumption_status,
    CASE
        WHEN p.source_category_tall_id IS NULL THEN 'missing_category'
        WHEN p.source_category_value IS NULL
          OR btrim(p.source_category_value) = '' THEN 'blank_category'
        ELSE 'ok'
    END AS category_quality_status,
    CASE
        WHEN p.quantity_tall_id IS NULL THEN 'missing_quantity'
        WHEN p.quantity_raw IS NULL THEN 'unparseable_quantity'
        ELSE 'ok'
    END AS quantity_quality_status,
    CASE
        WHEN p.uom_tall_id IS NULL THEN 'no_uom_field_observed'
        WHEN p.uom_value_text IS NULL
          AND p.uom_value_ref_uid IS NULL
          AND p.uom_option_code IS NULL THEN 'blank_uom'
        ELSE 'ok'
    END AS uom_quality_status
FROM parsed p
LEFT JOIN amdd_obs_campaign_target_holder_source th
    ON th.assignment_uid = p.assignment_uid
   AND th.template_uid = p.template_uid
LEFT JOIN amdd_obs_stocktake_holder_status st
    ON st.assignment_uid = p.assignment_uid
   AND st.template_uid = p.template_uid
LEFT JOIN amdd_obs_store_template_assignment sta
    ON sta.assignment_uid = p.assignment_uid
   AND sta.template_uid = p.template_uid
LEFT JOIN amdd_obs_assignment_template at
    ON at.assignment_uid = p.assignment_uid
   AND at.template_uid = p.template_uid
LEFT JOIN amdd_obs_team_field_status tfs
    ON tfs.submission_uid = p.submission_uid;

CREATE INDEX amdd_obs_detail_candidate_event_idx
    ON amdd_obs_detail_candidate (event_id);

CREATE INDEX amdd_obs_detail_candidate_reference_idx
    ON amdd_obs_detail_candidate (template_code, reference_consumption_status);

\echo '0) Observed template lanes in profile'
SELECT
    template_code,
    template_uid,
    observed_lane,
    source_quantity_context
FROM amdd_obs_template_scope
ORDER BY template_code;

\echo '1) Active submissions by observed lane and reference status'
WITH submission_status AS (
    SELECT
        s.template_code,
        s.observed_lane,
        CASE
            WHEN s.template_code IN ('hf_receipt_902', 'hf_return_904')
                THEN COALESCE(
                    th.target_holder_source_status,
                    CASE
                        WHEN at.assignment_uid IS NOT NULL
                         AND at.assignment_deleted
                            THEN 'deleted_assignment_observed_issue'
                        ELSE 'missing_reference_status'
                    END
                )
            WHEN s.template_code = 'wh_stocktake_901'
                THEN COALESCE(st.stocktake_holder_status, 'missing_reference_status')
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
             AND sta.assignment_uid IS NULL
                THEN 'store_point_assignment_issue'
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
                THEN 'store_point_template_assignment'
            ELSE 'not_in_observed_profile'
        END AS reference_status,
        s.submission_uid,
        s.assignment_uid
    FROM amdd_obs_active_submission s
    LEFT JOIN amdd_obs_campaign_target_holder_source th
        ON th.assignment_uid = s.assignment_uid
       AND th.template_uid = s.template_uid
    LEFT JOIN amdd_obs_stocktake_holder_status st
        ON st.assignment_uid = s.assignment_uid
       AND st.template_uid = s.template_uid
    LEFT JOIN amdd_obs_store_template_assignment sta
        ON sta.assignment_uid = s.assignment_uid
       AND sta.template_uid = s.template_uid
    LEFT JOIN amdd_obs_assignment_template at
        ON at.assignment_uid = s.assignment_uid
       AND at.template_uid = s.template_uid
)
SELECT
    template_code,
    observed_lane,
    reference_status,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments
FROM submission_status
GROUP BY template_code, observed_lane, reference_status
ORDER BY template_code, reference_status;

\echo '2) Observed detail rows by lane, holder/status, and payload quality'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    source_quantity_context,
    COALESCE(stocktake_holder_status, target_holder_source_status, store_context_candidate)
        AS holder_or_reference_status,
    category_quality_status,
    quantity_quality_status,
    uom_quality_status,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    sum(quantity_raw) AS quantity_raw_sum
FROM amdd_obs_detail_candidate
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    source_quantity_context,
    COALESCE(stocktake_holder_status, target_holder_source_status, store_context_candidate),
    category_quality_status,
    quantity_quality_status,
    uom_quality_status
ORDER BY
    template_code,
    reference_consumption_status,
    category_quality_status,
    quantity_quality_status,
    uom_quality_status;

\echo '3) Observed reference issue detail rows'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    submission_uid,
    assignment_uid,
    submitting_team_code,
    observed_org_unit_uid,
    observed_org_unit_code,
    observed_org_unit_name,
    target_holder_org_unit_uid,
    target_holder_context_candidate,
    stocktake_holder_status,
    store_org_unit_uid,
    store_context_candidate,
    selected_team_uids,
    category_quality_status,
    quantity_quality_status,
    uom_quality_status,
    count(*) AS detail_rows,
    sum(quantity_raw) AS quantity_raw_sum
FROM amdd_obs_detail_candidate
WHERE reference_consumption_status NOT IN (
    'accepted_candidate',
    'target_holder_snapshot',
    'store_point_snapshot',
    'store_point_template_assignment'
)
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    submission_uid,
    assignment_uid,
    submitting_team_code,
    observed_org_unit_uid,
    observed_org_unit_code,
    observed_org_unit_name,
    target_holder_org_unit_uid,
    target_holder_context_candidate,
    stocktake_holder_status,
    store_org_unit_uid,
    store_context_candidate,
    selected_team_uids,
    category_quality_status,
    quantity_quality_status,
    uom_quality_status
ORDER BY template_code, reference_consumption_status, submission_uid;

\echo '4) Team-field observed status for store-team lanes'
SELECT
    s.template_code,
    count(*) AS submissions,
    sum(COALESCE(tfs.team_value_rows, 0)) AS team_value_rows,
    count(*) FILTER (WHERE tfs.submission_uid IS NULL)
        AS submissions_without_team_field,
    sum(COALESCE(tfs.unresolved_selected_team_rows, 0))
        AS unresolved_selected_team_rows,
    sum(COALESCE(tfs.rows_matching_selectable_candidate, 0))
        AS rows_matching_selectable_candidate,
    sum(COALESCE(tfs.rows_missing_selectable_candidate, 0))
        AS rows_missing_selectable_candidate
FROM amdd_obs_active_submission s
LEFT JOIN amdd_obs_team_field_status tfs
    ON tfs.submission_uid = s.submission_uid
WHERE s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
GROUP BY s.template_code
ORDER BY s.template_code;

\echo '5) Detail grain and stop-condition checks'
WITH checks AS (
    SELECT
        'detail_duplicate_event_id' AS check_name,
        count(*) AS issue_count
    FROM (
        SELECT event_id
        FROM amdd_obs_detail_candidate
        GROUP BY event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT
        'accepted_detail_missing_category' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_detail_candidate
    WHERE reference_consumption_status IN (
        'accepted_candidate',
        'target_holder_snapshot',
        'store_point_snapshot',
        'store_point_template_assignment'
    )
      AND category_quality_status <> 'ok'
    UNION ALL
    SELECT
        'accepted_detail_missing_or_bad_quantity' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_detail_candidate
    WHERE reference_consumption_status IN (
        'accepted_candidate',
        'target_holder_snapshot',
        'store_point_snapshot',
        'store_point_template_assignment'
    )
      AND quantity_quality_status <> 'ok'
    UNION ALL
    SELECT
        'target_holder_detail_on_reference_issue' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_detail_candidate
    WHERE template_code IN ('hf_receipt_902', 'hf_return_904')
      AND reference_consumption_status NOT IN ('accepted_candidate')
    UNION ALL
    SELECT
        'stocktake_detail_on_classification_issue' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_detail_candidate
    WHERE template_code = 'wh_stocktake_901'
      AND reference_consumption_status IN (
          'classification_issue',
          'store_point_snapshot_issue',
          'missing_reference_status'
      )
    UNION ALL
    SELECT
        'store_team_detail_missing_selectable_team' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_detail_candidate
    WHERE template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
      AND reference_consumption_status = 'selectable_team_issue'
)
SELECT
    check_name,
    issue_count,
    CASE WHEN issue_count = 0 THEN 'pass' ELSE 'review' END AS check_status
FROM checks
ORDER BY check_name;

\echo 'Persistent build: AMDD observed detail and submission-status candidates'

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_amdd_campaign_observed_submission_status;
DROP TABLE IF EXISTS supply_work.supply_amdd_campaign_observed_detail;

CREATE TABLE supply_work.supply_amdd_campaign_observed_detail AS
WITH bridge_category AS (
    SELECT
        source_system,
        source_category_value,
        count(DISTINCT source_quantity_context) AS supported_context_count
    FROM supply_work.supply_product_unit_bridge
    GROUP BY source_system, source_category_value
),
joined AS (
    SELECT
        md5(
            'supply_amdd_campaign_observed_detail:'
            || d.source_system || ':' || d.event_id
        ) AS amdd_observed_detail_key,
        md5(
            'supply_amdd_campaign_observed_submission_status:'
            || d.source_system || ':' || d.submission_uid
        ) AS amdd_observed_submission_key,
        'amdd_campaign_observed_detail'::text AS surface_name,
        'domain_projection_candidate'::text AS surface_lane,
        d.*,
        d.reference_consumption_status IN (
            'accepted_candidate',
            'target_holder_snapshot',
            'store_point_snapshot',
            'store_point_template_assignment'
        ) AS reference_accepted_flag,
        b.product_key,
        b.product_family,
        b.submitted_unit_key,
        b.base_unit_key,
        b.base_unit_multiplier,
        CASE
            WHEN b.source_category_value IS NULL OR d.quantity_raw IS NULL
                THEN NULL::numeric
            ELSE d.quantity_raw * b.base_unit_multiplier
        END AS base_unit_quantity,
        b.rule_status AS product_rule_status,
        b.rule_status_reason AS product_rule_status_reason,
        b.decision_gate_id AS product_decision_gate_id,
        bc.supported_context_count IS NOT NULL AS source_category_known_flag,
        CASE
            WHEN d.quantity_quality_status <> 'ok' THEN 'unusable_quantity'
            WHEN b.source_category_value IS NOT NULL THEN b.rule_status
            WHEN bc.supported_context_count IS NOT NULL
                THEN 'unexpected_source_quantity_context'
            ELSE 'unmapped_source_category'
        END AS product_join_status,
        CASE
            WHEN d.quantity_quality_status <> 'ok'
                THEN coalesce(d.quantity_quality_status, 'missing_quantity_quality')
            WHEN b.source_category_value IS NOT NULL THEN b.rule_status_reason
            WHEN bc.supported_context_count IS NOT NULL
                THEN 'source_category_supported_in_other_context'
            WHEN d.category_quality_status <> 'ok'
                THEN coalesce(d.category_quality_status, 'missing_category_quality')
            ELSE 'source_category_not_in_bridge'
        END AS product_join_status_reason
    FROM amdd_obs_detail_candidate d
    LEFT JOIN supply_work.supply_product_unit_bridge b
        ON b.source_system = d.source_system
       AND b.source_category_value = d.source_category_value
       AND b.source_quantity_context = d.source_quantity_context
    LEFT JOIN bridge_category bc
        ON bc.source_system = d.source_system
       AND bc.source_category_value = d.source_category_value
),
statused AS (
    SELECT
        j.*,
        CASE
            WHEN NOT j.reference_accepted_flag
                THEN 'not_product_eligible_reference_status'
            ELSE j.product_join_status
        END AS product_readiness_status,
        (
            j.reference_accepted_flag
            AND j.product_join_status IN ('valid', 'valid_with_warning')
        ) AS product_quantity_eligible_flag
    FROM joined j
)
SELECT
    *,
    now() AS observed_detail_build_timestamp
FROM statused;

CREATE UNIQUE INDEX supply_amdd_campaign_observed_detail_key_idx
    ON supply_work.supply_amdd_campaign_observed_detail (
        amdd_observed_detail_key
    );

CREATE UNIQUE INDEX supply_amdd_campaign_observed_detail_event_idx
    ON supply_work.supply_amdd_campaign_observed_detail (event_id);

CREATE INDEX supply_amdd_campaign_observed_detail_submission_idx
    ON supply_work.supply_amdd_campaign_observed_detail (
        amdd_observed_submission_key,
        submission_uid
    );

CREATE INDEX supply_amdd_campaign_observed_detail_status_idx
    ON supply_work.supply_amdd_campaign_observed_detail (
        template_code,
        reference_consumption_status,
        product_readiness_status
    );

CREATE INDEX supply_amdd_campaign_observed_detail_holder_product_idx
    ON supply_work.supply_amdd_campaign_observed_detail (
        COALESCE(target_holder_org_unit_uid, store_org_unit_uid, observed_org_unit_uid),
        source_category_value,
        product_join_status
    );

COMMENT ON TABLE supply_work.supply_amdd_campaign_observed_detail IS
    'AMDD campaign observed detail candidate for hf_receipt_902, hf_return_904, wh_stocktake_901, wh_team_receipt_902, and wh_team_returns_904. Carries reference consumption statuses and product bridge readiness statuses; not inventory ledger, stock balance, custody policy, closeout, completeness, BI, or generic campaign contract.';

CREATE TABLE supply_work.supply_amdd_campaign_observed_submission_status AS
WITH submission_reference AS (
    SELECT
        s.*,
        th.target_holder_org_unit_uid,
        th.target_holder_org_unit_code,
        th.target_holder_org_unit_name,
        th.target_context_candidate AS target_holder_context_candidate,
        th.candidate_store_org_unit_uid,
        th.target_holder_source_status,
        at.assignment_deleted,
        st.stocktake_holder_status,
        st.candidate_store_org_unit_uid AS stocktake_candidate_store_org_unit_uid,
        sta.store_org_unit_uid,
        sta.store_org_unit_code,
        sta.store_org_unit_name,
        sta.store_context_candidate,
        tfs.team_value_rows,
        tfs.unresolved_selected_team_rows,
        tfs.rows_matching_selectable_candidate,
        tfs.rows_missing_selectable_candidate,
        tfs.selected_team_uids,
        CASE
            WHEN s.template_code IN ('hf_receipt_902', 'hf_return_904')
                THEN COALESCE(
                    th.target_holder_source_status,
                    CASE
                        WHEN at.assignment_uid IS NOT NULL
                         AND at.assignment_deleted
                            THEN 'deleted_assignment_observed_issue'
                        ELSE 'missing_reference_status'
                    END
                )
            WHEN s.template_code = 'wh_stocktake_901'
                THEN COALESCE(st.stocktake_holder_status, 'missing_reference_status')
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
             AND sta.assignment_uid IS NULL
                THEN 'store_point_assignment_issue'
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
             AND tfs.submission_uid IS NULL
                THEN 'missing_team_field_issue'
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
             AND COALESCE(tfs.rows_missing_selectable_candidate, 0) > 0
                THEN 'selectable_team_issue'
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
                THEN 'store_point_template_assignment'
            ELSE 'not_in_observed_profile'
        END AS reference_consumption_status
    FROM amdd_obs_active_submission s
    LEFT JOIN amdd_obs_campaign_target_holder_source th
        ON th.assignment_uid = s.assignment_uid
       AND th.template_uid = s.template_uid
    LEFT JOIN amdd_obs_stocktake_holder_status st
        ON st.assignment_uid = s.assignment_uid
       AND st.template_uid = s.template_uid
    LEFT JOIN amdd_obs_store_template_assignment sta
        ON sta.assignment_uid = s.assignment_uid
       AND sta.template_uid = s.template_uid
    LEFT JOIN amdd_obs_assignment_template at
        ON at.assignment_uid = s.assignment_uid
       AND at.template_uid = s.template_uid
    LEFT JOIN amdd_obs_team_field_status tfs
        ON tfs.submission_uid = s.submission_uid
),
detail_summary AS (
    SELECT
        submission_uid,
        count(*) AS detail_rows,
        count(*) FILTER (WHERE reference_accepted_flag) AS reference_accepted_detail_rows,
        count(*) FILTER (WHERE product_quantity_eligible_flag)
            AS product_quantity_eligible_detail_rows,
        count(*) FILTER (
            WHERE reference_accepted_flag
              AND product_join_status = 'valid_with_warning'
        ) AS product_warning_detail_rows,
        count(*) FILTER (
            WHERE reference_accepted_flag
              AND product_join_status NOT IN ('valid', 'valid_with_warning')
        ) AS product_issue_detail_rows,
        count(*) FILTER (WHERE category_quality_status <> 'ok')
            AS category_issue_detail_rows,
        count(*) FILTER (WHERE quantity_quality_status <> 'ok')
            AS quantity_issue_detail_rows
    FROM supply_work.supply_amdd_campaign_observed_detail
    GROUP BY submission_uid
),
statused AS (
    SELECT
        md5(
            'supply_amdd_campaign_observed_submission_status:'
            || sr.source_system || ':' || sr.submission_uid
        ) AS amdd_observed_submission_key,
        'amdd_campaign_observed_submission_status'::text AS surface_name,
        'domain_projection_candidate'::text AS surface_lane,
        sr.*,
        sr.reference_consumption_status IN (
            'accepted_candidate',
            'target_holder_snapshot',
            'store_point_snapshot',
            'store_point_template_assignment'
        ) AS reference_accepted_flag,
        COALESCE(ds.detail_rows, 0) AS detail_rows,
        COALESCE(ds.reference_accepted_detail_rows, 0)
            AS reference_accepted_detail_rows,
        COALESCE(ds.product_quantity_eligible_detail_rows, 0)
            AS product_quantity_eligible_detail_rows,
        COALESCE(ds.product_warning_detail_rows, 0) AS product_warning_detail_rows,
        COALESCE(ds.product_issue_detail_rows, 0) AS product_issue_detail_rows,
        COALESCE(ds.category_issue_detail_rows, 0) AS category_issue_detail_rows,
        COALESCE(ds.quantity_issue_detail_rows, 0) AS quantity_issue_detail_rows,
        COALESCE(ds.detail_rows, 0) > 0 AS has_observed_detail_flag,
        CASE
            WHEN COALESCE(ds.detail_rows, 0) = 0 THEN 'no_detail_rows'
            ELSE 'has_detail_rows'
        END AS observed_detail_presence_status
    FROM submission_reference sr
    LEFT JOIN detail_summary ds
        ON ds.submission_uid = sr.submission_uid
)
SELECT
    *,
    CASE
        WHEN NOT has_observed_detail_flag THEN 'no_detail_rows'
        WHEN NOT reference_accepted_flag
            THEN 'not_product_eligible_reference_status'
        WHEN product_issue_detail_rows > 0 THEN 'product_issue_rows'
        WHEN product_warning_detail_rows > 0 THEN 'valid_with_warning'
        ELSE 'valid'
    END AS product_readiness_status,
    now() AS observed_submission_build_timestamp
FROM statused;

CREATE UNIQUE INDEX supply_amdd_campaign_observed_submission_key_idx
    ON supply_work.supply_amdd_campaign_observed_submission_status (
        amdd_observed_submission_key
    );

CREATE UNIQUE INDEX supply_amdd_campaign_observed_submission_uid_idx
    ON supply_work.supply_amdd_campaign_observed_submission_status (
        submission_uid
    );

CREATE INDEX supply_amdd_campaign_observed_submission_status_idx
    ON supply_work.supply_amdd_campaign_observed_submission_status (
        template_code,
        reference_consumption_status,
        observed_detail_presence_status,
        product_readiness_status
    );

COMMENT ON TABLE supply_work.supply_amdd_campaign_observed_submission_status IS
    'AMDD campaign observed submission-status candidate for the five active supply lanes. Keeps active submissions without detail rows at submission grain and carries reference/product readiness statuses; not inventory ledger, stock balance, custody policy, closeout, completeness, BI, or generic campaign contract.';

\echo '6) Active submissions without extracted detail rows'
WITH submission_status AS (
    SELECT
        s.template_code,
        s.observed_lane,
        CASE
            WHEN s.template_code IN ('hf_receipt_902', 'hf_return_904')
                THEN COALESCE(
                    th.target_holder_source_status,
                    CASE
                        WHEN at.assignment_uid IS NOT NULL
                         AND at.assignment_deleted
                            THEN 'deleted_assignment_observed_issue'
                        ELSE 'missing_reference_status'
                    END
                )
            WHEN s.template_code = 'wh_stocktake_901'
                THEN COALESCE(st.stocktake_holder_status, 'missing_reference_status')
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
             AND sta.assignment_uid IS NULL
                THEN 'store_point_assignment_issue'
            WHEN s.template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
                THEN 'store_point_template_assignment'
            ELSE 'not_in_observed_profile'
        END AS reference_status,
        s.submission_uid,
        s.assignment_uid,
        s.submitting_team_code,
        s.observed_org_unit_uid,
        s.observed_org_unit_code,
        s.observed_org_unit_name
    FROM amdd_obs_active_submission s
    LEFT JOIN amdd_obs_campaign_target_holder_source th
        ON th.assignment_uid = s.assignment_uid
       AND th.template_uid = s.template_uid
    LEFT JOIN amdd_obs_stocktake_holder_status st
        ON st.assignment_uid = s.assignment_uid
       AND st.template_uid = s.template_uid
    LEFT JOIN amdd_obs_store_template_assignment sta
        ON sta.assignment_uid = s.assignment_uid
       AND sta.template_uid = s.template_uid
    LEFT JOIN amdd_obs_assignment_template at
        ON at.assignment_uid = s.assignment_uid
       AND at.template_uid = s.template_uid
),
detail_submission AS (
    SELECT DISTINCT submission_uid
    FROM amdd_obs_detail_candidate
)
SELECT
    ss.template_code,
    ss.observed_lane,
    ss.reference_status,
    count(*) AS submissions_without_detail_rows,
    count(DISTINCT ss.assignment_uid) AS assignments,
    string_agg(ss.submission_uid, ', ' ORDER BY ss.submission_uid)
        FILTER (
            WHERE ss.reference_status NOT IN (
                'accepted_candidate',
                'target_holder_snapshot',
                'store_point_snapshot',
                'store_point_template_assignment'
            )
        ) AS issue_status_submission_uids
FROM submission_status ss
LEFT JOIN detail_submission ds
    ON ds.submission_uid = ss.submission_uid
WHERE ds.submission_uid IS NULL
GROUP BY ss.template_code, ss.observed_lane, ss.reference_status
ORDER BY ss.template_code, ss.reference_status;

DROP TABLE IF EXISTS amdd_obs_product_join_candidate;
CREATE TEMP TABLE amdd_obs_product_join_candidate AS
SELECT
    d.source_row_id,
    d.template_code,
    d.observed_lane,
    d.reference_consumption_status,
    d.source_quantity_context,
    d.submission_uid,
    d.assignment_uid,
    d.event_id,
    d.source_category_value,
    d.source_category_ref_uid,
    d.source_category_option_code,
    d.source_category_option_name,
    d.quantity_raw,
    d.uom_quality_status,
    b.product_key,
    b.product_family,
    b.submitted_unit_key,
    b.base_unit_key,
    b.base_unit_multiplier,
    b.rule_status,
    b.rule_status_reason,
    CASE
        WHEN d.quantity_quality_status <> 'ok' THEN 'unusable_quantity'
        WHEN b.source_category_value IS NOT NULL THEN b.rule_status
        WHEN EXISTS (
            SELECT 1
            FROM supply_work.supply_product_unit_bridge bx
            WHERE bx.source_system = d.source_system
              AND bx.source_category_value = d.source_category_value
        ) THEN 'unexpected_source_quantity_context'
        ELSE 'unmapped_source_category'
    END AS product_join_status,
    CASE
        WHEN b.source_category_value IS NOT NULL
            THEN d.quantity_raw * b.base_unit_multiplier
    END AS quantity_base_unit
FROM amdd_obs_detail_candidate d
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = d.source_system
   AND b.source_category_value = d.source_category_value
   AND b.source_quantity_context = d.source_quantity_context
WHERE d.reference_consumption_status IN (
    'accepted_candidate',
    'target_holder_snapshot',
    'store_point_snapshot',
    'store_point_template_assignment'
);

CREATE INDEX amdd_obs_product_join_candidate_status_idx
    ON amdd_obs_product_join_candidate (template_code, product_join_status);

\echo '7) Product bridge readiness for accepted AMDD detail rows'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    source_quantity_context,
    product_join_status,
    product_family,
    product_key,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(quantity_raw) AS quantity_raw_sum,
    sum(quantity_base_unit) AS quantity_base_unit_sum
FROM amdd_obs_product_join_candidate
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    source_quantity_context,
    product_join_status,
    product_family,
    product_key,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier
ORDER BY
    template_code,
    reference_consumption_status,
    product_join_status,
    product_family,
    product_key;

\echo '8) Product bridge issue categories'
SELECT
    template_code,
    reference_consumption_status,
    source_quantity_context,
    product_join_status,
    source_category_value,
    source_category_option_code,
    source_category_option_name,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(quantity_raw) AS quantity_raw_sum
FROM amdd_obs_product_join_candidate
WHERE product_join_status NOT IN ('valid', 'valid_with_warning')
GROUP BY
    template_code,
    reference_consumption_status,
    source_quantity_context,
    product_join_status,
    source_category_value,
    source_category_option_code,
    source_category_option_name
ORDER BY
    template_code,
    reference_consumption_status,
    product_join_status,
    source_category_value;

\echo '9) AMDD stocktake raw RDT/PMQ quantity divisibility diagnostics'
WITH focused AS (
    SELECT
        *,
        CASE
            WHEN source_category_value = 'MRDT25'
              OR lower(COALESCE(source_category_value, '')) LIKE '%mrdt%'
                THEN 25::numeric
            WHEN source_category_value = 'DRDT10'
              OR lower(COALESCE(source_category_value, '')) LIKE '%drdt%'
                THEN 10::numeric
            WHEN source_category_value IN (
                    'PMQ15MGTape10Tablets',
                    'PMQTape10Tablets',
                    'Primaquin_15_mg_tablet',
                    'Primaquin_7.5_mg_tablet'
                 )
              OR lower(COALESCE(source_category_value, '')) LIKE '%prima%'
              OR lower(COALESCE(source_category_value, '')) LIKE '%pmq%'
                THEN 10::numeric
        END AS diagnostic_divisor
    FROM amdd_obs_product_join_candidate
    WHERE template_code = 'wh_stocktake_901'
      AND (
            source_category_value IN (
                'MRDT25',
                'DRDT10',
                'PMQ15MGTape10Tablets',
                'PMQTape10Tablets',
                'mrdt_cassette',
                'drdt_cassette',
                'Primaquin_15_mg_tablet',
                'Primaquin_7.5_mg_tablet'
            )
         OR lower(COALESCE(source_category_value, '')) LIKE '%mrdt%'
         OR lower(COALESCE(source_category_value, '')) LIKE '%drdt%'
         OR lower(COALESCE(source_category_value, '')) LIKE '%prima%'
         OR lower(COALESCE(source_category_value, '')) LIKE '%pmq%'
      )
)
SELECT
    reference_consumption_status,
    source_category_value,
    product_join_status,
    diagnostic_divisor,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    min(quantity_raw) AS min_quantity_raw,
    max(quantity_raw) AS max_quantity_raw,
    sum(quantity_raw) AS quantity_raw_sum,
    count(*) FILTER (WHERE quantity_raw = 0) AS zero_quantity_rows,
    count(*) FILTER (WHERE quantity_raw <> 0) AS nonzero_quantity_rows,
    count(*) FILTER (
        WHERE diagnostic_divisor IS NOT NULL
          AND mod(quantity_raw, diagnostic_divisor) = 0
    ) AS divisible_by_diagnostic_divisor_rows,
    count(*) FILTER (
        WHERE diagnostic_divisor IS NOT NULL
          AND mod(quantity_raw, diagnostic_divisor) <> 0
    ) AS not_divisible_by_diagnostic_divisor_rows,
    count(*) FILTER (
        WHERE diagnostic_divisor IS NOT NULL
          AND quantity_raw <> 0
          AND mod(quantity_raw, diagnostic_divisor) = 0
    ) AS nonzero_divisible_by_diagnostic_divisor_rows,
    count(*) FILTER (
        WHERE diagnostic_divisor IS NOT NULL
          AND quantity_raw <> 0
          AND mod(quantity_raw, diagnostic_divisor) <> 0
    ) AS nonzero_not_divisible_by_diagnostic_divisor_rows,
    count(*) FILTER (
        WHERE diagnostic_divisor IS NOT NULL
          AND quantity_raw > diagnostic_divisor
    ) AS greater_than_one_pack_rows
FROM focused
GROUP BY
    reference_consumption_status,
    source_category_value,
    product_join_status,
    diagnostic_divisor
ORDER BY reference_consumption_status, source_category_value;

\echo '10) Product bridge stop-condition checks'
WITH checks AS (
    SELECT
        'accepted_detail_unmapped_source_category' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_product_join_candidate
    WHERE product_join_status = 'unmapped_source_category'
    UNION ALL
    SELECT
        'accepted_detail_unexpected_quantity_context' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_product_join_candidate
    WHERE product_join_status = 'unexpected_source_quantity_context'
    UNION ALL
    SELECT
        'accepted_detail_unusable_quantity' AS check_name,
        count(*) AS issue_count
    FROM amdd_obs_product_join_candidate
    WHERE product_join_status = 'unusable_quantity'
)
SELECT
    check_name,
    issue_count,
    CASE WHEN issue_count = 0 THEN 'pass' ELSE 'review' END AS check_status
FROM checks
ORDER BY check_name;
