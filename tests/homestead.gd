extends SceneTree

const Lake = preload("res://scenes/lakeside.tscn")
const Slots = preload("res://scenes/save_slots.gd")
const Home = preload("res://scenes/homestead.gd")
const Page = preload("res://scenes/homestead_page.gd")
const Catalog = preload("res://scenes/fishing_catalog.gd")


## 只允许在空白的临时档位目录中运行，避免改动玩家的存档。
func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/fishing-homestead-test-"):
		push_error("请把 APPDATA 指向独立的 fishing-homestead-test- 开头的目录。")
		quit(1)
		return
	for slot in range(1, Slots.COUNT + 1):
		if not Slots.read_slot(slot).is_empty:
			quit(1)
			return
	run_tests.call_deferred()


## 校验非法字段、重复鱼种、未发现鱼种和超过容量的列表。
func check_invalid_save() -> void:
	var config := ConfigFile.new()
	config.set_value("homestead", "level", 100)
	config.set_value("homestead", "style", -1)
	config.set_value("homestead", "tank", [12, "perch", "perch", "trout", "minnow", "bream", "koi"])
	config.set_value("homestead", "pending", 3)
	config.set_value("homestead", "memory_0", -1)
	config.set_value("homestead", "remaining", "异常")
	var home := Home.new()
	home.read_save(config, {"perch": 1, "minnow": 2, "bream": 1, "koi": 1})
	assert(home.style == 0 and home.capacity() == 3)
	assert(home.tank == ["perch", "minnow", "bream"])
	assert(home.pending == -1 and home.memories == [0, 0, 0] and home.catches_left == 3)


## 从旧配置进入场景，验证建设与收礼失败时的回滚、独立档位和奇遇循环。
func run_tests() -> void:
	check_invalid_save()
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "coins", 59)
	legacy.set_value("settings", "muted", true)
	legacy.set_value("catches", "perch", 5)
	legacy.set_value("village", "progress_0", 1)
	assert(Slots.write_slot(1, legacy) == OK)
	var game = Lake.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.enter_lake()
	game.open_panel(game.Menu.HOMESTEAD)
	var home = game.homestead
	assert(home.tank.is_empty() and game.village.progress[0] == 1)
	game.confirm_homestead(Page.Tab.TANK, 0)
	assert(home.tank.is_empty())
	game.confirm_homestead(Page.Tab.TANK, 1)
	assert(home.tank == ["perch"] and game.catches.perch == 5 and game.coins == 59)
	game.confirm_homestead(Page.Tab.DOCK, 1)
	assert(home.level == 0 and game.coins == 59)
	game.coins = 460
	game.confirm_homestead(Page.Tab.DOCK, 2)
	assert(home.level == 0 and game.coins == 460)
	assert(DirAccess.make_dir_absolute("user://fishing.pending.cfg") == OK)
	game.confirm_homestead(Page.Tab.TANK, 1)
	game.confirm_homestead(Page.Tab.DOCK, 1)
	assert(home.tank == ["perch"] and home.level == 0 and home.style == 0 and game.coins == 460)
	assert(DirAccess.remove_absolute("user://fishing.pending.cfg") == OK)
	for level in range(1, 4):
		game.confirm_homestead(Page.Tab.DOCK, level)
		assert(home.style == level and home.capacity() == level + 3)
	assert(game.coins == 0)
	game.confirm_homestead(Page.Tab.DOCK, 1)
	assert(home.style == 1 and home.capacity() == 6 and game.coins == 0)
	game.close_panel()
	game.start_cast()
	game.use_action()
	assert(home.catches_left == 3)
	for index in range(3):
		game.start_cast()
		game.start_bite()
		game.hooked_fish = Catalog.FISH[0]
		game.use_action()
	assert(home.pending >= 0 and game.encounter.visible)
	assert(game.coins == 24 and game.village.ready_resident() == 0)
	var guest: int = home.pending
	var bait: int = Home.EVENTS[guest].bait
	home.record_catch()
	assert(home.pending == guest)
	game.open_settings()
	game.open_saves()
	game.apply_slot(3, "保存")
	game.apply_slot(2, "新建")
	assert(game.homestead.tank.is_empty() and game.homestead.level == 0 and game.homestead.pending == -1)
	assert(not game.encounter.visible and game.get_node("Dock").style == 0)
	game.open_settings()
	game.open_saves()
	game.apply_slot(1, "读取")
	home = game.homestead
	assert(home.tank == ["perch"] and home.level == 3 and home.style == 1)
	assert(home.pending == guest and game.encounter.visible)
	game.open_encounter()
	assert(DirAccess.make_dir_absolute("user://fishing.pending.cfg") == OK)
	game.confirm_homestead(Page.Tab.EVENTS, guest)
	assert(home.pending == guest and home.memories[guest] == 0 and game.bait_stock[bait] == 0)
	assert(DirAccess.remove_absolute("user://fishing.pending.cfg") == OK)
	game.confirm_homestead(Page.Tab.EVENTS, guest)
	game.confirm_homestead(Page.Tab.EVENTS, guest)
	assert(home.pending == -1 and game.bait_stock[bait] == 2 and game.equipped_bait == 0)
	assert(Slots.read_slot(3).config.get_value("homestead", "pending") == guest)
	assert(Slots.read_slot(1).config.get_value("homestead", "pending") == -1)
	home.random.seed = 140
	for cycle in range(8):
		var interval: int = home.catches_left
		assert(interval >= 4 and interval <= 7)
		for count in range(interval):
			assert(home.pending == -1)
			home.record_catch()
		assert(home.pending >= 0 and home.pending != home.last_event)
		game.confirm_homestead(Page.Tab.EVENTS, home.pending)
		if cycle == 1:
			assert(home.memories == [1, 1, 1])
	game.free()
	print("湖畔家园通过：旧档、容量、扣款、换装、奇遇、另存、切档与写入失败回滚。")
	quit()
