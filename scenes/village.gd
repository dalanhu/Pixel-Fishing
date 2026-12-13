extends RefCounted

const RESIDENTS := ["阿禾", "石伯", "小满"]
const JOBS := ["食堂掌勺", "老船匠", "观鱼员"]
const BAIT_REWARD := 2

# 每人前三件委托为连续故事，最后一件为可以再次接取的常驻委托。
# 顺序对应存档中的已交付数量。鱼饵奖励每次两份，不改变玩家当前装备。
const REQUESTS := [
	[
		{"title": "开灶啦", "line": "新锅开火，想试试湖里的鲜味。", "thanks": "鱼汤熬白了，给你留了一碗！",
		 "goal": "芦苇湖钓鱼", "rule": "lake", "target": 2, "coins": 8, "bait": 1},
		{"title": "旧菜谱", "line": "奶奶的酥鱼，得用芦苇湖的小鲫鱼。", "thanks": "就是这个味道，连鱼刺都酥了。",
		 "goal": "芦苇湖钓小鲫鱼", "rule": "crucian", "target": 3, "coins": 12, "bait": 3},
		{"title": "晚市灯火", "line": "今晚开夜市，帮我看看夜里的鱼情？", "thanks": "最后一桌客人也吃上热饭了。",
		 "goal": "夜晚抛竿并钓到鱼", "rule": "night", "target": 3, "coins": 18, "bait": 4},
		{"title": "今日鲜汤", "line": "汤锅又空了，今天哪里有鱼？", "thanks": "太好了，街坊们都有汤喝了。",
		 "goal": "任意钓点钓鱼", "rule": "any", "target": 6, "coins": 9, "bait": 1},
	],
	[
		{"title": "试水", "line": "溪口修了新码头，替我试两竿吧。", "thanks": "看来码头选对了地方。",
		 "goal": "松影溪钓鱼", "rule": "creek", "target": 2, "coins": 8, "bait": 3},
		{"title": "雨中的桨", "line": "落雨时水流急，鱼还肯咬钩吗？", "thanks": "记下了，雨天也能带客出船。",
		 "goal": "阵雨时抛竿并钓到鱼", "rule": "rain", "target": 2, "coins": 14, "bait": 2},
		{"title": "老船归港", "line": "船修好了，带我去湾里找赤鳍鲷吧。", "thanks": "红尾巴一闪，我也像年轻了十岁！",
		 "goal": "落日湾钓赤鳍鲷", "rule": "redfin", "target": 2, "coins": 22, "bait": 4},
		{"title": "巡溪", "line": "新来的船夫想听听溪上的鱼情。", "thanks": "航线画好了，多谢你跑这一趟。",
		 "goal": "松影溪钓鱼", "rule": "creek", "target": 5, "coins": 10, "bait": 3},
	],
	[
		{"title": "潮汐笔记", "line": "我在画海湾的鱼，陪我观察一会儿？", "thanks": "第一张海湾速写画好啦！",
		 "goal": "落日湾钓鱼", "rule": "bay", "target": 2, "coins": 8, "bait": 2},
		{"title": "长尾剪影", "line": "想画条长鱼，试试小虾和高级竿吧。", "thanks": "画纸都快装不下它的尾巴了！",
		 "goal": "钓到体长至少 30 厘米的鱼", "rule": "long", "target": 2, "coins": 14, "bait": 2},
		{"title": "图册封面", "line": "想用稀有鱼做封面，记得带二级竿。", "thanks": "图册印好了，扉页上有你的名字。",
		 "goal": "钓到稀有或传奇鱼", "rule": "rare", "target": 1, "coins": 24, "bait": 4},
		{"title": "新的一页", "line": "我要添一页彩绘，想看少见的鱼。", "thanks": "这片鳞光真漂亮，正好配上新颜料。",
		 "goal": "钓到少见及以上的鱼", "rule": "uncommon", "target": 3, "coins": 12, "bait": 2},
	],
]

var delivered := [0, 0, 0]
# -1 表示未接，0 表示已接但暂无渔获。达到目标后保持待领取，直到成功交付。
var progress := [-1, -1, -1]
var reminder := ""

# 本次报告只统计本次载入后的活动，不进入永久存档。
var casts := 0
var misses := 0
var withdrawn := 0
var caught := 0
var species := {}
var rare := 0
var fish_income := 0
var rewards := 0
var handed_in := 0
var heaviest := {}


## 根据村民序号返回当前委托，故事结束后停在常驻委托。
func current(resident: int) -> Dictionary:
	var index := mini(delivered[resident], REQUESTS[resident].size() - 1)
	return REQUESTS[resident][index]


## 返回首位可以领取奖励的村民序号，没有可领奖励时返回 -1。
func ready_resident() -> int:
	for resident in range(RESIDENTS.size()):
		if progress[resident] == current(resident).target:
			return resident
	return -1


## 按抛竿时的天气和时段记录渔获。同一尾可推进多件委托，只保留最新的进度提示。
func record_catch(fish: Dictionary, sample: Dictionary, period: int, rain: bool) -> void:
	caught += 1
	species[fish.id] = true
	fish_income += fish.coins
	if fish.rarity >= 2:
		rare += 1
	if sample.g > heaviest.get("g", 0):
		heaviest = {"fish": fish, "mm": sample.mm, "g": sample.g}

	var finished := 0
	for resident in range(RESIDENTS.size()):
		var request := current(resident)
		if progress[resident] < 0 or progress[resident] >= request.target:
			continue
		var qualifies := false
		match request.rule:
			"any": qualifies = true
			"lake": qualifies = fish.site == 0
			"creek": qualifies = fish.site == 1
			"bay": qualifies = fish.site == 2
			"night": qualifies = period == 2
			"rain": qualifies = rain
			"long": qualifies = sample.mm >= 300
			"rare": qualifies = fish.rarity >= 2
			"uncommon": qualifies = fish.rarity >= 1
			"crucian", "redfin": qualifies = fish.id == request.rule
		if qualifies:
			progress[resident] += 1
			reminder = "%s · %s  %d/%d" % [RESIDENTS[resident], request.title, progress[resident], request.target]
			if progress[resident] == request.target:
				finished += 1
	if finished > 0:
		reminder = "渔村 · %d 件委托达标" % finished


## 按村民分别恢复委托，缺失或异常的进度不自动发放奖励。
func read_save(config: ConfigFile) -> void:
	for resident in range(RESIDENTS.size()):
		var count: Variant = config.get_value("village", "done_%d" % resident, 0)
		var amount: Variant = config.get_value("village", "progress_%d" % resident, -1)
		if not count is int or count < 0 or count > 2147483647:
			continue
		delivered[resident] = count
		if amount is int and amount >= 0 and amount <= current(resident).target:
			progress[resident] = amount


## 和金币、鱼饵共用同一次写盘，保证领奖后不会留下旧的待领状态。
func write_save(config: ConfigFile) -> void:
	for resident in range(RESIDENTS.size()):
		config.set_value("village", "done_%d" % resident, delivered[resident])
		config.set_value("village", "progress_%d" % resident, progress[resident])
