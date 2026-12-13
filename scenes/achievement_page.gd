extends Control

signal page_read
signal title_confirmed(title: String)

const Catalog = preload("res://scenes/achievement_catalog.gd")
const Fish = preload("res://scenes/fishing_catalog.gd")
const PAGE_SIZE := 3
# 从左至右依次为鱼、书、山峰、浮漂和星。每枚印章下方的刻度对应分类内的序号。
const STAMP_SHAPES := [
	["   ###   ", "  ##### #", " ####  ##", "#########", " ####### ", "  ##### #", "   ###   "],
	["###   ###", "#### ####", "#  # #  #", "#### ####", "#  # #  #", "#### ####", "   ###   "],
	["   #     ", "  ###  # ", " ## ## ##", " #  #### ", "##   #  #", "#########", "         "],
	["    #    ", "   ###   ", "  #####  ", "   ###   ", "    #    ", "##  #  ##", "  #####  "],
	["    #    ", "   ###   ", "#########", " ####### ", "  #####  ", "  ## ##  ", " ##   ## "],
]

var book: Catalog
var category := 0
var page := 0
var selected_row := 0
var category_goals: Array[Dictionary] = []
var details: Array[String] = []
var detail_index := 0
var preview_title := ""

@onready var rows: Control = $List/Rows


## 页内按钮只负责浏览，读档和写盘由湖边场景统一处理。
func _ready() -> void:
	$List/Advice.pressed.connect(jump_to_goal)
	$TitleButton.pressed.connect(toggle_titles)
	$Titles/Confirm.pressed.connect(func() -> void: title_confirmed.emit(preview_title))
	for index in range(Catalog.TITLES.size()):
		$Titles/Choices.get_child(index).pressed.connect(preview.bind(Catalog.TITLES.keys()[index]))
	$List/PrevCategory.pressed.connect(change_category.bind(-1))
	$List/NextCategory.pressed.connect(change_category.bind(1))
	$List/PrevPage.pressed.connect(change_page.bind(-1))
	$List/NextPage.pressed.connect(change_page.bind(1))
	$List/More.pressed.connect(next_detail)
	for index in range(PAGE_SIZE):
		rows.get_child(index).pressed.connect(select_row.bind(index))


## 使用当前游戏的成就记录打开分册，保留上次浏览的位置。
func open_book(records: Catalog, rod_level: int) -> void:
	book = records
	book.update_recommendation(rod_level)
	$Titles.hide()
	$List.show()
	$TitleButton.text = "称号"
	show_page()


## 点击推荐直接定位到目标行，无需依次翻找分类。
func jump_to_goal() -> void:
	var goal := book.recommendation
	if goal.is_empty():
		return
	category = goal.category
	var index := 0
	for item in Catalog.ACHIEVEMENTS:
		if item.id == goal.id:
			break
		if item.category == category:
			index += 1
	page = floori(float(index) / PAGE_SIZE)
	selected_row = index % PAGE_SIZE
	show_page()
	rows.get_child(selected_row).grab_focus()


## 称号预览独立于已保存的选择，返回列表时放弃尚未确认的修改。
func toggle_titles() -> void:
	$Titles.visible = not $Titles.visible
	$List.visible = not $Titles.visible
	if $List.visible:
		$TitleButton.text = "称号"
		show_page()
		return
	$TitleButton.text = "成就列表"
	preview(book.selected_title)
	$Titles/Choices.get_child(Catalog.TITLES.keys().find(preview_title)).grab_focus()


## 显示所选称号和开放门槛，只有确认才会向湖边场景请求保存。
func preview(title: String) -> void:
	preview_title = title
	var wearing := book.selected_title
	if wearing.is_empty():
		wearing = "不佩戴"
	$Titles/Status.text = "当前  ·  %s    达成 %d/24" % [wearing, book.completed]
	for index in range(Catalog.TITLES.size()):
		var choice: Button = $Titles/Choices.get_child(index)
		var name_key: String = Catalog.TITLES.keys()[index]
		var required: int = Catalog.TITLES[name_key]
		choice.disabled = book.completed < required
		choice.text = name_key if index > 0 else "不佩戴"
		if choice.disabled:
			choice.text += "    达成 %d 项开放" % required
		choice.theme_type_variation = &"PrimaryButton" if name_key == title else &"Button"
	$Titles/Confirm.disabled = preview_title == book.selected_title
	$Titles/Confirm.text = "确认佩戴" if title != "" else "确认卸下"


## 按方向循环切换分类，从该分类的第一页开始。
func change_category(direction: int) -> void:
	category = wrapi(category + direction, 0, Catalog.CATEGORIES.size())
	page = 0
	selected_row = 0
	show_page()


## 按方向循环翻页，当前翻页按钮在首尾页仍可继续使用。
func change_page(direction: int) -> void:
	var page_count := ceili(float(category_goals.size()) / PAGE_SIZE)
	page = wrapi(page + direction, 0, page_count)
	selected_row = 0
	show_page()


## 列表进度使用本次连钓数，已解锁状态始终取永久记录。
func show_page() -> void:
	$List/Advice.text = book.advice
	$List/Advice.disabled = book.recommendation.is_empty()
	category_goals.clear()
	for goal in Catalog.ACHIEVEMENTS:
		if goal.category == category:
			category_goals.append(goal)
	var page_count := ceili(float(category_goals.size()) / PAGE_SIZE)
	$List/Category.text = Catalog.CATEGORIES[category]
	$List/Page.text = "%d / %d" % [page + 1, page_count]
	for index in range(PAGE_SIZE):
		var row: Button = rows.get_child(index)
		var position_in_book := page * PAGE_SIZE + index
		row.visible = position_in_book < category_goals.size()
		if not row.visible:
			continue
		var goal := category_goals[position_in_book]
		row.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.icon = make_stamp(position_in_book, book.unlocked.has(goal.id))
		row.get_node("Name").text = goal.name
		var progress: Label = row.get_node("Progress")
		progress.text = "%d / %d" % [book.progress(goal), goal.target]
		if book.unlocked.has(goal.id):
			progress.text = "已达成"
	select_row(selected_row)
	queue_redraw()


## 用像素格生成当前分类的印章。点亮后增加金色刻度，序号从零开始。
func make_stamp(index: int, is_earned: bool) -> ImageTexture:
	var stamp := Image.create(15, 11, false, Image.FORMAT_RGBA8)
	var ink := Color("#748e89")
	if is_earned:
		ink = Color("#ffcf64")
	for y in range(7):
		for x in range(9):
			if STAMP_SHAPES[category][y][x] == "#":
				stamp.set_pixel(x + 3, y + 1, Color("#163c40"))
				stamp.set_pixel(x + 3, y, ink)
	if is_earned:
		for mark in range(index + 1):
			stamp.set_pixel(7 - index + mark * 2, 9, Color("#163c40"))
			stamp.set_pixel(7 - index + mark * 2, 10, ink)
	return ImageTexture.create_from_image(stamp)


## 只有实际绘制出的行才标为已读，快速切页或直接关闭不会误清其他页。
func _draw() -> void:
	if book == null:
		return
	if book.completed == Catalog.ACHIEVEMENTS.size():
		var gold := Color("#efb854")
		draw_rect(Rect2(25, 14, 270, 152), gold, false, 1.0)
		for x in [25, 294]:
			for y in [14, 165]:
				draw_rect(Rect2(x - 2, y - 1, 5, 3), gold)
				draw_rect(Rect2(x - 1, y - 2, 3, 5), gold)
				draw_rect(Rect2(x, y, 1, 1), Color("#fff1b8"))
	if not $List.visible:
		return
	var has_changes := false
	for index in range(PAGE_SIZE):
		if not rows.get_child(index).visible:
			continue
		var goal := category_goals[page * PAGE_SIZE + index]
		if book.unread.has(goal.id):
			book.unread.erase(goal.id)
			has_changes = true
	if has_changes:
		book.has_unread_changes = true
		page_read.emit()
	$List/Category.text = Catalog.CATEGORIES[category]
	if book.has_unread(category):
		$List/Category.text += " · 新"


## 选中本页的一行，在底部逐组列出缺口。完成后仍可查看各地累计数与最佳连钓。
func select_row(index: int) -> void:
	selected_row = index
	for row in rows.get_children():
		var is_selected := row.get_index() == selected_row
		row.theme_type_variation = &"PrimaryButton" if is_selected else &"Button"
		var ink := Color("#192c30") if is_selected else Color("#edf0db")
		row.get_node("Name").add_theme_color_override("font_color", ink)
		row.get_node("Progress").add_theme_color_override("font_color", ink)
	var goal := category_goals[page * PAGE_SIZE + index]
	$List/Condition.text = goal.description
	details.clear()
	match goal.metric:
		"best_streak":
			details.append("本次 %d / 最佳 %d / 目标 %d" % [book.current_streak, book.stats.best_streak, goal.target])
		"least_site":
			for site in range(Fish.LOCATIONS.size()):
				var count: int = book.site_counts[site]
				var gap := maxi(goal.target - count, 0)
				if gap == 0:
					details.append("%s %d/%d  已达成" % [Fish.LOCATIONS[site], count, goal.target])
				else:
					details.append("%s %d/%d  还差 %d 尾" % [Fish.LOCATIONS[site], count, goal.target, gap])
		"periods":
			var missing: Array[String] = []
			for period in range(Catalog.PERIODS.size()):
				if not book.caught_periods.has(period):
					missing.append(Catalog.PERIODS[period])
			if not missing.is_empty():
				details.append("还缺 " + "、".join(missing))
		"lake_species", "creek_species", "bay_species", "original_species", "least_species":
			var target: int = goal.target if goal.metric == "least_species" else 1
			for fish in book.missing_fish(goal):
				var count: int = book.species_counts[fish.id]
				details.append("%s %s  差 %d 尾  Lv.%d" % [Fish.LOCATIONS[fish.site], fish.name, target - count, fish.rod])
	if details.is_empty():
		var current := book.progress(goal)
		var text := "当前 %d/%d  已达成" % [current, goal.target]
		if not book.unlocked.has(goal.id):
			text = "当前 %d/%d  还差 %d" % [current, goal.target, goal.target - current]
		if goal.has("minimum_rod") and not book.unlocked.has(goal.id):
			text += "  需 Lv.%d 竿" % goal.minimum_rod
		details.append(text)
	detail_index = -1
	next_detail()


## 循环查看选中条件下的所有分组。
func next_detail() -> void:
	detail_index = wrapi(detail_index + 1, 0, details.size())
	$List/Gap.text = details[detail_index]
	$List/More.visible = details.size() > 1
	$List/More.text = "明细 %d/%d" % [detail_index + 1, details.size()]
