# tile-chor

A tile editor for [Petrichor64](https://github.com/Auxnon/petrichor64), built
on the engine's own Lua API. Draw tiles one layer at a time, zoom in and
hand-draw, then save the map as a chunk a game can load, a picture of the
tiles, or a render of the scene.

It runs two ways:

- **On its own:** `chor path/to/tile-chor`, a canvas of tiles with preset
  tile sets and starter maps.
- **Over a running game, Ctrl+T:** the game's own tiles, edited live. It
  pauses the game, starts from the game's camera and draws straight into the
  game's world. Saves go into the game's `assets/`. DONE (or Esc) closes it,
  and the game's camera comes back.

`chor` builds this repo in (Petrichor's `studio` feature, from a clone of
`main` that the engine's first build makes in its own folder; `just editors`
pulls it). It works the same way as the other tools: Ctrl+P paints, Ctrl+M
models, Ctrl+E edits source. Run this checkout over a game without rebuilding
the engine:

```
chor path/to/game --overlay path/to/tile-chor
```

## Drawing

You draw on one **layer** of cells at a time: a flat slice of the world, one
cell thick, across whichever world axis the camera is looking most along.
Look down at the ground and the layer is one height (Z). Turn the camera to
look along X and the layer becomes an X slice, a wall you can paint on. The
grid shows the layer, and the label between **UP** and **DOWN** names it
(`Z 3`).

**UP** / **DOWN** (or `]` / `[`, PgUp / PgDn) move the layer one cell along
that axis: up and down while you look at the ground, nearer and further
while you look at a wall. The camera moves with it, so the layer stays
where it was on screen.

| | |
|---|---|
| **DRAW** (`b`) | drag to paint the selected tile; a fast stroke has no gaps |
| **ERASE** (`e`) | drag to clear cells |
| **FILL** (`f`) | fill the patch of matching cells on the layer, inside the grid |
| **PICK** (`i`) | take the tile under the pointer as the brush, and move the layer to it |
| **SIZE** (`q` / `w`) | brush of 1, 2 or 3 cells square |
| **UNDO** / **REDO** | `ctrl+z`, `ctrl+y` (or `ctrl+shift+z`); a whole stroke is one step |
| **+** / **-**, **FIT** | zoom (`=` `-`, the wheel), frame the map (`home`) |
| palette | click a tile, or `1`-`9` |

The right mouse button orbits, the middle button (or shift + right) pans, and
the wheel zooms. The arrow keys orbit too.

### Standalone

- **PRESETS** opens two lists. **TILES** picks a palette: MEADOW, DUNGEON,
  TOWN or WINTER, eight tiles each, all drawn in code. **MAP** starts again
  from a starter map: EMPTY, FLOOR, ISLAND, HILLS or ROOM, built from the
  current palette. A starter map can be undone.
- **BLOCK** / **SMOOTH** (`tab`): BLOCK draws every tile as its cube. SMOOTH
  meshes the tiles together with marching cubes (the engine's
  `tset(name, tiles, {look = "smooth"})`), giving 45° slopes and corners.
  The look isn't stored in a chunk: a game that wants it smooth calls `tset`
  itself.

### Over a game

The palette is the game's own textures, with the ones its tiles already use
first. Only names the game knows will draw in its world, so the editor can't
bring in tiles of its own. Tile looks (block or smooth) are the game's, set
by its own `tset`.

Edits are live in the game's world but not saved to its files until you
SAVE. Closing with unsaved edits asks first: **SAVE** writes them as a chunk
and closes, **DISCARD** closes, and **STAY** goes back.

## Saving

**SAVE** (`ctrl+s`) asks for a name (type it; backspace deletes), then:

| | standalone | over a game |
|---|---|---|
| **CHUNK** | `assets/<name>.chunk` | the game's `assets/<name>.chunk` |
| **TILES PNG** | `exports/<name>_tiles.png` | the game's `assets/<name>_tiles.png` |
| **RENDER PNG** | `exports/<name>.png` | the game's `assets/<name>.png` |

- **CHUNK** is Petrichor's tile chunk format: the tight box round every
  tile, with empty cells stored as cleared, so placing it puts back exactly
  what you drew. A game loads it by name and places it anywhere:

  ```lua
  local level = chnk("level")   -- assets/level.chunk
  tile(level, -8, -8, 0)
  ```

  The status line (and the log) gives the box's low corner. Place it there
  to land it where it was drawn.
- **TILES PNG** is the map seen straight down the draw axis from the
  camera's side: for each column, the first tile seen, drawn with its
  texture at 16 pixels a cell (fewer for a big map, to keep the image under
  2048 pixels). Looking down at the ground, that's a top-down map.
- **RENDER PNG** is the scene exactly as the camera sees it, without the
  HUD, grid or cursor (the engine's `snap`), at the resolution the scene
  renders at.

A packed game (`.game.png`) has no folder, so its saves are refused, and the
editor says so.

On Android the standalone editor's files go in the app's own storage.

## On a phone (Android)

`just android` builds `dist/tile-chor-<version>.apk`, which is the editor
baked into the engine. `just android-install` puts it on a phone over adb.
Pushing a `v*` tag to GitHub builds the same APK and attaches it to that
tag's release.

On a touchscreen the buttons are bigger, one finger draws, and **MOVE**
turns one finger into an orbit instead. Two fingers pinch to zoom and drag
to pan, whatever the tool. Held upright, the HUD keeps the screen's shape
and the camera starts further back.

## Tests

`tests/run.sh <scenario>` runs a scenario from `tests/` against a scratch
copy of the editor (with `chor` on the PATH, or `CHOR=path/to/chor`), saves
frames with `CHOR_SNAP` and prints what the scenario asserts. `scenario_draw`
covers standalone drawing, layers, undo and the three saves.
`tests/overlay.sh` opens the editor over `tests/game/` and paints into its
tiles.

See [AGENTS.md](AGENTS.md) for how it works and how to change it.
