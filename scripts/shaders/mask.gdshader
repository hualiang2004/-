shader_type canvas_item;
// 面罩边缘起的雾：从四周往中间爬，strain 越大爬得越深，呼一口气就浓一下。

uniform float strain : hint_range(0.0, 1.0) = 0.0;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tone : source_color = vec4(0.80, 0.86, 0.78, 1.0);
uniform sampler2D grain : repeat_enable, filter_linear;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float edge = length(at * vec2(0.86, 0.94));
	float cloud = texture(grain, UV * vec2(2.2, 1.2)).r - 0.5;
	float fine = texture(grain, UV * vec2(9.0, 5.0)).r - 0.5;
	float from = mix(1.20, 0.50, strain) - breath * 0.12 * strain;
	float frost = smoothstep(from, from + 0.55, edge + cloud * 0.45 + fine * 0.12) * mix(0.6, 0.95, strain);
	COLOR = vec4(tone.rgb * (0.94 + fine * 0.2), frost * tone.a);
}
