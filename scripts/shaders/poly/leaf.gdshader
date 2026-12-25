shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// 远处的树片只剩剪影，近处的叶子一片一个颜色。

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float picture = 0.0;
uniform float near = 0.0;
uniform vec3 dark : source_color = vec3(0.30, 0.22, 0.16);
uniform vec3 pale : source_color = vec3(0.62, 0.46, 0.25);

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	if (near > 0.0 && distance(root.xz, CAMERA_POSITION_WORLD.xz) < near) {
		VERTEX = vec3(0.0);
	}
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.xz += vec2(0.03, 0.018) * COLOR.a * (sin(TIME * 1.3 + at.x * 0.6 + at.z * 0.4)) * (1.0 - picture);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
}

void fragment() {
	vec4 ink = texture(atlas, UV);
	if (ink.a < 0.4) {
		discard;
	}
	ALBEDO = mix(dark, pale, step(0.22, dot(ink.rgb, vec3(0.4))));
	ROUGHNESS = 1.0;
}
