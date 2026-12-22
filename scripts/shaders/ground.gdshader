shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// 地面和马路画在一张大平面上：泥土、草皮、碎石路肩、柏油路面、裂缝和标线。
// 用自身坐标取样；巡航时一段路 40 米，所有纹理的周期都能整除 40，接缝看不出来。

uniform sampler2D ground : repeat_enable, filter_linear_mipmap; // 泥土、柏油、草皮
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 dirt : source_color = vec3(0.45, 0.38, 0.26);
uniform vec3 turf : source_color = vec3(0.25, 0.33, 0.14);
uniform vec3 tar : source_color = vec3(0.50, 0.475, 0.455);
uniform vec3 line : source_color = vec3(0.85, 0.56, 0.14);
uniform float lush = 0.6;
uniform float road_half = 4.5;
uniform float paved = 1.0; // 0 是土路，没有标线

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

float stripe(float x, float center, float half_width) {
	float soft = fwidth(x) + 0.004;
	return (1.0 - smoothstep(half_width - soft, half_width + soft, abs(x - center))) * clamp(half_width * 3.0 / soft, 0.0, 1.0);
}

void fragment() {
	vec3 rough = texture(noise, at * 0.1).rgb;
	vec3 fine = texture(noise, at * 0.45).rgb;
	float wide = texture(noise, at * 0.025).r;
	float off = abs(at.x) + (fine.g - 0.5) * 0.35 + (rough.r - 0.5) * 0.5;
	float road = 1.0 - smoothstep(road_half - 0.05, road_half + 0.10, off);
	float gravel = (1.0 - smoothstep(road_half + 0.1, road_half + 1.3, off)) * (1.0 - road);

	vec3 grain = texture(ground, at * 0.2).rgb;
	float grass = smoothstep(0.62 - lush * 0.45, 0.80 - lush * 0.45, rough.g * 0.45 + wide * 0.55 + (fine.r - 0.5) * 0.2) * (1.0 - gravel);
	vec3 soil = dirt * (0.55 + grain.r * 0.9) * (0.82 + rough.r * 0.36);
	soil = mix(soil, soil * vec3(0.78, 0.74, 0.70), smoothstep(0.55, 0.7, rough.b));
	vec3 lawn = turf * (0.45 + grain.b * 1.1) * mix(vec3(0.82, 0.92, 0.9), vec3(1.25, 1.12, 0.8), rough.g);
	vec3 c = mix(soil, lawn, grass);
	c = mix(c, dirt * vec3(0.95, 0.95, 1.0) * (0.45 + texture(ground, at * 0.6).g * 1.1), gravel * 0.75);

	if (road > 0.0) {
		vec3 way;
		if (paved > 0.5) {
			float tarry = texture(ground, at * 0.275).g;
			way = tar * (0.62 + tarry * 0.75) * (0.84 + rough.r * 0.32);
			float crack = smoothstep(0.030, 0.0, abs(texture(noise, at * 0.075 + 0.13).r - 0.5)) * smoothstep(0.42, 0.62, wide + 0.05);
			way *= 1.0 - crack * 0.6;
			way = mix(way, way * vec3(0.72, 0.70, 0.74), smoothstep(0.62, 0.66, texture(noise, at * 0.05 + 0.4).r) * 0.6);
			float worn = smoothstep(0.26, 0.44, fine.g * 0.6 + rough.r * 0.4 + 0.06);
			float middle = max(stripe(at.x, -0.14, 0.055), stripe(at.x, 0.14, 0.055));
			way = mix(way, line * (0.7 + tarry * 0.6), middle * worn * 0.95);
			way = mix(way, vec3(0.80, 0.78, 0.72) * (0.65 + tarry * 0.6), stripe(abs(at.x), road_half - 0.42, 0.06) * worn * 0.85);
		} else {
			// 两道车辙，中间长草。
			float rut = smoothstep(0.9, 0.35, abs(abs(at.x) - 1.1));
			way = dirt * (0.6 + grain.r * 0.8) * (0.88 + rough.r * 0.3) * mix(1.12, 0.74, rut);
			way = mix(way, lawn, (1.0 - rut) * smoothstep(0.45, 0.65, rough.g) * 0.6);
		}
		c = mix(c, way, road);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
