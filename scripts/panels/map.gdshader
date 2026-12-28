shader_type canvas_item;
// 地图页的底图：去过的格子露出画好的地形，边上毛毛的；没去过的是一张蓝图，只看得到马路和山脊。

uniform sampler2D lines : filter_linear_mipmap;
// 一格一个像素，去过的是白的。
uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec2 cells = vec2(10.0, 8.0);
uniform vec3 paper : source_color = vec3(0.071, 0.2, 0.286);
uniform vec3 chalk : source_color = vec3(0.176, 0.337, 0.439);
uniform vec3 ink : source_color = vec3(0.027, 0.082, 0.137);

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float soft(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + 1.0), part.x), part.y);
}

void fragment() {
	float torn = soft(UV * 34.0) * 0.6 + soft(UV * 90.0) * 0.4 - 0.5;
	// 多露出一点，不然只去过一格时缩成一小团。
	float open = texture(seen, UV).r + 0.13 + torn * 0.34;
	float shown = smoothstep(0.47, 0.53, open);
	vec3 ground = texture(TEXTURE, UV).rgb;
	// 靠近没去过的地方颜色淡下去，像还没画完。
	ground = mix(mix(paper, ground, 0.55), ground, smoothstep(0.5, 0.78, open));
	vec2 at = UV * cells * 2.0;
	vec2 rule = (0.5 - abs(fract(at) - 0.5)) / fwidth(at);
	vec3 blank = mix(paper, chalk, max(texture(lines, UV).r, 0.3 * smoothstep(1.5, 0.5, min(rule.x, rule.y))));
	COLOR = vec4(mix(blank, ground, shown), 1.0);
	COLOR.rgb = mix(COLOR.rgb, ink, 0.75 * smoothstep(0.045, 0.0, abs(open - 0.5)));
}
