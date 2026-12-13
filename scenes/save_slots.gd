extends RefCounted

const COUNT := 3
const INDEX_PATH := "user://last_slot.cfg"


## 根据档位返回文件名前缀，第一档沿用旧版路径。
static func get_prefix(slot: int) -> String:
	if slot == 1:
		return "user://fishing"
	return "user://fishing_%d" % slot


## 读取最近选择的档位。索引缺失或无效时沿用旧版入口。
static func get_last_slot() -> int:
	var index := ConfigFile.new()
	if index.load(INDEX_PATH) != OK:
		return 1
	var slot: Variant = index.get_value("game", "slot", 1)
	if slot is int and slot >= 1 and slot <= COUNT:
		return slot
	return 1


## 读取指定档位，返回可用配置及来源。损坏的文件仍占用档位，避免被当作空档覆盖。
static func read_slot(slot: int) -> Dictionary:
	var prefix := get_prefix(slot)
	var result := {"config": null, "is_empty": true, "is_backup": false}
	for suffix in [".cfg", ".backup.cfg"]:
		var path: String = prefix + suffix
		if not FileAccess.file_exists(path):
			continue
		result.is_empty = false
		var config := ConfigFile.new()
		if config.load(path) != OK or not config.has_section("progress"):
			continue
		result.config = config
		result.is_backup = suffix == ".backup.cfg"
		break
	return result


## 将配置写入指定档位，返回文件操作结果。只用正常主档更新备份。
static func write_slot(slot: int, config: ConfigFile) -> Error:
	var prefix := get_prefix(slot)
	var previous := read_slot(slot)
	var pending := prefix + ".pending.cfg"
	config.set_value("progress", "saved_at", Time.get_datetime_string_from_system(false, true))
	var error := config.save(pending)
	if error != OK:
		return error
	if previous.config != null and not previous.is_backup:
		error = DirAccess.copy_absolute(prefix + ".cfg", prefix + ".backup.cfg")
		if error != OK:
			return error
	return DirAccess.rename_absolute(pending, prefix + ".cfg")
