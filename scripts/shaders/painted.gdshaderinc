// 车、房子、树干、石头、杂物共用的材质：颜色在顶点里，木纹、锈斑、树皮这些来自一张共用的贴图数组（tools/art/surfaces.py），每个像素只读一次。
// 顶点数据见 mesh_buffer.gd：UV 是这一面上的位置（米），UV2 是面中心到两边的距离，CUSTOM0 = [环境遮蔽, 棱边, 随机数, 材质种类]，种类和 Shapes.Kind 的顺序一致。
// dust、wet、sky_tint 由 SkyLight 跟着天色和地貌改。

uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap;
uniform vec3 dust : source_color = vec3(0.79, 0.51, 0.32); // 落在朝上那些面的沙尘
uniform float dust_share = 0.35;
uniform vec3 rust : source_color = vec3(0.50, 0.22, 0.11);
uniform float wet = 0.0; // 下酸雨时东西变深，朝上的面映出一点天色
uniform vec3 sky_tint : source_color = vec3(0.6);

#ifdef COZY
#include "res://scripts/shaders/cozy.gdshaderinc"
uniform mat4 to_room; // 世界坐标换到车厢坐标
#endif

varying flat vec4 paint;
varying vec3 place;
varying vec3 facing;
varying vec3 body; // 模型自己的坐标，车漆的锈跟着车走

void vertex() {
	paint = CUSTOM0;
	COLOR.a = CUSTOM0.x;
	UV2 = min(UV2, vec2(50.0));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	body = VERTEX;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	int kind = int(paint.w * 255.0) / 16;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (0.93 + 0.14 * paint.z);

	// 每种材质读哪一层、一张铺多少米、花纹多重、凹凸多深。
	vec2 at = UV + paint.z * vec2(3.7, 5.3);
	float layer = 6.0;
	vec2 tile = vec2(2.4);
	vec2 power = vec2(0.45, 0.35);
	if (kind == 1) { // 大块的木头是拼板，小件只有顺着长的纹
		bool planks = UV2.y > 0.30;
		layer = 5.0;
		at = planks ? at : vec2(at.x, at.y * 0.12);
		tile = vec2(2.6);
		power = vec2(0.95, planks ? 0.9 : 0.2);
	} else if (kind == 2 || kind == 3) { // 车漆和金属
		layer = 7.0;
		tile = vec2(1.8);
		power = vec2(0.35, 0.25);
	} else if (kind == 7 && UV2.x > 49.0) { // 石头按世界坐标铺，不挑面
		layer = 3.0;
		vec3 a = abs(facing);
		at = a.y > max(a.x, a.z) ? place.xz : (a.x > a.z ? place.zy : place.xy);
		tile = vec2(1.9);
		power = vec2(0.9, 0.9);
		c *= vec3(1.9, 1.7, 1.5);
	} else if (kind == 7) { // 水泥和灰泥
		power = vec2(0.9, 0.6);
	} else if (kind == 12) { // 树皮
		layer = 4.0;
		tile = vec2(1.25, 1.5);
		power = vec2(1.15, 1.1);
	} else if (kind == 13) { // 新刷的车漆，几乎没有锈
		layer = 7.0;
		tile = vec2(2.6);
		power = vec2(0.10, 0.06);
	} else if (kind == 15) { // 瓦
		power = vec2(0.7, 0.4);
	} else if (kind == 6 || kind == 8 || kind == 9 || kind == 14) {
		power = vec2(0.0);
	}
	vec2 uv = at / tile;
	vec3 skin = texture(surfaces, vec3(uv, layer)).rgb;
	float value = skin.b * 2.0 - 1.0;
	c *= 1.0 + value * power.x;

	// 整面的外墙和木板墙：墙头淌下来的黑水，墙脚返潮，灰泥掉了露出砖，木板的漆剥到露底。
	if ((kind == 7 || kind == 1) && min(UV2.x, UV2.y) > 0.42 && UV2.x < 49.0 && abs(facing.y) < 0.3) {
		vec2 on = vec2(abs(facing.x) > abs(facing.z) ? place.z : place.x, place.y);
		float blot = cloud(on * 0.75 + 3.0) * 0.62 + cloud(on * 2.3) * 0.38;
		float edge = fwidth(blot) + 0.012;
		if (kind == 7) {
			float hold = blot + value * 0.16 - 0.655;
			vec2 cell = vec2(on.x / 0.44, on.y / 0.16);
			cell.x += mod(floor(cell.y), 2.0) * 0.5;
			vec2 seam = abs(fract(cell) - 0.5);
			vec3 brick = vec3(0.34, 0.135, 0.08) * (0.75 + 0.5 * hash(floor(cell))) * (1.0 - 0.45 * max(smoothstep(0.43, 0.48, seam.x), smoothstep(0.36, 0.45, seam.y)));
			c *= 1.0 - 0.45 * smoothstep(0.05, 0.0, abs(hold));
			c = mix(c, brick, smoothstep(0.0, edge, hold));
		} else {
			float bare = smoothstep(0.0, edge, cloud(on * vec2(0.8, 3.6)) * 0.55 + blot * 0.45 + value * 0.22 - 0.60);
			c = mix(c, vec3(0.20, 0.15, 0.105) * (1.0 + value * 0.6), bare * 0.85);
		}
		float drop = UV2.y - UV.y;
		c *= 1.0 - 0.50 * smoothstep(0.1, 0.9, cloud(vec2(on.x * 2.3, 1.0)) * 1.35 - drop * 0.42);
		c = mix(c, c * vec3(0.46, 0.38, 0.32), 0.8 * smoothstep(0.9, 0.0, (UV2.y + UV.y) / 1.3 - cloud(vec2(on.x * 1.1, 7.0)) * 0.6));
	}

	// 没有存切线，用屏幕上相邻像素的位置和贴图坐标现算。
	vec3 n = normalize(NORMAL);
	if (power.y > 0.0) {
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec2 ux = dFdx(uv);
		vec2 uy = dFdy(uv);
		vec3 across = cross(py, n) * ux.x + cross(n, px) * uy.x;
		vec3 along = cross(py, n) * ux.y + cross(n, px) * uy.y;
		float size = inversesqrt(max(max(dot(across, across), dot(along, along)), 1e-12));
		vec2 lean = (skin.rg * 2.0 - 1.0) * power.y;
		lean = (abs(ux.x) + abs(uy.x) > 0.5) ? vec2(0.0) : lean;
		n = normalize(n - (across * lean.x + along * lean.y) * size * -1.0);
	}
	NORMAL = n;
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;

	if (kind == 10) { // 砖墙
		vec2 cell = vec2(UV.x / 0.44, UV.y / 0.15);
		cell.x += mod(floor(cell.y), 2.0) * 0.5;
		vec2 soft = fwidth(cell);
		vec2 seam = smoothstep(vec2(0.03) + soft, vec2(0.01), min(fract(cell), 1.0 - fract(cell)));
		float fade = clamp(1.3 - soft.y * 1.6, 0.0, 1.0);
		c *= mix(1.0, 0.84 + 0.30 * hash(floor(cell) + paint.z), fade);
		c = mix(c, c * 0.62 + 0.05, max(seam.x, seam.y) * fade * 0.8);
	} else if (kind == 15) { // 一片片瓦：每片深浅不同，中间鼓、两边有缝
		float run = UV.x / 0.42 + paint.z * 7.0;
		float soft = fwidth(run);
		float fade = clamp(1.3 - soft * 1.6, 0.0, 1.0);
		float mid = abs(fract(run) - 0.5) * 2.0;
		c *= mix(1.0, (0.74 + 0.46 * hash(vec2(floor(run), paint.z))) * (1.06 - 0.30 * mid * mid) * (1.0 - 0.45 * smoothstep(0.86 - soft * 2.0, 0.96, mid)), fade);
		// 褪了色，长着一片片青苔和黑斑。
		float moss = cloud(place.xz * 0.55 + place.y * 0.7) * 0.6 + cloud(place.xz * 1.9) * 0.4;
		c = mix(c, vec3(dot(c, vec3(0.4, 0.4, 0.2))) * vec3(1.15, 1.0, 0.86), 0.42);
		c = mix(c, vec3(0.085, 0.095, 0.045), 0.75 * smoothstep(0.54, 0.66, moss));
	} else if (kind == 2 || kind == 3) { // 掉漆的地方露出锈，凹处多一些
		float eaten = smoothstep(-0.16, -0.42, value + (COLOR.a - 0.75) * 0.25);
		c = mix(c, rust * (0.8 + 0.5 * paint.z), eaten * 0.85);
	} else if (kind == 11) { // 白桦皮：几道横着的黑疤
		float dash = hash(floor(vec2(UV.y * 5.0 + paint.z * 9.0, UV.x * 3.0)));
		c = mix(c, vec3(0.035, 0.028, 0.030), step(0.86, dash) * smoothstep(0.5, 0.2, abs(fract(UV.y * 5.0 + paint.z * 9.0) - 0.5)));
	}
	if (kind == 13) { // 车漆：石子崩掉的地方露底锈，越往下越多，下半截溅着泥，朝天的面晒褪一点
		vec2 on = vec2(body.z, body.y) + vec2(body.x * 0.7);
		float blot = cloud(on * 3.4) * 0.45 + cloud(on * 11.0 + 9.0) * 0.55;
		float worn = blot + paint.y * 0.16 - 0.10 * smoothstep(0.4, 1.8, body.y) + value * 0.10;
		float chip = smoothstep(0.690, 0.705, worn);
		c = mix(c, c * 1.5 + 0.03, smoothstep(0.665, 0.685, worn) * (1.0 - chip) * 0.6);
		c = mix(c, vec3(0.22, 0.075, 0.03) * (0.6 + 0.8 * cloud(on * 9.0)), chip);
		c *= 1.0 - 0.28 * smoothstep(0.55, 0.85, cloud(vec2(body.z * 5.0 + body.x * 3.0, body.y * 0.6)));
		c = mix(c, dust * 0.42, 0.75 * smoothstep(1.05, 0.35, body.y + (cloud(on * 1.7) - 0.5) * 0.8));
	}
	if (kind == 13 || kind == 14) { // 漆面和镀铬映出一点天和地，不用真的反射
		vec3 toward = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
		vec3 around = toward.y > 0.0 ? mix(vec3(0.80, 0.86, 0.90), vec3(0.24, 0.42, 0.66), smoothstep(0.0, 0.7, toward.y)) : mix(vec3(0.05), dust * 0.55, smoothstep(0.0, 0.8, -toward.y));
		float graze = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
		c = mix(c, around, kind == 14 ? 0.72 : 0.05 + 0.40 * graze);
	}
	// 沙子只积在朝上的面，低洼处多。
	float laid = smoothstep(0.55, 0.90, up) * dust_share * (kind == 6 || kind == 8 || kind == 9 || kind == 4 || kind == 13 || kind == 14 ? 0.0 : 1.0);
	c = mix(c, dust, clamp(laid * (1.0 - value * 1.5), 0.0, 0.8));
	// 棱边磨亮一线，凹处偏暗偏冷。
	c *= 1.0 + paint.y * 0.30;
	c = mix(c * vec3(0.42, 0.42, 0.50), c, smoothstep(0.0, 0.9, COLOR.a));
	c = mix(c, c * 0.55 + sky_tint * 0.20 * max(up, 0.0), wet);
	ALBEDO = c;
	ROUGHNESS = 1.0;
#ifdef COZY
	vec3 spot = (to_room * vec4(place, 1.0)).xyz;
	EMISSION = c * room_light(spot, normalize(mat3(to_room) * (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz)) * mix(0.78, 1.0, smoothstep(0.0, 0.3, spot.y));
#endif
}
