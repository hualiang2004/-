class_name HeroView
extends TextureRect
## 背包和属性页左边站着的主角，拿着手上的武器。只在看得见的时候才画。

const _SPACE := Vector2i(800, 1000)
## 人从头到脚占画面几成高，脚下留一点给圆台。
const _FILL := 0.84

var _room: SubViewport
var _camera: Camera3D
var _actor: ActorModel
var _shown := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_room = Portraits.studio(_SPACE)
	add_child(_room)
	_actor = ActorModel.new("hero")
	_room.add_child(_actor)
	_actor.rotation.y = PI + 0.42
	_camera = Camera3D.new()
	_room.add_child(_camera)
	_camera.fov = 20.0
	texture = _room.get_texture()
	visibility_changed.connect(_wake)
	_wake()


func _wake() -> void:
	_room.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if _actor != null and is_visible_in_tree():
		_actor.animate(delta, 0.0)
		# 走路时武器朝前，这里正对着看会挡脸，改成往外斜着拿。
		_actor.hand.basis = Basis.from_euler(Vector3(-0.75, PI - 0.8, 0))


func show_state(state: GameState) -> void:
	if _actor == null:
		return
	var weapon := state.own_weapon()
	var now := "%s|%s|%s" % [state.is_zombie, weapon.kind(), ",".join(weapon.ids)]
	if now != _shown:
		_shown = now
		_actor.set_look("zombie_hero" if state.is_zombie else "hero")
		_actor.hold(null)
		_frame()
		_actor.hold(null if state.is_zombie else weapon)


## 换了模型身高会变，按现在的身高摆相机。
func _frame() -> void:
	var tall := 0.0
	for mesh: MeshInstance3D in _actor.find_children("*", "MeshInstance3D", true, false):
		tall = maxf(tall, (mesh.global_transform * mesh.get_aabb()).end.y)
	_camera.position = Vector3(0, tall * 0.47, tall / _FILL * 0.5 / tan(deg_to_rad(_camera.fov * 0.5)))


## 脚下的圆台。
func _draw() -> void:
	var tall := minf(size.y, size.x * _SPACE.y / _SPACE.x)
	draw_set_transform(size * 0.5 + Vector2(0, tall * 0.42), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, tall * 0.24, Color(0.6, 0.86, 1.0, 0.12), true, -1.0, true)
	draw_arc(Vector2.ZERO, tall * 0.24, 0.0, TAU, 72, Color(UiTheme.LINE, 0.75), 4.0, true)
	draw_set_transform(Vector2.ZERO)
