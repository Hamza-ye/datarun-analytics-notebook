-- Check generic DataRun activity/template semantic reference surfaces.
--
-- This verifies the generic activity/template surfaces before AMDD downstream
-- stocktake selection or inventory reconciliation consumes them. The checks do
-- not promote AMDD inventory semantics into ref_core.

\pset null 'NULL'
\pset pager off

\echo '1) Activity semantic roles by work family and status'
SELECT
    domain_area,
    work_family_key,
    activity_semantic_status,
    planned_window_status,
    count(*) AS activities,
    sum(active_assignment_rows) AS active_assignment_rows,
    min(planned_start_date) AS min_planned_start_date,
    max(planned_end_date) AS max_planned_end_date
FROM ref_core.activity_semantic_role
GROUP BY
    domain_area,
    work_family_key,
    activity_semantic_status,
    planned_window_status
ORDER BY
    domain_area,
    work_family_key,
    activity_semantic_status,
    planned_window_status;

\echo '2) Accepted AMDD activity detail'
SELECT
    domain_area,
    work_family_key,
    project_uid,
    project_code,
    activity_uid,
    activity_code,
    activity_name,
    planned_start_date,
    planned_end_date,
    planned_window_status,
    active_assignment_rows,
    active_assignment_templates,
    activity_semantic_status,
    quality_status
FROM ref_core.activity_semantic_role
WHERE domain_area = 'supply'
  AND work_family_key = 'amdd_medicine_distribution'
  AND activity_semantic_status = 'accepted_current_activity_scope'
ORDER BY activity_uid;

\echo '3) AMDD template semantic-role summary'
SELECT
    domain_area,
    work_family_key,
    activity_semantic_status,
    activity_code,
    template_code,
    template_uid,
    template_semantic_role,
    inventory_lane_role,
    template_semantic_status,
    activity_template_scope_status,
    assignment_eligible_flag,
    assignment_team_add_permission_flag,
    team_add_permission_flag,
    active_assignment_form_rows,
    team_add_permission_assignment_rows,
    team_field_count,
    repeat_field_count,
    category_field_count,
    quantity_field_count,
    uom_field_count
FROM ref_core.activity_template_semantic_role
WHERE domain_area = 'supply'
  AND work_family_key = 'amdd_medicine_distribution'
ORDER BY
    activity_semantic_status,
    activity_code,
    template_code;

\echo '4) Template semantic statuses'
SELECT
    domain_area,
    work_family_key,
    activity_semantic_status,
    template_semantic_status,
    activity_template_scope_status,
    count(*) AS template_rows,
    sum(active_assignment_form_rows) AS active_assignment_form_rows,
    sum(team_add_permission_assignment_rows)
        AS team_add_permission_assignment_rows
FROM ref_core.activity_template_semantic_role
WHERE domain_area = 'supply'
  AND work_family_key = 'amdd_medicine_distribution'
GROUP BY
    domain_area,
    work_family_key,
    activity_semantic_status,
    template_semantic_status,
    activity_template_scope_status
ORDER BY
    domain_area,
    work_family_key,
    activity_semantic_status,
    template_semantic_status,
    activity_template_scope_status;

\echo '5) Check findings'
DROP TABLE IF EXISTS ref_core_activity_template_semantics_check_findings;
CREATE TEMP TABLE ref_core_activity_template_semantics_check_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT activity_template_scope_key) AS distinct_keys,
        count(DISTINCT (activity_uid, template_uid)) AS distinct_scope
    FROM ref_core.activity_template_scope
)
INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'duplicate_activity_template_scope_key_or_scope',
    rows - LEAST(distinct_keys, distinct_scope),
    'Activity/template scope key and activity_uid/template_uid must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_scope;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT activity_semantic_role_key) AS distinct_keys,
        count(DISTINCT (domain_area, work_family_key, activity_uid))
            AS distinct_scope
    FROM ref_core.activity_semantic_role
)
INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'duplicate_activity_semantic_role_key_or_scope',
    rows - LEAST(distinct_keys, distinct_scope),
    'Activity semantic role key and domain/work-family/activity scope must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_scope;

WITH accepted AS (
    SELECT count(*) AS rows
    FROM ref_core.activity_semantic_role
    WHERE domain_area = 'supply'
      AND work_family_key = 'amdd_medicine_distribution'
      AND activity_semantic_status = 'accepted_current_activity_scope'
)
INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'amdd_accepted_activity_scope_count',
    abs(rows - 1),
    'Exactly one AMDD medicine distribution activity should be accepted for the current inventory slice.'
FROM accepted
WHERE rows <> 1;

INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'accepted_activity_scope_without_valid_window',
    count(*),
    'Accepted AMDD activity scope must have a valid planned activity start/end window.'
FROM ref_core.activity_semantic_role
WHERE domain_area = 'supply'
  AND work_family_key = 'amdd_medicine_distribution'
  AND activity_semantic_status = 'accepted_current_activity_scope'
  AND planned_window_status <> 'valid_planned_window'
HAVING count(*) > 0;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT activity_template_semantic_role_key) AS distinct_keys
    FROM ref_core.activity_template_semantic_role
)
INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'duplicate_activity_template_semantic_role_key',
    rows - distinct_keys,
    'Activity/template semantic-role key must be unique.'
FROM grain
WHERE rows <> distinct_keys;

INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'accepted_amdd_unmapped_active_template',
    count(*),
    'Accepted AMDD activity must not have planned/eligible templates with unmapped template roles.'
FROM ref_core.activity_template_semantic_role
WHERE domain_area = 'supply'
  AND work_family_key = 'amdd_medicine_distribution'
  AND activity_semantic_status = 'accepted_current_activity_scope'
  AND template_semantic_status = 'unmapped_template_role'
  AND (
        assignment_eligible_flag
     OR team_add_permission_flag
  )
HAVING count(*) > 0;

INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'routine_hf_stocktake_template_in_accepted_amdd',
    count(*),
    'wh_stocktake_hf_901 must not be part of the accepted AMDD surface unless a future AMDD declaration maps it.'
FROM ref_core.activity_template_semantic_role
WHERE domain_area = 'supply'
  AND work_family_key = 'amdd_medicine_distribution'
  AND activity_semantic_status = 'accepted_current_activity_scope'
  AND template_code = 'wh_stocktake_hf_901'
  AND (
        assignment_eligible_flag
     OR team_add_permission_flag
  )
HAVING count(*) > 0;

WITH required_core(template_uid, template_code) AS (
    VALUES
        ('z0xxGWenaov', 'hf_receipt_902'),
        ('m47cGQCkrKC', 'hf_return_904'),
        ('QBVcGxiko2q', 'wh_stocktake_901'),
        ('KyX2QVNHAy5', 'wh_team_receipt_902'),
        ('PBPpagrcHRm', 'wh_team_returns_904')
),
missing AS (
    SELECT r.*
    FROM required_core r
    LEFT JOIN ref_core.activity_template_semantic_role atr
        ON atr.domain_area = 'supply'
       AND atr.work_family_key = 'amdd_medicine_distribution'
       AND atr.activity_semantic_status = 'accepted_current_activity_scope'
       AND atr.template_uid = r.template_uid
       AND atr.template_semantic_status IN (
            'accepted_template_role',
            'parked_template_role'
       )
    WHERE atr.activity_template_semantic_role_key IS NULL
)
INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'error',
    'accepted_amdd_missing_core_template_role',
    count(*),
    'Accepted AMDD activity is missing a required active template role.'
FROM missing
HAVING count(*) > 0;

INSERT INTO ref_core_activity_template_semantics_check_findings
SELECT
    'review',
    'accepted_amdd_template_role_review_status',
    count(*),
    'Accepted AMDD template roles with review statuses should be resolved before downstream consumption depends on them.'
FROM ref_core.activity_template_semantic_role
WHERE domain_area = 'supply'
  AND work_family_key = 'amdd_medicine_distribution'
  AND activity_semantic_status = 'accepted_current_activity_scope'
  AND template_semantic_status IN (
        'role_review_permission_without_assignment',
        'role_review_assignment_without_permission',
        'template_missing',
        'template_deleted',
        'declared_unused_template_role'
  )
HAVING count(*) > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM ref_core_activity_template_semantics_check_findings
ORDER BY
    CASE severity WHEN 'error' THEN 1 ELSE 2 END,
    check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM ref_core_activity_template_semantics_check_findings
        WHERE severity = 'error'
          AND issue_count > 0
    ) THEN
        RAISE EXCEPTION 'ref_core activity/template semantics check failed';
    END IF;
END $$;
