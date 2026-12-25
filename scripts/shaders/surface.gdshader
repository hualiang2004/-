shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 车里和屋里的墙、地板。花纹是一小张可以无缝拼接的图，按物体自身坐标铺，墙上开了窗也不会断；
// 只在墙角压一道暗，别的地方平涂，和外面的低多边形一个画法。

uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap;
uniform float tile = 0.96;

varying vec2 lay;

void vertex() {
	vec3 side = abs(NORMAL);
	lay = side.x > 0.5 ? VERTEX.zy : (side.y > 0.5 ? VERTEX.zx : VERTEX.xy);
	UV2 = min(UV2, vec2(50.0));
}

void fragment() {
	vec3 c = texture(pattern, lay / tile).rgb;
	vec2 gap = UV2 - abs(UV);
	float open = smoothstep(-0.02, 0.30, min(gap.x, gap.y));
	ALBEDO = mix(c * vec3(0.60, 0.56, 0.72), c, open);
	ROUGHNESS = 1.0;
}
