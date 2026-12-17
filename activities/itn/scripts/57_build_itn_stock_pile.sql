-- ITN warehouse piles (roadmap W3): one row per supervisor's pile in a warehouse (key warehouse, supervisor_team), with
-- the nets its teams still have to give against the stock it holds now. The need is the planned nets left in the
-- teams' unfinished shares: on Dec 2024 it matched what the teams gave afterwards within 2-3% overall, and a plan
-- corrected by finished villages did worse (itn025). Stock held is the pile's latest book balance (else its latest
-- counted closing) plus what its teams were issued and have not given yet. Each side is summed to the pile before
-- they are set beside each other, as for the stock days (contract, Stock lines).
-- Built after itn_locality_progress and the stock days. Psql variables: tgt.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_stock_pile CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_stock_pile AS
WITH need AS (  -- the pile's teams' plan, given so far, and planned nets left in their unfinished shares
    SELECT warehouse, supervisor_team, min(phase) AS phase, mode() WITHIN GROUP (ORDER BY district) AS district,
           min(officer_code) AS officer_code, min(supervisor_user_names) AS supervisor_user_names,
           count(DISTINCT team_code) AS teams, sum(planned_nets) AS planned_nets, sum(nets_given) AS nets_given,
           sum(remaining_nets) AS nets_to_give
    FROM :"tgt".itn_locality_progress
    WHERE has_plan AND warehouse IS NOT NULL AND supervisor_team IS NOT NULL
    GROUP BY warehouse, supervisor_team
),
in_warehouse AS (  -- the latest book balance, else the latest counted closing
    SELECT DISTINCT ON (warehouse, supervisor_team) warehouse, supervisor_team, warehouse_name,
           coalesce(book_balance, closing) AS warehouse_stock, workday AS warehouse_stock_day
    FROM :"tgt".itn_stock_warehouse_day
    WHERE coalesce(book_balance, closing) IS NOT NULL
    ORDER BY warehouse, supervisor_team, workday DESC
),
with_teams AS (  -- nets issued to the pile's teams and not yet given, by each team's latest day
    SELECT warehouse, supervisor_team, sum(greatest(stock_by_issue, 0)) AS team_stock
    FROM (SELECT DISTINCT ON (team_uid) team_uid, warehouse, supervisor_team, stock_by_issue
          FROM :"tgt".itn_stock_team_day
          WHERE stock_by_issue IS NOT NULL
          ORDER BY team_uid, workday DESC) t
    GROUP BY warehouse, supervisor_team
)
SELECT
    n.warehouse,
    w.warehouse_name,
    n.supervisor_team,
    n.supervisor_user_names,
    n.phase,
    n.district,
    n.officer_code,
    n.teams,
    n.planned_nets,
    n.nets_given,
    n.nets_to_give,
    w.warehouse_stock,
    w.warehouse_stock_day,
    coalesce(t.team_stock, 0) AS team_stock,
    w.warehouse_stock + coalesce(t.team_stock, 0) AS stock_held,
    w.warehouse_stock + coalesce(t.team_stock, 0) - n.nets_to_give AS stock_after_need,
    CASE WHEN w.warehouse_stock IS NULL THEN 'no ledger yet' ELSE 'ledger' END AS stock_source,
    now() AS built_at
FROM need n
LEFT JOIN in_warehouse w ON w.warehouse = n.warehouse AND w.supervisor_team = n.supervisor_team
LEFT JOIN with_teams t ON t.warehouse = n.warehouse AND t.supervisor_team = n.supervisor_team;

CREATE UNIQUE INDEX itn_stock_pile_key ON :"tgt".itn_stock_pile (warehouse, supervisor_team);
CREATE INDEX itn_stock_pile_officer_idx ON :"tgt".itn_stock_pile (officer_code);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_stock_pile IS
  'ITN warehouse piles, one per supervisor''s pile in a warehouse (key warehouse, supervisor_team): planned nets left '
  'in its teams'' unfinished shares against the stock it holds (latest book balance plus nets with its teams). '
  'Refreshed after the progress views.';

-- A plain view over the materialized view, for Excel's Power Query (as for the other materialized views).
CREATE VIEW :"tgt".itn_stock_pile_v AS SELECT * FROM :"tgt".itn_stock_pile;
COMMENT ON VIEW :"tgt".itn_stock_pile_v IS
  'The rows of itn_stock_pile (one per warehouse pile), as a plain view for Excel''s Power Query (roadmap B8).';

COMMIT;
