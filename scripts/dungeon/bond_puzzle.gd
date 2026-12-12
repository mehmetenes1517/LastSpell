class_name BondPuzzle
extends Node2D
## "THE BOND" temasına özel 2 hızlı zindan mini-bulmacası (OOP):
## 1) OBELISK_SEAL: İki Hollow Dikilitaşını Büyücü ile birbirine zincirle, Overn ile birine vur -> ikisi birden patlar, hazine açılır!
## 2) BODY_PLATE: Taş baskı plakasına bas, SPACE ile donmuş Büyücü bedenini üstünde bırak -> Overn açılan mühürlü sunağı kırıp ganimeti alır!

enum Kind { OBELISK_SEAL, BODY_PLATE }

const OBELISK_TEX: Texture2D = preload("res://Assets/Tiles/puzzles/puzzle_obelisk_sheet_64x32.png")
const PLATE_TEX: Texture2D = preload("res://Assets/Tiles/puzzles/puzzle_plate_sheet_32x16.png")
const SFX_SOLVE: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")
const SFX_CLANG: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")

var kind: Kind = Kind.OBELISK_SEAL
var solved: bool = false

var _obelisk_a: _BondObelisk = null
var _obelisk_b: _BondObelisk = null
var _plate_pos: Vector2 = Vector2.ZERO
var _shrine_pos: Vector2 = Vector2.ZERO
var _plate_pressed: bool = false
var _shrine_body: _LockedShrine = null
var _hint_cd: float = 0.0


static func spawn_obelisk_seal(parent: Node, center_pos: Vector2) -> BondPuzzle:
	var p: BondPuzzle = BondPuzzle.new()
	p.kind = Kind.OBELISK_SEAL
	p.position = center_pos
	parent.add_child(p)
	p._build_obelisk_seal()
	return p


static func spawn_body_plate(parent: Node, center_pos: Vector2) -> BondPuzzle:
	var p: BondPuzzle = BondPuzzle.new()
	p.kind = Kind.BODY_PLATE
	p.position = center_pos
	parent.add_child(p)
	p._build_body_plate()
	return p


func _build_obelisk_seal() -> void:
	_obelisk_a = _BondObelisk.new()
	_obelisk_a.puzzle = self
	_obelisk_a.position = Vector2(-56.0, 0.0)
	add_child(_obelisk_a)

	_obelisk_b = _BondObelisk.new()
	_obelisk_b.puzzle = self
	_obelisk_b.position = Vector2(56.0, 0.0)
	add_child(_obelisk_b)


func _build_body_plate() -> void:
	_plate_pos = Vector2(-42.0, 0.0)
	_shrine_pos = Vector2(42.0, 0.0)
	_shrine_body = _LockedShrine.new()
	_shrine_body.puzzle = self
	_shrine_body.position = _shrine_pos
	add_child(_shrine_body)


func _physics_process(delta: float) -> void:
	_hint_cd = maxf(_hint_cd - delta, 0.0)
	if solved:
		return
	if kind == Kind.OBELISK_SEAL:
		_sync_obelisk_glow()
	elif kind == Kind.BODY_PLATE:
		_update_plate_state()
	queue_redraw()


func _sync_obelisk_glow() -> void:
	var p: Player = get_tree().get_first_node_in_group("player") as Player
	if p == null or p.hollow_skills == null or p.hollow_skills.soul_tether == null:
		return
	var anchors: Array[Node2D] = p.hollow_skills.soul_tether.anchors
	if _obelisk_a != null:
		_obelisk_a.lit = anchors.has(_obelisk_a)
		_obelisk_a.queue_redraw()
	if _obelisk_b != null:
		_obelisk_b.lit = anchors.has(_obelisk_b)
		_obelisk_b.queue_redraw()


func _update_plate_state() -> void:
	var p: Player = get_tree().get_first_node_in_group("player") as Player
	var pressed: bool = false
	if p != null and is_instance_valid(p) and not p.is_dead:
		var plate_world: Vector2 = to_global(_plate_pos)
		if p.global_position.distance_to(plate_world) <= 15.0:
			pressed = true
		elif p.has_frozen_mage() and p.get_frozen_mage_pos().distance_to(plate_world) <= 15.0:
			pressed = true
	if pressed != _plate_pressed:
		_plate_pressed = pressed
		Sfx.play_at(self, to_global(_plate_pos), SFX_CLANG, -8.0, 0.03, 1.55 if pressed else 0.9)
		if _shrine_body != null:
			_shrine_body.unlocked = _plate_pressed
			_shrine_body.queue_redraw()


func on_obelisk_slashed(obelisk: _BondObelisk, _attacker: Node) -> void:
	if solved:
		return
	var p: Player = get_tree().get_first_node_in_group("player") as Player
	var both_linked: bool = false
	if p != null and p.hollow_skills != null and p.hollow_skills.soul_tether != null:
		var anchors: Array[Node2D] = p.hollow_skills.soul_tether.anchors
		both_linked = anchors.has(_obelisk_a) and anchors.has(_obelisk_b)
	if not both_linked:
		Sfx.play_at(self, obelisk.global_position, SFX_CLANG, -4.0, 0.05, 1.7)
		HitSparks.spawn(get_parent(), obelisk.global_position + Vector2(0, -14), Color(0.65, 0.85, 1.0), 5)
		if _hint_cd <= 0.0:
			_hint_cd = 1.0
			DamageNumber.spawn(get_parent(), obelisk.global_position + Vector2(0, -24), "CHAIN BOTH!", Color(0.62, 0.96, 1.0), 8)
		return
	_complete_puzzle(global_position)


func on_shrine_hit(shrine: _LockedShrine) -> void:
	if solved:
		return
	# The whole point of THE BOND: the frozen body holds the plate, Overn breaks the seal.
	# A Wizard standing on the plate and clicking the shrine must not solve it.
	var p: Player = get_tree().get_first_node_in_group("player") as Player
	var by_overn: bool = p != null and p.form == Player.Form.WARRIOR
	if _plate_pressed and not by_overn:
		Sfx.play_at(self, shrine.global_position, SFX_CLANG, -4.0, 0.05, 1.6)
		HitSparks.spawn(get_parent(), shrine.global_position + Vector2(0, -14), Color(0.7, 0.78, 0.92), 5)
		if _hint_cd <= 0.0:
			_hint_cd = 1.0
			DamageNumber.spawn(get_parent(), shrine.global_position + Vector2(0, -24), "OVERN!", Color(1.0, 0.45, 0.4), 8)
		return
	if not _plate_pressed:
		Sfx.play_at(self, shrine.global_position, SFX_CLANG, -4.0, 0.05, 1.6)
		HitSparks.spawn(get_parent(), shrine.global_position + Vector2(0, -14), Color(0.7, 0.78, 0.92), 5)
		if _hint_cd <= 0.0:
			_hint_cd = 1.0
			DamageNumber.spawn(get_parent(), shrine.global_position + Vector2(0, -24), "HOLD PLATE!", Color(0.62, 0.96, 1.0), 8)
		return
	_complete_puzzle(shrine.global_position)


func _complete_puzzle(reward_pos: Vector2) -> void:
	if solved:
		return
	solved = true
	_plate_pressed = false
	Sfx.play_at(self, reward_pos, SFX_SOLVE, -1.0, 0.03, 1.15)
	var world: Node = get_parent()
	if _obelisk_a != null and is_instance_valid(_obelisk_a):
		CascadePopFx.spawn(world, _obelisk_a.global_position + Vector2(0, -14), false, 1.15)
		_obelisk_a.shatter()
	if _obelisk_b != null and is_instance_valid(_obelisk_b):
		CascadePopFx.spawn(world, _obelisk_b.global_position + Vector2(0, -14), true, 1.25)
		_obelisk_b.shatter()
	if _shrine_body != null and is_instance_valid(_shrine_body):
		CascadePopFx.spawn(world, _shrine_body.global_position + Vector2(0, -14), true, 1.2)
		_shrine_body.queue_free()
		_shrine_body = null
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.62)
		cam.hitstop(0.08, 0.12)
	# Hazine ödülü: Altın + Hollow Parçası + Hollow Ruhu!
	GoldCoin.burst(world, reward_pos, 10, 8)
	HollowDrop.burst(world, reward_pos + Vector2(0, -4), HollowDrop.Kind.HOLLOW_SHARD, 3, 1)
	HollowDrop.burst(world, reward_pos + Vector2(0, -4), HollowDrop.Kind.HOLLOW_SOUL, 1, 1)
	DamageNumber.spawn(world, reward_pos + Vector2(0, -22), "UNSEALED!", Color(1.0, 0.94, 0.55), 11)
	queue_redraw()


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if kind == Kind.BODY_PLATE:
		var src_up: Rect2 = Rect2(0.0, 0.0, 16.0, 16.0)
		var plate_rect: Rect2 = Rect2(_plate_pos - Vector2(8.0, 8.0), Vector2(16.0, 16.0))
		if solved:
			# Spent: the power is gone. Faint broken rune line + unpressed, darkened plate.
			var dead_col: Color = Color(0.3, 0.33, 0.4, 0.28)
			var seg: Vector2 = (_shrine_pos - _plate_pos) / 6.0
			for i: int in [0, 2, 4]:
				draw_line(_plate_pos + seg * i, _plate_pos + seg * (i + 1), dead_col, 1.0)
			draw_texture_rect_region(PLATE_TEX, plate_rect, src_up, Color(0.55, 0.58, 0.65))
			return
		# Thin rune line between the pressure plate and the shrine
		var line_col: Color = Color(0.55, 0.98, 1.0, 0.72) if _plate_pressed else Color(0.35, 0.42, 0.55, 0.35)
		draw_line(_plate_pos, _shrine_pos, line_col, 2.0 if _plate_pressed else 1.0)
		var f: int = 1 if _plate_pressed else 0
		var src: Rect2 = Rect2(float(f * 16), 0.0, 16.0, 16.0)
		draw_texture_rect_region(PLATE_TEX, plate_rect, src, Color.WHITE)
	elif kind == Kind.OBELISK_SEAL and not solved:
		var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.005)
		draw_arc(Vector2.ZERO, 12.0 + pulse * 1.5, 0.0, TAU, 24, Color(0.48, 0.9, 1.0, 0.25 + 0.2 * pulse), 1.2)


class _BondObelisk extends StaticBody2D:
	signal damaged(enemy: Node2D, amount: int, source: String)
	signal died(enemy: Node2D)

	var puzzle: BondPuzzle
	var lit: bool = false
	var alive: bool = true

	func _ready() -> void:
		add_to_group("bond_obelisks")
		collision_layer = 4
		collision_mask = 0
		var cs: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(18, 14)
		cs.shape = rect
		cs.position = Vector2(0, -7)
		add_child(cs)

	func is_alive() -> bool:
		return alive

	func get_tether_anchor_pos() -> Vector2:
		return global_position + Vector2(0, -16)

	func hit_by_melee(attacker: Node) -> void:
		if alive and puzzle != null:
			puzzle.on_obelisk_slashed(self, attacker)

	func take_skill_damage(_amount: int, _kb: Vector2, _source: String = "skill", attacker: Node = null) -> bool:
		if alive and puzzle != null:
			puzzle.on_obelisk_slashed(self, attacker)
			return true
		return false

	func shatter() -> void:
		alive = false
		died.emit(self)
		queue_free()

	func _draw() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var f: int = 1 if lit else 0
		var src: Rect2 = Rect2(float(f * 32), 0.0, 32.0, 32.0)
		draw_texture_rect_region(BondPuzzle.OBELISK_TEX, Rect2(-16.0, -30.0, 32.0, 32.0), src, Color.WHITE)


class _LockedShrine extends StaticBody2D:
	var puzzle: BondPuzzle
	var unlocked: bool = false

	func _ready() -> void:
		collision_layer = 5
		collision_mask = 0
		var cs: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(18, 14)
		cs.shape = rect
		cs.position = Vector2(0, -7)
		add_child(cs)

	func hit_by_melee(_attacker: Node) -> void:
		if puzzle != null:
			puzzle.on_shrine_hit(self)

	func hit_by_spell(_spell: Node) -> void:
		if puzzle != null:
			puzzle.on_shrine_hit(self)

	func take_skill_damage(_amount: int, _kb: Vector2, _source: String = "skill", _attacker: Node = null) -> bool:
		if puzzle != null:
			puzzle.on_shrine_hit(self)
			return true
		return false

	func _draw() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var f: int = 1 if unlocked else 0
		var src: Rect2 = Rect2(float(f * 32), 0.0, 32.0, 32.0)
		var tint: Color = Color(1.15, 1.05, 0.72) if unlocked else Color(0.75, 0.78, 0.85)
		draw_texture_rect_region(BondPuzzle.OBELISK_TEX, Rect2(-16.0, -30.0, 32.0, 32.0), src, tint)
