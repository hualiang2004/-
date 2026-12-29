shader_type canvas_item;
// 标题画面的底：左边沙黄、右边暮色的褐，上面淡淡一层等高线；主角身后斜着刷几笔亮的。

uniform vec3 sand : source_color = vec3(0.72, 0.58, 0.35);
uniform vec3 dusk : source_color = vec3(0.17, 0.125, 0.125);

float hash(vec2 at) {
	at = fract(at * vec2(0.1031, 0.1030));
	at += dot(at, at.yx + 33.33);
	return fract((at.x + at.y) * at.x);
}

float soft(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = fract(at);
	part = part * part * part * (part * (part * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + 1.0), part.x), part.y);
}

// 一笔：middle 是中心，half 是半长和半宽，两头和边上都是刷毛的毛边。
float brush(vec2 at, vec2 middle, vec2 half_size, float seed) {
	vec2 way = normalize(vec2(0.80, -0.60));
	vec2 local = vec2(dot(at - middle, way), dot(at - middle, vec2(-way.y, way.x)));
	float hair = soft(vec2(local.y * 95.0 + seed, local.x * 1.6 + seed)) * 0.65 + soft(vec2(local.y * 260.0, local.x * 3.0 + seed)) * 0.35;
	float ends = half_size.x * (0.72 + 0.42 * hair) - abs(local.x);
	float sides = half_size.y * (0.86 + 0.2 * soft(vec2(local.x * 7.0, seed))) - abs(local.y);
	return smoothstep(0.0, 0.012, ends) * smoothstep(0.0, 0.01, sides) * smoothstep(0.12, 0.3, hair + 0.4 * smoothstep(0.0, 0.2, ends));
}

void fragment() {
	vec2 at = vec2(UV.x * 2340.0 / 1080.0, UV.y);
	vec3 view = mix(sand, dusk, smoothstep(0.18, 0.86, UV.x + (UV.y - 0.5) * 0.08));
	view *= 1.0 - 0.22 * smoothstep(0.35, 1.0, UV.y) - 0.1 * smoothstep(0.3, 0.0, UV.y);
	float high = soft(at * 2.6 + 4.0) + soft(at * 5.6) * 0.42 + soft(at * 13.0) * 0.1;
	float step_at = high * 15.0;
	float line = smoothstep(1.6, 0.5, (0.5 - abs(fract(step_at) - 0.5)) / fwidth(step_at));
	view = mix(view, view * 1.32 + 0.012, line * 0.5);
	float paint = max(max(brush(at, vec2(0.44, 0.40), vec2(0.52, 0.15), 3.0), brush(at, vec2(0.60, 0.68), vec2(0.72, 0.17), 19.0)), brush(at, vec2(0.98, 0.42), vec2(0.40, 0.055), 47.0));
	view = mix(view, vec3(1.0, 0.965, 0.86), paint * 0.94);
	view += (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.012;
	COLOR = vec4(view, 1.0);
}
