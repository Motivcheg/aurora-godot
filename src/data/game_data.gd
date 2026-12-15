class_name GameData
extends RefCounted

const FACTIONS := {
	"nex": {
		"name": "Дети Нексуса", "class_id": "nex_prophet", "class_name": "Пророк",
		"desc": "Магия и призыв «Спутник»",
		"hp": 80, "atk": 14, "def": 6, "power": 1.0,
		"skill": "Искра", "ult": "Гнев Нексуса", "color": "6ad2ff"
	},
	"chrom": {
		"name": "Хром-Легион", "class_id": "chrom_punisher", "class_name": "Каратель",
		"desc": "Киборги, «Осадный режим»",
		"hp": 95, "atk": 12, "def": 9, "power": 1.0,
		"skill": "Осадный залп", "ult": "Протокол Хрома", "color": "ff5a5a"
	},
	"molot": {
		"name": "Гильдия Молотов", "class_id": "molot_pilot", "class_name": "Пилот",
		"desc": "Инженеры-танки, дрон и шагающий мех",
		"hp": 110, "atk": 10, "def": 12, "power": 1.0,
		"skill": "Молот грома", "ult": "Удар Молота", "color": "ffd35a"
	},
}

const MOBS := {
	"beetle": {"name": "Жук", "hp": 40, "atk": 6, "def": 2, "xp": 10, "ore": 1},
	"ranger": {"name": "Рейнджер", "hp": 55, "atk": 8, "def": 4, "xp": 16, "ore": 2},
	"keeper": {"name": "Хранитель Ядра", "hp": 120, "atk": 10, "def": 7, "xp": 60, "ore": 10},
}

const NPC_NAME := "Куратор"

static func sharp_cost(tier: int) -> int:
	return 5 + 5 * tier
