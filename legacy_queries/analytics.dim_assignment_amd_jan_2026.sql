-- analytics.dim_assignment_amd_jan_2026 source

CREATE MATERIALIZED VIEW analytics.dim_assignment_amd_jan_2026
TABLESPACE pg_default
AS SELECT gov_name AS assigned_org_unit_gov,
    district_name AS assigned_org_unit_district,
    org_unit_code AS assigned_org_unit_code,
    org_unit_uid AS assigned_org_unit_uid,
    org_unit_name AS assigned_org_unit_name,
    team_uid AS assigned_team_uid,
    team_code AS assigned_team_code,
    assignment_uid AS assigned_assignment_uid,
    activity_id,
    activity_uid,
    start_day AS planned_day,
    activity_name,
    (assignment_properties::jsonb ->> 'party_type'::character varying::text)::character varying AS party_type,
    (assignment_properties::jsonb ->> 'wh_name'::character varying::text)::character varying AS wh_name,
    (assignment_properties::jsonb ->> 'wh_org_unit_uid'::character varying::text)::character varying AS wh_org_unit_uid,
    (assignment_properties::jsonb ->> 'ACT80'::character varying::text)::integer AS planned_act80,
    (assignment_properties::jsonb ->> 'ACT60'::character varying::text)::integer AS planned_act60,
    (assignment_properties::jsonb ->> 'ACT40'::character varying::text)::integer AS planned_act40,
    (assignment_properties::jsonb ->> 'ACT20'::character varying::text)::integer AS planned_act20,
    (assignment_properties::jsonb ->> 'MRDT25'::character varying::text)::integer AS planned_mrdt25,
    (assignment_properties::jsonb ->> 'DRDT10'::character varying::text)::integer AS planned_drdt10,
    (assignment_properties::jsonb ->> 'PMQ15MGTape10Tablets'::character varying::text)::integer AS planned_pmq_15mg,
    (assignment_properties::jsonb ->> 'ARTINJ'::character varying::text)::integer AS planned_artinj,
    assigned_users,
    assignment_properties::jsonb AS assignment_properties
   FROM dims.dim_assignment a
  WHERE activity_uid::text = ANY (ARRAY['ioKjJVjZkfy'::character varying, 'JD0PHjVL1r5'::character varying]::text[])
WITH DATA;

-- View indexes:
CREATE INDEX idx_dim_assignment_amd_jan_2026_activity_id ON analytics.dim_assignment_amd_jan_2026 USING btree (activity_id);
CREATE INDEX idx_dim_assignment_amd_jan_2026_activity_uid ON analytics.dim_assignment_amd_jan_2026 USING btree (activity_uid);
CREATE INDEX idx_dim_assignment_amd_jan_2026_assigned_assigned_org_unit_name ON analytics.dim_assignment_amd_jan_2026 USING btree (assigned_org_unit_name);
CREATE INDEX idx_dim_assignment_amd_jan_2026_assigned_org_unit_gov ON analytics.dim_assignment_amd_jan_2026 USING btree (assigned_org_unit_gov);
CREATE INDEX idx_dim_assignment_amd_jan_2026_assigned_team_code ON analytics.dim_assignment_amd_jan_2026 USING btree (assigned_team_code);
CREATE INDEX idx_dim_assignment_amd_jan_2026_assigned_users ON analytics.dim_assignment_amd_jan_2026 USING btree (assigned_users);
CREATE INDEX idx_dim_assignment_amd_jan_2026_assigned_wh_name ON analytics.dim_assignment_amd_jan_2026 USING btree (wh_name);
CREATE UNIQUE INDEX idx_dim_assignment_amd_jan_2026_assignment_uid ON analytics.dim_assignment_amd_jan_2026 USING btree (assigned_assignment_uid);