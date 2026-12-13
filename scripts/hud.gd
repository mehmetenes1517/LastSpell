class_name HUD
extends CanvasLayer

@export var player: Player

@onready var status_panel: HudStatusPanel = get_node_or_null("StatusPanel") as HudStatusPanel
@onready var warrior_timer_bar: WarriorTimerBar = get_node_or_null("WarriorTimerBar") as WarriorTimerBar
@onready var bottom_chrome: Control = get_node_or_null("BottomChrome") as Control
@onready var skill_bar: HBoxContainer = get_node_or_null("BottomChrome/SkillBar") as HBoxContainer
@onready var wiz_slot1: PanelContainer = get_node_or_null("BottomChrome/SkillBar/WizSlot1") as PanelContainer
@onready var wiz_slot2: PanelContainer = get_node_or_null("BottomChrome/SkillBar/WizSlot2") as PanelContainer
@onready var war_slot1: PanelContainer = get_node_or_null("BottomChrome/SkillBar/WarSlot1") as PanelContainer
@onready var war_slot2: PanelContainer = get_node_or_null("BottomChrome/SkillBar/WarSlot2") as PanelContainer
@onready var grimoire_badge: PanelContainer = get_node_or_null("BottomChrome/GrimoireBadge") as PanelContainer
@onready var grimoire_badge_label: Label = get_node_or_null("BottomChrome/GrimoireBadge/Label") as Label

@onready var message_label: Label = get_node_or_null("MessageLabel") as Label
@onready var minimap: Minimap = get_node_or_null("Minimap") as Minimap
@onready var boss_bar_box: VBoxContainer = get_node_or_null("BossBarBox") as VBoxContainer
@onready var boss_name_label: Label = get_node_or_null("BossBarBox/BossName") as Label
@onready var boss_bar: Range = get_node_or_null("BossBarBox/BossBar") as Range

const SOUL_SHEET_TEX: Texture2D = preload("res://Assets/Pickups/hollow_soul_sheet_64x16.png")
const CombatCueStripScript := preload("res://scripts/ui/combat_cue_strip.gd")

var _orb_slot: PanelContainer = null
var _orb_reject_flash: float = 0.0
var _space_badge: PanelContainer = null
var _space_badge_label: Label = null
var _space_badge_style: StyleBoxFlat = null
var _message_tween: Tween
var _slot_styles: Dictionary = {}
var _grimoire_style: StyleBoxFlat

var grimoire_ui: GrimoireUI
var merchant_ui: MerchantUI
var dialogue_ui: DialogueUI
var pause_menu_ui: PauseMenuUI
var dread_vignette: DreadVignette
var aim_reticle: AimReticle
var chain_combo_ui: ChainComboUI
var combat_cue_strip: CombatCueStripScript


func _ready() -> void:
	add_to_group("hud")
	if message_label != null:
		message_label.modulate.a = 0.0

	dread_vignette = DreadVignette.new()
	dread_vignette.name = "DreadVignette"
	add_child(dread_vignette)
	move_child(dread_vignette, 0)

	aim_reticle = AimReticle.new()
	aim_reticle.name = "AimReticle"
	add_child(aim_reticle)

	grimoire_ui = GrimoireUI.new()
	grimoire_ui.name = "GrimoireUI"
	add_child(grimoire_ui)

	merchant_ui = MerchantUI.new()
	merchant_ui.name = "MerchantUI"
	add_child(merchant_ui)

	chain_combo_ui = ChainComboUI.new()
	chain_combo_ui.name = "ChainComboUI"
	add_child(chain_combo_ui)

	combat_cue_strip = CombatCueStripScript.new()
	combat_cue_strip.name = "CombatCueStrip"
	combat_cue_strip.boss_bar_box_ref = boss_bar_box
	add_child(combat_cue_strip)

	dialogue_ui = DialogueUI.new()
	dialogue_ui.name = "DialogueUI"
	add_child(dialogue_ui)
	dialogue_ui.skill_bar_ref = bottom_chrome if bottom_chrome != null else skill_bar
	combat_cue_strip.dialogue_ui_ref = dialogue_ui

	pause_menu_ui = PauseMenuUI.new()
	pause_menu_ui.name = "PauseMenuUI"
	pause_menu_ui.hud_ref = self
	add_child(pause_menu_ui)

	_build_orb_slot()
	_build_space_badge()
	_init_slot_styles()
	if warrior_timer_bar != null:
		warrior_timer_bar.set_warrior_active(false, true)
	if player != null:
		bind_player(player)


func _make_slot_style(border_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.06, 0.09, 0.88)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0, 1)
	return sb


func _init_slot_styles() -> void:
	for slot: PanelContainer in [wiz_slot1, wiz_slot2, _orb_slot, war_slot1, war_slot2]:
		if slot == null:
			continue
		var sb: StyleBoxFlat = _make_slot_style(Color(0.28, 0.34, 0.44, 0.90))
		slot.add_theme_stylebox_override("panel", sb)
		_slot_styles[slot] = sb
	if grimoire_badge != null:
		_grimoire_style = _make_slot_style(Color(0.34, 0.38, 0.48, 0.88))
		_grimoire_style.content_margin_left = 5.0
		_grimoire_style.content_margin_right = 5.0
		_grimoire_style.content_margin_top = 2.0
		_grimoire_style.content_margin_bottom = 2.0
		grimoire_badge.add_theme_stylebox_override("panel", _grimoire_style)


func _build_orb_slot() -> void:
	if skill_bar == null:
		return
	var slot: PanelContainer = PanelContainer.new()
	slot.name = "OrbSlot"
	slot.custom_minimum_size = Vector2(22, 22)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var icon: TextureRect = TextureRect.new()
	if ResourceLoader.exists("res://Assets/HUD/icon_skill_orb.png"):
		icon.texture = load("res://Assets/HUD/icon_skill_orb.png") as Texture2D
	else:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = SOUL_SHEET_TEX
		at.region = Rect2(0.0, 0.0, 16.0, 16.0)
		icon.texture = at
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)

	var name_lbl: Label = Label.new()
	name_lbl.name = "Name"
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	name_lbl.add_theme_font_size_override("font_size", 6)
	name_lbl.add_theme_color_override("font_color", Color(0.75, 0.98, 1.0))
	name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	name_lbl.add_theme_constant_override("outline_size", 2)
	slot.add_child(name_lbl)

	var key_lbl: Label = Label.new()
	key_lbl.name = "Key"
	key_lbl.text = "C"
	key_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	key_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	key_lbl.add_theme_font_size_override("font_size", 5)
	key_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 0.98, 0.95))
	key_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	key_lbl.add_theme_constant_override("outline_size", 2)
	slot.add_child(key_lbl)

	skill_bar.add_child(slot)
	skill_bar.move_child(slot, mini(2, skill_bar.get_child_count() - 1))
	_orb_slot = slot


func _build_space_badge() -> void:
	if bottom_chrome == null:
		return
	var badge: PanelContainer = PanelContainer.new()
	badge.name = "SpaceBadge"
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.anchor_top = 1.0
	badge.anchor_bottom = 1.0
	badge.offset_left = -152.0
	badge.offset_top = -22.0
	badge.offset_right = -78.0
	badge.offset_bottom = -6.0
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_space_badge_style = _make_slot_style(Color(0.76, 0.28, 0.34, 0.90))
	_space_badge_style.content_margin_left = 4.0
	_space_badge_style.content_margin_right = 4.0
	_space_badge_style.content_margin_top = 2.0
	_space_badge_style.content_margin_bottom = 2.0
	badge.add_theme_stylebox_override("panel", _space_badge_style)

	var lbl: Label = Label.new()
	lbl.text = "[SPACE] OVERN"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.78, 0.78, 0.95))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 2)
	badge.add_child(lbl)

	bottom_chrome.add_child(badge)
	_space_badge = badge
	_space_badge_label = lbl


func _process(delta: float) -> void:
	_orb_reject_flash = maxf(_orb_reject_flash - delta * 3.5, 0.0)
	_update_skill_slots()
	_update_grimoire_badge()
	_update_space_badge()

	if player == null:
		return

	if dread_vignette != null:
		dread_vignette.set_body_danger(player.get_frozen_body_danger())

	var d_max: float = maxf(player.darkness_max, 1.0)
	var d_ratio: float = clampf(player.darkness / d_max, 0.0, 1.0)
	var is_war: bool = player.form == Player.Form.WARRIOR
	var in_dialogue: bool = dialogue_ui != null and dialogue_ui.is_open

	if status_panel != null:
		status_panel.set_lock_state(player.darkness_locked, d_ratio, player.is_overdrive())
		status_panel.set_combat_state(player.has_enemies_nearby())

	if warrior_timer_bar != null:
		var is_decreasing: bool = (not is_war) and player.darkness > 0.2
		var show_bar: bool = (is_war or is_decreasing or warrior_timer_bar.is_peeking()) and not in_dialogue
		warrior_timer_bar.set_warrior_active(show_bar)
		if show_bar:
			var secs: float = player.get_warrior_time_left() if is_war else (d_ratio * player.darkness_recover_time)
			warrior_timer_bar.set_time_state(1.0 - d_ratio, secs, player.is_overdrive(), is_decreasing, player.darkness_locked)


func bind_player(p: Player) -> void:
	player = p
	player.form_changed.connect(_on_form_changed)
	player.darkness_changed.connect(_on_darkness_changed)
	player.health_changed.connect(_on_health_changed)
	player.stamina_changed.connect(_on_stamina_changed)
	player.gold_changed.connect(_on_gold_changed)
	player.inventory_changed.connect(_on_inventory_changed)
	player.damaged.connect(_on_player_damaged)
	player.darkness_lock_changed.connect(_on_darkness_lock_changed)
	player.warrior_summon_blocked.connect(_on_warrior_summon_blocked)
	player.soul_orb_blocked.connect(func(_reason: String) -> void: _orb_reject_flash = 1.0)
	player.relic_buffs_changed.connect(_on_relic_buffs_changed)
	player.interacted.connect(_on_player_interacted)

	if grimoire_ui != null:
		grimoire_ui.bind_player(player)
	if merchant_ui != null:
		merchant_ui.bind_player(player)
	if dialogue_ui != null:
		dialogue_ui.bind_player(player, bottom_chrome if bottom_chrome != null else skill_bar)
	if aim_reticle != null:
		aim_reticle.player = player
	if combat_cue_strip != null:
		combat_cue_strip.player = player

	if status_panel != null:
		var smax: float = player.warrior_stamina_max if player.form == Player.Form.WARRIOR else player.mage_stamina_max
		status_panel.set_health(player.health, player.max_health, false)
		status_panel.set_stamina(player.get_stamina(), smax, false)
		status_panel.set_gold(player.gold, false)
		status_panel.set_drops(player.hollow_shards, player.hollow_souls, player.core_charges, false)
		status_panel.set_form(player.form == Player.Form.WARRIOR, false)
		status_panel.set_combat_state(player.has_enemies_nearby(), true)
		status_panel.set_relic_buffs(player.relic_health, player.relic_stamina, false)
	if warrior_timer_bar != null:
		warrior_timer_bar.set_corruption_relic(player.relic_corruption, false)
		var is_war: bool = player.form == Player.Form.WARRIOR
		var is_decreasing: bool = (not is_war) and player.darkness > 0.2
		var d_ratio: float = clampf(player.darkness / maxf(player.darkness_max, 1.0), 0.0, 1.0)
		warrior_timer_bar.set_warrior_active(is_war or is_decreasing, true)
		var secs: float = player.get_warrior_time_left() if is_war else (d_ratio * player.darkness_recover_time)
		warrior_timer_bar.set_time_state(1.0 - d_ratio, secs, player.is_overdrive(), is_decreasing, player.darkness_locked)
	_on_darkness_changed(player.darkness, player.darkness_max)
	_update_skill_slots()


## Seviye sayacı üstten kaldırıldı (Dungeon çağrısı bozulmasın diye güvenli no-op)
func set_level(_level: int, _max_level: int) -> void:
	hide_boss_bar()


func show_boss_bar(boss_title: String, hp: int, max_hp: int) -> void:
	if boss_bar_box == null or boss_bar == null:
		return
	if boss_name_label != null:
		boss_name_label.text = boss_title
	boss_bar.max_value = float(maxi(max_hp, 1))
	boss_bar.value = float(clampi(hp, 0, max_hp))
	boss_bar_box.visible = true


func update_boss_bar(hp: int, max_hp: int) -> void:
	if boss_bar == null:
		return
	boss_bar.max_value = float(maxi(max_hp, 1))
	boss_bar.value = float(clampi(hp, 0, max_hp))


func hide_boss_bar() -> void:
	if boss_bar_box != null:
		boss_bar_box.visible = false


func push_chain_combo(chain_count: int, finale: bool = false) -> void:
	if chain_combo_ui != null:
		chain_combo_ui.push_hit(chain_count, finale)
	if combat_cue_strip != null and chain_count >= 2:
		combat_cue_strip.mark_chain_completed()


func _update_grimoire_badge() -> void:
	if grimoire_badge == null or _grimoire_style == null or player == null:
		return
	if player.core_charges > 0:
		var p: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
		_grimoire_style.border_color = Color(0.88, 0.72 + 0.2 * p, 0.32, 0.96)
		if grimoire_badge_label != null:
			grimoire_badge_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58, 1.0))
	else:
		_grimoire_style.border_color = Color(0.32, 0.36, 0.46, 0.86)
		if grimoire_badge_label != null:
			grimoire_badge_label.add_theme_color_override("font_color", Color(0.74, 0.80, 0.88, 0.88))


func _update_space_badge() -> void:
	if _space_badge == null or _space_badge_label == null or _space_badge_style == null or player == null:
		return
	var p: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
	if player.darkness_locked:
		_space_badge_label.text = "PURGING..."
		_space_badge_style.bg_color = Color(0.08, 0.05, 0.11, 0.88)
		_space_badge_style.border_color = Color(0.56, 0.24, 0.50, 0.85)
		_space_badge_label.add_theme_color_override("font_color", Color(0.86, 0.62, 0.84, 0.90))
		return
	if player.form == Player.Form.WARRIOR:
		var urgent: bool = player.get_warrior_time_left() <= 2.5
		_space_badge_label.text = "[SPACE] RECALL!" if urgent else "[SPACE] RECALL"
		if urgent:
			_space_badge_style.bg_color = Color(0.22 + 0.10 * p, 0.05, 0.09, 0.95)
			_space_badge_style.border_color = Color(1.0, 0.30 + 0.30 * p, 0.42, 1.0)
			_space_badge_label.add_theme_color_override("font_color", Color(1.0, 0.82 + 0.18 * p, 0.84, 1.0))
		else:
			_space_badge_style.bg_color = Color(0.07, 0.06, 0.12, 0.88)
			_space_badge_style.border_color = Color(0.58, 0.46, 0.88, 0.90)
			_space_badge_label.add_theme_color_override("font_color", Color(0.84, 0.80, 1.0, 0.95))
	else:
		var chain_n: int = 0
		if player.hollow_skills != null and player.hollow_skills.soul_tether != null:
			chain_n = player.hollow_skills.soul_tether.get_chain_count()
		if chain_n >= 2:
			_space_badge_label.text = "[SPACE] UNLEASH!"
			_space_badge_style.bg_color = Color(0.20 + 0.08 * p, 0.06, 0.08, 0.95)
			_space_badge_style.border_color = Color(1.0, 0.42 + 0.32 * p, 0.36, 1.0)
			_space_badge_label.add_theme_color_override("font_color", Color(1.0, 0.90 + 0.10 * p, 0.72, 1.0))
		else:
			_space_badge_label.text = "[SPACE] OVERN"
			_space_badge_style.bg_color = Color(0.055, 0.06, 0.09, 0.86)
			_space_badge_style.border_color = Color(0.68, 0.28, 0.34, 0.86)
			_space_badge_label.add_theme_color_override("font_color", Color(0.92, 0.76, 0.78, 0.90))


func _update_skill_slots() -> void:
	if player == null or player.hollow_skills == null or player.hollow_skills.grimoire == null:
		return
	var hs: HollowSkills = player.hollow_skills
	var grim: GrimoireState = hs.grimoire
	var is_wiz: bool = player.form == Player.Form.WIZARD

	var wiz_border: Color = Color(0.36, 0.78, 0.94, 0.95)
	var war_border: Color = Color(0.86, 0.30, 0.62, 0.95)

	# Slot 1 (Wizard): Ruh Bağı [LMB]
	var chain_n: int = hs.soul_tether.get_chain_count()
	var tether_txt: String = ("x%d" % chain_n) if chain_n >= 2 else ("1" if chain_n == 1 else "")
	_style_slot(wiz_slot1, true, is_wiz, tether_txt, hs.soul_tether._cooldown_timer, chain_n >= 2, wiz_border)

	# Slot 2 (Wizard): Hollow Husk [RMB]
	var husk_on: bool = grim.is_unlocked("hollow_husk")
	var husk_active: bool = hs.hollow_husk.active_husk != null and is_instance_valid(hs.hollow_husk.active_husk)
	_style_slot(wiz_slot2, husk_on, is_wiz, "ON" if husk_active else "", hs.hollow_husk._cooldown_timer, husk_active, wiz_border)

	# Slot 2b (Wizard): Soul Orb Flight [C]
	if _orb_slot != null:
		var orb_lbl: Label = _orb_slot.get_node_or_null("Name") as Label
		var orb_sb: StyleBoxFlat = _slot_styles.get(_orb_slot, null) as StyleBoxFlat
		if player.is_soul_orb:
			_orb_slot.modulate = Color(1.15, 1.35, 1.4, 1.0)
			if orb_sb != null:
				orb_sb.border_color = Color(0.55, 1.0, 1.0, 1.0)
			if orb_lbl != null:
				orb_lbl.text = "%.1fs" % player.get_soul_orb_fuel()
		elif not is_wiz:
			_orb_slot.modulate = Color(0.55, 0.58, 0.65, 0.45)
			if orb_sb != null:
				orb_sb.border_color = Color(0.24, 0.28, 0.36, 0.70)
			if orb_lbl != null:
				orb_lbl.text = ""
		elif player.has_enemies_nearby():
			var rf: float = _orb_reject_flash
			_orb_slot.modulate = Color(0.7 + rf * 0.6, 0.52 - rf * 0.2, 0.52 - rf * 0.2, 0.65)
			if orb_sb != null:
				orb_sb.border_color = Color(0.68, 0.30, 0.34, 0.85)
			if orb_lbl != null:
				orb_lbl.text = "FOES"
		elif player.hollow_souls < 1:
			var rf2: float = _orb_reject_flash
			_orb_slot.modulate = Color(0.65 + rf2 * 0.55, 0.62 - rf2 * 0.2, 0.68 - rf2 * 0.2, 0.55)
			if orb_sb != null:
				orb_sb.border_color = Color(0.32, 0.34, 0.42, 0.80)
			if orb_lbl != null:
				orb_lbl.text = "0S"
		else:
			_orb_slot.modulate = Color.WHITE
			if orb_sb != null:
				orb_sb.border_color = wiz_border
			if orb_lbl != null:
				orb_lbl.text = ""

	# Slot 3 (Overn): Blade Bound [RMB]
	var blade_on: bool = grim.is_unlocked("blade_bound")
	var embedded: bool = hs.blade_bound.phase == BladeBoundSkill.Phase.EMBEDDED
	var overn_locked: bool = player.darkness_locked
	_style_slot(war_slot1, blade_on and not overn_locked, not is_wiz, "ZIP!" if embedded else "", 0.0 if embedded else hs.blade_bound._cooldown_timer, embedded, war_border)

	# Slot 4 (Overn): Reaper Whirl [F]
	var whirl_on: bool = grim.is_unlocked("reaper_whirl")
	_style_slot(war_slot2, whirl_on and not overn_locked, not is_wiz, "", hs.reaper_whirl._cooldown_timer, false, war_border)


func _style_slot(slot: PanelContainer, unlocked: bool, active_form: bool, label_txt: String, cd: float, highlight: bool, active_border: Color) -> void:
	if slot == null:
		return
	var lbl: Label = slot.get_node_or_null("Name") as Label
	var sb: StyleBoxFlat = _slot_styles.get(slot, null) as StyleBoxFlat
	if not unlocked:
		slot.modulate = Color(0.42, 0.42, 0.48, 0.55)
		if sb != null:
			sb.border_color = Color(0.22, 0.24, 0.30, 0.72)
		if lbl != null:
			lbl.text = "LOCK"
		return
	if highlight:
		slot.modulate = Color(1.22, 1.22, 1.22, 1.0)
		if sb != null:
			sb.border_color = active_border.lightened(0.30)
	elif active_form:
		slot.modulate = Color(0.66, 0.66, 0.74, 0.86) if cd > 0.05 else Color.WHITE
		if sb != null:
			sb.border_color = active_border if cd <= 0.05 else Color(0.32, 0.36, 0.44, 0.85)
	else:
		slot.modulate = Color(0.56, 0.58, 0.66, 0.50)
		if sb != null:
			sb.border_color = Color(0.24, 0.27, 0.34, 0.70)
	if lbl != null:
		lbl.text = "%.1f" % cd if cd > 0.05 else label_txt


## Ekranın alt-orta üstünde kısa süre görünen mesaj (ör. "ATEŞ YAKILDI")
func show_message(text: String, duration: float = 1.6) -> void:
	if message_label == null:
		print(text)
		return
	message_label.text = text
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_property(message_label, "modulate:a", 1.0, 0.25)
	_message_tween.tween_interval(duration)
	_message_tween.tween_property(message_label, "modulate:a", 0.0, 0.6)


func _on_form_changed(form: Player.Form) -> void:
	var is_war: bool = form == Player.Form.WARRIOR
	if status_panel != null:
		status_panel.set_form(is_war, true)
	if warrior_timer_bar != null and player != null:
		var in_dialogue: bool = dialogue_ui != null and dialogue_ui.is_open
		var is_decreasing: bool = (not is_war) and player.darkness > 0.2
		var show_bar: bool = (is_war or is_decreasing) and not in_dialogue
		warrior_timer_bar.set_warrior_active(show_bar)
		if show_bar:
			var d_ratio: float = clampf(player.darkness / maxf(player.darkness_max, 1.0), 0.0, 1.0)
			var secs: float = player.get_warrior_time_left() if is_war else (d_ratio * player.darkness_recover_time)
			warrior_timer_bar.set_time_state(1.0 - d_ratio, secs, player.is_overdrive(), is_decreasing, player.darkness_locked)
	_update_skill_slots()


func _on_player_damaged(_amt: int) -> void:
	if dread_vignette != null:
		dread_vignette.trigger_hurt()
	if status_panel != null:
		status_panel.trigger_hurt()


func _on_darkness_lock_changed(_locked: bool) -> void:
	_update_skill_slots()


func _on_warrior_summon_blocked() -> void:
	if status_panel != null:
		status_panel.trigger_lock_reject()


func _on_gold_changed(total: int) -> void:
	if status_panel != null:
		status_panel.set_gold(total, true)


func _on_inventory_changed() -> void:
	if player == null or status_panel == null:
		return
	status_panel.set_drops(player.hollow_shards, player.hollow_souls, player.core_charges, true)


func _on_stamina_changed(value: float, max_value: float) -> void:
	if status_panel != null:
		status_panel.set_stamina(value, max_value, true)


func _on_health_changed(value: int, max_value: int) -> void:
	if status_panel != null:
		status_panel.set_health(value, max_value, true)


func _on_relic_buffs_changed(has_hp: bool, has_sta: bool, has_corr: bool) -> void:
	if status_panel != null:
		status_panel.set_relic_buffs(has_hp, has_sta, true)
	if warrior_timer_bar != null:
		warrior_timer_bar.set_corruption_relic(has_corr, true)


func _on_darkness_changed(value: float, max_value: float) -> void:
	var ratio: float = clampf(value / maxf(max_value, 1.0), 0.0, 1.0)
	if dread_vignette != null and max_value > 0.0:
		dread_vignette.set_darkness_ratio(ratio)
	if warrior_timer_bar != null and player != null:
		var is_war: bool = player.form == Player.Form.WARRIOR
		var is_decreasing: bool = (not is_war) and value > 0.2
		if is_war or is_decreasing:
			var secs: float = player.get_warrior_time_left() if is_war else (ratio * player.darkness_recover_time)
			warrior_timer_bar.set_time_state(1.0 - ratio, secs, player.is_overdrive(), is_decreasing, player.darkness_locked)


func show_dialogue(lines: Array) -> void:
	if dialogue_ui != null:
		dialogue_ui.start_dialogue(lines)


func say(speaker: String, text: String, portrait_id: String = "wizard", voice_id: String = "") -> void:
	if dialogue_ui != null:
		var v: String = voice_id if voice_id != "" else (portrait_id if portrait_id != "" else "default")
		dialogue_ui.start_dialogue([{
			"speaker": speaker,
			"text": text,
			"portrait": portrait_id,
			"voice": v,
		}])


func _on_player_interacted(target: Node) -> void:
	if target is TestBlock:
		var tb: TestBlock = target as TestBlock
		if tb.kind == TestBlock.Kind.SIGN:
			if dialogue_ui != null:
				say("SIGNPOST", tb.message.replace("\n", " "), "wizard", "default")
			else:
				show_message(tb.message, 3.0)
