shader_type spatial;
render_mode cull_disabled;
// 照新主角的身材做的首领：和人物一样，多了亮度、伤口和能变稀的开关。
#define BOSS
#include "res://scripts/shaders/hero.gdshaderinc"
