shader_type canvas_item;
// 翻页格子不裁边：左边页外的看不见，右边下一页露出一条，越往右越淡。

uniform float wide = 994.0;
uniform float peek = 104.0;

varying float at;

void vertex() {
	at = VERTEX.x;
}

void fragment() {
	COLOR.a *= smoothstep(-32.0, -20.0, at) * (1.0 - smoothstep(wide + 16.0, wide + peek, at) * 0.9) * step(at, wide + peek);
}
