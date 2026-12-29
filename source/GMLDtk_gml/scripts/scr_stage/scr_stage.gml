// The demo with depth: the same three levels as a stage, cut open at the front. The earth's floors, walls and ceilings are made from the values
// of the IntGrid layer "Ground", the same values that the hero walks on; they also stop the light of the sun and of the lamps. Trees, plants,
// signs, doors and ledges are the levels' own tiles with some thickness. Only the crystals and the grass further back are added here.

#macro STAGE_W 1248     // all levels together
#macro STAGE_H 576
#macro STAGE_CAVE 288   // where the cave begins
#macro STAGE_DEEP 48

/// Makes the stage for the project that the demo has loaded
function stage_begin(project) {
    var m = { project: project, pictures: [sprite_add("levels/hills.png", 1, false, false, 0, 0), sprite_add("levels/far.png", 1, false, false, 0, 0)], atlas: -1, form: -1, front: -1, wall: -1, earth: -1, light: -1, scene: -1,
        soft: [-1, -1], glow: [-1, -1], picture: -1, land: -1, things: -1, moving: -1, far: -1, beams: -1, dust: [], time: 0, rise: -0.6, from_x: 96, sharp: 1, look: { x: 330, y: 170, z: 0, high: 288, yaw: 0, pitch: 0, fov: 3 },
        mood: 0, lamps: [], cells: [], places: {}, thing_list: [], lamp_on: 0 }, i;
    vertex_format_begin();
    vertex_format_add_position_3d();
    vertex_format_add_normal();
    vertex_format_add_texcoord();
    m.land_format = vertex_format_end();
    vertex_format_begin();
    vertex_format_add_position_3d();
    vertex_format_add_colour();
    vertex_format_add_texcoord();
    vertex_format_add_texcoord();
    vertex_format_add_texcoord();
    m.format = vertex_format_end();
    vertex_format_begin();
    vertex_format_add_position_3d();
    vertex_format_add_texcoord();
    m.far_format = vertex_format_end();
    vertex_format_begin();
    vertex_format_add_position_3d();
    vertex_format_add_colour();
    vertex_format_add_texcoord();
    m.dust_format = vertex_format_end();
    global.stage = m;
    // places in the atlas: single tiles with a gap around them (24 to 41), a tree, a door, the hero
    for (i = 16; i < 42; i++) m.places[$ "t" + string(i)] = [2 + ((i - 16) mod 12) * 20, 2 + ((i - 16) div 12) * 20, 16, 16];
    m.places.tree = [2, 64, 48, 48];
    m.places.door = [56, 64, 16, 32];
    m.places.hero0 = [80, 64, 16, 20];
    m.places.hero1 = [100, 64, 16, 20];
    stage_build();
    return m;
}

/// What is in a cell of the world, 16 pixels wide: "" air, "earth", "slope_up", "slope_down", "ledge"
function stage_cell(i, j) {
    if (i < 0 || j < 0 || i >= STAGE_W div 16 || j >= STAGE_H div 16) return j >= STAGE_H div 16 ? "earth" : "";
    return global.stage.cells[j][i];
}

/// A thing of the levels: slices of its picture from z = near to z = away, or round ones around the middle
function stage_thing(b, place, x, y, z, kind, thick, wind, from, to, seed, wide = 1, hang = false, step = 1) {
    var p = place, d, c = make_colour_rgb(frac(seed * 0.618034) * 255, frac(seed * 0.754878 + 0.3) * 255, wind * 255), a = thick / 64;
    var u0 = p[0] / 256, u1 = (p[0] + p[2]) / 256, v0 = p[1] / 256, v1 = (p[1] + p[3]) / 256, l = -p[2] / 2 * wide, r = -l, top = hang ? 0 : p[3], low = hang ? -p[3] : 0;
    for (d = from; d <= to; d += step) {
        vertex_position_3d(b, x, y, z); vertex_colour(b, c, a); vertex_texcoord(b, u0, v0); vertex_texcoord(b, l, top); vertex_texcoord(b, d, kind);
        vertex_position_3d(b, x, y, z); vertex_colour(b, c, a); vertex_texcoord(b, u1, v0); vertex_texcoord(b, r, top); vertex_texcoord(b, d, kind);
        vertex_position_3d(b, x, y, z); vertex_colour(b, c, a); vertex_texcoord(b, u1, v1); vertex_texcoord(b, r, low); vertex_texcoord(b, d, kind);
        vertex_position_3d(b, x, y, z); vertex_colour(b, c, a); vertex_texcoord(b, u0, v0); vertex_texcoord(b, l, top); vertex_texcoord(b, d, kind);
        vertex_position_3d(b, x, y, z); vertex_colour(b, c, a); vertex_texcoord(b, u1, v1); vertex_texcoord(b, r, low); vertex_texcoord(b, d, kind);
        vertex_position_3d(b, x, y, z); vertex_colour(b, c, a); vertex_texcoord(b, u0, v1); vertex_texcoord(b, l, low); vertex_texcoord(b, d, kind);
    }
}

function stage_quad(b, p, q, r, s, n, kind, more = 0) {
    static order = [0, 1, 2, 0, 2, 3];
    var list = [p, q, r, s], i, v;
    for (i = 0; i < 6; i++) {
        v = list[order[i]];
        vertex_position_3d(b, v[0], v[1], v[2]);
        if (n != undefined) vertex_normal(b, n[0], n[1], n[2]);
        vertex_texcoord(b, kind, more);
    }
}

function stage_build() {
    var m = global.stage, levels = m.project.worlds[0].levels, i, j, k, l, w = STAGE_W div 16, h = STAGE_H div 16, v, b, t, c, x0, y0, z = -STAGE_DEEP, n, list, e, r = 1, g;
    static half = 0.7071068;
    // the values of the layer Ground, in one grid for the whole world. Below the levels, and beside the cave: earth
    for (j = 0; j < h; j++) {
        m.cells[j] = [];
        for (i = 0; i < w; i++) m.cells[j][i] = j * 16 >= STAGE_CAVE ? "earth" : "";
    }
    for (k = 0; k < array_length(levels); k++) {
        l = levels[k];
        if (!l.loaded) ldtk_level_load(l);
        for (j = 0; j < l.height div 16; j++) for (i = 0; i < l.width div 16; i++) {
            v = ldtk_int_get(l, "Ground", i, j);
            m.cells[j + l.y div 16][i + l.x div 16] = v == 0 ? "" : ldtk_int_name(l, "Ground", v);
        }
    }

    b = vertex_create_buffer();
    vertex_begin(b, m.land_format);
    // the front, in pieces: they get deep one after the other
    for (i = 0; i < w; i++) stage_quad(b, [i * 16, 0, 0], [i * 16 + 16, 0, 0], [i * 16 + 16, STAGE_H + 64, 0], [i * 16, STAGE_H + 64, 0], [0, 0, 1], 0);
    for (i = 0; i < w; i++) stage_quad(b, [i * 16, STAGE_CAVE - 16, z], [i * 16 + 16, STAGE_CAVE - 16, z], [i * 16 + 16, STAGE_H, z], [i * 16, STAGE_H, z], [0, 0, 1], 2);
    // floors, ceilings and walls where earth meets air
    for (j = 0; j < h; j++) for (i = 0; i < w; i++) {
        c = stage_cell(i, j);
        x0 = i * 16;
        y0 = j * 16;
        if (c == "slope_up") stage_quad(b, [x0, y0 + 16, 0], [x0 + 16, y0, 0], [x0 + 16, y0, z], [x0, y0 + 16, z], [-half, -half, 0], 1);
        if (c == "slope_down") stage_quad(b, [x0, y0, 0], [x0 + 16, y0 + 16, 0], [x0 + 16, y0 + 16, z], [x0, y0, z], [half, -half, 0], 1);
        if (c != "earth") continue;
        n = stage_cell(i, j - 1);
        if (n == "" || n == "ledge") stage_quad(b, [x0, y0, 0], [x0 + 16, y0, 0], [x0 + 16, y0, z], [x0, y0, z], [0, -1, 0], 1);
        n = stage_cell(i, j + 1);
        if (n == "" || n == "ledge") stage_quad(b, [x0, y0 + 16, 0], [x0 + 16, y0 + 16, 0], [x0 + 16, y0 + 16, z], [x0, y0 + 16, z], [0, 1, 0], 1);
        n = stage_cell(i - 1, j);
        if (n == "" || n == "ledge" || n == "slope_down") stage_quad(b, [x0, y0, 0], [x0, y0 + 16, 0], [x0, y0 + 16, z], [x0, y0, z], [-1, 0, 0], 1);
        n = stage_cell(i + 1, j);
        if (n == "" || n == "ledge" || n == "slope_up") stage_quad(b, [x0 + 16, y0, 0], [x0 + 16, y0 + 16, 0], [x0 + 16, y0 + 16, z], [x0 + 16, y0, z], [1, 0, 0], 1);
    }
    vertex_end(b);
    vertex_freeze(b);
    m.land = b;

    // what stands in the levels
    b = vertex_create_buffer();
    vertex_begin(b, m.format);
    m.lamps = [];
    for (k = 0; k < array_length(levels); k++) {
        l = levels[k];
        for (j = 0; j < l.height div 16; j++) for (i = 0; i < l.width div 16; i++) {
            x0 = l.x + i * 16 + 8;
            y0 = l.y + j * 16 + 16;
            n = i + j * 77 + k * 1000;
            g = stage_random(n, 1);
            t = stage_tile(l, "Trees", i, j);
            if (t == 50) stage_thing(b, m.places.tree, x0 + 16, y0 + 32, -16 - g * 14, 0, 13, 1, -9, 13, n, 1, false, 0.75);
            t = stage_tile(l, "Plants", i, j);
            if (t >= 24 && t < 32) {
                stage_thing(b, m.places[$ "t" + string(t)], x0, y0, t < 28 ? -2 : -8 - g * 26, 0, t < 28 ? 1 : 5, t < 30 ? 1 : 0, t < 28 ? 0 : -5, t < 28 ? 1 : 5, n);
            }
            else if (t >= 32) stage_thing(b, m.places[$ "t" + string(t)], x0, y0 - 16, -4 - g * 38, 0, 1.5, 1, -1, 1, n, 1, true);
            // more grass behind, and crystals in the cave
            c = ldtk_int_name(l, "Ground", ldtk_int_get(l, "Ground", i, j));
            v = stage_cell(l.x div 16 + i, l.y div 16 + j - 1);
            if (c == "earth" && v == "") {
                for (t = 0; t < 4; t++) stage_thing(b, m.places[$ "t" + string(24 + floor(stage_random(n, 10 + t) * 3.99))], x0 + (stage_random(n, 20 + t) - 0.5) * 12, y0 - 16, -9 - (t + stage_random(n, 30 + t)) * 9.4, 0, 1, 1, 0, 1, n + t);
                if (l.y >= STAGE_CAVE && g > 0.58) stage_crystal(b, x0, y0 - 16, -18 - stage_random(n, 3) * 22, n, false);
            }
            if (c == "earth" && l.y >= STAGE_CAVE && g < 0.13 && stage_cell(l.x div 16 + i, l.y div 16 + j + 1) == "" && j < 8) stage_crystal(b, x0, y0, -16 - stage_random(n, 3) * 22, n, true);
            if (c == "ledge") stage_thing(b, m.places[$ "t" + string(max(16, stage_tile(l, "Ground", i, j)))], x0, y0, -9, 1, 1, 0, -30, 0, n);
        }
        list = ldtk_entities(l);
        for (i = 0; i < array_length(list); i++) {
            e = list[i];
            x0 = l.x + e.left + e.width / 2;
            y0 = l.y + e.top + e.height;
            if (e.name == "Sign") stage_thing(b, m.places.t40, x0, y0, -30, 1, 2, 0, -1, 1, i);
            if (e.name == "Door") {
                stage_thing(b, m.places.door, x0, y0, -40, 1, 2, 0, -5, 0, i);
                array_push(m.lamps, [x0, y0 - 26, 90, -34, 1.5, 0.9, 0.42]);
            }
        }
    }
    vertex_end(b);
    vertex_freeze(b);
    m.things = b;

    // mountains far behind, and the plane in the cave on which the sun's beams are seen
    b = vertex_create_buffer();
    vertex_begin(b, m.far_format);
    for (k = 2; k >= 0; k--) stage_quad(b, [-2600, -200, -230 - k * 190], [3900, -200, -230 - k * 190], [3900, 1100, -230 - k * 190], [-2600, 1100, -230 - k * 190], undefined, k, 78 - k * 58);
    vertex_end(b);
    vertex_freeze(b);
    m.far = b;
    b = vertex_create_buffer();
    vertex_begin(b, m.far_format);
    for (k = 0; k < 3; k++) stage_quad(b, [0, STAGE_CAVE - 10, -40 + k * 13], [STAGE_W, STAGE_CAVE - 10, -40 + k * 13], [STAGE_W, STAGE_H, -40 + k * 13], [0, STAGE_H, -40 + k * 13], undefined, 9);
    vertex_end(b);
    vertex_freeze(b);
    m.beams = b;

    static corner = [-1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1];
    for (k = 0; k < 2; k++) {
        b = vertex_create_buffer();
        vertex_begin(b, m.dust_format);
        for (i = 0; i < (k ? 10 : 260); i++) {
            c = [];
            for (j = 0; j < 7; j++) { r = (r * 16807) mod 2147483647; c[j] = r / 2147483647; }
            if (k) c = [(i + 0.5) / 10, 0, 0, 0, 0, 0, 0];
            for (j = 0; j < 6; j++) {
                vertex_position_3d(b, c[0], c[1], c[2]);
                vertex_colour(b, make_colour_rgb(c[3] * 255, c[4] * 255, c[5] * 255), c[6]);
                vertex_texcoord(b, corner[j * 2], corner[j * 2 + 1]);
            }
        }
        vertex_end(b);
        vertex_freeze(b);
        m.dust[k] = b;
    }
}

/// A number from 0 to 1, always the same one for the same place
function stage_random(n, k) {
    return frac(abs(dsin(n * 127.1 + k * 311.7) * 43758.5453));
}

/// The topmost tile of a cell, or -1
function stage_tile(l, which, i, j) {
    var lay = ldtk_layer(l, which), t;
    if (lay == undefined) return -1;
    t = ldtk_tile_get(l, which, i, j);
    if (t >= 0) return t;
    t = ldtk_tiles(l, which, i, j);
    return array_length(t) > 0 ? t[array_length(t) - 1].tile_id : -1;
}

function stage_crystal(b, x, y, z, n, hang) {
    var m = global.stage, blue = stage_random(n, 5) < 0.6;
    stage_thing(b, m.places[$ blue ? "t38" : "t39"], x, y, z, 2, 3, 0, -2, 2, n, 1, hang);
    // a crystal that hangs is the same picture the other way up
    if (array_length(m.lamps) < 9) for (var i = 0; i < array_length(m.lamps); i++) if (point_distance(m.lamps[i][0], m.lamps[i][1], x, y) < 105) return;
    if (array_length(m.lamps) < 8) array_push(m.lamps, [x, y + (hang ? 9 : -7), 190, z, blue ? 0.16 : 0.85, blue ? 0.80 : 0.28, blue ? 1.25 : 1.25]);
}

function stage_end() {
    if (!variable_global_exists("stage")) return;
    var m = global.stage, i, list;
    if (m == undefined) return;
    for (i = 0; i < 2; i++) if (m.pictures[i] >= 0) sprite_delete(m.pictures[i]);
    list = [m.atlas, m.form, m.front, m.wall, m.earth, m.light, m.scene, m.soft[0], m.soft[1], m.glow[0], m.glow[1], m.picture];
    for (i = 0; i < array_length(list); i++) if (list[i] != -1) if (surface_exists(list[i])) surface_free(list[i]);
    list = [m.land, m.things, m.moving, m.far, m.beams, m.dust[0], m.dust[1]];
    for (i = 0; i < array_length(list); i++) if (list[i] != -1) vertex_delete_buffer(list[i]);
    list = [m.format, m.land_format, m.far_format, m.dust_format];
    for (i = 0; i < 4; i++) vertex_format_delete(list[i]);
    global.stage = undefined;
}

/// The light outside: 0 day, 1 evening, 2 night, 3 morning, and all between
function stage_light(mood) {
    static list = [
        { sun_colour: [0.80, 0.72, 0.54], ambient: [0.38, 0.43, 0.52], top: [0.20, 0.50, 0.92], low: [0.62, 0.84, 0.98], dark: 0, autumn: 0 },
        { sun_colour: [1.25, 0.62, 0.28], ambient: [0.38, 0.32, 0.44], top: [0.30, 0.25, 0.52], low: [1.0, 0.60, 0.36], dark: 0.4, autumn: 1 },
        { sun_colour: [0.22, 0.34, 0.60], ambient: [0.24, 0.30, 0.52], top: [0.02, 0.03, 0.11], low: [0.12, 0.17, 0.38], dark: 1, autumn: 0.4 },
        { sun_colour: [0.95, 0.66, 0.50], ambient: [0.38, 0.40, 0.54], top: [0.36, 0.48, 0.80], low: [1.0, 0.78, 0.72], dark: 0.15, autumn: 0 }];
    var w = ((mood mod 4) + 4) mod 4, a = list[floor(w)], b = list[(floor(w) + 1) mod 4], t = frac(w), o = {}, names = variable_struct_get_names(a), i, j, n, p, q, r;
    t = t * t * (3 - 2 * t);
    for (i = 0; i < array_length(names); i++) {
        n = names[i];
        p = variable_struct_get(a, n);
        q = variable_struct_get(b, n);
        if (is_array(p)) {
            r = [0, 0, 0];
            for (j = 0; j < 3; j++) r[j] = lerp(p[j], q[j], t);
        }
        else r = lerp(p, q, t);
        variable_struct_set(o, n, r);
    }
    return o;
}

function stage_colours(shader, light) {
    shader_set_uniform_f(shader_get_uniform(shader, "u_sun_colour"), light.sun_colour[0], light.sun_colour[1], light.sun_colour[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_ambient"), light.ambient[0], light.ambient[1], light.ambient[2]);
}

/// Pictures that are made once, and again when the device has lost them
function stage_pictures() {
    var m = global.stage, i, j, k, l, a, c, levels = m.project.worlds[0].levels, camera = global.demo.view, id_of;
    if (m.atlas != -1 && surface_exists(m.atlas) && m.form != -1 && surface_exists(m.form) && m.front != -1 && surface_exists(m.front) && m.wall != -1 && surface_exists(m.wall) && m.earth != -1 && surface_exists(m.earth)) return;
    a = stage_surface("atlas", 256, 256);
    surface_set_target(a);
    draw_clear_alpha(c_black, 0);
    gpu_set_blendmode_ext(bm_one, bm_zero);
    gpu_set_texfilter(false);
    for (i = 16; i < 42; i++) {
        c = m.places[$ "t" + string(i)];
        draw_sprite_part(m.pictures[0], 0, (i mod 8) * 16, (i div 8) * 16, 16, 16, c[0], c[1]);
    }
    draw_sprite_part(m.pictures[0], 0, 32, 96, 48, 48, 2, 64);
    draw_sprite_part(m.pictures[0], 0, 0, 96, 16, 32, 56, 64);
    for (i = 0; i < 2; i++) draw_sprite(spr_hero, i, 80 + i * 20 + sprite_get_xoffset(spr_hero), 64 + sprite_get_yoffset(spr_hero));
    surface_reset_target();
    a = stage_surface("form", 256, 256);
    surface_set_target(a);
    draw_clear_alpha(c_black, 0);
    shader_set(shd_stage_form);
    shader_set_uniform_f(shader_get_uniform(shd_stage_form, "u_size"), 256, 256, 0, 0);
    draw_surface(m.atlas, 0, 0);
    shader_reset();
    surface_reset_target();
    gpu_set_blendmode(bm_normal);

    // the front: the layer Ground of all levels as LDtk shows it, without the ledges, which hang further back
    for (k = 0; k < 2; k++) {
        a = stage_surface(k ? "wall" : "front", STAGE_W, STAGE_H);
        surface_set_target(a);
        draw_clear_alpha(c_black, 0);
        camera_set_view_pos(camera, 0, 0);
        camera_set_view_size(camera, STAGE_W, STAGE_H);
        camera_apply(camera);
        gpu_set_blendenable(false);
        if (!k) {
            draw_sprite_stretched_ext(m.white, 0, 0, STAGE_CAVE, 256, 288, make_colour_rgb(126, 82, 62), 1);
            draw_sprite_stretched_ext(m.white, 0, 1152, STAGE_CAVE, 96, 288, make_colour_rgb(126, 82, 62), 1);
        }
        gpu_set_blendenable(true);
        gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha);
        for (i = 0; i < array_length(levels); i++) {
            l = levels[i];
            ldtk_draw_layer(l, k ? "Wall" : "Ground", l.x, l.y);
        }
        gpu_set_blendmode_ext(bm_zero, bm_zero);
        if (!k) for (j = 0; j < STAGE_H div 16; j++) for (i = 0; i < STAGE_W div 16; i++) if (m.cells[j][i] == "ledge") draw_sprite_stretched(m.white, 0, i * 16, j * 16, 16, 16);
        gpu_set_blendmode(bm_normal);
        surface_reset_target();
    }

    // what stops the light: the values themselves, 4 pixels for a cell
    a = stage_surface("earth", STAGE_W div 4, STAGE_H div 4);
    surface_set_target(a);
    draw_clear(c_black);
    for (j = 0; j < STAGE_H div 16; j++) for (i = 0; i < STAGE_W div 16; i++) {
        c = m.cells[j][i];
        if (c == "earth") draw_sprite_stretched(m.white, 0, i * 4, j * 4, 4, 4);
        else if (c == "slope_up") for (k = 0; k < 4; k++) draw_sprite_stretched(m.white, 0, i * 4 + 3 - k, j * 4 + k, k + 1, 1);
        else if (c == "slope_down") for (k = 0; k < 4; k++) draw_sprite_stretched(m.white, 0, i * 4, j * 4 + k, k + 1, 1);
    }
    surface_reset_target();
}

/// Draws the stage into the surface it returns, or -1 while pictures are on their way. d: the demo, for the hero, the coins and the platforms
function stage_draw(d, w, h) {
    var m = global.stage, i, j, p, l = m.look, light = stage_light(m.mood), hero = d.hero, n;
    if (!ldtk_ready(m.project) || sprite_get_width(m.pictures[0]) < 100 || sprite_get_width(m.pictures[1]) < 100) return -1;
    if (m[$ "white"] == undefined) {
        // one white dot
        p = surface_create(4, 4);
        surface_set_target(p);
        draw_clear(c_white);
        surface_reset_target();
        m.white = sprite_create_from_surface(p, 0, 0, 4, 4, false, false, 0, 0);
        surface_free(p);
    }
    var w2 = round(w * m.sharp), h2 = round(h * m.sharp), back = gpu_get_state(), lamps = array_create(40, 0), tints = array_create(40, 0), glows = array_create(40, 0);
    var c = { flip: os_type == os_windows && os_browser == browser_not_a_browser ? 1 : -1 }, far = l.high / 2 / dtan(l.fov / 2);
    c.ahead = [dsin(l.yaw) * dcos(l.pitch), dsin(l.pitch), -dcos(l.yaw) * dcos(l.pitch)];
    c.up_way = [dsin(l.yaw) * dsin(l.pitch), -dcos(l.pitch), -dcos(l.yaw) * dsin(l.pitch)];
    c.right_way = [dcos(l.yaw), 0, dsin(l.yaw)];
    c.eye = [l.x - c.ahead[0] * far, l.y - c.ahead[1] * far, l.z - c.ahead[2] * far];
    c.lens = [h / w / dtan(l.fov / 2), 1 / dtan(l.fov / 2), max(6, far - 1300), far + 2600];
    gpu_set_cullmode(cull_noculling);
    gpu_set_ztestenable(false);
    gpu_set_zwriteenable(false);
    gpu_set_blendenable(true);
    stage_pictures();

    // the lamps: doors and crystals, and the one the hero carries where it is dark
    m.lamp_on = lerp(m.lamp_on, hero.y > STAGE_CAVE + 6 ? 1 : light.dark, 0.08);
    for (i = 0; i < 10; i++) {
        p = i < 9 ? (i < array_length(m.lamps) ? m.lamps[i] : [0, -900, 1, 0, 0, 0, 0]) : [hero.x + hero.face * 5, hero.y - 9, 120, -8, 1.45, 0.98, 0.52];
        n = i == 9 ? m.lamp_on : (p[1] > STAGE_CAVE ? 0.86 + 0.14 * dsin(m.time * 70 + i * 90) : 0.15 + 0.85 * light.dark);
        for (j = 0; j < 4; j++) lamps[i * 4 + j] = p[j];
        for (j = 0; j < 3; j++) { tints[i * 4 + j] = p[4 + j] * n; glows[i * 4 + j] = p[4 + j] * n; }
    }
    var lit = stage_surface("light", STAGE_W div 2, STAGE_H div 2);
    surface_set_target(lit);
    gpu_set_blendenable(false);
    shader_set(shd_stage_light);
    gpu_set_texfilter_ext(0, true);
    shader_set_uniform_f_array(shader_get_uniform(shd_stage_light, "u_lamps"), lamps);
    shader_set_uniform_f_array(shader_get_uniform(shd_stage_light, "u_tints"), tints);
    shader_set_uniform_f(shader_get_uniform(shd_stage_light, "u_beam"), -0.13 - 0.05 * dsin(m.time * 5), -0.99, STAGE_W, STAGE_H);
    draw_surface_stretched(m.earth, 0, 0, STAGE_W div 2, STAGE_H div 2);
    shader_reset();
    surface_reset_target();

    // what moves: the hero, the coins, the platforms
    if (m.moving != -1) vertex_delete_buffer(m.moving);
    m.moving = vertex_create_buffer();
    vertex_begin(m.moving, m.format);
    stage_thing(m.moving, m.places[$ floor(hero.walk) mod 2 ? "hero1" : "hero0"], hero.x, hero.y + 3, -14, 3, 2, 0, -2, 2, 0, hero.face);
    with (obj_coin) stage_thing(m.moving, m.places.t41, x, y + 8, -14, 4, 1, 0, -1, 1, 0, m.rise > 1.5 ? dcos(m.time * 150 + x) : 1);
    for (i = 0; i < array_length(d.platforms); i++) {
        p = d.platforms[i].entity;
        if (p.level.loaded) for (j = 0; j < p.width div 16; j++) stage_thing(m.moving, m.places.t23, p.level.x + p.left + j * 16 + 8, p.level.y + p.top + 16, -8, 1, 1, 0, -30, 0, 0);
    }
    vertex_end(m.moving);

    var scene = stage_surface("scene", w2, h2), s;
    surface_set_target(scene);
    draw_clear_alpha(c_black, 1);
    shader_set(shd_stage_sky);
    shader_set_uniform_f(shader_get_uniform(shd_stage_sky, "u_view"), w2, h2, m.time, light.dark);
    shader_set_uniform_f(shader_get_uniform(shd_stage_sky, "u_turn"), l.yaw / 90, l.pitch / 200, 0, 0);
    shader_set_uniform_f(shader_get_uniform(shd_stage_sky, "u_top"), light.top[0], light.top[1], light.top[2]);
    shader_set_uniform_f(shader_get_uniform(shd_stage_sky, "u_low"), light.low[0], light.low[1], light.low[2]);
    draw_sprite_stretched(m.white, 0, 0, 0, w2, h2);
    shader_reset();
    gpu_set_blendenable(true);
    gpu_set_ztestenable(true);
    gpu_set_zwriteenable(true);

    s = shd_stage_far;
    shader_set(s);
    stage_camera(s, c);
    stage_sampler(s, "u_light", lit, true);
    stage_colours(s, light);
    gpu_set_texfilter_ext(0, false);
    shader_set_uniform_f(shader_get_uniform(s, "u_low"), light.low[0], light.low[1], light.low[2]);
    shader_set_uniform_f(shader_get_uniform(s, "u_size"), STAGE_W, STAGE_H, STAGE_CAVE, m.time);
    shader_set_uniform_f(shader_get_uniform(s, "u_strong"), clamp(m.rise - 1, 0, 1));
    vertex_submit(m.far, pr_trianglelist, sprite_get_texture(m.pictures[1], 0));

    s = shd_stage_land;
    shader_set(s);
    stage_camera(s, c);
    stage_sampler(s, "u_light", lit, true);
    stage_colours(s, light);
    gpu_set_texfilter_ext(0, true);
    gpu_set_texrepeat_ext(0, false);
    shader_set_uniform_f(shader_get_uniform(s, "u_open"), m.rise, m.from_x, 0, m.time);
    shader_set_uniform_f(shader_get_uniform(s, "u_size"), STAGE_W, STAGE_H, 2 * dtan(l.fov / 2) / h2, m.time);
    shader_set_uniform_f(shader_get_uniform(s, "u_top"), STAGE_CAVE, light.dark, 0, 0);
    n = (STAGE_W div 16) * 6;
    // the front and the sides have the ground's picture, the back has the wall's
    vertex_submit_ext(m.land, pr_trianglelist, surface_get_texture(m.wall), n, n);
    vertex_submit_ext(m.land, pr_trianglelist, surface_get_texture(m.front), 0, n);
    vertex_submit_ext(m.land, pr_trianglelist, surface_get_texture(m.front), n * 2, vertex_get_number(m.land) - n * 2);

    s = shd_stage_thing;
    shader_set(s);
    stage_camera(s, c);
    stage_sampler(s, "u_form", m.form, false);
    stage_sampler(s, "u_light", lit, true);
    stage_colours(s, light);
    gpu_set_texfilter_ext(0, false);
    shader_set_uniform_f(shader_get_uniform(s, "u_open"), m.rise, m.from_x, 0, m.time);
    shader_set_uniform_f(shader_get_uniform(s, "u_size"), STAGE_W, STAGE_H, STAGE_CAVE, light.autumn);
    vertex_submit(m.things, pr_trianglelist, surface_get_texture(m.atlas));
    vertex_submit(m.moving, pr_trianglelist, surface_get_texture(m.atlas));

    // light in the air
    gpu_set_zwriteenable(false);
    gpu_set_blendmode_ext(bm_one, bm_one);
    if (m.rise > 1) {
        s = shd_stage_far;
        shader_set(s);
        stage_camera(s, c);
        stage_sampler(s, "u_light", lit, true);
        stage_colours(s, light);
        shader_set_uniform_f(shader_get_uniform(s, "u_size"), STAGE_W, STAGE_H, STAGE_CAVE, m.time);
        shader_set_uniform_f(shader_get_uniform(s, "u_strong"), clamp(m.rise - 1, 0, 1));
        vertex_submit(m.beams, pr_trianglelist, sprite_get_texture(m.pictures[1], 0));
        s = shd_stage_dust;
        shader_set(s);
        stage_camera(s, c);
        shader_set_uniform_f_array(shader_get_uniform(s, "u_spots"), lamps);
        shader_set_uniform_f_array(shader_get_uniform(s, "u_spot_tints"), glows);
        for (i = 0; i < 3; i++) {
            if (i == 1 && light.dark < 0.5) continue;
            shader_set_uniform_f(shader_get_uniform(s, "u_what"), i == 2, m.time, i == 1 ? light.dark : 1, i == 2 ? 15 : (i ? 3.4 : 2.2));
            shader_set_uniform_f(shader_get_uniform(s, "u_box"), i ? 0 : 290, i ? 70 : 330, i ? STAGE_W : 830, i ? 150 : 220);
            shader_set_uniform_f(shader_get_uniform(s, "u_kind"), i == 2, i == 2 ? 0.75 : 0.8, 0, 0);
            shader_set_uniform_f(shader_get_uniform(s, "u_colour"), i == 1 ? 0.75 : (i ? 1 : 0.45), i == 1 ? 1 : (i ? 1 : 0.85), i == 1 ? 0.35 : 1);
            vertex_submit(m.dust[i == 2], pr_trianglelist, -1);
        }
    }
    shader_reset();
    gpu_set_blendmode(bm_normal);
    surface_reset_target();
    gpu_set_ztestenable(false);
    gpu_set_blendenable(false);

    // like a photo of a small model: soft in front and behind, and light that spills over
    var jobs = [["soft", 0, m.scene, 2, 0], ["soft", 1, -1, 2, 0], ["glow", 0, m.scene, 4, 1], ["glow", 1, -1, 4, 0]], u = shader_get_uniform(shd_stage_lens, "u_job");
    for (i = 0; i < 4; i++) {
        p = jobs[i];
        var sw = ceil(w / p[3]), sh = ceil(h / p[3]), to = stage_surface(p[0], sw, sh, p[1]), from = p[2] == -1 ? variable_struct_get(m, p[0])[0] : p[2];
        surface_set_target(to);
        gpu_set_texfilter(true);
        shader_set(shd_stage_lens);
        shader_set_uniform_f(u, p[4], p[1] ? 0 : 1.3 / sw, p[1] ? 1.3 / sh : 0, 0);
        draw_surface_stretched(from, 0, 0, sw, sh);
        shader_reset();
        surface_reset_target();
    }
    var picture = stage_surface("picture", w, h), strong = clamp((m.rise - 0.6) / 2, 0, 1);
    surface_set_target(picture);
    shader_set(shd_stage_lens);
    stage_sampler(shd_stage_lens, "u_soft", m.soft[1], true);
    stage_sampler(shd_stage_lens, "u_glow", m.glow[1], true);
    shader_set_uniform_f(u, 2, 0, 0, strong);
    shader_set_uniform_f(shader_get_uniform(shd_stage_lens, "u_focus"), 0.52, 0.27, 0, 0.6 * strong);
    draw_surface_stretched(m.scene, 0, 0, w, h);
    shader_reset();
    surface_reset_target();
    gpu_set_state(back);
    ds_map_destroy(back);
    return picture;
}

/// The page: the camera goes with the hero, and the day goes by
function stage_step(d, dt) {
    var m = global.stage, l = m.look, k, n = 1 - exp(-dt * 5);
    if (m.atlas == -1) return;   // the first picture isn't drawn yet
    m.time += dt;
    m.rise += dt;
    k = m.rise;
    if (k > 8) m.mood += dt / 25;
    l.fov = stage_ease(3, 32, 0, 3, k);
    l.high = stage_ease(288, 235, 0, 3, k);
    l.yaw = lerp(l.yaw, (d.hero.vx * 0.13 + 7 * dsin(m.time * 11)) * clamp(k - 1, 0, 1), 1 - exp(-dt * 1.4));
    l.pitch = stage_ease(0, 13, 0, 3, k);
    l.z = -14 * clamp(k / 3, 0, 1);
    l.x = lerp(l.x, clamp(d.hero.x + d.hero.face * 14, 120, STAGE_W - 120), n);
    l.y = lerp(l.y, d.hero.y - 30, n);
}

/// The film: GMLDTK_FILM=1 writes 30 pictures a second to the folder "show" in the save folder. GMLDTK_FILM=quick: a few
function stage_film_begin(what) {
    global.stage_film = { frame: 0, every: what == "quick" ? 55 : 1, frames: 900, bot: { dx: 0, jump: false, held: false, down: false }, stuck: 0, door: 0 };
    if (directory_exists("show")) directory_destroy("show");
    directory_create("show");
    global.stage.sharp = 1.5;
}

function stage_film_step() {
    var f = global.stage_film, m = global.stage, d = global.demo, h = d.hero, t = f.frame / 30, l = m.look, i, e = stage_ease, k, n, was;
    m.time = t;
    m.rise = t - 2.2;
    // somebody who plays: runs, jumps where the way is blocked, takes the door
    for (i = 0; i < 2; i++) {
        f.bot.dx = t < 4.6 ? 0 : (f.door == 0 ? 1 : (t - f.door > 0.8 && t - f.door < 3.6 ? -1 : 0));
        f.bot.jump = false;
        f.bot.down = false;
        if (f.door == 0 && h.x > 1001 && h.y > STAGE_CAVE) {
            f.bot.dx = 0;
            if (h.floor && abs(h.vx) < 12) { f.bot.down = true; f.door = t; }
        }
        if (f.bot.dx != 0 && f.stuck > 4) { f.bot.jump = true; f.stuck = 0; }
        f.bot.held = h.vy < 0;
        was = h.x;
        demo_step(1 / 60, f.bot);
        f.stuck = f.bot.dx != 0 && h.floor && abs(h.x - was) < 0.3 ? f.stuck + 1 : 0;
    }
    // the camera
    var out = f.door > 0 ? e(0, 1, f.door + 2.2, f.door + 8, t) : 0;
    l.fov = e(3, 32, 2.2, 5.4, t) - 4 * out;
    l.high = lerp(e(288, 190, 2.2, 5.6, t), 640, out);
    l.pitch = lerp(e(0, 14, 2.4, 5.4, t), 13, out);
    n = e(0, -24, 2.6, 6, t) + (h.y > STAGE_CAVE ? 0 : 0) + e(0, 40, 6.4, 11, t) - e(0, 34, 12, 16, t) + (f.door > 0 ? e(0, 40, f.door + 1.5, f.door + 11, t) - 22 * out : 0);
    l.yaw = n;
    l.z = -14 * clamp((t - 2.2) / 3, 0, 1);
    k = 0.10;
    if (f.door > 0 && t - f.door < 0.02) k = 1;
    l.x = lerp(l.x, lerp(clamp(h.x + 10, t < 5 ? 256 : 110, STAGE_W - 110), STAGE_W / 2, out), k);
    l.y = lerp(l.y, lerp(t < 3 ? 150 : h.y - 26, 318, out), k);
    m.mood = f.door > 0 ? e(0, 1, f.door - 1, f.door, t) + e(0, 1, f.door + 8, f.door + 11.5, t) : 0;
    n = stage_draw(d, 1280, 720);
    if (n != -1) {
        if (f.frame mod f.every == 0) surface_save(n, "show/" + string_replace_all(string_format(f.frame div f.every, 4, 0), " ", "0") + ".png");
        f.frame++;
    }
    if (f.frame >= f.frames) { show_debug_message("[gmldtk] film done"); game_end(); }
}

function stage_surface(name, w, h, index = -1) {
    var m = global.stage, old = variable_struct_get(m, name), s = index < 0 ? old : old[index];
    if (s != -1) if (surface_exists(s)) {
        if (surface_get_width(s) == w && surface_get_height(s) == h) return s;
        surface_free(s);
    }
    s = surface_create(w, h);
    if (index < 0) variable_struct_set(m, name, s);
    else old[@ index] = s;
    return s;
}

function stage_camera(shader, c) {
    shader_set_uniform_f(shader_get_uniform(shader, "u_eye"), c.eye[0], c.eye[1], c.eye[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_right"), c.right_way[0], c.right_way[1], c.right_way[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_up"), c.up_way[0], c.up_way[1], c.up_way[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_ahead"), c.ahead[0], c.ahead[1], c.ahead[2]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_lens"), c.lens[0], c.lens[1], c.lens[2], c.lens[3]);
    shader_set_uniform_f(shader_get_uniform(shader, "u_flip"), c.flip);
}

function stage_sampler(shader, name, surface, smooth) {
    var s = shader_get_sampler_index(shader, name);
    texture_set_stage(s, surface_get_texture(surface));
    gpu_set_texfilter_ext(s, smooth);
    gpu_set_texrepeat_ext(s, false);
}

function stage_ease(from, to, start, stop, t) {
    var k = clamp((t - start) / (stop - start), 0, 1);
    return lerp(from, to, k * k * k * (k * (k * 6 - 15) + 10));
}
