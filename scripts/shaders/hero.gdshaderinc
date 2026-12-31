// 主角这一类人的材质正文，hero 和 boss_soft 两个着色器共用。

uniform sampler2D look : source_color, filter_linear_mipmap;
// 天光勾出来的轮廓，SkyLight 跟着天色改。
uniform vec3 edge = vec3(0.0);
// 变成丧尸以后夜里多出来的一层冷光。
uniform float moon = 0.0;
// 暗部的颜色和亮暗交界有多柔。
const vec3 SHADE = vec3(0.46, 0.38, 0.42);
const float SOFT = 0.62;

#ifdef RAGE
// 主角硬撑时从身子里透出来的绿光亮几成。veins 是画好的图：红是血管，绿是离心口多远，蓝是眼睛。
uniform sampler2D veins : filter_linear_mipmap;
uniform float rage = 0.0;
const vec3 GREEN = vec3(0.10, 1.0, 0.05);
#endif

#ifdef BOSS
// 首领才有的：发光的地方有多亮；身上破了多少，0 是完好，1 是到处是伤；挡住镜头时变稀，1 是完整的。
uniform float glow = 1.0;
uniform float hurt = 0.0;
uniform float solid = 1.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float blot(vec3 p) {
	return sin(p.x * 23.0 + sin(p.y * 17.0) * 1.7) * sin(p.y * 19.0 + sin(p.z * 21.0) * 1.9) * sin(p.z * 22.0 + sin(p.x * 15.0) * 1.6);
}

float grid(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}
#endif

void fragment() {
	vec4 c = texture(look, UV);
	if (c.a < 0.45) {
		discard;
	}
	float shine = smoothstep(0.12, 0.04, abs(c.a - 0.75));
#ifdef BOSS
	if (solid < 1.0 && grid(FRAGCOORD.xy) > solid) {
		discard;
	}
	if (hurt > 0.0) {
		float wound = 0.7 * blot(at * 1.3) + 0.5 * blot(at * 3.7 + 2.0) - mix(0.80, 0.36, hurt);
		c.rgb = mix(c.rgb, c.rgb * 0.35, smoothstep(0.0, 0.05, wound) * (1.0 - shine));
		c.rgb = mix(c.rgb, vec3(0.16, 0.012, 0.014), smoothstep(0.07, 0.14, wound) * (1.0 - shine));
	}
	// 光暗下去的时候本来的颜色也跟着暗。
	c.rgb *= mix(1.0, 0.35 + 0.65 * min(glow, 1.0), shine);
	shine *= 1.5 * glow;
#endif
	ALBEDO = c.rgb * 0.88;
	ROUGHNESS = 1.0;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float above = 0.55 + 0.45 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = edge * (0.22 * c.rgb + 0.8 * smoothstep(0.40, 0.95, rim) * above * (0.05 + c.rgb));
	// 贴图透明度在七成半上下的地方自己发亮：丧尸的眼睛、火星。
	EMISSION += c.rgb * 0.9 * shine;
#ifdef RAGE
	if (rage > 0.0) {
		vec4 vein = texture(veins, UV);
		// 心跳：两下一组，从心口往手和脸上推。
		float beat = fract(TIME * 1.15 - vein.g * 0.55);
		float pulse = 0.75 + 0.85 * (exp(-beat * 7.0) + 0.6 * exp(-abs(beat - 0.28) * 14.0));
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.55, 0.80, 0.50), rage * min(1.0, vein.r * 1.6));
		EMISSION += GREEN * rage * (vein.r * vein.r * 2.7 * pulse + vein.b * 3.6);
		// 护膝这类铁片的法线是歪的，拿三角面真正的朝向压一下，正对着镜头的不勾边。
		vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		float outline = min(1.0 - abs(dot(NORMAL, VIEW)), 1.35 - 1.35 * abs(dot(face, VIEW)));
		EMISSION += GREEN * rage * 0.34 * smoothstep(0.50, 1.0, outline) * (0.7 + 0.3 * pulse);
	}
#endif
	EMISSION += vec3(0.42, 0.62, 0.66) * moon * (0.42 * smoothstep(0.30, 0.95, rim) * above + 0.20 * c.rgb);
}

void light() {
	float lit = smoothstep(-SOFT, SOFT, dot(NORMAL, LIGHT));
	if (LIGHT_IS_DIRECTIONAL) {
		lit *= mix(0.45, 1.0, ATTENUATION);
		DIFFUSE_LIGHT += mix(SHADE * 0.55, vec3(1.0), lit) * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
	}
}
