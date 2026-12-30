shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 车、房子、树干、石头、杂物共用的材质，写在 painted.gdshaderinc 里；车厢里的东西用 painted_cozy.gdshader，光照不一样。
#include "res://scripts/shaders/painted.gdshaderinc"
