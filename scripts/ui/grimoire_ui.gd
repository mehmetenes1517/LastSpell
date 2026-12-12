class_name GrimoireUI
extends Control
## [TAB] ile açılan Hollow Grimoire Yetenek Kitabı (Assets/HUD/grimoire_panel_224x160.png).
## Sol sayfa: Yaşlı Büyücü | Sağ sayfa: Overn. Yükseltme seviyelerini upgrade_pips_sheet_24x8.png ile gösterir.

const BOOK_TEX: Texture2D = preload("res://Assets/HUD/grimoire_panel_224x160.png")
const PIPS_TEX: Texture2D = preload("res://Assets/HUD/upgrade_pips_sheet_24x8.png")

var player: Player
var is_open: bool = false

var _gold_label: Label
var _left_box: VBoxContainer
var _right_box: VBoxContainer


static func make_pip_row(level: int, max_level: int = 5) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	for i: int in max_level:
		var tr: TextureRect = TextureRect.new()
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(7, 7)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = PIPS_TEX
		# Hücre 0: boş | Hücre 1: altın (Lv 1-3) | Hücre 2: camgöbeği Hollow (Lv 4-5)
		var cell_idx: int = 0
		if i < level:
			cell_idx = 2 if i >= 3 else 1
		at.region = Rect2(float(cell_idx * 8), 0.0, 8.0, 8.0)
		tr.texture = at
		row.add_child(tr)
	return row


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.06, 0.78)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# Açık piksel-art Grimoire kitabı (428x246)
	var book_wrap: Control = Control.new()
	book_wrap.custom_minimum_size = Vector2(428, 246)
	center.add_child(book_wrap)

	var bg_book: TextureRect = TextureRect.new()
	bg_book.texture = BOOK_TEX
	bg_book.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg_book.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_book.stretch_mode = TextureRect.STRETCH_SCALE
	book_wrap.add_child(bg_book)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 22)
	book_wrap.add_child(margin)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	margin.add_child(root_v)

	# Üst ince başlık satırı
	var header: HBoxContainer = HBoxContainer.new()
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "HOLLOW GRIMOIRE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 9)
	title.add_theme_color_override("font_color", Color(0.14, 0.11, 0.1))
	header.add_child(title)

	_gold_label = Label.new()
	_gold_label.text = "0G"
	_gold_label.add_theme_font_size_override("font_size", 7)
	_gold_label.add_theme_color_override("font_color", Color(0.32, 0.22, 0.08))
	header.add_child(_gold_label)

	var close_hint: Label = Label.new()
	close_hint.text = "  [TAB/ESC]"
	close_hint.add_theme_font_size_override("font_size", 7)
	close_hint.add_theme_color_override("font_color", Color(0.35, 0.3, 0.25))
	header.add_child(close_hint)

	# İki sayfa (ortada kitabın cildi için geniş boşluk)
	var pages_h: HBoxContainer = HBoxContainer.new()
	pages_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages_h.add_theme_constant_override("separation", 34)
	root_v.add_child(pages_h)

	_left_box = _make_column(pages_h, "OLD WIZARD", Color(0.08, 0.34, 0.38))
	_right_box = _make_column(pages_h, "OVERN", Color(0.55, 0.14, 0.16))


func _make_column(parent: HBoxContainer, heading: String, col: Color) -> VBoxContainer:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 3)
	parent.add_child(wrap)

	var h: Label = Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 8)
	h.add_theme_color_override("font_color", col)
	wrap.add_child(h)

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	wrap.add_child(list)
	return list


func refresh() -> void:
	if player == null or player.hollow_skills == null or player.hollow_skills.grimoire == null:
		return
	var grim: GrimoireState = player.hollow_skills.grimoire
	var core_tag: String = " | Cores: %d" % player.boss_cores.size() if not player.boss_cores.is_empty() else ""
	_gold_label.text = "%dG | Shards:%d | Souls:%d%s" % [player.gold, player.hollow_shards, player.hollow_souls, core_tag]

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
	sb.bg_color = Color(0.16, 0.13, 0.1, 0.14) if unlocked else Color(0.1, 0.08, 0.07, 0.08)
	sb.border_color = Color(0.18, 0.36, 0.38, 0.55) if unlocked else Color(0.32, 0.27, 0.22, 0.38)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	card.add_theme_stylebox_override("panel", sb)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	card.add_child(v)

	var top: HBoxContainer = HBoxContainer.new()
	v.add_child(top)

	var name_lbl: Label = Label.new()
	name_lbl.text = "%s [%s]" % [String(page["title"]), String(page["key"])]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 7)
	name_lbl.add_theme_color_override("font_color", Color(0.12, 0.1, 0.09) if unlocked else Color(0.38, 0.34, 0.3))
	top.add_child(name_lbl)

	if unlocked:
		if bool(page.get("upgradeable", false)):
			top.add_child(make_pip_row(grim.get_spell_level(pid), GrimoireState.MAX_SPELL_LEVEL))
		else:
			var ok: Label = Label.new()
			ok.text = "ACTIVE"
			ok.add_theme_font_size_override("font_size", 6)
			ok.add_theme_color_override("font_color", Color(0.1, 0.42, 0.34))
			top.add_child(ok)
	else:
		var buy_btn: Button = Button.new()
		buy_btn.text = "%dG+%dS" % [cost, shard_cost] if shard_cost > 0 else "%dG" % cost
		buy_btn.disabled = not can_afford
		buy_btn.add_theme_font_size_override("font_size", 6)
		buy_btn.pressed.connect(func() -> void:
			if grim.try_buy_page(pid, player):
				refresh())
		top.add_child(buy_btn)

	var desc: Label = Label.new()
	if unlocked:
		desc.text = String(page["desc"])
	elif req_core != "":
		var has_c: bool = player.has_boss_core(req_core)
		desc.text = "%s (%s) + %dG + %d Shards" % [req_core_name, "Owned" if has_c else "Missing", cost, shard_cost]
	else:
		desc.text = "Floor %d or Merchant (%dG + %d Shards)" % [int(page["unlock_level"]), cost, shard_cost]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 6)
	desc.add_theme_color_override("font_color", Color(0.22, 0.19, 0.16) if unlocked else Color(0.42, 0.38, 0.33))
	v.add_child(desc)

	return card
