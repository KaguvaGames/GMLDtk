# For whoever works on this next

## How it is put together

| Where | What |
|---|---|
| `scripts/GMLDtk` | projects, levels, entities, fields, IntGrid, tiles |
| `..._read` | JSON, field values, helpers to read parsed data safely |
| `..._draw` | pictures, blocks of tiles, parallax, backgrounds, entities, streaming |
| `..._solid` | `LdtkCollider` |
| `..._place` | GameMaker layers and instances |
| `scr_demo`, `obj_app`, `obj_coin` | the demo |
| `scr_tests`, `obj_test_thing` | the self-test |

The project files (.yyp, .yy) are written by `tools/gen_project.py`: run it after adding an included file or a resource. `make_api_docs.py` writes `docs/API.md`.

## Making the levels again

1. `tools/make_test_levels.py` and `tools/make_demo_levels.py` write the projects without what LDtk works out itself.
2. `node tools/ldtk_save.mjs <LDtk.exe> <file.ldtk>` opens LDtk, saves the project and closes it. LDtk then runs the rules and writes the finished file (and its PNGs, when the project asks for them). It rewrites levels only when the file says an older build saved them, so the makers write `appBuildId` 1.
3. `tools/collect_pictures.py <folder>` turns LDtk's PNGs into the pictures of the self-test.

## Running the self-test

Environment variable `GMLDTK_AUTOTEST=1`, the argument `-autotest`, `?autotest=1` in a browser, or an included file `demo_switches.txt` with `autotest=1`. The log ends with `RESULT=PASS` or `RESULT=FAIL`. `-shots` saves pictures of the demo.

- `tools/windows/run_windows.ps1 -Work <folder>` builds a copy with Igor and runs it. `run_task.ps1` does the same as a scheduled task, for a computer reached over SSH.
- `tools/web/run_web.ps1 -Work <folder>` builds for HTML5 and runs it in a hidden Edge.
- `tools/mac/run_mac.sh`, `tools/mac/run_ios_sim.sh`, `tools/linux/run_linux.sh`, `tools/windows/apk.ps1`.
- The speed test: `scripts/scr_bench`, started with `-bench` (`run_windows.ps1 -Bench`). It measures against GameMaker's own tilemap on the tileset `ts_bench` (made from the test tiles by `tools/gen_project.py`) and writes `gmldtk_bench.txt`.

## What was learned

- **One cell is found through an index** (`__ldtk_index`): each layer keeps two arrays, the topmost tile of every cell and how many tiles it has, made the first time a cell is asked about and dropped when its tiles are sorted into blocks again. `ldtk_tile_get` reads it; `ldtk_tiles` and `ldtk_tile_set` search a block only when a cell holds several tiles. Before 1.0.1 every question looked through the cell's whole block (0.12 ms a call). The test "tile index against a full search" compares it with that old search on every cell of every test level, also after random changes.
- **Phones need `precision highp float;` in the shader.** Without it a real iPhone 13 works out texture places with 16-bit numbers, and dots on tile edges came from the neighbouring tile in GMTiled, our sister loader (25-52 dots in each hexagon picture). GMLDtk passed without it; it got the same line because it draws the same way. Simulators and computers didn't show it.
- The first of LDtk's `layerInstances` is the topmost.
- LDtk's PNG export: pictures of layers with opacity have it multiplied into the colours; whole levels apply it twice and leave out the background picture; `<level>_bg.png` ignores the picture's place and size, only *Repeat* is right.
- A tile's `px` is moved by the layer's tile pivot in the editor, not in the file. For the y direction the editor uses the x pivot for the place and the y pivot for the centring; GMLDtk does the same.
- LDtk's table of contents counts 48 pixels between the levels of a horizontal or vertical world. GMLDtk takes them off, so that places in `project.toc` fit `level.x`.
- **Browsers drop some struct fields without a word.** `struct[$ "id"] = v` does nothing when the name belongs to a read-only built-in variable. `__ldtk_keep` stores these under `"_" + name`, `__ldtk_get` looks there. `json_parse` has the same trouble with names such as `x` or `layer`: never read parsed data with a dot, or with `[$ ]` for such names.
- JSON's `null` is a pointer on computers and `undefined` in browsers.
- A shader uniform keeps its last value: every draw with `shd_ldtk` must set `u_ldtk_area`.
