shader_type sky;
// 三段渐变的天空、一个大太阳、几条平涂的长云。云只读一次噪声贴图。

uniform vec3 top : source_color;
uniform vec3 middle : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud : source_color;
uniform vec3 haze : source_color; // 地平线以下，和雾同色，地面尽头才接得上
uniform vec3 disc : source_color;
uniform float disc_size = 0.045; // 太阳的角半径，弧度。真太阳是 0.0047，画大了才有气氛
uniform float cover = 0.45;
uniform float stars = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, middle, smoothstep(0.02, 0.17, up));
	c = mix(c, top, smoothstep(0.12, 0.50, up));
	float angle = acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0));
	c += disc * (0.34 * exp(-angle * 5.0) + 0.14 * exp(-angle * 1.6));
	c = mix(c, disc * 1.25, 1.0 - smoothstep(disc_size, disc_size + 0.0025, angle));
	if (stars > 0.0 && up > 0.05) {
		vec2 cell = EYEDIR.xz / (0.4 + up) * 60.0;
		float spark = fract(sin(dot(floor(cell), vec2(12.98, 78.23))) * 43758.5);
		c += stars * step(0.988, spark) * smoothstep(0.30, 0.05, length(fract(cell) - 0.5)) * up;
	}
	// 长条云：左右拉长、上下压扁，三档平涂。
	float round_way = atan(EYEDIR.x, EYEDIR.z) * 0.4774648; // 绕一圈正好三遍，接缝对得上
	float body = textureLod(noise, vec2(round_way + TIME * 0.0004, up * 3.4 + 0.2), 1.0).r;
	float edge = 0.70 - cover * 0.30;
	float mass = smoothstep(edge, edge + 0.012, body) * smoothstep(0.03, 0.10, up) * (1.0 - smoothstep(0.42, 0.62, up));
	float core = smoothstep(edge + 0.07, edge + 0.082, body);
	c = mix(c, mix(cloud, mix(cloud, middle, 0.55), core), mass * 0.85 * (1.0 - exp(-angle * 6.0)));
	c = mix(haze, c, smoothstep(0.0, 0.03, EYEDIR.y));
	COLOR = c;
}
