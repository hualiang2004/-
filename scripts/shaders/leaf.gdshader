shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// 树叶、灌木、蕨、野草、芦苇和远处的树片。颜色在顶点里，透明度存的是风吹动的幅度；贴图管形状和叶子上的深浅。

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float picture = 0.0; // 1 是远处的树片，贴图里就是最终颜色
uniform float near = 0.0; // 树片离镜头这么近时不画，那里有真的树

varying vec3 tone;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lot = fract(sin(dot(root.xz, vec2(12.98, 78.23))) * 43758.5);
	tone = pow(COLOR.rgb, vec3(2.2)) * (0.90 + 0.20 * lot);
	VERTEX.xz += vec2(0.030, 0.018) * COLOR.a * sin(TIME * 1.3 + at.x * 0.6 + at.z * 0.4) * (1.0 - picture);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.25));
	if (near > 0.0 && distance(CAMERA_POSITION_WORLD, root) < near) {
		VERTEX = vec3(0.0, -50.0, 0.0);
	}
}

void fragment() {
	vec4 leaf = texture(atlas, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = mix(tone * mix(0.55, 1.35, smoothstep(0.20, 0.80, leaf.r)), tone * leaf.rgb, picture);
	ROUGHNESS = 1.0;
	// 光从背后照过来，叶子透出一点亮。法线从整团的中心往外指，正反两面一样，不翻。
	BACKLIGHT = ALBEDO * 0.35 * (1.0 - picture);
}
