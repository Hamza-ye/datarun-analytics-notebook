-- Profile only canonical fields consumed by the July 2026 LSM operational
-- metrics across observed template versions.
--
-- This is a rollback-only evidence script. Temporary objects are used to keep
-- each source slice small and reusable; no persistent object is changed.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '2min';

\echo 'LSM13-00 target identity and current source boundary'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    clock_timestamp() AS checked_at;

CREATE TEMP TABLE lsm13_template_role (
    operational_role text PRIMARY KEY,
    template_uid text NOT NULL UNIQUE
) ON COMMIT DROP;

INSERT INTO lsm13_template_role VALUES
    ('field_work', 'Eelt7ZePvz0'),
    ('supervision', 'QIMwgBqVsqW'),
    ('larvicide_movement', 'gGyX1CVnOaw'),
    ('outdoor_entomology', 'Ls9TW9eSlYH'),
    ('indoor_entomology', 'ONIaOpzoYAe');

SELECT
    role.operational_role,
    template.uid AS template_uid,
    template.code AS template_code,
    template.version_number AS current_version_number,
    template.version_uid AS current_version_uid,
    count(DISTINCT submission.uid) FILTER (
        WHERE NOT COALESCE(submission.deleted, false)
          AND submission.deleted_at IS NULL
    ) AS active_activity_submissions,
    count(DISTINCT submission.template_version_uid) FILTER (
        WHERE NOT COALESCE(submission.deleted, false)
          AND submission.deleted_at IS NULL
    ) AS observed_version_count
FROM lsm13_template_role role
JOIN public.data_template template
    ON template.uid = role.template_uid
LEFT JOIN public.data_submission submission
    ON submission.activity_uid = 'GipTtuKF85W'
   AND submission.template_uid = role.template_uid
GROUP BY
    role.operational_role,
    template.uid,
    template.code,
    template.version_number,
    template.version_uid
ORDER BY role.operational_role;

\echo 'LSM13-01 consumed metric-field selector inventory'
CREATE TEMP TABLE lsm13_metric_field_role (
    selector_key text PRIMARY KEY,
    operational_role text NOT NULL,
    template_uid text NOT NULL,
    metric_field_role text NOT NULL,
    selector_kind text NOT NULL CHECK (
        selector_kind IN ('safe_name', 'canonical_path')
    ),
    selector_value text NOT NULL,
    expected_location text NOT NULL CHECK (
        expected_location IN ('root', 'detail')
    ),
    compatibility_requirement text NOT NULL CHECK (
        compatibility_requirement IN (
            'required_when_version_observed',
            'compatible_if_present'
        )
    ),
    value_semantics text NOT NULL,
    unit_semantics text
) ON COMMIT DROP;

INSERT INTO lsm13_metric_field_role VALUES
    ('field.workday', 'field_work', 'Eelt7ZePvz0', 'workday', 'safe_name', 'workdays', 'root', 'required_when_version_observed', 'campaign workday option', NULL),
    ('field.visit_date', 'field_work', 'Eelt7ZePvz0', 'source_date', 'safe_name', 'visitdate', 'root', 'compatible_if_present', 'source-selected visit date', 'date'),
    ('field.execution_date', 'field_work', 'Eelt7ZePvz0', 'source_date', 'safe_name', 'executiondate', 'root', 'compatible_if_present', 'source-selected execution date', 'date'),
    ('field.breeding_sites_present', 'field_work', 'Eelt7ZePvz0', 'breeding_sites_present', 'safe_name', 'presence_of_breeding_sites', 'root', 'required_when_version_observed', 'breeding-site presence', NULL),
    ('field.habitat_count', 'field_work', 'Eelt7ZePvz0', 'reported_breeding_habitat_count', 'safe_name', 'breeding_habitats_count', 'detail', 'required_when_version_observed', 'reported habitat count', 'count'),
    ('field.larval_presence', 'field_work', 'Eelt7ZePvz0', 'larval_stage_presence', 'safe_name', 'larval_stage_presence', 'detail', 'required_when_version_observed', 'larval presence', NULL),
    ('field.intervention', 'field_work', 'Eelt7ZePvz0', 'lsm_type', 'safe_name', 'lsm_type', 'detail', 'required_when_version_observed', 'intervention option set', NULL),
    ('field.indoor_lsm', 'field_work', 'Eelt7ZePvz0', 'indoor_lsm', 'safe_name', 'indoor_lsm_yesno', 'detail', 'required_when_version_observed', 'indoor LSM flag', NULL),
    ('field.sample_collected', 'field_work', 'Eelt7ZePvz0', 'larval_sample_collected', 'safe_name', 'larval_sample_collected', 'detail', 'required_when_version_observed', 'larval sample collected flag', NULL),
    ('field.temphos', 'field_work', 'Eelt7ZePvz0', 'reported_temphos', 'safe_name', 'temphos_ml', 'detail', 'required_when_version_observed', 'reported field temphos quantity', 'millilitre'),
    ('field.growth_regulator', 'field_work', 'Eelt7ZePvz0', 'reported_growth_regulator', 'safe_name', 'growth_regulator_grams', 'detail', 'required_when_version_observed', 'reported growth regulator quantity', 'gram'),
    ('field.other_parties', 'field_work', 'Eelt7ZePvz0', 'other_parties_participated', 'safe_name', 'other_parties_participated', 'detail', 'required_when_version_observed', 'other-party participation flag', NULL),

    ('supervision.workday', 'supervision', 'QIMwgBqVsqW', 'workday', 'safe_name', 'workdays', 'root', 'required_when_version_observed', 'campaign workday option', NULL),
    ('supervision.visit_date', 'supervision', 'QIMwgBqVsqW', 'source_date', 'safe_name', 'visitdate', 'root', 'compatible_if_present', 'source-selected visit date', 'date'),
    ('supervision.execution_date', 'supervision', 'QIMwgBqVsqW', 'source_date', 'safe_name', 'executiondate', 'root', 'compatible_if_present', 'source-selected execution date', 'date'),
    ('supervision.team', 'supervision', 'QIMwgBqVsqW', 'selected_field_team', 'safe_name', 'team', 'detail', 'required_when_version_observed', 'selected field-team reference', NULL),
    ('supervision.covered', 'supervision', 'QIMwgBqVsqW', 'cumulative_covered', 'safe_name', 'cumulative_covered_villages', 'detail', 'required_when_version_observed', 'source-reported cumulative covered targets', 'count'),
    ('supervision.remaining', 'supervision', 'QIMwgBqVsqW', 'cumulative_remaining', 'safe_name', 'cumulative_remaining_villages', 'detail', 'required_when_version_observed', 'source-reported cumulative remaining targets', 'count'),
    ('supervision.ratio', 'supervision', 'QIMwgBqVsqW', 'cumulative_performance_ratio', 'safe_name', 'cumulative_performance_ratio', 'detail', 'required_when_version_observed', 'source-reported cumulative percentage', 'percent'),
    ('supervision.temporary', 'supervision', 'QIMwgBqVsqW', 'temporarily_managed_habitats', 'safe_name', 'temporarily_managed_habitats', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.permanent', 'supervision', 'QIMwgBqVsqW', 'permanently_managed_habitats', 'safe_name', 'permanently_managed_habitats', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.heavy_equipment', 'supervision', 'QIMwgBqVsqW', 'habitats_requiring_heavy_equipment', 'safe_name', 'habitats_requiring_heavy_equipment', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.initiative', 'supervision', 'QIMwgBqVsqW', 'initiatively_managed_habitats', 'safe_name', 'initiatively_managed_habitats', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.local_authorities', 'supervision', 'QIMwgBqVsqW', 'local_authorities_managed_habitats', 'safe_name', 'local_authorities_managed_habitats', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.tires', 'supervision', 'QIMwgBqVsqW', 'total_tires_collected', 'safe_name', 'total_tires_collected', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.community_teams', 'supervision', 'QIMwgBqVsqW', 'community_initiative_teams', 'safe_name', 'community_initiative_teams', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.community_members', 'supervision', 'QIMwgBqVsqW', 'community_initiative_team_members', 'safe_name', 'community_initiative_teams_members', 'detail', 'required_when_version_observed', 'reported management output', 'count'),
    ('supervision.official_parties', 'supervision', 'QIMwgBqVsqW', 'official_initiative_parties', 'safe_name', 'official_initiative_parties', 'detail', 'required_when_version_observed', 'reported management output option set', NULL),

    ('larvicide.workday', 'larvicide_movement', 'gGyX1CVnOaw', 'workday', 'safe_name', 'workdays', 'root', 'required_when_version_observed', 'campaign workday option', NULL),
    ('larvicide.visit_date', 'larvicide_movement', 'gGyX1CVnOaw', 'source_date', 'safe_name', 'visitdate', 'root', 'compatible_if_present', 'source-selected visit date', 'date'),
    ('larvicide.execution_date', 'larvicide_movement', 'gGyX1CVnOaw', 'source_date', 'safe_name', 'executiondate', 'root', 'compatible_if_present', 'source-selected execution date', 'date'),
    ('larvicide.team', 'larvicide_movement', 'gGyX1CVnOaw', 'selected_field_team', 'safe_name', 'team', 'detail', 'required_when_version_observed', 'selected field-team reference', NULL),
    ('larvicide.product', 'larvicide_movement', 'gGyX1CVnOaw', 'larvicide_product', 'safe_name', 'larvicide', 'detail', 'required_when_version_observed', 'larvicide product option', NULL),
    ('larvicide.unit', 'larvicide_movement', 'gGyX1CVnOaw', 'submitted_unit', 'safe_name', 'larvicide_uom', 'detail', 'required_when_version_observed', 'submitted unit option', NULL),
    ('larvicide.movement', 'larvicide_movement', 'gGyX1CVnOaw', 'movement_type', 'safe_name', 'larvicidemovement', 'detail', 'required_when_version_observed', 'movement option', NULL),
    ('larvicide.opening', 'larvicide_movement', 'gGyX1CVnOaw', 'opening_quantity', 'safe_name', 'opening', 'detail', 'required_when_version_observed', 'reported native quantity', 'submitted unit'),
    ('larvicide.delivered', 'larvicide_movement', 'gGyX1CVnOaw', 'delivered_quantity', 'safe_name', 'delivered_to_team', 'detail', 'required_when_version_observed', 'reported native quantity', 'submitted unit'),
    ('larvicide.consumed', 'larvicide_movement', 'gGyX1CVnOaw', 'consumed_quantity', 'safe_name', 'consumed_by_team', 'detail', 'required_when_version_observed', 'reported native quantity', 'submitted unit'),
    ('larvicide.remaining', 'larvicide_movement', 'gGyX1CVnOaw', 'remaining_quantity', 'safe_name', 'remaiining_with_team', 'detail', 'required_when_version_observed', 'reported native quantity', 'submitted unit'),
    ('larvicide.returned', 'larvicide_movement', 'gGyX1CVnOaw', 'returned_quantity', 'safe_name', 'returned_from_team', 'detail', 'required_when_version_observed', 'reported native quantity', 'submitted unit'),
    ('larvicide.closing', 'larvicide_movement', 'gGyX1CVnOaw', 'closing_quantity', 'safe_name', 'closing', 'detail', 'required_when_version_observed', 'reported native quantity', 'submitted unit'),

    ('outdoor.visit_date', 'outdoor_entomology', 'Ls9TW9eSlYH', 'source_date', 'safe_name', 'visitdate', 'root', 'compatible_if_present', 'source-selected visit date', 'date'),
    ('outdoor.execution_date', 'outdoor_entomology', 'Ls9TW9eSlYH', 'source_date', 'safe_name', 'executiondate', 'root', 'compatible_if_present', 'source-selected execution date', 'date'),
    ('outdoor.surveillance_type', 'outdoor_entomology', 'Ls9TW9eSlYH', 'surveillance_type', 'safe_name', 'entomologicalsurveillancetype', 'root', 'compatible_if_present', 'surveillance option', NULL),
    ('indoor.visit_date', 'indoor_entomology', 'ONIaOpzoYAe', 'source_date', 'safe_name', 'visitdate', 'root', 'compatible_if_present', 'source-selected visit date', 'date'),
    ('indoor.execution_date', 'indoor_entomology', 'ONIaOpzoYAe', 'source_date', 'safe_name', 'executiondate', 'root', 'compatible_if_present', 'source-selected execution date', 'date'),
    ('indoor.surveillance_type', 'indoor_entomology', 'ONIaOpzoYAe', 'surveillance_type', 'safe_name', 'entomologicalsurveillancetype', 'root', 'compatible_if_present', 'surveillance option', NULL),
    ('indoor.station', 'indoor_entomology', 'ONIaOpzoYAe', 'fixed_station', 'safe_name', 'fixedstationname', 'root', 'compatible_if_present', 'fixed-station label', NULL),
    ('indoor.mode', 'indoor_entomology', 'ONIaOpzoYAe', 'indoor_surveillance_mode', 'safe_name', 'indoor_surveillance_type', 'root', 'compatible_if_present', 'indoor surveillance option', NULL),
    ('indoor.method', 'indoor_entomology', 'ONIaOpzoYAe', 'collection_method', 'safe_name', 'mosquitocollectionmethod', 'root', 'compatible_if_present', 'collection method option', NULL),
    ('indoor.adult_presence', 'indoor_entomology', 'ONIaOpzoYAe', 'adult_mosquito_presence', 'safe_name', 'adult_mosquito_present', 'root', 'compatible_if_present', 'adult presence option', NULL),
    ('indoor.building_number', 'indoor_entomology', 'ONIaOpzoYAe', 'building_number', 'safe_name', 'buildingnumber', 'root', 'compatible_if_present', 'building number', 'count'),

    ('outdoor.habitats_explored', 'outdoor_entomology', 'Ls9TW9eSlYH', 'habitats_explored', 'canonical_path', 'habitats.HabitatsExplored', 'detail', 'compatible_if_present', 'explored habitat count', 'count'),
    ('outdoor.habitats_positive', 'outdoor_entomology', 'Ls9TW9eSlYH', 'habitats_positive', 'canonical_path', 'habitats.HabitatsPositive', 'detail', 'compatible_if_present', 'positive habitat count', 'count'),
    ('outdoor.reported_habitats', 'outdoor_entomology', 'Ls9TW9eSlYH', 'reported_breeding_habitats', 'canonical_path', 'habitats.breeding_habitats_count', 'detail', 'compatible_if_present', 'reported habitat count', 'count'),
    ('outdoor.larval_presence', 'outdoor_entomology', 'Ls9TW9eSlYH', 'larval_presence', 'canonical_path', 'habitats.Larval_stage_presence', 'detail', 'compatible_if_present', 'larval presence', NULL),
    ('outdoor.sample_sent', 'outdoor_entomology', 'Ls9TW9eSlYH', 'sample_sent', 'canonical_path', 'habitats.SampleSentToReferenceLab', 'detail', 'compatible_if_present', 'sample sent flag', NULL),
    ('outdoor.sample_collected', 'outdoor_entomology', 'Ls9TW9eSlYH', 'sample_collected', 'canonical_path', 'habitats.sample_collected', 'detail', 'compatible_if_present', 'sample collected option', NULL),
    ('outdoor.l4_density', 'outdoor_entomology', 'Ls9TW9eSlYH', 'l4_density', 'canonical_path', 'habitats.L4DensityPerDip', 'detail', 'compatible_if_present', 'L4 density', 'per dip'),
    ('outdoor.pupa_density', 'outdoor_entomology', 'Ls9TW9eSlYH', 'pupa_density', 'canonical_path', 'habitats.PupaDensityPerDip', 'detail', 'compatible_if_present', 'pupa density', 'per dip'),
    ('outdoor.species_multi', 'outdoor_entomology', 'Ls9TW9eSlYH', 'species_observed', 'canonical_path', 'habitats.MosquitoSpeciesMulti', 'detail', 'compatible_if_present', 'species option set', NULL),
    ('outdoor.larval_species_multi', 'outdoor_entomology', 'Ls9TW9eSlYH', 'species_observed', 'canonical_path', 'habitats.MultiLarvalMosquitoSpecies', 'detail', 'compatible_if_present', 'larval species option set', NULL),
    ('indoor.habitats_explored', 'indoor_entomology', 'ONIaOpzoYAe', 'habitats_explored', 'canonical_path', 'habitats.HabitatsExplored', 'detail', 'compatible_if_present', 'explored habitat count', 'count'),
    ('indoor.habitats_positive', 'indoor_entomology', 'ONIaOpzoYAe', 'habitats_positive', 'canonical_path', 'habitats.HabitatsPositive', 'detail', 'compatible_if_present', 'positive habitat count', 'count'),
    ('indoor.adult_collected', 'indoor_entomology', 'ONIaOpzoYAe', 'adult_mosquitoes_collected', 'canonical_path', 'adultClassification.NumberOfMosquitoesCollected', 'detail', 'compatible_if_present', 'adult mosquitoes collected', 'count'),
    ('indoor.adult_fed', 'indoor_entomology', 'ONIaOpzoYAe', 'fed_mosquitoes', 'canonical_path', 'adultClassification.FeedMosquitoesNumber', 'detail', 'compatible_if_present', 'fed mosquitoes', 'count'),
    ('indoor.adult_gravid', 'indoor_entomology', 'ONIaOpzoYAe', 'gravid_mosquitoes', 'canonical_path', 'adultClassification.GravidMosquitosNumber', 'detail', 'compatible_if_present', 'gravid mosquitoes', 'count'),
    ('indoor.adult_species', 'indoor_entomology', 'ONIaOpzoYAe', 'species_observed', 'canonical_path', 'adultClassification.AdultMosquitoSpecies', 'detail', 'compatible_if_present', 'adult species option', NULL),
    ('indoor.other_adult_species', 'indoor_entomology', 'ONIaOpzoYAe', 'species_observed', 'canonical_path', 'adultClassification.OtherAdultMosquitoSpecies', 'detail', 'compatible_if_present', 'other adult species text', NULL);

CREATE INDEX lsm13_metric_field_role_template_idx
    ON lsm13_metric_field_role (template_uid, selector_kind, selector_value);

SELECT
    operational_role,
    count(*) AS consumed_selector_count,
    count(*) FILTER (WHERE expected_location = 'root') AS root_selectors,
    count(*) FILTER (WHERE expected_location = 'detail') AS detail_selectors
FROM lsm13_metric_field_role
GROUP BY operational_role
ORDER BY operational_role;

\echo 'LSM13-02 observed version and version-field inventory'
CREATE TEMP TABLE lsm13_active_submission ON COMMIT DROP AS
SELECT
    submission.uid AS submission_uid,
    submission.template_uid,
    submission.template_version_uid,
    submission.template_version_no,
    role.operational_role
FROM public.data_submission submission
JOIN lsm13_template_role role
    ON role.template_uid = submission.template_uid
WHERE submission.activity_uid = 'GipTtuKF85W'
  AND NOT COALESCE(submission.deleted, false)
  AND submission.deleted_at IS NULL;

CREATE INDEX lsm13_active_submission_uid_idx
    ON lsm13_active_submission (submission_uid);
CREATE INDEX lsm13_active_submission_version_idx
    ON lsm13_active_submission (template_version_uid);
ANALYZE lsm13_active_submission;

SELECT
    submission.operational_role,
    submission.template_version_no AS stamped_version_number,
    submission.template_version_uid AS stamped_version_uid,
    version.version_number AS metadata_version_number,
    count(*) AS active_submissions,
    CASE
        WHEN version.uid IS NULL THEN 'version_metadata_missing'
        WHEN version.version_number IS DISTINCT FROM
             submission.template_version_no THEN 'version_number_mismatch'
        ELSE 'version_lineage_valid'
    END AS version_lineage_status
FROM lsm13_active_submission submission
LEFT JOIN public.data_template_version version
    ON version.uid = submission.template_version_uid
GROUP BY
    submission.operational_role,
    submission.template_version_no,
    submission.template_version_uid,
    version.version_number,
    version.uid
ORDER BY submission.operational_role, submission.template_version_no;

CREATE TEMP TABLE lsm13_configured_field ON COMMIT DROP AS
SELECT
    version.template_uid,
    version.uid AS template_version_uid,
    version.version_number,
    configured.field ->> 'id' AS source_field_id,
    configured.field ->> 'code' AS source_field_code,
    configured.field ->> 'name' AS source_field_name,
    configured.field ->> 'type' AS configured_type,
    configured.field ->> 'parent' AS configured_parent,
    configured.field ->> 'optionSet' AS configured_option_set_uid,
    COALESCE((configured.field ->> 'mandatory')::boolean, false)
        AS configured_mandatory_flag,
    CASE
        WHEN lower(COALESCE(configured.field ->> 'parent', '')) IN (
            '', 'mainsection'
        ) THEN regexp_replace(
            lower(configured.field ->> 'code'), '^de_', '', 'i'
        )
        ELSE lower(configured.field ->> 'parent') || '.' ||
             regexp_replace(
                 lower(configured.field ->> 'code'), '^de_', '', 'i'
             )
    END AS configured_canonical_path_candidate
FROM public.data_template_version version
JOIN (
    SELECT DISTINCT template_version_uid
    FROM lsm13_active_submission
) observed_version
    ON observed_version.template_version_uid = version.uid
CROSS JOIN LATERAL jsonb_array_elements(
    COALESCE(NULLIF(version.fields, '')::jsonb, '[]'::jsonb)
) AS configured(field);

CREATE INDEX lsm13_configured_field_path_idx
    ON lsm13_configured_field (
        template_uid,
        template_version_uid,
        configured_canonical_path_candidate
    );
ANALYZE lsm13_configured_field;

\echo 'LSM13-03 canonical resolution of every consumed selector'
CREATE TEMP TABLE lsm13_role_element ON COMMIT DROP AS
SELECT
    role.*,
    element.id AS canonical_element_id,
    element.safe_name,
    element.canonical_path,
    element.data_type,
    element.semantic_type,
    element.option_set_uid,
    element.parent_repeat_id,
    parent.canonical_path AS parent_repeat_path,
    count(element.id) OVER (PARTITION BY role.selector_key)
        AS canonical_candidate_count
FROM lsm13_metric_field_role role
LEFT JOIN public.canonical_element element
    ON element.template_uid = role.template_uid
   AND (
        (
            role.selector_kind = 'safe_name'
            AND lower(element.safe_name) = lower(role.selector_value)
        )
        OR
        (
            role.selector_kind = 'canonical_path'
            AND lower(element.canonical_path) = lower(role.selector_value)
        )
   )
LEFT JOIN public.canonical_element parent
    ON parent.id = element.parent_repeat_id;

CREATE INDEX lsm13_role_element_id_idx
    ON lsm13_role_element (canonical_element_id);
ANALYZE lsm13_role_element;

SELECT
    selector_key,
    operational_role,
    metric_field_role,
    selector_kind,
    selector_value,
    canonical_element_id,
    canonical_path,
    data_type,
    semantic_type,
    parent_repeat_path,
    option_set_uid,
    canonical_candidate_count,
    CASE
        WHEN canonical_candidate_count = 0
            THEN 'not_resolved'
        WHEN canonical_candidate_count = 1
            THEN 'resolved_unique'
        ELSE 'ambiguous'
    END AS canonical_resolution_status
FROM lsm13_role_element
ORDER BY operational_role, selector_key, canonical_element_id;

\echo 'LSM13-04 compatibility matrix by observed version and consumed field'
CREATE TEMP TABLE lsm13_version_compatibility ON COMMIT DROP AS
WITH observed_version AS (
    SELECT DISTINCT
        template_uid,
        template_version_uid,
        template_version_no,
        operational_role
    FROM lsm13_active_submission
)
SELECT
    version.operational_role,
    version.template_version_no,
    version.template_version_uid,
    role.selector_key,
    role.metric_field_role,
    role.compatibility_requirement,
    role.expected_location,
    role.canonical_element_id,
    role.canonical_path,
    role.data_type AS canonical_data_type,
    role.semantic_type,
    role.parent_repeat_path,
    role.option_set_uid AS canonical_option_set_uid,
    configured.source_field_id,
    configured.source_field_code,
    configured.configured_type,
    configured.configured_parent,
    configured.configured_option_set_uid,
    configured.configured_mandatory_flag,
    CASE
        WHEN role.canonical_candidate_count > 1 THEN 'ambiguous_canonical_role'
        WHEN role.canonical_element_id IS NULL THEN 'canonical_role_unresolved'
        WHEN configured.source_field_id IS NULL THEN 'not_configured_in_version'
        WHEN lower(COALESCE(configured.configured_parent, '')) IN (
                 '', 'mainsection'
             )
             AND role.expected_location <> 'root'
            THEN 'repeat_location_changed'
        WHEN lower(COALESCE(configured.configured_parent, '')) NOT IN (
                 '', 'mainsection'
             )
             AND role.expected_location <> 'detail'
            THEN 'repeat_location_changed'
        WHEN configured.configured_option_set_uid IS DISTINCT FROM
             role.option_set_uid
             AND (
                 configured.configured_option_set_uid IS NOT NULL
                 OR role.option_set_uid IS NOT NULL
             )
            THEN 'option_set_changed'
        ELSE 'compatible_configured_field'
    END AS compatibility_status
FROM observed_version version
JOIN lsm13_role_element role
    ON role.template_uid = version.template_uid
LEFT JOIN lsm13_configured_field configured
    ON configured.template_uid = version.template_uid
   AND configured.template_version_uid = version.template_version_uid
   AND lower(configured.configured_canonical_path_candidate) =
       lower(role.canonical_path);

SELECT *
FROM lsm13_version_compatibility
ORDER BY operational_role, template_version_no, selector_key;

\echo 'LSM13-05 relevant tall values, event placement, and cardinality'
CREATE TEMP TABLE lsm13_active_event ON COMMIT DROP AS
SELECT
    event.event_id,
    event.submission_uid,
    event.parent_event_id,
    event.event_ce_id
FROM public.events event
JOIN lsm13_active_submission submission
    ON submission.submission_uid = event.submission_uid
WHERE event.deleted_at IS NULL;

CREATE UNIQUE INDEX lsm13_active_event_id_idx
    ON lsm13_active_event (event_id);
CREATE INDEX lsm13_active_event_submission_idx
    ON lsm13_active_event (submission_uid);
ANALYZE lsm13_active_event;

CREATE TEMP TABLE lsm13_relevant_value ON COMMIT DROP AS
SELECT
    value.tall_id,
    submission.operational_role,
    submission.template_uid,
    submission.template_version_uid,
    submission.template_version_no,
    submission.submission_uid,
    value.instance_key,
    value.canonical_element_id,
    role.selector_key,
    role.metric_field_role,
    role.expected_location,
    role.canonical_path,
    role.data_type,
    role.semantic_type,
    role.option_set_uid,
    value.value_text,
    value.value_number,
    value.value_bool,
    value.value_json,
    value.value_ref_type,
    value.value_ref_uid,
    event.event_id,
    event.parent_event_id,
    CASE
        WHEN event.event_id IS NULL THEN 'event_missing'
        WHEN event.parent_event_id IS NULL THEN 'root'
        ELSE 'detail'
    END AS observed_location
FROM lsm13_active_submission submission
JOIN public.tall_canonical value
    ON value.submission_uid = submission.submission_uid
JOIN lsm13_role_element role
    ON role.canonical_element_id = value.canonical_element_id
   AND role.canonical_candidate_count = 1
LEFT JOIN lsm13_active_event event
    ON event.event_id = value.instance_key;

CREATE UNIQUE INDEX lsm13_relevant_value_tall_idx
    ON lsm13_relevant_value (tall_id);
CREATE INDEX lsm13_relevant_value_role_idx
    ON lsm13_relevant_value (selector_key, template_version_uid);
ANALYZE lsm13_relevant_value;

SELECT
    operational_role,
    template_version_no,
    selector_key,
    metric_field_role,
    expected_location,
    observed_location,
    count(*) AS tall_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT instance_key) AS instances,
    count(*) FILTER (
        WHERE value_text IS NULL
          AND value_number IS NULL
          AND value_bool IS NULL
          AND value_json IS NULL
          AND value_ref_uid IS NULL
    ) AS null_value_rows,
    count(*) FILTER (WHERE value_ref_uid IS NOT NULL) AS reference_rows,
    min(value_number) AS minimum_number,
    max(value_number) AS maximum_number,
    sum(value_number) AS numeric_sum
FROM lsm13_relevant_value
GROUP BY
    operational_role,
    template_version_no,
    selector_key,
    metric_field_role,
    expected_location,
    observed_location
ORDER BY operational_role, template_version_no, selector_key, observed_location;

\echo 'LSM13-06 option/reference and version-configuration consistency'
SELECT
    value.operational_role,
    value.template_version_no,
    value.selector_key,
    value.semantic_type,
    value.option_set_uid AS canonical_option_set_uid,
    configured.configured_option_set_uid,
    value.value_ref_type,
    count(*) AS reference_rows,
    count(*) FILTER (
        WHERE value.value_ref_uid IS NOT NULL
          AND value.semantic_type IN ('Option', 'MultiSelectOption')
          AND option_value.uid IS NULL
    ) AS unresolved_option_rows,
    count(*) FILTER (
        WHERE value.value_ref_uid IS NOT NULL
          AND value.semantic_type = 'Team'
          AND team.uid IS NULL
    ) AS unresolved_team_rows,
    count(DISTINCT option_value.code) AS observed_option_codes
FROM lsm13_relevant_value value
LEFT JOIN lsm13_configured_field configured
    ON configured.template_uid = value.template_uid
   AND configured.template_version_uid = value.template_version_uid
   AND lower(configured.configured_canonical_path_candidate) =
       lower(value.canonical_path)
LEFT JOIN public.option_value option_value
    ON option_value.uid = value.value_ref_uid
   AND option_value.deleted_at IS NULL
LEFT JOIN public.team team
    ON team.uid = value.value_ref_uid
GROUP BY
    value.operational_role,
    value.template_version_no,
    value.selector_key,
    value.semantic_type,
    value.option_set_uid,
    configured.configured_option_set_uid,
    value.value_ref_type
ORDER BY value.operational_role, value.template_version_no, value.selector_key;

\echo 'LSM13-07 exact source conservation into lsm_observed_value'
SELECT
    value.operational_role,
    value.template_version_no,
    value.selector_key,
    count(*) AS source_tall_rows,
    count(observed.tall_id) AS observed_value_rows,
    count(*) FILTER (WHERE observed.tall_id IS NULL)
        AS source_only_rows,
    count(*) FILTER (
        WHERE observed.tall_id IS NOT NULL
          AND observed.canonical_element_id IS DISTINCT FROM
              value.canonical_element_id
    ) AS canonical_id_mismatch_rows
FROM lsm13_relevant_value value
LEFT JOIN lsm_work.lsm_observed_value observed
    ON observed.tall_id = value.tall_id
GROUP BY value.operational_role, value.template_version_no, value.selector_key
ORDER BY value.operational_role, value.template_version_no, value.selector_key;

\echo 'LSM13-08 compatibility and conservation findings'
WITH finding AS (
    SELECT
        'ambiguous_consumed_selector'::text AS finding_code,
        count(*)::bigint AS issue_count,
        'A consumed selector must resolve to at most one canonical element.'::text
            AS interpretation
    FROM (
        SELECT selector_key
        FROM lsm13_role_element
        GROUP BY selector_key
        HAVING max(canonical_candidate_count) > 1
    ) issue

    UNION ALL

    SELECT
        'required_consumed_field_unresolved',
        count(*)::bigint,
        'A required consumed selector has no canonical element.'
    FROM lsm13_role_element
    WHERE compatibility_requirement = 'required_when_version_observed'
      AND canonical_candidate_count = 0

    UNION ALL

    SELECT
        'required_field_unavailable_in_observed_version',
        count(*)::bigint,
        'A required consumed field is absent from both the version JSON and canonical tall values.'
    FROM lsm13_version_compatibility compatibility
    LEFT JOIN (
        SELECT
            template_version_uid,
            selector_key,
            count(*) AS source_value_rows
        FROM lsm13_relevant_value
        GROUP BY template_version_uid, selector_key
    ) source
        ON source.template_version_uid = compatibility.template_version_uid
       AND source.selector_key = compatibility.selector_key
    WHERE compatibility.compatibility_requirement =
              'required_when_version_observed'
      AND compatibility.compatibility_status = 'not_configured_in_version'
      AND COALESCE(source.source_value_rows, 0) = 0

    UNION ALL

    SELECT
        'platform_root_field_emitted_outside_version_json',
        count(*)::bigint,
        'A required canonical root field is present in tall values although it is not listed in template-version JSON.'
    FROM lsm13_version_compatibility compatibility
    JOIN (
        SELECT
            template_version_uid,
            selector_key,
            count(*) AS source_value_rows
        FROM lsm13_relevant_value
        GROUP BY template_version_uid, selector_key
    ) source
        ON source.template_version_uid = compatibility.template_version_uid
       AND source.selector_key = compatibility.selector_key
    WHERE compatibility.compatibility_requirement =
              'required_when_version_observed'
      AND compatibility.expected_location = 'root'
      AND compatibility.compatibility_status = 'not_configured_in_version'
      AND source.source_value_rows > 0

    UNION ALL

    SELECT
        'consumed_field_semantic_change_candidate',
        count(*)::bigint,
        'Repeat placement or option meaning changed and requires targeted review.'
    FROM lsm13_version_compatibility
    WHERE compatibility_status IN (
        'ambiguous_canonical_role',
        'repeat_location_changed',
        'option_set_changed'
    )

    UNION ALL

    SELECT
        'relevant_tall_value_without_active_event',
        count(*)::bigint,
        'A relevant tall value has no matching active event; first investigate sync-set consistency.'
    FROM lsm13_relevant_value
    WHERE event_id IS NULL

    UNION ALL

    SELECT
        'relevant_value_at_unexpected_event_level',
        count(*)::bigint,
        'A relevant value is recorded at a different root/detail level than the consumed role.'
    FROM lsm13_relevant_value
    WHERE event_id IS NOT NULL
      AND expected_location <> observed_location

    UNION ALL

    SELECT
        'multiple_values_for_consumed_selector_instance',
        count(*)::bigint,
        'More than one value competes for one consumed selector in one event instance.'
    FROM (
        SELECT submission_uid, instance_key, selector_key
        FROM lsm13_relevant_value
        GROUP BY submission_uid, instance_key, selector_key
        HAVING count(*) > 1
    ) issue

    UNION ALL

    SELECT
        'source_value_missing_from_observed_layer',
        count(*)::bigint,
        'A relevant canonical value is not conserved into lsm_observed_value.'
    FROM lsm13_relevant_value value
    LEFT JOIN lsm_work.lsm_observed_value observed
        ON observed.tall_id = value.tall_id
    WHERE observed.tall_id IS NULL
)
SELECT *
FROM finding
ORDER BY finding_code;

ROLLBACK;
