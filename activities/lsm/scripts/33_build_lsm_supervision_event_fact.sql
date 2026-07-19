-- Materialize the current July 2026 LSM supervision form at event grain.
--
-- One row is one active submission UID + active event ID. Submission roots
-- and reported-team entries remain separate event roles. Root Workday/date,
-- supervisor, creator, and form-time context repeat onto every reported-team
-- entry; selected-team values and submitted management outputs remain local to
-- their own detail event. No latest-report selection or field reconciliation
-- occurs here.

\set ON_ERROR_STOP on
\pset pager off
\timing on

BEGIN;
SET LOCAL statement_timeout = '10min';

CREATE SCHEMA IF NOT EXISTS lsm_work;

DROP MATERIALIZED VIEW IF EXISTS lsm_work.lsm_supervision_event_fact;
DROP VIEW IF EXISTS lsm_work.lsm_supervision_event_fact_source;

CREATE OR REPLACE VIEW lsm_work.lsm_supervision_event_fact_source AS
WITH workday_option AS (
    SELECT DISTINCT
        option_value.uid AS workday_option_uid,
        option_value.code AS workday_code,
        option_value.name AS workday_name,
        option_value.sort_order AS workday_sort_order
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    WHERE element.template_uid = 'QIMwgBqVsqW'
      AND lower(element.safe_name) = 'workdays'
),
supervision_event AS (
    SELECT
        submission.*,
        event.event_id,
        event.parent_event_id,
        event.event_ce_id,
        CASE
            WHEN event.parent_event_id IS NULL THEN 'submission_root'
            ELSE 'reported_team_entry'
        END AS event_role
    FROM lsm_work.lsm_observed_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.deleted_at IS NULL
    WHERE submission.template_uid = 'QIMwgBqVsqW'
      AND submission.operational_role = 'supervision'
),
event_value AS (
    SELECT
        event.submission_uid,
        event.event_id,
        min(value.value_repeat_index) AS event_repeat_index,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'workdays'
        ) AS workday_canonical_element_id,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'visitdate'
        ) AS visitdate_canonical_element_id,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'team'
        ) AS selected_field_team_canonical_element_id,
        max(value.value_ref_uid) FILTER (
            WHERE lower(value.safe_name) = 'team'
        ) AS selected_field_team_uid,
        max(value.resolved_team_code) FILTER (
            WHERE lower(value.safe_name) = 'team'
        ) AS selected_field_team_code,
        max(value.resolved_team_name) FILTER (
            WHERE lower(value.safe_name) = 'team'
        ) AS selected_field_team_name,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'cumulative_covered_villages'
        ) AS cumulative_covered_villages_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'cumulative_covered_villages'
        ) AS cumulative_covered_villages,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'cumulative_remaining_villages'
        ) AS cumulative_remaining_villages_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'cumulative_remaining_villages'
        ) AS cumulative_remaining_villages,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'cumulative_performance_ratio'
        ) AS cumulative_performance_ratio_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'cumulative_performance_ratio'
        ) AS cumulative_performance_ratio,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'temporarily_managed_habitats'
        ) AS temporarily_managed_habitats_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'temporarily_managed_habitats'
        ) AS temporarily_managed_habitats,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'permanently_managed_habitats'
        ) AS permanently_managed_habitats_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'permanently_managed_habitats'
        ) AS permanently_managed_habitats,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) =
                  'habitats_requiring_heavy_equipment'
        ) AS habitats_requiring_heavy_equipment_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) =
                  'habitats_requiring_heavy_equipment'
        ) AS habitats_requiring_heavy_equipment,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'initiatively_managed_habitats'
        ) AS initiatively_managed_habitats_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'initiatively_managed_habitats'
        ) AS initiatively_managed_habitats,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) =
                  'local_authorities_managed_habitats'
        ) AS local_authorities_managed_habitats_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) =
                  'local_authorities_managed_habitats'
        ) AS local_authorities_managed_habitats,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'total_tires_collected'
        ) AS total_tires_collected_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'total_tires_collected'
        ) AS total_tires_collected,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'community_initiative_teams'
        ) AS community_initiative_teams_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'community_initiative_teams'
        ) AS community_initiative_teams,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) =
                  'community_initiative_teams_members'
        ) AS community_initiative_team_members_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) =
                  'community_initiative_teams_members'
        ) AS community_initiative_team_members,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'official_initiative_parties'
        ) AS official_initiative_parties_canonical_element_id,
        max(value.value_text) FILTER (
            WHERE lower(value.safe_name) = 'official_initiative_parties'
        ) AS official_initiative_parties_text
    FROM supervision_event event
    LEFT JOIN lsm_work.lsm_observed_value value
        ON value.submission_uid = event.submission_uid
       AND value.event_id = event.event_id
    GROUP BY event.submission_uid, event.event_id
),
submission_root_context AS (
    SELECT
        event.submission_uid,
        max(value.workday_canonical_element_id) FILTER (
            WHERE event.event_role = 'submission_root'
        ) AS workday_canonical_element_id,
        max(value.visitdate_canonical_element_id) FILTER (
            WHERE event.event_role = 'submission_root'
        ) AS visitdate_canonical_element_id
    FROM supervision_event event
    JOIN event_value value
        ON value.submission_uid = event.submission_uid
       AND value.event_id = event.event_id
    GROUP BY event.submission_uid
)
SELECT
    md5(
        'lsm_supervision_event_fact:' ||
        event.submission_uid || ':' || event.event_id
    ) AS supervision_event_key,
    event.event_role,
    event.event_id,
    event.parent_event_id,
    event.event_ce_id,
    value.event_repeat_index,
    event.observed_submission_key,
    event.activity_uid,
    event.template_uid,
    event.template_code,
    event.template_version_uid,
    event.template_version_no,
    event.current_template_version_uid,
    event.current_template_version_no,
    event.activity_start_date,
    event.activity_end_date,
    event.submission_uid,
    event.submission_source_id,
    event.submission_serial_number,
    event.submission_version,
    event.submission_status,
    event.production_classification,
    event.submission_created_date,
    event.submission_last_modified_date,
    event.start_entry_time,
    event.finished_entry_time,
    event.source_date,
    event.source_date_text,
    event.created_by AS recorded_creator_login,
    creator.app_user_uid AS recorded_creator_app_user_uid,
    creator.first_name AS recorded_creator_first_name,
    creator.last_name AS recorded_creator_last_name,
    event.workday_option_uid,
    COALESCE(event.workday_code, workday.workday_code) AS workday_code,
    COALESCE(event.workday_name, workday.workday_name) AS workday_name,
    workday.workday_sort_order,
    CASE
        WHEN workday.workday_sort_order IS NOT NULL
            THEN event.activity_start_date::date
                 + workday.workday_sort_order::integer - 1
    END AS workday_date,
    root.workday_canonical_element_id,
    root.visitdate_canonical_element_id,
    event.recorded_assignment_uid,
    event.recorded_team_uid AS submitting_supervisor_team_uid,
    event.recorded_team_code AS submitting_supervisor_team_code,
    event.recorded_team_name AS submitting_supervisor_team_name,
    supervisor.occupant_count AS submitting_supervisor_occupant_count,
    supervisor.occupant_first_names
        AS submitting_supervisor_occupant_first_names,
    supervisor.occupant_logins AS submitting_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS submitting_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    event.recorded_target_org_unit_uid AS submission_org_unit_uid,
    event.recorded_target_org_unit_code AS submission_org_unit_code,
    event.recorded_target_org_unit_name AS submission_org_unit_name,
    event.recorded_target_org_unit_level AS submission_org_unit_level,
    event.recorded_target_org_unit_path AS submission_org_unit_path,
    event.governorate_uid AS submission_context_governorate_uid,
    event.governorate_code AS submission_context_governorate_code,
    event.governorate_name AS submission_context_governorate_name,
    event.district_uid AS submission_context_district_uid,
    event.district_code AS submission_context_district_code,
    event.district_name AS submission_context_district_name,
    event.subdistrict_uid AS submission_context_subdistrict_uid,
    event.subdistrict_code AS submission_context_subdistrict_code,
    event.subdistrict_name AS submission_context_subdistrict_name,
    value.selected_field_team_canonical_element_id,
    value.selected_field_team_uid,
    value.selected_field_team_code,
    value.selected_field_team_name,
    selected_team.occupant_count AS selected_field_team_occupant_count,
    selected_team.occupant_first_names
        AS selected_field_team_occupant_first_names,
    selected_team.occupant_logins AS selected_field_team_occupant_logins,
    selected_team.occupant_user_uids
        AS selected_field_team_occupant_user_uids,
    selected_team.person_filter_label AS field_team_person_filter_label,
    value.cumulative_covered_villages_canonical_element_id,
    value.cumulative_covered_villages,
    value.cumulative_remaining_villages_canonical_element_id,
    value.cumulative_remaining_villages,
    value.cumulative_performance_ratio_canonical_element_id,
    value.cumulative_performance_ratio,
    value.temporarily_managed_habitats_canonical_element_id,
    value.temporarily_managed_habitats,
    value.permanently_managed_habitats_canonical_element_id,
    value.permanently_managed_habitats,
    value.habitats_requiring_heavy_equipment_canonical_element_id,
    value.habitats_requiring_heavy_equipment,
    value.initiatively_managed_habitats_canonical_element_id,
    value.initiatively_managed_habitats,
    value.local_authorities_managed_habitats_canonical_element_id,
    value.local_authorities_managed_habitats,
    value.total_tires_collected_canonical_element_id,
    value.total_tires_collected,
    value.community_initiative_teams_canonical_element_id,
    value.community_initiative_teams,
    value.community_initiative_team_members_canonical_element_id,
    value.community_initiative_team_members,
    value.official_initiative_parties_canonical_element_id,
    value.official_initiative_parties_text
FROM supervision_event event
JOIN event_value value
    ON value.submission_uid = event.submission_uid
   AND value.event_id = event.event_id
JOIN submission_root_context root
    ON root.submission_uid = event.submission_uid
LEFT JOIN workday_option workday
    ON workday.workday_option_uid = event.workday_option_uid
LEFT JOIN ref_core.app_user creator
    ON creator.app_user_login = event.created_by
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = event.recorded_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup selected_team
    ON selected_team.team_uid = value.selected_field_team_uid;

COMMENT ON VIEW lsm_work.lsm_supervision_event_fact_source IS
    'One active July 2026 supervision submission/event with explicit root or reported-team-entry role, repeated root Workday/date and supervisor context, exact submitted team-summary values, free-text supporting parties, person labels, recorded submission org-unit context, and no latest-report or field reconciliation.';

CREATE MATERIALIZED VIEW lsm_work.lsm_supervision_event_fact AS
SELECT *
FROM lsm_work.lsm_supervision_event_fact_source;

CREATE UNIQUE INDEX lsm_supervision_event_fact_key_uidx
    ON lsm_work.lsm_supervision_event_fact (supervision_event_key);
CREATE UNIQUE INDEX lsm_supervision_event_fact_submission_event_uidx
    ON lsm_work.lsm_supervision_event_fact (submission_uid, event_id);
CREATE INDEX lsm_supervision_event_fact_scope_idx
    ON lsm_work.lsm_supervision_event_fact (
        production_classification,
        workday_option_uid,
        submitting_supervisor_team_uid,
        selected_field_team_uid,
        event_role
    );
CREATE INDEX lsm_supervision_event_fact_workday_idx
    ON lsm_work.lsm_supervision_event_fact (workday_date);
CREATE INDEX lsm_supervision_event_fact_submission_idx
    ON lsm_work.lsm_supervision_event_fact (submission_uid);

ANALYZE lsm_work.lsm_supervision_event_fact;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_supervision_event_fact IS
    'Pay-once current LSM supervision-template event fact; one active submission UID plus event ID, refreshed after team identity and before dependent supervision serving projections.';

COMMIT;
\timing off
