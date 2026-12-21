// GMLDtk: tiles and pictures of a level.
attribute vec3 in_Position;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;

varying vec2 v_place;
varying vec4 v_colour;
varying vec2 v_at;

uniform vec4 u_ldtk_tint;   // the layer's tint and opacity

void main() {
    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * vec4(in_Position, 1.0);
    v_colour = in_Colour * u_ldtk_tint;
    v_place = in_TextureCoord;
    v_at = in_Position.xy;
}
