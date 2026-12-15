extends Node

const SAVE_PATH := "user://aurora_save.json"
const SAVE_VERSION := 1

func save_state(data: Dictionary) -> bool:
	var payload: Dictionary = data.duplicate(true)
	payload["v"] = SAVE_VERSION
	var f := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists(SAVE_PATH):
		dir.remove(SAVE_PATH)
	return dir.rename(SAVE_PATH + ".tmp", SAVE_PATH) == OK

func load_state() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	if int(parsed.get("v", 0)) != SAVE_VERSION:
		return {}
	return parsed
