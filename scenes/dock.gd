extends Node2D

# 同一套建筑用于实景和预览，原点在码头左侧的地面线上。
var style := 0
var clock := 0.0
const INK := Color("#342b39")
const TIMBER := Color("#764634")
const WOOD := Color("#be7746")
const EDGE := Color("#ffc77b")


## 实景灯光单独绘制，避开夜色的全局调色。预览页使用原来的暖色。
func _ready() -> void:
	if has_node("Light"):
		$Light.draw.connect(draw_light)


## 码头灯笼和小屋窗户在黄昏、夜晚发光，切换回旧式码头时一同熄灭。
func draw_light() -> void:
	if style == 0 or get_parent().lake_effects.time_of_day == 0:
		return
	var glow := Color(1, 0.64, 0.18, 0.12)
	$Light.draw_circle(Vector2(49, -20), 12 + roundi(sin(clock * 3.0)), glow)
	$Light.draw_circle(Vector2(49, -20), 7, glow)
	$Light.draw_rect(Rect2(46, -23, 6, 7), Color("#f98b3d"))
	$Light.draw_rect(Rect2(47, -22, 4, 5), Color("#fff8a1"))
	if style != 3:
		return
	$Light.draw_circle(Vector2(16, -17), 11, glow)
	$Light.draw_rect(Rect2(10, -22, 12, 10), Color("#ffcf65"))
	$Light.draw_rect(Rect2(15, -22, 2, 10), TIMBER)
	$Light.draw_rect(Rect2(10, -18, 12, 1), TIMBER)
	$Light.draw_rect(Rect2(29, -18, 5, 6), Color("#ffb653"))
	$Light.draw_rect(Rect2(21, -35, 5, 4), Color("#ffde82"))


## 门灯轻闪，烟囱冒烟。未建设时不做动画计算。
func _process(delta: float) -> void:
	if style == 0:
		return
	clock += delta
	queue_redraw()


## 依次绘制小屋、花圃和路灯。保持角色脚下与抛竿轨迹清晰。
func _draw() -> void:
	if has_node("Light"):
		$Light.queue_redraw()
	if style == 0:
		return
	if style == 3:
		# 实景里岸草盖住了左侧桥板，把门前木板和侧梁接到原桥面。建设预览没有岸草。
		if has_node("Light"):
			var lake := get_parent()
			draw_rect(Rect2(0, 7, 54, 7), lake.get_node("码头木板").color)
			draw_rect(Rect2(0, 14, 54, 7), lake.get_node("码头侧面").color)
			draw_colored_polygon(PackedVector2Array([
				Vector2(21, 7), Vector2(23, 7), Vector2(26, 14), Vector2(24, 14),
			]), lake.get_node("木板接缝一").color)
		# 石基与横向木墙。
		draw_rect(Rect2(3, -32, 41, 32), INK)
		for row in range(6):
			draw_rect(Rect2(5, -30 + row * 4, 37, 3), WOOD)
			draw_rect(Rect2(5, -30 + row * 4, 37, 1), EDGE)
		for post in [5, 39]:
			draw_rect(Rect2(post, -31, 3, 26), TIMBER)
		for brick in range(5):
			draw_rect(Rect2(4 + brick * 8, -5, 7, 4), Color("#927b73"))
		# 小门、暖窗和窗框。
		draw_rect(Rect2(25, -22, 13, 22), INK)
		draw_rect(Rect2(27, -20, 9, 19), TIMBER)
		draw_rect(Rect2(29, -18, 5, 6), Color("#ffb653"))
		draw_rect(Rect2(33, -9, 2, 2), EDGE)
		draw_rect(Rect2(9, -23, 14, 13), INK)
		draw_rect(Rect2(10, -22, 12, 10), Color("#ffcf65"))
		draw_rect(Rect2(15, -22, 2, 10), TIMBER)
		draw_rect(Rect2(10, -18, 12, 1), TIMBER)
		draw_rect(Rect2(8, -11, 16, 2), EDGE)
		# 烟囱和阶梯式瓦顶。
		draw_rect(Rect2(32, -52, 7, 17), INK)
		draw_rect(Rect2(33, -50, 5, 13), Color("#b46345"))
		draw_rect(Rect2(31, -53, 9, 3), INK)
		for puff in range(3):
			var age := fmod(clock * 0.55 + puff / 3.0, 1.0)
			var smoke := Vector2(34 + roundf(age * 7 + sin(age * 8)), -55 - roundf(age * 13))
			draw_rect(Rect2(smoke, Vector2(3 + puff, 2 + puff)), Color(0.97, 0.94, 0.83, 0.7 * (1.0 - age)))
		for step in range(8):
			var left := 21 - step * 3
			var top := -51 + step * 3
			draw_rect(Rect2(left, top, 5 + step * 6, 4), INK)
			draw_rect(Rect2(left + 1, top + 1, 3 + step * 6, 2), Color("#b94437"))
			draw_rect(Rect2(left + 1, top + 1, 1 + step * 3, 1), Color("#ff9756"))
		draw_rect(Rect2(20, -36, 7, 6), INK)
		draw_rect(Rect2(21, -35, 5, 4), Color("#ffde82"))

	if style >= 2:
		# 花箱下方的延伸木台与岸边栈桥齐平。
		draw_rect(Rect2(0, 0, 54, 7), INK)
		draw_rect(Rect2(0, 0, 54, 3), WOOD)
		draw_rect(Rect2(0, 0, 54, 1), EDGE)
		for post in [2, 19, 42, 55]:
			draw_rect(Rect2(post, -13, 4, 14), INK)
			draw_rect(Rect2(post + 1, -12, 2, 11), WOOD)
			draw_rect(Rect2(post, -13, 4, 1), EDGE)
		draw_rect(Rect2(1, -10, 23, 4), TIMBER)
		draw_rect(Rect2(1, -10, 23, 1), EDGE)
		for box in [6, 40]:
			draw_rect(Rect2(box, -5, 16, 7), INK)
			draw_rect(Rect2(box + 1, -4, 14, 5), TIMBER)
			draw_rect(Rect2(box, -5, 16, 2), WOOD)
			for flower in range(4):
				var stem := Vector2(box + 2 + flower * 4, -7 - (flower % 2) * 3)
				draw_rect(Rect2(stem, Vector2(2, 5)), Color("#5b9950"))
				draw_rect(Rect2(stem - Vector2(1, 2), Vector2(4, 3)), Color("#ff877e"))
				draw_rect(Rect2(stem - Vector2(0, 2), Vector2(2, 2)), Color("#fff0a3"))

	# 弯钩灯架的右缘留在人物左侧。
	draw_rect(Rect2(55, -33, 5, 36), INK)
	draw_rect(Rect2(56, -32, 2, 34), WOOD)
	draw_rect(Rect2(45, -32, 16, 4), INK)
	draw_rect(Rect2(46, -31, 14, 1), EDGE)
	draw_rect(Rect2(48, -29, 2, 5), INK)
	var glow := 8 + roundi(sin(clock * 3.0))
	draw_circle(Vector2(49, -20), glow, Color(1, 0.7, 0.24, 0.2))
	draw_rect(Rect2(45, -25, 8, 11), INK)
	draw_rect(Rect2(46, -23, 6, 7), Color("#f98b3d"))
	draw_rect(Rect2(47, -22, 4, 5), Color("#fff8a1"))
	draw_rect(Rect2(44, -25, 10, 2), INK)
	draw_rect(Rect2(53, 0, 9, 4), TIMBER)
