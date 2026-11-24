-- Indexes and planner statistics for the rehearsal source tables (roadmap A5). They mirror the indexes public has on
-- its projections, so rehearsal timings reflect the live build. Run by `itn.py rehearsal` after loading, with
-- tgt=itn_rehearsal_src.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '30min';

CREATE INDEX IF NOT EXISTS tall_canonical_submission_uid_idx ON :"tgt".tall_canonical (submission_uid);
CREATE INDEX IF NOT EXISTS tall_canonical_instance_key_idx ON :"tgt".tall_canonical (instance_key);
CREATE INDEX IF NOT EXISTS tall_canonical_canonical_element_id_idx ON :"tgt".tall_canonical (canonical_element_id);
CREATE INDEX IF NOT EXISTS tall_canonical_template_uid_idx ON :"tgt".tall_canonical (template_uid);
CREATE INDEX IF NOT EXISTS events_event_id_idx ON :"tgt".events (event_id);
CREATE INDEX IF NOT EXISTS events_submission_uid_idx ON :"tgt".events (submission_uid);
CREATE INDEX IF NOT EXISTS events_parent_event_id_idx ON :"tgt".events (parent_event_id);

ANALYZE :"tgt".data_submission, :"tgt".events, :"tgt".tall_canonical, :"tgt".held_submission,
        :"tgt".assignment_extra, :"tgt".reference_entry_extra;

COMMIT;
