-- Rehearsal source schema (roadmap A5): the real ITNS2026 configuration plus synthetic observations, so the same
-- build SQL can be tested end to end before real submissions arrive. Never written to public.
-- Run by `itn.py rehearsal` with src=public and tgt=itn_rehearsal_src. Recreated from scratch on every run.
--
-- Configuration tables are views over public. assignment and reference_entry also union an *_extra table, where the
-- rehearsal adds helper assignments (no plan values) and entries created during the campaign. The observation tables
-- (data_submission, events, tall_canonical, held_submission) and go_live_rule are empty copies of public's columns,
-- so each rehearsal sets its own go-live rules.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

DROP SCHEMA IF EXISTS :"tgt" CASCADE;
CREATE SCHEMA :"tgt";
COMMENT ON SCHEMA :"tgt" IS
  'ITN rehearsal source: the real ITNS2026 configuration (views over public) with synthetic observations. '
  'Rebuilt by itn.py rehearsal; read only by the itn_rehearsal build.';

CREATE VIEW :"tgt".activity AS SELECT * FROM :"src".activity;
CREATE VIEW :"tgt".team AS SELECT * FROM :"src".team;
CREATE VIEW :"tgt".team_managed_teams AS SELECT * FROM :"src".team_managed_teams;
CREATE VIEW :"tgt".team_user AS SELECT team_id, user_id FROM :"src".team_user;
CREATE VIEW :"tgt".app_user AS SELECT id, uid, first_name, activated FROM :"src".app_user;
CREATE VIEW :"tgt".org_unit AS SELECT * FROM :"src".org_unit;
CREATE VIEW :"tgt".canonical_element AS SELECT * FROM :"src".canonical_element;
CREATE VIEW :"tgt".data_template_version AS SELECT * FROM :"src".data_template_version;

CREATE TABLE :"tgt".assignment_extra AS SELECT * FROM :"src".assignment WITH NO DATA;
CREATE VIEW :"tgt".assignment AS
    SELECT * FROM :"src".assignment UNION ALL SELECT * FROM :"tgt".assignment_extra;

CREATE TABLE :"tgt".reference_entry_extra AS SELECT * FROM :"src".reference_entry WITH NO DATA;
CREATE VIEW :"tgt".reference_entry AS
    SELECT * FROM :"src".reference_entry UNION ALL SELECT * FROM :"tgt".reference_entry_extra;

CREATE TABLE :"tgt".data_submission AS SELECT * FROM :"src".data_submission WITH NO DATA;
CREATE TABLE :"tgt".events AS SELECT * FROM :"src".events WITH NO DATA;
CREATE TABLE :"tgt".tall_canonical AS SELECT * FROM :"src".tall_canonical WITH NO DATA;
CREATE TABLE :"tgt".held_submission AS SELECT * FROM :"src".held_submission WITH NO DATA;
CREATE TABLE :"tgt".go_live_rule AS SELECT * FROM :"src".go_live_rule WITH NO DATA;

COMMIT;
