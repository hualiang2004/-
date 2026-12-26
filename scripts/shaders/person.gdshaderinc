// 人物材质的正文，person 和 boss 两个着色器共用。
// 颜色贴图的透明度存粗糙度，画成 0 的地方自己发光。

uniform sampler2D look : source_color, filter_linear_mipmap;
// 首领才改这两个：发光的地方有多亮；身上破了多少，0 是完好，1 是到处是伤。
uniform float glow = 1.0;
uniform float hurt = 0.0;

// 天光勾出来的轮廓，SkyLight 跟着天色改。越暗的时候越亮，黄昏背着光也认得出人。
uniform vec3 edge = vec3(0.0);
// 夜里丧尸身上多出来的一层冷光，活人是 0。
uniform float moon = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float blot(vec3 p) {
	return sin(p.x * 23.0 + sin(p.y * 17.0) * 1.7) * sin(p.y * 19.0 + sin(p.z * 21.0) * 1.9) * sin(p.z * 22.0 + sin(p.x * 15.0) * 1.6);
}

#ifdef SEE_THROUGH
// 首领挡在镜头和人中间时，按网点抽掉一部分像素，看得见后面。1 是完整的。
uniform float solid = 1.0;

float grid(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}
#endif

void fragment() {
#ifdef SEE_THROUGH
	if (solid < 1.0 && grid(FRAGCOORD.xy) > solid) {
		discard;
	}
#endif
	vec4 c = texture(look, UV);
	float lit = smoothstep(0.10, 0.02, c.a);
	// 贴图里的细笔触抹平，只留大色块；深浅差得多的地方是五官和缝线，照原样留着。
	vec3 broad = textureLod(look, UV, 1.6).rgb;
	vec3 tone = mix(broad, c.rgb, smoothstep(0.08, 0.22, length(c.rgb - broad))) * 1.22;
	if (hurt > 0.0) {
		float wound = 0.7 * blot(at * 1.3) + 0.5 * blot(at * 3.7 + 2.0) - mix(0.80, 0.36, hurt);
		float rim = smoothstep(0.0, 0.05, wound) * (1.0 - lit);
		tone = mix(tone, tone * 0.35, rim);
		tone = mix(tone, vec3(0.13, 0.010, 0.009) * (0.5 + c.g), smoothstep(0.07, 0.14, wound) * (1.0 - lit));
	}
	ALBEDO = mix(tone, tone * (0.30 + 0.70 * min(glow, 1.0)), lit);
	ROUGHNESS = 1.0;
	EMISSION = c.rgb * lit * 1.3 * glow;
	// 朝上的轮廓亮，脚下的不亮，像天光照的，不像描边。
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float above = 0.55 + 0.45 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION += edge * (0.26 * tone + 0.006 + 0.8 * smoothstep(0.30, 0.95, rim) * above * (0.14 + tone)) * (1.0 - lit);
	EMISSION += vec3(0.42, 0.62, 0.66) * moon * (0.42 * smoothstep(0.30, 0.95, rim) * above + 0.20 * tone) * (1.0 - lit);
	// 暗部偏蓝紫。
	ALBEDO *= mix(vec3(0.86, 0.84, 1.02), vec3(1.0), smoothstep(0.02, 0.20, dot(tone, vec3(0.33))));
}
