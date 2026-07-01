-- Build the MVP review gate for routine target org units that were temporarily
-- bridged by platform org_unit.code instead of dims.dim_health_facilities.
--
-- This does not patch dims. It only routes each row to the next decision:
-- - if dims now contains the code, rebuild generated surfaces.
-- - if dims still misses the code, decide whether to patch dims or approve an
--   explicit target_hf_bridge exception.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_hf_bridge_review;

CREATE TABLE supply_work.supply_routine_hf_bridge_review AS
WITH hf_registry AS (
    SELECT
        hf_code::text AS hf_code,
        min(hf_name) AS hf_name
    FROM dims.dim_health_facilities
    GROUP BY hf_code::text
)
SELECT
    md5('routine_hf_bridge:' || ai.target_org_unit_uid) AS bridge_review_key,
    ai.target_org_unit_uid,
    ai.target_org_unit_code,
    min(ai.target_org_unit_name) AS target_org_unit_name,
    ai.target_org_unit_code AS proposed_hf_code,
    min(ai.target_org_unit_name) AS proposed_hf_name,
    hfr.hf_code AS current_dim_hf_code,
    hfr.hf_name AS current_dim_hf_name,
    CASE
        WHEN hfr.hf_code IS NOT NULL THEN 'present_in_dim_health_facilities'
        ELSE 'missing_from_dim_health_facilities'
    END AS dim_hf_current_status,
    string_agg(
        DISTINCT ai.target_mu_org_unit_group_code,
        ', ' ORDER BY ai.target_mu_org_unit_group_code
    ) AS target_mu_group_codes,
    count(*) AS assignment_rows,
    count(DISTINCT ai.team_uid) AS teams,
    count(*) FILTER (WHERE ai.authority_status = 'unresolved') AS unresolved_rows,
    CASE
        WHEN hfr.hf_code IS NOT NULL
            THEN 'rebuild_generated_surfaces'
        ELSE 'decide_dim_patch_or_target_hf_bridge'
    END AS decision_gate,
    CASE
        WHEN hfr.hf_code IS NOT NULL
            THEN 'dims_now_has_code_rebuild_authority_input'
        ELSE 'pending_dim_hf_patch_or_target_hf_bridge_decision'
    END AS review_status,
    CASE
        WHEN hfr.hf_code IS NOT NULL
            THEN 'Do not add a manual bridge; rebuild authority input and downstream generated surfaces.'
        ELSE 'Do not patch automatically; decide whether this belongs in dims.dim_health_facilities or a reviewed target_hf_bridge exception.'
    END AS next_decision_note
FROM supply_work.supply_routine_mu_authority_input ai
LEFT JOIN hf_registry hfr
    ON hfr.hf_code = ai.target_org_unit_code::text
WHERE ai.target_hf_match_method = 'platform_org_unit_code_mvp_bridge'
GROUP BY
    ai.target_org_unit_uid,
    ai.target_org_unit_code,
    hfr.hf_code,
    hfr.hf_name;

CREATE UNIQUE INDEX supply_routine_hf_bridge_review_key_idx
    ON supply_work.supply_routine_hf_bridge_review (bridge_review_key);

COMMENT ON TABLE supply_work.supply_routine_hf_bridge_review IS
    'Generated MVP decision gate for routine target org units using platform org-unit-code HF bridges; does not patch dims.';
