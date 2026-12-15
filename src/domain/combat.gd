class_name CombatLogic
extends RefCounted

# Детерминированная логика боя, тик 100 мс.
# Зеркалится в tests/combat_mirror.py — менять только парой.

const TICK := 0.1
const ATTACK_CD := 1.0
const SKILL_CD := 5.0
const RAGE_SKILL := 60.0
const RAGE_ULT := 100.0
const RAGE_GAIN := 25.0
const CRIT_CHANCE := 0.1
const CRIT_MULT := 1.5
const SKILL_POWER := 2.0
const ULT_POWER := 3.0

static func make_rng(seed: int) -> Dictionary:
	return {"a": seed & 0xFFFFFFFF}

static func _imul(a: int, b: int) -> int:
	var r: int = (a & 0xFFFF) * (b & 0xFFFF)
	r += ((a >> 16) * (b & 0xFFFF) + (a & 0xFFFF) * (b >> 16)) << 16
	return r & 0xFFFFFFFF

static func next_rand(rng: Dictionary) -> float:
	var a: int = rng["a"]
	a = (a + 0x6D2B79F5) & 0xFFFFFFFF
	rng["a"] = a
	var t: int = a
	t = _imul((t ^ (t >> 15)) & 0xFFFFFFFF, t | 1)
	t = (t ^ ((t + _imul((t ^ (t >> 7)) & 0xFFFFFFFF, t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
	return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

static func make_unit(spec: Dictionary, is_hero: bool) -> Dictionary:
	return {
		"name": spec.get("name", "?"),
		"hp": int(spec.get("hp", 10)), "max_hp": int(spec.get("hp", 10)),
		"atk": float(spec.get("atk", 1)), "def": float(spec.get("def", 0)),
		"power": float(spec.get("power", 1.0)),
		"is_hero": is_hero, "alive": true,
		"rage": 0.0, "atk_cd": 0.0, "skill_cd": 0.0,
	}

static func base_damage(atk: float, power: float, def: float) -> int:
	return int(floor(atk * power * 100.0 / (100.0 + def)))

static func make_battle(hero_spec: Dictionary, mob_spec: Dictionary, seed: int, hero_name: String) -> Dictionary:
	var hero := make_unit(hero_spec, true)
	hero["name"] = hero_name
	return {"units": [hero, make_unit(mob_spec, false)], "rng": make_rng(seed), "over": false, "winner": ""}

static func _enemy_of(state: Dictionary, i: int) -> int:
	var units: Array = state["units"]
	for j in units.size():
		if j != i and units[j]["alive"] and units[j]["is_hero"] != units[i]["is_hero"]:
			return j
	return -1

static func _hero_index(state: Dictionary) -> int:
	for i in state["units"].size():
		if state["units"][i]["is_hero"]:
			return i
	return -1

static func _attack(state: Dictionary, i: int, j: int, power: float, kind: String, events: Array) -> void:
	var units: Array = state["units"]
	var a: Dictionary = units[i]
	var b: Dictionary = units[j]
	if not (a["alive"] and b["alive"]):
		return
	var dmg := base_damage(a["atk"], a["power"] * power, b["def"])
	var crit := next_rand(state["rng"]) < CRIT_CHANCE
	if crit:
		dmg = int(floor(float(dmg) * CRIT_MULT))
	b["hp"] = int(b["hp"]) - dmg
	a["rage"] = minf(float(a["rage"]) + RAGE_GAIN, RAGE_ULT)
	events.append({"kind": kind, "from": a["name"], "to": b["name"], "amount": dmg, "crit": crit})
	if int(b["hp"]) <= 0:
		b["alive"] = false
		events.append({"kind": "death", "name": b["name"]})

static func tick(state: Dictionary, dt: float) -> Array:
	var events: Array = []
	if state.get("over", false):
		return events
	var units: Array = state["units"]
	for u in units:
		if u["alive"]:
			u["atk_cd"] = maxf(0.0, float(u["atk_cd"]) - dt)
			u["skill_cd"] = maxf(0.0, float(u["skill_cd"]) - dt)
	for i in units.size():
		var u: Dictionary = units[i]
		if not u["alive"]:
			continue
		if float(u["atk_cd"]) <= 0.0:
			var j := _enemy_of(state, i)
			if j < 0:
				break
			u["atk_cd"] = ATTACK_CD
			_attack(state, i, j, 1.0, "attack", events)
			if units[j]["alive"] and u["alive"] and float(u["rage"]) >= RAGE_SKILL and float(u["skill_cd"]) <= 0.0:
				u["skill_cd"] = SKILL_CD
				u["rage"] = float(u["rage"]) - RAGE_SKILL
				_attack(state, i, j, SKILL_POWER, "skill", events)
		if u["alive"]:
			var k := _enemy_of(state, i)
			if k >= 0 and float(u["rage"]) >= RAGE_ULT:
				u["rage"] = 0.0
				_attack(state, i, k, ULT_POWER, "ult", events)
	_check_over(state)
	return events

static func force_ult(state: Dictionary) -> Array:
	var events: Array = []
	if state.get("over", false):
		return events
	var units: Array = state["units"]
	var hero := _hero_index(state)
	if hero < 0:
		return events
	var h: Dictionary = units[hero]
	if not h["alive"] or float(h["rage"]) < RAGE_SKILL:
		return events
	var j := _enemy_of(state, hero)
	if j < 0:
		return events
	h["rage"] = maxf(0.0, float(h["rage"]) - RAGE_ULT)
	_attack(state, hero, j, ULT_POWER, "ult", events)
	_check_over(state)
	return events

static func _check_over(state: Dictionary) -> void:
	if state.get("over", false):
		return
	var hero_alive := false
	var foe_alive := false
	for u in state["units"]:
		if u["alive"]:
			if u["is_hero"]:
				hero_alive = true
			else:
				foe_alive = true
	if not foe_alive:
		state["over"] = true
		state["winner"] = "hero"
	elif not hero_alive:
		state["over"] = true
		state["winner"] = "enemies"
