class_name MerchantUI
extends Control
## Zindan Tüccarı Büyü Dükkanı ([E] ile açılır).
## Altın + Hollow Parçası harcanır; gerekli Boss Çekirdeği kontrol edilir ama HARCANMAZ (kalıcı kalır).

var player: Player
var is_open: bool = false

var _wallet_label: Label
var _cores_label: Label
var _list_box: VBoxContainer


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
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_E or kev.keycode == KEY_TAB:
			close_shop()
			get_viewport().set_input_as_handled()


func open_shop() -> void:
	if player == null or player.is_dead:
		return
	is_open = true
	visible = true
	get_tree().paused = true
	refresh()


func close_shop() -> void:
	is_open = false
	visible = false
	get_tree().paused = false


func _build_layout() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.06, 0.8)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 224)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.1, 0.14, 0.98)
	sb.border_color = Color(0.45, 0.88, 0.92, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 5)
	panel.add_child(root_v)

	# Üst başlık
	var header: HBoxContainer = HBoxContainer.new()
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "ZİNDAN TÜCCARI"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.68, 0.96, 0.98))
	header.add_child(title)

	var close_btn: Button = Button.new()
	close_btn.text = "Kapat [ESC]"
	close_btn.add_theme_font_size_override("font_size", 7)
	close_btn.pressed.connect(close_shop)
	header.add_child(close_btn)

	# Cüzdan + Boss Çekirdekleri satırı
	var wallet_row: HBoxContainer = HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 10)
	root_v.add_child(wallet_row)

	_wallet_label = Label.new()
	_wallet_label.add_theme_font_size_override("font_size", 8)
	_wallet_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.45))
	wallet_row.add_child(_wallet_label)

	_cores_label = Label.new()
	_cores_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cores_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cores_label.add_theme_font_size_override("font_size", 7)
	_cores_label.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
	wallet_row.add_child(_cores_label)

	# Kaydırılabilir büyü listesi
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)


func refresh() -> void:
	if player == null or player.hollow_skills == null or player.hollow_skills.grimoire == null:
		return
	var grim: GrimoireState = player.hollow_skills.grimoire
	_wallet_label.text = "%dG   |   Parça: %d   |   Ruh: %d" % [player.gold, player.hollow_shards, player.hollow_souls]
	if player.boss_cores.is_empty():
		_cores_label.text = "Çekirdek: Yok"
	else:
		var names: PackedStringArray = PackedStringArray()
		for k: String in player.boss_cores:
			names.append(String(player.boss_cores[k]))
		_cores_label.text = "Çekirdek (kalıcı): " + ", ".join(names)

	for c: Node in _list_box.get_children():
		c.queue_free()

	for p: Dictionary in GrimoireState.PAGES:
		if int(p.get("cost", 0)) <= 0 and int(p.get("shard_cost", 0)) <= 0 and String(p.get("required_core", "")) == "":
			continue
		_list_box.add_child(_build_offer_row(p, grim))


func _build_offer_row(page: Dictionary, grim: GrimoireState) -> PanelContainer:
	var pid: String = String(page["id"])
	var owned: bool = grim.is_unlocked(pid)
	var gold_cost: int = int(page.get("cost", 0))
	var shard_cost: int = int(page.get("shard_cost", 0))
	var req_core: String = String(page.get("required_core", ""))
	var req_core_name: String = String(page.get("required_core_name", req_core))
	var can_buy: bool = grim.can_buy_page(pid, player)

	var card: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.17, 0.22, 0.95) if owned else Color(0.11, 0.1, 0.15, 0.94)
	sb.border_color = Color(0.45, 0.9, 0.72, 0.7) if owned else (Color(0.55, 0.95, 1.0, 0.85) if req_core != "" else Color(0.32, 0.34, 0.44, 0.8))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", sb)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)

	var top: HBoxContainer = HBoxContainer.new()
	v.add_child(top)

	var side_tag: String = "Büyücü" if String(page["side"]) == "wizard" else "Overn"
	var title: Label = Label.new()
	title.text = "%s  [%s · %s]" % [String(page["title"]), side_tag, String(page["key"])]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 8)
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	top.add_child(title)

	if owned:
		var lbl: Label = Label.new()
		lbl.text = "ALINDI"
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.7))
		top.add_child(lbl)
	else:
		var cost_parts: PackedStringArray = PackedStringArray()
		if gold_cost > 0:
			cost_parts.append("%dG" % gold_cost)
		if shard_cost > 0:
			cost_parts.append("%d Parça" % shard_cost)
		var btn: Button = Button.new()
		btn.text = "Al (" + " + ".join(cost_parts) + ")"
		btn.disabled = not can_buy
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(func() -> void:
			if grim.try_buy_page(pid, player):
				refresh())
		top.add_child(btn)

	var desc: Label = Label.new()
	var desc_txt: String = String(page["desc"])
	if req_core != "" and not owned:
		var has_it: bool = player.has_boss_core(req_core)
		var tag: String = "✓ Var (harcanmaz)" if has_it else "✗ Gerekli (harcanmaz)"
		desc_txt += "\n[%s: %s]" % [req_core_name, tag]
	desc.text = desc_txt
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 7)
	desc.add_theme_color_override("font_color", Color(0.74, 0.8, 0.88))
	v.add_child(desc)

	return card
