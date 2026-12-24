shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// 草丛。每丛的深浅、枯黄程度、开哪种花放在 INSTANCE_CUSTOM 里，UV.y 是从根到尖。

uniform vec3 root : source_color = vec3(0.18, 0.27, 0.12);
uniform vec3 tip : source_color = vec3(0.52, 0.66, 0.24);
uniform vec3 dry : source_color = vec3(0.79, 0.72, 0.30);
uniform vec3 bloom_a : source_color = vec3(1.0);
uniform vec3 bloom_b : source_color = vec3(1.0);

varying vec3 tone;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float up = UV.y;
	float gust = sin(TIME * 1.6 + at.x * 0.7 + at.z * 0.45) + 0.4 * sin(TIME * 3.7 + at.x * 1.9);
	VERTEX.xz += vec2(0.05, 0.02) * gust * up * up;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.85));
	tone = mix(root, mix(tip, dry, INSTANCE_CUSTOM.y), pow(up, 1.2)) * (0.82 + 0.36 * INSTANCE_CUSTOM.x);
	if (INSTANCE_CUSTOM.z > 0.5) {
		tone = mix(tone, INSTANCE_CUSTOM.z > 1.5 ? bloom_b : bloom_a, smoothstep(0.45, 0.60, up));
	}
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 1.0;
	BACKLIGHT = tone * 0.4;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
