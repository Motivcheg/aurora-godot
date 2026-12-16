extends Node2D

# «Осколки Авроры» — вертикальный срез v0.1 (Godot 4.8)
# Экраны: SELECT → WORLD → BATTLE. Логика боя/добычи — в src/domain (детерминированная).

const TILE := 40
const MAP_W := 12
const MAP_H := 20
const WALK_SPEED := 120.0
const ARRIVE_DIST := 6.0
const INTERACT_DIST := 48.0
const REACH_DIST := 70.0
const RESPAWN_SEC := 30.0
const NPC_POS := Vector2(60, 120)

const COL_BG := Color("1b1a20")
const COL_TILE_A := Color("23272e")
const COL_TILE_B := Color("1f232b")
const COL_HERO := Color("6ad2ff")
const COL_NPC := Color("8fe38f")
const COL_MOB := Color("d9564a")
const COL_MOB_DEAD := Color("5a3a3a")
const COL_VEIN := Color("d8b04a")
const COL_TEXT := Color("e8ecf1")
const COL_DIM := Color(0, 0, 0, 0.55)

enum Screen { SELECT, WORLD, BATTLE }

var screen: int = Screen.SELECT
var hero_pos := Vector2(240, 700)
var move_target := Vector2.ZERO
var moving := false
var pending_action := ""
var pending_idx := -1
var mine_vein := -1
var mine_progress := 0.0
var battle: Dictionary = {}
var battle_acc := 0.0
var battle_count: int = 0
var log_lines: Array = []
var veins: Array = []
var mobs: Array = []

var ui: CanvasLayer
var select_panel: PanelContainer
var hud_panel: PanelContainer
var hud_label: Label
var sharp_btn: Button
var note_label: Label
var battle_panel: PanelContainer
var log_label: Label
var ult_btn: Button
var result_label: Label
var back_btn: Button
var npc_panel: PanelContainer
var npc_label: Label


func _ready() -> void:
	_build_world()
	_build_ui()
	_apply_screen()


func _build_world() -> void:
	veins = [
		{"pos": Vector2(140, 180), "left": 5},
		{"pos": Vector2(360, 240), "left": 5},
		{"pos": Vector2(80, 560), "left": 5},
	]
	mobs = [
		{"key": "beetle", "pos": Vector2(340, 140), "alive": true, "respawn": 0.0},
		{"key": "beetle", "pos": Vector2(160, 380), "alive": true, "respawn": 0.0},
		{"key": "ranger", "pos": Vector2(380, 440), "alive": true, "respawn": 0.0},
		{"key": "keeper", "pos": Vector2(240, 80), "alive": true, "respawn": 0.0},
	]


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	select_panel = PanelContainer.new()
	select_panel.position = Vector2(40, 160)
	select_panel.custom_minimum_size = Vector2(400, 0)
	root.add_child(select_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	select_panel.add_child(sv)
	var title := Label.new()
	title.text = "ОСКОЛКИ АВРОРЫ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(title)
	var sub := Label.new()
	sub.text = "Выберите фракцию"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(sub)
	for key in ["nex", "chrom", "molot"]:
		var f: Dictionary = GameData.FACTIONS[key]
		var b := Button.new()
		b.text = "%s — %s\n%s" % [f["name"], f["class_name"], f["desc"]]
		b.pressed.connect(_on_faction.bind(key))
		sv.add_child(b)

	hud_panel = PanelContainer.new()
	hud_panel.position = Vector2(8, 8)
	root.add_child(hud_panel)
	hud_label = Label.new()
	hud_panel.add_child(hud_label)

	note_label = Label.new()
	note_label.position = Vector2(8, 120)
	note_label.custom_minimum_size = Vector2(464, 0)
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(note_label)

	sharp_btn = Button.new()
	sharp_btn.text = "Заточка"
	sharp_btn.position = Vector2(10, 736)
	sharp_btn.size = Vector2(200, 44)
	sharp_btn.pressed.connect(_on_sharpen)
	root.add_child(sharp_btn)

	battle_panel = PanelContainer.new()
	battle_panel.position = Vector2(10, 8)
	battle_panel.custom_minimum_size = Vector2(460, 340)
	root.add_child(battle_panel)
	var bv := VBoxContainer.new()
	battle_panel.add_child(bv)
	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(log_label)
	ult_btn = Button.new()
	ult_btn.text = "УЛЬТА"
	ult_btn.pressed.connect(_on_ult)
	bv.add_child(ult_btn)
	result_label = Label.new()
	bv.add_child(result_label)
	back_btn = Button.new()
	back_btn.text = "В мир"
	back_btn.pressed.connect(_on_back)
	back_btn.visible = false
	bv.add_child(back_btn)

	npc_panel = PanelContainer.new()
	npc_panel.position = Vector2(40, 300)
	npc_panel.custom_minimum_size = Vector2(400, 0)
	root.add_child(npc_panel)
	var nv := VBoxContainer.new()
	npc_panel.add_child(nv)
	npc_label = Label.new()
	npc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(npc_label)
	var close_btn := Button.new()
	close_btn.text = "Закрыть"
	close_btn.pressed.connect(_close_npc)
	nv.add_child(close_btn)


func _apply_screen() -> void:
	select_panel.visible = screen == Screen.SELECT
	hud_panel.visible = screen == Screen.WORLD
	sharp_btn.visible = screen == Screen.WORLD
	note_label.visible = screen == Screen.WORLD
	battle_panel.visible = screen == Screen.BATTLE
	npc_panel.visible = false
	_update_hud()
	queue_redraw()


func _update_hud() -> void:
	var d := GameState.data
	var f: Dictionary = GameData.FACTIONS.get(d["faction"], {})
	var cname: String = f.get("class_name", "—")
	hud_label.text = "%s — ур. %d\nXP %d/%d\nРуда %d\nСила скилла %.1f" % [
		cname, int(d["level"]), int(d["xp"]), GameState.xp_needed(int(d["level"])),
		int(d["ore"]), float(d["power"]),
	]
	sharp_btn.text = "Заточка (%d руды)" % GameData.sharp_cost(int(d["tier"]))


func _note(text: String) -> void:
	note_label.text = text


func _on_faction(key: String) -> void:
	var f: Dictionary = GameData.FACTIONS[key]
	var d := GameState.data
	d["faction"] = key
	d["class_id"] = f["class_id"]
	GameState.save()
	_apply_screen()


func _unhandled_input(event: InputEvent) -> void:
	if screen != Screen.WORLD:
		return
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	else:
		return
	_on_tap(pos)


func _on_tap(pos: Vector2) -> void:
	if npc_panel.visible:
		return
	if mine_vein >= 0:
		mine_vein = -1
		mine_progress = 0.0
		_note("")
	for i in mobs.size():
		var m: Dictionary = mobs[i]
		if bool(m["alive"]) and pos.distance_to(m["pos"]) <= INTERACT_DIST:
			pending_action = "mob"
			pending_idx = i
			move_target = m["pos"]
			moving = true
			return
	for i in veins.size():
		var v: Dictionary = veins[i]
		if int(v["left"]) > 0 and pos.distance_to(v["pos"]) <= INTERACT_DIST:
			pending_action = "vein"
			pending_idx = i
			move_target = v["pos"]
			moving = true
			return
	if pos.distance_to(NPC_POS) <= INTERACT_DIST:
		pending_action = "npc"
		pending_idx = 0
		move_target = NPC_POS
		moving = true
		return
	pending_action = ""
	pending_idx = -1
	move_target = pos.clamp(Vector2(20, 20), Vector2(MAP_W * TILE - 20, MAP_H * TILE - 20))
	moving = true


func _physics_process(delta: float) -> void:
	if screen == Screen.WORLD:
		_world_step(delta)
	elif screen == Screen.BATTLE:
		_battle_step(delta)


func _world_step(delta: float) -> void:
	for m in mobs:
		if not bool(m["alive"]):
			m["respawn"] = float(m["respawn"]) - delta
			if float(m["respawn"]) <= 0.0:
				m["alive"] = true
	if moving:
		var d := move_target - hero_pos
		var step := WALK_SPEED * delta
		if d.length() <= maxf(ARRIVE_DIST, step):
			hero_pos = move_target
			moving = false
			_arrive()
		else:
			hero_pos += d.normalized() * step
	if mine_vein >= 0:
		mine_progress += delta
		if mine_progress >= MiningLogic.MINE_TIME:
			_finish_mining()
	queue_redraw()


func _arrive() -> void:
	if pending_action == "mob":
		var m: Dictionary = mobs[pending_idx]
		if bool(m["alive"]) and hero_pos.distance_to(m["pos"]) <= REACH_DIST:
			_start_battle(pending_idx)
		pending_action = ""
	elif pending_action == "vein":
		var v: Dictionary = veins[pending_idx]
		if int(v["left"]) > 0 and hero_pos.distance_to(v["pos"]) <= REACH_DIST:
			mine_vein = pending_idx
			mine_progress = 0.0
		pending_action = ""
	elif pending_action == "npc":
		if hero_pos.distance_to(NPC_POS) <= REACH_DIST:
			_open_npc()
		pending_action = ""


func _start_battle(idx: int) -> void:
	var d := GameState.data
	var f: Dictionary = GameData.FACTIONS[d["faction"]]
	var lvl := int(d["level"])
	var scale := 1.0 + 0.1 * float(lvl - 1)
	var m: Dictionary = mobs[idx]
	var base: Dictionary = GameData.MOBS[m["key"]]
	var spec := {
		"name": base["name"],
		"hp": int(round(float(base["hp"]) * scale)),
		"atk": float(base["atk"]) * scale,
		"def": float(base["def"]),
	}
	var hero_spec := {
		"name": f["class_name"],
		"hp": int(f["hp"]),
		"atk": float(f["atk"]),
		"def": float(f["def"]),
		"power": float(d["power"]),
	}
	battle_count = int(d["battles"]) + 1
	d["battles"] = battle_count
	var seed: int = int(d["world_seed"]) + battle_count * 7919
	battle = CombatLogic.make_battle(hero_spec, spec, seed, f["class_name"])
	battle["mob_idx"] = idx
	log_lines = []
	battle_acc = 0.0
	result_label.text = ""
	back_btn.visible = false
	ult_btn.disabled = false
	screen = Screen.BATTLE
	_apply_screen()
	_log_line("Бой: %s (ур. %d)" % [spec["name"], lvl])


func _battle_step(delta: float) -> void:
	if battle.is_empty() or bool(battle["over"]):
		return
	battle_acc += delta
	while battle_acc >= CombatLogic.TICK and not bool(battle["over"]):
		battle_acc -= CombatLogic.TICK
		_log_events(CombatLogic.tick(battle, CombatLogic.TICK))
	_refresh_battle_ui()
	if bool(battle["over"]):
		_show_result()


func _log_events(events: Array) -> void:
	for e in events:
		match e["kind"]:
			"attack":
				_log_line("%s → %s: -%d%s" % [e["from"], e["to"], e["amount"], " КРИТ!" if bool(e["crit"]) else ""])
			"skill":
				_log_line("[СКИЛЛ] %s → %s: -%d%s" % [e["from"], e["to"], e["amount"], " КРИТ!" if bool(e["crit"]) else ""])
			"ult":
				_log_line("[УЛЬТА] %s → %s: -%d%s" % [e["from"], e["to"], e["amount"], " КРИТ!" if bool(e["crit"]) else ""])
			"death":
				_log_line("%s повержен!" % e["name"])


func _log_line(text: String) -> void:
	log_lines.append(text)
	if log_lines.size() > 12:
		log_lines.pop_front()


func _refresh_battle_ui() -> void:
	log_label.text = "\n".join(PackedStringArray(log_lines))
	var h: Dictionary = battle["units"][0]
	ult_btn.text = "УЛЬТА (%d)" % int(float(h["rage"]))
	ult_btn.disabled = bool(battle["over"]) or not bool(h["alive"]) or float(h["rage"]) < 60.0


func _on_ult() -> void:
	if battle.is_empty() or bool(battle["over"]):
		return
	_log_events(CombatLogic.force_ult(battle))
	_refresh_battle_ui()
	if bool(battle["over"]):
		_show_result()


func _show_result() -> void:
	var d := GameState.data
	if battle["winner"] == "hero":
		var m: Dictionary = mobs[int(battle["mob_idx"])]
		var base: Dictionary = GameData.MOBS[m["key"]]
		m["alive"] = false
		m["respawn"] = RESPAWN_SEC
		var ups := GameState.add_xp(int(base["xp"]))
		d["ore"] = int(d["ore"]) + int(base["ore"])
		if String(m["key"]) == "beetle" and not bool(d["quest_done"]):
			d["quest_kills"] = int(d["quest_kills"]) + 1
		var text := "ПОБЕДА! +%d XP, +%d руды" % [int(base["xp"]), int(base["ore"])]
		for lvl in ups:
			text += "\nНОВЫЙ УРОВЕНЬ: %d!" % lvl
		result_label.text = text
	else:
		result_label.text = "ПОРАЖЕНИЕ — отступаем"
	back_btn.visible = true
	ult_btn.disabled = true
	GameState.save()
	_update_hud()


func _on_back() -> void:
	screen = Screen.WORLD
	_apply_screen()


func _finish_mining() -> void:
	var d := GameState.data
	var rng := CombatLogic.make_rng(int(d["world_seed"]) + int(d["harvests"]) * 7919)
	var got := MiningLogic.roll_vein(rng)
	d["harvests"] = int(d["harvests"]) + 1
	var v: Dictionary = veins[mine_vein]
	v["left"] = int(v["left"]) - 1
	d["ore"] = int(d["ore"]) + got
	GameState.save()
	_update_hud()
	_note("+%d руды! (в жиле осталось %d)" % [got, int(v["left"])])
	mine_vein = -1
	mine_progress = 0.0


func _on_sharpen() -> void:
	var d := GameState.data
	var cost := GameData.sharp_cost(int(d["tier"]))
	if int(d["ore"]) >= cost:
		d["ore"] = int(d["ore"]) - cost
		d["tier"] = int(d["tier"]) + 1
		d["power"] = roundf((float(d["power"]) + 0.1) * 10.0) / 10.0
		GameState.save()
		_update_hud()
		_note("Заточка %d: сила скилла %.1f" % [int(d["tier"]), float(d["power"])])
	else:
		_note("Нужно %d руды" % cost)


func _open_npc() -> void:
	var d := GameState.data
	if bool(d["quest_done"]):
		npc_label.text = "%s: Слава фракции! Ядро помнит тебя." % GameData.NPC_NAME
	elif int(d["quest_kills"]) >= 3:
		d["quest_done"] = true
		d["ore"] = int(d["ore"]) + 10
		GameState.save()
		_update_hud()
		npc_label.text = "%s: Заказ выполнен! Держи 10 руды." % GameData.NPC_NAME
	else:
		npc_label.text = "%s: Уничтожь 3 жуков — получишь 10 руды. Прогресс: %d/3." % [GameData.NPC_NAME, int(d["quest_kills"])]
	npc_panel.visible = true


func _close_npc() -> void:
	npc_panel.visible = false


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, Vector2(MAP_W * TILE, MAP_H * TILE))
	if screen == Screen.SELECT:
		draw_rect(full, COL_BG)
		return
	for ty in MAP_H:
		for tx in MAP_W:
			var c := COL_TILE_A if (tx + ty) % 2 == 0 else COL_TILE_B
			draw_rect(Rect2(Vector2(tx, ty) * TILE, Vector2(TILE, TILE)), c)
	draw_rect(Rect2(NPC_POS - Vector2(14, 14), Vector2(28, 28)), COL_NPC)
	draw_string(ThemeDB.fallback_font, NPC_POS + Vector2(-26, -22), GameData.NPC_NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_TEXT)
	for v in veins:
		if int(v["left"]) > 0:
			draw_rect(Rect2(v["pos"] - Vector2(12, 12), Vector2(24, 24)), COL_VEIN)
	for m in mobs:
		var col := COL_MOB if bool(m["alive"]) else COL_MOB_DEAD
		draw_rect(Rect2(m["pos"] - Vector2(13, 13), Vector2(26, 26)), col)
	draw_rect(Rect2(hero_pos - Vector2(14, 14), Vector2(28, 28)), COL_HERO)
	if mine_vein >= 0:
		var frac := clampf(mine_progress / MiningLogic.MINE_TIME, 0.0, 1.0)
		draw_rect(Rect2(veins[mine_vein]["pos"] + Vector2(-20, -28), Vector2(40 * frac, 6)), COL_VEIN)
	if screen == Screen.BATTLE:
		draw_rect(full, COL_DIM)
