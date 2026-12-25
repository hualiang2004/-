shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// 远山剪影：越远越淡的颜色，一道山脊一个层次，山脚化进雾里，和地平线同色。
// 网格和缩放的办法不变，见 Backdrop。

uniform vec3 eye;
uniform vec3 haze : source_color = vec3(0.95, 0.65, 0.42);
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 near_tone : source_color = vec3(0.45, 0.20, 0.24); // 最近一层山的颜色
uniform vec3 far_tone : source_color = vec3(0.85, 0.48, 0.42); // 最远一层
uniform vec3 sunward = vec3(0.3, 0.7, 0.4);
uniform float flatten = 0.62; // 压低山头，给天空让地方

varying vec3 place;

void vertex() {
	VERTEX.y *= COLOR.a > 0.5 ? flatten : 1.0;
	place = VERTEX;
	vec4 at = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	at.z *= 0.02;
	if (COLOR.a < 0.5 && distance(eye.xz, UV) < 122.0) {
		at = vec4(0.0, 0.0, -1.0, 1.0);
	}
	POSITION = at;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(place), dFdy(place)));
	n = n.y < 0.0 ? -n : n;
	float away = distance(place, eye);
	float layer = COLOR.a > 0.5 ? clamp((away - 1000.0) / 1300.0, 0.0, 1.0) : 0.15;
	vec3 c = mix(near_tone, far_tone, layer);
	// 朝太阳的坡慢慢亮起来，背光的坡沉一点。
	c *= mix(vec3(0.90, 0.92, 0.96), 1.04 + light * 0.20, smoothstep(0.05, 0.75, dot(n, normalize(sunward))));
	// 山脊上的松树比山深一档。
	c *= mix(1.0, 0.74, step(0.5, COLOR.a) * COLOR.g);
	float rise = (place.y - eye.y) / away;
	ALBEDO = mix(haze, c, smoothstep(0.0, 0.075, rise));
}
