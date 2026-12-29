shader_type spatial;
render_mode cull_disabled;
// 主角的材质。贴图是画师画好的，光只分柔和的明暗两大块，脸上不出脏影子；透明的地方抠掉，睫毛和眉毛是一片片贴上去的。

uniform sampler2D look : source_color, filter_linear_mipmap;
// 天光勾出来的轮廓，SkyLight 跟着天色改。
uniform vec3 edge = vec3(0.0);
// 变成丧尸以后夜里多出来的一层冷光。
uniform float moon = 0.0;
// 暗部的颜色和亮暗交界有多柔。
const vec3 SHADE = vec3(0.46, 0.38, 0.42);
const float SOFT = 0.62;

void fragment() {
	vec4 c = texture(look, UV);
	if (c.a < 0.45) {
		discard;
	}
	ALBEDO = c.rgb * 0.88;
	ROUGHNESS = 1.0;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float above = 0.55 + 0.45 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = edge * (0.22 * c.rgb + 0.8 * smoothstep(0.40, 0.95, rim) * above * (0.05 + c.rgb));
	// 贴图透明度在七成半上下的地方自己发亮：丧尸的眼睛、火星。
	EMISSION += c.rgb * 0.9 * smoothstep(0.12, 0.04, abs(c.a - 0.75));
	EMISSION += vec3(0.42, 0.62, 0.66) * moon * (0.42 * smoothstep(0.30, 0.95, rim) * above + 0.20 * c.rgb);
}

void light() {
	float lit = smoothstep(-SOFT, SOFT, dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		lit *= mix(0.45, 1.0, ATTENUATION);
		DIFFUSE_LIGHT += mix(SHADE * 0.55, vec3(1.0), lit) * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
	}
}
