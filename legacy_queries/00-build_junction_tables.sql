CREATE SCHEMA IF NOT EXISTS junction_relations;

CREATE TABLE junction_relations.junction_team_user AS SELECT * FROM public.team_user;
CREATE TABLE junction_relations.junction_team_managed_teams AS SELECT * FROM public.team_managed_teams;
CREATE TABLE junction_relations.junction_user_group_users AS SELECT * FROM public.user_group_users;
