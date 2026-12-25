shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 进不去的残楼的墙：砖缝、掉灰、玻璃、钉死的木板、卷帘门在这里画，凸出来的窗框和窗台是 Facades.windows 另外摆的。
// UV 是墙上的位置（米），UV2 是这面墙的宽和高，COLOR.a 前一半是普通楼，后一半是底层开铺子的。
// 窗户大小和间距的算法和 Facades 里的一致。

uniform vec3 dust : source_color = vec3(0.79, 0.62, 0.46); // 墙脚积的沙，跟着地貌变
uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap; // 和 painted 共用，第 6 层是灰泥
uniform float lit = 0.0; // 夜里有几扇窗还亮着，0 到 1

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

// 一团团的随机数，掉灰、熏黑、爬山虎的边都靠它。
float cloud(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float shard(vec2 p) {
	return clamp((cloud(p) * 0.65 + cloud(p * 2.7 + 5.0) * 0.35 - 0.5) * 1.5 + 0.5, 0.0, 1.0);
}

// 一皮皮错开的砖，返回这块砖的深浅。
float bricks(vec2 p, float lot) {
	vec2 cell = vec2(p.x / 0.46, p.y / 0.17);
	cell.x += mod(floor(cell.y), 2.0) * 0.5;
	vec2 wide = fwidth(cell);
	vec2 seam = smoothstep(vec2(0.07) + wide, vec2(0.02), min(fract(cell), 1.0 - fract(cell)));
	float near = clamp(1.4 - wide.y * 1.6, 0.0, 1.0);
	return mix(1.0, (0.84 + 0.32 * hash(floor(cell) + lot)) * (1.0 - 0.42 * max(seam.x, seam.y)), near);
}

// 一个方框盖住多少，边缘按像素宽度柔化。
float cover(vec2 p, vec2 half_size, vec2 soft) {
	vec2 edge = clamp((half_size - abs(p)) / soft + 0.5, 0.0, 1.0);
	return edge.x * edge.y;
}

void fragment() {
	float lot = fract(mark * 2.0);
	bool shops = mark >= 0.5;
	vec2 soft = fwidth(UV) + 0.004;
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec3 glow = vec3(0.0);

	// 四种墙：抹灰墙、清水砖墙、预制水泥板、贴瓷砖的。平涂，只差颜色和分块。
	float make = floor(fract(lot * 7.31) * 4.0);
	vec3 c = paint;
	if (make == 1.0) {
		c = mix(paint, vec3(0.36, 0.135, 0.085) * mix(vec3(1.0), vec3(1.25, 1.35, 1.45), step(0.5, fract(lot * 23.0))), 0.72);
		c *= bricks(UV, lot);
	} else if (make == 2.0) {
		c = mix(vec3(dot(c, vec3(0.34))), c, 0.55) * (0.88 + 0.22 * hash(floor(vec2(UV.x / 2.7, UV.y / STOREY)) + lot * 9.0));
	} else if (make == 3.0) {
		c = mix(c, c * 1.18, step(0.5, fract(UV.x / 5.4 + lot)));
	}
	// 掉了灰的地方露出里面的砖，越往下掉得越多。
	vec3 skin = texture(surfaces, vec3(UV / 2.4 + lot * 3.0, 6.0)).rgb;
	float value = skin.b * 2.0 - 1.0;
	if (make != 1.0) {
		c *= 1.0 + value * 0.9;
	}
	float loose = shard(UV * 0.62 + lot * 17.0) + value * 0.25;
	float bare = smoothstep(0.0, 0.03, loose - 0.86 - UV.y * 0.012) * (make == 1.0 ? 0.0 : 1.0);
	c *= 1.0 - 0.35 * smoothstep(0.05, 0.0, abs(loose - 0.86 - UV.y * 0.012)) * (make == 1.0 ? 0.0 : 1.0); // 掉灰的边有一道厚度的影子
	c = mix(c, vec3(0.36, 0.15, 0.095) * bricks(UV, lot), bare);
	c *= 0.90 + 0.18 * shard(UV * 0.31 + lot * 5.0);
	// 墙脚一圈砖，雨水从窗台往下淌的脏印子。
	float base = 1.0 - smoothstep(0.62, 0.64, UV.y);
	if (!shops && make != 1.0) {
		c = mix(c, vec3(0.50, 0.24, 0.11) * bricks(UV, lot + 0.3), base);
		c *= 1.0 - 0.4 * smoothstep(0.05, 0.0, abs(UV.y - 0.66));
	}
	c *= 1.0 - 0.16 * smoothstep(0.55, 0.9, cloud(vec2(UV.x * 3.1, UV.y * 0.22 + lot * 9.0)));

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
		c = mix(c, paint * 1.30 + 0.02, cover(vec2(0.0, band), vec2(1.0, 0.12), vec2(1.0, soft.y)));
		c *= 1.0 - 0.34 * cover(vec2(0.0, band + 0.20), vec2(1.0, 0.08), vec2(1.0, soft.y));
	}

	if (level < levels) {
		bool shop = shops && level < 0.5;
		vec2 hole = shop ? vec2(wide * 0.5 - 0.22, 1.05) : (make == 2.0 ? vec2(wide * 0.5 - 0.30, 0.72) : (make == 3.0 ? vec2(0.92, 0.66) : (make == 1.0 ? vec2(0.52, 0.86) : vec2(0.62 + 0.18 * step(0.6, lot), 0.78))));
		vec2 q = shop ? p + vec2(0.0, 0.42) : p;
		// 烧过的窗户，上面一片黑。
		float burnt = step(0.86, pick2) * (shop ? 0.0 : 1.0);
		float soot = burnt * smoothstep(0.25, -0.10, abs(p.x) + (shard(p * 1.4 + pick * 9.0) - 0.5) * 0.7 - 0.95 + p.y * 0.25) * smoothstep(-0.6, -0.3, p.y);
		c = mix(c, vec3(0.045, 0.038, 0.045), soot * 0.85);
		vec3 frame = mix(paint * 1.5 + 0.04, vec3(0.62, 0.54, 0.44), 0.4) * (1.0 - soot * 0.6);
		c = mix(c, frame, cover(q, hole + 0.13, soft));
		float open = cover(q, hole, soft);
		// 玻璃分两块颜色，斜着切开，一眼就是玻璃。
		float slant = q.x + q.y * 0.45 + (pick - 0.5) * 0.7;
		vec3 glass = mix(vec3(0.016, 0.026, 0.040), vec3(0.055, 0.10, 0.135), max(step(abs(slant), 0.13), step(abs(slant - 0.26), 0.035)));
		if (shop) {
			if (pick < 0.62) { // 卷帘门
				glass = mix(vec3(0.24, 0.30, 0.33), vec3(0.46, 0.20, 0.12), step(0.35, pick)) * (0.82 + 0.24 * step(0.5, fract(UV.y / 0.30)));
			} else { // 碎了玻璃的橱窗
				glass = mix(glass, frame * 0.8, 1.0 - cover(vec2(abs(q.x) - hole.x * 0.5, q.y), vec2(hole.x * 0.5 - 0.05, 2.0), soft));
			}
		} else if (pick < 0.20) { // 钉着木板
			float board = (q.y + q.x * (pick - 0.1) * 1.4) / 0.36;
			glass = mix(glass, vec3(0.36, 0.19, 0.09) * (0.75 + 0.5 * hash(vec2(floor(board), pick))), step(0.10, fract(board)));
		} else if (pick < 0.42) { // 拉了一半的窗帘
			glass = mix(glass, mix(vec3(0.52, 0.26, 0.17), vec3(0.18, 0.30, 0.34), step(0.5, pick2)), step(hole.x * (0.1 + pick2 * 0.7), abs(q.x)));
		} else if (pick > 0.80) { // 只剩碎玻璃碴
			glass = mix(vec3(0.014, 0.014, 0.022), glass * 1.3, step(0.62, shard(q * 2.1 + pick * 5.0) * 0.6 + max(abs(q.x) / hole.x, abs(q.y) / hole.y) * 0.45));
		} else if (hash(cell + lot * 13.0) < lit) {
			glass = vec3(0.9, 0.55, 0.22);
			glow = glass * 0.9 * open;
		}
		if (!shop) { // 十字窗棂
			float bars = max(cover(vec2(q.x, 0.0), vec2(0.04, 1.0), vec2(soft.x, 1.0)), cover(vec2(0.0, q.y - 0.22), vec2(1.0, 0.04), vec2(1.0, soft.y)));
			bars *= step(0.20, pick) * step(pick, 0.80) * (1.0 - burnt);
			glass = mix(glass, frame * 0.9, bars);
			glow *= 1.0 - bars;
		}
		// 窗洞上沿和左边一道硬影子，看着是凹进去的。
		glass *= mix(0.45, 1.0, step(0.16, min(hole.y - q.y, q.x + hole.x)));
		c = mix(c, glass, open);
		if (shop) { // 门头招牌
			vec3 tone = mix(0.5 + 0.5 * cos(6.283 * (pick2 + vec3(0.02, 0.36, 0.62))), vec3(0.55, 0.42, 0.30), 0.45);
			c = mix(c, tone * 0.50, cover(p - vec2(0.0, 1.02), vec2(wide * 0.5 - 0.10, 0.27), soft));
		} else { // 窗台和它的影子
			c = mix(c, c * 0.62, cover(p + vec2(0.0, hole.y + 0.30), vec2(hole.x + 0.20, 0.09), soft));
			c = mix(c, frame * 1.15, cover(p + vec2(0.0, hole.y + 0.15), vec2(hole.x + 0.24, 0.07), soft));
		}
	}
	// 爬山虎从墙角往上长。
	float corner = min(UV.x, wall.x - UV.x);
	float reach = step(0.45, fract(lot * 3.7)) * (0.95 - corner * 0.16 - UV.y * 0.055);
	float leaf = shard(UV * 2.6 + lot * 2.0) * 0.55 + shard(UV * 0.7 + lot * 6.0) * 0.45;
	float ivy = smoothstep(-0.02, 0.05, reach - leaf);
	float blade = cloud(UV * 9.0) * 0.6 + cloud(UV * 21.0) * 0.4;
	c = mix(c, mix(vec3(0.030, 0.060, 0.018), vec3(0.16, 0.24, 0.055), smoothstep(0.25, 0.8, blade)), ivy * smoothstep(0.16, 0.30, blade + ivy * 0.1));
	// 墙脚积的沙。
	c = mix(c, dust * 0.8, smoothstep(0.55, 0.0, UV.y - shard(vec2(UV.x * 0.5, lot * 7.0)) * 0.5) * 0.55);
	ALBEDO = c;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
