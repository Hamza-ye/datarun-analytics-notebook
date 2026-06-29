-- Build the regular supply assignment/org-unit roster.
--
-- This is a minimum support surface for the regular HF receipt and HF stocktake
-- lane. It intentionally does not model campaign, old, invoice, team-custody,
-- or temporary-store paths.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_regular_assignment_roster;

CREATE TABLE supply_work.supply_regular_assignment_roster AS
WITH regular_activity AS (
    SELECT
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code,
        a.name AS activity_name,
        COALESCE(a.disabled, false) AS activity_disabled,
        a.start_date AS activity_start_date,
        a.end_date AS activity_end_date
    FROM public.activity a
    WHERE a.uid IN (
        'OKP7MWeEEZe', -- malariaunits_hfs / regular HF receipt
        'c1bnCUk9Ywi'  -- hf_msr / regular HF stocktake
    )
),
assignment_rows AS (
    SELECT
        ra.activity_id,
        ra.activity_uid,
        ra.activity_code,
        ra.activity_name,
        CASE
            WHEN ra.activity_uid = 'OKP7MWeEEZe' THEN 'receipt'
            WHEN ra.activity_uid = 'c1bnCUk9Ywi' THEN 'stocktake'
        END AS regular_lane_type,
        ra.activity_disabled,
        ra.activity_start_date,
        ra.activity_end_date,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.code AS assignment_code,
        ass.name AS assignment_name,
        ass.path AS assignment_path,
        ass.forms AS assignment_forms,
        ass.level AS assignment_level,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.parent_id AS assignment_parent_id,
        ass.start_day AS assignment_start_day,
        ass.created_date AS assignment_created_date,
        ass.last_modified_date AS assignment_last_modified_date,
        t.id AS actor_team_id,
        t.uid AS actor_team_uid,
        t.code AS actor_team_code,
        t.name AS actor_team_name,
        COALESCE(t.disabled, false) AS actor_team_disabled,
        t.created_date AS actor_team_created_date,
        t.last_modified_date AS actor_team_last_modified_date,
        ou.id AS stock_org_unit_id,
        ou.uid AS stock_org_unit_uid,
        ou.code AS stock_org_unit_code,
        ou.name AS stock_org_unit_name,
        ou.level AS stock_org_unit_level,
        ou.path AS stock_org_unit_path,
        ou.parent_id AS stock_parent_org_unit_id,
        p1.uid AS stock_parent_org_unit_uid,
        p1.code AS stock_parent_org_unit_code,
        p1.name AS stock_parent_org_unit_name,
        p1.level AS stock_parent_org_unit_level,
        p2.uid AS stock_grandparent_org_unit_uid,
        p2.code AS stock_grandparent_org_unit_code,
        p2.name AS stock_grandparent_org_unit_name,
        p2.level AS stock_grandparent_org_unit_level,
        p3.uid AS stock_great_grandparent_org_unit_uid,
        p3.code AS stock_great_grandparent_org_unit_code,
        p3.name AS stock_great_grandparent_org_unit_name,
        p3.level AS stock_great_grandparent_org_unit_level,
        p4.uid AS stock_root_org_unit_uid,
        p4.code AS stock_root_org_unit_code,
        p4.name AS stock_root_org_unit_name,
        p4.level AS stock_root_org_unit_level
    FROM regular_activity ra
    JOIN public.assignment ass
        ON ass.activity_id = ra.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    LEFT JOIN public.org_unit p3
        ON p3.id = p2.parent_id
    LEFT JOIN public.org_unit p4
        ON p4.id = p3.parent_id
),
with_rollups AS (
    SELECT
        ar.*,
        CASE
            WHEN ar.stock_org_unit_level = 3 THEN ar.stock_org_unit_uid
            WHEN ar.stock_parent_org_unit_level = 3 THEN ar.stock_parent_org_unit_uid
            WHEN ar.stock_grandparent_org_unit_level = 3 THEN ar.stock_grandparent_org_unit_uid
            WHEN ar.stock_great_grandparent_org_unit_level = 3 THEN ar.stock_great_grandparent_org_unit_uid
            WHEN ar.stock_root_org_unit_level = 3 THEN ar.stock_root_org_unit_uid
        END AS district_org_unit_uid,
        CASE
            WHEN ar.stock_org_unit_level = 3 THEN ar.stock_org_unit_code
            WHEN ar.stock_parent_org_unit_level = 3 THEN ar.stock_parent_org_unit_code
            WHEN ar.stock_grandparent_org_unit_level = 3 THEN ar.stock_grandparent_org_unit_code
            WHEN ar.stock_great_grandparent_org_unit_level = 3 THEN ar.stock_great_grandparent_org_unit_code
            WHEN ar.stock_root_org_unit_level = 3 THEN ar.stock_root_org_unit_code
        END AS district_org_unit_code,
        CASE
            WHEN ar.stock_org_unit_level = 3 THEN ar.stock_org_unit_name
            WHEN ar.stock_parent_org_unit_level = 3 THEN ar.stock_parent_org_unit_name
            WHEN ar.stock_grandparent_org_unit_level = 3 THEN ar.stock_grandparent_org_unit_name
            WHEN ar.stock_great_grandparent_org_unit_level = 3 THEN ar.stock_great_grandparent_org_unit_name
            WHEN ar.stock_root_org_unit_level = 3 THEN ar.stock_root_org_unit_name
        END AS district_org_unit_name,
        CASE
            WHEN ar.stock_org_unit_level = 2 THEN ar.stock_org_unit_uid
            WHEN ar.stock_parent_org_unit_level = 2 THEN ar.stock_parent_org_unit_uid
            WHEN ar.stock_grandparent_org_unit_level = 2 THEN ar.stock_grandparent_org_unit_uid
            WHEN ar.stock_great_grandparent_org_unit_level = 2 THEN ar.stock_great_grandparent_org_unit_uid
            WHEN ar.stock_root_org_unit_level = 2 THEN ar.stock_root_org_unit_uid
        END AS governorate_org_unit_uid,
        CASE
            WHEN ar.stock_org_unit_level = 2 THEN ar.stock_org_unit_code
            WHEN ar.stock_parent_org_unit_level = 2 THEN ar.stock_parent_org_unit_code
            WHEN ar.stock_grandparent_org_unit_level = 2 THEN ar.stock_grandparent_org_unit_code
            WHEN ar.stock_great_grandparent_org_unit_level = 2 THEN ar.stock_great_grandparent_org_unit_code
            WHEN ar.stock_root_org_unit_level = 2 THEN ar.stock_root_org_unit_code
        END AS governorate_org_unit_code,
        CASE
            WHEN ar.stock_org_unit_level = 2 THEN ar.stock_org_unit_name
            WHEN ar.stock_parent_org_unit_level = 2 THEN ar.stock_parent_org_unit_name
            WHEN ar.stock_grandparent_org_unit_level = 2 THEN ar.stock_grandparent_org_unit_name
            WHEN ar.stock_great_grandparent_org_unit_level = 2 THEN ar.stock_great_grandparent_org_unit_name
            WHEN ar.stock_root_org_unit_level = 2 THEN ar.stock_root_org_unit_name
        END AS governorate_org_unit_name
    FROM assignment_rows ar
)
SELECT
    activity_id,
    activity_uid,
    activity_code,
    activity_name,
    regular_lane_type,
    activity_disabled,
    activity_start_date,
    activity_end_date,
    activity_uid || ':' || assignment_uid AS assignment_scope_key,
    assignment_id,
    assignment_uid,
    assignment_code,
    assignment_name,
    assignment_path,
    assignment_forms,
    assignment_level,
    assignment_status,
    assignment_deleted,
    assignment_deleted_at,
    assignment_parent_id,
    assignment_start_day,
    assignment_created_date,
    assignment_last_modified_date,
    actor_team_id,
    actor_team_uid,
    actor_team_code,
    actor_team_name,
    actor_team_disabled,
    actor_team_created_date,
    actor_team_last_modified_date,
    stock_org_unit_id,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    stock_org_unit_level,
    stock_org_unit_path,
    stock_parent_org_unit_id,
    stock_parent_org_unit_uid,
    stock_parent_org_unit_code,
    stock_parent_org_unit_name,
    stock_parent_org_unit_level,
    stock_grandparent_org_unit_uid,
    stock_grandparent_org_unit_code,
    stock_grandparent_org_unit_name,
    stock_grandparent_org_unit_level,
    stock_great_grandparent_org_unit_uid,
    stock_great_grandparent_org_unit_code,
    stock_great_grandparent_org_unit_name,
    stock_great_grandparent_org_unit_level,
    stock_root_org_unit_uid,
    stock_root_org_unit_code,
    stock_root_org_unit_name,
    stock_root_org_unit_level,
    district_org_unit_uid,
    district_org_unit_code,
    district_org_unit_name,
    governorate_org_unit_uid,
    governorate_org_unit_code,
    governorate_org_unit_name,
    NOT assignment_deleted AS assignment_active_flag,
    stock_org_unit_uid IS NULL AS stock_org_unit_missing_flag,
    stock_org_unit_level IS NULL AS stock_org_unit_level_missing_flag,
    district_org_unit_uid IS NULL AS district_missing_flag,
    governorate_org_unit_uid IS NULL AS governorate_missing_flag,
    actor_team_uid IS NULL AS actor_team_missing_flag,
    actor_team_disabled AS actor_team_disabled_flag
FROM with_rollups;

CREATE UNIQUE INDEX supply_regular_assignment_roster_scope_idx
    ON supply_work.supply_regular_assignment_roster (assignment_scope_key);

CREATE INDEX supply_regular_assignment_roster_activity_idx
    ON supply_work.supply_regular_assignment_roster (activity_uid, assignment_uid);

CREATE INDEX supply_regular_assignment_roster_org_idx
    ON supply_work.supply_regular_assignment_roster (stock_org_unit_uid);

COMMENT ON TABLE supply_work.supply_regular_assignment_roster IS
    'Regular supply lane assignment/org-unit roster for HF receipt and HF stocktake. One row per regular-lane assignment.';
