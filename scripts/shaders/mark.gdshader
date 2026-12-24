shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, depth_draw_never;
// 地上和石头上的印子：爪印、焦斑、拖痕、酸水。半透明，盖不住底下的地面，边上毛毛糙糙的。
// UV 是离印子中心多少米（横、竖），UV2 是印子的半宽和半长。顶点颜色是印子的颜色，透明度是最浓的地方有多浓。
// 粗糙度写 0 的缘故见 ground.gdshader。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = place.xz + place.y * vec2(0.7, 0.4);
	float small = min(UV2.x, UV2.y);
	vec3 rough = texture(noise, at * 0.22).rgb;
	vec3 fine = texture(noise, at * 0.9).rgb;
	// 圆角长条的边，里面是负的。
	vec2 q = abs(UV) - UV2 + small;
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - small;
	float reach = min(small, 0.7);
	edge += ((fine.r - 0.5) * 1.3 + (rough.g - 0.5) * 1.5 * smoothstep(0.2, 0.7, small)) * reach + reach * mix(0.05, 0.25, smoothstep(0.2, 0.7, small));
	float body = 1.0 - smoothstep(-reach * 0.42, reach * 0.16, edge);
	// 长条是拖出来的，顺着方向一丝一丝的；圆的是一块一块的深浅。
	float streak = texture(noise, vec2(UV.x * 0.55 + 0.3, UV.y * 0.035)).b;
	float drawn = smoothstep(3.0, 6.0, UV2.y / max(UV2.x, 0.001)) * smoothstep(0.12, 0.3, small);
	float dry = mix(mix(1.0, 0.92 + (rough.b - 0.5) * 0.8 + (fine.g - 0.5) * 0.4, smoothstep(0.1, 0.4, small)), 0.25 + 0.75 * smoothstep(0.32, 0.56, streak * 0.75 + fine.b * 0.25), drawn);
	vec3 tone = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	ALBEDO = tone * (0.75 + rough.r * 0.5);
	ALPHA = clamp(body * dry, 0.0, 1.0) * COLOR.a;
	ROUGHNESS = 0.0;
}
