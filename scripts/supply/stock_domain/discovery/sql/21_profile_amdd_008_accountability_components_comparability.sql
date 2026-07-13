-- AMDD-008: accountability components and comparability.
--
-- This profile consumes only the raw source/lineage columns of the current
-- five-lane observed-detail adapter after proving exact event conservation.
-- Holder, party, unit, aggregation, observation, and comparison semantics are
-- reconstructed from ADR-011 through ADR-014. Current Task35 output is
-- compared only after the independent component matrices are built.
--
-- It does not use properties_map, _airbyte_* columns, transformed event time,
-- parked middle-chain forms, or submission absence as zero/completeness.
-- All work tables are temporary and the transaction ends with ROLLBACK.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

CREATE TEMP TABLE amdd008_bundle_template (
    template_uid text PRIMARY KEY,
    template_code text NOT NULL
);

INSERT INTO amdd008_bundle_template VALUES
    ('z0xxGWenaov', 'hf_receipt_902'),
    ('m47cGQCkrKC', 'hf_return_904'),
    ('QBVcGxiko2q', 'wh_stocktake_901'),
    ('KyX2QVNHAy5', 'wh_team_receipt_902'),
    ('PBPpagrcHRm', 'wh_team_returns_904'),
    ('TL8aYAW2SkP', 'disbursement_invoice_903'),
    ('c8cIacTgINs', 'inbound_receipt_902'),
    ('liQui5RJ2Lh', 'stock_transfer_905');

CREATE TEMP TABLE amdd008_assignment_template AS
WITH assignment_form AS (
    SELECT
        act.uid AS activity_uid,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ou.uid AS org_unit_uid,
        team.uid AS assigned_team_uid,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        COALESCE(team.disabled, false) AS assigned_team_disabled,
        team.form_permissions,
        f.template_uid,
        bt.template_code
    FROM public.assignment ass
    JOIN public.activity act
        ON act.id = ass.activity_id
       AND act.uid = 'JD0PHjVL1r5'
    JOIN public.team team
        ON team.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
    JOIN amdd008_bundle_template bt
        ON bt.template_uid = f.template_uid
), permission AS (
    SELECT
        af.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(af.form_permissions, '')::jsonb, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = af.template_uid
              AND COALESCE(
                    fp.form_permission -> 'permissions', '[]'::jsonb
                  ) ? 'ADD_SUBMISSIONS'
        ) AS assigned_team_can_add
    FROM assignment_form af
)
SELECT
    p.*,
    NOT p.assignment_deleted
      AND p.assignment_deleted_at IS NULL
      AND NOT p.assigned_team_disabled
      AND p.assigned_team_can_add AS current_form_eligible
FROM permission p;

CREATE TEMP TABLE amdd008_assignment_context AS
WITH bundle AS (
    SELECT
        activity_uid,
        assignment_id,
        assignment_uid,
        org_unit_uid,
        assigned_team_uid,
        bool_or(current_form_eligible AND template_code = 'hf_receipt_902')
            AS current_hf_receipt,
        bool_or(current_form_eligible AND template_code = 'hf_return_904')
            AS current_hf_return,
        bool_or(current_form_eligible AND template_code = 'wh_stocktake_901')
            AS current_stocktake,
        bool_or(
            current_form_eligible AND template_code = 'wh_team_receipt_902'
        ) AS current_wh_team_receipt,
        bool_or(
            current_form_eligible AND template_code = 'wh_team_returns_904'
        ) AS current_wh_team_return,
        bool_or(
            current_form_eligible
            AND template_code IN (
                'disbursement_invoice_903',
                'inbound_receipt_902',
                'stock_transfer_905'
            )
        ) AS current_middle_chain
    FROM amdd008_assignment_template
    GROUP BY
        activity_uid, assignment_id, assignment_uid,
        org_unit_uid, assigned_team_uid
), classified AS (
    SELECT
        b.*,
        (b.current_hf_receipt OR b.current_hf_return)
            AS current_target_signature,
        (b.current_wh_team_receipt OR b.current_wh_team_return)
            AS current_store_signature
    FROM bundle b
)
SELECT
    c.*,
    CASE
        WHEN c.current_target_signature AND c.current_store_signature
            THEN 'target_and_store_bundle'
        WHEN c.current_target_signature THEN 'target_only_bundle'
        WHEN c.current_store_signature THEN 'store_only_bundle'
        WHEN c.current_middle_chain THEN 'middle_chain_only_bundle'
        WHEN c.current_stocktake THEN 'stocktake_only_unresolved_bundle'
        ELSE 'no_current_scoped_eligibility'
    END AS current_holder_context,
    CASE
        WHEN c.current_target_signature AND NOT c.current_store_signature
            THEN 'target_holder'
        WHEN c.current_store_signature AND NOT c.current_target_signature
            THEN 'store_point'
        ELSE 'unresolved_holder_role'
    END AS stocktake_holder_role,
    CASE
        WHEN c.current_target_signature AND NOT c.current_store_signature
            THEN concat_ws('|', c.activity_uid, 'target_holder', c.org_unit_uid)
        WHEN c.current_store_signature AND NOT c.current_target_signature
            THEN concat_ws(
                '|', c.activity_uid, 'store_point', c.org_unit_uid,
                c.assigned_team_uid
            )
    END AS stocktake_holder_context_key
FROM classified c;

CREATE UNIQUE INDEX amdd008_assignment_context_uid_idx
    ON amdd008_assignment_context (assignment_uid);

-- The current observed-detail object is used only as a source adapter. The
-- technical checks below prove that it contains one row for every active
-- detail event in the five normal AMDD lanes. None of its semantic status,
-- product conversion, holder classification, or transformed timing fields is
-- consumed below.
CREATE TEMP TABLE amdd008_raw_detail AS
SELECT
    d.activity_uid::text,
    d.template_uid::text,
    d.template_code::text,
    d.template_version_no,
    d.submission_uid::text,
    d.assignment_uid::text,
    d.submitting_team_uid::text,
    d.observed_org_unit_uid::text,
    d.event_id::text,
    d.source_category_value,
    d.quantity_raw,
    d.expiry_date_text,
    d.source_business_date_text,
    d.selected_team_uids,
    d.submission_created_date,
    d.submission_last_modified_date,
    ac.org_unit_uid AS assignment_org_unit_uid,
    ac.assigned_team_uid,
    ac.current_holder_context,
    ac.stocktake_holder_role,
    ac.stocktake_holder_context_key,
    CASE
        WHEN d.source_business_date_text ~ '^\d{4}-\d{2}-\d{2}$'
            THEN d.source_business_date_text::date
    END AS movement_or_observation_date
FROM supply_work.supply_amdd_campaign_observed_detail d
LEFT JOIN amdd008_assignment_context ac
    ON ac.assignment_uid = d.assignment_uid
WHERE d.activity_uid = 'JD0PHjVL1r5'
  AND d.template_code IN (
      'hf_receipt_902',
      'hf_return_904',
      'wh_stocktake_901',
      'wh_team_receipt_902',
      'wh_team_returns_904'
  );

CREATE UNIQUE INDEX amdd008_raw_detail_event_idx
    ON amdd008_raw_detail (event_id);

CREATE TEMP TABLE amdd008_normalized_detail AS
WITH product_mapped AS (
    SELECT
        r.*,
        CASE r.source_category_value
            WHEN 'MRDT25' THEN 'mrdt'
            WHEN 'MRDT' THEN 'mrdt'
            WHEN 'DRDT10' THEN 'drdt'
            WHEN 'DRDT' THEN 'drdt'
            WHEN 'DRDT25' THEN 'drdt'
            WHEN 'ACT20' THEN 'act20'
            WHEN 'ACT40' THEN 'act40'
            WHEN 'ACT60' THEN 'act60'
            WHEN 'ACT80' THEN 'act80'
            WHEN 'ARTINJ' THEN 'artesunate_injection'
            WHEN 'ARTSUPP' THEN 'artesunate_suppository'
            WHEN 'PMQ15MGTape10Tablets' THEN 'primaquine_15mg'
            WHEN 'PMQTape10Tablets' THEN 'primaquine_7_5mg'
            WHEN 'PMQ' THEN 'primaquine_unresolved_strength'
        END AS product_key,
        CASE r.source_category_value
            WHEN 'MRDT25' THEN 'cassette'
            WHEN 'MRDT' THEN 'cassette'
            WHEN 'DRDT10' THEN 'cassette'
            WHEN 'DRDT' THEN 'cassette'
            WHEN 'ACT20' THEN 'course'
            WHEN 'ACT40' THEN 'course'
            WHEN 'ACT60' THEN 'course'
            WHEN 'ACT80' THEN 'course'
            WHEN 'ARTINJ' THEN 'ampoule'
            WHEN 'ARTSUPP' THEN 'suppository'
        END AS accepted_base_unit_key,
        CASE r.source_category_value
            WHEN 'MRDT25' THEN 25::numeric
            WHEN 'MRDT' THEN 1::numeric
            WHEN 'DRDT10' THEN 10::numeric
            WHEN 'DRDT' THEN 1::numeric
            WHEN 'ACT20' THEN 1::numeric
            WHEN 'ACT40' THEN 1::numeric
            WHEN 'ACT60' THEN 1::numeric
            WHEN 'ACT80' THEN 1::numeric
            WHEN 'ARTINJ' THEN 1::numeric
            WHEN 'ARTSUPP' THEN 1::numeric
        END AS accepted_base_unit_multiplier,
        CASE
            WHEN r.source_category_value IN (
                'PMQ15MGTape10Tablets', 'PMQTape10Tablets', 'PMQ'
            ) THEN 'primaquine_unit_unresolved'
            WHEN r.source_category_value = 'DRDT25'
                THEN 'drdt25_unit_unresolved'
            WHEN r.source_category_value IN (
                'MRDT25', 'MRDT', 'DRDT10', 'DRDT',
                'ACT20', 'ACT40', 'ACT60', 'ACT80',
                'ARTINJ', 'ARTSUPP'
            ) THEN 'unit_effect_ready'
            ELSE 'product_unresolved'
        END AS unit_readiness_status
    FROM amdd008_raw_detail r
), party_mapped AS (
    SELECT
        p.*,
        CASE p.template_code
            WHEN 'hf_receipt_902' THEN 'target_delivery'
            WHEN 'hf_return_904' THEN 'target_damaged_expired_removal'
            WHEN 'wh_team_receipt_902' THEN 'store_issue_to_team'
            WHEN 'wh_team_returns_904' THEN 'team_return_to_store'
            WHEN 'wh_stocktake_901' THEN 'stock_observation'
        END AS component_role,
        CASE p.template_code
            WHEN 'hf_receipt_902' THEN 'distribution_team'
            WHEN 'hf_return_904' THEN 'target_holder'
            WHEN 'wh_team_receipt_902' THEN 'store_point'
            WHEN 'wh_team_returns_904' THEN 'distribution_team'
        END AS source_party_role,
        CASE p.template_code
            WHEN 'hf_receipt_902' THEN p.submitting_team_uid
            WHEN 'hf_return_904' THEN p.observed_org_unit_uid
            WHEN 'wh_team_receipt_902' THEN p.assignment_org_unit_uid
            WHEN 'wh_team_returns_904' THEN p.selected_team_uids
        END AS source_party_uid,
        CASE p.template_code
            WHEN 'wh_team_receipt_902' THEN p.assigned_team_uid
        END AS source_party_team_uid,
        CASE p.template_code
            WHEN 'hf_receipt_902' THEN concat_ws(
                '|', p.activity_uid, 'distribution_team',
                p.submitting_team_uid
            )
            WHEN 'hf_return_904' THEN concat_ws(
                '|', p.activity_uid, 'target_holder',
                p.observed_org_unit_uid
            )
            WHEN 'wh_team_receipt_902' THEN concat_ws(
                '|', p.activity_uid, 'store_point',
                p.assignment_org_unit_uid, p.assigned_team_uid
            )
            WHEN 'wh_team_returns_904' THEN concat_ws(
                '|', p.activity_uid, 'distribution_team',
                p.selected_team_uids
            )
        END AS source_context_key,
        CASE p.template_code
            WHEN 'hf_receipt_902' THEN 'target_holder'
            WHEN 'hf_return_904' THEN 'damaged_expired_sink'
            WHEN 'wh_team_receipt_902' THEN 'distribution_team'
            WHEN 'wh_team_returns_904' THEN 'store_point'
        END AS destination_party_role,
        CASE p.template_code
            WHEN 'hf_receipt_902' THEN p.observed_org_unit_uid
            WHEN 'hf_return_904' THEN 'damaged_expired'
            WHEN 'wh_team_receipt_902' THEN p.selected_team_uids
            WHEN 'wh_team_returns_904' THEN p.assignment_org_unit_uid
        END AS destination_party_uid,
        CASE p.template_code
            WHEN 'wh_team_returns_904' THEN p.assigned_team_uid
        END AS destination_party_team_uid,
        CASE p.template_code
            WHEN 'hf_receipt_902' THEN concat_ws(
                '|', p.activity_uid, 'target_holder',
                p.observed_org_unit_uid
            )
            WHEN 'hf_return_904' THEN concat_ws(
                '|', p.activity_uid, 'damaged_expired_sink'
            )
            WHEN 'wh_team_receipt_902' THEN concat_ws(
                '|', p.activity_uid, 'distribution_team',
                p.selected_team_uids
            )
            WHEN 'wh_team_returns_904' THEN concat_ws(
                '|', p.activity_uid, 'store_point',
                p.assignment_org_unit_uid, p.assigned_team_uid
            )
        END AS destination_context_key,
        CASE
            WHEN p.template_code = 'wh_stocktake_901'
                THEN p.stocktake_holder_role
        END AS observation_holder_role,
        CASE
            WHEN p.template_code = 'wh_stocktake_901'
                THEN p.assignment_org_unit_uid
        END AS observation_holder_uid,
        CASE
            WHEN p.template_code = 'wh_stocktake_901'
             AND p.stocktake_holder_role = 'store_point'
                THEN p.assigned_team_uid
        END AS observation_holder_team_uid,
        CASE
            WHEN p.template_code = 'wh_stocktake_901'
                THEN p.stocktake_holder_context_key
        END AS observation_holder_context_key
    FROM product_mapped p
)
SELECT
    p.*,
    p.quantity_raw * p.accepted_base_unit_multiplier
        AS accepted_base_unit_quantity,
    COALESCE(
        p.accepted_base_unit_key,
        concat('unresolved:', p.source_category_value)
    ) AS comparison_unit_key
FROM party_mapped p;

CREATE UNIQUE INDEX amdd008_normalized_detail_event_idx
    ON amdd008_normalized_detail (event_id);

CREATE TEMP TABLE amdd008_submission_component AS
WITH grouped AS (
    SELECT
        activity_uid,
        component_role,
        submission_uid,
        source_party_role,
        source_party_uid,
        source_party_team_uid,
        source_context_key,
        destination_party_role,
        destination_party_uid,
        destination_party_team_uid,
        destination_context_key,
        observation_holder_role,
        observation_holder_uid,
        observation_holder_team_uid,
        observation_holder_context_key,
        product_key,
        accepted_base_unit_key,
        comparison_unit_key,
        movement_or_observation_date,
        min(unit_readiness_status) AS min_unit_readiness_status,
        count(*) AS detail_rows,
        count(DISTINCT source_category_value) AS source_category_count,
        count(DISTINCT accepted_base_unit_quantity)
            AS distinct_base_quantities,
        count(*) FILTER (WHERE expiry_date_text IS NOT NULL)
            AS rows_with_expiry,
        min(accepted_base_unit_quantity) AS min_base_quantity,
        sum(accepted_base_unit_quantity) AS sum_base_quantity,
        array_agg(event_id ORDER BY event_id) AS source_event_ids
    FROM amdd008_normalized_detail
    GROUP BY
        activity_uid, component_role, submission_uid,
        source_party_role, source_party_uid, source_party_team_uid,
        source_context_key, destination_party_role, destination_party_uid,
        destination_party_team_uid, destination_context_key,
        observation_holder_role, observation_holder_uid,
        observation_holder_team_uid, observation_holder_context_key,
        product_key, accepted_base_unit_key, comparison_unit_key,
        movement_or_observation_date
)
SELECT
    g.*,
    CASE
        WHEN g.accepted_base_unit_key IS NULL
            THEN 'unit_unresolved'
        WHEN g.component_role = 'stock_observation'
         AND g.detail_rows = 1
            THEN 'observation_candidate'
        WHEN g.component_role = 'stock_observation'
         AND g.distinct_base_quantities = 1
            THEN 'observation_candidate_duplicate_warning'
        WHEN g.component_role = 'stock_observation'
            THEN 'observation_differing_repeat_review'
        WHEN g.component_role = 'target_damaged_expired_removal'
         AND g.rows_with_expiry = g.detail_rows
            THEN 'movement_additive_expiry_subgrain'
        WHEN g.detail_rows = 1
            THEN 'movement_single_detail'
        ELSE 'movement_repeated_without_additive_subgrain_review'
    END AS component_quantity_status,
    CASE
        WHEN g.accepted_base_unit_key IS NULL THEN NULL
        WHEN g.component_role = 'stock_observation'
         AND g.distinct_base_quantities = 1
            THEN g.min_base_quantity
        WHEN g.component_role = 'target_damaged_expired_removal'
         AND g.rows_with_expiry = g.detail_rows
            THEN g.sum_base_quantity
        WHEN g.component_role <> 'stock_observation'
         AND g.detail_rows = 1
            THEN g.min_base_quantity
    END AS accepted_component_quantity
FROM grouped g;

CREATE INDEX amdd008_submission_component_role_idx
    ON amdd008_submission_component (component_role, product_key);

CREATE TEMP TABLE amdd008_movement_component AS
SELECT
    activity_uid,
    component_role,
    source_party_role,
    source_party_uid,
    source_party_team_uid,
    source_context_key,
    destination_party_role,
    destination_party_uid,
    destination_party_team_uid,
    destination_context_key,
    product_key,
    accepted_base_unit_key,
    count(*) AS submission_product_groups,
    sum(detail_rows) AS detail_rows,
    count(*) FILTER (
        WHERE component_quantity_status IN (
            'movement_single_detail',
            'movement_additive_expiry_subgrain'
        )
    ) AS comparable_groups,
    count(*) FILTER (
        WHERE component_quantity_status NOT IN (
            'movement_single_detail',
            'movement_additive_expiry_subgrain'
        )
    ) AS review_groups,
    sum(accepted_component_quantity) FILTER (
        WHERE component_quantity_status IN (
            'movement_single_detail',
            'movement_additive_expiry_subgrain'
        )
    ) AS comparable_subset_quantity,
    CASE
        WHEN count(*) FILTER (
            WHERE component_quantity_status NOT IN (
                'movement_single_detail',
                'movement_additive_expiry_subgrain'
            )
        ) = 0
            THEN sum(accepted_component_quantity)
    END AS accepted_component_quantity,
    CASE
        WHEN count(*) FILTER (
            WHERE component_quantity_status NOT IN (
                'movement_single_detail',
                'movement_additive_expiry_subgrain'
            )
        ) = 0 THEN 'component_quantity_comparable'
        ELSE 'component_quantity_review_required'
    END AS component_comparability_status
FROM amdd008_submission_component
WHERE component_role <> 'stock_observation'
GROUP BY
    activity_uid, component_role,
    source_party_role, source_party_uid, source_party_team_uid,
    source_context_key, destination_party_role, destination_party_uid,
    destination_party_team_uid, destination_context_key,
    product_key, accepted_base_unit_key;

CREATE TEMP TABLE amdd008_observation_cell AS
WITH observation_group AS (
    SELECT *
    FROM amdd008_submission_component
    WHERE component_role = 'stock_observation'
      AND accepted_base_unit_key IS NOT NULL
), cell AS (
    SELECT
        activity_uid,
        observation_holder_role,
        observation_holder_uid,
        observation_holder_team_uid,
        observation_holder_context_key,
        product_key,
        accepted_base_unit_key,
        count(*) AS submission_candidates,
        count(*) FILTER (
            WHERE component_quantity_status IN (
                'observation_candidate',
                'observation_candidate_duplicate_warning'
            )
        ) AS logical_candidates,
        count(*) FILTER (
            WHERE component_quantity_status =
                'observation_differing_repeat_review'
        ) AS review_candidates,
        count(DISTINCT movement_or_observation_date)
            AS distinct_observation_dates,
        max(movement_or_observation_date) AS latest_observation_date
    FROM observation_group
    GROUP BY
        activity_uid, observation_holder_role, observation_holder_uid,
        observation_holder_team_uid, observation_holder_context_key,
        product_key, accepted_base_unit_key
), latest AS (
    SELECT
        c.*,
        count(*) FILTER (
            WHERE g.movement_or_observation_date = c.latest_observation_date
              AND g.component_quantity_status IN (
                  'observation_candidate',
                  'observation_candidate_duplicate_warning'
              )
        ) AS latest_logical_candidates,
        count(*) FILTER (
            WHERE g.movement_or_observation_date = c.latest_observation_date
              AND g.component_quantity_status =
                  'observation_differing_repeat_review'
        ) AS latest_review_candidates,
        count(DISTINCT g.accepted_component_quantity) FILTER (
            WHERE g.movement_or_observation_date = c.latest_observation_date
              AND g.component_quantity_status IN (
                  'observation_candidate',
                  'observation_candidate_duplicate_warning'
              )
        ) AS latest_distinct_quantities,
        min(g.accepted_component_quantity) FILTER (
            WHERE g.movement_or_observation_date = c.latest_observation_date
              AND g.component_quantity_status IN (
                  'observation_candidate',
                  'observation_candidate_duplicate_warning'
              )
        ) AS latest_one_quantity
    FROM cell c
    JOIN observation_group g
        ON g.activity_uid = c.activity_uid
       AND g.observation_holder_context_key =
            c.observation_holder_context_key
       AND g.product_key = c.product_key
       AND g.accepted_base_unit_key = c.accepted_base_unit_key
    GROUP BY
        c.activity_uid, c.observation_holder_role,
        c.observation_holder_uid, c.observation_holder_team_uid,
        c.observation_holder_context_key, c.product_key,
        c.accepted_base_unit_key, c.submission_candidates,
        c.logical_candidates, c.review_candidates,
        c.distinct_observation_dates, c.latest_observation_date
)
SELECT
    l.*,
    CASE
        WHEN l.latest_review_candidates = 0
         AND l.latest_logical_candidates > 0
         AND l.latest_distinct_quantities = 1
            THEN l.latest_one_quantity
    END AS latest_reported_observation_quantity,
    CASE
        WHEN l.latest_review_candidates > 0
            THEN 'latest_observation_review_required'
        WHEN l.latest_logical_candidates = 0
            THEN 'no_latest_logical_candidate'
        WHEN l.latest_distinct_quantities > 1
            THEN 'latest_same_date_quantity_conflict'
        WHEN l.review_candidates > 0
          OR l.logical_candidates > 1
            THEN 'latest_reported_available_with_competing_evidence'
        ELSE 'latest_reported_available'
    END AS latest_reported_status
FROM latest l;

CREATE UNIQUE INDEX amdd008_observation_cell_idx
    ON amdd008_observation_cell (
        observation_holder_context_key,
        product_key,
        accepted_base_unit_key
    );

CREATE TEMP TABLE amdd008_party_movement_component AS
WITH party_source AS (
    SELECT
        activity_uid,
        'target_holder'::text AS accountability_lane,
        destination_context_key AS accountability_context_key,
        destination_party_uid AS accountability_party_uid,
        NULL::text AS accountability_party_team_uid,
        product_key,
        accepted_base_unit_key,
        'delivered_to_target'::text AS component_name,
        component_comparability_status,
        accepted_component_quantity
    FROM amdd008_movement_component
    WHERE component_role = 'target_delivery'

    UNION ALL

    SELECT
        activity_uid,
        'target_holder',
        source_context_key,
        source_party_uid,
        NULL::text,
        product_key,
        accepted_base_unit_key,
        'damaged_expired_removed',
        component_comparability_status,
        accepted_component_quantity
    FROM amdd008_movement_component
    WHERE component_role = 'target_damaged_expired_removal'

    UNION ALL

    SELECT
        activity_uid,
        'distribution_team',
        destination_context_key,
        destination_party_uid,
        NULL::text,
        product_key,
        accepted_base_unit_key,
        'issued_to_team',
        component_comparability_status,
        accepted_component_quantity
    FROM amdd008_movement_component
    WHERE component_role = 'store_issue_to_team'

    UNION ALL

    SELECT
        activity_uid,
        'distribution_team',
        source_context_key,
        source_party_uid,
        NULL::text,
        product_key,
        accepted_base_unit_key,
        'delivered_by_team',
        component_comparability_status,
        accepted_component_quantity
    FROM amdd008_movement_component
    WHERE component_role = 'target_delivery'

    UNION ALL

    SELECT
        activity_uid,
        'distribution_team',
        source_context_key,
        source_party_uid,
        NULL::text,
        product_key,
        accepted_base_unit_key,
        'returned_from_team',
        component_comparability_status,
        accepted_component_quantity
    FROM amdd008_movement_component
    WHERE component_role = 'team_return_to_store'

    UNION ALL

    SELECT
        activity_uid,
        'store_point',
        source_context_key,
        source_party_uid,
        source_party_team_uid,
        product_key,
        accepted_base_unit_key,
        'issued_from_store',
        component_comparability_status,
        accepted_component_quantity
    FROM amdd008_movement_component
    WHERE component_role = 'store_issue_to_team'

    UNION ALL

    SELECT
        activity_uid,
        'store_point',
        destination_context_key,
        destination_party_uid,
        destination_party_team_uid,
        product_key,
        accepted_base_unit_key,
        'returned_to_store',
        component_comparability_status,
        accepted_component_quantity
    FROM amdd008_movement_component
    WHERE component_role = 'team_return_to_store'
)
SELECT
    activity_uid,
    accountability_lane,
    accountability_context_key,
    accountability_party_uid,
    accountability_party_team_uid,
    product_key,
    accepted_base_unit_key,
    component_name,
    count(*) AS edge_component_cells,
    count(*) FILTER (
        WHERE component_comparability_status =
            'component_quantity_review_required'
    ) AS review_edge_component_cells,
    CASE
        WHEN count(*) FILTER (
            WHERE component_comparability_status =
                'component_quantity_review_required'
        ) = 0
            THEN sum(accepted_component_quantity)
    END AS accepted_component_quantity
FROM party_source
WHERE accepted_base_unit_key IS NOT NULL
GROUP BY
    activity_uid, accountability_lane, accountability_context_key,
    accountability_party_uid, accountability_party_team_uid,
    product_key, accepted_base_unit_key, component_name;

CREATE TEMP TABLE amdd008_target_matrix AS
WITH grain AS (
    SELECT
        activity_uid,
        accountability_context_key,
        accountability_party_uid,
        product_key,
        accepted_base_unit_key
    FROM amdd008_party_movement_component
    WHERE accountability_lane = 'target_holder'
    UNION
    SELECT
        activity_uid,
        observation_holder_context_key,
        observation_holder_uid,
        product_key,
        accepted_base_unit_key
    FROM amdd008_observation_cell
    WHERE observation_holder_role = 'target_holder'
)
SELECT
    g.*,
    d.accepted_component_quantity AS delivered_quantity,
    r.accepted_component_quantity AS damaged_expired_removed_quantity,
    o.latest_reported_observation_quantity,
    (d.component_name IS NOT NULL) AS delivery_observed,
    (r.component_name IS NOT NULL) AS removal_observed,
    (o.observation_holder_context_key IS NOT NULL) AS observation_present,
    COALESCE(d.review_edge_component_cells, 0)
      + COALESCE(r.review_edge_component_cells, 0) AS movement_review_cells,
    o.latest_reported_status,
    concat_ws(
        '+',
        CASE WHEN d.component_name IS NOT NULL THEN 'delivery' END,
        CASE WHEN r.component_name IS NOT NULL THEN 'removal' END,
        CASE WHEN o.observation_holder_context_key IS NOT NULL
            THEN 'observation' END
    ) AS observed_component_pattern
FROM grain g
LEFT JOIN amdd008_party_movement_component d
    ON d.accountability_lane = 'target_holder'
   AND d.component_name = 'delivered_to_target'
   AND d.accountability_context_key = g.accountability_context_key
   AND d.product_key = g.product_key
   AND d.accepted_base_unit_key = g.accepted_base_unit_key
LEFT JOIN amdd008_party_movement_component r
    ON r.accountability_lane = 'target_holder'
   AND r.component_name = 'damaged_expired_removed'
   AND r.accountability_context_key = g.accountability_context_key
   AND r.product_key = g.product_key
   AND r.accepted_base_unit_key = g.accepted_base_unit_key
LEFT JOIN amdd008_observation_cell o
    ON o.observation_holder_role = 'target_holder'
   AND o.observation_holder_context_key = g.accountability_context_key
   AND o.product_key = g.product_key
   AND o.accepted_base_unit_key = g.accepted_base_unit_key;

CREATE UNIQUE INDEX amdd008_target_matrix_idx
    ON amdd008_target_matrix (
        accountability_context_key, product_key, accepted_base_unit_key
    );

CREATE TEMP TABLE amdd008_team_matrix AS
WITH grain AS (
    SELECT DISTINCT
        activity_uid,
        accountability_context_key,
        accountability_party_uid,
        product_key,
        accepted_base_unit_key
    FROM amdd008_party_movement_component
    WHERE accountability_lane = 'distribution_team'
)
SELECT
    g.*,
    i.accepted_component_quantity AS issued_to_team_quantity,
    d.accepted_component_quantity AS delivered_by_team_quantity,
    r.accepted_component_quantity AS returned_from_team_quantity,
    (i.component_name IS NOT NULL) AS issue_observed,
    (d.component_name IS NOT NULL) AS delivery_observed,
    (r.component_name IS NOT NULL) AS return_observed,
    COALESCE(i.review_edge_component_cells, 0)
      + COALESCE(d.review_edge_component_cells, 0)
      + COALESCE(r.review_edge_component_cells, 0) AS review_component_cells,
    CASE
        WHEN i.component_name IS NOT NULL
         AND d.component_name IS NOT NULL
         AND r.component_name IS NOT NULL
         AND i.accepted_component_quantity IS NOT NULL
         AND d.accepted_component_quantity IS NOT NULL
         AND r.accepted_component_quantity IS NOT NULL
            THEN i.accepted_component_quantity
               - d.accepted_component_quantity
               - r.accepted_component_quantity
    END AS recorded_component_residual_quantity,
    CASE
        WHEN i.component_name IS NOT NULL
         AND d.component_name IS NOT NULL
         AND r.component_name IS NOT NULL
         AND i.accepted_component_quantity IS NOT NULL
         AND d.accepted_component_quantity IS NOT NULL
         AND r.accepted_component_quantity IS NOT NULL
            THEN 'three_observed_components_comparable'
        WHEN i.component_name IS NOT NULL
         AND d.component_name IS NOT NULL
         AND r.component_name IS NOT NULL
            THEN 'three_observed_components_review_required'
        ELSE 'observed_component_subset'
    END AS comparability_status,
    concat_ws(
        '+',
        CASE WHEN i.component_name IS NOT NULL THEN 'issue' END,
        CASE WHEN d.component_name IS NOT NULL THEN 'delivery' END,
        CASE WHEN r.component_name IS NOT NULL THEN 'return' END
    ) AS observed_component_pattern
FROM grain g
LEFT JOIN amdd008_party_movement_component i
    ON i.accountability_lane = 'distribution_team'
   AND i.component_name = 'issued_to_team'
   AND i.accountability_context_key = g.accountability_context_key
   AND i.product_key = g.product_key
   AND i.accepted_base_unit_key = g.accepted_base_unit_key
LEFT JOIN amdd008_party_movement_component d
    ON d.accountability_lane = 'distribution_team'
   AND d.component_name = 'delivered_by_team'
   AND d.accountability_context_key = g.accountability_context_key
   AND d.product_key = g.product_key
   AND d.accepted_base_unit_key = g.accepted_base_unit_key
LEFT JOIN amdd008_party_movement_component r
    ON r.accountability_lane = 'distribution_team'
   AND r.component_name = 'returned_from_team'
   AND r.accountability_context_key = g.accountability_context_key
   AND r.product_key = g.product_key
   AND r.accepted_base_unit_key = g.accepted_base_unit_key;

CREATE UNIQUE INDEX amdd008_team_matrix_idx
    ON amdd008_team_matrix (
        accountability_context_key, product_key, accepted_base_unit_key
    );

CREATE TEMP TABLE amdd008_store_matrix AS
WITH grain AS (
    SELECT
        activity_uid,
        accountability_context_key,
        accountability_party_uid,
        accountability_party_team_uid,
        product_key,
        accepted_base_unit_key
    FROM amdd008_party_movement_component
    WHERE accountability_lane = 'store_point'
    UNION
    SELECT
        activity_uid,
        observation_holder_context_key,
        observation_holder_uid,
        observation_holder_team_uid,
        product_key,
        accepted_base_unit_key
    FROM amdd008_observation_cell
    WHERE observation_holder_role = 'store_point'
)
SELECT
    g.*,
    i.accepted_component_quantity AS issued_from_store_quantity,
    r.accepted_component_quantity AS returned_to_store_quantity,
    o.latest_reported_observation_quantity,
    (i.component_name IS NOT NULL) AS issue_observed,
    (r.component_name IS NOT NULL) AS return_observed,
    (o.observation_holder_context_key IS NOT NULL) AS observation_present,
    COALESCE(i.review_edge_component_cells, 0)
      + COALESCE(r.review_edge_component_cells, 0) AS review_component_cells,
    CASE
        WHEN i.component_name IS NOT NULL
         AND r.component_name IS NOT NULL
         AND i.accepted_component_quantity IS NOT NULL
         AND r.accepted_component_quantity IS NOT NULL
            THEN i.accepted_component_quantity
               - r.accepted_component_quantity
    END AS recorded_net_team_outflow_quantity,
    CASE
        WHEN i.component_name IS NOT NULL
         AND r.component_name IS NOT NULL
         AND i.accepted_component_quantity IS NOT NULL
         AND r.accepted_component_quantity IS NOT NULL
            THEN 'issue_and_return_comparable'
        WHEN i.component_name IS NOT NULL
         AND r.component_name IS NOT NULL
            THEN 'issue_and_return_review_required'
        ELSE 'observed_component_subset'
    END AS movement_comparability_status,
    o.latest_reported_status,
    concat_ws(
        '+',
        CASE WHEN i.component_name IS NOT NULL THEN 'issue' END,
        CASE WHEN r.component_name IS NOT NULL THEN 'return' END,
        CASE WHEN o.observation_holder_context_key IS NOT NULL
            THEN 'observation' END
    ) AS observed_component_pattern
FROM grain g
LEFT JOIN amdd008_party_movement_component i
    ON i.accountability_lane = 'store_point'
   AND i.component_name = 'issued_from_store'
   AND i.accountability_context_key = g.accountability_context_key
   AND i.product_key = g.product_key
   AND i.accepted_base_unit_key = g.accepted_base_unit_key
LEFT JOIN amdd008_party_movement_component r
    ON r.accountability_lane = 'store_point'
   AND r.component_name = 'returned_to_store'
   AND r.accountability_context_key = g.accountability_context_key
   AND r.product_key = g.product_key
   AND r.accepted_base_unit_key = g.accepted_base_unit_key
LEFT JOIN amdd008_observation_cell o
    ON o.observation_holder_role = 'store_point'
   AND o.observation_holder_context_key = g.accountability_context_key
   AND o.product_key = g.product_key
   AND o.accepted_base_unit_key = g.accepted_base_unit_key;

CREATE UNIQUE INDEX amdd008_store_matrix_idx
    ON amdd008_store_matrix (
        accountability_context_key, product_key, accepted_base_unit_key
    );

\echo 'AMDD008-00 source watermark and bounded profile identity'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    current_setting('TimeZone') AS session_timezone,
    transaction_timestamp() AS profile_transaction_time,
    min(submission_created_date) AS source_submission_created_min,
    max(submission_created_date) AS source_submission_created_max,
    count(*) AS five_lane_detail_rows
FROM amdd008_raw_detail;

\echo 'AMDD008-01 exact five-lane source-adapter conservation'
WITH scope(template_uid) AS (
    VALUES
        ('z0xxGWenaov'), ('m47cGQCkrKC'), ('QBVcGxiko2q'),
        ('KyX2QVNHAy5'), ('PBPpagrcHRm')
), active_submission AS (
    SELECT ds.uid
    FROM public.data_submission ds
    JOIN scope s ON s.template_uid = ds.template_uid
    WHERE ds.activity_uid = 'JD0PHjVL1r5'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
)
SELECT
    (SELECT count(*) FROM active_submission) AS source_submissions,
    (SELECT count(*)
     FROM public.events e
     JOIN active_submission s ON s.uid = e.submission_uid
     WHERE e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL) AS source_detail_events,
    (SELECT count(*) FROM amdd008_raw_detail) AS adapter_detail_rows,
    (SELECT count(DISTINCT event_id) FROM amdd008_raw_detail)
        AS adapter_distinct_events;

SELECT
    template_code,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT submitting_team_uid) AS submitting_teams
FROM amdd008_raw_detail
GROUP BY template_code
ORDER BY template_code;

\echo 'AMDD008-02 submission/product aggregation and unit readiness'
SELECT
    component_role,
    component_quantity_status,
    count(*) AS submission_product_groups,
    sum(detail_rows) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT product_key) AS products
FROM amdd008_submission_component
GROUP BY component_role, component_quantity_status
ORDER BY component_role, component_quantity_status;

SELECT
    component_role,
    product_key,
    comparison_unit_key,
    count(*) AS submission_product_groups,
    sum(detail_rows) AS detail_rows
FROM amdd008_submission_component
WHERE accepted_base_unit_key IS NULL
GROUP BY component_role, product_key, comparison_unit_key
ORDER BY component_role, product_key, comparison_unit_key;

\echo 'AMDD008-03 target-holder component patterns; no arithmetic here'
SELECT
    observed_component_pattern,
    count(*) AS holder_product_cells,
    count(DISTINCT accountability_party_uid) AS target_holders,
    count(DISTINCT product_key) AS products,
    count(*) FILTER (WHERE movement_review_cells > 0)
        AS movement_review_cells,
    count(*) FILTER (
        WHERE latest_reported_status IN (
            'latest_observation_review_required',
            'latest_same_date_quantity_conflict'
        )
    ) AS latest_observation_unresolved_cells
FROM amdd008_target_matrix
GROUP BY observed_component_pattern
ORDER BY observed_component_pattern;

\echo 'AMDD008-04 distribution-team component patterns and bounded residual'
SELECT
    observed_component_pattern,
    comparability_status,
    count(*) AS team_product_cells,
    count(DISTINCT accountability_party_uid) AS distribution_teams,
    count(DISTINCT product_key) AS products,
    count(*) FILTER (WHERE review_component_cells > 0)
        AS review_cells,
    count(*) FILTER (WHERE recorded_component_residual_quantity < 0)
        AS negative_residual_cells,
    count(*) FILTER (WHERE recorded_component_residual_quantity = 0)
        AS zero_residual_cells,
    count(*) FILTER (WHERE recorded_component_residual_quantity > 0)
        AS positive_residual_cells,
    min(recorded_component_residual_quantity) AS min_residual,
    max(recorded_component_residual_quantity) AS max_residual
FROM amdd008_team_matrix
GROUP BY observed_component_pattern, comparability_status
ORDER BY observed_component_pattern, comparability_status;

\echo 'AMDD008-05 store component patterns; no closeout equation'
SELECT
    observed_component_pattern,
    movement_comparability_status,
    count(*) AS store_product_cells,
    count(DISTINCT accountability_context_key) AS store_contexts,
    count(DISTINCT product_key) AS products,
    count(*) FILTER (WHERE review_component_cells > 0)
        AS review_cells,
    count(*) FILTER (WHERE recorded_net_team_outflow_quantity < 0)
        AS negative_net_outflow_cells,
    count(*) FILTER (WHERE recorded_net_team_outflow_quantity = 0)
        AS zero_net_outflow_cells,
    count(*) FILTER (WHERE recorded_net_team_outflow_quantity > 0)
        AS positive_net_outflow_cells
FROM amdd008_store_matrix
GROUP BY observed_component_pattern, movement_comparability_status
ORDER BY observed_component_pattern, movement_comparability_status;

\echo 'AMDD008-06 observation component readiness by accepted holder context'
SELECT
    observation_holder_role,
    latest_reported_status,
    count(*) AS holder_product_cells,
    count(DISTINCT observation_holder_context_key) AS holder_contexts,
    sum(submission_candidates) AS submission_candidates,
    sum(review_candidates) AS review_candidates,
    count(*) FILTER (WHERE distinct_observation_dates > 1)
        AS multiple_date_cells
FROM amdd008_observation_cell
GROUP BY observation_holder_role, latest_reported_status
ORDER BY observation_holder_role, latest_reported_status;

\echo 'AMDD008-07 current Task35 comparison evidence only'
SELECT
    reconciliation_lane,
    component_status,
    count(*) AS current_rows,
    count(DISTINCT accountability_holder_uid) AS current_holders,
    count(DISTINCT product_key) AS current_products
FROM supply_work.supply_amdd_reconciliation_accountability_candidate
GROUP BY reconciliation_lane, component_status
ORDER BY reconciliation_lane, component_status;

SELECT
    reconciliation_lane,
    count(*) AS current_rows,
    count(*) FILTER (
        WHERE product_key LIKE 'primaquine%'
    ) AS current_primaquine_unit_dependent_rows,
    count(*) FILTER (
        WHERE target_visit_available_quantity IS NOT NULL
    ) AS current_target_boundary_arithmetic_rows,
    count(*) FILTER (
        WHERE team_accountability_difference_quantity IS NOT NULL
    ) AS current_team_difference_rows,
    count(*) FILTER (
        WHERE store_net_team_outflow_quantity IS NOT NULL
    ) AS current_store_net_outflow_rows
FROM supply_work.supply_amdd_reconciliation_accountability_candidate
GROUP BY reconciliation_lane
ORDER BY reconciliation_lane;

\echo 'AMDD008-08 independent versus current distribution-team cells'
WITH current_team AS (
    SELECT *
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'distribution_team_accountability_comparison'
      AND product_key NOT LIKE 'primaquine%'
), compared AS (
    SELECT
        i.*,
        c.amdd_reconciliation_accountability_key AS current_key,
        c.team_accountability_difference_quantity AS current_difference,
        c.component_status AS current_status
    FROM amdd008_team_matrix i
    LEFT JOIN current_team c
        ON c.activity_uid = i.activity_uid
       AND c.accountability_holder_uid = i.accountability_party_uid
       AND c.product_key = i.product_key
)
SELECT
    comparability_status,
    count(*) AS independent_cells,
    count(*) FILTER (WHERE current_key IS NOT NULL) AS current_key_matches,
    count(*) FILTER (
        WHERE recorded_component_residual_quantity IS NOT NULL
    ) AS independent_residual_cells,
    count(*) FILTER (
        WHERE current_difference IS NOT NULL
    ) AS current_difference_cells,
    count(*) FILTER (
        WHERE recorded_component_residual_quantity IS NOT NULL
          AND current_difference = recorded_component_residual_quantity
    ) AS exact_quantity_matches,
    count(*) FILTER (
        WHERE recorded_component_residual_quantity IS NOT NULL
          AND current_difference IS DISTINCT FROM
              recorded_component_residual_quantity
    ) AS quantity_or_null_divergences
FROM compared
GROUP BY comparability_status
ORDER BY comparability_status;

\echo 'AMDD008-09 technical stop checks; every issue_count must be zero'
WITH scope(template_uid) AS (
    VALUES
        ('z0xxGWenaov'), ('m47cGQCkrKC'), ('QBVcGxiko2q'),
        ('KyX2QVNHAy5'), ('PBPpagrcHRm')
), active_submission AS (
    SELECT ds.uid
    FROM public.data_submission ds
    JOIN scope s ON s.template_uid = ds.template_uid
    WHERE ds.activity_uid = 'JD0PHjVL1r5'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
), checks AS (
    SELECT 'source_adapter_event_count_difference' AS check_name,
        abs(
            (SELECT count(*)
             FROM public.events e
             JOIN active_submission s ON s.uid = e.submission_uid
             WHERE e.parent_event_id IS NOT NULL
               AND e.deleted_at IS NULL)
          - (SELECT count(*) FROM amdd008_raw_detail)
        ) AS issue_count

    UNION ALL

    SELECT 'duplicate_raw_event_id', count(*)
    FROM (
        SELECT event_id
        FROM amdd008_raw_detail
        GROUP BY event_id
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT 'unresolved_stocktake_holder_context', count(*)
    FROM amdd008_normalized_detail
    WHERE component_role = 'stock_observation'
      AND (
          observation_holder_role NOT IN ('target_holder', 'store_point')
          OR observation_holder_context_key IS NULL
      )

    UNION ALL

    SELECT 'movement_party_side_unresolved', count(*)
    FROM amdd008_normalized_detail
    WHERE component_role <> 'stock_observation'
      AND (
          source_context_key IS NULL
          OR destination_context_key IS NULL
          OR source_party_uid IS NULL
          OR destination_party_uid IS NULL
      )

    UNION ALL

    SELECT 'date_missing_or_unparseable', count(*)
    FROM amdd008_normalized_detail
    WHERE movement_or_observation_date IS NULL

    UNION ALL

    SELECT 'unexpected_product_category', count(*)
    FROM amdd008_normalized_detail
    WHERE product_key IS NULL

    UNION ALL

    SELECT 'submission_component_detail_not_conserved', abs(
        (SELECT count(*) FROM amdd008_normalized_detail)
      - (SELECT COALESCE(sum(detail_rows), 0)
         FROM amdd008_submission_component)
    )

    UNION ALL

    SELECT 'duplicate_target_matrix_grain', count(*)
    FROM (
        SELECT
            accountability_context_key, product_key, accepted_base_unit_key
        FROM amdd008_target_matrix
        GROUP BY
            accountability_context_key, product_key, accepted_base_unit_key
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT 'duplicate_team_matrix_grain', count(*)
    FROM (
        SELECT
            accountability_context_key, product_key, accepted_base_unit_key
        FROM amdd008_team_matrix
        GROUP BY
            accountability_context_key, product_key, accepted_base_unit_key
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT 'duplicate_store_matrix_grain', count(*)
    FROM (
        SELECT
            accountability_context_key, product_key, accepted_base_unit_key
        FROM amdd008_store_matrix
        GROUP BY
            accountability_context_key, product_key, accepted_base_unit_key
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT 'middle_chain_row_leakage', count(*)
    FROM amdd008_raw_detail
    WHERE template_code IN (
        'disbursement_invoice_903',
        'inbound_receipt_902',
        'stock_transfer_905'
    )
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

DO $$
DECLARE
    issue_total bigint;
BEGIN
    WITH scope(template_uid) AS (
        VALUES
            ('z0xxGWenaov'), ('m47cGQCkrKC'), ('QBVcGxiko2q'),
            ('KyX2QVNHAy5'), ('PBPpagrcHRm')
    ), active_submission AS (
        SELECT ds.uid
        FROM public.data_submission ds
        JOIN scope s ON s.template_uid = ds.template_uid
        WHERE ds.activity_uid = 'JD0PHjVL1r5'
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ), checks AS (
        SELECT abs(
            (SELECT count(*)
             FROM public.events e
             JOIN active_submission s ON s.uid = e.submission_uid
             WHERE e.parent_event_id IS NOT NULL
               AND e.deleted_at IS NULL)
          - (SELECT count(*) FROM amdd008_raw_detail)
        ) AS issue_count

        UNION ALL

        SELECT count(*)
        FROM (
            SELECT event_id
            FROM amdd008_raw_detail
            GROUP BY event_id
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT count(*)
        FROM amdd008_normalized_detail
        WHERE component_role = 'stock_observation'
          AND (
              observation_holder_role NOT IN ('target_holder', 'store_point')
              OR observation_holder_context_key IS NULL
          )

        UNION ALL

        SELECT count(*)
        FROM amdd008_normalized_detail
        WHERE component_role <> 'stock_observation'
          AND (
              source_context_key IS NULL
              OR destination_context_key IS NULL
              OR source_party_uid IS NULL
              OR destination_party_uid IS NULL
          )

        UNION ALL

        SELECT count(*)
        FROM amdd008_normalized_detail
        WHERE movement_or_observation_date IS NULL

        UNION ALL

        SELECT count(*)
        FROM amdd008_normalized_detail
        WHERE product_key IS NULL

        UNION ALL

        SELECT abs(
            (SELECT count(*) FROM amdd008_normalized_detail)
          - (SELECT COALESCE(sum(detail_rows), 0)
             FROM amdd008_submission_component)
        )

        UNION ALL

        SELECT count(*)
        FROM (
            SELECT
                accountability_context_key,
                product_key,
                accepted_base_unit_key
            FROM amdd008_target_matrix
            GROUP BY
                accountability_context_key,
                product_key,
                accepted_base_unit_key
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT count(*)
        FROM (
            SELECT
                accountability_context_key,
                product_key,
                accepted_base_unit_key
            FROM amdd008_team_matrix
            GROUP BY
                accountability_context_key,
                product_key,
                accepted_base_unit_key
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT count(*)
        FROM (
            SELECT
                accountability_context_key,
                product_key,
                accepted_base_unit_key
            FROM amdd008_store_matrix
            GROUP BY
                accountability_context_key,
                product_key,
                accepted_base_unit_key
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT count(*)
        FROM amdd008_raw_detail
        WHERE template_code IN (
            'disbursement_invoice_903',
            'inbound_receipt_902',
            'stock_transfer_905'
        )
    )
    SELECT sum(issue_count) INTO issue_total FROM checks;

    IF issue_total <> 0 THEN
        RAISE EXCEPTION
            'AMDD-008 technical stop-condition failure: % total issues',
            issue_total;
    END IF;
END
$$;

ROLLBACK;
