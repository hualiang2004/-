shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back, shadows_disabled, fog_disabled;
// 蓝色半透明的预览，边缘更亮，一明一暗地呼吸。

uniform vec3 tint : source_color = vec3(0.16, 0.50, 1.0);
uniform float strength = 0.6;

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	float pulse = 0.88 + 0.12 * sin(TIME * 4.0);
	ALBEDO = tint * (0.75 + rim * 1.3) + rim * 0.12;
	ALPHA = clamp((strength + rim * 0.55) * pulse, 0.0, 0.95);
}
