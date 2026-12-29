shader_type canvas_item;
// 整屏页的底：后面正在跑的游戏画面，虚化、褪一点色、压暗，上面的字和格子才看得清。

uniform sampler2D scene : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 ink : source_color;
// 糊得多厉害，是取第几层缩小图。
uniform float blur = 3.6;
// 最亮的地方还剩多亮。
uniform float bright = 0.44;

float hash(vec2 at) {
	at = fract(at * vec2(0.1031, 0.1030));
	at += dot(at, at.yx + 33.33);
	return fract((at.x + at.y) * at.x);
}

void fragment() {
	// 缩小图放大了有方块，周围多取几点抹匀。
	vec2 reach = SCREEN_PIXEL_SIZE * exp2(blur) * 0.9;
	vec3 view = textureLod(scene, SCREEN_UV, blur).rgb * 0.2;
	for (int i = 0; i < 8; i++) {
		float turn = float(i) * 0.7853982;
		view += textureLod(scene, SCREEN_UV + vec2(cos(turn), sin(turn)) * reach * (i % 2 == 0 ? 1.0 : 1.6), blur).rgb * 0.1;
	}
	view = mix(vec3(dot(view, vec3(0.299, 0.587, 0.114))), view, 0.72);
	// 亮处压得多、暗处压得少：大白天和半夜字都看得清。
	view = (1.0 - exp(-view * 1.7)) * bright;
	view = mix(view, ink, 0.55 * smoothstep(0.55, 1.0, UV.y));
	// 一点颗粒盖住渐变的条纹。
	view += (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.012;
	COLOR = vec4(max(view, ink), 1.0);
}
