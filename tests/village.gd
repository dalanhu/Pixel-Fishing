extends SceneTree

const Lake = preload("res://scenes/lakeside.tscn")
const Slots = preload("res://scenes/save_slots.gd")
const Catalog = preload("res://scenes/fishing_catalog.gd")
const Village = preload("res://scenes/village.gd")


## 只能在独立空白测试目录中运行，避免覆盖玩家进度。
func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/fishing-village-test-"):
		push_error("请把 APPDATA 指向新的 fishing-village-test- 开头的目录。")
		quit(1)
		return
	for slot in range(1, Slots.COUNT + 1):
		if not Slots.read_slot(slot).is_empty:
			quit(1)
			return
	run_tests.call_deferred()


## 为每个条件准备一尾合格鱼和不合格鱼，验证达标封顶、并行推进与重复委托。
func check_rules() -> void:
	var village := Village.new()
	var small := {"mm": 299, "g": 100}
	var large := {"mm": 300, "g": 101}
	var valid := [[1, 0, 4, 0], [5, 8, 9, 4], [8, 1, 2, 1]]
	var invalid := [[4, 1, 4, -1], [0, 8, 8, 0], [1, 1, 1, 0]]
	village.record_catch(Catalog.FISH[0], small, 0, false)
	assert(village.progress == [-1, -1, -1])
	for person in range(3):
		for stage in range(4):
			village.delivered[person] = stage
			village.progress[person] = 0
			var request := village.current(person)
			var wrong: int = invalid[person][stage]
			if wrong >= 0:
				village.record_catch(Catalog.FISH[wrong], small, 0, false)
				assert(village.progress[person] == 0, request.title)
			for count in range(request.target + 1):
				village.record_catch(Catalog.FISH[valid[person][stage]], large, 2, true)
				assert(village.progress[person] == mini(count + 1, request.target), request.title)
			var config := ConfigFile.new()
			village.write_save(config)
			var restored := Village.new()
			restored.read_save(config)
			assert(restored.ready_resident() == person and restored.current(person) == request)
			village.progress[person] = -1
		village.delivered[person] += 1
		assert(village.current(person) == Village.REQUESTS[person].back())
	village.delivered = [2, 1, 1]
	village.progress = [0, 0, 0]
	village.record_catch(Catalog.FISH[0], large, 2, true)
	assert(village.progress == [1, 1, 1])
	var broken := ConfigFile.new()
	broken.set_value("village", "progress_0", 999)
	broken.set_value("village", "done_1", -20)
	broken.set_value("village", "progress_2", "坏字段")
	village = Village.new()
	village.read_save(broken)
	assert(village.delivered == [0, 0, 0] and village.progress == [-1, -1, -1])


## 在真实场景接取、跨档、领奖，模拟写盘失败，检查金币、库存与委托一同回滚。
func run_tests() -> void:
	check_rules()
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "coins", 40)
	legacy.set_value("catches", "crucian", 8)
	legacy.set_value("settings", "muted", true)
	assert(Slots.write_slot(1, legacy) == OK)
	var game = Lake.instantiate()
	root.add_child(game)
	game.enter_lake()
	game.set_process(false)
	assert(game.village.progress == [-1, -1, -1] and game.coins == 40)
	game.village_button.pressed.emit()
	var action = game.village_page.get_node("Board/Action")
	assert(DirAccess.make_dir_absolute("user://fishing.pending.cfg") == OK)
	action.pressed.emit()
	assert(game.village.progress[0] == -1)
	assert(DirAccess.remove_absolute("user://fishing.pending.cfg") == OK)
	action.pressed.emit()
	action.pressed.emit()
	assert(game.panel == game.Menu.CLOSED and game.village.progress[0] == 0)
	game.start_cast()
	game.use_action()
	assert(game.village.misses == 1 and game.village.progress[0] == 0)
	game.start_cast()
	game.open_travel()
	game.choose_site(1)
	assert(game.village.withdrawn == 1 and game.village.progress[0] == 0)
	game.open_travel()
	game.choose_site(0)
	for index in range(2):
		game.start_cast()
		game.start_bite()
		game.hooked_fish = Catalog.FISH[0]
		game.use_action()
	assert(game.village.ready_resident() == 0 and game.coins == 56)
	assert(game.village.casts == 4 and game.village.caught == 2 and game.village.fish_income == 16)
	assert(game.village.heaviest.g == game.records.entries.crucian.heaviest)
	game.open_settings()
	game.open_saves()
	game.apply_slot(3, "保存")
	assert(game.village.casts == 4)
	game.apply_slot(2, "新建")
	assert(game.village.casts == 0 and game.village.progress == [-1, -1, -1])
	game.open_settings()
	game.open_saves()
	game.apply_slot(1, "读取")
	assert(game.village.ready_resident() == 0 and game.village.casts == 0)
	game.village_button.pressed.emit()
	assert(DirAccess.make_dir_absolute("user://fishing.pending.cfg") == OK)
	action.pressed.emit()
	assert(game.village.ready_resident() == 0 and game.coins == 56 and game.bait_stock[1] == 0)
	assert(game.village.rewards == 0 and game.village.handed_in == 0)
	assert(DirAccess.remove_absolute("user://fishing.pending.cfg") == OK)
	action.pressed.emit()
	action.pressed.emit()
	assert(game.coins == 64 and game.bait_stock[1] == 2 and game.equipped_bait == 0)
	assert(game.village.rewards == 8 and game.village.handed_in == 1)
	assert(game.village.delivered[0] == 1 and game.village.progress[0] == -1)
	assert(Slots.read_slot(3).config.get_value("village", "progress_0") == 2)
	assert(Slots.read_slot(1).config.get_value("village", "progress_0") == -1)
	game.free()
	print("渔村通过：12 件委托、同时推进、旧档、另存、切档、领奖与写入失败回滚。")
	quit()
