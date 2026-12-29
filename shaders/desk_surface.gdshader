shader_type canvas_item;
render_mode unshaded;

uniform vec4 shade : source_color;
uniform vec4 light : source_color;
uniform vec4 stain : source_color;
uniform bool paper;
uniform bool show_cup_ring = true;

float grain(vec2 p) {
    vec3 q = fract(p.xyx * .1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z) - .5;
}

void fragment() {
    float dust = grain(floor(FRAGCOORD.xy));
    float fibers = grain(floor(FRAGCOORD.xy / vec2(3., 1.)));
    if (paper) {
        COLOR.rgb *= .985 + .035 * dust + .021 * fibers + .028 * (1. - UV.y);
    } else {
        vec2 uv = UV - .5;
        float edge = smoothstep(.18, .73, length(uv));
        float glow = 1. - smoothstep(.0, .52, length((UV - vec2(.53, .27)) * vec2(1.1, .72)));
        vec3 surface = mix(COLOR.rgb, light.rgb, glow);
        surface = mix(surface, shade.rgb, edge * .88 + .1 * UV.y);
        if (show_cup_ring) {
            vec2 p = (UV - vec2(.52, .81)) / SCREEN_PIXEL_SIZE;
            float r = length(p) * SCREEN_PIXEL_SIZE.y;
            float a = atan(p.y, p.x);
            float rim = abs(r - .074 + .0008 * sin(5. * a) + dust * .002);
            float trace = (1. - smoothstep(.0003, .004, rim)) * (.16 + .08 * sin(3. * a) + .08 * sin(7. * a));
            surface = mix(surface, stain.rgb, trace);
        }
        COLOR.rgb = surface * (1. + .078 * dust + .034 * fibers);
    }
}
