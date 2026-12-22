class_name UiItem
extends RefCounted
## 列表里的一格：家具、挂件、背包里的东西都用它。3D 那边按编号认，界面只负责显示。

var id := ""
var title := ""
## 对应分类 Tab 的编号。
var category := ""
## 右上角的小字，例如数量、等级。
var badge := ""
var icon: Texture2D
## 没有图片时画哪个线条图标。
var glyph := "loot"
## 现在能不能用，不能用的变暗但仍可点开看原因。
var enabled := true
var color := UiTheme.TEXT


static func make(item_id: String, item_title: String, item_category := "", item_badge := "") -> UiItem:
	var item := UiItem.new()
	item.id = item_id
	item.title = item_title
	item.category = item_category
	item.badge = item_badge
	return item
