-- Validate surveillance_audit.malaria_period_source.
--
-- The old analytics MV is historical parity context only. Acceptance is based
-- on the active source-shape rule against the live external source tables and
-- on internal grain checks.

WITH new_source AS (
  SELECT * FROM surveillance_audit.malaria_period_source
),
old_source_common AS (
  SELECT
    year,
    period_type,
    week,
    hf_code::text AS hf_code,
    pos_rdt,
    pos_mic,
    probable_cases,
    total_addmision,
    total_death_of_addmision
  FROM analytics.mv_malaria_post_pre_2023_wide
),
new_source_common AS (
  SELECT
    year,
    period_type,
    week,
    hf_code::text AS hf_code,
    pos_rdt,
    pos_mic,
    probable_cases,
    total_addmision,
    total_death_of_addmision
  FROM new_source
),
old_minus_new AS (
  SELECT * FROM old_source_common
  EXCEPT
  SELECT * FROM new_source_common
),
new_minus_old AS (
  SELECT * FROM new_source_common
  EXCEPT
  SELECT * FROM old_source_common
),
pre_join_profile AS (
  SELECT
    n.year::int AS year,
    count(*) AS source_rows,
    count(*) FILTER (WHERE dm.district_code_nmcp IS NULL) AS missing_district_map,
    count(*) FILTER (WHERE hf.hf_code IS NULL) AS missing_hf_map,
    count(*) FILTER (WHERE dc.data_class_id IS NULL) AS missing_class_map
  FROM external.malaria_data_pre_2023 n
  LEFT JOIN dims.district_codes_mapping dm
    ON dm.district_code_nmcp::text = n.district_id_nmcp::text
  LEFT JOIN dims.dim_health_facilities hf
    ON hf.hf_code::text = n.hf_code_link::text
  LEFT JOIN external.m_data_classes dc
    ON dc.data_class_category::text = n.class_name_short::text
  WHERE n.year BETWEEN 2011 AND 2022
  GROUP BY n.year::int
),
pre_joined AS (
  SELECT
    n.year::int AS year,
    dc.data_class_id,
    n.confirmed_total,
    n.rdt_examined,
    n.mic_examined,
    n.rdt_positive,
    n.mic_positive,
    n.probable_cases,
    n.inpatienttotal,
    n.deaths,
    n.pf,
    n.pv,
    n.mic_mix
  FROM external.malaria_data_pre_2023 n
  JOIN dims.district_codes_mapping dm
    ON dm.district_code_nmcp::text = n.district_id_nmcp::text
  JOIN dims.dim_health_facilities hf
    ON hf.hf_code::text = n.hf_code_link::text
  JOIN external.m_data_classes dc
    ON dc.data_class_category::text = n.class_name_short::text
  WHERE n.year BETWEEN 2011 AND 2022
),
pre_expected AS (
  SELECT
    year,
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
    ), 0)::bigint AS total_death_of_addmision
  FROM pre_joined
  GROUP BY year
),
pre_actual AS (
  SELECT
    year,
    sum(confirmed_cases)::bigint AS confirmed_cases,
    sum(rdt_examined_total)::bigint AS rdt_examined_total,
    sum(mic_examined_total)::bigint AS mic_examined_total,
    sum(pos_rdt)::bigint AS pos_rdt,
    sum(pos_mic)::bigint AS pos_mic,
    sum(probable_cases)::bigint AS probable_cases,
    sum(total_addmision)::bigint AS total_addmision,
    sum(total_death_of_addmision)::bigint AS total_death_of_addmision
  FROM new_source
  WHERE year BETWEEN 2011 AND 2022
  GROUP BY year
),
pre_source_shape_parity AS (
  SELECT
    COALESCE(e.year, a.year) AS year,
    COALESCE(a.confirmed_cases, 0) - COALESCE(e.confirmed_cases, 0) AS confirmed_cases_diff,
    COALESCE(a.rdt_examined_total, 0) - COALESCE(e.rdt_examined_total, 0) AS rdt_examined_total_diff,
    COALESCE(a.mic_examined_total, 0) - COALESCE(e.mic_examined_total, 0) AS mic_examined_total_diff,
    COALESCE(a.pos_rdt, 0) - COALESCE(e.pos_rdt, 0) AS pos_rdt_diff,
    COALESCE(a.pos_mic, 0) - COALESCE(e.pos_mic, 0) AS pos_mic_diff,
    COALESCE(a.probable_cases, 0) - COALESCE(e.probable_cases, 0) AS probable_cases_diff,
    COALESCE(a.total_addmision, 0) - COALESCE(e.total_addmision, 0) AS total_addmision_diff,
    COALESCE(a.total_death_of_addmision, 0) - COALESCE(e.total_death_of_addmision, 0) AS total_death_of_addmision_diff
  FROM pre_expected e
  FULL JOIN pre_actual a
    ON a.year = e.year
),
post_expected AS (
  SELECT
    year::int AS year,
    count(*) AS rows,
    sum(COALESCE(pos_rdt::bigint, 0) + COALESCE(pos_mic::bigint, 0))::bigint AS confirmed_cases,
    sum(
      COALESCE(mls5_rpt_tt::bigint, 0)
      + COALESCE(mgt5_rpt_tt::bigint, 0)
      + COALESCE(fls5_rpt_tt::bigint, 0)
      + COALESCE(fgt5_rpt_tt::bigint, 0)
    )::bigint AS rdt_examined_total,
    sum(
      COALESCE(mls5_mic_tt::bigint, 0)
      + COALESCE(mgt5_mic_tt::bigint, 0)
      + COALESCE(fls5_mic_tt::bigint, 0)
      + COALESCE(fgt5_mic_tt::bigint, 0)
    )::bigint AS mic_examined_total,
    sum(pos_rdt::bigint)::bigint AS pos_rdt,
    sum(pos_mic::bigint)::bigint AS pos_mic,
    sum(probable_cases::bigint)::bigint AS probable_cases,
    sum(total_addmision::bigint)::bigint AS total_addmision,
    sum(total_death_of_addmision::bigint)::bigint AS total_death_of_addmision
  FROM external.malaria_data_post_2023
  GROUP BY year::int
),
post_actual AS (
  SELECT
    year,
    count(*) AS rows,
    sum(confirmed_cases)::bigint AS confirmed_cases,
    sum(rdt_examined_total)::bigint AS rdt_examined_total,
    sum(mic_examined_total)::bigint AS mic_examined_total,
    sum(pos_rdt)::bigint AS pos_rdt,
    sum(pos_mic)::bigint AS pos_mic,
    sum(probable_cases)::bigint AS probable_cases,
    sum(total_addmision)::bigint AS total_addmision,
    sum(total_death_of_addmision)::bigint AS total_death_of_addmision
  FROM new_source
  WHERE period_type = 'W'
    AND year IN (SELECT year FROM post_expected)
  GROUP BY year
),
post_external_parity AS (
  SELECT
    COALESCE(e.year, a.year) AS year,
    COALESCE(a.rows, 0) - COALESCE(e.rows, 0) AS row_diff,
    COALESCE(a.confirmed_cases, 0) - COALESCE(e.confirmed_cases, 0) AS confirmed_cases_diff,
    COALESCE(a.rdt_examined_total, 0) - COALESCE(e.rdt_examined_total, 0) AS rdt_examined_total_diff,
    COALESCE(a.mic_examined_total, 0) - COALESCE(e.mic_examined_total, 0) AS mic_examined_total_diff,
    COALESCE(a.pos_rdt, 0) - COALESCE(e.pos_rdt, 0) AS pos_rdt_diff,
    COALESCE(a.pos_mic, 0) - COALESCE(e.pos_mic, 0) AS pos_mic_diff,
    COALESCE(a.probable_cases, 0) - COALESCE(e.probable_cases, 0) AS probable_cases_diff,
    COALESCE(a.total_addmision, 0) - COALESCE(e.total_addmision, 0) AS total_addmision_diff,
    COALESCE(a.total_death_of_addmision, 0) - COALESCE(e.total_death_of_addmision, 0) AS total_death_of_addmision_diff
  FROM post_expected e
  FULL JOIN post_actual a
    ON a.year = e.year
),
source_coverage AS (
  SELECT
    year,
    period_type,
    min(week) AS min_period,
    max(week) AS max_period,
    count(*) AS rows
  FROM new_source
  GROUP BY year, period_type
),
post_quality AS (
  SELECT
    count(*) AS bridge_rows,
    count(*) FILTER (WHERE is_synthetic) AS synthetic_rows,
    count(*) FILTER (WHERE NOT is_synthetic) AS matched_rows,
    count(*) FILTER (WHERE district_mapping_status = 'mapped') AS district_mapped_rows,
    count(*) FILTER (WHERE district_mapping_status <> 'mapped') AS district_unresolved_rows,
    count(*) FILTER (WHERE district_source_name_status = 'source_name_variant') AS district_source_name_variant_rows
  FROM surveillance_audit.malaria_post_facility_bridge
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'row_count' AS metric,
    (SELECT count(*)::text FROM new_source) || ' / ' || (SELECT count(*)::text FROM old_source_common) AS actual,
    CASE WHEN (SELECT count(*) FROM new_source) > 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    'new source rows / old historical MV common rows; old MV is parity context only' AS notes
  UNION ALL
  SELECT
    'base',
    'duplicate_grain',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate period_type/year/week/hf_code rows in new source'
  FROM (
    SELECT period_type, year, week, hf_code
    FROM new_source
    GROUP BY period_type, year, week, hf_code
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'base',
    'required_core_columns',
    count(*)::text,
    CASE WHEN count(*) = 3 THEN 'PASS' ELSE 'FAIL' END,
    'Source-normalized core fields required by the accepted source-shape rule'
  FROM information_schema.columns
  WHERE table_schema = 'surveillance_audit'
    AND table_name = 'malaria_period_source'
    AND column_name IN ('confirmed_cases', 'rdt_examined_total', 'mic_examined_total')
  UNION ALL
  SELECT
    'pre_join_coverage',
    year::text,
    jsonb_build_object(
      'source_rows', source_rows,
      'missing_district_map', missing_district_map,
      'missing_hf_map', missing_hf_map,
      'missing_class_map', missing_class_map
    )::text,
    CASE
      WHEN missing_district_map = 0 AND missing_hf_map = 0 AND missing_class_map = 0
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Pre-2023 source rows must resolve through the accepted inner joins'
  FROM pre_join_profile
  UNION ALL
  SELECT
    'pre_source_shape_parity',
    year::text,
    jsonb_build_object(
      'confirmed_cases_diff', confirmed_cases_diff,
      'rdt_examined_total_diff', rdt_examined_total_diff,
      'mic_examined_total_diff', mic_examined_total_diff,
      'pos_rdt_diff', pos_rdt_diff,
      'pos_mic_diff', pos_mic_diff,
      'probable_cases_diff', probable_cases_diff,
      'total_addmision_diff', total_addmision_diff,
      'total_death_of_addmision_diff', total_death_of_addmision_diff
    )::text,
    CASE
      WHEN confirmed_cases_diff = 0
        AND rdt_examined_total_diff = 0
        AND mic_examined_total_diff = 0
        AND pos_rdt_diff = 0
        AND pos_mic_diff = 0
        AND probable_cases_diff = 0
        AND total_addmision_diff = 0
        AND total_death_of_addmision_diff = 0
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Pre-2023 source totals match the accepted year-family source-shape rule'
  FROM pre_source_shape_parity
  UNION ALL
  SELECT
    'post_external_parity',
    year::text,
    jsonb_build_object(
      'row_diff', row_diff,
      'confirmed_cases_diff', confirmed_cases_diff,
      'rdt_examined_total_diff', rdt_examined_total_diff,
      'mic_examined_total_diff', mic_examined_total_diff,
      'pos_rdt_diff', pos_rdt_diff,
      'pos_mic_diff', pos_mic_diff,
      'probable_cases_diff', probable_cases_diff,
      'total_addmision_diff', total_addmision_diff,
      'total_death_of_addmision_diff', total_death_of_addmision_diff
    )::text,
    CASE
      WHEN row_diff = 0
        AND confirmed_cases_diff = 0
        AND rdt_examined_total_diff = 0
        AND mic_examined_total_diff = 0
        AND pos_rdt_diff = 0
        AND pos_mic_diff = 0
        AND probable_cases_diff = 0
        AND total_addmision_diff = 0
        AND total_death_of_addmision_diff = 0
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Post-2023 source rows and accepted core totals match current external imports'
  FROM post_external_parity
  UNION ALL
  SELECT
    'post_facility_bridge',
    'row_profile',
    jsonb_build_object(
      'bridge_rows', bridge_rows,
      'matched_rows', matched_rows,
      'synthetic_rows', synthetic_rows
    )::text,
    'INFO',
    'Post-2023 facility bridge match profile'
  FROM post_quality
  UNION ALL
  SELECT
    'post_district_bridge',
    'row_profile',
    jsonb_build_object(
      'district_mapped_rows', district_mapped_rows,
      'district_unresolved_rows', district_unresolved_rows,
      'district_source_name_variant_rows', district_source_name_variant_rows
    )::text,
    'INFO',
    'Post-2023 district code mapping and source-name variant profile'
  FROM post_quality
  UNION ALL
  SELECT
    'post_facility_bridge',
    'unmatched_rows',
    (SELECT count(*)::text FROM surveillance_audit.malaria_post_unmatched_rows),
    'INFO',
    'Post-2023 rows using synthetic facility keys'
  UNION ALL
  SELECT
    'post_district_bridge',
    'unresolved_district_rows',
    (SELECT count(*)::text FROM surveillance_audit.malaria_post_unresolved_district_rows),
    'INFO',
    'Post-2023 rows whose source district code does not map to NMCP'
  UNION ALL
  SELECT
    'post_district_bridge',
    'unresolved_district_summary',
    (SELECT count(*)::text FROM surveillance_audit.malaria_post_unresolved_district_summary),
    'INFO',
    'Unresolved post source district-code summary rows'
  UNION ALL
  SELECT
    'post_district_bridge',
    'source_name_variant_summary',
    (SELECT count(*)::text FROM surveillance_audit.malaria_post_source_name_variant_summary),
    'INFO',
    'Mapped post source district/governorate spellings that differ from canonical NMCP labels'
  UNION ALL
  SELECT
    'post_facility_bridge',
    'synthetic_facilities',
    (SELECT count(*)::text FROM surveillance_audit.malaria_post_synthetic_facility_surface),
    'INFO',
    'Synthetic post facility surface rows'
  UNION ALL
  SELECT
    'source_coverage',
    year::text || '_' || period_type,
    jsonb_build_object(
      'min_period', min_period,
      'max_period', max_period,
      'rows', rows
    )::text,
    'INFO',
    'Current imported source coverage by year and period type'
  FROM source_coverage
  UNION ALL
  SELECT
    'historical_mv_reference',
    'old_minus_new_common',
    count(*)::text,
    'INFO',
    'Historical MV common rows absent or different in current surveillance source'
  FROM old_minus_new
  UNION ALL
  SELECT
    'historical_mv_reference',
    'new_minus_old_common',
    count(*)::text,
    'INFO',
    'Current surveillance common rows absent or different in historical MV'
  FROM new_minus_old
) checks
ORDER BY section, metric;
