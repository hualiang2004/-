shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// 草丛。每丛的深浅、枯黄程度、开哪种花放在 INSTANCE_CUSTOM 里，UV.y 是从根到尖，UV.x 是每片叶子的随机数。

uniform vec3 root : source_color = vec3(0.18, 0.27, 0.12);
uniform vec3 tip : source_color = vec3(0.52, 0.66, 0.24);
uniform vec3 dry : source_color = vec3(0.79, 0.72, 0.30);
uniform vec3 bloom_a : source_color = vec3(1.0);
uniform vec3 bloom_b : source_color = vec3(1.0);

uniform float night = 0.0; // 夜里草伏低一截、草尖不反光，藏在里面的丧尸才露得出上半身

varying vec3 tone;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float up = UV.y;
	float gust = sin(TIME * 1.6 + at.x * 0.7 + at.z * 0.45) + 0.4 * sin(TIME * 3.7 + at.x * 1.9);
	// 远处的草慢慢矮下去，不会在某个距离上忽然没了；同时变粗一点，免得细成闪烁的点。
	float away = distance(at, CAMERA_POSITION_WORLD);
	VERTEX.y *= 1.0 - smoothstep(24.0, 38.0, away);
	VERTEX.y *= 1.0 - 0.42 * night;
	VERTEX.xz *= 1.0 + smoothstep(8.0, 30.0, away) * 0.6;
	VERTEX.xz += vec2(0.05, 0.02) * gust * up * up;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.85));
	tone = mix(root, mix(tip, dry, INSTANCE_CUSTOM.y), pow(up, 1.2)) * (0.78 + 0.26 * INSTANCE_CUSTOM.x + 0.22 * UV.x);
	if (INSTANCE_CUSTOM.z > 0.5) {
		tone = mix(tone, INSTANCE_CUSTOM.z > 1.5 ? bloom_b : bloom_a, smoothstep(0.80, 0.92, up));
	}
	tone *= 1.0 - 0.45 * night * up;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 1.0;
	BACKLIGHT = tone * 0.25;
}
