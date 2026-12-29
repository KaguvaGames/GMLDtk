// The levels as a stage: fireflies, dust in the cave and the light around lamps.
attribute vec3 in_Position;     // three random numbers
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;
varying vec2 v_corner;
varying vec4 v_look;
uniform vec3 u_eye;
uniform vec3 u_right;
uniform vec3 u_up;
uniform vec3 u_ahead;
uniform vec4 u_lens;    // zoom x, zoom y, near, far
uniform float u_flip;   // surfaces lie the other way up in Direct3D and OpenGL

vec4 see(vec3 p) {
    vec3 d = p - u_eye;
    float w = dot(d, u_ahead);
    float k = u_lens.w / (u_lens.w - u_lens.z);
    return vec4(dot(d, u_right) * u_lens.x, dot(d, u_up) * u_lens.y * u_flip, k * (w - u_lens.z), w);
}


uniform vec4 u_what;        // 0 fireflies, 1 lamps; seconds; how many; size
uniform vec4 u_box;         // where they fly: left, top, width, height
uniform vec4 u_spots[10];
uniform vec4 u_spot_tints[10];

void main() {
    vec3 r = in_Position;
    float t = u_what.y;
    float size = u_what.w * step(in_Colour.a, u_what.z);
    vec3 p;
    if (u_what.x < 0.5) {
        p = vec3(u_box.xy + r.xy * u_box.zw, -46.0 + 44.0 * r.z);
        p += vec3(sin(t * 0.5 + in_Colour.r * 50.0) * 14.0, cos(t * 0.4 + in_Colour.g * 50.0) * 9.0, 0.0);
        v_look = vec4(1.0, 1.0, 1.0, pow(0.5 + 0.5 * sin(t * (0.8 + in_Colour.r) + in_Colour.b * 60.0), 3.0));
    }
    else {
        int which = int(floor(r.x * 9.99));
        p = vec3(0.0);
        v_look = vec4(0.0);
        for (int i = 0; i < 10; i++) if (i == which) {
            p = vec3(u_spots[i].xy, u_spots[i].w);
            v_look = vec4(u_spot_tints[i].rgb, 1.0);
        }
    }
    v_corner = in_TextureCoord;
    p += (u_right * in_TextureCoord.x + u_up * in_TextureCoord.y) * size;
    gl_Position = see(p);
}
