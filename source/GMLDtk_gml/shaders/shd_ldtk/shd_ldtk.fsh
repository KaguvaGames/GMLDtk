// GMLDtk: tiles and pictures of a level.
precision highp float;   // phones: 16-bit numbers put texture places on the wrong pixel at tile edges (iPhone 13)
varying vec2 v_place;
varying vec4 v_colour;
varying vec2 v_at;

uniform vec4 u_ldtk_area;   // left, top, right, bottom: a layer with parallax ends where its level ends

void main() {
    if (v_at.x < u_ldtk_area.x || v_at.y < u_ldtk_area.y || v_at.x > u_ldtk_area.z || v_at.y > u_ldtk_area.w) discard;
    gl_FragColor = texture2D(gm_BaseTexture, v_place) * v_colour;
}
