shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 不用 diffuse_lambert：开关手电、天黑亮灯、换画质时引擎要现编译着色，头几帧用的通用版本在这种写法下没有阳光，
// 整片地会闪暗一下。粗糙度写 0 的 wrap 和它算出来一样亮。
// 土坡用同一个着色器，陡的地方露出石头，和平地接得上。
// 整张大地图一块地：泥土、草皮、碎石路肩、柏油路面、裂缝和标线。
// 每一格的地貌和路口写在 dirts、turfs、roads 三张小图里，一格一个像素。路的算法和 WorldMap.local_road_distance 一致。

uniform sampler2D ground : repeat_enable, filter_linear_mipmap; // 泥土、柏油、草皮
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirts : source_color, repeat_disable, filter_nearest; // 透明度是草皮占多少
uniform sampler2D turfs : source_color, repeat_disable, filter_nearest; // 透明度是首领地盘烧得多黑，1 是没烧过
uniform sampler2D roads : repeat_disable, filter_nearest; // r 是路口朝向，g 是不是柏油路，b、a 是首领地盘在格子里的位置，a 是 0 就没有
uniform vec2 corner;
uniform vec2 cell = vec2(120.0, 150.0);
uniform float bend = 26.0;
uniform vec3 tar : source_color = vec3(0.50, 0.475, 0.455);
uniform vec3 line : source_color = vec3(0.85, 0.56, 0.14);
uniform float road_half = 4.5;

uniform sampler2D cliffs : source_color, repeat_disable, filter_nearest; // 坡上石头的颜色

varying vec3 place;
varying float lean;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lean = NORMAL.y;
}

float stripe(float x, float center, float half_width) {
	float soft = fwidth(x) + 0.004;
	return (1.0 - smoothstep(half_width - soft, half_width + soft, abs(x - center))) * clamp(half_width * 3.0 / soft, 0.0, 1.0);
}

float along(vec2 p, vec2 way) {
	return length(p - way * max(0.0, dot(p, way)));
}

float road_distance(vec2 p, int bits) {
	bool north = (bits & 1) != 0;
	bool east = (bits & 2) != 0;
	bool south = (bits & 4) != 0;
	bool west = (bits & 8) != 0;
	if (north != south && east != west) {
		vec2 q = p * vec2(east ? 1.0 : -1.0, south ? 1.0 : -1.0);
		if (q.x < bend && q.y < bend) {
			return abs(distance(q, vec2(bend)) - bend);
		}
		return min(q.y >= bend ? abs(q.x) : 1e4, q.x >= bend ? abs(q.y) : 1e4);
	}
	float best = 1e4;
	if (north) best = min(best, along(p, vec2(0.0, -1.0)));
	if (east) best = min(best, along(p, vec2(1.0, 0.0)));
	if (south) best = min(best, along(p, vec2(0.0, 1.0)));
	if (west) best = min(best, along(p, vec2(-1.0, 0.0)));
	return best;
}

void fragment() {
	vec2 at = place.xz;
	vec2 size = vec2(textureSize(roads, 0));
	vec2 grid = (at - corner) / cell;
	vec2 here = clamp(floor(grid), vec2(0.0), size - 1.0);
	vec4 way_info = texelFetch(roads, ivec2(here), 0);
	float middle_off = road_distance(at - corner - (here + 0.5) * cell, int(way_info.r * 255.0 + 0.5));
	float paved = way_info.g;
	// 相邻两格的颜色在边界附近慢慢换过去，边界弯弯曲曲的。
	vec2 bent = grid + (texture(noise, at * 0.012).rg - 0.5) * 0.45 - 0.5;
	vec2 blend = smoothstep(0.32, 0.68, fract(bent));
	ivec2 low = ivec2(clamp(floor(bent), vec2(0.0), size - 1.0));
	ivec2 high = ivec2(clamp(floor(bent) + 1.0, vec2(0.0), size - 1.0));
	vec4 dirt_lush = mix(mix(texelFetch(dirts, low, 0), texelFetch(dirts, ivec2(high.x, low.y), 0), blend.x),
		mix(texelFetch(dirts, ivec2(low.x, high.y), 0), texelFetch(dirts, high, 0), blend.x), blend.y);
	vec3 turf = mix(mix(texelFetch(turfs, low, 0), texelFetch(turfs, ivec2(high.x, low.y), 0), blend.x),
		mix(texelFetch(turfs, ivec2(low.x, high.y), 0), texelFetch(turfs, high, 0), blend.x), blend.y).rgb;
	vec3 dirt = dirt_lush.rgb;
	float lush = dirt_lush.a;
	vec3 rough = texture(noise, at * 0.1).rgb;
	vec3 fine = texture(noise, at * 0.45).rgb;
	float wide = texture(noise, at * 0.025).r;
	float off = middle_off + (fine.g - 0.5) * 0.35 + (rough.r - 0.5) * 0.5;
	float road = 1.0 - smoothstep(road_half - 0.05, road_half + 0.10, off);
	float gravel = (1.0 - smoothstep(road_half + 0.1, road_half + 1.3, off)) * (1.0 - road);

	vec3 grain = texture(ground, at * 0.2).rgb;
	float grass = smoothstep(0.62 - lush * 0.45, 0.80 - lush * 0.45, rough.g * 0.45 + wide * 0.55 + (fine.r - 0.5) * 0.2) * (1.0 - gravel);
	// 首领的地盘：草踩秃了，边上毛毛糙糙的。
	float bare = 0.0;
	if (way_info.a > 0.0) {
		float far = distance(at, corner + (here + way_info.ba) * cell) + (rough.g - 0.5) * 9.0 + (fine.r - 0.5) * 2.4;
		bare = 1.0 - smoothstep(7.4, 9.6, far);
		dirt *= mix(vec3(1.0), vec3(0.84, 0.78, 0.74) * texelFetch(turfs, ivec2(here), 0).a, bare);
	}
	vec3 soil = dirt * (0.55 + grain.r * 0.9) * (0.82 + rough.r * 0.36);
	soil = mix(soil, soil * vec3(0.78, 0.74, 0.70), smoothstep(0.55, 0.7, rough.b));
	vec3 lawn = turf * (0.45 + grain.b * 1.1) * mix(vec3(0.82, 0.92, 0.9), vec3(1.25, 1.12, 0.8), rough.g);
	// 大块大块的深浅：有的地方茂盛，有的地方晒黄了，远看才有层次。
	float patch = texture(noise, at * 0.0065 + 0.31).g;
	float sunny = texture(noise, at * 0.017 + 0.7).b;
	lawn *= mix(vec3(0.62, 0.80, 0.74), vec3(1.14, 1.04, 0.80), smoothstep(0.32, 0.68, patch * 0.65 + sunny * 0.35));
	// 晒干的黄草地和踩秃的土，一块一块的，平地远看也不单调。
	float parched = smoothstep(0.52, 0.66, texture(noise, at * 0.0125 + 0.53).b * 0.7 + rough.r * 0.3);
	lawn = mix(lawn, turf * vec3(1.75, 1.32, 0.78) * (0.55 + grain.b * 0.9), parched * 0.62 * step(turf.r, turf.g));
	grass *= 1.0 - 0.8 * smoothstep(0.60, 0.68, texture(noise, at * 0.021 + 0.17).g * 0.72 + rough.b * 0.28);
	// 山上走出来的小路：网格写了顶点色，红是 0 的地方。
	float path = 1.0 - smoothstep(0.35, 0.65, COLOR.r + (fine.g - 0.5) * 0.35);
	soil = mix(soil, dirt * vec3(1.16, 1.04, 0.86) * (0.72 + grain.r * 0.6), path);
	grass *= 1.0 - max(bare * 0.94, path);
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
			float middle = stripe(middle_off, 0.14, 0.055);
			way = mix(way, line * (0.7 + tarry * 0.6), middle * worn * 0.95);
			way = mix(way, vec3(0.80, 0.78, 0.72) * (0.65 + tarry * 0.6), stripe(middle_off, road_half - 0.42, 0.06) * worn * 0.85);
		} else {
			// 两道车辙，中间长草。
			float rut = smoothstep(0.9, 0.35, abs(middle_off - 1.1));
			way = dirt * (0.6 + grain.r * 0.8) * (0.88 + rough.r * 0.3) * mix(1.12, 0.74, rut);
			way = mix(way, lawn, (1.0 - rut) * smoothstep(0.45, 0.65, rough.g) * 0.6);
		}
		c = mix(c, way, road);
	}
	// 坡：越陡越露石头，一层层的横纹；坡脚压暗，和平地分得开。
	float steep = 1.0 - smoothstep(0.66, 0.90, lean + (rough.g - 0.5) * 0.28);
	steep *= 1.0 - path;
	if (place.y > 0.03) {
		vec3 rock = mix(texelFetch(cliffs, low, 0), texelFetch(cliffs, high, 0), blend.y).rgb;
		float layer = texture(noise, vec2(place.y * 0.16 + rough.r * 0.10, at.x * 0.004 + at.y * 0.004)).g;
		float crack = texture(noise, vec2((at.x + at.y) * 0.11, place.y * 0.05)).r;
		rock *= (0.42 + layer * 0.95) * (0.70 + crack * 0.6) * (0.8 + fine.r * 0.4);
		c = mix(c, rock, steep);
		c *= mix(0.66, 1.0, smoothstep(0.0, 1.5, place.y));
		c *= mix(1.0, 1.14, smoothstep(2.0, 7.0, place.y) * (1.0 - steep));
	}
	// 云影慢慢飘过去。
	float cloud = texture(noise, at * 0.0042 + TIME * vec2(0.0016, 0.0007)).r;
	c *= mix(0.74, 1.06, smoothstep(0.40, 0.56, cloud));
	ALBEDO = c;
	ROUGHNESS = 0.0;
}
