shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// 盖在人物外面的一层颜色，只在轮廓附近显出来，看得清脸和衣服。精英的红光、挨打闪一下都用它。

uniform vec4 tint : source_color = vec4(1.0);
uniform float base = 0.0; // 正对镜头的地方盖多少

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.8);
	ALBEDO = tint.rgb;
	ALPHA = clamp(base + rim * tint.a, 0.0, 0.9);
}
