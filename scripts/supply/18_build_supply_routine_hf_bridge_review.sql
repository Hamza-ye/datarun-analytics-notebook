-- Build the MVP review list for routine target org units that are not present
-- in dims.dim_health_facilities and are temporarily bridged by platform
-- org_unit.code.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_hf_bridge_review;

CREATE TABLE supply_work.supply_routine_hf_bridge_review AS
SELECT
    md5('routine_hf_bridge:' || target_org_unit_uid) AS bridge_review_key,
    target_org_unit_uid,
    target_org_unit_code,
    min(target_org_unit_name) AS target_org_unit_name,
    target_org_unit_code AS proposed_hf_code,
    min(target_org_unit_name) AS proposed_hf_name,
    string_agg(
        DISTINCT target_mu_org_unit_group_code,
        ', ' ORDER BY target_mu_org_unit_group_code
    ) AS target_mu_group_codes,
    count(*) AS assignment_rows,
    count(DISTINCT team_uid) AS teams,
    count(*) FILTER (WHERE authority_status = 'unresolved') AS unresolved_rows,
    'needs_dim_hf_patch_or_bridge_review'::text AS review_status
FROM supply_work.supply_routine_mu_authority_input
WHERE target_hf_match_method = 'platform_org_unit_code_mvp_bridge'
GROUP BY
    target_org_unit_uid,
    target_org_unit_code;

CREATE UNIQUE INDEX supply_routine_hf_bridge_review_key_idx
    ON supply_work.supply_routine_hf_bridge_review (bridge_review_key);

COMMENT ON TABLE supply_work.supply_routine_hf_bridge_review IS
    'Generated MVP review list for routine target org units missing from dims.dim_health_facilities.';
