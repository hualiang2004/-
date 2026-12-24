shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// 天边的群山和城市剪影。整个模型缩小了摆在镜头四周，画在所有东西后面，见 Backdrop。
// COLOR.a 是 1 的是山，按高低和朝向画森林、岩石、积雪；是 0 的直接用顶点颜色。

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 eye; // 镜头在世界里的真实位置
uniform vec3 haze : source_color = vec3(0.74, 0.82, 0.84);
uniform vec3 light : source_color = vec3(1.0, 0.86, 0.64);
uniform float light_power = 1.75;
uniform vec3 ambient : source_color = vec3(0.76, 0.81, 0.93);
uniform float ambient_power = 0.52;
uniform vec3 sunward = vec3(0.3, 0.7, 0.4);
uniform float snow_line = 285.0;

varying vec3 place;
varying vec3 slope;

void vertex() {
	place = VERTEX;
	slope = NORMAL;
	vec4 at = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// 深度压到最远处，谁都挡得住它，自己前后的次序不变。
	at.z *= 0.02;
	// 城市剪影离得太近时收起来，那里有真的楼。
	if (COLOR.a < 0.5 && distance(eye.xz, UV) < 122.0) {
		at = vec4(0.0, 0.0, -1.0, 1.0);
	}
	POSITION = at;
}

void fragment() {
	vec3 n = normalize(slope);
	float away = distance(place, eye);
	vec3 c;
	if (COLOR.a > 0.5) {
		vec3 broad = texture(noise, place.xz * 0.0021).rgb;
		vec3 fine = texture(noise, vec2(place.x + place.z, place.y * 1.6) * 0.0075).rgb;
		n = normalize(n + vec3(fine.r - 0.5, 0.0, fine.g - 0.5) * 0.9);
		vec3 forest = mix(vec3(0.030, 0.075, 0.045), vec3(0.095, 0.145, 0.050), broad.g + (fine.b - 0.5) * 0.6);
		vec3 rock = mix(vec3(0.115, 0.105, 0.115), vec3(0.27, 0.235, 0.20), fine.r) * (0.7 + broad.r * 0.6);
		vec3 snow = vec3(0.80, 0.85, 0.92);
		float high = place.y + (fine.g - 0.5) * 70.0 + (broad.b - 0.5) * 60.0;
		c = mix(forest, rock, smoothstep(170.0, 215.0, high + (1.0 - n.y) * 60.0));
		c = mix(c, snow, smoothstep(snow_line, snow_line + 16.0, high + (n.y - 0.6) * 130.0) * COLOR.r);
	} else {
		c = pow(COLOR.rgb, vec3(2.2)) * (0.8 + 0.4 * texture(noise, place.xy * 0.03 + place.z * 0.02).r);
	}
	float lit = smoothstep(-0.15, 0.85, dot(n, normalize(sunward)));
	c *= ambient * ambient_power + light * light_power * lit * 0.85;
	// 越远越蓝越淡；贴近地平线的山脚化在雾里。
	float air = COLOR.a > 0.5 ? 1.0 - exp(-away / 2900.0) : 0.66 + 0.22 * smoothstep(120.0, 460.0, away);
	float rise = (place.y - eye.y) / away;
	float foot = smoothstep(0.006, 0.055, rise);
	vec3 far = haze * mix(vec3(0.62, 0.74, 0.92), vec3(1.0), 0.35);
	c = mix(c, far, clamp(air, 0.0, 1.0) * (COLOR.a > 0.5 ? 0.88 : 1.0));
	ALBEDO = mix(haze, c, foot);
}
