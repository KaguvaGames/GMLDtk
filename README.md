# GMLDtk

Levels made with the free editor [LDtk](https://ldtk.io), loaded while your GameMaker game runs. Draw them in LDtk, save, and the game shows them: no rooms to convert, no tilesets to set up twice. Every function starts with `ldtk_`.

![The demo: three flat LDtk levels, shown as a stage with depth and light](docs/picture.png)

- **Reads LDtk's files as they are:** `.ldtk` projects, levels in separate `.ldtkl` files, several worlds, all four world layouts. Made for LDtk 1.5.
- **Looks like in the editor:** auto-layers with all their rules, stacked and flipped tiles, offsets, pivots, opacity, parallax, background colours and pictures.
- **Fast:** layers lie on the graphics card in blocks, a handful of drawing steps for a screen.
- **IntGrid values are walls, slopes and ledges:** a mover for games seen from above or from the side, across the borders of levels. Also rays, circles, points. Tiles with an enum tag and entities can be solid too.
- **Entities become instances** of your GameMaker objects, with their fields as variables, before their Create event runs. A door knows the door it leads to, also in another level. Until you have objects, GMLDtk draws entities as LDtk shows them.
- **Large worlds:** levels near the camera are loaded, far ones give their memory back.
- **Change tiles and values while playing**, and see a level change in the running game as soon as you save it.

It is all GML and one small shader: nothing to build for each platform.

```gml
// Create
project = ldtk_load("levels/hills.ldtk");
level = ldtk_level(project, "Meadow");
ldtk_spawn(level, { objects: { "Coin": obj_coin } });
walls = new LdtkCollider(project, { level: level, solid: ["earth"], one_way: ["ledge"] });

// Step
var r = walls.move(x - 4, y - 14, 8, 14, dx, dy, on_floor ? 4 : 0);
x = r.x + 4;
y = r.y + 14;
on_floor = r.on_floor;

// Draw
ldtk_draw(level);

// Clean Up
ldtk_free(project);
```

**Start here:** [from LDtk to GameMaker](docs/GUIDE.md). All functions: [docs/API.md](docs/API.md).

## The demo

Open `source/GMLDtk_gml/GMLDtk.yyp` and run it: a small platform game in one world of three levels, saved as separate files. Hills, a cave, moving platforms, doors, signs and coins. Walk with the arrow keys or A and D, jump with Space, go through a door with Down; a gamepad or fingers work too. The button *Values* shows the IntGrid behind the picture.

The button *Depth* turns the same three levels into a stage you can look into: the IntGrid says where floors and walls are and where light stops, and the tiles get depth from shaders of the demo. You can go on playing in it.

## Tested

The self-test compares 34 pictures with the PNGs that LDtk 1.5.3 itself exports from the same project, dot by dot, and checks levels, worlds, fields, references, entities, IntGrid, changing tiles, parallax, streaming, collision, damaged files and instances.

| Platform | Passed | Failed | |
|---|---|---|---|
| Windows 11 | 442 | 0 |  |
| macOS (Apple silicon) | 442 | 0 |  |
| Linux (Ubuntu, virtual machine) | 442 | 0 |  |
| HTML5 (Edge, drawing in software) | 442 | 0 |  |
| iOS (simulator) | 442 | 0 |  |
| Android (emulator) | 442 | 0 |  |
| iPhone 13 (real phone) | 432 | 0 | version 1.0.0; demo started and kept running |
| Pixel 9 (real phone, Android 17) | 432 | 0 | version 1.0.0; demo started and kept running |

Colours differ from LDtk's by at most 1 of 255. Checked against numbers worked out from LDtk's own rules, not against its pictures: level background pictures that aren't repeated (LDtk's PNG export leaves out their place and size) and parallax. Entities drawn as in LDtk were only looked at.

The demo was played on Windows by a small program that presses keys. On both real phones it was started and checked to keep running; nobody touched it.

**Never tried:** other phones and tablets, gamepads, touch by a person, a person playing the demo, YYC builds, Firefox and Safari, projects made by other people, projects saved by LDtk versions before 1.5.

## When to use it

**A good choice for:** levels designed in LDtk, opened while the game runs with nothing to set up in GameMaker; stacked tiles, offsets, see-through tiles and parallax as in the editor; large worlds, slopes and ledges, entities as objects.

**Better with GameMaker's own tilemap:** levels made in the room editor (it draws faster: 0.9 against 2.1 ms a frame on the Windows PC), and games that change thousands of tiles at a time, such as digging or falling sand.

## Speed

Measured on the Windows PC (VM build, vsync off), against GameMaker's own tilemap holding the same tiles. Each case is the middle of 9 runs after 2 to warm up; frames are the middle of three 2-second windows, taken in turns with the built-in tilemap. Lower is better.

| Case | GMLDtk | Built-in tilemap |
|---|---|---|
| Load + first draw, small level (44x18, 6 layers) | 26.3 ms | - |
| Load + first draw, large level (200x100) | 303.6 ms | - |
| Read 10,000 tiles | 34.7 ms | 3.14 ms |
| Change 1,000 tiles + draw once | 42.6 ms | 1.93 ms |
| One frame, camera moving over the large level | 2.06 ms | 0.87 ms |

A frame costs about 1.2 ms more than GameMaker's own tilemap on this PC. Reading one tile takes about 3.5 microseconds, eleven times `tilemap_get`: each layer keeps the topmost tile of every cell, made the first time a cell is asked about (16 ms for this level). Of the large level's load, GameMaker's `json_parse` of its 1.2 MB file takes about 170 ms and sorting the 20,000 tiles about 90 ms. GameMaker's rooms load with the game, so loading has no built-in number. Repeat it with `-bench` (`tools/windows/run_windows.ps1 -Bench`); the table is written to `gmldtk_bench.txt` in the save folder.

## How it compares

Checked on 20 December 2026. GameMaker's IDE can't open LDtk projects, and YoYo Games publishes no extension for them. From the community:

- **LDtkParser** by evolutionleo (MIT licence, last version May 2025) is the best known. It fills GameMaker's own layers and tilemaps, so tilesets and objects must exist in the project under matching names and sizes. It has live updating too. A good choice if you want GameMaker tilemaps.
- **LDtk-GM** by Hyomoto (MIT licence, last change 2023) also converts to GameMaker layers. It keeps only the top one of stacked tiles and doesn't know several worlds.
- Smaller ones: "LDtk to GMS2" by 1peck, "LDtk Native GML Loader" by rons0n, LDtk-to-GMS by Shynif.

GMLDtk needs nothing prepared in GameMaker, draws what LDtk draws (stacks, any offset, opacity of rules, parallax), brings its own collision with slopes, and streams large worlds.

## Support

GMLDtk is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

Free for any purpose, also in games you sell, with one line in the credits: "Uses GMLDtk by Kaguva Games". See [LICENSE](LICENSE).

GMLDtk isn't made or endorsed by Sébastien Benard and Deepnight Games, who make LDtk, or by YoYo Games. LDtk is a program of its own. No part of it is in here: see [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).
