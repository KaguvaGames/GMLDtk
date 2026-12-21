// What is solid in levels, and moving through them without touching a room or an instance.

/// What is solid. It works in the pixels of the world, across the borders of levels, or with `level` in the pixels of that level.
/// Values and tiles are looked up when they are needed, so `ldtk_int_set` and `ldtk_tile_set` count at once. Levels in files of their own are
/// read when something comes near them. Layer offsets count, parallax doesn't.
/// @param {Struct.LdtkProject} project
/// @param {Struct} [options] `solid`: an array with IntGrid values that fill their cell, by number, name or group name; without it all but 0.
/// `one_way`: values that only hold what comes from above. `shapes`: other shapes for values, a struct { "slope": [0, 1, 1, 0, 1, 1] } with
/// corners x, y, x, y, ... from 0 to 1 in the cell. `layers`: names of the IntGrid layers to look at; without it all. `tiles`: names of
/// enum values: tiles tagged with them in LDtk are solid too, on every tile layer. `entities`: names or tags of entities whose
/// rectangle is solid while their `shown` is true. `level`: only this level. `world`: the place in `project.worlds`. `world_depth`: only
/// levels of this depth, 0 if not given
function LdtkCollider(project, options = {}) constructor {
    self.project = project;
    self.level = options[$ "level"];
    self.world = options[$ "world"] ?? 0;
    self.world_depth = options[$ "world_depth"] ?? 0;
    __solid = options[$ "solid"];
    __one = options[$ "one_way"] ?? [];
    __shapes = options[$ "shapes"] ?? {};
    __layers = options[$ "layers"];
    __tags = options[$ "tiles"] ?? [];
    __bodies = options[$ "entities"] ?? [];
    __kinds = {};      // shapes by layer name and value
    __found = [];

    /// @ignore Whether a value is in a list of numbers, names and names of groups.
    static __listed = function(list, v) {
        for (var i = 0; i < array_length(list); i++) {
            if (is_string(list[i])) {
                if (list[i] != "" && (list[i] == v.name || list[i] == v.group)) return true;
            }
            else if (list[i] == v.value) return true;
        }
        return false;
    };

    /// @ignore The shapes of an IntGrid value, for a cell of the size 1. An array, empty when it isn't solid.
    static __polys = function(l, value) {
        var by = __kinds[$ "." + l.name], r, i, v, q, one, names, g = l.grid, p;
        if (is_undefined(by)) {
            by = {};
            __kinds[$ "." + l.name] = by;
        }
        r = by[$ string(value)];
        if (!is_undefined(r)) return r;
        r = [];
        v = { value: value, name: "", group: "" };
        for (i = 0; i < array_length(l.values); i++) if (l.values[i].value == value) v = l.values[i];
        one = __listed(__one, v);
        q = undefined;
        names = struct_get_names(__shapes);
        for (i = 0; i < array_length(names); i++) if (__listed([names[i]], v) || names[i] == string(value)) q = __shapes[$ names[i]];
        if (q == undefined && (one || __solid == undefined || __listed(__solid ?? [], v))) q = [0, 0, 1, 0, 1, 1, 0, 1];
        if (q != undefined) {
            p = [];
            for (i = 0; i < array_length(q); i++) array_push(p, q[i] * g);
            __ldtk_polys(r, p, false, one);
        }
        by[$ string(value)] = r;
        return r;
    };

    /// @ignore Collects the shapes near a rectangle into __found: poly, x, y, level, layer, cell, value, tile number or entity.
    static __near = function(x0, y0, x1, y1) {
        var out = [], i, l, list;
        if (level != undefined) __near_in(out, level, 0, 0, x0, y0, x1, y1);
        else if (world >= 0 && world < array_length(project.worlds)) {
            list = project.worlds[world].levels;
            for (i = 0; i < array_length(list); i++) {
                l = list[i];
                if (l.world_depth != world_depth || x1 < l.x || y1 < l.y || x0 > l.x + l.width || y0 > l.y + l.height) continue;
                __near_in(out, l, l.x, l.y, x0, y0, x1, y1);
            }
        }
        __found = out;
        return array_length(out);
    };

    /// @ignore
    static __near_in = function(out, lv, ox, oy, x0, y0, x1, y1) {
        var i, j, k, l, list, px, py, c0, c1, r0, r1, cx, cy, v, e, box, t, tags;
        if (!ldtk_level_load(lv)) return;
        for (i = 0; i < array_length(lv.layers); i++) {
            l = lv.layers[i];
            px = ox + l.x;
            py = oy + l.y;
            c0 = max(0, floor((x0 - px) / l.grid));
            c1 = min(l.columns - 1, floor((x1 - px) / l.grid));
            r0 = max(0, floor((y0 - py) / l.grid));
            r1 = min(l.rows - 1, floor((y1 - py) / l.grid));
            if (l.__ints != undefined) if (__layers == undefined || array_contains(__layers ?? [], l.name)) {
                for (cy = r0; cy <= r1; cy++) for (cx = c0; cx <= c1; cx++) {
                    v = l.__ints[cy * l.columns + cx];
                    if (v == 0) continue;
                    list = __polys(l, v);
                    for (j = 0; j < array_length(list); j++) array_push(out, list[j], px + cx * l.grid, py + cy * l.grid, lv, l, cy * l.columns + cx, v);
                }
            }
            if (array_length(__tags) > 0 && l.tileset != undefined) {
                box = undefined;
                for (cy = r0; cy <= r1; cy++) for (cx = c0; cx <= c1; cx++) {
                    t = ldtk_tiles(lv, l, cx, cy);
                    for (j = 0; j < array_length(t); j++) {
                        tags = l.tileset.__tags[$ string(t[j].tile_id)];
                        if (is_undefined(tags)) continue;
                        for (k = 0; k < array_length(tags); k++) if (array_contains(__tags, tags[k])) break;
                        if (k >= array_length(tags)) continue;
                        if (box == undefined) {
                            box = [];
                            __ldtk_poly(box, [0, 0, l.grid, 0, l.grid, l.grid, 0, l.grid], false);
                        }
                        array_push(out, box[0], px + cx * l.grid, py + cy * l.grid, lv, l, cy * l.columns + cx, t[j]);
                        break;
                    }
                }
            }
        }
        if (array_length(__bodies) == 0) return;
        for (i = 0; i < array_length(lv.entities); i++) {
            e = lv.entities[i];
            if (!e.shown || e.width <= 0 || e.height <= 0) continue;
            px = ox + e.left;
            py = oy + e.top;
            if (x1 < px || y1 < py || x0 > px + e.width || y0 > py + e.height) continue;
            k = array_contains(__bodies, e.name);
            for (j = 0; j < array_length(e.tags) && !k; j++) k = array_contains(__bodies, e.tags[j]);
            if (!k) continue;
            box = [];
            __ldtk_poly(box, [0, 0, e.width, 0, e.width, e.height, 0, e.height], false);
            array_push(out, box[0], px, py, lv, e.layer, 0, e);
        }
    };

    /// @ignore What the caller is told about a shape.
    static __what = function(i) {
        var o = __found[i + 6], l = __found[i + 4], c = __found[i + 5], r = { level: __found[i + 3], layer: l, cell_x: c mod l.columns, cell_y: floor(c / l.columns), value: 0, tile_id: -1, entity: undefined };
        if (is_struct(o)) {
            if (is_instanceof(o, LdtkEntity)) {
                r.entity = o;
                r.cell_x = o.grid_x;
                r.cell_y = o.grid_y;
            }
            else r.tile_id = o.tile_id;
        }
        else r.value = o;
        return r;
    };

    /// @func point(x, y)
    /// @desc What is solid at a point: { level, layer, cell_x, cell_y, value, tile_id, entity }, or undefined.
    static point = function(x, y) {
        var n = __near(x, y, x, y), i, p, j, m, inside;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            inside = p.solid;
            m = array_length(p.axes);
            for (j = 0; j < m && inside; j += 4) if ((x - __found[i + 1]) * p.axes[j] + (y - __found[i + 2]) * p.axes[j + 1] > p.axes[j + 3]) inside = false;
            if (inside) return __what(i);
        }
        return undefined;
    };

    /// @func rectangle(x, y, width, height)
    /// @desc What solid thing a rectangle overlaps, or undefined. Lying against it doesn't count.
    static rectangle = function(x, y, width, height) {
        var n = __near(x, y, x + width, y + height), i, p, bx, by, j, a, b, c, r, out;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            bx = x - __found[i + 1] + width / 2;
            by = y - __found[i + 2] + height / 2;
            out = bx + width / 2 <= p.left || bx - width / 2 >= p.right || by + height / 2 <= p.top || by - height / 2 >= p.bottom;
            for (j = 0; j < array_length(p.axes) && !out; j += 4) {
                a = p.axes[j];
                b = p.axes[j + 1];
                c = bx * a + by * b;
                r = abs(a) * width / 2 + abs(b) * height / 2;
                out = c + r <= p.axes[j + 2] || c - r >= p.axes[j + 3];
            }
            if (!out) return __what(i);
        }
        return undefined;
    };

    /// @func circle(x, y, radius)
    /// @desc What solid thing a circle overlaps, or undefined.
    static circle = function(x, y, radius) {
        var n = __near(x - radius, y - radius, x + radius, y + radius), i, p, q, px, py, j, m, inside, ax, ay, bx, by, t, d;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            px = x - __found[i + 1];
            py = y - __found[i + 2];
            inside = p.solid;
            for (j = 0; j < array_length(p.axes) && inside; j += 4) if (px * p.axes[j] + py * p.axes[j + 1] > p.axes[j + 3]) inside = false;
            if (inside) return __what(i);
            q = p.points;
            m = array_length(q);
            for (j = 0; j < m; j += 2) {
                ax = q[j];
                ay = q[j + 1];
                bx = q[(j + 2) mod m] - ax;
                by = q[(j + 3) mod m] - ay;
                d = bx * bx + by * by;
                t = d == 0 ? 0 : clamp(((px - ax) * bx + (py - ay) * by) / d, 0, 1);
                if (sqr(ax + bx * t - px) + sqr(ay + by * t - py) < radius * radius) return __what(i);
            }
        }
        return undefined;
    };

    /// @func ray(x1, y1, x2, y2)
    /// @desc The first solid thing on a line: { x, y, distance, normal_x, normal_y, what }, or undefined. A line that starts inside
    /// something hits it at once.
    static ray = function(x1, y1, x2, y2) {
        var dx = x2 - x1, dy = y2 - y1, n, i, p, j, a, b, c, d, t0, t1, nx, ny, best = undefined, first = 1, len = point_distance(x1, y1, x2, y2), m, steps, s, _x, _y, k;
        // long lines look at one part after the other
        steps = clamp(ceil(len / 256), 1, 4096);
        for (s = 0; s < steps; s++) {
            _x = x1 + dx * s / steps;
            _y = y1 + dy * s / steps;
            c = x1 + dx * (s + 1) / steps;
            d = y1 + dy * (s + 1) / steps;
            n = __near(min(_x, c), min(_y, d), max(_x, c), max(_y, d));
            for (i = 0; i < n; i += 7) {
                p = __found[i];
                t0 = 0;
                t1 = 1;
                nx = 0;
                ny = 0;
                m = array_length(p.axes);
                for (j = 0; j < m; j += 4) for (k = 0; k < 2; k++) {
                    // both sides of each direction
                    a = p.axes[j] * (k == 0 ? 1 : -1);
                    b = p.axes[j + 1] * (k == 0 ? 1 : -1);
                    c = (k == 0 ? p.axes[j + 3] : -p.axes[j + 2]) - ((x1 - __found[i + 1]) * a + (y1 - __found[i + 2]) * b);
                    d = dx * a + dy * b;
                    if (d == 0) {
                        if (c < 0) t1 = -1;
                    }
                    else {
                        c /= d;
                        if (d < 0) {
                            if (c > t0 || (c == t0 && nx == 0 && ny == 0)) {
                                t0 = c;
                                nx = a;
                                ny = b;
                            }
                        }
                        else t1 = min(t1, c);
                    }
                }
                if (t0 > t1) continue;
                if (best != undefined && t0 >= first) continue;
                first = t0;
                best = { x: x1 + dx * t0, y: y1 + dy * t0, distance: len * t0, normal_x: nx, normal_y: ny, what: __what(i) };
            }
            if (best != undefined) if (first <= (s + 1) / steps) return best;
        }
        return best;
    };

    /// @func move(x, y, width, height, move_x, move_y, [stick])
    /// @desc Moves a box through the levels and stops or slides it along what is solid, however fast it is.
    /// @param {Real} x its left edge
    /// @param {Real} y its top edge
    /// @param {Real} width
    /// @param {Real} height
    /// @param {Real} move_x how far it wants to go
    /// @param {Real} move_y
    /// @param {Real} [stick] undefined: seen from above, the box slides along every wall. A number: seen from the side; floors and
    /// slopes carry the box without letting it slide down, and it follows a floor that goes down by up to this many pixels. Give a
    /// few pixels while it stands on the floor, and 0 in the air
    /// @returns {Struct} { x, y, on_floor, on_ceiling, on_wall, normal_x, normal_y, what }: the new place, what was touched and the
    /// direction in which that pushes
    static move = function(x, y, width, height, move_x, move_y, stick = undefined) {
        var r = { x: x, y: y, on_floor: false, on_ceiling: false, on_wall: false, normal_x: 0, normal_y: 0, what: undefined }, pass, hit, k, side = stick != undefined, skin = 1 / 128, n;
        __free(r, width, height);
        for (pass = 0; pass < 5; pass++) {
            if (move_x == 0 && move_y == 0) break;
            hit = __sweep(r.x, r.y, width, height, move_x, move_y);
            if (hit == undefined) {
                r.x += move_x;
                r.y += move_y;
                break;
            }
            r.x += move_x * hit.t + hit.nx * skin;
            r.y += move_y * hit.t + hit.ny * skin;
            move_x *= 1 - hit.t;
            move_y *= 1 - hit.t;
            __touched(r, hit);
            if (side && hit.ny < -0.6) {
                // a floor: go on along it at full width
                move_y = -hit.nx / hit.ny * move_x;
            }
            else {
                if (side && r.on_floor && hit.ny < 0) hit.nx = sign(hit.nx);   // too steep: a wall
                if (side && r.on_floor && hit.ny < 0) hit.ny = 0;
                k = move_x * hit.nx + move_y * hit.ny;
                move_x -= k * hit.nx;
                move_y -= k * hit.ny;
            }
        }
        if (side && !r.on_floor) if (stick > 0) {
            hit = __sweep(r.x, r.y, width, height, 0, stick);
            if (hit != undefined) if (hit.ny < -0.6) {
                r.y += stick * hit.t + hit.ny * skin;
                __touched(r, hit);
            }
        }
        return r;
    };

    /// @ignore
    static __touched = function(r, hit) {
        if (hit.ny < -0.6) r.on_floor = true;
        else if (hit.ny > 0.6) r.on_ceiling = true;
        else r.on_wall = true;
        r.normal_x = hit.nx;
        r.normal_y = hit.ny;
        r.what = hit.what;
    };

    /// @ignore Pushes a box out of what it is in: something may have been built around it.
    static __free = function(r, width, height) {
        var pass, n, i, j, p, bx, by, a, b, c, e, best, nx, ny, out, u, v, m;
        for (pass = 0; pass < 4; pass++) {
            n = __near(r.x, r.y, r.x + width, r.y + height);
            m = false;
            for (i = 0; i < n; i += 7) {
                p = __found[i];
                if (p.one_way) continue;
                bx = r.x - __found[i + 1] + width / 2;
                by = r.y - __found[i + 2] + height / 2;
                best = infinity;
                nx = 0;
                ny = 0;
                out = false;
                for (j = -8; j < array_length(p.axes) && !out; j += 4) {
                    if (j < 0) {
                        a = j == -8 ? 1 : 0;
                        b = 1 - a;
                        u = j == -8 ? p.left : p.top;
                        v = j == -8 ? p.right : p.bottom;
                    }
                    else {
                        a = p.axes[j];
                        b = p.axes[j + 1];
                        u = p.axes[j + 2];
                        v = p.axes[j + 3];
                    }
                    c = bx * a + by * b;
                    e = abs(a) * width / 2 + abs(b) * height / 2;
                    if (c + e - u <= 0.0001 || v - c + e <= 0.0001) out = true;
                    else {
                        if (c + e - u < best) { best = c + e - u; nx = -a; ny = -b; }
                        if (v - c + e < best) { best = v - c + e; nx = a; ny = b; }
                    }
                }
                if (out) continue;
                r.x += nx * (best + 1 / 128);
                r.y += ny * (best + 1 / 128);
                m = true;
            }
            if (!m) return;
        }
    };

    /// @ignore The first thing a moving box meets: { t, nx, ny, what }, or undefined.
    static __sweep = function(x, y, width, height, dx, dy) {
        var n = __near(min(x, x + dx), min(y, y + dy), max(x, x + dx) + width, max(y, y + dy) + height), i, j, p, bx, by, a, b, c, e, u, v, s, t0, t1, i0, i1, nx, ny, first = infinity, at = 0, bnx = 0, bny = 0, deep, dnx, dny;
        for (i = 0; i < n; i += 7) {
            p = __found[i];
            bx = x - __found[i + 1] + width / 2;
            by = y - __found[i + 2] + height / 2;
            t0 = -infinity;
            t1 = infinity;
            nx = 0;
            ny = 0;
            deep = infinity;
            dnx = 0;
            dny = 0;
            for (j = -8; j < array_length(p.axes); j += 4) {
                // left and right, up and down, then the shape's own directions
                if (j < 0) {
                    a = j == -8 ? 1 : 0;
                    b = 1 - a;
                    u = j == -8 ? p.left : p.top;
                    v = j == -8 ? p.right : p.bottom;
                }
                else {
                    a = p.axes[j];
                    b = p.axes[j + 1];
                    u = p.axes[j + 2];
                    v = p.axes[j + 3];
                }
                c = bx * a + by * b;
                e = abs(a) * width / 2 + abs(b) * height / 2;
                s = dx * a + dy * b;
                // how far it is in, and which way is out
                if (c + e - u < deep) { deep = c + e - u; dnx = -a; dny = -b; }
                if (v - c + e < deep) { deep = v - c + e; dnx = a; dny = b; }
                if (abs(s) * 1000000 < 1) {
                    if (c + e <= u || c - e >= v) { t1 = -infinity; break; }
                    continue;
                }
                i0 = (s > 0 ? u - (c + e) : v - (c - e)) / s;
                i1 = (s > 0 ? v - (c - e) : u - (c + e)) / s;
                if (i0 > t0) {
                    t0 = i0;
                    nx = s > 0 ? -a : a;
                    ny = s > 0 ? -b : b;
                }
                t1 = min(t1, i1);
                if (t0 >= t1) break;
            }
            if (t0 >= t1 || t0 > 1 || t0 >= first) continue;
            if (t0 < 0) {
                if (t1 <= 0) continue;
                // it touches already: a hair inside, as between two walls, it may only leave. Deeper inside it may go anywhere
                if (deep > 0.1 || dx * dnx + dy * dny >= 0) continue;
                t0 = 0;
                if (t0 >= first) continue;
                nx = dnx;
                ny = dny;
            }
            if (p.one_way && ny > -0.6) continue;
            first = t0;
            at = i;
            bnx = nx;
            bny = ny;
        }
        if (first > 1) return undefined;
        return { t: first, nx: bnx, ny: bny, what: __what(at) };
    };
}

/// @ignore Turns an outline into shapes without dents and adds them to a list.
function __ldtk_polys(out, p, open, one) {
    var n = array_length(p), i, j, k, area = 0, q, bent = false, s, a, b, c, ear, guard;
    if (open) {
        for (i = 0; i + 3 < n; i += 2) __ldtk_poly(out, [p[i], p[i + 1], p[i + 2], p[i + 3]], one);
        return;
    }
    if (n < 6) {
        if (n == 4) __ldtk_poly(out, [p[0], p[1], p[2], p[3]], one);
        return;
    }
    for (i = 0; i < n; i += 2) {
        j = (i + 2) mod n;
        area += p[i] * p[j + 1] - p[j] * p[i + 1];
    }
    if (area == 0) return;
    // all outlines go round the same way
    q = [];
    for (i = 0; i < n; i += 2) {
        k = area > 0 ? i : n - 2 - i;
        array_push(q, p[k], p[k + 1]);
    }
    for (i = 0; i < n && !bent; i += 2) if (__ldtk_corner(q, i, (i + 2) mod n, (i + 4) mod n) < -0.001) bent = true;
    if (!bent) {
        __ldtk_poly(out, q, one);
        return;
    }
    // dented: cut off triangles
    guard = n;
    while (array_length(q) > 6 && guard > 0) {
        guard--;
        s = array_length(q);
        for (i = 0; i < s; i += 2) {
            a = i;
            b = (i + 2) mod s;
            c = (i + 4) mod s;
            if (__ldtk_corner(q, a, b, c) <= 0.00001) continue;
            ear = true;
            for (k = 0; k < s && ear; k += 2) {
                if (k == a || k == b || k == c) continue;
                if (__ldtk_cross(q, a, b, k) >= 0 && __ldtk_cross(q, b, c, k) >= 0 && __ldtk_cross(q, c, a, k) >= 0) {
                    // a corner in the same place isn't in the way
                    if (!((q[k] == q[a] && q[k + 1] == q[a + 1]) || (q[k] == q[b] && q[k + 1] == q[b + 1]) || (q[k] == q[c] && q[k + 1] == q[c + 1]))) ear = false;
                }
            }
            if (!ear) continue;
            __ldtk_poly(out, [q[a], q[a + 1], q[b], q[b + 1], q[c], q[c + 1]], one);
            array_delete(q, b, 2);
            break;
        }
        // nothing to cut: corners on a straight line go
        if (i >= s) for (i = 0; i < s; i += 2) if (abs(__ldtk_corner(q, i, (i + 2) mod s, (i + 4) mod s)) <= 0.00001) {
            array_delete(q, (i + 2) mod s, 2);
            break;
        }
    }
    if (array_length(q) == 6) if (abs(__ldtk_corner(q, 0, 2, 4)) > 0.00001) __ldtk_poly(out, q, one);
}

/// @ignore Which way an outline turns at b: more than 0 is a normal corner.
function __ldtk_corner(q, a, b, c) {
    return (q[b] - q[a]) * (q[c + 1] - q[b + 1]) - (q[b + 1] - q[a + 1]) * (q[c] - q[b]);
}

/// @ignore On which side of a to b a corner lies.
function __ldtk_cross(q, a, b, k) {
    return (q[b] - q[a]) * (q[k + 1] - q[a + 1]) - (q[b + 1] - q[a + 1]) * (q[k] - q[a]);
}

/// @ignore A shape without dents: its corners, box, and for each edge its direction outwards with the shape's extent along it.
function __ldtk_poly(out, q, one) {
    var n = array_length(q), i, j, k, a, b, d, u, v, m, axes = [], r = { points: q, left: q[0], right: q[0], top: q[1], bottom: q[1], axes: axes, solid: n > 4, one_way: one };
    for (i = 2; i < n; i += 2) {
        r.left = min(r.left, q[i]);
        r.right = max(r.right, q[i]);
        r.top = min(r.top, q[i + 1]);
        r.bottom = max(r.bottom, q[i + 1]);
    }
    for (i = 0; i < n; i += 2) {
        j = (i + 2) mod n;
        a = q[j + 1] - q[i + 1];
        b = q[i] - q[j];
        d = sqrt(a * a + b * b);
        if (d * 1000 < 1) continue;
        a /= d;
        b /= d;
        u = infinity;
        v = -infinity;
        for (k = 0; k < n; k += 2) {
            m = q[k] * a + q[k + 1] * b;
            u = min(u, m);
            v = max(v, m);
        }
        array_push(axes, a, b, u, v);
        if (n == 4) {
            // a line: also along itself, so that it ends somewhere
            u = min(-q[0] * b + q[1] * a, -q[2] * b + q[3] * a);
            v = max(-q[0] * b + q[1] * a, -q[2] * b + q[3] * a);
            array_push(axes, -b, a, u, v);
            break;
        }
    }
    array_push(out, r);
}
