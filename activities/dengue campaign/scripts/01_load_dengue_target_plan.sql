-- Load the owner-supplied target planning values in place.
--
-- Source: .review/خط سير الرش الضبابي الجوف 2026.xlsx, sheet "target".
-- The workbook code is an explicitly accepted bridge to public.org_unit.code.
-- No team, hierarchy, label, cycle, or audit columns are copied into the plan.
-- Population is shared campaign target context; houses are indoor-only.

\set ON_ERROR_STOP on
\pset pager off

BEGIN;
SET LOCAL statement_timeout = '2min';

CREATE SCHEMA IF NOT EXISTS dengue_work;

CREATE TABLE IF NOT EXISTS dengue_work.dengue_target_plan (
    activity_uid text NOT NULL,
    target_org_unit_uid text NOT NULL,
    target_org_unit_code text NOT NULL,
    planned_houses integer CHECK (
        planned_houses IS NULL OR planned_houses >= 0
    ),
    planned_population integer CHECK (
        planned_population IS NULL OR planned_population >= 0
    ),
    PRIMARY KEY (activity_uid, target_org_unit_uid),
    UNIQUE (activity_uid, target_org_unit_code)
);

ALTER TABLE dengue_work.dengue_target_plan
    ALTER COLUMN planned_houses DROP NOT NULL,
    ALTER COLUMN planned_population DROP NOT NULL;

COMMENT ON TABLE dengue_work.dengue_target_plan IS
    'Activity-owned target planning values; one activity and target org unit.';
COMMENT ON COLUMN dengue_work.dengue_target_plan.planned_houses IS
    'Unique planned houses at the target; applies independently to each fogging cycle.';
COMMENT ON COLUMN dengue_work.dengue_target_plan.planned_population IS
    'Population protection target shared by every campaign lane; not an observed measure.';

CREATE TEMP TABLE dengue_target_plan_input (
    target_org_unit_code text PRIMARY KEY,
    planned_houses integer,
    planned_population integer
) ON COMMIT DROP;

INSERT INTO dengue_target_plan_input (
    target_org_unit_code,
    planned_houses,
    planned_population
)
VALUES
    ('1606210010101', 72, 400),
    ('1606210010103', 67, 492),
    ('1606210010109', 42, 246),
    ('1606210010106', 67, 392),
    ('1606210010104', 85, 503),
    ('1606210010102', 217, 1270),
    ('1606210010107', 516, 2870),
    ('1606210010108', 72, 538),
    ('1606210010105', 110, 655),
    ('16062110304', 106, 551),
    ('16062110100', 240, 1200),
    ('16062110101', 108, 500),
    ('16062110200', 600, 2800),
    ('16062110300', 120, 600),
    ('16062110301', 235, 1208),
    ('16062110400', 480, 2400),
    ('1605210010101', 92, 476),
    ('1605210010111', 45, 238),
    ('1605210010112', 125, 652),
    ('1605210010118', 125, 652),
    ('1605210010120', 45, 238),
    ('1605210010108', 45, 238),
    ('1605210010117', 124, 639),
    ('1605210010110', 45, 238),
    ('1605210010115', 110, 564),
    ('1605210010102', 31, 163),
    ('1605210010109', 45, 238),
    ('1605210010114', 277, 1433),
    ('1605210010113', 158, 815),
    ('1605210010103', 322, 1666),
    ('1605210010119', 31, 163),
    ('1605210010116', 78, 401),
    ('1605210010104', 137, 714),
    ('1605210010106', 137, 714),
    ('1605210010105', 45, 238),
    ('1605210010107', 184, 952),
    ('1609210010107', 74, 725),
    ('1609210010108', 42, 546),
    ('1609210010101', 190, 1618),
    ('1609210010104', 157, 1296),
    ('1609210010109', 30, 336),
    ('1609210010105', 269, 2161),
    ('1609210010103', 54, 530),
    ('1609210010102', 87, 875),
    ('1609210010106', 77, 414),
    ('1608210010102', 86, 743),
    ('1608210010103', 267, 2887),
    ('1608210010104', 95, 866),
    ('1608210010101', 40, 444),
    ('1608210010105', 147, 1831),
    ('1607210010107', 42, 210),
    ('1607210010106', 79, 550),
    ('1607210010102', 35, 174),
    ('1607210010104', 148, 817),
    ('1607210010101', 85, 437),
    ('1607210010105', 49, 245),
    ('1607210010103', 30, 160),
    -- newly added target org units for 2026 campaign
    ('16062110600',261,2088),
    ('16062110601',53,429),
    ('16062110602',74,593),
    ('16062110603',19,159),
    ('16062110604',49,398),
    ('16062110605',16,129),
    ('16062110606',35,280),
    ('16062110607',41,334),
    ('16062110608',35,282),
    ('16062110609',38,309),
    ('16062110610',28,231);

DO $$
DECLARE
    input_rows integer;
    input_houses bigint;
    input_population bigint;
    non_unique_code_matches integer;
BEGIN
    SELECT count(*), sum(planned_houses), sum(planned_population)
    INTO input_rows, input_houses, input_population
    FROM dengue_target_plan_input;

    IF input_rows <> 57
       OR input_houses <> 7421
       OR input_population <> 45922 THEN
        RAISE EXCEPTION
            'Unexpected target-plan input: rows %, houses %, population %',
            input_rows, input_houses, input_population;
    END IF;

    SELECT count(*)
    INTO non_unique_code_matches
    FROM (
        SELECT input.target_org_unit_code
        FROM dengue_target_plan_input input
        LEFT JOIN public.org_unit target
            ON target.code = input.target_org_unit_code
        GROUP BY input.target_org_unit_code
        HAVING count(target.uid) <> 1
    ) invalid;

    IF non_unique_code_matches <> 0 THEN
        RAISE EXCEPTION
            'Target-plan input contains % unresolved or ambiguous org-unit codes',
            non_unique_code_matches;
    END IF;
END
$$;

INSERT INTO dengue_work.dengue_target_plan (
    activity_uid,
    target_org_unit_uid,
    target_org_unit_code,
    planned_houses,
    planned_population
)
SELECT
    'VtTAdEjwDOb',
    target.uid,
    input.target_org_unit_code,
    input.planned_houses,
    input.planned_population
FROM dengue_target_plan_input input
JOIN public.org_unit target
    ON target.code = input.target_org_unit_code
ON CONFLICT (activity_uid, target_org_unit_uid) DO UPDATE
SET
    target_org_unit_code = EXCLUDED.target_org_unit_code,
    planned_houses = EXCLUDED.planned_houses,
    planned_population = EXCLUDED.planned_population;

DELETE FROM dengue_work.dengue_target_plan plan
WHERE plan.activity_uid = 'VtTAdEjwDOb'
  AND NOT EXISTS (
      SELECT 1
      FROM dengue_target_plan_input input
      JOIN public.org_unit target
          ON target.code = input.target_org_unit_code
      WHERE target.uid = plan.target_org_unit_uid
  );

COMMIT;
