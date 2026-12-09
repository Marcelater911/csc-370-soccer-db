# Soccer-db
Contributors: Abhishek, Marcelo, Kevin and Jawin.

## Idea
This project is built to capture the soccer league management system of Europe's top 5 soccer leagues. The Idea is to replicate the backend and database architecture of a digital soccer media tracking platform which allows users to quickly find information about the latest games, upcoming fixtures, updated league standings, match statistics, and get more information about core entities (player, coaches, teams, leagues) of the game.

## How to Run

### Requirements
- MySQL 8.0.18 or newer (needed for `EXPLAIN ANALYZE`)
- MySQL Workbench, or any SQL client that supports `LOAD DATA LOCAL INFILE`
- A local clone of this repository (the CSV files in `data/` are needed)

### 1. Enable loading local files (if useing my SQL)
The seed script loads data from CSV files, which MySQL blocks by default.
- **Server:** run `SET GLOBAL local_infile = 1;`
- **Workbench:** go to Database → Manage Connections → your connection → Advanced, add `OPT_LOCAL_INFILE=1` in the "Others" box, then reconnect.

### 2. Set the CSV paths in `seed.sql`
`seed.sql` doesn't know where the CSV files are on your computer, so it uses placeholders like `'absolute path to stadiums.csv'`. You need to replace each placeholder with the real location of the file.

**Step 1: Find your `data` folder's full path**
- **Mac:** in Finder, open the repo, right-click the `data` folder, hold **Option**, and choose **Copy "data" as Pathname**.
- **Windows:** in File Explorer, open the repo, **Shift + right-click** the `data` folder, choose **Copy as path**, then change every `\` to `/` and remove the quotes.

It should look something like this:
- Mac: `/Users/yourname/csc-370-soccer-db/data`
- Windows: `C:/Users/yourname/csc-370-soccer-db/data`

**Step 2: Replace all the placeholders at once**
Open `seed.sql` and open Find & Replace:
- **VS Code:** **Cmd+Option+F** on Mac, **Ctrl+H** on Windows
- **Other editors (e.g. MySQL Workbench):** use the Find & Replace option in the **Edit** menu

Then:
- **Find:** `absolute path to ` (include the space at the end)
- **Replace:** your path from Step 1, **with a `/` added at the end**
- Click **Replace All**

Every line should now look like this (Mac example):

| Before | After |
|---|---|
| `'absolute path to stadiums.csv'` | `'/Users/yourname/csc-370-soccer-db/data/stadiums.csv'` |

**Step 3: Fix the one file that's in a different folder**
`premier_league_2024.csv` is **not** directly in `data/`; it's three folders deeper. Find this line in `seed.sql` and add `teams/seasons/2024/` before the file name:

| After Step 2 (wrong) | Correct |
|---|---|
| `'/Users/yourname/csc-370-soccer-db/data/premier_league_2024.csv'` | `'/Users/yourname/csc-370-soccer-db/data/teams/seasons/2024/premier_league_2024.csv'` |

If you skip this step, `seed.sql` still runs without errors, but the `PlayerSeasonStats` table ends up empty.

**Do not commit these changes.** The paths only work on your computer.

### 3. Alternatively Use the mysql dump
This method is faster if you just want the build entire database at once instead one table at a time. Run the following command from project root:
```
mysql -u username -p < sql/backup/soccer_project_dump.sql
```
Replace username with your own username (eg. root), the command asks for your mysql password.

### 4. Run the files in order
| Order | File | What it does |
|---|---|---|
| 1 | `sql/schema.sql` | Creates the database and all tables (drops any existing copy first) |
| 2 | `sql/seed.sql` or `soccer_project_dump.sql` | Load the data either from the CSV files or the data dump |
| 3 | `sql/views.sql` | Creates the views (`v_standings`, `v_player_ages`, `v_match_results`) |
| 4 | `sql/queries.sql` | Runs the example queries and the `EXPLAIN ANALYZE` index comparison |
| 5 | `sql/security.sql` | Creates roles and users, demonstrates GRANT/REVOKE and inserting/deleting through a view (run as root) |
| 6 | `sql/transactions.sql` | Demonstrates COMMIT and ROLLBACK (run Part 2 one statement at a time) |

### 5. Check the data loaded
The end of `seed.sql` contains some verification queries. You should see **589** people, **562** players and **574** player season stats. If PlayerSeasonStats shows 0, the `premier_league_2024.csv` path could be wrong (see section 2, Step 3).

### Notes
- `security.sql`: to see the permission errors, open a second Workbench connection logged in as `view_user` (password `View123!`).
- `transactions.sql`: Workbench stops a script at the first error, so run Part 2 one statement at a time (Ctrl+Enter) to reach the `ROLLBACK`.
- `queries.sql` creates an index (`idx_standings_wins`). Running it a second time without re-running `schema.sql` gives a "duplicate key name" error.

## Features

Finished:
- Database schema (DDL) with all core tables, foreign keys, composite primary keys and CHECK constraints ([schema.sql](sql/schema.sql))
- Real data from a football API loaded for all tables (link in references) ([seed.sql](sql/seed.sql))
- Views that calculate derived values instead of storing them: points, matches played and league position (window function), player age, match winner ([views.sql](sql/views.sql))
- Queries covering subqueries, aggregation, outer joins and index performance with EXPLAIN ANALYZE ([queries.sql](sql/queries.sql))
- Displaying player performance metrics like top scorers and assists ([queries.sql](sql/queries.sql))
- Basic security: roles, GRANT/REVOKE and view-based access ([security.sql](sql/security.sql))
- ACID transactions: COMMIT and ROLLBACK demo ([transactions.sql](sql/transactions.sql))
- Query algorithm analysis: B+ tree I/O and query plans ([query_analysis.md](docs/query_analysis.md))
- A mysql dump (data backup) stored in sql/backup directory 

To be Implemented:

- Live updates for upcoming matches/fixtures


## Design Implemenation
We used draw.io to build the Entity Relationship Diagram (ERD), covering all current tables, their relations, cardinalities, and keys. We used the standard ERD entity table and arrow notation instead of Chen-style notation, since it took up less space and let us fit attribute details directly inside each table box. After that we impolemented the entire ERD using SQL DDL commands inside a [schema.sql](sql/schema.sql) file.

## Example Table
The `Fixtures` table holds `match_id` (primary key), `home_team_id`, `away_team_id`, `season_id`, `stadium_id`, `match_referee`, and `utc_kickoff`. It is related to the `Teams`, `Seasons` and `Stadiums` tables through the above mentioned fields referencing the primary keys in these tables. Each match also links to one row in `Scores` and two rows (home and away) in `TeamMatchStatistics`. The winner is not stored; it is calculated from the score in the `v_match_results` view.
```
CREATE TABLE Fixtures (
    match_id        int PRIMARY KEY,
    home_team_id    int NOT NULL,
    away_team_id    int NOT NULL,
    season_id       int NOT NULL,
    stadium_id      int,
    match_referee   varchar(40),
    utc_kickoff     datetime,
    CHECK (home_team_id <> away_team_id),
    FOREIGN KEY (home_team_id) REFERENCES Teams (team_id),
    FOREIGN KEY (away_team_id) REFERENCES Teams (team_id),
    FOREIGN KEY (season_id) REFERENCES Seasons (season_id),
    FOREIGN KEY (stadium_id) REFERENCES Stadiums (stadium_id),
    CONSTRAINT uk_fixture UNIQUE (season_id, home_team_id, away_team_id)
);
```

## Sprint goals 1
- Defined a set of requiremts, entities and relations for the inital project database ✅
- Create an Entity Relationship Diagram (ERD) for the defined entities and relations ✅
- Implemented the ERD in SQL DDL code ✅
- Finalized all relationships using foreign keys between every entity. ✅ (missed in Sprint 1, completed in a later sprint)
- Identified every instance of a BCNF Violation and Normalized the database ✅ (missed in Sprint 1, completed in a later sprint)

Justification for missed sprint goals (both completed in a later sprint)<br>

- Many changes occured in terms of requirements, data representation and data types while establishing relations in the ERD diagram leading to last minute schema changes. Which is why instead of rushing the critical design phase, we left some of relations to be identified and completed for the next sprint.
- One such Violation is the ```team_id``` -> ``league_id`` relation, since every table belongs to exactly one league which is enforced in Teams table it is redundant for any other table to reference the ```league_id``` by itself. If the table is referencing a team, the league name can then be obtained by the team itself.

## Next Sprint planning (previous sprint)
- Finish any previously missed sprint goals.
- Initialize the backend and implement the database using a framework. (preferably PostgreSQL)
- Populate tables with real data.
- Run queries and test performance.
- Check for BCNF violations and normalize the database.
- Simulate matches to see real-time updates.


## Sprint 2 goals
- Cleaned up Fixtures (removed stored winner, datetime kickoff, no duplicate fixtures) and added Scores CHECKs ✅
- Restructured match statistics into one row per team per match (TeamMatchStatistics) ✅
- Composite primary keys to enforce uniqueness by design (TeamMatchStatistics, PlayerSeasonStats, Standings) ✅
- Views and window functions to replace stored redundancy ✅
- Populated the remaining tables with real data ✅ (except Scores)
- Queries using GROUP BY/HAVING, subqueries, and a subquery converted to an outer join ✅
- Secondary index tested with EXPLAIN ANALYZE ✅

## Next Sprint planning (previous sprint)
- Load match scores.
- add queries that use veiws
- acid transactions
- basic security
- analysisng querey algoritms
- add data dump

## Final sprint 3
- Queries that use views (`v_player_ages`, `v_standings`) ✅
- ACID transactions: COMMIT and ROLLBACK demo ([transactions.sql](sql/transactions.sql)) ✅
- Basic security: roles, GRANT/REVOKE, view-based access ([security.sql](sql/security.sql)) ✅
- Query algorithm analysis: B+ tree I/O and query plans ([query_analysis.md](docs/query_analysis.md)) ✅
- Data dump ✅
- Populate scores table ✅

Logging and recovery were not implemented, since they are DBMS internals rather than developer tasks (per the instructor's scope clarification).

## Reflections & future work

### Kevin Romanin
- **Competency + current limitation:** A course competency I would build on is Creates views (using the advanced SQL from this course). Our views calculate standings and ages, but nothing location-based. Our database has 196 stadiums and every 2024/25 fixture, but no location data, so it can't answer questions like "how far does each team travel for away games."
- **Improvement with more time:** Given more time to work on this I would add latitude and longitude to the Stadiums table, use MySQL's built-in location functions to create a view of each team's total away travel distance (using our Fixtures table), then load the results into QGIS or ArcGIS Pro to make a travel map.
- **Connected course/experience:** I plan to work in GIS, where data usually lives in a database and is analyzed and mapped in tools like QGIS and ArcGIS. I'd build on this with my GIS geography courses (GEOG 228, 322, 319) which cover spatial analysis, and combine that with the database design skills from this course.
- **How I'd measure it:** The travel distances from the query should match real-world distances for a few stadium pairs, and the map in ArcGIS or QGIS should show every stadium in the right place. For my own growth, I'd finish this as a portfolio project and see if I can build the whole thing (database, query, map) on my own without step-by-step help.

### Jawin Sharma
- **Competency + current limitation:** A competency I would like to build on is logging and recovery. Our database has around 13 or more tables with lots of data about different aspects of a league with no way of securing or recovering data. In case of a bad query or a mistake from our end, we could loose all the data
- **Improvement with more time:** I'd really like to build a simple graphic user interface for easier access of our tables since seeing the tables in terminal and mysql workbench is not the most ideal way to view our data. A gui would make it so much easier to navigate through all different kinds of information stored in these tables
- **Connected course/experience:** I plan to take courses related to machine learning and data science which requires filtering, organizing and cleaning large amounts of data using sql and python.
- **How I'd measure it:** Train a machine learning model on the data provided in the tables so it can be used to analyze and predict match outcomes based on past performances of teams an players while also providing in depth analysis of past matches

### Marcelo Cedillo
- **Competency + current limitation:** A competency I would like to improve on is atomicity. Right now, our schema.sql and seed.sql enforce single-row constraints and bulk-load static CSVs, so the database cannot yet safely process live match updates as a single atomic unit. For example, when a match finishes, recording the score in Scores, inserting home/away rows in TeamMatchStatistics, updating wins/losses/draws/goal difference in Standings, and incrementing PlayerSeasonStats all happen as separate operations this means a failure or invalid value midway through leaves standings and player stats out of sync with Scores.
- **Improvement with more time:** Wrap live match ingestion in a RECORD_MATCH_RESULT stored procedure using explicit transactions paired with AFTER INSERT / AFTER UPDATE triggers.
- **Connected course/experience:** CSC 375 (Systems Analysis) connects directly here by teaching how to model end-to-end operational workflows, business rules, and failure states before translating them into transactional system requirements.
- **How I'd measure it:** Project-level checkable sign: I would write an automated SQL test script that intentionally injects a failing step midway through a match update and verify via SELECT that Scores, Standings, and PlayerSeasonStats show zero partial changes, while valid match payloads update all three tables consistently in a single call. For my growth I would like to implement transactional match/event ingestion in a full-stack personal project.

### Abhishek Majumdar
- **Competency + current limitation:** The competencies I would like to build on are database security (role-based access) and performance. Right now our security.sql only has three broad roles that cover the whole database, and users connect to MySQL directly. On the performance end we only added one index and never tested how the database handles many users at once.
- **Improvement with more time:** I would build a backend API for this database with a better UI for viewing the tables, so users go through the API instead of logging into MySQL. To improve performance, I would add indexes on non-key columns we often filter or sort by (like goals in PlayerSeasonStats and points in Standings) and cache common results like standings in the API. I would also add more granular restrictions, like column-level grants and views for each role, so each user can only reach the data they need.
- **Connected course/experience:** SENG 426 (Software Quality Engineering) connects to this because it covers topics like server availability and load/performance testing.
- **How I'd measure it:** I would run EXPLAIN ANALYZE on our queries before and after adding indexes and compare the times, and load test the API with a tool like Apache Jmeter to check response times. For security, I would write a test script that logs in as each user, tries actions they should not be allowed to do, and checks that each one gets a permission denied error.

## References
- Took inspiration from a similar project implementing a [Football League Management System](https://github.com/kaimg/Sports-League-Management-System)
- API data from [API-Football](https://www.api-football.com/documentation-v3)
- Football data European Top 5 Leagues from [Kaggle](https://www.kaggle.com/datasets/kamrangayibov/football-data-european-top-5-leagues)
