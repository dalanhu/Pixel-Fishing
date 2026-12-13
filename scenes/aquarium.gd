extends Control

const Catalog = preload("res://scenes/fishing_catalog.gd")
const FISH_SHEET = preload("res://assets/fish.png")
const WATER := ["#72d5ca", "#398fa1", "#2c8296", "#247188", "#205d78", "#194d65"]
var swimmers: Array[int] = []
var clock := 0.0


## 面板打开时按秒推进游动、水草和气泡。
func _process(delta: float) -> void:
	if is_visible_in_tree():
		clock += delta
		queue_redraw()


## 在缸内分三层游动，满缸时同层两条鱼分居两侧，转身时同步翻转鱼图。
func _draw() -> void:
	draw_rect(Rect2(0, 0, 248, 60), Color("#101e30"))
	for band in range(WATER.size()):
		draw_rect(Rect2(2, 2 + band * 9, 244, 10), Color(WATER[band]))
	draw_rect(Rect2(2, 2, 244, 2), Color("#b6f1db"))
	for beam: int in [26, 65, 174, 210]:
		var left := beam + roundi(3 * sin(clock + beam))
		draw_colored_polygon(PackedVector2Array([
			Vector2(left, 4), Vector2(left + 15, 4), Vector2(left - 7, 47), Vector2(left - 20, 47)
		]), Color(0.78, 1, 0.95, 0.07))
	for column in range(2, 246, 4):
		var height := 3 + roundi(1.5 + 1.5 * sin(column * 0.14))
		draw_rect(Rect2(column, 58 - height, 4, height), Color("#97715b"))
		draw_rect(Rect2(column, 58 - height, 4, 2), Color("#edbd82"))
	for rock: int in [7, 20, 79, 130, 139, 220, 232]:
		var height := rock % 7 + 4
		draw_rect(Rect2(rock - 2, 55 - height, 13, height), Color("#344663"))
		draw_rect(Rect2(rock, 54 - height, 9, 3), Color("#778699"))
	for stem: int in [8, 14, 23, 56, 115, 120, 185, 219, 229, 238]:
		for step in range(3 + stem % 7):
			var x := stem + roundi(sin(clock * 1.6 + step * 0.7 + stem) * 2)
			var y := 53 - step * 3
			draw_rect(Rect2(x, y, 3, 4), Color("#28785d"))
			draw_rect(Rect2(x - 2 + (step % 2) * 4, y, 3, 2), Color("#77c585"))
	for bubble in range(12):
		var y := 50 - floori(fmod(clock * 9 + bubble * 13, 45))
		var x := 11 + (bubble * 41) % 222 + roundi(sin(clock * 2 + bubble) * 3)
		draw_rect(Rect2(x, y, 2, 2), Color(0.84, 1.0, 1.0, 0.6), false, 1.0)

	for index in range(swimmers.size()):
		var lane := index % 3
		var angle := clock * (0.55 + lane * 0.16) + index * 2.0
		var x := 124.0 + sin(angle) * 103.0
		if swimmers.size() > lane + 3:
			x = 65.0 + sin(angle) * 44.0
			if index >= 3:
				x += 118.0
		var y := 13 + lane * 16 + roundi(sin(angle * 3.0) * 2)
		var facing := 1.0
		if cos(angle) > 0:
			facing = -1.0
		draw_set_transform(Vector2(roundf(x), y), 0, Vector2(facing, 1))
		draw_texture_rect_region(FISH_SHEET, Rect2(-12, -8, 24, 16), Rect2(swimmers[index] * 24, 0, 24, 16))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(4, 5, 2, 48), Color(1, 1, 1, 0.18))
	draw_rect(Rect2(242, 5, 2, 48), Color(1, 1, 1, 0.18))
