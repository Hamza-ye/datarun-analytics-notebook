-- Compact acceptance check for the dengue target planning input.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

DO $$
DECLARE
    plan_rows integer;
    plan_houses bigint;
    plan_population bigint;
    unresolved_targets integer;
BEGIN
    SELECT count(*), sum(planned_houses), sum(planned_population)
    INTO plan_rows, plan_houses, plan_population
    FROM dengue_work.dengue_target_plan
    WHERE activity_uid = 'VtTAdEjwDOb';

    IF plan_rows <> 68
       OR plan_houses <> 8070
       OR plan_population <> 51154 THEN
        RAISE EXCEPTION
            'Target-plan acceptance failed: rows %, houses %, population %',
            plan_rows, plan_houses, plan_population;
    END IF;

    SELECT count(*)
    INTO unresolved_targets
    FROM dengue_work.dengue_target_plan plan
    LEFT JOIN public.org_unit target
        ON target.uid = plan.target_org_unit_uid
       AND target.code = plan.target_org_unit_code
    WHERE plan.activity_uid = 'VtTAdEjwDOb'
      AND target.uid IS NULL;

    IF unresolved_targets <> 0 THEN
        RAISE EXCEPTION
            'Target-plan acceptance failed: % targets no longer resolve',
            unresolved_targets;
    END IF;
END
$$;

SELECT
    count(*) AS target_rows,
    sum(planned_houses) AS unique_planned_houses,
    sum(planned_houses) AS planned_house_visits_per_cycle,
    sum(planned_houses) * 3 AS planned_target_house_cycle_visits,
    sum(planned_population) AS planned_population
FROM dengue_work.dengue_target_plan
WHERE activity_uid = 'VtTAdEjwDOb';
