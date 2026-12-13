extends RefCounted

# 每种鱼的最短毫米数、最长毫米数和最大体长下的参考克重。仅供游戏展示。
const SIZES := {
	"crucian": Vector3i(100, 350, 850),
	"perch": Vector3i(180, 580, 2800),
	"koi": Vector3i(300, 900, 10000),
	"moon_carp": Vector3i(500, 1250, 24000),
	"minnow": Vector3i(60, 180, 75),
	"trout": Vector3i(200, 650, 3300),
	"blue_char": Vector3i(280, 820, 6100),
	"pine_pike": Vector3i(450, 1350, 17500),
	"bream": Vector3i(140, 440, 1400),
	"redfin": Vector3i(220, 720, 4400),
	"sun_eel": Vector3i(420, 1350, 5900),
	"star_ray": Vector3i(650, 1800, 38500),
}

var entries := {}
var random := RandomNumberGenerator.new()


## 捕获后单独抽取体长和体况。返回本次尺寸及破纪录提示，不消耗鱼种和等待计时的随机序列。
func measure(id: String, is_first: bool, use_shrimp := false) -> Dictionary:
	var limits: Vector3i = SIZES[id]
	# 两次均匀采样的均值让中等体长更常见。
	var ratio := (random.randf() + random.randf()) / 2.0
	# 小虾只改变体长分布，沿用原有尺寸上限与重量换算。
	if use_shrimp:
		ratio = maxf(ratio, (random.randf() + random.randf()) / 2.0)
	var length_mm := roundi(lerpf(limits.x, limits.y, ratio))
	var mass := limits.z * pow(float(length_mm) / limits.y, 3)
	var grams := maxi(1, roundi(mass * random.randf_range(0.85, 1.15)))
	return register_catch(id, is_first, length_mm, grams)


## 体长达到该鱼种可取范围的 85% 时，渔获卡和图鉴统一标作巨型。
func is_giant(id: String, length_mm: int) -> bool:
	var limits: Vector3i = SIZES[id]
	return length_mm >= ceili(lerpf(limits.x, limits.y, 0.85))


## 分别比较最长和最重。历史保存每次刷新时的真实个体，避免拼出不存在的鱼。
func register_catch(id: String, is_first: bool, length_mm: int, grams: int) -> Dictionary:
	var now := Time.get_datetime_string_from_system(false, true).left(16)
	var entry: Dictionary = entries.get(id, {})
	var label := ""
	if entry.is_empty():
		entry = {"first": "", "longest": 0, "heaviest": 0, "history": []}
		if is_first:
			entry.first = now
		entries[id] = entry
		label = "首次测量"
	elif length_mm > entry.longest and grams > entry.heaviest:
		label = "双纪录"
	elif length_mm > entry.longest:
		label = "最长纪录"
	elif grams > entry.heaviest:
		label = "最重纪录"
	if label != "":
		entry.longest = maxi(entry.longest, length_mm)
		entry.heaviest = maxi(entry.heaviest, grams)
		entry.history.push_front({"time": now, "mm": length_mm, "g": grams, "label": label})
		if entry.history.size() > 3:
			entry.history.pop_back()
	return {"mm": length_mm, "g": grams, "giant": is_giant(id, length_mm), "label": label}


## 毫米换算为厘米，小鱼使用克，大鱼使用千克，精度和纪录比较保持一致。
func describe(length_mm: int, grams: int, as_records := false) -> String:
	var weight := "%d g" % grams
	if grams >= 1000:
		weight = "%.3f kg" % (grams / 1000.0)
	if as_records:
		return "最长 %.1f cm   /   最重 %s" % [length_mm / 10.0, weight]
	return "%.1f cm  ·  %s" % [length_mm / 10.0, weight]


## 只读取已捕获鱼的有效记录。旧档没有测量值，留到下次钓获时建档。
func read_save(config: ConfigFile, catches: Dictionary) -> void:
	for id in catches:
		var saved: Variant = config.get_value("fish_records", id, {})
		if not saved is Dictionary or not saved.get("history") is Array:
			continue
		var limits: Vector3i = SIZES[id]
		var longest: Variant = saved.get("longest")
		var heaviest: Variant = saved.get("heaviest")
		if not longest is int or longest < limits.x or longest > limits.y:
			continue
		if not heaviest is int or heaviest <= 0 or heaviest > ceili(limits.z * 1.15):
			continue
		var history := []
		for item in saved.history:
			if not item is Dictionary or not item.get("mm") is int or not item.get("g") is int:
				continue
			if item.mm < limits.x or item.mm > longest or item.g <= 0 or item.g > heaviest:
				continue
			if not item.get("time") is String or item.time.length() != 16:
				continue
			if not item.get("label") in ["首次测量", "双纪录", "最长纪录", "最重纪录"]:
				continue
			history.append(item)
			if history.size() == 3:
				break
		var first: Variant = saved.get("first", "")
		if not first is String or first.length() != 16:
			first = ""
		entries[id] = {"first": first, "longest": longest, "heaviest": heaviest, "history": history}
