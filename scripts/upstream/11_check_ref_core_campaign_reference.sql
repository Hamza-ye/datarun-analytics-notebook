-- Check generic campaign reference candidates in ref_core.
--
-- This verifies the campaign instance/template-role surface before downstream
-- AMDD stocktake selection or inventory reconciliation consumes it.

\pset null 'NULL'
\pset pager off

\echo '1) Campaign instances by family and acceptance status'
SELECT
    campaign_family_key,
    campaign_instance_acceptance_status,
    planned_window_status,
    count(*) AS instances,
    sum(active_assignment_rows) AS active_assignment_rows,
    sum(active_submission_rows) AS active_submission_rows,
    min(planned_start_date) AS min_planned_start_date,
    max(planned_end_date) AS max_planned_end_date
FROM ref_core.campaign_instance
GROUP BY
    campaign_family_key,
    campaign_instance_acceptance_status,
    planned_window_status
ORDER BY
    campaign_family_key,
    campaign_instance_acceptance_status,
    planned_window_status;

\echo '2) Accepted campaign instance detail'
SELECT
    campaign_family_key,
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
    active_submission_rows,
    active_submission_templates,
    campaign_instance_acceptance_status,
    quality_status
FROM ref_core.campaign_instance
WHERE campaign_instance_acceptance_status = 'accepted_campaign_instance'
ORDER BY campaign_family_key, activity_uid;

\echo '3) Campaign template-role summary'
SELECT
    campaign_family_key,
    campaign_instance_acceptance_status,
    activity_code,
    template_code,
    template_uid,
    template_role,
    inventory_lane_role,
    role_status,
    template_scope_status,
    assignment_eligible_flag,
    team_add_permission_flag,
    observed_submission_flag,
    active_assignment_form_rows,
    team_add_permission_assignment_rows,
    observed_submission_count,
    team_field_count,
    repeat_field_count,
    category_field_count,
    quantity_field_count,
    uom_field_count
FROM ref_core.campaign_template_role
ORDER BY
    campaign_family_key,
    campaign_instance_acceptance_status,
    activity_code,
    template_code;

\echo '4) Template-role statuses'
SELECT
    campaign_family_key,
    campaign_instance_acceptance_status,
    role_status,
    template_scope_status,
    count(*) AS template_rows,
    sum(active_assignment_form_rows) AS active_assignment_form_rows,
    sum(observed_submission_count) AS observed_submission_count
FROM ref_core.campaign_template_role
GROUP BY
    campaign_family_key,
    campaign_instance_acceptance_status,
    role_status,
    template_scope_status
ORDER BY
    campaign_family_key,
    campaign_instance_acceptance_status,
    role_status,
    template_scope_status;

\echo '5) Check findings'
DROP TABLE IF EXISTS ref_core_campaign_reference_check_findings;
CREATE TEMP TABLE ref_core_campaign_reference_check_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT campaign_instance_key) AS distinct_keys,
        count(DISTINCT activity_uid) AS distinct_activities
    FROM ref_core.campaign_instance
)
INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'error',
    'duplicate_campaign_instance_key_or_activity',
    rows - LEAST(distinct_keys, distinct_activities),
    'Campaign instance key and activity_uid must be unique in this candidate.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_activities;

WITH accepted AS (
    SELECT count(*) AS rows
    FROM ref_core.campaign_instance
    WHERE campaign_family_key = 'amdd_medicine_distribution'
      AND campaign_instance_acceptance_status = 'accepted_campaign_instance'
)
INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'error',
    'amdd_accepted_campaign_instance_count',
    abs(rows - 1),
    'Exactly one AMDD medicine campaign instance should be accepted for the current inventory slice.'
FROM accepted
WHERE rows <> 1;

INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'error',
    'accepted_campaign_instance_without_valid_window',
    count(*),
    'Accepted campaign instances must have a valid planned activity start/end window.'
FROM ref_core.campaign_instance
WHERE campaign_instance_acceptance_status = 'accepted_campaign_instance'
  AND planned_window_status <> 'valid_planned_window'
HAVING count(*) > 0;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT campaign_template_role_key) AS distinct_keys
    FROM ref_core.campaign_template_role
)
INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'error',
    'duplicate_campaign_template_role_key',
    rows - distinct_keys,
    'Campaign template-role key must be unique.'
FROM grain
WHERE rows <> distinct_keys;

INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'error',
    'accepted_campaign_unmapped_active_template',
    count(*),
    'Accepted campaign instances must not have active assignment/observed templates with unmapped template roles.'
FROM ref_core.campaign_template_role
WHERE campaign_instance_acceptance_status = 'accepted_campaign_instance'
  AND role_status = 'unmapped_template_role'
  AND (
        assignment_eligible_flag
     OR observed_submission_flag
  )
HAVING count(*) > 0;

INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'error',
    'routine_hf_stocktake_template_in_accepted_amdd',
    count(*),
    'wh_stocktake_hf_901 must not be part of the accepted AMDD campaign surface unless a future campaign explicitly maps it.'
FROM ref_core.campaign_template_role
WHERE campaign_instance_acceptance_status = 'accepted_campaign_instance'
  AND template_code = 'wh_stocktake_hf_901'
  AND (
        assignment_eligible_flag
     OR observed_submission_flag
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
    LEFT JOIN ref_core.campaign_template_role ctr
        ON ctr.campaign_family_key = 'amdd_medicine_distribution'
       AND ctr.campaign_instance_acceptance_status = 'accepted_campaign_instance'
       AND ctr.template_uid = r.template_uid
       AND ctr.role_status IN (
            'accepted_template_role',
            'parked_template_role'
       )
    WHERE ctr.campaign_template_role_key IS NULL
)
INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'error',
    'accepted_amdd_missing_core_template_role',
    count(*),
    'Accepted AMDD campaign instance is missing a required active template role.'
FROM missing
HAVING count(*) > 0;

INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'review',
    'unaccepted_campaign_instance_with_observed_submissions',
    count(*),
    'Observed submissions exist under a declared campaign family but the activity is not accepted for the current slice.'
FROM ref_core.campaign_instance
WHERE campaign_instance_acceptance_status <> 'accepted_campaign_instance'
  AND active_submission_rows > 0
HAVING count(*) > 0;

INSERT INTO ref_core_campaign_reference_check_findings
SELECT
    'review',
    'accepted_campaign_template_role_review_status',
    count(*),
    'Accepted campaign template roles with review statuses should be resolved before downstream consumption depends on them.'
FROM ref_core.campaign_template_role
WHERE campaign_instance_acceptance_status = 'accepted_campaign_instance'
  AND role_status IN (
        'role_review_observed_without_assignment',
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
FROM ref_core_campaign_reference_check_findings
ORDER BY
    CASE severity WHEN 'error' THEN 1 ELSE 2 END,
    check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM ref_core_campaign_reference_check_findings
        WHERE severity = 'error'
          AND issue_count > 0
    ) THEN
        RAISE EXCEPTION 'ref_core campaign reference check failed';
    END IF;
END $$;
