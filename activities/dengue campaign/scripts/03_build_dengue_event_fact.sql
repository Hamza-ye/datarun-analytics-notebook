-- Install the source-faithful dengue event fact.
--
-- One row is one active, non-test submission UID + active event ID. Root
-- answers are repeated onto every child event. Repeat-local answers remain on
-- their own event role. This script is installation/schema-migration only;
-- operational refresh uses refresh_dengue_operational_analytics.sh.

\set ON_ERROR_STOP on
\pset pager off
\timing on

BEGIN;
SET LOCAL statement_timeout = '10min';

CREATE SCHEMA IF NOT EXISTS dengue_work;

CREATE MATERIALIZED VIEW dengue_work.dengue_event_fact AS
WITH selected_template(template_uid, operation_lane) AS (
    VALUES
        ('YJ1Gc0rxZty'::text, 'indoor_fogging'::text),
        ('Jz1s5O9J5CF'::text, 'outdoor_fogging'::text),
        ('ONIaOpzoYAe'::text, 'indoor_entomology'::text),
        ('Ls9TW9eSlYH'::text, 'outdoor_entomology'::text),
        ('BoEmHvJUEpb'::text, 'larval_control'::text)
),
excluded_test_submission(submission_uid) AS (
    VALUES
        ('BLaj6WKwCHg'::text),
        ('Pw6IPUIMllh'::text),
        ('g0QfrZYgkMu'::text),
        ('lqO2r2vk0tM'::text),
        ('doaQ6bHMDQV'::text),
        ('PvPrsNg54va'::text),
        -- exclude submissions deleted from 1st day
        ('P9RXApc0bVo'::text),
        ('OFBmNodbt12'::text),
        ('rDjBCbT9s0b'::text)
),
option_dictionary AS (
    SELECT
        option_value.uid AS option_uid,
        option_value.code AS option_code,
        option_value.name AS option_name,
        COALESCE(
            max(translation.item ->> 'value') FILTER (
                WHERE translation.item ->> 'property' = 'name'
                  AND translation.item ->> 'locale' = 'ar'
            ),
            option_value.name,
            option_value.code
        ) AS option_label_ar
    FROM public.option_value option_value
    LEFT JOIN LATERAL jsonb_array_elements(
        COALESCE(
            NULLIF(option_value.translations, '')::jsonb,
            '[]'::jsonb
        )
    ) translation(item) ON true
    WHERE option_value.deleted_at IS NULL
    GROUP BY option_value.uid, option_value.code, option_value.name
),
source_submission AS (
    SELECT
        submission.uid AS submission_uid,
        submission.serial_number AS submission_serial_number,
        submission.assignment_uid,
        submission.team_uid,
        submission.org_unit_uid AS target_org_unit_uid,
        submission.template_uid,
        submission.template_version_uid,
        submission.template_version_no,
        selected.operation_lane,
        template.code AS template_code,
        template.name AS template_name,
        activity.uid AS activity_uid,
        activity.code AS activity_code,
        activity.name AS activity_name,
        activity.start_date::date AS campaign_start_date
    FROM public.data_submission submission
    JOIN selected_template selected
        ON selected.template_uid = submission.template_uid
    JOIN public.data_template template
        ON template.uid = submission.template_uid
    JOIN public.activity activity
        ON activity.uid = submission.activity_uid
    LEFT JOIN excluded_test_submission excluded
        ON excluded.submission_uid = submission.uid
    WHERE submission.activity_uid = 'VtTAdEjwDOb'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
      AND excluded.submission_uid IS NULL
),
source_event AS (
    SELECT
        submission.*,
        event.event_id,
        event.parent_event_id,
        event.event_ce_id,
        CASE
            WHEN event.parent_event_id IS NULL THEN 'root'
            ELSE 'repeat'
        END AS event_type,
        CASE
            WHEN event.parent_event_id IS NULL
                THEN 'submission_root'
            WHEN submission.template_uid = 'YJ1Gc0rxZty'
                THEN 'spray_worker'
            WHEN submission.template_uid = 'Jz1s5O9J5CF'
                THEN 'fogged_area'
            WHEN submission.template_uid = 'BoEmHvJUEpb'
                THEN 'larval_habitat'
            WHEN submission.template_uid = 'ONIaOpzoYAe'
             AND event.event_ce_id = '424a20d1-4285-3ebe-9571-b71c3eb2e281'
                THEN 'indoor_habitat'
            WHEN submission.template_uid = 'ONIaOpzoYAe'
             AND event.event_ce_id = 'af61abee-506f-30b3-8e4e-6d7dbfcf2edf'
                THEN 'adult_classification'
            WHEN submission.template_uid = 'Ls9TW9eSlYH'
                THEN 'outdoor_habitat'
            ELSE 'unclassified_repeat'
        END AS event_role
    FROM source_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.deleted_at IS NULL
),
source_value AS (
    SELECT
        event.submission_uid,
        event.event_id,
        value.repeat_index,
        element.canonical_path,
        value.value_text,
        value.value_number,
        value.value_bool,
        CASE
            WHEN NULLIF(value.value_json, '') IS NOT NULL
                THEN value.value_json::jsonb
        END AS value_json,
        value.value_ref_uid,
        option_dictionary.option_code,
        option_dictionary.option_name,
        option_dictionary.option_label_ar
    FROM source_event event
    JOIN public.tall_canonical value
        ON value.submission_uid = event.submission_uid
       AND value.instance_key = event.event_id
    JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
       AND element.template_uid = event.template_uid
    LEFT JOIN option_dictionary
        ON option_dictionary.option_uid = value.value_ref_uid
    WHERE element.semantic_type IS DISTINCT FROM 'Repeat'
),
event_value AS (
    SELECT
        value.submission_uid,
        value.event_id,
        min(value.repeat_index) AS event_repeat_index,

        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'spray_workers.comments'
        ) AS indoor_worker_comments,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'spray_workers.diesel_quantity_liters'
        ) AS indoor_diesel_liters,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'spray_workers.foger_units_used'
        ) AS indoor_fogger_units_used,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'spray_workers.petrol_quantity_liters'
        ) AS indoor_petrol_liters,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'spray_workers.space_spray_worker_name'
        ) AS indoor_spray_worker_name,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'spray_workers.space_sprayed_houses'
        ) AS indoor_houses_sprayed,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'spray_workers.spray_worker_number'
        ) AS indoor_spray_worker_number,

        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'fogged_area.EWColdPesticideQuantity_ml'
        ) AS outdoor_ew_cold_pesticide_ml,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'fogged_area.SprayedAreaLength_meters'
        ) AS outdoor_sprayed_length_m,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'fogged_area.SprayedAreaWidth_meters'
        ) AS outdoor_sprayed_width_m,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'fogged_area.ThermalECPesticideQuantity'
        ) AS outdoor_thermal_ec_pesticide_quantity,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'fogged_area.comment'
        ) AS outdoor_comments,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'fogged_area.diesel_ml'
        ) AS outdoor_diesel_ml,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'fogged_area.openSprayAreaType'
        ) AS outdoor_open_area_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'fogged_area.openSprayAreaType'
        ) AS outdoor_open_area_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'fogged_area.openSprayAreaType'
        ) AS outdoor_open_area_type_label_ar,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'fogged_area.otherOpenSprayAreaType'
        ) AS outdoor_other_open_area_type,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'fogged_area.petrol_ml'
        ) AS outdoor_petrol_ml,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'fogged_area.sprayWorkers'
        ) AS outdoor_spray_workers,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'fogged_area.sprayerType'
        ) AS outdoor_sprayer_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'fogged_area.sprayerType'
        ) AS outdoor_sprayer_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'fogged_area.sprayerType'
        ) AS outdoor_sprayer_type_label_ar,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'fogged_area.sprayers'
        ) AS outdoor_sprayers,

        bool_or(value.value_bool) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.Larval_stage_presence'
        ) AS larval_stage_present,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.MosquitoSpecies'
        ) AS larval_mosquito_species_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.MosquitoSpecies'
        ) AS larval_mosquito_species_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.MosquitoSpecies'
        ) AS larval_mosquito_species_label_ar,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.breeding_habitat_type'
        ) AS larval_habitat_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.breeding_habitat_type'
        ) AS larval_habitat_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.breeding_habitat_type'
        ) AS larval_habitat_type_label_ar,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.breeding_habitats_count'
        ) AS larval_habitat_count,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.community_participants'
        ) AS larval_community_participants,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.depth_meter'
        ) AS larval_depth_m,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.discreption'
        ) AS larval_location_description,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.length_meter'
        ) AS larval_length_m,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.limitor_grams'
        ) AS larval_limitor_grams,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.lsm_main_type_no'
        ) AS larval_control_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.lsm_main_type_no'
        ) AS larval_control_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.lsm_main_type_no'
        ) AS larval_control_type_label_ar,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.lsm_source_reduction_type'
        ) AS larval_source_reduction_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.lsm_source_reduction_type'
        ) AS larval_source_reduction_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.lsm_source_reduction_type'
        ) AS larval_source_reduction_type_label_ar,
        max(value.value_text) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.official_initiative_parties'
        ) AS larval_official_initiative_parties,
        max(value.value_text) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.other_breeding_habitat'
        ) AS larval_other_habitat,
        bool_or(value.value_bool) FILTER (
            WHERE value.canonical_path =
                'larvalHabitats.other_parties_participated'
        ) AS larval_other_parties_participated,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.owner_name'
        ) AS larval_owner_name,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.serialNumber'
        ) AS larval_serial_number,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.temphos_ml'
        ) AS larval_temphos_ml,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'larvalHabitats.width_meter'
        ) AS larval_width_m,

        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.HabitatsExplored'
        ) AS indoor_habitats_explored,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.HabitatsPositive'
        ) AS indoor_habitats_positive_any_mosquito,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'habitats.IndoorHabitatType'
        ) AS indoor_habitat_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'habitats.IndoorHabitatType'
        ) AS indoor_habitat_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'habitats.IndoorHabitatType'
        ) AS indoor_habitat_type_label_ar,
        (max(value.value_json::text) FILTER (
            WHERE value.canonical_path =
                'habitats.MultiLarvalMosquitoSpecies'
        ))::jsonb AS indoor_larval_species_codes,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'habitats.OtherIndoorHabitat'
        ) AS indoor_other_habitat,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'habitats.sample_collected'
        ) AS indoor_sample_collected_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'habitats.sample_collected'
        ) AS indoor_sample_collected_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'habitats.sample_collected'
        ) AS indoor_sample_collected_label_ar,

        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path =
                'adultClassification.AdultMosquitoSpecies'
        ) AS adult_mosquito_species_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path =
                'adultClassification.AdultMosquitoSpecies'
        ) AS adult_mosquito_species_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path =
                'adultClassification.AdultMosquitoSpecies'
        ) AS adult_mosquito_species_label_ar,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'adultClassification.FeedMosquitoesNumber'
        ) AS adult_fed_mosquitoes,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'adultClassification.GravidMosquitosNumber'
        ) AS adult_gravid_mosquitoes,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'adultClassification.NumberOfMosquitoesCollected'
        ) AS adult_mosquitoes_collected,
        max(value.value_text) FILTER (
            WHERE value.canonical_path =
                'adultClassification.OtherAdultMosquitoSpecies'
        ) AS adult_other_mosquito_species,

        bool_or(value.value_bool) FILTER (
            WHERE value.canonical_path = 'habitats.AquaticCreatures'
        ) AS outdoor_aquatic_creatures_present,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'habitats.BuildingOwner'
        ) AS outdoor_habitat_owner_name,
        max(value.value_number) FILTER (
            WHERE value.canonical_path =
                'habitats.HabitatPopulationDistanceKm'
        ) AS outdoor_population_distance_km,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'habitats.HabitatWetness'
        ) AS outdoor_habitat_wetness_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'habitats.HabitatWetness'
        ) AS outdoor_habitat_wetness_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'habitats.HabitatWetness'
        ) AS outdoor_habitat_wetness_label_ar,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.L4DensityPerDip'
        ) AS outdoor_l4_density_per_dip,
        bool_or(value.value_bool) FILTER (
            WHERE value.canonical_path = 'habitats.Larval_stage_presence'
        ) AS outdoor_larval_stage_present,
        (max(value.value_json::text) FILTER (
            WHERE value.canonical_path = 'habitats.MosquitoSpeciesMulti'
        ))::jsonb AS outdoor_mosquito_species_codes,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.PupaDensityPerDip'
        ) AS outdoor_pupa_density_per_dip,
        bool_or(value.value_bool) FILTER (
            WHERE value.canonical_path =
                'habitats.SampleSentToReferenceLab'
        ) AS outdoor_sample_sent_to_reference_lab,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'habitats.SunExposureStatus'
        ) AS outdoor_sun_exposure_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'habitats.SunExposureStatus'
        ) AS outdoor_sun_exposure_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'habitats.SunExposureStatus'
        ) AS outdoor_sun_exposure_label_ar,
        bool_or(value.value_bool) FILTER (
            WHERE value.canonical_path = 'habitats.VegetationCover'
        ) AS outdoor_vegetation_present,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'habitats.WaterFlowStatus'
        ) AS outdoor_water_flow_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'habitats.WaterFlowStatus'
        ) AS outdoor_water_flow_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'habitats.WaterFlowStatus'
        ) AS outdoor_water_flow_label_ar,
        max(value.value_text) FILTER (
            WHERE value.canonical_path =
                'habitats.breeding_habitat_description'
        ) AS outdoor_habitat_description,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'habitats.breeding_habitat_type'
        ) AS outdoor_habitat_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'habitats.breeding_habitat_type'
        ) AS outdoor_habitat_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'habitats.breeding_habitat_type'
        ) AS outdoor_habitat_type_label_ar,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.breeding_habitats_count'
        ) AS outdoor_habitat_count,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.depth_meter'
        ) AS outdoor_habitat_depth_m,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.length_meter'
        ) AS outdoor_habitat_length_m,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'habitats.other_breeding_habitat'
        ) AS outdoor_other_habitat,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.serialNumber'
        ) AS outdoor_habitat_serial_number,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'habitats.width_meter'
        ) AS outdoor_habitat_width_m
    FROM source_value value
    GROUP BY value.submission_uid, value.event_id
),
root_value AS (
    SELECT
        event.submission_uid,
        max(value.value_text) FILTER (
            WHERE value.canonical_path IN (
                'space_spray_date',
                'DateOnly',
                'DateAndTime',
                'ExecutionDate'
            )
        ) AS operation_time_text,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'comments'
        ) AS indoor_root_comments,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'fog_spray_cycle'
        ) AS fogging_cycle_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'fog_spray_cycle'
        ) AS fogging_cycle_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'fog_spray_cycle'
        ) AS fogging_cycle_label_ar,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'space_spray_day'
        ) AS submitted_spray_day_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'space_spray_day'
        ) AS submitted_spray_day_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'space_spray_day'
        ) AS submitted_spray_day_label_ar,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'NotificationNumber'
        ) AS notification_number,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'entomological_control_type'
        ) AS entomological_control_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'entomological_control_type'
        ) AS entomological_control_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'entomological_control_type'
        ) AS entomological_control_type_label_ar,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'location_name'
        ) AS location_name,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'EntomologicalSurveillanceType'
        ) AS entomological_surveillance_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'EntomologicalSurveillanceType'
        ) AS entomological_surveillance_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'EntomologicalSurveillanceType'
        ) AS entomological_surveillance_type_label_ar,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'FixedStationName'
        ) AS fixed_station_name,

        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'AdultMosquitoCollectionTime'
        ) AS adult_mosquito_collection_time,
        bool_or(value.value_bool) FILTER (
            WHERE value.canonical_path = 'AnimalShelterPresence'
        ) AS animal_shelter_present,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'BuildingNumber'
        ) AS building_number,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'BuildingOwner'
        ) AS building_owner_name,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'BuildingType'
        ) AS building_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'BuildingType'
        ) AS building_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'BuildingType'
        ) AS building_type_label_ar,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'HumidityIndoor'
        ) AS indoor_humidity,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'HumidityOutdoor'
        ) AS outdoor_humidity,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'Indoor_Surveillance_Type'
        ) AS indoor_surveillance_type_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'Indoor_Surveillance_Type'
        ) AS indoor_surveillance_type_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'Indoor_Surveillance_Type'
        ) AS indoor_surveillance_type_label_ar,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'MosquitoCollectionMethod'
        ) AS mosquito_collection_method_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'MosquitoCollectionMethod'
        ) AS mosquito_collection_method_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'MosquitoCollectionMethod'
        ) AS mosquito_collection_method_label_ar,
        (max(value.value_json::text) FILTER (
            WHERE value.canonical_path = 'MosquitoRestingPlace'
        ))::jsonb AS mosquito_resting_place_codes,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'NumberOfPeopleSlept'
        ) AS people_slept,
        max(value.value_text) FILTER (
            WHERE value.canonical_path = 'OtherBuildingType'
        ) AS other_building_type,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'RoomsNumber'
        ) AS rooms_number,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'TemperatureIndoor'
        ) AS indoor_temperature,
        max(value.value_number) FILTER (
            WHERE value.canonical_path = 'TemperatureOutdoor'
        ) AS outdoor_temperature,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'WeatherStatus'
        ) AS weather_status_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'WeatherStatus'
        ) AS weather_status_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'WeatherStatus'
        ) AS weather_status_label_ar,
        max(value.value_ref_uid) FILTER (
            WHERE value.canonical_path = 'adult_mosquito_present'
        ) AS adult_mosquito_present_option_uid,
        max(value.option_code) FILTER (
            WHERE value.canonical_path = 'adult_mosquito_present'
        ) AS adult_mosquito_present_code,
        max(value.option_label_ar) FILTER (
            WHERE value.canonical_path = 'adult_mosquito_present'
        ) AS adult_mosquito_present_label_ar
    FROM source_event event
    LEFT JOIN source_value value
        ON value.submission_uid = event.submission_uid
       AND value.event_id = event.event_id
    WHERE event.event_type = 'root'
    GROUP BY event.submission_uid
),
root_enriched AS (
    SELECT
        root.*,
        CASE
            WHEN root.operation_time_text ~
                '^[0-9]{4}-[0-9]{2}-[0-9]{2}([ T][0-9]{2}:[0-9]{2}(:[0-9]{2})?)?$'
                THEN root.operation_time_text::timestamp
        END AS operation_timestamp,
        CASE
            WHEN root.operation_time_text ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}'
                THEN substring(root.operation_time_text FROM 1 FOR 10)::date
        END AS operation_date,
        CASE
            WHEN COALESCE(root.fogging_cycle_code, '') ~ '^[1-3]$'
                THEN root.fogging_cycle_code::smallint
        END AS fogging_cycle
    FROM root_value root
)
SELECT
    md5(
        'dengue_work.dengue_event_fact:'
        || event.submission_uid
        || ':'
        || event.event_id
    ) AS dengue_event_key,
    event.activity_uid,
    event.activity_code,
    event.activity_name,
    event.campaign_start_date,
    event.operation_lane,
    event.template_uid,
    event.template_code,
    event.template_name,
    event.template_version_uid,
    event.template_version_no,
    event.submission_uid,
    event.submission_serial_number,
    event.assignment_uid,
    event.team_uid,
    team.code AS team_code,
    team.name AS team_name,
    event.target_org_unit_uid,
    target.code AS target_org_unit_code,
    target.name AS target_org_unit_name,
    local_area.uid AS local_area_uid,
    local_area.code AS local_area_code,
    local_area.name AS local_area_name,
    district.uid AS district_uid,
    district.code AS district_code,
    district.name AS district_name,
    governorate.uid AS governorate_uid,
    governorate.code AS governorate_code,
    governorate.name AS governorate_name,
    point.longitude,
    point.latitude,
    event.event_id,
    event.parent_event_id,
    event.event_ce_id,
    event.event_type,
    event.event_role,
    event_value.event_repeat_index,
    root.operation_timestamp,
    root.operation_date,
    CASE
        WHEN root.operation_date >= event.campaign_start_date
         AND root.operation_date < event.campaign_start_date + 9
            THEN (root.operation_date - event.campaign_start_date) + 1
    END AS campaign_day,
    root.fogging_cycle,
    root.fogging_cycle_option_uid,
    root.fogging_cycle_code,
    root.fogging_cycle_label_ar,
    root.submitted_spray_day_option_uid,
    root.submitted_spray_day_code,
    root.submitted_spray_day_label_ar,
    root.notification_number,
    root.entomological_control_type_option_uid,
    root.entomological_control_type_code,
    root.entomological_control_type_label_ar,
    root.location_name,
    root.entomological_surveillance_type_option_uid,
    root.entomological_surveillance_type_code,
    root.entomological_surveillance_type_label_ar,
    root.fixed_station_name,
    root.indoor_root_comments,
    root.adult_mosquito_collection_time,
    root.animal_shelter_present,
    root.building_number,
    root.building_owner_name,
    root.building_type_option_uid,
    root.building_type_code,
    root.building_type_label_ar,
    root.indoor_humidity,
    root.outdoor_humidity,
    root.indoor_surveillance_type_option_uid,
    root.indoor_surveillance_type_code,
    root.indoor_surveillance_type_label_ar,
    root.mosquito_collection_method_option_uid,
    root.mosquito_collection_method_code,
    root.mosquito_collection_method_label_ar,
    root.mosquito_resting_place_codes,
    root.people_slept,
    root.other_building_type,
    root.rooms_number,
    root.indoor_temperature,
    root.outdoor_temperature,
    root.weather_status_option_uid,
    root.weather_status_code,
    root.weather_status_label_ar,
    root.adult_mosquito_present_option_uid,
    root.adult_mosquito_present_code,
    root.adult_mosquito_present_label_ar,
    event_value.indoor_worker_comments,
    event_value.indoor_diesel_liters,
    event_value.indoor_fogger_units_used,
    event_value.indoor_petrol_liters,
    event_value.indoor_spray_worker_name,
    event_value.indoor_houses_sprayed,
    event_value.indoor_spray_worker_number,
    event_value.outdoor_ew_cold_pesticide_ml,
    event_value.outdoor_sprayed_length_m,
    event_value.outdoor_sprayed_width_m,
    event_value.outdoor_sprayed_length_m
        * event_value.outdoor_sprayed_width_m AS outdoor_reported_area_m2,
    event_value.outdoor_thermal_ec_pesticide_quantity,
    event_value.outdoor_comments,
    event_value.outdoor_diesel_ml,
    event_value.outdoor_open_area_type_option_uid,
    event_value.outdoor_open_area_type_code,
    event_value.outdoor_open_area_type_label_ar,
    event_value.outdoor_other_open_area_type,
    event_value.outdoor_petrol_ml,
    event_value.outdoor_spray_workers,
    event_value.outdoor_sprayer_type_option_uid,
    event_value.outdoor_sprayer_type_code,
    event_value.outdoor_sprayer_type_label_ar,
    event_value.outdoor_sprayers,
    event_value.larval_stage_present,
    event_value.larval_mosquito_species_option_uid,
    event_value.larval_mosquito_species_code,
    event_value.larval_mosquito_species_label_ar,
    event_value.larval_habitat_type_option_uid,
    event_value.larval_habitat_type_code,
    event_value.larval_habitat_type_label_ar,
    event_value.larval_habitat_count,
    event_value.larval_community_participants,
    event_value.larval_depth_m,
    event_value.larval_location_description,
    event_value.larval_length_m,
    event_value.larval_limitor_grams,
    event_value.larval_control_type_option_uid,
    event_value.larval_control_type_code,
    event_value.larval_control_type_label_ar,
    event_value.larval_source_reduction_type_option_uid,
    event_value.larval_source_reduction_type_code,
    event_value.larval_source_reduction_type_label_ar,
    event_value.larval_official_initiative_parties,
    event_value.larval_other_habitat,
    event_value.larval_other_parties_participated,
    event_value.larval_owner_name,
    event_value.larval_serial_number,
    event_value.larval_temphos_ml,
    event_value.larval_width_m,
    event_value.indoor_habitats_explored,
    event_value.indoor_habitats_positive_any_mosquito,
    event_value.indoor_habitat_type_option_uid,
    event_value.indoor_habitat_type_code,
    event_value.indoor_habitat_type_label_ar,
    event_value.indoor_larval_species_codes,
    event_value.indoor_other_habitat,
    event_value.indoor_sample_collected_option_uid,
    event_value.indoor_sample_collected_code,
    event_value.indoor_sample_collected_label_ar,
    event_value.adult_mosquito_species_option_uid,
    event_value.adult_mosquito_species_code,
    event_value.adult_mosquito_species_label_ar,
    event_value.adult_fed_mosquitoes,
    event_value.adult_gravid_mosquitoes,
    event_value.adult_mosquitoes_collected,
    event_value.adult_other_mosquito_species,
    event_value.outdoor_aquatic_creatures_present,
    event_value.outdoor_habitat_owner_name,
    event_value.outdoor_population_distance_km,
    event_value.outdoor_habitat_wetness_option_uid,
    event_value.outdoor_habitat_wetness_code,
    event_value.outdoor_habitat_wetness_label_ar,
    event_value.outdoor_l4_density_per_dip,
    event_value.outdoor_larval_stage_present,
    event_value.outdoor_mosquito_species_codes,
    event_value.outdoor_pupa_density_per_dip,
    event_value.outdoor_sample_sent_to_reference_lab,
    event_value.outdoor_sun_exposure_option_uid,
    event_value.outdoor_sun_exposure_code,
    event_value.outdoor_sun_exposure_label_ar,
    event_value.outdoor_vegetation_present,
    event_value.outdoor_water_flow_option_uid,
    event_value.outdoor_water_flow_code,
    event_value.outdoor_water_flow_label_ar,
    event_value.outdoor_habitat_description,
    event_value.outdoor_habitat_type_option_uid,
    event_value.outdoor_habitat_type_code,
    event_value.outdoor_habitat_type_label_ar,
    event_value.outdoor_habitat_count,
    event_value.outdoor_habitat_depth_m,
    event_value.outdoor_habitat_length_m,
    event_value.outdoor_other_habitat,
    event_value.outdoor_habitat_serial_number,
    event_value.outdoor_habitat_width_m
FROM source_event event
JOIN root_enriched root
    ON root.submission_uid = event.submission_uid
LEFT JOIN event_value
    ON event_value.submission_uid = event.submission_uid
   AND event_value.event_id = event.event_id
LEFT JOIN public.team team
    ON team.uid = event.team_uid
LEFT JOIN public.org_unit target
    ON target.uid = event.target_org_unit_uid
LEFT JOIN public.org_unit local_area
    ON local_area.id = target.parent_id
LEFT JOIN public.org_unit district
    ON district.id = local_area.parent_id
LEFT JOIN public.org_unit governorate
    ON governorate.id = district.parent_id
LEFT JOIN ref_core.platform_org_unit_point point
    ON point.org_unit_uid = event.target_org_unit_uid
WITH DATA;

CREATE UNIQUE INDEX dengue_event_fact_key_uidx
    ON dengue_work.dengue_event_fact (dengue_event_key);

CREATE UNIQUE INDEX dengue_event_fact_submission_event_uidx
    ON dengue_work.dengue_event_fact (submission_uid, event_id);

CREATE INDEX dengue_event_fact_lane_date_idx
    ON dengue_work.dengue_event_fact (
        operation_lane,
        operation_date,
        event_role
    );

CREATE INDEX dengue_event_fact_target_cycle_idx
    ON dengue_work.dengue_event_fact (
        target_org_unit_uid,
        fogging_cycle,
        event_role
    );

COMMENT ON MATERIALIZED VIEW dengue_work.dengue_event_fact IS
    'One active non-test dengue submission event; root answers repeat onto child event roles.';

COMMIT;
