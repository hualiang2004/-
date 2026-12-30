class_name UiItem
extends RefCounted
## 列表里的一格：家具、挂件、背包里的东西都用它。3D 那边按编号认，界面只负责显示。

var id := ""
var title := ""
## 对应分类 Tab 的编号。
var category := ""
## 右下角的数字，例如数量、等级。
var badge := ""
var icon: Texture2D
## 没有图片时画哪个线条图标。
var glyph := "loot"
## 现在能不能用，不能用的变暗但仍可点开看原因。
var enabled := true
## 名字的颜色。
var color := UiTheme.TEXT
## 品质色，格子的底和下边那条线用它。
var rarity := UiTheme.LINE.darkened(0.35)
## 左上角的小牌，例如“可摆”“炮台”。
var tag := ""
## 小牌用提醒的黄色，例如“可做”。
var hot := false
## 正拿着、穿着，格子是蓝底。
var held := false
## 正在做的做到几成，格子底边画一条绿的。小于 0 就不画。
var fill := -1.0


static func make(item_id: String, item_title: String, item_category := "", item_badge := "") -> UiItem:
	var item := UiItem.new()
	item.id = item_id
	item.title = item_title
	item.category = item_category
	item.badge = item_badge
	return item
