# -*- coding: utf-8 -*-
"""Python-эталон боевой логики «Осколков Авроры».

Зеркалит src/domain/combat.gd. Правила менять только парой.
"""

M32 = 0xFFFFFFFF


def _imul(a, b):
    r = (a & 0xFFFF) * (b & 0xFFFF)
    r += ((a >> 16) * (b & 0xFFFF) + (a & 0xFFFF) * (b >> 16)) << 16
    return r & M32


class RNG:
    def __init__(self, seed):
        self.a = seed & M32

    def rand(self):
        a = (self.a + 0x6D2B79F5) & M32
        self.a = a
        t = a
        t = _imul((t ^ (t >> 15)) & M32, t | 1)
        t = (t ^ ((t + _imul((t ^ (t >> 7)) & M32, t | 61)) & M32)) & M32
        return ((t ^ (t >> 14)) & M32) / 4294967296.0


TICK = 0.1
ATTACK_CD = 1.0
SKILL_CD = 5.0
RAGE_SKILL = 60.0
RAGE_ULT = 100.0
RAGE_GAIN = 25.0
CRIT_CHANCE = 0.1
CRIT_MULT = 1.5
SKILL_POWER = 2.0
ULT_POWER = 3.0


def make_unit(spec, is_hero):
    return {
        "name": spec.get("name", "?"),
        "hp": int(spec.get("hp", 10)), "max_hp": int(spec.get("hp", 10)),
        "atk": float(spec.get("atk", 1)), "def": float(spec.get("def", 0)),
        "power": float(spec.get("power", 1.0)),
        "is_hero": is_hero, "alive": True,
        "rage": 0.0, "atk_cd": 0.0, "skill_cd": 0.0,
    }


def base_damage(atk, power, d):
    return int((atk * power * 100.0 / (100.0 + d)) // 1)


def make_battle(hero_spec, mob_spec, seed, hero_name):
    hero = make_unit(hero_spec, True)
    hero["name"] = hero_name
    return {"units": [hero, make_unit(mob_spec, False)], "rng": RNG(seed),
            "over": False, "winner": ""}


def _enemy_of(state, i):
    units = state["units"]
    for j in range(len(units)):
        if j != i and units[j]["alive"] and units[j]["is_hero"] != units[i]["is_hero"]:
            return j
    return -1


def _hero_index(state):
    for i in range(len(state["units"])):
        if state["units"][i]["is_hero"]:
            return i
    return -1


def _attack(state, i, j, power, kind, events):
    units = state["units"]
    a, b = units[i], units[j]
    if not (a["alive"] and b["alive"]):
        return
    dmg = base_damage(a["atk"], a["power"] * power, b["def"])
    crit = state["rng"].rand() < CRIT_CHANCE
    if crit:
        dmg = int(dmg * CRIT_MULT // 1)
    b["hp"] = int(b["hp"]) - dmg
    a["rage"] = min(a["rage"] + RAGE_GAIN, RAGE_ULT)
    events.append({"kind": kind, "from": a["name"], "to": b["name"], "amount": dmg, "crit": crit})
    if b["hp"] <= 0:
        b["alive"] = False
        events.append({"kind": "death", "name": b["name"]})


def tick(state, dt):
    events = []
    if state.get("over", False):
        return events
    units = state["units"]
    for u in units:
        if u["alive"]:
            u["atk_cd"] = max(0.0, u["atk_cd"] - dt)
            u["skill_cd"] = max(0.0, u["skill_cd"] - dt)
    for i in range(len(units)):
        u = units[i]
        if not u["alive"]:
            continue
        if u["atk_cd"] <= 0.0:
            j = _enemy_of(state, i)
            if j < 0:
                break
            u["atk_cd"] = ATTACK_CD
            _attack(state, i, j, 1.0, "attack", events)
            if units[j]["alive"] and u["alive"] and u["rage"] >= RAGE_SKILL and u["skill_cd"] <= 0.0:
                u["skill_cd"] = SKILL_CD
                u["rage"] = u["rage"] - RAGE_SKILL
                _attack(state, i, j, SKILL_POWER, "skill", events)
        if u["alive"]:
            k = _enemy_of(state, i)
            if k >= 0 and u["rage"] >= RAGE_ULT:
                u["rage"] = 0.0
                _attack(state, i, k, ULT_POWER, "ult", events)
    _check_over(state)
    return events


def force_ult(state):
    events = []
    if state.get("over", False):
        return events
    hero = _hero_index(state)
    if hero < 0:
        return events
    h = state["units"][hero]
    if not h["alive"] or h["rage"] < RAGE_SKILL:
        return events
    j = _enemy_of(state, hero)
    if j < 0:
        return events
    h["rage"] = max(0.0, h["rage"] - RAGE_ULT)
    _attack(state, hero, j, ULT_POWER, "ult", events)
    _check_over(state)
    return events


def _check_over(state):
    if state.get("over", False):
        return
    hero_alive = any(u["alive"] and u["is_hero"] for u in state["units"])
    foe_alive = any(u["alive"] and not u["is_hero"] for u in state["units"])
    if not foe_alive:
        state["over"] = True
        state["winner"] = "hero"
    elif not hero_alive:
        state["over"] = True
        state["winner"] = "enemies"


FACTIONS = {
    "nex": {"name": "Пророк", "hp": 80, "atk": 14, "def": 6, "power": 1.0},
    "chrom": {"name": "Каратель", "hp": 95, "atk": 12, "def": 9, "power": 1.0},
    "molot": {"name": "Пилот", "hp": 110, "atk": 10, "def": 12, "power": 1.0},
}

MOBS = {
    "beetle": {"name": "Жук", "hp": 40, "atk": 6, "def": 2, "xp": 10, "ore": 1},
    "ranger": {"name": "Рейнджер", "hp": 55, "atk": 8, "def": 4, "xp": 16, "ore": 2},
    "keeper": {"name": "Хранитель Ядра", "hp": 120, "atk": 10, "def": 7, "xp": 60, "ore": 10},
}


def roll_vein(rng):
    return 1 if rng.rand() < 0.5 else 2


def xp_needed(level):
    return 50 + 30 * (level - 1)
