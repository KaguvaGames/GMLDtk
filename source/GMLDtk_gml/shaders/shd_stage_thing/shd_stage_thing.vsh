// The levels as a stage: a tile with depth. Slices of its picture, one behind the other.
attribute vec3 in_Position;        // where it stands
attribute vec4 in_Colour;          // two random numbers, how far the wind moves it, how thick it is
attribute vec2 in_TextureCoord0;   // its place in the atlas
attribute vec2 in_TextureCoord1;   // to the right and up from where it stands
attribute vec2 in_TextureCoord2;   // which slice, what it is
varying vec2 v_atlas;
varying vec3 v_world;
varying vec4 v_kind;
varying vec4 v_random;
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


uniform vec4 u_open;    // seconds since the levels began to get deep, from where, 0, seconds

float depth_at(float x) {
    float t = clamp((u_open.x - abs(x - u_open.y) / 420.0) / 1.1, 0.0, 1.0);
    float b = t - 1.0;
    return max(0.02, t <= 0.0 ? 0.0 : 1.0 + 2.4 * b * b * b + 1.4 * b * b);
}

void main() {
    float s = depth_at(in_Position.x);
    float up = in_TextureCoord1.y;
    float wind = sin(u_open.w * 1.8 + in_Position.x * 0.03 + in_Colour.g * 3.0) + 0.4 * sin(u_open.w * 4.3 + in_Colour.r * 40.0);
    float sway = wind * in_Colour.b * up * abs(up) * 0.004 * clamp(s, 0.0, 1.0);
    vec3 p = vec3(in_Position.x + in_TextureCoord1.x + sway, in_Position.y - up, in_Position.z + in_TextureCoord2.x);
    v_world = p;
    gl_Position = see(vec3(p.xy, p.z * s));
    v_atlas = in_TextureCoord0;
    v_kind = vec4(in_TextureCoord2, in_Colour.a * 64.0, clamp(s, 0.0, 1.0));
    v_random = in_Colour;
}
