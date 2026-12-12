class_name GrimoireUI
extends Control
## [TAB] ile açılan Hollow Grimoire Yetenek Kitabı.
## Oyunu duraklatır; öğrenilen sayfaları gösterir ve Altın ile kilitli sayfaları erken açtırır.

var player: Player
var is_open: bool = false

var _gold_label: Label
var _left_box: VBoxContainer
var _right_box: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_layout()


func bind_player(p: Player) -> void:
	player = p
	if player != null:
		player.inventory_changed.connect(func() -> void:
			if is_open:
				refresh())
		if player.hollow_skills != null and player.hollow_skills.grimoire != null:
			player.hollow_skills.grimoire.changed.connect(func() -> void:
				if is_open:
					refresh())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_TAB:
			toggle()
			get_viewport().set_input_as_handled()
		elif is_open and kev.keycode == KEY_ESCAPE:
			close_book()
			get_viewport().set_input_as_handled()


func toggle() -> void:
	if is_open:
		close_book()
	else:
		open_book()


func open_book() -> void:
	if player == null or player.is_dead:
		return
	is_open = true
	visible = true
	get_tree().paused = true
	refresh()


func close_book() -> void:
	is_open = false
	visible = false
	get_tree().paused = false


func _build_layout() -> void:
	# Arka plan karartması
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.06, 0.78)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# Kitap gövdesi (koyu deri + parşömen çerçeve)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 218)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.1, 0.14, 0.98)
	sb.border_color = Color(0.55, 0.85, 0.82, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 6)
	panel.add_child(root_v)

	# Üst başlık çubuğu
	var header: HBoxContainer = HBoxContainer.new()
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "HOLLOW GRIMOIRE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0.7, 0.96, 0.93))
	header.add_child(title)

	_gold_label = Label.new()
	_gold_label.text = "Altın: 0"
	_gold_label.add_theme_font_size_override("font_size", 10)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	header.add_child(_gold_label)

	var close_hint: Label = Label.new()
	close_hint.text = "   [TAB / ESC: Kapat]"
	close_hint.add_theme_font_size_override("font_size", 8)
	close_hint.add_theme_color_override("font_color", Color(0.6, 0.62, 0.72))
	header.add_child(close_hint)

	# İki sayfa (Sol: Büyücü | Sağ: Overn)
	var pages_h: HBoxContainer = HBoxContainer.new()
	pages_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages_h.add_theme_constant_override("separation", 10)
	root_v.add_child(pages_h)

	_left_box = _make_column(pages_h, "YAŞLI BÜYÜCÜ  (Hollow Büyüleri)", Color(0.55, 0.92, 0.9))
	_right_box = _make_column(pages_h, "OVERN  (Kombo Sanatları)", Color(1.0, 0.45, 0.42))


func _make_column(parent: HBoxContainer, heading: String, col: Color) -> VBoxContainer:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 4)
	parent.add_child(wrap)

	var h: Label = Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 8)
	h.add_theme_color_override("font_color", col)
	wrap.add_child(h)

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	wrap.add_child(list)
	return list


func refresh() -> void:
	if player == null or player.hollow_skills == null or player.hollow_skills.grimoire == null:
		return
	var grim: GrimoireState = player.hollow_skills.grimoire
	var core_tag: String = "  |  Çekirdek: %d" % player.boss_cores.size() if not player.boss_cores.is_empty() else ""
	_gold_label.text = "%dG  |  Parça: %d  |  Ruh: %d%s" % [player.gold, player.hollow_shards, player.hollow_souls, core_tag]

	for c: Node in _left_box.get_children():
		c.queue_free()
	for c: Node in _right_box.get_children():
		c.queue_free()

	for p: Dictionary in GrimoireState.PAGES:
		var target_box: VBoxContainer = _left_box if String(p["side"]) == "wizard" else _right_box
		target_box.add_child(_build_page_card(p, grim))


func _build_page_card(page: Dictionary, grim: GrimoireState) -> PanelContainer:
	var pid: String = String(page["id"])
	var unlocked: bool = grim.is_unlocked(pid)
	var cost: int = int(page.get("cost", 0))
	var shard_cost: int = int(page.get("shard_cost", 0))
	var req_core: String = String(page.get("required_core", ""))
	var req_core_name: String = String(page.get("required_core_name", req_core))
	var can_afford: bool = grim.can_buy_page(pid, player)

	var card: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.18, 0.24, 0.95) if unlocked else Color(0.09, 0.08, 0.12, 0.9)
	sb.border_color = Color(0.55, 0.9, 0.88, 0.7) if unlocked else Color(0.32, 0.3, 0.4, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", sb)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)

	var top: HBoxContainer = HBoxContainer.new()
	v.add_child(top)

	var name_lbl: Label = Label.new()
	name_lbl.text = "%s  [%s]" % [String(page["title"]), String(page["key"])]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 8)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0) if unlocked else Color(0.65, 0.65, 0.72))
	top.add_child(name_lbl)

	if unlocked:
		var ok: Label = Label.new()
		if bool(page.get("upgradeable", false)):
			ok.text = "Lv.%d/%d" % [grim.get_spell_level(pid), GrimoireState.MAX_SPELL_LEVEL]
		else:
			ok.text = "AÇIK"
		ok.add_theme_font_size_override("font_size", 7)
		ok.add_theme_color_override("font_color", Color(0.45, 0.95, 0.7))
		top.add_child(ok)
	else:
		var buy_btn: Button = Button.new()
		buy_btn.text = "%dG + %dP" % [cost, shard_cost] if shard_cost > 0 else "%dG" % cost
		buy_btn.disabled = not can_afford
		buy_btn.add_theme_font_size_override("font_size", 7)
		buy_btn.pressed.connect(func() -> void:
			if grim.try_buy_page(pid, player):
				refresh())
		top.add_child(buy_btn)

	var desc: Label = Label.new()
	if unlocked:
		desc.text = String(page["desc"])
	elif req_core != "":
		var has_c: bool = player.has_boss_core(req_core)
		desc.text = "Gerekli: %s (%s, harcanmaz) + %dG + %d Parça" % [req_core_name, "Var" if has_c else "Yok", cost, shard_cost]
	else:
		desc.text = "Seviye %d'de açılır veya Tüccar'da (%dG + %d Parça)." % [int(page["unlock_level"]), cost, shard_cost]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 7)
	desc.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88) if unlocked else Color(0.55, 0.54, 0.62))
	v.add_child(desc)

	return card
