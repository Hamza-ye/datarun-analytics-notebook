# Mvs

## analytics.dim_activity_team_template

```sql
SELECT pg_get_viewdef('analytics.dim_activity_team_template');
```

```sql
WITH base AS (
   SELECT t_1.uid AS team_uid,
      t_1.id AS team_id,
      (fp.value->>'form'::text) AS template_uid,
      (fp.value->'permissions'::text) AS template_permissions_jsonb
   FROM team t_1,
      LATERAL jsonb_array_elements(
         COALESCE((t_1.form_permissions)::jsonb, '[]'::jsonb)
      ) fp(value)
)
SELECT pr.id AS project_id,
   pr.uid AS project_uid,
   pr.code AS project_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((pr.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (pr.name)::text
         )
   ) AS project_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((pr.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (pr.name)::text
         )
   ) AS project_name_ar,
   act.id AS activity_id,
   act.uid AS activity_uid,
   act.code AS activity_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((act.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (act.name)::text
         )
   ) AS activity_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((act.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (act.name)::text
         )
   ) AS activity_name_ar,
   act.start_date AS activity_start_date,
   act.end_date AS activity_end_date,
   act.disabled AS diabled_activity,
   t.id AS team_id,
   t.uid AS team_uid,
   t.code AS team_code,
   t.name AS team_name,
   t.code AS assigned_team_code,
   t.description AS team_description,
   t.properties_map AS team_properties,
   t.disabled AS disabled_team,
   t.last_modified_date AS team_last_modified_at,
   act.last_modified_date AS activity_last_modified_at,
   dt.last_modified_date AS template_last_modified_at,
   u.last_modified_date AS user_last_modified_at,
   string_agg((u.first_name)::text, ' & '::text) AS assigned_users,
   dt.uid AS template_uid,
   dt.code AS template_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((dt.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (dt.name)::text
         )
   ) AS template_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((dt.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (dt.name)::text
         )
   ) AS template_name_ar
FROM (
      (
         (
            (
               (
                  (
                     team t
                     LEFT JOIN activity act ON (((act.id)::text = (t.activity_id)::text))
                  )
                  LEFT JOIN project pr ON (((pr.id)::text = (act.project_id)::text))
               )
               LEFT JOIN team_user tu ON (((tu.team_id)::text = (t.id)::text))
            )
            LEFT JOIN app_user u ON (((u.id)::text = (tu.user_id)::text))
         )
         LEFT JOIN base b ON (((b.team_id)::text = (t.id)::text))
      )
      LEFT JOIN data_template dt ON (((dt.uid)::text = b.template_uid))
   )
GROUP BY t.id,
   act.id,
   act.uid,
   act.start_date,
   act.end_date,
   act.disabled,
   act.code,
   act.name,
   pr.id,
   pr.uid,
   pr.name,
   pr.code,
   pr.translations,
   act.translations,
   dt.translations,
   dt.uid,
   dt.code,
   dt.name,
   t.uid,
   t.code,
   t.name,
   t.description,
   t.properties_map,
   t.disabled,
   t.last_modified_date,
   act.last_modified_date,
   dt.last_modified_date,
   u.last_modified_date;
```

## dims.dim_activity_team_template

```sql
SELECT pg_get_viewdef('dims.dim_activity_team_template');
```

```sql
WITH base AS (
   SELECT t_1.uid AS team_uid,
      t_1.id AS team_id,
      (fp.value->>'form'::text) AS template_uid,
      (fp.value->'permissions'::text) AS template_permissions_jsonb
   FROM team t_1,
      LATERAL jsonb_array_elements(
         COALESCE((t_1.form_permissions)::jsonb, '[]'::jsonb)
      ) fp(value)
)
SELECT pr.id AS project_id,
   pr.uid AS project_uid,
   pr.code AS project_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((pr.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (pr.name)::text
         )
   ) AS project_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((pr.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (pr.name)::text
         )
   ) AS project_name_ar,
   act.id AS activity_id,
   act.uid AS activity_uid,
   act.code AS activity_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((act.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (act.name)::text
         )
   ) AS activity_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((act.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (act.name)::text
         )
   ) AS activity_name_ar,
   act.start_date AS activity_start_date,
   act.end_date AS activity_end_date,
   act.disabled AS diabled_activity,
   t.id AS team_id,
   t.uid AS team_uid,
   t.code AS team_code,
   t.name AS team_name,
   t.code AS assigned_team_code,
   t.description AS team_description,
   t.properties_map AS team_properties,
   t.disabled AS disabled_team,
   t.last_modified_date AS team_last_modified_at,
   act.last_modified_date AS activity_last_modified_at,
   dt.last_modified_date AS template_last_modified_at,
   u.last_modified_date AS user_last_modified_at,
   string_agg((u.first_name)::text, ' & '::text) AS assigned_users,
   dt.uid AS template_uid,
   dt.code AS template_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((dt.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (dt.name)::text
         )
   ) AS template_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((dt.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (dt.name)::text
         )
   ) AS template_name_ar
FROM (
      (
         (
            (
               (
                  (
                     team t
                     LEFT JOIN activity act ON (((act.id)::text = (t.activity_id)::text))
                  )
                  LEFT JOIN project pr ON (((pr.id)::text = (act.project_id)::text))
               )
               LEFT JOIN team_user tu ON (((tu.team_id)::text = (t.id)::text))
            )
            LEFT JOIN app_user u ON (((u.id)::text = (tu.user_id)::text))
         )
         LEFT JOIN base b ON (((b.team_id)::text = (t.id)::text))
      )
      LEFT JOIN data_template dt ON (((dt.uid)::text = b.template_uid))
   )
GROUP BY t.id,
   act.id,
   act.uid,
   act.start_date,
   act.end_date,
   act.disabled,
   act.code,
   act.name,
   pr.id,
   pr.uid,
   pr.name,
   pr.code,
   pr.translations,
   act.translations,
   dt.translations,
   dt.uid,
   dt.code,
   dt.name,
   t.uid,
   t.code,
   t.name,
   t.description,
   t.properties_map,
   t.disabled,
   t.last_modified_date,
   act.last_modified_date,
   dt.last_modified_date,
   u.last_modified_date;
```

## dims.dim_assignment

```sql
SELECT pg_get_viewdef('dims.dim_assignment');
```

```sql
SELECT a.id AS assignment_id,
   a.uid AS assignment_uid,
   a.start_day,
   pr.id AS project_id,
   pr.uid AS project_uid,
   pr.code AS project_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((pr.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (pr.name)::text
         )
   ) AS project_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((pr.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (pr.name)::text
         )
   ) AS project_name_ar,
   act.id AS activity_id,
   act.uid AS activity_uid,
   act.code AS activity_code,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((act.translations)::jsonb, '[]'::jsonb),
               'en'::text,
               'name'::text
            ),
            (act.name)::text
         )
   ) AS activity_name,
   TRIM(
      BOTH
      FROM COALESCE(
            analytics.translation_value(
               COALESCE((act.translations)::jsonb, '[]'::jsonb),
               'ar'::text,
               'name'::text
            ),
            (act.name)::text
         )
   ) AS activity_name_ar,
   act.start_date AS activity_start_date,
   act.end_date AS activity_end_date,
   ou.gov_uid,
   ou.gov_name,
   ou.district_uid,
   ou.district_name,
   ou.org_unit_id,
   ou.org_unit_uid,
   ou.org_unit_code,
   ou.org_unit_name,
   ou.level_int AS org_unit_level,
   ou.path_text AS org_unit_path,
   (ou.latitude)::numeric AS latitude,
   (ou.longitude)::numeric AS longitude,
   t.id AS team_id,
   t.uid AS team_uid,
   t.code AS team_code,
   t.name AS team_name,
   t.description AS team_description,
   a.last_modified_date AS source_last_modified_at,
   string_agg((u.first_name)::text, ' & '::text) AS assigned_users,
   a.forms AS template_uids,
   a.properties_map AS assignment_properties
FROM (
      (
         (
            (
               (
                  (
                     assignment a
                     LEFT JOIN dims.dim_org_unit ou ON (((ou.org_unit_id)::text = (a.org_unit_id)::text))
                  )
                  LEFT JOIN activity act ON (((act.id)::text = (a.activity_id)::text))
               )
               LEFT JOIN project pr ON (((pr.id)::text = (act.project_id)::text))
            )
            LEFT JOIN team t ON (((t.id)::text = (a.team_id)::text))
         )
         LEFT JOIN team_user tu ON (((tu.team_id)::text = (t.id)::text))
      )
      LEFT JOIN app_user u ON (((u.id)::text = (tu.user_id)::text))
   )
GROUP BY a.id,
   a.uid,
   a.start_day,
   ou.latitude,
   ou.longitude,
   pr.id,
   pr.uid,
   pr.code,
   pr.name,
   act.id,
   act.uid,
   act.code,
   act.name,
   act.start_date,
   act.end_date,
   ou.org_unit_id,
   ou.org_unit_uid,
   ou.org_unit_code,
   ou.org_unit_name,
   ou.level_int,
   ou.gov_uid,
   ou.gov_name,
   ou.district_uid,
   ou.district_name,
   ou.path_text,
   a.forms,
   t.id,
   t.uid,
   t.code,
   t.name,
   t.description,
   a.last_modified_date,
   pr.translations,
   act.translations,
   a.properties_map
ORDER BY act.id DESC,
   t.code,
   a.start_day,
   ou.org_unit_code;
```
