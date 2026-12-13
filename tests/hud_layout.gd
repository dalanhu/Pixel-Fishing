extends SceneTree

const Lake = preload("res://scenes/lakeside.tscn")


## 声音开关和渔获会触发自动存档，测试只允许在独立目录中运行。
func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/fishing-hud-test-"):
		push_error("请把 APPDATA 指向新的 fishing-hud-test- 开头的目录。")
		quit(1)
		return
	run_tests.call_deferred()


## 按逻辑坐标发送一次完整点击，验证实际命中和事件拦截。
func click_at(point: Vector2) -> void:
	for is_pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_pressed
		root.push_input(event, true)


## 发送指定键的按下和松开，让界面执行正常的焦点导航。
func press_key(code: Key) -> void:
	for is_pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = is_pressed
		root.push_input(event, true)


## 在有图形窗口时保存放大三倍的游戏画面，供检查字体和角标。
func capture_preview(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var preview := root.get_texture().get_image()
	preview.resize(960, 540, Image.INTERPOLATE_NEAREST)
	preview.save_png("user://" + filename + ".png")


## 验证正式场景的布局、菜单导航、暂停和横屏触控入口。
func run_tests() -> void:
	var game = Lake.instantiate()
	root.add_child(game)
	game.enter_lake()
	game.set_process(false)
	game.coins = 1234567
	game.achievements.selected_title = "三水名家"
	game.achievements.unread.append("catch_1")
	game.village.progress[0] = 2
	game.equipped_bait = game.Catalog.Bait.BREAD
	game.bait_stock[1] = 5
	game.update_hud()
	game.journal_button.text = "图鉴 12/12"
	await process_frame
	await process_frame
	var buttons: Array = game.hud.get_node("Actions").find_children("*", "Button", true, false)
	var positions := [8, 41, 104, 155, 214, 246, 282]
	var widths := [30, 60, 44, 56, 29, 29, 30]
	assert(buttons.size() == 7)
	assert(game.coin_label.text == "金币 1234567")
	assert(game.journal_button.get_node("Unread").visible and game.village_button.get_node("Alert").visible)
	await capture_preview("desktop")
	buttons.front().grab_focus()
	for index in range(7):
		var bounds: Rect2 = buttons[index].get_global_rect()
		assert(bounds == Rect2(positions[index], 19, widths[index], 18), str(bounds))
		assert(buttons[index].has_focus(), str(root.gui_get_focus_owner()))
		if index < 6:
			press_key(KEY_TAB)
	press_key(KEY_ENTER)
	await process_frame
	assert(game.dropdown.visible and not game.guide.visible)
	await capture_preview("menu")
	press_key(KEY_TAB)
	var was_muted: bool = game.is_muted
	press_key(KEY_ENTER)
	assert(game.is_muted != was_muted and game.dropdown.visible)
	press_key(KEY_SPACE)
	assert(game.phase == game.Phase.READY)
	press_key(KEY_ESCAPE)
	assert(game.menu_button.has_focus() and game.guide.visible)
	press_key(KEY_ESCAPE)
	assert(game.panel == game.Menu.SETTINGS)
	press_key(KEY_ESCAPE)
	click_at(Vector2(293, 26))
	assert(game.dropdown.visible)
	click_at(Vector2(260, 165))
	assert(not game.dropdown.visible and game.phase == game.Phase.READY)
	click_at(Vector2(293, 26))
	click_at(Vector2(293, 26))
	assert(not game.dropdown.visible)
	click_at(Vector2(293, 26))
	click_at(Vector2(250, 55))
	assert(game.panel == game.Menu.CHARACTER and not game.dropdown.visible)
	press_key(KEY_ESCAPE)
	click_at(Vector2(293, 26))
	click_at(Vector2(250, 96))
	assert(game.panel == game.Menu.SETTINGS and not game.dropdown.visible)
	press_key(KEY_ESCAPE)
	game.coins = 0
	click_at(Vector2(127, 26))
	assert(game.panel == game.Menu.SHOP)
	game.browse_equipment(1)
	assert(game.buy_button.disabled)
	press_key(KEY_ESCAPE)
	click_at(Vector2(67, 26))
	assert(game.panel == game.Menu.BAIT)
	press_key(KEY_ESCAPE)
	game.coins = 123456789012345
	game.update_hud()
	assert(game.coin_label.text.ends_with("亿"))
	game.coins = 327
	game.is_muted = true
	press_key(KEY_SPACE)
	assert(game.phase == game.Phase.WAITING)
	click_at(Vector2(20, 26))
	assert(game.panel == game.Menu.TRAVEL and game.panel_detail.text.contains("收回"))
	press_key(KEY_ESCAPE)
	for phase in [game.Phase.WAITING, game.Phase.BITE, game.Phase.STRUGGLE, game.Phase.RESULT]:
		assert(game.phase == phase)
		var remaining: float = game.time_remaining
		var elapsed: float = game.environment_elapsed
		game.is_space_held = true
		game.is_button_held = true
		click_at(Vector2(293, 26))
		game._process(5.0)
		assert(game.dropdown.visible and game.environment_elapsed > elapsed)
		assert(game.phase == phase and game.time_remaining == remaining and game.struggle_elapsed == 0)
		assert(not game.is_space_held and not game.is_button_held)
		press_key(KEY_ESCAPE)
		match phase:
			game.Phase.WAITING:
				game.start_bite()
				game.hooked_fish = game.Catalog.FISH[7]
			game.Phase.BITE:
				game.use_action()
			game.Phase.STRUGGLE:
				game.catch_fish(game.hooked_fish)
	game.set_ready()
	game.apply_touch_layout()
	game.update_touch_bounds()
	game.set_compact_touch_layout(false)
	game.update_hud()
	await process_frame
	await process_frame
	await capture_preview("touch")
	assert(game.action.size.y == 24 and game.reel_button.size.y == 24)
	assert(game.menu_button.get_node("Alert").visible)
	if not game.dropdown.is_ancestor_of(game.journal_button):
		var touch_positions := [8, 58, 136, 198, 268]
		var touch_widths := [44, 72, 56, 64, 44]
		var touch_buttons: Array = game.hud.get_node("Actions").find_children("*", "Button", true, false)
		for index in range(5):
			var bounds: Rect2 = touch_buttons[index].get_global_rect()
			assert(bounds == Rect2(touch_positions[index], 16, touch_widths[index], 24), str(bounds))
	click_at(Vector2(290, 26))
	await process_frame
	await capture_preview("touch_menu")
	click_at(game.village_button.get_global_rect().get_center())
	assert(game.panel == game.Menu.VILLAGE and not game.dropdown.visible)
	press_key(KEY_ESCAPE)
	game.set_compact_touch_layout(true)
	game.achievements.unread.append("catch_1")
	game.refresh_badges()
	await process_frame
	await process_frame
	assert(game.menu_button.get_node("Unread").visible)
	assert(game.menu_button.get_global_rect() == Rect2(252, 16, 60, 24))
	click_at(Vector2(290, 26))
	await process_frame
	await capture_preview("compact")
	click_at(game.journal_button.get_global_rect().get_center())
	assert(game.panel == game.Menu.JOURNAL)
	press_key(KEY_ESCAPE)
	game.set_compact_touch_layout(false)
	await process_frame
	await process_frame
	assert(game.journal_button.get_global_rect() == Rect2(198, 16, 64, 24))
	print("湖边布局、输入和五阶段暂停测试通过")
	quit()

