shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
// 车厢的墙、地板和车顶。花纹在这里直接画，按车厢坐标铺，开了窗也不会断；木纹和金属的细节来自共用的贴图数组。
// kind：0 木板  1 条纹  2 镶板  3 圆点  4 砖  5 格子  6 素面  7 铆钉铁皮  8 绗缝软包

#include "res://scripts/shaders/cozy.gdshaderinc"

uniform sampler2DArray surfaces : repeat_enable, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.8, 0.7, 0.5);
uniform vec3 second : source_color = vec3(0.4, 0.3, 0.2);
uniform int kind = 0;
uniform vec3 dado : source_color = vec3(0.35, 0.5, 0.46); // 墙裙的颜色
uniform float dado_top = 0.0; // 墙裙多高，0 是没有
uniform float board = 0.13; // 一块板多宽
uniform float mat_end = -100.0; // 地板从车头到这里铺黑胶垫
uniform sampler2D contact : filter_linear, repeat_disable; // 家具压在地上的影子，只有地板用
uniform vec4 contact_area = vec4(0.0); // 影子图盖住的范围：x、z 起点和大小，大小是 0 就不用

varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = VERTEX;
	out_way = NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 离缝多近：缝里是 1，两边很快到 0；太远看不清时淡掉，不闪。
float seam(float x, float wide) {
	float d = 0.5 - abs(fract(x) - 0.5);
	float soft = fwidth(x);
	return smoothstep(wide + soft, wide * 0.4, d) * clamp(1.6 - soft * 3.0, 0.0, 1.0);
}

vec3 boards(vec2 p, float wide, vec3 c, vec3 gap, float vary, float strength) {
	float row = floor(p.y / wide);
	float shift = hash(vec2(row, 3.0));
	vec3 skin = texture(surfaces, vec3((p + vec2(shift * 7.0, row * 0.37)) / vec2(2.2, 2.2), 5.0)).rgb;
	float piece = floor(p.x / 2.1 + shift);
	c *= 1.0 + vary * (hash(vec2(row, piece)) - 0.5) + (skin.b * 2.0 - 1.0) * strength;
	float line = max(seam(p.y / wide, 0.035), seam(p.x / 2.1 + shift, 0.0025));
	// 板子上沿亮一线，看着是有厚度的。
	float lip = smoothstep(0.10, 0.03, abs(fract(p.y / wide) - 0.09));
	return mix(c * (1.0 + 0.16 * lip), gap * 0.55, line);
}

void fragment() {
	vec3 n = normalize(out_way);
	vec3 a = abs(n);
	vec2 p = a.x > 0.6 ? at.zy : (a.z > 0.6 ? at.xy : vec2(at.z, at.x));
	if (a.x <= 0.6 && a.y <= 0.9 && a.z < 0.3) { // 车顶和墙之间的圆角，顺着弧长铺
		p = vec2(at.z, at.y - at.x * sign(at.x));
	}
	vec3 c = tone;
	if (kind == 0) {
		c = boards(p, board, tone, second, 0.26, 0.55);
	} else if (kind == 1) {
		c = mix(tone, second, smoothstep(0.30, 0.32, abs(fract(p.x / 0.16) - 0.5) + 0.0));
	} else if (kind == 2) {
		c = mix(tone, second, 0.75 * max(seam(p.x / 0.5, 0.012), seam(p.y / 0.5, 0.012)));
	} else if (kind == 3) {
		vec2 cell = p / 0.15;
		cell.x += mod(floor(cell.y), 2.0) * 0.5;
		c = mix(second, tone, smoothstep(0.15, 0.19, length(fract(cell) - 0.5)));
	} else if (kind == 4) {
		vec2 cell = vec2(p.x / 0.24, p.y / 0.085);
		cell.x += mod(floor(cell.y), 2.0) * 0.5;
		c = tone * (0.80 + 0.36 * hash(floor(cell)));
		c = mix(c, second * 0.8, max(seam(cell.x, 0.03), seam(cell.y, 0.07)));
	} else if (kind == 5) {
		vec2 cell = floor(p / 0.25);
		c = mix(tone, second, mod(cell.x + cell.y, 2.0));
		c = mix(c, c * 0.6, max(seam(p.x / 0.25, 0.012), seam(p.y / 0.25, 0.012)));
	} else if (kind == 7) {
		vec3 skin = texture(surfaces, vec3(p / 1.4, 7.0)).rgb;
		c = tone * (1.0 + (skin.b * 2.0 - 1.0) * 0.45);
		float line = max(seam(p.x / 0.62, 0.008), seam(p.y / 0.62, 0.008));
		vec2 stud = vec2(fract(p.x / 0.62), fract(p.y / 0.0775));
		float near = min(stud.x, 1.0 - stud.x) * 0.62;
		float bolt = smoothstep(0.012, 0.008, length(vec2(near - 0.03, (stud.y - 0.5) * 0.0775)));
		c = mix(c, second * 0.6, line);
		c = mix(c, tone * 1.5, bolt);
	} else if (kind == 8) { // 菱形绗缝，中间鼓、线脚暗，交点一颗扣子
		vec2 q = vec2(p.x + p.y, p.x - p.y) / 0.26;
		vec2 f = abs(fract(q) - 0.5) * 2.0;
		float puff = (1.0 - f.x * f.x) * (1.0 - f.y * f.y);
		c = tone * mix(0.66, 1.06, pow(puff, 0.38));
		c = mix(c, second, smoothstep(0.86, 0.94, f.x * f.y));
	}
	if (dado_top > 0.0 && at.y < dado_top) { // 刷漆的竖条墙裙
		c = boards(p.yx, 0.085, dado, dado * 0.5, 0.10, 0.20);
		float worn = hash(floor(p * 40.0)) * 0.10 + texture(surfaces, vec3(p / 1.7, 6.0)).b;
		c = mix(c, dado * 1.7 + 0.04, smoothstep(0.80, 0.90, worn) * 0.35);
		c *= mix(0.72, 1.0, smoothstep(0.0, 0.35, at.y));
	}
	if (at.z < mat_end) {
		c = vec3(0.045, 0.042, 0.045) * (1.0 + 0.7 * seam(at.x / 0.05, 0.16));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	vec3 light = room_light(at, n);
	float shade = 1.0;
	if (contact_area.z > 0.0) {
		shade = texture(contact, (at.xz - contact_area.xy) / contact_area.zw).r;
	}
	EMISSION = c * light * shade;
	AO = shade;
	AO_LIGHT_AFFECT = 1.0;
}
