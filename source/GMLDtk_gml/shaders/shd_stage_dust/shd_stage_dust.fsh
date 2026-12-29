// The levels as a stage: fireflies, dust in the cave and the light around lamps.
precision highp float;
varying vec2 v_corner;
varying vec4 v_look;
uniform vec4 u_kind;    // what, brightness
uniform vec3 u_colour;

void main() {
    float l = length(v_corner);
    if (l > 1.0) discard;
    float soft = (1.0 - l) * (1.0 - l);
    gl_FragColor = vec4(u_colour * v_look.rgb * (soft * soft + 0.6 * smoothstep(0.22, 0.05, l) * step(u_kind.x, 0.5)) * v_look.a * u_kind.y, 1.0);
}
