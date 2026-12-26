// GMLDtk: loads the projects of the level editor LDtk (.ldtk, .ldtkl) while the game runs. By Kaguva Games.
// Not made or endorsed by the maker of LDtk or by YoYo Games.
// Start with ldtk_load and ldtk_draw. The guide is docs/GUIDE.md.

#macro LDTK_VERSION "1.0.1"
#macro __LDTK_BLOCK 16
#macro __LDTK_CHUNK 1024

/// @ignore Pictures that are loaded, by path, and the last error.
function __ldtk_global() {
    static g = { images: {}, leaving: [], error: "", quiet: false };
    return g;
}

/// @ignore Keeps an error and writes it to the output window.
function __ldtk_fail(text) {
    var g = __ldtk_global();
    g.error = text;
    if (!g.quiet) show_debug_message("GMLDtk: " + text);
}

/// @func ldtk_error()
/// @desc What went wrong last, or "" when nothing did. `ldtk_load` empties it at its start.
/// @returns {String}
function ldtk_error() {
    return __ldtk_global().error;
}

// ---- loading --------------------------------------------------------------------------------------

/// @func ldtk_load(file, [options])
/// @desc Loads a project of LDtk (.ldtk) with its pictures. Levels that LDtk saved to files of their own (.ldtkl) are read when they are
/// first needed. Nothing is drawn or created yet.
/// @param {String} file an included file, such as "levels/world.ldtk"
/// @param {Struct} [options] `images`: a struct { "tiles.png": spr_tiles } or a function(path) that returns a sprite of your project
/// (or undefined), to use sprites instead of picture files. LDtk's built-in icons have no file: give a sprite for "LdtkIcons"
/// @returns {Struct.LdtkProject} the project, or undefined: `ldtk_error` says why
function ldtk_load(file, options = {}) {
    __ldtk_global().error = "";
    var t = __ldtk_text(file);
    if (t == undefined) {
        __ldtk_fail("can't read " + file);
        return undefined;
    }
    return __ldtk_build(t, file, __ldtk_folder(file), options);
}

/// @func ldtk_load_text(text, folder, [options])
/// @desc The same from text that you already have, for example from a server.
/// @param {String} text what a .ldtk file holds
/// @param {String} folder where its pictures and levels are, with a slash at the end, or ""
/// @param {Struct} [options] as in `ldtk_load`
/// @returns {Struct.LdtkProject} the project, or undefined
function ldtk_load_text(text, folder, options = {}) {
    __ldtk_global().error = "";
    return __ldtk_build(text, "", folder, options);
}

/// @func ldtk_free(project)
/// @desc Frees a project: its vertex buffers, and its pictures when no other project uses them. Instances and layers that `ldtk_place`
/// made go too. The struct can't be used afterwards.
/// @param {Struct.LdtkProject} project
function ldtk_free(project) {
    if (project == undefined) return;
    if (project.freed) return;
    var i;
    for (i = 0; i < array_length(project.levels); i++) {
        __ldtk_unplace(project.levels[i]);
        __ldtk_level_drop(project.levels[i]);
    }
    project.freed = true;
    for (i = 0; i < array_length(project.__images); i++) __ldtk_image_release(project.__images[i]);
    project.__images = [];
}

/// A project that `ldtk_load` made. Read its fields, and change them through the functions.
function LdtkProject() constructor {
    file = "";                 // where it was loaded from
    folder = "";
    worlds = [];               // structs { name, iid, layout, levels }. Projects without several worlds have one
    levels = [];               // all LdtkLevels of all worlds
    tilesets = [];             // LdtkTilesets
    enums = {};                // by name: { name, tags, values }, each value { name, colour, tile }
    background = c_black;      // the project's background colour
    toc = {};                  // LDtk's table of contents: by entity name an array of { entity, level, x, y, width, height, fields }
    version = "";              // of LDtk
    freed = false;
    __layer_defs = {};
    __entity_defs = {};
    __sets = {};
    __by_iid = {};
    __images = [];
    __options = {};
    __external = false;
    __wait = undefined;
    __watch = undefined;
    __refs = [];
}

/// A level. `x` and `y` are its place in the world; everything in it is measured from its own top left corner.
function LdtkLevel() constructor {
    name = "";                 // its identifier in LDtk
    iid = "";                  // its unique text number
    uid = 0;
    project = undefined;
    world = undefined;         // which of `project.worlds`
    x = 0;                     // in the world, in pixels
    y = 0;
    world_depth = 0;           // LDtk's depth: higher numbers lie above
    width = 0;                 // in pixels
    height = 0;
    background = c_black;      // its background colour
    background_image = undefined; // { path, x, y, scale_x, scale_y, crop_x, crop_y, crop_width, crop_height, repeated } or undefined
    fields = {};               // its custom fields, see `ldtk_field`
    neighbours = [];           // { level, side }: side is "n", "s", "w", "e", "nw", ..., "<" and ">" for other depths, "o" where they overlap
    layers = [];               // LdtkLayers, from back to front
    entities = [];             // LdtkEntities of all layers, from back to front
    loaded = false;            // false: LDtk saved it to a file of its own, which wasn't read yet
    __raw = undefined;
    __path = "";
    __near = [];
    __image = undefined;
    __back = undefined;
    __placed = undefined;
    __active = false;
}

/// A layer of a level.
function LdtkLayer() constructor {
    name = "";                 // its identifier in LDtk
    kind = "";                 // "IntGrid", "Tiles", "AutoLayer" or "Entities"
    iid = "";
    level = undefined;
    shown = true;              // whether `ldtk_draw` draws it
    opacity = 1;
    x = 0;                     // its offset in the level, in pixels
    y = 0;
    grid = 0;                  // the size of a cell in pixels
    columns = 0;
    rows = 0;
    tileset = undefined;       // the LdtkTileset of its tiles
    entities = [];             // its LdtkEntities
    parallax_x = 0;            // LDtk's parallax factors: 0 moves with the level
    parallax_y = 0;
    parallax_scale = false;    // whether parallax makes the layer smaller too
    values = [];               // the IntGrid values it can have: { value, name, colour, tile, group }
    clip = [0, 0, 0, 0];       // the part of the level it is drawn in: left, top, right, bottom
    __ints = undefined;
    __tiles = undefined;
    __blocks = undefined;
    __top = undefined;         // for each cell its topmost tile, or -1; made on the first question about one cell
    __many = undefined;        // for each cell how many tiles it has
    __flat = true;
    __across = 1;
    __pivot_x = 0;
    __pivot_y = 0;
}

/// An entity of a level.
function LdtkEntity() constructor {
    name = "";                 // its identifier in LDtk
    iid = "";
    layer = undefined;
    level = undefined;
    x = 0;                     // where its pivot is, in the level. The layer's offset is counted already
    y = 0;
    pivot_x = 0;               // 0 to 1
    pivot_y = 0;
    left = 0;                  // its rectangle in the level
    top = 0;
    width = 0;
    height = 0;
    grid_x = 0;                // the cell of its pivot
    grid_y = 0;
    tags = [];                 // its tags in LDtk
    colour = c_white;          // as LDtk shows it
    tile = undefined;          // its picture in LDtk: { tileset, x, y, width, height } or undefined
    fields = {};               // its custom fields, see `ldtk_field`
    shown = true;              // whether `ldtk_draw_entities` draws it and an LdtkCollider sees it
    instance = noone;          // the instance that `ldtk_spawn` made for it
    __def = undefined;
}

/// A tileset.
function LdtkTileset() constructor {
    name = "";
    uid = 0;
    path = "";                 // of its picture
    grid = 0;                  // the size of a tile
    spacing = 0;
    padding = 0;
    columns = 0;
    rows = 0;
    tags = [];
    image = undefined;         // image.sprite is the sprite
    __data = {};
    __tags = {};
}

/// What a field of the type "EntityRef" holds. `ldtk_entity(project, ref)` finds the entity.
function LdtkRef(entity_iid, level_iid) constructor {
    self.entity_iid = entity_iid;
    self.level_iid = level_iid;
}

/// @ignore
function __ldtk_build(text, file, folder, options) {
    var root = __ldtk_json(text), p, defs, list, i, j, s, v, w, l, worlds, names, what = file == "" ? "the text" : file;
    if (root == undefined) {
        __ldtk_fail(what + " is damaged JSON");
        return undefined;
    }
    defs = root[$ "defs"];
    if (!is_struct(defs) || (!is_array(root[$ "levels"]) && !is_array(root[$ "worlds"]))) {
        __ldtk_fail(what + " is not a project of LDtk");
        return undefined;
    }
    if (floor(__ldtk_real(string_split(__ldtk_str(root, "jsonVersion", "0"), ".")[0])) < 1) {
        __ldtk_fail(what + " was saved by an LDtk older than 1.0: save it again with a newer one");
        return undefined;
    }
    p = new LdtkProject();
    p.file = file;
    p.folder = folder;
    p.__options = options;
    p.version = __ldtk_str(root, "jsonVersion");
    p.background = __ldtk_colour(root[$ "bgColor"], c_black);
    p.__external = __ldtk_bool(root, "externalLevels");
    // tilesets
    list = __ldtk_arr(defs, "tilesets");
    for (i = 0; i < array_length(list); i++) __ldtk_tileset(p, list[i]);
    // enums
    for (j = 0; j < 2; j++) {
        list = __ldtk_arr(defs, j == 0 ? "enums" : "externalEnums");
        for (i = 0; i < array_length(list); i++) {
            s = { name: __ldtk_str(list[i], "identifier"), tags: __ldtk_arr(list[i], "tags"), values: [] };
            v = __ldtk_arr(list[i], "values");
            for (w = 0; w < array_length(v); w++) {
                l = __ldtk_num(v[w], "color");
                array_push(s.values, { name: __ldtk_str(v[w], "id"), colour: make_colour_rgb(floor(l / 65536) mod 256, floor(l / 256) mod 256, l mod 256), tile: __ldtk_tile_rect(p, v[w][$ "tileRect"]) });
            }
            if (s.name != "") p.enums[$ s.name] = s;
        }
    }
    // what layers and entities have in common
    list = __ldtk_arr(defs, "layers");
    for (i = 0; i < array_length(list); i++) {
        s = list[i];
        v = [];
        names = {};
        l = __ldtk_arr(s, "intGridValuesGroups");
        for (j = 0; j < array_length(l); j++) names[$ string(__ldtk_num(l[j], "uid"))] = __ldtk_str(l[j], "identifier");
        l = __ldtk_arr(s, "intGridValues");
        for (j = 0; j < array_length(l); j++) array_push(v, { value: __ldtk_num(l[j], "value"), name: __ldtk_str(l[j], "identifier"), colour: __ldtk_colour(l[j][$ "color"], c_white), tile: __ldtk_tile_rect(p, l[j][$ "tile"]), group: names[$ string(__ldtk_num(l[j], "groupUid"))] ?? "" });
        p.__layer_defs[$ string(__ldtk_num(s, "uid"))] = { values: v, parallax_x: __ldtk_num(s, "parallaxFactorX"), parallax_y: __ldtk_num(s, "parallaxFactorY"), parallax_scale: __ldtk_bool(s, "parallaxScaling"), pivot_x: __ldtk_num(s, "tilePivotX"), pivot_y: __ldtk_num(s, "tilePivotY") };
    }
    list = __ldtk_arr(defs, "entities");
    for (i = 0; i < array_length(list); i++) {
        s = list[i];
        p.__entity_defs[$ string(__ldtk_num(s, "uid"))] = { render: __ldtk_str(s, "renderMode", "Rectangle"), tile_mode: __ldtk_str(s, "tileRenderMode", "FitInside"), hollow: __ldtk_bool(s, "hollow"), fill: __ldtk_num(s, "fillOpacity", 1), line: __ldtk_num(s, "lineOpacity", 1), tile_opacity: __ldtk_num(s, "tileOpacity", 1), borders: __ldtk_arr(s, "nineSliceBorders") };
    }
    // the levels
    worlds = __ldtk_arr(root, "worlds");
    if (array_length(worlds) == 0) worlds = [root];
    for (i = 0; i < array_length(worlds); i++) {
        w = { name: __ldtk_str(worlds[i], "identifier"), iid: __ldtk_str(worlds[i], "iid"), layout: __ldtk_str(worlds[i], "worldLayout"), levels: [] };
        array_push(p.worlds, w);
        list = __ldtk_arr(worlds[i], "levels");
        v = 0;
        for (j = 0; j < array_length(list); j++) {
            l = __ldtk_level(p, w, list[j]);
            // levels in a line have no place of their own in the file
            if (w.layout == "LinearHorizontal") {
                l.x = v;
                l.y = 0;
                v += l.width;
            }
            else if (w.layout == "LinearVertical") {
                l.x = 0;
                l.y = v;
                v += l.height;
            }
        }
    }
    for (i = 0; i < array_length(p.levels); i++) {
        l = p.levels[i];
        for (j = 0; j < array_length(l.__near); j++) {
            v = p.__by_iid[$ __ldtk_str(l.__near[j], "levelIid")];
            if (!is_undefined(v)) array_push(l.neighbours, { level: v, side: __ldtk_str(l.__near[j], "dir") });
        }
        l.__near = [];
    }
    __ldtk_toc(p, __ldtk_arr(root, "toc"));
    return p;
}

/// @ignore
function __ldtk_tileset(p, s) {
    var t = new LdtkTileset(), i, j, list, ids, k;
    t.name = __ldtk_str(s, "identifier");
    t.uid = __ldtk_num(s, "uid");
    t.grid = __ldtk_num(s, "tileGridSize");
    t.spacing = __ldtk_num(s, "spacing");
    t.padding = __ldtk_num(s, "padding");
    t.columns = __ldtk_num(s, "__cWid");
    t.rows = __ldtk_num(s, "__cHei");
    t.tags = __ldtk_arr(s, "tags");
    k = __ldtk_str(s, "embedAtlas");
    t.path = __ldtk_str(s, "relPath");
    if (t.path != "") t.path = __ldtk_path(p.folder, t.path);
    if (t.path != "" || k != "") t.image = __ldtk_image(p, t.path != "" ? t.path : k, __ldtk_str(s, "relPath", k), k != "", __ldtk_num(s, "pxWid"), __ldtk_num(s, "pxHei"));
    list = __ldtk_arr(s, "customData");
    for (i = 0; i < array_length(list); i++) t.__data[$ string(__ldtk_num(list[i], "tileId"))] = __ldtk_str(list[i], "data");
    list = __ldtk_arr(s, "enumTags");
    for (i = 0; i < array_length(list); i++) {
        ids = __ldtk_arr(list[i], "tileIds");
        for (j = 0; j < array_length(ids); j++) {
            k = string(ids[j]);
            if (is_undefined(t.__tags[$ k])) t.__tags[$ k] = [];
            array_push(t.__tags[$ k], __ldtk_str(list[i], "enumValueId"));
        }
    }
    array_push(p.tilesets, t);
    p.__sets[$ string(t.uid)] = t;
}

/// @ignore { tilesetUid, x, y, w, h } into { tileset, x, y, width, height }.
function __ldtk_tile_rect(p, s) {
    if (!is_struct(s)) return undefined;
    var t = p.__sets[$ string(__ldtk_num(s, "tilesetUid"))];
    if (is_undefined(t)) return undefined;
    return { tileset: t, x: __ldtk_num(s, "x"), y: __ldtk_num(s, "y"), width: __ldtk_num(s, "w"), height: __ldtk_num(s, "h") };
}

/// @ignore
function __ldtk_level(p, w, s) {
    var l = new LdtkLevel(), v, path;
    l.project = p;
    l.world = w;
    l.name = __ldtk_str(s, "identifier");
    l.iid = __ldtk_str(s, "iid");
    l.uid = __ldtk_num(s, "uid");
    l.x = __ldtk_num(s, "worldX");
    l.y = __ldtk_num(s, "worldY");
    l.world_depth = __ldtk_num(s, "worldDepth");
    l.width = __ldtk_num(s, "pxWid");
    l.height = __ldtk_num(s, "pxHei");
    l.background = __ldtk_colour(s[$ "__bgColor"], p.background);
    l.fields = __ldtk_fields(p, s, undefined, l);
    l.__near = __ldtk_arr(s, "__neighbours");
    path = __ldtk_str(s, "bgRelPath");
    if (path != "") {
        v = s[$ "__bgPos"];
        l.background_image = { path: __ldtk_path(p.folder, path), x: 0, y: 0, scale_x: 1, scale_y: 1, crop_x: 0, crop_y: 0, crop_width: 0, crop_height: 0, repeated: __ldtk_str(s, "bgPos") == "Repeat", pivot_x: __ldtk_num(s, "bgPivotX"), pivot_y: __ldtk_num(s, "bgPivotY") };
        if (is_struct(v)) {
            path = __ldtk_arr(v, "topLeftPx");
            if (array_length(path) == 2) { l.background_image.x = path[0]; l.background_image.y = path[1]; }
            path = __ldtk_arr(v, "scale");
            if (array_length(path) == 2) { l.background_image.scale_x = path[0]; l.background_image.scale_y = path[1]; }
            path = __ldtk_arr(v, "cropRect");
            if (array_length(path) == 4) { l.background_image.crop_x = path[0]; l.background_image.crop_y = path[1]; l.background_image.crop_width = path[2]; l.background_image.crop_height = path[3]; }
        }
        l.__image = __ldtk_image(p, l.background_image.path, __ldtk_str(s, "bgRelPath"), false, 0, 0);
    }
    v = s[$ "layerInstances"];
    path = __ldtk_str(s, "externalRelPath");
    if (is_array(v)) {
        l.__raw = v;
        __ldtk_layers(l);
    }
    else if (path != "") l.__path = __ldtk_path(p.folder, path);
    else l.loaded = true;
    array_push(p.levels, l);
    array_push(w.levels, l);
    if (l.iid != "") p.__by_iid[$ l.iid] = l;
    return l;
}

/// @func ldtk_level_load(level)
/// @desc Reads a level that LDtk saved to a file of its own, if that hasn't happened yet. The other functions do it by themselves when they
/// need the level; call this to choose the moment.
/// @param {Struct.LdtkLevel} level
/// @returns {Bool} false when its file can't be read
function ldtk_level_load(level) {
    if (level == undefined) return false;
    if (level.loaded) return true;
    if (level.project.freed || level.__path == "") return false;
    var t = __ldtk_text(level.__path), s;
    if (t == undefined) {
        __ldtk_fail("can't read the level " + level.__path);
        return false;
    }
    s = __ldtk_json(t);
    if (s == undefined) {
        __ldtk_fail(level.__path + " is damaged JSON");
        return false;
    }
    if (!is_array(s[$ "layerInstances"])) {
        __ldtk_fail(level.__path + " is not a level of LDtk");
        return false;
    }
    level.__raw = s[$ "layerInstances"];
    level.fields = __ldtk_fields(level.project, s, undefined, level);
    __ldtk_layers(level);
    return true;
}

/// @func ldtk_level_unload(level)
/// @desc Gives back a level's memory: its vertex buffers, and all its layers and entities when it has a file of its own. What `ldtk_place`
/// made for it goes too. It is loaded or built again when it is needed, as LDtk saved it.
/// @param {Struct.LdtkLevel} level
function ldtk_level_unload(level) {
    if (level == undefined) return;
    __ldtk_unplace(level);
    __ldtk_level_drop(level);
    if (level.__path == "" || !level.loaded) return;
    for (var i = 0; i < array_length(level.entities); i++) struct_remove(level.project.__by_iid, level.entities[i].iid);
    level.layers = [];
    level.entities = [];
    level.loaded = false;
}

/// @ignore Makes the layers of a level from what the file holds.
function __ldtk_layers(level) {
    var raw = level.__raw, p = level.project, i, j, s, l, d, list, e;
    level.__raw = undefined;
    level.loaded = true;
    level.layers = [];
    level.entities = [];
    // LDtk saves the topmost one first
    for (i = array_length(raw) - 1; i >= 0; i--) {
        s = raw[i];
        l = new LdtkLayer();
        l.level = level;
        l.name = __ldtk_str(s, "__identifier");
        l.kind = __ldtk_str(s, "__type");
        l.iid = __ldtk_str(s, "iid");
        l.shown = __ldtk_bool(s, "visible", true);
        l.opacity = __ldtk_num(s, "__opacity", 1);
        l.x = __ldtk_num(s, "__pxTotalOffsetX");
        l.y = __ldtk_num(s, "__pxTotalOffsetY");
        l.grid = max(1, __ldtk_num(s, "__gridSize", 1));
        l.columns = __ldtk_num(s, "__cWid");
        l.rows = __ldtk_num(s, "__cHei");
        l.clip = [0, 0, level.width - __ldtk_num(s, "pxOffsetX"), level.height - __ldtk_num(s, "pxOffsetY")];
        j = s[$ "__tilesetDefUid"];
        if (is_numeric(j)) l.tileset = p.__sets[$ string(j)];
        d = p.__layer_defs[$ string(__ldtk_num(s, "layerDefUid"))];
        if (!is_undefined(d)) {
            l.values = d.values;
            l.parallax_x = d.parallax_x;
            l.parallax_y = d.parallax_y;
            l.parallax_scale = d.parallax_scale;
            l.__pivot_x = d.pivot_x;
            l.__pivot_y = d.pivot_y;
        }
        if (l.kind == "IntGrid") {
            l.__ints = __ldtk_arr(s, "intGridCsv");
            for (j = array_length(l.__ints); j < l.columns * l.rows; j++) l.__ints[j] = 0;
        }
        l.__tiles = __ldtk_arr(s, l.kind == "Tiles" ? "gridTiles" : "autoLayerTiles");
        list = __ldtk_arr(s, "entityInstances");
        for (j = 0; j < array_length(list); j++) {
            e = __ldtk_entity(l, list[j]);
            array_push(l.entities, e);
            array_push(level.entities, e);
            if (e.iid != "") p.__by_iid[$ e.iid] = e;
        }
        array_push(level.layers, l);
    }
}

/// @ignore
function __ldtk_entity(l, s) {
    var e = new LdtkEntity(), v, p = l.level.project;
    e.layer = l;
    e.level = l.level;
    e.name = __ldtk_str(s, "__identifier");
    e.iid = __ldtk_str(s, "iid");
    v = __ldtk_arr(s, "px");
    e.x = l.x + (array_length(v) > 0 ? v[0] : 0);
    e.y = l.y + (array_length(v) > 1 ? v[1] : 0);
    v = __ldtk_arr(s, "__pivot");
    e.pivot_x = array_length(v) > 0 ? v[0] : 0;
    e.pivot_y = array_length(v) > 1 ? v[1] : 0;
    v = __ldtk_arr(s, "__grid");
    e.grid_x = array_length(v) > 0 ? v[0] : 0;
    e.grid_y = array_length(v) > 1 ? v[1] : 0;
    e.width = __ldtk_num(s, "width");
    e.height = __ldtk_num(s, "height");
    e.left = e.x - e.pivot_x * e.width;
    e.top = e.y - e.pivot_y * e.height;
    e.tags = __ldtk_arr(s, "__tags");
    e.colour = __ldtk_colour(s[$ "__smartColor"], c_white);
    e.tile = __ldtk_tile_rect(p, s[$ "__tile"]);
    e.__def = p.__entity_defs[$ string(__ldtk_num(s, "defUid"))];
    e.fields = __ldtk_fields(p, s, l, l.level);
    return e;
}

/// @ignore The custom fields of a level or an entity.
function __ldtk_fields(p, s, l, level) {
    var out = {}, list = __ldtk_arr(s, "fieldInstances"), i, kind, v;
    for (i = 0; i < array_length(list); i++) {
        kind = __ldtk_str(list[i], "__type");
        v = list[i][$ "__value"];
        if (string_copy(kind, 1, 6) == "Array<") {
            kind = string_copy(kind, 7, string_length(kind) - 7);
            v = is_array(v) ? v : [];
            for (var j = 0; j < array_length(v); j++) v[j] = __ldtk_value(p, kind, v[j], l);
        }
        else v = __ldtk_value(p, kind, v, l);
        __ldtk_keep(out, __ldtk_str(list[i], "__identifier"), v);
    }
    return out;
}

/// @ignore
function __ldtk_value(p, kind, v, l) {
    if (is_undefined(v) || is_ptr(v)) return undefined;   // JSON's null comes as a null pointer
    switch (kind) {
        case "Color": return __ldtk_colour(v, c_white);
        case "FilePath": return is_string(v) && v != "" ? __ldtk_path(p.folder, v) : "";
        case "Point":
            if (!is_struct(v) || l == undefined) return undefined;
            return { cell_x: __ldtk_num(v, "cx"), cell_y: __ldtk_num(v, "cy"), x: l.x + (__ldtk_num(v, "cx") + 0.5) * l.grid, y: l.y + (__ldtk_num(v, "cy") + 0.5) * l.grid };
        case "EntityRef":
            if (!is_struct(v)) return undefined;
            return new LdtkRef(__ldtk_str(v, "entityIid"), __ldtk_str(v, "levelIid"));
        case "Tile": return __ldtk_tile_rect(p, v);
    }
    return v;
}

/// @ignore
function __ldtk_toc(p, list) {
    var i, j, k, data, out, s, q, f, _x, _y;
    for (i = 0; i < array_length(list); i++) {
        out = [];
        data = __ldtk_arr(list[i], "instancesData");
        for (j = 0; j < array_length(data); j++) {
            s = data[j];
            q = is_struct(s[$ "iids"]) ? s[$ "iids"] : {};
            f = is_struct(s[$ "fields"]) ? s[$ "fields"] : {};
            k = p.__by_iid[$ __ldtk_str(q, "levelIid")];
            _x = __ldtk_num(s, "worldX");
            _y = __ldtk_num(s, "worldY");
            // LDtk counts gaps of 48 pixels between levels in a line. Here they touch
            if (!is_undefined(k)) {
                if (k.world.layout == "LinearHorizontal") _x -= 48 * array_get_index(k.world.levels, k);
                if (k.world.layout == "LinearVertical") _y -= 48 * array_get_index(k.world.levels, k);
            }
            array_push(out, { entity: new LdtkRef(__ldtk_str(q, "entityIid"), __ldtk_str(q, "levelIid")), level: k, x: _x, y: _y, width: __ldtk_num(s, "widPx"), height: __ldtk_num(s, "heiPx"), fields: f });
        }
        p.toc[$ __ldtk_str(list[i], "identifier")] = out;
    }
}

// ---- finding --------------------------------------------------------------------------------------

/// @func ldtk_level(project, which)
/// @desc Finds a level, and reads its file when it has one of its own.
/// @param {Struct.LdtkProject} project
/// @param {String|Real|Struct.LdtkLevel} which its name, its iid, or its place in `project.levels`
/// @returns {Struct.LdtkLevel} or undefined
function ldtk_level(project, which) {
    var l = __ldtk_find_level(project, which);
    if (l != undefined) if (!ldtk_level_load(l)) return undefined;
    return l;
}

/// @ignore
function __ldtk_find_level(project, which) {
    var i, l;
    if (is_struct(which)) return which;
    if (is_numeric(which)) return which >= 0 && which < array_length(project.levels) ? project.levels[which] : undefined;
    for (i = 0; i < array_length(project.levels); i++) if (project.levels[i].name == which) return project.levels[i];
    l = project.__by_iid[$ which];
    if (is_undefined(l)) return undefined;
    return is_instanceof(l, LdtkLevel) ? l : undefined;
}

/// @func ldtk_level_at(project, x, y, [world_depth], [world])
/// @desc The level at a point of the world.
/// @param {Struct.LdtkProject} project
/// @param {Real} x
/// @param {Real} y
/// @param {Real} [world_depth] only levels of this depth. undefined: the highest
/// @param {Real} [world] the place in `project.worlds`
/// @returns {Struct.LdtkLevel} or undefined
function ldtk_level_at(project, x, y, world_depth = undefined, world = 0) {
    var i, l, best = undefined, list;
    if (world < 0 || world >= array_length(project.worlds)) return undefined;
    list = project.worlds[world].levels;
    for (i = 0; i < array_length(list); i++) {
        l = list[i];
        if (x < l.x || y < l.y || x >= l.x + l.width || y >= l.y + l.height) continue;
        if (world_depth != undefined) if (l.world_depth != world_depth) continue;
        if (best != undefined) if (best.world_depth >= l.world_depth) continue;
        best = l;
    }
    return best;
}

/// @func ldtk_layer(level, which)
/// @desc Finds a layer of a level.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which its name, or its place in `level.layers`
/// @returns {Struct.LdtkLayer} or undefined
function ldtk_layer(level, which) {
    if (is_struct(which)) return which;
    if (!ldtk_level_load(level)) return undefined;
    if (is_numeric(which)) return which >= 0 && which < array_length(level.layers) ? level.layers[which] : undefined;
    for (var i = 0; i < array_length(level.layers); i++) if (level.layers[i].name == which) return level.layers[i];
    return undefined;
}

/// @func ldtk_entity(where, which)
/// @desc Finds an entity: the first one with this name, or the one with this iid, or the one an entity reference means.
/// @param {Struct.LdtkProject|Struct.LdtkLevel} where the project or one level. In a project, levels in files of their own that weren't read
/// yet are only looked into for a reference
/// @param {String|Struct.LdtkRef} which
/// @returns {Struct.LdtkEntity} or undefined
function ldtk_entity(where, which) {
    var p = is_instanceof(where, LdtkLevel) ? where.project : where, e, i, l;
    if (is_undefined(which)) return undefined;
    if (is_struct(which)) {
        if (is_instanceof(which, LdtkEntity)) return which;
        if (!is_instanceof(which, LdtkRef)) return undefined;
        l = p.__by_iid[$ which.level_iid];
        if (!is_undefined(l)) ldtk_level_load(l);
        e = p.__by_iid[$ which.entity_iid];
        return is_undefined(e) ? undefined : e;
    }
    if (is_instanceof(where, LdtkLevel)) {
        if (!ldtk_level_load(where)) return undefined;
        for (i = 0; i < array_length(where.entities); i++) if (where.entities[i].name == which || where.entities[i].iid == which) return where.entities[i];
        return undefined;
    }
    for (l = 0; l < array_length(p.levels); l++) {
        e = p.levels[l].entities;
        for (i = 0; i < array_length(e); i++) if (e[i].name == which || e[i].iid == which) return e[i];
    }
    return undefined;
}

/// @func ldtk_entities(level, [name], [which])
/// @desc All entities of a level with a name or a tag, or of a layer, or both.
/// @param {Struct.LdtkLevel} level
/// @param {String} [name] an entity's name or one of its tags. undefined: all
/// @param {String|Real|Struct.LdtkLayer} [which] a layer. undefined: every layer
/// @returns {Array<Struct.LdtkEntity>}
function ldtk_entities(level, name = undefined, which = undefined) {
    var out = [], list, i, l;
    if (!ldtk_level_load(level)) return out;
    list = level.entities;
    if (which != undefined) {
        l = ldtk_layer(level, which);
        if (l == undefined) return out;
        list = l.entities;
    }
    for (i = 0; i < array_length(list); i++) if (is_undefined(name) || list[i].name == name || array_contains(list[i].tags, name)) array_push(out, list[i]);
    return out;
}

/// @func ldtk_entity_at(level, x, y, [name])
/// @desc The topmost entity whose rectangle holds a point of the level.
/// @param {Struct.LdtkLevel} level
/// @param {Real} x
/// @param {Real} y
/// @param {String} [name] only entities with this name or tag
/// @returns {Struct.LdtkEntity} or undefined
function ldtk_entity_at(level, x, y, name = undefined) {
    var i, e;
    if (!ldtk_level_load(level)) return undefined;
    for (i = array_length(level.entities) - 1; i >= 0; i--) {
        e = level.entities[i];
        if (x < e.left || y < e.top || x >= e.left + e.width || y >= e.top + e.height) continue;
        if (is_undefined(name) || e.name == name || array_contains(e.tags, name)) return e;
    }
    return undefined;
}

/// @func ldtk_field(thing, name, [normal])
/// @desc A custom field. Numbers, booleans and text come as such, an enum value as its name, a colour as a GameMaker colour, a file as its
/// path from the game's folder, a point as { x, y, cell_x, cell_y } in the level, a tile as { tileset, x, y, width, height }, an entity
/// reference as an LdtkRef for `ldtk_entity`, and an array as an array of these.
/// @param {Struct} thing a level or an entity
/// @param {String} name
/// @param {Any} [normal] what comes back when it isn't there or is empty (null). Without it: undefined
/// @returns {Any}
function ldtk_field(thing, name, normal = undefined) {
    var v = __ldtk_get(thing.fields, name);
    return is_undefined(v) ? normal : v;
}

// ---- IntGrid --------------------------------------------------------------------------------------

/// @func ldtk_int_get(level, which, cell_x, cell_y)
/// @desc The IntGrid value of a cell. 0: empty, or outside.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} cell_x whole numbers
/// @param {Real} cell_y
/// @returns {Real}
function ldtk_int_get(level, which, cell_x, cell_y) {
    var l = is_struct(which) ? which : ldtk_layer(level, which);
    if (l == undefined) return 0;
    if (l.__ints == undefined || cell_x < 0 || cell_y < 0 || cell_x >= l.columns || cell_y >= l.rows) return 0;
    return l.__ints[cell_y * l.columns + cell_x];
}

/// @func ldtk_int_set(level, which, cell_x, cell_y, value)
/// @desc Changes an IntGrid value, for your rules and for an LdtkCollider. The rules that make tiles from values run in LDtk, not in the
/// game: change the tiles with `ldtk_tile_set`.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} cell_x
/// @param {Real} cell_y
/// @param {Real|String} value a number, or the name that a value has in LDtk
/// @returns {Bool} false when there is no such cell or value
function ldtk_int_set(level, which, cell_x, cell_y, value) {
    var l = is_struct(which) ? which : ldtk_layer(level, which), i;
    if (l == undefined) return false;
    if (l.__ints == undefined || cell_x < 0 || cell_y < 0 || cell_x >= l.columns || cell_y >= l.rows) return false;
    if (is_string(value)) {
        for (i = 0; i < array_length(l.values); i++) if (l.values[i].name == value) break;
        if (i >= array_length(l.values)) return false;
        value = l.values[i].value;
    }
    l.__ints[cell_y * l.columns + cell_x] = value;
    return true;
}

/// @func ldtk_int_at(level, which, x, y)
/// @desc The IntGrid value at a point of the level in pixels. The layer's offset counts, parallax doesn't.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} x
/// @param {Real} y
/// @returns {Real}
function ldtk_int_at(level, which, x, y) {
    var l = is_struct(which) ? which : ldtk_layer(level, which);
    if (l == undefined) return 0;
    return ldtk_int_get(level, l, floor((x - l.x) / l.grid), floor((y - l.y) / l.grid));
}

/// @func ldtk_int_name(level, which, value)
/// @desc The name that a value has in LDtk.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} value
/// @returns {String} "" for 0 and for values without a name
function ldtk_int_name(level, which, value) {
    var l = is_struct(which) ? which : ldtk_layer(level, which), i;
    if (l == undefined) return "";
    for (i = 0; i < array_length(l.values); i++) if (l.values[i].value == value) return l.values[i].name;
    return "";
}

/// @func ldtk_to_cell(level, which, x, y)
/// @desc The cell of a layer at a point of the level.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} x
/// @param {Real} y
/// @returns {Struct} { x, y } in whole numbers, also outside the level
function ldtk_to_cell(level, which, x, y) {
    var l = is_struct(which) ? which : ldtk_layer(level, which);
    if (l == undefined) return { x: 0, y: 0 };
    return { x: floor((x - l.x) / l.grid), y: floor((y - l.y) / l.grid) };
}

/// @func ldtk_to_pixel(level, which, cell_x, cell_y)
/// @desc The middle of a layer's cell in pixels.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} cell_x
/// @param {Real} cell_y
/// @returns {Struct} { x, y }
function ldtk_to_pixel(level, which, cell_x, cell_y) {
    var l = is_struct(which) ? which : ldtk_layer(level, which);
    if (l == undefined) return { x: 0, y: 0 };
    return { x: l.x + (cell_x + 0.5) * l.grid, y: l.y + (cell_y + 0.5) * l.grid };
}

// ---- tiles ----------------------------------------------------------------------------------------
// The tiles of a layer lie in blocks, each { list, x, y, vb, left, top, right, bottom }. A tile is
// [x, y, x in the picture, y in the picture, flips, number, opacity, cell], x and y counted from the layer's corner.
// When no tile leaves its cell, a block is a square of cells. Otherwise the order of all tiles counts, and a block is the next
// thousand of them.

/// @ignore Puts the tiles of a layer into blocks.
function __ldtk_blocks(l) {
    var raw, i, n, t, p, src, f, _x, _y, cell, list = [], flat = true, ts, d, b, down, k, a, prev = -1, uniform_alpha, g = l.grid;
    if (l.__blocks != undefined) return l.__blocks;
    raw = l.__tiles;
    l.__tiles = undefined;
    ts = l.tileset == undefined ? g : l.tileset.grid;
    n = is_array(raw) ? array_length(raw) : 0;
    // what __ldtk_tile_place works out, once for the layer: the same sums, in the same order, without a call for every tile
    var hand = l.kind == "Tiles", at_x = l.__pivot_x, at_y = hand ? l.__pivot_x : l.__pivot_y, mid_x = hand ? l.__pivot_x : 0, mid_y = hand ? l.__pivot_y : 0, columns = l.columns, num;
    list = array_create(n);
    for (i = 0; i < n; i++) {
        t = raw[i];
        p = t[$ "px"];
        src = t[$ "src"];
        f = t[$ "f"];
        if (!is_real(f)) f = __ldtk_num(t, "f");
        d = t[$ "d"];
        a = t[$ "a"];
        if (!is_real(a)) a = __ldtk_num(t, "a", 1);
        num = t[$ "t"];
        if (!is_real(num)) num = __ldtk_num(t, "t");
        cell = floor(p[1] / g) * columns + floor(p[0] / g);
        if (is_array(d)) if (array_length(d) > 0) cell = d[array_length(d) - 1];
        _x = f mod 2 == 1 ? p[0] + (at_x + 1) * g - (1 - mid_x) * ts : p[0] + at_x * g - mid_x * ts;
        _y = f >= 2 ? p[1] + (at_y + 1) * g - (1 - mid_y) * ts : p[1] + at_y * g - mid_y * ts;
        if (_x != (cell mod columns) * g || _y != floor(cell / columns) * g || ts > g) flat = false;
        list[i] = [_x, _y, src[0], src[1], f, num, a, cell];
    }
    l.__flat = flat;
    l.__across = max(1, ceil(l.columns / __LDTK_BLOCK));
    l.__blocks = [];
    l.__top = undefined;
    l.__many = undefined;
    if (flat) {
        down = max(1, ceil(l.rows / __LDTK_BLOCK));
        for (i = 0; i < l.__across * down; i++) array_push(l.__blocks, __ldtk_new_block());
        for (i = 0; i < n; i++) {
            cell = list[i][7];
            k = floor(floor(cell / l.columns) / __LDTK_BLOCK) * l.__across + floor((cell mod l.columns) / __LDTK_BLOCK);
            if (k >= 0 && k < array_length(l.__blocks)) array_push(l.__blocks[k].list, list[i]);
        }
    }
    else for (i = 0; i < n; i++) {
        if (i mod __LDTK_CHUNK == 0) array_push(l.__blocks, __ldtk_new_block());
        array_push(l.__blocks[array_length(l.__blocks) - 1].list, list[i]);
    }
    if (array_length(l.__blocks) == 0) array_push(l.__blocks, __ldtk_new_block());
    return l.__blocks;
}

/// @ignore For each cell of a layer its topmost tile and how many it has, so that one cell is found without looking through its block.
function __ldtk_index(l) {
    var blocks = __ldtk_blocks(l), n, top, many, i, j, list, t, c;
    if (!is_undefined(l.__top)) return;
    n = l.columns * l.rows;
    top = array_create(n, -1);
    many = array_create(n, 0);
    for (i = 0; i < array_length(blocks); i++) {
        list = blocks[i].list;
        for (j = 0; j < array_length(list); j++) {
            t = list[j];
            c = t[7];
            if (c >= 0 && c < n) {
                top[c] = t;
                many[c]++;
            }
        }
    }
    l.__top = top;
    l.__many = many;
}

/// @ignore
function __ldtk_new_block() {
    return { list: [], vb: -1, built: false, left: 0, top: 0, right: 0, bottom: 0 };
}

/// @ignore Where the picture of a tile starts, the way LDtk's editor puts it. It only differs from the cell when the layer has a
/// tile pivot or tiles of another size. Tiles that rules made aren't centred on the pivot, and the others use the pivot's x for y too.
function __ldtk_tile_place(l, p, flip, down) {
    var s = l.tileset == undefined ? l.grid : l.tileset.grid, hand = l.kind == "Tiles", at = down && !hand ? l.__pivot_y : l.__pivot_x, middle = hand ? (down ? l.__pivot_y : l.__pivot_x) : 0;
    return flip ? p + (at + 1) * l.grid - (1 - middle) * s : p + at * l.grid - middle * s;
}

/// @func ldtk_tiles(level, which, cell_x, cell_y)
/// @desc The tiles in a cell, from bottom to top: LDtk can stack several.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} cell_x whole numbers
/// @param {Real} cell_y
/// @returns {Array<Struct>} each { tile_id, flip_x, flip_y, opacity }. Empty when there is none
function ldtk_tiles(level, which, cell_x, cell_y) {
    var l = is_struct(which) ? which : ldtk_layer(level, which), out = [], cell, i, j, list, t, first, last, blocks;
    if (l == undefined) return out;
    if (cell_x < 0 || cell_y < 0 || cell_x >= l.columns || cell_y >= l.rows) return out;
    cell = cell_y * l.columns + cell_x;
    __ldtk_index(l);
    i = l.__many[cell];
    if (i == 0) return out;
    if (i == 1) {
        t = l.__top[cell];
        return [{ tile_id: t[5], flip_x: t[4] mod 2 == 1, flip_y: t[4] >= 2, opacity: t[6] }];
    }
    blocks = l.__blocks;
    first = l.__flat ? floor(cell_y / __LDTK_BLOCK) * l.__across + floor(cell_x / __LDTK_BLOCK) : 0;
    last = l.__flat ? first : array_length(blocks) - 1;
    for (i = first; i <= last; i++) {
        list = blocks[i].list;
        for (j = 0; j < array_length(list); j++) {
            t = list[j];
            if (t[7] == cell) array_push(out, { tile_id: t[5], flip_x: t[4] mod 2 == 1, flip_y: t[4] >= 2, opacity: t[6] });
        }
    }
    return out;
}

/// @func ldtk_tile_get(level, which, cell_x, cell_y)
/// @desc The number of the topmost tile in a cell, as `tile_id` in LDtk's tileset.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which the layer
/// @param {Real} cell_x
/// @param {Real} cell_y
/// @returns {Real} -1: none
function ldtk_tile_get(level, which, cell_x, cell_y) {
    var l = is_struct(which) ? which : ldtk_layer(level, which), t;
    if (l == undefined) return -1;
    if (cell_x < 0 || cell_y < 0 || cell_x >= l.columns || cell_y >= l.rows) return -1;
    __ldtk_index(l);
    t = l.__top[cell_y * l.columns + cell_x];
    return is_array(t) ? t[5] : -1;
}

/// @func ldtk_tile_set(level, which, cell_x, cell_y, tile_id, [flip_x], [flip_y], [opacity], [stack])
/// @desc Puts a tile into a cell, in place of all that were there. Only the tiles around it are built again.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which a layer with a tileset
/// @param {Real} cell_x
/// @param {Real} cell_y
/// @param {Real} tile_id its number in the tileset, or -1 to empty the cell
/// @param {Bool} [flip_x]
/// @param {Bool} [flip_y]
/// @param {Real} [opacity]
/// @param {Bool} [stack] true: keeps the tiles that are there and puts it on top
/// @returns {Bool} false when there is no such cell or tileset
function ldtk_tile_set(level, which, cell_x, cell_y, tile_id, flip_x = false, flip_y = false, opacity = 1, stack = false) {
    var l = is_struct(which) ? which : ldtk_layer(level, which), cell, i, j = -1, list, blocks, first, last, put, t, s, g, n, at = undefined;
    if (l == undefined) return false;
    if (l.tileset == undefined || cell_x < 0 || cell_y < 0 || cell_x >= l.columns || cell_y >= l.rows) return false;
    s = l.tileset;
    g = l.grid;
    cell = cell_y * l.columns + cell_x;
    __ldtk_index(l);
    blocks = l.__blocks;
    first = l.__flat ? floor(cell_y / __LDTK_BLOCK) * l.__across + floor(cell_x / __LDTK_BLOCK) : 0;
    last = l.__flat ? first : array_length(blocks) - 1;
    n = l.__many[cell];
    if (n == 1) {
        // one tile there: find just that one
        t = l.__top[cell];
        for (i = first; i <= last; i++) {
            j = array_get_index(blocks[i].list, t);
            if (j >= 0) break;
        }
        if (j >= 0) {
            at = [i, j + 1];
            if (!stack) {
                array_delete(blocks[i].list, j, 1);
                __ldtk_block_drop(blocks[i]);
                at[1]--;
            }
        }
        else n = 2;   // not where it should be: look through them all
    }
    if (n > 1) for (i = first; i <= last; i++) {
        list = blocks[i].list;
        for (j = array_length(list) - 1; j >= 0; j--) {
            if (list[j][7] == cell) {
                if (at == undefined) at = [i, j + 1];   // above the topmost that was there
                if (stack) continue;
                array_delete(list, j, 1);
                __ldtk_block_drop(blocks[i]);
                if (at[0] == i) at[1]--;
            }
        }
    }
    if (tile_id < 0) {
        if (!stack) {
            l.__top[cell] = -1;
            l.__many[cell] = 0;
        }
        return true;
    }
    if (at == undefined) at = [last, array_length(blocks[last].list)];
    first = (flip_x ? 1 : 0) + (flip_y ? 2 : 0);
    t = __ldtk_tile_corner(s, tile_id);
    put = [__ldtk_tile_place(l, cell_x * g, flip_x, false), __ldtk_tile_place(l, cell_y * g, flip_y, true), t[0], t[1], first, tile_id, opacity, cell];
    array_insert(blocks[at[0]].list, at[1], put);
    __ldtk_block_drop(blocks[at[0]]);
    l.__top[cell] = put;
    l.__many[cell] = stack ? l.__many[cell] + 1 : 1;
    return true;
}

/// @ignore Where a tile lies in its picture.
function __ldtk_tile_corner(set, tile_id) {
    var c = max(1, set.columns);
    return [set.padding + (tile_id mod c) * (set.grid + set.spacing), set.padding + floor(tile_id / c) * (set.grid + set.spacing)];
}

/// @func ldtk_tile_info(tileset, tile_id)
/// @desc What LDtk knows about a tile: { tileset, tile_id, x, y, width, height, enums, data }. `enums`: the names of the enum values it is
/// tagged with. `data`: its custom data, a text.
/// @param {Struct.LdtkTileset} tileset for example `layer.tileset`
/// @param {Real} tile_id
/// @returns {Struct} or undefined for -1
function ldtk_tile_info(tileset, tile_id) {
    if (tileset == undefined || tile_id < 0) return undefined;
    var c = __ldtk_tile_corner(tileset, tile_id), k = string(tile_id);
    return { tileset: tileset, tile_id: tile_id, x: c[0], y: c[1], width: tileset.grid, height: tileset.grid, enums: tileset.__tags[$ k] ?? [], data: tileset.__data[$ k] ?? "" };
}

/// @func ldtk_changed(project, [seconds])
/// @desc For development: whether the project's file was saved again since it was loaded. Then free it, load it once more and go on
/// playing. To watch the file in your project's folder, switch on "Disable file system sandbox" and load it with its full path.
/// @param {Struct.LdtkProject} project
/// @param {Real} [seconds] looks at the file only this often. Always false in browsers
/// @returns {Bool}
function ldtk_changed(project, seconds = 1) {
    if (os_browser != browser_not_a_browser) return false;
    var w = project.__watch, b, h;
    if (w == undefined) {
        w = { at: current_time, hash: "" };
        project.__watch = w;
    }
    else if (current_time - w.at < seconds * 1000) return false;
    w.at = current_time;
    b = buffer_load(project.file);
    if (b < 0) return false;
    h = buffer_md5(b, 0, buffer_get_size(b));
    buffer_delete(b);
    if (w.hash == "" || h == w.hash) {
        w.hash = h;
        return false;
    }
    w.hash = h;
    return true;
}
