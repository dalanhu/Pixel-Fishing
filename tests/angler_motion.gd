extends SceneTree

const Lake = preload("res://scenes/lakeside.tscn")


## 请将 APPDATA 指向空白的 fishing-motion-test- 开头的临时目录，避免改写玩家存档。
func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/fishing-motion-test-"):
		push_error("动画验收需要独立测试目录。")
		quit(1)
		return
	run_tests.call_deferred()


## 推进真实场景的动作时钟，验证失败、切换、暂停、换点和成功结算。
func run_tests() -> void:
	var game = Lake.instantiate()
	root.add_child(game)
	game.enter_lake()
	# 测试在一帧内模拟多次抛竿，关闭音效以免叠加播放。
	game.is_muted = true
	game.set_process(false)
	var motion = game.motion
	for outfit in range(4):
		game.outfit_index = outfit
		game.update_hud()
		game.use_action()
		game.use_action()
		assert(motion.state == motion.State.DEJECTED)
		game._process(0.6)
		assert(motion.visible and motion.head_angle > motion.body_angle)
		game.use_action()
		assert(motion.state == motion.State.REST and game.angler.visible)
		game.start_bite()
		game.hooked_fish = game.Catalog.FISH[7]
		assert(motion.state == motion.State.HOOK_TUG)
		game._process(0.35)
		assert(motion.state == motion.State.BRACE)
		game.use_action()
		assert(motion.state == motion.State.REEL_FIGHT)
		game.is_button_held = true
		game.update_struggle(0.45)
		assert(motion.effort == 1.0 and motion.bend > 2.0)
		game.is_button_held = false
		game.update_struggle(0.25)
		assert(motion.effort == 0.0 and motion.visible)
		var before_pause: float = motion.seconds
		game.open_settings()
		game._process(2.0)
		assert(motion.seconds == before_pause)
		game.leave_settings()
		game.is_space_held = true
		game.update_struggle(2.5)
		assert(motion.state == motion.State.DEJECTED)
		game._process(1.36)
		assert(motion.state == motion.State.REST and game.angler.visible)
	game.start_cast()
	game.start_bite()
	game._process(5.0)
	assert(motion.state == motion.State.DEJECTED)
	game.start_cast()
	game.start_bite()
	game.hooked_fish = game.Catalog.FISH[2]
	game.use_action()
	game.open_travel()
	game.choose_site(1)
	assert(motion.state == motion.State.REST and not game.bobber.visible)
	for index in [4, 6]:
		game.start_cast()
		game.start_bite()
		game.hooked_fish = game.Catalog.FISH[index]
		game.use_action()
		if index == 6:
			game.is_button_held = true
			game.reel_progress = 0.99
			game.update_struggle(0.1)
		assert(motion.state == motion.State.REST and game.phase == game.Phase.RESULT)
	print("四套皮肤、失败、暂停、换点及两类捕获通过")
	game.stop_audio()
	await create_timer(0.12).timeout
	game.free()
	quit()
