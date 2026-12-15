# -*- coding: utf-8 -*-
import sys
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import combat_mirror as C

def test_damage_formula():
    assert C.base_damage(14, 1.0, 6) == 13, C.base_damage(14, 1.0, 6)
    assert C.base_damage(12, 2.0, 9) == 22, C.base_damage(12, 2.0, 9)
    assert C.base_damage(10, 3.0, 7) == 28, C.base_damage(10, 3.0, 7)
    assert C.base_damage(10, 1.0, 0) == 10

def test_rng_deterministic():
    r1 = C.RNG(20261215)
    r2 = C.RNG(20261215)
    seq1 = [round(r1.rand(), 8) for _ in range(10)]
    seq2 = [round(r2.rand(), 8) for _ in range(10)]
    assert seq1 == seq2
    assert all(0.0 <= v < 1.0 for v in seq1)

def test_rng_64bit_safety():
    r = C.RNG(0xDEADBEEF)
    for _ in range(1000):
        v = r.rand()
        assert 0.0 <= v < 1.0

def test_battle_hero_wins_beetle():
    b = C.make_battle(C.FACTIONS["nex"], C.MOBS["beetle"], 20261215 + 7919, "Пророк")
    ticks = 0
    while not b["over"] and ticks < 600:
        C.tick(b, C.TICK)
        ticks += 1
    assert b["over"] and b["winner"] == "hero", (b["winner"], ticks)

def test_battle_hero_wins_keeper():
    b = C.make_battle(C.FACTIONS["molot"], C.MOBS["keeper"], 20261215 + 3 * 7919, "Пилот")
    ticks = 0
    while not b["over"] and ticks < 600:
        C.tick(b, C.TICK)
        ticks += 1
    assert b["over"] and b["winner"] == "hero", (b["winner"], ticks)

def test_forced_ult_requires_rage60():
    b = C.make_battle(C.FACTIONS["chrom"], C.MOBS["beetle"], 12345, "Каратель")
    b["units"][0]["rage"] = 59.0
    assert C.force_ult(b) == []
    b["units"][0]["rage"] = 60.0
    ev = C.force_ult(b)
    assert any(e["kind"] == "ult" for e in ev)
    assert abs(b["units"][0]["rage"] - 25.0) < 1e-9, b["units"][0]["rage"]

def test_auto_ult_at_100():
    # скилл на перезарядке: тогда при ярости 100 ульта кастуется сама
    b = C.make_battle(C.FACTIONS["nex"], C.MOBS["beetle"], 777, "Пророк")
    b["units"][0]["rage"] = 100.0
    b["units"][0]["skill_cd"] = 5.0
    ev = C.tick(b, C.TICK)
    assert any(e["kind"] == "ult" for e in ev), ev
    assert b["units"][0]["rage"] == 25.0, b["units"][0]["rage"]  # автоатака в том же тике даёт +25 ярости

def test_skill_beats_ult_when_both_ready():
    # скилл готов и ульта готова: скилл тратит 60, до ульты остаётся 40 — ульта не кастуется
    b = C.make_battle(C.FACTIONS["nex"], C.MOBS["beetle"], 777, "Пророк")
    b["units"][0]["rage"] = 100.0
    ev = C.tick(b, C.TICK)
    assert any(e["kind"] == "skill" for e in ev), ev
    assert not any(e["kind"] == "ult" for e in ev), ev
    # 100 - 60 (скилл) + 25 (сам скилл даёт ярость) = 65
    assert abs(b["units"][0]["rage"] - 65.0) < 1e-9, b["units"][0]["rage"]

def test_level_math():
    assert C.xp_needed(1) == 50
    assert C.xp_needed(2) == 80
    assert C.xp_needed(3) == 110

def test_mining_roll():
    r = C.RNG(20261215)
    got = {C.roll_vein(r) for _ in range(50)}
    assert got == {1, 2}

def test_harvest_seeds_unique():
    seeds = [20261215 + n * 7919 for n in range(100)]
    assert len(set(seeds)) == 100

for name, fn in sorted(list(globals().items())):
    if name.startswith("test_"):
        fn()
        print("ok:", name)
print("ALL TESTS PASSED")
