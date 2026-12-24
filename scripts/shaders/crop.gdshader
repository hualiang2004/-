shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 麦田。UV.x 是 1 的是侧面，看得到一根根麦秆；顶上是一垄垄的麦穗，风吹过去有一道道亮。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D ground : repeat_enable, filter_linear_mipmap;
uniform vec3 ripe : source_color = vec3(0.86, 0.66, 0.27);
uniform vec3 shade : source_color = vec3(0.46, 0.33, 0.12);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 rough = texture(noise, place.xz * 0.05).rgb;
	vec3 fine = texture(noise, vec2(place.x * 0.9, place.z * 0.35)).rgb;
	float ears = texture(ground, place.xz * 0.55).b;
	float row = abs(fract(place.x / 1.1 + (rough.r - 0.5) * 0.25) - 0.5) * 2.0;
	float fade = clamp(1.0 - fwidth(place.x) * 1.6, 0.0, 1.0);
	vec3 c = mix(shade, ripe, 0.30 + ears * 0.75);
	c *= mix(1.0, mix(1.10, 0.66, smoothstep(0.72, 0.98, row)), fade);
	c *= mix(vec3(0.84, 0.90, 0.80), vec3(1.16, 1.06, 0.9), rough.g);
	float gust = texture(noise, place.xz * vec2(0.020, 0.032) + TIME * vec2(0.030, 0.012)).g;
	c *= 0.90 + 0.34 * smoothstep(0.50, 0.66, gust);
	if (UV.x > 0.5) {
		float stalk = texture(noise, vec2((place.x + place.z) * 1.7, place.y * 0.10)).r;
		c = mix(shade * 0.55, c, UV.y) * (0.55 + stalk * 0.9);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	BACKLIGHT = c * 0.25;
}
