extends SceneTree

const Catalog = preload("res://scenes/fishing_catalog.gd")
const Records = preload("res://scenes/catch_records.gd")


## 遍历所有钓点、鱼竿、时段、天气和鱼饵组合，检查概率、体长和控线节奏，不读写存档。
func _initialize() -> void:
	var combinations := 0
	for site in range(3):
		for rod in range(1, 5):
			for period in range(3):
				for rain in [false, true]:
					for bait in range(Catalog.BAIT_NAMES.size()):
						check_weights(site, rod, period, rain, bait)
						combinations += 1

	var regular := Records.new()
	var shrimp := Records.new()
	regular.random.seed = 120
	shrimp.random.seed = 120
	var regular_total := 0
	var shrimp_total := 0
	for index in range(1000):
		regular_total += regular.measure("koi", index == 0).mm
		var sample := shrimp.measure("koi", index == 0, true)
		assert(sample.mm >= 300 and sample.mm <= 900)
		shrimp_total += sample.mm
	assert(shrimp_total > regular_total * 1.1)

	var patterns := []
	for fish in Catalog.FISH:
		if fish.rarity < 2:
			continue
		var pattern := []
		for frame in range(180):
			var behavior := Catalog.struggle(fish.id, frame / 60.0)
			assert(behavior.pull > 0.08 and not behavior.hint.is_empty())
			pattern.append(behavior.pull)
		assert(not patterns.has(pattern))
		patterns.append(pattern)
	assert(patterns.size() == 6)
	assert(Catalog.struggle("pine_pike", 1.6).hint.contains("蓄力"))
	assert(Catalog.struggle("pine_pike", 2.3).hint.contains("冲刺"))
	print("策略钓鱼通过，组合 ", combinations, "，挣扎曲线 ", patterns.size(), "，体长总和 ", regular_total, " / ", shrimp_total)
	quit()


## 按图鉴顺序独立核对指定组合的四项权重，鱼饵与天气都不得绕过鱼竿门槛。
func check_weights(site: int, rod: int, period: int, rain: bool, bait: int) -> void:
	var weights := Catalog.fish_weights(site, rod, period, rain, bait)
	var day := period == 0
	var dusk := period == 1
	var night := period == 2
	var active := [
		[day and not rain, dusk, rain, night],
		[day and not rain, day, rain, dusk],
		[day and not rain, rain, dusk, night and rain],
	]
	assert(weights.size() == 4)
	for index in range(4):
		var fish: Dictionary = Catalog.FISH[site * 4 + index]
		var expected: float = fish.weight
		if fish.rod > rod:
			expected = 0.0
		if rod == 4 and index >= 2:
			expected *= 1.75
		if active[site][index]:
			expected *= 1.6
		if bait == 1 and index == 0 or bait == 2 and index == 2:
			expected *= 2
		if bait == 4 and index == 3 and night:
			expected *= 3
		assert(is_equal_approx(weights[index], expected))
