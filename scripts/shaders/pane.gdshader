shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// 车窗玻璃，从里面看：下雨时外面挂着水珠、一道道往下淌，玻璃四边起雾；夜里映出一点车里的暖光。
// UV 是玻璃上的位置（米，原点在正中，y 朝上），UV2 是半宽半高。COLOR.r 是 1 的是挡风玻璃，有雨刷；COLOR.g 是 1 的是天窗。

uniform float rain = 0.0;
uniform vec3 drop : source_color = vec3(0.86, 0.93, 0.66);
uniform vec3 haze : source_color = vec3(0.80, 0.80, 0.72);
uniform vec3 glow = vec3(0.0); // 映在玻璃上的灯光，线性
uniform float sweep = 0.0; // 雨刷的角度，弧度，0 是朝正上
uniform float reach = 1.0; // 雨刷有多长、隔多远，跟着车的半宽变
uniform float wiped = 0.0; // 雨刷开着几成

varying vec2 half_size;

void vertex() {
	half_size = UV2;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.31, 289.17))) * 43758.5453);
}

// 一层雨滴：返回 [水珠边缘的亮, 水珠, 淌过的痕迹]
vec3 layer(vec2 p, float size, float speed, float seed) {
	vec2 cell = p / vec2(size, size * 3.2);
	float column = floor(cell.x);
	float t = TIME * speed * (0.6 + 0.8 * hash(vec2(column, seed)));
	cell.y += t + hash(vec2(column, seed + 1.0)) * 9.0;
	float row = floor(cell.y);
	float have = step(0.45, hash(vec2(column + seed, row)));
	vec2 f = fract(cell);
	float x = 0.5 + 0.28 * (hash(vec2(row, column + seed)) - 0.5) + 0.06 * sin(cell.y * 9.0);
	float y = 0.22 + 0.10 * sin(TIME * 1.3 + column * 4.0 + row);
	vec2 d = vec2(f.x - x, (f.y - y) * 3.2);
	float r = 0.13 + 0.08 * hash(vec2(row, seed + column * 3.0));
	float dist = length(d * vec2(1.0, d.y > 0.0 ? 0.75 : 1.0));
	float bead = smoothstep(r, r * 0.75, dist) * have;
	float rim = bead * smoothstep(-0.4, 0.8, dot(normalize(d + 0.0001), vec2(0.4, -0.9)));
	float trail = have * smoothstep(0.06, 0.0, abs(f.x - x)) * smoothstep(y, y + 0.05, f.y) * smoothstep(1.0, 0.4, f.y);
	return vec3(rim, bead, trail);
}

void fragment() {
	vec2 p = UV;
	float edge = min(half_size.x - abs(p.x), half_size.y - abs(p.y));
	float keep = 1.0;
	if (COLOR.r > 0.5 && wiped > 0.0) { // 雨刷扫过的扇形里水少，刚扫过的最干净
		for (int i = 0; i < 2; i++) {
			vec2 from = (p - vec2((i == 0 ? -0.62 : 0.24) * reach, -half_size.y - 0.03)) / reach;
			float away = length(from);
			float angle = atan(from.x, from.y);
			float inside = smoothstep(0.66, 0.62, away) * smoothstep(0.10, 0.16, away) * smoothstep(1.02, 0.96, abs(angle));
			keep = min(keep, 1.0 - wiped * inside * (0.72 + 0.28 * smoothstep(0.5, 0.0, abs(angle - sweep))));
		}
	}
	vec2 run = COLOR.g > 0.5 ? p.yx * vec2(1.0, 0.25) : p;
	vec3 wet = vec3(0.0);
	if (rain > 0.0) {
		wet = layer(run, 0.050, 0.55, 1.0) + layer(run + 0.37, 0.034, 0.32, 7.0) * 0.8 + layer(run + 0.71, 0.018, 0.06, 13.0) * 0.6;
		wet *= rain * keep;
	}
	float mist = smoothstep(0.16, 0.0, edge) * (0.10 + 0.32 * rain) + 0.05 * rain * keep;
	mist *= 1.0 - clamp(wet.z + wet.y, 0.0, 1.0) * 0.8;
	// 斜着的一道反光，加上车里的灯光。
	float slash = smoothstep(0.06, 0.05, abs(fract((p.x + p.y * 0.45) * 0.62 + 0.2) - 0.5));
	vec3 c = haze * mist;
	float alpha = mist;
	c += vec3(0.02, 0.03, 0.02) * wet.y;
	alpha += wet.y * 0.30 + wet.z * 0.10;
	c += drop * wet.x * 0.62 + drop * wet.z * 0.07;
	alpha += wet.x * 0.35;
	c += glow * (0.05 + 0.10 * slash);
	alpha += 0.025 + 0.02 * slash;
	ALPHA = clamp(alpha, 0.0, 0.9);
	ALBEDO = c / max(ALPHA, 0.02);
}
