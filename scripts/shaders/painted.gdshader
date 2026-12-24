shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// 手绘材质，全场的东西共用这一个。笔触、木纹、砖缝、掉漆都按顶点里带的数据现画，
// 顶点数据的含义见 mesh_buffer.gd，材质种类和 Shapes.Kind 的顺序一致。

uniform sampler2D strokes : repeat_enable, filter_linear_mipmap; // 笔触、木纹、斑点
uniform vec3 chip_color : source_color = vec3(0.43, 0.33, 0.28);

varying flat vec4 paint;

void vertex() {
	paint = CUSTOM0;
	NORMAL = normalize(NORMAL);
	COLOR.a = CUSTOM0.x;
	UV2 = min(UV2, vec2(50.0));
}

void fragment() {
	int kind = int(paint.w * 255.0) / 16;
	float lot = paint.z;
	float open = COLOR.a;
	float edge = paint.y;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec2 at = UV + vec2(lot * 7.3, lot * 3.7);
	vec3 broad = texture(strokes, at * 0.45).rgb;
	vec3 fine = texture(strokes, at * 1.6 + broad.r * 0.06).rgb;

	// 离这一面最近的边有多远。远处一个像素比边还宽，就让边淡掉。
	vec2 gap2 = UV2 - abs(UV);
	float gap = min(gap2.x, gap2.y);
	float soft = fwidth(gap) + 0.0005;
	float thick = clamp(min(UV2.x, UV2.y) * 0.10, 0.004, 0.016) * (0.55 + fine.r * 0.9);
	edge = max(edge, (1.0 - smoothstep(thick, thick + soft, gap)) * clamp(thick / soft, 0.0, 1.0));
	float shade = smoothstep(0.0, clamp(min(UV2.x, UV2.y) * 0.5, 0.02, 0.35), gap);

	float rough = 0.85;
	float shine = 0.25;
	float wear = 0.35;
	float metal = 0.0;
	vec3 under = chip_color;
	c *= 0.92 + 0.16 * lot;
	c *= mix(0.80, 1.18, broad.r * 0.65 + fine.r * 0.35);
	if (kind == 1) { // 木头：顺着长边的木纹，大块的面分成木板
		float plank = 0.22;
		float row = UV.y / plank + 0.5;
		float seam = UV2.y > 0.30 ? smoothstep(0.10, 0.02, abs(fract(row) - 0.5) * -1.0 + 0.5) : 0.0;
		float board = UV2.y > 0.30 ? fract(sin(floor(row) * 12.9 + lot * 40.0) * 43.7) : 0.5;
		float grain = texture(strokes, vec2(at.x * 0.5 + board * 3.0, at.y * 1.7)).g;
		c *= mix(0.60, 1.36, grain) * (0.86 + board * 0.28);
		c *= 1.0 - seam * 0.6;
		under = c * 1.9 + 0.02;
		wear = 0.5;
	} else if (kind == 2) { // 车漆
		rough = 0.42; shine = 0.5; wear = 0.8;
	} else if (kind == 3) { // 金属
		rough = 0.45; shine = 0.6; metal = 0.35; wear = 0.45; under = c * 1.7 + 0.03;
		c = mix(c, vec3(0.20, 0.085, 0.035), smoothstep(0.62, 0.82, broad.r * 0.6 + fine.b * 0.4) * 0.45);
	} else if (kind == 4) { // 布
		vec2 thread = sin(UV * 260.0) * clamp(1.0 - fwidth(UV.x) * 160.0, 0.0, 1.0);
		c *= 1.0 + thread.x * thread.y * 0.10;
		rough = 0.95; wear = 0.0;
	} else if (kind == 5) { // 橡胶、塑料
		c += 0.012; rough = 0.7; wear = 0.15; under = c * 2.0;
	} else if (kind == 6) { // 玻璃：斜着的反光
		float streak = smoothstep(0.45, 0.55, fract((UV.x + UV.y) * 0.9 + lot)) * smoothstep(0.95, 0.75, fract((UV.x + UV.y) * 0.9 + lot));
		c = mix(c, c * 1.8 + vec3(0.03, 0.045, 0.055), streak * 0.7);
		rough = 0.12; shine = 0.7; wear = 0.0;
	} else if (kind == 7) { // 水泥、灰泥、石头
		c *= 0.84 + fine.b * 0.32;
		c = mix(c, c * vec3(0.72, 0.68, 0.60), smoothstep(0.55, 0.85, broad.b));
		under = c * 1.35;
	} else if (kind == 8) { // 皮肤、头发、衣服
		rough = 0.65; wear = 0.0; shine = 0.3;
	} else if (kind == 9) { // 叶子
		c = mix(c * vec3(0.72, 0.80, 0.80), c * vec3(1.35, 1.25, 0.80), fine.r); wear = 0.0; rough = 0.95;
	} else if (kind == 10) { // 砖墙
		vec2 cell = vec2(UV.x / 0.42, UV.y / 0.17);
		cell.x += mod(floor(cell.y), 2.0) * 0.5;
		vec2 in_cell = abs(fract(cell) - 0.5);
		float joint = max(smoothstep(0.44, 0.48, in_cell.x), smoothstep(0.38, 0.46, in_cell.y));
		float brick = fract(sin(dot(floor(cell), vec2(12.98, 78.23))) * 437.5);
		c *= 0.72 + brick * 0.55;
		c = mix(c, vec3(0.34, 0.30, 0.25), joint * 0.7);
		under = c * 1.3;
	} else if (kind == 11) { // 白桦皮：横着的黑纹和疤
		float dash = texture(strokes, vec2(UV.x * 0.6, UV.y * 0.14)).b * 0.7 + texture(strokes, vec2(UV.x * 1.5 + 0.4, UV.y * 0.25)).b * 0.3;
		c = mix(c, vec3(0.035, 0.028, 0.026), smoothstep(0.55, 0.61, dash) * 0.9);
		wear = 0.0; rough = 0.8;
	}
	// 亮处偏暖，凹处偏蓝紫。
	c = mix(c, c * vec3(1.12, 1.0, 0.84), fine.b * 0.35);
	c = mix(c * vec3(0.42, 0.42, 0.58), c, smoothstep(0.0, 0.92, open));
	if (kind != 6 && kind != 8 && kind != 9) {
		c *= mix(0.80, 1.0, shade);
	}
	float chips = smoothstep(0.50, 0.66, edge * 0.62 + fine.b * 0.5 - 0.18 + wear * 0.12) * wear;
	c = mix(c, c * vec3(1.55, 1.48, 1.36) + 0.012, edge * (kind == 8 || kind == 6 || kind == 4 ? 0.18 : 0.55));
	c = mix(c, under, chips * 0.8);
	ALBEDO = c;
	ROUGHNESS = rough + (fine.b - 0.5) * 0.2;
	METALLIC = metal;
	SPECULAR = shine;
	AO = mix(1.0, open, 0.7);
	AO_LIGHT_AFFECT = 0.2;
	RIM = 0.08;
	RIM_TINT = 0.6;
}
