shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 低多边形的地面：平地、土坡、岩壁和马路共用一个材质。
// 颜色全部来自一张 色板（tools/art/palette.py），一行是一种地貌，不用大贴图。每个像素只读一次噪声贴图，其余是点取的小图。
// 色板的列：0-3 岩层，4-7 土，8-9 浮沙，10-11 柏油，12 黄线，13 白线，14 锈土，15 枯草。

uniform sampler2D palette : source_color, repeat_disable, filter_nearest;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D roads : repeat_disable, filter_nearest; // r 是路口朝向，g 是不是柏油路，b、a 是首领地盘在格子里的位置，a 是 0 就没有
uniform sampler2D rows : repeat_disable, filter_nearest; // r 是这一格用色板的第几行，g 是首领地盘烧得多黑，1 是没烧过
uniform vec2 corner;
uniform vec2 cell = vec2(120.0, 150.0);
uniform float bend = 26.0;
uniform float road_half = 4.5;
uniform float facet = 2.6; // 平地上一个三角面多宽，米
uniform float wet = 0.0;
uniform vec3 sky_tint : source_color = vec3(0.6);

varying vec3 place;
varying float path;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// 顶点色 r 是 0 的地方是小路。没写顶点色的网格读出来是 1，就是没有路。
	path = 1.0 - COLOR.r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float along(vec2 p, vec2 way) {
	return length(p - way * max(0.0, dot(p, way)));
}

// 离马路中线多远，算法和 WorldMap.local_road_distance 一致。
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

// 点落在哪个三角面里：xy 是面的中心，z 是这个面的随机数。
vec3 facet_at(vec2 at, float size) {
	vec2 p = at / size;
	p += 0.32 * vec2(sin(p.y * 1.7 + p.x * 0.6), sin(p.x * 1.9 - p.y * 0.5));
	p = vec2(p.x + p.y * 0.5, p.y);
	vec2 base = floor(p);
	float side = step(1.0, fract(p.x) + fract(p.y));
	vec2 mid = base + mix(vec2(0.33), vec2(0.67), side);
	mid.x -= mid.y * 0.5;
	return vec3(mid * size, hash(base + side * 0.41));
}

vec3 tone(float column, int row) {
	return texelFetch(palette, ivec2(int(column), row), 0).rgb;
}

void fragment() {
	vec2 at = place.xz;
	vec2 size = vec2(textureSize(roads, 0));
	vec2 grid = (at - corner) / cell;
	vec2 here = clamp(floor(grid), vec2(0.0), size - 1.0);
	vec4 way = texelFetch(roads, ivec2(here), 0);
	vec2 middle = corner + (here + 0.5) * cell;
	int arms = int(way.r * 255.0 + 0.5);

	vec3 tri = facet_at(at, facet);
	// 两种地貌的边界：每个三角面自己挑一边，交界处像碎玻璃一样咬在一起，不用混合。
	vec2 lean_to = (tri.xy - corner) / cell + (vec2(tri.z, fract(tri.z * 7.7)) - 0.5) * 0.22;
	int row = int(texelFetch(rows, ivec2(clamp(floor(lean_to), vec2(0.0), size - 1.0)), 0).r * 255.0 + 0.5);

	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	vec3 slope = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 broad = texture(noise, tri.xy * 0.011).rgb; // 按面的中心取，一个面一个值

	// 土：四档深浅，大片起伏加一点点每个面自己的随机。
	float shade = clamp((broad.r - 0.5) * 3.2 + 0.5 + (tri.z - 0.5) * 0.42, 0.0, 0.999);
	vec3 c = tone(4.0 + floor(shade * 4.0), row);
	c = mix(c, tone(15.0, row), step(0.60, broad.g + (tri.z - 0.5) * 0.10) * 0.75);
	c *= 0.93 + 0.14 * tri.z;
	// 首领的地盘：踩秃了、烧黑了，边上一块块三角形咬出去。
	if (way.a > 0.0) {
		float reach = distance(tri.xy, corner + (here + way.ba) * cell) + (tri.z - 0.5) * 4.0;
		vec3 bare = tone(4.0, row) * vec3(0.84, 0.78, 0.76) * texelFetch(rows, ivec2(here), 0).g * (0.92 + 0.16 * tri.z);
		c = mix(c, bare, step(reach, 8.6));
	}

	bool raised = place.y > 0.03;
	vec3 normal = vec3((tri.z - 0.5) * 0.26, 1.0, (fract(tri.z * 13.7) - 0.5) * 0.26);
	if (raised) {
		normal = slope;
		// 岩层：一层层水平的色带，层厚不一。坡度 40 到 44 度之间从沙土换成岩石，和能不能走上去一致。
		float level = place.y + sin(at.x * 0.07) * 0.8 + sin(at.y * 0.09 + 1.0) * 0.7;
		float band = floor(level / 1.35);
		vec3 rock = tone(floor(hash(vec2(band, 3.0)) * 3.999), row) * (0.93 + 0.14 * hash(vec2(band, 9.0)));
		c = mix(rock, mix(c, tone(8.0, row), 0.35), smoothstep(0.719, 0.766, slope.y));
		// 小路踩白了，石头也盖不住。
		c = mix(c, tone(9.0, row) * (0.95 + 0.10 * tri.z), step(0.45 + (tri.z - 0.5) * 0.3, path));
	}

	// 马路：大块的旧柏油板，边上被沙子盖住，标线磨掉了一半。
	float off = road_distance(at - middle, arms);
	if (off < road_half + 3.4 && !raised) {
		vec3 small = facet_at(at, 0.85);
		float bite = small.z * 1.1 + broad.b * 1.6;
		float road = way.g > 0.5 ? step(off, road_half + 0.15) : 0.0;
		vec3 slab = facet_at(at, 5.2);
		vec3 tar = tone(10.0 + step(0.55, slab.z), row) * (0.95 + 0.10 * slab.z);
		float soft = fwidth(off) + 0.01;
		float worn = step(0.30, small.z);
		tar = mix(tar, tone(12.0, row), (1.0 - smoothstep(0.07, 0.07 + soft, abs(off - 0.20))) * worn);
		tar = mix(tar, tone(13.0, row), (1.0 - smoothstep(0.07, 0.07 + soft, abs(off - road_half + 0.45))) * worn * 0.8);
		// 路肩碎土，再往里是漫上路面的沙。
		c = mix(c, tone(8.0, row) * (0.94 + 0.12 * small.z), 1.0 - smoothstep(road_half + 0.6 + bite, road_half + 0.65 + bite, off));
		float drift = step(road_half - 0.1 - pow(broad.g, 2.0) * 2.6 * small.z, off);
		if (way.g < 0.5) {
			// 土路：踩白的路面，两道深一点的车辙。
			float rut = step(abs(off - 1.1), 0.42 + small.z * 0.2);
			vec3 track = mix(tone(9.0, row), tone(8.0, row), 0.45 + rut * 0.55) * (1.0 - rut * 0.12) * (0.94 + 0.10 * small.z);
			c = mix(c, track, step(off, road_half - 1.3 + bite * 0.5));
		}
		c = mix(c, tar, road * (1.0 - drift));
		normal = mix(normal, vec3(0.0, 1.0, 0.0), road * (1.0 - drift));
		// 雨水：路面低处的积水映出天色，越斜着看越亮。
		float pool = road * step(0.50, broad.r + (slab.z - 0.5) * 0.25) * wet;
		float graze = pow(1.0 - clamp(dot(VIEW, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0, 1.0), 3.0);
		EMISSION = sky_tint * (0.06 + 0.42 * graze) * pool;
	}
	c *= 1.0 - wet * 0.42;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normal), 0.0)).xyz);
}
