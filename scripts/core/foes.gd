class_name Foes
extends RefCounted
## 丧尸种类。改难度只改这个文件。
##
## bite 每次咬到增加的感染    push 被打退的程度    scale 体型    armor 每一下少受多少伤害，最多挡掉六成
## car 啃车的时候只使得出几成劲，没写就是全力：小个子啃不动铁皮，真能拆车的是巨尸和爆尸，胖子和防暴尸差一点。
## skill 本事：leap 扑过来    spit 隔着老远吐酸    scream 尖叫，把附近的都喊来    burst 死的时候炸开
##     slam 砸地，一圈都受伤    pack 看见人就叫上同伴
## crystal 掉晶体的机会，种类见 Hero

const ALL: Dictionary[String, Dictionary] = {
	"walker": {"name": "游荡者", "health": 105.0, "speed": 1.9, "damage": 9.0, "bite": 12.0, "push": 1.0, "scale": 1.0, "car": 0.3,
		"crystal": {"white": 0.40}},
	"worker": {"name": "安全帽", "health": 140.0, "speed": 1.9, "damage": 12.0, "bite": 10.0, "push": 0.7, "scale": 1.03, "car": 0.4, "armor": 3.0,
		"crystal": {"white": 0.55, "blue": 0.04}},
	"runner": {"name": "跑者", "health": 85.0, "speed": 3.6, "damage": 9.0, "bite": 12.0, "push": 1.2, "scale": 0.92, "car": 0.3, "skill": "leap",
		"crystal": {"white": 0.55, "blue": 0.05}},
	"wolf": {"name": "变异狼", "health": 90.0, "speed": 4.3, "damage": 10.0, "bite": 8.0, "push": 1.1, "scale": 1.0, "car": 0.25, "skill": "leap", "pack": true,
		"crystal": {"white": 0.60, "blue": 0.08}},
	"spitter": {"name": "吐酸者", "health": 130.0, "speed": 1.7, "damage": 14.0, "bite": 8.0, "push": 0.9, "scale": 1.05, "car": 0.4, "skill": "spit",
		"crystal": {"white": 0.70, "blue": 0.12}},
	"screamer": {"name": "尖啸者", "health": 100.0, "speed": 2.4, "damage": 8.0, "bite": 10.0, "push": 1.1, "scale": 0.98, "car": 0.3, "skill": "scream",
		"crystal": {"white": 0.80, "blue": 0.15}},
	"bomber": {"name": "爆尸", "health": 150.0, "speed": 2.3, "damage": 12.0, "bite": 10.0, "push": 0.6, "scale": 1.12, "skill": "burst",
		"crystal": {"white": 0.80, "blue": 0.15}},
	"riot": {"name": "防暴尸", "health": 300.0, "speed": 1.7, "damage": 18.0, "bite": 10.0, "push": 0.3, "scale": 1.12, "car": 0.7, "armor": 10.0,
		"crystal": {"white": 1.0, "blue": 0.30, "purple": 0.03}},
	"fat": {"name": "胖子", "health": 460.0, "speed": 1.3, "damage": 24.0, "bite": 16.0, "push": 0.25, "scale": 1.35, "car": 0.6, "skill": "slam",
		"crystal": {"white": 1.0, "blue": 0.35, "purple": 0.04}},
	"brute": {"name": "巨尸", "health": 2200.0, "speed": 1.6, "damage": 38.0, "bite": 20.0, "push": 0.05, "scale": 1.9, "armor": 6.0, "skill": "slam",
		"crystal": {"blue": 1.0, "purple": 1.0, "gold": 0.35}},
}

## 巢穴里的几种：血、速度、伤害照前面那个，只换名字和外形，尸潮里不来。
const NESTERS: Dictionary[String, Array] = {"washer": ["walker", "洗车工"], "scrubber": ["worker", "滚刷人"], "wiper": ["runner", "擦车工"]}
## 巢穴自己，规则见 NestRules。
const NEST := {"name": "巢穴", "look": "walker", "health": 1200.0, "speed": 0.0, "damage": 0.0, "bite": 0.0, "scale": 1.0, "push": 0.0}

## 啃车的劲不到这么多就算小个子，车体只剩这几成时它们再啃也没用，要等大个子来拆。
const WEAK := 0.5
const SHELL := 0.3

## 精英：发红光，又大又硬，一定掉好晶体。
const ELITE := {"health": 2.3, "damage": 1.35, "scale": 1.2}
const ELITE_DAY := 0.04
const ELITE_NIGHT := 0.11
## 天黑以后的倍数。health 只算夜里新来的。
const NIGHT := {"health": 1.6, "damage": 1.35, "speed": 1.2, "crystal": 1.3}

## 被打断一次以后，多久之内再挨打也照咬不误。夜里更短，光靠挥棍子拦不住。
const POISE_DAY := 2.4
const POISE_NIGHT := 4.0

## 爆炸和砸地伤到多远。
const BURST_REACH := 2.6
const SLAM_REACH := 2.4

## 几夜以后开始出现，和出现的份量。
const _POOL: Array[Array] = [
	["walker", 0, 45], ["worker", 0, 22], ["runner", 0, 12], ["bomber", 1, 9], ["spitter", 1, 11],
	["screamer", 1, 7], ["fat", 2, 9], ["riot", 3, 10]]

## 第 5 到 8 夜各有各的来法，按搬进小屋以后守过几夜认：
## both 两头夹，一只这边一只对面；guns 吐酸的先堵炮台；heavy 来得少，全是大个子。
## 第 8 夜 mixed 把前面的都凑到一起：头一波探路，后两波各夹一只吐酸的，最后防暴尸压阵。车大、来得多时第二波再加一只胖子，车小时防暴尸换成安全帽。
const KINDS: Dictionary[int, String] = {2: "both", 3: "guns", 4: "heavy", 5: "mixed"}
const _BIG: Array[Array] = [["fat"], ["fat", "worker"], ["brute", "fat"]]
const _MIXED: Array[Array] = [["worker", "walker", "walker"], ["worker", "walker", "runner", "spitter", "walker", "fat", "worker"],
	["riot", "walker", "runner", "spitter", "walker", "walker", "walker", "worker"]]
## 车不到几级时不来巨尸，换成胖子。
const _BRUTE_FROM := 4


## 一种丧尸或者首领的资料。
static func info(kind: String) -> Dictionary:
	if Raiders.KINDS.has(kind):
		return Raiders.KINDS[kind]
	if NESTERS.has(kind):
		var like := ALL[NESTERS[kind][0]].duplicate()
		like["name"] = NESTERS[kind][1]
		return like
	if kind == "nest":
		return NEST
	return ALL[kind] if ALL.has(kind) else Bosses.info(kind)


## 每守过一夜，后来的丧尸都更耐打一点。
static func toughness(nights: int) -> float:
	return 1.0 + 0.15 * mini(nights, 12)


## 随便来一只。wild 是在荒野和山林，狼多。
static func pick(nights: int, wild: bool, random: RandomNumberGenerator) -> String:
	if wild and random.randf() < 0.35:
		return "wolf"
	var total := 0
	for entry in _POOL:
		total += entry[2] if nights >= entry[1] else 0
	var roll := random.randi_range(1, total)
	for entry in _POOL:
		if nights >= entry[1]:
			roll -= entry[2]
			if roll <= 0:
				return entry[0]
	return "walker"


## 夜里第几波来哪些丧尸。kind 是今晚的来法，见 KINDS，空的是平常的一夜。small 是车还小。
static func wave(nights: int, wave_index: int, count: int, boss: bool, wild := false, kind := "", small := false) -> Array[String]:
	var random := RandomNumberGenerator.new()
	random.seed = hash([nights, wave_index])
	var result: Array[String] = []
	match kind:
		"both":
			# 没有胖子和防暴尸，只在最后压一只胖子。
			for i in count:
				result.append(pick(1, wild, random))
			if wave_index == _BIG.size() - 1:
				result[-1] = "fat"
		"guns":
			for i in count:
				result.append("spitter" if i % 3 == 0 else ["walker", "runner", "worker"][random.randi() % 3])
		"heavy":
			result.assign(_BIG[wave_index].slice(0, count))
			if nights < _BRUTE_FROM:
				result.assign(result.map(func(id: String) -> String: return "fat" if id == "brute" else id))
		"mixed":
			for i in count:
				result.append(_MIXED[wave_index][i % _MIXED[wave_index].size()])
			if small:
				result.assign(result.map(func(id: String) -> String: return "worker" if id == "riot" else id))
		_:
			for i in count:
				result.append(pick(nights, wild, random))
	if nights == 0:
		_thin_out(result)
	if boss:
		result.append("zero")
	return result


## 头一回守车，1 级机枪打不动安全帽：来几只就换掉一半，换成游荡者。
static func _thin_out(kinds: Array[String]) -> void:
	var left := ceili(kinds.count("worker") / 2.0)
	for i in kinds.size():
		if kinds[i] == "worker":
			left -= 1
			if left < 0:
				kinds[i] = "walker"


## 打死以后掉哪些晶体。bonus 是运气加成，0.3 表示机会多三成。
static func drops(kind: String, elite: bool, bonus: float, random: RandomNumberGenerator) -> Array[String]:
	var result: Array[String] = []
	var chances: Dictionary = info(kind).get("crystal", {})
	for tier: String in chances:
		if random.randf() < chances[tier] * (1.0 + bonus):
			result.append(tier)
	if elite:
		result.append("blue" if random.randf() < 0.75 else "purple")
	return result
