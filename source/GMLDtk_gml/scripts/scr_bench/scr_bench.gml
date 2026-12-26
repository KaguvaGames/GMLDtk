// The speed test: GMLDtk against GameMaker's own tilemap on the same map. Start the game with -bench (GMLDTK_BENCH=1,
// ?bench=1 in a browser). The table goes to gmldtk_bench.txt in the save folder, and to the output as "[gmldtk] BENCH".
// Nothing in here is needed to use GMLDtk.

#macro BENCH_ROUNDS 9       // each timed case runs this often after 2 rounds to warm up; the middle value counts
#macro BENCH_WINDOW 2       // seconds in each frame-rate window
#macro BENCH_WINDOWS 6      // frame-rate windows, taken in turns: GMLDtk, built-in, GMTiled, ...

function bench_median(list) {
    array_sort(list, true);
    return list[floor(array_length(list) / 2)];
}

/// Runs f(i) 2 + BENCH_ROUNDS times and gives the middle time in ms.
function bench_time(f) {
    var list = [], i, t;
    for (i = 0; i < 2 + BENCH_ROUNDS; i++) {
        t = get_timer();
        f(i);
        t = (get_timer() - t) / 1000;
        if (i >= 2) array_push(list, t);
    }
    return bench_median(list);
}

/// Memory in use in bytes, or -1 where the runner doesn't say.
function bench_memory() {
    var m = -1;
    try { m = debug_event("DumpMemory", true); } catch (e) { return -1; }
    if (is_struct(m) && is_real(m[$ "totalUsed"])) return m.totalUsed;
    return -1;
}

function bench_ms(v) {
    return v < 10 ? string_format(v, 1, 2) + " ms" : string_format(v, 1, 1) + " ms";
}

function bench_row(name, ours, theirs) {
    var b = global.bench;
    array_push(b.rows, [name, ours, theirs]);
    show_debug_message("[gmldtk] BENCH " + name + " | " + ours + " | " + theirs);
}

/// A level of 200 x 100 cells of 16 pixels, every cell filled, a quarter of them flipped each way: the text of its .ldtk file.
function bench_level_text() {
    var parts = [], i, t;
    for (i = 0; i < 20000; i++) {
        t = 1 + i mod 8;
        array_push(parts, "{\"px\":[" + string((i mod 200) * 16) + "," + string(floor(i / 200) * 16) + "],\"src\":[" + string(1 + 18 * (t mod 8)) + "," + string(1 + 18 * (t div 8)) + "],\"f\":" + string(i mod 4) + ",\"t\":" + string(t) + ",\"d\":[" + string(i) + "],\"a\":1}");
    }
    return "{\"jsonVersion\":\"1.5.3\",\"defs\":{\"tilesets\":[{\"uid\":1,\"identifier\":\"T\",\"relPath\":\"tiles.png\",\"tileGridSize\":16,\"spacing\":2,\"padding\":1,\"__cWid\":8,\"__cHei\":8}]},\"levels\":[{\"identifier\":\"Large\",\"iid\":\"a\",\"pxWid\":3200,\"pxHei\":1600,\"layerInstances\":[{\"__identifier\":\"L\",\"__type\":\"Tiles\",\"__cWid\":200,\"__cHei\":100,\"__gridSize\":16,\"__opacity\":1,\"visible\":true,\"__tilesetDefUid\":1,\"gridTiles\":["
        + string_join_ext(",", parts) + "]}]}]}";
}

/// GameMaker's own tilemap with the same tiles as the large level.
function bench_builtin(level) {
    var lay = layer_create(50, "bench_tiles"), tm = layer_tilemap_create(lay, 0, 0, ts_bench, 200, 100), cx, cy, t, d, i;
    for (cy = 0; cy < 100; cy++) for (cx = 0; cx < 200; cx++) {
        t = ldtk_tile_get(level, 0, cx, cy);
        if (t < 0) continue;
        i = cy * 200 + cx;
        d = tile_set_index(0, max(1, t));   // GameMaker leaves the first tile of a tileset empty
        d = tile_set_mirror(d, (i mod 4) & 1);
        d = tile_set_flip(d, (i mod 4) & 2);
        tilemap_set(tm, d, cx, cy);
    }
    return { layer: lay, map: tm, pixel_width: 3200, pixel_height: 1600 };
}

function bench_begin() {
    global.bench = { rows: [], stage: 0, window: 0, frames: 0, start: 0, x: 0, y: 0, ours: [], theirs: [], project: undefined, map: undefined, builtin: undefined, done: false, text: bench_level_text(), split: [], detail: "" };
    var b = global.bench, s = surface_create(1280, 720), a, r;

    // loading: the demo's project with its first level, and the large level, each until it has been drawn once
    a = bench_time(function(i) {
        var p = ldtk_load("levels/hills.ldtk"), l = ldtk_level(p, 0);
        ldtk_level_load(l);
        var s = surface_create(1280, 720);
        surface_set_target(s); ldtk_draw(l); surface_reset_target();
        surface_free(s); ldtk_free(p);
    });
    bench_row("Load + first draw, small level (44x18 cells, 6 layers)", bench_ms(a), "-");
    a = bench_time(function(i) {
        var p = ldtk_load_text(global.bench.text, "test/"), l = p.levels[0];
        var s = surface_create(1280, 720);
        surface_set_target(s); ldtk_draw(l); surface_reset_target();
        surface_free(s); ldtk_free(p);
    });
    bench_row("Load + first draw, large level (200x100)", bench_ms(a), "-");

    // where the large level's load time goes
    a = bench_time(function(i) { json_parse(global.bench.text); });
    show_debug_message("[gmldtk] BENCH detail json_parse alone: " + bench_ms(a));
    bench_time(function(i) {
        var t = get_timer(), p = ldtk_load_text(global.bench.text, "test/"), l = p.levels[0], s;
        var t1 = get_timer();
        __ldtk_blocks(l.layers[0]);
        var t2 = get_timer();
        s = surface_create(1280, 720);
        surface_set_target(s); ldtk_draw(l); surface_reset_target();
        var t3 = get_timer();
        if (i >= 2) array_push(global.bench.split, [(t1 - t) / 1000, (t2 - t1) / 1000, (t3 - t2) / 1000]);
        surface_free(s); ldtk_free(p);
    });
    var k, m0 = [], m1 = [], m2 = [];
    for (k = 0; k < array_length(b.split); k++) { array_push(m0, b.split[k][0]); array_push(m1, b.split[k][1]); array_push(m2, b.split[k][2]); }
    show_debug_message("[gmldtk] BENCH detail ldtk_load_text: " + bench_ms(bench_median(m0)) + ", tiles into blocks: " + bench_ms(bench_median(m1)) + ", first draw (vertex buffers): " + bench_ms(bench_median(m2)));
    b.detail = "json_parse alone " + bench_ms(a) + "; ldtk_load_text " + bench_ms(bench_median(m0)) + ", tiles into blocks " + bench_ms(bench_median(m1)) + ", first draw " + bench_ms(bench_median(m2));

    b.project = ldtk_load_text(b.text, "test/");
    b.map = b.project.levels[0];
    surface_set_target(s); ldtk_draw(b.map); surface_reset_target();
    // the cell index is made at the first question about a cell: its time, and the memory it takes where GameMaker tells
    var m0 = bench_memory(), t0 = get_timer();
    ldtk_tile_get(b.map, ldtk_layer(b.map, 0), 0, 0);
    t0 = (get_timer() - t0) / 1000;
    var m1 = bench_memory();
    b.detail += "; cell index made in " + bench_ms(t0) + (m0 >= 0 && m1 >= 0 ? ", " + string(round((m1 - m0) / 1024)) + " KB" : "");
    b.builtin = bench_builtin(b.map);
    b.layer = ldtk_layer(b.map, 0);

    // reading 10,000 cells
    a = bench_time(function(i) {
        var b = global.bench, l = b.layer, k, sum = 0;
        for (k = 0; k < 10000; k++) sum += ldtk_tile_get(b.map, l, k mod 200, (k div 200) mod 100);
    });
    r = bench_time(function(i) {
        var b = global.bench, tm = b.builtin.map, k, sum = 0;
        for (k = 0; k < 10000; k++) sum += tilemap_get(tm, k mod 200, (k div 200) mod 100);
    });
    bench_row("Read 10,000 tiles", bench_ms(a), bench_ms(r));

    // changing 1,000 tiles, then drawing once
    a = bench_time(function(i) {
        var b = global.bench, k, s = surface_create(1280, 720);
        for (k = 0; k < 1000; k++) ldtk_tile_set(b.map, b.layer, (k * 7) mod 200, (k * 13 + i) mod 100, 1 + (k + i) mod 40);
        surface_set_target(s); ldtk_draw(b.map); surface_reset_target();
        surface_free(s);
    });
    r = bench_time(function(i) {
        var b = global.bench, k, s = surface_create(1280, 720);
        for (k = 0; k < 1000; k++) tilemap_set(b.builtin.map, tile_set_index(0, 1 + (k + i) mod 40), (k * 7) mod 200, (k * 13 + i) mod 100);
        surface_set_target(s); draw_tilemap(b.builtin.map, 0, 0); surface_reset_target();
        surface_free(s);
    });
    bench_row("Change 1,000 tiles + draw once", bench_ms(a), bench_ms(r));
    surface_free(s);

    // then frame rates, with the camera moving over the large level (vsync off, no frame cap)
    display_reset(0, false);
    game_set_speed(5000, gamespeed_fps);
    layer_set_visible(b.builtin.layer, false);
    b.stage = 1;
    b.start = get_timer();
}

function bench_step() {
    var b = global.bench, t, ours, lay;
    if (b.done || b.stage == 0) return;
    b.frames++;
    b.x = (get_timer() / 4000) mod (b.builtin.pixel_width - 1280);
    b.y = (get_timer() / 9000) mod (b.builtin.pixel_height - 720);
    layer_x(b.builtin.layer, -b.x);
    layer_y(b.builtin.layer, -b.y);
    t = (get_timer() - b.start) / 1000000;
    if (t < BENCH_WINDOW) return;
    ours = (b.window mod 2) == 0;
    if (b.window > 0) array_push(ours ? b.ours : b.theirs, 1000 * t / b.frames);   // the first window only warms up
    b.window++;
    b.frames = 0;
    layer_set_visible(b.builtin.layer, (b.window mod 2) == 1);
    b.start = get_timer();
    if (b.window > BENCH_WINDOWS + 1) bench_end();
}

function bench_draw() {
    var b = global.bench;
    if (b.done || b.stage == 0) return;
    if ((b.window mod 2) == 0) ldtk_draw(b.map, -b.x, -b.y);
}

function bench_end() {
    var b = global.bench, f, i, text = "", ours = bench_median(b.ours), theirs = bench_median(b.theirs);
    bench_row("One frame, camera moving over the large level", bench_ms(ours), bench_ms(theirs));
    b.done = true;
    layer_set_visible(b.builtin.layer, false);
    text = "case | GMLDtk | built-in tilemap\n";
    for (i = 0; i < array_length(b.rows); i++) text += b.rows[i][0] + " | " + b.rows[i][1] + " | " + b.rows[i][2] + "\n";
    text += "detail: " + b.detail + "\n";
    text += "RESULT=DONE\n";
    if (test_web()) test_save_text("gmldtk_bench.txt", text);
    else {
        f = file_text_open_write("gmldtk_bench.txt");
        file_text_write_string(f, text);
        file_text_close(f);
    }
    show_debug_message("[gmldtk] BENCH RESULT=DONE");
    if (!test_web()) game_end();
}

function bench_gui() {
    var b = global.bench, i;
    draw_set_colour(c_white);
    draw_text(20, 20, b.done ? "Speed test finished" : "Speed test, window " + string(b.window) + " (" + ((b.window mod 2) == 0 ? "GMLDtk" : "built-in tilemap") + ")");
    for (i = 0; i < array_length(b.rows); i++) draw_text(20, 50 + i * 24, b.rows[i][0] + ": " + b.rows[i][1] + " / " + b.rows[i][2]);
}
