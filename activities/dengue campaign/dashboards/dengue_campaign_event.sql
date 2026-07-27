WITH team_identity AS (
    SELECT
        occupancy.team_uid,
        string_agg(
            NULLIF(btrim(occupancy.app_user_first_name), ''),
            ' / '
            ORDER BY occupancy.app_user_uid
        ) FILTER (
            WHERE NULLIF(
                btrim(occupancy.app_user_first_name),
                ''
            ) IS NOT NULL
        ) AS team_user_first_names
    FROM ref_core.team_user_occupancy occupancy
    WHERE occupancy.activity_uid = 'VtTAdEjwDOb'
    GROUP BY occupancy.team_uid
)
SELECT
    fact.*,
    identity.team_user_first_names
FROM dengue_work.dengue_event_fact fact
LEFT JOIN team_identity identity
    ON identity.team_uid = fact.team_uid
