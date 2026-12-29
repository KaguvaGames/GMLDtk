// The levels as a stage: the mountains behind it, and the sun's beams in the cave.
attribute vec3 in_Position;
attribute vec2 in_TextureCoord;     // which row of mountains; 9: the beams
varying vec3 v_world;
varying vec2 v_row;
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


void main() {
    gl_Position = see(in_Position);
    v_world = in_Position;
    v_row = in_TextureCoord;
}
