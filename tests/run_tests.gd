extends SceneTree
## 自动测试。运行：godot --headless --path . --script res://tests/run_tests.gd
## 后面加 -- rules、-- world、-- art、-- ui、-- touch、-- mates、-- raiders、-- quarry、-- jobs、-- wayside、-- mire、-- stilts、-- mother、-- tow、-- story、-- late、-- end、-- skills、-- boss、-- climb、-- slope、-- grade、-- yard、-- timber、-- wash 或 -- nest 只跑其中一组，几组可以同时运行。

const _GROUPS: Dictionary[String, String] = {
	"rules": "res://tests/test_rules.gd",
	"world": "res://tests/test_world.gd",
	"art": "res://tests/test_art.gd",
	"ui": "res://tests/test_ui.gd",
	"touch": "res://tests/test_touch.gd",
	"mates": "res://tests/test_mates.gd",
	"raiders": "res://tests/test_raiders.gd",
	"quarry": "res://tests/test_quarry.gd",
	"ambush": "res://tests/test_ambush.gd",
	"jobs": "res://tests/test_jobs.gd",
	"wayside": "res://tests/test_wayside.gd",
	"mire": "res://tests/test_mire.gd",
	"stilts": "res://tests/test_stilts.gd",
	"mother": "res://tests/test_mother.gd",
	"tow": "res://tests/test_tow.gd",
	"story": "res://tests/test_story.gd",
	"late": "res://tests/test_late.gd",
	"end": "res://tests/test_end.gd",
	"skills": "res://tests/test_skills.gd",
	"boss": "res://tests/test_boss.gd",
	"climb": "res://tests/test_climb.gd",
	"slope": "res://tests/test_slope.gd",
	"grade": "res://tests/test_grade.gd",
	"yard": "res://tests/test_yard.gd",
	"timber": "res://tests/test_timber.gd",
	"wash": "res://tests/test_wash.gd",
	"nest": "res://tests/test_nest.gd",
}


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	var checks := 0
	var failures := 0
	for group in _GROUPS:
		if not only.is_empty() and not group in only:
			continue
		var script: GDScript = load(_GROUPS[group])
		if script == null or not script.can_instantiate():
			printerr("失败：%s 编译不过" % _GROUPS[group])
			failures += 1
			continue
		var test: RefCounted = script.new()
		test.tree = self
		await test.run()
		SaveFile.new(test.TEST_SAVE).erase()
		checks += test.checks
		failures += test.failures
	print("%d 项检查，%d 项失败" % [checks, failures])
	quit(1 if failures > 0 else 0)
