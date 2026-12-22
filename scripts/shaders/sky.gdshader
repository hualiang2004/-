shader_type sky;
// 天空：上下渐变、太阳周围的光晕，加几层手绘的云。颜色由 SkyLight 按钟点给。

uniform vec3 top : source_color = vec3(0.25, 0.45, 0.75);
uniform vec3 horizon : source_color = vec3(0.75, 0.82, 0.85);
uniform vec3 cloud : source_color = vec3(1.0, 0.97, 0.9);
uniform float cover = 0.5;
uniform float stars = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, top, smoothstep(0.0, 0.55, pow(up, 0.75)));
	float toward = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	c += LIGHT0_COLOR * (pow(toward, 6.0) * 0.10 + pow(toward, 90.0) * 0.35 + smoothstep(0.9993, 0.9997, toward) * 1.2) * LIGHT0_ENERGY * 0.5;
	if (stars > 0.0 && up > 0.02) {
		vec2 cell = EYEDIR.xz / (0.4 + up) * 60.0;
		float spark = fract(sin(dot(floor(cell), vec2(12.98, 78.23))) * 43758.5);
		c += stars * step(0.985, spark) * smoothstep(0.35, 0.0, length(fract(cell) - 0.5)) * up;
	}
	if (up > 0.01) {
		vec2 at = EYEDIR.xz / (up + 0.22) * 0.16;
		vec2 drift = vec2(TIME * 0.0012, 0.0);
		float big = texture(noise, at * 0.9 + drift).r;
		float mid = texture(noise, at * 2.3 + drift * 1.6).g;
		float body = big * 0.68 + mid * 0.32;
		float edge = 0.66 - cover * 0.18;
		float mass = smoothstep(edge, edge + 0.045, body);
		// 朝太阳一侧亮，厚的地方底下偏暗，分成两三个色块。
		float thick = smoothstep(edge + 0.03, edge + 0.16, body);
		vec3 lit = mix(cloud, mix(cloud, horizon * 0.86, 0.65), smoothstep(0.35, 0.6, thick) * 0.6);
		c = mix(c, lit, mass * smoothstep(0.02, 0.20, up) * 0.92);
	}
	COLOR = c;
}
