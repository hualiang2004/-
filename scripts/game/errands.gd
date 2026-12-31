class_name Errands
extends Node3D
## 据点派的活在场上怎么演：伐木站边上敲桶的少年、去农场路上的路障、来抢收费站的两拨人和那扇门。
## 规则和数字见 Jobs，地方见 JobSites，掠夺者怎么打见 Posse。人物说的话都在这里。

signal said(text: String)
## 做砸了，说一句为什么。
signal failed(title: String, why: String)

const _RUN := 4.6
const _TALK := 2.4
## 离开大门多远算丢下不管。
const _DESERT := 95.0

var state: GameState:
	set(value):
		state = value
		_reset()
var car: Car
var world: World
var battle: Battle
var effects: Effects
var mates: Mates
var block: Posse
var raid: Posse

var _boy: ActorModel
var _boy_down := false
var _climb := 0.0
## 正往车那边跑，还剩几秒。
var _boarding := 0.0
var _path := PackedVector2Array()
var _path_left := 0.0
var _beat := 0.0
var _foes: Dictionary[int, Zombie] = {}
var _wait := 0.0
## 第二拨还有几秒来，负的是已经来了。
var _second := 0.0
var _since := 0.0
var _gate: Node3D
var _gate_body: StaticBody3D
var _shake := 0.0


func setup(main_car: Car, main_world: World, main_battle: Battle, main_effects: Effects, main_mates: Mates, posses: Array[Posse]) -> void:
	car = main_car
	world = main_world
	battle = main_battle
	effects = main_effects
	mates = main_mates
	block = posses[0]
	raid = posses[1]
	raid.door_hit.connect(_on_door_hit)
	raid.beaten.connect(func() -> void: _since = 0.0)
	battle.car_gutted.connect(_on_car_broken)
	battle.car_destroyed.connect(_on_car_broken)


func _reset() -> void:
	_drop_boy()
	_open_gate()
	_boarding = 0.0
	_foes.clear()
	if mates != null:
		mates.guest = ""
		block.up = false
		raid.up = false


func _jobs() -> Jobs:
	return state.jobs


func tick(delta: float) -> void:
	var jobs := _jobs()
	jobs.watch(state)
	block.up = jobs.now == "patient"
	raid.up = jobs.now == "raid" and jobs.step in ["wait", "fight"]
	mates.guest = ("folk_boy" if jobs.now == "boy" else "folk_hurt" if ActorModel.LOOKS.has("folk_hurt") else "folk_old") if jobs.step == "ride" and _boarding <= 0.0 else ""
	if jobs.now == "boy" and jobs.step == "look":
		_search(delta)
	elif _boarding > 0.0:
		_board(delta)
	else:
		_drop_boy()
	if raid.up:
		_defend(delta)
	elif _gate != null:
		_open_gate()


# ---- 接活、交活 ----

## 和这座营地的人说话时，先说活的事。返回 [标题, 话, 按钮]，没有活要说是空的。按钮最后都接着换东西。
func talk(camp: String) -> Array:
	var jobs := _jobs()
	var offer := jobs.offer(state, camp)
	if offer != "":
		var problem := _cannot_take(offer)
		var yes := func() -> void:
			if problem != "":
				said.emit(problem)
				return
			take(offer)
		return [Jobs.ALL[offer]["name"], _ASKS[offer], [[_YES[offer], yes]]]
	if jobs.camp() != camp:
		return []
	match jobs.step:
		"ride" when jobs.now == "boy":
			if car.position.distance_to(JobSites.gate(camp)) > Jobs.CAR_NEAR:
				return ["没回来的少年", "“他在你车上？快开过来，让我看看他。”", []]
			return ["没回来的少年", "“你这孩子，跑那么远做什么！\n……谢谢你。他画了一路，说这张要给你。”", [["收下", finish]]]
		"ready":
			return ["他们回来了", "“油桶和轮胎都搬到门口了。你把车停好，营地摆开，准备好了说一声，我们就关门。\n他们看见门关上，用不了一分钟就会冲过来。”", [["可以了，关门", _start_raid], ["这活先放下", put_down]]]
		"won":
			return ["他们回来了", "“跑了……这回是真跑了。\n领头那个身上掉下来这串钥匙，是以前那个头目的。你留着，往后这条路就算你的。”", [["收下", finish]]]
	return [Jobs.ALL[jobs.now]["name"], _BUSY[jobs.now], [["这活先放下", put_down]]]


const _ASKS: Dictionary[String, String] = {
	"boy": "“我们家那小子昨天去伐木站捡柴，一夜没回来。\n他胆子小，碰上丧尸准是爬到哪个高处去了，手边有什么就敲什么。你路过那一带，帮着听听？”",
	"patient": "“半夜有个过路人倒在门口，伤得不轻，我们治不了。绿谷农场的林婶会用草药，能不能捎他过去？\n往北的路上听说又有人设了卡子。车开稳点，他经不起颠。”",
	"raid": "“昨天有人在对面坡上看了我们一下午，是以前这儿那帮人。他们会回来的，就这两天。\n你肯留下来搭把手吗？不急，先把车和炮台摆好，你说可以了，我们再关门。”",
}
const _YES: Dictionary[String, String] = {"boy": "我去找", "patient": "抬上车", "raid": "我留下"}
const _BUSY: Dictionary[String, String] = {"boy": "“还没找到？他常去的就是伐木站那一带，路两边都看看。”", "patient": "“林婶在绿谷农场，往北走。”", "raid": ""}


func _cannot_take(id: String) -> String:
	if id == "patient" and (not state.build.is_home() or car.position.distance_to(JobSites.gate("toll")) > Jobs.CAR_NEAR):
		return "人抬不远，把车开到门口来"
	return ""


func take(id: String) -> void:
	_jobs().take(state, id)
	# 上回炸掉的油桶补回来。
	for cell in world.cells():
		for outfit in cell.plan.outfits:
			if outfit.flag == Jobs.flag(id):
				for spot in outfit.only_after:
					state.taken.erase(spot)
	world.refresh_landmarks()
	Sounds.play("open")


func put_down() -> void:
	_jobs().put_down(state)
	_after()
	said.emit("“那就先这样，明天再说。”")


func fail(title: String, why: String) -> void:
	_jobs().fail(state)
	_after()
	failed.emit(title, why)


func finish() -> void:
	var perk: String = Jobs.ALL[_jobs().now]["perk"]
	var got := _jobs().finish(state)
	_after()
	Sounds.play("win", -4.0)
	said.emit("拿到%s\n收费站往后%s" % [got, perk])


func _after() -> void:
	block.up = false
	raid.up = false
	mates.guest = ""
	_drop_boy()
	_open_gate()
	_foes.clear()
	world.refresh_landmarks()


## 林婶那儿：病人在车上，车也停过来了。返回 [话, 按钮]，没有是空的。
func at_lin() -> Array:
	if _jobs().now != "patient":
		return []
	if car.position.distance_to(WorldMap.LANDMARKS["lin"]) > Jobs.CAR_NEAR:
		return ["“病人在车上？把车开过来，我去抬。”", [["好", func() -> void: pass]]]
	var share := _jobs().pay_share()
	var text := "“一路没怎么颠着，伤口没裂。你车开得真稳。" if share == 1.0 else "“颠得够呛，伤口裂了一点，还好送得及时。" if share > 0.0 else "“你们是滚着来的吗？人还活着，算他命大。"
	return [text + "\n收费站的人托我好好谢你。这个垫子是我缝的，车里坐着软和。”", [["收下", finish]]]


## 人倒下了。
func player_fell() -> void:
	if raid.up:
		fail("他们回来了", "你倒下以后，他们砸开门抢了一通就走了，人都没事。明天门修好了再来，他们也折了一个人。")


func _on_car_broken() -> void:
	if _jobs().now == "patient":
		fail("路上的病人", "车趴窝了，病人被收费站的人抬了回去。他没有大碍，明天再送，路上的人也少了一个。")


# ---- 找少年 ----

func _search(delta: float) -> void:
	var perch := JobSites.points("boy", "perch")[0]
	var far := battle.focus().distance_to(perch.origin)
	if far > 90.0 or not world.is_loaded(WorldMap.index_at(perch.origin)):
		_drop_boy()
		_foes.clear()
		return
	if _boy == null:
		_boy = ActorModel.new("folk_boy")
		add_child(_boy)
		_boy.position = _on_ground(perch)
		_boy.rotation.y = perch.basis.get_euler().y + PI
		_boy_down = false
	_post_foes(far)
	if _boy_down:
		_boy.animate(delta, 0.0)
		return
	if _climb > 0.0:
		_climb -= delta
		var foot := _on_ground(JobSites.points("boy", "foot")[0])
		_boy.position = _boy.position.lerp(foot, minf(1.0, delta / maxf(_climb + delta, 0.01)))
		_boy.animate(delta, 1.0)
		if _climb <= 0.0:
			_boy.position = foot
			_boy_down = true
			said.emit("“你是来找我的？我以为没人会来了……”")
		return
	_boy.animate(delta, 0.0)
	if _jobs().down.size() >= Jobs.BOY_FOES.size():
		_climb = 1.4
		return
	_beat -= delta
	if _beat <= 0.0:
		_beat = Jobs.BOY_BEAT
		_boy.swing(0.7)
		if far < Jobs.BOY_HEARD:
			Sounds.play_at("clank", _boy.position + Vector3.UP * 0.8, 5.0, 0.03)


func _on_ground(pose: Transform3D) -> Vector3:
	return pose.origin + Vector3.UP * world.height(pose.origin)


## 底下围着的几只，打掉的记下来，不再补。人就在跟前时不凭空冒出来。
func _post_foes(far: float) -> void:
	var down := _jobs().down
	for i: int in _foes.keys():
		var foe: Variant = _foes[i]
		if is_instance_valid(foe) and (foe as Zombie).alive and foe in battle.foes:
			continue
		if is_instance_valid(foe) and not (foe as Zombie).alive and not i in down:
			down.append(i)
		_foes.erase(i)
	if far < 24.0 and not _foes.is_empty():
		return
	var spots := JobSites.points("boy", "foes")
	for i in Jobs.BOY_FOES.size():
		if not i in down and not _foes.has(i):
			_foes[i] = battle.post(Jobs.BOY_FOES[i], world.grid.way_out(spots[i].origin))


func near_boy(at: Vector3) -> bool:
	return _boy != null and _boy_down and _jobs().step == "look" and _boy.position.distance_to(at) < _TALK


## 他自己往车那边跑，不用领着。
func call_boy() -> void:
	_jobs().step = "ride"
	_boarding = 14.0
	_path_left = 0.0
	said.emit("“车在那边？我跑得快，车上等你！”")


func _board(delta: float) -> void:
	_boarding -= delta
	if _boy == null or car.distance_to(_boy.position) < 1.2 or not world.is_loaded(WorldMap.index_at(_boy.position)):
		_boarding = 0.0
		_drop_boy()
		return
	_path_left -= delta
	if _path_left <= 0.0:
		_path_left = 0.8
		_path = world.grid.path(_boy.position, car.position)
	var here := Vector2(_boy.position.x, _boy.position.z)
	while not _path.is_empty() and here.distance_to(_path[0]) < 0.4:
		_path.remove_at(0)
	if not _path.is_empty():
		var way := _path[0] - here
		here = here.move_toward(_path[0], _RUN * delta)
		_boy.position = Vector3(here.x, 0, here.y)
		_boy.position.y = world.height(_boy.position)
		_boy.rotation.y = lerp_angle(_boy.rotation.y, atan2(-way.x, -way.y), minf(1.0, delta * 9.0))
	_boy.animate(delta, _RUN)


func _drop_boy() -> void:
	if _boy != null:
		_boy.queue_free()
		_boy = null
	_boy_down = false
	_climb = 0.0


# ---- 守大门 ----

func _start_raid() -> void:
	if state.clock.is_night() or state.clock.hour >= Jobs.RAID_LATEST:
		said.emit("“今天太晚了，天黑前打不完。明天早点来说。”")
		return
	_jobs().step = "wait"
	_jobs().door = Jobs.DOOR
	_wait = Jobs.RAID_WAIT
	_second = Jobs.RAID_LONGEST
	_since = 0.0
	_shut_gate()


func _defend(delta: float) -> void:
	var jobs := _jobs()
	if battle.focus().distance_to(raid.center()) > _DESERT:
		fail("他们回来了", "你走以后，他们砸开门抢了一通就散了，人都没事。明天门修好了再来，他们也少了一个人。")
		return
	if _gate == null:
		_shut_gate()
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	_gate.position.x = raid.center().x + sin(_shake * 40.0) * 0.04 * _shake
	if jobs.step == "wait":
		_wait -= delta
		if _wait <= 0.0:
			jobs.step = "fight"
			Sounds.play_at("whistle", raid.center() + Vector3(4, 1, -50), 8.0)
			raid.send("first")
		return
	if jobs.door <= 0.0:
		fail("他们回来了", "门被砸开了。他们抢了一通就走，人都没事。明天门修好了再来，他们也折了一个人。")
		return
	if _second > 0.0:
		_second -= delta
		if raid.men.is_empty():
			_second = minf(_second, Jobs.RAID_REST)
		if _second <= 0.0:
			Sounds.play_at("whistle", raid.center() + Vector3(4, 1, 50), 8.0)
			raid.send("second")
	elif raid.men.is_empty():
		jobs.step = "won"
		Sounds.play("win", -4.0)


func _on_door_hit(at: Vector3) -> void:
	_shake = 1.0
	Sounds.play_at("bang2", at, 0.0, 0.12)
	effects.burst(at, Shapes.RUST, 4, 0.10)


## 两扇铁皮门关上，人和车都过不去。
func _shut_gate() -> void:
	if _gate != null:
		return
	var at := raid.center()
	at.y = world.height(at)
	var parts: Array = []
	for i in 8:
		parts.append([Vector3(0, 1.15, -2.62 + i * 0.75), Vector3(0.07, 2.2 + 0.12 * (i % 3), 0.72), [Shapes.RUST, Shapes.STEEL.darkened(0.2), Shapes.RUST.darkened(0.1)][i % 3]])
	for y: float in [0.6, 1.7]:
		parts.append([Vector3(-0.08, y, 0), Vector3(0.10, 0.14, 5.9), Shapes.DARK_WOOD])
	_gate = Shapes.model(parts)
	add_child(_gate)
	_gate.position = at
	_gate_body = StaticBody3D.new()
	add_child(_gate_body)
	Shapes.add_blocker(_gate_body, at + Vector3.UP * 1.2, Vector3(0.3, 2.4, 6.0))
	world.grid.block(_gate_area(), 1)
	Sounds.play_at("bang2", at, 2.0)


func _open_gate() -> void:
	if _gate == null:
		return
	world.grid.block(_gate_area(), -1)
	_gate.queue_free()
	_gate_body.queue_free()
	_gate = null
	_gate_body = null


func _gate_area() -> Rect2:
	return Rect2(raid.center().x - 0.15, raid.center().z - 3.0, 0.3, 6.0)
