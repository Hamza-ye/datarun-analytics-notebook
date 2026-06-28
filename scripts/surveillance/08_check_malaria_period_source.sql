-- Validate surveillance_audit.malaria_period_source.
--
-- The old analytics MV is only a historical reference. Current-year post-2023
-- data can be partially imported and will change as external rows are loaded.
-- Acceptance is based on internal grain checks and parity with the live
-- external post source, not full row equality with the stale old MV.

WITH old_source AS (
  SELECT * FROM analytics.mv_malaria_post_pre_2023_wide
),
new_source AS (
  SELECT * FROM surveillance_audit.malaria_period_source
),
old_minus_new AS (
  SELECT * FROM old_source
  EXCEPT
  SELECT * FROM new_source
),
new_minus_old AS (
  SELECT * FROM new_source
  EXCEPT
  SELECT * FROM old_source
),
sum_parity AS (
  SELECT
    COALESCE(o.year, n.year) AS year,
    COALESCE(o.pos_rdt, 0) AS old_pos_rdt,
    COALESCE(n.pos_rdt, 0) AS new_pos_rdt,
    COALESCE(o.pos_mic, 0) AS old_pos_mic,
    COALESCE(n.pos_mic, 0) AS new_pos_mic,
    COALESCE(o.probable_cases, 0) AS old_probable_cases,
    COALESCE(n.probable_cases, 0) AS new_probable_cases,
    COALESCE(o.total_addmision, 0) AS old_total_addmision,
    COALESCE(n.total_addmision, 0) AS new_total_addmision,
    COALESCE(o.total_death_of_addmision, 0) AS old_total_death_of_addmision,
    COALESCE(n.total_death_of_addmision, 0) AS new_total_death_of_addmision
  FROM (
    SELECT
      year,
      sum(pos_rdt) AS pos_rdt,
      sum(pos_mic) AS pos_mic,
      sum(probable_cases) AS probable_cases,
      sum(total_addmision) AS total_addmision,
      sum(total_death_of_addmision) AS total_death_of_addmision
    FROM old_source
    GROUP BY year
  ) o
  FULL JOIN (
    SELECT
      year,
      sum(pos_rdt) AS pos_rdt,
      sum(pos_mic) AS pos_mic,
      sum(probable_cases) AS probable_cases,
      sum(total_addmision) AS total_addmision,
      sum(total_death_of_addmision) AS total_death_of_addmision
    FROM new_source
    GROUP BY year
  ) n
    ON n.year = o.year
),
post_external_parity AS (
  SELECT
    COALESCE(e.year, n.year) AS year,
    COALESCE(e.rows, 0) AS external_rows,
    COALESCE(n.rows, 0) AS source_rows,
    COALESCE(e.pos_rdt, 0) AS external_pos_rdt,
    COALESCE(n.pos_rdt, 0) AS source_pos_rdt,
    COALESCE(e.pos_mic, 0) AS external_pos_mic,
    COALESCE(n.pos_mic, 0) AS source_pos_mic,
    COALESCE(e.probable_cases, 0) AS external_probable_cases,
    COALESCE(n.probable_cases, 0) AS source_probable_cases,
    COALESCE(e.total_addmision, 0) AS external_total_addmision,
    COALESCE(n.total_addmision, 0) AS source_total_addmision,
    COALESCE(e.total_death_of_addmision, 0) AS external_total_death_of_addmision,
    COALESCE(n.total_death_of_addmision, 0) AS source_total_death_of_addmision
  FROM (
    SELECT
      year::int AS year,
      count(*) AS rows,
      sum(pos_rdt::bigint) AS pos_rdt,
      sum(pos_mic::bigint) AS pos_mic,
      sum(probable_cases::bigint) AS probable_cases,
      sum(total_addmision::bigint) AS total_addmision,
      sum(total_death_of_addmision::bigint) AS total_death_of_addmision
    FROM external.malaria_data_post_2023
    GROUP BY year::int
  ) e
  FULL JOIN (
    SELECT
      year,
      count(*) AS rows,
      sum(pos_rdt) AS pos_rdt,
      sum(pos_mic) AS pos_mic,
      sum(probable_cases) AS probable_cases,
      sum(total_addmision) AS total_addmision,
      sum(total_death_of_addmision) AS total_death_of_addmision
    FROM new_source
    WHERE year >= 2024
    GROUP BY year
  ) n
    ON n.year = e.year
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
    count(*) FILTER (WHERE NOT is_synthetic) AS matched_rows
  FROM surveillance_audit.malaria_post_facility_bridge
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'row_count' AS metric,
    (SELECT count(*)::text FROM new_source) || ' / ' || (SELECT count(*)::text FROM old_source) AS actual,
    CASE WHEN (SELECT count(*) FROM new_source) > 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    'new source rows / old historical MV rows; old MV can be stale for current-year imports' AS notes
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
    'parity',
    'old_minus_new',
    count(*)::text,
    'INFO',
    'Historical reference rows absent or different in current surveillance source'
  FROM old_minus_new
  UNION ALL
  SELECT
    'parity',
    'new_minus_old',
    count(*)::text,
    'INFO',
    'Current surveillance source rows absent or different in historical old MV'
  FROM new_minus_old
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
    'post_facility_bridge',
    'unmatched_rows',
    (SELECT count(*)::text FROM surveillance_audit.malaria_post_unmatched_rows),
    'INFO',
    'Post-2023 rows using synthetic facility keys'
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
    'post_external_parity',
    year::text,
    jsonb_build_object(
      'row_diff', source_rows - external_rows,
      'pos_rdt_diff', source_pos_rdt - external_pos_rdt,
      'pos_mic_diff', source_pos_mic - external_pos_mic,
      'probable_cases_diff', source_probable_cases - external_probable_cases,
      'total_addmision_diff', source_total_addmision - external_total_addmision,
      'total_death_of_addmision_diff', source_total_death_of_addmision - external_total_death_of_addmision
    )::text,
    CASE
      WHEN source_rows = external_rows
        AND source_pos_rdt = external_pos_rdt
        AND source_pos_mic = external_pos_mic
        AND source_probable_cases = external_probable_cases
        AND source_total_addmision = external_total_addmision
        AND source_total_death_of_addmision = external_total_death_of_addmision
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Post-2023 source rows and totals match current external imports'
  FROM post_external_parity
  UNION ALL
  SELECT
    'sum_parity',
    year::text,
    jsonb_build_object(
      'pos_rdt_diff', new_pos_rdt - old_pos_rdt,
      'pos_mic_diff', new_pos_mic - old_pos_mic,
      'probable_cases_diff', new_probable_cases - old_probable_cases,
      'total_addmision_diff', new_total_addmision - old_total_addmision,
      'total_death_of_addmision_diff', new_total_death_of_addmision - old_total_death_of_addmision
    )::text,
    CASE
      WHEN year = 2026 AND (
        new_pos_rdt <> old_pos_rdt
        OR new_pos_mic <> old_pos_mic
        OR new_probable_cases <> old_probable_cases
        OR new_total_addmision <> old_total_addmision
        OR new_total_death_of_addmision <> old_total_death_of_addmision
      )
      THEN 'INFO'
      WHEN new_pos_rdt = old_pos_rdt
        AND new_pos_mic = old_pos_mic
        AND new_probable_cases = old_probable_cases
        AND new_total_addmision = old_total_addmision
        AND new_total_death_of_addmision = old_total_death_of_addmision
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Yearly metric comparison against old historical MV; 2026 can differ as external imports continue'
  FROM sum_parity
) checks
ORDER BY section, metric;
