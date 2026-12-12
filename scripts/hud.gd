class_name HUD
extends CanvasLayer

@export var player: Player

@onready var darkness_bar: Range = $Margin/VBox/DarknessRow/DarknessBar
@onready var gold_counter: GoldCounter = get_node_or_null("Margin/VBox/GoldRow/GoldCounter") as GoldCounter
@onready var stamina_bar: Range = get_node_or_null("Margin/VBox/StaminaRow/StaminaBar") as Range
@onready var health_bar: Range = get_node_or_null("Margin/VBox/HealthRow/HealthBar") as Range
@onready var shard_count_label: Label = get_node_or_null("Margin/VBox/DropsRow/ShardCount") as Label
@onready var soul_count_label: Label = get_node_or_null("Margin/VBox/DropsRow/SoulCount") as Label
@onready var core_icon: TextureRect = get_node_or_null("Margin/VBox/DropsRow/CoreIcon") as TextureRect
@onready var core_count_label: Label = get_node_or_null("Margin/VBox/DropsRow/CoreCount") as Label
@onready var message_label: Label = get_node_or_null("MessageLabel") as Label
@onready var minimap: Minimap = get_node_or_null("Minimap") as Minimap
@onready var boss_bar_box: VBoxContainer = get_node_or_null("BossBarBox") as VBoxContainer
@onready var boss_name_label: Label = get_node_or_null("BossBarBox/BossName") as Label
@onready var boss_bar: Range = get_node_or_null("BossBarBox/BossBar") as Range

@onready var wiz_slot1: PanelContainer = get_node_or_null("SkillBar/WizSlot1") as PanelContainer
@onready var wiz_slot2: PanelContainer = get_node_or_null("SkillBar/WizSlot2") as PanelContainer
@onready var war_slot1: PanelContainer = get_node_or_null("SkillBar/WarSlot1") as PanelContainer
@onready var war_slot2: PanelContainer = get_node_or_null("SkillBar/WarSlot2") as PanelContainer

var _message_tween: Tween
var _bar_reject_flash: float = 0.0
var grimoire_ui: GrimoireUI
var merchant_ui: MerchantUI
var dread_vignette: DreadVignette
var aim_reticle: AimReticle
var chain_combo_ui: ChainComboUI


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
	if player != null:
		bind_player(player)


func _process(delta: float) -> void:
	_update_skill_slots()
	_bar_reject_flash = maxf(_bar_reject_flash - delta * 3.5, 0.0)
	if dread_vignette != null and player != null:
		dread_vignette.set_body_danger(player.get_frozen_body_danger())
	if darkness_bar != null and player != null:
		if player.darkness_locked:
			var p: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.014)
			var boost: float = _bar_reject_flash * 0.6
			darkness_bar.modulate = Color(1.25 + boost, 0.32 + 0.22 * p + boost, 0.55 + boost, 1.0)
		elif player.is_overdrive():
			var p2: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.018)
			darkness_bar.modulate = Color(1.25, 0.72 + 0.25 * p2, 0.85, 1.0)
		else:
			darkness_bar.modulate = Color.WHITE


func bind_player(p: Player) -> void:
	player = p
	player.form_changed.connect(_on_form_changed)
	player.darkness_changed.connect(_on_darkness_changed)
	player.health_changed.connect(_on_health_changed)
	player.stamina_changed.connect(_on_stamina_changed)
	player.gold_changed.connect(_on_gold_changed)
	player.inventory_changed.connect(_on_inventory_changed)
	if gold_counter != null:
		gold_counter.set_gold(player.gold, false)
	_on_inventory_changed()
	player.damaged.connect(func(_amt: int) -> void:
		if dread_vignette != null:
			dread_vignette.trigger_hurt())
	player.darkness_lock_changed.connect(_on_darkness_lock_changed)
	player.warrior_summon_blocked.connect(_on_warrior_summon_blocked)
	player.interacted.connect(_on_player_interacted)
	if grimoire_ui != null:
		grimoire_ui.bind_player(player)
	if merchant_ui != null:
		merchant_ui.bind_player(player)
	if aim_reticle != null:
		aim_reticle.player = player
	_on_health_changed(player.health, player.max_health)
	_on_form_changed(player.form)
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


func _update_skill_slots() -> void:
	if player == null or player.hollow_skills == null or player.hollow_skills.grimoire == null:
		return
	var hs: HollowSkills = player.hollow_skills
	var grim: GrimoireState = hs.grimoire
	var is_wiz: bool = player.form == Player.Form.WIZARD

	# Slot 1 (Wizard): Ruh Bağı [LMB] — çoklu zincir sayısını gösterir (x2, x5, x12...)
	var chain_n: int = hs.soul_tether.get_chain_count()
	var tether_txt: String = ("x%d" % chain_n) if chain_n >= 2 else ("1" if chain_n == 1 else "")
	_style_slot(wiz_slot1, true, is_wiz, tether_txt, hs.soul_tether._cooldown_timer, chain_n >= 2)

	# Slot 2 (Wizard): Ruh Kabuğu [RMB]
	var husk_on: bool = grim.is_unlocked("hollow_husk")
	var husk_active: bool = hs.hollow_husk.active_husk != null and is_instance_valid(hs.hollow_husk.active_husk)
	_style_slot(wiz_slot2, husk_on, is_wiz, "AKTİF" if husk_active else "", hs.hollow_husk._cooldown_timer, husk_active)

	# Slot 3 (Overn): Kılıç Bağı [RMB]
	var blade_on: bool = grim.is_unlocked("blade_bound")
	var embedded: bool = hs.blade_bound.phase == BladeBoundSkill.Phase.EMBEDDED
	var overn_locked: bool = player.darkness_locked
	_style_slot(war_slot1, blade_on and not overn_locked, not is_wiz, "ATIL!" if embedded else "", 0.0 if embedded else hs.blade_bound._cooldown_timer, embedded)

	# Slot 4 (Overn): Kargı Girdabı [F]
	var whirl_on: bool = grim.is_unlocked("reaper_whirl")
	_style_slot(war_slot2, whirl_on and not overn_locked, not is_wiz, "", hs.reaper_whirl._cooldown_timer, false)


func _style_slot(slot: PanelContainer, unlocked: bool, active_form: bool, label_txt: String, cd: float, highlight: bool) -> void:
	if slot == null:
		return
	var lbl: Label = slot.get_node_or_null("Name") as Label
	if not unlocked:
		slot.modulate = Color(0.42, 0.42, 0.48, 0.55)
		if lbl != null:
			lbl.text = "KİLİT"
		return
	if highlight:
		slot.modulate = Color(1.25, 1.25, 1.25, 1.0)
	elif active_form:
		slot.modulate = Color(0.65, 0.65, 0.72, 0.85) if cd > 0.05 else Color.WHITE
	else:
		slot.modulate = Color(0.6, 0.6, 0.68, 0.55)
	if lbl != null:
		lbl.text = "%.1f" % cd if cd > 0.05 else label_txt


## Ekranın ortasında kısa süre görünen mesaj (ör. "ATEŞ YAKILDI")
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


func _on_form_changed(_form: Player.Form) -> void:
	_update_skill_slots()


func _on_darkness_lock_changed(_locked: bool) -> void:
	_update_skill_slots()


func _on_warrior_summon_blocked() -> void:
	_bar_reject_flash = 1.0


func _on_gold_changed(total: int) -> void:
	if gold_counter != null:
		gold_counter.set_gold(total, true)


func _on_inventory_changed() -> void:
	if player == null:
		return
	if shard_count_label != null:
		shard_count_label.text = str(player.hollow_shards)
	if soul_count_label != null:
		soul_count_label.text = str(player.hollow_souls)
	var cores: int = player.boss_cores.size()
	if core_icon != null:
		core_icon.visible = cores > 0
	if core_count_label != null:
		core_count_label.visible = cores > 0
		core_count_label.text = str(cores)


func _on_stamina_changed(value: float, max_value: float) -> void:
	if stamina_bar == null:
		return
	stamina_bar.max_value = max_value
	stamina_bar.value = value


func _on_health_changed(value: int, max_value: int) -> void:
	if health_bar == null:
		return
	health_bar.max_value = max_value
	health_bar.value = value


func _on_darkness_changed(value: float, max_value: float) -> void:
	darkness_bar.max_value = max_value
	darkness_bar.value = value
	if dread_vignette != null and max_value > 0.0:
		dread_vignette.set_darkness_ratio(value / max_value)


func _on_player_interacted(target: Node) -> void:
	if target is TestBlock:
		var tb: TestBlock = target as TestBlock
		if tb.kind == TestBlock.Kind.SIGN:
			show_message(tb.message, 3.0)
