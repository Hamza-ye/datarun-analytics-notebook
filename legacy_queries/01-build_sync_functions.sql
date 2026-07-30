
-- =========================================================================
-- 1. FUNCTION FOR: junction_team_user
-- =========================================================================
CREATE OR REPLACE FUNCTION junction_relations.sync_junction_team_user()
RETURNS void AS $$
BEGIN
    -- Airbyte drops and recreates public.team_user. 
    -- We safely clear and refill our relation table without dropping it.
    TRUNCATE TABLE junction_relations.junction_team_user;
    
    INSERT INTO junction_relations.junction_team_user 
    SELECT * FROM public.team_user;
    
    RAISE NOTICE 'junction_team_user successfully updated from public.team_user.';
END;
$$ LANGUAGE plpgsql;

-- =========================================================================
-- 2. FUNCTION FOR: junction_team_managed_teams
-- =========================================================================
CREATE OR REPLACE FUNCTION junction_relations.sync_junction_team_managed_teams()
RETURNS void AS $$
BEGIN
    TRUNCATE TABLE junction_relations.junction_team_managed_teams;
    
    INSERT INTO junction_relations.junction_team_managed_teams 
    SELECT * FROM public.team_managed_teams;
    
    RAISE NOTICE 'junction_team_managed_teams successfully updated from public.team_managed_teams.';
END;
$$ LANGUAGE plpgsql;

-- =========================================================================
-- 3. FUNCTION FOR: junction_user_group_users
-- =========================================================================
CREATE OR REPLACE FUNCTION junction_relations.sync_junction_user_group_users()
RETURNS void AS $$
BEGIN
    TRUNCATE TABLE junction_relations.junction_user_group_users;
    
    INSERT INTO junction_relations.junction_user_group_users 
    SELECT * FROM public.user_group_users;
    
    RAISE NOTICE 'junction_user_group_users successfully updated from public.user_group_users.';
END;
$$ LANGUAGE plpgsql;
