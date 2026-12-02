
USE soccer_project;

-- Roles

CREATE ROLE IF NOT EXISTS 'viewer';
CREATE ROLE IF NOT EXISTS 'data_loader';
CREATE ROLE IF NOT EXISTS 'admin';


-- USERS

CREATE USER IF NOT EXISTS 'viewer_user'@'localhost'
IDENTIFIED BY 'Viewer123!';

CREATE USER IF NOT EXISTS 'loader_user'@'localhost'
IDENTIFIED BY 'Loader123!';

CREATE USER IF NOT EXISTS 'admin_user'@'localhost'
IDENTIFIED BY 'Admin123!';

CREATE USER IF NOT EXISTS 'view_user'@'localhost'
IDENTIFIED BY 'View123!';


--Granting privledges to roles


-- Viewer can only read tables
GRANT SELECT ON soccer_project.*
TO 'viewer';

-- Data loader can read and insert data
GRANT SELECT, INSERT, UPDATE
ON soccer_project.*
TO 'data_loader';

-- Admin has full privileges on this database
GRANT ALL PRIVILEGES
ON soccer_project.*
TO 'admin';

-- Assigning roles to users
GRANT 'viewer' TO 'viewer_user'@'localhost';
GRANT 'data_loader' TO 'loader_user'@'localhost';
GRANT 'admin' TO 'admin_user'@'localhost';

-- Setting default roles
SET DEFAULT ROLE 'viewer' TO 'viewer_user'@'localhost';
SET DEFAULT ROLE 'data_loader' TO 'loader_user'@'localhost';
SET DEFAULT ROLE 'admin' TO 'admin_user'@'localhost';


-- Demonstration of revoke

-- Initially, viewer can read Teams
GRANT SELECT ON soccer_project.Teams
TO 'viewer_user'@'localhost';

-- Remove the SELECT privilege
REVOKE SELECT ON soccer_project.Teams
FROM 'viewer_user'@'localhost';



-- Creating a simple view

CREATE OR REPLACE VIEW v_premier_league_teams AS
SELECT team_id, team_name, league_id
FROM Teams
WHERE league_id = 1
WITH CHECK OPTION;



--Granting access to view


GRANT SELECT, INSERT, DELETE
ON soccer_project.v_premier_league_teams
TO 'view_user'@'localhost';


