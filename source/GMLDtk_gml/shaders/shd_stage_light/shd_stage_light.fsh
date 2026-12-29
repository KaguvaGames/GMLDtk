// The levels as a stage: the light in them, a small picture of the whole world. rgb: lamps, alpha: the sun.
// What stops the light are the values of the IntGrid layer.
precision highp float;
varying vec2 v_place;
uniform vec4 u_lamps[10];   // place, reach
uniform vec4 u_tints[10];
uniform vec4 u_beam;        // the way to the sun; width and height of the world

float earth(vec2 p) {
    if (p.y < 0.0) return 0.0;
    return texture2D(gm_BaseTexture, clamp(p / u_beam.zw, 0.002, 0.998)).r;
}

void main() {
    vec2 p = v_place * u_beam.zw;
    float stop = 0.0;
    for (int i = 1; i < 34; i++) stop += earth(p + u_beam.xy * float(i) * 9.0);
    float sun = exp(-stop * 0.85);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 10; i++) {
        vec2 d = u_lamps[i].xy - p;
        float l = length(d);
        float near = clamp(1.0 - l / max(1.0, u_lamps[i].z), 0.0, 1.0);
        if (near > 0.0) {
            float dark = 0.0;
            for (int j = 0; j < 14; j++) dark += earth(p + d * (float(j) + 0.5) / 14.0);
            sum += u_tints[i].rgb * near * near * exp(-dark * max(2.0, l / 14.0) * 0.16);
        }
    }
    gl_FragColor = vec4(sum * 0.5, sun);
}
