# Query Execution, Index & Join Analysis (`soccer_project`)

## 1. B+ Tree I/O Estimates on `Standings`

In our schema, `Standings` uses a composite clustered primary key `(season_id, team_id)` (an InnoDB clustered B+ tree). For these estimates, we are assuming a B+ tree height of $h = 3$ (root $\rightarrow$ internal $\rightarrow$ leaf) and a clustered index height of $h_{\text{pk}} = 3$:

- **Point Lookup (`WHERE wins = 20` with `idx_standings_wins`):**
  - **Index traversal:** It takes $3$ page reads (root, internal, leaf) on `idx_standings_wins` to locate entries where `wins = 20`.
  - **Clustered table lookup:** For each matching secondary index entry (containing `(wins, season_id, team_id)`), following the primary key `(season_id, team_id)` into the clustered `Standings` B+ tree takes up to $h_{\text{pk}} = 3$ page reads if it isn't already cached in the buffer pool. In the worst case, that gives us $\approx 3 + 3k$ page reads for $k$ matching rows—though it will be fewer when internal, leaf, or data pages are already in the buffer pool.
  - **Without `idx_standings_wins`:** The engine has to scan the clustered `Standings` table pages rather than descending `idx_standings_wins`.

- **Range Query (e.g., `WHERE wins BETWEEN 15 AND 25`):**
  - **Index traversal:** It takes $3$ page reads to reach the first leaf entry in the range on `idx_standings_wins`.
  - **Leaf scan + row fetches:** The query traverses $L$ leaf pages along the leaf chain for `15..25` and performs clustered primary key lookups for qualifying rows. In the worst case, this costs $\approx 3 + L + 3m$ page reads for $m$ matching rows, though cached pages in the buffer pool will reduce that count.

---

## 2. Insert I/O Cost

When we insert a row into `Standings` (which has the clustered PK `(season_id, team_id)`, foreign keys on `season_id` and `team_id`, and the secondary index `idx_standings_wins`), the database performs the following steps:

1. **Clustered Index (`PRIMARY KEY (season_id, team_id)`) Insertion:**
   - It traverses from the root to the target leaf page ($\approx h_{\text{pk}} - 1$ reads if uncached) and writes the updated leaf page ($\approx 1$ write).
   - If the target leaf page runs out of space, a **page split** happens, allocating a new page and updating parent and sibling pointers (which adds extra page writes).
2. **Secondary Index (`idx_standings_wins`) Maintenance:**
   - It traverses to the target `(wins, season_id, team_id)` slot and inserts the entry, reading uncached index pages and marking modified leaf pages dirty for flushing.
   - For secondary index pages that aren't currently in the buffer pool, InnoDB can use the **change buffer** to buffer those secondary index changes and flush them asynchronously—trading immediate foreground read I/O for background flush I/O.

---

## 3. Equivalent Join Plans & Predicate Pushdown (`start_year = 2024`)

When we join `Seasons` and `Leagues` to retrieve `2024` season rows (such as `JOIN Seasons s ON s.start_year = 2024 JOIN Leagues l ON l.league_id = s.league_id`), there are three equivalent ways to execute it:

### Equivalent Execution Plans
1. **Filter `Seasons` First (`start_year = 2024`), Then Join `Leagues` (Pushed Predicate):**
   - Apply `start_year = 2024` to `Seasons` first (filtering from **198 rows** down to **8 rows**), then join `league_id` to `Leagues`.
2. **Filter `Leagues` First, Then Probe `Seasons`:**
   - Filter `Leagues` first (e.g., `name = 'Premier League'`), then join `Seasons` on `league_id` and filter `start_year = 2024`.
3. **Full Join First, Filter `start_year = 2024` Late:**
   - Join all `198` `Seasons` rows with `Leagues` first, then apply `start_year = 2024` after the join.

### Why Pushing `start_year = 2024` Before the Join Reads Fewer Rows (198 vs. 8 Rows)
If `start_year = 2024` isn't pushed ahead of the join or scan, the execution plan has to inspect all **198 rows** in `Seasons` before filtering out non-2024 rows. By pushing `start_year = 2024` before the join, we eliminate non-2024 seasons early so only **8 rows** pass into the join—which cuts down on join work, intermediate tuple counts, memory usage, and buffer pool reads.

---

## 4. View-Based Queries

In `sql/queries.sql`, we included two queries built directly on our existing views:
- **View Query 1 (`v_player_ages`):** Joins `v_player_ages` with `PlayerSeasonStats` and `Teams` to list top goalscorers along with their current `age` and `position`.
- **View Query 2 (`v_standings`):** Queries `v_standings` (which computes `points = 3 * wins + draws`, `matches_played`, and `RANK() OVER (...) AS position`) joined with `Teams`, `Seasons`, and `Leagues` for high-point teams in `2024`.