shader_type spatial;
render_mode cull_back;
// 一团尘土：受光软，边上先散，散的时候一格一格变稀，不用半透明。
uniform vec3 tint : source_color = vec3(0.66, 0.55, 0.40);
instance uniform float gone = 0.0;

float grid(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float solid = smoothstep(0.05, 0.55, facing) * (1.0 - gone) * 0.92;
	if (grid(FRAGCOORD.xy) >= solid) {
		discard;
	}
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = smoothstep(-0.9, 0.9, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += mix(0.45, 1.0, lit) * ATTENUATION * LIGHT_COLOR / PI;
}
