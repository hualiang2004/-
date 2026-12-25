shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 麦田：一垄一垄的金色色块，风吹过去有一道道亮。UV.x 是 1 的是侧面。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 ripe : source_color = vec3(0.76, 0.59, 0.36);
uniform vec3 shade : source_color = vec3(0.52, 0.38, 0.23);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// 每垄 1.1 米宽，切成一截截斜的小块，一块一个颜色。
	vec2 p = vec2(place.x / 1.1, place.z / 1.7);
	p.y += p.x * 0.5;
	vec2 cell = floor(p);
	float lot = hash(cell + step(1.0, fract(p.x) + fract(p.y)) * 0.41);
	float far = clamp(1.0 - fwidth(place.x) * 1.4, 0.0, 1.0);
	float row = smoothstep(0.36, 0.40, abs(fract(p.x) - 0.5)) * far;
	vec3 c = mix(shade, ripe, 0.62 + floor(lot * 3.0) * 0.19);
	c *= 1.0 - row * 0.30;
	float gust = texture(noise, cell * vec2(0.022, 0.05) + TIME * vec2(0.030, 0.012)).g;
	c *= 1.0 + 0.12 * step(0.56, gust);
	if (UV.x > 0.5) {
		float stalk = hash(vec2(floor((place.x + place.z) * 7.0), 2.0));
		c = mix(shade * 0.62, c, step(0.55 + stalk * 0.3, UV.y)) * (0.86 + stalk * 0.2);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
