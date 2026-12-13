-- Monthly product rows of the routine HF supply summary form
-- (malariaunits_hfs / health_facility_supply_301), one row per repeat row of a
-- nondeleted submission. The Python runner derives the reported month,
-- selects, deduplicates and aggregates.

BEGIN TRANSACTION READ ONLY;

COPY (
WITH mu_group AS (
    SELECT g.id AS group_id, g.code AS mu_group_code
    FROM public.org_unit_group g
    WHERE g.code LIKE 'oug_mu_%'
      AND g.properties_map IS NOT NULL
      AND g.properties_map <> '{}'
),
hf_catchment AS (
    SELECT DISTINCT ON (ogm.org_unit_id)
        ogm.org_unit_id,
        m.mu_group_code
    FROM public.org_unit_group_members ogm
    JOIN mu_group m ON m.group_id = ogm.group_id
    ORDER BY ogm.org_unit_id, m.mu_group_code
),
product AS (
    SELECT
        ov.code,
        COALESCE(
            (SELECT t ->> 'value'
             FROM jsonb_array_elements(NULLIF(ov.translations, '')::jsonb) t
             WHERE t ->> 'locale' = 'ar' AND t ->> 'property' = 'name'
             LIMIT 1),
            ov.name
        ) AS name_ar
    FROM public.option_value ov
    JOIN public.option_set os ON os.id = ov.option_set_id
    WHERE os.uid = 'sYiS5D2qeG8'
),
sub AS (
    SELECT ds.uid AS submission_uid, ds.org_unit_uid, ds.team_uid, ds.created_date, ds.last_modified_date
    FROM public.data_submission ds
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'M3fdtzBSpn8'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
val AS (
    SELECT tc.submission_uid, tc.repeat_instance_id, ce.safe_name, tc.value_text, tc.value_number
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    JOIN sub s ON s.submission_uid = tc.submission_uid
    WHERE tc.activity_uid = 'OKP7MWeEEZe'
      AND tc.template_uid = 'M3fdtzBSpn8'
      AND ce.safe_name IN ('supply_team_type', 'amd', 'month_name', 'supply_date',
                           'received_quantity', 'redistributed_quantity')
),
root AS (
    SELECT submission_uid, max(value_text) FILTER (WHERE safe_name = 'supply_team_type') AS supply_team_type
    FROM val
    GROUP BY submission_uid
),
line AS (
    SELECT
        submission_uid,
        repeat_instance_id,
        max(value_text) FILTER (WHERE safe_name = 'amd') AS product_code,
        max(value_text) FILTER (WHERE safe_name = 'month_name') AS month_name,
        max(left(value_text, 10)) FILTER (WHERE safe_name = 'supply_date') AS supply_date,
        max(value_number) FILTER (WHERE safe_name = 'received_quantity') AS received_quantity,
        max(value_number) FILTER (WHERE safe_name = 'redistributed_quantity') AS redistributed_quantity
    FROM val
    WHERE repeat_instance_id IS NOT NULL
    GROUP BY submission_uid, repeat_instance_id
)
SELECT
    s.submission_uid,
    s.created_date,
    s.last_modified_date,
    s.team_uid,
    l.repeat_instance_id,
    ou.uid AS hf_uid,
    ou.code AS hf_code,
    ou.name AS hf_name,
    hc.mu_group_code AS hf_catchment_mu_group_code,
    r.supply_team_type,
    l.product_code,
    p.name_ar AS product_name_ar,
    l.month_name,
    l.supply_date,
    l.received_quantity,
    l.redistributed_quantity
FROM line l
JOIN sub s USING (submission_uid)
LEFT JOIN root r USING (submission_uid)
LEFT JOIN public.org_unit ou ON ou.uid = s.org_unit_uid
LEFT JOIN hf_catchment hc ON hc.org_unit_id = ou.id
LEFT JOIN product p ON p.code = l.product_code
ORDER BY s.submission_uid, l.repeat_instance_id
) TO STDOUT WITH (FORMAT csv, HEADER);

ROLLBACK;
