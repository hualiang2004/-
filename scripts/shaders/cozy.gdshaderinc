// 车厢里的光：几盏灯、窗户透进来的天光、墙角的暗，都按位置直接算，不用真的灯和阴影，手机上便宜。
// 坐标是车厢坐标（见 Placement）：x 离中线，y 离地，z 往车尾。数值由 scripts/art/cabin.gd 填。

const int LAMPS = 8;
uniform vec3 room_size = vec3(1.0, 2.0, 4.0); // 半宽、高、长
uniform float room_nose = -1.55; // 前墙在哪
uniform vec4 lamps[LAMPS]; // 位置，w 是照多远
uniform vec3 lamp_colors[LAMPS]; // 颜色乘亮度，线性
uniform int lamp_count = 0;
uniform vec3 daylight = vec3(0.3); // 窗外的天光，线性

vec3 room_light(vec3 p, vec3 n) {
	// 离哪面墙近就暗一点，墙自己不算自己。
	vec3 open = vec3(1.0) - abs(n);
	float corner = 1.0 - 0.42 * open.x * exp(-max(room_size.x - abs(p.x), 0.0) * 7.0);
	corner *= 1.0 - 0.40 * open.y * exp(-max(p.y, 0.0) * 7.5);
	corner *= 1.0 - 0.46 * open.y * exp(-max(room_size.y - p.y, 0.0) * 6.0);
	corner *= 1.0 - 0.42 * open.z * exp(-max(room_size.z - p.z, 0.0) * 6.0);
	// 天光从前面的大窗和两边的窗进来，越往里越弱，朝着窗的面亮。
	float ahead = 1.0 / (1.0 + 0.45 * max(p.z - room_nose, 0.0));
	float band = 0.55 + 0.45 * exp(-pow((p.y - 1.05) * 1.5, 2.0));
	vec3 sum = daylight * band * (0.16 + ahead * (0.10 + 0.55 * max(-n.z, 0.0) + 0.30 * max(n.y, 0.0)) + 0.24 * max(n.y, 0.0) + 0.16 * abs(n.x));
	for (int i = 0; i < lamp_count; i++) {
		vec3 way = lamps[i].xyz - p;
		float far = length(way);
		float face = dot(n, way / max(far, 0.001)) * 0.5 + 0.5;
		float reach = clamp(1.0 - far / lamps[i].w, 0.0, 1.0);
		sum += lamp_colors[i] * (0.12 + 0.88 * face * face) * reach * reach / (0.35 + far * far * 0.9);
	}
	return sum * corner;
}
