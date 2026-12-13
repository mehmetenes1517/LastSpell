class_name GrimoireUI
extends Control
## Hollow Grimoire büyü kitabı ([TAB] ile açılır, Assets/HUD/grimoire_panel_224x160.png).
## Sol/sağ ok tuşları (veya A/D, Q/E) ile sayfalar arasında geçilir:
## - Sayfa 1 (SPELLS):    Sol sayfa = Old Wizard | Sağ sayfa = Overn + Cüzdan.
## - Sayfa 2 (BOND TREE): Sol sayfa = 3 düğümlü Bond Tree | Sağ sayfa = Core Forge + Cüzdan.
## Tüm para birimleri (Altın, Shard, Soul, Core) harf yerine kendi piksel ikonlarıyla gösterilir.

const BOOK_TEX: Texture2D = preload("res://Assets/HUD/grimoire_panel_224x160.png")
const PIPS_TEX: Texture2D = preload("res://Assets/HUD/upgrade_pips_sheet_24x8.png")
const FONT_TITLE: Font = preload("res://Assets/Font/Evil Empire.otf")
const ICON_TETHER: Texture2D = preload("res://Assets/HUD/icon_skill_tether.png")
const ICON_HUSK: Texture2D = preload("res://Assets/HUD/icon_skill_husk.png")
const ICON_BLADE: Texture2D = preload("res://Assets/HUD/icon_skill_blade.png")
const ICON_WHIRL: Texture2D = preload("res://Assets/HUD/icon_skill_whirl.png")
const ICON_CORRUPTION: Texture2D = preload("res://Assets/HUD/icon_corruption_16x16.png")
const ICON_GOLD: Texture2D = preload("res://Assets/HUD/icon_gold_16x16.png")
const SHARD_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_shard_sheet_64x16.png")
const SOUL_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_soul_sheet_64x16.png")
const CORE_SHEET: Texture2D = preload("res://Assets/Pickups/unsevered_core_sheet_96x24.png")

## Ekrandaki kitap boyutu (480x270 viewport); kenar boşlukları basılı parşömen çerçevesine tam oturur.
const BOOK_SIZE: Vector2 = Vector2(456, 258)
const PAGE_MARGIN_X: int = 26
const PAGE_MARGIN_TOP: int = 26
const PAGE_MARGIN_BOTTOM: int = 32
const SPINE_GAP: int = 58

# Parşömen (#dad0b6) üstü mürekkep renk paleti
const INK: Color = Color(0.13, 0.10, 0.08)
const INK_SOFT: Color = Color(0.28, 0.23, 0.18)
const INK_FADED: Color = Color(0.46, 0.41, 0.34)
const WIZ_COL: Color = Color(0.07, 0.36, 0.44)
const OVERN_COL: Color = Color(0.60, 0.12, 0.14)
const GOLD_INK: Color = Color(0.52, 0.33, 0.05)
const SOUL_INK: Color = Color(0.30, 0.22, 0.54)
const ACTIVE_INK: Color = Color(0.08, 0.42, 0.33)

const PAGE_ICONS: Dictionary = {
	"soul_tether": [ICON_TETHER, Color.WHITE],
	"razor_chain": [ICON_TETHER, Color(1.0, 0.55, 0.5)],
	"hollow_husk": [ICON_HUSK, Color.WHITE],
	"tether_shatter": [ICON_TETHER, Color(1.0, 0.85, 0.45)],
	"blade_bound": [ICON_BLADE, Color.WHITE],
	"reaper_whirl": [ICON_WHIRL, Color.WHITE],
	"unsevered_resonance": [ICON_CORRUPTION, Color.WHITE],
}

enum Tab { SPELLS, BOND_TREE }

const TREE_META: Dictionary = {
	"searing_bond": [
		ICON_CORRUPTION,
		Color(1.0, 0.45, 0.35),
		"ROOT · ACTIVE BOND",
		"While Overn is unleashed, the soul strand linking him to the frozen Wizard burns every Hollow that touches or crosses it (1 dmg / 0.35s, 2 dmg in Overdrive).",
	],
	"echoing_sever": [
		ICON_TETHER,
		Color(0.55, 0.96, 1.0),
		"BRANCH · CHAIN FINALE",
		"Domino chain finales (3+ linked Hollows) deal +2 bonus damage and trigger a delayed second wider shockwave.",
	],
	"unbroken_vessel": [
		ICON_HUSK,
		Color(1.0, 0.88, 0.48),
		"BRANCH · FROZEN BODY",
		"Your frozen Wizard body takes 50% reduced damage and gains a 1.5s protective ward every time Overn rips out.",
	],
}

var player: Player
var is_open: bool = false

var _tab: Tab = Tab.SPELLS
var _selected_node: String = "searing_bond"

var _prev_btn: Button
var _next_btn: Button
var _wallet_box: HBoxContainer
var _page_footer_lbl: Label
var _spells_left_wrap: VBoxContainer
var _spells_right_wrap: VBoxContainer
var _left_box: VBoxContainer
var _right_box: VBoxContainer
var _tree_left_wrap: VBoxContainer
var _tree_right_wrap: VBoxContainer


static func make_pip_row(level: int, max_level: int = 5) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	for i: int in max_level:
		var pip: TextureRect = TextureRect.new()
		pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pip.custom_minimum_size = Vector2(7, 7)
		pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = PIPS_TEX
		var cell_idx: int = 0
		if i < level:
			cell_idx = 2 if i >= 3 else 1
		at.region = Rect2(float(cell_idx * 8), 0.0, 8.0, 8.0)
		pip.texture = at
		row.add_child(pip)
	return row


static func _sheet_icon(sheet: Texture2D, cell: Vector2, px: float) -> TextureRect:
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(Vector2.ZERO, cell)
	var icon: TextureRect = TextureRect.new()
	icon.texture = at
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


static func _tex_icon(tex: Texture2D, px: float) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.texture = tex
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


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
		player.gold_changed.connect(func(_total: int) -> void:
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
		elif is_open and (kev.keycode == KEY_LEFT or kev.keycode == KEY_A or kev.keycode == KEY_Q):
			_set_tab(Tab.SPELLS)
			get_viewport().set_input_as_handled()
		elif is_open and (kev.keycode == KEY_RIGHT or kev.keycode == KEY_D or kev.keycode == KEY_E):
			_set_tab(Tab.BOND_TREE)
			get_viewport().set_input_as_handled()


func _set_tab(t: Tab) -> void:
	if _tab == t:
		return
	_tab = t
	HorrorUI.play_ui_click(self, 1.05 if t == Tab.BOND_TREE else 0.95)
	refresh()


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


# ------------------------------------------------------------------ layout

func _build_layout() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.06, 0.80)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var book: NinePatchRect = NinePatchRect.new()
	book.texture = BOOK_TEX
	book.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	book.custom_minimum_size = BOOK_SIZE
	book.patch_margin_left = 14
	book.patch_margin_right = 14
	book.patch_margin_top = 12
	book.patch_margin_bottom = 16
	center.add_child(book)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", PAGE_MARGIN_X)
	margin.add_theme_constant_override("margin_right", PAGE_MARGIN_X)
	margin.add_theme_constant_override("margin_top", PAGE_MARGIN_TOP)
	margin.add_theme_constant_override("margin_bottom", PAGE_MARGIN_BOTTOM)
	book.add_child(margin)

	var pages: HBoxContainer = HBoxContainer.new()
	pages.add_theme_constant_override("separation", SPINE_GAP)
	margin.add_child(pages)

	# --- Sol sayfa (173x200 px, basılı sol parşömen çerçevesinin tam içinde)
	var left: VBoxContainer = _make_page_vbox(pages)

	_spells_left_wrap = VBoxContainer.new()
	_spells_left_wrap.add_theme_constant_override("separation", 3)
	_spells_left_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_spells_left_wrap)
	_left_box = _make_column(_spells_left_wrap, "THE OLD WIZARD", WIZ_COL)

	_tree_left_wrap = VBoxContainer.new()
	_tree_left_wrap.add_theme_constant_override("separation", 3)
	_tree_left_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree_left_wrap.visible = false
	left.add_child(_tree_left_wrap)

	# Sol sayfa alt bilgi şeridi (sağ sayfadaki cüzdan şeridiyle hizalı)
	var footer_card: PanelContainer = PanelContainer.new()
	footer_card.add_theme_stylebox_override("panel", _pouch_style())
	left.add_child(footer_card)
	_page_footer_lbl = _title_label("SPELLS  ·  1 / 2   [A/D] TURN", 8, INK_SOFT)
	_page_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_card.add_child(_page_footer_lbl)

	# --- Sağ sayfa (173x200 px, basılı sağ parşömen çerçevesinin tam içinde)
	var right: VBoxContainer = _make_page_vbox(pages)

	_spells_right_wrap = VBoxContainer.new()
	_spells_right_wrap.add_theme_constant_override("separation", 3)
	_spells_right_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_spells_right_wrap)
	_right_box = _make_column(_spells_right_wrap, "OVERN", OVERN_COL)

	_tree_right_wrap = VBoxContainer.new()
	_tree_right_wrap.add_theme_constant_override("separation", 3)
	_tree_right_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree_right_wrap.visible = false
	right.add_child(_tree_right_wrap)

	# Cüzdan şeridi (sağ sayfa altında, tüm para birimleri ikonlarıyla)
	var pouch_card: PanelContainer = PanelContainer.new()
	pouch_card.add_theme_stylebox_override("panel", _pouch_style())
	right.add_child(pouch_card)
	_wallet_box = HBoxContainer.new()
	_wallet_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_wallet_box.add_theme_constant_override("separation", 10)
	pouch_card.add_child(_wallet_box)

	# --- Sol & Sağ sayfa çevirme ok butonları
	_prev_btn = _make_arrow_button("<", func() -> void: _set_tab(Tab.SPELLS))
	_prev_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_prev_btn.offset_left = -4
	_prev_btn.offset_right = 16
	_prev_btn.offset_top = -18
	_prev_btn.offset_bottom = 18
	book.add_child(_prev_btn)

	_next_btn = _make_arrow_button(">", func() -> void: _set_tab(Tab.BOND_TREE))
	_next_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_next_btn.offset_left = -16
	_next_btn.offset_right = 4
	_next_btn.offset_top = -18
	_next_btn.offset_bottom = 18
	book.add_child(_next_btn)


func _make_page_vbox(parent: Control) -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_stretch_ratio = 1.0
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.clip_contents = true
	page.add_theme_constant_override("separation", 3)
	parent.add_child(page)
	return page


func _pouch_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.78, 0.65)
	sb.border_color = Color(0.50, 0.42, 0.30, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _make_arrow_button(glyph: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = glyph
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT_TITLE)
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(on_press)
	return b


func _style_arrow_button(b: Button, enabled: bool, alert: bool) -> void:
	b.disabled = not enabled
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	var fg: Color = Color(1.0, 0.90, 0.55) if alert else Color(0.95, 0.90, 0.76)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.40, 0.38, 0.45))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		if state == "disabled":
			sb.bg_color = Color(0.14, 0.16, 0.24, 0.55)
			sb.border_color = Color(0.32, 0.34, 0.42, 0.45)
		elif state == "hover":
			sb.bg_color = Color(0.28, 0.32, 0.46, 0.96)
			sb.border_color = Color(1.0, 0.86, 0.42)
		else:
			sb.bg_color = Color(0.22, 0.14, 0.18, 0.95) if alert else Color(0.16, 0.20, 0.30, 0.94)
			sb.border_color = Color(1.0, 0.72, 0.35) if alert else Color(0.76, 0.64, 0.36)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		b.add_theme_stylebox_override(state, sb)


func _make_column(page: VBoxContainer, heading: String, col: Color) -> VBoxContainer:
	var h_row: HBoxContainer = HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 4)
	page.add_child(h_row)
	var h: Label = _title_label(heading, 9, col)
	h_row.add_child(h)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(col.r, col.g, col.b, 0.48)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_row.add_child(rule)

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	page.add_child(list)
	return list


func _title_label(text: String, font_size: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT_TITLE)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _label(text: String, font_size: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## İkon + sayı dizilimiyle tam boyutlanan, tıklanabilir parşömen aksiyon butonu
func _make_icon_action_button(content_row: HBoxContainer, enabled: bool, accent: Color, on_press: Callable, tip: String = "") -> PanelContainer:
	var wrap: PanelContainer = PanelContainer.new()
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.mouse_filter = Control.MOUSE_FILTER_PASS

	var sb_normal: StyleBoxFlat = StyleBoxFlat.new()
	sb_normal.bg_color = Color(0.87, 0.80, 0.65) if enabled else Color(0.78, 0.74, 0.64)
	sb_normal.border_color = accent if enabled else Color(0.55, 0.50, 0.42, 0.75)
	sb_normal.set_border_width_all(1)
	sb_normal.set_corner_radius_all(2)
	sb_normal.content_margin_left = 4
	sb_normal.content_margin_right = 4
	sb_normal.content_margin_top = 1
	sb_normal.content_margin_bottom = 1

	var sb_hover: StyleBoxFlat = sb_normal.duplicate() as StyleBoxFlat
	sb_hover.bg_color = Color(0.96, 0.88, 0.64)
	sb_hover.border_color = accent.darkened(0.15)

	var sb_pressed: StyleBoxFlat = sb_normal.duplicate() as StyleBoxFlat
	sb_pressed.bg_color = Color(0.80, 0.72, 0.56)

	wrap.add_theme_stylebox_override("panel", sb_normal)

	content_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(content_row)

	var hit: Button = Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.disabled = not enabled
	hit.tooltip_text = tip
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(st, empty_sb)
	if enabled:
		hit.mouse_entered.connect(func() -> void: wrap.add_theme_stylebox_override("panel", sb_hover))
		hit.mouse_exited.connect(func() -> void: wrap.add_theme_stylebox_override("panel", sb_normal))
		hit.button_down.connect(func() -> void: wrap.add_theme_stylebox_override("panel", sb_pressed))
		hit.button_up.connect(func() -> void: wrap.add_theme_stylebox_override("panel", sb_hover if hit.is_hovered() else sb_normal))
		hit.pressed.connect(on_press)
	wrap.add_child(hit)
	return wrap


# ------------------------------------------------------------------ content

func _can_buy_any_tree_node(grim: GrimoireState) -> bool:
	for n: Dictionary in GrimoireState.TREE:
		if grim.can_buy_tree_node(String(n["id"]), player):
			return true
	return false


func refresh() -> void:
	if player == null or player.hollow_skills == null or player.hollow_skills.grimoire == null:
		return
	var grim: GrimoireState = player.hollow_skills.grimoire
	_rebuild_wallet()

	var tree_ready: bool = _can_buy_any_tree_node(grim)
	var show_spells: bool = _tab == Tab.SPELLS
	_style_arrow_button(_prev_btn, not show_spells, false)
	_style_arrow_button(_next_btn, show_spells, show_spells and tree_ready)
	_next_btn.tooltip_text = ""
	_prev_btn.tooltip_text = ""

	if _page_footer_lbl != null:
		_page_footer_lbl.text = "SPELLS  ·  1 / 2   [A/D]" if show_spells else "BOND TREE  ·  2 / 2   [A/D]"

	_spells_left_wrap.visible = show_spells
	_spells_right_wrap.visible = show_spells
	_tree_left_wrap.visible = not show_spells
	_tree_right_wrap.visible = not show_spells

	if show_spells:
		for c: Node in _left_box.get_children():
			c.queue_free()
		for c: Node in _right_box.get_children():
			c.queue_free()
		for p: Dictionary in GrimoireState.PAGES:
			var target_box: VBoxContainer = _left_box if String(p["side"]) == "wizard" else _right_box
			target_box.add_child(_build_page_card(p, grim))
	else:
		_rebuild_bond_tree(grim)


func _rebuild_wallet() -> void:
	for c: Node in _wallet_box.get_children():
		c.queue_free()
	_wallet_box.add_child(_wallet_entry(_tex_icon(ICON_GOLD, 10), player.gold, GOLD_INK))
	_wallet_box.add_child(_wallet_entry(_sheet_icon(SHARD_SHEET, Vector2(16, 16), 10), player.hollow_shards, WIZ_COL))
	_wallet_box.add_child(_wallet_entry(_sheet_icon(SOUL_SHEET, Vector2(16, 16), 10), player.hollow_souls, SOUL_INK))
	_wallet_box.add_child(_wallet_entry(_sheet_icon(CORE_SHEET, Vector2(24, 24), 11), player.core_charges, OVERN_COL))


func _wallet_entry(icon: TextureRect, amount: int, num_col: Color) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.add_child(icon)
	var n: Label = _title_label(str(amount), 8, num_col)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(n)
	return h


func _card_style(unlocked: bool, side_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.91, 0.87, 0.77) if unlocked else Color(0.81, 0.76, 0.66)
	sb.border_color = Color(side_col.r, side_col.g, side_col.b, 0.78) if unlocked else Color(0.54, 0.48, 0.40, 0.72)
	sb.set_border_width_all(1)
	sb.border_width_left = 2
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _build_page_card(page: Dictionary, grim: GrimoireState) -> PanelContainer:
	var pid: String = String(page["id"])
	var unlocked: bool = grim.is_unlocked(pid)
	var cost: int = int(page.get("cost", 0))
	var shard_cost: int = int(page.get("shard_cost", 0))
	var soul_cost: int = int(page.get("soul_cost", 0))
	var side_col: Color = WIZ_COL if String(page["side"]) == "wizard" else OVERN_COL

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style(unlocked, side_col))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	card.add_child(row)

	# Yetenek ikonu (22x22); kilitliyse soluk siluet
	var icon_def: Array = PAGE_ICONS.get(pid, [ICON_TETHER, Color.WHITE])
	var icon: TextureRect = TextureRect.new()
	icon.texture = icon_def[0]
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tint: Color = icon_def[1]
	icon.modulate = tint if unlocked else Color(0.26, 0.23, 0.20, 0.55)
	row.add_child(icon)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 3)
	v.add_child(top)

	var name_lbl: Label = _title_label(String(page["title"]), 8, INK if unlocked else INK_FADED)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	top.add_child(name_lbl)

	if unlocked:
		var key_text: String = String(page["key"])
		if key_text != "PASSIVE":
			var key_lbl: Label = _title_label(key_text, 7, side_col)
			key_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(key_lbl)
		if bool(page.get("upgradeable", false)):
			var pips: HBoxContainer = make_pip_row(grim.get_spell_level(pid), GrimoireState.MAX_SPELL_LEVEL)
			pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(pips)
		else:
			top.add_child(_title_label("PASSIVE", 7, ACTIVE_INK))
	else:
		top.add_child(_buy_button(pid, cost, shard_cost, soul_cost, grim))

	if unlocked:
		var desc: Label = Label.new()
		desc.text = String(page["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(96, 0)
		desc.add_theme_font_size_override("font_size", 6)
		desc.add_theme_constant_override("line_spacing", -2)
		desc.add_theme_color_override("font_color", INK_SOFT)
		v.add_child(desc)
	return card


## Fiyat butonu: harf (g/s/so) yerine doğrudan Altın, Shard ve Soul piksel logolarını gösterir.
func _buy_button(pid: String, cost: int, shard_cost: int, soul_cost: int, grim: GrimoireState) -> PanelContainer:
	var can_afford: bool = grim.can_buy_page(pid, player)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)

	var dim_tint: Color = Color.WHITE if can_afford else Color(0.65, 0.60, 0.55, 0.72)
	if cost > 0:
		var gi: TextureRect = _tex_icon(ICON_GOLD, 8)
		gi.modulate = dim_tint
		row.add_child(gi)
		row.add_child(_title_label(str(cost), 7, GOLD_INK if can_afford else INK_FADED))
	if shard_cost > 0:
		var si: TextureRect = _sheet_icon(SHARD_SHEET, Vector2(16, 16), 8)
		si.modulate = dim_tint
		row.add_child(si)
		row.add_child(_title_label(str(shard_cost), 7, WIZ_COL if can_afford else INK_FADED))
	if soul_cost > 0:
		var soi: TextureRect = _sheet_icon(SOUL_SHEET, Vector2(16, 16), 8)
		soi.modulate = dim_tint
		row.add_child(soi)
		row.add_child(_title_label(str(soul_cost), 7, SOUL_INK if can_afford else INK_FADED))

	return _make_icon_action_button(row, can_afford, GOLD_INK, func() -> void:
		if grim.try_buy_page(pid, player):
			HorrorUI.play_ui_click(self, 1.15)
			refresh(), "")


# ------------------------------------------------------------------ Bond Tree tab

func _rebuild_bond_tree(grim: GrimoireState) -> void:
	for c: Node in _tree_left_wrap.get_children():
		c.queue_free()
	for c: Node in _tree_right_wrap.get_children():
		c.queue_free()

	# --- Sol sayfa: 1 kök -> 2 dal görsel yetenek ağacı
	var left_col: VBoxContainer = _make_column(_tree_left_wrap, "BOND TREE", OVERN_COL)
	left_col.add_theme_constant_override("separation", 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_pad: Control = Control.new()
	top_pad.custom_minimum_size = Vector2(0, 6)
	left_col.add_child(top_pad)

	var root_center: CenterContainer = CenterContainer.new()
	left_col.add_child(root_center)
	var root_card: PanelContainer = _build_tree_node_card("searing_bond", grim, 114)
	root_center.add_child(root_card)

	var connector: _TreeConnector = _TreeConnector.new()
	connector.custom_minimum_size = Vector2(0, 20)
	connector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connector.root_owned = grim.has_tree_node("searing_bond")
	connector.left_owned = grim.has_tree_node("echoing_sever")
	connector.right_owned = grim.has_tree_node("unbroken_vessel")
	left_col.add_child(connector)

	var branch_row: HBoxContainer = HBoxContainer.new()
	branch_row.add_theme_constant_override("separation", 6)
	branch_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_child(branch_row)
	var left_card: PanelContainer = _build_tree_node_card("echoing_sever", grim, 0)
	var right_card: PanelContainer = _build_tree_node_card("unbroken_vessel", grim, 0)
	branch_row.add_child(left_card)
	branch_row.add_child(right_card)

	connector.root_node = root_card
	connector.left_node = left_card
	connector.right_node = right_card
	root_center.sort_children.connect(connector.queue_redraw)
	branch_row.sort_children.connect(connector.queue_redraw)

	var hint_pad: Control = Control.new()
	hint_pad.custom_minimum_size = Vector2(0, 6)
	left_col.add_child(hint_pad)
	var tip: Label = _label("Click a node to inspect or awaken.", 6, INK_FADED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(100, 0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_col.add_child(tip)

	# --- Sağ sayfa: seçili düğüm detayı + Core Forge
	var right_col: VBoxContainer = _make_column(_tree_right_wrap, "CORE FORGE", GOLD_INK)
	right_col.add_theme_constant_override("separation", 5)
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var node_data: Dictionary = grim.get_tree_node(_selected_node)
	if node_data.is_empty():
		_selected_node = "searing_bond"
		node_data = grim.get_tree_node(_selected_node)
	var state: String = grim.tree_node_state(_selected_node)
	var meta: Array = TREE_META.get(_selected_node, [ICON_CORRUPTION, Color.WHITE, "BOND NODE", String(node_data.get("desc", ""))])
	var tint: Color = meta[1]
	var cost: int = int(node_data.get("cores", 1))

	var detail_card: PanelContainer = PanelContainer.new()
	var border_col: Color = OVERN_COL if state == "owned" else (GOLD_INK if state == "available" else Color(0.55, 0.50, 0.42))
	detail_card.add_theme_stylebox_override("panel", _card_style(state != "locked", border_col))
	right_col.add_child(detail_card)

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 3)
	detail_card.add_child(dv)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	dv.add_child(head)

	var icon: TextureRect = TextureRect.new()
	icon.texture = meta[0]
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = tint if state != "locked" else Color(0.28, 0.25, 0.22, 0.6)
	head.add_child(icon)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.add_theme_constant_override("separation", 0)
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_v)
	var t_lbl: Label = _title_label(String(node_data["title"]), 9, INK if state != "locked" else INK_FADED)
	t_lbl.clip_text = true
	title_v.add_child(t_lbl)
	var tag_lbl: Label = _label(String(meta[2]), 6, OVERN_COL if state == "owned" else (WIZ_COL if state == "available" else INK_FADED))
	tag_lbl.clip_text = true
	title_v.add_child(tag_lbl)

	var full_desc: Label = _label(String(meta[3]), 6, INK_SOFT if state != "locked" else INK_FADED)
	full_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	full_desc.custom_minimum_size = Vector2(100, 0)
	full_desc.add_theme_constant_override("line_spacing", -2)
	dv.add_child(full_desc)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 5)
	dv.add_child(action_row)

	if state == "owned":
		action_row.add_child(_title_label("AWAKENED — ACTIVE", 8, ACTIVE_INK))
	elif state == "locked":
		var req_id: String = String(node_data.get("requires", ""))
		var req_title: String = String(grim.get_tree_node(req_id).get("title", req_id))
		var lock_lbl: Label = _label("Requires %s first" % req_title, 6, INK_FADED)
		lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lock_lbl.custom_minimum_size = Vector2(100, 0)
		action_row.add_child(lock_lbl)
	else:
		var can_buy: bool = grim.can_buy_tree_node(_selected_node, player)
		var btn_row: HBoxContainer = HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 3)
		btn_row.add_child(_title_label("AWAKEN", 8, OVERN_COL if can_buy else INK_FADED))
		var ci: TextureRect = _sheet_icon(CORE_SHEET, Vector2(24, 24), 10)
		ci.modulate = Color.WHITE if can_buy else Color(0.65, 0.60, 0.55, 0.72)
		btn_row.add_child(ci)
		btn_row.add_child(_title_label(str(cost), 8, OVERN_COL if can_buy else INK_FADED))
		var nid: String = _selected_node
		action_row.add_child(_make_icon_action_button(btn_row, can_buy, OVERN_COL, func() -> void:
			if grim.try_buy_tree_node(nid, player):
				HorrorUI.play_ui_click(self, 1.2)
				refresh()))
		if not can_buy:
			action_row.add_child(_label("Defeat Floor Boss", 6, INK_FADED))

	var core_info: PanelContainer = PanelContainer.new()
	core_info.add_theme_stylebox_override("panel", _card_style(false, Color(0.55, 0.50, 0.42)))
	right_col.add_child(core_info)
	var ci_v: VBoxContainer = VBoxContainer.new()
	ci_v.add_theme_constant_override("separation", 2)
	core_info.add_child(ci_v)
	var ci_row: HBoxContainer = HBoxContainer.new()
	ci_row.add_theme_constant_override("separation", 3)
	ci_v.add_child(ci_row)
	ci_row.add_child(_sheet_icon(CORE_SHEET, Vector2(24, 24), 11))
	ci_row.add_child(_title_label("AVAILABLE CORES: %d" % player.core_charges, 8, INK))
	var ci_desc: Label = _label("Only Floor Bosses drop Boss Cores. Spells cost Gold, Shards & Souls.", 6, INK_SOFT)
	ci_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ci_desc.custom_minimum_size = Vector2(100, 0)
	ci_desc.add_theme_constant_override("line_spacing", -2)
	ci_v.add_child(ci_desc)


func _build_tree_node_card(node_id: String, grim: GrimoireState, fixed_w: int) -> PanelContainer:
	var data: Dictionary = grim.get_tree_node(node_id)
	var state: String = grim.tree_node_state(node_id)
	var can_buy: bool = grim.can_buy_tree_node(node_id, player)
	var selected: bool = (_selected_node == node_id)
	var meta: Array = TREE_META.get(node_id, [ICON_CORRUPTION, Color.WHITE, "", ""])
	var tint: Color = meta[1]
	var cost: int = int(data.get("cores", 1))

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if state == "owned":
		sb.bg_color = Color(0.92, 0.87, 0.74)
		sb.border_color = OVERN_COL if selected else Color(0.08, 0.45, 0.36, 0.90)
	elif can_buy:
		sb.bg_color = Color(0.94, 0.88, 0.72) if selected else Color(0.90, 0.84, 0.70)
		sb.border_color = OVERN_COL if selected else GOLD_INK
	else:
		sb.bg_color = Color(0.84, 0.79, 0.69) if selected else Color(0.79, 0.75, 0.65)
		sb.border_color = INK if selected else Color(0.55, 0.50, 0.42, 0.75)
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3

	var card: PanelContainer = PanelContainer.new()
	if fixed_w > 0:
		card.custom_minimum_size = Vector2(fixed_w, 56)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	else:
		card.custom_minimum_size = Vector2(0, 56)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 1.0
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_selected_node = node_id
			HorrorUI.play_ui_click(self, 1.0)
			refresh())

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	var icon_wrap: CenterContainer = CenterContainer.new()
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon_wrap)
	var icon: TextureRect = TextureRect.new()
	icon.texture = meta[0]
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(18, 18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = tint if state != "locked" else Color(0.25, 0.22, 0.20, 0.55)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.add_child(icon)

	var name_lbl: Label = _title_label(String(data["title"]), 7, INK if state != "locked" else INK_FADED)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	v.add_child(name_lbl)

	if state == "owned":
		var ok: Label = _title_label("ACTIVE", 7, ACTIVE_INK)
		ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ok)
	elif can_buy:
		var qwrap: CenterContainer = CenterContainer.new()
		v.add_child(qwrap)
		var qrow: HBoxContainer = HBoxContainer.new()
		qrow.add_theme_constant_override("separation", 2)
		qrow.add_child(_title_label("AWAKEN", 7, OVERN_COL))
		qrow.add_child(_sheet_icon(CORE_SHEET, Vector2(24, 24), 9))
		qrow.add_child(_title_label(str(cost), 7, OVERN_COL))
		qwrap.add_child(_make_icon_action_button(qrow, true, OVERN_COL, func() -> void:
			_selected_node = node_id
			if grim.try_buy_tree_node(node_id, player):
				HorrorUI.play_ui_click(self, 1.2)
				refresh()))
	else:
		var st_wrap: CenterContainer = CenterContainer.new()
		st_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(st_wrap)
		if state == "locked":
			st_wrap.add_child(_title_label("LOCKED", 7, INK_FADED))
		else:
			var crow: HBoxContainer = HBoxContainer.new()
			crow.add_theme_constant_override("separation", 2)
			crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			crow.add_child(_sheet_icon(CORE_SHEET, Vector2(24, 24), 9))
			crow.add_child(_title_label(str(cost), 7, GOLD_INK))
			st_wrap.add_child(crow)

	return card


## 3 düğüm kartının merkezlerini birleştiren mürekkep/kızıl-camgöbeği ağaç bağlantı çizgileri
class _TreeConnector extends Control:
	var root_owned: bool = false
	var left_owned: bool = false
	var right_owned: bool = false
	var root_node: Control = null
	var left_node: Control = null
	var right_node: Control = null

	func _ready() -> void:
		call_deferred("queue_redraw")

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
			queue_redraw()

	func _card_center_x(c: Control, fallback: float) -> float:
		if c == null or not is_instance_valid(c):
			return fallback
		return roundf(c.global_position.x + c.size.x * 0.5 - global_position.x)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var cx: float = _card_center_x(root_node, roundf(w * 0.5))
		var lx: float = _card_center_x(left_node, roundf((w - 6.0) * 0.25))
		var rx: float = _card_center_x(right_node, roundf(w - (w - 6.0) * 0.25))
		var mid_y: float = roundf(h * 0.5)
		var dim_col: Color = Color(0.48, 0.42, 0.35, 0.75)
		var lit_root: Color = Color(0.62, 0.14, 0.16, 0.95) if root_owned else dim_col
		var lit_left: Color = Color(0.08, 0.44, 0.48, 0.95) if left_owned else (Color(0.55, 0.38, 0.12, 0.85) if root_owned else dim_col)
		var lit_right: Color = Color(0.58, 0.38, 0.08, 0.95) if right_owned else (Color(0.55, 0.38, 0.12, 0.85) if root_owned else dim_col)
		draw_line(Vector2(cx, 0.0), Vector2(cx, mid_y), lit_root, 2.0)
		draw_line(Vector2(lx, mid_y), Vector2(cx, mid_y), lit_left, 2.0)
		draw_line(Vector2(lx, mid_y), Vector2(lx, h), lit_left, 2.0)
		draw_line(Vector2(cx, mid_y), Vector2(rx, mid_y), lit_right, 2.0)
		draw_line(Vector2(rx, mid_y), Vector2(rx, h), lit_right, 2.0)
