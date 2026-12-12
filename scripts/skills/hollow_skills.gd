class_name HollowSkills
extends Node
## Oyuncunun iki formunun Hollow yeteneklerini yöneten bileşen (Composition / OOP).
## - Büyücü: LMB = SoulTetherSkill (Ruh Bağı) | RMB/Q = HollowHuskSkill (Ruh Kabuğu)
## - Savaşçı (Overn): LMB = Kargı (Player) | RMB/Q = BladeBoundSkill (Kılıç Bağı)

signal hint_changed(text: String)

var player: Player
var soul_tether: SoulTetherSkill
var hollow_husk: HollowHuskSkill
var blade_bound: BladeBoundSkill

var _last_hint: String = ""


func setup(p_player: Player) -> void:
	player = p_player

	soul_tether = SoulTetherSkill.new()
	soul_tether.name = "SoulTetherSkill"
	add_child(soul_tether)
	soul_tether.setup(player)
	soul_tether.state_changed.connect(_emit_hint)

	hollow_husk = HollowHuskSkill.new()
	hollow_husk.name = "HollowHuskSkill"
	add_child(hollow_husk)
	hollow_husk.setup(player)
	hollow_husk.state_changed.connect(_emit_hint)

	blade_bound = BladeBoundSkill.new()
	blade_bound.name = "BladeBoundSkill"
	add_child(blade_bound)
	blade_bound.setup(player)
	blade_bound.state_changed.connect(_emit_hint)

	player.form_changed.connect(func(_f: Player.Form) -> void: _emit_hint())
	player.respawned.connect(reset_all)
	player.died.connect(reset_all)
	_emit_hint()


func _process(_delta: float) -> void:
	var current: String = get_current_hint()
	if current != _last_hint:
		_last_hint = current
		hint_changed.emit(current)


func use_wizard_primary() -> bool:
	if player == null or soul_tether == null:
		return false
	return soul_tether.activate()


func use_current_secondary() -> bool:
	if player == null:
		return false
	if player.form == Player.Form.WIZARD:
		return hollow_husk != null and hollow_husk.activate()
	return blade_bound != null and blade_bound.activate()


func reset_all() -> void:
	if soul_tether != null:
		soul_tether.reset()
	if hollow_husk != null:
		hollow_husk.reset()
	if blade_bound != null:
		blade_bound.reset()
	_emit_hint()


func get_current_hint() -> String:
	if player == null:
		return ""
	if player.form == Player.Form.WIZARD:
		var a: String = soul_tether.get_hud_label() if soul_tether != null else ""
		var b: String = hollow_husk.get_hud_label() if hollow_husk != null else ""
		return a + "  |  " + b
	var bb: String = blade_bound.get_hud_label() if blade_bound != null else ""
	return "[LMB] Kargı  |  " + bb


func _emit_hint() -> void:
	var current: String = get_current_hint()
	_last_hint = current
	hint_changed.emit(current)
