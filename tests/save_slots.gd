extends SceneTree

const Lake = preload("res://scenes/lakeside.tscn")
const Slots = preload("res://scenes/save_slots.gd")


## 只允许在专用的空白测试目录运行，防止误写真实玩家档案。
func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/fishing-slot-test-"):
		push_error("请将 APPDATA 指向新建的 fishing-slot-test- 开头的临时目录。")
		quit(1)
		return
	for slot in range(1, Slots.COUNT + 1):
		if not Slots.read_slot(slot).is_empty:
			quit(1)
			return
	run_tests.call_deferred()


## 通过实际菜单信号验证旧档迁移、切换、备份及写入失败时的保护。
func run_tests() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "coins", 127)
	legacy.set_value("progress", "rod_level", 3)
	legacy.set_value("progress", "site", 1)
	legacy.set_value("bait", "2", 4)
	legacy.set_value("bait", "selected", 2)
	legacy.set_value("catches", preload("res://scenes/fishing_catalog.gd").FISH[0].id, 5)
	assert(legacy.save("user://fishing.cfg") == OK)
	var game = Lake.instantiate()
	root.add_child(game)
	assert(game.coins == 127 and game.active_slot == 1 and game.catches.size() == 1)
	game.home_menu.get_node("Card/Saves").pressed.emit()
	var card = game.save_card
	assert(card.is_visible_in_tree() and card.get_node("Slot2/Load").disabled)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://slots.png")
	card.get_node("Slot3/Save").pressed.emit()
	assert(game.active_slot == 1 and Slots.read_slot(3).config.get_value("progress", "coins") == 127)
	card.get_node("Slot2/New").pressed.emit()
	assert(game.active_slot == 2 and game.coins == 0 and game.is_guided)
	assert(game.catches.is_empty() and game.rod_level == 1 and game.active_site == 0)
	assert(game.equipped_bait == 0 and game.bait_stock[2] == 0 and game.achievements.completed == 0)
	game.coins = 42
	game.open_settings()
	game.settings_panel.get_node("Card/Saves").pressed.emit()
	card.get_node("Slot2/Save").pressed.emit()
	assert(Slots.read_slot(2).config.get_value("progress", "coins") == 42)
	card.get_node("Slot1/New").pressed.emit()
	assert(card.get_node("Confirm").visible and card.get_node("Slot2/New").disabled)
	card.get_node("Back").pressed.emit()
	assert(not card.get_node("Slot2/New").disabled and game.active_slot == 2)
	card.get_node("Back").pressed.emit()
	assert(game.settings_panel.visible)
	game.leave_settings()
	game.start_cast()
	game.open_settings()
	game.open_saves()
	card.get_node("Slot1/Load").pressed.emit()
	assert(game.phase == game.Phase.READY and not game.bobber.visible)
	assert(game.coins == 127 and game.rod_level == 3 and game.equipped_bait == 2)
	game.coins = 222
	assert(game.save_game())
	assert(Slots.read_slot(3).config.get_value("progress", "coins") == 127)
	game.open_settings()
	game.open_saves()
	card.get_node("Slot3/Save").pressed.emit()
	card.get_node("Confirm").pressed.emit()
	assert(Slots.read_slot(3).config.get_value("progress", "coins") == 222)
	card.get_node("Slot3/New").pressed.emit()
	card.get_node("Confirm").pressed.emit()
	assert(game.active_slot == 3 and game.coins == 0)
	game.open_settings()
	game.open_saves()
	assert(DirAccess.make_dir_absolute("user://fishing_2.pending.cfg") == OK)
	card.get_node("Slot2/New").pressed.emit()
	card.get_node("Confirm").pressed.emit()
	assert(game.active_slot == 3 and game.save_panel.visible)
	assert(Slots.read_slot(2).config.get_value("progress", "coins") == 42)
	assert(DirAccess.remove_absolute("user://fishing_2.pending.cfg") == OK)
	card.get_node("Slot2/Load").pressed.emit()
	game.stop_audio()
	await create_timer(0.12).timeout
	game.free()
	game = Lake.instantiate()
	root.add_child(game)
	assert(game.active_slot == 2 and game.coins == 42)
	assert(ConfigFile.new().save("user://fishing.cfg") == OK)
	assert(Slots.read_slot(1).is_backup)
	game.open_saves()
	game.save_card.get_node("Slot1/Load").pressed.emit()
	assert(game.coins == 127 and game.save_game())
	assert(not Slots.read_slot(1).is_backup)
	game.stop_audio()
	await create_timer(0.12).timeout
	game.free()
	assert(ConfigFile.new().save("user://fishing.cfg") == OK)
	assert(ConfigFile.new().save("user://fishing.backup.cfg") == OK)
	game = Lake.instantiate()
	root.add_child(game)
	assert(game.is_save_blocked and not game.save_game())
	game.enter_lake()
	assert(game.save_panel.visible and game.save_card.get_node("Slot1/Load").disabled)
	game.save_card.get_node("Slot2/Load").pressed.emit()
	assert(game.coins == 42 and not game.is_save_blocked)
	game.stop_audio()
	await create_timer(0.12).timeout
	game.free()
	print("存档、切换、覆盖确认、重启、损坏与写入失败检查通过")
	quit()
