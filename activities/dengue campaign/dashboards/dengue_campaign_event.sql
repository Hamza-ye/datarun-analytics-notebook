WITH template_translation AS (
    SELECT
        template.uid AS template_uid,
        max(translation.item ->> 'value') FILTER (
            WHERE translation.item ->> 'property' = 'name'
              AND translation.item ->> 'locale' = 'ar'
        ) AS operation_lane_name_ar,
        max(translation.item ->> 'value') FILTER (
            WHERE translation.item ->> 'property' = 'name'
              AND translation.item ->> 'locale' = 'en'
        ) AS operation_lane_name_en
    FROM public.data_template template
    LEFT JOIN LATERAL jsonb_array_elements(
        COALESCE(
            NULLIF(template.translations, '')::jsonb,
            '[]'::jsonb
        )
    ) translation(item)
        ON true
    WHERE template.uid IN (
        'YJ1Gc0rxZty',
        'Jz1s5O9J5CF',
        'ONIaOpzoYAe',
        'Ls9TW9eSlYH',
        'BoEmHvJUEpb'
    )
      AND NOT COALESCE(template.deleted, false)
    GROUP BY template.uid
),
team_identity AS (
    SELECT
        occupancy.team_uid,
        string_agg(
            NULLIF(btrim(occupancy.app_user_first_name), ''),
            ' / '
            ORDER BY occupancy.app_user_uid
        ) FILTER (
            WHERE NULLIF(
                btrim(occupancy.app_user_first_name),
                ''
            ) IS NOT NULL
        ) AS team_user_first_names
    FROM ref_core.team_user_occupancy occupancy
    WHERE occupancy.activity_uid = 'VtTAdEjwDOb'
    GROUP BY occupancy.team_uid
)
SELECT
    fact.*,
    translation.operation_lane_name_ar,
    translation.operation_lane_name_en,
    NULLIF(
        concat_ws(
            ' / ',
            translation.operation_lane_name_ar,
            translation.operation_lane_name_en
        ),
        ''
    ) AS operation_lane_label,
    identity.team_user_first_names
FROM dengue_work.dengue_event_fact fact
LEFT JOIN template_translation translation
    ON translation.template_uid = fact.template_uid
LEFT JOIN team_identity identity
    ON identity.team_uid = fact.team_uid
