extends Node2D

const SITE_SKIES := [Color("#9bc9cf"), Color("#a1c9aa"), Color("#f4b990")]
const SITE_WATERS := [Color("#397e8a"), Color("#3e8073"), Color("#666c9c")]
const SITE_BANKS := [Color("#56784f"), Color("#436b51"), Color("#826c57")]
const LIGHTING := [Color.WHITE, Color("#fac9ad"), Color("#6879aa")]
enum Pose { HOLD, CAST, PULL }
# 坐标以角色精灵左上角为原点。握点与三帧的手腕对齐，线始终从当前竿尖出发。
const GRIPS := [Vector2(25, 22), Vector2(20, 13), Vector2(21, 18)]
const ROD_TIPS := [Vector2(56, -3), Vector2(-3, -12), Vector2(44, -8)]

var site := 0
var time_of_day := 0
var is_raining := false
var is_biting := false
var rod_color: Color = Color("#d5b178")
var elapsed := 0.0
var cast_elapsed := 0.0
var bobber_target := Vector2.ZERO

@onready var lake: Node2D = get_parent()
@onready var bobber: Node2D = $"../Bobber"
@onready var angler: Sprite2D = $"../Angler"
@onready var motion = $"../AnglerMotion"


## 更新天气画面、浮漂轨迹和上钩摆动，delta 为距上一帧的秒数。
func _process(delta: float) -> void:
	elapsed += delta
	var pose := Pose.HOLD
	if bobber.visible:
		cast_elapsed = minf(cast_elapsed + delta, 0.45)
		if cast_elapsed < 0.13:
			pose = Pose.CAST
		var cast_progress := clampf((cast_elapsed - 0.13) / 0.32, 0.0, 1.0)
		var release_point: Vector2 = angler.position + ROD_TIPS[Pose.CAST]
		var float_position := release_point.lerp(bobber_target, cast_progress)
		float_position.y -= sin(cast_progress * PI) * 19.0
		if is_biting and cast_progress >= 1.0:
			float_position.y += sin(elapsed * 29.0) * 2.0
		bobber.position = float_position.round()
	angler.frame_coords.x = pose
	queue_redraw()


## 按地点、时段和降雨状态更新湖岸配色。
func set_environment(site_index: int, daylight_index: int, should_rain: bool) -> void:
	site = site_index
	time_of_day = daylight_index
	is_raining = should_rain
	var lighting: Color = LIGHTING[time_of_day]
	if is_raining:
		lighting *= Color("#b0c5cd")
	lake.get_node("WorldLight").color = lighting
	lake.get_node("天空").color = SITE_SKIES[site]
	lake.get_node("湖面").color = SITE_WATERS[site]
	lake.get_node("浅水").color = SITE_WATERS[site].lightened(0.14)
	lake.get_node("近岸草地").color = SITE_BANKS[site]
	lake.get_node("太阳").color = Color("#dbebff") if time_of_day == 2 else Color("#fff2c8")


## 在开始抛竿时重置浮漂轨迹，target 是浮漂落点。
func start_cast(target: Vector2) -> void:
	bobber_target = target
	cast_elapsed = 0.0
	is_biting = false
	angler.frame_coords.x = Pose.CAST
	bobber.position = angler.position + ROD_TIPS[Pose.CAST]
	bobber.show()


## 绘制鱼竿、鱼线、地点景物和随时间移动的水纹。
func _draw() -> void:
	var pose := angler.frame_coords.x
	var grip: Vector2 = angler.position + GRIPS[pose]
	var tip: Vector2 = angler.position + ROD_TIPS[pose]
	if motion.visible:
		grip = motion.position + motion.grip
		tip = motion.position + motion.tip
	if motion.visible and motion.bend > 0.0:
		# 弯竿两端固定在手和线头上，沿竿身法向抬高中点。
		var normal := (tip - grip).normalized().orthogonal()
		var shaft := PackedVector2Array()
		for index in range(9):
			var ratio := index / 8.0
			var offset: Vector2 = normal * motion.bend * 4.0 * ratio * (1.0 - ratio)
			shaft.append((grip.lerp(tip, ratio) + offset).round())
		draw_polyline(shaft, Color("#3e3836"), 2.0)
		draw_polyline(shaft.slice(1), rod_color, 1.0)
	else:
		draw_line(grip, tip, Color("#3e3836"), 2.0)
		draw_line(grip.lerp(tip, 0.18), tip, rod_color, 1.0)
	if bobber.visible:
		draw_line(tip, bobber.position + Vector2(0, -4), Color(0.96, 0.95, 0.85, 0.78))

	var ripple_color: Color = SITE_WATERS[site].lightened(0.24)
	for ripple_index in range(8):
		var ripple_x := 127.0 + fposmod(ripple_index * 43.0 + elapsed * 4.0, 175.0)
		var ripple_y := 112.0 + float((ripple_index * 11) % 41)
		draw_rect(Rect2(floorf(ripple_x), ripple_y, 8 + ripple_index % 4 * 5, 1), ripple_color)

	match site:
		0:
			for reed_index in range(5):
				var reed_x := 5 + reed_index * 6
				var reed_top := 109 - (reed_index % 3) * 4
				draw_rect(Rect2(reed_x, reed_top, 1, 121 - reed_top), Color("#526745"))
				draw_rect(Rect2(reed_x - 1, reed_top - 2, 3, 4), Color("#8c724c"))
		1:
			for tree_index in range(7):
				var tree_x := 13 + tree_index * 13
				var tree_top := 69 - (tree_index % 3) * 4
				draw_colored_polygon(PackedVector2Array([
					Vector2(tree_x, tree_top), Vector2(tree_x - 7, 91), Vector2(tree_x + 7, 91),
				]), Color("#315a54"))
		2:
			draw_rect(Rect2(253, 121, 25, 2), Color("#c991a4"))
			draw_rect(Rect2(246, 134, 41, 2), Color("#bc879d"))
			draw_rect(Rect2(258, 145, 20, 1), Color("#c991a4"))

	if not is_raining:
		return
	for drop_index in range(30):
		var drop_y := fposmod(drop_index * 41.0 + elapsed * 91.0, 180.0)
		var drop_x := fposmod(drop_index * 71.0 - drop_y * 0.25, 320.0)
		draw_line(Vector2(floorf(drop_x), floorf(drop_y)), Vector2(floorf(drop_x) - 1, floorf(drop_y) + 4), Color(0.82, 0.91, 1.0, 0.54))
