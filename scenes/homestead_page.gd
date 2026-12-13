extends Control

const Home = preload("res://scenes/homestead.gd")
const Catalog = preload("res://scenes/fishing_catalog.gd")
enum Tab { TANK, DOCK, EVENTS }

signal confirmed(tab: int, selection: int)

var home: Home
var catches: Dictionary
var balance := 0
var tab := Tab.TANK
var selection := 0
var receipt := ""


## 连接页签和预览按钮，只有确认按钮会提交给游戏保存。
func _ready() -> void:
	for index in range(3):
		get_node("Tab%d" % index).pressed.connect(select_tab.bind(index))
	for index in range($Picker.get_child_count()):
		$Picker.get_child(index).pressed.connect(select_fish.bind(index))
	$Previous.pressed.connect(browse.bind(-1))
	$Next.pressed.connect(browse.bind(1))
	$Confirm.pressed.connect(func() -> void: confirmed.emit(tab, selection))


## 载入当前档位的家园、图鉴和金币。湖面奇遇入口直接定位到待领事件。
func open_page(current_home: Home, fish_counts: Dictionary, coins: int, start_tab: int) -> void:
	home = current_home
	catches = fish_counts
	balance = coins
	select_tab(start_tab)


## 切换页面时定位到可展示鱼种、下一项工程或最近的奇遇。
func select_tab(index: int) -> void:
	tab = index
	selection = 0
	receipt = ""
	match tab:
		Tab.TANK:
			for fish in Catalog.FISH:
				if catches.has(fish.id):
					selection = Catalog.FISH.find(fish)
					break
		Tab.DOCK:
			selection = mini(home.level + 1, Home.DOCK_NAMES.size() - 1)
		Tab.EVENTS:
			selection = maxi(home.last_event, 0)
			if home.pending >= 0:
				selection = home.pending
	refresh()


## 按图鉴顺序从当前钓点选择鱼种，只改变预览。
func select_fish(slot: int) -> void:
	selection = selection - selection % 4 + slot
	refresh()


## 按方向循环浏览鱼种、码头外观或奇遇纪念册。
func browse(direction: int) -> void:
	var count := Catalog.FISH.size()
	if tab == Tab.TANK:
		direction *= 4
	elif tab == Tab.DOCK:
		count = Home.DOCK_NAMES.size()
	elif tab == Tab.EVENTS:
		count = Home.EVENTS.size()
	receipt = ""
	selection = wrapi(selection + direction, 0, count)
	refresh()


## 更新页签、物品预览和本次操作的价格及可用条件。
func refresh() -> void:
	for index in range(3):
		get_node("Tab%d" % index).disabled = index == tab
	$Tank.visible = tab == Tab.TANK
	$Picker.visible = tab == Tab.TANK
	$Scene.visible = tab != Tab.TANK
	$Scene/Dock.visible = tab == Tab.DOCK
	$Scene/Guest.visible = tab == Tab.EVENTS
	$Previous.position.x = 36 if tab == Tab.TANK else 127
	$Confirm.disabled = false
	queue_redraw()
	match tab:
		Tab.TANK:
			$Tank.swimmers.clear()
			for id in home.tank:
				for fish in Catalog.FISH:
					if fish.id == id:
						$Tank.swimmers.append(Catalog.FISH.find(fish))
						break
			$Tank/Tip.visible = home.tank.is_empty()
			$Tank/Tip.text = "选择下方亮起的鱼，放入缸中"
			if catches.is_empty():
				$Tank/Tip.text = "先去钓一尾鱼，就能带它回家"
			for slot in range($Picker.get_child_count()):
				var index := selection - selection % 4 + slot
				var button: Button = $Picker.get_child(slot)
				var id: String = Catalog.FISH[index].id
				button.theme_type_variation = &"Button"
				if index == selection:
					button.theme_type_variation = &"PrimaryButton"
				button.get_node("Mark").visible = home.tank.has(id)
				var icon: Sprite2D = button.get_node("Icon")
				icon.region_rect = Rect2(index * 24, 0, 24, 16)
				icon.modulate = Color.WHITE
				if not catches.has(id):
					icon.modulate = Color(0.1, 0.16, 0.2)
			var selected: Dictionary = Catalog.FISH[selection]
			var name_text: String = selected.name
			$Confirm.text = "放入缸中"
			if not catches.has(selected.id):
				name_text = "未发现"
				$Confirm.text = "尚未捕获"
				$Confirm.disabled = true
			elif home.tank.has(selected.id):
				$Confirm.text = "移出缸外"
			elif home.tank.size() >= home.capacity():
				$Confirm.text = "鱼缸已满"
				$Confirm.disabled = true
			$Details.text = "%s · %s   %d/%d" % [Catalog.LOCATIONS[selected.site], name_text, home.tank.size(), home.capacity()]
		Tab.DOCK:
			$Scene/Dock.style = selection
			$Scene/Dock.queue_redraw()
			$Scene/Name.text = Home.DOCK_NAMES[selection]
			$Scene/Description.text = "已拥有，随时免费换回。\n水族箱容量保持 %d 尾。" % home.capacity()
			$Scene/Counter.text = "外观 %d / 4" % (selection + 1)
			$Details.text = "金币 %d" % balance
			$Confirm.text = "换此外观"
			if selection == home.style:
				$Confirm.text = "使用中"
				$Confirm.disabled = true
			elif selection > home.level:
				var cost: int = Home.COSTS[selection]
				$Scene/Description.text = "建成后解锁此外观\n水族箱扩至 %d 尾" % (3 + selection)
				$Details.text += "   /   需 %d 金币" % cost
				$Confirm.text = "确认建设"
				if selection > home.level + 1:
					$Confirm.text = "先建前级"
					$Confirm.disabled = true
				elif balance < cost:
					$Confirm.text = "金币不足"
					$Confirm.disabled = true
		Tab.EVENTS:
			var event: Dictionary = Home.EVENTS[selection]
			var amount: int = home.memories[selection]
			$Scene/Guest.event = selection
			$Scene/Name.text = event.name
			$Scene/Description.text = event.line
			$Scene/Counter.text = "遇见 %d 次" % amount
			$Confirm.disabled = true
			$Confirm.text = "已收录"
			$Details.text = "再钓 %d 尾，迎接下一次奇遇" % home.catches_left
			if home.pending >= 0:
				$Details.text = "有奇遇待领 · " + Home.EVENTS[home.pending].name
			if selection == home.pending:
				$Confirm.disabled = false
				$Confirm.text = "收下礼物"
				$Details.text = "礼物  %s × %d" % [Catalog.BAIT_NAMES[event.bait], Home.GIFT_SIZE]
			elif amount == 0:
				$Scene/Guest.visible = false
				$Scene/Name.text = "未遇见的奇遇"
				$Scene/Description.text = "继续钓鱼，留意湖面。\n奇遇会等你回来。"
				$Confirm.text = "未收录"
			if not receipt.is_empty():
				$Details.text = receipt


## 用相同的湖景衬托建筑预览和奇遇插画，水族箱页由鱼缸负责绘制。
func _draw() -> void:
	if tab == Tab.TANK:
		return
	draw_rect(Rect2(36, 50, 82, 82), Color("#122937"))
	draw_rect(Rect2(38, 52, 78, 78), Color("#edac78"))
	draw_rect(Rect2(38, 79, 78, 20), Color("#ffcf85"))
	draw_circle(Vector2(96, 73), 9, Color("#fff1b5"))
	for index in range(26):
		var height := 10 + roundi(8 * sin(index * 0.44))
		draw_rect(Rect2(38 + index * 3, 99 - height, 3, height), Color("#78647c"))
	draw_rect(Rect2(38, 99, 78, 31), Color("#397885"))
	for index in range(9):
		draw_rect(Rect2(41 + (index * 17) % 62, 102 + index * 3, 10, 1), Color("#86b8a2"))
	if tab == Tab.DOCK:
		draw_rect(Rect2(38, 117, 78, 7), Color("#884934"))
		draw_rect(Rect2(38, 117, 78, 3), Color("#e59759"))
		for post in [41, 105]:
			draw_rect(Rect2(post, 122, 6, 8), Color("#4e3940"))
