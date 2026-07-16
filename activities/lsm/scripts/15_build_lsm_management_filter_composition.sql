-- Add row-preserving, management-readable team identity and common filter
-- columns over the checked LSM serving projections.

BEGIN;

DROP VIEW IF EXISTS
    lsm_work.lsm_field_intervention_workday_dashboard;
DROP VIEW IF EXISTS
    lsm_work.lsm_submission_status_workday_dashboard,
    lsm_work.lsm_field_progress_workday_dashboard,
    lsm_work.lsm_supervision_progress_workday_dashboard,
    lsm_work.lsm_larvicide_reported_workday_dashboard,
    lsm_work.lsm_entomology_observation_summary_dashboard,
    lsm_work.lsm_data_quality_issue_dashboard;

DO $drop_identity$
DECLARE
    relation_kind "char";
BEGIN
    SELECT relation.relkind
    INTO relation_kind
    FROM pg_catalog.pg_class relation
    JOIN pg_catalog.pg_namespace namespace
        ON namespace.oid = relation.relnamespace
    WHERE namespace.nspname = 'lsm_work'
      AND relation.relname = 'lsm_team_identity_rollup';

    IF relation_kind = 'v' THEN
        EXECUTE 'DROP VIEW lsm_work.lsm_team_identity_rollup';
    ELSIF relation_kind = 'm' THEN
        EXECUTE 'DROP MATERIALIZED VIEW lsm_work.lsm_team_identity_rollup';
    END IF;
END
$drop_identity$;

CREATE MATERIALIZED VIEW lsm_work.lsm_team_identity_rollup AS
WITH occupant AS (
    SELECT
        occupancy.team_uid,
        min(occupancy.team_code) AS team_code,
        min(occupancy.team_name) AS team_name,
        count(*) AS occupant_count,
        string_agg(
            occupancy.app_user_first_name,
            ' / '
            ORDER BY occupancy.app_user_uid
        ) AS occupant_first_names,
        string_agg(
            occupancy.app_user_login,
            ' / '
            ORDER BY occupancy.app_user_uid
        ) AS occupant_logins,
        string_agg(
            occupancy.app_user_uid,
            ' / '
            ORDER BY occupancy.app_user_uid
        ) AS occupant_user_uids
    FROM ref_core.team_user_occupancy occupancy
    GROUP BY occupancy.team_uid
)
SELECT
    occupant.team_uid,
    occupant.team_code,
    occupant.team_name,
    occupant.occupant_count,
    occupant.occupant_first_names,
    occupant.occupant_logins,
    occupant.occupant_user_uids,
    COALESCE(
        occupant.occupant_first_names || ' · ' || occupant.team_code,
        occupant.occupant_first_names,
        occupant.team_name,
        occupant.team_code,
        occupant.team_uid
    ) AS person_filter_label
FROM occupant;

CREATE UNIQUE INDEX lsm_team_identity_rollup_team_uid_uidx
    ON lsm_work.lsm_team_identity_rollup (team_uid);
ANALYZE lsm_work.lsm_team_identity_rollup;

CREATE OR REPLACE VIEW
lsm_work.lsm_submission_status_workday_dashboard AS
SELECT
    base.*,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    reporting.occupant_first_names
        AS reporting_team_occupant_first_names,
    reporting.occupant_logins
        AS reporting_team_occupant_logins,
    reporting.occupant_user_uids
        AS reporting_team_occupant_user_uids,
    reporting.person_filter_label
        AS reporting_team_person_filter_label,
    CASE
        WHEN base.operational_role = 'field_work'
            THEN base.reporting_team_uid
    END AS field_team_uid,
    CASE
        WHEN base.operational_role = 'field_work'
            THEN base.reporting_team_code
    END AS field_team_code,
    CASE
        WHEN base.operational_role = 'field_work'
            THEN base.reporting_team_name
    END AS field_team_name,
    CASE
        WHEN base.operational_role = 'field_work'
            THEN reporting.occupant_first_names
    END AS field_team_occupant_first_names,
    CASE
        WHEN base.operational_role = 'field_work'
            THEN reporting.occupant_logins
    END AS field_team_occupant_logins,
    CASE
        WHEN base.operational_role = 'field_work'
            THEN reporting.occupant_user_uids
    END AS field_team_occupant_user_uids,
    CASE
        WHEN base.operational_role = 'field_work'
            THEN reporting.person_filter_label
    END AS field_team_person_filter_label
FROM lsm_work.lsm_submission_status_workday base
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.operational_supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup reporting
    ON reporting.team_uid = base.reporting_team_uid;

CREATE OR REPLACE VIEW lsm_work.lsm_field_progress_workday_dashboard AS
SELECT
    base.*,
    template.code AS template_code,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    field_team.occupant_first_names AS field_team_occupant_first_names,
    field_team.occupant_logins AS field_team_occupant_logins,
    field_team.occupant_user_uids AS field_team_occupant_user_uids,
    field_team.person_filter_label AS field_team_person_filter_label
FROM lsm_work.lsm_field_progress_workday base
LEFT JOIN public.data_template template
    ON template.uid = base.template_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.operational_supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup field_team
    ON field_team.team_uid = base.field_team_uid;

CREATE OR REPLACE VIEW
lsm_work.lsm_supervision_progress_workday_dashboard AS
SELECT
    base.*,
    template.code AS template_code,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    field_team.occupant_first_names AS field_team_occupant_first_names,
    field_team.occupant_logins AS field_team_occupant_logins,
    field_team.occupant_user_uids AS field_team_occupant_user_uids,
    field_team.person_filter_label AS field_team_person_filter_label
FROM lsm_work.lsm_supervision_progress_workday base
LEFT JOIN public.data_template template
    ON template.uid = base.template_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.operational_supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup field_team
    ON field_team.team_uid = base.field_team_uid;

CREATE OR REPLACE VIEW
lsm_work.lsm_larvicide_reported_workday_dashboard AS
SELECT
    base.*,
    template.code AS template_code,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    field_team.occupant_first_names AS field_team_occupant_first_names,
    field_team.occupant_logins AS field_team_occupant_logins,
    field_team.occupant_user_uids AS field_team_occupant_user_uids,
    field_team.person_filter_label AS field_team_person_filter_label
FROM lsm_work.lsm_larvicide_reported_workday base
LEFT JOIN public.data_template template
    ON template.uid = base.template_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.operational_supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup field_team
    ON field_team.team_uid = base.field_team_uid;

CREATE OR REPLACE VIEW
lsm_work.lsm_entomology_observation_summary_dashboard AS
SELECT
    base.*,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    submitting.occupant_first_names
        AS submitting_team_occupant_first_names,
    submitting.occupant_logins AS submitting_team_occupant_logins,
    submitting.occupant_user_uids AS submitting_team_occupant_user_uids,
    submitting.person_filter_label AS submitting_team_person_filter_label
FROM lsm_work.lsm_entomology_observation_summary base
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.operational_supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup submitting
    ON submitting.team_uid = base.submitting_team_uid;

CREATE OR REPLACE VIEW lsm_work.lsm_data_quality_issue_dashboard AS
WITH workday AS (
    SELECT
        option_value.code::text AS workday_code,
        min(
            activity.start_date::date
            + option_value.sort_order::integer - 1
        ) AS workday_date
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
    JOIN public.activity activity
        ON activity.uid = 'GipTtuKF85W'
    WHERE element.template_uid IN (
        'Eelt7ZePvz0', 'QIMwgBqVsqW', 'gGyX1CVnOaw'
    )
      AND lower(element.safe_name) = 'workdays'
      AND option_value.deleted_at IS NULL
    GROUP BY option_value.code
)
SELECT
    base.*,
    template.code AS template_code,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    submitting.occupant_first_names
        AS submitting_team_occupant_first_names,
    submitting.occupant_logins AS submitting_team_occupant_logins,
    submitting.occupant_user_uids AS submitting_team_occupant_user_uids,
    submitting.person_filter_label AS submitting_team_person_filter_label,
    selected.occupant_first_names AS selected_team_occupant_first_names,
    selected.occupant_logins AS selected_team_occupant_logins,
    selected.occupant_user_uids AS selected_team_occupant_user_uids,
    selected.person_filter_label AS selected_team_person_filter_label,
    workday.workday_date
FROM lsm_work.lsm_data_quality_issue base
LEFT JOIN workday
    ON workday.workday_code = base.workday_code
LEFT JOIN public.data_template template
    ON template.uid = base.template_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup submitting
    ON submitting.team_uid = base.submitting_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup selected
    ON selected.team_uid = base.selected_team_uid;

CREATE OR REPLACE VIEW
lsm_work.lsm_field_intervention_workday_dashboard AS
SELECT
    progress.*,
    category.key AS intervention_code,
    category.value::bigint AS intervention_detail_count
FROM lsm_work.lsm_field_progress_workday_dashboard progress
CROSS JOIN LATERAL jsonb_each_text(
    progress.intervention_category_counts_json
) category;

COMMIT;
