# From LDtk to GameMaker

## 1. Add GMLDtk to your project

Copy these from `source/GMLDtk_gml` into your project:

- the scripts `GMLDtk`, `GMLDtk_read`, `GMLDtk_draw`, `GMLDtk_solid`, `GMLDtk_place`
- the object `obj_ldtk_layer` (only `ldtk_place` uses it)
- the shader `shd_ldtk`

Everything that starts with `scr_`, `spr_` or `obj_` otherwise belongs to the demo and the self-test.

## 2. Put the project into Included Files

Save the `.ldtk` file and its tileset pictures in one folder and add that folder to **Included Files**, for example as `levels/`. Keep the files where they are in relation to each other. If you switched on *Save levels to separate files* in LDtk, the folder with the `.ldtkl` files belongs there too.

LDtk's other export options (*Super Simple Export*, PNG layers, Tiled files) aren't needed. *Minify JSON* makes the file smaller and loads the same.

**Names of files:** phones and Linux tell `Trees.png` from `trees.png`. Use only small letters and no spaces in the names of the project and its pictures. Files of single levels have the names of the levels: GMLDtk also finds them when GameMaker has written them with small letters.

## 3. Load and draw it

```gml
// Create
project = ldtk_load("levels/hills.ldtk");
if (project == undefined) show_message(ldtk_error());
level = ldtk_level(project, "Meadow");

// Draw
ldtk_draw(level);

// Clean Up
ldtk_free(project);
```

`ldtk_draw` draws the level's background and tiles, as much as the current camera sees. Its corner is at (0, 0) of the room; give `x` and `y` to put it elsewhere.

For pixel art, switch off **Interpolate colours between pixels** (or call `gpu_set_texfilter(false)`), and move the camera in whole screen pixels.

In a browser, pictures arrive a moment after `ldtk_load`. The level appears by itself then; `ldtk_ready(project)` tells when.

Your own drawing can go between the layers:

```gml
ldtk_draw_background(level);
ldtk_draw_layer(level, "Ground");
with (obj_player) draw_self();
ldtk_draw_layer(level, "Leaves");
```

## 4. Entities become instances

`ldtk_spawn(level)` makes an instance for each entity that has the name of an object of your project, such as `obj_coin`. Its fields become variables *before* its Create event runs:

```gml
// Create event of obj_coin
if (!variable_instance_exists(id, "worth")) worth = 1;   // the field "worth" in LDtk
```

With names of your own, also by tag:

```gml
ldtk_spawn(level, { objects: { "Coin": obj_coin, "Enemy": obj_enemy } });
```

- `ldtk` in the instance is its entity: `ldtk.width`, `ldtk.iid`, `ldtk_field(ldtk, "path", [])`.
- The sprite is stretched over the entity's rectangle. `scale: false` keeps its size and puts its origin on the entity's pivot.
- A field of the type *Entity ref* holds the other entity's instance, once it exists, also when that is in another level. Give an instance a method `on_ldtk_ready`: it is called when all of the level are made.
- `ldtk.iid` is a good key for a save file: "this coin is taken".

Entities without an instance are still useful:

```gml
var start = ldtk_entity(level, "Start");
var enemies = ldtk_entities(level, "Enemy");             // by name or tag
var door = ldtk_entity_at(level, mouse_x, mouse_y, "Door");
var other_door = ldtk_entity(project, ldtk_field(door, "target"));   // in any level
```

Until the game has objects for everything, `ldtk_draw_entities(level)` shows them as LDtk does.

## 5. Let GameMaker's layers draw it

```gml
// Create, in place of the Draw event
ldtk_place(level, { depth: 100, step: 10, objects: { "Coin": obj_coin } });
```

This makes a GameMaker layer for each layer of the level, 10 apart in depth. `ldtk_place_layer(level, "Leaves")` gives the layer of one of them.

## 6. Walls, floors and slopes from IntGrid values

```gml
// Create
walls = new LdtkCollider(project, {
    level: level,                 // or leave it out: then everything is in the pixels of the world, across all levels
    solid: ["stone", "earth"],    // by name, number or the name of a group. Without it: every value
    one_way: ["ledge"],           // only holds what comes from above
    shapes: { slope_up: [0, 1,  1, 0,  1, 1] },   // corners in the cell, from 0 to 1
    entities: ["solid"]           // entities with this name or tag are solid too
});

// Step, seen from above
var r = walls.move(bbox_left, bbox_top, 12, 8, dx, dy);
x += r.x - bbox_left;
y += r.y - bbox_top;
```

Seen from the side, give `move` a last number. The box then stands on slopes and follows them down:

```gml
vy += 0.4;
var r = walls.move(x - 6, y - 16, 12, 16, vx, vy, on_floor ? 4 : 0);
x = r.x + 6;
y = r.y + 16;
on_floor = r.on_floor && vy >= 0;
if (on_floor || (r.on_ceiling && vy < 0)) vy = 0;
```

`r.what` says what it was: `{ level, layer, cell_x, cell_y, value, tile_id, entity }`. There are also `point`, `rectangle`, `circle` and `ray`. No IntGrid? Tag tiles with an enum in LDtk's tileset panel and use `tiles: ["Solid"]`.

A platform that moves: change `left` and `top` (and `x` and `y`) of its entity, and the collider sees it there. The demo shows how it carries the player.

## 7. Values and tiles while playing

```gml
var cell = ldtk_to_cell(level, "Ground", mouse_x, mouse_y);
if (ldtk_int_name(level, "Ground", ldtk_int_get(level, "Ground", cell.x, cell.y)) == "earth") {
    ldtk_int_set(level, "Ground", cell.x, cell.y, 0);     // not solid any more
    ldtk_tile_set(level, "Ground", cell.x, cell.y, -1);   // and not drawn any more
}
```

LDtk's auto-layer rules run in the editor and their result is in the file. They don't run in the game: after `ldtk_int_set`, change the tiles yourself.

## 8. A large world

```gml
// Step
var came = ldtk_world_update(project, camera_x, camera_y, 640, 360, 200);
if (came != undefined) ldtk_spawn(came, { x: came.x, y: came.y });

// Draw
ldtk_world_draw(project);
```

At most one level is read per step, the nearest first; levels far away give their memory back. That saves most when LDtk writes the levels to separate files. A level that comes back is as LDtk saved it, so remember what was taken (see `iid` above). `ldtk_level_at(project, x, y)` says in which level a point is; `level.neighbours` lists what is next to it.

Levels in *linear* worlds (horizontal, vertical) have no place in LDtk. GMLDtk puts them one after the other, touching.

## 9. See changes at once

While you build the game on a computer, switch on **Disable file system sandbox** in the options of Windows, macOS or Linux and load the file from your project's folder:

```gml
if (ldtk_changed(project, 1)) {
    ldtk_free(project);
    project = ldtk_load(file);
}
```

Save in LDtk, and the running game shows it. With separate level files, the `.ldtk` file itself is watched.

## Good to know

- **Speed:** the tiles of each layer lie in blocks on the graphics card, one drawing step per block and tileset.
- **LDtk's built-in icons** (*Internal icons*) aren't a file that comes with your project. Give a sprite for them: `ldtk_load(file, { images: { "LdtkIcons": spr_icons } })`.
- **Parallax** follows the editor, inside the level's rectangle.
- **Aseprite files** as tilesets: GameMaker can't read them. Export a PNG and use that in LDtk.
- **Not used:** fields only for the editor, such as how a field is shown; and the text of a level's *Table of contents* beyond `project.toc`.
