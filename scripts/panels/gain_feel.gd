class_name GainFeel
extends Control
## 砍一下、敲一下，就在那样东西旁边蹦出“得了几个”：图标、+几、名字，下面小字是一共有几个。
## 一下得一行，新的从底下顶上来，旧的往上让，几下都看得清，不会叠在一起。只显示，不改任何状态。

const _SECONDS := 1.7
const _FADE := 0.45
const _ROW := 92.0
const _MOST := 5
## 右边缘离砍的地方多远。放左边：正中是人的后背，右边是“按住 砍大树”和进度条。
const _ASIDE := Vector2(-120, -40)
## 两下砍的地方差这么近，就算同一样东西，排在一起。
const _SAME := 2.5


class Pop:
	var at := Vector3.ZERO
	var icon: Texture2D
	var title := ""
	var amount := 0
	var have := 0
	var age := 0.0
	## 该在第几行，和正滑到第几行。
	var row := 0
	var lift := 0.0


var _pops: Array[Pop] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## at 是砍中的地方，have 是连这几个在内一共有几个，小于 0 就不写。
func add(at: Vector3, icon: Texture2D, title: String, amount: int, have := -1) -> void:
	for pop in _pops:
		if pop.at.distance_to(at) < _SAME:
			pop.row += 1
	var made := Pop.new()
	made.at = at
	made.icon = icon
	made.title = title
	made.amount = amount
	made.have = have
	_pops.append(made)
	if _pops.size() > _MOST:
		_pops.pop_front()
	queue_redraw()


## 现在还看得见几行，测试用。
func rows() -> int:
	return _pops.size()


func _process(delta: float) -> void:
	if _pops.is_empty():
		return
	for pop in _pops:
		pop.age += delta
		pop.lift = lerpf(pop.lift, pop.row, 1.0 - exp(-18.0 * delta))
	_pops = _pops.filter(func(pop: Pop) -> bool: return pop.age < _SECONDS)
	queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for pop in _pops:
		if camera.is_position_behind(pop.at):
			continue
		var clear := clampf((_SECONDS - pop.age) / _FADE, 0.0, 1.0)
		# 蹦出来时大一圈，马上缩回去。
		var swell := 1.0 + 0.45 * pow(1.0 - minf(1.0, pop.age / 0.16), 2.0)
		var count := "+%d" % pop.amount
		var wide := 84.0 + UiTheme.text_width(self, count, 60) + 14.0 + maxf(UiTheme.text_width(self, pop.title, 36), 90.0)
		# 贴着镜头边缘的往回收，别跑到屏幕外面，也别压住两边的按键。
		var at := (camera.unproject_position(pop.at) + _ASIDE - Vector2(wide, 0)).clamp(Vector2(380, 260), Vector2(size.x - 420.0 - wide, size.y - 330.0))
		at.y -= pop.lift * _ROW
		draw_set_transform(at, 0.0, Vector2.ONE * swell)
		if pop.icon != null:
			draw_texture_rect(pop.icon, Rect2(0, -40, 76, 76), false, Color(1, 1, 1, clear))
		UiTheme.draw_text(self, Vector2(84, 22), count, 60, Color(UiTheme.TEXT, clear), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var x := 84.0 + UiTheme.text_width(self, count, 60) + 14.0
		UiTheme.draw_text(self, Vector2(x, 0 if pop.have >= 0 else 18), pop.title, 36, Color(UiTheme.TEXT, clear), HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		if pop.have >= 0:
			UiTheme.draw_text(self, Vector2(x, 34), "共 %d" % pop.have, 28, Color(UiTheme.TAG, clear), HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
	draw_set_transform(Vector2.ZERO)
