// The levels as a stage: the earth, its front cut open, and the wall at the back of the cave.
precision highp float;
varying vec3 v_world;
varying vec3 v_out;
varying vec2 v_kind;            // 0 the front, 1 the sides and floors, 2 the wall at the back
varying float v_far;
varying float v_deep;
uniform sampler2D u_light;
uniform vec4 u_size;            // width and height of the world, world pixels in a screen pixel at distance 1, seconds
uniform vec3 u_sun_colour;
uniform vec3 u_ambient;
uniform vec4 u_top;             // where the cave begins, how dark it is outside
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}


vec4 pixels(vec2 p) {
    float wide = max(0.02, v_far * u_size.z);
    vec2 q = p - 0.5;
    vec2 f = clamp((fract(q) - 0.5) / wide + 0.5, 0.0, 1.0);
    if (wide > 1.0) f = fract(q);
    return texture2D(gm_BaseTexture, (floor(q) + 0.5 + f) / u_size.xy);
}

void main() {
    vec2 at = v_world.xy;
    vec3 n = v_out;
    float below = clamp((at.y - u_top.x) / 290.0, 0.0, 1.0);
    if (v_kind.x < 0.5) {
        // the front: what LDtk's layer shows, and under the last level the rough underside of the piece
        vec4 c = pixels(vec2(at.x, min(at.y, u_size.y - 2.0)));
        if (at.y > u_size.y - 2.0) {
            float a = floor(at.x);
            float rough = noise(vec2(a * 0.03, 3.0)) * 40.0 + noise(vec2(a * 0.12, 9.0)) * 14.0;
            if (at.y - u_size.y > 6.0 + rough) discard;
            vec2 cell = floor(at);
            c = vec4(mix(vec3(0.42, 0.27, 0.20), vec3(0.51, 0.33, 0.25), noise(cell * vec2(0.06, 0.2))), 1.0);
        }
        if (c.a < 0.5) discard;
        // in the cut: layers of earth, and stones
        vec2 dot_at = floor(at);
        float brown = step(0.02, c.r - c.g) * v_deep;
        float wave = noise(vec2(dot_at.x * 0.018, 4.0)) * 26.0 + dot_at.y;
        float layer = hash(vec2(floor(wave / 15.0), 5.0));
        c.rgb *= mix(1.0, 0.80 + 0.36 * layer, brown);
        vec2 spot = floor(dot_at / 13.0);
        vec2 off = (dot_at - spot * 13.0) - 6.5 - (vec2(hash(spot), hash(spot + 9.0)) - 0.5) * 5.0;
        float big = 1.6 + 2.6 * hash(spot + 3.0);
        float stone = step(length(off * vec2(0.75, 1.0)), big) * step(0.70, hash(spot + 21.0)) * brown * step(u_size.y * 0.0 + 20.0, dot_at.y);
        c.rgb = mix(c.rgb, mix(vec3(0.50, 0.46, 0.47), vec3(0.66, 0.61, 0.58), step(off.y + off.x * 0.4, -0.5)), stone);
        vec4 l = texture2D(u_light, at / u_size.xy);
        vec3 light = u_ambient * 0.95 + u_sun_colour * 0.42;
        light *= mix(1.0, 0.62, below);
        light += l.rgb * 2.0 * 0.95 + u_sun_colour * l.a * 0.35;
        gl_FragColor = vec4(mix(c.rgb, c.rgb * light, v_deep), 1.0);
        return;
    }
    if (v_kind.x > 1.5) {
        vec4 c = pixels(at);
        if (c.a < 0.5) discard;
        vec4 l = texture2D(u_light, at / u_size.xy);
        // rock: blocks of different brightness with dark gaps
        vec2 cell = floor(at);
        vec2 row = vec2(cell.x + floor(noise(vec2(floor(cell.y / 11.0), 2.0)) * 17.0), cell.y + floor(noise(cell * 0.06) * 7.0));
        vec2 block = floor(row / vec2(19.0, 11.0));
        vec2 inner = mod(row, vec2(19.0, 11.0));
        float gap = step(1.0, inner.x) * step(1.0, inner.y);
        float bump = (0.35 + 0.45 * hash(block) + 0.2 * step(8.5, inner.y)) * mix(0.45, 1.0, gap);
        vec3 light = u_ambient * 0.62 + l.rgb * 2.0 + u_sun_colour * l.a * 1.1;
        gl_FragColor = vec4(mix(c.rgb, c.rgb * (0.62 + 0.75 * bump) * light * 1.4, v_deep), 1.0);
        return;
    }
    vec2 inside = at - n.xy * 4.0;
    vec4 l = texture2D(u_light, (at + n.xy * 5.0) / u_size.xy);
    float z = floor(v_world.z);
    vec3 col;
    if (n.y < -0.3) {
        // a floor: grass, as on the tiles' edge
        vec2 cell = floor(vec2(at.x, z));
        float a = noise(cell * 0.12) * 0.55 + hash(cell) * 0.45;
        col = mix(vec3(0.24, 0.50, 0.17), vec3(0.47, 0.78, 0.30), a);
        col = mix(col, vec3(0.50, 0.36, 0.24), smoothstep(0.60, 0.66, noise(cell * vec2(0.055, 0.13) + 7.0)) * 0.75);
    }
    else {
        vec2 cell = vec2(floor(abs(n.x) > 0.5 ? at.y : at.x), z);
        col = mix(vec3(0.40, 0.26, 0.20), vec3(0.52, 0.34, 0.26), noise(cell * vec2(0.09, 0.09)) * 0.7 + hash(cell) * 0.3);
        col = mix(col, vec3(0.42, 0.40, 0.42), step(0.80, noise(floor(cell / 4.0) * 1.7)));
    }
    float open = 1.0 - smoothstep(-2.0, 14.0, at.y - u_top.x);
    vec3 sun = u_sun_colour * l.a * max(0.15, dot(n, normalize(vec3(-0.45, -0.75, 0.45))));
    float edge = 0.72 + 0.28 * smoothstep(-48.0, -30.0, v_world.z);
    vec3 light = u_ambient * mix(0.5, 1.0, open) * (0.75 - 0.25 * n.y) * edge + sun * 1.15 + l.rgb * 2.0;
    gl_FragColor = vec4(col * light, 1.0);
}
