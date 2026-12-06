# Query Execution, Index & Join Analysis (`soccer_project`)

## 1. B+ Tree I/O Estimates on `Standings`

`Standings` uses a composite clustered primary key `(season_id, team_id)` (InnoDB clustered B+ tree). Assume a B+ tree height of $h = 3$ (root $\rightarrow$ internal $\rightarrow$ leaf) and a clustered index height of $h_{\text{pk}} = 3$:

* **Point Lookup (`WHERE wins = 20` with `idx_standings_wins`):**
  * **Index traversal:** $3$ page reads (root, internal, leaf) on `idx_standings_wins` to locate entries with `wins = 20`.
  * **Clustered table lookup:** For each matching secondary index entry (containing `(wins, season_id, team_id)`), following the primary key `(season_id, team_id)` into the clustered `Standings` B+ tree takes up to $h_{\text{pk}} = 3$ page reads if not already cached in the buffer pool (worst case $\approx 3 + 3k$ page reads for $k$ matching rows; fewer when internal/leaf/data pages are already in the buffer pool).
  * **Without `idx_standings_wins`:** Requires scanning the clustered `Standings` table pages rather than descending `idx_standings_wins`.

* **Range Query (e.g., `WHERE wins BETWEEN 15 AND 25`):**
  * **Index traversal:** $3$ page reads to reach the first leaf entry in the range on `idx_standings_wins`.
  * **Leaf scan + row fetches:** Traverses $L$ leaf pages along the leaf chain for `15..25` and performs clustered primary key lookups for qualifying rows (worst case $\approx 3 + L + 3m$ page reads for $m$ matching rows, reduced when pages are cached in the buffer pool).

---

## 2. Insert I/O Cost

Inserting a row into `Standings` (which has clustered PK `(season_id, team_id)`, foreign keys on `season_id` and `team_id`, and secondary index `idx_standings_wins`) involves:

1. **Clustered Index (`PRIMARY KEY (season_id, team_id)`) Insertion:**
   * Traverse from root to the target leaf page ($\approx h_{\text{pk}} - 1$ reads if uncached) and write the updated leaf page ($\approx 1$ write).
   * If the target leaf page lacks space, a **page split** occurs, allocating a new page and updating parent/sibling pointers (additional page writes).
2. **Secondary Index (`idx_standings_wins`) Maintenance:**
   * Traverse to the target `(wins, season_id, team_id)` slot and insert the entry, reading uncached index pages and marking modified leaf pages dirty for flushing.
   * For secondary index pages not currently in the buffer pool, InnoDB can use the **change buffer** to buffer secondary index changes and flush them asynchronously, trading immediate foreground read I/O for background flush I/O.

---

## 3. Equivalent Join Plans & Predicate Pushdown (`start_year = 2024`)

Consider joining `Seasons` and `Leagues` to retrieve `2024` season rows (such as `JOIN Seasons s ON s.start_year = 2024 JOIN Leagues l ON l.league_id = s.league_id`):

### Equivalent Execution Plans
1. **Filter `Seasons` First (`start_year = 2024`), Then Join `Leagues` (Pushed Predicate):**
   * Apply `start_year = 2024` to `Seasons` first (filtering from **198 rows** down to **8 rows**), then join `league_id` to `Leagues`.
2. **Filter `Leagues` First, Then Probe `Seasons`:**
   * Filter `Leagues` first (e.g., `name = 'Premier League'`), then join `Seasons` on `league_id` and filter `start_year = 2024`.
3. **Full Join First, Filter `start_year = 2024` Late:**
   * Join all `198` `Seasons` rows with `Leagues` first, then apply `start_year = 2024` after the join.

### Why Pushing `start_year = 2024` Before the Join Reads Fewer Rows (198 vs. 8 Rows)
When `start_year = 2024` is not pushed ahead of the join/scan, the execution plan inspects all **198 rows** in `Seasons` before filtering out non-2024 rows. Pushing `start_year = 2024` before the join eliminates non-2024 seasons early so only **8 rows** pass into the join—reducing join work, intermediate tuple counts, memory usage, and buffer pool reads.

---

## 4. View-Based Queries

`sql/queries.sql` includes two queries built directly on your existing views:
* **View Query 1 (`v_player_ages`):** Joins `v_player_ages` with `PlayerSeasonStats` and `Teams` to list top goalscorers along with their current `age` and `position`.
* **View Query 2 (`v_standings`):** Queries `v_standings` (which computes `points = 3 * wins + draws`, `matches_played`, and `RANK() OVER (...) AS position`) joined with `Teams`, `Seasons`, and `Leagues` for high-point teams in `2024`.