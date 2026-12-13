extends Control

const Village = preload("res://scenes/village.gd")
const Catalog = preload("res://scenes/fishing_catalog.gd")

signal request_pressed(resident: int)
signal return_to_lake

# 像素头像按两倍整数缩放绘制，颜色沿用湖边的墨绿、金色和暖橙。
const COLORS := {
	"#": Color("#202333"), "s": Color("#ffcc92"), "t": Color("#d7835b"),
	"w": Color("#f6ebc7"), "r": Color("#dd6547"), "b": Color("#633d32"),
	"g": Color("#469788"), "y": Color("#ffbf56"), "a": Color("#97adac"),
}
const PORTRAITS := [
	[
		".....######.....", "...##wwwwww##...", "..#wwwwwwwwww#..", "..#wwwwwwwwwa#..",
		"...#rrrrrrrr#...", "..#bbbbbbybbb#..", "..#bbbssssbbb#..", "..#bss#sss#sb#..",
		"..#bss#sss#sb#..", "..#bsttsssttb#..", "..#bbssbbssbb#..", "...##btssbt##...",
		"....#rrttrr#....", "..##rwwrrwwr##..", "..#rrwwwwwwrr#..", "..############..",
	],
	[
		"......####......", "....##gggg##....", "...#gggggggg#...", "..#gggggggggg#..",
		"..#aaaaaaaaaa#..", "..#wwssssssww#..", "..#waaassaaaw#..", "..#wss#sss#sw#..",
		"..#wst#sss#tw#..", "..#wwssttssww#..", "...#wwwwwwww#...", "...#wwbbbbww#...",
		"....#wwwwww#....", "..##g#awwa#g##..", ".#gggg#ww#gggg#.", ".##############.",
	],
	[
		".....######.....", "...##bbbbbb##...", "..#bbbyyybbbb#..", "..#byyyyyyybb#..",
		".#byyybbbyyybb#.", ".#bbbssbbbbbbb#.", ".#bbs#sssss#bb#.", ".#b#####s#####b#",
		".#b#w#s###w#s#b#", ".#bs###sss###sb#", ".#bbttssrssttbb#", ".#bbbssssssbbb#.",
		"..###ytttty###..", "...#gyyyyyyg#...", "..#ggggyyrggg#..", "..############..",
	],
]

var village: Village
var resident := 0
var receipt := {}


## 连接页签和村民选择。实际接取与发奖由湖边场景统一保存。
func _ready() -> void:
	$Requests.pressed.connect(show_resident.bind(-1))
	$Report.pressed.connect(show_report)
	for index in range(Village.RESIDENTS.size()):
		get_node("Board/Resident%d" % index).pressed.connect(show_resident.bind(index))
	$Board/Action.pressed.connect(on_action)


## 打开当前档位的渔村，优先拜访已经可以交付的村民。
func open_book(current_village: Village) -> void:
	if village != current_village:
		resident = 0
	village = current_village
	var ready := village.ready_resident()
	if ready >= 0:
		resident = ready
	show_resident(resident)


## 更新村民对话与进度。选择 -1 表示从报告页回到原来的村民。
func show_resident(index: int, delivered_request := {}) -> void:
	if index >= 0:
		resident = index
	receipt = delivered_request
	$Requests.disabled = true
	$Report.disabled = false
	$Board.show()
	$Summary.hide()
	queue_redraw()
	var total := 0
	for person in range(Village.RESIDENTS.size()):
		var button: Button = get_node("Board/Resident%d" % person)
		total += village.delivered[person]
		var target: int = village.current(person).target
		var progress: int = village.progress[person]
		var status := "可接"
		if progress == target:
			status = "领奖"
		elif progress >= 0:
			status = "%d/%d" % [progress, target]
		button.text = "%s · %s" % [Village.RESIDENTS[person], status]
		button.theme_type_variation = &"Button"
		if person == resident:
			button.theme_type_variation = &"PrimaryButton"
	$Count.text = "已交 %d 件" % total
	var request := village.current(resident)
	var amount: int = village.progress[resident]
	var chapter := "常驻"
	var stories: int = Village.REQUESTS[resident].size() - 1
	if village.delivered[resident] < stories:
		chapter = "故事 %d/%d" % [village.delivered[resident] + 1, stories]
	$Board/Action.text = "接取委托"
	$Board/Line.text = request.line
	var status_text := "不限时"
	$Board/Meter.max_value = request.target
	$Board/Meter.value = maxi(amount, 0)
	if amount == request.target:
		$Board/Action.text = "领取奖励"
		status_text = "已达标"
	elif amount >= 0:
		$Board/Action.text = "继续钓鱼"
		status_text = "进行中"
	$Board/Goal.text = "%s   %d/%d   ·   %s" % [request.goal, maxi(amount, 0), request.target, status_text]
	if not receipt.is_empty():
		request = receipt
		chapter = "已交付"
		$Board/Line.text = request.thanks
		$Board/Goal.text = "奖励已入账，鱼饵已放入鱼饵商店库存。"
		$Board/Meter.value = $Board/Meter.max_value
		$Board/Action.text = "下一件"
	$Board/Speaker.text = "%s  ·  %s  /  %s" % [Village.JOBS[resident], request.title, chapter]
	$Board/Reward.text = "报酬  %d 金币  +  %s × %d" % [request.coins, Catalog.BAIT_NAMES[request.bait], Village.BAIT_REWARD]


## 交付回执单独展示，防止连续点击直接接下另一项任务。
func on_action() -> void:
	if not receipt.is_empty():
		show_resident(resident)
		return
	var amount: int = village.progress[resident]
	if amount >= 0 and amount < village.current(resident).target:
		return_to_lake.emit()
		return
	request_pressed.emit(resident)


## 根据本次实钓记录展示报告。收入只包含进账，重鱼展示的是同一尾的尺寸。
func show_report() -> void:
	$Requests.disabled = false
	$Report.disabled = true
	$Board.hide()
	$Summary.show()
	queue_redraw()
	$Count.text = "本次出钓"
	if village.casts > village.caught + village.misses + village.withdrawn:
		$Count.text = "垂钓中"
	$Summary/Casts.text = "抛竿 %d   ·   钓获 %d 尾   ·   %d 种" % [village.casts, village.caught, village.species.size()]
	$Summary/Misses.text = "失手 %d    换点收线 %d    稀有以上 %d    交付 %d" % [village.misses, village.withdrawn, village.rare, village.handed_in]
	$Summary/Income.text = "收入 %d 金币   /   卖鱼 %d   委托 %d" % [village.fish_income + village.rewards, village.fish_income, village.rewards]
	var best := village.heaviest
	$Summary/Fish.visible = not best.is_empty()
	if best.is_empty():
		$Summary/Highlight.text = "本次还没有渔获"
		$Summary/Size.text = "钓到鱼后会在这里展示最重的一尾"
		return
	$Summary/Fish.region_rect = Rect2(Catalog.FISH.find(best.fish) * 24, 0, 24, 16)
	$Summary/Highlight.text = "最重一尾  ·  " + best.fish.name
	$Summary/Size.text = "%.1f cm  /  %d g  ·  %s" % [best.mm / 10.0, best.g, Catalog.LOCATIONS[best.fish.site]]


## 在对话左侧绘制当前村民头像，报告页留给渔获图标。
func _draw() -> void:
	if not $Board.visible:
		return
	draw_rect(Rect2(36, 72, 36, 36), Color("#325555"))
	var portrait: Array = PORTRAITS[resident]
	for row in range(portrait.size()):
		for column in range(portrait[row].length()):
			var pixel: String = portrait[row][column]
			if pixel != ".":
				draw_rect(Rect2(38 + column * 2, 74 + row * 2, 2, 2), COLORS[pixel])
