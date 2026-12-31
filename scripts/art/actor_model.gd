class_name ActorModel
extends Node3D
## 人物，主角、同伴和丧尸共用。每人一张带骨骼的网格，在 assets/people，由 tools/art 的 people.py 和 crowd.py 捏出来。
## 动作来自 assets/people/moves.res，这里负责挑动作、混合和过渡。正面朝 -Z，原点在脚底。

## 挥一下的时候，在全程的哪一刻打中。伤害、声音和火花都等到这一刻。
const HIT_AT := 0.45

## 各个角色的样子，没写的按 _DEFAULT。
## models 是模型，有几个就随机挑一个；walk 是慢走和快走的动作，shift 是从慢走换到快走的速度；
## claws 是空手时怎么打；stoop 是驼背多少，tilt 是歪头多少；reach 是伸手时左右胳膊各往下垂多少；
## tuck 是胳膊往里收多少，胖子要撑开；halt 是急停的动作；carry 是拿着武器跑时右胳膊的动作；beast 是四条腿的。
## undead 是普通丧尸，动作自带歪斜和胳膊，见 _UNDEAD；grasp 是伸手的架势压过动作里的胳膊几成。
const LOOKS: Dictionary[String, Dictionary] = {
	"hero": {"models": ["hero"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.0, 3.2), "idle": "breathe", "halt": "halt", "claws": ["punch", "punch_b", "punch", "punch_c"], "tuck": 0.0},
	"lin": {"models": ["lin"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"can": {"models": ["can"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"baizhi": {"models": ["baizhi"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"folk_old": {"models": ["folk_old"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"folk_woman": {"models": ["folk_woman"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"folk_boy": {"models": ["folk_boy"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"xiaoman": {"models": ["xiaoman"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"dashan": {"models": ["dashan"], "whole": true, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"raider_blade": {"models": ["raider_blade"], "whole": true, "arms": "raid_machete", "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"raider_bow": {"models": ["raider_bow"], "whole": true, "arms": "raid_crossbow", "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0, "skills": {"reload": "reload"}},
	"raider_boss": {"models": ["raider_boss"], "whole": true, "arms": "raid_hammer", "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"raider_shield": {"models": ["raider_shield"], "whole": true, "arms": "raid_door", "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"raider_miner": {"models": ["raider_miner"], "whole": true, "claws": ["pound", "backhand"], "skills": {"pound": "pound", "backhand": "backhand"}, "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"raider_logger": {"models": ["raider_logger"], "whole": true, "arms": "raid_saw", "walk": ["stroll", "jog"], "shift": Vector2(1.5, 2.8), "idle": "breathe", "carry": "tote", "tuck": 0.0},
	"zombie_hero": {"models": ["zombie_hero"], "whole": true, "undead": true, "walk": ["z_walk", "z_sprint"], "shift": Vector2(1.4, 3.0), "claws": ["z_swipe", "z_swipe_m"], "grasp": 0.25, "reach": Vector2(0.30, 0.10)},
	"walker": {"models": ["walker", "walker_b"], "whole": true, "undead": true, "walk": ["z_walk", "z_chase"], "claws": ["z_grab", "z_swipe", "z_swipe_m"], "tilt": 0.10, "reach": Vector2(0.12, 0.34)},
	"worker": {"models": ["worker"], "whole": true, "undead": true, "walk": ["z_walk", "z_chase"], "claws": ["chop", "z_grab"], "tilt": -0.24, "grasp": 0.55, "reach": Vector2(1.60, 0.10)},
	"runner": {"models": ["runner"], "whole": true, "undead": true, "walk": ["z_chase", "z_sprint"], "shift": Vector2(1.4, 2.6), "claws": ["z_swipe", "z_swipe_m", "z_grab"], "grasp": 0.15, "reach": Vector2(0.55, 0.40)},
	"spitter": {"models": ["spitter"], "whole": true, "undead": true, "walk": ["z_walk", "z_chase"], "claws": ["z_swipe"], "stoop": 0.16, "grasp": 0.6, "reach": Vector2(1.90, 1.50)},
	"screamer": {"models": ["screamer"], "whole": true, "undead": true, "walk": ["z_walk", "z_chase"], "claws": ["z_grab"], "stoop": -0.10, "tilt": -0.26, "grasp": 0.2, "reach": Vector2(0.55, 0.95)},
	"bomber": {"models": ["bomber"], "whole": true, "undead": true, "walk": ["z_plod", "z_charge"], "claws": ["z_grab"], "stoop": -0.10, "tilt": 0.10, "grasp": 0.3, "reach": Vector2(0.60, 0.70)},
	"riot": {"models": ["riot"], "whole": true, "undead": true, "walk": ["z_plod", "z_charge"], "claws": ["chop", "z_swipe"], "grasp": 0.45, "reach": Vector2(0.45, 1.30)},
	"fat": {"models": ["fat"], "whole": true, "undead": true, "walk": ["z_plod", "z_charge"], "claws": ["z_grab", "z_swipe"], "stoop": -0.24, "grasp": 0.0, "tuck": -0.10},
	"brute": {"models": ["brute"], "whole": true, "undead": true, "walk": ["z_plod", "z_charge"], "claws": ["z_swipe", "z_swipe_m"], "stoop": 0.06, "grasp": 0.0, "tuck": -0.12},
	# 洗车房巢穴里的三种：洗车工、滚刷人、擦车工。
	"washer": {"models": ["washer"], "whole": true, "undead": true, "walk": ["z_walk", "z_chase"], "claws": ["chop", "z_grab"], "tilt": -0.16, "grasp": 0.55, "reach": Vector2(1.10, 0.20)},
	"scrubber": {"models": ["scrubber"], "whole": true, "undead": true, "walk": ["z_plod", "z_charge"], "claws": ["z_swipe", "z_swipe_m"], "stoop": 0.10, "grasp": 0.1, "tuck": -0.16},
	"wiper": {"models": ["wiper"], "whole": true, "undead": true, "walk": ["z_chase", "z_sprint"], "shift": Vector2(1.4, 2.6), "claws": ["z_swipe", "z_swipe_m"], "tilt": 0.12, "grasp": 0.15, "reach": Vector2(0.55, 0.40)},
	"wolf": {"models": ["wolf"], "walk": ["wolf_walk", "wolf_run"], "shift": Vector2(1.2, 2.6), "idle": "wolf_idle", "claws": ["wolf_bite"], "hits": ["wolf_hit"], "falls": ["wolf_die"], "beast": true},
	"captain": {"models": ["captain"], "walk": ["shamble", "stomp"], "claws": ["bash"], "stoop": 0.10, "tuck": 0.08, "reach": Vector2(0.55, 1.60)},
	"croaker": {"models": ["croaker"], "walk": ["shamble", "stomp"], "claws": ["slash", "claw"], "stoop": 0.22, "tilt": 0.08, "reach": Vector2(1.90, 1.50)},
	"alpha": {"models": ["alpha"], "walk": ["wolf_walk", "wolf_run"], "shift": Vector2(1.2, 2.6), "idle": "wolf_idle", "claws": ["wolf_bite"], "hits": ["wolf_hit"], "falls": ["wolf_die"], "beast": true},
	"oiler": {"models": ["oiler"], "walk": ["stomp", "stomp"], "claws": ["claw"], "stoop": 0.05, "tilt": 0.16, "reach": Vector2(0.90, 1.10), "tuck": 0.05},
	"foreman": {"models": ["foreman"], "walk": ["shamble", "stomp"], "claws": ["slash"], "stoop": 0.16, "tilt": -0.12, "reach": Vector2(0.60, 2.40), "tuck": 0.04},
	"mire_mother": {"models": ["mire_mother"], "whole": true, "walk": ["stroll", "stroll"], "idle": "breathe", "claws": ["reap"], "tuck": 0.0, "grasp": 0.0},
	"zero": {"models": ["zero"], "walk": ["stomp", "stomp"], "claws": ["slash", "claw"], "stoop": 0.14, "reach": Vector2(1.10, 1.00), "tuck": -0.14},
}
## 活人，夜里不用多勾那层冷光。
const _ALIVE: Array[String] = ["hero", "lin", "can", "xiaoman", "dashan", "baizhi", "folk_old", "folk_woman", "folk_boy", "raider_blade", "raider_bow", "raider_boss", "raider_shield", "raider_miner", "raider_logger"]
## 照新主角的身材重做过的人，材质用 hero.gdshader。
const _SOFT: Array[String] = ["hero", "zombie_hero", "lin", "can", "xiaoman", "dashan", "baizhi", "folk_old", "folk_woman", "folk_boy", "raider_blade", "raider_bow", "raider_boss", "raider_shield", "raider_miner", "raider_logger", "walker", "walker_b", "worker", "runner", "spitter", "screamer", "bomber", "riot", "fat", "brute", "washer", "scrubber", "wiper", "mire_mother"]
## 首领，招式和破损见 BossActs。
const BOSSES: Array[String] = ["captain", "croaker", "alpha", "oiler", "foreman", "zero", "mire_mother"]
const _DEFAULT := {
	"walk": ["walk", "run"], "shift": Vector2(1.5, 3.2), "idle": "idle", "claws": ["punch"], "hits": ["hit", "hit_b"], "falls": ["die", "die_b"],
	"stoop": 0.0, "tilt": 0.0, "reach": Vector2(0.12, 0.02), "tuck": 0.24, "halt": "", "carry": "", "beast": false,
	"undead": false, "whole": false, "grasp": 1.0, "skills": {}, "arms": "",
}
## 普通丧尸共用的。skills 是带名字的招式各用哪个动作，没列的按 claws 来。
const _UNDEAD := {
	"idle": "z_idle", "shift": Vector2(0.9, 1.5), "tuck": 0.0, "grasp": 0.3, "hits": ["z_hit", "z_hit_b"],
	"skills": {"leap": "z_pounce", "spit": "z_spit", "scream": "z_scream"},
}
## 防具的样子。models 在 assets/people，由 tools/art/gear.py 捏出来；slot 是穿在头上还是身上；off 是穿上以后要换下主角的哪几块。
const GEAR: Dictionary[String, Dictionary] = {
	"cloth_coat": {"slot": "body", "off": ["shirt", "fore", "vest", "tire", "sheet", "mask"]},
	"pot_helmet": {"slot": "head", "off": ["hair", "goggles"]},
	"tire_vest": {"slot": "body", "off": ["vest", "tire", "sheet", "mask"]},
	"weld_mask": {"slot": "head", "off": ["goggles"]},
	# 胸前挂的那只戴到脸上去了。
	"gas_mask": {"slot": "head", "off": ["goggles", "mask"]},
	"tin_plate": {"slot": "body", "off": ["vest", "tire", "sheet", "mask"]},
	"riot_helmet": {"slot": "head", "off": ["hair", "goggles"]},
	"riot_suit": {"slot": "body", "off": ["shirt", "fore", "vest", "tire", "sheet", "mask", "knee"]},
}
## 摆这么久的架势，就是砸地、炸开这类大招，两手举过头顶。
const _SLAM_SECONDS := 1.4
## 离镜头多远以后动作算得稀一点。
const _FAR := 13.0
const _VERY_FAR := 26.0

## 丧尸挨一下，从歪出去到站稳用多少秒。
const _KNOCK_SECONDS := 0.62
## 起步、停下时用多少秒过渡。
const _SWITCH := 0.20

## 每种武器怎么挥，几个动作轮着来。没列出来的和空手一样。
const _SWINGS: Dictionary[String, Array] = {
	"club": ["chop", "slash"], "mace": ["chop", "slash"], "baton": ["slash", "chop"], "machete": ["slash", "chop"],
	"axe": ["heavy", "slash"], "hammer": ["heavy"], "greatsword": ["reap", "heavy"], "scythe": ["reap"],
	"chainsaw": ["reap"], "spear": ["stab"], "staff": ["stab", "reap"],
}

## 工具：拿着打丧尸时怎么挥，左手扶在哪（在手里的坐标，+Z 是往前伸的方向）。按 tool_ 后面的名字找，先找全名再找前半截。
const _TOOLS: Dictionary[String, Dictionary] = {
	"axe": {"swings": ["heavy", "slash"], "grip": Vector3(0, 0, -0.17)},
	"axe_3": {"swings": ["reap"], "grip": Vector3(0, 0.145, 0.32)},
	"pick": {"swings": ["heavy"], "grip": Vector3(0, 0, -0.18)},
	"pick_3": {"swings": ["stab"], "grip": Vector3(0.16, -0.02, 0.32)},
	"crowbar": {"swings": ["chop", "slash"], "grip": Vector3(0, 0, -0.16)},
	"wrench": {"swings": ["chop", "slash"], "grip": Vector3(0, 0, -0.14)},
	"cutter": {"swings": ["reap"], "grip": Vector3(0, 0.145, 0.32)},
}
## 干活的动作，一下接一下时首尾相连。左手会扶到工具上。
const _LABOUR: Array[String] = ["chop_tree", "mine", "pry", "grind"]

const _HIPS := 0
const _SPINE := 1
const _CHEST := 2
const _HEAD := 3
const _ARM: Array[int] = [4, 10]
const _FORE: Array[int] = [5, 11]
const _HAND: Array[int] = [6, 12]
const _LEG: Array[int] = [7, 13]
const _BONES := 16
## 主角的骨架细得多：腰分两节，有脖子、锁骨、脚趾和手指，排在那 16 根后面。
## 后面写的是跟着哪根走：只放上半身动作时，锁骨、手指跟着胳膊，脖子跟着头。
const _FINE: Dictionary[String, int] = {
	"waist": 1, "neck": 3, "clav_L": 4, "clav_R": 10, "toe_L": 9, "toe_R": 15,
	"thumb1_L": 6, "thumb2_L": 6, "thumb3_L": 6, "index1_L": 6, "index2_L": 6, "index3_L": 6, "grip1_L": 6, "grip2_L": 6, "grip3_L": 6,
	"thumb1_R": 12, "thumb2_R": 12, "thumb3_R": 12, "index1_R": 12, "index2_R": 12, "index3_R": 12, "grip1_R": 12, "grip2_R": 12, "grip3_R": 12,
}
## 大家共用的动作是照胯高 0.565 米的人做的，腿长的人胯挪得多、步子大。
const _HIPS_HIGH := 0.565
## 一只胳膊自然垂下的方向，人的左边。骨骼摆正时胳膊就朝这儿。
const _DOWN := Vector3(-0.6157, -0.7880, 0)

## 武器是照 1.7 米的人做的，拿在手里缩一点。
const _WEAPON_SCALE := 0.86

## SIT 坐着握方向盘，LIE 躺平；下面几个给伙伴用：REST 坐着歇，COOK 站在灶台前翻锅，HAUL 肩上扛着一根木头走，
## PINNED 坐在地上、两腿往前伸，隔一会儿使劲推一下压在腿上的东西。
## 掠夺者的：STOP 伸手拦人，BLOCK 举着家伙挡，COVER 蹲在掩体后（lean 是往哪边探身），WHISTLE 吹哨，SURRENDER 举手投降，FLEE 逃跑。GRIND 站在桌边捣药，左手托着石臼。
enum Pose { NORMAL, REACH, AIM, SIT, LIE, REST, COOK, HAUL, PINNED, STOP, BLOCK, COVER, WHISTLE, SURRENDER, FLEE, GRIND, WAVE, DOZE, HUDDLE }
const _CHORES: Array[Pose] = [Pose.REST, Pose.COOK, Pose.HAUL, Pose.PINNED, Pose.STOP, Pose.BLOCK, Pose.COVER, Pose.WHISTLE, Pose.SURRENDER, Pose.FLEE, Pose.GRIND, Pose.WAVE, Pose.DOZE, Pose.HUDDLE]

var pose := Pose.NORMAL
## COVER 时往哪边探身：-1 左，1 右，0 缩回去。探出去就端起弩瞄准。慢慢变才不会一下子跳过去。
var lean := 0.0
var _posed := Pose.NORMAL
## 扛着的木头或手里的锅铲，摆那几种架势时才有。
var _prop: MeshInstance3D
var _prop_for := Pose.NORMAL
var _fist := Vector3.ZERO ## 招手时上一帧拳头在哪，头巾往反方向飘
var _drag := Vector2.ZERO ## 头巾上下两截各歪了多少
## 手里的东西挂在这里，自身 +Z 是武器前方。
var hand := Node3D.new()

var _skeleton := Skeleton3D.new()
var _mesh := MeshInstance3D.new()
## 穿着的防具，和身体用同一副骨架。
var _gear: Array[MeshInstance3D] = []
var _worn: Array[String] = []
var _hips_rest := Vector3.ZERO
## 会动的骨头有几根，每根跟着 16 根里的哪根走。
var _count := _BONES
var _homes := PackedInt32Array()
var _turns: Array[Quaternion] = []
var _hips := Vector3.ZERO

var _look: Dictionary = _DEFAULT
var _armed := false
var _speed := 0.0
var _stride := 0.0
var _clock := randf() * 5.0
var _raised := 0.0 ## 举枪或伸手举到几成
var _swings: Array = _DEFAULT["claws"]
var _swing: Dictionary = {}
var _swing_index := 0
var _swing_left := 0.0
var _toil := 0.0 ## 干活的姿势摆到几成，连着干时一直是 1
var _tool: Dictionary = {} ## 手里拿的是工具时，_TOOLS 里的那一条
var _swing_total := 1.0
var _flinch := 1.0
var _flinch_clip := "hit"
## 最后一次挨的打往哪边、多重，世界里的方向。
var _blow := Vector3.ZERO
var _knock := Vector3.ZERO ## 被打得往哪边歪，长度 1 是最重
var _knocked := 1.0 ## 歪到第几成时间，1 是完了
var _reeling := false
var _reel := "z_reel"
var _facing := 0.0
var _tilt := 0.0
var _flash := 0.0
## 一直罩着的颜色，精英丧尸用。
var _aura: ShaderMaterial
## 离得远，攒着还没算的时间和还要跳过几次。
var _late := 0.0
var _skip := randi() % 4
## 丧尸跑的成分有多少，慢慢变；负数是还没算过。
var _running := -1.0
## 主角才有的惯性，别人是空的。
var _sway: BodySway
var _kicked := true
## 首领才有的招式，别人是空的。
var _boss: BossActs
## 主角的技能，变成丧尸时不用。
var _skills: HeroSkills
## 盾牌手顶着的门，别人是空的。
var _shield: ShieldActs
## 肩上扛着的尸体，没扛是空的。
var _load: CorpseLoad
## 甩手放下的动作还剩几秒。
var _unload := 0.0
## 急停的动作演到第几秒，负数是没在急停。
var _halting := -1.0
var _falling: Tween
var _halt_weight := 0.0
## 换动作的那一刻身体停在什么姿势，接下来从这个姿势慢慢过渡到新动作，不会一帧就跳过去。
var _held: Array[Quaternion] = []
var _held_hips := Vector3.ZERO
var _held_for := 1.0
var _moving := false

static var _moves: Dictionary[String, Dictionary] = {}
## 主角那份动作文件里有哪些动作。
static var _own: Dictionary[String, bool] = {}
static var _skins: Dictionary[String, Skin] = {}
static var _paints: Dictionary[String, ShaderMaterial] = {}
static var _edge := Vector3.ZERO
static var _sunlit := 1.0
static var _night := 0.0
## 换下几块以后的网格，按谁换下了哪几块存着。
static var _bare: Dictionary[String, ArrayMesh] = {}
static var _flash_material: ShaderMaterial


func _init(look := "hero") -> void:
	add_child(_skeleton)
	_skeleton.add_child(_mesh)
	_skeleton.add_child(hand)
	set_look(look)
	Shapes.add_blob_shadow(self, 0.36 if not _look["beast"] else 0.5)


func _ready() -> void:
	animate(0.0, 0.0)


func set_look(look: String) -> void:
	_look = _DEFAULT.merged(LOOKS[look], true)
	if _look["undead"]:
		_look = _DEFAULT.merged(_UNDEAD, true).merged(LOOKS[look], true)
		# 一半左右相反，起步的先后也错开，一群站在一起才不会像一个模子里出来的。
		_stride = randf()
		_swing_index = randi() % 3
		if randi() % 2 == 0:
			_look["idle"] = "z_idle_m"
			_look["walk"] = _look["walk"].map(func(title: String) -> String: return title + "_m")
			_look["tilt"] = -_look["tilt"]
	if not _armed:
		_swings = _look["claws"]
	# 新样子不一定有急停的动作，停到一半的别带过来。
	_halting = -1.0
	_halt_weight = 0.0
	var models: Array = _look["models"]
	var title: String = models[randi() % models.size()]
	var mesh: ArrayMesh = load("res://assets/people/%s.res" % title)
	_set_bones(mesh.get_meta("bones"))
	if not _skins.has(title):
		_skins[title] = _skeleton.create_skin_from_rest_transforms()
	_mesh.mesh = mesh
	_mesh.skin = _skins[title]
	_mesh.skeleton = NodePath("..")
	_mesh.material_override = _paint(title)
	_dress()
	if _look["arms"] != "":
		take_arms()
	if title == "hero" and _skills == null:
		_skills = HeroSkills.new()
	elif title != "hero" and _skills != null:
		rage(0.0)
		_skills.stop()
	if title == "hero" and _sway == null:
		_sway = BodySway.new(_skeleton)
	elif _sway != null:
		_sway.rest()
	_boss = BossActs.new(title) if title in BOSSES else null
	if _boss != null:
		# 一次只有一只，材质自己拿一份，亮度和伤口才能单独变。
		var paint: ShaderMaterial = _paint(title).duplicate()
		paint.shader = preload("res://scripts/shaders/boss_soft.gdshader") if title in _SOFT else preload("res://scripts/shaders/boss.gdshader")
		_paints["boss"] = paint
		_mesh.material_override = paint
		hurt(0)


static func _paint(title: String) -> ShaderMaterial:
	if not _paints.has(title):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/shaders/hero.gdshader") if title in _SOFT else preload("res://scripts/shaders/person.gdshader")
		if title == "hero":
			paint.shader = preload("res://scripts/shaders/hero_rage.gdshader")
			paint.set_shader_parameter("veins", preload("res://assets/people/hero_veins.png"))
		paint.set_shader_parameter("look", load("res://assets/people/%s.png" % title))
		_paints[title] = paint
		_light(title)
	return _paints[title]


## 人物轮廓上的天光，SkyLight 换天色时改。night 是天黑到几成，天黑时丧尸比活人更亮一圈，草丛里才认得出。
static func show_light(edge: Color, night := 0.0) -> void:
	_edge = Vector3(edge.r, edge.g, edge.b)
	_night = night
	for title in _paints:
		_light(title)


## 日头和天光照得到几成。人在窗户糊死的黑屋子里时 SkyLight 调低它，不然丧尸在暗处自己发亮；手电照常。每帧叫也不费事。
static func show_sun(share: float) -> void:
	if is_equal_approx(share, _sunlit):
		return
	_sunlit = share
	for title in _paints:
		_light(title)


static func _light(title: String) -> void:
	_paints[title].set_shader_parameter("edge", _edge * _sunlit)
	_paints[title].set_shader_parameter("sunlit", _sunlit)
	_paints[title].set_shader_parameter("moon", 0.0 if title in _ALIVE or title.begins_with("gear_") else _night)


## 穿上防具，编号和 scripts/core/gear.gd 的 Gear.ARMOR 一致，空的就是不穿。只有主角的身材合适，变成丧尸时先收起来，变回来还穿着。
func wear(head: String, body: String) -> void:
	_worn.assign([head, body].filter(func(id: String) -> bool: return id != ""))
	_dress()


func _dress() -> void:
	for piece in _gear:
		piece.queue_free()
	_gear.clear()
	if _look["models"] != ["hero"]:
		return
	var off: Array[String] = []
	for id in _worn:
		off.append_array(GEAR[id]["off"])
		var piece := gear_mesh(id)
		piece.skin = _mesh.skin
		piece.material_overlay = _mesh.material_overlay
		_skeleton.add_child(piece)
		piece.skeleton = NodePath("..")
		_gear.append(piece)
	_mesh.mesh = _without("hero", off)


## 单独一件防具，不带骨架就是摆正的样子，图标和掉在地上的都用它。
static func gear_mesh(id: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var title := "gear_" + id
	piece.mesh = load("res://assets/people/%s.res" % title)
	piece.material_override = _paint(title)
	return piece


## 拍头像用的原样，不带骨架。首领是刚遇到时的样子，手里的大件不算，免得挡脸、把取景框撑歪。
static func portrait(look: String) -> MeshInstance3D:
	var title: String = LOOKS[look]["models"][0]
	var person := MeshInstance3D.new()
	person.material_override = _paint(title)
	person.mesh = load("res://assets/people/%s.res" % title)
	if title in BOSSES:
		var off := BossActs.new(title).hidden()
		off.append_array(["grip", "shield_0", "shield_1", "shield_2", "beam", "whip"])
		# 重新归整一遍，去掉的那几块才不会还占着外框。
		var tidy := SurfaceTool.new()
		tidy.create_from(_without(title, off), 0)
		tidy.deindex()
		tidy.index()
		person.mesh = tidy.commit()
	return person


## 去掉几块以后的网格。防具盖住的地方不画，才不会穿出来；首领掉了的东西也这样藏。
static func _without(title: String, off: Array[String]) -> ArrayMesh:
	var whole: ArrayMesh = load("res://assets/people/%s.res" % title)
	if off.is_empty():
		return whole
	off.sort()
	var key := title + ":" + ",".join(off)
	if not _bare.has(key):
		var lumps: Dictionary = whole.get_meta("parts")
		var corners := PackedInt32Array()
		for lump: String in lumps:
			if lump not in off:
				corners.append_array(lumps[lump])
		var arrays := whole.surface_get_arrays(0)
		arrays[Mesh.ARRAY_INDEX] = corners
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_bare[key] = result
	return _bare[key]


## 骨头都是那 16 根，胖子的肩宽、狼的腿长不一样，换样子时重新摆。
func _set_bones(bones: Array) -> void:
	var places: Dictionary[String, Vector3] = {"": Vector3.ZERO}
	for bone: Array in bones:
		if _skeleton.find_bone(bone[0]) < 0:
			_skeleton.add_bone(bone[0])
		places[bone[0]] = Vector3(bone[2], bone[3], bone[4])
	_homes.clear()
	for bone: Array in bones:
		var i := _skeleton.find_bone(bone[0])
		_skeleton.set_bone_parent(i, _skeleton.find_bone(bone[1]) if bone[1] != "" else -1)
		var at := places[bone[0]] - places[bone[1]]
		_skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
		_skeleton.set_bone_pose_position(i, at)
		if i < _BONES:
			_homes.append(i)
		elif _FINE.has(bone[0]):
			_homes.append(_FINE[bone[0]])
	_count = _homes.size()
	_turns.resize(_count)
	_held.clear()
	_hips_rest = _skeleton.get_bone_rest(_HIPS).origin


## 一直发光，精英丧尸用。
func set_aura(color: Color) -> void:
	_aura = _rim(color, 0.0)
	_set_overlay(null)


func hold(weapon: Weapon) -> void:
	for child in hand.get_children():
		child.queue_free()
	_swings = _look["claws"]
	_armed = false
	_tool = {}
	if weapon != null and not weapon.is_empty():
		hand.add_child(WeaponModels.build(weapon))
		_swings = _SWINGS.get(weapon.kind(), _look["claws"])
		_armed = true


## 手里换成干活的工具，title 是模型名，如 tool_axe_1。传空文字就是空手，要拿回武器调 hold。
func hold_tool(title: String) -> void:
	hold(null)
	if title == "":
		return
	hand.add_child(Shapes.add_mesh(null, Shapes.merge([Sculpts.part(title)], false)))
	var kind := title.trim_prefix("tool_")
	_tool = _TOOLS[kind if _TOOLS.has(kind) else kind.get_slice("_", 0)]
	_swings = _tool["swings"]
	_armed = true


## 掠夺者拿起自己那件家伙。
func take_arms() -> void:
	hold(null)
	hand.add_child(Shapes.add_mesh(null, Sculpts.mesh(_look["arms"])))
	_tool = RaiderActs.ARMS[_look["arms"]]
	_swings = _tool["swings"]
	_armed = true
	_shield = ShieldActs.new() if _look["arms"] == ShieldActs.DOOR else null


## 盾牌手的门被打歪，前面露空这么多秒。
func stagger_shield(seconds: float) -> void:
	if _shield != null:
		_shield.stagger(seconds)
		_swing_left = 0.0
		_skip = 0


## 门歪开几成：0 正面挡死，1 全露着。没有盾的人一直是 1。
func shield_open() -> float:
	return _shield.open if _shield != null else 1.0


## 手里的家伙掉在地上，投降时先调它再换成 Pose.SURRENDER。
func drop_arms() -> void:
	RaiderActs.drop(self)
	_shield = null
	_tool = {}
	_swings = _look["claws"]
	_armed = false


## 脚踩着地没有。跳起来以后每帧报 false，落地报 true，腾空和落地的动作自己会接上。不报就一直算踩着。
func stand(on_ground: bool) -> void:
	if _sway != null:
		_sway.grounded = on_ground


## 主角放技能，title 是 dash、stomp、brace，时间见 HeroSkills。way 是世界里往哪冲，只有 dash 用；人朝哪边不会变。正在挥的那一下会断掉。
func cast(title: String, way := Vector3.ZERO) -> void:
	if _skills == null or _look["models"][0] != "hero":
		return
	_skills.start(self, title, way)
	_swing_left = 0.0
	_skip = 0


## 硬撑时眼睛和血管亮多少，0 到 1，每帧给也行。
func rage(amount: float) -> void:
	if _skills != null:
		_skills.rage(self, _paint("hero"), amount)


## 按动作本来的快慢放一个动作，上半身和腿各占几成。
func play_split(title: String, time: float, weight: float, legs: float) -> void:
	_play(title, time, legs, _HIPS, _SPINE)
	_play(title, time, weight, _SPINE, _LEG[0])
	_play(title, time, legs, _LEG[0], _ARM[1])
	_play(title, time, weight, _ARM[1], _LEG[1])
	_play(title, time, legs, _LEG[1], _BONES)


## 首领出招。摆满 windup 秒的那一刻正好打中，之后自己收招；空字符串是马上收。别的角色调用没有效果，下面三个也一样。
func act(title: String, windup := 1.0) -> void:
	if _boss != null:
		_boss.start(title, windup)
		_swing_left = 0.0
		_skip = 0


## 首领晕倒，露出破绽。0 是提前醒。
func stun(seconds: float) -> void:
	if _boss != null:
		_boss.daze(seconds)
		_swing_left = 0.0
		_skip = 0


## 首领破损到哪一档：0 完好，1 是血剩三分之二，2 是剩三分之一。
func hurt(stage: int) -> void:
	if _boss != null:
		_boss.stage = clampi(stage, 0, 2)
		_undress_boss()


## 首领身上发光的地方有多亮，负数是交还给招式自己变。
func glow(amount: float) -> void:
	if _boss != null:
		_boss.ask_glow(amount)


## 首领身上要害在世界里的位置：mouth 是喉囊，back 是背后的气罐，shield 是盾。
func anchor(title: String) -> Vector3:
	return _skeleton.global_transform * (_boss.anchor(_skeleton, title) if _boss != null else _skeleton.get_bone_global_pose(_CHEST).origin)


## 首领挡住镜头时变稀，1 是完整的。
func thin(solid: float) -> void:
	(_mesh.material_override as ShaderMaterial).set_shader_parameter("solid", solid)


func _undress_boss() -> void:
	_mesh.mesh = _without(_look["models"][0], _boss.hidden())


func _paint_boss(bright: float, wounds: float) -> void:
	var paint: ShaderMaterial = _mesh.material_override
	paint.set_shader_parameter("glow", bright)
	paint.set_shader_parameter("hurt", wounds)


## 把一具尸体扛上肩，CorpseLoad.LIFT_SECONDS 秒扛稳。人要先走到旁边、朝着它。
## body 是倒在地上的那个 ActorModel，扛着的时候位置由这里摆，别的地方别动它；手里的武器自己收起来。
func take_up(body: ActorModel) -> void:
	_load = CorpseLoad.new(body)
	_hold_pose()


func is_loaded() -> bool:
	return _load != null


## 立刻脱手，尸体顺着肩膀滑下来摔在脚边。返回放下的那具，它的节点就站在扛的人脚下。
func put_down() -> ActorModel:
	if _load == null:
		return null
	var body := _load.body if is_instance_valid(_load.body) else null
	var tossed := _load.gone
	_load = null
	_hold_pose()
	_unload = _clip("unload")["seconds"]
	if body == null or tossed:
		return null
	# 落在右前方，不压着自己的脚。
	body.collapse(global_basis.orthonormalized() * Vector3(1.1, -0.4, -0.5))
	return body


## 丢进榨油口，mouth 是口子正中的世界坐标。整个动作 CorpseLoad.TOSS_SECONDS 秒，完了 is_loaded() 变回 false，尸体藏起来，由外面收走。
func toss_into(mouth: Vector3) -> void:
	if _load != null and _load.stage == CorpseLoad.Stage.CARRY:
		_load.toss(mouth)


func skeleton() -> Skeleton3D:
	return _skeleton


func shape() -> ArrayMesh:
	return _mesh.mesh


func is_beast() -> bool:
	return _look["beast"]


## 尸体躺在哪儿：胯骨底下的那点，世界坐标。摔出去以后和节点的位置不是一回事，提示和距离都按这个算。
func body_spot() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_HIPS).origin


## 直接摆成趴着的尸体，读档用。kind 挑一种趴法，normal 是脚下的坡。
func lie_down(kind := 0, normal := Vector3.UP) -> void:
	calm()
	CorpseLoad.lay(self, kind, normal)


## 停掉身上还没演完的倒地。
func calm() -> void:
	set_process(false)
	_set_overlay(null)
	if _falling != null and _falling.is_valid():
		_falling.kill()
	for child in get_children():
		if child is Ragdoll:
			child.queue_free()


## 从现在的姿势软下去，摔稳了就一直躺着。
func collapse(speed := Vector3.ZERO) -> void:
	calm()
	if not _look["beast"] and Ragdoll.fits(_skeleton):
		add_child(Ragdoll.new(_skeleton, speed, Vector3.ZERO))
		return
	# 狼和挤不进物理名额的，直接滑到趴着的姿势。
	var from: Array[Quaternion] = []
	for i in _skeleton.get_bone_count():
		from.append(_skeleton.get_bone_pose_rotation(i))
	var at := _skeleton.get_bone_pose_position(_HIPS)
	CorpseLoad.lay(self, randi() % 3, _ground())
	var to: Array[Quaternion] = []
	for i in from.size():
		to.append(_skeleton.get_bone_pose_rotation(i))
	var down := _skeleton.get_bone_pose_position(_HIPS)
	down += Vector3(at.x, 0, at.z) - Vector3(down.x, 0, down.z) + global_basis.inverse() * Vector3(speed.x, 0, speed.z) * 0.35
	var settle := func(t: float) -> void:
		var spot := at.lerp(down, t)
		spot.y = lerpf(at.y, down.y, t * t)
		_skeleton.set_bone_pose_position(_HIPS, spot)
		for i in from.size():
			_skeleton.set_bone_pose_rotation(i, from[i].slerp(to[i], smoothstep(0.0, 1.0, t)))
	settle.call(0.0)
	_falling = create_tween()
	_falling.tween_method(settle, 0.0, 1.0, 0.45)


## 脚下的坡，探不到就当平地。
func _ground() -> Vector3:
	var from := global_position + Vector3.UP * 0.6
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1))
	return hit["normal"] if not hit.is_empty() else Vector3.UP


## 一只手够到世界里的 at，骨头都摆好以后才能用。side 0 是左手。
func reach(side: int, at: Vector3, weight: float) -> void:
	var bone := _ARM[side]
	var upper := _skeleton.get_bone_rest(bone + 1).origin.length()
	var fore := _skeleton.get_bone_rest(bone + 2).origin.length()
	var to := _skeleton.global_transform.affine_inverse() * at - _skeleton.get_bone_global_pose(bone).origin
	var far := clampf(to.length() - 0.07, 0.12, (upper + fore) * 0.985)
	var way := to.normalized()
	var along := (upper * upper - fore * fore + far * far) / (2.0 * far)
	var pole := Vector3(-0.8 if side == 0 else 0.8, -1.0, 0.25)
	pole = (pole - way * pole.dot(way)).normalized()
	var elbow := way * along + pole * sqrt(maxf(upper * upper - along * along, 0.0))
	for part: Array in [[bone, _skeleton.get_bone_parent(bone), elbow.normalized()], [bone + 1, bone, (way * far - elbow).normalized()]]:
		var now := _skeleton.get_bone_global_pose(part[0]).basis.get_rotation_quaternion()
		var rest := _skeleton.get_bone_rest(int(part[0]) + 1).origin.normalized()
		var turned := Quaternion((now * rest).normalized(), part[2]) * now
		var local := _skeleton.get_bone_global_pose(part[1]).basis.get_rotation_quaternion().inverse() * turned
		_skeleton.set_bone_pose_rotation(part[0], _skeleton.get_bone_pose_rotation(part[0]).slerp(local, weight))


## speed 是移动速度，步子快慢跟着它变。
func animate(delta: float, speed: float) -> void:
	_late += delta
	if _skip > 0:
		_skip -= 1
		_fade_flash(delta)
		return
	_skip = _rest_frames()
	delta = _late
	_late = 0.0
	_clock += delta
	if _look["halt"] != "":
		_brake(speed)
	# 起步和停下都有个过程，不会一帧就换姿势。
	_speed = lerpf(_speed, speed, 1.0 - exp(-delta * 11.0))
	var lively: bool = _sway != null and _look["models"][0] == "hero" and is_inside_tree() and is_visible_in_tree() and not pose in [Pose.SIT, Pose.LIE] and not pose in _CHORES
	if lively:
		_sway.watch(self, delta)
		if _skills.is_dashing():
			_sway.hush()
	elif _sway != null:
		_sway.rest()
		_skills.stop()
	_walk(delta)
	if pose != _posed:
		# 换架势也要有个过程。
		if pose in _CHORES or _posed in _CHORES:
			_hold_pose()
		_posed = pose
	if pose in _CHORES:
		_do_chore()
	if not lively:
		_ease_pose(delta)
	else:
		_leap()
		_ease_pose(delta)
	_raise(delta)
	if pose == Pose.COVER:
		RaiderActs.lean_out(self)
	if _shield != null:
		_shield.guard(self, delta)
	if _load != null:
		_shoulder()
	elif _unload > 0.0:
		_unload = maxf(_unload - delta, 0.0)
		var fall: float = _clip("unload")["seconds"]
		_play("unload", fall - _unload, smoothstep(0.0, 0.2, _unload / fall), _HIPS if _speed < 0.4 else _SPINE)
	_strike(delta)
	if _tool.has("muzzle"):
		RaiderActs.lower_arms(self)
	if _boss != null:
		_boss.play(self, delta)
	if lively:
		_skills.pant(_turns, _clock)
		_skills.play(self, delta, smoothstep(0.3, 1.4, _speed))
	_react(delta)
	if lively:
		_hips = _sway.bend(self, _turns, _hips, _busy(), delta)
	for i in _count:
		_skeleton.set_bone_pose_rotation(i, _turns[i])
	_skeleton.set_bone_pose_position(_HIPS, _hips_rest + _hips)
	if lively:
		_sway.dangle(delta)
	if _boss != null:
		_boss.carry(self)
	if _load != null and (not _load.follow(self, delta) or _load.is_done()):
		_load = null
		_hold_pose()
	_place_prop(delta)
	_place_hand()
	if _look["arms"] != "" and _tool.has("grip") and not pose in RaiderActs.FREE_HAND:
		if not _swing.get("name", "") == "h_reload" or _swing_left <= 0.0:
			_reach_tool(1.0)
	elif pose == Pose.WHISTLE:
		RaiderActs.blow(self)
	elif _toil > 0.0 and not _tool.is_empty():
		_reach_tool(smoothstep(0.0, 1.0, _toil))
	_fade_flash(delta)


## 远处的动作隔几帧才算一次，近看不出来。丧尸一来几十只，这样省一大半。
func _rest_frames() -> int:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return 0
	var away := camera.global_position.distance_squared_to(global_position)
	if away < _FAR * _FAR:
		return 0
	if away > _VERY_FAR * _VERY_FAR or camera.is_position_behind(global_position):
		return 3
	return 1


## 站、走、跑按速度混在一起。走和跑都从左脚最靠前开始，脚步对得上。
func _walk(delta: float) -> void:
	if pose in [Pose.DOZE, Pose.HUDDLE]:
		# 巢穴里睡着的丧尸，站着打盹或蹲在墙根。
		_play("doze" if pose == Pose.DOZE else "huddle", _clock)
		return
	if pose in [Pose.SIT, Pose.LIE, Pose.REST]:
		_play("idle" if pose == Pose.LIE else "sit", _clock)
		# 座位的高低是照共用的胯高定的。
		_hips = Vector3(0, _HIPS_HIGH - _hips_rest.y, 0.0 if pose == Pose.LIE else -0.09)
		if pose == Pose.SIT and not _look["whole"]:
			_reach_arms(1.0, 0.55, 0.45, 0.10)
		return
	var trudge := "" if _load == null else "carry_big" if _load.heavy else "carry"
	var walk := _clip(_look["walk"][0] if trudge == "" else trudge + "_walk")
	var run := _clip(_look["walk"][1] if trudge == "" else trudge + "_walk")
	var shift: Vector2 = _look["shift"]
	var moving := smoothstep(0.05, 0.7, _speed)
	var running := smoothstep(shift.x, shift.y, _speed)
	if _look["undead"]:
		# 丧尸忽然停下时速度掉得快，走和跑的腿差得多，一帧就换过去膝盖会跳一下。
		_running = running if _running < 0.0 else move_toward(_running, running, delta * 8.0)
		running = _running
	var length := lerpf(walk["pace"] * walk["seconds"] * _legs(walk), run["pace"] * run["seconds"] * _legs(run), running)
	# 大个子一步迈得远，步子就慢。
	var size := scale.y * (get_parent() as Node3D).scale.y if _look["undead"] and get_parent() is Node3D else 1.0
	_stride = fposmod(_stride + delta * _speed / (length * size), 1.0)
	if moving < 1.0:
		_play(trudge if trudge != "" else _tool.get("stance", "two") if _armed else _look["idle"], _clock)
	if moving > 0.0:
		if running < 1.0:
			_play(walk["name"], _stride * walk["seconds"], moving)
		if running > 0.0:
			_play(run["name"], _stride * run["seconds"], running if moving >= 1.0 else moving * running)
			if _armed and _look["carry"] != "" and trudge == "":
				_play(_look["carry"], _stride * run["seconds"], moving * running, _ARM[1], _LEG[1])
	if _halting >= 0.0:
		_halting += delta
	var stopping: bool = _halting >= 0.0 and _halting < _clip("halt")["seconds"]
	_halt_weight = move_toward(_halt_weight, 1.0 if stopping else 0.0, delta / (0.07 if stopping else 0.16))
	if _halt_weight > 0.0:
		_play(_look["halt"], maxf(_halting, 0.0), smoothstep(0.0, 1.0, _halt_weight))
	if not _look["beast"]:
		# 搬来的动作是给宽肩膀的人做的，胳膊往里收一点。主角自己的动作不用收，拿着武器站着的除外。
		var tuck: float = _look["tuck"] * (1.0 - 0.5 * running)
		if _look["halt"] != "" and _armed:
			tuck = 0.24 * (1.0 - moving) * (1.0 - _halt_weight)
		for i in 2:
			_turns[_ARM[i]] = Quaternion(Vector3.BACK, tuck if i == 0 else -tuck) * _turns[_ARM[i]]
		var stoop: float = _look["stoop"]
		if stoop != 0.0:
			_turns[_SPINE] *= Quaternion(Vector3.RIGHT, -stoop * 0.6)
			_turns[_CHEST] *= Quaternion(Vector3.RIGHT, -stoop * 0.6)
			_turns[_HEAD] *= Quaternion(Vector3.RIGHT, stoop * 0.9)
		if _look["tilt"] != 0.0:
			_turns[_HEAD] *= Quaternion(Vector3.BACK, _look["tilt"])
	# 转弯的时候身子往里倒一点。
	var turned := angle_difference(_facing, rotation.y) / maxf(delta, 0.001)
	_facing = rotation.y
	_tilt = lerpf(_tilt, clampf(turned * _speed * 0.008, -0.20, 0.20), 1.0 - exp(-delta * 7.0))
	_turns[_HIPS] = Quaternion(Vector3.BACK, _tilt) * _turns[_HIPS]
	_turns[_HEAD] = Quaternion(Vector3.BACK, -_tilt * 0.6) * _turns[_HEAD]


## 扛着尸体的几段动作，盖在站和走的上面。
func _shoulder() -> void:
	var big := "_big" if _load.heavy else ""
	match _load.stage:
		CorpseLoad.Stage.LIFT:
			_play("lift" + big, _load.age())
		CorpseLoad.Stage.TOSS:
			_play("toss" + big, _load.age())
	_ease_pose(0.0)


## 从现在的姿势开始往新动作过渡。
func _hold_pose() -> void:
	_held = _turns.duplicate()
	_held_hips = _hips
	_held_for = 0.0


func _ease_pose(delta: float) -> void:
	if _held_for >= _SWITCH:
		return
	_held_for += delta
	var weight := 1.0 - smoothstep(0.0, _SWITCH, _held_for)
	for i in _held.size():
		_turns[i] = _turns[i].slerp(_held[i], weight)
	_hips = _hips.lerp(_held_hips, weight)


## 跑着突然停下要刹一脚；刚起步从蹬地的那一刻开始迈。
func _brake(speed: float) -> void:
	if (speed > 0.3) != _moving:
		_moving = not _moving
		_hold_pose()
	if speed < 0.3 and _speed > 2.6 and _halting < 0.0:
		_halting = 0.0
	elif speed > 0.3:
		_halting = -1.0
		if _speed < 0.05:
			_stride = 0.14


## 腾空和落地。跑着落地时腿接着跑，只有站着落地才整个人蹲一下。
func _leap() -> void:
	if _sway.air > 0.0:
		var up := _clip("leap")
		_play("leap", lerpf(0.40, 1.0, minf(_sway.aloft / 0.30, 1.0)) * up["seconds"], _sway.air)
		_play("air", _clock, _sway.air * smoothstep(0.24, 0.40, _sway.aloft))
	if _sway.landing > 0.0:
		_play("land", (1.0 - _sway.landing) * 0.6, smoothstep(0.0, 0.5, _sway.landing) * (1.0 - smoothstep(0.3, 1.8, _speed)) * (1.0 - _sway.air))


## 上半身正忙着瞄准或者挥武器几成。
func _busy() -> float:
	var hit := smoothstep(0.0, 0.2, _swing_left / _swing_total) if _swing_left > 0.0 else 0.0
	return maxf(maxf(hit * 0.7, _raised * 0.9), 0.85 if _load != null else 0.0)


## 举枪、丧尸伸手。只管上半身，腿照走。
func _raise(delta: float) -> void:
	var up := pose == Pose.AIM or pose == Pose.REACH or pose == Pose.COVER and absf(lean) > 0.4
	_raised = move_toward(_raised, 1.0 if up else 0.0, delta * 6.0)
	if _raised <= 0.0 or _look["beast"] or pose in [Pose.SIT, Pose.LIE, Pose.PINNED]:
		return
	var weight := smoothstep(0.0, 1.0, _raised)
	if pose == Pose.REACH:
		weight *= _look["grasp"]
		var drop: Vector2 = _look["reach"]
		_reach_arms(weight, drop.x + sin(_clock * 2.1) * 0.10, drop.y + sin(_clock * 1.7 + 1.0) * 0.12, 0.08)
		_turns[_HEAD] *= Quaternion(Vector3.BACK, sin(_clock * 1.3) * 0.16 * weight)
	else:
		# 跑着瞄准时肩膀和腰还跟着步子动一点，枪随着落脚上下颠，不会上半身像块木头架在腿上。
		var loose := smoothstep(0.6, 3.0, _speed) if _sway != null else 0.0
		_play("aim", 0.5, weight * (1.0 - 0.45 * loose), _SPINE, _ARM[0])
		_play("aim", 0.5, weight, _ARM[0], _LEG[0])
		_play("aim", 0.5, weight, _ARM[1], _LEG[1])
		var jolt := Quaternion(Vector3.RIGHT, sin((_stride * 2.0 - 0.10) * TAU) * 0.07 * loose * weight)
		for i in 2:
			_turns[_ARM[i]] = jolt * _turns[_ARM[i]]


## 伙伴干活、歇着和被压住的架势，盖在站和走的动作上面。绕 RIGHT 转正数是往前抬。
func _do_chore() -> void:
	var breath := sin(_clock * 1.6)
	if pose in RaiderActs.POSES:
		RaiderActs.pose(self, smoothstep(0.05, 0.7, _speed))
		return
	match pose:
		Pose.REST:
			for i in 2:
				_bend_arm(i, 0.30 + 0.02 * breath, 0.70, 0.85)
			_turns[_CHEST] = Quaternion(Vector3.RIGHT, -0.10 + 0.02 * breath) * _turns[_CHEST]
		Pose.COOK:
			# 左手扶锅，右手画着圈翻炒，头低下看着锅。
			var stir := _clock * 5.2
			_bend_arm(0, 0.50, 0.75, 0.95)
			_bend_arm(1, 0.48 + 0.12 * sin(stir), 0.85 + 0.20 * cos(stir), 1.00 + 0.14 * cos(stir))
			_turns[_SPINE] = Quaternion(Vector3.UP, 0.05 * sin(stir)) * _turns[_SPINE]
			_turns[_HEAD] = Quaternion(Vector3.RIGHT, -0.30 + 0.03 * breath) * _turns[_HEAD]
		Pose.GRIND:
			var pound := absf(sin(_clock * 3.4))
			_bend_arm(0, 0.42, 1.05, 1.25)
			_bend_arm(1, 0.62 + 0.16 * pound, 1.05, 1.30 + 0.10 * pound)
			_turns[_HEAD] = Quaternion(Vector3.RIGHT, -0.32 + 0.03 * breath) * _turns[_HEAD]
		Pose.WAVE:
			_wave()
		Pose.HAUL:
			# 右肩扛着，右手往上扶住，身子往左让一点。
			_bend_arm(1, 1.05, 0.62, 1.75)
			_turns[_SPINE] = Quaternion(Vector3.BACK, 0.07) * _turns[_SPINE]
			_turns[_HEAD] = Quaternion(Vector3.BACK, 0.12) * _turns[_HEAD]
		Pose.PINNED:
			var cycle := fposmod(_clock, 5.0)
			var push := smoothstep(0.0, 0.7, cycle) * smoothstep(2.6, 1.9, cycle)
			var shake := 0.025 * sin(_clock * 31.0) * push
			_turns.fill(Quaternion.IDENTITY)
			_hips = Vector3(0, 0.115 - _hips_rest.y, 0)
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				_bend(_LEG[i], 1.50, side * 0.09)
				_bend(_LEG[i] + 1, -0.03, 0.0)
				_bend(_LEG[i] + 2, -0.25, 0.0)
				# 平时两手撑在身后，使劲时一起往前推。
				_bend_arm(i, lerpf(-0.75, 1.00, push) + shake, lerpf(0.55, 0.95, push), lerpf(0.10, 0.35, push))
			_bend(_SPINE, lerpf(0.20, -0.22, push) + 0.01 * breath, 0.0)
			_bend(_CHEST, lerpf(0.10, -0.20, push) + shake, 0.0)
			_bend(_HEAD, lerpf(-0.16, 0.10, push), 0.10 * sin(_clock * 0.7) * (1.0 - push))


## 朝车招手：右手攥一条黄头巾举过头顶大幅度地摆，摆四下放下来歇一会儿，再来。身子跟着手晃，头歪向手那边。
func _wave() -> void:
	var beat := fposmod(_clock, 4.6)
	var up := smoothstep(0.0, 0.45, beat) * (1.0 - smoothstep(3.1, 3.8, beat))
	# 小臂比大臂慢半拍，手腕又比小臂慢半拍，甩起来才软。
	var swing := func(late: float) -> float: return sin((beat - 0.35 - late) * TAU * 1.45) * up
	var side: Quaternion = Quaternion(Vector3.RIGHT, 0.22) * Quaternion(Vector3.BACK, 1.84 + 0.16 * swing.call(0.0))
	_turns[_ARM[1]] = _turns[_ARM[1]].slerp(side, up)
	_turns[_FORE[1]] = _turns[_FORE[1]].slerp(Quaternion(Vector3.BACK, 0.34 + 0.46 * swing.call(0.07)), up)
	_turns[_HAND[1]] = _turns[_HAND[1]].slerp(Quaternion(Vector3.BACK, 0.34 * swing.call(0.15)), up)
	_turns[_SPINE] = Quaternion(Vector3.BACK, 0.05 * up + 0.035 * swing.call(0.03)) * _turns[_SPINE]
	_turns[_CHEST] = Quaternion(Vector3.BACK, 0.04 * up + 0.03 * swing.call(0.05)) * Quaternion(Vector3.RIGHT, 0.05 * up) * _turns[_CHEST]
	_turns[_HEAD] = Quaternion(Vector3.BACK, -0.10 * up - 0.03 * swing.call(0.08)) * Quaternion(Vector3.RIGHT, 0.06 * up) * _turns[_HEAD]


## 一根骨头从摆正的样子往前抬 ahead，再往左右歪 aside。
func _bend(bone: int, ahead: float, aside: float) -> void:
	_turns[bone] = Quaternion(Vector3.BACK, aside) * Quaternion(Vector3.RIGHT, ahead)


## 一只胳膊：先从斜着垂下收到身侧（inward 是收几成），再往前抬 ahead，胳膊肘弯 flex。
func _bend_arm(side: int, ahead: float, inward: float, flex: float) -> void:
	var out := -1.0 if side == 0 else 1.0
	_turns[_ARM[side]] = Quaternion(Vector3.RIGHT, ahead) * Quaternion(Vector3.BACK, -out * 0.66 * inward)
	var down := Vector3(out * -_DOWN.x, _DOWN.y, 0)
	_turns[_FORE[side]] = Quaternion(down.cross(Vector3.FORWARD).normalized(), flex)
	_turns[_HAND[side]] = Quaternion.IDENTITY


## 扛着的木头架在右肩上，锅铲握在右手里。
func _place_prop(delta: float) -> void:
	if _prop_for != pose:
		_prop_for = pose
		if _prop != null:
			_prop.queue_free()
			_prop = null
		if pose == Pose.HAUL or pose == Pose.COOK:
			_prop = Shapes.add_mesh(_skeleton, Sculpts.mesh("yard_haul_log" if pose == Pose.HAUL else "yard_spatula"))
		elif pose == Pose.WAVE:
			# 头巾分上下两截，下半截再慢一拍，甩起来是弯的。
			_prop = Shapes.add_mesh(_skeleton, Sculpts.mesh("yard_kerchief"))
			Shapes.add_mesh(_prop, Sculpts.mesh("yard_kerchief_b")).position = Vector3(0, -0.20, 0)
			_drag = Vector2.ZERO
		elif pose == Pose.GRIND:
			_prop = Shapes.add_mesh(_skeleton, Shapes.model_mesh([[Vector3(0, 0.045, 0), Vector3(0.12, 0.09, 0.12), Shapes.STEEL, Shapes.ROD], [Vector3(0, 0.092, 0), Vector3(0.10, 0.01, 0.10), Shapes.LEAF, Shapes.ROD]]))
			Shapes.add_mesh(_prop, Shapes.model_mesh([[Vector3(0, 0.12, 0), Vector3(0.035, 0.20, 0.035), Shapes.WOOD, Shapes.ROD]]))
	if _prop == null:
		return
	if pose == Pose.HAUL:
		var chest := _skeleton.get_bone_global_pose(_CHEST)
		var shoulder := _skeleton.get_bone_global_pose(_ARM[1]).origin
		_prop.transform = Transform3D(chest.basis * Basis(Vector3.RIGHT, 0.10), shoulder + chest.basis * Vector3(-0.03, 0.17, 0.02))
	elif pose == Pose.WAVE:
		var fist := _grip().origin
		var sideways := clampf((fist.x - _fist.x) / maxf(delta, 0.001), -2.6, 2.6)
		_fist = fist
		var ease := 1.0 - exp(-delta * 9.0)
		_drag.x = lerpf(_drag.x, -sideways * 0.50, ease)
		_drag.y = lerpf(_drag.y, _drag.x, ease * 0.8)
		_prop.transform = Transform3D(Basis(Vector3.BACK, _drag.x), fist)
		(_prop.get_child(0) as Node3D).rotation.z = _drag.y * 1.3 - _drag.x * 0.5
	elif pose == Pose.GRIND:
		var left := _skeleton.get_bone_global_pose(_HAND[0]).origin
		var right := _skeleton.get_bone_global_pose(_HAND[1]).origin
		_prop.position = (left + right) * Vector3(0.5, 0, 0.5) + Vector3(0, left.y + 0.01, -0.03)
		(_prop.get_child(0) as Node3D).position.y = clampf(right.y - left.y - 0.2, 0.0, 0.1)
	else:
		_prop.transform = _grip()


## 两只胳膊往前伸，left、right 是各往下垂多少，wide 是分开多少。
func _reach_arms(weight: float, left: float, right: float, wide: float) -> void:
	for i in 2:
		_point_arm(i, weight, Vector3(-wide if i == 0 else wide, -(left if i == 0 else right), -1), 0.30)


## 一只胳膊朝 aim 伸，bent 是肘子弯多少。
func _point_arm(i: int, weight: float, aim: Vector3, bent: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var rest := Vector3(_DOWN.x * -side, _DOWN.y, 0)
	_turns[_ARM[i]] = _turns[_ARM[i]].slerp(Quaternion(rest, aim.normalized()), weight)
	_turns[_FORE[i]] = _turns[_FORE[i]].slerp(Quaternion(rest, (rest + Vector3(-side * 0.6, 1.0, 0) * bent).normalized()), weight)


## 挥武器：起手、打中、收招。走动时腿不停，站着时全身一起使劲。
func _strike(delta: float) -> void:
	if _swing.get("name", "").trim_prefix("h_") in _LABOUR:
		_work(delta)
		return
	_toil = 0.0
	if _swing_left <= 0.0:
		return
	_swing_left -= delta
	var t := 1.0 - maxf(_swing_left, 0.0) / _swing_total
	var land: float = _swing["land"]
	# 动作里打中的那一刻对准 HIT_AT，打中后顿一下再收。
	var at := pow(t / HIT_AT, 1.25) * land if t < HIT_AT else lerpf(land, 1.0, pow((t - HIT_AT) / (1.0 - HIT_AT), 1.35))
	if not _kicked and t >= HIT_AT:
		_kicked = true
		if _sway != null:
			_sway.shove(Vector3(0, 0, -1.6))
	var weight := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.76, 1.0, t))
	# 扑出去时人在半空，腿也得跟着动作走。
	var legs := weight if _swing["name"] == "z_pounce" else weight * (1.0 - smoothstep(0.3, 1.4, _speed))
	var time: float = at * _swing["seconds"]
	_play(_swing["name"], time, weight, _SPINE, _LEG[0])
	_play(_swing["name"], time, weight, _ARM[1], _LEG[1])
	_play(_swing["name"], time, legs, _HIPS, _SPINE)
	_play(_swing["name"], time, legs, _LEG[0], _ARM[1])
	_play(_swing["name"], time, legs, _LEG[1], _BONES)


## 拿工具干活。下一下接着来时姿势不放下，停手了再慢慢收回去；走动时腿照走。
func _work(delta: float) -> void:
	if _swing_left <= 0.0 and _toil <= 0.0:
		return
	_swing_left -= delta
	_toil = move_toward(_toil, 1.0 if _swing_left > 0.0 else 0.0, delta * 7.0)
	var t := 1.0 - maxf(_swing_left, 0.0) / _swing_total
	var land: float = _swing["land"]
	var at := t / HIT_AT * land if t < HIT_AT else lerpf(land, 1.0, pow((t - HIT_AT) / (1.0 - HIT_AT), 1.2))
	if not _kicked and t >= HIT_AT:
		_kicked = true
		if _sway != null:
			_sway.shove(Vector3(0, 0, -1.2))
	var weight := smoothstep(0.0, 1.0, _toil)
	var legs := weight * (1.0 - smoothstep(0.3, 1.4, _speed))
	var time: float = at * _swing["seconds"]
	_play(_swing["name"], time, weight, _SPINE, _LEG[0])
	_play(_swing["name"], time, weight, _ARM[1], _LEG[1])
	_play(_swing["name"], time, legs, _HIPS, _SPINE)
	_play(_swing["name"], time, legs, _LEG[0], _ARM[1])
	_play(_swing["name"], time, legs, _LEG[1], _BONES)


## 左手扶到工具上：肩膀到把手之间，照两截胳膊的长短定肘子弯多少，肘子朝外下方。
func _reach_tool(weight: float) -> void:
	if _look["whole"]:
		_shrug(weight)
	var shoulder := _skeleton.get_bone_global_pose(_ARM[0]).origin
	var upper := _skeleton.get_bone_rest(_FORE[0]).origin.length()
	var fore := _skeleton.get_bone_rest(_HAND[0]).origin.length()
	var reach := (upper + fore) * 0.985
	var palm := 0.07 if _look["whole"] else 0.04
	# 手心离手腕还有一截。够不着柄尾时，左手顺着柄往右手那边滑，滑到刚好够得着。
	var to := hand.position - shoulder
	var along_grip: Vector3 = hand.transform * (_tool["grip"] as Vector3) - hand.position
	var half := to.dot(along_grip) / along_grip.length_squared()
	var rest := (to.length_squared() - pow(reach + palm, 2.0)) / along_grip.length_squared()
	to += along_grip * clampf(-half + sqrt(maxf(half * half - rest, 0.0)), 0.06 if _look["whole"] else 0.12, 1.0)
	_stretch_arm(to, palm, weight)


## 左胳膊伸到离肩膀 to 的地方，手心离手腕有 palm 那么远。
func _stretch_arm(to: Vector3, palm: float, weight: float) -> void:
	var upper := _skeleton.get_bone_rest(_FORE[0]).origin.length()
	var fore := _skeleton.get_bone_rest(_HAND[0]).origin.length()
	var far := clampf(to.length() - palm, 0.10, (upper + fore) * 0.985)
	var aim := to.normalized()
	var along := (upper * upper - fore * fore + far * far) / (2.0 * far)
	var pole := Vector3(-0.8, -1.0, 0.25)
	pole = (pole - aim * pole.dot(aim)).normalized()
	var elbow := aim * along + pole * sqrt(maxf(upper * upper - along * along, 0.0))
	_aim_bone(_ARM[0], _skeleton.get_bone_parent(_ARM[0]), elbow.normalized(), weight)
	_aim_bone(_FORE[0], _ARM[0], (aim * far - elbow).normalized(), weight)


## 手伸得远时肩膀跟着送出去，和真人一样，只靠胳膊够不着的地方就够着了。
func _shrug(weight: float) -> void:
	var collar := _skeleton.get_bone_parent(_ARM[0])
	var place := _skeleton.get_bone_global_pose(collar)
	var arm := _skeleton.get_bone_global_pose(_ARM[0]).origin
	var full := _skeleton.get_bone_rest(_FORE[0]).origin.length() + _skeleton.get_bone_rest(_HAND[0]).origin.length()
	var stretch := smoothstep(0.75, 1.15, arm.distance_to(hand.position) / full)
	var turn := Quaternion((arm - place.origin).normalized(), (hand.position - place.origin).normalized())
	turn = Quaternion.IDENTITY.slerp(turn, minf(0.6 / maxf(turn.get_angle(), 0.01), 1.0) * stretch * weight)
	var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(collar)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(collar, above.inverse() * turn * place.basis.get_rotation_quaternion())


## 把胳膊的一截转到 aim 指的方向，aim 是在骨架里的方向。
func _aim_bone(bone: int, parent: int, aim: Vector3, weight: float) -> void:
	var now := _skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var turned := Quaternion((now * _DOWN).normalized(), aim) * now
	var local := _skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion().inverse() * turned
	_skeleton.set_bone_pose_rotation(bone, _skeleton.get_bone_pose_rotation(bone).slerp(local, weight))


## 挨打往后一缩，叠在别的动作上面。
func _react(delta: float) -> void:
	_stagger(delta)
	if _flinch >= 1.0:
		return
	_flinch += delta / 0.42
	var clip := _clip(_flinch_clip)
	var last: int = clip["frames"] - 1
	var frame := mini(int(minf(_flinch, 1.0) * last), last)
	var turns: Array[Quaternion] = clip["poses"]
	var wide: int = clip["bones"]
	var weight := 1.0 - smoothstep(0.55, 1.0, _flinch)
	for i in mini(wide, _count):
		if _homes[i] < _LEG[0] or (_homes[i] >= _ARM[1] and _homes[i] < _LEG[1]):
			_turns[i] *= Quaternion.IDENTITY.slerp(turns[i].inverse() * turns[frame * wide + i], weight)


## 被打得往哪边歪。胯和胸先走，头和胳膊慢半拍甩过去，再晃回来；重的还要踉跄几步。
func _stagger(delta: float) -> void:
	if _knocked >= 1.0:
		return
	_knocked += delta / _KNOCK_SECONDS
	if _reeling:
		var clip := _clip(_reel)
		_play(_reel, _knocked * clip["seconds"], smoothstep(0.0, 0.22, _knocked) * (1.0 - smoothstep(0.70, 1.0, _knocked)))
	var axis := Vector3.UP.cross(_knock).normalized()
	var power := _knock.length() * (0.45 if _reeling else 1.0)
	var bent := _whip(_knocked) * power
	var late := _whip(_knocked - 0.09) * power
	_turns[_HIPS] = Quaternion(axis, bent * 0.16) * _turns[_HIPS]
	_turns[_SPINE] = Quaternion(axis, bent * 0.26) * _turns[_SPINE]
	_turns[_CHEST] = Quaternion(axis, bent * 0.30) * _turns[_CHEST]
	_turns[_HEAD] = Quaternion(axis, late * 0.75 - bent * 0.55) * _turns[_HEAD]
	for arm in _ARM:
		_turns[arm] = Quaternion(axis, late * 0.55 - bent * 0.75) * _turns[arm]


## 一下子到顶，再来回晃两下停住。
static func _whip(t: float) -> float:
	if t <= 0.0:
		return 0.0
	return smoothstep(0.0, 0.14, t) * exp(-maxf(t - 0.10, 0.0) * 4.2) * cos(maxf(t - 0.10, 0.0) * 8.0) * (1.0 - smoothstep(0.8, 1.0, t))


## 把动作在 time 秒的样子按 weight 混进来，只管 from 到 to 之间的骨头。
func _play(title: String, time: float, weight := 1.0, from := 0, to := _BONES) -> void:
	if weight <= 0.0:
		return
	var clip := _clip(title)
	var last: int = clip["frames"] - 1
	var at := clampf(time / clip["seconds"], 0.0, 1.0) * last if not clip["loop"] else fposmod(time / clip["seconds"], 1.0) * last
	var frame := mini(int(at), last - 1)
	var part := at - frame
	var turns: Array[Quaternion] = clip["poses"]
	# 共用的动作只有 16 根骨头，主角多出来的那些就摆正。
	var wide: int = clip["bones"]
	var now := frame * wide
	var next := now + wide
	for i in _count:
		if i < _BONES:
			if i < from or i >= to:
				continue
		elif _homes[i] < from or _homes[i] >= to:
			continue
		var turn := turns[now + i].slerp(turns[next + i], part) if i < wide else Quaternion.IDENTITY
		_turns[i] = turn if weight >= 1.0 else _turns[i].slerp(turn, weight)
	if from == _HIPS:
		var steps: Array[Vector3] = clip["steps"]
		_hips = _hips.lerp(steps[frame].lerp(steps[frame + 1], part) * _legs(clip), weight)


## 主角自己有的动作用自己的，没有的用大家共用的。
func _clip(title: String) -> Dictionary:
	if title.begins_with("h_"):
		return _move(title)
	if _look["whole"] and _own.is_empty():
		# 只读一次记下来。每帧都 load 的话，没人留着这个文件，每次都要从盘上重读，一群丧尸就卡了。
		for own in (load("res://assets/people/moves_hero.res") as Resource).get_meta_list():
			_own[String(own)] = true
	return _move("h_" + title if _look["whole"] and _own.has("h_" + title) else title)


## 这个动作的步子和胯要放大多少倍才合这个人的腿。
func _legs(clip: Dictionary) -> float:
	return _hips_rest.y / _HIPS_HIGH if _look["whole"] and clip["bones"] == _BONES else 1.0


func _place_hand() -> void:
	if hand.get_child_count() == 0:
		return
	var grip := _grip()
	var turn := grip.basis
	hand.position = grip.origin
	if _shield != null:
		_shield.carry(self)
		return
	if (pose == Pose.AIM or pose == Pose.COVER) and (_swing_left <= 0.0 or _swing["name"] == "h_shoot"):
		# 不管胳膊怎么弯，枪口都朝正前方。
		turn = turn.slerp(Basis(Vector3.UP, PI), smoothstep(0.0, 1.0, _raised))
	elif _tool.has("muzzle") and (_swing_left <= 0.0 or _swing["name"] == "h_reload"):
		# 端着弩没瞄准时，箭头斜着朝下。
		turn = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, _tool["muzzle"])
	# 主角和真人一样高，东西也按真的大小拿。
	hand.basis = turn.scaled(Vector3.ONE * (1.0 if _look["whole"] else _WEAPON_SCALE))


## 右手手心里握住的地方，武器从虎口伸出去（+Z），刃口朝手指那边。
func _grip() -> Transform3D:
	var wrist := _skeleton.get_bone_global_pose(_HAND[1])
	var out := Vector3(-_DOWN.x, _DOWN.y, 0)
	var palm := Vector3(_DOWN.y, _DOWN.x, 0)
	var held := Basis(Vector3.FORWARD.cross(out), -out, Vector3.FORWARD)
	# 主角的手大一圈。
	var big := 1.4 if _look["whole"] else 1.0
	return Transform3D((wrist.basis * held).orthonormalized(), wrist * ((out * 0.052 + palm * 0.020) * big))


## seconds 是整个动作的时长，含收招。打中在 HIT_AT 那一刻。skill 是丧尸的本事，有专门动作的就用那个；
## 主角干活时是 _LABOUR 里的一个：chop_tree 横着砍，mine 举过头往下刨，pry 撬，grind 端着机器一直抵着。
func swing(seconds: float, skill := "") -> void:
	if _boss != null and _boss.is_busy():
		return
	_swing_total = clampf(seconds, 0.3, 1.6)
	_swing_left = _swing_total
	_kicked = false
	_swing_index += 1
	_swing = _clip(_swings[_swing_index % _swings.size()])
	if _look["skills"].has(skill):
		_swing = _clip(_look["skills"][skill])
	elif skill in _LABOUR:
		_swing = _clip(skill)
	elif _swing_total >= _SLAM_SECONDS and not _armed and not _look["beast"]:
		_swing = _clip("heavy")
	# 出手要让人看见，马上算。
	_skip = 0


## 丧尸被打退：push 是世界里往哪边推、多快，只有普通丧尸会按方向歪倒和踉跄。
func knock(push: Vector3) -> void:
	_blow = push
	if not _look["undead"] or push.length() < 0.4 or _knocked < 0.12:
		return
	# 轻的也要看得出来。
	_knock = (global_basis.orthonormalized().inverse() * (push * Vector3(1, 0, 1))).normalized() * clampf(push.length() / 4.0, 0.45, 1.0)
	_knocked = 0.0
	_reeling = push.length() > 2.0 and _swing_left <= 0.0
	_reel = ["z_reel", "z_reel_m"].pick_random()
	_skip = 0


## 挨打时身子一缩。
func flinch() -> void:
	if _flinch < 0.35:
		return
	_flinch = 0.0
	_flinch_clip = _look["hits"].pick_random()
	if _sway != null:
		_sway.shove(Vector3(0, 0, 2.2))
	_skip = 0


func flash(color: Color) -> void:
	if _flash_material == null:
		_flash_material = _rim(color, 0.10)
	_flash_material.set_shader_parameter("tint", Color(color, 0.6))
	_flash = 0.10
	_set_overlay(_flash_material)


## 倒地，然后沉进地里。近处的人按真物理摔，狗、首领和远处的放倒地动作。
## stay 是尸体留着让人扛：摔稳以后一直躺着，不沉进地里。
func fall_down(stay := false) -> void:
	set_process(false)
	# 倒下以后不再每帧算动作，最后那一下的白光得自己灭。
	create_tween().tween_callback(_set_overlay.bind(null)).set_delay(0.12)
	var tween := create_tween()
	_falling = tween
	if _boss == null and not _look["beast"] and _rest_frames() == 0 and Ragdoll.fits(_skeleton):
		# 最后那一下没打退，也顺着往后倒。
		var push := _blow if _blow.length() > 0.5 else global_basis.z.normalized() * 0.8
		add_child(Ragdoll.new(_skeleton, Vector3.ZERO, (push * 0.8 + Vector3.UP * 0.3).limit_length(4.5)))
		tween.tween_interval(Ragdoll.SECONDS)
		if stay:
			return
		tween.tween_property(self, "position:y", position.y - 0.6, 0.6)
		return
	_swing = _clip(_look["falls"].pick_random())
	tween.tween_method(_topple, 0.0, 1.0, 0.75)
	tween.tween_interval(1.3)
	if stay:
		return
	# 菌母连着一大堆泥，得沉得深一点。
	tween.tween_property(self, "position:y", position.y - (1.3 if _look["models"][0] == "mire_mother" else 0.6), 0.8)


func _topple(t: float) -> void:
	_play(_swing["name"], t * _swing["seconds"], smoothstep(0.0, 0.2, t))
	if _boss != null:
		_boss.topple(self, t)
	for i in _count:
		_skeleton.set_bone_pose_rotation(i, _turns[i])
	_skeleton.set_bone_pose_position(_HIPS, _hips_rest + _hips)
	_place_hand()
	if _boss != null:
		_boss.carry(self)


func _fade_flash(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_set_overlay(null)


static func _move(title: String) -> Dictionary:
	if not _moves.has(title):
		var from := "moves_hero" if title.begins_with("h_") else "moves"
		var clip: Dictionary = (load("res://assets/people/%s.res" % from) as Resource).get_meta(title).duplicate()
		var turns: PackedFloat32Array = clip["turns"]
		var steps: PackedFloat32Array = clip["hips"]
		var poses: Array[Quaternion] = []
		for i in range(0, turns.size(), 4):
			poses.append(Quaternion(turns[i], turns[i + 1], turns[i + 2], turns[i + 3]).normalized())
		var moved: Array[Vector3] = []
		for i in range(0, steps.size(), 3):
			moved.append(Vector3(steps[i], steps[i + 1], steps[i + 2]))
		clip["poses"] = poses
		clip["steps"] = moved
		clip["name"] = title
		clip["bones"] = int(clip.get("bones", _BONES))
		_moves[title] = clip
	return _moves[title]


static func _rim(color: Color, base: float) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://scripts/shaders/rim.gdshader")
	result.set_shader_parameter("tint", color)
	result.set_shader_parameter("base", base)
	return result


func _set_overlay(material: Material) -> void:
	_mesh.material_overlay = material if material != null else _aura
	for piece in _gear:
		piece.material_overlay = _mesh.material_overlay
