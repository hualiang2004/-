extends "res://tests/test_case.gd"
## 美术资源：该有外形的都有外形，图标集没过期，模型没超面数。归美术专员。

## 一个模型最多多少三角面。整车、整棵树这类大件也不该超过，手机画不动。
const _MAX_TRIANGLES := 4500
## 主角全场只有一个，又离镜头最近，做得细，远了有四级减面。
const _HERO_TRIANGLES := 30000
const _MOTHER_TRIANGLES := 25000
## 队友最多一两个，丧尸一来一群，也都有减面。
const _MATE_TRIANGLES := 11000
const _FOE_TRIANGLES := 8500


func run() -> void:
	_test_shapes()
	_test_icons()
	_test_budget()
	_test_people()
	_test_clip_cost()
	_test_gear()
	# 开头那一刻场景树还没转起来，人不算在世界里。
	await tree.process_frame
	_test_tools()
	_test_sway()
	_test_skills()
	await _test_ragdoll()
	await _test_hunched_fall()
	_test_undead()
	_test_bosses()
	_test_trophies()
	_test_raiders()
	_test_job_signs()
	_test_mine_raiders()
	_test_timber_traps()
	_test_hive()
	_test_extractor()
	_test_corpse_load()
	_test_moods()
	_test_blood()
	_test_cabin()


func _test_shapes() -> void:
	var problems: Array[String] = []
	for id in Catalog.MOUNTS:
		if PartModels.mount_parts(id).is_empty():
			problems.append("挂件没有外形 " + id)
	for id in Catalog.FACILITIES:
		if not PartModels.FACILITIES.has(id):
			problems.append("设施没有外形 " + id)
	_check(problems.is_empty(), "清单里的东西都有外形：%s" % [problems])


## 图标按 Icons.order() 的顺序排在一张大图里，多一件少一件后面的就全错位。
func _test_icons() -> void:
	var drawn := FileAccess.get_file_as_string(Icons.DRAWN).split("\n", false)
	var wanted := PackedStringArray(Icons.order())
	var missing := Array(wanted).filter(func(id: String) -> bool: return not id in drawn)
	var sheet: Texture2D = load(Icons.SHEET)
	_check(drawn == wanted and sheet.get_height() == Icons.rows() * Icons.SIZE,
		"图标集和清单对得上，对不上要运行 tools/art/icons.sh。没画的：%s" % [missing])


func _test_budget() -> void:
	var heaviest := 0
	var count := 0
	for file in DirAccess.get_files_at("res://assets/models"):
		var mesh := load("res://assets/models".path_join(file)) as Mesh
		if mesh == null:
			_check(false, "模型读不出来 " + file)
			continue
		var triangles := mesh.get_faces().size() / 3
		count += 1
		heaviest = maxi(heaviest, triangles)
		if triangles > _MAX_TRIANGLES:
			_check(false, "%s 有 %d 个三角面，上限 %d" % [file, triangles, _MAX_TRIANGLES])
	print("模型 %d 个，最重的 %d 个三角面" % [count, heaviest])
	_check(count > 0, "模型读得到")


## 一个人最多多少三角面。
func _people_budget(look: String, info: Dictionary) -> int:
	if not info.get("whole", false):
		return _MAX_TRIANGLES
	if look.contains("hero"):
		return _HERO_TRIANGLES
	if look == "mire_mother":
		# 三种破损的菌伞都算在里面，同时只画一种；全图就这一只。
		return _MOTHER_TRIANGLES
	return _FOE_TRIANGLES if info.get("undead", false) else _MATE_TRIANGLES


## 每种丧尸和每个人都有自己的模型和动作，面数不超。
func _test_people() -> void:
	var problems: Array[String] = []
	for kind in Foes.ALL:
		if not ActorModel.LOOKS.has(kind):
			problems.append("丧尸没有样子 " + kind)
	var moves: Resource = load("res://assets/people/moves.res")
	var fine: Resource = load("res://assets/people/moves_hero.res")
	for look in ActorModel.LOOKS:
		var info: Dictionary = ActorModel.LOOKS[look]
		for title: String in info["models"]:
			var mesh := load("res://assets/people/%s.res" % title) as ArrayMesh
			if mesh == null:
				problems.append("人物读不出来 " + title)
			elif mesh.surface_get_array_index_len(0) / 3 > _people_budget(look, info):
				problems.append("%s 有 %d 个三角面" % [title, mesh.surface_get_array_index_len(0) / 3])
		for key: String in ["walk", "claws", "hits", "falls"]:
			for title: String in info.get(key, []):
				if not moves.has_meta(title) and not (info.get("whole", false) and fine.has_meta("h_" + title)):
					problems.append("%s 缺动作 %s" % [look, title])
	_check(problems.is_empty(), "人物的模型和动作都齐全：%s" % [problems])
	# 挥一下、挨打、换样子、倒下，都不能出错。
	for look in ActorModel.LOOKS:
		var actor := ActorModel.new(look)
		tree.root.add_child(actor)
		actor.swing(0.8)
		actor.flinch()
		for i in 12:
			actor.animate(0.05, i * 0.4)
		actor.fall_down()
		actor.free()
	_check(true, "每个角色都能动")


## 七件防具都能穿、能脱，盖住的那几块真的换下来了，变成丧尸时收起来。
## 挑动作每人每帧要做好几次，不能去读盘。1.9.0 头一次打包时每次都重读动作文件，一群丧尸就把帧拖慢了七倍。
func _test_clip_cost() -> void:
	var actor := ActorModel.new("walker")
	actor._clip("z_walk")
	var began := Time.get_ticks_usec()
	for i in 500:
		actor._clip("z_walk")
	var spent := (Time.get_ticks_usec() - began) / 500.0
	_check(spent < 100.0, "挑一次动作不到 0.1 毫秒，不读盘：%.3f 毫秒" % (spent / 1000.0))
	actor.free()


func _test_gear() -> void:
	var problems: Array[String] = []
	var whole: ArrayMesh = load("res://assets/people/hero.res")
	var lumps: Dictionary = whole.get_meta("parts")
	var full := whole.surface_get_array_index_len(0)
	var actor := ActorModel.new("hero")
	tree.root.add_child(actor)
	for id in ActorModel.GEAR:
		var info: Dictionary = ActorModel.GEAR[id]
		actor.wear(id if info["slot"] == "head" else "", id if info["slot"] == "body" else "")
		var left := full
		for lump: String in info["off"]:
			left -= lumps[lump].size()
		if actor._gear.size() != 1 or actor._mesh.mesh.surface_get_array_index_len(0) != left:
			problems.append(id)
		elif left / 3 + actor._gear[0].mesh.surface_get_array_index_len(0) / 3 > _HERO_TRIANGLES * 1.05:
			problems.append(id + " 太重")
		actor.swing(0.8)
		for i in 6:
			actor.animate(0.05, i * 0.8)
	actor.wear("riot_helmet", "riot_suit")
	actor.flash(Color.RED)
	actor.set_look("zombie_hero")
	if not actor._gear.is_empty():
		problems.append("变成丧尸还穿着")
	actor.set_look("hero")
	if actor._gear.size() != 2:
		problems.append("变回来没穿上")
	actor.wear("", "")
	if not actor._gear.is_empty() or actor._mesh.mesh != whole:
		problems.append("脱不下来")
	actor.free()
	_check(problems.is_empty(), "每件防具都能穿能脱：%s" % [problems])


## 九件工具拿得起来，干活时左手扶在工具上，一下接一下不跳帧，停手以后姿势收得回去；矿点敲之前、敲裂、敲碎占地一样大。
func _test_tools() -> void:
	var missing: Array[String] = []
	var loose: Array[String] = []
	var popped: Array[String] = []
	var actor := ActorModel.new("hero")
	tree.root.add_child(actor)
	for title: String in ["axe_1", "axe_2", "axe_3", "pick_1", "pick_2", "pick_3", "crowbar", "wrench", "cutter"]:
		if not ResourceLoader.exists(Sculpts.FOLDER.path_join("tool_%s.res" % title)):
			missing.append(title)
			continue
		actor.hold_tool("tool_" + title)
		var skill: String = "grind" if title in ["axe_3", "pick_3", "cutter"] else {"axe": "chop_tree", "pick": "mine"}.get(title.get_slice("_", 0), "pry")
		var last: Array[Quaternion] = []
		var far := 0.0
		for i in 72:
			if i % 24 == 0:
				actor.swing(0.8, skill)
			actor._skip = 0
			actor.animate(0.8 / 24, 0.0)
			if i >= 24:
				far = maxf(far, actor._skeleton.get_bone_global_pose(ActorModel._HAND[0]).origin.distance_to(Geometry3D.get_closest_point_to_segment(
						actor._skeleton.get_bone_global_pose(ActorModel._HAND[0]).origin, actor.hand.position, actor.hand.transform * (actor._tool["grip"] as Vector3))))
				if i % 24 == 0:
					for bone in actor._turns.size():
						if rad_to_deg(actor._turns[bone].angle_to(last[bone])) > 25.0:
							popped.append("%s 第 %d 块骨头" % [title, bone])
			last = actor._turns.duplicate()
		# 量的是手腕，离手心本来就有 8 厘米；往后抡到头时左手会松开一点。
		if far > 0.17:
			loose.append("%s 差 %.2f 米" % [title, far])
		for i in 30:
			actor._skip = 0
			actor.animate(1.0 / 30, 0.0)
		if actor._toil > 0.0:
			popped.append(title + " 停手后没收回来")
	actor.hold(null)
	_check(actor._tool.is_empty(), "换回武器时手里不再算拿着工具")
	actor.free()
	_check(missing.is_empty(), "工具的模型都在：%s" % [missing])
	_check(loose.is_empty(), "干活时左手扶在工具上：%s" % [loose])
	_check(popped.is_empty(), "干活的动作接得上：%s" % [popped])
	var odd: Array[String] = []
	for kind: String in ["stone", "iron", "copper", "sulfur"]:
		for state: String in ["", "_b", "_c"]:
			var size := Sculpts.mesh("ore_%s%s" % [kind, state]).get_aabb().size
			if maxf(size.x, size.z) > 1.9 or minf(size.x, size.z) < 1.0 or size.y > 1.6:
				odd.append("%s%s %s" % [kind, state, size])
	_check(odd.is_empty(), "矿点大小合适：%s" % [odd])


## 主角的惯性：起步往前倾，头发会甩但甩不过头，站着不动时脚不离地，跳起来有腾空和落地，传送和变丧尸不会甩飞。
func _test_sway() -> void:
	var actor := ActorModel.new("hero")
	tree.root.add_child(actor)
	var bones := actor._skeleton
	var root := bones.find_bone("hips")
	var step := func(speed: float, seconds: float, up := 0.0) -> Dictionary:
		var seen := {"ahead": -9.0, "behind": 9.0, "hair": 0.0, "low": 9.0, "high": -9.0}
		for i in int(seconds * 60.0):
			actor.position += Vector3(0, up, -speed) / 60.0
			actor.animate(1.0 / 60.0, speed)
			var lean := -bones.get_bone_global_pose(root).basis.y.z
			seen["ahead"] = maxf(seen["ahead"], lean)
			seen["behind"] = minf(seen["behind"], lean)
			for title: String in BodySway._LOOSE:
				var angle := bones.get_bone_pose_rotation(bones.find_bone(title)).get_angle()
				seen["hair"] = maxf(seen["hair"], angle)
				if angle > BodySway._LOOSE[title][5] + 0.01:
					seen["wild"] = title
			for side: String in ["foot_L", "foot_R"]:
				var ankle := bones.get_bone_global_pose(bones.find_bone(side)).origin.y
				seen["low"] = minf(seen["low"], ankle)
				seen["high"] = maxf(seen["high"], ankle)
		return seen
	var idle: Dictionary = step.call(0.0, 1.0)
	_check(idle["high"] - idle["low"] < 0.03, "站着不动脚不离地：%s" % [idle])
	var go: Dictionary = step.call(4.6, 0.4)
	_check(go["ahead"] > idle["ahead"] + 0.02 and go["hair"] > 0.15, "起步往前倾，头发跟着甩：%s" % [go])
	# 跑的时候上臂贴着身子前后摆，不往两边张，和同侧的腿一前一后；起步、停下没有一帧跳过去的。
	var wide := 0.0
	var together := 0
	var jumpy := 0.0
	var last: Array[Quaternion] = []
	for i in 180:
		var speed := 4.6 if i < 120 else 0.0
		actor.position.z -= speed / 60.0
		actor.animate(1.0 / 60.0, speed)
		var chest_turn := bones.get_bone_global_pose(2).basis.inverse()
		var down := Vector3(ActorModel._DOWN.x * -1.0, ActorModel._DOWN.y, 0.0)
		var arm := chest_turn * (bones.get_bone_global_pose(10).basis * down)
		var knee := bones.get_bone_global_pose(14).origin.z - bones.get_bone_global_pose(8).origin.z
		var elbow := bones.get_bone_global_pose(11).origin.z - bones.get_bone_global_pose(5).origin.z
		if i > 30 and i < 120:
			wide = maxf(wide, rad_to_deg(asin(clampf(arm.x, -1.0, 1.0))))
			together += int(knee * elbow > 0.004)
		for bone in actor._count:
			var now := bones.get_bone_pose_rotation(bone)
			if last.size() == actor._count and i > 118:
				jumpy = maxf(jumpy, rad_to_deg(last[bone].angle_to(now)))
			if last.size() < actor._count:
				last.append(now)
			else:
				last[bone] = now
	_check(wide < 20.0 and together < 10, "跑步胳膊前后摆，不往外张：外张 %.0f 度，同手同脚 %d 帧" % [wide, together])
	_check(jumpy < 30.0, "停下时不跳帧：%.0f 度" % jumpy)
	# 空手跑、跑着瞄准，上身都不能是块木头：肩和胯要拧开，整个人要有起伏，每分钟的步数要像人。
	for pose: ActorModel.Pose in [ActorModel.Pose.NORMAL, ActorModel.Pose.AIM]:
		actor.pose = pose
		step.call(4.6, 1.0)
		var twist := [9.0, -9.0]
		var bob := [9.0, -9.0]
		var steps := 0
		var ahead := 0.0
		for i in 120:
			step.call(4.6, 1.0 / 60.0)
			var hips := bones.get_bone_global_pose(root)
			var turned := rad_to_deg((hips.basis.inverse() * bones.get_bone_global_pose(2).basis).get_euler().y)
			twist = [minf(twist[0], turned), maxf(twist[1], turned)]
			bob = [minf(bob[0], hips.origin.y), maxf(bob[1], hips.origin.y)]
			var gap := bones.get_bone_global_pose(14).origin.z - bones.get_bone_global_pose(8).origin.z
			steps += int(gap * ahead < 0.0)
			ahead = gap
		var swing: float = twist[1] - twist[0]
		var rise: float = bob[1] - bob[0]
		_check(swing > 14.0 and rise > 0.05 and steps >= 5 and steps <= 8,
			"跑步时肩胯对着拧、身体有起伏、步子不碎（姿势 %d）：拧 %.0f 度，起伏 %.3f 米，两秒 %d 步" % [pose, swing, rise, steps])
	actor.pose = ActorModel.Pose.NORMAL
	step.call(4.6, 1.0)
	var halt: Dictionary = step.call(0.0, 0.6)
	_check(halt["behind"] < idle["behind"] - 0.01, "急停往后仰：%s" % [halt])
	step.call(0.0, 2.0)
	actor.stand(false)
	var jump: Dictionary = step.call(0.0, 0.3, 4.0)
	var flying := actor._sway.air
	var fall: Dictionary = step.call(0.0, 0.3, -4.0)
	actor.stand(true)
	var crouched := bones.get_bone_pose_position(0).y
	for i in 12:
		step.call(0.0, 1.0 / 60.0)
		crouched = minf(crouched, bones.get_bone_pose_position(0).y)
	_check(flying > 0.9 and crouched < bones.get_bone_rest(0).origin.y - 0.03, "跳起来腾空，落地蹲一下：%.2f %.3f" % [flying, crouched])
	step.call(0.0, 2.0)
	actor.position += Vector3(300, 0, 300)
	var moved: Dictionary = step.call(0.0, 0.2)
	_check(moved["hair"] < 0.2, "传送不算惯性：%s" % [moved])
	for seen: Dictionary in [go, halt, jump, fall, moved]:
		_check(not seen.has("wild"), "头发和背包甩不过头：%s" % [seen])
	actor.set_look("zombie_hero")
	step.call(2.0, 0.2)
	actor.set_look("hero")
	step.call(0.0, 0.2)
	actor.fall_down()
	step.call(0.0, 0.5)
	actor.free()
	var wolf := ActorModel.new("wolf")
	_check(wolf._sway == null, "只有主角算惯性")
	wolf.free()


## 倒地走真物理：身子会躺平、不穿地，膝盖和胳膊肘只往人能弯的方向弯；一群人一起倒时，多出来的放动作。
func _test_ragdoll() -> void:
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(40, 1, 40)
	slab.position.y = -0.5
	ground.add_child(slab)
	ground.position = Vector3(500, 0, 500)
	tree.root.add_child(ground)
	await tree.physics_frame
	await tree.physics_frame
	var crowd: Array[ActorModel] = []
	for i in Ragdoll.LIMIT + 2:
		var actor := ActorModel.new(["hero", "zombie_hero", "walker"][i % 3])
		tree.root.add_child(actor)
		actor.global_position = ground.position + Vector3(i * 4 - 12, 0, 0)
		actor.animate(0.1, 0.0)
		actor._blow = Vector3(0, 0, 3.0 if i % 2 == 0 else -3.0)
		actor.fall_down()
		crowd.append(actor)
	var falling := crowd.filter(func(actor: ActorModel) -> bool: return _doll(actor) != null)
	var problems: Array[String] = []
	if falling.size() != Ragdoll.LIMIT:
		problems.append("%d 个人用物理倒" % falling.size())
	for i in 90:
		await tree.physics_frame
		for actor: ActorModel in falling:
			var doll := _doll(actor)
			if doll == null:
				continue
			doll.copy()
			var bones := actor._skeleton
			for bone: int in [5, 11, 8, 14]:
				var turn := bones.get_bone_pose_rotation(bone)
				var bend := wrapf(2.0 * atan2(turn.x, turn.w), -PI, PI) * (1.0 if bone in [5, 11] else -1.0)
				if i > 5 and bend < -0.35:
					problems.append("第 %d 块骨头反着弯了 %.0f 度" % [bone, rad_to_deg(-bend)])
	for actor: ActorModel in falling:
		for bone: int in [0, 2, 3]:
			var high := (actor._skeleton.global_transform * actor._skeleton.get_bone_global_pose(bone)).origin.y
			if high > 0.55 or high < 0.0:
				problems.append("第 %d 块骨头离地 %.2f 米" % [bone, high])
	for actor in crowd:
		actor.free()
	ground.free()
	_check(problems.is_empty(), "倒地像真人摔倒：%s" % [problems.slice(0, 6)])


## 驼着背、发着晕倒下，尸体不能飞上天：胯不高过 1.6 米，也不会挪出去 4 米。
func _test_hunched_fall() -> void:
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(80, 1, 40)
	slab.position.y = -0.5
	ground.add_child(slab)
	ground.position = Vector3(500, 0, 500)
	tree.root.add_child(ground)
	await tree.physics_frame
	await tree.physics_frame
	var problems: Array[String] = []
	for kind: String in ["spitter", "brute", "runner", "worker"]:
		var crowd: Array[ActorModel] = []
		for i in Ragdoll.LIMIT:
			var actor := ActorModel.new(kind)
			tree.root.add_child(actor)
			actor.global_position = ground.position + Vector3(i * 12 - 24, 0, 0)
			# 站着晃一阵，每只停在不同的一刻，再挨一下。
			for step in 20 + i * 7:
				actor.animate(1.0 / 30.0, 0.0)
			actor.flinch()
			actor.animate(1.0 / 30.0, 0.0)
			actor._blow = Vector3(0, 0, 2.0 * i)
			actor.fall_down()
			crowd.append(actor)
		if crowd.any(func(actor: ActorModel) -> bool: return _doll(actor) == null):
			problems.append("%s 没用物理倒" % kind)
		for i in 60:
			await tree.physics_frame
			for actor in crowd:
				var doll := _doll(actor)
				if doll == null:
					continue
				var hips := doll._bodies[0].global_position - actor.global_position
				if hips.y > 1.6 or Vector2(hips.x, hips.z).length() > 4.0:
					problems.append("%s 的胯飞到 %.1v" % [kind, hips])
		for actor in crowd:
			actor.free()
	ground.free()
	_check(problems.is_empty(), "驼背发晕时倒下不会飞：%s" % [problems.slice(0, 6)])


func _doll(actor: ActorModel) -> Ragdoll:
	for child in actor.get_children():
		if child is Ragdoll:
			return child
	return null


## 首领：每招都能演完，三档破损都换得了样子，要害的位置在身上。
func _test_bosses() -> void:
	var problems: Array[String] = []
	for kind in ActorModel.BOSSES:
		var actor := ActorModel.new(kind)
		tree.root.add_child(actor)
		var lumps: Dictionary = (load("res://assets/people/%s.res" % kind) as ArrayMesh).get_meta("parts")
		var looks := {}
		for stage in 3:
			actor.hurt(stage)
			looks[actor._mesh.mesh] = true
			for lump in actor._boss.hidden():
				if not lumps.has(lump):
					problems.append("%s 没有 %s 这一块" % [kind, lump])
		if looks.size() < 2:
			problems.append("%s 打伤了看不出来" % kind)
		for title: String in BossActs.ACTS[kind]:
			actor.act(title, 0.4)
			var raised := 0.0
			for i in 90:
				actor.animate(1.0 / 30.0, 0.0)
				raised = maxf(raised, actor._hips.y)
			if actor._boss.is_busy() or raised > 0.6:
				problems.append("%s 的 %s 收不了招或者飞得太高：%.2f" % [kind, title, raised])
			actor.act(title, 0.4)
			actor.animate(0.1, 0.0)
			actor.stun(0.3)
			for i in 20:
				actor.animate(1.0 / 30.0, 0.0)
			if actor._boss.is_busy():
				problems.append("%s 晕倒时 %s 没打断" % [kind, title])
		actor.act("没有这一招", 0.4)
		for spot: String in ["mouth", "back", "shield", "chest"]:
			if actor.anchor(spot).distance_to(Vector3(0, 0.8, 0)) > 0.8:
				problems.append("%s 的 %s 不在身上：%s" % [kind, spot, actor.anchor(spot)])
		actor.free()
	_check(problems.is_empty(), "首领的招式、破损和要害：%s" % [problems])
	var wide: Array[String] = []
	for kind in ActorModel.BOSSES:
		var bust := ActorModel.portrait(kind)
		var box := bust.get_aabb()
		if absf(box.get_center().x) > 0.12 or box.size.y < 0.8:
			wide.append("%s %s" % [kind, box])
		bust.free()
	_check(wide.is_empty(), "首领的头像在正中间：%s" % [wide])
	_test_mire_mother()
	var plain := ActorModel.new("walker")
	plain.act("smash")
	plain.stun(1.0)
	plain.hurt(2)
	plain.free()


## 主角三个技能：急闪刹住的那只脚踩死不滑，震开在说好的那一刻踩到地，硬撑时走路的腿不停；脚不进地，没有一帧跳过去。
func _test_skills() -> void:
	var step := 1.0 / 60.0
	var problems: Array[String] = []
	for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3(1, 0, -1).normalized()]:
		var hero := _skilled()
		hero.cast("dash", way)
		var lead := "foot_R" if way.x > 0.5 or way.z > 0.5 else "foot_L"
		var planted := Vector3.INF
		var slid := 0.0
		for i in 40:
			var t := (i + 1) * step
			hero.position = way * 3.6 * (1.0 - pow(1.0 - minf(t / HeroSkills.DASH_SECONDS, 1.0), 2.0))
			_skill_frame(hero, step, 9.0 if t < HeroSkills.DASH_SECONDS else 0.0, "急闪", problems)
			var at := hero.position + _joint(hero, lead)
			if t > 0.31 and t < 0.42:
				if planted == Vector3.INF:
					planted = at
				slid = maxf(slid, Vector2(at.x - planted.x, at.z - planted.z).length())
		# 斜着冲是两套步子混出来的，松一点。
		if slid > (0.10 if absf(way.x) < 0.1 or absf(way.z) < 0.1 else 0.25):
			problems.append("往 %s 急闪时刹住的脚滑了 %.2f 米" % [way, slid])
		hero.free()
	var stomper := _skilled()
	var rest := _joint(stomper, "foot_R").y
	stomper.cast("stomp")
	var high := 0.0
	var landed := 9.0
	for i in 50:
		_skill_frame(stomper, step, 0.0, "震开", problems)
		var y := _joint(stomper, "foot_R").y - rest
		high = maxf(high, y)
		if high > 0.25 and y < 0.04 and landed > 1.0:
			landed = (i + 1) * step
	if high < 0.30 or absf(landed - float(HeroSkills.MOVES["stomp"]["land"])) > 0.035:
		problems.append("震开抬脚 %.2f 米，第 %.2f 秒落地" % [high, landed])
	stomper.free()
	var walker := _skilled()
	for i in 40:
		walker.animate(step, 4.5)
	walker.cast("brace")
	walker.rage(1.0)
	var strides := Vector2(INF, -INF)
	for i in 50:
		_skill_frame(walker, step, 4.5, "", problems)
		var z := _joint(walker, "foot_L").z
		strides = Vector2(minf(strides.x, z), maxf(strides.y, z))
	if strides.y - strides.x < 0.4:
		problems.append("跑着硬撑时腿停了")
	if walker._skills.raging() != 1.0:
		problems.append("硬撑时没亮")
	walker.set_look("zombie_hero")
	walker.cast("stomp")
	if walker._skills.is_playing() or walker._skills.raging() != 0.0:
		problems.append("变成丧尸还在放技能")
	walker.free()
	_check(problems.is_empty(), "主角的三个技能：%s" % [problems])


func _skilled() -> ActorModel:
	var hero := ActorModel.new("hero")
	tree.root.add_child(hero)
	for i in 30:
		hero.animate(1.0 / 60.0, 0.0)
	return hero


func _joint(hero: ActorModel, title: String) -> Vector3:
	return hero._skeleton.get_bone_global_pose(hero._skeleton.find_bone(title)).origin


## 走一帧，看脚有没有进地、骨头有没有一下子转过去。title 空着就只走不看。
func _skill_frame(hero: ActorModel, step: float, speed: float, title: String, problems: Array[String]) -> void:
	var bones := hero._skeleton
	var before: Array[Quaternion] = []
	for i in ActorModel._BONES:
		before.append(bones.get_bone_pose_rotation(i))
	hero.animate(step, speed)
	if title == "" or problems.size() > 6:
		return
	for i in ActorModel._BONES:
		var turned := rad_to_deg(before[i].angle_to(bones.get_bone_pose_rotation(i)))
		if turned > 48.0:
			problems.append("%s 时 %s 一帧转了 %d 度" % [title, bones.get_bone_name(i), turned])
	for foot: String in ["foot_L", "foot_R"]:
		if _joint(hero, foot).y < 0.02:
			problems.append("%s 时 %s 踩进地里" % [title, foot])



## 菌母：泥堆一直不挪地方，菌须平时不扎进地里，横扫打中那一刻甩出去够得着五米，钻地时扎下去。
func _test_mire_mother() -> void:
	var mother := ActorModel.new("mire_mother")
	tree.root.add_child(mother)
	var bones := mother._skeleton
	var tip := bones.find_bone("whip%d" % BossActs._WHIP)
	var problems: Array[String] = []
	for i in 60:
		mother.animate(1.0 / 30.0, 0.0)
	if bones.get_bone_global_pose(tip).origin.y < 0.0:
		problems.append("平时菌须扎进了地里")
	var home := bones.get_bone_global_pose(bones.find_bone("mound")).origin
	var far := 0.0
	var deep := 1.0
	for title: String in ["sweep", "burrow"]:
		mother.act(title, 0.9)
		for i in 80:
			mother.animate(1.0 / 60.0, 0.0)
			var at := bones.get_bone_global_pose(tip).origin
			if title == "sweep" and i >= 48 and i <= 66:
				far = maxf(far, Vector2(at.x, at.z).length() * 3.0)
			if title == "burrow":
				deep = minf(deep, at.y)
			if not at.is_finite() or bones.get_bone_global_pose(bones.find_bone("mound")).origin.distance_to(home) > 0.01:
				problems.append("%s 时泥堆挪了或者菌须甩飞了" % title)
	if far < 3.6 or far > 5.6:
		problems.append("横扫甩出去 %.1f 米" % far)
	if deep > 0.0:
		problems.append("钻地时没扎下去，最低 %.2f" % deep)
	mother.free()
	_check(problems.is_empty(), "菌母的泥堆和菌须：%s" % [problems])


## 首领掉的武器按图纸有自己的样子，不超面数。
func _test_trophies() -> void:
	var plain := Weapon.of(Array(Trophies.PLANS["riot_maul"], TYPE_STRING, "", null))
	_check(Trophies.weapon_parts("", plain).is_empty() and not WeaponModels.parts_of(plain).is_empty(), "平常的武器不变样")
	for id in Trophies.PLANS:
		var made := Shapes.merge(Trophies.weapon_parts(id, Weapon.of(Array(Trophies.PLANS[id], TYPE_STRING, "", null))), false)
		var faces := made.get_faces().size() / 3
		_check(faces > 100 and faces <= _MAX_TRIANGLES, "%s 的外形：%d 面" % [id, faces])


## 普通丧尸：追人时胳膊和身子都在动，不是举着两只手平移；挨打往被推的方向歪，重的踉跄；没有一帧跳过去的。
func _test_undead() -> void:
	var stiff: Array[String] = []
	var popped: Array[String] = []
	var wrong: Array[String] = []
	for look: String in ActorModel.LOOKS:
		if not ActorModel.LOOKS[look].get("undead", false):
			continue
		var actor := ActorModel.new(look)
		tree.root.add_child(actor)
		actor.pose = ActorModel.Pose.REACH
		var bones := actor._skeleton
		var last: Array[Quaternion] = []
		var run := func(speed: float, seconds: float) -> Dictionary:
			var seen := {"hand": AABB(), "chest": AABB(), "back": -9.0, "front": 9.0}
			for i in int(seconds * 60.0):
				actor.animate(1.0 / 60.0, speed)
				for part: String in ["hand", "chest"]:
					var at := bones.get_bone_global_pose(bones.find_bone("hand_L" if part == "hand" else "chest")).origin
					seen[part] = AABB(at, Vector3.ZERO) if i == 0 else (seen[part] as AABB).expand(at)
				var head := bones.get_bone_global_pose(3).origin.z - bones.get_bone_global_pose(0).origin.z
				seen["back"] = maxf(seen["back"], head)
				seen["front"] = minf(seen["front"], head)
				for bone in 16:
					var now := bones.get_bone_pose_rotation(bone)
					if last.size() == actor._count:
						if rad_to_deg(last[bone].angle_to(now)) > 45.0:
							popped.append("%s 的 %s 一帧转了 %.0f 度（%s，第 %d 帧）" % [look, bones.get_bone_name(bone), rad_to_deg(last[bone].angle_to(now)), actor._swing.get("name", ""), i])
						last[bone] = now
					else:
						last.append(now)
			return seen
		for i in 60:
			actor.animate(1.0 / 60.0, 1.9)
		var chasing: Dictionary = run.call(1.9, 1.5)
		if chasing["hand"].size.length() < 0.10 or chasing["chest"].size.length() < 0.05:
			stiff.append("%s 手动了 %.2f 胸动了 %.2f" % [look, chasing["hand"].size.length(), chasing["chest"].size.length()])
		for skill: String in ["bite", "leap", "spit", "scream"]:
			run.call(0.0, 0.6)
			actor.swing(0.34 / ActorModel.HIT_AT if skill == "bite" else 0.9, skill)
			run.call(0.0, 1.0)
		for power: float in [1.2, 4.0]:
			var still: Dictionary = run.call(0.0, 1.0)
			actor.knock(Vector3(0, 0, power))
			var pushed: Dictionary = run.call(0.0, 0.35)
			if pushed["back"] < still["back"] + 0.01:
				wrong.append("%s 从前面挨打没往后仰" % look)
		actor.free()
	_check(stiff.is_empty(), "丧尸追人时身子和胳膊都在动：%s" % [stiff])
	_check(wrong.is_empty(), "丧尸挨打往被推的方向歪：%s" % [wrong])
	_check(popped.is_empty(), "丧尸动作没有一帧跳过去：%s" % [popped.slice(0, 8)])


## 掠夺者一出来手里就有家伙，投降时掉在地上，手里空了。
func _test_raiders() -> void:
	for look: String in ["raider_blade", "raider_bow", "raider_boss", "raider_shield", "raider_logger"]:
		var model := ActorModel.new(look)
		tree.root.add_child(model)
		_check(model._armed and model.hand.get_child_count() == 1, "%s 手里没有家伙" % look)
		for pose: int in [ActorModel.Pose.STOP, ActorModel.Pose.BLOCK, ActorModel.Pose.COVER, ActorModel.Pose.WHISTLE, ActorModel.Pose.FLEE]:
			model.pose = pose
			for i in 10:
				model.animate(0.05, 0.0)
			_check(model.hand.global_position.is_finite(), "%s 换到动作 %d 时手飞了" % [look, pose])
		model.drop_arms()
		model.pose = ActorModel.Pose.SURRENDER
		for i in 10:
			model.animate(0.05, 0.0)
		_check(not model._armed and model.hand.get_child_count() == 0, "%s 投降了手里还拿着家伙" % look)
		model.free()


## 每种地貌、每个钟点都配得出一套光影，亮度不超手机渲染器的上限；头两天不下酸雨。
func _test_moods() -> void:
	var rows: Array = Lands.ALL.values().map(func(land: Dictionary) -> int: return land["row"])
	var palette: Texture2D = load("res://assets/paint/palette.png")
	_check(rows.max() < palette.get_height(), "每种地貌在色板上都有一行")
	var problems: Array[String] = []
	for row: int in rows:
		for step in 48:
			for cover: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN]:
				var look := Moods.at(step * 0.5, row, cover.x, cover.y)
				if look["near"] >= look["far"] or look["sky"].size() != 3 or look["angle"].x > -5.0 or look["shade_power"] > 1.5:
					problems.append("第 %d 行 %.1f 点" % [row, step * 0.5])
	_check(problems.is_empty(), "各处各时的光影都配得出：%s" % [problems])
	var wet := range(1, 60).filter(func(day: int) -> bool: return Moods.rain(day, 14.5) > 0.9)
	_check(wet.size() > 5 and wet[0] >= 3 and Moods.rain(wet[0], 9.0) == 0.0, "酸雨隔几天的下午来一场，头两天没有：%s" % [wet])
	var late := range(1, 60).filter(func(day: int) -> bool: return Moods.rain(day, 20.5) > 0.9)
	_check(late.size() > 15 and late[0] >= 3 and not late.any(func(day: int) -> bool: return day in wet), "也有从傍晚下到半夜的，不和下午那场挤在一天")


## 六份血样都有模型，大小差不多；试管叠到架子上正好插在自己那一格，不出架子。
func _test_blood() -> void:
	var wrong: Array[String] = []
	var frame := Sculpts.mesh("blood_rack").get_aabb()
	var last := -9.0
	for id in Blood.ORDER:
		var bottle := Sculpts.mesh("blood_" + id).get_aabb()
		if absf(bottle.position.y) > 0.04 or bottle.size.y < 0.45 or bottle.size.y > 0.75 or maxf(bottle.size.x, bottle.size.z) > 0.65:
			wrong.append("%s 的瓶子 %s" % [id, bottle])
		var tube := Sculpts.mesh("blood_tube_" + id).get_aabb()
		if tube.get_center().x < last + 0.15 or not frame.encloses(tube):
			wrong.append("%s 的试管 %s" % [id, tube])
		last = tube.get_center().x
	# 菌母不掉血样，疫苗只要主线那六份。
	_check(ActorModel.BOSSES.all(func(id: String) -> bool: return id == "mire_mother" or id in Blood.ORDER and Blood.TINTS.has(id)) and Blood.ORDER.size() == ActorModel.BOSSES.size() - 1, "六个首领各有一份血样")
	_check(wrong.is_empty() and Blood.rack([]).size() == 1 and Blood.rack(["alpha", "zero"]).size() == 3, "血样大小合适，试管对得上架子：%s" % [wrong])


## 做过新内部的车厢：五面墙都在，好在布置时收起来；细家具不超出原来占的盒子，存档里摆好的不会撞上。
func _test_cabin() -> void:
	var bad: Array[String] = []
	for level in range(2, Catalog.CAR_LEVELS.size() + 1):
		var build := CarBuild.new()
		build.stage = CarBuild.Stage.HOME
		build.car_level = level
		build.levels["trailer"] = 3
		build._update_shell()
		for storey in build.rooms():
			var cabin := Cabin.new(build, storey, -1.0, Vector3(build.room(storey).end.x - 0.13, 0, -0.52))
			var empty := cabin.walls.keys().filter(func(wall: String) -> bool: return cabin.walls[wall].get_child_count() == 0)
			var loose := cabin.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool: return part.layers != Cabin.LAYER)
			if cabin.walls.size() != 5 or not empty.is_empty() or not loose.is_empty():
				bad.append("%d 级 %s 空的墙 %s 层不对的 %d 件" % [level, build.room_name(storey), empty, loose.size()])
			cabin.free()
	_check(bad.is_empty(), "每种车每一层五面墙都搭出来了，东西都在车厢那一层：%s" % [bad])
	var wrong: Array[String] = []
	for id in Catalog.FACILITIES:
		if not Sculpts.has("home_" + id):
			wrong.append(id + " 没有细模型")
		elif not PartModels.bounds(id).grow(0.08).encloses(Sculpts.mesh("home_" + id).get_aabb()):
			wrong.append("%s %s %s" % [id, PartModels.bounds(id), Sculpts.mesh("home_" + id).get_aabb()])
	_check(wrong.is_empty(), "细家具和原来占的地方一样大：%s" % [wrong])


## 盾牌手的门平时挡在身前，打歪了甩到一边再端回来；推撞时往前冲。矿上的头目不拿家伙，拳头砸得到地。
func _test_mine_raiders() -> void:
	var one := ActorModel.new("raider_shield")
	tree.root.add_child(one)
	var play := func(frames: int) -> void:
		for i in frames:
			one._skip = 0
			one.animate(1.0 / 60.0, 0.0)
	play.call(60)
	var door := one.hand.position
	_check(one.shield_open() == 0.0 and door.z < -0.4 and absf(door.x) < 0.12 and one.hand.basis.z.z > 0.95, "车门正挡在身前：%s" % door)
	var farthest := 0.0
	one.swing(1.1)
	for i in 66:
		play.call(1)
		farthest = minf(farthest, one.hand.position.z)
	_check(farthest < door.z - 0.2, "推撞时门往前冲 %.2f 米" % (door.z - farthest))
	one.stagger_shield(2.0)
	play.call(40)
	_check(one.shield_open() > 0.95 and absf(one.hand.basis.z.z) < 0.5, "门被打歪，前面露空")
	play.call(90)
	_check(one.shield_open() == 0.0 and one.hand.position.distance_to(door) < 0.1, "两秒后门端回来")
	one.free()
	var boss := ActorModel.new("raider_miner")
	tree.root.add_child(boss)
	_check(not boss._armed and boss.shield_open() == 1.0, "矿上的头目空着手")
	boss.swing(1.3, "pound")
	var lowest := 9.0
	for i in 78:
		boss._skip = 0
		boss.animate(1.0 / 60.0, 0.0)
		lowest = minf(lowest, boss._skeleton.get_bone_global_pose(ActorModel._HAND[1]).origin.y)
	_check(lowest < 0.45, "石头拳头砸到离地 %.2f 米" % lowest)
	boss.free()


## 木料堆的机关：捕兽夹平放在地上、一米宽，夹上以后立起来；滚木垛和单根原木的大小、原点照玩法约好的。
func _test_timber_traps() -> void:
	var open := Sculpts.mesh("yard_bear_trap").get_aabb()
	var shut := Sculpts.mesh("yard_bear_trap_b").get_aabb()
	_check(absf(open.size.x - 1.05) < 0.15 and open.end.y < 0.3 and absf(open.position.y) < 0.03 and shut.end.y > open.end.y + 0.15, "捕兽夹张开 %s，夹上 %s" % [open, shut])
	var rack := Sculpts.mesh("yard_log_rack").get_aabb()
	_check(absf(rack.size.x - 5.0) < 0.15 and absf(rack.end.y - 1.8) < 0.1 and absf(rack.size.z - 2.0) < 0.35 and absf(rack.position.y) < 0.03, "滚木垛 %s" % rack)
	var one := Sculpts.mesh("yard_log_loose").get_aabb()
	_check(absf(one.size.x - 5.0) < 0.15 and one.get_center().length() < 0.1, "单根原木的原点在圆心：%s" % one)

## 巢穴的心会跳，血少跳得急，打破就停；睡着的丧尸低着头，蹲着的矮一截。
func _test_hive() -> void:
	var hive := Hive.new()
	var count := func(health: float) -> int:
		var beats := [0]
		var tally := func() -> void: beats[0] += 1
		hive.health = health
		hive.beat.connect(tally)
		for i in 300:
			hive._process(1.0 / 30.0)
		hive.beat.disconnect(tally)
		return beats[0]
	var calm: int = count.call(1.0)
	var dying: int = count.call(0.0)
	_check(calm >= 7 and dying > calm * 2, "十秒里心跳满血 %d 下，没血 %d 下" % [calm, dying])
	hive.broken = true
	_check(not (hive.get_child(1) as Node3D).visible and (hive.get_child(0) as MeshInstance3D).mesh != null, "打破以后心没了，剩个空壳")
	hive.free()
	var faces: Array[float] = []
	var low: Array[float] = []
	for pose: int in [ActorModel.Pose.NORMAL, ActorModel.Pose.DOZE, ActorModel.Pose.HUDDLE]:
		var one := ActorModel.new("walker")
		tree.root.add_child(one)
		one.pose = pose
		for i in 60:
			one._skip = 0
			one.animate(1.0 / 60.0, 0.0)
		var head := one._skeleton.get_bone_global_pose(ActorModel._HEAD)
		faces.append(-head.basis.z.y)
		low.append(head.origin.y)
		one.free()
	_check(faces[1] < -0.45 and faces[2] < -0.3, "睡着的脸朝着地：%s" % [faces])
	_check(low[1] > 0.9 and low[2] < 0.8, "一个站着打盹，一个蹲着：%s" % [low])


## 三级提取器一样大，大口都在同一处；油面跟着 fill 涨，砸进一具会敞开口。
func _test_extractor() -> void:
	for level in [1, 2, 3]:
		var one := Extractor.new(level)
		var body: AABB = (one.get_child(0) as MeshInstance3D).mesh.get_aabb()
		_check(body.size.x <= Extractor.SIZE.x + 0.45 and body.size.z <= Extractor.SIZE.z + 0.35 and absf(body.position.y) < 0.05, "%d 级提取器占地 %s" % [level, body])
		_check(ResourceLoader.exists("res://assets/sounds/%s.wav" % Extractor.SOUNDS[level - 1]), "%d 级有榨油声" % level)
		_check(Extractor.parts(level).size() >= 3, "%d 级的零件齐全，蓝光预览用" % level)
		var oil: MeshInstance3D = one._oil
		_check(not oil.visible, "没油时看不见油")
		one.fill = 0.4
		one.working = true
		for i in 120:
			one._process(1.0 / 30.0)
		var some := oil.scale.y
		_check(oil.visible and one._open < 0.01, "榨的时候口是合上的，油看得见")
		one.fill = 1.0
		one.gulp()
		for i in 15:
			one._process(1.0 / 30.0)
		_check(one._open > 0.99, "丢进来一具，口又敞开")
		for i in 90:
			one._process(1.0 / 30.0)
		_check(oil.scale.y > some * 2.0, "油越多油面越高")
		one.free()


## 扛起、走、丢、放下：尸体跟着肩膀走，脚不拖地，丢完就收走。
func _test_corpse_load() -> void:
	for look: String in ["walker", "fat", "wolf"]:
		var hero := ActorModel.new("hero")
		var dead := ActorModel.new(look)
		tree.root.add_child(hero)
		tree.root.add_child(dead)
		dead.position = Vector3(0.1, 0, -0.75)
		dead.lie_down(0, Vector3.UP)
		var run := func(seconds: float, speed: float) -> void:
			for i in roundi(seconds * 60.0):
				hero._skip = 0
				hero.animate(1.0 / 60.0, speed)
		run.call(0.3, 0.0)
		var hips := func() -> Vector3: return dead.skeleton().global_transform * dead.skeleton().get_bone_global_pose(0).origin
		_check((hips.call() as Vector3).y < 0.5, "%s 趴在地上，胯高 %.2f" % [look, (hips.call() as Vector3).y])
		hero.take_up(dead)
		run.call(CorpseLoad.LIFT_SECONDS + 0.1, 0.0)
		_check(hero.is_loaded() and (hips.call() as Vector3).y > 1.0, "%s 扛到了肩上，胯高 %.2f" % [look, (hips.call() as Vector3).y])
		run.call(1.0, 3.2)
		var feet: float = dead.skeleton().global_transform.origin.y
		for bone in dead.skeleton().get_bone_count():
			feet = minf(feet + 9.0 if bone == 0 else feet, (dead.skeleton().global_transform * dead.skeleton().get_bone_global_pose(bone).origin).y)
		_check(feet > 0.12, "扛着 %s 走不拖地，最低 %.2f" % [look, feet])
		if look == "wolf":
			_check(hero.put_down() == dead and not hero.is_loaded(), "放得下来")
		else:
			hero.toss_into(Vector3(0, 1, -1))
			run.call(1.6, 0.0)
			_check(not hero.is_loaded() and not dead.visible, "%s 丢进口子就看不见了" % look)
		hero.free()
		dead.free()


## 据点有活派时的样子：门口的灯亮，住户朝车招手。
func _test_job_signs() -> void:
	var lamp := JobLamp.new()
	var dark := lamp.get_child(0) as MeshInstance3D
	var unlit := dark.mesh
	lamp.lit = true
	_check(unlit != null and dark.mesh != unlit and (lamp.get_child(1) as Node3D).visible, "据点门口的黄灯能亮能灭")
	lamp.free()
	for look: String in ["folk_old", "folk_woman", "folk_boy"]:
		var one := ActorModel.new(look)
		tree.root.add_child(one)
		one.pose = ActorModel.Pose.WAVE
		one._clock = 0.0
		var highest := 0.0
		var left := 9.0
		var right := -9.0
		for i in 90:
			one._skip = 0
			one.animate(1.0 / 30.0, 0.0)
			var fist := one._skeleton.get_bone_global_pose(12).origin
			highest = maxf(highest, fist.y)
			if i > 20 and i < 80:
				left = minf(left, fist.x)
				right = maxf(right, fist.x)
		var head := one._skeleton.get_bone_global_pose(3).origin.y
		_check(highest > head + 0.05 and right - left > 0.25 and one._prop != null, "%s 招手：手举过头，左右摆 %.2f 米" % [look, right - left])
		one.free()
