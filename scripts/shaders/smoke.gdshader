shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// 城里几处大火冒出来的烟柱，见 Backdrop。顶点放在烟柱的中线上，UV.x 是往左右哪边撑开，UV.y 从下到上，UV2 是火场的位置。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 eye;
uniform vec3 haze : source_color = vec3(0.74, 0.82, 0.84);
uniform vec3 light : source_color = vec3(1.0, 0.86, 0.64);
uniform float light_power = 1.75;

varying float near;

void vertex() {
	vec3 across = normalize(vec3(-(VERTEX.z - eye.z), 0.0, VERTEX.x - eye.x));
	float wide = mix(8.0, 84.0, pow(UV.y, 1.2));
	vec4 at = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX + across * (UV.x - 0.5) * wide, 1.0));
	at.z *= 0.02;
	POSITION = at;
	near = smoothstep(110.0, 190.0, distance(eye.xz, UV2));
}

void fragment() {
	float up = UV.y;
	vec2 at = vec2(UV.x * (0.10 + up * 0.35) + UV2.x * 0.013, up * 1.15 - TIME * 0.008);
	float body = texture(noise, at).r * 0.6 + texture(noise, at * 2.7 + vec2(0.0, -TIME * 0.006)).g * 0.4;
	float side = 1.0 - abs(UV.x - 0.5) * 2.0;
	float mass = smoothstep(0.24, 0.44, body * 0.62 + side * 0.44 - up * 0.08);
	vec3 dark = mix(vec3(0.045, 0.042, 0.046), vec3(0.24, 0.23, 0.24), up);
	vec3 c = dark * (0.35 + light * light_power * smoothstep(0.35, 0.75, body) * 0.9);
	ALBEDO = mix(c, haze, 0.10 + up * 0.34);
	ALPHA = mass * smoothstep(0.0, 0.05, up) * (1.0 - smoothstep(0.62, 1.0, up)) * 0.94 * near;
}
