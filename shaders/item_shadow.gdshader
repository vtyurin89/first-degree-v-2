shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint : source_color;

void fragment() {
    // Screen-space taps follow the actual silhouette, including atlas regions.
    vec2 x = dFdx(UV) * 1.6;
    vec2 y = dFdy(UV) * 1.6;
    float alpha = 0.;
    for (int i = -1; i <= 1; i++) {
        for (int j = -1; j <= 1; j++) {
            alpha += texture(TEXTURE, UV + float(i)*x + float(j)*y).a;
        }
    }
    COLOR = vec4(tint.rgb, tint.a * alpha / 9.);
}
