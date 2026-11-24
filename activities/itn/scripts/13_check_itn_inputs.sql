-- Checks of the ITN tracked inputs after `itn.py load-inputs` (roadmap A3, B6).
-- Integrity rows stop the build; quality rows are listed for follow-up. Read-only: the transaction is rolled back.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;

INSERT INTO itn_check
SELECT 'thresholds present', 'integrity', count(*), string_agg(e.name, ', ')
FROM (VALUES ('plan_ratio_low'), ('plan_ratio_high'), ('plan_ratio_wide_low'), ('plan_ratio_wide_high'),
             ('people_per_net_low'), ('people_per_net_high'), ('people_per_net_strong_low'),
             ('people_per_net_strong_high'), ('household_size_large'), ('under5_share_high'), ('pregnant_share_high'),
             ('female_check_min_people'), ('identical_min_people'), ('identical_group_min'),
             ('village_check_min_households'), ('name_reuse_min_rows')) AS e(name)
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_parameter p WHERE p.parameter = e.name);

INSERT INTO itn_check
SELECT 'past pace for every district with ITNS2026 villages', 'integrity', count(*), string_agg(d.code, ', ')
FROM (SELECT DISTINCT d.code
      FROM :"src".assignment s
      JOIN :"src".activity a ON a.id = s.activity_id
      JOIN :"src".org_unit l ON l.id = s.org_unit_id AND l.level = 5
      JOIN :"src".org_unit sd ON sd.id = l.parent_id
      JOIN :"src".org_unit d ON d.id = sd.parent_id
      WHERE a.uid = :'activity_uid' AND NOT coalesce(s.deleted, false) AND s.deleted_at IS NULL) d
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_parameter p WHERE p.parameter = 'past_pace_people' AND p.scope = d.code);

INSERT INTO itn_check
SELECT 'officer list: teams exist and are enabled', 'integrity', count(*), string_agg(o.source_code, ', ')
FROM :"tgt".itn_officer_team o
WHERE NOT EXISTS (SELECT 1 FROM :"src".team t JOIN :"src".activity a ON a.id = t.activity_id
                  WHERE t.uid = o.team_uid AND a.uid = :'activity_uid' AND NOT coalesce(t.disabled, false));

INSERT INTO itn_check
SELECT 'declared tests found among ITNS2026 submissions', 'quality', count(*), string_agg(p.scope, ', ')
FROM :"tgt".itn_parameter p
WHERE p.parameter = 'declared_test'
  AND NOT EXISTS (SELECT 1 FROM :"src".data_submission ds WHERE ds.uid = p.scope AND ds.activity_uid = :'activity_uid');

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Inputs loaded'
SELECT parameter, count(*) AS rows, min(value) AS min_value, max(value) AS max_value
FROM :"tgt".itn_parameter GROUP BY parameter
UNION ALL SELECT 'officer teams', count(*), min(officer_code), max(officer_code) FROM :"tgt".itn_officer_team
ORDER BY 1;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'ITN input checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
