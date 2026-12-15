class_name MiningLogic
extends RefCounted

const MINE_TIME := 2.0
const VEIN_START := 5

static func roll_vein(rng: Dictionary) -> int:
	return 1 if CombatLogic.next_rand(rng) < 0.5 else 2
