// The demo: a small platform game in three levels of one LDtk project. Nothing in here is needed to use GMLDtk.

/// How the game was started: GMLDTK_AUTOTEST=1, the argument -autotest, ?autotest=1 in a browser, or the file demo_switches.txt on phones.
function demo_switch(name) {
    var i, t, f;
    if (os_browser == browser_not_a_browser) if (environment_get_variable("GMLDTK_" + string_upper(name)) != "") return true;
    for (i = 0; i <= parameter_count(); i++) {
        t = parameter_string(i);
        if (t == "-" + name || string_pos(name + "=", t) > 0) return true;
    }
    if (os_browser == browser_not_a_browser && file_exists("demo_switches.txt")) {
        f = file_text_open_read("demo_switches.txt");
        t = file_text_read_string(f);
        file_text_close(f);
        return string_pos(name, t) > 0;
    }
    return false;
}

function demo_begin(shots) {
    var d, start, t = get_timer();
    d = { project: undefined, solid: undefined, level: undefined, hero: { x: 0, y: 0, vx: 0, vy: 0, face: 1, walk: 0, floor: false, air: 0, asked: 1, on: undefined }, view: camera_create(), zoom: 3, x: 0, y: 0, deep: false, picture: -1, coins: 0, taken: {},
        platforms: [], words: "", title: "", title_time: 0, values: false, info: false, steps: 0, load_ms: 0, shots: shots, shot: 0, wait: 0, time: 0 };
    global.demo = d;
    view_enabled = true;
    view_visible[0] = true;
    view_xport[0] = 0;
    view_yport[0] = 0;
    view_wport[0] = 1280;
    view_hport[0] = 720;
    view_camera[0] = d.view;
    d.project = ldtk_load("levels/hills.ldtk");
    d.load_ms = (get_timer() - t) / 1000;
    if (d.project == undefined) {
        d.words = ldtk_error();
        return;
    }
    // earth is solid, slopes have a shape, ledges only hold from above, entities with the tag "solid" hold on every side
    d.solid = new LdtkCollider(d.project, { solid: ["earth"], one_way: ["ledge"], shapes: { slope_up: [0, 1, 1, 0, 1, 1], slope_down: [0, 0, 1, 1, 0, 1] }, entities: ["solid"] });
    start = ldtk_entity(ldtk_level(d.project, "Meadow"), "Start");
    d.hero.x = start.level.x + start.x;
    d.hero.y = start.level.y + start.y;
    demo_camera(1);
    repeat (3) demo_levels();
    d.deep = !shots;
    if (d.deep) stage_begin(d.project);
}

/// Loads the levels near the camera, one in each step, and puts their coins and platforms into the world.
function demo_levels() {
    var d = global.demo, l, i, e, list;
    // a level on its way out takes its platforms along
    for (i = array_length(d.platforms) - 1; i >= 0; i--) if (!d.platforms[i].entity.level.loaded) array_delete(d.platforms, i, 1);
    // with depth all levels are seen at once
    l = d.deep ? ldtk_world_update(d.project, 0, 0, STAGE_W, STAGE_H, 200) : ldtk_world_update(d.project, d.x, d.y, 1280 / d.zoom, 720 / d.zoom, 200);
    if (l == undefined) return;
    list = ldtk_entities(l);
    for (i = 0; i < array_length(list); i++) {
        e = list[i];
        if (e.name == "Start" || !is_undefined(d.taken[$ e.iid])) e.shown = false;
        if (e.name == "Platform") array_push(d.platforms, { entity: e, at: 0, back: false, left: e.left, top: e.top });
    }
    ldtk_spawn(l, { x: l.x, y: l.y, scale: false, objects: function(e) { return e.name == "Coin" && e.shown ? obj_coin : undefined; } });
}

/// Moves the platforms from point to point and back, and the hero with the one he stands on.
function demo_platforms(dt) {
    var d = global.demo, i, p, e, path, goal, _x, _y, n, far, r;
    for (i = 0; i < array_length(d.platforms); i++) {
        p = d.platforms[i];
        e = p.entity;
        if (!e.level.loaded) continue;
        path = ldtk_field(e, "path", []);
        // the places: where it was put, then the points of its field
        n = p.back ? p.at - 1 : p.at + 1;
        if (n < 0 || n > array_length(path)) {
            p.back = !p.back;
            continue;
        }
        goal = n == 0 ? [p.left, p.top] : [path[n - 1].cell_x * 16, path[n - 1].cell_y * 16];
        far = point_distance(e.left, e.top, goal[0], goal[1]);
        r = ldtk_field(e, "speed", 32) * dt;
        if (far <= r) {
            p.at = n;
            _x = goal[0] - e.left;
            _y = goal[1] - e.top;
        }
        else {
            _x = (goal[0] - e.left) * r / far;
            _y = (goal[1] - e.top) * r / far;
        }
        // the one that is moving doesn't stop its own passenger
        e.shown = false;
        if (d.hero.on == e) {
            r = d.solid.move(d.hero.x - 4, d.hero.y - 14, 8, 14, _x, _y);
            d.hero.x = r.x + 4;
            d.hero.y = r.y + 14;
        }
        e.shown = true;
        e.left += _x;
        e.top += _y;
        e.x += _x;
        e.y += _y;
    }
}

function demo_camera(amount) {
    var d = global.demo, w = 1280 / d.zoom, h = 720 / d.zoom;
    d.x = lerp(d.x, d.hero.x - w / 2, amount);
    d.y = lerp(d.y, d.hero.y - 24 - h / 2, amount);
    // the ends of the world: here all levels together
    d.x = clamp(d.x, 0, 1248 - w);
    d.y = clamp(d.y, 0, 576 - h);
    camera_set_view_pos(d.view, round(d.x * d.zoom) / d.zoom, round(d.y * d.zoom) / d.zoom);
    camera_set_view_size(d.view, w, h);
}

/// One step. bot: who plays in the film, { dx, jump, held, down }
function demo_step(dt = min(0.05, delta_time / 1000000), bot = undefined) {
    var d = global.demo, h = d.hero, dx, jump, held, down, i, r, l, e, mx, gy;
    if (d.project == undefined || d.shots) return;
    d.time += dt;
    dx = (keyboard_check(vk_right) || keyboard_check(ord("D"))) - (keyboard_check(vk_left) || keyboard_check(ord("A")));
    jump = keyboard_check_pressed(vk_space) || keyboard_check_pressed(vk_up) || keyboard_check_pressed(ord("W"));
    held = keyboard_check(vk_space) || keyboard_check(vk_up) || keyboard_check(ord("W"));
    down = keyboard_check_pressed(vk_down) || keyboard_check_pressed(ord("S"));
    for (i = 0; i < 4; i++) if (gamepad_is_connected(i)) {
        gamepad_set_axis_deadzone(i, 0.2);
        dx += gamepad_axis_value(i, gp_axislh) + gamepad_button_check(i, gp_padr) - gamepad_button_check(i, gp_padl);
        jump = jump || gamepad_button_check_pressed(i, gp_face1);
        held = held || gamepad_button_check(i, gp_face1);
        down = down || gamepad_button_check_pressed(i, gp_padd);
    }
    // fingers: left and right at the left edge of the screen, jump at the right one
    if (os_type == os_android || os_type == os_ios) for (i = 0; i < 4; i++) if (device_mouse_check_button(i, mb_left)) {
        mx = device_mouse_x_to_gui(i);
        gy = device_mouse_y_to_gui(i);
        if (gy < 100) continue;
        if (mx < 200) dx -= 1;
        else if (mx < 420) dx += 1;
        else if (mx > 900) {
            held = true;
            jump = jump || device_mouse_check_button_pressed(i, mb_left);
        }
    }
    if (bot != undefined) {
        dx = bot.dx;
        jump = bot.jump;
        held = bot.held;
        down = bot.down;
    }
    dx = clamp(dx, -1, 1);
    demo_platforms(dt);
    // a jump asked for just before landing, or just after a step off an edge, still counts
    h.asked = jump ? 0 : h.asked + dt;
    h.vx = lerp(h.vx, dx * 96, 1 - exp(-dt * 14));
    h.vy = min(h.vy + (held && h.vy < 0 ? 520 : 1050) * dt, 330);
    if (h.asked < 0.12 && h.air < 0.09) {
        h.vy = -232;
        h.asked = 1;
        h.air = 1;
        h.floor = false;
    }
    r = d.solid.move(h.x - 4, h.y - 14, 8, 14, h.vx * dt, h.vy * dt, h.floor ? 4 : 0);
    h.x = r.x + 4;
    h.y = r.y + 14;
    // the ends of the world, and below it
    h.x = clamp(h.x, 6, 1242);
    if (h.y > 600) {
        l = ldtk_entity(ldtk_level(d.project, "Meadow"), "Start");
        h.x = l.level.x + l.x;
        h.y = l.level.y + l.y;
        h.vy = 0;
    }
    h.floor = r.on_floor && h.vy >= 0;
    h.on = undefined;
    if (h.floor) {
        h.vy = 0;
        h.air = 0;
        r = d.solid.rectangle(h.x - 4, h.y, 8, 2);
        if (r != undefined) h.on = r.entity;
    }
    else {
        h.air += dt;
        if (r.on_ceiling && h.vy < 0) h.vy = 0;
    }
    if (abs(h.vx) > 8) h.face = h.vx > 0 ? 1 : -1;
    h.walk = h.floor && abs(h.vx) > 8 ? h.walk + dt * 8 : (h.floor ? 0 : 1);
    with (obj_coin) if (point_distance(x, y, h.x, h.y - 8) < 13) {
        d.coins += worth;
        d.taken[$ ldtk.iid] = true;
        instance_destroy();
    }
    // what the hero stands at
    l = ldtk_level_at(d.project, h.x, h.y - 8, 0);
    d.words = "";
    if (l != undefined) {
        if (l != d.level) {
            d.level = l;
            d.title = ldtk_field(l, "title", "");
            d.title_time = 2.5;
        }
        e = ldtk_entity_at(l, h.x - l.x, h.y - l.y - 4, "Sign");
        if (e != undefined) d.words = ldtk_field(e, "words", "");
        e = ldtk_entity_at(l, h.x - l.x, h.y - l.y - 4, "Door");
        if (e != undefined) {
            d.words = "Down or S: through the door";
            if (down && h.floor) {
                // the door knows the door it leads to, also in a level that isn't loaded yet
                e = ldtk_entity(d.project, ldtk_field(e, "target"));
                if (e != undefined) {
                    h.x = e.level.x + e.x;
                    h.y = e.level.y + e.y;
                    demo_camera(1);
                }
            }
        }
    }
    d.title_time = max(0, d.title_time - dt);
    demo_camera(1 - exp(-dt * 7));
    demo_levels();
    if (d.deep && bot == undefined) stage_step(d, dt);
}

function demo_draw() {
    var d = global.demo, h = d.hero, i, w, l;
    if (d.project == undefined) return;
    if (d.deep) {
        d.picture = stage_draw(d, 1280, 720);
        return;
    }
    gpu_set_texfilter(false);
    draw_clear(make_colour_rgb(126, 82, 62));   // earth, where no level is
    d.steps = ldtk_world_draw(d.project);
    w = d.project.worlds[0].levels;
    for (i = 0; i < array_length(w); i++) {
        l = w[i];
        // signs, doors and platforms are drawn as LDtk shows them. Coins have instances
        if (l.loaded) ldtk_draw_entities(l, undefined, l.x, l.y);
        if (l.loaded && d.values) ldtk_draw_ints(l, "Ground", l.x, l.y, 0.4);
    }
    with (obj_coin) event_perform(ev_draw, 0);
    draw_sprite_ext(spr_hero, floor(h.walk) mod 2, round(h.x * 3) / 3, round(h.y * 3) / 3, h.face, 1, 0, c_white, 1);
}

function demo_text(x, y, text, scale = 2, colour = c_white, align = fa_left, alpha = 1, width = 100000) {
    draw_set_halign(align);
    draw_text_ext_transformed_colour(x + 2, y + 2, text, -1, width, scale, scale, 0, c_black, c_black, c_black, c_black, 0.7 * alpha);
    draw_text_ext_transformed_colour(x, y, text, -1, width, scale, scale, 0, colour, colour, colour, colour, alpha);
    draw_set_halign(fa_left);
}

function demo_button(x, y, w, text, on) {
    var mx = device_mouse_x_to_gui(0), my = device_mouse_y_to_gui(0);
    draw_set_alpha(0.8);
    draw_set_colour(on ? make_colour_rgb(60, 110, 170) : make_colour_rgb(30, 34, 52));
    draw_roundrect(x, y, x + w, y + 48, false);
    draw_set_alpha(1);
    draw_set_colour(c_white);
    demo_text(x + w / 2, y + 8, text, 2, c_white, fa_center);
    return mouse_check_button_pressed(mb_left) && mx >= x && mx < x + w && my >= y && my < y + 48;
}

function demo_gui() {
    var d = global.demo, i, t = "", w;
    display_set_gui_size(1280, 720);
    if (d.shots) {
        demo_shots();
        return;
    }
    if (d.deep && d.picture != -1) if (surface_exists(d.picture)) {
        gpu_set_blendenable(false);
        draw_surface_stretched(d.picture, 0, 0, 1280, 720);
        gpu_set_blendenable(true);
    }
    if (d.project != undefined) if (demo_button(16, 14, 144, "Depth", d.deep) || keyboard_check_pressed(ord("1"))) {
        d.deep = !d.deep;
        if (d.deep) stage_begin(d.project);
        else stage_end();
    }
    if (!d.deep && demo_button(172, 14, 144, "Values", d.values)) d.values = !d.values;
    if (demo_button(328, 14, 120, "Info", d.info)) d.info = !d.info;
    demo_text(1256, 20, "Coins " + string(d.coins), 2.4, make_colour_rgb(255, 220, 100), fa_right);
    if (d.title_time > 0) demo_text(640, 130, d.title, 4, c_white, fa_center, min(1, d.title_time));
    if (d.words != "") {
        draw_set_alpha(0.75);
        draw_set_colour(c_black);
        draw_roundrect(140, 570, 1140, 670, false);
        draw_set_alpha(1);
        draw_set_colour(c_white);
        demo_text(640, 584, d.words, 2, c_white, fa_center, 1, 480);
    }
    if (d.info && d.project != undefined) {
        w = d.project.worlds[0].levels;
        for (i = 0; i < array_length(w); i++) t += (i > 0 ? ", " : "") + w[i].name + (w[i].loaded ? " (loaded)" : "");
        demo_text(20, 80, "levels: " + t + "\nproject loaded in " + string(round(d.load_ms)) + " ms\n" + (d.deep ? "" : string(d.steps) + " drawing steps\n") + string(fps) + " frames a second", 1.6);
    }
    if (os_type == os_android || os_type == os_ios) {
        draw_set_alpha(0.35);
        draw_triangle(40, 620, 140, 560, 140, 680, false);
        draw_triangle(360, 620, 260, 560, 260, 680, false);
        draw_circle(1150, 620, 60, false);
        draw_set_alpha(1);
    }
}

/// -shots: pictures of some places in the save folder.
function demo_shots() {
    var d = global.demo, places = [["meadow", 330, 150], ["cave", 560, 480], ["hilltop", 980, 150], ["depth", 560, 480]];
    if (d.project == undefined) {
        game_end();
        return;
    }
    d.hero.x = places[d.shot][1];
    d.hero.y = places[d.shot][2];
    d.hero.y = d.solid.move(d.hero.x - 4, d.hero.y - 14, 8, 14, 0, 300).y + 14;
    demo_camera(1);
    if (d.shot == 3) {
        if (!d.deep) {
            d.deep = true;
            stage_begin(d.project);
        }
        stage_step(d, 1 / 60);
    }
    demo_levels();
    d.wait++;
    if (d.wait < (d.deep ? 360 : 40)) return;
    d.wait = 0;
    surface_save(d.deep ? d.picture : application_surface, "gmldtk_shot_" + places[d.shot][0] + ".png");
    show_debug_message("[gmldtk] shot " + places[d.shot][0] + ", " + string(d.steps) + " drawing steps, " + string(fps_real) + " frames a second possible");
    d.shot++;
    if (d.shot > 3) {
        d.shot = 0;
        show_debug_message("[gmldtk] RESULT=PASS");
        game_end();
    }
}
