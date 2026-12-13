class_name TutorialArena
extends Node2D
## Coordinator for the 3-room interactive tutorial ("The Hollow Rift Threshold"):
## - Room 1 (West): Core step-by-step training sanctum (Move/Run, Bind, Unleash, Recall, Drops, Bond Puzzle, Reinforce Bind).
## - Room 2 (Center): Seething Woe & transparent white Mist Hazard chamber.
## - Room 3 (East): Locked combat chamber (iron gate slams shut on entry; clear all 6 Hollows to unlock room & Hollow Portal).

const DUNGEON_SCENE: String = "res://scenes/dungeon.tscn"
const WorldCueScript := preload("res://scripts/tutorial/tutorial_world_cue.gd")
const TutHudScript := preload("res://scripts/tutorial/tutorial_hud.gd")
const TutorialStepScript := preload("res://scripts/tutorial/tutorial_step.gd")
const TutorialStepsScript := preload("res://scripts/tutorial/tutorial_steps.gd")
const SCN_PALE: PackedScene = preload("res://scenes/enemies/pale.tscn")
const SCN_WOE: PackedScene = preload("res://scenes/enemies/seething_woe.tscn")
const TILES_TEX: Texture2D = preload("res://Assets/Tiles/walls_floor.png")
const TORCH_TEX: Texture2D = preload("res://Assets/Tiles/fire_animation.png")
const BANNERS_TEX: Texture2D = preload("res://Assets/Tiles/decors/dungeon_banners_sheet_96x32.png")
const WALL_VARS_TEX: Texture2D = preload("res://Assets/Tiles/dungeon_wall_variations_sheet.png")
const SFX_CHIME: AudioStream = preload("res://Assets/SFX/Spell/Impact/Spell Impact 2.wav")
const SFX_PORTAL_OPEN: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")
const SFX_GATE_CLANG: AudioStream = preload("res://Assets/SFX/SwordSounds/Sword Blocked 1.wav")
const SFX_GATE_THUD: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const SFX_GATE_OPEN: AudioStream = preload("res://Assets/SFX/SwordSounds/Sword Blocked 2.wav")

const TILE: int = 16
const SRC_ID: int = 0
const VOID_COLOR: Color = Color(0.0745, 0.0745, 0.102)

const T_FLOOR_A: Vector2i = Vector2i(12, 13)
const T_FLOOR_B: Vector2i = Vector2i(12, 14)
const T_FLOOR_ALT: Array[Vector2i] = [Vector2i(7, 13), Vector2i(8, 13), Vector2i(7, 14), Vector2i(8, 14)]
const T_WALL_TOP: Vector2i = Vector2i(2, 2)
const T_WALL_FACE: Vector2i = Vector2i(2, 4)
const T_WALL_RIM: Vector2i = Vector2i(2, 3)
const T_WALL_BOTTOM: Vector2i = Vector2i(2, 1)
const T_WALL_SIDE_L: Vector2i = Vector2i(5, 2)
const T_WALL_SIDE_R: Vector2i = Vector2i(7, 2)
const T_WALL_INNER_TL: Vector2i = Vector2i(5, 1)
const T_WALL_INNER_TR: Vector2i = Vector2i(7, 1)
const T_WALL_INNER_BL: Vector2i = Vector2i(5, 4)
const T_WALL_INNER_BR: Vector2i = Vector2i(7, 4)
const T_WALL_OUTER_BL: Vector2i = Vector2i(3, 1)
const T_WALL_OUTER_BR: Vector2i = Vector2i(1, 1)
const T_WALL_CAP_L: Vector2i = Vector2i(12, 2)
const T_WALL_CAP_R: Vector2i = Vector2i(15, 2)
const RIM_SOLID_ALT: int = 1

const TORCH_FLAME_ONLY_SHADER: String = """
shader_type canvas_item;
varying vec4 v_modulate;
void vertex() { v_modulate = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float keep = smoothstep(0.45, 0.72, c.a);
	COLOR = vec4(c.rgb, c.a * keep) * v_modulate;
}
"""

## 4 Connected Rooms + Long Soul-Orb Flight Hallway (Corridor 2 = 44 tiles = 704px!):
## Room 1 (1..20) -- Corr1 (21..25) -- Room 2 Mist (26..41) -- Long Corr2 (42..85) -- Room 3 Combat/Boss (86..105) -- Corr3 (106..110) -- Room 4 Merchant/Portal (111..126)
const R1_X0: int = 1
const R1_X1: int = 20
const R2_X0: int = 26
const R2_X1: int = 41
const R3_X0: int = 86
const R3_X1: int = 105
const R4_X0: int = 111
const R4_X1: int = 126
const ROOM_Y0: int = 2
const ROOM_Y1: int = 11
const CORR_Y0: int = 5
const CORR_Y1: int = 7

const COL_CYAN: Color = Color(0.40, 0.96, 1.0)

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var wall_layer: TileMapLayer = $World/WallLayer
@onready var content: Node2D = $World/Content
@onready var player: Player = $World/Player
@onready var hud: HUD = $HUD

var world_cue: WorldCueScript
var tut_hud: TutHudScript
var exit_portal: Portal
var tutorial_merchant: DungeonMerchant = null
var start_pos: Vector2 = Vector2.ZERO

var _floor: Dictionary = {}
var _decor_layer: TileMapLayer
var _fade_rect: ColorRect
var _room1_gate: RoomLockGate = null
var _room2_east_gate: RoomLockGate = null
var _corridor2_orb_barrier: RoomLockGate = null
var _room3_gate: RoomLockGate = null
var _room3_east_gate: RoomLockGate = null
var _stage_enemies: Array[Enemy] = []
var _steps: Array[TutorialStepScript] = []
var _step_idx: int = -1
var _current_step: TutorialStepScript = null
var _transitioning: bool = false


func _ready() -> void:
	GameConfig.in_tutorial = true
	var bg: ColorRect = get_node_or_null("Background/ColorRect") as ColorRect
	if bg != null:
		bg.color = VOID_COLOR

	_build_chambers()
	_setup_overlays()

	if hud != null and hud.minimap != null:
		hud.minimap.visible = false

	start_pos = Vector2(_r1_center_x(), float(ROOM_Y1) * TILE - 10.0)
	player.global_position = start_pos
	player.respawn_point = start_pos
	player.facing = Vector2.UP
	player.reset_physics_interpolation()
	player.form_changed.connect(_on_player_form_changed)
	player.warrior_time_up.connect(_on_player_betrayed)
	player.damaged.connect(_on_player_damaged)

	var cam: GameCamera = GameCamera.get_current(player)
	if cam != null:
		cam.snap_to_target()

	_fade_rect.color.a = 1.0
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.45)

	_build_step_pipeline()
	_advance_step()


func _exit_tree() -> void:
	GameConfig.in_tutorial = false


func _build_step_pipeline() -> void:
	_steps = [
		TutorialStepsScript.MoveIntroStep.new(),
		TutorialStepsScript.LinkTrioStep.new(),
		TutorialStepsScript.UnleashAndDetonateStep.new(),
		TutorialStepsScript.CurseRecallStep.new(),
		TutorialStepsScript.DropIntroStep.new(),
		TutorialStepsScript.GrimoireIntroStep.new(),
		TutorialStepsScript.BondPuzzleStep.new(),
		TutorialStepsScript.ReinforceBindStep.new(),
		TutorialStepsScript.EnterMistRoomStep.new(),
		TutorialStepsScript.MistHazardStep.new(),
		TutorialStepsScript.SoulOrbCorridorStep.new(),
		TutorialStepsScript.FreeRoamSwarmStep.new(),
		TutorialStepsScript.MiniBossStep.new(),
		TutorialStepsScript.MerchantIntroStep.new(),
		TutorialStepsScript.PortalReadyStep.new(),
	]
	_step_idx = -1
	_current_step = null


func _advance_step() -> void:
	if _current_step != null:
		_current_step.exit(self)
	_step_idx += 1
	if _step_idx >= _steps.size():
		_current_step = null
		return
	_current_step = _steps[_step_idx]
	_current_step.enter(self)


func _process(delta: float) -> void:
	if _transitioning or player == null:
		return

	if player.health <= 1 and not player.is_dead:
		player.heal_full()
		HitSparks.spawn(content, player.global_position + Vector2(0, -12), COL_CYAN, 8)

	for e: Enemy in living_enemies():
		if bool(e.get_meta("tutorial_docile", false)):
			e._spawn_grace = maxf(e._spawn_grace, 0.3)

	world_cue.clear_cues()

	if _current_step != null:
		_current_step.tick(self, delta)
		if _current_step != null and _current_step.completed:
			_advance_step()


func _on_paused_tick(delta: float) -> void:
	if _transitioning or _current_step == null:
		return
	_current_step.tick_paused(self, delta)
	if _current_step != null and _current_step.completed:
		_advance_step()


# ---------- Shared OOP Arena Services ----------

func room_center() -> Vector2:
	return Vector2(_r1_center_x(), float(ROOM_Y0 + ROOM_Y1 + 1) * 0.5 * TILE)


func room2_center() -> Vector2:
	return Vector2(_r2_center_x(), float(ROOM_Y0 + ROOM_Y1 + 1) * 0.5 * TILE)


func room3_center() -> Vector2:
	return Vector2(_r3_center_x(), float(ROOM_Y0 + ROOM_Y1 + 1) * 0.5 * TILE)


func room4_center() -> Vector2:
	return Vector2(_r4_center_x(), float(ROOM_Y0 + ROOM_Y1 + 1) * 0.5 * TILE)


func _r1_center_x() -> float:
	return float(R1_X0 + R1_X1 + 1) * 0.5 * TILE


func _r2_center_x() -> float:
	return float(R2_X0 + R2_X1 + 1) * 0.5 * TILE


func _r3_center_x() -> float:
	return float(R3_X0 + R3_X1 + 1) * 0.5 * TILE


func _r4_center_x() -> float:
	return float(R4_X0 + R4_X1 + 1) * 0.5 * TILE


func corridor1_entry_pos() -> Vector2:
	return Vector2(float(R1_X1 + 1) * TILE + TILE * 0.5, float(CORR_Y0 + CORR_Y1 + 1) * 0.5 * TILE)


func corridor2_entry_pos() -> Vector2:
	return Vector2(float(R2_X1 + 1) * TILE + TILE * 0.5, float(CORR_Y0 + CORR_Y1 + 1) * 0.5 * TILE)


func corridor3_entry_pos() -> Vector2:
	return Vector2(float(R3_X1 + 1) * TILE + TILE * 0.5, float(CORR_Y0 + CORR_Y1 + 1) * 0.5 * TILE)


func room3_gate_pos() -> Vector2:
	return Vector2(float(R3_X0 - 1) * TILE + TILE * 0.5, float(CORR_Y0 + CORR_Y1 + 1) * 0.5 * TILE)


func room2_trigger_x() -> float:
	return float(R2_X0) * TILE + 20.0


func corridor2_trigger_x() -> float:
	return float(R2_X1 + 1) * TILE + 8.0


func room3_trigger_x() -> float:
	return float(R3_X0) * TILE + 22.0


func room4_trigger_x() -> float:
	return float(R4_X0) * TILE + 20.0


func play_chime() -> void:
	Sfx.play_at(self, player.global_position, SFX_CHIME, -4.5, 0.02, 1.25)


func keep_tether_alive() -> void:
	if player != null and player.hollow_skills != null and player.hollow_skills.soul_tether != null:
		var st: SoulTetherSkill = player.hollow_skills.soul_tether
		if not st.anchors.is_empty():
			st._tether_timer = maxf(st._tether_timer, 7.5)


func set_bottom_hud_visible(vis: bool) -> void:
	if hud != null and hud.bottom_chrome != null:
		hud.bottom_chrome.visible = vis


func draw_frozen_body_cue(col: Color, with_ring: bool, label_txt: String = "YOUR BODY") -> void:
	if not player.has_frozen_mage():
		return
	var fpos: Vector2 = player.get_frozen_mage_pos()
	if with_ring:
		world_cue.add_ring(fpos + Vector2(0, -6), 13.0, col, 6.5)
	var overn_above_or_level: bool = player.global_position.y <= fpos.y + 8.0
	if overn_above_or_level:
		world_cue.add_badge(fpos + Vector2(0, 8), "", label_txt, col, false, -1)
	else:
		world_cue.add_badge(fpos + Vector2(0, -30), "", label_txt, col, false, 1)


func unlock_room1_gate() -> void:
	if _room1_gate != null and is_instance_valid(_room1_gate):
		var gpos: Vector2 = _room1_gate.global_position
		_room1_gate.unlock_and_free(true)
		_room1_gate = null
		Sfx.play_at(self, gpos, SFX_GATE_OPEN, -3.5, 0.04, 0.92)
		var cam: GameCamera = GameCamera.get_current(player)
		if cam != null:
			cam.add_trauma(0.18)


func unlock_room2_east_gate() -> void:
	if _room2_east_gate != null and is_instance_valid(_room2_east_gate):
		var gpos: Vector2 = _room2_east_gate.global_position
		_room2_east_gate.unlock_and_free(true)
		_room2_east_gate = null
		Sfx.play_at(self, gpos, SFX_GATE_OPEN, -3.5, 0.04, 0.94)
		var cam: GameCamera = GameCamera.get_current(player)
		if cam != null:
			cam.add_trauma(0.18)


func unlock_corridor2_orb_barrier() -> void:
	if _corridor2_orb_barrier != null and is_instance_valid(_corridor2_orb_barrier):
		_corridor2_orb_barrier.unlock_and_free(true)
		_corridor2_orb_barrier = null


func lock_room3_gate() -> void:
	if _room3_gate != null and is_instance_valid(_room3_gate):
		return
	_room3_gate = RoomLockGate.new()
	_room3_gate.configure(Vector2(TILE, 3 * TILE), false, false)
	_room3_gate.position = room3_gate_pos()
	content.add_child(_room3_gate)
	Sfx.play_at(self, _room3_gate.global_position, SFX_GATE_CLANG, -1.5, 0.04, 0.58)
	Sfx.play_at(self, _room3_gate.global_position, SFX_GATE_THUD, -2.5, 0.04, 0.72)
	var cam: GameCamera = GameCamera.get_current(player)
	if cam != null:
		cam.add_trauma(0.26)


func unlock_room3_gate() -> void:
	if _room3_gate != null and is_instance_valid(_room3_gate):
		var gpos: Vector2 = _room3_gate.global_position
		_room3_gate.unlock_and_free(true)
		_room3_gate = null
		Sfx.play_at(self, gpos, SFX_GATE_OPEN, -3.5, 0.04, 0.94)
		var cam: GameCamera = GameCamera.get_current(player)
		if cam != null:
			cam.add_trauma(0.20)


func unlock_room3_east_gate() -> void:
	if _room3_east_gate != null and is_instance_valid(_room3_east_gate):
		var gpos: Vector2 = _room3_east_gate.global_position
		_room3_east_gate.unlock_and_free(true)
		_room3_east_gate = null
		Sfx.play_at(self, gpos, SFX_GATE_OPEN, -3.5, 0.04, 0.94)
		var cam: GameCamera = GameCamera.get_current(player)
		if cam != null:
			cam.add_trauma(0.22)


func spawn_tutorial_miniboss() -> Enemy:
	var c: Vector2 = room3_center() + Vector2(28.0, 0.0)
	var boss: Enemy = SCN_PALE.instantiate() as Enemy
	boss.position = c
	boss.max_health = 10
	boss.move_speed = 32.0
	boss.aggro_radius = 360.0
	boss.shard_drop_min = 3
	boss.shard_drop_max = 3
	boss.soul_drop_chance = 1.0
	boss._spawn_grace = 0.65
	content.add_child(boss)
	boss.health = 10
	boss.home = boss.global_position
	boss.reset_physics_interpolation()
	boss.modulate = Color(1.0, 0.80, 0.84, 1.0)
	boss.scale = Vector2(0.8, 1.85)
	var tw: Tween = boss.create_tween()
	tw.tween_property(boss, "scale", Vector2(1.55, 1.55), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	PvfxBurst.spawn_boss_roar(content, c + Vector2(0, -16), 0.95, Color(1.0, 0.72, 0.78, 0.92))
	HitSparks.spawn(content, c + Vector2(0, -14), Color(1.0, 0.45, 0.50), 12)
	var cam: GameCamera = GameCamera.get_current(player)
	if cam != null:
		cam.add_trauma(0.32)
	_stage_enemies.append(boss)
	return boss


func spawn_tutorial_merchant() -> DungeonMerchant:
	if tutorial_merchant != null and is_instance_valid(tutorial_merchant):
		return tutorial_merchant
	tutorial_merchant = DungeonMerchant.new()
	tutorial_merchant.position = room4_center() + Vector2(0.0, 14.0)
	content.add_child(tutorial_merchant)
	HitSparks.spawn(content, tutorial_merchant.global_position + Vector2(0, -10), COL_CYAN, 10)
	return tutorial_merchant


func enforce_room3_enemy_bounds() -> void:
	var min_p: Vector2 = Vector2(float(R3_X0 + 1) * TILE, float(ROOM_Y0 + 1) * TILE)
	var max_p: Vector2 = Vector2(float(R3_X1) * TILE, float(ROOM_Y1) * TILE)
	var room_rect: Rect2 = Rect2(
		Vector2(float(R3_X0) * TILE + 6.0, float(ROOM_Y0) * TILE + 6.0),
		Vector2(float(R3_X1 - R3_X0 + 1) * TILE - 12.0, float(ROOM_Y1 - ROOM_Y0 + 1) * TILE - 12.0)
	)
	for e: Enemy in living_enemies():
		if not room_rect.has_point(e.global_position):
			e.global_position = e.global_position.clamp(min_p, max_p)
			e.velocity = Vector2.ZERO
			e._knockback = Vector2.ZERO
			e.reset_physics_interpolation()


func spawn_trio_hollows() -> void:
	var c: Vector2 = room_center()
	for off: Vector2 in [Vector2(-94, -14), Vector2(0, -38), Vector2(94, -14)]:
		var e: Enemy = spawn_hollow(c + off, 2, 0.0, true)
		e.shard_drop_min = 0
		e.shard_drop_max = 0
		e.soul_drop_chance = 0.0


func spawn_reinforce_quad() -> void:
	var c: Vector2 = room_center()
	for off: Vector2 in [Vector2(-96, -8), Vector2(-34, -34), Vector2(34, -34), Vector2(96, -8)]:
		spawn_hollow(c + off, 2, 0.0, true)


func spawn_locked_drop(kind: HollowDrop.Kind, pos: Vector2) -> HollowDrop:
	var drop: HollowDrop = HollowDrop.new()
	drop.kind = kind
	drop.amount = 1
	drop.pickup_locked = true
	drop.position = pos
	content.add_child(drop)
	drop._vz = 95.0
	drop._z = 6.0
	HitSparks.spawn(content, pos + Vector2(0, -6), COL_CYAN, 7)
	return drop


func spawn_tutorial_woe(pos: Vector2) -> Enemy:
	var woe: SeethingWoe = SCN_WOE.instantiate() as SeethingWoe
	woe.position = pos
	woe.max_health = 6
	woe.move_speed = 12.0
	woe.aggro_radius = 220.0
	woe.trigger_distance = 36.0
	woe.swell_time = 1.0
	woe.cloud_time = 11.0
	woe.shard_drop_min = 0
	woe.shard_drop_max = 0
	woe.soul_drop_chance = 0.0
	woe._spawn_grace = 0.45
	content.add_child(woe)
	woe.health = 6
	woe.home = woe.global_position
	woe.reset_physics_interpolation()
	HitSparks.spawn(content, pos + Vector2(0, -10), Color(0.95, 0.98, 1.0), 8)
	_stage_enemies.append(woe)
	return woe


func spawn_room3_swarm() -> void:
	# 5 Pale Supplicants + 1 Seething Woe in Room 3 so you apply everything together!
	var c: Vector2 = room3_center()
	for off: Vector2 in [
		Vector2(-10, -44), Vector2(46, -40), Vector2(98, -22),
		Vector2(98, 26), Vector2(-10, 44),
	]:
		spawn_hollow(c + off, 2, 26.0, false)
	var woe: SeethingWoe = SCN_WOE.instantiate() as SeethingWoe
	woe.position = c + Vector2(46, 42)
	woe.max_health = 2
	woe.move_speed = 26.0
	woe.aggro_radius = 320.0
	woe._spawn_grace = 0.45
	content.add_child(woe)
	woe.health = 2
	woe.home = woe.global_position
	woe.reset_physics_interpolation()
	_stage_enemies.append(woe)


func spawn_hollow(pos: Vector2, hp_val: int, speed_val: float, docile: bool) -> Enemy:
	var e: Enemy = SCN_PALE.instantiate() as Enemy
	e.position = pos
	e.max_health = hp_val
	e.move_speed = speed_val
	e.aggro_radius = 0.0 if docile else 320.0
	e._spawn_grace = 0.45
	content.add_child(e)
	e.health = hp_val
	e.home = e.global_position
	e.reset_physics_interpolation()
	e.set_meta("tutorial_docile", docile)
	HitSparks.spawn(content, pos + Vector2(0, -10), COL_CYAN, 7)
	e.modulate.a = 0.0
	e.scale = Vector2(0.65, 1.25)
	var tw: Tween = e.create_tween().set_parallel(true)
	tw.tween_property(e, "modulate:a", 1.0, 0.25)
	tw.tween_property(e, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_stage_enemies.append(e)
	return e


func clear_stage_entities() -> void:
	for e: Enemy in _stage_enemies:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			HitSparks.spawn(content, e.global_position + Vector2(0, -10), COL_CYAN, 5)
			e.queue_free()
	_stage_enemies.clear()
	if player != null and player.hollow_skills != null:
		player.hollow_skills.reset_runtime_skills()


func living_enemies() -> Array[Enemy]:
	var alive: Array[Enemy] = []
	for e: Enemy in _stage_enemies:
		if is_instance_valid(e) and not e.is_queued_for_deletion() and e.is_alive():
			alive.append(e)
	return alive


func find_nearest_unlinked(list: Array[Enemy], linked: Array[Node2D]) -> Enemy:
	var best: Enemy = null
	var best_d: float = INF
	for e: Enemy in list:
		if linked.has(e):
			continue
		var d: float = player.global_position.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func find_closest_enemy(list: Array[Enemy], from_p: Vector2) -> Enemy:
	var best: Enemy = null
	var best_d: float = INF
	for e: Enemy in list:
		var d: float = from_p.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func open_exit_portal() -> void:
	if exit_portal != null:
		exit_portal.open()
		Sfx.play_at(self, exit_portal.global_position, SFX_PORTAL_OPEN, -1.0, 0.02, 1.15)
		HitSparks.spawn(content, exit_portal.global_position + Vector2(0, -18), COL_CYAN, 16)


# ---------- Signals ----------

func _on_player_form_changed(new_form: Player.Form) -> void:
	if _current_step != null:
		_current_step.on_form_changed(self, new_form)


func _on_player_betrayed() -> void:
	if _current_step != null:
		_current_step.on_betrayed(self)


func _on_player_damaged(_amt: int) -> void:
	if player != null and player.health <= 1:
		player.health = 2
		player.health_changed.emit(player.health, player.max_health)


func _on_portal_entered(_body: Node2D) -> void:
	if exit_portal != null and exit_portal.is_open:
		_enter_real_dungeon()


func _enter_real_dungeon() -> void:
	if _transitioning:
		return
	_transitioning = true
	if _current_step != null:
		_current_step.exit(self)
	GameConfig.tutorial_completed = true
	GameConfig.first_chain_shown = true
	if GameConfig.dungeon_mode == GameConfig.DungeonMode.BOSS_DEBUG:
		GameConfig.dungeon_mode = GameConfig.DungeonMode.FULL
	if player != null:
		player.controls_locked = true
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.45)
	await tw.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(DUNGEON_SCENE)


# ---------- 3-Room + 2-Corridor Auto-Tile Construction ----------

func _setup_overlays() -> void:
	world_cue = WorldCueScript.new()
	world_cue.name = "TutorialWorldCue"
	add_child(world_cue)

	tut_hud = TutHudScript.new()
	tut_hud.name = "TutorialHUD"
	tut_hud.skip_requested.connect(_enter_real_dungeon)
	tut_hud.paused_tick.connect(_on_paused_tick)
	add_child(tut_hud)

	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.layer = 50
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade_rect)
	add_child(fade_layer)


func _build_chambers() -> void:
	var ts: TileSet = _build_tileset()
	floor_layer.tile_set = ts
	floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall_layer.tile_set = ts
	wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_decor_layer = TileMapLayer.new()
	_decor_layer.name = "DecorLayer"
	_decor_layer.tile_set = ts
	_decor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_decor_layer.z_index = -4
	add_child(_decor_layer)
	move_child(_decor_layer, floor_layer.get_index() + 1)

	_floor.clear()
	for y: int in range(ROOM_Y0, ROOM_Y1 + 1):
		for x: int in range(R1_X0, R1_X1 + 1):
			_floor[Vector2i(x, y)] = true
		for x: int in range(R2_X0, R2_X1 + 1):
			_floor[Vector2i(x, y)] = true
		for x: int in range(R3_X0, R3_X1 + 1):
			_floor[Vector2i(x, y)] = true
		for x: int in range(R4_X0, R4_X1 + 1):
			_floor[Vector2i(x, y)] = true
	for y: int in range(CORR_Y0, CORR_Y1 + 1):
		for x: int in range(R1_X1 + 1, R2_X0):
			_floor[Vector2i(x, y)] = true
		for x: int in range(R2_X1 + 1, R3_X0):
			_floor[Vector2i(x, y)] = true
		for x: int in range(R3_X1 + 1, R4_X0):
			_floor[Vector2i(x, y)] = true

	var walls: Dictionary = {}
	for t: Vector2i in _floor:
		var is_alt: bool = ((t.x / 2) + (t.y / 2)) % 4 == 0
		var tile: Vector2i = T_FLOOR_ALT[posmod(t.x, 2) + posmod(t.y, 2) * 2] if is_alt else (T_FLOOR_A if (t.x + t.y) % 2 == 0 else T_FLOOR_B)
		floor_layer.set_cell(t, SRC_ID, tile)
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				var n: Vector2i = t + Vector2i(dx, dy)
				if not _floor.has(n):
					walls[n] = true

	for w: Vector2i in walls:
		var f_n: bool = _floor.has(w + Vector2i.UP)
		var f_s: bool = _floor.has(w + Vector2i.DOWN)
		var f_w: bool = _floor.has(w + Vector2i.LEFT)
		var f_e: bool = _floor.has(w + Vector2i.RIGHT)
		var f_nw: bool = _floor.has(w + Vector2i(-1, -1))
		var f_ne: bool = _floor.has(w + Vector2i(1, -1))
		var f_sw: bool = _floor.has(w + Vector2i(-1, 1))
		var f_se: bool = _floor.has(w + Vector2i(1, 1))
		var atlas: Vector2i = T_WALL_TOP
		var alt: int = 0
		if f_s:
			atlas = T_WALL_FACE
		elif f_n:
			if f_e:
				atlas = T_WALL_OUTER_BL
			elif f_w:
				atlas = T_WALL_OUTER_BR
			else:
				atlas = T_WALL_BOTTOM
		elif f_e:
			atlas = T_WALL_CAP_L if _floor.has(w + Vector2i(0, 2)) else T_WALL_SIDE_L
		elif f_w:
			atlas = T_WALL_CAP_R if _floor.has(w + Vector2i(0, 2)) else T_WALL_SIDE_R
		else:
			if f_ne and not f_nw and not f_se and not f_sw:
				atlas = T_WALL_INNER_BL
			elif f_nw and not f_ne and not f_se and not f_sw:
				atlas = T_WALL_INNER_BR
			elif f_se and not f_sw and not f_ne and not f_nw:
				atlas = T_WALL_SIDE_L
			elif f_sw and not f_se and not f_ne and not f_nw:
				atlas = T_WALL_SIDE_R
			elif _is_convex_corner_cap(w):
				atlas = T_WALL_RIM
				alt = RIM_SOLID_ALT
		wall_layer.set_cell(w, SRC_ID, atlas, alt)

	for w: Vector2i in walls:
		var above: Vector2i = w + Vector2i.UP
		if walls.has(above) or _floor.has(above):
			continue
		if _floor.has(w + Vector2i.DOWN):
			_decor_layer.set_cell(above, SRC_ID, T_WALL_RIM)
		else:
			var cur: Vector2i = wall_layer.get_cell_atlas_coords(w)
			if cur == T_WALL_SIDE_L and _floor.has(w + Vector2i(1, 1)) and walls.has(w + Vector2i.RIGHT) and not _floor.has(w + Vector2i.RIGHT):
				_decor_layer.set_cell(above, SRC_ID, T_WALL_INNER_TL)
			elif cur == T_WALL_SIDE_R and _floor.has(w + Vector2i(-1, 1)) and walls.has(w + Vector2i.LEFT) and not _floor.has(w + Vector2i.LEFT):
				_decor_layer.set_cell(above, SRC_ID, T_WALL_INNER_TR)

	_place_chamber_decor()

	# Room 1 East gate & Room 2 East gate start shut until their respective lessons finish
	_room1_gate = RoomLockGate.new()
	_room1_gate.configure(Vector2(TILE, 3 * TILE), false, false)
	_room1_gate.position = corridor1_entry_pos()
	content.add_child(_room1_gate)

	_room2_east_gate = RoomLockGate.new()
	_room2_east_gate.configure(Vector2(TILE, 3 * TILE), false, false)
	_room2_east_gate.position = corridor2_entry_pos()
	content.add_child(_room2_east_gate)

	# Glowing cyan barrier near the far end of the long Corridor 2 — dissolves the moment you activate [C] Soul Orb!
	_corridor2_orb_barrier = RoomLockGate.new()
	_corridor2_orb_barrier.configure(Vector2(TILE, 3 * TILE), false, true)
	_corridor2_orb_barrier.position = Vector2(float(R3_X0 - 2) * TILE + TILE * 0.5, float(CORR_Y0 + CORR_Y1 + 1) * 0.5 * TILE)
	content.add_child(_corridor2_orb_barrier)

	# Room 3 East gate starts shut until Baron Pale (tutorial mini-boss) is defeated -> opens Merchant Room 4!
	_room3_east_gate = RoomLockGate.new()
	_room3_east_gate.configure(Vector2(TILE, 3 * TILE), false, false)
	_room3_east_gate.position = corridor3_entry_pos()
	content.add_child(_room3_east_gate)

	# Hollow Portal sits on Room 4's north wall (sealed until the Merchant lesson finishes!)
	exit_portal = Portal.new()
	exit_portal.position = Vector2(_r4_center_x(), float(ROOM_Y0) * TILE + 26.0)
	exit_portal.entered.connect(_on_portal_entered)
	content.add_child(exit_portal)


func _is_convex_corner_cap(c: Vector2i) -> bool:
	if _floor.has(c):
		return false
	var below: Vector2i = c + Vector2i.DOWN
	if _floor.has(below) or not _floor.has(below + Vector2i.DOWN):
		return false
	return _floor.has(c + Vector2i.LEFT) or _floor.has(c + Vector2i.RIGHT)


func _place_chamber_decor() -> void:
	var lit_frames: SpriteFrames = SpriteFrames.new()
	lit_frames.set_animation_speed("default", 9.0)
	for i: int in 6:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = TORCH_TEX
		at.region = Rect2(0, i * 48, 32, 48)
		lit_frames.add_frame("default", at)

	var torch_sh: Shader = Shader.new()
	torch_sh.code = TORCH_FLAME_ONLY_SHADER
	var torch_mat: ShaderMaterial = ShaderMaterial.new()
	torch_mat.shader = torch_sh

	var glow_grad: Gradient = Gradient.new()
	glow_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	glow_grad.colors = PackedColorArray([
		Color(0.55, 0.94, 1.0, 0.34),
		Color(0.28, 0.78, 0.95, 0.16),
		Color(0.14, 0.45, 0.72, 0.05),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var glow_tex: GradientTexture2D = GradientTexture2D.new()
	glow_tex.gradient = glow_grad
	glow_tex.width = 52
	glow_tex.height = 52
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(0.5, 0.0)
	var glow_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var wall_y: float = float(ROOM_Y0) * TILE - 1.0
	for tx: int in [3, 7, 14, 18, 29, 34, 38, 88, 92, 99, 103, 114, 123]:
		var torch: AnimatedSprite2D = AnimatedSprite2D.new()
		torch.sprite_frames = lit_frames
		torch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		torch.material = torch_mat
		torch.position = Vector2(float(tx) * TILE + 8.0, wall_y)
		torch.offset = Vector2(0, -9)
		torch.frame = tx % 6
		torch.play()
		content.add_child(torch)

		var glow: Sprite2D = Sprite2D.new()
		glow.texture = glow_tex
		glow.material = glow_mat
		glow.z_as_relative = false
		glow.z_index = 30
		glow.position = Vector2(0, -8)
		torch.add_child(glow)

	# Atmospheric torches along the extended 44-tile Corridor 2 north wall so Soul Orb flight feels electric!
	var corr_wall_y: float = float(CORR_Y0) * TILE - 1.0
	for ctx: int in [46, 52, 58, 64, 70, 76, 82]:
		var ctorch: AnimatedSprite2D = AnimatedSprite2D.new()
		ctorch.sprite_frames = lit_frames
		ctorch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ctorch.material = torch_mat
		ctorch.position = Vector2(float(ctx) * TILE + 8.0, corr_wall_y)
		ctorch.offset = Vector2(0, -9)
		ctorch.frame = ctx % 6
		ctorch.play()
		content.add_child(ctorch)

		var cglow: Sprite2D = Sprite2D.new()
		cglow.texture = glow_tex
		cglow.material = glow_mat
		cglow.z_as_relative = false
		cglow.z_index = 30
		cglow.position = Vector2(0, -8)
		ctorch.add_child(cglow)

	for bx: int in [5, 16, 31, 36, 90, 101, 116, 121]:
		var banner: Sprite2D = Sprite2D.new()
		banner.texture = BANNERS_TEX
		banner.region_enabled = true
		banner.region_rect = Rect2(float((bx % 4) * 24), 0.0, 24.0, 32.0)
		banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		banner.scale = Vector2(0.58, 0.54)
		banner.position = Vector2(float(bx) * TILE + 8.0, wall_y)
		banner.offset = Vector2(0, -13.5)
		content.add_child(banner)

	for vx: int in [2, 9, 12, 19, 28, 39, 87, 94, 97, 104, 113, 124]:
		var wv: Sprite2D = Sprite2D.new()
		wv.texture = WALL_VARS_TEX
		wv.region_enabled = true
		wv.region_rect = Rect2(float(((vx % 6) + 1) * 16), 48.0, 16.0, 16.0)
		wv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wv.position = Vector2(float(vx) * TILE + 8.0, wall_y)
		wv.offset = Vector2(0, -7)
		content.add_child(wv)


func _build_tileset() -> TileSet:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = TILES_TEX
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, SRC_ID)

	var h: float = TILE * 0.5
	var sq: PackedVector2Array = PackedVector2Array([
		Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	var bot: PackedVector2Array = PackedVector2Array([
		Vector2(-h, -h + 6.0), Vector2(h, -h + 6.0), Vector2(h, h), Vector2(-h, h)])

	var all: Array[Vector2i] = [
		T_FLOOR_A, T_FLOOR_B, T_WALL_TOP, T_WALL_FACE, T_WALL_RIM, T_WALL_BOTTOM,
		T_WALL_SIDE_L, T_WALL_SIDE_R, T_WALL_INNER_TL, T_WALL_INNER_TR,
		T_WALL_INNER_BL, T_WALL_INNER_BR, T_WALL_OUTER_BL, T_WALL_OUTER_BR,
		T_WALL_CAP_L, T_WALL_CAP_R,
	]
	all.append_array(T_FLOOR_ALT)

	for c: Vector2i in all:
		if src.has_tile(c):
			continue
		src.create_tile(c)
		var td: TileData = src.get_tile_data(c, 0)
		match c:
			T_WALL_SIDE_L, T_WALL_SIDE_R, T_WALL_CAP_L, T_WALL_CAP_R:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, sq)
				td.y_sort_origin = 32
			T_WALL_INNER_BL, T_WALL_INNER_BR:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, sq)
				td.y_sort_origin = int(h)
			T_WALL_TOP, T_WALL_FACE:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, sq)
			T_WALL_BOTTOM, T_WALL_OUTER_BL, T_WALL_OUTER_BR:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, bot)
				td.y_sort_origin = int(h)
	var alt_id: int = src.create_alternative_tile(T_WALL_RIM, RIM_SOLID_ALT)
	var rim_td: TileData = src.get_tile_data(T_WALL_RIM, alt_id)
	rim_td.add_collision_polygon(0)
	rim_td.set_collision_polygon_points(0, 0, sq)
	rim_td.y_sort_origin = 32
	return ts
