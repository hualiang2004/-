shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 车里的墙和地板。花纹是一小张可以无缝拼接的图，按物体自身坐标铺，墙上开了窗也不会断；
// 笔触、木纹和墙角的暗边在这里叠上去，和外面的手绘材质一个画法。

uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D strokes : repeat_enable, filter_linear_mipmap;
uniform float tile = 0.96;
uniform float wooden = 0.0; // 1 是木板，木纹顺着板走

varying vec2 lay;

void vertex() {
	vec3 side = abs(NORMAL);
	lay = side.x > 0.5 ? VERTEX.zy : (side.y > 0.5 ? VERTEX.zx : VERTEX.xy);
	UV2 = min(UV2, vec2(50.0));
}

void fragment() {
	vec3 c = texture(pattern, lay / tile).rgb;
	vec3 broad = texture(strokes, lay * 0.42).rgb;
	vec3 fine = texture(strokes, lay * 1.5 + broad.r * 0.05).rgb;
	float grain = texture(strokes, vec2(lay.x * 0.5 + floor(lay.y / 0.24) * 0.37, lay.y * 1.7)).g;
	c *= mix(0.84, 1.14, broad.r * 0.6 + fine.r * 0.4);
	c *= mix(1.0, mix(0.66, 1.32, grain), wooden);
	c = mix(c, c * vec3(1.10, 1.0, 0.86), fine.b * 0.4);
	// 靠近墙角越来越暗，偏蓝紫。
	vec2 gap = UV2 - abs(UV);
	float open = smoothstep(-0.02, 0.38, min(gap.x, gap.y));
	ALBEDO = mix(c * vec3(0.52, 0.50, 0.60), c, open);
	ROUGHNESS = 0.9;
}
