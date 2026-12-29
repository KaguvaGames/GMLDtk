// The levels as a stage: a tile with depth. Slices of its picture, one behind the other.
precision highp float;
varying vec2 v_atlas;
varying vec3 v_world;
varying vec4 v_kind;
varying vec4 v_random;
uniform sampler2D u_form;
uniform sampler2D u_light;
uniform vec4 u_size;        // width and height of the world, where the cave begins, evening
uniform vec3 u_sun_colour;
uniform vec3 u_ambient;

void main() {
    vec4 c = texture2D(gm_BaseTexture, v_atlas);
    vec4 f = texture2D(u_form, v_atlas);
    float slice = v_kind.x;
    float kind = floor(v_kind.y + 0.5);    // 0 round, 1 flat, 2 a crystal, 3 the hero, 4 a coin
    if (c.a < 0.5) discard;
    float edge = clamp(f.b * 12.0 / 9.0, 0.0, 1.0);
    float thick = v_kind.z * sqrt(max(0.0, 1.0 - (1.0 - edge) * (1.0 - edge)));
    if (kind < 0.5 && abs(slice) > thick + 0.6) discard;
    vec2 out_way = f.rg * 2.0 - 1.0;
    float face = kind < 0.5 ? clamp(slice / max(1.0, v_kind.z), -1.0, 1.0) : 0.5;
    vec3 n = normalize(vec3(out_way.x * (1.15 - edge), out_way.y * (1.15 - edge) - 0.12, 0.25 + face * 0.9));
    vec4 l = texture2D(u_light, clamp(v_world.xy / u_size.xy, 0.0, 1.0));
    float open = 1.0 - smoothstep(-2.0, 14.0, v_world.y - u_size.z);
    if (v_world.y < 1.0) l.a = 1.0;
    float leaf = step(c.r, c.g) * step(c.b, c.g) * step(24.0, v_kind.z * 2.0);
    vec3 fall = v_random.g < 0.5 ? vec3(1.9, 0.86, 0.30) : vec3(1.95, 1.22, 0.36);
    c.rgb = mix(c.rgb, dot(c.rgb, vec3(0.35, 0.5, 0.15)) * fall, leaf * u_size.w * 0.85);
    vec3 light = u_ambient * mix(0.40, 1.0, open) * (0.85 - 0.2 * n.y) + u_sun_colour * l.a * (0.2 + 0.95 * max(0.0, dot(n, normalize(vec3(-0.45, -0.75, 0.45))))) + l.rgb * 2.0;
    vec3 lit = c.rgb * light;
    if (kind > 3.5) lit = c.rgb * (light * 0.6 + 0.45);
    else if (kind > 2.5) lit = c.rgb * (light * 1.1 + 0.2);
    else if (kind > 1.5) lit = c.rgb * (0.72 + 0.12 * sin(u_ambient.x + v_random.r * 40.0));
    gl_FragColor = vec4(mix(c.rgb, lit, v_kind.w), 1.0);
}
