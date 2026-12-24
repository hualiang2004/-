shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// 人物：笔触、褶皱和明暗都画在贴图里。
#include "res://scripts/shaders/person.gdshaderinc"
