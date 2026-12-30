# adm-dummy-quest (ADQ)

Minimal dummy quest game **powered by `pyro-adm` (`adm >= 0.1.0`)** — zero dependency on `pyro-acm`.

- Declares `dependencies: { adm: ">=0.1.0" }` in `pyro-plugin.moon` (not standalone).
- Delegates room loop (9-slot scheduler), `ActionQueue`, 8-way A* pathfinding, hotspots, dialog runner, and rendering to `pyro-adm`.
- **Room 01 (`640×360` × 2 = `1280×720`):** background + `walk_area` polygon + central crate obstacle
- **Actors (2):** `Alex` & `Guide`, each with 4 distinct static low-res direction sprites (`L/R/UP/DOWN`)
- **Hotspots (2):** `SIGN` (`LOOK`), `DOOR` (`USE`, gated by `met_guide` flag)
- **Presenter:** single-`opts`-table callback contract (`contract = "opts"`, `say(opts)`, `clear_say(opts)`, `cursor(opts)`)

## Run & Test
```sh
luajit tests/run_all.lua
```
In Pyro: Command Palette → `ADQ: Play adm-dummy-quest` (`adq:play`).
