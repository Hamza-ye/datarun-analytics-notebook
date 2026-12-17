-- Checks of itn_stock_pile (roadmap W3): its key, its plan against the shares', and the piles short of stock.
-- Integrity rows stop the build; quality rows are listed. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;

INSERT INTO itn_check
SELECT 'pile key is unique', 'integrity', count(*) - count(DISTINCT (warehouse, supervisor_team)), NULL
FROM :"tgt".itn_stock_pile;

INSERT INTO itn_check
SELECT 'piles hold the planned nets of their shares', 'integrity', abs(coalesce(p.n, 0) - coalesce(s.n, 0)),
       format('piles %s, shares %s', p.n, s.n)
FROM (SELECT sum(planned_nets) AS n FROM :"tgt".itn_stock_pile) p,
     (SELECT sum(planned_nets) AS n FROM :"tgt".itn_locality_progress
      WHERE has_plan AND warehouse IS NOT NULL AND supervisor_team IS NOT NULL) s;

INSERT INTO itn_check
SELECT 'piles whose stock is below the nets still to give', 'quality', count(*),
       string_agg(warehouse || '/' || supervisor_team, ', ' ORDER BY stock_after_need)
FROM :"tgt".itn_stock_pile WHERE stock_after_need < 0;

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Piles by phase'
SELECT phase, count(*) AS piles, count(*) FILTER (WHERE stock_source = 'ledger') AS with_ledger,
       sum(nets_to_give) AS nets_to_give, sum(stock_held) AS stock_held,
       count(*) FILTER (WHERE stock_after_need < 0) AS short
FROM :"tgt".itn_stock_pile GROUP BY ROLLUP (phase) ORDER BY phase NULLS LAST;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'itn_stock_pile checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
