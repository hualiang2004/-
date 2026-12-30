shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
// 车厢里的家具和零件：花纹和外面的一样，环境光换成 cozy.gdshaderinc 算的灯光和窗光。
#define COZY
#include "res://scripts/shaders/painted.gdshaderinc"
