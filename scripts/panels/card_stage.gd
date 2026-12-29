class_name CardStage
extends Control
## 整屏页右边那一块：上面站着人或者转着东西，脚边半透明的一条是说明，底板往右一直铺到屏幕边上。
## 从后往前是：底板、stand() 放进来的、说明的字。背包、属性、工坊、合成共用，说明才会都在同一处。

## 说明的上沿变了，at 是离顶上多远。
signal risen(at: float)

var card := InfoCard.new()

var _back := Panel.new()


## wide 是字和数值排多宽。人站在右边的页要窄一点，给人让位。
func _init(wide := InfoCard.LOW_WIDTH) -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_theme_stylebox_override("panel", Plate.make(UiTheme.GLASS, UiTheme.PANEL).with_rules(UiTheme.BORDER))
	add_child(_back)
	add_child(card)
	card.lie_down(wide)
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.item_rect_changed.connect(_fit_back)
	card.minimum_size_changed.connect(_fit_card, CONNECT_DEFERRED)


## 放一样东西在底板和字中间，人的腿才不会糊掉。
func stand(thing: Control) -> void:
	add_child(thing)
	move_child(thing, card.get_index())


## 换了说明以后叫一次。没有东西可说时不画底板。
func refit(shown: bool) -> void:
	_back.visible = shown
	_fit_back()
	_fit_card.call_deferred()


## 字多了往上长，字少了缩回来，底边不动。
func _fit_card() -> void:
	card.offset_top = -card.get_combined_minimum_size().y


func _fit_back() -> void:
	_back.position = card.position
	_back.size = card.size + Vector2(700, 0)
	risen.emit(card.position.y)
