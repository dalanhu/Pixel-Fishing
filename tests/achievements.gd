extends SceneTree

const Book = preload("res://scenes/achievement_catalog.gd")

var failures := 0


## 直接在内存构造记录，不启动钓鱼场景，也不访问玩家存档。
func _initialize() -> void:
	var ids := {}
	for goal in Book.ACHIEVEMENTS:
		check(not ids.has(goal.id), goal.id + " 的 ID 重复")
		ids[goal.id] = true
		check_threshold(goal)
	check(ids.size() == 24, "首版应当有 24 项")

	var book := Book.new()
	var catches := {}
	for fish in Book.Fish.FISH:
		catches[fish.id] = 15
	var historical := book.evaluate(catches, 4, true)
	check(historical.size() == 16, "满图鉴高计数旧档应补发 16 项")
	check(book.selected_title == "逐浪钓手", "一次跨过两个门槛应佩戴最高称号")
	book.commit_notices()
	check(book.notices.count("已自动佩戴 · 逐浪钓手") == 1, "补发后只提示最高称号一次")
	for id in historical:
		check(book.unlocked[id] == 0, id + " 历史补发不得伪造时间")
	check(book.evaluate(catches, 4).is_empty(), "重复检查不能补发第二次")
	for index in range(10):
		book.record_catch(index % 3, true, 0.8, true, 0.69)
	for index in range(2):
		book.record_catch(2, false, 0.81, false, 0.0)
	check(book.evaluate(catches, 4).size() == 8, "新增统计应能解锁其余 8 项")
	check(book.completed == 24, "首版可全部完成")
	check(book.selected_title == "三水名家", "跨过 18 项应自动换上三水名家")
	check_titles()
	book.update_recommendation(4)
	check(book.recommendation.is_empty(), "全完成后仍有推荐")

	var grouped := Book.new()
	grouped.evaluate({"crucian": 45, "minnow": 45}, 4)
	check(not grouped.unlocked.has("sites_30"), "空白钓点不能达标")
	for fish in Book.Fish.FISH:
		catches[fish.id] = 1
	catches.crucian = 40
	catches.minnow = 25
	catches.bream = 16
	grouped.evaluate(catches, 4)
	grouped.update_recommendation(4)
	check(grouped.advice.contains("落日湾 19/30  还差 11 尾"), "推荐应选择最大缺口")
	print("首版成就检查完毕，共 %d 项，失败 %d 次" % [ids.size(), failures])
	quit(1 if failures > 0 else 0)


## 用最后一尾鱼触发各档称号，验证跨门槛、手动选择、重启和旧档升级。
func check_titles() -> void:
	for title in Book.TITLES:
		if title.is_empty():
			continue
		var book := Book.new()
		for index in range(1, Book.TITLES[title]):
			book.unlocked[Book.ACHIEVEMENTS[index].id] = 1
		book.evaluate({}, 1)
		check(book.selected_title == "", "未到门槛不能佩戴" + title)
		book.evaluate({"crucian": 1}, 1)
		check(book.selected_title == title, "达到门槛应自动佩戴" + title)
		book.commit_notices()
		book.evaluate({"crucian": 2}, 1)
		book.commit_notices()
		check(book.notices.count("已自动佩戴 · " + title) == 1, "重复结算不得重复提示")
		book.selected_title = ""
		var config := ConfigFile.new()
		book.write_save(config)
		var restarted := Book.new()
		restarted.read_save(config)
		restarted.evaluate({"crucian": 2}, 1, true)
		check(restarted.selected_title.is_empty(), "重启应保留卸下选择")
		config.set_value("achievements", "version", 1)
		var legacy := Book.new()
		legacy.read_save(config)
		legacy.evaluate({"crucian": 2}, 1, true)
		check(legacy.selected_title == title, "旧档空白应补戴" + title)
		config.set_value("achievements", "selected_title", "湖边新友")
		var manual := Book.new()
		manual.read_save(config)
		manual.evaluate({"crucian": 2}, 1, true)
		check(manual.selected_title == "湖边新友", "保留旧档已佩戴的称号")


## 逐个目标验证差一、刚好达到、超额、重启与历史补发，确保时间戳和未读记录不重复。
func check_threshold(goal: Dictionary) -> void:
	var book := Book.new()
	var catches := {}
	var level := 1
	for value in range(goal.target - 1, goal.target + 2):
		match goal.metric:
			"total":
				catches.crucian = value
			"species", "original_species", "lake_species", "creek_species", "bay_species":
				var site := Book.SET_METRICS.find(goal.metric)
				var available := Book.Fish.FISH
				if site >= 0:
					available = Book.Fish.FISH.slice(site * 4, site * 4 + 4)
				for fish in available.slice(0, value):
					catches[fish.id] = 1
			"least_site":
				catches = {"crucian": value, "minnow": value, "bream": value}
			"least_species":
				for fish in Book.Fish.FISH:
					catches[fish.id] = value
			"periods":
				book.caught_periods.assign([0, 1, 2].slice(0, value))
			"rod":
				level = mini(value, 4)
			"rare":
				catches = {"koi": value - 1, "moon_carp": 1}
			"legend":
				catches.star_ray = value
			_:
				book.stats[goal.metric] = value
		var added := book.evaluate(catches, level)
		check(added.has(goal.id) == (value == goal.target), goal.id + " 首次跨线时机错误")
	check(book.unlocked.get(goal.id, 0) > 0, goal.id + " 缺少时间")
	check(book.unread.count(goal.id) == 1, goal.id + " 未读数异常")

	var saved := ConfigFile.new()
	book.write_save(saved)
	var restarted := Book.new()
	restarted.read_save(saved)
	check(restarted.evaluate(catches, level, true).is_empty(), goal.id + " 重启重复解锁")
	check(restarted.unlocked.get(goal.id) == book.unlocked.get(goal.id), goal.id + " 重启后时间改变")
	saved.erase_section("achievements")
	var migrated := Book.new()
	migrated.read_save(saved)
	check(migrated.evaluate(catches, level, true).has(goal.id), goal.id + " 超额读档未补发")


## 失败时报告出错的目标，并在全部检查结束后返回非零退出码。
func check(is_valid: bool, message: String) -> void:
	if not is_valid:
		failures += 1
		push_error(message)
