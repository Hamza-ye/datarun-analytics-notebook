-- One row per team with its users' names and logins, from ref_core.team_user_occupancy.
--
-- The active LSM facts (22, 24, 33) read it, so it has its own build file: a source sync can drop it with the team
-- tables, and the repair rebuilds it alone (upstream/operations/repair_surfaces.sh). An existing rollup is kept; to
-- change its definition, drop it with the relations built on it and run the repair.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE SCHEMA IF NOT EXISTS lsm_work;

CREATE MATERIALIZED VIEW IF NOT EXISTS lsm_work.lsm_team_identity_rollup AS
WITH occupant AS (
    SELECT
        occupancy.team_uid,
        min(occupancy.team_code) AS team_code,
        min(occupancy.team_name) AS team_name,
        count(*) AS occupant_count,
        string_agg(
            occupancy.app_user_first_name,
            ' / '
            ORDER BY occupancy.app_user_uid
        ) AS occupant_first_names,
        string_agg(
            occupancy.app_user_login,
            ' / '
            ORDER BY occupancy.app_user_uid
        ) AS occupant_logins,
        string_agg(
            occupancy.app_user_uid,
            ' / '
            ORDER BY occupancy.app_user_uid
        ) AS occupant_user_uids
    FROM ref_core.team_user_occupancy occupancy
    GROUP BY occupancy.team_uid
)
SELECT
    occupant.team_uid,
    occupant.team_code,
    occupant.team_name,
    occupant.occupant_count,
    occupant.occupant_first_names,
    occupant.occupant_logins,
    occupant.occupant_user_uids,
    COALESCE(
        occupant.occupant_first_names || ' · ' || occupant.team_code,
        occupant.occupant_first_names,
        occupant.team_name,
        occupant.team_code,
        occupant.team_uid
    ) AS person_filter_label
FROM occupant;

CREATE UNIQUE INDEX IF NOT EXISTS lsm_team_identity_rollup_team_uid_uidx
    ON lsm_work.lsm_team_identity_rollup (team_uid);
ANALYZE lsm_work.lsm_team_identity_rollup;

COMMIT;
