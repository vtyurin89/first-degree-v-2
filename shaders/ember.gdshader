shader_type canvas_item;
render_mode unshaded;
uniform vec4 smoke : source_color;
uniform vec4 ember : source_color;

void fragment() {
    vec2 p = (UV - vec2(.5, .95)) * vec2(160., -400.);
    float h = clamp(p.y / 370., 0., 1.);
    float t = TIME * .84;
    float wave = sin(h * 15. - t) + .58 * sin(h * 29. - t * 1.5);
    float x = p.x - h * (wave * 27. - 13.);
    float w = 1.6 + h * (13. + 7. * sin(h * 23. - t));
    float strand = exp(-abs(x) / w) + .68 * exp(-abs(x + w * wave) / (w * .44));
    float veil = strand * .17 * (1. - h) * smoothstep(1., 17., p.y);
    float glow = exp(-length(p) * .14) * (.55 + .15 * sin(t * 1.5));
    COLOR = vec4(mix(smoke.rgb, ember.rgb, smoothstep(0., .06, glow)), veil + glow);
}
