-- One refresh command for the ITN facts (roadmap A6): CALL itn_work.itn_refresh();
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (As of, Physical surface and refresh).
--
-- 1. Takes a non-blocking advisory lock keyed by the schema (live and rehearsal never block each other):
--    an overlapping run is logged as skipped and ends.
-- 2. Reads the newest ITNS2026 submission time and the newest source sync time; without force, a run that finds
--    neither newer than the last successful run is logged as no_change, and one whose newest sync is younger than
--    settle (default 10 minutes, so a sync never lands mid-refresh) is logged as settling; both end there.
-- 3. Refreshes the facts, the pairs, the stock relations and both progress views concurrently: readers
--    keep the previous data meanwhile. A no_change run still refreshes both progress views, whose date comparisons
--    move with the clock.
-- 4. Reads itn_fact_check. A failing integrity check rolls both refreshes back, so the previous data stays readable,
--    and the run is logged as failed. Quality checks are logged, never blocking.
-- 5. Writes the log row that every output reads for its "as of", with the candidate counts of a succeeded run:
--    counted household rows raising each flag, and the likely and possible duplicate pairs.
-- Psql variables: src, tgt. The procedure keeps the search path (tgt, then src) it was created with, because psql
-- variables cannot reach inside its body.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
SET LOCAL search_path TO :"tgt", :"src";

CREATE OR REPLACE PROCEDURE itn_refresh(force boolean DEFAULT false, settle interval DEFAULT interval '10 minutes')
LANGUAGE plpgsql
SET search_path FROM CURRENT
SET enable_nestloop = off  -- as in the fact builds: hash joins for the batch refresh
AS $$
DECLARE
    v_run bigint;
    v_source_at timestamp;
    v_synced_at timestamptz;
    v_last record;
    v_checks jsonb;
    v_failed boolean;
    v_counts jsonb;
BEGIN
    IF NOT pg_try_advisory_lock(hashtextextended(current_schema() || ':refresh', 0)) THEN
        INSERT INTO itn_refresh_log (outcome, finished_at, message)
        VALUES ('skipped', clock_timestamp(), 'another refresh is running');
        RETURN;
    END IF;

    SELECT max(created_date) INTO v_source_at
    FROM data_submission
    WHERE activity_uid = 'xuWrotiHywD' AND template_uid = 'Tcf3Ks9ZRpB';
    SELECT greatest((SELECT max(_airbyte_extracted_at) FROM data_submission),
                    (SELECT max(_airbyte_extracted_at) FROM events),
                    (SELECT max(_airbyte_extracted_at) FROM tall_canonical),
                    (SELECT max(_airbyte_extracted_at) FROM assignment),
                    (SELECT max(_airbyte_extracted_at) FROM reference_entry))
    INTO v_synced_at;

    SELECT newest_source_at, source_synced_at INTO v_last
    FROM itn_refresh_log WHERE outcome = 'succeeded' ORDER BY run_id DESC LIMIT 1;
    IF NOT force AND FOUND
       AND v_last.newest_source_at IS NOT DISTINCT FROM v_source_at
       AND v_last.source_synced_at IS NOT DISTINCT FROM v_synced_at THEN
        BEGIN  -- progress still refreshes, so its date comparisons move with the clock
            REFRESH MATERIALIZED VIEW CONCURRENTLY itn_locality_progress;
            REFRESH MATERIALIZED VIEW CONCURRENTLY itn_team_progress;
        EXCEPTION WHEN OTHERS THEN
            INSERT INTO itn_refresh_log (outcome, finished_at, newest_source_at, source_synced_at, message)
            VALUES ('failed', clock_timestamp(), v_source_at, v_synced_at, 'progress refresh: ' || SQLERRM);
            PERFORM pg_advisory_unlock(hashtextextended(current_schema() || ':refresh', 0));
            RETURN;
        END;
        INSERT INTO itn_refresh_log (outcome, finished_at, newest_source_at, source_synced_at, message)
        VALUES ('no_change', clock_timestamp(), v_source_at, v_synced_at,
                'no source row newer than the last refresh; progress refreshed');
        PERFORM pg_advisory_unlock(hashtextextended(current_schema() || ':refresh', 0));
        RETURN;
    END IF;
    IF NOT force AND v_synced_at > now() - settle THEN  -- a sync may still be landing: wait for the next run
        INSERT INTO itn_refresh_log (outcome, finished_at, newest_source_at, source_synced_at, message)
        VALUES ('settling', clock_timestamp(), v_source_at, v_synced_at, format('source synced less than %s ago', settle));
        PERFORM pg_advisory_unlock(hashtextextended(current_schema() || ':refresh', 0));
        RETURN;
    END IF;

    BEGIN
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_visit_fact;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_household_fact;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_household_pair;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_stock_movement_fact;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_stock_team_day;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_stock_transfer;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_stock_warehouse_day;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_locality_progress;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_team_progress;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_list_entry;
        REFRESH MATERIALIZED VIEW CONCURRENTLY itn_stock_pile;
        SELECT jsonb_object_agg(check_name, failing ORDER BY check_name),
               coalesce(bool_or(severity = 'integrity' AND failing > 0), false)
        INTO v_checks, v_failed
        FROM itn_fact_check;
        IF v_failed THEN
            RAISE EXCEPTION 'integrity check failed';
        END IF;
    EXCEPTION WHEN OTHERS THEN
        -- The refreshes above are rolled back; readers keep the previous data.
        INSERT INTO itn_refresh_log (outcome, finished_at, newest_source_at, source_synced_at, check_results, message)
        VALUES ('failed', clock_timestamp(), v_source_at, v_synced_at, v_checks, SQLERRM);
        PERFORM pg_advisory_unlock(hashtextextended(current_schema() || ':refresh', 0));
        RETURN;
    END;

    BEGIN  -- candidate counts never fail a refresh that succeeded
        EXECUTE (SELECT 'SELECT jsonb_build_object(' || string_agg(format('%L, count(*) FILTER (WHERE %I)', attname, attname),
                        ', ' ORDER BY attnum) || ') FROM itn_household_fact WHERE NOT before_start'
                 FROM pg_attribute
                 WHERE attrelid = 'itn_household_fact'::regclass AND attname LIKE 'flag\_%' AND attnum > 0
                   AND NOT attisdropped)
        INTO v_counts;
        v_counts := v_counts || (SELECT jsonb_build_object(
                                     'likely duplicate pairs', count(DISTINCT pair_key) FILTER (WHERE likely_duplicate),
                                     'possible duplicate pairs', count(DISTINCT pair_key) FILTER (WHERE possible_duplicate))
                                 FROM itn_household_pair);
    EXCEPTION WHEN OTHERS THEN
        v_counts := jsonb_build_object('error', SQLERRM);
    END;
    INSERT INTO itn_refresh_log (outcome, finished_at, newest_source_at, source_synced_at, check_results, candidate_counts)
    VALUES ('succeeded', clock_timestamp(), v_source_at, v_synced_at, v_checks, v_counts);
    PERFORM pg_advisory_unlock(hashtextextended(current_schema() || ':refresh', 0));
END
$$;

COMMENT ON PROCEDURE itn_refresh(boolean, interval) IS
  'Refreshes the ITN facts (try-lock, early exit without new source rows or while a sync settles unless force, '
  'concurrent refresh, checks, '
  'log row). A failing integrity check rolls the refresh back and is logged as failed.';

COMMIT;
