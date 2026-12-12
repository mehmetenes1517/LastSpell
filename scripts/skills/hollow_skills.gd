class_name HollowSkills
extends Node
## Oyuncunun iki formunun Hollow yeteneklerini ve Grimoire ilerlemesini yöneten bileşen (OOP).
## - Büyücü: LMB = SoulTetherSkill (Ruh Bağı) | RMB/Q = HollowHuskSkill (Ruh Kabuğu)
## - Savaşçı (Overn): LMB = Kargı | RMB/Q = BladeBoundSkill (Kılıç Bağı) | F = ReaperWhirlSkill (Kargı Girdabı)

signal hint_changed(text: String)
signal page_unlocked(page_id: String, page_data: Dictionary)

var player: Player
var grimoire: GrimoireState
var soul_tether: SoulTetherSkill
var hollow_husk: HollowHuskSkill
var blade_bound: BladeBoundSkill
var reaper_whirl: ReaperWhirlSkill

var _last_hint: String = ""


func setup(p_player: Player) -> void:
	player = p_player

	grimoire = GrimoireState.new()
	grimoire.name = "GrimoireState"
	add_child(grimoire)
	grimoire.page_unlocked.connect(_on_page_unlocked)
	grimoire.changed.connect(_sync_passives_and_hint)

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

	reaper_whirl = ReaperWhirlSkill.new()
	reaper_whirl.name = "ReaperWhirlSkill"
	add_child(reaper_whirl)
	reaper_whirl.setup(player)
	reaper_whirl.state_changed.connect(_emit_hint)

	player.form_changed.connect(func(_f: Player.Form) -> void: _emit_hint())
	player.respawned.connect(reset_runtime_skills)
	player.died.connect(reset_runtime_skills)
	_sync_passives_and_hint()


func _process(_delta: float) -> void:
	var current: String = get_current_hint()
	if current != _last_hint:
		_last_hint = current
		hint_changed.emit(current)


func _on_page_unlocked(page_id: String, page_data: Dictionary) -> void:
	_sync_passives_and_hint()
	page_unlocked.emit(page_id, page_data)


func _sync_passives_and_hint() -> void:
	if soul_tether != null and grimoire != null:
		soul_tether.shatter_enabled = grimoire.is_unlocked("tether_shatter")
		var res_on: bool = grimoire.is_unlocked("unsevered_resonance")
		soul_tether.pair_duration = 11.0 if res_on else 7.0
		soul_tether.mark_bonus_damage = 2 if res_on else 1
		if player != null:
			player.darkness_recover_time = 3.5 if res_on else 6.0
	_emit_hint()


func use_wizard_primary() -> bool:
	if player == null or soul_tether == null:
		return false
	if grimoire != null and not grimoire.is_unlocked("soul_tether"):
		return false
	return soul_tether.activate()


func use_current_secondary() -> bool:
	if player == null:
		return false
	if player.form == Player.Form.WIZARD:
		if grimoire != null and not grimoire.is_unlocked("hollow_husk"):
			return false
		return hollow_husk != null and hollow_husk.activate()
	if grimoire != null and not grimoire.is_unlocked("blade_bound"):
		return false
	return blade_bound != null and blade_bound.activate()


## Overn alan etkili kombo bitirici (F)
func use_combo_finisher() -> bool:
	if player == null or player.form != Player.Form.WARRIOR:
		return false
	if grimoire != null and not grimoire.is_unlocked("reaper_whirl"):
		return false
	return reaper_whirl != null and reaper_whirl.activate()


## Ölünce veya yeni kata geçince aktif efektleri temizler (öğrenilen Grimoire sayfaları korunur!)
func reset_runtime_skills() -> void:
	if soul_tether != null:
		soul_tether.reset()
	if hollow_husk != null:
		hollow_husk.reset()
	if blade_bound != null:
		blade_bound.reset()
	if reaper_whirl != null:
		reaper_whirl.reset()
	_emit_hint()


## Yeni oyun başlatılınca (G) Grimoire da sıfırlanır
func reset_progression() -> void:
	if grimoire != null:
		grimoire.reset_to_start()
	reset_runtime_skills()


func get_current_hint() -> String:
	if player == null or grimoire == null:
		return ""
	if player.form == Player.Form.WIZARD:
		var parts: Array[String] = [soul_tether.get_hud_label()]
		if grimoire.is_unlocked("hollow_husk"):
			parts.append(hollow_husk.get_hud_label())
		else:
			parts.append("[TAB] Grimoire")
		return "  |  ".join(parts)

	var w_parts: Array[String] = ["[LMB] Kargı"]
	if grimoire.is_unlocked("blade_bound"):
		w_parts.append(blade_bound.get_hud_label())
	if grimoire.is_unlocked("reaper_whirl"):
		w_parts.append(reaper_whirl.get_hud_label())
	if w_parts.size() == 1:
		w_parts.append("[TAB] Grimoire")
	return "  |  ".join(w_parts)


func _emit_hint() -> void:
	var current: String = get_current_hint()
	_last_hint = current
	hint_changed.emit(current)
