extends RefCounted

const Fish = preload("res://scenes/fishing_catalog.gd")
const CATEGORIES := ["渔获", "图鉴", "探索", "技巧", "成长与精通"]
const PERIODS := ["白昼", "黄昏", "夜晚"]
const TITLES := {"": 0, "湖边新友": 6, "逐浪钓手": 12, "三水名家": 18}
const ORIGINAL_SITES := [
	["crucian", "perch", "koi", "moon_carp"],
	["minnow", "trout", "blue_char", "pine_pike"],
	["bream", "redfin", "sun_eel", "star_ray"],
]
const SET_METRICS := ["lake_species", "creek_species", "bay_species"]

# 首版分册按展示顺序固定。后续分册另建清单，避免影响十二鱼谱、称号与纪念边框。
const ACHIEVEMENTS := [
	{"id": "catch_1", "category": 0, "name": "第一尾", "metric": "total", "target": 1, "description": "成功钓到第一尾鱼"},
	{"id": "catch_10", "category": 0, "name": "渐入佳境", "metric": "total", "target": 10, "description": "累计成功钓到 10 尾鱼"},
	{"id": "catch_50", "category": 0, "name": "满载而归", "metric": "total", "target": 50, "description": "累计成功钓到 50 尾鱼"},
	{"id": "catch_150", "category": 0, "name": "湖畔老手", "metric": "total", "target": 150, "description": "累计成功钓到 150 尾鱼"},
	{"id": "species_6", "category": 1, "name": "半本鱼谱", "metric": "species", "target": 6, "description": "成功钓到 6 种不同的鱼"},
	{"id": "lake_set", "category": 1, "name": "芦苇湖见闻", "metric": "lake_species", "target": 4, "description": "集齐芦苇湖的 4 种鱼"},
	{"id": "creek_set", "category": 1, "name": "松影溪见闻", "metric": "creek_species", "target": 4, "description": "集齐松影溪的 4 种鱼"},
	{"id": "bay_set", "category": 1, "name": "落日湾见闻", "metric": "bay_species", "target": 4, "description": "集齐落日湾的 4 种鱼"},
	{"id": "original_set", "category": 1, "name": "十二鱼谱", "metric": "original_species", "target": 12, "description": "集齐首版 12 种鱼"},
	{"id": "sites_3", "category": 2, "name": "三水初探", "metric": "least_site", "target": 1, "description": "三个钓点各成功钓到 1 尾鱼"},
	{"id": "rain_5", "category": 2, "name": "听雨垂钓", "metric": "rain_catches", "target": 5, "description": "阵雨时抛竿并成功钓到鱼 5 次"},
	{"id": "night_5", "category": 2, "name": "夜色浮漂", "metric": "night_catches", "target": 5, "description": "夜晚抛竿并成功钓到鱼 5 次"},
	{"id": "periods_3", "category": 2, "name": "朝暮之间", "metric": "periods", "target": 3, "description": "白昼、黄昏、夜晚各抛竿并成功 1 次"},
	{"id": "streak_3", "category": 3, "name": "稳稳三竿", "metric": "best_streak", "target": 3, "description": "一次游玩连续成功 3 竿"},
	{"id": "streak_10", "category": 3, "name": "一竿不乱", "metric": "best_streak", "target": 10, "description": "一次游玩连续成功 10 竿"},
	{"id": "quick_5", "category": 3, "name": "眼疾手快", "metric": "quick_catches", "target": 5, "description": "咬钩后 0.8 秒内收竿并成功 5 次"},
	{"id": "calm_1", "category": 3, "name": "从容收线", "metric": "calm_catches", "target": 1, "minimum_rod": 2, "description": "完成 1 次挣扎，张力始终低于 70%"},
	{"id": "calm_5", "category": 3, "name": "收放自如", "metric": "calm_catches", "target": 5, "minimum_rod": 2, "description": "完成 5 次挣扎，张力始终低于 70%"},
	{"id": "rod_2", "category": 4, "name": "初换新竿", "metric": "rod", "target": 2, "description": "解锁 Lv.2 玻纤竿"},
	{"id": "rod_4", "category": 4, "name": "星纹在手", "metric": "rod", "target": 4, "description": "解锁 Lv.4 星纹竿"},
	{"id": "rare_10", "category": 4, "name": "深水来客", "metric": "rare", "target": 10, "minimum_rod": 2, "description": "累计钓到 10 尾稀有或传奇鱼"},
	{"id": "legend_10", "category": 4, "name": "传奇常客", "metric": "legend", "target": 10, "minimum_rod": 3, "description": "累计钓到 10 尾传奇鱼，可重复"},
	{"id": "sites_30", "category": 4, "name": "三地常客", "metric": "least_site", "target": 30, "description": "三个钓点各钓到至少 30 尾鱼"},
	{"id": "species_3_each", "category": 4, "name": "鱼谱再访", "metric": "least_species", "target": 3, "description": "首版 12 种鱼各钓到至少 3 尾"},
]

var unlocked := {}
var unread: Array[String] = []
var selected_title := ""
var pending_title := ""
var should_fill_legacy_title := false
var stats := {"rain_catches": 0, "night_catches": 0, "best_streak": 0, "quick_catches": 0, "calm_catches": 0}
var caught_periods: Array[int] = []
var current_streak := 0
var metrics := {}
var site_counts := [0, 0, 0]
var species_counts := {}
var completed := 0
var recommendation := {}
var advice := ""
var has_unread_changes := false
var pending_ids: Array[String] = []
var notices: Array[String] = []


## 读入同一份存档中的永久成就与累计统计，保留后续版本的合法未知 ID。
func read_save(config: ConfigFile) -> void:
	var title: Variant = config.get_value("achievements", "selected_title", "")
	if title is String and TITLES.has(title):
		selected_title = title
	# 旧版空白称号没有区分从未佩戴和主动卸下，仅升级时补戴一次。
	var version: Variant = config.get_value("achievements", "version", 0)
	should_fill_legacy_title = selected_title.is_empty() and (not version is int or version < 2)
	var saved: Variant = config.get_value("achievements", "unlocked", {})
	if saved is Dictionary:
		for id in saved:
			if id is String and saved[id] is int and saved[id] >= 0:
				unlocked[id] = saved[id]
	var ids: Variant = config.get_value("achievements", "unread", [])
	if ids is Array or ids is PackedStringArray:
		for id in ids:
			if id is String and unlocked.has(id) and not unread.has(id):
				unread.append(id)
	for key in stats:
		var count: Variant = config.get_value("achievement_stats", key, 0)
		if count is int and count > 0:
			stats[key] = count
	var periods: Variant = config.get_value("achievement_stats", "caught_periods", [])
	if periods is Array or periods is PackedInt32Array:
		for period in periods:
			if period is int and period >= 0 and period < PERIODS.size() and not caught_periods.has(period):
				caught_periods.append(period)


## 将永久记录合并到游戏的待写配置，当前连续数仅属于本次启动。
func write_save(config: ConfigFile) -> void:
	config.set_value("achievements", "version", 2)
	config.set_value("achievements", "unlocked", unlocked)
	config.set_value("achievements", "unread", Array(unread))
	config.set_value("achievements", "selected_title", selected_title)
	for key in stats:
		config.set_value("achievement_stats", key, stats[key])
	config.set_value("achievement_stats", "caught_periods", Array(caught_periods))


## 仅在成功入手后累计抛竿时段、阵雨、反应秒数和本竿控线结果。
func record_catch(period: int, was_raining: bool, reaction: float, struggled: bool, peak: float) -> void:
	current_streak += 1
	stats.best_streak = maxi(stats.best_streak, current_streak)
	if was_raining:
		stats.rain_catches += 1
	if period == 2:
		stats.night_catches += 1
	if not caught_periods.has(period):
		caught_periods.append(period)
	# 两个浮点秒数相减可能让恰好 0.8 秒的结果略大于边界。
	if reaction >= 0.0 and reaction <= 0.8 + 1e-9:
		stats.quick_catches += 1
	if struggled and peak < 0.7:
		stats.calm_catches += 1


## 从图鉴和最高已解锁竿重算指标。首版各地见闻与再访只看固定鱼种。
func refresh_metrics(catches: Dictionary, highest_rod: int) -> void:
	metrics = stats.duplicate()
	metrics.merge({"total": 0, "species": 0, "original_species": 0, "rare": 0, "legend": 0,
		"periods": caught_periods.size(), "rod": highest_rod})
	site_counts.fill(0)
	species_counts.clear()
	for fish in Fish.FISH:
		var count: int = catches.get(fish.id, 0)
		metrics.total += count
		if count > 0:
			metrics.species += 1
		if fish.site < site_counts.size():
			site_counts[fish.site] += count
		if fish.rarity >= 2:
			metrics.rare += count
		if fish.rarity == 3:
			metrics.legend += count
	for site in range(ORIGINAL_SITES.size()):
		var discovered := 0
		for id in ORIGINAL_SITES[site]:
			var count: int = catches.get(id, 0)
			species_counts[id] = count
			if count > 0:
				discovered += 1
		metrics[SET_METRICS[site]] = discovered
		metrics.original_species += discovered
	metrics.least_site = site_counts.min()
	metrics.least_species = species_counts.values().min()


## 返回目标目前的进度。连续挑战每局重新开始，历史最佳只用于永久解锁。
func progress(goal: Dictionary) -> int:
	if goal.metric == "best_streak":
		return current_streak
	return metrics[goal.metric]


## 仅在载入、捕获或首次购买时调用。返回此次新增 ID，便于购买失败时精确撤回。
func evaluate(catches: Dictionary, highest_rod: int, historical := false) -> Array[String]:
	refresh_metrics(catches, highest_rod)
	var timestamp := 0
	if not historical:
		timestamp = int(Time.get_unix_time_from_system())
	var added: Array[String] = []
	completed = 0
	for goal in ACHIEVEMENTS:
		if not unlocked.has(goal.id) and metrics[goal.metric] >= goal.target:
			unlocked[goal.id] = timestamp
			unread.append(goal.id)
			pending_ids.append(goal.id)
			added.append(goal.id)
		if unlocked.has(goal.id):
			completed += 1
	if historical and completed < TITLES[selected_title]:
		selected_title = ""
	# 只在跨过新门槛时换称号，普通捕获和读档保留手动选择。
	var previous_count := completed - added.size()
	if should_fill_legacy_title:
		previous_count = 0
		should_fill_legacy_title = false
	for title in TITLES:
		var threshold: int = TITLES[title]
		if previous_count < threshold and threshold <= completed:
			selected_title = title
			pending_title = title
			previous_count = threshold
	return added


## 找出还缺的首版鱼。按图鉴顺序保留同分项，供推荐和详情共用。
func missing_fish(goal: Dictionary) -> Array[Dictionary]:
	var missing: Array[Dictionary] = []
	var site := SET_METRICS.find(goal.metric)
	var target := 1
	if goal.metric == "least_species":
		target = goal.target
	for fish in Fish.FISH:
		if not species_counts.has(fish.id) or (site >= 0 and site != fish.site):
			continue
		if species_counts[fish.id] < target:
			missing.append(fish)
	return missing


## 按当前装备挑一个可以推进的目标。固定优先级之后比较完成比例，同分保留清单中较早的一项。
func update_recommendation(rod_level: int) -> void:
	recommendation = {}
	if completed == ACHIEVEMENTS.size():
		advice = "全部达成  ·  历史最佳连续 %d 竿" % stats.best_streak
		return

	var priorities := ["streak_3", "calm_1"]
	if metrics.total == 0:
		priorities.push_front("catch_1")
	if metrics.original_species == 12:
		priorities = ["sites_30", "streak_10"]
	var best_rank := priorities.size()
	var best_ratio := -1.0
	var blocked := {}
	var required_level := Fish.ROD_NAMES.size() + 1
	for goal in ACHIEVEMENTS:
		if unlocked.has(goal.id):
			continue
		var minimum: int = goal.get("minimum_rod", 1)
		if goal.metric in SET_METRICS or goal.metric in ["original_species", "least_species", "species"]:
			minimum = Fish.ROD_NAMES.size()
			for fish in missing_fish(goal):
				# 再访按最少尾数计算，只推荐当前能补齐最大缺口的鱼。
				if goal.metric == "least_species" and species_counts[fish.id] != metrics.least_species:
					continue
				minimum = mini(minimum, fish.rod)
		if rod_level < minimum:
			if minimum < required_level:
				required_level = minimum
				blocked = goal
			continue
		var rank := priorities.find(goal.id)
		if rank == -1:
			rank = priorities.size()
		var ratio: float = float(progress(goal)) / goal.target
		if rank < best_rank or (rank == best_rank and ratio > best_ratio):
			recommendation = goal
			best_rank = rank
			best_ratio = ratio

	if recommendation.is_empty():
		recommendation = blocked
		var action := "购买"
		if metrics.rod >= required_level:
			action = "换上"
		advice = "%s  ·  请%s Lv.%d %s" % [blocked.name, action, required_level, Fish.ROD_NAMES[required_level - 1]]
		return

	var goal := recommendation
	var count := progress(goal)
	var gap: int = goal.target - count
	var group := ""
	var unit := ""
	match goal.metric:
		"least_site":
			group = Fish.LOCATIONS[site_counts.find(count)] + " "
			unit = " 尾"
		"least_species":
			for fish in missing_fish(goal):
				if species_counts[fish.id] == count and fish.rod <= rod_level:
					group = fish.name + " "
					break
			unit = " 尾"
		"best_streak":
			unit = " 竿"
		"species", "lake_species", "creek_species", "bay_species", "original_species":
			unit = " 种"
		"rod":
			unit = " 级"
		"periods":
			unit = " 个时段"
		"total", "rare", "legend":
			unit = " 尾"
		_:
			unit = " 次"
	advice = "推荐  %s  ·  %s%d/%d  还差 %d%s" % [goal.name, group, count, goal.target, gap, unit]


## 写盘后将待提示的 ID 合并为历史汇总或本次解锁提示，发送后不再重复。
func commit_notices() -> void:
	has_unread_changes = false
	if not pending_title.is_empty():
		if selected_title == pending_title:
			notices.append("已自动佩戴 · " + selected_title)
		pending_title = ""
	if pending_ids.is_empty():
		return
	var historical := 0
	var earned := 0
	var first_name := ""
	for goal in ACHIEVEMENTS:
		if not pending_ids.has(goal.id):
			continue
		if unlocked[goal.id] == 0:
			historical += 1
			continue
		if earned == 0:
			first_name = goal.name
		earned += 1
	if historical > 0:
		notices.append("已补发 %d 项成就" % historical)
	if earned == 1:
		notices.append("成就 · " + first_name)
	elif earned > 1:
		notices.append("成就 · %s 等 %d 项" % [first_name, earned])
	pending_ids.clear()


## 返回首版分册是否有未读项，可选分类用于标出其他页的未读记录。
func has_unread(category := -1) -> bool:
	for goal in ACHIEVEMENTS:
		if (category == -1 or category == goal.category) and unread.has(goal.id):
			return true
	return false
