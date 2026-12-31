shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 沼泽里的毒雾：一团团立着的雾片，总是正对镜头。离镜头近了就化掉，走进去以后靠 SkyLight 把雾收紧。
// tone 由 SkyLight 跟着天色改。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.68, 0.74, 0.42);
// 净化塔清掉的一圈，见 Mire.cleared。
uniform vec3 cleared = vec3(0.0);
uniform vec3 haze : source_color = vec3(0.66, 0.70, 0.52);

varying float lot;
varying float share;
varying float far_away;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	lot = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	at.xz += vec2(sin(TIME * 0.07 + lot * 40.0), cos(TIME * 0.05 + lot * 70.0)) * 3.0;
	vec3 out_way = at - CAMERA_POSITION_WORLD;
	float off = length(out_way.xz);
	vec2 way = out_way.xz / max(off, 0.01);
	share = smoothstep(9.0, 26.0, off) * (1.0 - smoothstep(210.0, 270.0, off));
	share *= mix(1.0, smoothstep(cleared.z, cleared.z + 14.0, distance(at.xz, cleared.xy)), step(0.1, cleared.z));
	far_away = clamp(off / 260.0, 0.0, 1.0);
	// 看不见的收成一个点，不用一层层画。
	vec3 side = vec3(-way.y, 0.0, way.x) * size.x * step(0.01, share);
	vec3 world = at + side * VERTEX.x + vec3(0.0, size.y * VERTEX.y, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float puff = texture(noise, UV * vec2(0.42, 0.20) + vec2(TIME * 0.006 + lot * 7.0, lot * 3.0)).r;
	float body = 1.0 - length(p * vec2(1.0, 0.94)) + (puff - 0.5) * 0.85;
	// 两层平涂的雾，边是软的。
	float thick = smoothstep(0.05, 0.34, body) * 0.55 + smoothstep(0.34, 0.60, body) * 0.45;
	float low = smoothstep(1.0, 0.72, UV.y);
	ALBEDO = mix(mix(tone * 0.86, tone * 1.08, smoothstep(0.9, 0.2, UV.y)), haze, far_away * 0.5);
	ALPHA = thick * low * share * 0.62;
}
