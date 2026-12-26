// The self-test of GMLDtk. It runs with GMLDTK_AUTOTEST=1, the argument -autotest, or ?autotest=1 in a browser.
// The log (gmldtk_log.txt) and pictures are left in the save folder; in a browser they are sent to the test server.

function test_web() {
    return os_browser != browser_not_a_browser;
}

function test_log(line) {
    array_push(global.test.lines, line);
    show_debug_message("[gmldtk] " + line);
    if (test_web()) return;
    var f = file_text_open_append("gmldtk_log.txt");   // at once: a crash must not take the log with it
    file_text_write_string(f, line);
    file_text_writeln(f);
    file_text_close(f);
}

function test_ok(good, what) {
    if (good) {
        global.test.pass++;
        return true;
    }
    global.test.fail++;
    if (global.test.fail <= 60) test_log("FAIL " + what);
    return false;
}

function test_near(a, b, what, room_for = 0.001) {
    return test_ok(is_numeric(a) && is_numeric(b) && abs(a - b) <= room_for, what + ": " + string(a) + ", expected " + string(b));
}

function test_same(a, b, what) {
    return test_ok(a == b, what + ": " + string(a) + ", expected " + string(b));
}

function test_save_text(file, text) {
    if (test_web()) {
        http_request("/save?name=" + file, "POST", ds_map_create(), text);
        return;
    }
    var b = buffer_create(string_byte_length(text) + 1, buffer_grow, 1);
    buffer_write(b, buffer_text, text);
    buffer_save(b, file);
    buffer_delete(b);
}

function test_save_surface(s, name) {
    if (!test_web()) {
        surface_save(s, "gmldtk_" + name + ".png");
        return;
    }
    var w = surface_get_width(s), h = surface_get_height(s), b = buffer_create(w * h * 4, buffer_fixed, 1);
    buffer_get_surface(b, s, 0);
    test_save_text("gmldtk_" + name + "_" + string(w) + "x" + string(h) + ".rgba.b64", buffer_base64_encode(b, 0, w * h * 4));
    buffer_delete(b);
}

// ---- the queue ------------------------------------------------------------------------------------

function test_begin() {
    var i, list, r;
    global.test = { lines: [], pass: 0, fail: 0, jobs: [], done: false, quit_in: 30, wait: 0, maps: [], pics: {}, worst: 0, camera: camera_create(), tiles: undefined, worlds: undefined, pair: undefined, own: undefined, seen: "" };
    if (!test_web() && file_exists("gmldtk_log.txt")) file_delete("gmldtk_log.txt");
    test_log("GMLDtk " + LDTK_VERSION + ", GameMaker " + GM_runtime_version + (test_web() ? ", browser" : ", os " + string(os_type)) + (code_is_compiled() ? ", compiled" : ""));
    global.test.tiles = test_load("tiles.ldtk");
    global.test.worlds = test_load("worlds.ldtk");
    list = json_parse(__ldtk_text("test/refs.json"));
    for (i = 0; i < array_length(list); i++) {
        r = list[i];
        global.test.pics[$ r[$ "picture"]] = sprite_add("test/ref/" + r[$ "picture"] + ".png", 1, false, false, 0, 0);
        test_add("picture " + r[$ "picture"], test_picture, r);
    }
    test_add("worlds and levels", test_levels);
    test_add("fields", test_fields);
    test_add("entities", test_entities);
    test_add("IntGrid", test_ints);
    test_add("tiles", test_tiles);
    test_add("changing tiles", test_changing);
    test_add("tile index against a full search", test_tile_index);
    test_add("view", test_view);
    test_add("parallax", test_parallax);
    test_add("backgrounds", test_backgrounds);
    test_add("drawing entities", test_entity_pictures);
    test_add("worlds that come and go", test_streaming);
    test_add("solid: points and shapes", test_solid);
    test_add("solid: moving", test_moving);
    test_add("solid: random walks", test_walks);
    test_add("broken files", test_broken);
    test_add("your own sprites", test_own_sprites);
    test_add("instances", test_instances);
    test_add("GameMaker layers", test_placed);
    test_add("speed", test_speed);
    test_add("freeing", test_freeing);
}

function test_add(name, f, arg = undefined) {
    array_push(global.test.jobs, { title: name, f: f, arg: arg });
}

function test_load(file, options = {}) {
    var p = ldtk_load("test/" + file, options);
    if (!test_ok(p != undefined, file + " loads: " + ldtk_error())) return undefined;
    test_same(ldtk_error(), "", file + " without errors");
    array_push(global.test.maps, p);
    return p;
}

/// One test in each Draw event.
function test_draw() {
    var t = global.test, i, names, wait = false;
    if (t.wait < 1200) {
        // a browser is still loading the pictures
        for (i = 0; i < array_length(t.maps) && !wait; i++) if (!ldtk_ready(t.maps[i])) wait = true;
        names = struct_get_names(t.pics);
        for (i = 0; i < array_length(names) && !wait; i++) if (sprite_get_width(t.pics[$ names[i]]) <= 1) wait = true;
        if (wait) {
            t.wait++;
            return;
        }
        t.wait = 1200;
    }
    if (t.done) {
        t.quit_in--;
        if (t.quit_in == 0 && !test_web()) game_end();
        return;
    }
    if (array_length(t.jobs) > 0) {
        var j = array_shift(t.jobs), fails = t.fail, t0 = get_timer(), f = j.f;
        try {
            f(j.arg);
        }
        catch (e) {
            test_ok(false, j.title + " stopped: " + (is_struct(e) ? string(e.message) + " " + string(e[$ "stacktrace"]) : string(e)));
        }
        test_log((t.fail == fails ? "ok   " : "BAD  ") + j.title + " (" + string((get_timer() - t0) / 1000) + " ms)");
        return;
    }
    t.done = true;
    test_log("worst difference of a colour in the pictures: " + string(t.worst) + " of 255");
    test_log("passed " + string(t.pass) + ", failed " + string(t.fail));
    test_log("RESULT=" + (t.fail == 0 && t.pass > 0 ? "PASS" : "FAIL"));
    show_debug_message("[gmldtk] autotest done pass=" + string(t.pass) + " fail=" + string(t.fail));
    if (test_web()) test_save_text("gmldtk_log.txt", string_join_ext("\n", t.lines) + "\n");
}

// ---- pictures --------------------------------------------------------------------------------------

/// A surface that shows a part of a room, over grey. Call test_canvas_end when done.
function test_canvas(x, y, w, h, scale = 1) {
    var s = surface_create(w * scale, h * scale), c = global.test.camera;
    surface_set_target(s);
    draw_clear_alpha(c_gray, 1);
    camera_set_view_pos(c, x, y);
    camera_set_view_size(c, w, h);
    camera_apply(c);
    gpu_set_texfilter(false);
    return s;
}

function test_canvas_end() {
    surface_reset_target();
}

/// How many pixels of two surfaces differ by more than `tolerance`.
function test_compare(a, b, tolerance = 3) {
    var w = surface_get_width(a), h = surface_get_height(a), n = w * h, p, q, i, u, v, k, d, worst = 0, count = 0;
    if (surface_get_width(b) != w || surface_get_height(b) != h) return n;
    p = buffer_create(n * 4, buffer_fixed, 1);
    q = buffer_create(n * 4, buffer_fixed, 1);
    buffer_get_surface(p, a, 0);
    buffer_get_surface(q, b, 0);
    for (i = 0; i < n * 4; i += 4) {
        u = buffer_peek(p, i, buffer_u32);
        v = buffer_peek(q, i, buffer_u32);
        if (u == v) continue;
        d = 0;
        for (k = 0; k < 3; k++) d = max(d, abs(buffer_peek(p, i + k, buffer_u8) - buffer_peek(q, i + k, buffer_u8)));
        if (d > tolerance) count++;
        else worst = max(worst, d);
    }
    buffer_delete(p);
    buffer_delete(q);
    global.test.worst = max(global.test.worst, worst);
    return count;
}

/// Against the picture that LDtk made of a level or a layer.
function test_picture(r) {
    var p = global.test.tiles, pic = global.test.pics[$ r[$ "picture"]], w, h, a, b, n, v, steps = 1, part = r[$ "part"];
    if (!test_ok(p != undefined && sprite_exists(pic), "the picture is there")) return;
    v = ldtk_level(p, r[$ "level"]);
    w = sprite_get_width(pic);
    h = sprite_get_height(pic);
    a = test_canvas(0, 0, w, h);
    draw_sprite(pic, 0, 0, 0);
    test_canvas_end();
    b = test_canvas(0, 0, w, h);
    if (part == "background") ldtk_draw_background(v);
    else if (part == "") steps = ldtk_draw(v);
    else steps = ldtk_draw_layer(v, part);
    test_canvas_end();
    n = test_compare(a, b);
    if (!test_ok(n == 0, r[$ "picture"] + ": " + string(n) + " of " + string(w * h) + " pixels differ")) test_save_surface(b, r[$ "picture"]);
    test_ok(steps > 0, r[$ "picture"] + " draws something");
    surface_free(a);
    surface_free(b);
}

/// Draws a level with a function, and again with another, and compares.
function test_twice(what, w, h, f, g, allowed = 0) {
    var a = test_canvas(0, 0, w, h), b, n;
    f();
    test_canvas_end();
    b = test_canvas(0, 0, w, h);
    g();
    test_canvas_end();
    n = test_compare(a, b);
    if (!test_ok(n <= allowed, what + ": " + string(n) + " pixels differ")) {
        test_save_surface(a, "a_" + what);
        test_save_surface(b, "b_" + what);
    }
    surface_free(a);
    surface_free(b);
}

// ---- reading ---------------------------------------------------------------------------------------

function test_levels() {
    var p = global.test.worlds, l, w, i;
    test_same(array_length(p.worlds), 2, "worlds");
    test_same(array_length(p.levels), 8, "levels");
    test_ok(p.worlds[0].name == "Line" && p.worlds[1].name == "Map" && p.worlds[1].layout == "Free", "their names");
    w = p.worlds[0].levels;
    test_ok(w[0].x == 0 && w[1].x == 256 && w[2].x == 384 && w[2].y == 0, "levels in a line touch");
    test_same(p.background, make_colour_rgb(16, 32, 48), "the background colour");
    l = __ldtk_find_level(p, "Second");
    test_ok(!l.loaded && l.width == 128 && l.height == 192, "known before its file is read");
    test_ok(ldtk_level(p, "Second") == l && l.loaded && array_length(l.layers) == 4, "and read when it is asked for");
    test_ok(ldtk_level(p, l.iid) == l, "by iid");
    test_ok(ldtk_level(p, 1) == l, "by number");
    test_ok(ldtk_level(p, "Nowhere") == undefined, "none");
    test_ok(ldtk_level(p, 99) == undefined, "none by number");
    test_ok(l.layers[0].name == "Far" && l.layers[3].name == "Things", "layers from back to front");
    test_ok(ldtk_layer(l, "Back") == l.layers[1], "a layer by name");
    test_ok(ldtk_layer(l, "none") == undefined, "no such layer");
    test_ok(l.layers[1].parallax_x == 0.5 && l.layers[1].parallax_y == 0.25 && !l.layers[1].parallax_scale, "parallax");
    test_same(ldtk_level_at(p, 300, 5).name, "Second", "the level at a point");
    test_same(ldtk_level_at(p, 100, 20, undefined, 1).name, "Sky", "the highest one");
    test_same(ldtk_level_at(p, 100, 20, 0, 1).name, "Ground", "of a depth");
    test_ok(ldtk_level_at(p, -100, 20, 0, 1) == undefined, "outside");
    test_ok(ldtk_level_at(p, 0, 0, 0, 7) == undefined, "no such world");
    l = ldtk_level(p, "Ground");
    w = "";
    for (i = 0; i < array_length(l.neighbours); i++) w += l.neighbours[i].side + l.neighbours[i].level.name + " ";
    test_ok(string_pos("eRight", w) > 0 && string_pos("sBelow", w) > 0 && string_pos(">Sky", w) > 0, "neighbours: " + w);
    ldtk_level_unload(l);
    test_ok(!l.loaded && array_length(l.layers) == 0, "given back");
    test_same(array_length(ldtk_level(p, "Ground").layers), 4, "and read again");
}

function test_fields() {
    var p = global.test.worlds, l = ldtk_level(p, "First"), e = ldtk_entity(l, "Box"), v, q;
    test_same(ldtk_field(l, "music"), "calm", "a field of a level");
    test_same(ldtk_field(l, "dark"), true, "its normal value");
    test_same(ldtk_field(l, "sky"), make_colour_rgb(171, 205, 239), "a colour");
    test_same(ldtk_field(ldtk_level(p, "Second"), "music", "none"), "none", "an empty one");
    if (!test_ok(e != undefined, "an entity")) return;
    test_same(ldtk_field(e, "whole"), -7, "Int");
    test_same(ldtk_field(e, "part"), 2.5, "Float");
    test_same(ldtk_field(e, "yes"), true, "Bool");
    test_same(ldtk_field(e, "words"), "h" + chr(233) + "llo \"you\" " + chr(252) + "n" + chr(239), "String");
    test_same(ldtk_field(e, "lines"), "one\ntwo", "Multilines");
    test_same(ldtk_field(e, "tint"), make_colour_rgb(17, 34, 51), "Color");
    test_same(ldtk_field(e, "doc"), "test/sub/some.txt", "FilePath");
    test_same(ldtk_field(e, "kind"), "Ice", "Enum");
    test_same(ldtk_field(e, "score"), 12, "a name that GameMaker uses too");
    test_same(ldtk_field(e, "nothing", 5), 5, "null");
    test_same(ldtk_field(e, "no such field", 6), 6, "a field that isn't there");
    v = ldtk_field(e, "spot");
    test_ok(v.cell_x == 3 && v.cell_y == 4 && v.x == 3.5 * 16 + 4 && v.y == 4.5 * 16, "Point");
    v = ldtk_field(e, "path");
    test_ok(array_length(v) == 2 && v[1].cell_x == 2 && v[1].cell_y == 3, "an array of points");
    v = ldtk_field(e, "wholes");
    test_ok(array_length(v) == 3 && v[2] == 3, "an array of numbers");
    v = ldtk_field(e, "kinds");
    test_ok(array_length(v) == 2 && v[0] == "Fire", "an array of enum values");
    v = ldtk_field(e, "face");
    test_ok(v.tileset == p.tilesets[0] && v.x == 1 + 7 * 18 && v.width == 16, "Tile");
    q = ldtk_entity(p, ldtk_field(e, "friend"));
    test_same(ldtk_field(q, "words"), "second", "EntityRef");
    test_ok(ldtk_entity(p, ldtk_field(q, "friend")) == e, "and back");
    v = ldtk_field(e, "friends");
    test_ok(array_length(v) == 3 && ldtk_entity(p, v[2]).level.name == "Right", "an array of them, into another world");
    v = p.enums[$ "Kind"].values;
    test_ok(array_length(v) == 2 && v[0].name == "Fire" && v[0].colour == make_colour_rgb(255, 64, 32) && v[0].tile.x == 1 + 3 * 18, "enums");
    v = p.toc[$ "Box"];
    test_same(array_length(v), 3, "the table of contents");
    test_ok(v[1].x == 256 + 24 && v[1].y == 32 && v[1].width == 32 && v[1].level.name == "Second" && ldtk_entity(p, v[1].entity).level.name == "Second", "a place in it: " + string(v[1].x));
}

function test_entities() {
    var p = global.test.worlds, l = ldtk_level(p, "First"), e = ldtk_entity(l, "Box"), w = ldtk_entity(l, "Wall"), found;
    test_ok(e.x == 44 && e.y == 64 && e.left == 36 && e.top == 48 && e.width == 16, "place and pivot");
    test_ok(w.width == 64 && w.tile.x == 1 + 5 * 18 && w.colour == make_colour_rgb(136, 136, 170), "size, tile, colour");
    test_same(array_length(ldtk_entities(l)), 2, "every one");
    found = ldtk_entities(l, "wood");
    test_ok(array_length(found) == 1 && found[0] == e, "by tag");
    test_same(array_length(ldtk_entities(l, "Box", "Things")), 1, "on a layer");
    test_same(array_length(ldtk_entities(l, "Box", "Solid")), 0, "not on that one");
    test_ok(ldtk_entity_at(l, 40, 50) == e, "at a point");
    test_ok(ldtk_entity_at(l, 40, 50, "solid") == undefined, "of another kind");
    test_ok(ldtk_entity_at(l, 164 + 63, 47) == w, "at its last pixel");
    test_ok(ldtk_entity_at(l, 164 + 64, 47) == undefined, "beside it");
    test_ok(ldtk_entity(l, e.iid) == e, "by iid");
    test_ok(ldtk_entity(p, "nobody") == undefined, "none");
}

function test_ints() {
    var p = global.test.worlds, l = ldtk_level(p, "First"), g = ldtk_layer(l, "Solid"), c;
    test_same(ldtk_int_get(l, "Solid", 0, 0), 1, "a value");
    test_same(ldtk_int_get(l, "Solid", 7, 3), 2, "another");
    test_ok(ldtk_int_get(l, "Solid", -1, 0) == 0 && ldtk_int_get(l, "Solid", 16, 0) == 0 && ldtk_int_get(l, "Back", 0, 0) == 0, "nothing outside, nor on a layer without values");
    test_same(ldtk_int_at(l, "Solid", 5 * 16 + 3, 5 * 16 + 15), 3, "at a point");
    test_same(ldtk_int_name(l, g, 3), "ramp_up", "its name");
    test_ok(ldtk_int_name(l, g, 7) == "" && ldtk_int_name(l, g, 0) == "", "without a name");
    test_ok(g.values[2].group == "ramps" && g.values[0].colour == c_white, "group and colour");
    test_ok(ldtk_int_set(l, "Solid", 3, 1, "ledge") && ldtk_int_get(l, g, 3, 1) == 2, "changed by name");
    test_ok(ldtk_int_set(l, "Solid", 3, 1, 0) && ldtk_int_get(l, g, 3, 1) == 0, "changed back");
    test_ok(!ldtk_int_set(l, "Solid", 3, 1, "no such name") && !ldtk_int_set(l, "Solid", 99, 1, 1) && !ldtk_int_set(l, "Things", 1, 1, 1), "what can't be changed");
    c = ldtk_to_cell(l, "Solid", -1, 17);
    test_ok(c.x == -1 && c.y == 1, "a cell");
    c = ldtk_to_pixel(l, "Things", 2, 3);
    test_ok(c.x == 44 && c.y == 56, "the middle of a cell, with the layer's offset");
}

function test_tiles() {
    var p = global.test.tiles, l = ldtk_level(p, "Main"), t, i, j, g, bad = 0, n = 0, found, s;
    s = ldtk_layer(l, "Base").tileset;
    test_ok(s.columns == 8 && s.rows == 8 && s.spacing == 2 && s.padding == 1, "the tileset");
    t = ldtk_tile_info(s, 9);
    test_ok(t.x == 19 && t.y == 19 && array_length(t.enums) == 1 && t.enums[0] == "Hard" && t.data == "", "a tile");
    test_same(array_length(ldtk_tile_info(s, 2).enums), 2, "two enum values");
    test_same(ldtk_tile_info(s, 6).data, "a\nb", "custom data");
    test_ok(ldtk_tile_info(s, -1) == undefined, "no tile");
    // stacks: the layer Over has them at random. All the tiles together must be found
    g = ldtk_layer(ldtk_level(p, "Faded"), "Over");
    for (j = 0; j < g.rows; j++) for (i = 0; i < g.columns; i++) {
        found = ldtk_tiles(g.level, g, i, j);
        n += array_length(found);
        if (array_length(found) > 0) if (found[array_length(found) - 1].tile_id != ldtk_tile_get(g.level, g, i, j)) bad++;
    }
    test_ok(n >= 40 && bad == 0, "stacked tiles: " + string(n));
    test_same(ldtk_tile_get(l, "Base", -1, 0), -1, "none outside");
    found = ldtk_tiles(ldtk_level(p, "Faded"), "Ground", 0, 0);
    if (test_ok(array_length(found) > 0, "tiles that rules made")) test_near(found[0].opacity, 0.5, "their opacity");
}

function test_changing() {
    var p = ldtk_load("test/tiles.ldtk"), l, i, j, k, m, t, g, z, names = ["Base", "Big"], model;
    if (!test_ok(p != undefined, "loads")) return;
    l = ldtk_level(p, "Offsets");
    model = ldtk_level(global.test.tiles, "Main");
    // turn a level's layer into another level's, tile by tile, with drawing in between
    for (k = 0; k < 2; k++) {
        g = ldtk_layer(l, names[k]);
        z = ldtk_layer(model, names[k]);
        g.x = 0;
        g.y = 0;
        g.clip = [0, 0, 300, 190];
        for (j = 0; j < g.rows; j++) {
            for (i = 0; i < g.columns; i++) {
                ldtk_tile_set(l, g, i, j, -1);
                t = i < z.columns && j < z.rows ? ldtk_tiles(model, z, i, j) : [];
                for (m = 0; m < array_length(t); m++) ldtk_tile_set(l, g, i, j, t[m].tile_id, t[m].flip_x, t[m].flip_y, t[m].opacity, true);
            }
            m = test_canvas(0, 0, 60, 60);
            ldtk_draw_layer(l, g);
            test_canvas_end();
            surface_free(m);
        }
        global.test.pair = [l, model, names[k]];
        if (ldtk_ready(p)) test_twice("changed_" + names[k], 270, 180, function() { ldtk_draw_layer(global.test.pair[0], global.test.pair[2]); }, function() { ldtk_draw_layer(global.test.pair[1], global.test.pair[2]); });
    }
    test_ok(ldtk_tile_set(l, "Base", 2, 2, 5) && array_length(ldtk_tiles(l, "Base", 2, 2)) == 1 && ldtk_tile_get(l, "Base", 2, 2) == 5, "one tile");
    test_ok(ldtk_tile_set(l, "Base", 2, 2, 7, true, false, 0.5, true) && array_length(ldtk_tiles(l, "Base", 2, 2)) == 2 && ldtk_tile_get(l, "Base", 2, 2) == 7, "one on top of it");
    test_ok(ldtk_tile_set(l, "Base", 2, 2, -1) && ldtk_tile_get(l, "Base", 2, 2) == -1, "none");
    test_ok(!ldtk_tile_set(l, "Base", 200, 2, 1) && !ldtk_tile_set(l, "Plain", 2, 2, 1), "what can't be changed");
    ldtk_free(p);
}

// ---- the cell index against the old way: looking through every tile of the block ------------------------

/// The tiles in a cell found the old way, each [tile_id, flips, opacity].
function test_scan_tiles(l, cell_x, cell_y) {
    var out = [], cell, i, j, list, t, first, last, blocks;
    if (cell_x < 0 || cell_y < 0 || cell_x >= l.columns || cell_y >= l.rows) return out;
    cell = cell_y * l.columns + cell_x;
    blocks = __ldtk_blocks(l);
    first = l.__flat ? floor(cell_y / __LDTK_BLOCK) * l.__across + floor(cell_x / __LDTK_BLOCK) : 0;
    last = l.__flat ? first : array_length(blocks) - 1;
    for (i = first; i <= last; i++) {
        list = blocks[i].list;
        for (j = 0; j < array_length(list); j++) {
            t = list[j];
            if (t[7] == cell) array_push(out, [t[5], t[4], t[6]]);
        }
    }
    return out;
}

/// ldtk_tile_set as it was before the index, for comparing.
function test_old_set(l, cell_x, cell_y, tile_id, flip_x, flip_y, opacity, stack) {
    var cell, i, j, list, blocks, first, last, put, t, s, g, at = undefined;
    if (l.tileset == undefined || cell_x < 0 || cell_y < 0 || cell_x >= l.columns || cell_y >= l.rows) return false;
    s = l.tileset;
    g = l.grid;
    cell = cell_y * l.columns + cell_x;
    blocks = __ldtk_blocks(l);
    first = l.__flat ? floor(cell_y / __LDTK_BLOCK) * l.__across + floor(cell_x / __LDTK_BLOCK) : 0;
    last = l.__flat ? first : array_length(blocks) - 1;
    for (i = first; i <= last; i++) {
        list = blocks[i].list;
        for (j = array_length(list) - 1; j >= 0; j--) {
            if (list[j][7] == cell) {
                if (at == undefined) at = [i, j + 1];
                if (stack) continue;
                array_delete(list, j, 1);
                __ldtk_block_drop(blocks[i]);
                if (at[0] == i) at[1]--;
            }
        }
    }
    l.__top = undefined;   // the index is made again at the next question
    l.__many = undefined;
    if (tile_id < 0) return true;
    if (at == undefined) at = [last, array_length(blocks[last].list)];
    t = __ldtk_tile_corner(s, tile_id);
    put = [__ldtk_tile_place(l, cell_x * g, flip_x, false), __ldtk_tile_place(l, cell_y * g, flip_y, true), t[0], t[1], (flip_x ? 1 : 0) + (flip_y ? 2 : 0), tile_id, opacity, cell];
    array_insert(blocks[at[0]].list, at[1], put);
    __ldtk_block_drop(blocks[at[0]]);
    return true;
}

/// How many cells of a layer (and one cell around it) answer differently through ldtk_tiles / ldtk_tile_get than the old search.
function test_layer_differs(l) {
    var bad = 0, i, j, k, a, b, top;
    for (j = -1; j <= l.rows; j++) for (i = -1; i <= l.columns; i++) {
        a = ldtk_tiles(l.level, l, i, j);
        b = test_scan_tiles(l, i, j);
        top = array_length(b) == 0 ? -1 : b[array_length(b) - 1][0];
        if (ldtk_tile_get(l.level, l, i, j) != top || array_length(a) != array_length(b)) { bad++; continue; }
        for (k = 0; k < array_length(a); k++) {
            if (a[k].tile_id != b[k][0] || a[k].flip_x != (b[k][1] mod 2 == 1) || a[k].flip_y != (b[k][1] >= 2) || a[k].opacity != b[k][2]) { bad++; break; }
        }
    }
    return bad;
}

/// Whether two layers hold the same tiles in the same order, block by block.
function test_same_blocks(a, b) {
    var x1 = __ldtk_blocks(a), x2 = __ldtk_blocks(b), i, j;
    if (array_length(x1) != array_length(x2)) return false;
    for (i = 0; i < array_length(x1); i++) {
        if (array_length(x1[i].list) != array_length(x2[i].list)) return false;
        for (j = 0; j < array_length(x1[i].list); j++) if (!array_equals(x1[i].list[j], x2[i].list[j])) return false;
    }
    return true;
}

function test_tile_index() {
    var files = ["test/tiles.ldtk", "test/worlds.ldtk", "levels/hills.ldtk"], f, p, q, i, j, k, l, la, lb, bad, cells, layers, n, ops, cx, cy, tid, st, ra, rb, fx, fy, op, same, seen = { flat: 0, loose: 0, stacked: 0, auto: 0 };
    random_set_seed(31);
    for (f = 0; f < array_length(files); f++) {
        p = ldtk_load(files[f]);
        q = ldtk_load(files[f]);
        if (!test_ok(p != undefined && q != undefined, files[f] + " loads")) continue;
        bad = 0; cells = 0; layers = 0; same = true; ops = 0;
        for (i = 0; i < array_length(p.levels); i++) {
            ldtk_level_load(p.levels[i]);
            ldtk_level_load(q.levels[i]);
            for (j = 0; j < array_length(p.levels[i].layers); j++) {
                la = p.levels[i].layers[j];
                lb = q.levels[i].layers[j];
                if (la.kind == "Entities") continue;
                __ldtk_blocks(la);
                if (la.__flat) seen.flat++; else seen.loose++;
                if (la.kind != "Tiles") seen.auto++;
                layers++;
                cells += (la.columns + 2) * (la.rows + 2);
                bad += test_layer_differs(la);
                for (n = 0; n < la.columns * la.rows; n++) if (array_length(test_scan_tiles(la, n mod la.columns, n div la.columns)) > 1) { seen.stacked++; break; }
                if (la.tileset == undefined) continue;
                // the same changes through the new ldtk_tile_set and the old one: set, stack, remove, outside the layer
                for (k = 0; k < 60; k++) {
                    cx = irandom_range(-1, la.columns);
                    cy = irandom_range(-1, la.rows);
                    tid = choose(-1, irandom(20), irandom(20), irandom(20));
                    st = irandom(3) == 0;
                    fx = irandom(1) == 1;
                    fy = irandom(1) == 1;
                    op = choose(1, 0.5);
                    ra = ldtk_tile_set(la.level, la, cx, cy, tid, fx, fy, op, st);
                    rb = test_old_set(lb, cx, cy, tid, fx, fy, op, st);
                    if (ra != rb) same = false;
                    ops++;
                    // reads in between, so the index is used while it changes
                    if (k mod 7 == 0) bad += ldtk_tile_get(la.level, la, cx, cy) != ldtk_tile_get(lb.level, lb, cx, cy);
                }
                if (!test_same_blocks(la, lb)) same = false;
                bad += test_layer_differs(lb);
                bad += test_layer_differs(la);
            }
        }
        // and after the level is read again
        for (i = 0; i < array_length(p.levels); i++) {
            ldtk_level_unload(p.levels[i]);
            ldtk_level_load(p.levels[i]);
            for (j = 0; j < array_length(p.levels[i].layers); j++) if (p.levels[i].layers[j].kind != "Entities") bad += test_layer_differs(p.levels[i].layers[j]);
        }
        test_ok(same, files[f] + ": the changes leave the same tiles in the same order as before the index");
        test_same(bad, 0, files[f] + ": " + string(layers) + " layers, " + string(cells) + " cells as the full search finds them, also after " + string(ops) + " changes");
        ldtk_free(p);
        ldtk_free(q);
    }
    test_ok(seen.flat > 0 && seen.loose > 0 && seen.stacked > 0 && seen.auto > 0, "flat, loose, stacked and auto-layer tiles were all checked: " + json_stringify(seen));
}

// ---- drawing ---------------------------------------------------------------------------------------

/// A part of a level looks like that part of the whole level: nothing is left out at the edges.
function test_view() {
    var i, j, whole, part, cut, _x, _y, w, h, n, names = ["Main", "Offsets", "Faded", "Repeat4"], l;
    random_set_seed(9);
    for (i = 0; i < array_length(names); i++) {
        l = ldtk_level(global.test.tiles, names[i]);
        whole = test_canvas(-30, -30, 400, 290);
        ldtk_draw(l);
        test_canvas_end();
        for (j = 0; j < 6; j++) {
            w = 40 + irandom(60);
            h = 40 + irandom(60);
            _x = irandom(400 - w);
            _y = irandom(290 - h);
            part = test_canvas(_x - 30, _y - 30, w, h);
            ldtk_draw(l);
            test_canvas_end();
            cut = surface_create(w, h);
            gpu_set_blendenable(false);   // browsers would mix it with what is there
            surface_copy_part(cut, 0, 0, whole, _x, _y, w, h);
            gpu_set_blendenable(true);
            n = test_compare(cut, part);
            if (!test_ok(n == 0, names[i] + ": " + string(n) + " pixels differ in a part of it")) test_save_surface(part, "part_" + names[i]);
            surface_free(part);
            surface_free(cut);
        }
        surface_free(whole);
        whole = test_canvas(90000, 90000, 100, 100);
        test_same(ldtk_draw(l), 0, names[i] + " far away costs nothing");
        test_canvas_end();
        surface_free(whole);
    }
    global.test.pair = [ldtk_level(global.test.tiles, "Main")];
    test_twice("moved", 370, 260, function() { ldtk_draw(global.test.pair[0], 30, 40); }, function() {
        var w = matrix_get(matrix_world);
        matrix_set(matrix_world, matrix_build(20, 30, 0, 0, 0, 0, 1, 1, 1));
        ldtk_draw(global.test.pair[0], 10, 10);
        test_same(matrix_get(matrix_world)[12], 20, "the world matrix is put back");
        matrix_set(matrix_world, w);
    });
    test_twice("layer_by_layer", 330, 210, function() { ldtk_draw(global.test.pair[0]); }, function() {
        ldtk_draw_background(global.test.pair[0]);
        for (var i = 0; i < array_length(global.test.pair[0].layers); i++) ldtk_draw_layer(global.test.pair[0], i);
    });
    test_twice("hidden", 330, 210, function() {
        ldtk_layer(global.test.pair[0], "Ground").shown = false;
        ldtk_draw(global.test.pair[0]);
        ldtk_layer(global.test.pair[0], "Ground").shown = true;
    }, function() {
        ldtk_draw_background(global.test.pair[0]);
        for (var i = 0; i < array_length(global.test.pair[0].layers); i++) if (global.test.pair[0].layers[i].name != "Ground") ldtk_draw_layer(global.test.pair[0], i);
    });
}

/// The formula of LDtk's editor: the middle of the view times the factor, less half the layer when it doesn't scale.
function test_parallax() {
    var l = ldtk_level(global.test.worlds, "First"), a, b, c = global.test.camera, i, places = [[128, 64], [70, 50], [190, 85]], k, g, n;
    for (i = 0; i < 3; i++) for (k = 0; k < 2; k++) {
        g = ldtk_layer(l, k == 0 ? "Back" : "Far");
        a = test_canvas(places[i][0] - 60, places[i][1] - 40, 120, 80);
        ldtk_draw_layer(l, g);
        test_canvas_end();
        // the same with the view moved by hand
        if (k == 0) b = test_canvas(places[i][0] - 60 - (places[i][0] * 0.5 - 64), places[i][1] - 40 - (places[i][1] * 0.25 - 16), 120, 80);
        else {
            // half as large around the point the view looks at
            b = surface_create(120, 80);
            surface_set_target(b);
            draw_clear_alpha(c_gray, 1);
            camera_set_view_pos(c, places[i][0] - 120, places[i][1] - 80);
            camera_set_view_size(c, 240, 160);
            camera_apply(c);
        }
        g.parallax_x = 0;
        g.parallax_y = 0;
        ldtk_draw_layer(l, g);
        g.parallax_x = 0.5;
        g.parallax_y = k == 0 ? 0.25 : 0.5;
        test_canvas_end();
        n = test_compare(a, b);
        test_ok(n <= (k == 0 ? 0 : 200), g.name + ", view " + string(i) + ": " + string(n) + " pixels differ");
        surface_free(a);
        surface_free(b);
    }
    // it ends where the level ends
    a = test_canvas(-60, 24, 120, 40);
    ldtk_draw_layer(l, "Back");
    test_canvas_end();
    b = test_canvas(-60, 24, 120, 40);
    test_canvas_end();
    n = test_compare(a, b);
    test_ok(n > 200 && n <= 60 * 16, "inside the level only: " + string(n));
    surface_free(a);
    surface_free(b);
}

/// Pictures behind a level: LDtk's own export has only the repeated ones right, so points of the others are worked out here.
function test_backgrounds() {
    var names = ["Cover0", "Contain1", "CoverDirty2", "Unscaled3"], i, j, s, l, b, c, d, _x, _y, u, v, p, bad;
    p = test_canvas(0, 0, 50, 40);
    draw_sprite(ldtk_level(global.test.tiles, "Unscaled3").__image.sprite, 0, 0, 0);
    test_canvas_end();
    for (i = 0; i < 4; i++) {
        l = ldtk_level(global.test.tiles, names[i]);
        b = l.background_image;
        s = test_canvas(0, 0, 170, 120);
        ldtk_draw_background(l);
        test_canvas_end();
        bad = 0;
        for (j = 0; j < 400; j++) {
            _x = (j * 37) mod 170;
            _y = (j * 53) mod 120;
            u = (_x + 0.5 - b.x) / b.scale_x;
            v = (_y + 0.5 - b.y) / b.scale_y;
            c = l.background;
            if (u >= 0 && v >= 0 && u < b.crop_width && v < b.crop_height) {
                u += b.crop_x;
                v += b.crop_y;
                if (abs(u - round(u)) < 0.01 || abs(v - round(v)) < 0.01) continue;   // the edge of a pixel may round either way
                c = surface_getpixel(p, floor(u), floor(v));
            }
            d = surface_getpixel(s, _x, _y);
            if (abs(colour_get_red(c) - colour_get_red(d)) > 3 || abs(colour_get_green(c) - colour_get_green(d)) > 3 || abs(colour_get_blue(c) - colour_get_blue(d)) > 3) bad++;
        }
        if (!test_ok(bad == 0, names[i] + ": " + string(bad) + " wrong points")) test_save_surface(s, names[i]);
        surface_free(s);
    }
    surface_free(p);
}

/// Entities as LDtk shows them. The picture is saved, to look at.
function test_entity_pictures() {
    var l = ldtk_level(global.test.worlds, "Ground"), s, c, e;
    s = test_canvas(0, 0, 256, 128);
    ldtk_draw_background(l);
    ldtk_draw_entities(l);
    ldtk_draw_ints(l, "Solid", 0, 0, 0.3);
    test_canvas_end();
    test_save_surface(s, "entities");
    c = l.background;
    e = ldtk_entity(l, "Stretch");
    test_ok(surface_getpixel(s, e.left + 20, e.top + 14) != c, "a stretched tile");
    e = ldtk_entity(l, "Round");
    test_ok(surface_getpixel(s, e.left + 1, e.top + 1) == c && surface_getpixel(s, e.left + 15, e.top + 10) != c, "an ellipse");
    e = ldtk_entity(l, "Cross");
    test_ok(surface_getpixel(s, e.left + 10, e.top + 10) != c && surface_getpixel(s, e.left + 10, e.top + 2) == c, "a cross");
    test_ok(surface_getpixel(s, 7, 40) != c, "values in their colours");
    surface_free(s);
    e.shown = false;
    s = test_canvas(0, 0, 256, 128);
    ldtk_draw_background(l);
    ldtk_draw_entities(l, "Things");
    test_canvas_end();
    test_same(surface_getpixel(s, e.left + 10, e.top + 10), c, "hidden");
    e.shown = true;
    surface_free(s);
}

function test_streaming() {
    var p = ldtk_load("test/worlds.ldtk"), i, l, names = "", s, n;
    if (!test_ok(p != undefined, "loads")) return;
    for (i = 0; i < 10; i++) {
        l = ldtk_world_update(p, 0, 0, 200, 100, 100, undefined, 1);
        if (l == undefined) break;
        names += l.name + " ";
    }
    test_ok(i == 4, "one after the other, near ones only: " + names);
    s = test_canvas(0, 0, 200, 100);
    n = ldtk_world_draw(p, undefined, 1);
    test_canvas_end();
    surface_free(s);
    if (ldtk_ready(p)) test_ok(n > 0, "they are drawn");
    l = ldtk_world_update(p, 5000, 5000, 100, 100, 100, undefined, 1);
    if (test_ok(l != undefined, "a far one")) test_ok(l.name == "Alone" && l.loaded && !__ldtk_find_level(p, "Ground").loaded, "the others go");
    l = ldtk_world_update(p, 0, 0, 200, 100, 100, 1, 1);
    if (test_ok(l != undefined, "one depth")) test_same(l.name, "Sky", "only that one");
    test_ok(ldtk_world_update(p, 0, 0, 1, 1, 1, 0, 9) == undefined, "no such world");
    ldtk_free(p);
}

// ---- solid -----------------------------------------------------------------------------------------

function test_collider(more = undefined) {
    var o = { world: 1, solid: ["wall"], one_way: ["ledge"], shapes: { ramp_up: [0, 1, 1, 0, 1, 1], ramp_down: [0, 0, 1, 1, 0, 1] } }, names, i;
    if (more != undefined) {
        names = struct_get_names(more);
        for (i = 0; i < array_length(names); i++) o[$ names[i]] = more[$ names[i]];
    }
    return new LdtkCollider(global.test.worlds, o);
}

function test_solid() {
    var p = global.test.worlds, l = ldtk_level(p, "Ground"), c = test_collider(), r, q;
    r = c.point(5, 5);
    if (test_ok(r != undefined, "a wall")) test_ok(r.level == l && r.layer.name == "Solid" && r.cell_x == 0 && r.value == 1 && r.entity == undefined, "what it is");
    test_ok(c.point(40, 40) == undefined, "nothing");
    r = c.point(256 + 5, 5);
    if (test_ok(r != undefined, "in the next level")) test_same(r.level.name, "Right", "which one");
    test_ok(c.point(4 * 16 + 28, 5 * 16 + 12) != undefined && c.point(5 * 16 + 3, 5 * 16 + 3) == undefined, "a ramp is half solid");
    test_ok(c.point(100, -20) == undefined, "nothing from another depth");
    q = test_collider({ world_depth: 1, solid: undefined });
    test_ok(q.point(70, -20) != undefined && q.point(130, -20) == undefined, "another depth, all values");
    q = test_collider({ solid: ["ramps"], shapes: {}, one_way: [] });
    test_ok(q.point(5 * 16 + 3, 5 * 16 + 3) != undefined && q.point(5, 5) == undefined, "a group of values");
    q = test_collider({ solid: [2], one_way: [] });
    test_ok(q.point(7 * 16 + 5, 3 * 16 + 5) != undefined && q.point(5, 5) == undefined, "a number");
    q = test_collider({ layers: ["none"] });
    test_ok(q.point(5, 5) == undefined, "other layers only");
    test_ok(c.rectangle(16, 16, 90, 20) == undefined && c.rectangle(15, 16, 90, 20) != undefined, "a rectangle lies against the wall");
    test_ok(c.circle(26, 26, 9.9) == undefined && c.circle(26, 26, 10.5) != undefined, "a circle");
    r = c.ray(50, 40, 5000, 40);
    if (test_ok(r != undefined, "a ray")) test_ok(abs(r.x - 240) < 0.01 && r.normal_x == -1, "where it hits: " + string(r.x));
    ldtk_int_set(l, "Solid", 3, 3, 1);
    test_ok(c.point(3 * 16 + 5, 3 * 16 + 5) != undefined, "a new value counts at once");
    ldtk_int_set(l, "Solid", 3, 3, 0);
    // entities, and one level in its own pixels
    q = new LdtkCollider(p, { level: ldtk_level(p, "First"), entities: ["solid"], solid: ["wall"] });
    r = q.point(164 + 60, 36);
    if (test_ok(r != undefined, "a solid entity")) {
        test_same(r.entity.name, "Wall", "which one");
        r.entity.shown = false;
        test_ok(q.point(164 + 60, 36) == undefined, "not when it is hidden");
        r.entity.shown = true;
    }
    test_ok(q.point(5, 5) != undefined && q.point(260, 5) == undefined, "only this level");
    // tiles that carry an enum value
    p = global.test.tiles;
    l = ldtk_level(p, "Tiny");
    q = new LdtkCollider(p, { level: l, solid: [], tiles: ["Hard"] });
    test_ok(q.point(20, 20) == undefined, "a tile without the value");
    ldtk_tile_set(l, "Base", 1, 1, 9);
    r = q.point(20, 20);
    if (test_ok(r != undefined, "a tile with it")) test_ok(r.tile_id == 9 && r.cell_x == 1, "which one");
    ldtk_tile_set(l, "Base", 1, 1, 4);
}

function test_moving() {
    var c = test_collider(), r, i, _x, _y, last;
    r = c.move(60, 30, 10, 14, 20, 3);
    test_ok(r.x == 80 && r.y == 33 && !r.on_floor && !r.on_wall, "free");
    r = c.move(60, 20, 10, 14, 90000, 0);
    test_near(r.x + 10, 240, "to the wall, however fast", 0.02);
    test_ok(r.on_wall && r.normal_x == -1 && r.what.cell_x == 15, "it says so");
    r = c.move(180, 20, 10, 14, 0, 900);
    test_near(r.y + 14, 112, "falls to the floor", 0.02);
    test_ok(r.on_floor, "on the floor");
    r = c.move(115, 20, 10, 14, 0, 900);
    test_near(r.y + 14, 48, "lands on the ledge", 0.02);
    r = c.move(115, 60, 10, 14, 0, -40);
    test_near(r.y, 20, "jumps through it from below", 0.02);
    // up the ramp from (64, 112) to (96, 80), over the top and down again
    _x = 40;
    _y = 112 - 14 - 1 / 128;
    for (i = 0; i < 50; i++) {
        r = c.move(_x, _y, 10, 14, 2, 1, 4);
        test_ok(r.on_floor, "on the floor, step " + string(i));
        test_near(r.x, _x + 2, "full speed, step " + string(i), 0.05);
        _x = r.x;
        _y = r.y;
        if (i == 12) {
            test_near(_y + 14, 112 - (_x + 10 - 64), "up the ramp", 0.1);
            last = _y;
            r = c.move(_x, _y, 10, 14, 0, 6, 4);
            test_ok(abs(r.y - last) < 0.05 && abs(r.x - _x) < 0.05, "doesn't slide down when it stands");
        }
    }
    test_near(_y + 14, 112, "down again", 0.1);
    // through the hole at the end of the floor into the level below
    r = c.move(227, 60, 10, 14, 0, 40);
    r = c.move(r.x, r.y, 10, 14, 0, 40);
    test_ok(r.y > 130, "through the border of two levels: " + string(r.y));
}

/// A box that walks at random never ends up inside something.
function test_walks() {
    var c = test_collider({ one_way: [] }), j, _x = 40, _y = 40, r, bad = 0, l = ldtk_level(global.test.worlds, "Ground"), i;
    random_set_seed(21);
    ldtk_int_set(l, "Solid", 14, 7, 1);   // the hole
    for (i = 0; i < 16; i++) ldtk_int_set(l, "Solid", i, 0, 1);   // and the top
    for (j = 0; j < 1500; j++) {
        r = c.move(_x, _y, 8, 10, random_range(-40, 40), random_range(-40, 40), j mod 3 == 0 ? undefined : (j mod 3) * 2);
        _x = r.x;
        _y = r.y;
        if (c.rectangle(_x, _y, 8, 10) != undefined || _x < 16 || _y < 16 || _x > 232 || _y > 102) bad++;
    }
    ldtk_int_set(l, "Solid", 14, 7, 0);
    for (i = 1; i < 15; i++) ldtk_int_set(l, "Solid", i, 0, 0);
    test_same(bad, 0, "always in the free");
}

// ---- the rest --------------------------------------------------------------------------------------

function test_broken() {
    var g = __ldtk_global(), t = __ldtk_text("test/tiles.ldtk"), i, p, n, texts, s, bad = 0;
    g.quiet = true;
    test_ok(ldtk_load("test/not here.ldtk") == undefined && ldtk_error() != "", "a file that isn't there");
    texts = ["", "{", "[]", "{}", "{\"defs\":{}}", "{\"defs\":[],\"levels\":[]}", "{\"defs\":{},\"levels\":[]}", "<map/>", "{\"jsonVersion\":\"0.9.3\",\"defs\":{},\"levels\":[]}"];
    for (i = 0; i < array_length(texts); i++) test_ok(ldtk_load_text(texts[i], "") == undefined && ldtk_error() != "", "not a project: " + texts[i]);
    test_ok(string_pos("older", ldtk_error()) > 0, "an old one says so");
    // an empty one is allowed, and strange contents don't stop the game
    texts = ["{\"jsonVersion\":\"1.5.3\",\"defs\":{},\"levels\":[]}", "{\"jsonVersion\":\"1.5.3\",\"defs\":{\"layers\":5,\"tilesets\":[{}]},\"levels\":[{},{\"layerInstances\":[{}]},{\"pxWid\":\"x\",\"layerInstances\":[{\"__type\":\"Tiles\",\"entityInstances\":[{}]}]}]}"];
    for (i = 0; i < array_length(texts); i++) {
        p = ldtk_load_text(texts[i], "");
        if (!test_ok(p != undefined, "an odd one: " + ldtk_error())) continue;
        s = test_canvas(0, 0, 32, 32);
        for (n = 0; n < array_length(p.levels); n++) ldtk_draw(p.levels[n]);
        test_canvas_end();
        surface_free(s);
        ldtk_free(p);
        ldtk_free(p);   // twice does nothing
    }
    // cut off anywhere
    n = string_length(t);
    for (i = 1; i < 12; i++) {
        p = ldtk_load_text(string_copy(t, 1, floor(n * i / 12)), "test/");
        if (p != undefined) bad++;
        ldtk_free(p);
    }
    test_same(bad, 0, "cut off");
    // a level file and a picture that are gone
    t = string_replace(__ldtk_text("test/worlds.ldtk"), "worlds/Second.ldtkl", "worlds/gone.ldtkl");
    p = ldtk_load_text(string_replace_all(t, "tiles.png", "gone.png"), "test/");
    if (test_ok(p != undefined, "loads without a picture")) {
        test_ok(ldtk_level(p, "Second") == undefined && string_pos("gone.ldtkl", ldtk_error()) > 0, "a level file that is gone");
        s = test_canvas(0, 0, 32, 32);
        ldtk_draw(ldtk_level(p, "First"));
        test_canvas_end();
        surface_free(s);
        ldtk_free(p);
    }
    ldtk_free(undefined);
    g.quiet = false;
}

function test_own_sprites() {
    var s = surface_create(144, 144), own, a;
    surface_set_target(s);
    draw_clear_alpha(c_red, 1);
    surface_reset_target();
    own = sprite_create_from_surface(s, 0, 0, 144, 144, false, false, 0, 0);
    surface_free(s);
    global.test.own = own;
    a = ldtk_load("test/tiles.ldtk", { images: { "tiles.png": own } });
    if (test_ok(a != undefined, "with a sprite of the game")) {
        test_same(a.tilesets[0].image.sprite, own, "it is used");
        ldtk_free(a);
        test_ok(sprite_exists(own), "and isn't deleted with the project");
    }
    a = ldtk_load("test/worlds.ldtk", { images: function(path) { global.test.seen += path + " "; return path == "test/tiles.png" ? global.test.own : undefined; } });
    if (test_ok(a != undefined, "from a function")) {
        test_same(a.tilesets[0].image.sprite, own, "it is used too");
        test_ok(string_pos("LdtkIcons", global.test.seen) > 0, "LDtk's icons are asked for: " + global.test.seen);
        ldtk_free(a);
    }
    sprite_delete(own);
}

function test_instances() {
    var p = ldtk_load("test/worlds.ldtk"), a, b, l, made, m;
    if (!test_ok(p != undefined, "loads")) return;
    l = ldtk_level(p, "First");
    made = ldtk_spawn(l, { objects: { Box: obj_test_thing, solid: obj_test_thing }, x: 100, y: 200 });
    if (!test_ok(array_length(made) == 2, "by name and by tag")) return;
    a = made[0];
    b = made[1];
    test_ok(a.ldtk.name == "Box" && a.ldtk.instance == a && b.ldtk.name == "Wall", "they know their entity");
    test_ok(a.in_create == -7 && a.words == ldtk_field(a.ldtk, "words") && a.called == 1, "fields are there in Create, and on_ldtk_ready runs");
    // whatever the sprite's size and origin: it covers the entity
    test_ok(abs(a.bbox_left - (100 + a.ldtk.left)) <= 1 && abs(b.bbox_left - (100 + b.ldtk.left)) <= 1, "where the entity is: " + string(b.bbox_left));
    test_near(b.sprite_height, 16, "as large as it", 0.01);
    test_same(a.friend, noone, "a friend that isn't there yet");
    test_same(array_length(ldtk_spawn(l, { objects: { Box: obj_test_thing, solid: obj_test_thing } })), 0, "never twice");
    m = ldtk_spawn(ldtk_level(p, "Second"), { objects: function(e) { return e.name == "Box" ? obj_test_thing : undefined; }, scale: false });
    if (test_ok(array_length(m) == 1, "from a function")) {
        test_ok(m[0].friend == a && a.friend == m[0], "friends across levels");
        test_ok(a.friends[0] == a && a.friends[1] == m[0] && a.friends[2] == noone, "in arrays");
        test_ok(m[0].image_xscale == 1 && m[0].x == m[0].ldtk.x, "without scaling");
    }
    ldtk_level_unload(l);
    test_same(instance_number(obj_test_thing), 1, "they go with the level");
    ldtk_free(p);
    test_same(instance_number(obj_test_thing), 0, "and with the project");
}

/// The GameMaker layers of ldtk_place draw the same picture as ldtk_draw.
function test_placed() {
    var p = ldtk_load("test/tiles.ldtk"), l = ldtk_level(p, "Main"), found = [];
    ldtk_place(l, { x: 7, y: 9, depth: 50 });
    with (obj_ldtk_layer) if (level == l) array_push(found, id);
    array_sort(found, function(a, b) { return layer_get_depth(b.layer) - layer_get_depth(a.layer); });
    test_same(array_length(found), array_length(l.layers), "a GameMaker layer for each layer");
    if (array_length(found) > 0) test_same(layer_get_depth(found[0].layer), 50, "the depth of the backmost one");
    test_ok(layer_exists(ldtk_place_layer(l, "Base")) && ldtk_place_layer(l, "none") == -1, "found by name");
    global.test.pair = [l, found];
    if (ldtk_ready(p)) test_twice("placed", 340, 220, function() { ldtk_draw(global.test.pair[0], 7, 9); }, function() {
        var i, found = global.test.pair[1];
        for (i = 0; i < array_length(found); i++) with (found[i]) event_perform(ev_draw, 0);
    });
    ldtk_free(p);
    test_same(instance_number(obj_ldtk_layer), 0, "they go with the project");
}

/// A level of 200 x 100 cells, full of tiles.
function test_speed() {
    var t, p, l, a, b, i, s, steps = 0, parts = [], text;
    for (i = 0; i < 20000; i++) array_push(parts, "{\"px\":[" + string((i mod 200) * 16) + "," + string(floor(i / 200) * 16) + "],\"src\":[" + string(1 + 18 * (i mod 8)) + ",1],\"f\":" + string(i mod 4) + ",\"t\":" + string(i mod 8) + ",\"d\":[" + string(i) + "],\"a\":1}");
    text = "{\"jsonVersion\":\"1.5.3\",\"defs\":{\"tilesets\":[{\"uid\":1,\"identifier\":\"T\",\"relPath\":\"tiles.png\",\"tileGridSize\":16,\"spacing\":2,\"padding\":1,\"__cWid\":8,\"__cHei\":8}]},\"levels\":[{\"identifier\":\"Large\",\"iid\":\"a\",\"pxWid\":3200,\"pxHei\":1600,\"layerInstances\":[{\"__identifier\":\"L\",\"__type\":\"Tiles\",\"__cWid\":200,\"__cHei\":100,\"__gridSize\":16,\"__opacity\":1,\"visible\":true,\"__tilesetDefUid\":1,\"gridTiles\":["
        + string_join_ext(",", parts) + "]}]}]}";
    t = get_timer();
    p = ldtk_load_text(text, "test/");
    a = (get_timer() - t) / 1000;
    if (!test_ok(p != undefined, "loads: " + ldtk_error())) return;
    if (ldtk_ready(p)) {
        l = p.levels[0];
        s = test_canvas(100, 100, 1280, 720);
        t = get_timer();
        ldtk_draw(l);
        b = (get_timer() - t) / 1000;
        t = get_timer();
        for (i = 0; i < 100; i++) steps = ldtk_draw(l, -i, 0);
        t = (get_timer() - t) / 100000;
        test_canvas_end();
        surface_free(s);
        test_log("     20000 tiles: loads in " + string(a) + " ms, first draw " + string(b) + " ms, then " + string(t) + " ms with " + string(steps) + " drawing steps");
        test_ok(steps > 0 && steps <= 24, "few drawing steps: " + string(steps));
    }
    ldtk_free(p);
}

function test_freeing() {
    var t = global.test, i, names = struct_get_names(t.pics);
    for (i = 0; i < array_length(t.maps); i++) ldtk_free(t.maps[i]);
    for (i = 0; i < array_length(names); i++) sprite_delete(t.pics[$ names[i]]);
    t.maps = [];
    t.pics = {};
    test_same(array_length(struct_get_names(__ldtk_global().images)), 0, "no picture is left");
    test_same(ldtk_draw(undefined), 0, "nothing to draw");
}
