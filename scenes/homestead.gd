extends RefCounted

const Catalog = preload("res://scenes/fishing_catalog.gd")
const DOCK_NAMES := ["木栈桥", "暖灯栈桥", "花圃栈桥", "湖畔小屋"]
const COSTS := [0, 60, 140, 260]
const EVENTS := [
	{"name": "漂流瓶", "line": "瓶里是阿禾写的面包饵配方。", "bait": Catalog.Bait.BREAD},
	{"name": "水獭来访", "line": "小水獭留下几只虾，钻回了水里。", "bait": Catalog.Bait.SHRIMP},
	{"name": "金羽小鸭", "line": "小鸭翻开岸边的落叶，露出了红虫。", "bait": Catalog.Bait.BLOODWORM},
]
const GIFT_SIZE := 2

var tank: Array[String] = []
var level := 0
var style := 0
var catches_left := 3
var pending := -1
var last_event := -1
var memories := [0, 0, 0]
var random := RandomNumberGenerator.new()


## 返回永久展示容量，换回早期码头外观不缩小水族箱。
func capacity() -> int:
	return 3 + level


## 每次成功捕获推进一次。优先遇见尚未收录的事件，未领取时不覆盖。
func record_catch() -> void:
	if pending >= 0:
		return
	catches_left -= 1
	if catches_left > 0:
		return
	var choices: Array[int] = []
	for index in range(EVENTS.size()):
		if memories[index] == 0:
			choices.append(index)
	if choices.is_empty():
		for index in range(EVENTS.size()):
			if index != last_event:
				choices.append(index)
	pending = choices[random.randi_range(0, choices.size() - 1)]


## 恢复当前档位。只展示已发现的有效鱼种，异常的奇遇编号不会发奖。
func read_save(config: ConfigFile, catches: Dictionary) -> void:
	var saved_level: Variant = config.get_value("homestead", "level", 0)
	if saved_level is int and saved_level >= 0 and saved_level < DOCK_NAMES.size():
		level = saved_level
	style = level
	var saved_style: Variant = config.get_value("homestead", "style", level)
	if saved_style is int and saved_style >= 0 and saved_style <= level:
		style = saved_style
	var saved_tank: Variant = config.get_value("homestead", "tank", [])
	if saved_tank is Array or saved_tank is PackedStringArray:
		for id in saved_tank:
			if tank.size() >= capacity():
				break
			if id is String and catches.has(id) and not tank.has(id):
				tank.append(id)
	for index in range(EVENTS.size()):
		var count: Variant = config.get_value("homestead", "memory_%d" % index, 0)
		if count is int and count > 0 and count <= 2147483647:
			memories[index] = count
	var previous: Variant = config.get_value("homestead", "last", -1)
	if previous is int and previous >= 0 and previous < EVENTS.size() and memories[previous] > 0:
		last_event = previous
	var remaining: Variant = config.get_value("homestead", "remaining", 3)
	if remaining is int and remaining >= 1 and remaining <= 7:
		catches_left = remaining
	var event: Variant = config.get_value("homestead", "pending", -1)
	if event is int and event >= 0 and event < EVENTS.size():
		pending = event
		catches_left = 0


## 只保存家园进度，游动位置和预览选择不写入存档。
func write_save(config: ConfigFile) -> void:
	config.set_value("homestead", "level", level)
	config.set_value("homestead", "style", style)
	config.set_value("homestead", "tank", tank)
	config.set_value("homestead", "remaining", catches_left)
	config.set_value("homestead", "pending", pending)
	config.set_value("homestead", "last", last_event)
	for index in range(EVENTS.size()):
		config.set_value("homestead", "memory_%d" % index, memories[index])
