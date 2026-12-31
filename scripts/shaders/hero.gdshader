shader_type spatial;
render_mode cull_disabled;
// 主角的材质。贴图是画师画好的，光只分柔和的明暗两大块，脸上不出脏影子；透明的地方抠掉，睫毛和眉毛是一片片贴上去的。
#include "res://scripts/shaders/hero.gdshaderinc"
