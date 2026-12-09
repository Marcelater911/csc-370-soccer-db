-- Phase 4: Advanced SQL Queries, View Queries & Performance Analysis
USE soccer_project;

-- 1. DISTINCT & Subquery in FROM: Countries that have at least one historic team (founded before 1900)
SELECT DISTINCT c.name AS country_name
FROM Countries c
JOIN (
    SELECT l.country_id
    FROM Teams t
    JOIN Leagues l ON t.league_id = l.league_id
    WHERE t.year_established < 1900
) historic_teams ON c.country_id = historic_teams.country_id;

-- 2. Scalar Subquery: Teams with a stadium capacity greater than the global average capacity
SELECT t.name, st.name AS stadium_name, st.capacity
FROM Teams t
JOIN Stadiums st ON t.stadium_id = st.stadium_id
WHERE st.capacity > (SELECT AVG(capacity) FROM Stadiums);

-- 3. Correlated Subquery: Teams that have more wins than the average wins of all teams in their specific season
SELECT s.team_id, t.name, s.season_id, s.wins
FROM Standings s
JOIN Teams t ON s.team_id = t.team_id
WHERE s.wins > (
    SELECT AVG(sub_s.wins)
    FROM Standings sub_s
    WHERE sub_s.season_id = s.season_id
);

-- 4. ANY / ALL: Players who outscored every player on other teams in the same season (the league's top scorer)
SELECT p.first_name, p.last_name, pss.team_id, pss.goals
FROM PlayerSeasonStats pss
JOIN Person p ON pss.player_id = p.person_id
WHERE pss.goals >= ALL (
    SELECT sub_pss.goals
    FROM PlayerSeasonStats sub_pss
    WHERE sub_pss.season_id = pss.season_id
      AND sub_pss.team_id <> pss.team_id
      AND sub_pss.goals IS NOT NULL
);

-- 5. GROUP BY + HAVING: Full seasons with a big gap between the most and fewest wins
SELECT season_id, COUNT(team_id) AS total_teams, MAX(wins) - MIN(wins) AS win_gap
FROM Standings
GROUP BY season_id
HAVING COUNT(team_id) >= 18 AND MAX(wins) - MIN(wins) > 20;

-- 6A. Subquery approach (Teams with no standings row in the 2024/25 season)
SELECT t.team_id, t.name
FROM Teams t
WHERE t.team_id NOT IN (
    SELECT st.team_id
    FROM Standings st
    JOIN Seasons s ON st.season_id = s.season_id
    WHERE s.start_year = 2024
);

-- 6B. Converted to LEFT JOIN / NOT NULL equivalent
SELECT t.team_id, t.name
FROM Teams t
LEFT JOIN (
    SELECT st.team_id
    FROM Standings st
    JOIN Seasons s ON st.season_id = s.season_id
    WHERE s.start_year = 2024
) active_st ON t.team_id = active_st.team_id
WHERE active_st.team_id IS NULL;

-- 7. A scores table query: Scores of all matches in the 2024/25 season with home and away team names having a goal difference of 2 or more
SELECT f.match_id, f.utc_kickoff, t1.name AS home_team, t2.name AS away_team, s.full_time_home, s.full_time_away
FROM Teams AS t1
JOIN Fixtures AS f ON t1.team_id = f.home_team_id
JOIN Teams AS t2 ON t2.team_id = f.away_team_id
JOIN Scores AS s ON f.match_id = s.match_id
WHERE s.full_time_home - s.full_time_away >= 2;


-- ============================================================================
-- Queries Using Existing Views (v_player_ages, v_standings)
-- ============================================================================

-- View Query 1: Top goalscorers in a season using v_player_ages
SELECT
    va.first_name,
    va.last_name,
    va.position,
    va.age,
    t.name AS team_name,
    pss.goals,
    pss.assists
FROM v_player_ages va
JOIN PlayerSeasonStats pss ON pss.player_id = va.person_id
JOIN Teams t ON t.team_id = pss.team_id
WHERE pss.goals = (
    SELECT MAX(pss2.goals)
    FROM PlayerSeasonStats pss2
    WHERE pss2.season_id = pss.season_id
)
ORDER BY pss.goals DESC, va.last_name ASC;

-- View Query 2: Top-ranked teams by computed points (3*W + D) in 2024 seasons using v_standings
SELECT
    l.name AS league_name,
    se.start_year,
    vs.position,
    t.name AS team_name,
    vs.matches_played,
    vs.wins,
    vs.draws,
    vs.losses,
    vs.goal_difference,
    vs.points
FROM v_standings vs
JOIN Teams t ON t.team_id = vs.team_id
JOIN Seasons se ON se.season_id = vs.season_id
JOIN Leagues l ON l.league_id = vs.league_id
WHERE se.start_year = 2024
  AND vs.position <= 4
ORDER BY l.name ASC, vs.position ASC;

-- ============================================================================
-- Index & EXPLAIN ANALYZE Benchmark
-- ============================================================================
-- Step A: Run EXPLAIN ANALYZE on a non-FK column before adding an index
EXPLAIN ANALYZE
SELECT * FROM Standings WHERE wins = 20;

-- Step B: Add an index to a non-FK column (Standings.wins)
CREATE INDEX idx_standings_wins ON Standings(wins);

-- Step C: Run EXPLAIN ANALYZE again to compare execution cost/plans
EXPLAIN ANALYZE
SELECT * FROM Standings WHERE wins = 20;