-- Build row-conserving July 2026 LSM responsibility projections.
--
-- Recorded submission context, current assignment context, submitting team,
-- selected team, current managed-team reachability, operational supervisor,
-- and administrative geography remain separately named.

BEGIN;

CREATE SCHEMA IF NOT EXISTS lsm_work;

CREATE OR REPLACE VIEW lsm_work.lsm_field_authority_projection AS
SELECT
    md5('lsm_field_authority_projection:' || detail.field_detail_key)
        AS field_authority_key,
    detail.field_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.detail_event_id,
    detail.production_classification,
    detail.workday_option_uid,
    detail.workday_code,
    detail.source_date,
    submission.submission_created_date,
    submission.start_entry_time,
    submission.finished_entry_time,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid AS submitting_field_team_uid,
    detail.recorded_team_code AS submitting_field_team_code,
    detail.recorded_team_name AS submitting_field_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    submission.current_assignment_relationship_key,
    submission.current_assignment_relationship_status,
    submission.current_assignment_quality_status,
    submission.current_assignment_team_uid,
    submission.current_assignment_team_code,
    submission.current_assignment_target_org_unit_uid,
    submission.current_assignment_target_org_unit_code,
    submission.current_assignment_target_org_unit_name,
    submission.recorded_current_context_status,
    detail.operational_supervisor_team_uid,
    detail.operational_supervisor_team_code,
    detail.operational_supervisor_team_name,
    submission.current_manager_count,
    CASE
        WHEN COALESCE(submission.current_manager_count, 0) = 0
            THEN 'current_supervisor_missing'
        WHEN submission.current_manager_count > 1
            THEN 'multiple_current_supervisors'
        ELSE 'one_current_supervisor'
    END AS current_manager_relationship_status,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.district_uid,
    detail.district_code,
    detail.district_name,
    detail.subdistrict_uid,
    detail.subdistrict_code,
    detail.subdistrict_name,
    readiness.go_live_target_list_key,
    readiness.go_live_denominator_eligible_flag,
    readiness.live_target_list_key,
    readiness.live_denominator_eligible_flag,
    readiness.scope_change_status,
    detail.breeding_habitat_description,
    detail.breeding_habitat_type_option_uid,
    detail.breeding_habitat_type_code,
    detail.breeding_habitat_type_name,
    detail.breeding_habitat_length_option_uid,
    detail.breeding_habitat_length_code,
    detail.breeding_habitat_width_option_uid,
    detail.breeding_habitat_width_code,
    detail.breeding_habitat_depth_option_uid,
    detail.breeding_habitat_depth_code,
    detail.breeding_habitats_count,
    detail.larval_stage_presence,
    detail.lsm_type_json,
    detail.indoor_lsm_flag,
    detail.larval_sample_collected_flag,
    detail.larval_sample_id,
    detail.temphos_ml,
    detail.growth_regulator_grams,
    detail.household_name,
    detail.other_breeding_habitat,
    detail.other_parties_participated_flag,
    detail.detail_value_count,
    detail.all_values_in_current_model_flag,
    detail.submission_quality_status,
    CASE
        WHEN detail.submission_quality_status = 'unresolved'
            THEN 'unresolved'
        WHEN detail.submission_quality_status <> 'valid'
          OR submission.current_assignment_relationship_key IS NULL
          OR COALESCE(submission.current_manager_count, 0) <> 1
          OR readiness.readiness_key IS NULL
          OR readiness.live_target_list_key IS NULL
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS authority_quality_status
FROM lsm_work.lsm_field_work_observed_detail detail
JOIN lsm_work.lsm_observed_submission submission
    ON submission.submission_uid = detail.submission_uid
LEFT JOIN lsm_work.lsm_scope_readiness_projection readiness
    ON readiness.assignment_uid = detail.recorded_assignment_uid
   AND readiness.template_uid = detail.template_uid;

COMMENT ON VIEW lsm_work.lsm_field_authority_projection IS
    'One field breeding-source detail with recorded field-team/target context, separate current assignment and supervisor context, named scope memberships, geography, outputs, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_supervision_authority_projection AS
WITH current_management AS (
    SELECT
        manager.uid AS supervisor_team_uid,
        managed.uid AS selected_team_uid,
        count(*) AS current_relationship_count
    FROM public.team_managed_teams relationship
    JOIN public.team manager
        ON manager.id = relationship.team_id
    JOIN public.team managed
        ON managed.id = relationship.managed_team_id
    JOIN public.activity activity
        ON activity.id = manager.activity_id
    WHERE activity.uid = 'GipTtuKF85W'
      AND NOT COALESCE(manager.disabled, false)
      AND NOT COALESCE(managed.disabled, false)
    GROUP BY manager.uid, managed.uid
),
selected_team_scope AS (
    SELECT
        team_uid,
        count(DISTINCT assignment_uid) AS current_assignment_count,
        count(DISTINCT target_org_unit_uid) FILTER (
            WHERE go_live_denominator_eligible_flag
        ) AS go_live_target_count,
        count(DISTINCT target_org_unit_uid) FILTER (
            WHERE live_denominator_eligible_flag
        ) AS live_target_count
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE operational_role = 'field_work'
    GROUP BY team_uid
)
SELECT
    md5(
        'lsm_supervision_authority_projection:' ||
        detail.supervision_detail_key
    ) AS supervision_authority_key,
    detail.supervision_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.detail_event_id,
    detail.production_classification,
    detail.workday_option_uid,
    detail.workday_code,
    detail.source_date,
    submission.submission_created_date,
    submission.start_entry_time,
    submission.finished_entry_time,
    detail.recorded_assignment_uid,
    detail.submitting_supervisor_team_uid AS submitting_team_uid,
    detail.submitting_supervisor_team_code AS submitting_team_code,
    detail.submitting_supervisor_team_name AS submitting_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    submission.current_assignment_relationship_key,
    submission.current_assignment_relationship_status,
    submission.current_assignment_quality_status,
    submission.current_assignment_team_uid,
    submission.current_assignment_team_code,
    submission.current_assignment_target_org_unit_uid,
    submission.current_assignment_target_org_unit_code,
    submission.current_assignment_target_org_unit_name,
    submission.recorded_current_context_status,
    detail.submitting_supervisor_team_uid AS operational_supervisor_team_uid,
    detail.submitting_supervisor_team_code AS operational_supervisor_team_code,
    detail.submitting_supervisor_team_name AS operational_supervisor_team_name,
    detail.selected_team_uid,
    detail.selected_team_code,
    detail.selected_team_name,
    detail.selected_team_resolution_status,
    COALESCE(management.current_relationship_count, 0)
        AS selected_team_current_manager_relationship_count,
    CASE
        -- Every supervision detail requires its selected field team.
        WHEN detail.selected_team_uid IS NULL THEN 'selected_team_missing'
        WHEN detail.selected_team_resolution_status <>
             'resolved_or_raw_reference' THEN 'selected_team_unresolved'
        WHEN COALESCE(management.current_relationship_count, 0) = 0
            THEN 'selected_team_outside_current_supervisor_reach'
        WHEN management.current_relationship_count > 1
            THEN 'duplicate_current_management_relationship'
        ELSE 'selected_team_currently_managed'
    END AS selected_team_management_status,
    COALESCE(team_scope.current_assignment_count, 0)
        AS selected_team_current_assignment_count,
    COALESCE(team_scope.go_live_target_count, 0)
        AS selected_team_go_live_target_count,
    COALESCE(team_scope.live_target_count, 0)
        AS selected_team_live_target_count,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.cumulative_covered_villages,
    detail.cumulative_remaining_villages,
    detail.cumulative_performance_ratio,
    CASE
        WHEN detail.cumulative_covered_villages IS NULL
          OR detail.cumulative_remaining_villages IS NULL
          OR detail.cumulative_covered_villages
             + detail.cumulative_remaining_villages = 0
            THEN NULL
        ELSE detail.cumulative_covered_villages
             / (
                 detail.cumulative_covered_villages
                 + detail.cumulative_remaining_villages
             ) * 100
    END AS derived_covered_ratio,
    detail.temporarily_managed_habitats,
    detail.permanently_managed_habitats,
    detail.habitats_requiring_heavy_equipment,
    detail.initiatively_managed_habitats,
    detail.local_authorities_managed_habitats,
    detail.total_tires_collected,
    detail.community_initiative_teams,
    detail.community_initiative_team_members,
    detail.official_initiative_parties_json,
    detail.detail_value_count,
    detail.submission_quality_status,
    CASE
        -- Missing selected Team is unresolved for every supervision detail.
        WHEN detail.submission_quality_status = 'unresolved'
          OR detail.selected_team_uid IS NULL
          OR detail.selected_team_resolution_status <>
             'resolved_or_raw_reference'
            THEN 'unresolved'
        WHEN detail.submission_quality_status <> 'valid'
          OR submission.current_assignment_relationship_key IS NULL
          OR COALESCE(management.current_relationship_count, 0) <> 1
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS authority_quality_status
FROM lsm_work.lsm_supervision_observed_detail detail
JOIN lsm_work.lsm_observed_submission submission
    ON submission.submission_uid = detail.submission_uid
LEFT JOIN current_management management
    ON management.supervisor_team_uid =
       detail.submitting_supervisor_team_uid
   AND management.selected_team_uid = detail.selected_team_uid
LEFT JOIN selected_team_scope team_scope
    ON team_scope.team_uid = detail.selected_team_uid;

COMMENT ON VIEW lsm_work.lsm_supervision_authority_projection IS
    'One supervision detail with submitting supervisor, separately selected field team, current managed-team reachability, current selected-team scope counts, source-reported cumulative values, derived ratio, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_larvicide_authority_projection AS
WITH current_management AS (
    SELECT
        manager.uid AS supervisor_team_uid,
        managed.uid AS selected_team_uid,
        count(*) AS current_relationship_count
    FROM public.team_managed_teams relationship
    JOIN public.team manager
        ON manager.id = relationship.team_id
    JOIN public.team managed
        ON managed.id = relationship.managed_team_id
    JOIN public.activity activity
        ON activity.id = manager.activity_id
    WHERE activity.uid = 'GipTtuKF85W'
      AND NOT COALESCE(manager.disabled, false)
      AND NOT COALESCE(managed.disabled, false)
    GROUP BY manager.uid, managed.uid
),
selected_team_scope AS (
    SELECT
        team_uid,
        count(DISTINCT assignment_uid) AS current_assignment_count,
        count(DISTINCT target_org_unit_uid) FILTER (
            WHERE go_live_denominator_eligible_flag
        ) AS go_live_target_count,
        count(DISTINCT target_org_unit_uid) FILTER (
            WHERE live_denominator_eligible_flag
        ) AS live_target_count
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE operational_role = 'field_work'
    GROUP BY team_uid
)
SELECT
    md5(
        'lsm_larvicide_authority_projection:' ||
        detail.larvicide_movement_detail_key
    ) AS larvicide_authority_key,
    detail.larvicide_movement_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.detail_event_id,
    detail.production_classification,
    detail.workday_option_uid,
    detail.workday_code,
    submission.source_date,
    submission.submission_created_date,
    submission.start_entry_time,
    submission.finished_entry_time,
    detail.recorded_assignment_uid,
    detail.submitting_supervisor_team_uid AS submitting_team_uid,
    detail.submitting_supervisor_team_code AS submitting_team_code,
    detail.submitting_supervisor_team_name AS submitting_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    submission.current_assignment_relationship_key,
    submission.current_assignment_relationship_status,
    submission.current_assignment_quality_status,
    submission.current_assignment_team_uid,
    submission.current_assignment_team_code,
    submission.current_assignment_target_org_unit_uid,
    submission.current_assignment_target_org_unit_code,
    submission.current_assignment_target_org_unit_name,
    submission.recorded_current_context_status,
    detail.submitting_supervisor_team_uid AS operational_supervisor_team_uid,
    detail.submitting_supervisor_team_code AS operational_supervisor_team_code,
    detail.submitting_supervisor_team_name AS operational_supervisor_team_name,
    detail.selected_team_uid,
    detail.selected_team_code,
    detail.selected_team_name,
    detail.selected_team_resolution_status,
    COALESCE(management.current_relationship_count, 0)
        AS selected_team_current_manager_relationship_count,
    CASE
        WHEN lower(detail.movement_code) IN ('opening', 'closing')
            THEN 'selected_team_not_applicable_for_movement'
        WHEN detail.selected_team_uid IS NULL THEN 'selected_team_missing'
        WHEN detail.selected_team_resolution_status <>
             'resolved_or_raw_reference' THEN 'selected_team_unresolved'
        WHEN COALESCE(management.current_relationship_count, 0) = 0
            THEN 'selected_team_outside_current_supervisor_reach'
        WHEN management.current_relationship_count > 1
            THEN 'duplicate_current_management_relationship'
        ELSE 'selected_team_currently_managed'
    END AS selected_team_management_status,
    COALESCE(team_scope.current_assignment_count, 0)
        AS selected_team_current_assignment_count,
    COALESCE(team_scope.go_live_target_count, 0)
        AS selected_team_go_live_target_count,
    COALESCE(team_scope.live_target_count, 0)
        AS selected_team_live_target_count,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.larvicide_option_uid,
    detail.larvicide_code,
    detail.larvicide_name,
    detail.submitted_unit_option_uid,
    detail.submitted_unit_code,
    detail.submitted_unit_name,
    detail.movement_option_uid,
    detail.movement_code,
    detail.movement_name,
    detail.opening_quantity,
    detail.delivered_quantity,
    detail.consumed_quantity,
    detail.remaining_quantity,
    detail.returned_quantity,
    detail.closing_quantity,
    CASE
        WHEN lower(detail.larvicide_code) = 'limitor'
         AND lower(detail.submitted_unit_code) = 'gram' THEN 'gram'
        WHEN lower(detail.larvicide_code) = 'limitor'
         AND lower(detail.submitted_unit_code) = 'kg' THEN 'gram'
        WHEN lower(detail.larvicide_code) = 'temphos'
         AND lower(detail.submitted_unit_code) = 'ml' THEN 'ml'
        WHEN lower(detail.larvicide_code) = 'temphos'
         AND lower(detail.submitted_unit_code) = 'litre' THEN 'ml'
    END AS base_unit_code,
    CASE
        WHEN lower(detail.larvicide_code) = 'limitor'
         AND lower(detail.submitted_unit_code) = 'gram' THEN 1::numeric
        WHEN lower(detail.larvicide_code) = 'limitor'
         AND lower(detail.submitted_unit_code) = 'kg' THEN 1000::numeric
        WHEN lower(detail.larvicide_code) = 'temphos'
         AND lower(detail.submitted_unit_code) = 'ml' THEN 1::numeric
        WHEN lower(detail.larvicide_code) = 'temphos'
         AND lower(detail.submitted_unit_code) = 'litre' THEN 1000::numeric
    END AS unit_multiplier,
    CASE
        WHEN lower(detail.movement_code) = 'opening'
            THEN detail.opening_quantity
        WHEN lower(detail.movement_code) = 'returned'
            THEN detail.returned_quantity
        WHEN lower(detail.movement_code) = 'closing'
            THEN detail.closing_quantity
    END AS native_single_field_quantity,
    CASE
        WHEN lower(detail.movement_code) = 'journal'
            THEN detail.delivered_quantity
    END AS native_delivered_quantity,
    CASE
        WHEN lower(detail.movement_code) = 'journal'
            THEN detail.consumed_quantity
    END AS native_consumed_quantity,
    CASE
        WHEN lower(detail.movement_code) = 'journal'
            THEN detail.remaining_quantity
    END AS native_remaining_quantity,
    CASE
        WHEN lower(detail.movement_code) IN (
            'opening', 'returned', 'closing'
        ) THEN CASE lower(detail.movement_code)
            WHEN 'opening' THEN detail.opening_quantity
            WHEN 'returned' THEN detail.returned_quantity
            WHEN 'closing' THEN detail.closing_quantity
        END * CASE
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'gram' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'kg' THEN 1000::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'ml' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'litre' THEN 1000::numeric
        END
    END AS normalized_single_field_quantity,
    CASE WHEN lower(detail.movement_code) = 'journal'
        THEN detail.delivered_quantity * CASE
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'gram' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'kg' THEN 1000::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'ml' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'litre' THEN 1000::numeric
        END
    END AS normalized_delivered_quantity,
    CASE WHEN lower(detail.movement_code) = 'journal'
        THEN detail.consumed_quantity * CASE
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'gram' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'kg' THEN 1000::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'ml' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'litre' THEN 1000::numeric
        END
    END AS normalized_consumed_quantity,
    CASE WHEN lower(detail.movement_code) = 'journal'
        THEN detail.remaining_quantity * CASE
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'gram' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'limitor'
             AND lower(detail.submitted_unit_code) = 'kg' THEN 1000::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'ml' THEN 1::numeric
            WHEN lower(detail.larvicide_code) = 'temphos'
             AND lower(detail.submitted_unit_code) = 'litre' THEN 1000::numeric
        END
    END AS normalized_remaining_quantity,
    CASE
        WHEN detail.larvicide_code IS NULL
          OR detail.submitted_unit_code IS NULL
            THEN 'missing_product_or_unit'
        WHEN (
            lower(detail.larvicide_code),
            lower(detail.submitted_unit_code)
        ) IN (
            ('limitor', 'gram'),
            ('limitor', 'kg'),
            ('temphos', 'ml'),
            ('temphos', 'litre')
        ) THEN 'mapped_product_unit'
        ELSE 'unmapped_product_unit'
    END AS product_unit_status,
    detail.detail_value_count,
    detail.submission_quality_status,
    CASE
        WHEN detail.submission_quality_status = 'unresolved'
          OR (
              lower(detail.movement_code) IN ('journal', 'returned')
              AND (
                  detail.selected_team_uid IS NULL
                  OR detail.selected_team_resolution_status <>
                     'resolved_or_raw_reference'
              )
          )
            THEN 'unresolved'
        WHEN detail.submission_quality_status <> 'valid'
          OR submission.current_assignment_relationship_key IS NULL
          OR (
              lower(detail.movement_code) IN ('journal', 'returned')
              AND COALESCE(management.current_relationship_count, 0) <> 1
          )
          OR detail.larvicide_code IS NULL
          OR detail.submitted_unit_code IS NULL
          OR detail.movement_code IS NULL
          OR (
              lower(detail.larvicide_code),
              lower(detail.submitted_unit_code)
          ) NOT IN (
              ('limitor', 'gram'),
              ('limitor', 'kg'),
              ('temphos', 'ml'),
              ('temphos', 'litre')
          ) THEN 'valid_with_warning'
        ELSE 'valid'
    END AS authority_quality_status
FROM lsm_work.lsm_larvicide_movement_observed_detail detail
JOIN lsm_work.lsm_observed_submission submission
    ON submission.submission_uid = detail.submission_uid
LEFT JOIN current_management management
    ON management.supervisor_team_uid =
       detail.submitting_supervisor_team_uid
   AND management.selected_team_uid = detail.selected_team_uid
LEFT JOIN selected_team_scope team_scope
    ON team_scope.team_uid = detail.selected_team_uid;

COMMENT ON VIEW lsm_work.lsm_larvicide_authority_projection IS
    'One larvicide movement detail with submitting supervisor, selected field team and current reachability when applicable to journal/returned flows, explicit team-not-applicable status for supervisor-level opening/closing snapshots, raw/native quantities, accepted product-specific same-dimension normalization, diagnostics, and lineage; not an inventory ledger.';

CREATE OR REPLACE VIEW lsm_work.lsm_entomology_authority_projection AS
SELECT
    md5(
        'lsm_entomology_authority_projection:' ||
        detail.entomology_detail_key
    ) AS entomology_authority_key,
    detail.entomology_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.entomology_form_role,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.detail_event_id,
    detail.repeat_family,
    detail.production_classification,
    detail.entomology_phase,
    detail.source_date,
    submission.submission_created_date,
    submission.start_entry_time,
    submission.finished_entry_time,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid AS submitting_team_uid,
    detail.recorded_team_code AS submitting_team_code,
    detail.recorded_team_name AS submitting_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    submission.current_assignment_relationship_key,
    submission.current_assignment_relationship_status,
    submission.current_assignment_quality_status,
    submission.current_assignment_team_uid,
    submission.current_assignment_team_code,
    submission.current_assignment_target_org_unit_uid,
    submission.current_assignment_target_org_unit_code,
    submission.current_assignment_target_org_unit_name,
    submission.recorded_current_context_status,
    detail.operational_supervisor_team_uid,
    detail.operational_supervisor_team_code,
    detail.operational_supervisor_team_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.district_uid,
    detail.district_code,
    detail.district_name,
    detail.subdistrict_uid,
    detail.subdistrict_code,
    detail.subdistrict_name,
    detail.detail_value_count,
    detail.all_values_in_current_model_flag,
    detail.detail_value_map,
    detail.submission_quality_status,
    CASE
        WHEN detail.submission_quality_status = 'unresolved'
            THEN 'unresolved'
        WHEN detail.submission_quality_status <> 'valid'
          OR submission.current_assignment_relationship_key IS NULL
          OR NOT COALESCE(detail.all_values_in_current_model_flag, false)
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS authority_quality_status
FROM lsm_work.lsm_entomology_observed_detail detail
JOIN lsm_work.lsm_observed_submission submission
    ON submission.submission_uid = detail.submission_uid;

COMMENT ON VIEW lsm_work.lsm_entomology_authority_projection IS
    'One indoor/outdoor entomology detail with recorded/current assignment context, submitting/operational team roles, geography, phase, canonical value map, and lineage.';

COMMIT;
