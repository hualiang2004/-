shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 地面：平地、土坡、岩壁和马路共用一个材质。颜色来自色板（tools/art/palette.py），一行是一种地貌；
// 沙粒、枯草、岩石、柏油的细节来自贴图数组（tools/art/surfaces.py），只存深浅和凹凸，所以各种地貌共用一套。
// 色板的列：0-3 岩层，4-7 草皮（暗到亮），8 沙土，9 踩白的路，10-11 柏油，12 黄线，13 白线，14 锈土，15 枯草。

uniform sampler2D palette : source_color, repeat_disable, filter_nearest;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D roads : repeat_disable, filter_nearest; // r 是路口朝向，g 是不是柏油路，b、a 是首领地盘在格子里的位置，a 是 0 就没有
uniform sampler2D rows : repeat_disable, filter_nearest; // r 是这一格用色板的第几行，g 是首领地盘烧得多黑，1 是没烧过
uniform vec2 corner;
uniform vec2 cell = vec2(120.0, 150.0);
uniform float bend = 26.0;
uniform float road_half = 4.5;
// 仔细画过的地方：r 是土路，g 是枯草多密，b 是裸沙。范围外按噪声来。
uniform sampler2D cover : repeat_disable, filter_linear, hint_default_black;
uniform vec2 cover_corner = vec2(0.0);
uniform vec2 cover_size = vec2(0.0);
uniform float wet = 0.0;
uniform vec3 sky_tint : source_color = vec3(0.6);

varying vec3 place;
varying vec3 slope;
varying float path;
varying float paved; // 抬起来的马路，见 Grade
varying float dug; // 挖出来的坑，见 Yard
varying vec3 seen;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = MODEL_NORMAL_MATRIX * NORMAL;
	// 顶点色 r 是 0 的地方是小路。没写顶点色的网格读出来是 1，就是没有路。
	path = 1.0 - COLOR.r;
	paved = 1.0 - COLOR.g;
	dug = 1.0 - COLOR.b;
	seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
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

int row_of(vec2 here) {
	return int(texelFetch(rows, ivec2(clamp(here, vec2(0.0), vec2(textureSize(rows, 0)) - 1.0)), 0).r * 255.0 + 0.5);
}

// 两种地貌之间慢慢过渡：share 是隔壁那种占几成。
vec3 tone(int column, ivec2 row, float share) {
	return mix(texelFetch(palette, ivec2(column, row.x), 0).rgb, texelFetch(palette, ivec2(column, row.y), 0).rgb, share);
}

void fragment() {
	vec2 at = place.xz;
	vec2 size = vec2(textureSize(roads, 0));
	vec2 grid = (at - corner) / cell;
	vec2 here = clamp(floor(grid), vec2(0.0), size - 1.0);
	vec4 way = texelFetch(roads, ivec2(here), 0);
	vec2 middle = corner + (here + 0.5) * cell;
	vec3 broad = texture(noise, at * 0.0085).rgb;
	vec3 mid = texture(noise, at * 0.047 + 0.37).rgb;

	// 靠近哪条边界就和哪边的地貌混，边界弯弯曲曲，过渡十来米。
	vec2 inside = (grid - here) + (broad.gb - 0.5) * 0.16;
	vec2 to_edge = 0.5 - abs(inside - 0.5);
	bool sideways = to_edge.x * cell.x < to_edge.y * cell.y;
	vec2 step_to = sideways ? vec2(sign(inside.x - 0.5), 0.0) : vec2(0.0, sign(inside.y - 0.5));
	float gap = sideways ? to_edge.x * cell.x : to_edge.y * cell.y;
	ivec2 row = ivec2(row_of(here), row_of(here + step_to));
	float share = row.x == row.y ? 0.0 : clamp(0.5 - (gap + (mid.r - 0.5) * 6.0) / 14.0, 0.0, 1.0);

	// 草有多密、沙露出多少。
	float turf = smoothstep(0.30, 0.62, broad.r * 0.75 + mid.g * 0.40);
	float bare = 0.0;
	float track = path;
	vec2 spot = (at - cover_corner) / max(cover_size, vec2(1.0));
	if (cover_size.x > 0.0 && all(greaterThan(spot, vec2(0.0))) && all(lessThan(spot, vec2(1.0)))) {
		vec3 drawn = texture(cover, spot).rgb;
		turf = drawn.g;
		bare = drawn.b;
		track = max(track, drawn.r);
	}

	vec3 sand = texture(surfaces, vec3(at / 3.4, 0.0)).rgb;
	vec3 straw = texture(surfaces, vec3(at.yx / 2.7, 1.0)).rgb;
	// 深浅按细节的高低咬合，草和沙的边才毛茸茸的，不是一条淡淡的糊边。
	float grown = smoothstep(0.32, 0.68, turf + (straw.b - 0.5) * 1.1 + (mid.b - 0.5) * 0.35);
	vec3 soil = mix(tone(8, row, share), tone(9, row, share), clamp(0.30 + (broad.g - 0.5) * 2.0 + (mid.r - 0.5) * 0.9 + bare * 0.25, 0.0, 1.0));
	soil = mix(soil, tone(14, row, share), smoothstep(0.52, 0.80, broad.b * 0.7 + mid.g * 0.45) * 0.28);
	vec3 grass = mix(tone(5, row, share), tone(6, row, share), clamp(0.5 + (mid.g - 0.5) * 2.4, 0.0, 1.0));
	grass = mix(grass, tone(15, row, share), smoothstep(0.44, 0.66, broad.g + (mid.r - 0.5) * 0.4) * 0.6);
	vec3 c = mix(soil * (1.0 + (sand.b - 0.5) * 1.5), grass * (1.0 + (straw.b - 0.5) * 1.7), grown);
	vec2 bump = mix((sand.rg * 2.0 - 1.0) * 0.75, (straw.rg * 2.0 - 1.0) * 0.8, grown);

	// 首领的地盘：踩秃了、烧黑了。
	if (way.a > 0.0) {
		float reach = distance(at, corner + (here + way.ba) * cell) + (mid.r - 0.5) * 7.0;
		vec3 burnt = tone(8, row, share) * vec3(0.72, 0.66, 0.64) * texelFetch(rows, ivec2(here), 0).g * (0.6 + sand.b * 0.8);
		c = mix(c, burnt, smoothstep(9.6, 7.8, reach));
	}

	vec3 normal = normalize(slope);
	// 挖出来的坑壁棱角分明，按面算朝哪边。
	if (dug > 0.5) {
		vec3 face = normalize(cross(dFdx(seen), dFdy(seen)));
		normal = normalize((INV_VIEW_MATRIX * vec4(face * sign(dot(face, VIEW)), 0.0)).xyz);
	}
	bool raised = place.y > 0.03;
	// 小路踩白了，中间没有草，两边有车辙。
	float trodden = smoothstep(0.30, 0.62, track + (sand.b - 0.5) * 0.5 + (mid.r - 0.5) * 0.30);
	c = mix(c, tone(9, row, share) * (0.94 + (sand.b - 0.5) * 1.3), trodden * 0.85);
	bump = mix(bump, (sand.rg * 2.0 - 1.0) * 0.6, trodden);

	// 陡的地方露出岩石。坡度 40 到 44 度之间换，和能不能走上去一致。
	float cliff = 1.0 - smoothstep(0.700, 0.775, normal.y + (straw.b - 0.5) * 0.06);
	if (raised && cliff > 0.0) {
		vec2 wall = abs(normal.x) > abs(normal.z) ? place.zy : place.xy;
		vec3 stone = texture(surfaces, vec3(wall / 5.5, 3.0)).rgb;
		// 一层层水平的岩色，边界是软的。
		float level = (place.y + (broad.r - 0.5) * 7.0 + (mid.g - 0.5) * 1.5) / 2.6;
		float band = floor(level);
		vec3 low = tone(int(mod(band * 2.0 + floor(band * 0.37), 4.0)), row, share);
		vec3 high = tone(int(mod((band + 1.0) * 2.0 + floor((band + 1.0) * 0.37), 4.0)), row, share);
		vec3 rock = mix(mix(low, high, smoothstep(0.15, 0.85, fract(level))), mix(tone(1, row, share), tone(2, row, share), broad.g), 0.62) * (1.0 + (stone.b - 0.5) * 1.9);
		c = mix(c, rock, cliff * (1.0 - trodden * 0.7));
		vec3 side = abs(normal.x) > abs(normal.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec2 lean = (stone.rg * 2.0 - 1.0) * cliff;
		normal = normalize(normal + side * lean.x + vec3(0.0, 1.0, 0.0) * lean.y);
		bump *= 1.0 - cliff;
	}

	// 马路：旧柏油板，边上被沙子盖住，标线磨掉了一半。
	EMISSION = vec3(0.0);
	float off = road_distance(at - middle, int(way.r * 255.0 + 0.5));
	if (off < road_half + 3.4 && (!raised || paved > 0.5)) {
		float ragged = (mid.r - 0.5) * 2.4 + (sand.b - 0.5) * 1.6;
		if (way.g < 0.5) {
			// 土路：踩白的路面，两道深一点的车辙，中间剩一溜草。
			float rut = smoothstep(0.62, 0.30, abs(off - 1.1) + (sand.b - 0.5) * 0.4);
			float on = smoothstep(road_half - 0.4, road_half - 1.8, off + ragged);
			float mane = smoothstep(0.55, 0.15, off + (straw.b - 0.5) * 0.9) * smoothstep(0.45, 0.60, mid.g);
			vec3 dirt = mix(tone(9, row, share), tone(8, row, share) * 0.88, rut * 0.75) * (1.0 + (sand.b - 0.5) * 1.5);
			c = mix(c, mix(dirt, grass, mane * 0.7), on);
		} else {
			vec3 tar = texture(surfaces, vec3(at / 4.6, 2.0)).rgb;
			c = mix(c, tone(8, row, share) * (1.0 + (sand.b - 0.5) * 1.5), smoothstep(road_half + 2.0, road_half + 0.4, off + ragged));
			vec3 black = mix(tone(10, row, share), tone(11, row, share), clamp(0.5 + (broad.r - 0.5) * 2.2, 0.0, 1.0)) * (1.0 + (tar.b - 0.5) * 1.6);
			// 车轮压过的地方亮一点。
			black *= 1.0 + 0.10 * smoothstep(0.7, 0.2, abs(off - 2.3));
			float soft = fwidth(off) + 0.015;
			float worn = smoothstep(0.36, 0.52, tar.b * 0.55 + mid.b * 0.45);
			black = mix(black, tone(12, row, share), (1.0 - smoothstep(0.07, 0.07 + soft, abs(off - 0.20))) * worn * 0.85);
			black = mix(black, tone(13, row, share), (1.0 - smoothstep(0.07, 0.07 + soft, abs(off - road_half + 0.45))) * worn * 0.7);
			float drift = smoothstep(road_half - 0.5, road_half + 0.15, off + max(0.0, ragged) * 1.3);
			float road = 1.0 - drift;
			// 路面上薄薄一层浮沙。
			black = mix(black, tone(8, row, share), smoothstep(0.56, 0.80, mid.g + (sand.b - 0.5) * 0.5) * 0.35);
			c = mix(c, black, road);
			bump = mix(bump, (tar.rg * 2.0 - 1.0) * 0.6, road);
			// 雨水：整条路蒙着一层水光，越斜着看越亮，低处只比旁边亮一点，差多了就像迷彩。
			float graze = pow(1.0 - clamp(dot(VIEW, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0, 1.0), 3.0);
			EMISSION = sky_tint * (0.05 + 0.26 * graze) * road * (0.75 + 0.35 * smoothstep(0.45, 0.60, broad.r)) * wet;
		}
	}
	c *= 1.0 - wet * 0.42;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	normal = normalize(normal + vec3(bump.x, 0.0, -bump.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
