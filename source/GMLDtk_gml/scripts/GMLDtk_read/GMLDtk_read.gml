// Reading of files and fields. Nothing in here is needed from outside.

/// @ignore Loads a whole text file, or undefined.
function __ldtk_text(file) {
    var b = buffer_load(file), t;
    if (b < 0) return undefined;
    var size = buffer_get_size(b);
    if (size < 1) {
        buffer_delete(b);
        return undefined;
    }
    // a mark at the start that some editors write
    var from = 0;
    if (size > 3 && buffer_peek(b, 0, buffer_u8) == 239 && buffer_peek(b, 1, buffer_u8) == 187) from = 3;
    var z = buffer_create(size - from + 1, buffer_fixed, 1);
    buffer_copy(b, from, size - from, z, 0);
    buffer_poke(z, size - from, buffer_u8, 0);
    buffer_seek(z, buffer_seek_start, 0);
    t = buffer_read(z, buffer_string);
    buffer_delete(b);
    buffer_delete(z);
    return t;
}

/// @ignore
function __ldtk_json(text) {
    static hides = undefined;
    var root = undefined, i;
    try {
        root = json_parse(text);
    }
    catch (_bad) {
        return undefined;
    }
    if (!is_struct(root)) return undefined;
    if (hides == undefined) {
        // in browsers json_parse can hide fields that are called like built-in variables
        hides = false;
        var names = ["x", "y", "id", "visible", "name", "type", "width", "height", "layers", "f", "t", "a", "w", "h", "tags", "uid", "iid", "value", "values"];
        for (i = 0; i < array_length(names); i++) {
            var one = json_parse("{\"" + names[i] + "\":7}");
            if (one[$ names[i]] != 7) hides = true;
        }
    }
    if (hides) __ldtk_repair(root);
    return root;
}

/// @ignore Sets a field under any name. Browsers silently drop one that is called like a built-in variable that can't be written, as "id"
/// or "sprite_width": that one gets a "_" in front, and __ldtk_get finds it.
function __ldtk_keep(s, name, value) {
    if (name == "") return;
    s[$ name] = value;
    if (os_browser == browser_not_a_browser || is_undefined(value)) return;
    if (is_undefined(s[$ name])) s[$ "_" + name] = value;
}

/// @ignore
function __ldtk_get(s, name) {
    var v = s[$ name];
    if (is_undefined(v) && os_browser != browser_not_a_browser) return s[$ "_" + name];
    return v;
}

/// @ignore Stores hidden fields again, under their names.
function __ldtk_repair(v) {
    var i, n, f, names;
    if (is_array(v)) {
        n = array_length(v);
        for (i = 0; i < n; i++) if (is_struct(v[i]) || is_array(v[i])) __ldtk_repair(v[i]);
        return;
    }
    if (!is_struct(v)) return;
    names = struct_get_names(v);
    n = array_length(names);
    for (i = 0; i < n; i++) {
        f = v[$ names[i]];
        if (f == undefined) {
            var search = { wanted: names[i], got: undefined };
            struct_foreach(v, method(search, function(_n, _v) { if (_n == wanted) got = _v; }));
            f = search.got;
            if (f != undefined) {
                struct_remove(v, names[i]);
                __ldtk_keep(v, names[i], f);
            }
        }
        if (is_struct(f) || is_array(f)) __ldtk_repair(f);
    }
}

/// @ignore A number from a field that may hold text (XML) or a number (JSON).
function __ldtk_num(s, key, normal = 0) {
    var v = __ldtk_get(s, key);
    if (is_undefined(v) || is_struct(v) || is_array(v)) return normal;
    if (is_string(v)) return __ldtk_real(v, normal);
    if (!is_numeric(v)) return normal;
    return real(v);
}

/// @ignore Text into a number, without stopping the game when it is none.
function __ldtk_real(t, normal = 0) {
    if (t == "") return normal;
    if (t == "true") return 1;
    if (t == "false") return 0;
    try {
        return real(t);
    }
    catch (_bad) {
        return normal;
    }
}

/// @ignore
function __ldtk_str(s, key, normal = "") {
    var v = __ldtk_get(s, key);
    return is_string(v) ? v : normal;
}

/// @ignore
function __ldtk_arr(s, key) {
    var v = __ldtk_get(s, key);
    return is_array(v) ? v : [];
}

/// @ignore
function __ldtk_bool(s, key, normal = false) {
    var v = __ldtk_get(s, key);
    return is_undefined(v) || is_struct(v) || is_array(v) || is_string(v) ? normal : bool(v);
}

/// @ignore "#RRGGBB" into a colour.
function __ldtk_colour(t, normal) {
    static digits = "0123456789abcdef";
    var v = [0, 0, 0], i, a, b;
    if (!is_string(t)) return normal;
    t = string_lower(string_replace_all(t, "#", ""));
    if (string_length(t) != 6) return normal;
    for (i = 0; i < 3; i++) {
        a = string_pos(string_char_at(t, i * 2 + 1), digits) - 1;
        b = string_pos(string_char_at(t, i * 2 + 2), digits) - 1;
        if (a < 0 || b < 0) return normal;
        v[i] = a * 16 + b;
    }
    return make_colour_rgb(v[0], v[1], v[2]);
}

/// @ignore Joins a folder and a relative path, and takes "../" out of it.
function __ldtk_path(folder, file) {
    file = string_replace_all(file, "\\", "/");
    if (string_char_at(file, 1) == "/" || string_pos(":", file) > 0) return file;
    folder = string_replace_all(folder, "\\", "/");
    var parts = string_split(folder + file, "/"), out = [], i, n = array_length(parts), p;
    for (i = 0; i < n; i++) {
        p = parts[i];
        if (p == ".") continue;
        if (p == ".." && array_length(out) > 0) {
            if (out[array_length(out) - 1] != ".." && out[array_length(out) - 1] != "") {
                array_pop(out);
                continue;
            }
        }
        array_push(out, p);
    }
    return string_join_ext("/", out);
}

/// @ignore The folder of a file, with the last slash.
function __ldtk_folder(file) {
    file = string_replace_all(file, "\\", "/");
    var i = string_length(file);
    while (i > 0 && string_char_at(file, i) != "/") i--;
    return string_copy(file, 1, i);
}
