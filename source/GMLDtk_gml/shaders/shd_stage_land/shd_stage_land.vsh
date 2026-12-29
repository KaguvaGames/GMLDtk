// The levels as a stage: the earth, its front cut open, and the wall at the back of the cave.
attribute vec3 in_Position;     // to the right, down, towards the viewer
attribute vec3 in_Normal;
attribute vec2 in_TextureCoord; // what it is
varying vec3 v_world;
varying vec3 v_out;
varying vec2 v_kind;
varying float v_far;
varying float v_deep;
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
    vec4 c = see(vec3(in_Position.xy, in_Position.z * s));
    gl_Position = c;
    v_world = in_Position;
    v_out = in_Normal;
    v_kind = in_TextureCoord;
    v_far = c.w;
    v_deep = clamp(s, 0.0, 1.0);
}
