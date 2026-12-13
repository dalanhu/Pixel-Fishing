extends Node2D

# 复用原人物图集。局部坐标的原点与人物左上角一致，脚始终留在码头上。
enum State { REST, HOOK_TUG, BRACE, REEL_FIGHT, DEJECTED }
const HIP := Vector2(15, 28)
const NECK := Vector2(15, 16)
const HOLD := 0
const PULL := 2

var state := State.REST
var seconds := 0.0
var rhythm := 0.0
var effort := 0.0
var grip := Vector2.ZERO
var tip := Vector2.ZERO
var bend := 0.0
var body_angle := 0.0
var head_angle := 0.0
var drop := 0.0
var pose := HOLD
var sigh := 0.0

@onready var angler: Sprite2D = $"../Angler"


## 切换动作并立即更新首帧。复位时交还原有的站立和抛竿精灵。
func play(next_state: State) -> void:
	state = next_state
	seconds = 0.0
	rhythm = 0.0
	effort = 0.0
	sigh = 0.0
	position = angler.position
	visible = state != State.REST
	angler.visible = not visible
	if visible:
		advance(0.0)


## 仅由钓鱼流程推进。delta 为秒数，收线输入、张力和鱼种拉力共同决定动作幅度。
func advance(delta: float, reeling := false, tension := 0.0, pull := 0.5) -> void:
	if state == State.REST:
		return
	seconds += delta
	pose = HOLD
	drop = 0.0
	bend = 0.0
	var lean := 0.0
	var nod := 0.0
	var rod_angle := -39.0
	match state:
		State.HOOK_TUG:
			# 猛然前倾，随后把重心拉回脚跟。
			var tug := smoothstep(0.0, 0.10, seconds) - smoothstep(0.10, 0.30, seconds)
			lean = 19.0 * tug
			nod = 9.0 * tug
			rod_angle += 27.0 * tug
			bend = 5.0 * tug
			if seconds >= 0.30:
				state = State.BRACE
				seconds = 0.0
		State.BRACE:
			pose = PULL
			var pulse := sin(seconds * 11.0)
			lean = -10.0 + 4.0 * pulse
			nod = 5.0
			rod_angle = -47.0 + 6.0 * pulse
			bend = 4.0 + pulse
		State.REEL_FIGHT:
			# 松开也保留对抗动作。鱼冲刺时加快节奏，张力越高，竿弯得越明显。
			effort = move_toward(effort, float(reeling), delta * 6.0)
			rhythm += delta * (5.0 + pull * 5.0 + effort * 2.0)
			var surge := sin(rhythm)
			var resistance := clampf(pull + tension * 0.5, 0.0, 1.5)
			lean = 5.0 - effort * 21.0 + surge * 6.0 * resistance
			nod = 5.0 + 4.0 * sin(rhythm - 0.7)
			rod_angle = -24.0 - 31.0 * effort + surge * 9.0 * resistance
			bend = 2.0 + 5.0 * tension + 2.0 * pull
			drop = 1.0 + surge
			if effort >= 0.5:
				pose = PULL
		State.DEJECTED:
			if seconds >= 1.35:
				play(State.REST)
				return
			# 空竿回弹后垂肩、低头，停一拍再抬起。
			var recoil := sin(PI * clampf(seconds / 0.20, 0.0, 1.0))
			var slump := smoothstep(0.15, 0.50, seconds) - smoothstep(1.0, 1.35, seconds)
			lean = 13.0 * slump - 11.0 * recoil
			nod = 19.0 * slump
			drop = 2.0 * slump
			rod_angle += 46.0 * slump - 19.0 * recoil
			sigh = clampf((seconds - 0.45) / 0.54, 0.0, 1.0)
			if recoil > 0.55:
				pose = PULL

	body_angle = deg_to_rad(lean)
	head_angle = body_angle + deg_to_rad(nod)
	var wrist := Vector2(25, 22)
	if pose == PULL:
		wrist = Vector2(21, 18)
	grip = (HIP + Vector2(0, roundf(drop)) + (wrist - HIP).rotated(body_angle)).round()
	tip = grip + Vector2(39.0 - bend * 0.55, 0).rotated(deg_to_rad(rod_angle)).round()
	# 高张力提竿时在控线面板下方留出空间。
	if state == State.REEL_FIGHT:
		tip.y = maxf(tip.y, -13.0)
	queue_redraw()


## 从当前皮肤取腿、上身和头部。围绕髋部与颈部转动，关节重叠一行防止露缝。
func _draw() -> void:
	var origin := Vector2(pose * 32, angler.frame_coords.y * 40)
	var atlas := angler.texture
	draw_texture_rect_region(atlas, Rect2(0, 27, 32, 13), Rect2(origin + Vector2(0, 27), Vector2(32, 13)))
	var hip := HIP + Vector2(0, roundf(drop))
	draw_set_transform(hip, body_angle)
	draw_texture_rect_region(atlas, Rect2(-15, -12, 32, 13), Rect2(origin + Vector2(0, 16), Vector2(32, 13)))
	var neck := (hip + (NECK - HIP).rotated(body_angle)).round()
	draw_set_transform(neck, head_angle)
	draw_texture_rect_region(atlas, Rect2(-15, -16, 32, 17), Rect2(origin, Vector2(32, 17)))
	draw_set_transform(Vector2.ZERO)
	if sigh > 0.0 and sigh < 1.0:
		var breath := Vector2(28 + roundf(9 * sigh), 20 - roundf(6 * sigh))
		var tint := Color(0.94, 0.99, 1.0, 1.0 - sigh)
		draw_rect(Rect2(breath, Vector2(6, 2)), tint)
		draw_rect(Rect2(breath + Vector2(2, -1), Vector2(3, 4)), tint)
