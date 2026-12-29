// The levels as a stage: the mountains behind it, and the sun's beams in the cave.
precision highp float;
varying vec3 v_world;
varying vec2 v_row;
uniform sampler2D u_light;
uniform vec4 u_size;        // width and height of the world, where the cave begins, seconds
uniform vec3 u_low;
uniform vec3 u_sun_colour;
uniform vec3 u_ambient;
uniform float u_strong;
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


void main() {
    if (v_row.x > 8.0) {
        vec4 l = texture2D(u_light, v_world.xy / u_size.xy);
        float dust = 0.55 + 0.45 * noise(v_world.xy * 0.035 + vec2(u_size.w * 0.25, -u_size.w * 0.12)) + 0.35 * noise(v_world.xy * 0.12 - u_size.w * 0.3);
        float in_cave = smoothstep(-6.0, 26.0, v_world.y - u_size.z);
        gl_FragColor = vec4(u_sun_colour * l.a * dust * in_cave * 0.105 * u_strong, 1.0);
        return;
    }
    float scale = 1.5 + v_row.x * 1.0;
    vec2 p = vec2(v_world.x / scale + v_row.x * 137.0, (v_world.y - v_row.y) / scale);
    vec2 uv = vec2(fract((floor(p.x) + 0.5) / 320.0), (floor(p.y) + 0.5) / 96.0);
    if (uv.y < 0.0) discard;
    vec4 c = texture2D(gm_BaseTexture, vec2(uv.x, min(uv.y, 0.99)));
    if (c.a < 0.5) discard;
    vec3 light = u_ambient * 0.95 + u_sun_colour * 0.55;
    float mist = clamp(0.06 + v_row.x * 0.20 + max(0.0, uv.y - 0.75) * 0.6, 0.0, 1.0);
    gl_FragColor = vec4(mix(c.rgb * light, u_low, mist), 1.0);
}
