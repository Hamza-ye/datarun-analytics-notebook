-- Accept the materialized July 2026 LSM supervision event fact.
--
-- Snapshot active supervision submissions, events, and consumed canonical
-- values once. Every check reuses those temporary tables so source
-- conservation and typed-value parity are evaluated in one settled snapshot.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '5min';

CREATE TEMP TABLE lsm34_submission ON COMMIT DROP AS
SELECT
    submission.uid AS submission_uid,
    submission.assignment_uid,
    submission.team_uid,
    submission.org_unit_uid,
    submission.created_by,
    submission.created_date,
    submission.start_entry_time,
    submission.finished_entry_time,
    submission.template_version_uid,
    submission.template_version_no
FROM public.data_submission submission
WHERE submission.activity_uid = 'GipTtuKF85W'
  AND submission.template_uid = 'QIMwgBqVsqW'
  AND NOT COALESCE(submission.deleted, false)
  AND submission.deleted_at IS NULL;

CREATE UNIQUE INDEX lsm34_submission_uidx
    ON lsm34_submission (submission_uid);
ANALYZE lsm34_submission;

CREATE TEMP TABLE lsm34_event ON COMMIT DROP AS
SELECT
    event.event_id,
    event.submission_uid,
    event.parent_event_id,
    event.event_ce_id
FROM public.events event
JOIN lsm34_submission submission
    ON submission.submission_uid = event.submission_uid
WHERE event.deleted_at IS NULL;

CREATE UNIQUE INDEX lsm34_event_uidx
    ON lsm34_event (submission_uid, event_id);
ANALYZE lsm34_event;

CREATE TEMP TABLE lsm34_value ON COMMIT DROP AS
SELECT
    value.tall_id,
    value.submission_uid,
    value.instance_key AS event_id,
    value.canonical_element_id,
    element.canonical_path,
    lower(element.safe_name) AS safe_name,
    element.data_type,
    element.semantic_type,
    value.value_text,
    value.value_number,
    value.value_ref_uid,
    team.code AS resolved_team_code,
    team.name AS resolved_team_name,
    option_value.code AS resolved_option_code,
    option_value.name AS resolved_option_name,
    option_value.sort_order AS resolved_option_sort_order
FROM public.tall_canonical value
JOIN lsm34_event event
    ON event.submission_uid = value.submission_uid
   AND event.event_id = value.instance_key
JOIN public.canonical_element element
    ON element.id = value.canonical_element_id
LEFT JOIN public.team team
    ON team.uid = value.value_ref_uid
LEFT JOIN public.option_value option_value
    ON option_value.uid = value.value_ref_uid
   AND option_value.deleted_at IS NULL
WHERE lower(element.safe_name) IN (
    'workdays',
    'visitdate',
    'team',
    'cumulative_covered_villages',
    'cumulative_remaining_villages',
    'cumulative_performance_ratio',
    'temporarily_managed_habitats',
    'permanently_managed_habitats',
    'habitats_requiring_heavy_equipment',
    'initiatively_managed_habitats',
    'local_authorities_managed_habitats',
    'total_tires_collected',
    'community_initiative_teams',
    'community_initiative_teams_members',
    'official_initiative_parties'
);

CREATE UNIQUE INDEX lsm34_value_tall_uidx
    ON lsm34_value (tall_id);
CREATE INDEX lsm34_value_event_idx
    ON lsm34_value (submission_uid, event_id);
ANALYZE lsm34_value;

CREATE TEMP TABLE lsm34_expected_event ON COMMIT DROP AS
SELECT
    event.submission_uid,
    event.event_id,
    event.parent_event_id,
    event.event_ce_id,
    CASE
        WHEN event.parent_event_id IS NULL THEN 'submission_root'
        ELSE 'reported_team_entry'
    END AS event_role,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'workdays'
    ) AS workday_canonical_element_id,
    max(value.value_ref_uid) FILTER (
        WHERE value.safe_name = 'workdays'
    ) AS event_workday_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE value.safe_name = 'workdays'
    ) AS event_workday_code,
    max(value.resolved_option_sort_order) FILTER (
        WHERE value.safe_name = 'workdays'
    ) AS event_workday_sort_order,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'visitdate'
    ) AS visitdate_canonical_element_id,
    max(value.value_text) FILTER (
        WHERE value.safe_name = 'visitdate'
    ) AS event_visitdate_text,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'team'
    ) AS selected_field_team_canonical_element_id,
    max(value.value_ref_uid) FILTER (
        WHERE value.safe_name = 'team'
    ) AS selected_field_team_uid,
    max(value.resolved_team_code) FILTER (
        WHERE value.safe_name = 'team'
    ) AS selected_field_team_code,
    max(value.resolved_team_name) FILTER (
        WHERE value.safe_name = 'team'
    ) AS selected_field_team_name,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'cumulative_covered_villages'
    ) AS cumulative_covered_villages_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'cumulative_covered_villages'
    ) AS cumulative_covered_villages,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'cumulative_remaining_villages'
    ) AS cumulative_remaining_villages_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'cumulative_remaining_villages'
    ) AS cumulative_remaining_villages,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'cumulative_performance_ratio'
    ) AS cumulative_performance_ratio_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'cumulative_performance_ratio'
    ) AS cumulative_performance_ratio,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'temporarily_managed_habitats'
    ) AS temporarily_managed_habitats_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'temporarily_managed_habitats'
    ) AS temporarily_managed_habitats,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'permanently_managed_habitats'
    ) AS permanently_managed_habitats_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'permanently_managed_habitats'
    ) AS permanently_managed_habitats,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'habitats_requiring_heavy_equipment'
    ) AS habitats_requiring_heavy_equipment_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'habitats_requiring_heavy_equipment'
    ) AS habitats_requiring_heavy_equipment,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'initiatively_managed_habitats'
    ) AS initiatively_managed_habitats_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'initiatively_managed_habitats'
    ) AS initiatively_managed_habitats,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'local_authorities_managed_habitats'
    ) AS local_authorities_managed_habitats_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'local_authorities_managed_habitats'
    ) AS local_authorities_managed_habitats,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'total_tires_collected'
    ) AS total_tires_collected_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'total_tires_collected'
    ) AS total_tires_collected,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'community_initiative_teams'
    ) AS community_initiative_teams_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'community_initiative_teams'
    ) AS community_initiative_teams,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'community_initiative_teams_members'
    ) AS community_initiative_team_members_canonical_element_id,
    max(value.value_number) FILTER (
        WHERE value.safe_name = 'community_initiative_teams_members'
    ) AS community_initiative_team_members,
    max(value.canonical_element_id) FILTER (
        WHERE value.safe_name = 'official_initiative_parties'
    ) AS official_initiative_parties_canonical_element_id,
    max(value.value_text) FILTER (
        WHERE value.safe_name = 'official_initiative_parties'
    ) AS official_initiative_parties_text
FROM lsm34_event event
LEFT JOIN lsm34_value value
    ON value.submission_uid = event.submission_uid
   AND value.event_id = event.event_id
GROUP BY
    event.submission_uid,
    event.event_id,
    event.parent_event_id,
    event.event_ce_id;

CREATE UNIQUE INDEX lsm34_expected_event_uidx
    ON lsm34_expected_event (submission_uid, event_id);
ANALYZE lsm34_expected_event;

CREATE TEMP TABLE lsm34_root_context ON COMMIT DROP AS
SELECT
    event.submission_uid,
    max(event.workday_canonical_element_id) AS workday_canonical_element_id,
    max(event.event_workday_option_uid) AS workday_option_uid,
    max(event.event_workday_code) AS workday_code,
    max(event.event_workday_sort_order) AS workday_sort_order,
    max(event.visitdate_canonical_element_id)
        AS visitdate_canonical_element_id,
    max(event.event_visitdate_text) AS visitdate_text
FROM lsm34_expected_event event
WHERE event.event_role = 'submission_root'
GROUP BY event.submission_uid;

CREATE UNIQUE INDEX lsm34_root_context_uidx
    ON lsm34_root_context (submission_uid);
ANALYZE lsm34_root_context;

CREATE TEMP TABLE lsm34_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

INSERT INTO lsm34_failure
SELECT
    'active_supervision_event_conservation',
    abs(
        (SELECT count(*) FROM lsm34_event)
        - (SELECT count(*) FROM lsm_work.lsm_supervision_event_fact)
    );

INSERT INTO lsm34_failure
SELECT
    'unique_supervision_event_key',
    count(*)
FROM (
    SELECT supervision_event_key
    FROM lsm_work.lsm_supervision_event_fact
    GROUP BY supervision_event_key
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm34_failure
SELECT
    'unique_submission_event',
    count(*)
FROM (
    SELECT submission_uid, event_id
    FROM lsm_work.lsm_supervision_event_fact
    GROUP BY submission_uid, event_id
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm34_failure
SELECT
    'source_event_identity_and_role',
    (
        SELECT count(*)
        FROM lsm34_expected_event source
        LEFT JOIN lsm_work.lsm_supervision_event_fact fact
            ON fact.submission_uid = source.submission_uid
           AND fact.event_id = source.event_id
        WHERE fact.supervision_event_key IS NULL
           OR fact.parent_event_id IS DISTINCT FROM source.parent_event_id
           OR fact.event_ce_id IS DISTINCT FROM source.event_ce_id
           OR fact.event_role IS DISTINCT FROM source.event_role
    ) + (
        SELECT count(*)
        FROM lsm_work.lsm_supervision_event_fact fact
        LEFT JOIN lsm34_expected_event source
            ON source.submission_uid = fact.submission_uid
           AND source.event_id = fact.event_id
        WHERE source.event_id IS NULL
    );

INSERT INTO lsm34_failure
SELECT
    'one_root_per_active_submission',
    count(*)
FROM (
    SELECT
        submission.submission_uid,
        count(event.event_id) FILTER (
            WHERE event.event_role = 'submission_root'
        ) AS root_count
    FROM lsm34_submission submission
    LEFT JOIN lsm34_expected_event event
        ON event.submission_uid = submission.submission_uid
    GROUP BY submission.submission_uid
    HAVING count(event.event_id) FILTER (
        WHERE event.event_role = 'submission_root'
    ) <> 1
) invalid;

INSERT INTO lsm34_failure
SELECT
    'duplicate_consumed_field_within_event',
    count(*)
FROM (
    SELECT submission_uid, event_id, safe_name
    FROM lsm34_value
    GROUP BY submission_uid, event_id, safe_name
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm34_failure
SELECT
    'event_local_typed_value_parity',
    count(*)
FROM lsm34_expected_event source
JOIN lsm_work.lsm_supervision_event_fact fact
    ON fact.submission_uid = source.submission_uid
   AND fact.event_id = source.event_id
WHERE fact.selected_field_team_canonical_element_id
          IS DISTINCT FROM source.selected_field_team_canonical_element_id
   OR fact.selected_field_team_uid
          IS DISTINCT FROM source.selected_field_team_uid
   OR fact.selected_field_team_code
          IS DISTINCT FROM source.selected_field_team_code
   OR fact.selected_field_team_name
          IS DISTINCT FROM source.selected_field_team_name
   OR fact.cumulative_covered_villages_canonical_element_id
          IS DISTINCT FROM
             source.cumulative_covered_villages_canonical_element_id
   OR fact.cumulative_covered_villages
          IS DISTINCT FROM source.cumulative_covered_villages
   OR fact.cumulative_remaining_villages_canonical_element_id
          IS DISTINCT FROM
             source.cumulative_remaining_villages_canonical_element_id
   OR fact.cumulative_remaining_villages
          IS DISTINCT FROM source.cumulative_remaining_villages
   OR fact.cumulative_performance_ratio_canonical_element_id
          IS DISTINCT FROM
             source.cumulative_performance_ratio_canonical_element_id
   OR fact.cumulative_performance_ratio
          IS DISTINCT FROM source.cumulative_performance_ratio
   OR fact.temporarily_managed_habitats_canonical_element_id
          IS DISTINCT FROM
             source.temporarily_managed_habitats_canonical_element_id
   OR fact.temporarily_managed_habitats
          IS DISTINCT FROM source.temporarily_managed_habitats
   OR fact.permanently_managed_habitats_canonical_element_id
          IS DISTINCT FROM
             source.permanently_managed_habitats_canonical_element_id
   OR fact.permanently_managed_habitats
          IS DISTINCT FROM source.permanently_managed_habitats
   OR fact.habitats_requiring_heavy_equipment_canonical_element_id
          IS DISTINCT FROM
             source.habitats_requiring_heavy_equipment_canonical_element_id
   OR fact.habitats_requiring_heavy_equipment
          IS DISTINCT FROM source.habitats_requiring_heavy_equipment
   OR fact.initiatively_managed_habitats_canonical_element_id
          IS DISTINCT FROM
             source.initiatively_managed_habitats_canonical_element_id
   OR fact.initiatively_managed_habitats
          IS DISTINCT FROM source.initiatively_managed_habitats
   OR fact.local_authorities_managed_habitats_canonical_element_id
          IS DISTINCT FROM
             source.local_authorities_managed_habitats_canonical_element_id
   OR fact.local_authorities_managed_habitats
          IS DISTINCT FROM source.local_authorities_managed_habitats
   OR fact.total_tires_collected_canonical_element_id
          IS DISTINCT FROM source.total_tires_collected_canonical_element_id
   OR fact.total_tires_collected
          IS DISTINCT FROM source.total_tires_collected
   OR fact.community_initiative_teams_canonical_element_id
          IS DISTINCT FROM
             source.community_initiative_teams_canonical_element_id
   OR fact.community_initiative_teams
          IS DISTINCT FROM source.community_initiative_teams
   OR fact.community_initiative_team_members_canonical_element_id
          IS DISTINCT FROM
             source.community_initiative_team_members_canonical_element_id
   OR fact.community_initiative_team_members
          IS DISTINCT FROM source.community_initiative_team_members
   OR fact.official_initiative_parties_canonical_element_id
          IS DISTINCT FROM
             source.official_initiative_parties_canonical_element_id
   OR fact.official_initiative_parties_text
          IS DISTINCT FROM source.official_initiative_parties_text;

INSERT INTO lsm34_failure
SELECT
    'root_context_propagation',
    count(*)
FROM lsm_work.lsm_supervision_event_fact fact
JOIN lsm34_root_context root
    ON root.submission_uid = fact.submission_uid
WHERE fact.workday_canonical_element_id
          IS DISTINCT FROM root.workday_canonical_element_id
   OR fact.workday_option_uid IS DISTINCT FROM root.workday_option_uid
   OR fact.workday_code IS DISTINCT FROM root.workday_code
   OR fact.workday_sort_order IS DISTINCT FROM root.workday_sort_order
   OR fact.visitdate_canonical_element_id
          IS DISTINCT FROM root.visitdate_canonical_element_id
   OR fact.source_date_text IS DISTINCT FROM root.visitdate_text;

INSERT INTO lsm34_failure
SELECT
    'reported_team_required_values',
    count(*)
FROM lsm_work.lsm_supervision_event_fact fact
WHERE fact.event_role = 'reported_team_entry'
  AND (
       fact.selected_field_team_uid IS NULL
    OR fact.cumulative_covered_villages IS NULL
    OR fact.cumulative_remaining_villages IS NULL
    OR fact.cumulative_performance_ratio IS NULL
    OR fact.temporarily_managed_habitats IS NULL
    OR fact.permanently_managed_habitats IS NULL
    OR fact.habitats_requiring_heavy_equipment IS NULL
    OR fact.initiatively_managed_habitats IS NULL
    OR fact.local_authorities_managed_habitats IS NULL
    OR fact.total_tires_collected IS NULL
    OR fact.community_initiative_teams IS NULL
    OR fact.community_initiative_team_members IS NULL
    OR NULLIF(trim(fact.official_initiative_parties_text), '') IS NULL
  );

INSERT INTO lsm34_failure
SELECT
    'root_selected_team_absent',
    count(*)
FROM lsm_work.lsm_supervision_event_fact fact
WHERE fact.event_role = 'submission_root'
  AND (
       fact.selected_field_team_uid IS NOT NULL
    OR fact.field_team_person_filter_label IS NOT NULL
  );

INSERT INTO lsm34_failure
SELECT
    'person_identity_row_preservation',
    count(*)
FROM lsm_work.lsm_supervision_event_fact fact
WHERE fact.recorded_creator_login IS NULL
   OR fact.recorded_creator_app_user_uid IS NULL
   OR fact.recorded_creator_first_name IS NULL
   OR fact.submitting_supervisor_team_uid IS NULL
   OR fact.operational_supervisor_person_filter_label IS NULL
   OR (
       fact.event_role = 'reported_team_entry'
       AND fact.field_team_person_filter_label IS NULL
   );

INSERT INTO lsm34_failure
SELECT
    'repeated_report_group_conservation',
    count(*)
FROM (
    SELECT
        source.team_uid AS supervisor_team_uid,
        expected.selected_field_team_uid,
        root.workday_option_uid,
        count(DISTINCT source.submission_uid) AS source_submissions,
        count(DISTINCT fact.submission_uid) AS fact_submissions
    FROM lsm34_submission source
    JOIN lsm34_expected_event expected
        ON expected.submission_uid = source.submission_uid
       AND expected.event_role = 'reported_team_entry'
    JOIN lsm34_root_context root
        ON root.submission_uid = source.submission_uid
    LEFT JOIN lsm_work.lsm_supervision_event_fact fact
        ON fact.submission_uid = source.submission_uid
       AND fact.event_id = expected.event_id
    GROUP BY
        source.team_uid,
        expected.selected_field_team_uid,
        root.workday_option_uid
    HAVING count(DISTINCT source.submission_uid)
           <> count(DISTINCT fact.submission_uid)
) mismatch;

INSERT INTO lsm34_failure
SELECT
    'canonical_selector_uniqueness',
    count(*)
FROM (
    SELECT lower(element.safe_name)
    FROM public.canonical_element element
    WHERE element.template_uid = 'QIMwgBqVsqW'
      AND lower(element.safe_name) IN (
          'workdays',
          'visitdate',
          'team',
          'cumulative_covered_villages',
          'cumulative_remaining_villages',
          'cumulative_performance_ratio',
          'temporarily_managed_habitats',
          'permanently_managed_habitats',
          'habitats_requiring_heavy_equipment',
          'initiatively_managed_habitats',
          'local_authorities_managed_habitats',
          'total_tires_collected',
          'community_initiative_teams',
          'community_initiative_teams_members',
          'official_initiative_parties'
      )
    GROUP BY lower(element.safe_name)
    HAVING count(*) <> 1
) invalid;

INSERT INTO lsm34_failure
SELECT
    'supporting_parties_typed_as_text',
    count(*)
FROM public.canonical_element element
WHERE element.template_uid = 'QIMwgBqVsqW'
  AND lower(element.safe_name) = 'official_initiative_parties'
  AND upper(element.data_type) <> 'TEXT';

INSERT INTO lsm34_failure
SELECT
    'forbidden_fact_columns',
    count(*)
FROM pg_attribute column_attribute
WHERE column_attribute.attrelid =
      'lsm_work.lsm_supervision_event_fact'::regclass
  AND column_attribute.attnum > 0
  AND NOT column_attribute.attisdropped
  AND (
      column_attribute.attname IN (
          'canonical_values_json',
          'event_value_count',
          'official_initiative_parties_json',
          'derived_covered_ratio',
          'latest_report_rank',
          'submission_context_district_uid',
          'submission_context_district_code',
          'submission_context_district_name',
          'submission_context_subdistrict_uid',
          'submission_context_subdistrict_code',
          'submission_context_subdistrict_name'
      )
      OR column_attribute.attname LIKE '%quality%'
  );

INSERT INTO lsm34_failure
SELECT
    'forbidden_source_dependencies',
    CASE
        WHEN pg_get_viewdef(
            'lsm_work.lsm_supervision_event_fact_source'::regclass,
            true
        ) ~* (
            'lsm_supervision_observed_detail|'
            'lsm_supervision_progress|pivot\\.|form_data'
        ) THEN 1
        ELSE 0
    END;

DO $$
DECLARE
    failure_summary text;
BEGIN
    SELECT string_agg(
               check_name || '=' || failure_count,
               ', ' ORDER BY check_name
           )
    INTO failure_summary
    FROM lsm34_failure
    WHERE failure_count <> 0;

    IF failure_summary IS NOT NULL THEN
        RAISE EXCEPTION
            'LSM supervision event fact acceptance failed: %',
            failure_summary;
    END IF;
END;
$$;

SELECT check_name, failure_count
FROM lsm34_failure
ORDER BY check_name;

SELECT
    count(*) AS active_event_rows,
    count(*) FILTER (WHERE event_role = 'submission_root') AS root_rows,
    count(*) FILTER (WHERE event_role = 'reported_team_entry')
        AS reported_team_entry_rows,
    count(DISTINCT submission_uid) AS active_submissions,
    count(DISTINCT submitting_supervisor_team_uid)
        AS submitting_supervisors,
    count(DISTINCT selected_field_team_uid)
        AS selected_field_teams,
    count(*) FILTER (
        WHERE event_role = 'reported_team_entry'
          AND NULLIF(trim(official_initiative_parties_text), '') IS NOT NULL
    ) AS supporting_parties_text_rows
FROM lsm_work.lsm_supervision_event_fact;

SELECT
    workday_code,
    count(*) FILTER (WHERE event_role = 'reported_team_entry')
        AS reported_team_entries,
    count(DISTINCT submitting_supervisor_team_uid) FILTER (
        WHERE event_role = 'reported_team_entry'
    ) AS supervisors_reporting,
    count(DISTINCT selected_field_team_uid) FILTER (
        WHERE event_role = 'reported_team_entry'
    ) AS field_teams_reported,
    sum(temporarily_managed_habitats) AS submitted_temporary,
    sum(permanently_managed_habitats) AS submitted_permanent,
    sum(initiatively_managed_habitats) AS submitted_initiative,
    sum(local_authorities_managed_habitats)
        AS submitted_local_authority,
    sum(habitats_requiring_heavy_equipment)
        AS submitted_requiring_heavy_equipment,
    sum(total_tires_collected) AS submitted_tires,
    sum(community_initiative_teams) AS submitted_community_teams,
    sum(community_initiative_team_members)
        AS submitted_community_participants
FROM lsm_work.lsm_supervision_event_fact
WHERE production_classification = 'production'
GROUP BY workday_code, workday_sort_order
ORDER BY workday_sort_order;

ROLLBACK;
\timing off
