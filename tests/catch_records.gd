extends SceneTree

const Records = preload("res://scenes/catch_records.gd")
const Catalog = preload("res://scenes/fishing_catalog.gd")


## 使用固定随机种子验证每种鱼的体型、独立纪录、旧档和异常记录，不访问玩家文件。
func _initialize() -> void:
	var records := Records.new()
	records.random.seed = 110
	for fish in Catalog.FISH:
		var limits: Vector3i = Records.SIZES[fish.id]
		for index in range(100):
			var sample := records.measure(fish.id, index == 0)
			assert(sample.mm >= limits.x and sample.mm <= limits.y)
			assert(sample.g > 0 and sample.g <= ceili(limits.z * 1.15))
			assert(records.entries[fish.id].history.size() <= 3)

	var book := Records.new()
	var config := ConfigFile.new()
	var counts := {"crucian": 8}
	book.read_save(config, counts)
	assert(book.entries.is_empty())
	book.register_catch("crucian", false, 230, 250)
	assert(book.entries.crucian.first.is_empty())
	assert(book.register_catch("crucian", false, 235, 245).label == "最长纪录")
	assert(book.register_catch("crucian", false, 232, 260).label == "最重纪录")
	assert(book.register_catch("crucian", false, 235, 260).label.is_empty())
	assert(book.register_catch("crucian", false, 313, 600).label == "双纪录")
	assert(not book.is_giant("crucian", 312) and book.is_giant("crucian", 313))
	assert(book.entries.crucian.history.size() == 3)
	config.set_value("fish_records", "crucian", book.entries.crucian)
	var restored := Records.new()
	restored.read_save(config, counts)
	assert(restored.entries == book.entries)
	config.set_value("fish_records", "crucian", {"history": [null], "longest": "异常"})
	var damaged := Records.new()
	damaged.read_save(config, counts)
	assert(damaged.entries.is_empty())
	print("渔获尺寸与纪录检查通过")
	quit()
