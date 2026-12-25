shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// 雨和风沙：一个网格、一次绘制，位置全在顶点着色器里算，处理器不用管。
// 每一粒存一个 0 到 1 的随机位置（放在 CUSTOM0），乘上盒子大小再按风速移动，然后对镜头取余：
// 盒子跟着镜头走，雨滴却钉在世界里，开车时会从身边掠过，不会黏在屏幕上。

uniform vec3 box = vec3(26.0, 13.0, 26.0); // 盒子多大，米
uniform vec3 wind = vec3(1.5, -15.0, 0.5); // 每秒移动多少米
uniform vec2 grain = vec2(0.012, 0.55); // 一粒的半宽和长度，米
uniform vec4 tint : source_color = vec4(0.80, 0.88, 0.55, 0.38);
uniform float share = 1.0; // 只显示几成，雨势大小
uniform mat4 shelter = mat4(0.0); // 世界坐标换到车厢或屋子的盒子里，正负一以内不下

varying float show;

void vertex() {
	vec3 lot = CUSTOM0.xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 at = lot * box + wind * TIME * (0.85 + 0.30 * CUSTOM0.w);
	at = eye + mod(at - eye, box) - box * 0.5;
	// 顺着风拉长，侧面始终朝着镜头。
	vec3 way = normalize(wind);
	vec3 side = normalize(cross(way, at - eye));
	at += way * grain.y * VERTEX.y * (0.6 + 0.8 * CUSTOM0.w) + side * grain.x * VERTEX.x;
	float far = distance(at, eye);
	// 贴着镜头的和盒子边上的淡掉，看不出盒子。
	show = smoothstep(0.8, 2.5, far) * (1.0 - smoothstep(box.x * 0.36, box.x * 0.5, far)) * step(CUSTOM0.w, share);
	vec3 inside = abs((shelter * vec4(at, 1.0)).xyz);
	show *= step(1.0, max(inside.x, max(inside.y, inside.z)));
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0));
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * show;
}
