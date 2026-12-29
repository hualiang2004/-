shader_type canvas_item;
// 整屏页的底：哑光的深色，中间略亮、四角暗下去，上面一层很淡的等高线和纸面颗粒。没有反光，颜色由 UiTheme 给。

uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform vec3 line : source_color;
// 屏幕有多大，按 1080 高的设计尺寸。
uniform vec2 area = vec2(2340.0, 1080.0);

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

void fragment() {
	vec2 at = UV * area;
	float away = length((UV - vec2(0.36, 0.4)) * vec2(1.15, 0.95));
	vec3 ink = mix(high, low, smoothstep(0.0, 0.85, away));
	float land = soft(at / 520.0) + soft(at / 210.0 + 7.0) * 0.28;
	float step_at = land * 15.0;
	float near = abs(fract(step_at - 0.5) - 0.5) / max(fwidth(step_at), 0.0001);
	ink = mix(ink, line, 0.055 * smoothstep(1.4, 0.4, near) * smoothstep(0.95, 0.3, away));
	// 颗粒顺便盖住深色渐变的条纹。
	ink += (hash(floor(at * 0.75)) - 0.5) * 0.013;
	COLOR = vec4(ink, 1.0);
}
