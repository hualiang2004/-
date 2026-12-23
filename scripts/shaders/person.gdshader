shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// 人物：笔触、褶皱和明暗都画在贴图里，颜色贴图的透明度存粗糙度。

uniform sampler2D look : source_color, filter_linear_mipmap;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap;

void fragment() {
	vec4 c = texture(look, UV);
	ALBEDO = c.rgb;
	ROUGHNESS = c.a;
	SPECULAR = 0.3;
	NORMAL_MAP = texture(bumps, UV).rgb;
	RIM = 0.10;
	RIM_TINT = 0.6;
}
