shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// 进不去的残楼。窗户、窗台、钉死的木板、熏黑的墙、卷帘门全在这里画，一栋楼只有几个面。
// UV 是墙上的位置（米），UV2 是这面墙的宽和高，COLOR.a 前一半是普通楼，后一半是底层开铺子的。

uniform sampler2D strokes : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

const float STOREY = 3.0;

varying flat vec2 wall;
varying flat float mark;

void vertex() {
	wall = UV2;
	// 凑成整数份，同一面墙上每个像素抽到的签才一样。
	mark = floor(COLOR.a * 254.0 + 0.5) / 254.0;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 一个方框盖住多少，边缘按像素宽度柔化。
float cover(vec2 p, vec2 half_size, vec2 soft) {
	vec2 gap = half_size - abs(p);
	vec2 edge = clamp(gap / soft + 0.5, 0.0, 1.0);
	return edge.x * edge.y;
}

void fragment() {
	float lot = fract(mark * 2.0);
	bool shops = mark >= 0.5;
	vec2 soft = fwidth(UV) + 0.004;
	vec3 broad = texture(strokes, UV * 0.13 + lot * 3.7).rgb;
	vec3 fine = texture(strokes, UV * 0.55 + broad.r * 0.04).rgb;
	vec3 stain = texture(noise, UV * vec2(0.06, 0.035) + lot * 5.0).rgb;

	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec3 c = paint * mix(0.74, 1.20, broad.r * 0.6 + fine.r * 0.4);
	// 灰泥掉了，露出砖。
	vec2 brick_at = vec2(UV.x / 0.46, UV.y / 0.19);
	brick_at.x += mod(floor(brick_at.y), 2.0) * 0.5;
	vec2 joint = abs(fract(brick_at) - 0.5);
	float mortar = max(smoothstep(0.42, 0.48, joint.x), smoothstep(0.34, 0.46, joint.y));
	vec3 brick = vec3(0.34, 0.125, 0.075) * (0.65 + hash(floor(brick_at)) * 0.7);
	brick = mix(brick, vec3(0.30, 0.25, 0.20), mortar * 0.75 * clamp(1.2 - soft.y * 7.0, 0.0, 1.0));
	// 四种墙：掉了灰的抹灰墙、清水砖墙、预制水泥板、贴瓷砖的。
	float make = floor(fract(lot * 7.31) * 4.0);
	bool panels = make == 2.0;
	bool tiles = make == 3.0;
	float worn = stain.g * 0.86 + fine.b * 0.14 + (make == 1.0 ? 0.30 : (make == 0.0 ? 0.0 : -0.10));
	brick *= make == 1.0 ? mix(vec3(1.0), vec3(1.5, 1.7, 1.9), step(0.5, fract(lot * 23.0))) : vec3(1.0);
	float bare = smoothstep(0.60, 0.64, worn);
	float lip = (smoothstep(0.57, 0.60, worn) - bare) * (make == 1.0 ? 0.0 : 1.0);
	if (panels) {
		// 一块块板子深浅不一，板缝淌着锈水。
		vec2 slab = vec2(UV.x / 2.7, UV.y / STOREY);
		float seam = max(cover(vec2((fract(slab.x) - 0.5) * 2.7 - 1.35, 0.0), vec2(0.035, 1.0), vec2(soft.x, 1.0)), cover(vec2((fract(slab.x) - 0.5) * 2.7 + 1.35, 0.0), vec2(0.035, 1.0), vec2(soft.x, 1.0)));
		c = mix(vec3(dot(c, vec3(0.34))), c, 0.45) * (0.82 + 0.36 * hash(floor(slab) + lot * 9.0));
		c = mix(c, vec3(0.20, 0.105, 0.05), smoothstep(0.52, 0.72, texture(noise, vec2(UV.x * 0.4, UV.y * 0.02 + lot)).r) * 0.42);
		c *= 1.0 - seam * 0.5;
	} else if (tiles) {
		// 小瓷砖，掉了几片，窗户之间有竖条。
		vec2 tile_at = UV / 0.24;
		vec2 gap = abs(fract(tile_at) - 0.5);
		float grout = smoothstep(0.40, 0.48, max(gap.x, gap.y)) * clamp(1.3 - soft.x * 6.0, 0.0, 1.0);
		float gone = step(0.93, hash(floor(tile_at) + lot * 3.0) * 0.6 + stain.r * 0.62);
		c = mix(c * (0.86 + 0.24 * hash(floor(tile_at))), vec3(0.21, 0.19, 0.17), max(grout * 0.5, gone * clamp(1.2 - soft.x * 5.0, 0.0, 1.0)));
	}
	c = mix(c, brick, bare);
	c = mix(c, paint * 1.5 + 0.02, lip * 0.5);
	// 雨水顺着墙往下淌的脏印，墙脚返潮。
	float drip = texture(noise, vec2(UV.x * 0.23 + lot, UV.y * 0.012)).b;
	c *= mix(1.0, panels ? 0.55 : 0.70, smoothstep(0.50, 0.72, drip));
	c *= mix(0.58, 1.0, smoothstep(0.0, 1.8, UV.y + (stain.r - 0.5)));
	float rough = 0.92;

	float level = floor(UV.y / STOREY);
	float levels = floor(wall.y / STOREY + 0.1);
	float columns = max(1.0, floor((wall.x - 1.0) / 2.7));
	float wide = (wall.x - 1.0) / columns;
	float column = clamp(floor((UV.x - 0.5) / wide), 0.0, columns - 1.0);
	vec2 cell = vec2(column, level);
	vec2 p = vec2(UV.x - 0.5 - (column + 0.5) * wide, UV.y - level * STOREY - 1.62);
	float pick = hash(cell + lot * 91.0);
	float pick2 = hash(cell.yx * 1.7 + lot * 37.0);

	// 每层一道腰线，上亮下暗。
	float band = UV.y - floor(UV.y / STOREY + 0.5) * STOREY;
	if (level > 0.0 || band < 0.0) {
		c = mix(c, paint * 1.35 + 0.015, cover(vec2(0.0, band), vec2(1.0, 0.10), vec2(1.0, soft.y)) * 0.8);
		c *= 1.0 - 0.42 * cover(vec2(0.0, band + 0.19), vec2(1.0, 0.07), vec2(1.0, soft.y + 0.05));
	}

	if (level < levels) {
		bool shop = shops && level < 0.5;
		vec2 hole = shop ? vec2(wide * 0.5 - 0.22, 1.05) : (panels ? vec2(wide * 0.5 - 0.30, 0.72) : (tiles ? vec2(0.92, 0.66) : (make == 1.0 ? vec2(0.52, 0.86) : vec2(0.62 + 0.18 * step(0.6, lot), 0.78))));
		vec2 q = shop ? p + vec2(0.0, 0.42) : p;
		// 烧过的窗户，上面一片黑。
		float burnt = step(0.86, pick2) * (shop ? 0.0 : 1.0);
		float soot = burnt * smoothstep(1.25, 0.1, abs(p.x) + (stain.b - 0.5)) * smoothstep(-0.8, 0.6, p.y);
		c *= 1.0 - soot * 0.82;
		// 窗框、窗洞。
		float trim = cover(q, hole + 0.13, soft);
		vec3 frame = mix(paint * 1.55 + 0.03, vec3(0.42, 0.38, 0.32), 0.35) * (0.75 + fine.r * 0.5) * (1.0 - soot * 0.6);
		c = mix(c, frame, trim);
		float open = cover(q, hole, soft);
		vec3 glass = mix(vec3(0.018, 0.028, 0.042), vec3(0.09, 0.15, 0.20), smoothstep(-0.8, 0.9, p.y + p.x * 0.5));
		float streak = smoothstep(0.42, 0.50, fract((p.x + p.y) * 0.55 + pick)) * smoothstep(0.86, 0.72, fract((p.x + p.y) * 0.55 + pick));
		glass += vec3(0.05, 0.075, 0.09) * streak;
		if (shop) {
			// 卷帘门，或者碎了玻璃的橱窗。
			if (pick < 0.62) {
				float slat = fract(UV.y / 0.16);
				glass = mix(vec3(0.20, 0.23, 0.25), vec3(0.34, 0.20, 0.13), step(0.35, pick)) * (0.62 + 0.55 * smoothstep(0.0, 0.8, slat)) * (0.7 + fine.r * 0.6);
				float scrawl = smoothstep(0.045, 0.02, abs(texture(noise, q * 0.16 + pick * 7.0).r - 0.5)) * step(0.3, pick2);
				glass = mix(glass, mix(vec3(0.55, 0.10, 0.06), vec3(0.75, 0.62, 0.22), step(0.65, pick2)), scrawl * 0.75);
			} else {
				glass = mix(glass, frame * 0.8, 1.0 - cover(vec2(abs(q.x) - hole.x * 0.5, q.y), vec2(hole.x * 0.5 - 0.05, 2.0), soft));
			}
		} else if (pick < 0.20) {
			// 钉着木板。
			float board = fract((q.y + q.x * (pick - 0.1) * 1.4) / 0.34);
			vec3 wood = vec3(0.30, 0.165, 0.075) * (0.55 + texture(strokes, vec2(q.x * 0.5, q.y * 1.9) + pick * 9.0).g * 0.95);
			glass = mix(glass, wood, smoothstep(0.08, 0.14, board) * smoothstep(1.0, 0.93, board));
		} else if (pick < 0.42) {
			// 拉了一半的窗帘。
			vec3 cloth = mix(vec3(0.44, 0.30, 0.20), vec3(0.18, 0.26, 0.30), step(0.5, pick2)) * (0.7 + 0.5 * abs(sin(q.x * 14.0)));
			glass = mix(glass, cloth, step(hole.x * (0.1 + pick2 * 0.7), abs(q.x)) * 0.9);
		} else if (pick > 0.80) {
			// 只剩碎玻璃碴。
			float shard = texture(noise, q * 0.42 + pick * 5.0).r;
			glass = mix(vec3(0.008, 0.009, 0.012), glass * 1.4, smoothstep(0.50, 0.52, shard + max(abs(q.x) / hole.x, abs(q.y) / hole.y) * 0.22 - 0.12));
		}
		if (!shop) {
			// 十字窗棂。
			float bars = max(cover(vec2(q.x, 0.0), vec2(0.035, 1.0), vec2(soft.x, 1.0)), cover(vec2(0.0, q.y - 0.22), vec2(1.0, 0.035), vec2(1.0, soft.y)));
			glass = mix(glass, frame * 0.9, bars * step(0.20, pick) * step(pick, 0.80) * (1.0 - burnt));
		}
		// 窗洞上沿和左边有影子，看着是凹进去的。
		float deep = min(hole.y - q.y, q.x + hole.x);
		glass *= mix(0.38, 1.0, smoothstep(0.02, 0.26, deep));
		c = mix(c, glass, open);
		rough = mix(rough, shop && pick < 0.62 ? 0.7 : 0.30, open * step(0.20, pick));
		if (shop) {
			// 门头招牌，褪了色。
			vec3 tone = 0.5 + 0.5 * cos(6.283 * (pick2 + vec3(0.02, 0.36, 0.62)));
			vec3 sign = mix(tone, vec3(0.45, 0.40, 0.34), 0.45) * 0.42 * (0.6 + fine.r * 0.8);
			c = mix(c, sign, cover(p - vec2(0.0, 1.02), vec2(wide * 0.5 - 0.10, 0.27), soft));
		} else {
			// 窗台和它的影子。
			c = mix(c, c * 0.5, cover(p + vec2(0.0, hole.y + 0.34), vec2(hole.x + 0.10, 0.14), soft + 0.10) * 0.85);
			c = mix(c, frame * 1.18, cover(p + vec2(0.0, hole.y + 0.15), vec2(hole.x + 0.24, 0.07), soft));
		}
	}
	// 爬山虎从墙角往上长。
	float corner = min(UV.x, wall.x - UV.x);
	float climb = texture(noise, UV * 0.10 + lot * 2.0).r * 0.6 + texture(noise, UV * 0.42).g * 0.4;
	float reach = step(0.45, fract(lot * 3.7)) * (0.55 - corner * 0.06 - UV.y * 0.028);
	float ivy = smoothstep(0.0, 0.03, reach - (1.0 - climb) + 0.10);
	vec3 leaf = mix(vec3(0.035, 0.085, 0.022), vec3(0.17, 0.25, 0.055), texture(strokes, UV * 1.3).b) * (0.7 + fine.r * 0.6);
	c = mix(c, leaf, ivy);
	rough = mix(rough, 1.0, ivy);

	c *= mix(0.72, 1.0, smoothstep(0.0, 0.30, corner));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
