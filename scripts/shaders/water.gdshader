shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, depth_draw_never;
// 湖和江。UV.x 是离岸多少米：水里是正的，越远越深；岸上几米画成湿泥。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.42, 0.60, 0.50);
uniform vec3 deep : source_color = vec3(0.13, 0.33, 0.42);
uniform vec3 sky : source_color = vec3(0.66, 0.82, 0.90);
uniform vec3 mud : source_color = vec3(0.30, 0.24, 0.16);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = place.xz;
	float out_far = UV.x;
	vec3 slow = texture(noise, at * vec2(0.020, 0.034) + TIME * vec2(0.006, 0.004)).rgb;
	vec3 quick = texture(noise, at * vec2(0.085, 0.15) + slow.rg * 0.12 - TIME * vec2(0.010, 0.017)).rgb;
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float edge = out_far + (quick.r - 0.5) * 1.0;

	vec3 c = mix(shallow, deep, smoothstep(0.0, 13.0, out_far + (slow.r - 0.5) * 7.0));
	// 远看映着天，近看见底。
	float flat_view = pow(1.0 - clamp(look.y, 0.0, 1.0), 3.0);
	c = mix(c, sky, flat_view * (0.35 + slow.g * 0.55));
	// 一笔一笔的波纹，远了就淡掉。
	float near = clamp(1.0 - fwidth(at.y) * 1.1, 0.0, 1.0);
	float crest = smoothstep(0.55, 0.60, quick.g * 0.7 + slow.b * 0.3) * smoothstep(0.68, 0.61, quick.g * 0.7 + slow.b * 0.3);
	c = mix(c, sky * 1.05, crest * 0.55 * near);
	c *= 1.0 - smoothstep(0.52, 0.66, slow.b) * 0.18;
	// 拍岸的白沫一进一出。
	float lap = 0.55 + 0.35 * sin(TIME * 0.9 + slow.r * 14.0);
	float foam = smoothstep(lap + 0.32, lap, abs(edge - 0.35)) * smoothstep(0.42, 0.56, quick.b + 0.06);
	c = mix(c, vec3(0.90, 0.94, 0.92), foam * 0.75);

	float wet = smoothstep(-0.15, 0.35, edge);
	float damp = smoothstep(-3.6, -0.4, out_far + (slow.g - 0.5) * 3.0) * 0.62;
	ALBEDO = mix(mud * (0.7 + quick.g * 0.6), c, wet);
	ALPHA = mix(damp, mix(0.74, 0.97, smoothstep(0.0, 5.0, out_far)), wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(vec3((quick.r - 0.5) * 0.30, 1.0, (quick.b - 0.5) * 0.30) , 0.0)).xyz);
	ROUGHNESS = mix(0.55, 0.16, wet);
	SPECULAR = mix(0.2, 0.55, wet);
}
