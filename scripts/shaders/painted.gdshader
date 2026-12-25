shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 低多边形的通用材质，车、房子、树、石头、杂物共用。不读贴图，一个面一个颜色。
// 顶点数据见 mesh_buffer.gd：CUSTOM0 = [环境遮蔽, 棱边, 随机数, 材质种类]，种类和 Shapes.Kind 的顺序一致。
// dust、wet、sky_tint 由 SkyLight 跟着天色和地貌改。

uniform vec3 dust : source_color = vec3(0.79, 0.51, 0.32); // 落在朝上那些面的沙尘
uniform float dust_share = 0.35;
uniform vec3 rust : source_color = vec3(0.56, 0.24, 0.12);
uniform float wet = 0.0; // 下酸雨时东西变深，朝上的面映出一点天色
uniform vec3 sky_tint : source_color = vec3(0.6);

varying flat vec4 paint;
varying vec3 place;

void vertex() {
	paint = CUSTOM0;
	COLOR.a = CUSTOM0.x;
	UV2 = min(UV2, vec2(50.0));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// 树冠跟着风轻轻晃，越高晃得越多。
	if (int(paint.w * 255.0) / 16 == 9) {
		VERTEX.xz += vec2(0.012, 0.007) * min(place.y, 8.0) * sin(TIME * 1.2 + place.x * 0.35 + place.z * 0.3);
	}
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 切成一块块三角形的随机数，锈斑和掉漆的边因此是硬的。
float shard(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	return hash(cell + step(1.0, f.x + f.y) * 0.37);
}

void fragment() {
	int kind = int(paint.w * 255.0) / 16;
	// 法线直接从屏幕上相邻像素的位置算，每个三角面就是平的，网格不用拆顶点。
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n, VIEW) < 0.0 ? -n : n;
	NORMAL = kind == 8 ? NORMAL : n;
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (0.90 + 0.20 * paint.z);

	if (kind == 1 && UV2.y > 0.30) { // 大块的木头分成木板
		float row = UV.y / 0.24 + 0.5;
		float thin = fwidth(row);
		float seam = smoothstep(0.07 + thin, 0.03, 0.5 - abs(fract(row) - 0.5));
		c *= (0.84 + 0.32 * hash(vec2(floor(row), paint.z * 9.0))) * (1.0 - seam * 0.55 * clamp(1.4 - thin * 2.0, 0.0, 1.0));
	} else if (kind == 10) { // 砖墙只画几块露出来的砖
		vec2 cell = vec2(UV.x / 0.6, UV.y / 0.24);
		cell.x += mod(floor(cell.y), 2.0) * 0.5;
		c *= 0.86 + 0.26 * step(0.72, hash(floor(cell) + paint.z));
	} else if (kind == 2 || kind == 3) { // 车漆和金属从下往上生锈
		float eaten = step(0.94, shard(UV * 1.6 + paint.z * 7.0) + (0.5 - COLOR.a) * 0.2);
		c = mix(c, rust * (0.8 + 0.4 * paint.z), eaten * 0.75);
	} else if (kind == 11) { // 白桦皮：几道横着的黑疤
		float dash = shard(vec2(UV.y * 1.6 + 3.0, UV.x * 5.0));
		c = mix(c, vec3(0.035, 0.028, 0.030), step(0.80, dash));
	} else if (kind == 7) {
		c *= 0.90 + 0.18 * shard(UV * 0.55 + paint.z * 5.0);
	}
	// 沙子只积在朝上的面。
	float laid = smoothstep(0.55, 0.85, up) * dust_share * (kind == 6 || kind == 8 || kind == 9 || kind == 4 ? 0.0 : 1.0);
	c = mix(c, dust, laid * (0.65 + 0.35 * shard(place.xz * 0.9)));
	// 棱边亮一线，凹处偏蓝紫。
	c *= 1.0 + paint.y * 0.45;
	c = mix(c * vec3(0.46, 0.44, 0.66), c, smoothstep(0.0, 0.9, COLOR.a));
	c = mix(c, c * 0.55 + sky_tint * 0.20 * max(up, 0.0), wet);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	RIM = 0.0;
}
