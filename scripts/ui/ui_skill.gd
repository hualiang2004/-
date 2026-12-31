class_name UiSkill
extends RefCounted
## 一个学会了的技能现在什么样，由外面填好交给 ExploreHUD.set_skills()。

## dash 急闪、stomp 震开、brace 硬撑。图标和编号同名。
var id := ""
var title := ""
## 冷却还剩几秒，0 是好了。
var left := 0.0
## 冷却一共几秒。
var wait := 0.0
## 正在生效还剩几秒，0 是没在生效。
var running := 0.0
## 生效一共几秒。
var seconds := 0.0
## 现在能不能放。
var usable := true
## 键上方的小字，例如“感染 +15”。
var note := ""


static func make(skill_id: String, text: String) -> UiSkill:
	var skill := UiSkill.new()
	skill.id = skill_id
	skill.title = text
	return skill
