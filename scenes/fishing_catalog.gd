extends RefCounted

const LOCATIONS := ["芦苇湖", "松影溪", "落日湾"]
const RARITIES := ["普通", "少见", "稀有", "传奇"]
const RARITY_COLORS := [
	Color("#f3e6bd"),
	Color("#a5e0ad"),
	Color("#a8d8fc"),
	Color("#ffbe69"),
]
const ROD_NAMES := ["竹竿", "玻纤竿", "碳纤竿", "星纹竿"]
const ROD_COLORS := [Color("#d5b178"), Color("#8ed4bf"), Color("#9daac2"), Color("#f4c5ff")]
const ROD_DESCRIPTIONS := ["可钓普通与少见鱼", "可钓稀有鱼，咬钩更快", "可钓传奇鱼，收线更稳", "提高稀有鱼与传奇鱼出现概率"]
const OUTFIT_NAMES := ["草帽布衣", "巡溪马甲", "橙色雨衣", "星纹斗篷"]
const ROD_PRICES := [30, 85, 180]

# 鱼种在各地点按图鉴顺序排列。权重越高，在满足鱼竿等级时就越容易钓到。
const FISH := [
	{"id": "crucian", "name": "小鲫鱼", "site": 0, "rarity": 0, "coins": 8, "rod": 1, "weight": 54},
	{"id": "perch", "name": "绿纹鲈", "site": 0, "rarity": 1, "coins": 14, "rod": 1, "weight": 28},
	{"id": "koi", "name": "金斑锦鲤", "site": 0, "rarity": 2, "coins": 31, "rod": 2, "weight": 14},
	{"id": "moon_carp", "name": "月光鲤", "site": 0, "rarity": 3, "coins": 68, "rod": 3, "weight": 4},
	{"id": "minnow", "name": "柳叶鱼", "site": 1, "rarity": 0, "coins": 9, "rod": 1, "weight": 53},
	{"id": "trout", "name": "虹纹鳟", "site": 1, "rarity": 1, "coins": 17, "rod": 1, "weight": 28},
	{"id": "blue_char", "name": "蓝晶红点鲑", "site": 1, "rarity": 2, "coins": 36, "rod": 2, "weight": 14},
	{"id": "pine_pike", "name": "松影梭鱼", "site": 1, "rarity": 3, "coins": 76, "rod": 3, "weight": 5},
	{"id": "bream", "name": "银鳊", "site": 2, "rarity": 0, "coins": 10, "rod": 1, "weight": 52},
	{"id": "redfin", "name": "赤鳍鲷", "site": 2, "rarity": 1, "coins": 20, "rod": 1, "weight": 27},
	{"id": "sun_eel", "name": "暮光鳗", "site": 2, "rarity": 2, "coins": 42, "rod": 2, "weight": 15},
	{"id": "star_ray", "name": "星海鳐", "site": 2, "rarity": 3, "coins": 95, "rod": 3, "weight": 6},
]


# 每包五份，编号随存档保留。普通蚯蚓不限量。
enum Bait { WORM, BREAD, BLOODWORM, SHRIMP, GLOW }
const BAIT_NAMES := ["蚯蚓", "面包屑", "红虫", "小虾", "夜光饵"]
const PRICES_PER_PACK := [0, 5, 20, 15, 25]
const PACK_SIZE := 5
const BAIT_TIPS := [
	"免费无限使用，适合日常垂钓",
	"普通鱼权重翻倍，适合补图鉴",
	"稀有鱼权重翻倍，需二级竿",
	"体长抽两次取较大值，冲击纪录",
	"夜晚传奇鱼权重翻三倍，需三级竿",
]
const PREFERENCES := {
	"crucian": "晴昼", "perch": "黄昏", "koi": "阵雨", "moon_carp": "夜晚",
	"minnow": "晴昼", "trout": "白昼", "blue_char": "阵雨", "pine_pike": "黄昏",
	"bream": "晴昼", "redfin": "阵雨", "sun_eel": "黄昏", "star_ray": "雨夜",
}


## 计算本钓点四种鱼的相对权重，顺序与图鉴一致。预览和实际抽鱼共用同一套规则。
## 时段依次为白昼、黄昏、夜晚，默认负值表示沿用旧版无环境加成的抽取。
static func fish_weights(site: int, rod_level: int, period: int, rain: bool, bait: int) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	for fish in FISH:
		if fish.site != site:
			continue
		if fish.rod > rod_level:
			weights.append(0.0)
			continue
		var weight: float = fish.weight
		if rod_level == ROD_NAMES.size() and fish.rarity >= 2:
			weight *= 1.75
		var is_active := false
		match PREFERENCES[fish.id]:
			"晴昼": is_active = period == 0 and not rain
			"白昼": is_active = period == 0
			"黄昏": is_active = period == 1
			"夜晚": is_active = period == 2
			"阵雨": is_active = rain
			"雨夜": is_active = rain and period == 2
		if is_active:
			weight *= 1.6
		if bait == Bait.BREAD and fish.rarity == 0:
			weight *= 2.0
		if bait == Bait.BLOODWORM and fish.rarity == 2:
			weight *= 2.0
		if bait == Bait.GLOW and period == 2 and fish.rarity == 3:
			weight *= 3.0
		weights.append(weight)
	return weights


## 按抛竿时锁定的地点、鱼竿、环境和饵料抽取鱼种，返回图鉴条目。
static func choose_fish(site: int, rod_level: int, period := -1, rain := false, bait := Bait.WORM) -> Dictionary:
	var weights := fish_weights(site, rod_level, period, rain, bait)
	var random := RandomNumberGenerator.new()
	return FISH[site * RARITIES.size() + random.rand_weighted(weights)]


## 根据鱼种和拉扯秒数返回本帧的张力增速与操作提示。冲刺前预留松线时间。
static func struggle(id: String, seconds: float) -> Dictionary:
	var cycle := fmod(seconds, 3.0)
	match id:
		"koi":
			return {"pull": 0.5, "hint": "匀速游动 · 稳稳收线"}
		"blue_char":
			return {"pull": 0.5 + 0.29 * sin(seconds * 10.0), "hint": "快速摆尾 · 短按收线"}
		"sun_eel":
			if fmod(seconds, 2.0) < 0.85:
				return {"pull": 0.8, "hint": "猛力扭动 · 松线"}
			return {"pull": 0.26, "hint": "短暂停歇 · 趁机收线"}
		"moon_carp":
			if fmod(seconds, 1.8) > 1.3:
				return {"pull": 1.02, "hint": "突然加速 · 松线"}
			return {"pull": 0.47, "hint": "游速放缓 · 分段收线"}
		"pine_pike":
			if cycle < 1.5:
				return {"pull": 0.48, "hint": "缓游 · 趁机收线"}
			if cycle < 2.2:
				return {"pull": 0.32, "hint": "蓄力中 · 准备松线"}
			return {"pull": 1.14, "hint": "冲刺！保持松线"}
		"star_ray":
			if cycle < 1.0:
				return {"pull": 0.34, "hint": "滑翔 · 趁机收线"}
			if cycle < 2.0:
				return {"pull": 0.61, "hint": "转向 · 准备松线"}
			return {"pull": 0.91, "hint": "深潜 · 松线降张力"}
	return {"pull": 0.5, "hint": "按住收线，松开降张力"}
