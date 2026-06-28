-- Validation checks for gis.population_villages_2026_raw.
-- This script is read-only and returns a check table suitable for markdown capture.

WITH raw AS (
  SELECT
    *,
    NULLIF(trim(ppc_code), '') AS ppc_code_norm,
    NULLIF(trim(id_code), '') AS id_code_norm
  FROM gis.population_villages_2026_raw
),
base AS (
  SELECT
    count(*) AS rows_loaded,
    count(DISTINCT source_file_sha256) AS source_hash_count,
    min(raw_row_id) AS min_raw_row_id,
    max(raw_row_id) AS max_raw_row_id
  FROM raw
),
key_stats AS (
  SELECT
    count(*) FILTER (WHERE ppc_code_norm IS NULL) AS ppc_blank_rows,
    count(*) FILTER (WHERE ppc_code_norm = '0') AS ppc_zero_rows,
    count(DISTINCT ppc_code_norm) FILTER (WHERE ppc_code_norm IS NOT NULL AND ppc_code_norm <> '0') AS ppc_distinct_nonzero,
    count(*) FILTER (WHERE id_code_norm IS NULL) AS id_blank_rows,
    count(*) FILTER (WHERE id_code_norm = '0') AS id_zero_rows,
    count(DISTINCT id_code_norm) FILTER (WHERE id_code_norm IS NOT NULL AND id_code_norm <> '0') AS id_distinct_nonzero
  FROM raw
),
ppc_dups AS (
  SELECT
    count(*) AS duplicate_ppc_keys,
    COALESCE(sum(n - 1), 0) AS duplicate_ppc_extra_rows
  FROM (
    SELECT ppc_code_norm, count(*) AS n
    FROM raw
    WHERE ppc_code_norm IS NOT NULL
      AND ppc_code_norm <> '0'
    GROUP BY ppc_code_norm
    HAVING count(*) > 1
  ) d
),
id_dups AS (
  SELECT
    count(*) AS duplicate_id_keys,
    COALESCE(sum(n - 1), 0) AS duplicate_id_extra_rows
  FROM (
    SELECT id_code_norm, count(*) AS n
    FROM raw
    WHERE id_code_norm IS NOT NULL
      AND id_code_norm <> '0'
    GROUP BY id_code_norm
    HAVING count(*) > 1
  ) d
),
numeric_profile AS (
  SELECT 'pop_2020' AS column_name, pop_2020 AS value FROM raw UNION ALL
  SELECT 'grwoth_rate', grwoth_rate FROM raw UNION ALL
  SELECT 'pop_2021', pop_2021 FROM raw UNION ALL
  SELECT 'pop_2022', pop_2022 FROM raw UNION ALL
  SELECT 'pop_2023', pop_2023 FROM raw UNION ALL
  SELECT 'pop_2024', pop_2024 FROM raw UNION ALL
  SELECT 'pop_2025', pop_2025 FROM raw UNION ALL
  SELECT 'pop_2026', pop_2026 FROM raw
),
numeric_stats AS (
  SELECT
    column_name,
    count(*) AS rows_seen,
    count(*) FILTER (WHERE NULLIF(trim(value), '') IS NULL) AS blank_rows,
    count(*) FILTER (
      WHERE NULLIF(trim(value), '') IS NOT NULL
        AND NOT (trim(value) ~ '^-?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$')
    ) AS nonnumeric_rows,
    count(*) FILTER (
      WHERE trim(value) ~ '^-?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$'
        AND trim(value)::numeric = 0
    ) AS zero_rows,
    count(*) FILTER (
      WHERE trim(value) ~ '^-?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$'
        AND trim(value)::numeric = -1
    ) AS negative_one_rows,
    min(trim(value)::numeric) FILTER (
      WHERE trim(value) ~ '^-?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$'
    ) AS min_numeric,
    max(trim(value)::numeric) FILTER (
      WHERE trim(value) ~ '^-?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$'
    ) AS max_numeric
  FROM numeric_profile
  GROUP BY column_name
),
hfs_ppc AS (
  SELECT DISTINCT NULLIF(trim(ppc_code::text), '') AS ppc_code_norm
  FROM dims.hfs_catchments
  WHERE NULLIF(trim(ppc_code::text), '') IS NOT NULL
),
villages_ppc AS (
  SELECT DISTINCT NULLIF(trim(location_ppc_code::text), '') AS ppc_code_norm
  FROM dims.m_villages_locations
  WHERE NULLIF(trim(location_ppc_code::text), '') IS NOT NULL
),
join_stats AS (
  SELECT
    count(*) FILTER (
      WHERE r.ppc_code_norm IS NOT NULL
        AND r.ppc_code_norm <> '0'
    ) AS rows_with_ppc_nonzero,
    count(*) FILTER (
      WHERE r.ppc_code_norm IS NOT NULL
        AND r.ppc_code_norm <> '0'
        AND h.ppc_code_norm IS NOT NULL
    ) AS rows_matching_hfs_catchments,
    count(*) FILTER (
      WHERE r.ppc_code_norm IS NOT NULL
        AND r.ppc_code_norm <> '0'
        AND v.ppc_code_norm IS NOT NULL
    ) AS rows_matching_m_villages_locations,
    count(DISTINCT r.ppc_code_norm) FILTER (
      WHERE r.ppc_code_norm IS NOT NULL
        AND r.ppc_code_norm <> '0'
        AND h.ppc_code_norm IS NOT NULL
    ) AS distinct_ppc_matching_hfs_catchments,
    count(DISTINCT r.ppc_code_norm) FILTER (
      WHERE r.ppc_code_norm IS NOT NULL
        AND r.ppc_code_norm <> '0'
        AND v.ppc_code_norm IS NOT NULL
    ) AS distinct_ppc_matching_m_villages_locations
  FROM raw r
  LEFT JOIN hfs_ppc h
    ON h.ppc_code_norm = r.ppc_code_norm
  LEFT JOIN villages_ppc v
    ON v.ppc_code_norm = r.ppc_code_norm
)
SELECT check_id, metric, actual, status, notes
FROM (
  SELECT
    'P01' AS check_id,
    'rows_loaded' AS metric,
    b.rows_loaded::text AS actual,
    CASE WHEN b.rows_loaded = 153725 THEN 'PASS' ELSE 'WARN' END AS status,
    'Expected data rows from local CSV scan: 153725' AS notes
  FROM base b
  UNION ALL
  SELECT 'P02', 'source_hash_count', b.source_hash_count::text,
    CASE WHEN b.source_hash_count = 1 THEN 'PASS' ELSE 'WARN' END,
    'Raw import should represent one source file hash'
  FROM base b
  UNION ALL
  SELECT 'P03', 'raw_row_id_range', b.min_raw_row_id::text || '..' || b.max_raw_row_id::text,
    CASE WHEN b.min_raw_row_id = 1 AND b.max_raw_row_id = b.rows_loaded THEN 'PASS' ELSE 'WARN' END,
    'Checks import sequence continuity'
  FROM base b
  UNION ALL
  SELECT 'K01', 'ppc_blank_rows', ks.ppc_blank_rows::text,
    CASE WHEN ks.ppc_blank_rows = 0 THEN 'PASS' ELSE 'WARN' END,
    'Rows with blank ppc_code cannot join to catchments'
  FROM key_stats ks
  UNION ALL
  SELECT 'K02', 'ppc_zero_rows', ks.ppc_zero_rows::text,
    CASE WHEN ks.ppc_zero_rows = 0 THEN 'PASS' ELSE 'WARN' END,
    'Rows with ppc_code=0 should be treated as invalid for joins'
  FROM key_stats ks
  UNION ALL
  SELECT 'K03', 'ppc_distinct_nonzero', ks.ppc_distinct_nonzero::text,
    'INFO',
    'Distinct nonzero ppc_code count'
  FROM key_stats ks
  UNION ALL
  SELECT 'K04', 'duplicate_ppc_keys', pd.duplicate_ppc_keys::text,
    CASE WHEN pd.duplicate_ppc_keys = 0 THEN 'PASS' ELSE 'INFO' END,
    'Duplicates may be valid sublocation rows; canonical aggregation must be explicit'
  FROM ppc_dups pd
  UNION ALL
  SELECT 'K05', 'duplicate_ppc_extra_rows', pd.duplicate_ppc_extra_rows::text,
    CASE WHEN pd.duplicate_ppc_extra_rows = 0 THEN 'PASS' ELSE 'INFO' END,
    'Extra rows beyond one row per ppc_code'
  FROM ppc_dups pd
  UNION ALL
  SELECT 'K06', 'id_blank_rows', ks.id_blank_rows::text,
    CASE WHEN ks.id_blank_rows = 0 THEN 'PASS' ELSE 'WARN' END,
    'Rows with blank id_code'
  FROM key_stats ks
  UNION ALL
  SELECT 'K07', 'id_zero_rows', ks.id_zero_rows::text,
    CASE WHEN ks.id_zero_rows = 0 THEN 'PASS' ELSE 'WARN' END,
    'Rows with id_code=0'
  FROM key_stats ks
  UNION ALL
  SELECT 'K08', 'duplicate_id_keys', idd.duplicate_id_keys::text,
    CASE WHEN idd.duplicate_id_keys = 0 THEN 'PASS' ELSE 'INFO' END,
    'Duplicate id_code count'
  FROM id_dups idd
  UNION ALL
  SELECT
    'N' || lpad(row_number() OVER (ORDER BY ns.column_name)::text, 2, '0'),
    ns.column_name || '_profile',
    jsonb_build_object(
      'blank_rows', ns.blank_rows,
      'nonnumeric_rows', ns.nonnumeric_rows,
      'zero_rows', ns.zero_rows,
      'negative_one_rows', ns.negative_one_rows,
      'min_numeric', ns.min_numeric,
      'max_numeric', ns.max_numeric
    )::text,
    CASE WHEN ns.nonnumeric_rows = 0 AND ns.blank_rows = 0 THEN 'PASS' ELSE 'WARN' END,
    'Numeric parse profile for raw source column'
  FROM numeric_stats ns
  UNION ALL
  SELECT 'J01', 'rows_with_ppc_nonzero', js.rows_with_ppc_nonzero::text,
    'INFO',
    'Rows eligible for ppc_code joins'
  FROM join_stats js
  UNION ALL
  SELECT 'J02', 'rows_matching_hfs_catchments', js.rows_matching_hfs_catchments::text,
    CASE WHEN js.rows_matching_hfs_catchments > 0 THEN 'INFO' ELSE 'WARN' END,
    'Raw rows whose nonzero ppc_code exists in dims.hfs_catchments'
  FROM join_stats js
  UNION ALL
  SELECT 'J03', 'rows_matching_m_villages_locations', js.rows_matching_m_villages_locations::text,
    CASE WHEN js.rows_matching_m_villages_locations > 0 THEN 'INFO' ELSE 'WARN' END,
    'Raw rows whose nonzero ppc_code exists in dims.m_villages_locations'
  FROM join_stats js
  UNION ALL
  SELECT 'J04', 'distinct_ppc_matching_hfs_catchments', js.distinct_ppc_matching_hfs_catchments::text,
    CASE WHEN js.distinct_ppc_matching_hfs_catchments > 0 THEN 'INFO' ELSE 'WARN' END,
    'Distinct nonzero ppc_code values matching dims.hfs_catchments'
  FROM join_stats js
  UNION ALL
  SELECT 'J05', 'distinct_ppc_matching_m_villages_locations', js.distinct_ppc_matching_m_villages_locations::text,
    CASE WHEN js.distinct_ppc_matching_m_villages_locations > 0 THEN 'INFO' ELSE 'WARN' END,
    'Distinct nonzero ppc_code values matching dims.m_villages_locations'
  FROM join_stats js
) checks
ORDER BY check_id;
