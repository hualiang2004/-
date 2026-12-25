shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 车灯的光锥：一个开口的圆锥面片，叠加混合，假装是雾里的光柱。
// 不读深度图也不读贴图。UV.y 从灯头 0 到远端 1。

uniform vec3 tint : source_color = vec3(1.0, 0.85, 0.62);
uniform float power = 0.35; // 跟雾走：黄昏不开，酸雨 0.17，尸潮夜 0.26

void fragment() {
	// 斜着看锥面的边缘时淡掉，看不出是一张皮。
	float face = abs(dot(normalize(NORMAL), VIEW));
	float body = smoothstep(0.02, 0.60, face);
	float fall = pow(1.0 - UV.y, 1.8) * smoothstep(0.0, 0.03, UV.y);
	// 两道慢慢滚动的正弦，像光里飘着灰。
	float drift = 0.82 + 0.18 * sin(UV.y * 17.0 - TIME * 1.3 + sin(UV.x * 12.6 + TIME * 0.5) * 2.0);
	ALBEDO = tint * body * fall * drift * power;
}
