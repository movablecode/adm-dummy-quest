# adm-dummy-quest (ADQ)

Minimal dummy quest game for `pyro-adm` (zero dependency on `pyro-acm`).

- **Room 01 (`640×360` × 2 = `1280×720`):** background + `walk_area` polygon + central crate obstacle
- **Actors (2):** `Alex` & `Guide`, each with 4 distinct static low-res direction sprites (`L/R/UP/DOWN`)
- **Pathfinding:** 8-way grid A* (`game/pathfind.lua`) routing around obstacles inside `walk_area`
- **Hotspots (2):** `SIGN` (`LOOK`), `DOOR` (`USE`, gated by `met_guide` flag)
- **Presenter:** single-`opts`-table callback contract (`say(opts)`, `clear_say(opts)`, `cursor(opts)`)

## Run & Test
```sh
luajit tests/run_all.lua
```
In Pyro: Command Palette → `ADQ: Play adm-dummy-quest` (`adq:play`).
