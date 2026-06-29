-- Build the ICCM/CHV supervision visit support fact.
--
-- This is a support lane. It must not be unioned into CHV-submitted work.
-- Grain: source supervision table + submission + target CHV org unit.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_supervision_visit_fact;

CREATE TABLE iccm_work.chv_supervision_visit_fact AS
WITH roster_by_code AS (
    SELECT
        chv_code_current AS target_chv_code_norm,
        count(DISTINCT chv_team_uid) AS current_roster_team_count,
        count(DISTINCT assignment_uid) FILTER (WHERE assignment_uid IS NOT NULL) AS current_roster_assignment_count,
        count(DISTINCT catchment_org_unit_uid) FILTER (WHERE catchment_org_unit_uid IS NOT NULL) AS current_roster_catchment_count,
        min(chv_team_uid) AS current_chv_team_uid,
        min(chv_team_code) AS current_chv_team_code,
        min(chv_team_name) AS current_chv_team_name,
        string_agg(DISTINCT catchment_org_unit_code, ' | ' ORDER BY catchment_org_unit_code)
            FILTER (WHERE catchment_org_unit_code IS NOT NULL) AS current_catchment_org_unit_codes,
        string_agg(DISTINCT district_org_unit_code, ' | ' ORDER BY district_org_unit_code)
            FILTER (WHERE district_org_unit_code IS NOT NULL) AS current_district_org_unit_codes,
        string_agg(DISTINCT district_org_unit_name, ' | ' ORDER BY district_org_unit_name)
            FILTER (WHERE district_org_unit_name IS NOT NULL) AS current_district_org_unit_names
    FROM iccm_work.chv_assignment_roster
    WHERE chv_code_current IS NOT NULL
    GROUP BY chv_code_current
),
supervision_rows AS (
    SELECT
        'pivot.fact_iccm_supervision_502'::text AS source_table,
        'supervision_502'::text AS visit_type,
        event_id,
        submission_uid,
        submission_serial,
        event_name,
        event_type,
        activity_uid,
        template_uid,
        activity_name,
        assigned_team_uid AS supervisor_team_uid,
        assigned_team_code AS supervisor_team_code,
        assigned_users AS supervisor_users,
        assigned_assignment_uid AS supervisor_assignment_uid,
        assigned_org_unit_uid AS target_chv_org_unit_uid,
        assigned_org_unit_code AS target_chv_org_unit_code,
        assigned_org_unit_name AS target_chv_name,
        assigned_org_unit_district AS target_source_district_name,
        assigned_org_unit_gov AS target_source_governorate_name,
        NULLIF(regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g'), '') AS target_chv_code_norm,
        dateandtime AS business_date_raw,
        start_time,
        created_at,
        updated_at,
        submission_creation_time,
        created_by_user,
        chv_interviewed,
        chv_village_reached,
        family_know_chv,
        chv_allowed_to_enter_the_house,
        malaria_tested_cases,
        malaria_positive_cases,
        suspected_malaria_cases,
        awareness_sessions,
        received_quantity,
        consumed_quantity,
        available_quantity,
        expired_quantity,
        redistributed_quantity,
        stockout_days,
        visited_house_members,
        itns_available_visited_house,
        itns_hanged_visited_house,
        gloves_delivered_packet,
        malaria_posters_delivered,
        daily_case_register_delivered,
        chv_guide_delivered,
        NULL::boolean AS supporting_chv_interviewed,
        NULL::boolean AS supporting_chv_village_reached,
        NULL::text AS rdt_chv_training,
        NULL::text AS treatment_chv_training,
        NULL::text AS correctly_recording_data,
        NULL::text AS practice_read_rdt_result,
        NULL::text AS knowledge_read_rdt_result,
        NULL::text AS practice_first_dose_giving,
        NULL::text AS practice_sample_collection,
        NULL::text AS knowledge_sample_collection,
        NULL::text AS past_peroid_records_keeping,
        NULL::text AS practice_antimalaria_giving,
        NULL::text AS knowledge_antimalaria_giving,
        NULL::text AS knowledge_active_surveillance
    FROM pivot.fact_iccm_supervision_502
    WHERE activity_uid = 'RXcOzWO4HhD'

    UNION ALL

    SELECT
        'pivot.fact_iccm_supporting_supervision_501'::text AS source_table,
        'supporting_supervision_501'::text AS visit_type,
        event_id,
        submission_uid,
        submission_serial,
        event_name,
        event_type,
        activity_uid,
        template_uid,
        activity_name,
        assigned_team_uid AS supervisor_team_uid,
        assigned_team_code AS supervisor_team_code,
        assigned_users AS supervisor_users,
        assigned_assignment_uid AS supervisor_assignment_uid,
        assigned_org_unit_uid AS target_chv_org_unit_uid,
        assigned_org_unit_code AS target_chv_org_unit_code,
        assigned_org_unit_name AS target_chv_name,
        assigned_org_unit_district AS target_source_district_name,
        assigned_org_unit_gov AS target_source_governorate_name,
        NULLIF(regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g'), '') AS target_chv_code_norm,
        dateandtime AS business_date_raw,
        start_time,
        created_at,
        updated_at,
        submission_creation_time,
        created_by_user,
        NULL::boolean AS chv_interviewed,
        NULL::boolean AS chv_village_reached,
        NULL::boolean AS family_know_chv,
        NULL::boolean AS chv_allowed_to_enter_the_house,
        NULL::numeric AS malaria_tested_cases,
        NULL::numeric AS malaria_positive_cases,
        NULL::numeric AS suspected_malaria_cases,
        NULL::numeric AS awareness_sessions,
        NULL::numeric AS received_quantity,
        NULL::numeric AS consumed_quantity,
        NULL::numeric AS available_quantity,
        NULL::numeric AS expired_quantity,
        NULL::numeric AS redistributed_quantity,
        NULL::numeric AS stockout_days,
        NULL::numeric AS visited_house_members,
        NULL::numeric AS itns_available_visited_house,
        NULL::numeric AS itns_hanged_visited_house,
        NULL::numeric AS gloves_delivered_packet,
        NULL::numeric AS malaria_posters_delivered,
        NULL::numeric AS daily_case_register_delivered,
        NULL::numeric AS chv_guide_delivered,
        chv_interviewed AS supporting_chv_interviewed,
        chv_village_reached AS supporting_chv_village_reached,
        rdt_chv_training,
        treatment_chv_training,
        correctly_recording_data,
        practice_read_rdt_result,
        knowledge_read_rdt_result,
        practice_first_dose_giving,
        practice_sample_collection,
        knowledge_sample_collection,
        past_peroid_records_keeping,
        practice_antimalaria_giving,
        knowledge_antimalaria_giving,
        knowledge_active_surveillance
    FROM pivot.fact_iccm_supporting_supervision_501
    WHERE activity_uid = 'RXcOzWO4HhD'
),
visit_rollup AS (
    SELECT
        source_table,
        visit_type,
        submission_uid,
        target_chv_org_unit_uid,
        min(submission_serial) AS submission_serial,
        min(event_name) AS event_name,
        min(event_type) AS event_type,
        min(activity_uid) AS activity_uid,
        min(template_uid) AS template_uid,
        min(activity_name) AS activity_name,
        min(supervisor_team_uid) AS supervisor_team_uid,
        min(supervisor_team_code) AS supervisor_team_code,
        min(supervisor_users) AS supervisor_users,
        min(supervisor_assignment_uid) AS supervisor_assignment_uid,
        min(target_chv_org_unit_code) AS target_chv_org_unit_code,
        min(target_chv_name) AS target_chv_name,
        min(target_source_district_name) AS target_source_district_name,
        min(target_source_governorate_name) AS target_source_governorate_name,
        min(target_chv_code_norm) AS target_chv_code_norm,
        min(business_date_raw) AS business_date_raw,
        min(start_time) AS start_time,
        min(created_at) AS created_at,
        max(updated_at) AS updated_at,
        min(submission_creation_time) AS submission_creation_time,
        min(created_by_user) AS created_by_user,
        count(*)::integer AS detail_event_count,
        count(DISTINCT event_id)::integer AS distinct_event_count,
        string_agg(event_id, ' | ' ORDER BY event_id) AS detail_event_ids,
        bool_or(COALESCE(chv_interviewed, false) OR COALESCE(supporting_chv_interviewed, false))
            AS chv_interviewed_flag,
        bool_or(COALESCE(chv_village_reached, false) OR COALESCE(supporting_chv_village_reached, false))
            AS chv_village_reached_flag,
        bool_or(COALESCE(family_know_chv, false)) AS family_know_chv_flag,
        bool_or(COALESCE(chv_allowed_to_enter_the_house, false)) AS chv_allowed_to_enter_house_flag,
        COALESCE(sum(malaria_tested_cases), 0)::numeric AS malaria_tested_cases_sum,
        COALESCE(sum(malaria_positive_cases), 0)::numeric AS malaria_positive_cases_sum,
        COALESCE(sum(suspected_malaria_cases), 0)::numeric AS suspected_malaria_cases_sum,
        COALESCE(sum(awareness_sessions), 0)::numeric AS awareness_sessions_sum,
        COALESCE(sum(received_quantity), 0)::numeric AS received_quantity_sum,
        COALESCE(sum(consumed_quantity), 0)::numeric AS consumed_quantity_sum,
        COALESCE(sum(available_quantity), 0)::numeric AS available_quantity_sum,
        COALESCE(sum(expired_quantity), 0)::numeric AS expired_quantity_sum,
        COALESCE(sum(redistributed_quantity), 0)::numeric AS redistributed_quantity_sum,
        COALESCE(sum(stockout_days), 0)::numeric AS stockout_days_sum,
        COALESCE(sum(visited_house_members), 0)::numeric AS visited_house_members_sum,
        COALESCE(sum(itns_available_visited_house), 0)::numeric AS itns_available_visited_house_sum,
        COALESCE(sum(itns_hanged_visited_house), 0)::numeric AS itns_hanged_visited_house_sum,
        COALESCE(sum(gloves_delivered_packet), 0)::numeric AS gloves_delivered_packet_sum,
        COALESCE(sum(malaria_posters_delivered), 0)::numeric AS malaria_posters_delivered_sum,
        COALESCE(sum(daily_case_register_delivered), 0)::numeric AS daily_case_register_delivered_sum,
        COALESCE(sum(chv_guide_delivered), 0)::numeric AS chv_guide_delivered_sum,
        count(*) FILTER (WHERE rdt_chv_training IS NOT NULL)::integer AS rdt_training_response_count,
        count(*) FILTER (WHERE treatment_chv_training IS NOT NULL)::integer AS treatment_training_response_count,
        count(*) FILTER (WHERE correctly_recording_data IS NOT NULL)::integer AS correct_recording_response_count,
        count(*) FILTER (WHERE past_peroid_records_keeping IS NOT NULL)::integer AS past_records_response_count,
        (
            count(*) FILTER (WHERE knowledge_read_rdt_result IS NOT NULL)
          + count(*) FILTER (WHERE knowledge_sample_collection IS NOT NULL)
          + count(*) FILTER (WHERE knowledge_antimalaria_giving IS NOT NULL)
          + count(*) FILTER (WHERE knowledge_active_surveillance IS NOT NULL)
        )::integer AS knowledge_response_count,
        (
            count(*) FILTER (WHERE practice_read_rdt_result IS NOT NULL)
          + count(*) FILTER (WHERE practice_first_dose_giving IS NOT NULL)
          + count(*) FILTER (WHERE practice_sample_collection IS NOT NULL)
          + count(*) FILTER (WHERE practice_antimalaria_giving IS NOT NULL)
        )::integer AS practice_response_count
    FROM supervision_rows
    GROUP BY
        source_table,
        visit_type,
        submission_uid,
        target_chv_org_unit_uid
),
parsed AS (
    SELECT
        vr.*,
        CASE
            WHEN substring(vr.business_date_raw FROM 1 FOR 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN substring(vr.business_date_raw FROM 1 FOR 10)::date
        END AS business_date,
        CASE
            WHEN vr.business_date_raw IS NULL OR btrim(vr.business_date_raw) = '' THEN 'BLANK'
            WHEN substring(vr.business_date_raw FROM 1 FOR 10) !~ '^\d{4}-\d{2}-\d{2}$' THEN 'UNPARSEABLE'
            WHEN vr.start_time IS NOT NULL
             AND abs(substring(vr.business_date_raw FROM 1 FOR 10)::date - vr.start_time::date) > 31
                THEN 'DATE_DIFF_GT_31D'
            WHEN vr.start_time IS NOT NULL
             AND substring(vr.business_date_raw FROM 1 FOR 10)::date < vr.start_time::date
                THEN 'BEFORE_START_DATE'
            WHEN vr.start_time IS NOT NULL
             AND substring(vr.business_date_raw FROM 1 FOR 10)::date > vr.start_time::date
                THEN 'AFTER_START_DATE'
            ELSE 'OK'
        END AS business_date_quality_flag
    FROM visit_rollup vr
)
SELECT
    'pivot'::text AS source_system,
    p.source_table,
    p.source_table || ':' || p.submission_uid || ':' || p.target_chv_org_unit_uid AS source_row_id,
    p.visit_type,
    p.submission_uid,
    p.submission_serial,
    p.event_name,
    p.event_type,
    p.activity_uid,
    p.template_uid,
    p.activity_name,
    p.supervisor_team_uid,
    p.supervisor_team_code,
    p.supervisor_users,
    p.supervisor_assignment_uid,
    p.target_chv_org_unit_uid,
    p.target_chv_org_unit_code,
    p.target_chv_code_norm,
    p.target_chv_name,
    p.target_source_district_name,
    p.target_source_governorate_name,
    r.current_chv_team_uid AS target_current_chv_team_uid,
    r.current_chv_team_code AS target_current_chv_team_code,
    r.current_chv_team_name AS target_current_chv_team_name,
    COALESCE(r.current_roster_team_count, 0) AS target_current_roster_team_count,
    COALESCE(r.current_roster_assignment_count, 0) AS target_current_roster_assignment_count,
    COALESCE(r.current_roster_catchment_count, 0) AS target_current_roster_catchment_count,
    r.current_catchment_org_unit_codes AS target_current_catchment_org_unit_codes,
    r.current_district_org_unit_codes AS target_current_district_org_unit_codes,
    r.current_district_org_unit_names AS target_current_district_org_unit_names,
    r.target_chv_code_norm IS NOT NULL AS target_current_roster_match_flag,
    p.business_date,
    'form:dateandtime'::text AS business_date_source,
    p.business_date_quality_flag,
    date_trunc('month', p.business_date)::date AS business_month,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    p.start_time,
    p.created_at,
    p.updated_at,
    p.submission_creation_time,
    p.created_by_user,
    1::integer AS visit_count,
    p.detail_event_count,
    p.distinct_event_count,
    p.detail_event_ids,
    p.chv_interviewed_flag,
    p.chv_village_reached_flag,
    p.family_know_chv_flag,
    p.chv_allowed_to_enter_house_flag,
    p.malaria_tested_cases_sum,
    p.malaria_positive_cases_sum,
    p.suspected_malaria_cases_sum,
    p.awareness_sessions_sum,
    p.received_quantity_sum,
    p.consumed_quantity_sum,
    p.available_quantity_sum,
    p.expired_quantity_sum,
    p.redistributed_quantity_sum,
    p.stockout_days_sum,
    p.visited_house_members_sum,
    p.itns_available_visited_house_sum,
    p.itns_hanged_visited_house_sum,
    p.gloves_delivered_packet_sum,
    p.malaria_posters_delivered_sum,
    p.daily_case_register_delivered_sum,
    p.chv_guide_delivered_sum,
    p.rdt_training_response_count,
    p.treatment_training_response_count,
    p.correct_recording_response_count,
    p.past_records_response_count,
    p.knowledge_response_count,
    p.practice_response_count,
    now() AS built_at
FROM parsed p
LEFT JOIN roster_by_code r
    ON r.target_chv_code_norm = p.target_chv_code_norm
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = p.business_date;

CREATE UNIQUE INDEX chv_supervision_visit_fact_source_row_uidx
    ON iccm_work.chv_supervision_visit_fact (source_row_id);

CREATE UNIQUE INDEX chv_supervision_visit_fact_grain_uidx
    ON iccm_work.chv_supervision_visit_fact (
        source_table,
        submission_uid,
        target_chv_org_unit_uid
    );

CREATE INDEX chv_supervision_visit_fact_date_idx
    ON iccm_work.chv_supervision_visit_fact (business_date);

CREATE INDEX chv_supervision_visit_fact_target_idx
    ON iccm_work.chv_supervision_visit_fact (target_chv_code_norm, business_date);

CREATE INDEX chv_supervision_visit_fact_supervisor_idx
    ON iccm_work.chv_supervision_visit_fact (supervisor_team_uid, business_date);

COMMENT ON TABLE iccm_work.chv_supervision_visit_fact IS
    'ICCM/CHV supervision support fact at visit grain. Distinct submission_uid is the visit identity; detail rows are aggregated and kept separate from CHV-submitted work.';

ANALYZE iccm_work.chv_supervision_visit_fact;
