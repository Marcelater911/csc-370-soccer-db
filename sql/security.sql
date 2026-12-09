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


-- Granting privileges to roles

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


-- Creating a simple view

CREATE OR REPLACE VIEW v_premier_league_teams AS
SELECT team_id, name, league_id
FROM Teams
WHERE league_id = 1
WITH CHECK OPTION;


-- Granting access to view

GRANT SELECT, INSERT, DELETE
ON soccer_project.v_premier_league_teams
TO 'view_user'@'localhost';


-- Demonstration of REVOKE

-- Give view_user permission to read Teams directly
GRANT SELECT ON soccer_project.Teams
TO 'view_user'@'localhost';

-- Verify that SELECT works
-- Run this while logged in as view_user
SELECT * FROM soccer_project.Teams;

-- Remove the SELECT privilege
REVOKE SELECT ON soccer_project.Teams
FROM 'view_user'@'localhost';

-- This should  fail with a permission denied error
-- Run this while logged in as view_user
SELECT * FROM soccer_project.Teams;

-- This should still work because view_user has SELECT on the view
-- Run this while logged in as view_user
SELECT * FROM soccer_project.v_premier_league_teams;


-- Demonstration of INSERT through the view

-- Run this while logged in as view_user
INSERT INTO v_premier_league_teams
(team_id, name, league_id)
VALUES
(999, 'Test Team', 1);


-- Verifying that the row was inserted into the actual Teams table
-- Run this while logged in as admin_user
SELECT *
FROM Teams
WHERE team_id = 999;


-- Demonstration of DELETE through the view

-- Run this while logged in as view_user
DELETE FROM v_premier_league_teams
WHERE team_id = 999;


-- Verifying that the row was deleted
-- Run this while logged in as admin_user
SELECT *
FROM Teams
WHERE team_id = 999;


-- Demonstration of WITH CHECK OPTION

-- This should FAIL because league_id = 2 does not satisfy
-- the view condition (league_id = 1).
-- Run this while logged in as view_user

INSERT INTO v_premier_league_teams
(team_id, name, league_id)
VALUES
(1000, 'Invalid Test Team', 2);

-- Expected: MySQL rejects the INSERT because of WITH CHECK OPTION.

-- Clean up: Remove all test teams if they were inserted (in case the previous INSERT succeeded)
DELETE FROM v_premier_league_teams
WHERE team_id = 1000;

DELETE FROM v_premier_league_teams
WHERE team_id = 999;
