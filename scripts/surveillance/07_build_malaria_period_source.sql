-- Build canonical malaria period source from external pre and post malaria tables
-- Goal:
-- - one wide row per period + facility
-- - post_2023 style schema for BI
-- - explicit period_type to resolve pre-table split (M/W)
-- - strict post->HF matching: only source hf_code -> hf_code_eidews
-- - no fallback mapping for unresolved rows
-- - unresolved rows are assigned deterministic synthetic facility keys in bridge
-- - final merge uses district_code_nmcp for post rows where mappable
--
-- Period semantics used here:
-- - pre 2011-2016: month in `month`, weekly fields are blank => period_type='M'
-- - pre 2017+: week values present => period_type='W'
-- - post: week values, period_type='W'
--
-- NOTE:
-- - post_2023 rows are loaded for all imported years in the external table;
-- - pre is restricted to 2011-2022 to mirror existing MV grain;
-- - missing post years or full missing weeks are source-availability gaps, not
--   zero disease activity and not algorithmic missingness.
--
-- Core metric source shape:
-- - 2011-2016 and 2018-2021: pre classes 2/5 carry core totals.
-- - 2017: pre class 9 is a transition exception; confirmed_cases comes from
--   pf + pv + mic_mix, with no inferred RDT/microscopy/tested detail.
-- - 2022: pre classes 1/3/4/6 carry core totals.
-- - post: top-level diagnostic positives carry core positives; sex/age detail
--   carries examined totals.

BEGIN;

CREATE SCHEMA IF NOT EXISTS surveillance;
CREATE SCHEMA IF NOT EXISTS surveillance_audit;

COMMENT ON SCHEMA surveillance_audit IS
  'Surveillance source-normalized, denominator, patch, and QA rebuild tables.';

DROP TABLE IF EXISTS surveillance_audit.malaria_post_synthetic_facility_surface;
DROP TABLE IF EXISTS surveillance_audit.malaria_post_source_name_variant_summary;
DROP TABLE IF EXISTS surveillance_audit.malaria_post_unresolved_district_summary;
DROP TABLE IF EXISTS surveillance_audit.malaria_post_unresolved_district_rows;
DROP TABLE IF EXISTS surveillance_audit.malaria_post_unmatched_district_summary;
DROP TABLE IF EXISTS surveillance_audit.malaria_post_unmatched_rows;
DROP TABLE IF EXISTS surveillance_audit.malaria_period_source;
DROP TABLE IF EXISTS surveillance_audit.malaria_post_facility_bridge;

CREATE TABLE surveillance_audit.malaria_post_facility_bridge AS
WITH post_facility_base AS (
  SELECT
    p.disease_id,
    p.year::int AS year,
    p.week,
    p.dis_code::text AS dis_code,
    p.dis_name::text AS dis_name,
    p.gov_code::text AS gov_code,
    p.gov_name::text AS gov_name_post,
    p.hf_code::text AS source_hf_code,
    p.hf_name::text AS source_hf_name,
    p.hf_type::text AS source_hf_type,
    p.hf_owner::text AS source_hf_owner,
    dm_post.district_code_nmcp::text AS post_district_code_nmcp,
    dm_post.district_name_en::text AS post_district_name_nmcp,
    dm_post.gov_name_en::text AS post_gov_name_nmcp,
    hf.hf_code::text AS hf_code_dim,
    hf.hf_code_eidews::text AS hf_code_eidews_dim,
    hf.hf_code_mapped::text AS hf_code_mapped_dim,
    hf.hf_name AS hf_name_dim,
    hf.hf_type AS hf_type_dim,
    hf.hf_owner AS hf_owner_dim,
    hf.district_code::text AS district_code_dim,
    hf.district_en::text AS district_name_dim,
    hf.gov_en::text AS gov_name_dim,
    concat(
      'UNRESOLVED_',
      coalesce(regexp_replace(NULLIF(trim(p.dis_code::text), ''), '[^A-Za-z0-9]+', '_', 'g'), 'NA'),
      '_',
      coalesce(regexp_replace(NULLIF(trim(p.hf_code::text), ''), '[^A-Za-z0-9]+', '_', 'g'), 'HF'),
      '_',
      coalesce(regexp_replace(NULLIF(trim(p.hf_name::text), ''), '[^A-Za-z0-9]+', '_', 'g'), 'HF_NAME')
    ) AS synthetic_hf_code
  FROM external.malaria_data_post_2023 p
  LEFT JOIN dims.district_codes_mapping dm_post
    ON dm_post.district_code_heram_who_::text = trim(p.dis_code::text)
  LEFT JOIN dims.dim_health_facilities hf
    ON hf.hf_code_eidews::text = p.hf_code::text
)
SELECT
  disease_id,
  year,
  week::int AS week,
  source_hf_code,
  dis_code,
  dis_name,
  gov_code,
  gov_name_post,
  CASE WHEN hf_code_eidews_dim IS NOT NULL THEN hf_code_eidews_dim ELSE synthetic_hf_code END AS hf_code_eidews,
  CASE WHEN hf_code_eidews_dim IS NOT NULL THEN hf_code_dim ELSE synthetic_hf_code END AS hf_code,
  CASE
    WHEN hf_code_eidews_dim IS NOT NULL THEN COALESCE(hf_code_mapped_dim, hf_code_dim)
    ELSE synthetic_hf_code
  END AS hf_code_mapped,
  CASE WHEN hf_code_eidews_dim IS NOT NULL THEN COALESCE(hf_name_dim, source_hf_name) ELSE source_hf_name END AS hf_name,
  CASE WHEN hf_code_eidews_dim IS NOT NULL THEN COALESCE(hf_type_dim, source_hf_type) ELSE source_hf_type END AS hf_type,
  CASE WHEN hf_code_eidews_dim IS NOT NULL THEN COALESCE(hf_owner_dim, source_hf_owner) ELSE source_hf_owner END AS hf_owner,
  CASE
    WHEN post_district_code_nmcp IS NOT NULL THEN post_district_code_nmcp
    ELSE concat('UNRESOLVED_DH_', coalesce(regexp_replace(NULLIF(trim(dis_code), ''), '[^A-Za-z0-9]+', '_', 'g'), 'NA'))
  END AS district_code,
  CASE
    WHEN post_district_code_nmcp IS NOT NULL THEN post_gov_name_nmcp
    ELSE 'Unresolved source governorate'
  END AS gov_name,
  CASE
    WHEN post_district_code_nmcp IS NOT NULL THEN post_district_name_nmcp
    ELSE 'Unresolved source district'
  END AS district_name,
  CASE
    WHEN NULLIF(trim(dis_code), '') IS NULL THEN 'blank_source_district_code'
    WHEN post_district_code_nmcp IS NULL THEN 'unresolved_district_code'
    ELSE 'mapped'
  END AS district_mapping_status,
  CASE
    WHEN hf_code_eidews_dim IS NOT NULL THEN 'mapped'
    WHEN NULLIF(trim(source_hf_code), '') IS NULL THEN 'blank_source_hf_code'
    ELSE 'unresolved_hf_code'
  END AS hf_mapping_status,
  CASE
    WHEN post_district_code_nmcp IS NULL THEN NULL
    WHEN lower(regexp_replace(trim(COALESCE(dis_name, '')), '[[:space:]]+', ' ', 'g'))
      <> lower(regexp_replace(trim(COALESCE(post_district_name_nmcp, '')), '[[:space:]]+', ' ', 'g'))
      OR lower(regexp_replace(trim(COALESCE(gov_name_post, '')), '[[:space:]]+', ' ', 'g'))
      <> lower(regexp_replace(trim(COALESCE(post_gov_name_nmcp, '')), '[[:space:]]+', ' ', 'g'))
    THEN 'source_name_variant'
    ELSE 'source_name_matches_mapping'
  END AS district_source_name_status,
  (hf_code_eidews_dim IS NULL) AS is_synthetic
FROM post_facility_base;

CREATE UNIQUE INDEX malaria_post_facility_bridge_uniq
  ON surveillance_audit.malaria_post_facility_bridge (disease_id);

CREATE TABLE surveillance_audit.malaria_period_source AS
WITH
pre_raw AS (
  SELECT
    n.year::int AS year,
    CASE WHEN n.year <= 2016 THEN 'M' ELSE 'W' END AS period_type,
    CASE
      WHEN n.year <= 2016 THEN n.month
      WHEN NULLIF(trim(n.week), '') ~ '^[0-9]+$' THEN NULLIF(trim(n.week), '')::int
      ELSE NULL
    END AS week,
    CASE
      WHEN n.year <= 2016 THEN make_date(n.year, n.month, 1)
      WHEN NULLIF(trim(n.week), '') ~ '^[0-9]+$' THEN to_date((n.year::text || '-' || lpad(NULLIF(trim(n.week), ''), 2, '0')), 'IYYY-IW')
      ELSE NULL::date
    END AS period_start_date,
    dm.nmcp_unit_en AS nmcp_unit_name,
    dm.district_code_nmcp AS district_code,
    dm.gov_name_en AS gov_name,
    dm.district_name_en AS district_name,
    hf.hf_code::text AS hf_code,
    hf.hf_name,
    hf.hf_type,
    hf.hf_owner,
    hf.hf_code_eidews,
    hf.hf_code_mapped,
    dc.data_class_id,
    n.confirmed_total,
    n.rdt_positive,
    n.mic_positive,
    n.probable_cases,
    n.inpatienttotal,
    n.deaths,
    n.pf,
    n.pv,
    n.rdt_examined,
    n.rdt_pf,
    n.rdt_pv,
    n.rdt_other,
    n.mic_examined,
    n.mic_pf,
    n.mic_pv,
    n.mic_mix,
    n.mic_pother
  FROM external.malaria_data_pre_2023 n
  JOIN dims.district_codes_mapping dm
    ON dm.district_code_nmcp::text = n.district_id_nmcp::text
  JOIN dims.dim_health_facilities hf
    ON hf.hf_code::text = n.hf_code_link::text
  JOIN external.m_data_classes dc
    ON dc.data_class_category::text = n.class_name_short::text
  WHERE n.year BETWEEN 2011 AND 2022
),
pre_wide AS (
  SELECT
    year,
    period_type,
    week,
    period_start_date,
    nmcp_unit_name,
    district_code,
    gov_name,
    district_name,
    hf_code,
    hf_name,
    hf_type,
    hf_owner,
    hf_code_eidews,
    hf_code_mapped,
    'mapped'::text AS district_mapping_status,
    'mapped'::text AS hf_mapping_status,
    NULL::text AS district_source_name_status,
    (
      COALESCE(SUM(confirmed_total) FILTER (
        WHERE (
          (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
          AND data_class_id = ANY (ARRAY[2, 5])
        )
        OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
      ), 0)
      + COALESCE(SUM(COALESCE(pf, 0) + COALESCE(pv, 0) + COALESCE(mic_mix, 0)) FILTER (
        WHERE year = 2017 AND data_class_id = 9
      ), 0)
    )::bigint AS confirmed_cases,
    COALESCE(SUM(rdt_examined) FILTER (
      WHERE (
        (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
        AND data_class_id = ANY (ARRAY[2, 5])
      )
      OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
    ), 0)::bigint AS rdt_examined_total,
    COALESCE(SUM(mic_examined) FILTER (
      WHERE (
        (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
        AND data_class_id = ANY (ARRAY[2, 5])
      )
      OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
    ), 0)::bigint AS mic_examined_total,
    COALESCE(SUM(rdt_positive) FILTER (
      WHERE (
        (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
        AND data_class_id = ANY (ARRAY[2, 5])
      )
      OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
    ), 0)::bigint AS pos_rdt,
    COALESCE(SUM(mic_positive) FILTER (
      WHERE (
        (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
        AND data_class_id = ANY (ARRAY[2, 5])
      )
      OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
    ), 0)::bigint AS pos_mic,
    COALESCE(SUM(probable_cases) FILTER (
      WHERE (
        (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
        AND data_class_id = ANY (ARRAY[2, 5])
      )
      OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
    ), 0)::bigint AS probable_cases,
    COALESCE(SUM(inpatienttotal) FILTER (
      WHERE (
        (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
        AND data_class_id = ANY (ARRAY[2, 5])
      )
      OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
    ), 0)::bigint AS total_addmision,
    COALESCE(SUM(deaths) FILTER (
      WHERE (
        (year BETWEEN 2011 AND 2016 OR year BETWEEN 2018 AND 2021)
        AND data_class_id = ANY (ARRAY[2, 5])
      )
      OR (year = 2017 AND data_class_id = 9)
      OR (year = 2022 AND data_class_id = ANY (ARRAY[1, 3, 4, 6]))
    ), 0)::bigint AS total_death_of_addmision,
    NULL::numeric AS total_caes,
    SUM(rdt_examined) FILTER (WHERE data_class_id = 3)::bigint AS mls5_rpt_tt,
    SUM(rdt_positive) FILTER (WHERE data_class_id = 3)::bigint AS mls5_rpt_pos,
    SUM(rdt_pf) FILTER (WHERE data_class_id = 3)::bigint AS mls5_para_pf,
    SUM(rdt_pv) FILTER (WHERE data_class_id = 3)::bigint AS mls5_para_pv,
    SUM(rdt_other) FILTER (WHERE data_class_id = 3)::bigint AS mls5_para_othr,
    SUM(mic_examined) FILTER (WHERE data_class_id = 3)::bigint AS mls5_mic_tt,
    SUM(mic_positive) FILTER (WHERE data_class_id = 3)::bigint AS mls5_mic_pos,
    SUM(mic_pf) FILTER (WHERE data_class_id = 3)::bigint AS mls5_pf,
    SUM(mic_pv) FILTER (WHERE data_class_id = 3)::bigint AS mls5_pv,
    SUM(mic_pother) FILTER (WHERE data_class_id = 3)::bigint AS mls5_po,
    SUM(mic_mix) FILTER (WHERE data_class_id = 3)::bigint AS mls5_pm,
    SUM(probable_cases) FILTER (WHERE data_class_id = 3)::bigint AS mls5_pc,
    SUM(inpatienttotal) FILTER (WHERE data_class_id = 3)::bigint AS mls5_ta,
    SUM(deaths) FILTER (WHERE data_class_id = 3)::bigint AS mls5_da,
    SUM(rdt_examined) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_rpt_tt,
    SUM(rdt_positive) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_rpt_pos,
    SUM(rdt_pf) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_para_pf,
    SUM(rdt_pv) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_para_pv,
    SUM(rdt_other) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_para_othr,
    SUM(mic_examined) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_mic_tt,
    SUM(mic_positive) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_mic_pos,
    SUM(mic_pf) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_pf,
    SUM(mic_pv) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_pv,
    SUM(mic_pother) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_po,
    SUM(mic_mix) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_pm,
    SUM(probable_cases) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_pc,
    SUM(inpatienttotal) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_ta,
    SUM(deaths) FILTER (WHERE data_class_id = 6)::bigint AS mgt5_da,
    SUM(rdt_examined) FILTER (WHERE data_class_id = 1)::bigint AS fls5_rpt_tt,
    SUM(rdt_positive) FILTER (WHERE data_class_id = 1)::bigint AS fls5_rpt_pos,
    SUM(rdt_pf) FILTER (WHERE data_class_id = 1)::bigint AS fls5_para_pf,
    SUM(rdt_pv) FILTER (WHERE data_class_id = 1)::bigint AS fls5_para_pv,
    SUM(rdt_other) FILTER (WHERE data_class_id = 1)::bigint AS fls5_para_othr,
    SUM(mic_examined) FILTER (WHERE data_class_id = 1)::bigint AS fls5_mic_tt,
    SUM(mic_positive) FILTER (WHERE data_class_id = 1)::bigint AS fls5_mic_pos,
    SUM(mic_pf) FILTER (WHERE data_class_id = 1)::bigint AS fls5_pf,
    SUM(mic_pv) FILTER (WHERE data_class_id = 1)::bigint AS fls5_pv,
    SUM(mic_pother) FILTER (WHERE data_class_id = 1)::bigint AS fls5_po,
    SUM(mic_mix) FILTER (WHERE data_class_id = 1)::bigint AS fls5_pm,
    SUM(probable_cases) FILTER (WHERE data_class_id = 1)::bigint AS fls5_pc,
    SUM(inpatienttotal) FILTER (WHERE data_class_id = 1)::bigint AS fls5_ta,
    SUM(deaths) FILTER (WHERE data_class_id = 1)::bigint AS fls5_da,
    SUM(rdt_examined) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_rpt_tt,
    SUM(rdt_positive) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_rpt_pos,
    SUM(rdt_pf) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_para_pf,
    SUM(rdt_pv) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_para_pv,
    SUM(rdt_other) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_para_othr,
    SUM(mic_examined) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_mic_tt,
    SUM(mic_positive) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_mic_pos,
    SUM(mic_pf) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_pf,
    SUM(mic_pv) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_pv,
    SUM(mic_pother) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_po,
    SUM(mic_mix) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_pm,
    SUM(probable_cases) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_pc,
    SUM(inpatienttotal) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_ta,
    SUM(deaths) FILTER (WHERE data_class_id = 4)::bigint AS fgt5_da,
    SUM(rdt_examined) FILTER (WHERE data_class_id = 7)::bigint AS tf_rpt_tt,
    SUM(rdt_positive) FILTER (WHERE data_class_id = 7)::bigint AS tf_rpt_pos,
    SUM(rdt_pf) FILTER (WHERE data_class_id = 7)::bigint AS tf_para_pf,
    SUM(rdt_pv) FILTER (WHERE data_class_id = 7)::bigint AS tf_para_pv,
    SUM(rdt_other) FILTER (WHERE data_class_id = 7)::bigint AS tf_para_othr,
    SUM(mic_examined) FILTER (WHERE data_class_id = 7)::bigint AS tf_mic_tt,
    SUM(mic_positive) FILTER (WHERE data_class_id = 7)::bigint AS tf_mic_pos,
    SUM(mic_pf) FILTER (WHERE data_class_id = 7)::bigint AS tf_pf,
    SUM(mic_pv) FILTER (WHERE data_class_id = 7)::bigint AS tf_pv,
    SUM(mic_pother) FILTER (WHERE data_class_id = 7)::bigint AS tf_po,
    SUM(mic_mix) FILTER (WHERE data_class_id = 7)::bigint AS tf_pm,
    SUM(probable_cases) FILTER (WHERE data_class_id = 7)::bigint AS tf_pc,
    SUM(inpatienttotal) FILTER (WHERE data_class_id = 7)::bigint AS tf_ta,
    SUM(deaths) FILTER (WHERE data_class_id = 7)::bigint AS tf_da,
    SUM(rdt_examined) FILTER (WHERE data_class_id = 8)::bigint AS pf_rpt_tt,
    SUM(rdt_positive) FILTER (WHERE data_class_id = 8)::bigint AS pf_rpt_pos,
    SUM(rdt_pf) FILTER (WHERE data_class_id = 8)::bigint AS pf_para_pf,
    SUM(rdt_pv) FILTER (WHERE data_class_id = 8)::bigint AS pf_para_pv,
    SUM(rdt_other) FILTER (WHERE data_class_id = 8)::bigint AS pf_para_othr,
    SUM(mic_examined) FILTER (WHERE data_class_id = 8)::bigint AS pf_mic_tt,
    SUM(mic_positive) FILTER (WHERE data_class_id = 8)::bigint AS pf_mic_pos,
    SUM(mic_pf) FILTER (WHERE data_class_id = 8)::bigint AS pf_pf,
    SUM(mic_pv) FILTER (WHERE data_class_id = 8)::bigint AS pf_pv,
    SUM(mic_pother) FILTER (WHERE data_class_id = 8)::bigint AS pf_po,
    SUM(mic_mix) FILTER (WHERE data_class_id = 8)::bigint AS pf_pm,
    SUM(probable_cases) FILTER (WHERE data_class_id = 8)::bigint AS pf_pc,
    SUM(inpatienttotal) FILTER (WHERE data_class_id = 8)::bigint AS pf_ta,
    SUM(deaths) FILTER (WHERE data_class_id = 8)::bigint AS pf_da
  FROM pre_raw
  GROUP BY
    year,
    period_type,
    week,
    period_start_date,
    nmcp_unit_name,
    district_code,
    gov_name,
    district_name,
    hf_code,
    hf_name,
    hf_type,
    hf_owner,
    hf_code_eidews,
    hf_code_mapped
),
post_norm AS (
  SELECT
    p.year::int AS year,
    'W'::text AS period_type,
    p.week::int AS week,
    p.period_start_date::date AS period_start_date,
    NULL::text AS nmcp_unit_name,
    b.district_code,
    b.gov_name,
    b.district_name,
    b.hf_code,
    b.hf_name,
    b.hf_type,
    b.hf_owner,
    b.hf_code_eidews,
    b.hf_code_mapped,
    b.district_mapping_status,
    b.hf_mapping_status,
    b.district_source_name_status,
    (COALESCE(p.pos_rdt::bigint, 0) + COALESCE(p.pos_mic::bigint, 0))::bigint AS confirmed_cases,
    (
      COALESCE(p.mls5_rpt_tt::bigint, 0)
      + COALESCE(p.mgt5_rpt_tt::bigint, 0)
      + COALESCE(p.fls5_rpt_tt::bigint, 0)
      + COALESCE(p.fgt5_rpt_tt::bigint, 0)
    )::bigint AS rdt_examined_total,
    (
      COALESCE(p.mls5_mic_tt::bigint, 0)
      + COALESCE(p.mgt5_mic_tt::bigint, 0)
      + COALESCE(p.fls5_mic_tt::bigint, 0)
      + COALESCE(p.fgt5_mic_tt::bigint, 0)
    )::bigint AS mic_examined_total,
    p.pos_rdt::bigint AS pos_rdt,
    p.pos_mic::bigint AS pos_mic,
    p.probable_cases::bigint AS probable_cases,
    p.total_addmision::bigint AS total_addmision,
    p.total_death_of_addmision::bigint AS total_death_of_addmision,
    p.total_caes::numeric AS total_caes,
    p.mls5_rpt_tt::bigint AS mls5_rpt_tt,
    p.mls5_rpt_pos::bigint AS mls5_rpt_pos,
    p.mls5_para_pf::bigint AS mls5_para_pf,
    p.mls5_para_pv::bigint AS mls5_para_pv,
    p.mls5_para_othr::bigint AS mls5_para_othr,
    p.mls5_mic_tt::bigint AS mls5_mic_tt,
    p.mls5_mic_pos::bigint AS mls5_mic_pos,
    p.mls5_pf::bigint AS mls5_pf,
    p.mls5_pv::bigint AS mls5_pv,
    p.mls5_po::bigint AS mls5_po,
    p.mls5_pm::bigint AS mls5_pm,
    p.mls5_pc::bigint AS mls5_pc,
    p.mls5_ta::bigint AS mls5_ta,
    p.mls5_da::bigint AS mls5_da,
    p.mgt5_rpt_tt::bigint AS mgt5_rpt_tt,
    p.mgt5_rpt_pos::bigint AS mgt5_rpt_pos,
    p.mgt5_para_pf::bigint AS mgt5_para_pf,
    p.mgt5_para_pv::bigint AS mgt5_para_pv,
    p.mgt5_para_othr::bigint AS mgt5_para_othr,
    p.mgt5_mic_tt::bigint AS mgt5_mic_tt,
    p.mgt5_mic_pos::bigint AS mgt5_mic_pos,
    p.mgt5_pf::bigint AS mgt5_pf,
    p.mgt5_pv::bigint AS mgt5_pv,
    p.mgt5_po::bigint AS mgt5_po,
    p.mgt5_pm::bigint AS mgt5_pm,
    p.mgt5_pc::bigint AS mgt5_pc,
    p.mgt5_ta::bigint AS mgt5_ta,
    p.mgt5_da::bigint AS mgt5_da,
    p.fls5_rpt_tt::bigint AS fls5_rpt_tt,
    p.fls5_rpt_pos::bigint AS fls5_rpt_pos,
    p.fls5_para_pf::bigint AS fls5_para_pf,
    p.fls5_para_pv::bigint AS fls5_para_pv,
    p.fls5_para_othr::bigint AS fls5_para_othr,
    p.fls5_mic_tt::bigint AS fls5_mic_tt,
    p.fls5_mic_pos::bigint AS fls5_mic_pos,
    p.fls5_pf::bigint AS fls5_pf,
    p.fls5_pv::bigint AS fls5_pv,
    p.fls5_po::bigint AS fls5_po,
    p.fls5_pm::bigint AS fls5_pm,
    p.fls5_pc::bigint AS fls5_pc,
    p.fls5_ta::bigint AS fls5_ta,
    p.fls5_da::bigint AS fls5_da,
    p.fgt5_rpt_tt::bigint AS fgt5_rpt_tt,
    p.fgt5_rpt_pos::bigint AS fgt5_rpt_pos,
    p.fgt5_para_pf::bigint AS fgt5_para_pf,
    p.fgt5_para_pv::bigint AS fgt5_para_pv,
    p.fgt5_para_othr::bigint AS fgt5_para_othr,
    p.fgt5_mic_tt::bigint AS fgt5_mic_tt,
    p.fgt5_mic_pos::bigint AS fgt5_mic_pos,
    p.fgt5_pf::bigint AS fgt5_pf,
    p.fgt5_pv::bigint AS fgt5_pv,
    p.fgt5_po::bigint AS fgt5_po,
    p.fgt5_pm::bigint AS fgt5_pm,
    p.fgt5_pc::bigint AS fgt5_pc,
    p.fgt5_ta::bigint AS fgt5_ta,
    p.fgt5_da::bigint AS fgt5_da,
    p.tf_rpt_tt::bigint AS tf_rpt_tt,
    p.tf_rpt_pos::bigint AS tf_rpt_pos,
    p.tf_para_pf::bigint AS tf_para_pf,
    p.tf_para_pv::bigint AS tf_para_pv,
    p.tf_para_othr::bigint AS tf_para_othr,
    p.tf_mic_tt::bigint AS tf_mic_tt,
    p.tf_mic_pos::bigint AS tf_mic_pos,
    p.tf_pf::bigint AS tf_pf,
    p.tf_pv::bigint AS tf_pv,
    p.tf_po::bigint AS tf_po,
    p.tf_pm::bigint AS tf_pm,
    p.tf_pc::bigint AS tf_pc,
    p.tf_ta::bigint AS tf_ta,
    p.tf_da::bigint AS tf_da,
    p.pf_rpt_tt::bigint AS pf_rpt_tt,
    p.pf_rpt_pos::bigint AS pf_rpt_pos,
    p.pf_para_pf::bigint AS pf_para_pf,
    p.pf_para_pv::bigint AS pf_para_pv,
    p.pf_para_othr::bigint AS pf_para_othr,
    p.pf_mic_tt::bigint AS pf_mic_tt,
    p.pf_mic_pos::bigint AS pf_mic_pos,
    p.pf_pf::bigint AS pf_pf,
    p.pf_pv::bigint AS pf_pv,
    p.pf_po::bigint AS pf_po,
    p.pf_pm::bigint AS pf_pm,
    p.pf_pc::bigint AS pf_pc,
    p.pf_ta::bigint AS pf_ta,
    p.pf_da::bigint AS pf_da
  FROM external.malaria_data_post_2023 p
  JOIN surveillance_audit.malaria_post_facility_bridge b
    ON b.disease_id = p.disease_id
),
merged_rows AS (
  SELECT * FROM pre_wide
  UNION ALL
  SELECT * FROM post_norm
)
SELECT
  year,
  period_type,
  week,
  period_start_date,
  nmcp_unit_name,
  district_code,
  gov_name,
  district_name,
  hf_code,
  hf_name,
  hf_type,
  hf_owner,
  hf_code_eidews,
  hf_code_mapped,
  CASE
    WHEN bool_or(district_mapping_status = 'unresolved_district_code') THEN 'unresolved_district_code'
    WHEN bool_or(district_mapping_status = 'blank_source_district_code') THEN 'blank_source_district_code'
    ELSE 'mapped'
  END AS district_mapping_status,
  CASE
    WHEN bool_or(hf_mapping_status = 'unresolved_hf_code') THEN 'unresolved_hf_code'
    WHEN bool_or(hf_mapping_status = 'blank_source_hf_code') THEN 'blank_source_hf_code'
    ELSE 'mapped'
  END AS hf_mapping_status,
  CASE
    WHEN bool_or(district_source_name_status = 'source_name_variant') THEN 'source_name_variant'
    WHEN bool_or(district_source_name_status = 'source_name_matches_mapping') THEN 'source_name_matches_mapping'
    ELSE NULL
  END AS district_source_name_status,
  SUM(confirmed_cases)::bigint AS confirmed_cases,
  SUM(rdt_examined_total)::bigint AS rdt_examined_total,
  SUM(mic_examined_total)::bigint AS mic_examined_total,
  SUM(pos_rdt)::bigint AS pos_rdt,
  SUM(pos_mic)::bigint AS pos_mic,
  SUM(probable_cases)::bigint AS probable_cases,
  SUM(total_addmision)::bigint AS total_addmision,
  SUM(total_death_of_addmision)::bigint AS total_death_of_addmision,
  SUM(total_caes)::numeric AS total_caes,
  SUM(mls5_rpt_tt)::bigint AS mls5_rpt_tt,
  SUM(mls5_rpt_pos)::bigint AS mls5_rpt_pos,
  SUM(mls5_para_pf)::bigint AS mls5_para_pf,
  SUM(mls5_para_pv)::bigint AS mls5_para_pv,
  SUM(mls5_para_othr)::bigint AS mls5_para_othr,
  SUM(mls5_mic_tt)::bigint AS mls5_mic_tt,
  SUM(mls5_mic_pos)::bigint AS mls5_mic_pos,
  SUM(mls5_pf)::bigint AS mls5_pf,
  SUM(mls5_pv)::bigint AS mls5_pv,
  SUM(mls5_po)::bigint AS mls5_po,
  SUM(mls5_pm)::bigint AS mls5_pm,
  SUM(mls5_pc)::bigint AS mls5_pc,
  SUM(mls5_ta)::bigint AS mls5_ta,
  SUM(mls5_da)::bigint AS mls5_da,
  SUM(mgt5_rpt_tt)::bigint AS mgt5_rpt_tt,
  SUM(mgt5_rpt_pos)::bigint AS mgt5_rpt_pos,
  SUM(mgt5_para_pf)::bigint AS mgt5_para_pf,
  SUM(mgt5_para_pv)::bigint AS mgt5_para_pv,
  SUM(mgt5_para_othr)::bigint AS mgt5_para_othr,
  SUM(mgt5_mic_tt)::bigint AS mgt5_mic_tt,
  SUM(mgt5_mic_pos)::bigint AS mgt5_mic_pos,
  SUM(mgt5_pf)::bigint AS mgt5_pf,
  SUM(mgt5_pv)::bigint AS mgt5_pv,
  SUM(mgt5_po)::bigint AS mgt5_po,
  SUM(mgt5_pm)::bigint AS mgt5_pm,
  SUM(mgt5_pc)::bigint AS mgt5_pc,
  SUM(mgt5_ta)::bigint AS mgt5_ta,
  SUM(mgt5_da)::bigint AS mgt5_da,
  SUM(fls5_rpt_tt)::bigint AS fls5_rpt_tt,
  SUM(fls5_rpt_pos)::bigint AS fls5_rpt_pos,
  SUM(fls5_para_pf)::bigint AS fls5_para_pf,
  SUM(fls5_para_pv)::bigint AS fls5_para_pv,
  SUM(fls5_para_othr)::bigint AS fls5_para_othr,
  SUM(fls5_mic_tt)::bigint AS fls5_mic_tt,
  SUM(fls5_mic_pos)::bigint AS fls5_mic_pos,
  SUM(fls5_pf)::bigint AS fls5_pf,
  SUM(fls5_pv)::bigint AS fls5_pv,
  SUM(fls5_po)::bigint AS fls5_po,
  SUM(fls5_pm)::bigint AS fls5_pm,
  SUM(fls5_pc)::bigint AS fls5_pc,
  SUM(fls5_ta)::bigint AS fls5_ta,
  SUM(fls5_da)::bigint AS fls5_da,
  SUM(fgt5_rpt_tt)::bigint AS fgt5_rpt_tt,
  SUM(fgt5_rpt_pos)::bigint AS fgt5_rpt_pos,
  SUM(fgt5_para_pf)::bigint AS fgt5_para_pf,
  SUM(fgt5_para_pv)::bigint AS fgt5_para_pv,
  SUM(fgt5_para_othr)::bigint AS fgt5_para_othr,
  SUM(fgt5_mic_tt)::bigint AS fgt5_mic_tt,
  SUM(fgt5_mic_pos)::bigint AS fgt5_mic_pos,
  SUM(fgt5_pf)::bigint AS fgt5_pf,
  SUM(fgt5_pv)::bigint AS fgt5_pv,
  SUM(fgt5_po)::bigint AS fgt5_po,
  SUM(fgt5_pm)::bigint AS fgt5_pm,
  SUM(fgt5_pc)::bigint AS fgt5_pc,
  SUM(fgt5_ta)::bigint AS fgt5_ta,
  SUM(fgt5_da)::bigint AS fgt5_da,
  SUM(tf_rpt_tt)::bigint AS tf_rpt_tt,
  SUM(tf_rpt_pos)::bigint AS tf_rpt_pos,
  SUM(tf_para_pf)::bigint AS tf_para_pf,
  SUM(tf_para_pv)::bigint AS tf_para_pv,
  SUM(tf_para_othr)::bigint AS tf_para_othr,
  SUM(tf_mic_tt)::bigint AS tf_mic_tt,
  SUM(tf_mic_pos)::bigint AS tf_mic_pos,
  SUM(tf_pf)::bigint AS tf_pf,
  SUM(tf_pv)::bigint AS tf_pv,
  SUM(tf_po)::bigint AS tf_po,
  SUM(tf_pm)::bigint AS tf_pm,
  SUM(tf_pc)::bigint AS tf_pc,
  SUM(tf_ta)::bigint AS tf_ta,
  SUM(tf_da)::bigint AS tf_da,
  SUM(pf_rpt_tt)::bigint AS pf_rpt_tt,
  SUM(pf_rpt_pos)::bigint AS pf_rpt_pos,
  SUM(pf_para_pf)::bigint AS pf_para_pf,
  SUM(pf_para_pv)::bigint AS pf_para_pv,
  SUM(pf_para_othr)::bigint AS pf_para_othr,
  SUM(pf_mic_tt)::bigint AS pf_mic_tt,
  SUM(pf_mic_pos)::bigint AS pf_mic_pos,
  SUM(pf_pf)::bigint AS pf_pf,
  SUM(pf_pv)::bigint AS pf_pv,
  SUM(pf_po)::bigint AS pf_po,
  SUM(pf_pm)::bigint AS pf_pm,
  SUM(pf_pc)::bigint AS pf_pc,
  SUM(pf_ta)::bigint AS pf_ta,
  SUM(pf_da)::bigint AS pf_da
FROM merged_rows
GROUP BY
  year,
  period_type,
  week,
  period_start_date,
  nmcp_unit_name,
  district_code,
  gov_name,
  district_name,
  hf_code,
  hf_name,
  hf_type,
  hf_owner,
  hf_code_eidews,
  hf_code_mapped;


CREATE UNIQUE INDEX malaria_period_source_uniq
  ON surveillance_audit.malaria_period_source (period_type, year, week, hf_code);

CREATE TABLE surveillance_audit.malaria_post_unmatched_rows AS
SELECT
  p.*,
  b.source_hf_code,
  b.hf_code AS synthetic_hf_code,
  b.hf_code_eidews AS synthetic_hf_code_eidews,
  b.district_mapping_status,
  b.hf_mapping_status,
  b.district_source_name_status,
  b.is_synthetic
FROM external.malaria_data_post_2023 p
JOIN surveillance_audit.malaria_post_facility_bridge b
  ON b.disease_id = p.disease_id
WHERE b.is_synthetic
;


CREATE INDEX malaria_post_unmatched_rows_idx
  ON surveillance_audit.malaria_post_unmatched_rows (year, dis_code, week, hf_code);

-- Compatibility surface: despite the name, this summarizes synthetic/unmatched
-- HF rows by source district. District-code unresolved QA is built separately
-- below so matched-HF/unmapped-district rows are not hidden.
CREATE TABLE surveillance_audit.malaria_post_unmatched_district_summary AS
SELECT
  p.dis_code::text AS dis_code,
  p.dis_name::text AS dis_name,
  COUNT(*)::bigint AS unmatched_rows,
  SUM(pos_rdt::bigint) AS unmatched_pos_rdt,
  SUM(pos_mic::bigint) AS unmatched_pos_mic,
  SUM(probable_cases::bigint) AS unmatched_probable_cases,
  SUM(total_addmision::bigint) AS unmatched_total_addmision,
  SUM(total_death_of_addmision::bigint) AS unmatched_total_death_of_addmision
FROM external.malaria_data_post_2023 p
JOIN surveillance_audit.malaria_post_facility_bridge b
  ON b.disease_id = p.disease_id
WHERE b.is_synthetic
GROUP BY p.dis_code, p.dis_name
ORDER BY p.dis_code
;


CREATE UNIQUE INDEX malaria_post_unmatched_district_summary_uniq
  ON surveillance_audit.malaria_post_unmatched_district_summary (dis_code, dis_name);

CREATE TABLE surveillance_audit.malaria_post_unresolved_district_rows AS
SELECT
  p.*,
  b.dis_code AS source_dis_code,
  b.dis_name AS source_dis_name,
  b.gov_code AS source_gov_code,
  b.gov_name_post AS source_gov_name,
  b.district_code AS unresolved_district_code,
  b.district_name AS unresolved_district_name,
  b.gov_name AS unresolved_gov_name,
  b.source_hf_code,
  b.hf_code AS bridge_hf_code,
  b.hf_code_eidews AS bridge_hf_code_eidews,
  b.district_mapping_status,
  b.hf_mapping_status,
  b.is_synthetic
FROM external.malaria_data_post_2023 p
JOIN surveillance_audit.malaria_post_facility_bridge b
  ON b.disease_id = p.disease_id
WHERE b.district_mapping_status IN ('blank_source_district_code', 'unresolved_district_code')
;

CREATE INDEX malaria_post_unresolved_district_rows_idx
  ON surveillance_audit.malaria_post_unresolved_district_rows (year, dis_code, week, hf_code);

COMMENT ON TABLE surveillance_audit.malaria_post_unresolved_district_rows IS
  'Post-source rows whose district source code does not map to an NMCP district code; independent of HF mapping status.';

CREATE TABLE surveillance_audit.malaria_post_unresolved_district_summary AS
SELECT
  b.district_mapping_status,
  b.dis_code AS source_dis_code,
  b.dis_name AS source_dis_name,
  b.gov_code AS source_gov_code,
  b.gov_name_post AS source_gov_name,
  COUNT(*)::bigint AS row_count,
  COUNT(*) FILTER (WHERE b.hf_mapping_status = 'mapped')::bigint AS mapped_hf_rows,
  COUNT(*) FILTER (WHERE b.hf_mapping_status <> 'mapped')::bigint AS unresolved_hf_rows,
  COUNT(DISTINCT NULLIF(trim(p.hf_code::text), ''))::bigint AS source_hf_code_count,
  MIN(p.year::int) AS first_year,
  MAX(p.year::int) AS last_year,
  SUM((COALESCE(p.pos_rdt::bigint, 0) + COALESCE(p.pos_mic::bigint, 0)))::bigint AS confirmed_cases,
  SUM(p.pos_rdt::bigint) AS pos_rdt,
  SUM(p.pos_mic::bigint) AS pos_mic,
  SUM(p.probable_cases::bigint) AS probable_cases,
  SUM(p.total_addmision::bigint) AS total_addmision,
  SUM(p.total_death_of_addmision::bigint) AS total_death_of_addmision
FROM external.malaria_data_post_2023 p
JOIN surveillance_audit.malaria_post_facility_bridge b
  ON b.disease_id = p.disease_id
WHERE b.district_mapping_status IN ('blank_source_district_code', 'unresolved_district_code')
GROUP BY
  b.district_mapping_status,
  b.dis_code,
  b.dis_name,
  b.gov_code,
  b.gov_name_post
ORDER BY b.dis_code, b.dis_name
;

CREATE INDEX malaria_post_unresolved_district_summary_idx
  ON surveillance_audit.malaria_post_unresolved_district_summary (district_mapping_status, source_dis_code);

COMMENT ON TABLE surveillance_audit.malaria_post_unresolved_district_summary IS
  'Summary of post-source district codes that do not map to NMCP district codes, including both mapped-HF and unresolved-HF rows.';

CREATE TABLE surveillance_audit.malaria_post_source_name_variant_summary AS
SELECT
  b.dis_code AS source_dis_code,
  b.dis_name AS source_dis_name,
  b.gov_code AS source_gov_code,
  b.gov_name_post AS source_gov_name,
  b.district_code AS district_code_nmcp,
  b.district_name AS canonical_district_name,
  b.gov_name AS canonical_gov_name,
  b.district_source_name_status,
  COUNT(*)::bigint AS row_count,
  COUNT(DISTINCT NULLIF(trim(p.hf_code::text), ''))::bigint AS source_hf_code_count,
  MIN(p.year::int) AS first_year,
  MAX(p.year::int) AS last_year,
  SUM((COALESCE(p.pos_rdt::bigint, 0) + COALESCE(p.pos_mic::bigint, 0)))::bigint AS confirmed_cases,
  SUM(p.pos_rdt::bigint) AS pos_rdt,
  SUM(p.pos_mic::bigint) AS pos_mic,
  SUM(p.probable_cases::bigint) AS probable_cases
FROM external.malaria_data_post_2023 p
JOIN surveillance_audit.malaria_post_facility_bridge b
  ON b.disease_id = p.disease_id
WHERE b.district_source_name_status = 'source_name_variant'
GROUP BY
  b.dis_code,
  b.dis_name,
  b.gov_code,
  b.gov_name_post,
  b.district_code,
  b.district_name,
  b.gov_name,
  b.district_source_name_status
ORDER BY b.district_code, b.dis_code, b.dis_name
;

CREATE INDEX malaria_post_source_name_variant_summary_idx
  ON surveillance_audit.malaria_post_source_name_variant_summary (district_code_nmcp, source_dis_code);

COMMENT ON TABLE surveillance_audit.malaria_post_source_name_variant_summary IS
  'Mapped post-source district/governorate names that differ from canonical NMCP labels; audit-only and not BI filter labels.';

CREATE TABLE surveillance_audit.malaria_post_synthetic_facility_surface AS
SELECT
  b.hf_code AS hf_code,
  b.hf_code_eidews AS hf_code_eidews,
  b.hf_code_mapped AS hf_code_mapped,
  b.hf_name,
  b.hf_type,
  b.hf_owner,
  b.dis_code AS dis_code,
  b.dis_name AS dis_name,
  b.gov_code AS gov_code,
  b.gov_name_post AS source_gov_name,
  b.gov_name,
  b.district_code,
  b.district_name,
  b.district_mapping_status,
  b.hf_mapping_status,
  b.district_source_name_status,
  COUNT(*)::bigint AS row_count,
  SUM(p.pos_rdt::bigint) AS pos_rdt,
  SUM(p.pos_mic::bigint) AS pos_mic,
  SUM(p.probable_cases::bigint) AS probable_cases,
  SUM(p.total_addmision::bigint) AS total_addmision,
  SUM(p.total_death_of_addmision::bigint) AS total_death_of_addmision
FROM surveillance_audit.malaria_post_facility_bridge b
JOIN external.malaria_data_post_2023 p
  ON p.disease_id = b.disease_id
WHERE b.is_synthetic
GROUP BY
  b.hf_code,
  b.hf_code_eidews,
  b.hf_code_mapped,
  b.hf_name,
  b.hf_type,
  b.hf_owner,
  b.dis_code,
  b.dis_name,
  b.gov_code,
  b.gov_name_post,
  b.gov_name,
  b.district_code,
  b.district_name,
  b.district_mapping_status,
  b.hf_mapping_status,
  b.district_source_name_status
;


CREATE INDEX malaria_post_synthetic_facility_surface_idx
  ON surveillance_audit.malaria_post_synthetic_facility_surface (hf_code_eidews);

COMMIT;
