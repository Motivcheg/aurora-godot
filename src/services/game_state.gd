extends Node

signal state_changed

var data: Dictionary = {}

func _ready() -> void:
	data = SaveService.load_state()
	if data.is_empty():
		data = default_state()

func default_state() -> Dictionary:
	return {
		"faction": "", "class_id": "", "level": 1, "xp": 0, "ore": 0,
		"power": 1.0, "tier": 0,
		"quest_kills": 0, "quest_done": false,
		"world_seed": 20261215, "harvests": 0, "battles": 0,
	}

func save() -> void:
	if SaveService.save_state(data):
		state_changed.emit()

func xp_needed(level: int) -> int:
	return 50 + 30 * (level - 1)

func add_xp(amount: int) -> Array:
	data["xp"] = int(data["xp"]) + amount
	var ups: Array = []
	while int(data["xp"]) >= xp_needed(int(data["level"])):
		data["xp"] = int(data["xp"]) - xp_needed(int(data["level"]))
		data["level"] = int(data["level"]) + 1
		ups.append(int(data["level"]))
	return ups
