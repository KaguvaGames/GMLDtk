// Putting a level into the room: layers that draw themselves, and instances for its entities.

/// @func ldtk_place(level, [options])
/// @desc Puts a level into the current room: a GameMaker layer for each of its layers, which draws it, and instances for its entities (see
/// `ldtk_spawn`) on the layer of their entity layer. Without this function you call `ldtk_draw` yourself.
/// @param {Struct.LdtkLevel} level
/// @param {Struct} [options] `x`, `y`: where the level goes in the room, (0, 0) if not given. `depth`: of its backmost layer, 90 if not
/// given. `step`: how much nearer each layer is than the one before, 1 if not given. `spawn`: false makes no instances. The options of
/// `ldtk_spawn` too
/// @returns {Array<Id.Instance>} the instances that were made for entities
function ldtk_place(level, options = {}) {
    var i, l, d = options[$ "depth"] ?? 90, step = options[$ "step"] ?? 1, _x = options[$ "x"] ?? 0, _y = options[$ "y"] ?? 0, on, drawer, p;
    if (!ldtk_level_load(level)) return [];
    __ldtk_unplace(level);
    p = { room_id: room, layers: [], by_iid: {}, instances: [] };
    level.__placed = p;
    for (i = 0; i < array_length(level.layers); i++) {
        l = level.layers[i];
        on = layer_create(d - i * step);
        array_push(p.layers, on);
        p.by_iid[$ "." + l.iid] = on;
        drawer = instance_create_layer(_x, _y, on, obj_ldtk_layer);
        drawer.level = level;
        drawer.which = l;
        drawer.first = i == 0;
        array_push(p.instances, drawer);
    }
    if (options[$ "spawn"] ?? true) return ldtk_spawn(level, options);
    return [];
}

/// @func ldtk_place_layer(level, which)
/// @desc The GameMaker layer that `ldtk_place` made for a layer of the level: to create your own instances on it, for example.
/// @param {Struct.LdtkLevel} level
/// @param {String|Real|Struct.LdtkLayer} which
/// @returns {Id.Layer} -1 when there is none
function ldtk_place_layer(level, which) {
    var l = ldtk_layer(level, which), r;
    if (l == undefined || level.__placed == undefined) return -1;
    r = level.__placed.by_iid[$ "." + l.iid];
    return is_undefined(r) ? -1 : r;
}

/// @ignore Takes away what `ldtk_place` and `ldtk_spawn` made, when its room is still there.
function __ldtk_unplace(level) {
    var p = level.__placed, i;
    if (p == undefined) return;
    level.__placed = undefined;
    for (i = 0; i < array_length(level.entities); i++) level.entities[i].instance = noone;
    if (p.room_id != room) return;
    for (i = 0; i < array_length(p.instances); i++) if (instance_exists(p.instances[i])) instance_destroy(p.instances[i]);
    for (i = 0; i < array_length(p.layers); i++) if (layer_exists(p.layers[i])) layer_destroy(p.layers[i]);
}

/// @func ldtk_spawn(level, [options])
/// @desc Creates an instance for each entity of the level that has a GameMaker object: the one `objects` names for it, or else the one that
/// is called like the entity. The instance's variables are set from the entity's fields before its Create event runs, and `ldtk` holds the
/// LdtkEntity. Its sprite covers the entity's rectangle, whatever the sprite's origin is. An entity reference holds the other entity's
/// instance, or noone until that one is spawned, also from another level. When all of the level are made, a method `on_ldtk_ready` of
/// each instance is called.
/// @param {Struct.LdtkLevel} level
/// @param {Struct} [options] `objects`: { "Coin": obj_coin, ... }, by the names or tags of entities, or a function(entity) that returns a
/// GameMaker object, or undefined for none. `same_name`: false switches the second way off. `scale`: false keeps the size of the sprites
/// and puts their origin on the entity's pivot. `x`, `y`: where the level lies. `layer`: the GameMaker layer (or its name) to create them
/// on; else the ones of `ldtk_place`, or a new one at `depth`
/// @returns {Array<Id.Instance>}
function ldtk_spawn(level, options = {}) {
    var made = [], i, j, k, e, asset, hook = options[$ "objects"], _x = options[$ "x"] ?? 0, _y = options[$ "y"] ?? 0, same = options[$ "same_name"] ?? true, scale = options[$ "scale"] ?? true, on = options[$ "layer"], vars, names, n, v, own = undefined, l, p, spr, w, h, px, py, list;
    if (!ldtk_level_load(level)) return made;
    p = level.project;
    if (level.__placed == undefined) level.__placed = { room_id: room, layers: [], by_iid: {}, instances: [] };
    for (i = 0; i < array_length(level.entities); i++) {
        e = level.entities[i];
        if (e.instance != noone) continue;
        asset = undefined;
        if (is_struct(hook) && !is_method(hook)) {
            asset = hook[$ e.name];
            for (j = 0; j < array_length(e.tags) && is_undefined(asset); j++) asset = hook[$ e.tags[j]];
        }
        else if (hook != undefined) asset = hook(e);
        if (is_undefined(asset) && same) if (asset_get_type(e.name) == asset_object) asset = asset_get_index(e.name);
        if (is_undefined(asset)) continue;
        if (!object_exists(asset)) continue;
        l = on;
        if (l == undefined) l = level.__placed.by_iid[$ "." + e.layer.iid];
        if (is_undefined(l)) {
            if (own == undefined) {
                own = layer_create(options[$ "depth"] ?? 0);
                array_push(level.__placed.layers, own);
            }
            l = own;
        }
        // its variables
        vars = { ldtk: e };
        names = struct_get_names(e.fields);
        for (j = 0; j < array_length(names); j++) {
            n = names[j];
            if (__ldtk_reserved(n)) continue;
            v = e.fields[$ n];
            if (__ldtk_has_ref(v)) {
                array_push(p.__refs, e, n);
                v = noone;
            }
            vars[$ n] = v;
        }
        px = e.x;
        py = e.y;
        spr = object_get_sprite(asset);
        if (scale && sprite_exists(spr) && e.width > 0 && e.height > 0) {
            w = max(1, sprite_get_width(spr));
            h = max(1, sprite_get_height(spr));
            if (e.width != w) vars.image_xscale = e.width / w;
            if (e.height != h) vars.image_yscale = e.height / h;
            px = e.left + sprite_get_xoffset(spr) * e.width / w;
            py = e.top + sprite_get_yoffset(spr) * e.height / h;
        }
        k = instance_create_layer(_x + px, _y + py, l, asset, vars);
        e.instance = k;
        array_push(made, k);
        array_push(level.__placed.instances, k);
    }
    // references, when both sides are there now
    list = p.__refs;
    p.__refs = [];
    for (i = 0; i < array_length(list); i += 2) {
        e = list[i];
        if (e.instance == noone) continue;
        if (!instance_exists(e.instance)) continue;
        v = e.fields[$ list[i + 1]];
        if (!__ldtk_refs_there(p, v)) array_push(p.__refs, e, list[i + 1]);
        variable_instance_set(e.instance, list[i + 1], __ldtk_instances(p, v));
    }
    for (i = 0; i < array_length(made); i++) if (instance_exists(made[i])) {
        v = variable_instance_get(made[i], "on_ldtk_ready");
        if (is_method(v)) with (made[i]) on_ldtk_ready();
    }
    return made;
}

/// @ignore Variables of an instance that can't be written.
function __ldtk_reserved(n) {
    static list = ["id", "object_index", "layer", "ldtk", "sprite_width", "sprite_height", "sprite_xoffset", "sprite_yoffset", "image_number", "bbox_left", "bbox_right", "bbox_top", "bbox_bottom", "in_sequence", "sequence_instance", "drawn_by_sequence"];
    return array_contains(list, n);
}

/// @ignore
function __ldtk_has_ref(v) {
    if (is_struct(v)) return is_instanceof(v, LdtkRef);
    if (!is_array(v)) return false;
    for (var i = 0; i < array_length(v); i++) if (__ldtk_has_ref(v[i])) return true;
    return false;
}

/// @ignore Whether the entities of all references have instances.
function __ldtk_refs_there(p, v) {
    var i, e;
    if (is_array(v)) {
        for (i = 0; i < array_length(v); i++) if (!__ldtk_refs_there(p, v[i])) return false;
        return true;
    }
    if (!is_struct(v)) return true;
    e = p.__by_iid[$ v.entity_iid];
    return is_undefined(e) ? false : e.instance != noone;
}

/// @ignore Puts instances in the place of references.
function __ldtk_instances(p, v) {
    var out, i, e;
    if (is_array(v)) {
        out = [];
        for (i = 0; i < array_length(v); i++) array_push(out, __ldtk_instances(p, v[i]));
        return out;
    }
    if (!is_struct(v)) return noone;
    e = p.__by_iid[$ v.entity_iid];
    return is_undefined(e) ? noone : e.instance;
}
