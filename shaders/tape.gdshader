shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frame : hint_screen_texture, filter_linear, repeat_disable;
uniform bool lettering;
uniform float intensity : hint_range(0., 1.);
uniform vec4 red_tint : source_color;
uniform vec4 blue_tint : source_color;
uniform vec4 noise_tint : source_color;

float grain(vec2 p) {
    vec3 q = fract(p.xyx * .1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float mottling(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
    return mix(mix(grain(cell), grain(cell + vec2(1., 0.)), f.x),
               mix(grain(cell + vec2(0., 1.)), grain(cell + 1.), f.x), f.y) - .5;
}

void fragment() {
    vec2 uv = SCREEN_UV;
    float tick = floor(TIME * 25.);
    float line = floor(FRAGCOORD.y);
    float jitter = grain(vec2(line, tick)) - .5;
    float tear = smoothstep(.994, 1., grain(vec2(floor(uv.y * 61.), floor(TIME * 7.))));
    float tracking = smoothstep(.955, .995, uv.y) * smoothstep(.4, .94, sin(TIME * 1.6));
    vec2 dx = vec2(SCREEN_PIXEL_SIZE.x, 0.) * intensity;
    uv += dx * jitter * (.78 + 3. * tear + tracking * 11.);
    vec4 base = textureLod(frame, uv, 0.);
    vec4 blur = (textureLod(frame, uv + dx, 0.) + textureLod(frame, uv - dx, 0.)) * .5;
    vec4 image = mix(base, blur, .43 * intensity);
    vec2 split = dx * (lettering ? 1.85 : 1.05);
    vec4 left = textureLod(frame, uv - split, 0.);
    vec4 right = textureLod(frame, uv + split, 0.);
    image.rgb += intensity * .62 * ((left.rgb - image.rgb) * red_tint.rgb + (right.rgb - image.rgb) * blue_tint.rgb);
    float scan = sin(line * 2.1) * .038;
    if (lettering) {
        // CanvasGroup supplies premultiplied glyphs, including their coverage.
        image.a = max(image.a, max(left.a, right.a) * .56 * intensity);
        image.rgb /= max(.001, image.a);
    } else {
        float luma = dot(image.rgb, vec3(.299, .587, .114));
        image.rgb = mix(image.rgb, vec3(luma), .19 * intensity);
        float noise = grain(floor(FRAGCOORD.xy * vec2(.64, 1.)) + tick) - .5;
        float streak = grain(vec2(floor(FRAGCOORD.x / 26.), line) + tick);
        float dropout = step(.94, streak) * (tracking + .32 * step(uv.y, .013));
        float patina = mottling(uv * vec2(70., 46.)) + mottling(uv * vec2(220., 175.));
        image.rgb *= 1. + intensity * .16 * patina;
        image.rgb += noise_tint.rgb * intensity * (.057 * noise + .016 * jitter + .17 * dropout);
        image.rgb *= 1. - intensity * .54 * dot(uv - .5, uv - .5);
    }
    image.rgb *= 1. + scan * intensity;
    COLOR = image;
}
