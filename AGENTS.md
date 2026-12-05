# AGENTS.md — tile-chor

tile-chor is Petrichor64's tile editor: a Petrichor app written in Lua
(silt). README.md is the user-facing tour of every button and key. This file
is for working on the code.

The engine is [Petrichor64](https://github.com/Auxnon/petrichor64). Its
AGENTS.md is the reference for writing Lua for the engine, testing without a
human, and the overlay `app.*` API. Its siblings
[model-chor](https://github.com/Auxnon/model-chor) (Ctrl+M) and
[edit-chor](https://github.com/Auxnon/edit-chor) (Ctrl+E) ship the same way.

## Two ways it runs

**Standalone:** `chor path/to/tile-chor`. The editor is the app: it owns the
window (`attr{title, gui_px}`), the sky, its own world and the camera. Its
tiles are drawn in code (tiles.lua). Files go in its own folder through
`chnk:save`, `io.png` and `snap`.

**Overlay, Ctrl+T:** opened over any running app that hasn't set
`attr{lock=true}`. `OVERLAY` (main.lua) is true when the `app` table exists,
and it changes this much:

- `app.pause(true)`, `attr{front=true}` (the grid and cursor draw over the
  scene), and on the first frame `cam_from_app()` takes the app's view, then
  `app.drive(true)`.
- The map starts from `app.chnk()`: every tile the app has placed, read with
  `c:list()` into `M` (world.lua, `map_from_app`).
- Every edit goes into the app's world live: `world_put` places a one-cell
  chunk with `app.chnk(c, x, y, z)` (a `chnk({''})` clears). The app's world
  only knows the app's textures, so the palette is `app.names().tex`
  (`pal_from_app`) and nothing of the editor's own is placed there.
- Saves go into the app's folder: `app.chnk(c, path)`, `app.png`, `app.snap`.
  A packed app (`app.info().packed`) has no folder, so saves are refused.
- No `attr{title}`, no `gui_px`, no sky, no `tset`: those are the app's.
  `gui_px` in particular is engine-wide, so setting it would resize the app's gui.
- `close()` returns false while there are unsaved edits and opens the leave
  dialog (SAVE / DISCARD / STAY → `app.close()` or `app.stay()`). `wake()`
  rebuilds the grid models (a reload drops them), reads the app's tiles again
  (it ran while this slept), keeps the unsaved flag and takes the view again.

Anything new that touches the window, sky, world or files has to check the
mode the same way.

## Layout

```
scripts/main.lua    entry: state, main/loop, overlay hooks, palette, keys, pointer, gestures
scripts/cam.lua     orbit camera, the draw axis, the layer (P) and ray-plane picking
scripts/world.lua   the map M, W_set (the one way to change a cell), undo, flood fill, starter maps
scripts/grid.lua    grid and cursor line meshes (mod's line form) and their entities
scripts/hud.lua     the gui-raster HUD: buttons, palette, status, dialogs, name typing
scripts/save.lua    chunk / tiles png / render png, standalone and overlay paths
scripts/tiles.lua   the preset tiles drawn in code, tile sets, starter map names
tests/              run.sh + scenario_draw.lua (standalone),
                    overlay.sh + overlay_scene.lua over tests/game
```

## How it works

- **The map is Lua's.** `M["x,y,z"] = name` mirrors every tile; `W_set` is the
  only way to change a cell: it updates `M`, writes the world (`world_put`),
  and records the change in the open stroke for undo. Undo, the tiles png,
  the chunk's box (`map_bounds`) and PICK (`ray_first`, a grid walk through
  `M`) all read `M`, never the world, so they are the same in both modes.
- **The draw axis** (`AXIS`, cam.lua) is the world axis the camera's forward
  vector is longest along, worked out in `cam_apply`. The layer is
  `P[AXIS]`; `layer_step` moves it and the camera's target together. The
  grid sits on the far face of the layer as seen from the camera
  (`plane_at`), and `plane_cell` intersects the pointer ray with that plane.
- **Strokes** paint every cell between the last and this frame's cell
  (`paint_line`) with the brush (`brush_cells`, n x n on the plane).
- **The HUD is the gui raster**, rebuilt every frame (`hud_build` lays out
  button records, `hud_draw` paints them, `hud_hit` hit-tests). Integer
  coordinates only: gui floats are percentages. A dialog's buttons are
  flagged `dlg`, and while a dialog is open nothing else takes a click.
- **Names are global.** Textures and models share one engine-wide namespace
  with the app being edited, so everything the editor makes for itself is
  `tc_*` (`tc_ui`, `tc_grid1..3`, `tc_cur*`, `tc_export`), and
  `pal_from_app` leaves `tc_*` out of the palette.
- **Line meshes** are built `LS` (4) times larger and shown on entities
  scaled `1/LS`, as model vertices pack at 1/16 unit.
- **Renders** hide the grid and cursor, call `snap` / `app.snap` on the
  next frame (the engine leaves the gui out of that frame), and bring the
  grid back three frames later (`save_tick`).

## How it ships

- Petrichor's `studio` feature (on by default) compiles `scripts/*.lua` into
  `chor` as the `builtin:tile` overlay (petrichor `src/builtin.rs`,
  `build.rs` `editors::ALL`). It comes from a clone of this repo in the
  engine's folder (`petrichor64/tile-chor/`, gitignored), made from `main`
  by the first build and pulled by `just editors`.
- Only `scripts/` ships in the overlay: no assets. Every texture is drawn in
  code. Don't add a png the code depends on.
- **`main` is what users get.** Never push a broken `main`. Try work out with
  `TILE_CHOR_DIR=<this checkout> cargo build` in the engine, or run it from
  disk: `chor game --overlay path/to/tile-chor`.
- Engine first: a change here that needs a new engine function lands in
  petrichor before the script that calls it. This one needs `app.chnk`,
  `chnk:list`, `snap`/`app.snap` and `io.png`.
- **Android.** `just android` (justfile) clones the engine into `.build/` at
  `PETRICHOR_REF` (default `main`), renames the app in that clone's
  Cargo.toml (`com.makeavoy.tilechor`, "tile-chor", rotation as a resize),
  packs `scripts/`, `assets/` and `icon.png`, and builds with `include_auto`.
  `.github/workflows/release.yml` runs it on a `v*` tag and attaches the APK
  to the release, signed with the `ANDROID_KEYSTORE` secret (a throwaway
  key without it).

## Working on it

- Write Lua in the style petrichor's AGENTS.md describes. Two silt traps
  that cost time here: **no multiple assignment to table fields**
  (`t.a, t.b = 1, 2` errors; write one per statement), and the error's line
  number names no file, so look up that line in every script. No scientific
  notation in number literals.
- Tests: `tests/run.sh scenario_draw` and `tests/overlay.sh` (README, Tests).
  A scenario is a `TEST_HOOK(dt)` that the editor's loop calls. It drives the
  same functions the buttons and keys do, and a fake pointer
  (`MOUSE_FAKE`, with a ray from `TT_RAY`) through the real pointer code.
  Print what you assert on.
- Real key presses (Ctrl+T itself), real touches and a real phone still need
  a hands-on check. Say so when you hand work back.
