shader_type canvas_item;
// 地图页铺满整屏的底。去过的地方露出画好的地形，边沿弯弯曲曲像海岸；没去过的是深蓝的格线，只看得到马路和山脊。

uniform sampler2D ground : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lines : filter_linear_mipmap, repeat_disable;
// 一格一个像素，去过的是白的。
uniform sampler2D seen : filter_linear, repeat_disable;
// 屏幕左上角在地图的哪里，整屏盖住多大一块，都按整张地图是 1 来算。
uniform vec2 from = vec2(0.0);
uniform vec2 span = vec2(1.0);
uniform vec2 screen = vec2(2340.0, 1080.0);
uniform vec3 deep : source_color = vec3(0.012, 0.022, 0.05);
uniform vec3 glow : source_color = vec3(0.16, 0.42, 0.78);

float hash(vec2 at) {
	at = fract(at * vec2(0.1031, 0.1030));
	at += dot(at, at.yx + 33.33);
	return fract((at.x + at.y) * at.x);
}

float soft(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + 1.0), part.x), part.y);
}

float grid(vec2 at) {
	vec2 rule = (0.5 - abs(fract(at) - 0.5)) / fwidth(at);
	return smoothstep(1.4, 0.4, min(rule.x, rule.y));
}

void fragment() {
	vec2 at = from + UV * span;
	// 先把坐标推歪再查去没去过，格子的直边就看不出来了。
	vec2 bent = at + (vec2(soft(at * 9.0 + 3.0), soft(at * 9.0 + 41.0)) - 0.5) * 0.11 + (vec2(soft(at * 27.0), soft(at * 27.0 + 17.0)) - 0.5) * 0.035;
	float torn = soft(at * 70.0) * 0.6 + soft(at * 170.0) * 0.4 - 0.5;
	float open = texture(seen, bent).r + 0.16 + torn * 0.13;
	// 整张图的四边也一样弯。
	vec2 near = mix(at, bent, 0.45);
	vec2 rim = min(near, 1.0 - near);
	open = min(open, 0.5 + (min(rim.x, rim.y) - 0.036 + torn * 0.012) * 14.0);
	float inside = step(0.0, min(min(at.x, at.y), min(1.0 - at.x, 1.0 - at.y)));

	vec3 blank = deep + glow * (0.05 * grid(at * 80.0) + 0.1 * grid(at * 16.0));
	blank += glow * 0.55 * texture(lines, at).r * inside;
	// 横竖都有一点很淡的亮纹，像一块旧屏幕。
	blank += glow * 0.02 * soft(vec2(at.x * 260.0, 3.0));
	// 靠近去过的地方泛一圈蓝光。
	blank += glow * 0.34 * smoothstep(0.1, 0.5, open);

	vec3 land = texture(ground, at).rgb;
	land *= mix(0.62, 1.0, smoothstep(0.5, 0.66, open));
	float shown = smoothstep(0.49, 0.51, open) * inside;
	vec3 view = mix(blank, land, shown);
	view = mix(view, glow * 1.3, 0.7 * smoothstep(0.03, 0.0, abs(open - 0.5)) * inside);
	// 上下两头压暗，衬着字。
	float tall = UV.y * screen.y;
	float shade = max(smoothstep(230.0, 60.0, tall), smoothstep(screen.y - 190.0, screen.y, tall));
	view = mix(view, deep * 0.8, 0.72 * shade);
	COLOR = vec4(view, 1.0);
}
