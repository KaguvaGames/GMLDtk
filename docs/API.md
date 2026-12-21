# GMLDtk API

Written by `tools/make_api_docs.py` from the comments in the scripts; edit those, not this file.

Parameters in [brackets] can be left out.

## Projects, levels, entities, values and tiles

Script `GMLDtk`.

### ldtk_error

`ldtk_error()`

What went wrong last, or "" when nothing did. `ldtk_load` empties it at its start.

Returns `String`

### ldtk_load

`ldtk_load(file, [options])`

Loads a project of LDtk (.ldtk) with its pictures. Levels that LDtk saved to files of their own (.ldtkl) are read when they are first needed. Nothing is drawn or created yet.

- `file` (String) an included file, such as "levels/world.ldtk"
- `[options]` (Struct) `images`: a struct { "tiles.png": spr_tiles } or a function(path) that returns a sprite of your project (or undefined), to use sprites instead of picture files. LDtk's built-in icons have no file: give a sprite for "LdtkIcons"

Returns `Struct.LdtkProject` the project, or undefined: `ldtk_error` says why

### ldtk_load_text

`ldtk_load_text(text, folder, [options])`

The same from text that you already have, for example from a server.

- `text` (String) what a .ldtk file holds
- `folder` (String) where its pictures and levels are, with a slash at the end, or ""
- `[options]` (Struct) as in `ldtk_load`

Returns `Struct.LdtkProject` the project, or undefined

### ldtk_free

`ldtk_free(project)`

Frees a project: its vertex buffers, and its pictures when no other project uses them. Instances and layers that `ldtk_place` made go too. The struct can't be used afterwards.

- `project` (Struct.LdtkProject)

### struct LdtkProject

`LdtkProject()`

A project that `ldtk_load` made. Read its fields, and change them through the functions.

| Field | Starts as | |
|---|---|---|
| `file` | `""` | where it was loaded from |
| `folder` | `""` |  |
| `worlds` | `[]` | structs { name, iid, layout, levels }. Projects without several worlds have one |
| `levels` | `[]` | all LdtkLevels of all worlds |
| `tilesets` | `[]` | LdtkTilesets |
| `enums` | `{}` | by name: { name, tags, values }, each value { name, colour, tile } |
| `background` | `c_black` | the project's background colour |
| `toc` | `{}` | LDtk's table of contents: by entity name an array of { entity, level, x, y, width, height, fields } |
| `version` | `""` | of LDtk |
| `freed` | `false` |  |

### struct LdtkLevel

`LdtkLevel()`

A level. `x` and `y` are its place in the world; everything in it is measured from its own top left corner.

| Field | Starts as | |
|---|---|---|
| `name` | `""` | its identifier in LDtk |
| `iid` | `""` | its unique text number |
| `uid` | `0` |  |
| `project` | `undefined` |  |
| `world` | `undefined` | which of `project.worlds` |
| `x` | `0` | in the world, in pixels |
| `y` | `0` |  |
| `world_depth` | `0` | LDtk's depth: higher numbers lie above |
| `width` | `0` | in pixels |
| `height` | `0` |  |
| `background` | `c_black` | its background colour |
| `background_image` | `undefined` | { path, x, y, scale_x, scale_y, crop_x, crop_y, crop_width, crop_height, repeated } or undefined |
| `fields` | `{}` | its custom fields, see `ldtk_field` |
| `neighbours` | `[]` | { level, side }: side is "n", "s", "w", "e", "nw", ..., "<" and ">" for other depths, "o" where they overlap |
| `layers` | `[]` | LdtkLayers, from back to front |
| `entities` | `[]` | LdtkEntities of all layers, from back to front |
| `loaded` | `false` | false: LDtk saved it to a file of its own, which wasn't read yet |

### struct LdtkLayer

`LdtkLayer()`

A layer of a level.

| Field | Starts as | |
|---|---|---|
| `name` | `""` | its identifier in LDtk |
| `kind` | `""` | "IntGrid", "Tiles", "AutoLayer" or "Entities" |
| `iid` | `""` |  |
| `level` | `undefined` |  |
| `shown` | `true` | whether `ldtk_draw` draws it |
| `opacity` | `1` |  |
| `x` | `0` | its offset in the level, in pixels |
| `y` | `0` |  |
| `grid` | `0` | the size of a cell in pixels |
| `columns` | `0` |  |
| `rows` | `0` |  |
| `tileset` | `undefined` | the LdtkTileset of its tiles |
| `entities` | `[]` | its LdtkEntities |
| `parallax_x` | `0` | LDtk's parallax factors: 0 moves with the level |
| `parallax_y` | `0` |  |
| `parallax_scale` | `false` | whether parallax makes the layer smaller too |
| `values` | `[]` | the IntGrid values it can have: { value, name, colour, tile, group } |
| `clip` | `[0, 0, 0, 0]` | the part of the level it is drawn in: left, top, right, bottom |

### struct LdtkEntity

`LdtkEntity()`

An entity of a level.

| Field | Starts as | |
|---|---|---|
| `name` | `""` | its identifier in LDtk |
| `iid` | `""` |  |
| `layer` | `undefined` |  |
| `level` | `undefined` |  |
| `x` | `0` | where its pivot is, in the level. The layer's offset is counted already |
| `y` | `0` |  |
| `pivot_x` | `0` | 0 to 1 |
| `pivot_y` | `0` |  |
| `left` | `0` | its rectangle in the level |
| `top` | `0` |  |
| `width` | `0` |  |
| `height` | `0` |  |
| `grid_x` | `0` | the cell of its pivot |
| `grid_y` | `0` |  |
| `tags` | `[]` | its tags in LDtk |
| `colour` | `c_white` | as LDtk shows it |
| `tile` | `undefined` | its picture in LDtk: { tileset, x, y, width, height } or undefined |
| `fields` | `{}` | its custom fields, see `ldtk_field` |
| `shown` | `true` | whether `ldtk_draw_entities` draws it and an LdtkCollider sees it |
| `instance` | `noone` | the instance that `ldtk_spawn` made for it |

### struct LdtkTileset

`LdtkTileset()`

A tileset.

| Field | Starts as | |
|---|---|---|
| `name` | `""` |  |
| `uid` | `0` |  |
| `path` | `""` | of its picture |
| `grid` | `0` | the size of a tile |
| `spacing` | `0` |  |
| `padding` | `0` |  |
| `columns` | `0` |  |
| `rows` | `0` |  |
| `tags` | `[]` |  |
| `image` | `undefined` | image.sprite is the sprite |

### struct LdtkRef

`new LdtkRef(entity_iid, level_iid)`

What a field of the type "EntityRef" holds. `ldtk_entity(project, ref)` finds the entity.

| Field | Starts as | |
|---|---|---|
| `entity_iid` | `entity_iid` |  |
| `level_iid` | `level_iid` |  |

### ldtk_level_load

`ldtk_level_load(level)`

Reads a level that LDtk saved to a file of its own, if that hasn't happened yet. The other functions do it by themselves when they need the level; call this to choose the moment.

- `level` (Struct.LdtkLevel)

Returns `Bool` false when its file can't be read

### ldtk_level_unload

`ldtk_level_unload(level)`

Gives back a level's memory: its vertex buffers, and all its layers and entities when it has a file of its own. What `ldtk_place` made for it goes too. It is loaded or built again when it is needed, as LDtk saved it.

- `level` (Struct.LdtkLevel)

### ldtk_level

`ldtk_level(project, which)`

Finds a level, and reads its file when it has one of its own.

- `project` (Struct.LdtkProject)
- `which` (String|Real|Struct.LdtkLevel) its name, its iid, or its place in `project.levels`

Returns `Struct.LdtkLevel` or undefined

### ldtk_level_at

`ldtk_level_at(project, x, y, [world_depth], [world])`

The level at a point of the world.

- `project` (Struct.LdtkProject)
- `x` (Real)
- `y` (Real)
- `[world_depth]` (Real) only levels of this depth. undefined: the highest
- `[world]` (Real) the place in `project.worlds`

Returns `Struct.LdtkLevel` or undefined

### ldtk_layer

`ldtk_layer(level, which)`

Finds a layer of a level.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) its name, or its place in `level.layers`

Returns `Struct.LdtkLayer` or undefined

### ldtk_entity

`ldtk_entity(where, which)`

Finds an entity: the first one with this name, or the one with this iid, or the one an entity reference means.

- `where` (Struct.LdtkProject|Struct.LdtkLevel) the project or one level. In a project, levels in files of their own that weren't read yet are only looked into for a reference
- `which` (String|Struct.LdtkRef)

Returns `Struct.LdtkEntity` or undefined

### ldtk_entities

`ldtk_entities(level, [name], [which])`

All entities of a level with a name or a tag, or of a layer, or both.

- `level` (Struct.LdtkLevel)
- `[name]` (String) an entity's name or one of its tags. undefined: all
- `[which]` (String|Real|Struct.LdtkLayer) a layer. undefined: every layer

Returns `Array<Struct.LdtkEntity>`

### ldtk_entity_at

`ldtk_entity_at(level, x, y, [name])`

The topmost entity whose rectangle holds a point of the level.

- `level` (Struct.LdtkLevel)
- `x` (Real)
- `y` (Real)
- `[name]` (String) only entities with this name or tag

Returns `Struct.LdtkEntity` or undefined

### ldtk_field

`ldtk_field(thing, name, [normal])`

A custom field. Numbers, booleans and text come as such, an enum value as its name, a colour as a GameMaker colour, a file as its path from the game's folder, a point as { x, y, cell_x, cell_y } in the level, a tile as { tileset, x, y, width, height }, an entity reference as an LdtkRef for `ldtk_entity`, and an array as an array of these.

- `thing` (Struct) a level or an entity
- `name` (String)
- `[normal]` (Any) what comes back when it isn't there or is empty (null). Without it: undefined

Returns `Any`

### ldtk_int_get

`ldtk_int_get(level, which, cell_x, cell_y)`

The IntGrid value of a cell. 0: empty, or outside.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `cell_x` (Real) whole numbers
- `cell_y` (Real)

Returns `Real`

### ldtk_int_set

`ldtk_int_set(level, which, cell_x, cell_y, value)`

Changes an IntGrid value, for your rules and for an LdtkCollider. The rules that make tiles from values run in LDtk, not in the game: change the tiles with `ldtk_tile_set`.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `cell_x` (Real)
- `cell_y` (Real)
- `value` (Real|String) a number, or the name that a value has in LDtk

Returns `Bool` false when there is no such cell or value

### ldtk_int_at

`ldtk_int_at(level, which, x, y)`

The IntGrid value at a point of the level in pixels. The layer's offset counts, parallax doesn't.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `x` (Real)
- `y` (Real)

Returns `Real`

### ldtk_int_name

`ldtk_int_name(level, which, value)`

The name that a value has in LDtk.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `value` (Real)

Returns `String` "" for 0 and for values without a name

### ldtk_to_cell

`ldtk_to_cell(level, which, x, y)`

The cell of a layer at a point of the level.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `x` (Real)
- `y` (Real)

Returns `Struct` { x, y } in whole numbers, also outside the level

### ldtk_to_pixel

`ldtk_to_pixel(level, which, cell_x, cell_y)`

The middle of a layer's cell in pixels.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `cell_x` (Real)
- `cell_y` (Real)

Returns `Struct` { x, y }

### ldtk_tiles

`ldtk_tiles(level, which, cell_x, cell_y)`

The tiles in a cell, from bottom to top: LDtk can stack several.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `cell_x` (Real) whole numbers
- `cell_y` (Real)

Returns `Array<Struct>` each { tile_id, flip_x, flip_y, opacity }. Empty when there is none

### ldtk_tile_get

`ldtk_tile_get(level, which, cell_x, cell_y)`

The number of the topmost tile in a cell, as `tile_id` in LDtk's tileset.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) the layer
- `cell_x` (Real)
- `cell_y` (Real)

Returns `Real` -1: none

### ldtk_tile_set

`ldtk_tile_set(level, which, cell_x, cell_y, tile_id, [flip_x], [flip_y], [opacity], [stack])`

Puts a tile into a cell, in place of all that were there. Only the tiles around it are built again.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer) a layer with a tileset
- `cell_x` (Real)
- `cell_y` (Real)
- `tile_id` (Real) its number in the tileset, or -1 to empty the cell
- `[flip_x]` (Bool)
- `[flip_y]` (Bool)
- `[opacity]` (Real)
- `[stack]` (Bool) true: keeps the tiles that are there and puts it on top

Returns `Bool` false when there is no such cell or tileset

### ldtk_tile_info

`ldtk_tile_info(tileset, tile_id)`

What LDtk knows about a tile: { tileset, tile_id, x, y, width, height, enums, data }. `enums`: the names of the enum values it is tagged with. `data`: its custom data, a text.

- `tileset` (Struct.LdtkTileset) for example `layer.tileset`
- `tile_id` (Real)

Returns `Struct` or undefined for -1

### ldtk_changed

`ldtk_changed(project, [seconds])`

For development: whether the project's file was saved again since it was loaded. Then free it, load it once more and go on playing. To watch the file in your project's folder, switch on "Disable file system sandbox" and load it with its full path.

- `project` (Struct.LdtkProject)
- `[seconds]` (Real) looks at the file only this often. Always false in browsers

Returns `Bool`

## Drawing and worlds

Script `GMLDtk_draw`.

### ldtk_ready

`ldtk_ready(project)`

Whether all pictures of a project have arrived. In browsers they come some time after `ldtk_load`, and levels are drawn once they are there; everywhere else this is true at once. A picture that can't be read counts as arrived.

- `project` (Struct.LdtkProject)

Returns `Bool`

### ldtk_draw

`ldtk_draw(level, [x], [y])`

Draws a level in a Draw event: its background and its tile layers from back to front, only what the camera sees. Entities are yours: see `ldtk_spawn` and `ldtk_draw_entities`. Layers with parallax move against the others as in LDtk, inside the level.

- `level` (Struct.LdtkLevel)
- `[x]` (Real) where the level's corner (0, 0) lies in the room. Give `level.x` and `level.y` to put it where it lies in LDtk's world
- `[y]` (Real)

Returns `Real` how many drawing steps (vertex buffers) it took

### ldtk_draw_layer

`ldtk_draw_layer(level, which, [x], [y])`

Draws one tile layer, even if it is hidden in LDtk. So your own drawing can go between the layers.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer)
- `[x]` (Real)
- `[y]` (Real)

Returns `Real` how many drawing steps it took

### ldtk_draw_background

`ldtk_draw_background(level, [x], [y])`

Draws a level's background colour and picture. `ldtk_draw` does it by itself.

- `level` (Struct.LdtkLevel)
- `[x]` (Real)
- `[y]` (Real)

### ldtk_draw_tile

`ldtk_draw_tile(tile, x, y, [width], [height], [opacity])`

Draws a picture from a tileset: the `tile` of an entity, of an enum value or of a field, or what `ldtk_tile_info` gives.

- `tile` (Struct) { tileset, x, y, width, height }
- `x` (Real) its left edge
- `y` (Real) its top edge
- `[width]` (Real) stretches it. Without it: as large as it is
- `[height]` (Real)
- `[opacity]` (Real)

### ldtk_draw_entities

`ldtk_draw_entities(level, [which], [x], [y])`

Draws entities the way LDtk shows them, with their pictures or as coloured shapes: good until the game has objects for them. Entities that have an instance are left out.

- `level` (Struct.LdtkLevel)
- `[which]` (String|Real|Struct.LdtkLayer) a layer. undefined: all
- `[x]` (Real)
- `[y]` (Real)

### ldtk_draw_entity

`ldtk_draw_entity(entity, x, y)`

Draws one entity the way LDtk shows it.

- `entity` (Struct.LdtkEntity)
- `x` (Real) its left edge
- `y` (Real) its top edge

### ldtk_draw_ints

`ldtk_draw_ints(level, which, [x], [y], [opacity])`

Draws the values of an IntGrid layer in their colours, to look at them while you build the game.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer)
- `[x]` (Real)
- `[y]` (Real)
- `[opacity]` (Real)

### ldtk_world_update

`ldtk_world_update(project, x, y, width, height, [margin], [world_depth], [world])`

Loads the levels that touch a rectangle of the world (the camera's, say), and unloads those that are far from it, so that large worlds saved as separate level files don't stay in memory. Call it every step or now and then: at most one level is read per call, the nearest first.

- `project` (Struct.LdtkProject)
- `x` (Real)
- `y` (Real)
- `width` (Real)
- `height` (Real)
- `[margin]` (Real) how much further around to load, in pixels. Levels are unloaded at twice that distance
- `[world_depth]` (Real) only levels of this depth. undefined: all
- `[world]` (Real) the place in `project.worlds`

Returns `Struct.LdtkLevel` the level that came into reach in this call, or undefined. Use it to spawn its entities

### ldtk_world_draw

`ldtk_world_draw(project, [world_depth], [world])`

Draws all levels of a world that are loaded and in view, each at its place in the world.

- `project` (Struct.LdtkProject)
- `[world_depth]` (Real) only levels of this depth. undefined: all, the highest last
- `[world]` (Real) the place in `project.worlds`

Returns `Real` how many drawing steps it took

## GameMaker layers and instances

Script `GMLDtk_place`.

### ldtk_place

`ldtk_place(level, [options])`

Puts a level into the current room: a GameMaker layer for each of its layers, which draws it, and instances for its entities (see `ldtk_spawn`) on the layer of their entity layer. Without this function you call `ldtk_draw` yourself.

- `level` (Struct.LdtkLevel)
- `[options]` (Struct) `x`, `y`: where the level goes in the room, (0, 0) if not given. `depth`: of its backmost layer, 90 if not given. `step`: how much nearer each layer is than the one before, 1 if not given. `spawn`: false makes no instances. The options of `ldtk_spawn` too

Returns `Array<Id.Instance>` the instances that were made for entities

### ldtk_place_layer

`ldtk_place_layer(level, which)`

The GameMaker layer that `ldtk_place` made for a layer of the level: to create your own instances on it, for example.

- `level` (Struct.LdtkLevel)
- `which` (String|Real|Struct.LdtkLayer)

Returns `Id.Layer` -1 when there is none

### ldtk_spawn

`ldtk_spawn(level, [options])`

Creates an instance for each entity of the level that has a GameMaker object: the one `objects` names for it, or else the one that is called like the entity. The instance's variables are set from the entity's fields before its Create event runs, and `ldtk` holds the LdtkEntity. Its sprite covers the entity's rectangle, whatever the sprite's origin is. An entity reference holds the other entity's instance, or noone until that one is spawned, also from another level. When all of the level are made, a method `on_ldtk_ready` of each instance is called.

- `level` (Struct.LdtkLevel)
- `[options]` (Struct) `objects`: { "Coin": obj_coin, ... }, by the names or tags of entities, or a function(entity) that returns a GameMaker object, or undefined for none. `same_name`: false switches the second way off. `scale`: false keeps the size of the sprites and puts their origin on the entity's pivot. `x`, `y`: where the level lies. `layer`: the GameMaker layer (or its name) to create them on; else the ones of `ldtk_place`, or a new one at `depth`

Returns `Array<Id.Instance>`

## What is solid

Script `GMLDtk_solid`.

### struct LdtkCollider

`new LdtkCollider(project, options = {})`

What is solid. It works in the pixels of the world, across the borders of levels, or with `level` in the pixels of that level. Values and tiles are looked up when they are needed, so `ldtk_int_set` and `ldtk_tile_set` count at once. Levels in files of their own are read when something comes near them. Layer offsets count, parallax doesn't.

- `project` (Struct.LdtkProject)
- `[options]` (Struct) `solid`: an array with IntGrid values that fill their cell, by number, name or group name; without it all but 0. `one_way`: values that only hold what comes from above. `shapes`: other shapes for values, a struct { "slope": [0, 1, 1, 0, 1, 1] } with corners x, y, x, y, ... from 0 to 1 in the cell. `layers`: names of the IntGrid layers to look at; without it all. `tiles`: names of enum values: tiles tagged with them in LDtk are solid too, on every tile layer. `entities`: names or tags of entities whose rectangle is solid while their `shown` is true. `level`: only this level. `world`: the place in `project.worlds`. `world_depth`: only levels of this depth, 0 if not given

| Field | Starts as | |
|---|---|---|
| `project` | `project` |  |
| `level` | `options[$ "level"]` |  |
| `world` | `options[$ "world"] ?? 0` |  |
| `world_depth` | `options[$ "world_depth"] ?? 0` |  |

### LdtkCollider.point

`point(x, y)`

What is solid at a point: { level, layer, cell_x, cell_y, value, tile_id, entity }, or undefined.

### LdtkCollider.rectangle

`rectangle(x, y, width, height)`

What solid thing a rectangle overlaps, or undefined. Lying against it doesn't count.

### LdtkCollider.circle

`circle(x, y, radius)`

What solid thing a circle overlaps, or undefined.

### LdtkCollider.ray

`ray(x1, y1, x2, y2)`

The first solid thing on a line: { x, y, distance, normal_x, normal_y, what }, or undefined. A line that starts inside something hits it at once.

### LdtkCollider.move

`move(x, y, width, height, move_x, move_y, [stick])`

Moves a box through the levels and stops or slides it along what is solid, however fast it is.

- `x` (Real) its left edge
- `y` (Real) its top edge
- `width` (Real)
- `height` (Real)
- `move_x` (Real) how far it wants to go
- `move_y` (Real)
- `[stick]` (Real) undefined: seen from above, the box slides along every wall. A number: seen from the side; floors and slopes carry the box without letting it slide down, and it follows a floor that goes down by up to this many pixels. Give a few pixels while it stands on the floor, and 0 in the air

Returns `Struct` { x, y, on_floor, on_ceiling, on_wall, normal_x, normal_y, what }: the new place, what was touched and the direction in which that pushes
