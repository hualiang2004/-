shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, depth_draw_never;
// 湖和江：由浅到深几圈平涂的颜色，水面切成慢慢起伏的三角形。UV.x 是离岸多少米：水里是正的，岸上几米画成湿泥。
// sky 由 SkyLight 跟着天色改，水面才映得出黄昏。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.42, 0.66, 0.60);
uniform vec3 deep : source_color = vec3(0.12, 0.36, 0.45);
uniform vec3 sky : source_color = vec3(0.66, 0.82, 0.90);
// 沼泽里的水：拍岸的白沫几成，浮萍盖住多少。
uniform float froth = 0.8;
uniform float weed = 0.0;
uniform vec3 weed_tone : source_color = vec3(0.44, 0.52, 0.22);
uniform vec3 mud : source_color = vec3(0.42, 0.31, 0.20);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 at = place.xz;
	float out_far = UV.x;
	// 一个三角面一个朝向，慢慢晃。
	vec2 p = at / 2.4 + 0.3 * vec2(sin(at.y * 0.7), sin(at.x * 0.8));
	p.x += p.y * 0.5;
	float lot = hash(floor(p) + step(1.0, fract(p.x) + fract(p.y)) * 0.41);
	float tilt = 0.5 + 0.5 * sin(TIME * 0.9 + lot * 6.283);
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float wave = texture(noise, at * 0.05 + TIME * vec2(0.006, 0.004)).r - 0.5;

	float depth = floor(clamp(out_far + wave * 3.0, 0.0, 12.0) / 3.0) / 4.0;
	vec3 c = mix(shallow, deep, depth);
	float flat_view = pow(1.0 - clamp(look.y, 0.0, 1.0), 3.0);
	c = mix(c, sky, flat_view * (0.40 + tilt * 0.45));
	c *= 0.94 + 0.12 * tilt;
	// 朝着光的那几面闪一下。
	c = mix(c, sky * 1.1, step(0.965, tilt * (0.6 + 0.4 * lot)) * 0.7);
	// 拍岸的白沫一进一出，两道硬边。
	float lap = 0.55 + 0.35 * sin(TIME * 0.9 + wave * 8.0);
	float foam = step(abs(out_far + wave - lap), 0.16) + step(abs(out_far + wave - lap - 1.1), 0.07);
	c = mix(c, vec3(0.92, 0.95, 0.92), clamp(foam, 0.0, 1.0) * froth);
	if (weed > 0.0) {
		float raft = texture(noise, at * 0.021 + vec2(TIME * 0.0004, 0.3)).g * 0.6 + texture(noise, at * 0.13).b * 0.4;
		c = mix(c, weed_tone * (0.86 + 0.28 * lot), step(1.0 - weed, raft) * step(0.4, out_far));
	}

	float wet = step(0.0, out_far + wave);
	float damp = step(-1.6 + wave * 2.0, out_far) * 0.62;
	ALBEDO = mix(mud, c, wet);
	ALPHA = mix(damp, mix(0.80, 0.97, depth), wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
