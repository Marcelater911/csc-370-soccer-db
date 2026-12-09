USE soccer_project;

-- Part 1: A match and all of its data are saved together as one unit.
START TRANSACTION;

-- Insert the match (Arsenal vs Chelsea, 2023/24 Premier League season)
INSERT INTO Fixtures (match_id, home_team_id, away_team_id, season_id, utc_kickoff)
VALUES (
    9999001,
    (SELECT team_id FROM Teams WHERE name = 'Arsenal'),
    (SELECT team_id FROM Teams WHERE name = 'Chelsea'),
    (SELECT s.season_id FROM Seasons s
       JOIN Leagues l ON l.league_id = s.league_id
       WHERE l.name = 'Premier League' AND s.start_year = 2023),
    '2023-09-01 15:00:00'
);

-- Insert the score (Arsenal 2-1 Chelsea, 1-0 at half-time)
INSERT INTO Scores (match_id, full_time_home, full_time_away, half_time_home, half_time_away)
VALUES (9999001, 2, 1, 1, 0);

-- Insert match statistics (one row per side)
INSERT INTO TeamMatchStatistics (match_id, side, total_shots, corners, ball_possession)
VALUES (9999001, 'home', 14, 6, 55);

INSERT INTO TeamMatchStatistics (match_id, side, total_shots, corners, ball_possession)
VALUES (9999001, 'away', 9, 3, 45);

-- Save everything permanently
COMMIT;

-- Check that all four rows were saved
SELECT * FROM Fixtures WHERE match_id = 9999001;
SELECT * FROM Scores WHERE match_id = 9999001;
SELECT * FROM TeamMatchStatistics WHERE match_id = 9999001;

-- Part 2: ROLLBACK - one bad row cancels the whole transaction
-- Run this part ONE STATEMENT AT A TIME (Ctrl+Enter on each line),
-- because Workbench stops the script at the error, before ROLLBACK runs.

START TRANSACTION;

-- This insert works on its own
INSERT INTO Fixtures (match_id, home_team_id, away_team_id, season_id, utc_kickoff)
VALUES (
    9999002,
    (SELECT team_id FROM Teams WHERE name = 'Liverpool'),
    (SELECT team_id FROM Teams WHERE name = 'Everton'),
    (SELECT s.season_id FROM Seasons s
       JOIN Leagues l ON l.league_id = s.league_id
       WHERE l.name = 'Premier League' AND s.start_year = 2023),
    '2023-09-02 15:00:00'
);

-- This insert FAILS: half-time home (3) is more than full-time home (1)
INSERT INTO Scores (match_id, full_time_home, full_time_away, half_time_home, half_time_away)
VALUES (9999002, 1, 0, 3, 0);

-- MySQL does not undo the transaction automatically, so we roll back ourselves
ROLLBACK;

-- The match is gone too: nothing from this transaction was saved
SELECT * FROM Fixtures WHERE match_id = 9999002;


-- Part 3: Cleanup - remove the test match from Part 1
-- (children first, then the Fixture, because of the foreign keys)
DELETE FROM TeamMatchStatistics WHERE match_id = 9999001;
DELETE FROM Scores WHERE match_id = 9999001;
DELETE FROM Fixtures WHERE match_id = 9999001;