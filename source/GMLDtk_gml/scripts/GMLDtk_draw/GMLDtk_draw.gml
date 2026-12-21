// Drawing of levels with vertex buffers: tiles in blocks, so that a whole screen needs a handful of drawing steps.

/// @ignore
function __ldtk_format() {
    static f = undefined;
    if (f == undefined) {
        vertex_format_begin();
        vertex_format_add_position_3d();
        vertex_format_add_colour();
        vertex_format_add_texcoord();
        f = vertex_format_end();
    }
    return f;
}

// ---- pictures -----------------------------------------------------------------------------------------

/// @ignore The picture of a tileset or a level. Projects that use the same file share it.
function __ldtk_image(p, path, source, built_in, width, height) {
    var g = __ldtk_global(), img, sprite = -1, own = true, hook = p.__options[$ "images"], key;
    if (hook != undefined) {
        if (is_struct(hook) && !is_method(hook)) {
            sprite = hook[$ source];
            if (is_undefined(sprite)) sprite = hook[$ path];
            if (is_undefined(sprite)) sprite = hook[$ filename_name(path)];
        }
        else sprite = hook(path);
        if (is_undefined(sprite)) sprite = -1;
        else if (sprite_exists(sprite)) own = false;
        else sprite = -1;
    }
    __ldtk_image_sweep();
    key = own ? path : "sprite " + string(sprite);
    img = g.images[$ key];
    if (is_undefined(img)) {
        if (own && !built_in) {
            sprite = sprite_add(path, 1, false, false, 0, 0);
            if (sprite < 0) {
                key = string_lower(filename_ext(path));
                __ldtk_fail("can't read the picture " + path + (key == ".ase" || key == ".aseprite" ? ": GameMaker reads no Aseprite files. Export a PNG, or give a sprite for it with the option `images`" : ""));
                key = path;
            }
        }
        img = { key: key, path: path, sprite: sprite, own: own, refs: 0, width: width, height: height, __uv: undefined };
        g.images[$ key] = img;
    }
    img.refs++;
    array_push(p.__images, img);
    return img;
}

/// @ignore Deletes the pictures that were freed before they arrived, once they are here.
function __ldtk_image_sweep() {
    var list = __ldtk_global().leaving, i;
    for (i = array_length(list) - 1; i >= 0; i--) if (__ldtk_image_ready(list[i])) {
        sprite_delete(list[i].sprite);
        array_delete(list, i, 1);
    }
}

/// @ignore
function __ldtk_image_release(img) {
    img.refs--;
    if (img.refs > 0) return;
    // a picture that is still on its way to a browser would arrive in the next sprite that takes its place: wait for it
    if (img.own && img.sprite >= 0) {
        if (os_browser == browser_not_a_browser || __ldtk_image_ready(img)) sprite_delete(img.sprite);
        else array_push(__ldtk_global().leaving, { sprite: img.sprite, width: img.width, __uv: undefined });
    }
    img.sprite = -1;
    struct_remove(__ldtk_global().images, img.key);
}

/// @ignore Whether a picture has arrived: in browsers that takes some frames.
function __ldtk_image_ready(img) {
    if (img.__uv != undefined) return true;
    if (img.sprite < 0) return false;
    var w = sprite_get_width(img.sprite), h = sprite_get_height(img.sprite), r, du, dv;
    if (w < 1 || h < 1 || (w <= 1 && img.width != 1)) return false;
    r = sprite_get_uvs(img.sprite, 0);
    img.width = w;
    img.height = h;
    // [u of pixel 0, u per pixel, v of pixel 0, v per pixel]
    du = (r[2] - r[0]) / (w * r[6]);
    dv = (r[3] - r[1]) / (h * r[7]);
    img.__uv = [r[0] - r[4] * du, du, r[1] - r[5] * dv, dv];
    return true;
}

/// @func ldtk_ready(project)
/// @desc Whether all pictures of a project have arrived. In browsers they come some time after `ldtk_load`, and levels are drawn once they
/// are there; everywhere else this is true at once. A picture that can't be read counts as arrived.
/// @param {Struct.LdtkProject} project
/// @returns {Bool}
function ldtk_ready(project) {
    if (project.freed) return false;
    var i, n = 0, img, w = project.__wait;
    if (w == undefined) {
        w = { since: current_time, left: -1, gave_up: false };
        project.__wait = w;
    }
    if (w.left == 0) return true;
    for (i = 0; i < array_length(project.__images); i++) {
        img = project.__images[i];
        if (!__ldtk_image_ready(img) && img.sprite >= 0) n++;
    }
    // a picture that came late: build again what was built without it
    if (w.gave_up && n != w.left) for (i = 0; i < array_length(project.levels); i++) __ldtk_level_drop(project.levels[i]);
    w.left = n;
    if (n == 0) return true;
    // after ten seconds the level is drawn with what is there
    if (current_time - w.since > 10000) w.gave_up = true;
    return w.gave_up;
}

// ---- buffers ------------------------------------------------------------------------------------------

/// @ignore
function __ldtk_block_drop(b) {
    if (b.vb != -1) vertex_delete_buffer(b.vb);
    b.vb = -1;
    b.built = false;
}

/// @ignore Forgets everything that was built for a level.
function __ldtk_level_drop(level) {
    var i, j, b;
    for (i = 0; i < array_length(level.layers); i++) {
        b = level.layers[i].__blocks;
        if (b != undefined) for (j = 0; j < array_length(b); j++) __ldtk_block_drop(b[j]);
    }
    if (level.__back != undefined) __ldtk_block_drop(level.__back);
    level.__back = undefined;
}

/// @ignore Two triangles: a rectangle on the screen that shows a rectangle of a picture.
function __ldtk_quad(vb, x0, y0, x1, y1, u0, v0, u1, v1, alpha) {
    vertex_position_3d(vb, x0, y0, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, u0, v0);
    vertex_position_3d(vb, x1, y0, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, u1, v0);
    vertex_position_3d(vb, x1, y1, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, u1, v1);
    vertex_position_3d(vb, x0, y0, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, u0, v0);
    vertex_position_3d(vb, x1, y1, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, u1, v1);
    vertex_position_3d(vb, x0, y1, 0);
    vertex_colour(vb, c_white, alpha);
    vertex_texcoord(vb, u0, v1);
}

/// @ignore Builds the buffer of a block. Tiles are cut where the layer ends, as LDtk does.
function __ldtk_block_build(l, b) {
    var img = l.tileset == undefined ? undefined : l.tileset.image, r, i, t, n = array_length(b.list), s, x0, y0, x1, y1, a0, b0, a1, b1, c0, c1, c2, c3, k, count = 0, vb;
    b.built = true;
    b.left = infinity;
    b.top = infinity;
    b.right = -infinity;
    b.bottom = -infinity;
    if (n == 0 || img == undefined) return;
    r = img.__uv;
    if (r == undefined) return;
    s = l.tileset.grid;
    c0 = l.clip[0] - l.x;
    c1 = l.clip[1] - l.y;
    c2 = l.clip[2] - l.x;
    c3 = l.clip[3] - l.y;
    vb = vertex_create_buffer();
    vertex_begin(vb, __ldtk_format());
    for (i = 0; i < n; i++) {
        t = b.list[i];
        x0 = t[0];
        y0 = t[1];
        x1 = x0 + s;
        y1 = y0 + s;
        if (x0 >= c2 || y0 >= c3 || x1 <= c0 || y1 <= c1) continue;
        // a hair inside the tile, so that no neighbour in the picture shows at its edges
        a0 = t[2] + 0.01;
        b0 = t[3] + 0.01;
        a1 = t[2] + s - 0.01;
        b1 = t[3] + s - 0.01;
        if (t[4] mod 2 == 1) { k = a0; a0 = a1; a1 = k; }
        if (t[4] >= 2) { k = b0; b0 = b1; b1 = k; }
        if (x0 < c0) { a0 += (a1 - a0) * (c0 - x0) / s; x0 = c0; }
        if (y0 < c1) { b0 += (b1 - b0) * (c1 - y0) / s; y0 = c1; }
        if (x1 > c2) { a1 = a0 + (a1 - a0) * (c2 - x0) / (x1 - x0); x1 = c2; }
        if (y1 > c3) { b1 = b0 + (b1 - b0) * (c3 - y0) / (y1 - y0); y1 = c3; }
        __ldtk_quad(vb, x0, y0, x1, y1, r[0] + a0 * r[1], r[2] + b0 * r[3], r[0] + a1 * r[1], r[2] + b1 * r[3], t[6]);
        b.left = min(b.left, x0);
        b.top = min(b.top, y0);
        b.right = max(b.right, x1);
        b.bottom = max(b.bottom, y1);
        count++;
    }
    vertex_end(vb);
    if (count > 0) {
        vertex_freeze(vb);
        b.vb = vb;
    }
    else vertex_delete_buffer(vb);
}

// ---- drawing ------------------------------------------------------------------------------------------

/// @ignore The rectangle that the camera sees, counted from (x, y): [left, top, right, bottom, middle x, middle y], or undefined in 3D.
function __ldtk_view(x, y) {
    var m = matrix_multiply(matrix_multiply(matrix_get(matrix_world), matrix_get(matrix_view)), matrix_get(matrix_projection)), d, i, px, py, r, u, v;
    if (abs(m[3]) + abs(m[7]) > 0.00002) return undefined;
    d = (m[0] * m[5] - m[1] * m[4]) * 1000000;   // GameMaker takes very small numbers for 0
    if (d == 0) return undefined;
    d /= 1000000;
    r = [infinity, infinity, -infinity, -infinity, 0, 0];
    for (i = 0; i < 4; i++) {
        u = (i == 1 || i == 2 ? 1 : -1) * m[15] - m[12];
        v = (i > 1 ? 1 : -1) * m[15] - m[13];
        px = (u * m[5] - v * m[4]) / d - x;
        py = (v * m[0] - u * m[1]) / d - y;
        r[0] = min(r[0], px);
        r[1] = min(r[1], py);
        r[2] = max(r[2], px);
        r[3] = max(r[3], py);
    }
    r[4] = (r[0] + r[2]) / 2;
    r[5] = (r[1] + r[3]) / 2;
    return r;
}

/// @ignore Everything a drawing call needs: the shader and its uniform, the view, the matrix to put back.
function __ldtk_pen(x, y) {
    static own = undefined;
    static area = undefined;
    if (own == undefined) {
        own = shader_get_uniform(shd_ldtk, "u_ldtk_tint");
        area = shader_get_uniform(shd_ldtk, "u_ldtk_area");
    }
    var pen = { view: __ldtk_view(x, y), x: x, y: y, world: matrix_get(matrix_world), set: false, u_tint: own, u_area: area, steps: 0 }, s = shader_current();
    if (s == -1) {
        shader_set(shd_ldtk);
        pen.set = true;
    }
    else if (s != shd_ldtk) {
        // a shader of yours stays. It can declare the same uniforms
        pen.u_tint = shader_get_uniform(s, "u_ldtk_tint");
        pen.u_area = shader_get_uniform(s, "u_ldtk_area");
    }
    return pen;
}

/// @ignore
function __ldtk_pen_end(pen) {
    matrix_set(matrix_world, pen.world);
    if (pen.set) shader_reset();
    return pen.steps;
}

/// @ignore Where a layer goes for a view: [x, y, scale], as LDtk shows its parallax.
function __ldtk_parallax(l, view) {
    if ((l.parallax_x == 0 && l.parallax_y == 0) || view == undefined) return [0, 0, 1];
    var k = l.parallax_scale && l.parallax_x != 0 ? max(0.01, 1 - l.parallax_x) : 1;
    return [view[4] * l.parallax_x - (l.parallax_scale ? 0 : l.clip[2] * 0.5 * l.parallax_x), view[5] * l.parallax_y - (l.parallax_scale ? 0 : l.clip[3] * 0.5 * l.parallax_y), k];
}

/// @ignore
function __ldtk_layer_draw(l, pen) {
    var blocks, i, b, v = pen.view, o, x0 = 0, y0 = 0, x1 = 0, y1 = 0, tex, cull = v != undefined, i0, i1, j0, j1, j, s;
    if (l.kind == "Entities" || l.tileset == undefined || l.opacity <= 0) return;
    if (l.tileset.image == undefined) return;
    if (l.tileset.image.sprite < 0 || l.tileset.image.__uv == undefined) return;
    blocks = __ldtk_blocks(l);
    o = __ldtk_parallax(l, v);
    if (cull) {
        // the view, in the layer's own pixels
        x0 = (v[0] - o[0]) / o[2] - l.x;
        y0 = (v[1] - o[1]) / o[2] - l.y;
        x1 = (v[2] - o[0]) / o[2] - l.x;
        y1 = (v[3] - o[1]) / o[2] - l.y;
        if (x1 < l.clip[0] - l.x || y1 < l.clip[1] - l.y || x0 > l.clip[2] - l.x || y0 > l.clip[3] - l.y) return;
    }
    matrix_set(matrix_world, matrix_multiply(matrix_build(pen.x + o[0] + l.x * o[2], pen.y + o[1] + l.y * o[2], 0, 0, 0, 0, o[2], o[2], 1), pen.world));
    if (pen.u_tint != -1) shader_set_uniform_f(pen.u_tint, 1, 1, 1, l.opacity);
    if (pen.u_area != -1) {
        // the level's rectangle in the layer's own pixels, or no limit
        if (l.parallax_x != 0 || l.parallax_y != 0) shader_set_uniform_f(pen.u_area, -o[0] / o[2] - l.x, -o[1] / o[2] - l.y, (l.level.width - o[0]) / o[2] - l.x, (l.level.height - o[1]) / o[2] - l.y);
        else shader_set_uniform_f(pen.u_area, -100000000, -100000000, 100000000, 100000000);
    }
    tex = sprite_get_texture(l.tileset.image.sprite, 0);
    if (l.__flat && cull) {
        s = l.grid * __LDTK_BLOCK;
        i0 = max(0, floor(x0 / s));
        i1 = min(l.__across - 1, floor(x1 / s));
        j0 = max(0, floor(y0 / s));
        j1 = min(array_length(blocks) / l.__across - 1, floor(y1 / s));
        for (j = j0; j <= j1; j++) for (i = i0; i <= i1; i++) {
            b = blocks[j * l.__across + i];
            if (!b.built) __ldtk_block_build(l, b);
            if (b.vb == -1) continue;
            vertex_submit(b.vb, pr_trianglelist, tex);
            pen.steps++;
        }
        return;
    }
    for (i = 0; i < array_length(blocks); i++) {
        b = blocks[i];
        if (!b.built) __ldtk_block_build(l, b);
        if (b.vb == -1) continue;
        if (cull) if (x1 < b.left || y1 < b.top || x0 > b.right || y0 > b.bottom) continue;
        vertex_submit(b.vb, pr_trianglelist, tex);
        pen.steps++;
    }
}

/// @func ldtk_draw(level, [x], [y])
/// @desc Draws a level in a Draw event: its background and its tile layers from back to front, only what the camera sees. Entities are
/// yours: see `ldtk_spawn` and `ldtk_draw_entities`. Layers with parallax move against the others as in LDtk, inside the level.
/// @param {Struct.LdtkLevel} level
/// @param {Real} [x] where the level's corner (0, 0) lies in the room. Give `level.x` and `level.y` to put it where it lies in LDtk's world
/// @param {Real} [y]
/// @returns {Real} how many drawing steps (vertex buffers) it took
function ldtk_draw(level, x = 0, y = 0) {
    if (level == undefined) return 0;
    if (level.project.freed) return 0;
    if (!ldtk_level_load(level)) return 0;
    ldtk_draw_background(level, x, y);
    if (!ldtk_ready(level.project)) return 0;
    var pen = __ldtk_pen(x, y), i;
    for (i = 0; i < array_length(level.layers); i++) if (level.layers[i].shown) __ldtk_layer_draw(level.layers[i], pen);
    return __ldtk_pen_end(pen);
}

/// @func ldtk_draw_layer(level, which, [x], [y])
/// @desc Draws one tile layer, even if it is hidden in LDtk. So your own drawing can go between the layers.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which
/// @param {Real} [x]
/// @param {Real} [y]
/// @returns {Real} how many drawing steps it took
function ldtk_draw_layer(level, which, x = 0, y = 0) {
    if (level == undefined) return 0;
    if (level.project.freed) return 0;
    var l = ldtk_layer(level, which), pen;
    if (l == undefined) return 0;
    if (!ldtk_ready(level.project)) return 0;
    pen = __ldtk_pen(x, y);
    __ldtk_layer_draw(l, pen);
    return __ldtk_pen_end(pen);
}

/// @func ldtk_draw_background(level, [x], [y])
/// @desc Draws a level's background colour and picture. `ldtk_draw` does it by itself.
/// @param {Struct.LdtkLevel} level
/// @param {Real} [x]
/// @param {Real} [y]
function ldtk_draw_background(level, x = 0, y = 0) {
    var b = level.background_image, img = level.__image, vb, r, w, h, i, j, x0, y0, x1, y1, pen, ox, oy;
    // the colour: only where the camera looks
    r = __ldtk_view(x, y) ?? [0, 0, level.width, level.height];
    x0 = max(0, floor(r[0]) - 1);
    y0 = max(0, floor(r[1]) - 1);
    x1 = min(level.width, ceil(r[2]) + 1);
    y1 = min(level.height, ceil(r[3]) + 1);
    if (x1 <= x0 || y1 <= y0) return;
    draw_sprite_stretched_ext(__ldtk_white(), 0, x + x0, y + y0, x1 - x0, y1 - y0, level.background, 1);
    if (b == undefined || img == undefined) return;
    if (img.sprite < 0) return;
    if (!__ldtk_image_ready(img)) return;
    if (level.__back == undefined) {
        level.__back = __ldtk_new_block();
        r = img.__uv;
        vb = vertex_create_buffer();
        vertex_begin(vb, __ldtk_format());
        if (!b.repeated) {
            w = b.crop_width > 0 ? b.crop_width : img.width;
            h = b.crop_height > 0 ? b.crop_height : img.height;
            // never outside the level
            x0 = max(0, b.x);
            y0 = max(0, b.y);
            x1 = min(level.width, b.x + w * b.scale_x);
            y1 = min(level.height, b.y + h * b.scale_y);
            ox = b.crop_x - b.x / b.scale_x;
            oy = b.crop_y - b.y / b.scale_y;
            __ldtk_quad(vb, x0, y0, x1, y1, r[0] + (ox + x0 / b.scale_x) * r[1], r[2] + (oy + y0 / b.scale_y) * r[3], r[0] + (ox + x1 / b.scale_x) * r[1], r[2] + (oy + y1 / b.scale_y) * r[3], 1);
        }
        else {
            // copies side by side, the way the pivot pushes them
            w = max(1, img.width);
            h = max(1, img.height);
            ox = floor(b.pivot_x * (level.width - w)) mod w;
            oy = floor(b.pivot_y * (level.height - h)) mod h;
            if (ox > 0) ox -= w;
            if (oy > 0) oy -= h;
            for (j = 0; oy + j * h < level.height && j < 1000; j++) for (i = 0; ox + i * w < level.width && i < 1000; i++) {
                x0 = max(0, ox + i * w);
                y0 = max(0, oy + j * h);
                x1 = min(level.width, ox + i * w + w);
                y1 = min(level.height, oy + j * h + h);
                if (x1 <= x0 || y1 <= y0) continue;
                __ldtk_quad(vb, x0, y0, x1, y1, r[0] + (x0 - ox - i * w) * r[1], r[2] + (y0 - oy - j * h) * r[3], r[0] + (x1 - ox - i * w) * r[1], r[2] + (y1 - oy - j * h) * r[3], 1);
            }
        }
        vertex_end(vb);
        vertex_freeze(vb);
        level.__back.vb = vb;
        level.__back.built = true;
    }
    pen = __ldtk_pen(x, y);
    matrix_set(matrix_world, matrix_multiply(matrix_build(x, y, 0, 0, 0, 0, 1, 1, 1), pen.world));
    if (pen.u_tint != -1) shader_set_uniform_f(pen.u_tint, 1, 1, 1, 1);
    if (pen.u_area != -1) shader_set_uniform_f(pen.u_area, -100000000, -100000000, 100000000, 100000000);
    vertex_submit(level.__back.vb, pr_trianglelist, sprite_get_texture(img.sprite, 0));
    __ldtk_pen_end(pen);
}

/// @ignore A white dot.
function __ldtk_white() {
    static dot = -1;
    if (dot != -1) if (sprite_exists(dot)) return dot;
    var s = surface_create(4, 4);
    surface_set_target(s);
    draw_clear(c_white);
    surface_reset_target();
    dot = sprite_create_from_surface(s, 0, 0, 4, 4, false, false, 0, 0);
    surface_free(s);
    return dot;
}

/// @func ldtk_draw_tile(tile, x, y, [width], [height], [opacity])
/// @desc Draws a picture from a tileset: the `tile` of an entity, of an enum value or of a field, or what `ldtk_tile_info` gives.
/// @param {Struct} tile { tileset, x, y, width, height }
/// @param {Real} x its left edge
/// @param {Real} y its top edge
/// @param {Real} [width] stretches it. Without it: as large as it is
/// @param {Real} [height]
/// @param {Real} [opacity]
function ldtk_draw_tile(tile, x, y, width = undefined, height = undefined, opacity = 1) {
    if (tile == undefined) return;
    var img = tile.tileset.image;
    if (img == undefined || tile.width <= 0 || tile.height <= 0) return;
    if (!__ldtk_image_ready(img)) return;
    draw_sprite_part_ext(img.sprite, 0, tile.x, tile.y, tile.width, tile.height, x, y, (width ?? tile.width) / tile.width, (height ?? tile.height) / tile.height, c_white, opacity);
}

/// @func ldtk_draw_entities(level, [which], [x], [y])
/// @desc Draws entities the way LDtk shows them, with their pictures or as coloured shapes: good until the game has objects for them.
/// Entities that have an instance are left out.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} [which] a layer. undefined: all
/// @param {Real} [x]
/// @param {Real} [y]
function ldtk_draw_entities(level, which = undefined, x = 0, y = 0) {
    var list = ldtk_entities(level, undefined, which), i, e;
    for (i = 0; i < array_length(list); i++) {
        e = list[i];
        if (!e.shown) continue;
        if (e.instance != noone) if (instance_exists(e.instance)) continue;
        ldtk_draw_entity(e, x + e.left, y + e.top);
    }
}

/// @func ldtk_draw_entity(entity, x, y)
/// @desc Draws one entity the way LDtk shows it.
/// @param {Struct.LdtkEntity} entity
/// @param {Real} x its left edge
/// @param {Real} y its top edge
function ldtk_draw_entity(entity, x, y) {
    var e = entity, d = e.__def, t = e.tile, w = e.width, h = e.height, k, u, v, i, j, a, px = e.pivot_x, py = e.pivot_y, q, was = draw_get_alpha(), c = draw_get_colour();
    if (d == undefined) d = { render: "Rectangle", tile_mode: "FitInside", hollow: false, fill: 1, line: 1, tile_opacity: 1, borders: [] };
    a = d.tile_opacity;
    draw_set_colour(e.colour);
    if (d.render == "Cross" && t == undefined) {
        draw_set_alpha(was * d.line);
        draw_line_width(x, y, x + w, y + h, 3);
        draw_line_width(x + w, y, x, y + h, 3);
    }
    else {
        if (!d.hollow && d.fill > 0) {
            draw_set_alpha(was * d.fill);
            if (d.render == "Ellipse" && t == undefined) draw_ellipse(x, y, x + w - 1, y + h - 1, false);
            else draw_sprite_stretched_ext(__ldtk_white(), 0, x, y, w, h, e.colour, was * d.fill);
        }
        if (d.line > 0) {
            draw_set_alpha(was * d.line);
            if (d.render == "Ellipse" && t == undefined) draw_ellipse(x, y, x + w - 1, y + h - 1, true);
            else draw_rectangle(x, y, x + w - 1, y + h - 1, true);
        }
    }
    draw_set_alpha(was);
    draw_set_colour(c);
    if (t == undefined) return;
    if (t.width <= 0 || t.height <= 0) return;
    switch (d.tile_mode) {
        case "Stretch":
            ldtk_draw_tile(t, x, y, w, h, a);
            break;
        case "FitInside":
        case "FullSizeUncropped":
            k = d.tile_mode == "FitInside" ? min(w / t.width, h / t.height) : 1;
            ldtk_draw_tile(t, x + (w - t.width * k) * px, y + (h - t.height * k) * py, t.width * k, t.height * k, a);
            break;
        case "Cover":
        case "FullSizeCropped":
            k = d.tile_mode == "Cover" ? max(w / t.width, h / t.height) : 1;
            u = min(w, t.width * k);
            v = min(h, t.height * k);
            q = { tileset: t.tileset, x: t.x + (t.width - u / k) * px, y: t.y + (t.height - v / k) * py, width: u / k, height: v / k };
            ldtk_draw_tile(q, x + (w - u) * px, y + (h - v) * py, u, v, a);
            break;
        case "Repeat":
            __ldtk_repeat(t, 0, 0, t.width, t.height, x, y, w, h, a);
            break;
        case "NineSlice":
            // borders: top, right, bottom, left. The edges and the middle are repeated
            q = array_length(d.borders) == 4 ? d.borders : [0, 0, 0, 0];
            for (j = 0; j < 3; j++) for (i = 0; i < 3; i++) {
                u = i == 0 ? 0 : (i == 1 ? q[3] : t.width - q[1]);
                v = j == 0 ? 0 : (j == 1 ? q[0] : t.height - q[2]);
                __ldtk_repeat(t, u, v, i == 0 ? q[3] : (i == 1 ? t.width - q[3] - q[1] : q[1]), j == 0 ? q[0] : (j == 1 ? t.height - q[0] - q[2] : q[2]),
                    x + (i == 0 ? 0 : (i == 1 ? q[3] : w - q[1])), y + (j == 0 ? 0 : (j == 1 ? q[0] : h - q[2])), i == 0 ? q[3] : (i == 1 ? w - q[3] - q[1] : q[1]), j == 0 ? q[0] : (j == 1 ? h - q[0] - q[2] : q[2]), a);
            }
            break;
    }
}

/// @ignore Fills a rectangle with copies of a part of a tile.
function __ldtk_repeat(t, u, v, uw, vh, x, y, w, h, a) {
    var i, j, q;
    if (uw <= 0 || vh <= 0 || w <= 0 || h <= 0) return;
    for (j = 0; j < h && j < 100000; j += vh) for (i = 0; i < w && i < 100000; i += uw) {
        q = { tileset: t.tileset, x: t.x + u, y: t.y + v, width: min(uw, w - i), height: min(vh, h - j) };
        ldtk_draw_tile(q, x + i, y + j, undefined, undefined, a);
    }
}

/// @func ldtk_draw_ints(level, which, [x], [y], [opacity])
/// @desc Draws the values of an IntGrid layer in their colours, to look at them while you build the game.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which
/// @param {Real} [x]
/// @param {Real} [y]
/// @param {Real} [opacity]
function ldtk_draw_ints(level, which, x = 0, y = 0, opacity = 0.5) {
    var l = ldtk_layer(level, which), v, i, j, k, from, x0, y0, x1, y1, colours = {}, c;
    if (l == undefined) return;
    if (l.__ints == undefined) return;
    for (i = 0; i < array_length(l.values); i++) colours[$ string(l.values[i].value)] = l.values[i].colour;
    v = __ldtk_view(x + l.x, y + l.y);
    x0 = v == undefined ? 0 : max(0, floor(v[0] / l.grid));
    y0 = v == undefined ? 0 : max(0, floor(v[1] / l.grid));
    x1 = v == undefined ? l.columns - 1 : min(l.columns - 1, floor(v[2] / l.grid));
    y1 = v == undefined ? l.rows - 1 : min(l.rows - 1, floor(v[3] / l.grid));
    for (j = y0; j <= y1; j++) {
        // equal ones beside each other in one piece
        from = x0;
        for (i = x0; i <= x1; i++) {
            k = l.__ints[j * l.columns + i];
            if (i < x1) if (l.__ints[j * l.columns + i + 1] == k) continue;
            if (k != 0) {
                c = colours[$ string(k)];
                draw_sprite_stretched_ext(__ldtk_white(), 0, x + l.x + from * l.grid, y + l.y + j * l.grid, (i + 1 - from) * l.grid, l.grid, is_undefined(c) ? c_white : c, opacity);
            }
            from = i + 1;
        }
    }
}

// ---- worlds -------------------------------------------------------------------------------------------

/// @func ldtk_world_update(project, x, y, width, height, [margin], [world_depth], [world])
/// @desc Loads the levels that touch a rectangle of the world (the camera's, say), and unloads those that are far from it, so that large
/// worlds saved as separate level files don't stay in memory. Call it every step or now and then: at most one level is read per
/// call, the nearest first.
/// @param {Struct.LdtkProject} project
/// @param {Real} x
/// @param {Real} y
/// @param {Real} width
/// @param {Real} height
/// @param {Real} [margin] how much further around to load, in pixels. Levels are unloaded at twice that distance
/// @param {Real} [world_depth] only levels of this depth. undefined: all
/// @param {Real} [world] the place in `project.worlds`
/// @returns {Struct.LdtkLevel} the level that came into reach in this call, or undefined. Use it to spawn its entities
function ldtk_world_update(project, x, y, width, height, margin = 256, world_depth = undefined, world = 0) {
    var i, l, d, best = undefined, least = infinity, list;
    if (project.freed || world < 0 || world >= array_length(project.worlds)) return undefined;
    list = project.worlds[world].levels;
    for (i = 0; i < array_length(list); i++) {
        l = list[i];
        d = max(l.x - (x + width), x - (l.x + l.width), l.y - (y + height), y - (l.y + l.height), 0);
        if (world_depth != undefined) if (l.world_depth != world_depth) d = infinity;
        if (d > margin * 2 && l.__active) {
            l.__active = false;
            ldtk_level_unload(l);
        }
        if (d > margin || l.__active || d >= least) continue;
        least = d;
        best = l;
    }
    if (best == undefined) return undefined;
    best.__active = true;   // also when it can't be read: it isn't tried again each time
    return ldtk_level_load(best) ? best : undefined;
}

/// @func ldtk_world_draw(project, [world_depth], [world])
/// @desc Draws all levels of a world that are loaded and in view, each at its place in the world.
/// @param {Struct.LdtkProject} project
/// @param {Real} [world_depth] only levels of this depth. undefined: all, the highest last
/// @param {Real} [world] the place in `project.worlds`
/// @returns {Real} how many drawing steps it took
function ldtk_world_draw(project, world_depth = undefined, world = 0) {
    var i, l, v = __ldtk_view(0, 0), list, steps = 0, depths = [], k;
    if (project.freed || world < 0 || world >= array_length(project.worlds)) return 0;
    list = project.worlds[world].levels;
    for (i = 0; i < array_length(list); i++) if (!array_contains(depths, list[i].world_depth)) array_push(depths, list[i].world_depth);
    array_sort(depths, true);
    for (k = 0; k < array_length(depths); k++) {
        if (world_depth != undefined) if (depths[k] != world_depth) continue;
        for (i = 0; i < array_length(list); i++) {
            l = list[i];
            if (!l.loaded || l.world_depth != depths[k]) continue;
            if (v != undefined) if (l.x > v[2] || l.y > v[3] || l.x + l.width < v[0] || l.y + l.height < v[1]) continue;
            steps += ldtk_draw(l, l.x, l.y);
        }
    }
    return steps;
}
