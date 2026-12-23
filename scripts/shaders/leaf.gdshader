shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// 树叶、灌木和远处的树片。颜色在顶点里，透明度存的是风吹动的幅度；贴图只管形状和深浅。

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float wind = 1.0;
uniform float picture = 0.0; // 1 是远处的树片，贴图里就是最终颜色

uniform float near = 0.0; // 树片离镜头这么近时不画，那里有真的树

varying vec3 tone;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lot = fract(sin(dot(root.xz, vec2(12.98, 78.23))) * 43758.5);
	tone = pow(COLOR.rgb, vec3(2.2));
	tone *= mix(vec3(0.86, 0.94, 0.96), vec3(1.22, 1.08, 0.86), lot);
	float gust = sin(TIME * 1.3 + at.x * 0.6 + at.z * 0.4) + 0.5 * sin(TIME * 3.1 + at.y * 1.7 + lot * 6.0);
	VERTEX.xz += vec2(0.030, 0.018) * gust * COLOR.a * wind;
	if (near > 0.0 && distance(CAMERA_POSITION_WORLD, root) < near) {
		VERTEX = vec3(0.0, -50.0, 0.0);
	}
}

void fragment() {
	vec4 leaf = texture(atlas, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = mix(tone * (0.35 + leaf.r * 1.3), tone * leaf.rgb, picture);
	ROUGHNESS = 1.0;
	BACKLIGHT = tone * 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
