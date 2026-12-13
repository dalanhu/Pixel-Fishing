extends Node2D

const Catalog = preload("res://scenes/fishing_catalog.gd")
const CatchRecords = preload("res://scenes/catch_records.gd")
const AchievementCatalog = preload("res://scenes/achievement_catalog.gd")
const SaveSlots = preload("res://scenes/save_slots.gd")
const Village = preload("res://scenes/village.gd")
const Homestead = preload("res://scenes/homestead.gd")
const HomePage = preload("res://scenes/homestead_page.gd")
const DAYLIGHT_NAMES := ["白昼", "黄昏", "夜晚"]
const BOBBER_TARGETS := [Vector2(163, 128), Vector2(185, 122), Vector2(200, 128)]
const WAIT_MINIMUM := 2.1
const WAIT_MAXIMUM := 4.6

enum Phase { READY, WAITING, BITE, STRUGGLE, RESULT }
enum Menu { CLOSED, JOURNAL, TRAVEL, SHOP, CHARACTER, HOME, SETTINGS, ACHIEVEMENTS, BAIT, SAVES, VILLAGE, HOMESTEAD }

var covered_controls: Array[CanvasItem] = []
var phase := Phase.READY
var panel := Menu.CLOSED
var time_remaining := 0.0
var bite_duration := 0.0
var hooked_fish: Dictionary = {}
var reel_progress := 0.0
var line_tension := 0.0
var struggle_elapsed := 0.0
var is_space_held := false
var is_button_held := false
var environment_elapsed := 0.0
var active_site := 0
var journal_site := 0
var coins := 0
var rod_level := 1
var unlocked_rod_level := 1
var outfit_index := 0
var selection_index := 0
var cast_rod_level := 1
var bait_stock := [0, 0, 0, 0, 0]
var equipped_bait: int = Catalog.Bait.WORM
var cast_bait: int = Catalog.Bait.WORM
var cast_period := 0
var was_raining := false
var reaction_seconds := -1.0
var had_struggle := false
var peak_tension := 0.0
var achievements := AchievementCatalog.new()
var village := Village.new()
var homestead := Homestead.new()
var notice_remaining := 0.0
var is_village_notice := false
var catches: Dictionary = {}
var records := CatchRecords.new()
var is_guided := true
var has_checked_journal := false
var selected_fish_row: Label
var is_muted := false
var is_fullscreen := false
var has_started := false
var settings_origin := Menu.HOME
var active_slot := 1
var is_save_blocked := false
var save_origin := Menu.HOME
var pending_slot := 0
var pending_action := ""
var is_quitting := false
var random := RandomNumberGenerator.new()

@onready var lake_effects: Node2D = $LakeEffects
@onready var angler: Sprite2D = $Angler
@onready var motion = $AnglerMotion
@onready var bobber: Node2D = $Bobber
@onready var hud: Control = $Interface/HUD
@onready var preparation: HBoxContainer = $Interface/HUD/Actions/Preparation
@onready var bait_button: Button = $Interface/HUD/Actions/Preparation/Bait
@onready var journal_button: Button = $Interface/HUD/Actions/Life/Journal
@onready var village_button: Button = $Interface/HUD/Actions/Life/Village
@onready var homestead_button: Button = $Interface/HUD/Actions/Life/Homestead
@onready var menu_button: Button = $Interface/HUD/Actions/Menu
@onready var dropdown: Control = $Interface/HUD/Dropdown
@onready var menu_items: VBoxContainer = $Interface/HUD/Dropdown/Card/Items
@onready var coin_label: Label = $Interface/HUD/Status/Coins
@onready var action: Button = $Interface/HUD/Action
@onready var status_title: Label = $Interface/HUD/StatusTitle
@onready var status_detail: Label = $Interface/HUD/StatusDetail
@onready var bite_meter: ProgressBar = $Interface/HUD/BiteMeter
@onready var catch_portrait: Sprite2D = $Interface/HUD/CatchPortrait
@onready var discovery: Panel = $Interface/HUD/Discovery
@onready var result_card: Panel = $Interface/HUD/Result
@onready var guide: Panel = $Interface/HUD/Guide
@onready var fish_detail: Control = $Interface/Modal/FishDetail
@onready var struggle_display: Panel = $Interface/HUD/Struggle
@onready var tension_meter: ProgressBar = $Interface/HUD/Struggle/Tension
@onready var progress_meter: ProgressBar = $Interface/HUD/Struggle/Progress
@onready var reel_button: Button = $Interface/HUD/Reel
@onready var modal: Control = $Interface/Modal
@onready var achievement_page: Control = $Interface/Modal/Achievements
@onready var village_page: Control = $Interface/Modal/Village
@onready var home_page: HomePage = $Interface/Modal/Homestead
@onready var encounter: Button = $Interface/HUD/Encounter
@onready var achievement_tab: Button = $Interface/Modal/AchievementTab
@onready var notice: Panel = $Interface/HUD/AchievementNotice
@onready var save_panel: Control = $Interface/Saves
@onready var save_card: Panel = $Interface/Saves/Card
@onready var home_menu: Control = $Interface/Home
@onready var settings_panel: Control = $Interface/SettingsPanel
@onready var panel_title: Label = $Interface/Modal/Title
@onready var panel_detail: Label = $Interface/Modal/Detail
@onready var panel_rows: Control = $Interface/Modal/Rows
@onready var silhouette_material: Material = $Interface/Modal/Rows/Fish1/Icon.material
@onready var site_choices: Control = $Interface/Modal/Sites
@onready var stock_button: Button = $Interface/Modal/Stock
@onready var equip_bait_button: Button = $Interface/Modal/EquipBait
@onready var buy_button: Button = $Interface/Modal/Buy
@onready var outfit_preview: Panel = $Interface/Modal/Outfits
@onready var music: AudioStreamPlayer = $Music
@onready var cast_sound: AudioStreamPlayer = $CastSound
@onready var bite_sound: AudioStreamPlayer = $BiteSound
@onready var catch_sound: AudioStreamPlayer = $CatchSound


## 连接界面操作、读入存档，并显示当前地点。
func _ready() -> void:
	# 在界面实例加载后连接按钮，确保导出时仍能找到子场景中的控件。
	action.pressed.connect(use_action)
	reel_button.button_down.connect(func() -> void: is_button_held = true)
	reel_button.button_up.connect(func() -> void: is_button_held = false)
	get_window().focus_exited.connect(clear_reel_input)
	menu_button.get_node("Selected").add_theme_stylebox_override("panel", menu_button.get_theme_stylebox("focus"))
	menu_button.pressed.connect(open_dropdown)
	dropdown.gui_input.connect(handle_dropdown_background)
	journal_button.pressed.connect(open_journal)
	village_button.pressed.connect(open_panel.bind(Menu.VILLAGE))
	homestead_button.pressed.connect(open_panel.bind(Menu.HOMESTEAD))
	encounter.pressed.connect(open_encounter)
	home_page.confirmed.connect(confirm_homestead)
	village_page.request_pressed.connect(confirm_request)
	village_page.return_to_lake.connect(close_panel)
	guide.get_node("Skip").pressed.connect(skip_guide)
	notice.visibility_changed.connect(update_guide)
	fish_detail.get_node("Back").pressed.connect(return_to_list)
	for row in panel_rows.get_children():
		row.get_node("View").pressed.connect(show_fish_detail.bind(row))
	achievement_tab.pressed.connect(open_panel.bind(Menu.ACHIEVEMENTS))
	modal.get_node("JournalTab").pressed.connect(open_panel.bind(Menu.JOURNAL))
	achievement_page.page_read.connect(refresh_badges)
	achievement_page.title_confirmed.connect(confirm_title)
	preparation.get_node("Shop").pressed.connect(open_shop)
	preparation.get_node("Travel").pressed.connect(open_travel)
	menu_items.get_node("Sound").pressed.connect(toggle_sound)
	menu_items.get_node("Settings").pressed.connect(open_settings)
	home_menu.get_node("Card/Play").pressed.connect(enter_lake)
	home_menu.get_node("Card/Settings").pressed.connect(open_settings)
	home_menu.get_node("Card/Exit").pressed.connect(quit_game)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(quit_game)
	settings_panel.get_node("Card/Audio").pressed.connect(toggle_sound)
	settings_panel.get_node("Card/Display").pressed.connect(toggle_fullscreen)
	settings_panel.get_node("Card/Home").pressed.connect(show_home)
	settings_panel.get_node("Card/Back").pressed.connect(leave_settings)
	modal.get_node("Close").pressed.connect(close_panel)
	menu_items.get_node("Character").pressed.connect(open_character)
	modal.get_node("Previous").pressed.connect(browse_equipment.bind(-1))
	modal.get_node("Next").pressed.connect(browse_equipment.bind(1))
	bait_button.pressed.connect(open_bait_shop)
	stock_button.pressed.connect(confirm_bait.bind(true))
	equip_bait_button.pressed.connect(confirm_bait.bind(false))
	buy_button.pressed.connect(confirm_equipment)
	for site_index in range(site_choices.get_child_count()):
		var site_button: Button = site_choices.get_child(site_index)
		site_button.pressed.connect(choose_site.bind(site_index))

	home_menu.get_node("Card/Saves").pressed.connect(open_saves)
	settings_panel.get_node("Card/Saves").pressed.connect(open_saves)
	save_card.get_node("Back").pressed.connect(leave_saves)
	save_card.get_node("Confirm").pressed.connect(func() -> void: apply_slot(pending_slot, pending_action))
	for slot in range(1, SaveSlots.COUNT + 1):
		var row := save_card.get_node("Slot%d" % slot)
		row.get_node("Load").pressed.connect(select_slot.bind(slot, "读取"))
		row.get_node("Save").pressed.connect(select_slot.bind(slot, "保存"))
		row.get_node("New").pressed.connect(select_slot.bind(slot, "新建"))

	active_slot = SaveSlots.get_last_slot()
	var entry := SaveSlots.read_slot(active_slot)
	if entry.config != null:
		load_game(entry.config)
	else:
		is_save_blocked = not entry.is_empty
		achievements.refresh_metrics(catches, unlocked_rod_level)
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		apply_touch_layout()
		get_viewport().size_changed.connect(update_touch_bounds)
		update_touch_bounds()
	else:
		get_window().min_size = Vector2i(640, 360)
	if is_fullscreen:
		get_window().mode = Window.MODE_FULLSCREEN
	update_hud()
	update_environment()
	set_ready()
	show_home()
	if not is_muted and DisplayServer.get_name() != "headless":
		music.play()


## 关闭窗口或退出菜单时提交已读标记，留出短暂时间让音频线程释放正在播放的提示音。
func quit_game() -> void:
	if is_quitting:
		return
	is_quitting = true
	process_mode = Node.PROCESS_MODE_DISABLED
	if achievements.has_unread_changes:
		save_game()
	stop_audio()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()


## 重载场景时也要停止循环播放，避免旧场景继续发声。
func _exit_tree() -> void:
	stop_audio()


## 停止湖边的循环音乐和所有单次音效。
func stop_audio() -> void:
	music.stop()
	cast_sound.stop()
	bite_sound.stop()
	catch_sound.stop()


## 推进环境与钓鱼计时。打开菜单时暂停钓鱼计时。
func _process(delta: float) -> void:
	var previous_period := int(environment_elapsed / 50.0)
	var previous_weather := int(environment_elapsed / 33.0)
	environment_elapsed += delta
	if previous_period != int(environment_elapsed / 50.0) or previous_weather != int(environment_elapsed / 33.0):
		update_environment()

	if panel != Menu.CLOSED or dropdown.visible:
		return
	if notice_remaining > 0.0 or not achievements.notices.is_empty() or not village.reminder.is_empty():
		update_notice(delta)
	if phase == Phase.STRUGGLE:
		if get_window().has_focus():
			update_struggle(delta)
		return
	motion.advance(delta)
	if phase != Phase.WAITING and phase != Phase.BITE:
		return

	time_remaining = maxf(time_remaining - delta, 0.0)
	if phase == Phase.BITE:
		bite_meter.value = time_remaining / bite_duration
	if time_remaining > 0.0:
		return
	if phase == Phase.WAITING:
		start_bite()
		return
	show_miss("鱼跑了", "浮漂剧烈摆动时收竿。")


## 空格触发当前钓鱼动作，Esc 关闭菜单。已获得焦点的菜单按钮保留系统键盘行为。
func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if panel == Menu.CLOSED and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		if dropdown.visible:
			return
	if event.echo:
		if dropdown.visible:
			get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_SPACE and not event.pressed:
		is_space_held = false
		return
	if not event.pressed:
		return
	if dropdown.visible:
		if event.keycode == KEY_ESCAPE:
			close_dropdown()
		elif event.keycode in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			var choices := menu_items.find_children("*", "Button", true, false)
			var index := choices.find(get_viewport().gui_get_focus_owner())
			var step := 1
			if event.shift_pressed or event.keycode in [KEY_UP, KEY_LEFT]:
				step = -1
			choices[wrapi(index + step, 0, choices.size())].grab_focus()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_ESCAPE:
		match panel:
			Menu.HOME:
				return
			Menu.SAVES:
				leave_saves()
			Menu.SETTINGS:
				leave_settings()
			Menu.CLOSED:
				open_settings()
			_:
				if fish_detail.is_visible_in_tree():
					return_to_list()
				else:
					close_panel()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_SPACE and panel == Menu.CLOSED:
		use_action()
		is_space_held = phase == Phase.STRUGGLE


## 根据当前阶段抛竿、提前收竿或捕获鱼。
func use_action() -> void:
	if panel != Menu.CLOSED or dropdown.visible:
		return
	match phase:
		Phase.READY, Phase.RESULT:
			start_cast()
		Phase.WAITING:
			show_miss("收竿太早了", "等到浮漂摆动再收竿。")
		Phase.BITE:
			reaction_seconds = bite_duration - time_remaining
			if hooked_fish.rarity < 2:
				catch_fish(hooked_fish)
				return
			phase = Phase.STRUGGLE
			guide.hide()
			reel_progress = 0.0
			line_tension = 0.2
			had_struggle = true
			peak_tension = line_tension
			struggle_elapsed = 0.0
			bite_meter.hide()
			action.hide()
			reel_button.show()
			struggle_display.show()
			status_title.text = hooked_fish.name
			status_title.modulate = Catalog.RARITY_COLORS[hooked_fish.rarity]
			motion.play(motion.State.REEL_FIGHT)
			update_struggle(0.0)


## 按住收线会拉近鱼并增加张力。松开后张力回落，鱼会游远一点。
## delta 是本帧秒数，升级鱼竿会减轻张力并加快收线。
func update_struggle(delta: float) -> void:
	struggle_elapsed += delta
	var is_reeling := is_space_held or is_button_held
	var behavior := Catalog.struggle(hooked_fish.id, struggle_elapsed)
	if is_reeling:
		var pull: float = behavior.pull
		line_tension += delta * (pull - 0.04 * (cast_rod_level - 2))
		reel_progress += delta * (0.28 + 0.025 * (cast_rod_level - 2))
	else:
		line_tension = maxf(0.0, line_tension - delta * 0.68)
		reel_progress = maxf(0.0, reel_progress - delta * 0.04)

	# 成功或断线的最后一帧也参与峰值统计。
	peak_tension = maxf(peak_tension, line_tension)
	if line_tension >= 1.0:
		show_miss("鱼线断了", "下次张力升高时松开。")
		return
	if reel_progress >= 1.0:
		catch_fish(hooked_fish)
		return
	motion.advance(delta, is_reeling, line_tension, behavior.pull)
	progress_meter.value = reel_progress
	tension_meter.value = line_tension
	tension_meter.modulate = Color.WHITE
	status_detail.text = behavior.hint
	if line_tension >= 0.7:
		tension_meter.modulate = Color("#ff806b")
		status_detail.text = "张力过高！快松开"
	var landing_point := Vector2(121, 138)
	lake_effects.bobber_target = BOBBER_TARGETS[active_site].lerp(landing_point, reel_progress)


## 失焦或打开菜单时释放收线输入，避免返回后仍在拉线。
func clear_reel_input() -> void:
	is_space_held = false
	is_button_held = false


## 结束拉扯并恢复普通抛竿按钮。
func finish_struggle() -> void:
	clear_reel_input()
	motion.play(motion.State.REST)
	lake_effects.is_biting = false
	hooked_fish = {}
	struggle_display.hide()
	reel_button.hide()
	action.show()


## 进入抛竿状态，并根据鱼竿等级缩短上钩等待时间。
func start_cast() -> void:
	# 一竿使用抛投时的装备数值，菜单换竿从下一次抛投生效。
	cast_bait = equipped_bait
	if cast_bait != Catalog.Bait.WORM:
		bait_stock[cast_bait] -= 1
		if bait_stock[cast_bait] == 0:
			equipped_bait = Catalog.Bait.WORM
		if not save_game():
			bait_stock[cast_bait] += 1
			equipped_bait = cast_bait
			return
		update_hud()
	cast_rod_level = rod_level
	cast_period = lake_effects.time_of_day
	was_raining = lake_effects.is_raining
	reaction_seconds = -1.0
	had_struggle = false
	peak_tension = 0.0
	phase = Phase.WAITING
	encounter.hide()
	village.casts += 1
	time_remaining = random.randf_range(WAIT_MINIMUM, WAIT_MAXIMUM) - 0.25 * (cast_rod_level - 1)
	motion.play(motion.State.REST)
	lake_effects.start_cast(BOBBER_TARGETS[active_site])
	bite_meter.hide()
	catch_portrait.hide()
	discovery.hide()
	result_card.hide()
	update_guide()
	action.text = "收竿"
	status_title.text = "等待咬钩"
	status_title.modulate = Color.WHITE
	status_detail.text = "%s · 留意浮漂" % Catalog.BAIT_NAMES[cast_bait]
	if cast_bait != equipped_bait:
		status_detail.text = "%s用尽 · 下竿用蚯蚓" % Catalog.BAIT_NAMES[cast_bait]
	if not is_muted:
		cast_sound.play()


## 给出文字、浮漂、声音和进度条提示，鱼竿等级越高，收竿时间越充裕。
func start_bite() -> void:
	notice.hide()
	phase = Phase.BITE
	update_guide()
	hooked_fish = Catalog.choose_fish(active_site, cast_rod_level, cast_period, was_raining, cast_bait)
	bite_duration = 2.2 + 0.3 * (cast_rod_level - 1)
	time_remaining = bite_duration
	lake_effects.is_biting = true
	motion.play(motion.State.HOOK_TUG)
	status_title.text = "鱼儿上钩！"
	status_title.modulate = Color("#ffdc89")
	status_detail.text = "现在收竿"
	bite_meter.value = 1.0
	bite_meter.show()
	if not is_muted:
		bite_sound.play()


## 结算已经钩住的鱼。fish 为本次鱼种资料，首次捕获时展示图鉴卡。
func catch_fish(fish: Dictionary) -> void:
	if phase != Phase.BITE and phase != Phase.STRUGGLE:
		return
	finish_struggle()
	var is_first_catch := not catches.has(fish.id)
	var sample := records.measure(fish.id, is_first_catch, cast_bait == Catalog.Bait.SHRIMP)
	var size_text := records.describe(sample.mm, sample.g)
	catches[fish.id] = int(catches.get(fish.id, 0)) + 1
	coins += int(fish.coins)
	village.record_catch(fish, sample, cast_period, was_raining)
	homestead.record_catch()
	achievements.record_catch(cast_period, was_raining, reaction_seconds, had_struggle, peak_tension)
	achievements.evaluate(catches, unlocked_rod_level)
	achievements.update_recommendation(rod_level)
	phase = Phase.RESULT
	bobber.hide()
	bite_meter.hide()
	catch_portrait.region_rect = Rect2(Catalog.FISH.find(fish) * 24, 0, 24, 16)
	catch_portrait.show()
	result_card.visible = not is_first_catch
	var badge: String = sample.label
	if sample.giant:
		badge = "巨型  " + badge
	if badge.is_empty():
		badge = "本次渔获"
	result_card.get_node("Badge").modulate = Color("#adcecd") if badge == "本次渔获" else Color.WHITE
	result_card.get_node("Badge").text = badge
	result_card.get_node("Size").text = size_text
	action.text = "再抛一竿"
	status_title.text = fish.name
	status_title.modulate = Catalog.RARITY_COLORS[fish.rarity]
	status_detail.text = "%s  ·  +%d 金币" % [Catalog.RARITIES[fish.rarity], fish.coins]
	if is_first_catch:
		notice.hide()
		catch_portrait.hide()
		var card_portrait: Sprite2D = discovery.get_node("Portrait")
		card_portrait.region_rect = catch_portrait.region_rect
		discovery.get_node("Heading").text = "首次发现  ·  巨型" if sample.giant else "首次发现"
		discovery.get_node("Measure").text = size_text
		discovery.get_node("FishName").text = fish.name
		discovery.get_node("FishName").modulate = Catalog.RARITY_COLORS[fish.rarity]
		discovery.get_node("Origin").text = "%s  ·  %s" % [Catalog.RARITIES[fish.rarity], Catalog.LOCATIONS[active_site]]
		discovery.get_node("Count").text = "%02d / %02d" % [catches.size(), Catalog.FISH.size()]
		discovery.show()
		status_detail.text += "  ·  新图鉴"
	if catches.size() == Catalog.FISH.size() and is_first_catch:
		status_detail.text = "图鉴集齐！  ·  +%d 金币" % fish.coins
	update_guide()
	save_game()
	update_hud()
	if not is_muted:
		catch_sound.play()


## 结束失败的抛竿，title 和 detail 分别说明结果和下一次操作提示。
func show_miss(title: String, detail: String) -> void:
	village.misses += 1
	achievements.current_streak = 0
	set_ready()
	motion.play(motion.State.DEJECTED)
	status_title.text = title
	status_detail.text = detail


## 复位钓鱼状态，让玩家可以再次抛竿。
func set_ready() -> void:
	finish_struggle()
	discovery.hide()
	phase = Phase.READY
	encounter.visible = homestead.pending >= 0
	result_card.hide()
	update_guide()
	bobber.hide()
	bite_meter.hide()
	catch_portrait.hide()
	action.text = "抛竿"
	status_title.text = "准备抛竿"
	status_title.modulate = Color.WHITE
	status_detail.text = "点击按钮或按空格"


## 刷新金币、收集进度、鱼竿与声音开关。
func update_hud() -> void:
	refresh_badges()
	$Dock.style = homestead.style
	$Dock.queue_redraw()
	encounter.get_node("Guest").event = homestead.pending
	encounter.visible = homestead.pending >= 0 and phase in [Phase.READY, Phase.RESULT]
	var has_delivery := village.ready_resident() >= 0
	village_button.get_node("Alert").visible = has_delivery
	menu_button.get_node("Alert").visible = has_delivery and dropdown.is_ancestor_of(village_button)
	hud.get_node("Status/PlayerTitle").text = achievements.selected_title
	angler.frame_coords.y = outfit_index
	motion.queue_redraw()
	lake_effects.rod_color = Catalog.ROD_COLORS[rod_level - 1]
	bait_button.text = "鱼饵 " + Catalog.BAIT_NAMES[equipped_bait]
	bait_button.tooltip_text = "鱼饵商店 · 无限"
	if equipped_bait != Catalog.Bait.WORM:
		bait_button.tooltip_text = "鱼饵商店 · 剩余 %d 份" % bait_stock[equipped_bait]
	var amount := "金币 %d" % coins
	var font := coin_label.get_theme_font("font")
	var font_size := coin_label.get_theme_font_size("font_size")
	if font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > coin_label.size.x:
		amount = "金币 %.1f万" % (coins / 10000.0)
		if coins >= 100000000:
			amount = "金币 %.1f亿" % (coins / 100000000.0)
	coin_label.text = amount
	journal_button.text = "图鉴 %d/%d" % [catches.size(), Catalog.FISH.size()]
	preparation.get_node("Shop").text = "鱼竿 %d级" % rod_level
	menu_items.get_node("Sound").text = "声音 关" if is_muted else "声音 开"


## 只为首版未读记录点亮图鉴入口与成就页签。
func refresh_badges() -> void:
	var has_new := achievements.has_unread()
	journal_button.get_node("Unread").visible = has_new
	menu_button.get_node("Unread").visible = has_new and dropdown.is_ancestor_of(journal_button)
	achievement_tab.get_node("Unread").visible = has_new
	achievement_tab.text = "成就 %d/24" % achievements.completed


## 计时只在可见时推进，遇到首次发现、咬钩或挣扎时保留剩余秒数。
func update_notice(delta: float) -> void:
	if discovery.visible or phase == Phase.BITE or phase == Phase.STRUGGLE:
		notice.hide()
		return
	if notice_remaining <= 0.0:
		is_village_notice = achievements.notices.is_empty()
		if is_village_notice:
			notice.get_node("Message").text = village.reminder
			village.reminder = ""
		else:
			notice.get_node("Message").text = achievements.notices.pop_front()
		notice_remaining = 2.0
		if not is_muted and not catch_sound.playing and not cast_sound.playing and not bite_sound.playing:
			catch_sound.play()
	notice_remaining -= delta
	notice.visible = notice_remaining > 0.0


## 刷新湖边配色和天气。落日湾的时段比芦苇湖提前一个阶段。
func update_environment() -> void:
	var daylight := (int(environment_elapsed / 50.0) + active_site) % DAYLIGHT_NAMES.size()
	var is_raining := (int(environment_elapsed / 33.0) + active_site) % 3 == 1
	var weather := "阵雨" if is_raining else "晴朗"
	lake_effects.set_environment(active_site, daylight, is_raining)
	hud.get_node("Status/Location").text = "%s · %s / %s" % [Catalog.LOCATIONS[active_site], DAYLIGHT_NAMES[daylight], weather]
	if panel == Menu.BAIT:
		refresh_bait_shop()


## 按实际进度给出下一步提示。挣扎时沿用张力条和底栏，避免遮挡操作。
func update_guide() -> void:
	guide.hide()
	if dropdown.visible or not is_guided or notice.visible or phase == Phase.STRUGGLE:
		return
	var hint: Label = guide.get_node("Hint")
	if phase == Phase.BITE:
		hint.text = "现在点击收竿或按空格，别让金条走完"
	elif phase == Phase.WAITING:
		hint.text = "等浮漂剧烈摆动再收竿，提前收竿会落空"
	elif catches.is_empty():
		hint.text = "老渔夫  ·  点右下角抛竿，或按空格试试"
	elif not has_checked_journal:
		hint.text = "打开图鉴，点鱼名右侧按钮查看纪录"
	elif unlocked_rod_level == 1 and coins < Catalog.ROD_PRICES[0]:
		hint.text = "再攒 %d 金币，就能购买玻纤竿" % (Catalog.ROD_PRICES[0] - coins)
	elif unlocked_rod_level == 1:
		hint.text = "打开鱼竿，点下一项，购买玻纤竿"
	elif rod_level == 1:
		hint.text = "换上玻纤竿或更高等级的鱼竿，试钓稀有鱼"
	elif achievements.metrics.rare == 0:
		hint.text = "稀有鱼会挣扎，按住收线，张力高时松开"
	elif achievements.site_counts.count(0) >= 2:
		hint.text = "点钓点，去另一个水域钓一尾鱼吧"
	else:
		is_guided = false
		return
	guide.show()


## 跳过只关闭新手提示，原有操作说明仍保留。
func skip_guide() -> void:
	is_guided = false
	guide.hide()
	save_game()


## 横屏触控加大按钮，复用原入口和信号，避免产生两套装备或提醒状态。
func apply_touch_layout() -> void:
	var actions: HBoxContainer = hud.get_node("Actions")
	var status: Control = hud.get_node("Status")
	status.position.y = 1
	status.size.y = 14
	actions.position.y = 16
	actions.size.y = 24
	actions.add_theme_constant_override("separation", 6)
	preparation.add_theme_constant_override("separation", 6)
	preparation.get_node("Travel").custom_minimum_size = Vector2(44, 24)
	bait_button.custom_minimum_size = Vector2(72, 24)
	preparation.get_node("Shop").custom_minimum_size = Vector2(56, 24)
	journal_button.custom_minimum_size = Vector2(64, 24)
	menu_button.custom_minimum_size = Vector2(44, 24)
	for button in [action, reel_button]:
		button.position.y = 153
		button.size.y = 24

	var shortcuts: HBoxContainer = menu_items.get_node("Shortcuts")
	shortcuts.show()
	for button in [village_button, homestead_button]:
		button.reparent(shortcuts, false)
		button.custom_minimum_size = Vector2(47, 24)
	var card: Panel = dropdown.get_node("Card")
	card.position = Vector2(200, 42)
	card.size = Vector2(112, 109)
	menu_items.position.y = 3
	menu_items.size = Vector2(100, 102)
	menu_items.add_theme_constant_override("separation", 2)
	for button in menu_items.get_children():
		button.custom_minimum_size.y = 24


## 按屏幕安全区缩放整个界面层，让弹窗和按钮使用同一套触控坐标。
func update_touch_bounds() -> void:
	var screen_transform := get_viewport().get_screen_transform()
	var safe_bounds := Rect2(0, 0, 320, 180)
	if OS.has_feature("mobile"):
		var safe_screen := Rect2(DisplayServer.get_display_safe_area())
		if safe_screen.has_area() and screen_transform.is_finite() and screen_transform.determinant() != 0.0:
			safe_bounds = safe_bounds.intersection(screen_transform.affine_inverse() * safe_screen)
	if not safe_bounds.has_area():
		return
	var ui_scale := minf(safe_bounds.size.x / 320.0, safe_bounds.size.y / 180.0)
	$Interface.scale = Vector2.ONE * ui_scale
	$Interface.offset = safe_bounds.get_center() - Vector2(160, 90) * ui_scale

	var target_pixels := 44.0 * DisplayServer.screen_get_scale()
	if OS.has_feature("android"):
		target_pixels = 48.0 * DisplayServer.screen_get_dpi() / 160.0
	var is_compact := screen_transform.get_scale().y * ui_scale * 24 < target_pixels
	set_compact_touch_layout(is_compact)


## 缩放不足时把图鉴并入菜单首行，留出更宽的钓点、鱼饵和鱼竿按钮。
func set_compact_touch_layout(is_compact: bool) -> void:
	if is_compact == dropdown.is_ancestor_of(journal_button):
		return
	close_dropdown()
	var life: HBoxContainer = hud.get_node("Actions/Life")
	var card: Panel = dropdown.get_node("Card")
	life.visible = not is_compact
	if is_compact:
		journal_button.reparent(menu_items.get_node("Shortcuts"), false)
		preparation.get_node("Travel").custom_minimum_size.x = 60
		bait_button.custom_minimum_size.x = 90
		preparation.get_node("Shop").custom_minimum_size.x = 76
		menu_button.custom_minimum_size.x = 60
		card.position.x = 130
		card.size.x = 182
		menu_items.size.x = 170
	else:
		journal_button.reparent(life, false)
		preparation.get_node("Travel").custom_minimum_size.x = 44
		bait_button.custom_minimum_size.x = 72
		preparation.get_node("Shop").custom_minimum_size.x = 56
		menu_button.custom_minimum_size.x = 44
		card.position.x = 200
		card.size.x = 112
		menu_items.size.x = 100
	refresh_badges()


## 展开期间仍绘制湖面，记住被遮住的提示和结算卡，关闭时按原样恢复。
func open_dropdown() -> void:
	if dropdown.visible or panel != Menu.CLOSED:
		return
	clear_reel_input()
	dropdown.show()
	for control in [guide, notice, discovery, result_card]:
		if control.visible:
			covered_controls.append(control)
			control.hide()
	menu_button.get_node("Selected").show()
	var choices := menu_items.find_children("*", "Button", true, false)
	choices.front().grab_focus()


## 空白区域由全屏遮罩接收，等松手后再关闭，以免触发下层按钮。
func handle_dropdown_background(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dropdown.accept_event()
		close_dropdown()


## 先还原提示，再让焦点回到菜单，子页面可随后接管焦点。
func close_dropdown() -> void:
	if not dropdown.visible:
		return
	dropdown.hide()
	menu_button.get_node("Selected").hide()
	for control in covered_controls:
		control.show()
	covered_controls.clear()
	menu_button.grab_focus()


## 打开当前地点的图鉴，三页合计收录十二种鱼。
func open_journal() -> void:
	if is_guided and not has_checked_journal and not catches.is_empty():
		has_checked_journal = true
		save_game()
	journal_site = active_site
	open_panel(Menu.JOURNAL)


## 打开地点选择菜单。
func open_travel() -> void:
	open_panel(Menu.TRAVEL)


## 从已装备的鱼饵开始浏览。预览与购买都不会直接换饵。
func open_bait_shop() -> void:
	selection_index = equipped_bait
	open_panel(Menu.BAIT)


## 展示下一竿的真实分布。天气变化时刷新预览，不改已抛出的一竿。
func refresh_bait_shop() -> void:
	var period: int = lake_effects.time_of_day
	var rain: bool = lake_effects.is_raining
	var weights := Catalog.fish_weights(active_site, rod_level, period, rain, selection_index)
	var total := 0.0
	for weight in weights:
		total += weight
	var chances := PackedStringArray()
	for index in range(weights.size()):
		chances.append("%s%.0f%%" % [Catalog.RARITIES[index], weights[index] * 100.0 / total])
	var price: int = Catalog.PRICES_PER_PACK[selection_index]
	var stock_text := "无限"
	var weather := "晴朗"
	if rain:
		weather = "阵雨"
	if price > 0:
		stock_text = "%d 份" % bait_stock[selection_index]
	panel_title.text = "鱼饵商店  ·  %d 金币" % coins
	panel_detail.text = "已装 %s   ·   付费饵每竿消耗一份\n" % Catalog.BAIT_NAMES[equipped_bait]
	panel_detail.text += "预览 %s / %s  ·  %s %s Lv.%d\n" % [Catalog.BAIT_NAMES[selection_index], stock_text, DAYLIGHT_NAMES[period], weather, rod_level]
	panel_detail.text += Catalog.BAIT_TIPS[selection_index] + "\n"
	panel_detail.text += "下竿  "
	panel_detail.text += "  ".join(chances)
	stock_button.text = "免费"
	if price > 0:
		stock_button.text = "5份 / %d金币" % price
	stock_button.disabled = price == 0 or coins < price
	stock_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if stock_button.disabled else Control.CURSOR_POINTING_HAND
	if price > coins:
		stock_button.tooltip_text = "金币不足"
	else:
		stock_button.tooltip_text = ""
	equip_bait_button.text = "装饵"
	if selection_index == equipped_bait:
		equip_bait_button.text = "已装备"
	elif price > 0 and bait_stock[selection_index] == 0:
		equip_bait_button.text = "缺货"
	equip_bait_button.disabled = selection_index == equipped_bait or (price > 0 and bait_stock[selection_index] == 0)
	equip_bait_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if equip_bait_button.disabled else Control.CURSOR_POINTING_HAND


## 购买一包或确认装备。保存失败时一起回滚金币、库存和装备。
func confirm_bait(is_purchase: bool) -> void:
	if panel != Menu.BAIT:
		return
	var price: int = Catalog.PRICES_PER_PACK[selection_index]
	var previous_bait := equipped_bait
	if is_purchase:
		if price == 0 or coins < price:
			return
		coins -= price
		bait_stock[selection_index] += Catalog.PACK_SIZE
	else:
		if selection_index != Catalog.Bait.WORM and bait_stock[selection_index] == 0:
			return
		equipped_bait = selection_index
	if not save_game():
		equipped_bait = previous_bait
		if is_purchase:
			coins += price
			bait_stock[selection_index] -= Catalog.PACK_SIZE
		return
	update_hud()
	if is_purchase:
		refresh_bait_shop()
	else:
		close_panel()


## 打开鱼竿升级菜单。
func open_shop() -> void:
	selection_index = rod_level - 1
	open_panel(Menu.SHOP)


## 显示主菜单。湖边的计时和本次抛竿在返回前暂停。
func show_home() -> void:
	clear_reel_input()
	panel = Menu.HOME
	hud.hide()
	modal.hide()
	settings_panel.hide()
	home_menu.show()
	home_menu.get_node("Card/Location").text = "%d 号档 · %s" % [active_slot, Catalog.LOCATIONS[active_site]]
	var play_button: Button = home_menu.get_node("Card/Play")
	play_button.text = "开始钓鱼"
	if has_started or SaveSlots.read_slot(active_slot).config != null:
		play_button.text = "继续钓鱼"
	if is_save_blocked:
		play_button.text = "存档损坏 · 选档"
	play_button.grab_focus()


## 从主菜单进入或继续当前湖边场景。
func enter_lake() -> void:
	if is_save_blocked:
		open_saves()
		return
	has_started = true
	home_menu.hide()
	close_panel()


## 记住设置面板的来源，让返回键能回到原画面。
func open_settings() -> void:
	close_dropdown()
	settings_origin = panel
	clear_reel_input()
	panel = Menu.SETTINGS
	hud.hide()
	home_menu.hide()
	settings_panel.show()
	settings_panel.get_node("Card/Audio").text = "静音" if is_muted else "开启"
	settings_panel.get_node("Card/Display").text = "全屏模式" if is_fullscreen else "窗口模式"
	settings_panel.get_node("Card/Home").visible = settings_origin != Menu.HOME
	settings_panel.get_node("Card/Back").grab_focus()


## 关闭设置，恢复主菜单或湖边操作。
func leave_settings() -> void:
	settings_panel.hide()
	if settings_origin == Menu.HOME:
		show_home()
		return
	close_panel()


## 切换窗口与全屏并保存本次显示选择。
func toggle_fullscreen() -> void:
	is_fullscreen = not is_fullscreen
	get_window().mode = Window.MODE_FULLSCREEN if is_fullscreen else Window.MODE_WINDOWED
	settings_panel.get_node("Card/Display").text = "全屏模式" if is_fullscreen else "窗口模式"
	save_game()


## 从当前穿戴的造型开始预览人物。
func open_character() -> void:
	selection_index = outfit_index
	open_panel(Menu.CHARACTER)


## 在当前菜单浏览上一项或下一项，确认前只更新预览。
func browse_equipment(direction: int) -> void:
	var count := Catalog.ROD_NAMES.size()
	if panel == Menu.CHARACTER:
		count = Catalog.OUTFIT_NAMES.size()
	elif panel == Menu.BAIT:
		count = Catalog.BAIT_NAMES.size()
	elif panel != Menu.SHOP:
		return
	selection_index = wrapi(selection_index + direction, 0, count)
	update_panel()


## 隐藏操作区并显示指定菜单，panel_kind 对应图鉴、地点或鱼竿。
func open_panel(panel_kind: Menu) -> void:
	close_dropdown()
	clear_reel_input()
	panel = panel_kind
	hud.hide()
	modal.show()
	update_panel()
	modal.get_node("Close").grab_focus()


## 恢复湖边的操作区。
func close_panel() -> void:
	if achievements.has_unread_changes:
		save_game()
	$Interface/SaveStatus.position.y = 132
	panel = Menu.CLOSED
	modal.hide()
	hud.show()
	update_guide()


## 更新菜单的内容和可点击选项。
func update_panel() -> void:
	fish_detail.hide()
	var is_book := panel == Menu.ACHIEVEMENTS
	var has_tabs := is_book or panel == Menu.JOURNAL
	var is_village := panel == Menu.VILLAGE
	village_page.visible = is_village
	home_page.visible = panel == Menu.HOMESTEAD
	var has_custom_page := is_book or is_village or home_page.visible
	$Interface/SaveStatus.position.y = 166 if has_custom_page else 132
	panel_title.visible = not has_tabs and not has_custom_page
	panel_detail.visible = not has_custom_page
	modal.get_node("Divider").visible = not is_book
	modal.get_node("JournalTab").visible = has_tabs
	modal.get_node("JournalTab").disabled = not is_book
	achievement_tab.visible = has_tabs
	achievement_tab.disabled = is_book
	achievement_page.visible = is_book
	panel_rows.hide()
	site_choices.hide()
	buy_button.hide()
	outfit_preview.hide()
	stock_button.visible = panel == Menu.BAIT
	equip_bait_button.visible = panel == Menu.BAIT
	var is_selecting := panel in [Menu.SHOP, Menu.CHARACTER, Menu.BAIT]
	modal.get_node("Previous").visible = is_selecting
	modal.get_node("Next").visible = is_selecting
	match panel:
		Menu.HOMESTEAD:
			home_page.open_page(homestead, catches, coins, HomePage.Tab.TANK)
		Menu.VILLAGE:
			# 玩家已经看到最新进度，返回湖边后不再重复旧的领赏提示。
			village.reminder = ""
			if is_village_notice:
				notice_remaining = 0.0
				notice.hide()
			village_page.open_book(village)
		Menu.ACHIEVEMENTS:
			refresh_badges()
			achievement_page.open_book(achievements, rod_level)
		Menu.JOURNAL:
			panel_title.text = "鱼类图鉴"
			panel_detail.text = "已发现 %d / %d  ·  %s" % [catches.size(), Catalog.FISH.size(), Catalog.LOCATIONS[journal_site]]
			panel_rows.show()
			site_choices.show()
			var row_index := 0
			for fish in Catalog.FISH:
				if fish.site != journal_site:
					continue
				var row: Label = panel_rows.get_child(row_index)
				var icon: Sprite2D = row.get_node("Icon")
				icon.region_rect = Rect2(Catalog.FISH.find(fish) * 24, 0, 24, 16)
				icon.material = silhouette_material
				var caught_count := int(catches.get(fish.id, 0))
				row.set_meta("fish", fish)
				var view: Button = row.get_node("View")
				view.visible = caught_count > 0
				view.text = "详情"
				view.theme_type_variation = &"Button"
				if records.entries.has(fish.id) and records.is_giant(fish.id, records.entries[fish.id].longest):
					view.text = "巨型 >"
					view.theme_type_variation = &"PrimaryButton"
				row.text = "%s   ·   当前鱼竿可钓" % Catalog.RARITIES[fish.rarity]
				if rod_level < fish.rod:
					row.text = "%s   ·   需要 Lv.%d 鱼竿" % [Catalog.RARITIES[fish.rarity], fish.rod]
				row.self_modulate = Color("#a1b7ba")
				if caught_count > 0:
					icon.material = null
					row.text = "%s / %s · %d条" % [fish.name, Catalog.RARITIES[fish.rarity], caught_count]
					row.self_modulate = Catalog.RARITY_COLORS[fish.rarity]
				row.text += " · " + Catalog.PREFERENCES[fish.id]
				row.add_theme_font_size_override("font_size", 10)
				row_index += 1
		Menu.TRAVEL:
			panel_title.text = "选择钓点"
			panel_detail.text = "当前地点  ·  %s\n\n芦苇湖｜浅水木码头\n松影溪｜松林与细雨\n落日湾｜暖色晚霞" % Catalog.LOCATIONS[active_site]
			if phase == Phase.WAITING or phase == Phase.BITE or phase == Phase.STRUGGLE:
				panel_detail.text += "\n换钓点会收回当前鱼线。"
			site_choices.show()
		Menu.CHARACTER:
			panel_title.text = "皮肤"
			panel_detail.text = "当前穿戴  ·  %s\n\n待选造型  ·  %s" % [Catalog.OUTFIT_NAMES[outfit_index], Catalog.OUTFIT_NAMES[selection_index]]
			outfit_preview.show()
			outfit_preview.get_node("CurrentOutfit/Sprite").frame_coords.y = outfit_index
			outfit_preview.get_node("CurrentOutfit/Name").text = Catalog.OUTFIT_NAMES[outfit_index]
			outfit_preview.get_node("NextOutfit/Sprite").frame_coords.y = selection_index
			outfit_preview.get_node("NextOutfit/Name").text = Catalog.OUTFIT_NAMES[selection_index]
			buy_button.text = "确认穿戴"
			buy_button.disabled = selection_index == outfit_index
			buy_button.show()
		Menu.BAIT:
			refresh_bait_shop()
		Menu.SHOP:
			panel_title.text = "更换鱼竿"
			var selected_level := selection_index + 1
			panel_detail.text = "已装备  ·  %s    金币 %d\n待选  ·  Lv.%d %s\n%s" % [
				Catalog.ROD_NAMES[rod_level - 1], coins, selected_level,
				Catalog.ROD_NAMES[selection_index], Catalog.ROD_DESCRIPTIONS[selection_index]]
			buy_button.show()
			buy_button.text = "确认装备"
			buy_button.disabled = selected_level == rod_level
			if selected_level == unlocked_rod_level + 1:
				var price: int = Catalog.ROD_PRICES[unlocked_rod_level - 1]
				panel_detail.text += "\n解锁需要 %d 金币" % price
				buy_button.text = "确认购买并装备"
				buy_button.disabled = coins < price
				if buy_button.disabled:
					buy_button.text = "金币不足"
			elif selected_level > unlocked_rod_level:
				panel_detail.text += "\n请先解锁%s" % Catalog.ROD_NAMES[selection_index - 1]
				buy_button.disabled = true

	buy_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if buy_button.disabled else Control.CURSOR_POINTING_HAND
	for site_index in range(Catalog.LOCATIONS.size()):
		var site_button: Button = site_choices.get_child(site_index)
		site_button.text = Catalog.LOCATIONS[site_index]
		var selected_site := journal_site if panel == Menu.JOURNAL else active_site
		site_button.disabled = site_index == selected_site


## 用原图鉴行的鱼种资料打开详情，保留钓点和暂停中的钓鱼进度。
func show_fish_detail(row: Label) -> void:
	selected_fish_row = row
	var fish: Dictionary = row.get_meta("fish")
	panel_rows.hide()
	panel_detail.hide()
	site_choices.hide()
	fish_detail.show()
	fish_detail.get_node("Back").grab_focus()
	fish_detail.get_node("Portrait").region_rect = row.get_node("Icon").region_rect
	fish_detail.get_node("Name").text = "%s  ·  %s  ·  %d 尾" % [fish.name, Catalog.RARITIES[fish.rarity], catches[fish.id]]
	fish_detail.get_node("Origin").text = "%s  ·  Lv.%d 起  ·  %d 金币" % [Catalog.LOCATIONS[fish.site], fish.rod, fish.coins]
	var entry: Dictionary = records.entries.get(fish.id, {})
	var first: String = entry.get("first", "")
	if first.is_empty():
		first = "旧档未记录"
	fish_detail.get_node("First").text = "首次捕获  " + first
	var best: Label = fish_detail.get_node("Best")
	best.text = "再次钓到这条鱼后开始记录尺寸"
	if not entry.is_empty():
		best.text = records.describe(entry.longest, entry.heaviest, true)
		if records.is_giant(fish.id, entry.longest):
			best.text = "巨型  ·  " + best.text
	var history: Array = entry.get("history", [])
	for index in range(3):
		var line: Label = fish_detail.get_node("History%d" % index)
		line.text = ""
		if index < history.size():
			var item: Dictionary = history[index]
			line.text = "%s    %s    %s" % [item.time, item.label, records.describe(item.mm, item.g)]


## 返回详情所在的图鉴页，将焦点移回对应按钮。
func return_to_list() -> void:
	fish_detail.hide()
	panel_rows.show()
	panel_detail.show()
	site_choices.show()
	selected_fish_row.get_node("View").grab_focus()


## 图鉴中切换分页，地点菜单中切换钓点并保存。
func choose_site(site_index: int) -> void:
	if panel == Menu.JOURNAL:
		journal_site = site_index
		update_panel()
		return
	if panel != Menu.TRAVEL or site_index == active_site:
		return
	if phase == Phase.WAITING or phase == Phase.BITE or phase == Phase.STRUGGLE:
		achievements.current_streak = 0
		village.withdrawn += 1
	active_site = site_index
	set_ready()
	update_environment()
	save_game()
	close_panel()


## 湖面入口直达当前奇遇，不改变本次出钓进度。
func open_encounter() -> void:
	open_panel(Menu.HOMESTEAD)
	home_page.select_tab(HomePage.Tab.EVENTS)


## 确认当前页签的展示、建设或领取操作。存档失败时恢复操作前的进度和物品。
func confirm_homestead(tab: int, selection: int) -> void:
	if panel != Menu.HOMESTEAD or selection < 0:
		return
	match tab:
		HomePage.Tab.TANK:
			if selection >= Catalog.FISH.size():
				return
			var id: String = Catalog.FISH[selection].id
			if not catches.has(id):
				return
			var previous := homestead.tank.duplicate()
			if homestead.tank.has(id):
				homestead.tank.erase(id)
			elif homestead.tank.size() < homestead.capacity():
				homestead.tank.append(id)
			else:
				return
			if not save_game():
				homestead.tank = previous
				return
		HomePage.Tab.DOCK:
			if selection >= Homestead.COSTS.size() or selection > homestead.level + 1 or selection == homestead.style:
				return
			var old_level := homestead.level
			var old_style := homestead.style
			var cost := 0
			if selection > old_level:
				cost = Homestead.COSTS[selection]
				if coins < cost:
					return
				coins -= cost
				homestead.level = selection
			homestead.style = selection
			if not save_game():
				coins += cost
				homestead.level = old_level
				homestead.style = old_style
				return
		HomePage.Tab.EVENTS:
			if selection != homestead.pending:
				return
			var bait: int = Homestead.EVENTS[selection].bait
			var previous_event := homestead.last_event
			homestead.pending = -1
			homestead.last_event = selection
			homestead.memories[selection] += 1
			homestead.catches_left = homestead.random.randi_range(4, 7)
			bait_stock[bait] += Homestead.GIFT_SIZE
			if not save_game():
				homestead.pending = selection
				homestead.last_event = previous_event
				homestead.memories[selection] -= 1
				homestead.catches_left = 0
				bait_stock[bait] -= Homestead.GIFT_SIZE
				return
			home_page.receipt = "已入库  %s × %d" % [Catalog.BAIT_NAMES[bait], Homestead.GIFT_SIZE]
		_:
			return
	home_page.balance = coins
	home_page.refresh()
	update_hud()
	if not is_muted:
		catch_sound.play()


## 接取或交付指定村民的委托。写盘失败时撤销本次操作，保留原有渔获和待领奖励。
func confirm_request(resident: int) -> void:
	if panel != Menu.VILLAGE or resident < 0 or resident >= Village.RESIDENTS.size():
		return
	var request := village.current(resident)
	var previous: int = village.progress[resident]
	if previous == -1:
		village.progress[resident] = 0
		if not save_game():
			village.progress[resident] = -1
			return
		village_page.show_resident(resident)
		return
	if previous != request.target:
		return
	village.delivered[resident] += 1
	village.progress[resident] = -1
	coins += request.coins
	bait_stock[request.bait] += Village.BAIT_REWARD
	if not save_game():
		village.delivered[resident] -= 1
		village.progress[resident] = previous
		coins -= request.coins
		bait_stock[request.bait] -= Village.BAIT_REWARD
		return
	village.handed_in += 1
	village.rewards += request.coins
	village_page.show_resident(resident, request)
	update_hud()
	if not is_muted:
		catch_sound.play()


## 确认称号或卸下。保存失败时恢复原称号，保留尚未写盘的渔获。
func confirm_title(title: String) -> void:
	if panel != Menu.ACHIEVEMENTS or not AchievementCatalog.TITLES.has(title):
		return
	if achievements.completed < AchievementCatalog.TITLES[title] or achievements.selected_title == title:
		return
	var previous := achievements.selected_title
	achievements.selected_title = title
	if not save_game():
		achievements.selected_title = previous
	achievement_page.preview(achievements.selected_title)
	achievement_page.get_node("TitleButton").grab_focus()
	update_hud()


## 提交当前菜单的选择。写盘失败时恢复这次修改，保留预览供重试。
func confirm_equipment() -> void:
	if panel == Menu.CHARACTER:
		if selection_index == outfit_index:
			return
		var previous_outfit := outfit_index
		outfit_index = selection_index
		if not save_game():
			outfit_index = previous_outfit
			return
	elif panel == Menu.SHOP:
		var selected_level := selection_index + 1
		if selected_level == rod_level or selected_level > unlocked_rod_level + 1:
			return
		var previous_rod := rod_level
		var previous_unlock := unlocked_rod_level
		var previous_title := achievements.selected_title
		var previous_pending_title := achievements.pending_title
		var price := 0
		var purchase_unlocks: Array[String] = []
		if selected_level > unlocked_rod_level:
			price = Catalog.ROD_PRICES[unlocked_rod_level - 1]
			if coins < price:
				return
			coins -= price
			unlocked_rod_level = selected_level
			purchase_unlocks = achievements.evaluate(catches, unlocked_rod_level)
		rod_level = selected_level
		if not save_game():
			coins += price
			unlocked_rod_level = previous_unlock
			rod_level = previous_rod
			achievements.selected_title = previous_title
			achievements.pending_title = previous_pending_title
			# 只撤回这次购竿解锁的项目，保留先前写盘失败的捕获进度。
			for id in purchase_unlocks:
				achievements.unlocked.erase(id)
				achievements.unread.erase(id)
				achievements.pending_ids.erase(id)
			achievements.completed -= purchase_unlocks.size()
			achievements.metrics.rod = previous_unlock
			return
	else:
		return
	update_hud()
	close_panel()
	if not is_muted:
		catch_sound.play()


## 切换音乐和音效，并记住声音设置。
func toggle_sound() -> void:
	is_muted = not is_muted
	settings_panel.get_node("Card/Audio").text = "静音" if is_muted else "开启"
	if is_muted:
		stop_audio()
	else:
		music.play()
	update_hud()
	save_game()


## 从主菜单或设置进入存档管理，返回时恢复原菜单和暂停中的鱼竿。
func open_saves() -> void:
	save_origin = panel
	panel = Menu.SAVES
	home_menu.hide()
	settings_panel.hide()
	save_panel.show()
	refresh_slots()
	save_card.get_node("Back").grab_focus()


## 显示各档磁盘上的进度，区分空档、备份和不可读取的文件。
func refresh_slots(message := "") -> void:
	pending_action = ""
	save_card.get_node("Confirm").hide()
	save_card.get_node("Back").text = "返回"
	save_card.get_node("Title").text = "存档管理   ·   当前 %d 号" % active_slot
	for slot in range(1, SaveSlots.COUNT + 1):
		var row := save_card.get_node("Slot%d" % slot)
		var entry := SaveSlots.read_slot(slot)
		var config: ConfigFile = entry.config
		var summary := "%d 号   " % slot
		if entry.is_empty:
			summary += "空档"
		elif config == null:
			summary += "无法读取"
		else:
			var site: Variant = config.get_value("progress", "site", 0)
			if not site is int or site < 0 or site >= Catalog.LOCATIONS.size():
				site = 0
			summary += Catalog.LOCATIONS[site]
			if entry.is_backup:
				summary += "  ·  备份"
			else:
				var saved_at: Variant = config.get_value("progress", "saved_at", "")
				if saved_at is String and saved_at.length() == 19:
					summary += "   " + saved_at.substr(5, 11)
			summary += "\n金币 %s   鱼竿 Lv.%s" % [
				config.get_value("progress", "coins", 0), config.get_value("progress", "rod_level", 1)]
		row.get_node("Summary").text = summary
		row.get_node("New").disabled = false
		row.get_node("Load").disabled = config == null
		row.get_node("Save").text = "保存" if slot == active_slot else "另存"
		row.get_node("Save").disabled = is_save_blocked
	if message.is_empty():
		message = "另存不切换档位。读取或新建会收回鱼线。"
	save_card.get_node("Hint").text = message


## 先取消待确认的操作，再次返回时关闭存档页。
func leave_saves() -> void:
	if not pending_action.is_empty():
		refresh_slots()
		save_card.get_node("Back").grab_focus()
		return
	save_panel.hide()
	panel = save_origin
	if panel == Menu.HOME:
		show_home()
	else:
		settings_panel.show()
		settings_panel.get_node("Card/Saves").grab_focus()


## 检查操作是否会覆盖已有进度。确认期间锁住所有行，防止改选目标。
func select_slot(slot: int, operation: String) -> void:
	var entry := SaveSlots.read_slot(slot)
	var should_replace := operation == "新建" or (operation == "保存" and slot != active_slot)
	if should_replace and not entry.is_empty:
		pending_slot = slot
		pending_action = operation
		for index in range(1, SaveSlots.COUNT + 1):
			var row := save_card.get_node("Slot%d" % index)
			for button in ["Load", "Save", "New"]:
				row.get_node(button).disabled = true
		var action_text := operation
		if operation == "保存":
			action_text = "另存"
		save_card.get_node("Hint").text = "%s将覆盖 %d 号档的进度。" % [action_text, slot]
		save_card.get_node("Confirm").show()
		save_card.get_node("Back").text = "取消"
		save_card.get_node("Back").grab_focus()
		return
	apply_slot(slot, operation)


## 执行指定档位的操作。新档写入成功或读档验证通过后才替换内存进度。
func apply_slot(slot: int, operation: String) -> void:
	if operation == "保存":
		if slot == active_slot:
			if save_game():
				refresh_slots("已保存至 %d 号档。" % slot)
			else:
				refresh_slots("保存失败，请检查磁盘空间。")
			return
		if SaveSlots.write_slot(slot, build_save()) != OK:
			refresh_slots("另存失败，请检查磁盘空间。")
			return
		refresh_slots("已另存至 %d 号档，自动保存仍写入 %d 号档。" % [slot, active_slot])
		return

	if not is_save_blocked and ($Interface/SaveStatus.visible or achievements.has_unread_changes):
		if not save_game():
			refresh_slots("当前进度保存失败，未切换档位。")
			return

	var config: ConfigFile
	if operation == "新建":
		config = ConfigFile.new()
		config.set_value("progress", "coins", 0)
		config.set_value("progress", "rod_level", 1)
		config.set_value("tutorial", "active", true)
		config.set_value("settings", "muted", is_muted)
		config.set_value("settings", "fullscreen", is_fullscreen)
		AchievementCatalog.new().write_save(config)
		if SaveSlots.write_slot(slot, config) != OK:
			refresh_slots("新建失败，当前进度未切换。")
			return
	else:
		config = SaveSlots.read_slot(slot).config
		if config == null:
			refresh_slots("读取失败，当前进度未切换。")
			return

	active_slot = slot
	var index := ConfigFile.new()
	index.set_value("game", "slot", slot)
	var index_error := index.save(SaveSlots.INDEX_PATH)
	cast_sound.stop()
	bite_sound.stop()
	catch_sound.stop()
	save_panel.hide()
	$Interface/SaveStatus.hide()
	is_save_blocked = false
	load_game(config)
	get_window().mode = Window.MODE_FULLSCREEN if is_fullscreen else Window.MODE_WINDOWED
	if is_muted:
		music.stop()
	elif not music.playing and DisplayServer.get_name() != "headless":
		music.play()
	environment_elapsed = 0.0
	notice_remaining = 0.0
	notice.hide()
	update_hud()
	update_environment()
	set_ready()
	enter_lake()
	if index_error != OK:
		status_detail.text = "下次启动请手动选择 %d 号档" % slot


## 重置并恢复指定配置的进度，避免缺省字段沿用上一个档位的数值。
func load_game(config: ConfigFile) -> void:
	coins = 0
	rod_level = 1
	active_site = 0
	journal_site = 0
	is_muted = false
	is_fullscreen = false
	bait_stock.fill(0)
	equipped_bait = Catalog.Bait.WORM
	catches.clear()
	records = CatchRecords.new()
	achievements = AchievementCatalog.new()
	village = Village.new()
	village.read_save(config)
	for index in range(1, bait_stock.size()):
		var amount: Variant = config.get_value("bait", str(index), 0)
		if amount is int and amount > 0 and amount <= 2147483647:
			bait_stock[index] = amount
	var saved_bait: Variant = config.get_value("bait", "selected", 0)
	if saved_bait is int and saved_bait > 0 and saved_bait < bait_stock.size() and bait_stock[saved_bait] > 0:
		equipped_bait = saved_bait
	var saved_coins: Variant = config.get_value("progress", "coins", 0)
	var saved_rod: Variant = config.get_value("progress", "rod_level", 1)
	var saved_site: Variant = config.get_value("progress", "site", 0)
	var saved_muted: Variant = config.get_value("settings", "muted", false)
	var saved_fullscreen: Variant = config.get_value("settings", "fullscreen", false)
	if saved_fullscreen is bool:
		is_fullscreen = saved_fullscreen
	if saved_coins is int:
		coins = maxi(saved_coins, 0)
	if saved_rod is int:
		rod_level = clampi(saved_rod, 1, Catalog.ROD_NAMES.size())
	# 旧存档用同一个等级表示鱼竿和装束；缺少新字段时复原原来的组合。
	unlocked_rod_level = rod_level
	outfit_index = clampi(rod_level - 1, 0, Catalog.OUTFIT_NAMES.size() - 1)
	var saved_unlock: Variant = config.get_value("progress", "unlocked_rod_level", unlocked_rod_level)
	var saved_outfit: Variant = config.get_value("appearance", "outfit_index", outfit_index)
	if saved_unlock is int:
		unlocked_rod_level = clampi(saved_unlock, rod_level, Catalog.ROD_NAMES.size())
	if saved_outfit is int:
		outfit_index = clampi(saved_outfit, 0, Catalog.OUTFIT_NAMES.size() - 1)
	if saved_site is int:
		active_site = clampi(saved_site, 0, Catalog.LOCATIONS.size() - 1)
	if saved_muted is bool:
		is_muted = saved_muted
	for fish in Catalog.FISH:
		var count: Variant = config.get_value("catches", fish.id, 0)
		if count is int and count > 0:
			catches[fish.id] = count
	records.read_save(config, catches)
	homestead = Homestead.new()
	homestead.read_save(config, catches)
	# 已有存档默认不弹引导，新档显式记录进度，允许跨局继续。
	var guided: Variant = config.get_value("tutorial", "active", false)
	var checked: Variant = config.get_value("tutorial", "journal", false)
	is_guided = guided is bool and guided
	has_checked_journal = checked is bool and checked
	achievements.read_save(config)
	var added := achievements.evaluate(catches, unlocked_rod_level, true)
	var version: Variant = config.get_value("achievements", "version", 0)
	if not added.is_empty() or not achievements.pending_title.is_empty() or not version is int or version < 1:
		save_game()


## 汇总当前进度，供自动保存和另存使用。
func build_save() -> ConfigFile:
	var config := ConfigFile.new()
	achievements.write_save(config)
	village.write_save(config)
	homestead.write_save(config)
	config.set_value("bait", "selected", equipped_bait)
	for index in range(1, bait_stock.size()):
		config.set_value("bait", str(index), bait_stock[index])
	config.set_value("tutorial", "active", is_guided)
	config.set_value("tutorial", "journal", has_checked_journal)
	for id in records.entries:
		config.set_value("fish_records", id, records.entries[id])
	config.set_value("progress", "coins", coins)
	config.set_value("progress", "rod_level", rod_level)
	config.set_value("progress", "unlocked_rod_level", unlocked_rod_level)
	config.set_value("appearance", "outfit_index", outfit_index)
	config.set_value("progress", "site", active_site)
	config.set_value("settings", "muted", is_muted)
	config.set_value("settings", "fullscreen", is_fullscreen)
	for fish_id in catches:
		config.set_value("catches", fish_id, catches[fish_id])

	return config


## 写入当前档位，只有成功后才提交成就提示并返回真。
func save_game() -> bool:
	if is_save_blocked:
		return false
	var save_error := SaveSlots.write_slot(active_slot, build_save())
	var save_status: Label = $Interface/SaveStatus
	save_status.visible = save_error != OK
	if save_error == OK:
		achievements.commit_notices()
		return true
	push_warning("自动存档失败，错误码：%s" % save_error)
	return false
