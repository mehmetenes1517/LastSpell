class_name MerchantUI
extends Control
## Zindan Tüccarı Büyü & Yükseltme Dükkanı ([E] ile açılır).
## Assets/HUD/merchant_shop_panel_192x148.png çerçevesi, piksel para birimi & yetenek ikonları ve
## Evil Empire / HorrorUI gotik butonlarıyla tam uyumlu dükkan arayüzü.

const PANEL_TEX: Texture2D = preload("res://Assets/HUD/merchant_shop_panel_192x148.png")
const FONT_TITLE: Font = preload("res://Assets/Font/Evil Empire.otf")
const ICON_GOLD: Texture2D = preload("res://Assets/HUD/icon_gold_16x16.png")
const SHARD_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_shard_sheet_64x16.png")
const SOUL_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_soul_sheet_64x16.png")
const CORE_SHEET: Texture2D = preload("res://Assets/Pickups/unsevered_core_sheet_96x24.png")

const COL_WIZ: Color = Color(0.50, 0.94, 1.0)
const COL_OVERN: Color = Color(1.0, 0.44, 0.42)
const COL_GOLD: Color = Color(0.98, 0.84, 0.40)
const COL_SHARD: Color = Color(0.56, 0.96, 1.0)
const COL_SOUL: Color = Color(0.84, 0.82, 1.0)
const COL_MUTED: Color = Color(0.46, 0.49, 0.56)

var player: Player
var is_open: bool = false

var _title_label: Label
var _wallet_bar: HBoxContainer
var _cores_box: HBoxContainer
var _list_box: VBoxContainer
var _shard_icon: AtlasTexture
var _soul_icon: AtlasTexture
var _core_icon: AtlasTexture


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false

	_shard_icon = AtlasTexture.new()
	_shard_icon.atlas = SHARD_SHEET
	_shard_icon.region = Rect2(0.0, 0.0, 16.0, 16.0)

	_soul_icon = AtlasTexture.new()
	_soul_icon.atlas = SOUL_SHEET
	_soul_icon.region = Rect2(0.0, 0.0, 16.0, 16.0)

	_core_icon = AtlasTexture.new()
	_core_icon.atlas = CORE_SHEET
	_core_icon.region = Rect2(0.0, 0.0, 24.0, 24.0)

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
			HorrorUI.play_ui_click(self, 0.88)
			close_shop()
			get_viewport().set_input_as_handled()


func open_shop(shop_title: String = "DUNGEON MERCHANT") -> void:
	if player == null or player.is_dead:
		return
	if _title_label != null:
		_title_label.text = shop_title
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		var h: HUD = hud_node as HUD
		if h.dialogue_ui != null:
			h.dialogue_ui.visible = false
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
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.025, 0.028, 0.055, 0.82)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var wrap: Control = Control.new()
	wrap.custom_minimum_size = Vector2(420, 232)
	center.add_child(wrap)

	var frame: NinePatchRect = NinePatchRect.new()
	frame.texture = PANEL_TEX
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.patch_margin_left = 6
	frame.patch_margin_right = 6
	frame.patch_margin_top = 6
	frame.patch_margin_bottom = 6
	wrap.add_child(frame)

	var inner_bg: ColorRect = ColorRect.new()
	inner_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner_bg.offset_left = 5
	inner_bg.offset_right = -5
	inner_bg.offset_top = 5
	inner_bg.offset_bottom = -5
	inner_bg.color = Color(0.075, 0.082, 0.115, 0.97)
	wrap.add_child(inner_bg)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	wrap.add_child(margin)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 5)
	margin.add_child(root_v)

	# --- Header: Gothic Title + Styled [ESC] Close Button ---
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)

	_title_label = Label.new()
	_title_label.text = "DUNGEON MERCHANT"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_override("font", FONT_TITLE)
	_title_label.add_theme_font_size_override("font_size", 11)
	_title_label.add_theme_color_override("font_color", Color(0.68, 0.96, 0.98))
	_title_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_title_label.add_theme_constant_override("outline_size", 2)
	header.add_child(_title_label)

	var close_btn: Button = Button.new()
	close_btn.text = "ESC"
	close_btn.custom_minimum_size = Vector2(36, 16)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_gothic_btn(close_btn, Color(0.76, 0.34, 0.36), true)
	close_btn.add_theme_font_override("font", FONT_TITLE)
	close_btn.add_theme_font_size_override("font_size", 8)
	close_btn.add_theme_color_override("font_color", Color(0.95, 0.86, 0.84))
	close_btn.pressed.connect(func() -> void:
		HorrorUI.play_ui_click(self, 0.88)
		close_shop())
	header.add_child(close_btn)

	# --- Wallet Bar (100% Pixel-Art Currency Icons: Gold / Shard / Soul + Boss Cores) ---
	var wallet_panel: PanelContainer = _make_card(Color(0.055, 0.06, 0.09, 0.95), Color(0.24, 0.28, 0.38, 0.85))
	root_v.add_child(wallet_panel)

	var wallet_row: HBoxContainer = HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 10)
	wallet_panel.add_child(wallet_row)

	_wallet_bar = HBoxContainer.new()
	_wallet_bar.add_theme_constant_override("separation", 10)
	_wallet_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet_row.add_child(_wallet_bar)

	_cores_box = HBoxContainer.new()
	_cores_box.add_theme_constant_override("separation", 4)
	_cores_box.alignment = BoxContainer.ALIGNMENT_END
	wallet_row.add_child(_cores_box)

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

	_rebuild_wallet()

	for c: Node in _list_box.get_children():
		c.queue_free()

	_add_section_header("UPGRADE SPELLS", Color(0.60, 0.95, 0.92))
	for p: Dictionary in GrimoireState.PAGES:
		var pid: String = String(p["id"])
		if grim.is_unlocked(pid) and bool(p.get("upgradeable", false)):
			_list_box.add_child(_build_upgrade_row(p, grim))

	_add_section_header("UNLOCK NEW SPELLS", COL_GOLD)
	for p: Dictionary in GrimoireState.PAGES:
		var pid: String = String(p["id"])
		if int(p.get("cost", 0)) <= 0 and int(p.get("shard_cost", 0)) <= 0 and int(p.get("soul_cost", 0)) <= 0:
			continue
		if not grim.is_unlocked(pid):
			_list_box.add_child(_build_unlock_row(p, grim))


func _rebuild_wallet() -> void:
	for c: Node in _wallet_bar.get_children():
		c.queue_free()
	for c: Node in _cores_box.get_children():
		c.queue_free()

	_wallet_bar.add_child(_make_currency_chip(ICON_GOLD, str(player.gold), COL_GOLD, 11))
	_wallet_bar.add_child(_make_currency_chip(_shard_icon, str(player.hollow_shards), COL_SHARD, 11))
	_wallet_bar.add_child(_make_currency_chip(_soul_icon, str(player.hollow_souls), COL_SOUL, 11))

	_cores_box.add_child(_make_currency_chip(_core_icon, str(player.core_charges), Color(0.76, 0.94, 1.0), 11))
	var tip: Label = _make_gothic_label("[TAB] GRIMOIRE", 7, Color(0.62, 0.72, 0.84))
	_cores_box.add_child(tip)


func _make_currency_chip(tex: Texture2D, count_txt: String, col: Color, icon_sz: int = 10) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var ic: TextureRect = TextureRect.new()
	ic.texture = tex
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.custom_minimum_size = Vector2(icon_sz, icon_sz)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)

	var lbl: Label = _make_gothic_label(count_txt, 8, col)
	row.add_child(lbl)
	return row


func _make_gothic_label(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_font_override("font", FONT_TITLE)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _add_section_header(txt: String, col: Color) -> void:
	var lbl: Label = _make_gothic_label(txt, 8, col)
	_list_box.add_child(lbl)


func _make_skill_icon(pid: String) -> TextureRect:
	var icon_def: Array = GrimoireUI.PAGE_ICONS.get(pid, [GrimoireUI.ICON_TETHER, Color.WHITE]) as Array
	var ic: TextureRect = TextureRect.new()
	ic.texture = icon_def[0] as Texture2D
	ic.modulate = icon_def[1] as Color
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.custom_minimum_size = Vector2(18, 18)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func _make_cost_action_button(
	verb: String,
	gold_cost: int,
	shard_cost: int,
	soul_cost: int,
	enabled: bool,
	accent: Color,
	on_click: Callable
) -> PanelContainer:
	var wrap: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.14, 0.19, 0.96) if enabled else Color(0.08, 0.085, 0.11, 0.85)
	sb.border_color = accent if enabled else Color(0.24, 0.26, 0.33, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	wrap.add_theme_stylebox_override("panel", sb)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(row)

	var v_lbl: Label = _make_gothic_label(verb, 8, accent.lightened(0.22) if enabled else COL_MUTED)
	row.add_child(v_lbl)

	if gold_cost > 0:
		var has_g: bool = player != null and player.gold >= gold_cost
		row.add_child(_make_currency_chip(ICON_GOLD, str(gold_cost), COL_GOLD if has_g else Color(0.78, 0.34, 0.34), 9))
	if shard_cost > 0:
		var has_sh: bool = player != null and player.hollow_shards >= shard_cost
		row.add_child(_make_currency_chip(_shard_icon, str(shard_cost), COL_SHARD if has_sh else Color(0.78, 0.34, 0.34), 9))
	if soul_cost > 0:
		var has_so: bool = player != null and player.hollow_souls >= soul_cost
		row.add_child(_make_currency_chip(_soul_icon, str(soul_cost), COL_SOUL if has_so else Color(0.78, 0.34, 0.34), 9))

	var hit: Button = Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.disabled = not enabled
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(st, empty_sb)
	hit.mouse_entered.connect(func() -> void:
		if enabled:
			sb.bg_color = Color(0.16, 0.21, 0.28, 0.98)
			sb.border_color = accent.lightened(0.35))
	hit.mouse_exited.connect(func() -> void:
		if enabled:
			sb.bg_color = Color(0.11, 0.14, 0.19, 0.96)
			sb.border_color = accent)
	hit.pressed.connect(on_click)
	wrap.add_child(hit)
	return wrap


func _build_upgrade_row(page: Dictionary, grim: GrimoireState) -> PanelContainer:
	var pid: String = String(page["id"])
	var lv: int = grim.get_spell_level(pid)
	var cost: Dictionary = grim.get_upgrade_cost(pid)
	var is_max: bool = cost.is_empty()
	var is_wiz: bool = String(page["side"]) == "wizard"
	var accent: Color = COL_WIZ if is_wiz else COL_OVERN

	var card: PanelContainer = _make_card(Color(0.11, 0.13, 0.18, 0.96), Color(accent.r, accent.g, accent.b, 0.55))
	var outer: HBoxContainer = HBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	card.add_child(outer)

	outer.add_child(_make_skill_icon(pid))

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	outer.add_child(v)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)

	var title: Label = _make_gothic_label(String(page["title"]).to_upper(), 9, Color(0.95, 0.98, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	top.add_child(GrimoireUI.make_pip_row(lv, GrimoireState.MAX_SPELL_LEVEL))

	if is_max:
		top.add_child(_make_gothic_label("MAX", 8, COL_GOLD))
	else:
		var can_up: bool = grim.can_upgrade_spell(pid, player)
		var btn: PanelContainer = _make_cost_action_button(
			"LV.%d" % int(cost["next_level"]),
			int(cost["gold"]),
			int(cost["shards"]),
			int(cost["souls"]),
			can_up,
			Color(0.42, 0.92, 0.86),
			func() -> void:
				if grim.try_upgrade_spell(pid, player):
					HorrorUI.play_ui_click(self, 1.18)
					refresh()
		)
		top.add_child(btn)

	var desc: Label = Label.new()
	desc.text = String(page.get("upgrade_desc", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 7)
	desc.add_theme_color_override("font_color", Color(0.72, 0.80, 0.88))
	v.add_child(desc)
	return card


func _build_unlock_row(page: Dictionary, grim: GrimoireState) -> PanelContainer:
	var pid: String = String(page["id"])
	var gold_cost: int = int(page.get("cost", 0))
	var shard_cost: int = int(page.get("shard_cost", 0))
	var soul_cost: int = int(page.get("soul_cost", 0))
	var can_buy: bool = grim.can_buy_page(pid, player)
	var is_wiz: bool = String(page["side"]) == "wizard"
	var side_col: Color = COL_WIZ if is_wiz else COL_OVERN

	var card: PanelContainer = _make_card(Color(0.10, 0.095, 0.145, 0.95), Color(side_col.r, side_col.g, side_col.b, 0.45))
	var outer: HBoxContainer = HBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	card.add_child(outer)

	outer.add_child(_make_skill_icon(pid))

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	outer.add_child(v)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	v.add_child(top)

	var side_tag: String = "WIZARD" if is_wiz else "OVERN"
	var key_str: String = String(page["key"])
	var title_box: HBoxContainer = HBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 5)
	top.add_child(title_box)

	title_box.add_child(_make_gothic_label(String(page["title"]).to_upper(), 9, Color(0.95, 0.98, 1.0)))
	title_box.add_child(_make_gothic_label("%s [%s]" % [side_tag, key_str], 7, side_col))

	var btn: PanelContainer = _make_cost_action_button(
		"BUY",
		gold_cost,
		shard_cost,
		soul_cost,
		can_buy,
		COL_GOLD,
		func() -> void:
			if grim.try_buy_page(pid, player):
				HorrorUI.play_ui_click(self, 1.15)
				refresh()
	)
	top.add_child(btn)

	var desc: Label = Label.new()
	desc.text = String(page["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 7)
	desc.add_theme_color_override("font_color", Color(0.74, 0.80, 0.88))
	v.add_child(desc)
	return card


func _style_gothic_btn(btn: Button, border_col: Color, enabled: bool) -> void:
	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.bg_color = Color(0.09, 0.08, 0.12, 0.94)
	n.border_color = border_col if enabled else Color(0.25, 0.27, 0.34, 0.7)
	n.set_border_width_all(1)
	n.set_corner_radius_all(2)
	var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.16, 0.11, 0.15, 0.98)
	h.border_color = border_col.lightened(0.3)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)


func _make_card(bg: Color, border: Color) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", sb)
	return card
