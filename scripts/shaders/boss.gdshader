shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// 首领：和人物一样，多一个能变稀的开关。单独一份，是因为抽像素会拖慢手机，普通丧尸不用。
#define SEE_THROUGH
#include "res://scripts/shaders/person.gdshaderinc"
