-- Validate surveillance_audit.hf_catchment_bridge against the historical analytics
-- catchment MV before and after repointing downstream refresh logic.

WITH old_surface AS (
  SELECT
    catchment_id,
    facility_code_resolved,
    facility_code_source,
    facility_match_ok,
    facility_name,
    facility_type,
    facility_owner,
    district_code_nmcp,
    district_name,
    gov_name,
    ppc_code,
    location_pop2004,
    location_pop2022,
    urban_rural_id,
    urban_rural_name,
    source_hf_code,
    source_hf_code_link
  FROM analytics.mv_hf_catchments_surface
),
new_bridge AS (
  SELECT
    catchment_id,
    facility_code_resolved,
    facility_code_source,
    facility_match_ok,
    facility_name,
    facility_type,
    facility_owner,
    district_code_nmcp,
    district_name,
    gov_name,
    ppc_code,
    location_pop2004,
    location_pop2022,
    urban_rural_id,
    urban_rural_name,
    source_hf_code,
    source_hf_code_link
  FROM surveillance_audit.hf_catchment_bridge
),
old_minus_new AS (
  SELECT * FROM old_surface
  EXCEPT
  SELECT * FROM new_bridge
),
new_minus_old AS (
  SELECT * FROM new_bridge
  EXCEPT
  SELECT * FROM old_surface
),
cardinality AS (
  SELECT
    'old_shared_ppc_count' AS metric,
    count(*)::text AS actual
  FROM (
    SELECT ppc_code
    FROM old_surface
    WHERE ppc_code IS NOT NULL
    GROUP BY ppc_code
    HAVING count(DISTINCT facility_code_resolved) > 1
  ) d
  UNION ALL
  SELECT
    'new_shared_ppc_count',
    count(*)::text
  FROM (
    SELECT ppc_code
    FROM new_bridge
    WHERE ppc_code IS NOT NULL
    GROUP BY ppc_code
    HAVING count(DISTINCT facility_code_resolved) > 1
  ) d
),
unresolved_fallback_profile AS (
  SELECT
    count(*) FILTER (
      WHERE hf_code.hf_code IS NOT NULL
        OR hf_mapped.hf_code IS NOT NULL
        OR hf_eidews.hf_code IS NOT NULL
    ) AS fallback_candidate_rows
  FROM new_bridge b
  LEFT JOIN dims.dim_health_facilities hf_code
    ON hf_code.hf_code::text = b.source_hf_code
  LEFT JOIN dims.dim_health_facilities hf_mapped
    ON hf_mapped.hf_code_mapped::text = b.source_hf_code
  LEFT JOIN dims.dim_health_facilities hf_eidews
    ON hf_eidews.hf_code_eidews::text = b.source_hf_code
  WHERE NOT b.facility_match_ok
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'row_count' AS metric,
    (SELECT count(*)::text FROM new_bridge) || ' / ' || (SELECT count(*)::text FROM old_surface) AS actual,
    CASE WHEN (SELECT count(*) FROM new_bridge) = (SELECT count(*) FROM old_surface) THEN 'PASS' ELSE 'FAIL' END AS status,
    'new bridge rows / old analytics MV rows' AS notes
  UNION ALL
  SELECT
    'base',
    'duplicate_catchment_id',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate catchment_id rows in new bridge'
  FROM (
    SELECT catchment_id
    FROM new_bridge
    GROUP BY catchment_id
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'parity',
    'old_minus_new',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Rows in old analytics MV that are absent or different in surveillance bridge'
  FROM old_minus_new
  UNION ALL
  SELECT
    'parity',
    'new_minus_old',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Rows in surveillance bridge that are absent or different in old analytics MV'
  FROM new_minus_old
  UNION ALL
  SELECT
    'coverage',
    'facility_match_ok_rows',
    count(*) FILTER (WHERE facility_match_ok)::text,
    'INFO',
    'Resolved facility rows'
  FROM new_bridge
  UNION ALL
  SELECT
    'coverage',
    'unresolved_facility_rows',
    count(*) FILTER (WHERE NOT facility_match_ok)::text,
    'INFO',
    'Synthetic unresolved facility rows retained'
  FROM new_bridge
  UNION ALL
  SELECT
    'coverage',
    'ppc_non_null_rows',
    count(*) FILTER (WHERE ppc_code IS NOT NULL)::text,
    'INFO',
    'Rows with PPC code'
  FROM new_bridge
  UNION ALL
  SELECT
    'coverage',
    'ppc_zero_rows',
    count(*) FILTER (WHERE ppc_code = '0')::text,
    'INFO',
    'Rows with PPC code 0 retained in bridge but excluded from denominator construction'
  FROM new_bridge
  UNION ALL
  SELECT
    'coverage',
    'unresolved_source_hf_code_fallback_candidates',
    fallback_candidate_rows::text,
    CASE WHEN fallback_candidate_rows = 0 THEN 'PASS' ELSE 'WARN' END,
    'Unresolved rows where source_hf_code matches a known HF code, mapped code, or EIDEWS code'
  FROM unresolved_fallback_profile
  UNION ALL
  SELECT
    'cardinality',
    metric,
    actual,
    'INFO',
    'Shared PPC count by bridge'
  FROM cardinality
) checks
ORDER BY section, metric;
