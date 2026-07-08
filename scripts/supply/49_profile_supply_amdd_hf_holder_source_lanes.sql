-- Profile AMDD HF-holder source lanes.
--
-- This is read-only except for temporary tables. It does not build an AMDD
-- observed detail surface, holder projection, product quantity projection,
-- inventory handoff, closeout policy, routine adjustment, or BI output.
--
-- Purpose:
-- - identify the AMDD source rows that directly touch the HF/holder boundary;
-- - keep HF receiving/snapshot evidence separate from campaign store/team
--   context and from damaged/expired stock destruction evidence;
-- - prepare the first accepted source-scope decision before build SQL.

\pset null 'NULL'

DROP TABLE IF EXISTS amdd_hf_holder_template_scope;
CREATE TEMP TABLE amdd_hf_holder_template_scope (
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    template_code text NOT NULL,
    candidate_lane text NOT NULL,
    candidate_stock_effect text NOT NULL,
    first_slice_candidate boolean NOT NULL,
    notes text NOT NULL
);

INSERT INTO amdd_hf_holder_template_scope (
    activity_uid,
    template_uid,
    template_code,
    candidate_lane,
    candidate_stock_effect,
    first_slice_candidate,
    notes
)
VALUES
    (
        'JD0PHjVL1r5',
        'z0xxGWenaov',
        'hf_receipt_902',
        'hf_holder_receipt',
        'holder_receive_candidate',
        true,
        'Likely direct HF-holder receipt candidate.'
    ),
    (
        'JD0PHjVL1r5',
        'QBVcGxiko2q',
        'wh_stocktake_901',
        'hf_holder_stocktake',
        'holder_stock_snapshot_candidate',
        false,
        'Likely direct HF-holder stock-position candidate; profile before accepting.'
    ),
    (
        'JD0PHjVL1r5',
        'm47cGQCkrKC',
        'hf_return_904',
        'hf_damaged_expired_destroyed',
        'damaged_expired_destroyed_stock_candidate',
        false,
        'Not a normal HF return of MIDS stock; records corrupted/expired stock taken from HF and destroyed.'
    ),
    (
        'JD0PHjVL1r5',
        'KyX2QVNHAy5',
        'wh_team_receipt_902',
        'team_store_receipt',
        'team_store_movement_context',
        false,
        'Checked AMDD team/store receipt context; not direct HF-holder stock by default.'
    ),
    (
        'JD0PHjVL1r5',
        'PBPpagrcHRm',
        'wh_team_returns_904',
        'team_store_return',
        'team_store_movement_context',
        false,
        'Checked AMDD team/store return context; not direct HF-holder stock by default.'
    ),
    (
        'JD0PHjVL1r5',
        'TL8aYAW2SkP',
        'disbursement_invoice_903',
        'campaign_disbursement_invoice',
        'campaign_chain_point_context',
        false,
        'Campaign middle/first-level movement context until profiled otherwise.'
    ),
    (
        'JD0PHjVL1r5',
        'c8cIacTgINs',
        'inbound_receipt_902',
        'campaign_inbound_receipt',
        'campaign_chain_point_context',
        false,
        'Campaign middle/first-level movement context until profiled otherwise.'
    ),
    (
        'JD0PHjVL1r5',
        'liQui5RJ2Lh',
        'stock_transfer_905',
        'campaign_stock_transfer',
        'campaign_chain_point_context',
        false,
        'Campaign middle/first-level movement context until profiled otherwise.'
    );

CREATE INDEX amdd_hf_holder_template_scope_uid_idx
    ON amdd_hf_holder_template_scope (activity_uid, template_uid);

DROP TABLE IF EXISTS amdd_hf_holder_field_dictionary;
CREATE TEMP TABLE amdd_hf_holder_field_dictionary AS
WITH field_base AS (
    SELECT
        ts.activity_uid,
        act.code AS activity_code,
        act.name AS activity_name,
        ts.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        ts.candidate_lane,
        ts.candidate_stock_effect,
        ts.first_slice_candidate,
        ce.id AS canonical_element_id,
        ce.safe_name,
        ce.canonical_path,
        ce.display_label,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        parent_repeat.canonical_path AS parent_repeat_path,
        COALESCE(cec.safe_name_override, cec.safe_name) AS output_name,
        lower(
            COALESCE(ce.safe_name, '') || ' ' ||
            COALESCE(ce.canonical_path, '') || ' ' ||
            COALESCE(ce.display_label::text, '') || ' ' ||
            COALESCE(cec.safe_name_override, cec.safe_name, '')
        ) AS search_text
    FROM amdd_hf_holder_template_scope ts
    JOIN public.activity act
        ON act.uid = ts.activity_uid
    JOIN public.data_template dt
        ON dt.uid = ts.template_uid
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    LEFT JOIN public.canonical_element parent_repeat
        ON parent_repeat.id = ce.parent_repeat_id
    LEFT JOIN public.canonical_element_config cec
        ON cec.canonical_element_id = ce.id
       AND COALESCE(cec.disabled, false) = false
)
SELECT
    *,
    CASE
        WHEN semantic_type = 'Team' THEN 'team_reference'
        WHEN safe_name = 'wh_category'
          OR canonical_path LIKE '%wh_category' THEN 'category'
        WHEN safe_name = 'wh_quantity'
          OR canonical_path LIKE '%wh_quantity' THEN 'quantity'
        WHEN safe_name = 'wh_uom'
          OR canonical_path LIKE '%wh_uom' THEN 'uom'
        WHEN safe_name = 'wh_entry_type'
          OR output_name = 'entry_type'
          OR search_text ~ '(entry[_ ]?type|stocktake[_ ]?type)'
            THEN 'stocktake_context'
        WHEN data_type = 'TIMESTAMP'
          OR search_text ~ '(date|day|workday|period)' THEN 'date_or_period'
        WHEN semantic_type = 'Option'
          AND search_text ~ '(source|destination|supplier|receiver|type|status|reason)'
            THEN 'movement_context'
        WHEN semantic_type = 'Option' THEN 'option_context'
        WHEN data_type IN ('INTEGER', 'DECIMAL') THEN 'numeric_context'
        ELSE 'other'
    END AS field_role
FROM field_base;

CREATE INDEX amdd_hf_holder_field_dict_element_idx
    ON amdd_hf_holder_field_dictionary (canonical_element_id);

CREATE INDEX amdd_hf_holder_field_dict_template_idx
    ON amdd_hf_holder_field_dictionary (activity_uid, template_uid);

DROP TABLE IF EXISTS amdd_hf_holder_active_submission;
CREATE TEMP TABLE amdd_hf_holder_active_submission AS
SELECT
    ts.candidate_lane,
    ts.candidate_stock_effect,
    ts.first_slice_candidate,
    ds.activity_uid,
    act.code AS activity_code,
    act.name AS activity_name,
    ds.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    ds.uid AS submission_uid,
    ds.status AS submission_status,
    ds.created_date AS submission_created_date,
    ds.last_modified_date AS submission_last_modified_date,
    ds.template_version_uid,
    ds.template_version_no,
    ds.assignment_uid,
    ass.id AS assignment_id,
    ass.org_unit_id AS assignment_target_org_unit_id,
    target_ou.uid AS assignment_target_org_unit_uid,
    target_ou.code AS assignment_target_org_unit_code,
    target_ou.name AS assignment_target_org_unit_name,
    target_ou.level AS assignment_target_org_unit_level,
    ds.team_uid AS submitting_team_uid,
    ds.team_code AS submitting_team_code,
    team.id AS submitting_team_id,
    team.name AS submitting_team_name,
    COALESCE(team.disabled, false) AS submitting_team_disabled,
    ds.org_unit_uid AS observed_org_unit_uid,
    ds.org_unit_code AS observed_org_unit_code,
    ds.org_unit_name AS observed_org_unit_name,
    observed_ou.id AS observed_org_unit_id,
    observed_ou.level AS observed_org_unit_level,
    NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
        AS assignment_wh_org_unit_uid,
    NULLIF(team.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
        AS team_wh_org_unit_uid
FROM public.data_submission ds
JOIN amdd_hf_holder_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
JOIN public.activity act
    ON act.uid = ds.activity_uid
JOIN public.data_template dt
    ON dt.uid = ds.template_uid
LEFT JOIN public.assignment ass
    ON ass.uid = ds.assignment_uid
LEFT JOIN public.org_unit target_ou
    ON target_ou.id = ass.org_unit_id
LEFT JOIN public.team team
    ON team.uid = ds.team_uid
LEFT JOIN public.org_unit observed_ou
    ON observed_ou.uid = ds.org_unit_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL;

CREATE INDEX amdd_hf_holder_active_submission_uid_idx
    ON amdd_hf_holder_active_submission (submission_uid);

CREATE INDEX amdd_hf_holder_active_submission_lane_idx
    ON amdd_hf_holder_active_submission (candidate_lane);

DROP TABLE IF EXISTS amdd_hf_holder_active_event;
CREATE TEMP TABLE amdd_hf_holder_active_event AS
SELECT
    ds.*,
    e.event_id,
    e.parent_event_id,
    e.event_type,
    e.created_at AS event_created_at,
    CASE
        WHEN e.parent_event_id IS NULL THEN 'root'
        ELSE 'detail'
    END AS row_role,
    CASE
        WHEN ds.candidate_lane = 'hf_holder_stocktake'
            THEN 'stocktake_balance'
        ELSE 'movement_quantity'
    END AS source_quantity_context_candidate
FROM amdd_hf_holder_active_submission ds
JOIN public.events e
    ON e.submission_uid = ds.submission_uid
   AND e.activity_uid = ds.activity_uid
   AND e.template_uid = ds.template_uid
   AND e.deleted_at IS NULL;

CREATE INDEX amdd_hf_holder_active_event_event_idx
    ON amdd_hf_holder_active_event (event_id);

CREATE INDEX amdd_hf_holder_active_event_submission_idx
    ON amdd_hf_holder_active_event (submission_uid);

DROP TABLE IF EXISTS amdd_hf_holder_org_unit_group_profile;
CREATE TEMP TABLE amdd_hf_holder_org_unit_group_profile AS
SELECT
    ou.uid AS org_unit_uid,
    ou.code AS org_unit_code,
    ou.name AS org_unit_name,
    ou.level AS org_unit_level,
    bool_or(
        lower(COALESCE(oug.code, '') || ' ' || COALESCE(oug.name, ''))
            LIKE '%amd%hfs%target%'
    ) AS amdd_hfs_target_flag,
    bool_or(
        lower(COALESCE(oug.code, '') || ' ' || COALESCE(oug.name, ''))
            LIKE '%health%facilit%'
        OR lower(COALESCE(oug.code, '')) = 'health_facilities'
    ) AS health_facilities_flag,
    bool_or(
        lower(COALESCE(oug.code, '') || ' ' || COALESCE(oug.name, ''))
            LIKE '%amd%chv%target%'
        OR lower(COALESCE(oug.code, '')) = 'chvs'
    ) AS amdd_chv_target_flag,
    bool_or(
        lower(COALESCE(oug.code, '')) LIKE 'oug_mu_%'
        OR lower(COALESCE(oug.code, '')) = 'malaria_units'
        OR lower(COALESCE(oug.name, '')) LIKE '%malaria unit%'
    ) AS malaria_unit_group_flag,
    string_agg(
        DISTINCT oug.code,
        ', ' ORDER BY oug.code
    ) FILTER (WHERE oug.code IS NOT NULL) AS org_unit_group_codes
FROM public.org_unit ou
LEFT JOIN public.org_unit_group_members ougm
    ON ougm.org_unit_id = ou.id
LEFT JOIN public.org_unit_group oug
    ON oug.id = ougm.group_id
GROUP BY
    ou.uid,
    ou.code,
    ou.name,
    ou.level;

CREATE INDEX amdd_hf_holder_org_unit_group_uid_idx
    ON amdd_hf_holder_org_unit_group_profile (org_unit_uid);

DROP TABLE IF EXISTS amdd_hf_holder_event_value_profile;
CREATE TEMP TABLE amdd_hf_holder_event_value_profile AS
SELECT
    ae.candidate_lane,
    ae.candidate_stock_effect,
    ae.first_slice_candidate,
    ae.source_quantity_context_candidate,
    ae.activity_uid,
    ae.activity_code,
    ae.template_uid,
    ae.template_code,
    ae.submission_uid,
    ae.submission_status,
    ae.assignment_uid,
    ae.submitting_team_uid,
    ae.submitting_team_code,
    ae.observed_org_unit_uid,
    ae.event_id,
    ae.parent_event_id,
    ae.row_role,
    fd.field_role,
    fd.canonical_element_id,
    fd.safe_name,
    fd.canonical_path,
    fd.output_name,
    fd.data_type,
    fd.semantic_type,
    tc.tall_id,
    tc.value_text,
    tc.value_number,
    tc.value_ref_type,
    tc.value_ref_uid,
    row_number() OVER (
        PARTITION BY ae.event_id, fd.field_role
        ORDER BY tc.tall_id DESC
    ) AS value_rank,
    count(*) OVER (
        PARTITION BY ae.event_id, fd.field_role
    ) AS source_value_count
FROM amdd_hf_holder_active_event ae
JOIN amdd_hf_holder_field_dictionary fd
    ON fd.activity_uid = ae.activity_uid
   AND fd.template_uid = ae.template_uid
   AND fd.field_role <> 'other'
JOIN public.tall_canonical tc
    ON tc.submission_uid = ae.submission_uid
   AND tc.activity_uid = ae.activity_uid
   AND tc.template_uid = ae.template_uid
   AND tc.instance_key = ae.event_id
   AND tc.canonical_element_id = fd.canonical_element_id;

CREATE INDEX amdd_hf_holder_event_value_event_idx
    ON amdd_hf_holder_event_value_profile (event_id);

DROP TABLE IF EXISTS amdd_hf_holder_observed_event_profile;
CREATE TEMP TABLE amdd_hf_holder_observed_event_profile AS
SELECT
    ae.candidate_lane,
    ae.candidate_stock_effect,
    ae.first_slice_candidate,
    ae.source_quantity_context_candidate,
    ae.activity_uid,
    ae.activity_code,
    ae.template_uid,
    ae.template_code,
    ae.submission_uid,
    ae.submission_status,
    ae.submission_created_date,
    ae.submission_last_modified_date,
    ae.template_version_uid,
    ae.template_version_no,
    ae.assignment_uid,
    ae.assignment_target_org_unit_uid,
    ae.assignment_target_org_unit_code,
    ae.assignment_target_org_unit_name,
    ae.assignment_target_org_unit_level,
    ae.submitting_team_uid,
    ae.submitting_team_code,
    ae.submitting_team_name,
    ae.observed_org_unit_uid,
    ae.observed_org_unit_code,
    ae.observed_org_unit_name,
    ae.observed_org_unit_level,
    ae.assignment_wh_org_unit_uid,
    ae.team_wh_org_unit_uid,
    ae.event_id,
    ae.parent_event_id,
    ae.event_type,
    ae.event_created_at,
    ae.row_role,
    max(ev.value_text) FILTER (
        WHERE ev.field_role = 'category' AND ev.value_rank = 1
    ) AS source_category_value,
    max(ev.value_ref_type) FILTER (
        WHERE ev.field_role = 'category' AND ev.value_rank = 1
    ) AS source_category_ref_type,
    max(ev.value_ref_uid) FILTER (
        WHERE ev.field_role = 'category' AND ev.value_rank = 1
    ) AS source_category_ref_uid,
    max(ev.source_value_count) FILTER (
        WHERE ev.field_role = 'category' AND ev.value_rank = 1
    ) AS category_value_count,
    max(ev.value_text) FILTER (
        WHERE ev.field_role = 'quantity' AND ev.value_rank = 1
    ) AS source_quantity_raw_text,
    max(ev.value_number) FILTER (
        WHERE ev.field_role = 'quantity' AND ev.value_rank = 1
    ) AS source_quantity_raw_number,
    max(ev.source_value_count) FILTER (
        WHERE ev.field_role = 'quantity' AND ev.value_rank = 1
    ) AS quantity_value_count,
    max(ev.value_text) FILTER (
        WHERE ev.field_role = 'uom' AND ev.value_rank = 1
    ) AS uom_value_text,
    max(ev.value_ref_uid) FILTER (
        WHERE ev.field_role = 'uom' AND ev.value_rank = 1
    ) AS uom_value_ref_uid,
    max(ev.source_value_count) FILTER (
        WHERE ev.field_role = 'uom' AND ev.value_rank = 1
    ) AS uom_value_count,
    max(ev.value_text) FILTER (
        WHERE ev.field_role = 'stocktake_context' AND ev.value_rank = 1
    ) AS stocktake_context_value,
    max(ev.source_value_count) FILTER (
        WHERE ev.field_role = 'stocktake_context' AND ev.value_rank = 1
    ) AS stocktake_context_value_count,
    max(ev.value_ref_uid) FILTER (
        WHERE ev.field_role = 'team_reference' AND ev.value_rank = 1
    ) AS selected_team_uid,
    max(ev.value_text) FILTER (
        WHERE ev.field_role = 'team_reference' AND ev.value_rank = 1
    ) AS selected_team_value_text,
    max(ev.source_value_count) FILTER (
        WHERE ev.field_role = 'team_reference' AND ev.value_rank = 1
    ) AS selected_team_value_count,
    CASE
        WHEN max(ev.value_number) FILTER (
            WHERE ev.field_role = 'quantity' AND ev.value_rank = 1
        ) IS NULL THEN 'missing_quantity'
        ELSE 'parsed'
    END AS quantity_parse_status
FROM amdd_hf_holder_active_event ae
LEFT JOIN amdd_hf_holder_event_value_profile ev
    ON ev.event_id = ae.event_id
GROUP BY
    ae.candidate_lane,
    ae.candidate_stock_effect,
    ae.first_slice_candidate,
    ae.source_quantity_context_candidate,
    ae.activity_uid,
    ae.activity_code,
    ae.template_uid,
    ae.template_code,
    ae.submission_uid,
    ae.submission_status,
    ae.submission_created_date,
    ae.submission_last_modified_date,
    ae.template_version_uid,
    ae.template_version_no,
    ae.assignment_uid,
    ae.assignment_target_org_unit_uid,
    ae.assignment_target_org_unit_code,
    ae.assignment_target_org_unit_name,
    ae.assignment_target_org_unit_level,
    ae.submitting_team_uid,
    ae.submitting_team_code,
    ae.submitting_team_name,
    ae.observed_org_unit_uid,
    ae.observed_org_unit_code,
    ae.observed_org_unit_name,
    ae.observed_org_unit_level,
    ae.assignment_wh_org_unit_uid,
    ae.team_wh_org_unit_uid,
    ae.event_id,
    ae.parent_event_id,
    ae.event_type,
    ae.event_created_at,
    ae.row_role;

CREATE INDEX amdd_hf_holder_observed_event_idx
    ON amdd_hf_holder_observed_event_profile (event_id);

\echo '0) Source schema placement'
SELECT
    table_schema,
    table_name
FROM information_schema.tables
WHERE (table_schema, table_name) IN (
    ('public', 'canonical_element'),
    ('public', 'canonical_element_config'),
    ('public', 'events'),
    ('public', 'tall_canonical'),
    ('analytics', 'canonical_element_config'),
    ('analytics', 'events'),
    ('analytics', 'tall_canonical')
)
ORDER BY table_schema, table_name;

\echo '1) AMDD template lane summary'
SELECT
    ts.candidate_lane,
    ts.candidate_stock_effect,
    ts.first_slice_candidate,
    ts.template_code,
    ts.template_uid,
    count(DISTINCT ds.submission_uid) AS active_submissions,
    count(DISTINCT ae.event_id) FILTER (WHERE ae.row_role = 'root')
        AS root_events,
    count(DISTINCT ae.event_id) FILTER (WHERE ae.row_role = 'detail')
        AS detail_events,
    count(DISTINCT tc.tall_id) AS tall_rows,
    count(DISTINCT fd.canonical_element_id)
        FILTER (WHERE fd.field_role = 'team_reference') AS team_field_count,
    count(DISTINCT fd.canonical_element_id)
        FILTER (WHERE fd.semantic_type = 'Repeat') AS repeat_field_count,
    count(DISTINCT fd.canonical_element_id)
        FILTER (WHERE fd.field_role = 'category') AS category_field_count,
    count(DISTINCT fd.canonical_element_id)
        FILTER (WHERE fd.field_role = 'quantity') AS quantity_field_count,
    count(DISTINCT fd.canonical_element_id)
        FILTER (WHERE fd.field_role = 'uom') AS uom_field_count,
    count(DISTINCT fd.canonical_element_id)
        FILTER (WHERE fd.field_role = 'stocktake_context')
        AS stocktake_context_field_count
FROM amdd_hf_holder_template_scope ts
LEFT JOIN amdd_hf_holder_active_submission ds
    ON ds.activity_uid = ts.activity_uid
   AND ds.template_uid = ts.template_uid
LEFT JOIN amdd_hf_holder_active_event ae
    ON ae.submission_uid = ds.submission_uid
LEFT JOIN public.tall_canonical tc
    ON tc.submission_uid = ds.submission_uid
   AND tc.activity_uid = ts.activity_uid
   AND tc.template_uid = ts.template_uid
LEFT JOIN amdd_hf_holder_field_dictionary fd
    ON fd.activity_uid = ts.activity_uid
   AND fd.template_uid = ts.template_uid
GROUP BY
    ts.candidate_lane,
    ts.candidate_stock_effect,
    ts.first_slice_candidate,
    ts.template_code,
    ts.template_uid
ORDER BY ts.first_slice_candidate DESC, ts.candidate_lane;

\echo '2) Candidate fields'
SELECT
    candidate_lane,
    template_code,
    field_role,
    canonical_element_id,
    safe_name,
    canonical_path,
    output_name,
    data_type,
    semantic_type,
    parent_repeat_path
FROM amdd_hf_holder_field_dictionary
WHERE field_role <> 'other'
ORDER BY
    candidate_lane,
    template_code,
    field_role,
    parent_repeat_path NULLS FIRST,
    canonical_path;

\echo '3) Active footprint and org-unit alignment by lane'
SELECT
    candidate_lane,
    template_code,
    count(DISTINCT submission_uid) AS active_submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT submitting_team_uid) AS submitting_teams,
    count(DISTINCT assignment_target_org_unit_uid) AS assignment_target_ous,
    count(DISTINCT observed_org_unit_uid) AS observed_ous,
    count(*) FILTER (
        WHERE assignment_target_org_unit_uid IS NOT DISTINCT FROM observed_org_unit_uid
    ) AS target_equals_observed_submissions,
    count(*) FILTER (WHERE assignment_target_org_unit_uid IS NULL)
        AS missing_assignment_target_submissions,
    string_agg(DISTINCT assignment_target_org_unit_level::text, ', ')
        AS target_levels,
    min(submission_created_date) AS first_submission_created,
    max(submission_created_date) AS last_submission_created
FROM amdd_hf_holder_active_submission
GROUP BY candidate_lane, template_code
ORDER BY candidate_lane, template_code;

\echo '4) Field value coverage by role'
SELECT
    candidate_lane,
    template_code,
    field_role,
    row_role,
    count(*) AS value_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT event_id) AS events,
    count(DISTINCT value_text) AS distinct_value_texts,
    count(DISTINCT value_ref_uid) AS distinct_value_refs,
    count(*) FILTER (WHERE source_value_count > 1) AS duplicate_role_values
FROM amdd_hf_holder_event_value_profile
GROUP BY candidate_lane, template_code, field_role, row_role
ORDER BY candidate_lane, template_code, field_role, row_role;

\echo '5) Detail category/quantity pair profile'
SELECT
    candidate_lane,
    template_code,
    source_quantity_context_candidate,
    count(*) FILTER (
        WHERE source_category_value IS NOT NULL
           OR source_quantity_raw_number IS NOT NULL
    ) AS detail_rows_with_category_or_quantity,
    count(*) FILTER (WHERE source_category_value IS NOT NULL)
        AS detail_rows_with_category,
    count(*) FILTER (WHERE source_quantity_raw_number IS NOT NULL)
        AS detail_rows_with_quantity,
    count(*) FILTER (
        WHERE source_category_value IS NOT NULL
          AND source_quantity_raw_number IS NOT NULL
    ) AS paired_category_quantity_rows,
    count(*) FILTER (WHERE quantity_parse_status <> 'parsed')
        AS nonparsed_quantity_rows,
    count(*) FILTER (WHERE COALESCE(category_value_count, 0) > 1)
        AS duplicate_category_value_rows,
    count(*) FILTER (WHERE COALESCE(quantity_value_count, 0) > 1)
        AS duplicate_quantity_value_rows,
    sum(source_quantity_raw_number) AS source_quantity_sum
FROM amdd_hf_holder_observed_event_profile
WHERE row_role = 'detail'
GROUP BY
    candidate_lane,
    template_code,
    source_quantity_context_candidate
ORDER BY candidate_lane, template_code;

\echo '6) Product bridge pressure'
SELECT
    o.candidate_lane,
    o.template_code,
    o.source_quantity_context_candidate,
    o.source_category_value,
    count(*) AS detail_rows,
    sum(o.source_quantity_raw_number) AS source_quantity_sum,
    count(*) FILTER (WHERE o.uom_value_text IS NOT NULL OR o.uom_value_ref_uid IS NOT NULL)
        AS explicit_uom_rows,
    CASE
        WHEN o.source_category_value IS NULL THEN 'missing_source_category'
        WHEN b.source_category_value IS NULL THEN 'unmapped_source_category'
        WHEN b.source_quantity_context IS NULL THEN 'unexpected_source_quantity_context'
        ELSE b.rule_status
    END AS bridge_match_status,
    b.product_key,
    b.product_family,
    b.base_unit_key,
    b.base_unit_multiplier,
    sum(o.source_quantity_raw_number * b.base_unit_multiplier)
        AS candidate_base_unit_quantity
FROM amdd_hf_holder_observed_event_profile o
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = 'datarun_public'
   AND b.source_category_value = o.source_category_value
   AND b.source_quantity_context = o.source_quantity_context_candidate
WHERE o.row_role = 'detail'
  AND (
      o.source_category_value IS NOT NULL
      OR o.source_quantity_raw_number IS NOT NULL
  )
GROUP BY
    o.candidate_lane,
    o.template_code,
    o.source_quantity_context_candidate,
    o.source_category_value,
    b.source_category_value,
    b.source_quantity_context,
    b.rule_status,
    b.product_key,
    b.product_family,
    b.base_unit_key,
    b.base_unit_multiplier
ORDER BY
    o.candidate_lane,
    o.source_category_value;

\echo '6b) Explicit UOM values'
SELECT
    candidate_lane,
    template_code,
    source_quantity_context_candidate,
    source_category_value,
    uom_value_text,
    uom_value_ref_uid,
    count(*) AS detail_rows,
    sum(source_quantity_raw_number) AS source_quantity_sum
FROM amdd_hf_holder_observed_event_profile
WHERE row_role = 'detail'
  AND (
      uom_value_text IS NOT NULL
      OR uom_value_ref_uid IS NOT NULL
  )
GROUP BY
    candidate_lane,
    template_code,
    source_quantity_context_candidate,
    source_category_value,
    uom_value_text,
    uom_value_ref_uid
ORDER BY
    candidate_lane,
    template_code,
    source_category_value,
    uom_value_text;

\echo '7) Holder context profile by lane'
SELECT
    s.candidate_lane,
    s.template_code,
    count(*) AS submissions,
    count(DISTINCT s.assignment_target_org_unit_uid) AS assignment_target_ous,
    count(DISTINCT s.observed_org_unit_uid) AS observed_ous,
    count(*) FILTER (
        WHERE COALESCE(tg.amdd_hfs_target_flag, false)
           OR COALESCE(og.amdd_hfs_target_flag, false)
    ) AS rows_with_amdd_hfs_target_signal,
    count(*) FILTER (
        WHERE COALESCE(tg.health_facilities_flag, false)
           OR COALESCE(og.health_facilities_flag, false)
    ) AS rows_with_health_facilities_signal,
    count(*) FILTER (
        WHERE COALESCE(tg.amdd_chv_target_flag, false)
           OR COALESCE(og.amdd_chv_target_flag, false)
    ) AS rows_with_amdd_chv_signal,
    count(*) FILTER (
        WHERE COALESCE(tg.malaria_unit_group_flag, false)
           OR COALESCE(og.malaria_unit_group_flag, false)
    ) AS rows_with_mu_group_signal,
    count(*) FILTER (
        WHERE COALESCE(s.assignment_target_org_unit_level, s.observed_org_unit_level) < 4
    ) AS rows_with_admin_level_signal,
    count(*) FILTER (
        WHERE s.assignment_target_org_unit_uid IS DISTINCT FROM s.observed_org_unit_uid
    ) AS target_observed_mismatch_rows,
    CASE
        WHEN s.candidate_lane = 'hf_holder_receipt'
            THEN 'hf_receiving_holder_candidate'
        WHEN s.candidate_lane = 'hf_holder_stocktake'
            THEN 'hf_stock_snapshot_holder_candidate'
        WHEN s.candidate_lane = 'hf_damaged_expired_destroyed'
            THEN 'hf_damaged_expired_destruction_candidate'
        WHEN s.candidate_lane LIKE 'team_store_%'
            THEN 'team_store_context_candidate'
        ELSE 'campaign_chain_point_context_candidate'
    END AS chain_point_role_candidate
FROM amdd_hf_holder_active_submission s
LEFT JOIN amdd_hf_holder_org_unit_group_profile tg
    ON tg.org_unit_uid = s.assignment_target_org_unit_uid
LEFT JOIN amdd_hf_holder_org_unit_group_profile og
    ON og.org_unit_uid = s.observed_org_unit_uid
GROUP BY
    s.candidate_lane,
    s.template_code,
    CASE
        WHEN s.candidate_lane = 'hf_holder_receipt'
            THEN 'hf_receiving_holder_candidate'
        WHEN s.candidate_lane = 'hf_holder_stocktake'
            THEN 'hf_stock_snapshot_holder_candidate'
        WHEN s.candidate_lane = 'hf_damaged_expired_destroyed'
            THEN 'hf_damaged_expired_destruction_candidate'
        WHEN s.candidate_lane LIKE 'team_store_%'
            THEN 'team_store_context_candidate'
        ELSE 'campaign_chain_point_context_candidate'
    END
ORDER BY s.candidate_lane, s.template_code;

\echo '8) Team/status profile'
WITH selected_team_event AS (
    SELECT
        o.candidate_lane,
        o.template_code,
        o.submission_uid,
        o.submitting_team_uid,
        o.selected_team_uid
    FROM amdd_hf_holder_observed_event_profile o
    WHERE o.selected_team_uid IS NOT NULL
),
selected_team_resolved AS (
    SELECT
        st.*,
        selected_team.id AS selected_team_id,
        selected_team.code AS selected_team_code,
        selected_team.activity_id AS selected_team_activity_id,
        manager_team.id AS submitting_team_id,
        manager_activity.uid AS submitting_team_activity_uid,
        selected_activity.uid AS selected_team_activity_uid,
        EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = manager_team.id
              AND tmt.managed_team_id = selected_team.id
        ) AS managed_team_link_flag,
        EXISTS (
            SELECT 1
            FROM public.assignment active_selected_assignment
            WHERE active_selected_assignment.team_id = selected_team.id
              AND active_selected_assignment.activity_id = selected_team.activity_id
              AND COALESCE(active_selected_assignment.deleted, false) = false
              AND active_selected_assignment.deleted_at IS NULL
        ) AS same_activity_assignment_flag
    FROM selected_team_event st
    LEFT JOIN public.team selected_team
        ON selected_team.uid = st.selected_team_uid
    LEFT JOIN public.team manager_team
        ON manager_team.uid = st.submitting_team_uid
    LEFT JOIN public.activity manager_activity
        ON manager_activity.id = manager_team.activity_id
    LEFT JOIN public.activity selected_activity
        ON selected_activity.id = selected_team.activity_id
)
SELECT
    s.candidate_lane,
    s.template_code,
    count(DISTINCT s.submission_uid) AS active_submissions,
    count(DISTINCT s.submitting_team_uid) AS submitting_teams,
    count(DISTINCT st.selected_team_uid) AS selected_teams,
    count(DISTINCT st.submission_uid) AS submissions_with_selected_team,
    count(DISTINCT st.submission_uid) FILTER (
        WHERE st.selected_team_id IS NULL
    ) AS submissions_with_unresolved_selected_team,
    count(DISTINCT st.submission_uid) FILTER (
        WHERE st.managed_team_link_flag
    ) AS submissions_with_managed_team_link,
    count(DISTINCT st.submission_uid) FILTER (
        WHERE st.same_activity_assignment_flag
    ) AS submissions_with_selected_team_active_assignment,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE s.assignment_wh_org_unit_uid IS NOT NULL
    ) AS submissions_with_assignment_wh_org_unit_uid,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE s.team_wh_org_unit_uid IS NOT NULL
    ) AS submissions_with_team_wh_org_unit_uid,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE s.assignment_wh_org_unit_uid IS NOT NULL
          AND s.assignment_wh_org_unit_uid = s.observed_org_unit_uid
    ) AS assignment_wh_org_unit_matches_observed,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE s.team_wh_org_unit_uid IS NOT NULL
          AND s.team_wh_org_unit_uid = s.observed_org_unit_uid
    ) AS team_wh_org_unit_matches_observed
FROM amdd_hf_holder_active_submission s
LEFT JOIN selected_team_resolved st
    ON st.submission_uid = s.submission_uid
GROUP BY s.candidate_lane, s.template_code
ORDER BY s.candidate_lane, s.template_code;

\echo '9) Routine negative baseline for later interface only'
SELECT
    product_key,
    count(*) AS negative_rows,
    count(DISTINCT target_hf_code) AS target_hfs,
    min(business_month) AS min_business_month,
    max(business_month) AS max_business_month,
    sum(inferred_consumption_base_unit_quantity)
        AS negative_inferred_quantity_sum
FROM supply_work.supply_routine_inventory_period_inference
WHERE negative_inference_flag
GROUP BY product_key
ORDER BY product_key;

\echo '10) First-scope decision inputs'
WITH lane_health AS (
    SELECT
        o.candidate_lane,
        o.template_code,
        o.first_slice_candidate,
        count(*) FILTER (
            WHERE o.row_role = 'detail'
              AND (
                  o.source_category_value IS NOT NULL
                  OR o.source_quantity_raw_number IS NOT NULL
              )
        ) AS detail_rows_with_category_or_quantity,
        count(*) FILTER (
            WHERE o.row_role = 'detail'
              AND o.source_category_value IS NOT NULL
              AND o.source_quantity_raw_number IS NOT NULL
        ) AS paired_detail_rows,
        count(*) FILTER (
            WHERE o.row_role = 'detail'
              AND o.quantity_parse_status <> 'parsed'
              AND (
                  o.source_category_value IS NOT NULL
                  OR o.source_quantity_raw_text IS NOT NULL
              )
        ) AS nonparsed_quantity_rows,
        count(*) FILTER (
            WHERE o.row_role = 'detail'
              AND (
                  COALESCE(o.category_value_count, 0) > 1
                  OR COALESCE(o.quantity_value_count, 0) > 1
              )
        ) AS duplicate_source_value_rows,
        count(*) FILTER (
            WHERE o.row_role = 'detail'
              AND o.uom_value_text IS NOT NULL
        ) AS explicit_uom_rows,
        count(DISTINCT o.submission_uid) AS submissions
    FROM amdd_hf_holder_observed_event_profile o
    GROUP BY
        o.candidate_lane,
        o.template_code,
        o.first_slice_candidate
),
product_gap AS (
    SELECT
        o.candidate_lane,
        o.template_code,
        count(*) FILTER (
            WHERE o.row_role = 'detail'
              AND o.source_category_value IS NOT NULL
              AND b.source_category_value IS NULL
        ) AS unmapped_category_rows
    FROM amdd_hf_holder_observed_event_profile o
    LEFT JOIN supply_work.supply_product_unit_bridge b
        ON b.source_system = 'datarun_public'
       AND b.source_category_value = o.source_category_value
       AND b.source_quantity_context = o.source_quantity_context_candidate
    GROUP BY o.candidate_lane, o.template_code
)
SELECT
    lh.candidate_lane,
    lh.template_code,
    lh.first_slice_candidate,
    lh.submissions,
    lh.detail_rows_with_category_or_quantity,
    lh.paired_detail_rows,
    lh.nonparsed_quantity_rows,
    lh.duplicate_source_value_rows,
    lh.explicit_uom_rows,
    COALESCE(pg.unmapped_category_rows, 0) AS unmapped_category_rows,
    CASE
        WHEN lh.detail_rows_with_category_or_quantity = 0 THEN 'no_detail_quantity_rows'
        WHEN lh.nonparsed_quantity_rows > 0 THEN 'requires_quantity_review'
        WHEN lh.duplicate_source_value_rows > 0 THEN 'requires_duplicate_review'
        WHEN COALESCE(pg.unmapped_category_rows, 0) > 0 THEN 'requires_product_bridge_review'
        WHEN lh.candidate_lane = 'hf_holder_receipt' THEN 'first_slice_candidate'
        WHEN lh.candidate_lane = 'hf_holder_stocktake' THEN 'profile_before_include'
        WHEN lh.candidate_lane = 'hf_damaged_expired_destroyed' THEN 'separate_destroyed_stock_context'
        ELSE 'context_not_first_hf_holder_slice'
    END AS first_scope_decision_signal
FROM lane_health lh
LEFT JOIN product_gap pg
    ON pg.candidate_lane = lh.candidate_lane
   AND pg.template_code = lh.template_code
ORDER BY
    lh.first_slice_candidate DESC,
    lh.candidate_lane,
    lh.template_code;
