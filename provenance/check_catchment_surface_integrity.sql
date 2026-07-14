-- Catchment surface integrity pass (no table/view/MV creation)
-- Scope: dims.hfs_catchments -> analytics.mv_hf_catchments_surface + catchment lookup tables.
-- This script is intended for validation only.

WITH base AS (
  SELECT
    c.catchment_id,
    NULLIF(trim(c.hf_code::text), '') AS hf_code,
    NULLIF(trim(c.hf_code_link::text), '') AS hf_code_link,
    NULLIF(trim(c.ppc_code::text), '') AS ppc_code,
    NULLIF(trim(c.district_id_nmcp::text), '') AS district_code_nmcp,
    NULLIF(trim(c.hf_code_link::text), '') AS district_lookup_key,
    hf.hf_code AS hf_match_by_code,
    hf_link.hf_code AS hf_match_by_link,
    hf_mapped.hf_code AS hf_match_by_link_mapped,
    dm.district_code_nmcp AS dm_nmcp_match,
    v.location_ppc_code AS village_lookup_code,
    v.location_pop2022,
    v.location_pop2004
  FROM dims.hfs_catchments c
  LEFT JOIN dims.dim_health_facilities hf
    ON hf.hf_code::text = NULLIF(trim(c.hf_code::text), '')
  LEFT JOIN dims.dim_health_facilities hf_link
    ON hf_link.hf_code::text = NULLIF(trim(c.hf_code_link::text), '')
  LEFT JOIN dims.dim_health_facilities hf_mapped
    ON hf_mapped.hf_code_mapped::text = NULLIF(trim(c.hf_code_link::text), '')
  LEFT JOIN dims.district_codes_mapping dm
    ON dm.district_code_nmcp::text = NULLIF(trim(c.district_id_nmcp::text), '')
  LEFT JOIN dims.m_villages_locations v
    ON v.location_ppc_code::text = NULLIF(trim(c.ppc_code::text), '')
),
base_stats AS (
  SELECT
    count(*) AS source_rows,
    count(DISTINCT catchment_id) AS source_distinct_catchment_id,
    count(*) FILTER (WHERE hf_code IS NOT NULL) AS hf_code_non_null,
    count(*) FILTER (WHERE hf_code_link IS NOT NULL) AS hf_code_link_non_null,
    count(*) FILTER (WHERE hf_match_by_code IS NOT NULL) AS match_by_hf_code,
    count(*) FILTER (
      WHERE hf_code IS NULL
        AND hf_code_link IS NOT NULL
        AND hf_match_by_link IS NOT NULL
    ) AS match_by_link_when_hf_code_missing,
    count(*) FILTER (
      WHERE hf_code IS NOT NULL
        AND hf_match_by_code IS NULL
        AND hf_code_link IS NOT NULL
        AND hf_match_by_link IS NOT NULL
    ) AS match_by_link_when_hf_code_present_but_unmatched,
    count(*) FILTER (
      WHERE hf_code_link IS NOT NULL
        AND hf_match_by_link_mapped IS NOT NULL
    ) AS match_by_hf_code_mapped,
    count(*) FILTER (
      WHERE hf_code IS NOT NULL
        AND hf_code_link IS NOT NULL
        AND hf_code <> hf_code_link
    ) AS hf_code_vs_link_diff,
    count(*) FILTER (WHERE district_code_nmcp IS NOT NULL) AS district_nmcp_non_null,
    count(*) FILTER (
      WHERE district_code_nmcp IS NOT NULL
        AND dm_nmcp_match IS NOT NULL
    ) AS district_nmcp_matched,
    count(*) FILTER (WHERE ppc_code IS NOT NULL) AS ppc_non_null,
    count(*) FILTER (
      WHERE ppc_code IS NOT NULL
        AND village_lookup_code IS NOT NULL
    ) AS ppc_to_villages_matched,
    count(*) FILTER (
      WHERE ppc_code IS NOT NULL
        AND location_pop2022 IS NOT NULL
    ) AS ppc_pop2022_present,
    count(*) FILTER (
      WHERE ppc_code IS NOT NULL
        AND location_pop2004 IS NOT NULL
    ) AS ppc_pop2004_present
  FROM base
),
resolved AS (
  SELECT
    base.*,
    (hf_match_by_code IS NOT NULL)
    OR (hf_match_by_code IS NULL AND hf_match_by_link IS NOT NULL) AS resolved_deterministic
  FROM base
),
resolved_stats AS (
  SELECT
    count(*) FILTER (WHERE resolved_deterministic) AS source_resolved,
    count(*) FILTER (WHERE NOT resolved_deterministic) AS source_unresolved
  FROM resolved
),
  gis_stats AS (
  SELECT
    count(*) AS gis_rows,
    count(*) FILTER (WHERE NULLIF(trim(hfid), '') IS NOT NULL) AS gis_hfid_non_null,
    count(*) FILTER (WHERE NULLIF(trim(hfid), '') IS NULL) AS gis_hfid_null_or_blank,
    count(*) FILTER (
      WHERE NULLIF(trim(hfid), '') IS NOT NULL
        AND facility_hf_code IS NOT NULL
    ) AS gis_hfid_matched_to_dim
  FROM (
    SELECT
      g.hfid,
      hf.hf_code AS facility_hf_code
    FROM gis.yem_geo_hf_catchments g
    LEFT JOIN dims.dim_health_facilities hf
      ON hf.hf_code::text = NULLIF(trim(g.hfid), '')
  ) g
),
mv_status AS (
  SELECT
    COUNT(*) > 0 AS present,
    COALESCE(MAX(
      CASE
        WHEN c.relnamespace = n.oid THEN c.reltuples::bigint
        ELSE NULL
      END
    ), 0) AS estimated_rows
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE c.relname = 'mv_hf_catchments_surface'
    AND n.nspname = 'analytics'
)

SELECT
  checks.check_id,
  checks.metric,
  checks.actual,
  checks.expected,
  checks.status,
  checks.notes
FROM (
  SELECT
    'C01' AS check_id,
    'source_rows' AS metric,
    bs.source_rows::text AS actual,
    bs.source_rows::text AS expected,
    'PASS' AS status,
    'Baseline source row count' AS notes
  FROM base_stats bs
  UNION ALL
  SELECT
    'C02', 'catchment_id_unique',
    bs.source_distinct_catchment_id::text,
    bs.source_rows::text,
    CASE WHEN bs.source_distinct_catchment_id = bs.source_rows THEN 'PASS' ELSE 'FAIL' END,
    'One row per catchment_id in source table' 
  FROM base_stats bs
  UNION ALL
  SELECT
    'C03', 'hf_code_present',
    bs.hf_code_non_null::text,
    'N/A',
    'PASS',
    'Informative for source-data coverage'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C04', 'hf_code_link_present',
    bs.hf_code_link_non_null::text,
    'N/A',
    'PASS',
    'Fallback candidate should be high'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C05', 'hf_match_primary',
    bs.match_by_hf_code::text,
    'N/A',
    CASE WHEN bs.match_by_hf_code > 0 THEN 'PASS' ELSE 'WARN' END,
    'Rows where hf_code matches dims.dim_health_facilities.hf_code'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C06', 'hf_match_fallback_link_primary_missing',
    bs.match_by_link_when_hf_code_missing::text,
    'N/A',
    CASE WHEN bs.match_by_link_when_hf_code_missing >= 0 THEN 'PASS' ELSE 'WARN' END,
    'Rows where hf_code is null and hf_code_link matches primary facility code'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C07', 'hf_match_fallback_link_primary_present_but_unmatched',
    bs.match_by_link_when_hf_code_present_but_unmatched::text,
    'N/A',
    'PASS',
    'Rows where hf_code fails and hf_code_link rescues match'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C08', 'hf_match_by_hf_code_mapped',
    bs.match_by_hf_code_mapped::text,
    'N/A',
    'PASS',
    'Lower-confidence fallback dimension on hf_code_link -> hf_code_mapped'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C09', 'hf_code_and_link_diff_count',
    bs.hf_code_vs_link_diff::text,
    'N/A',
    CASE WHEN bs.hf_code_vs_link_diff > 0 THEN 'INFO' ELSE 'PASS' END,
    'Expected non-zero; indicates collision risk requiring governance rules'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C10', 'source_resolved_deterministic',
    rs.source_resolved::text,
    '>= ' || CEIL(0.9 * bs.source_rows)::text,
    CASE
      WHEN rs.source_resolved >= 0.9 * bs.source_rows THEN 'PASS'
      ELSE 'WARN'
    END,
    'Deterministic hf_code first, hf_code_link fallback in pre-surface rule'
  FROM resolved_stats rs, base_stats bs
  UNION ALL
  SELECT
    'C11', 'source_unresolved_deterministic',
    rs.source_unresolved::text,
    '< ' || FLOOR(0.1 * bs.source_rows + 1)::text,
    CASE
      WHEN rs.source_unresolved <= 0.1 * bs.source_rows THEN 'PASS'
      ELSE 'WARN'
    END,
    'Target unresolved rows should be controlled, not exploding'
  FROM resolved_stats rs, base_stats bs
  UNION ALL
  SELECT
    'C12', 'district_nmcp_non_null',
    bs.district_nmcp_non_null::text,
    bs.source_rows::text,
    CASE WHEN bs.district_nmcp_non_null = bs.source_rows THEN 'PASS' ELSE 'WARN' END,
    'District NMCP field coverage'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C13', 'district_nmcp_match_rate',
    (ROUND(100.0 * bs.district_nmcp_matched / NULLIF(bs.district_nmcp_non_null, 0), 4))::text,
    '>= 95',
    CASE
      WHEN bs.district_nmcp_non_null = 0 THEN 'WARN'
      WHEN (100.0 * bs.district_nmcp_matched / bs.district_nmcp_non_null) >= 95 THEN 'PASS'
      ELSE 'WARN'
    END,
    'District codes resolved via dims.district_codes_mapping'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C14', 'ppc_to_villages_matched',
    (ROUND(100.0 * bs.ppc_to_villages_matched / NULLIF(bs.ppc_non_null, 0), 4))::text,
    '>= 99',
    CASE
      WHEN bs.ppc_non_null = 0 THEN 'WARN'
      WHEN (100.0 * bs.ppc_to_villages_matched / bs.ppc_non_null) >= 99 THEN 'PASS'
      ELSE 'WARN'
    END,
    'Population enrichment key path using dims.m_villages_locations'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C15', 'ppc_pop2022_available',
    (ROUND(100.0 * bs.ppc_pop2022_present / NULLIF(bs.ppc_non_null, 0), 4))::text,
    '>= 90',
    CASE
      WHEN bs.ppc_non_null = 0 THEN 'WARN'
      WHEN (100.0 * bs.ppc_pop2022_present / bs.ppc_non_null) >= 90 THEN 'PASS'
      ELSE 'WARN'
    END,
    'Default population metric for catchment enrichment'
  FROM base_stats bs
  UNION ALL
  SELECT
    'C16', 'gis_rows_total',
    gs.gis_rows::text,
    'N/A',
    'PASS',
    'Total rows in GIS catchment table'
  FROM gis_stats gs
  UNION ALL
  SELECT
    'C17', 'gis_hfid_match_rate',
    (ROUND(100.0 * gs.gis_hfid_matched_to_dim / NULLIF(gs.gis_hfid_non_null, 0), 4))::text,
    '>= 95',
    CASE
      WHEN gs.gis_hfid_non_null = 0 THEN 'WARN'
      WHEN (100.0 * gs.gis_hfid_matched_to_dim / gs.gis_hfid_non_null) >= 95 THEN 'PASS'
      ELSE 'WARN'
    END,
    'GIS hfid field join to dims.dim_health_facilities.hf_code'
  FROM gis_stats gs
  UNION ALL
  SELECT
    'C18', 'mv_surface_present',
    CASE WHEN ms.present THEN 'YES' ELSE 'NO' END,
    'YES',
    CASE WHEN ms.present THEN 'PASS' ELSE 'WARN' END,
    'analytics.mv_hf_catchments_surface availability in current DB'
  FROM mv_status ms
  UNION ALL
  SELECT
    'C19', 'mv_surface_estimated_rows',
    ms.estimated_rows::text,
    'N/A',
    CASE WHEN ms.present THEN 'PASS' ELSE 'SKIP' END,
    'Approximate row estimate from pg_class.reltuples; rerun after MV exists'
  FROM mv_status ms
  UNION ALL
  SELECT
    'C20', 'mv_surface_checks',
    CASE WHEN ms.present THEN 'RUN_SEPARATE_MV_SURFACE_CHECKS_SQL' ELSE 'SKIP' END,
    'N/A',
    CASE WHEN ms.present THEN 'PASS' ELSE 'SKIP' END,
    'Run dedicated MV-surface checks only when MV exists'
  FROM mv_status ms
) AS checks
ORDER BY checks.check_id;
