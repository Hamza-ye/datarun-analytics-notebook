-- ITN analytics surface: schema, tracked input tables, refresh log and name normaliser (roadmap A3).
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (Inputs, As of, Physical surface).
-- Run through activities/itn/scripts/itn.py, which sets the psql variable tgt (itn_work, or itn_rehearsal).
-- Idempotent: creates what is missing and never drops data. Inputs are written only by `itn.py load-inputs`.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE SCHEMA IF NOT EXISTS :"tgt";
COMMENT ON SCHEMA :"tgt" IS
  'ITN mass-campaign analytics for ITNS2026, built from activities/itn/scripts (see the ITN analytics contract).';

-- One row per parameter value. 0 or '' in a key column means "every phase / every day / no scope".
CREATE TABLE IF NOT EXISTS :"tgt".itn_parameter (
    parameter text NOT NULL,
    phase smallint NOT NULL DEFAULT 0,
    day smallint NOT NULL DEFAULT 0,
    scope text NOT NULL DEFAULT '',
    value text NOT NULL,
    note text,
    loaded_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (parameter, phase, day, scope)
);
COMMENT ON TABLE :"tgt".itn_parameter IS
  'Tracked input: highlight thresholds, distribution-day dates, declared test submissions (scope = submission uid) '
  'and district past pace (scope = district code). Loaded only by itn.py load-inputs from activities/itn/inputs.';

-- One row per team; a supervisor or warehouse code in the input file is expanded to its teams by the loader.
CREATE TABLE IF NOT EXISTS :"tgt".itn_officer_team (
    team_uid text PRIMARY KEY,
    officer_code text NOT NULL,
    source_code text NOT NULL,
    loaded_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE :"tgt".itn_officer_team IS
  'Tracked input: the operation-room officer following each team. Loaded only by itn.py load-inputs from '
  'activities/itn/inputs/itn_officer_team.csv; source_code is the team, supervisor or warehouse code as written.';

-- One row per column name; a row with a relation overrides the row without one for that relation.
CREATE TABLE IF NOT EXISTS :"tgt".itn_column_description (
    column_name text NOT NULL,
    relation text NOT NULL DEFAULT '',
    label_en text NOT NULL,
    label_ar text NOT NULL,
    description_en text NOT NULL,
    description_ar text NOT NULL,
    loaded_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (column_name, relation)
);
COMMENT ON TABLE :"tgt".itn_column_description IS
  'Tracked input: the label and plain description of each output column, in English and Arabic. Loaded only by '
  'itn.py load-inputs from activities/itn/inputs/itn_column_descriptions.csv; published by '
  '44_build_itn_column_descriptions.sql as column comments and as itn_column_text for the dashboards and workbooks.';

CREATE TABLE IF NOT EXISTS :"tgt".itn_refresh_log (
    run_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    started_at timestamptz NOT NULL DEFAULT now(),
    finished_at timestamptz,
    outcome text NOT NULL,
    newest_source_at timestamp,
    source_synced_at timestamptz,
    check_results jsonb,
    candidate_counts jsonb,
    message text
);
COMMENT ON TABLE :"tgt".itn_refresh_log IS
  'One row per refresh run: its outcome, times and check results (column texts in itn_column_text). Read by every '
  'output for its "as of".';

-- Ported from the nname macro of scripts/legacy/validate_dec2024.py: drop diacritics and tatweel, unify alef forms,
-- alef maqsura to yaa and taa marbuta to haa, collapse spaces; empty becomes null.
-- Name normalisation for every ITN name comparison (contract, Household checks: names). In order: short vowels,
-- superscript alef, tatweel and invisible direction marks removed; alef forms, alef maqsura, taa marbuta, hamza seats
-- and the Persian-keyboard yeh and kaf unified; standalone hamza dropped; Arabic-Indic digits made Western;
-- punctuation made spaces; the particles bin, ibn and bint dropped; abd and abu joined to the next part; spaces
-- collapsed. What each step adds was measured on the reviewed past campaigns (itn014).
CREATE OR REPLACE FUNCTION :"tgt".itn_normalise_name(name text) RETURNS text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    RETURN nullif(btrim(regexp_replace(regexp_replace(regexp_replace(
        ' ' || regexp_replace(
            translate(regexp_replace(coalesce(name, ''),
                                     '[ً-ٰٟـ​-‏‪-‮⁦-⁩﻿]', '', 'g'),
                      'أإآٱىةؤئیک٠١٢٣٤٥٦٧٨٩ء', 'اااايهوييك0123456789'),
            '[[:punct:]،؛؟]', ' ', 'g') || ' ',
        ' (بن|ابن|بنت)(?= )', '', 'g'),
        ' (عبد|ابو) ', ' \1', 'g'),
        '\s+', ' ', 'g')), '');
COMMENT ON FUNCTION :"tgt".itn_normalise_name(text) IS
  'Arabic name normalisation for ITN household name comparisons within ITNS2026: vowels and marks removed, letter '
  'variants unified, particles dropped, compound names joined (contract, Household checks).';

COMMIT;
