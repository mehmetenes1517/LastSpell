class_name GrimoireUI
extends Control
## Hollow Grimoire spell book, opened with [TAB] (Assets/HUD/grimoire_panel_224x160.png).
## Flip between spreads with the left/right page arrows (or A/D, Left/Right):
## - Page 1 (SPELLS):    Left page = Old Wizard | Right page = Overn + Pouch.
## - Page 2 (BOND TREE): Left page = visual 3-node Bond Tree | Right page = Core Forge + Pouch.
## Both spreads sit strictly inside the printed parchment frames (175px per page).

const BOOK_TEX: Texture2D = preload("res://Assets/HUD/grimoire_panel_224x160.png")
const PIPS_TEX: Texture2D = preload("res://Assets/HUD/upgrade_pips_sheet_24x8.png")
const ICON_TETHER: Texture2D = preload("res://Assets/HUD/icon_skill_tether.png")
const ICON_HUSK: Texture2D = preload("res://Assets/HUD/icon_skill_husk.png")
const ICON_BLADE: Texture2D = preload("res://Assets/HUD/icon_skill_blade.png")
const ICON_WHIRL: Texture2D = preload("res://Assets/HUD/icon_skill_whirl.png")
const ICON_CORRUPTION: Texture2D = preload("res://Assets/HUD/icon_corruption_16x16.png")
const ICON_GOLD: Texture2D = preload("res://Assets/HUD/icon_gold_16x16.png")
const SHARD_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_shard_sheet_64x16.png")
const SOUL_SHEET: Texture2D = preload("res://Assets/Pickups/hollow_soul_sheet_64x16.png")
const CORE_SHEET: Texture2D = preload("res://Assets/Pickups/unsevered_core_sheet_96x24.png")

## Book on screen (viewport 480x270). Nine-patch keeps the cover corners crisp.
const BOOK_SIZE: Vector2 = Vector2(456, 258)
## Content inset from the book edge; SPINE_GAP keeps both pages clear of the binding.
const PAGE_MARGIN_X: int = 24
const PAGE_MARGIN_TOP: int = 28
const PAGE_MARGIN_BOTTOM: int = 24
const SPINE_GAP: int = 34

# Ink palette on parchment (#dad0b6)
const INK: Color = Color(0.13, 0.1, 0.08)
const INK_SOFT: Color = Color(0.3, 0.25, 0.2)
const INK_FADED: Color = Color(0.45, 0.4, 0.34)
const WIZ_COL: Color = Color(0.07, 0.36, 0.42)
const OVERN_COL: Color = Color(0.6, 0.12, 0.14)
const GOLD_INK: Color = Color(0.5, 0.33, 0.06)

## page id -> [icon, tint]; passives without their own art reuse a tinted skill icon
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

## tree node id -> [icon, tint, short_tag, detail_lines]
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
		# Cell 0: empty | Cell 1: gold (Lv 1-3) | Cell 2: cyan Hollow (Lv 4-5)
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
	dim.color = Color(0.03, 0.03, 0.06, 0.8)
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

	# --- Left page: aligned inside the printed left parchment frame (175px wide)
	var left_outer: MarginContainer = MarginContainer.new()
	left_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_outer.size_flags_stretch_ratio = 1.0
	left_outer.add_theme_constant_override("margin_left", 2)
	left_outer.add_theme_constant_override("margin_right", 10)
	pages.add_child(left_outer)

	var left: VBoxContainer = _make_page_vbox(left_outer)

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

	# --- Right page: aligned inside the printed right parchment frame (175px wide)
	var right_outer: MarginContainer = MarginContainer.new()
	right_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_outer.size_flags_stretch_ratio = 1.0
	right_outer.add_theme_constant_override("margin_left", 10)
	right_outer.add_theme_constant_override("margin_right", 2)
	pages.add_child(right_outer)

	var right: VBoxContainer = _make_page_vbox(right_outer)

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

	# Resource pouch strip: flush-aligned at the bottom of the right page, matching card edges
	var pouch_card: PanelContainer = PanelContainer.new()
	pouch_card.add_theme_stylebox_override("panel", _pouch_style())
	right.add_child(pouch_card)
	_wallet_box = HBoxContainer.new()
	_wallet_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_wallet_box.add_theme_constant_override("separation", 10)
	pouch_card.add_child(_wallet_box)

	# --- Left & Right page-turn arrow buttons anchored to the book's outer cover edges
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
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.clip_contents = true
	page.add_theme_constant_override("separation", 3)
	parent.add_child(page)
	return page


func _pouch_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.79, 0.67)
	sb.border_color = Color(0.52, 0.44, 0.32, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


func _make_arrow_button(glyph: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = glyph
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(on_press)
	return b


func _style_arrow_button(b: Button, enabled: bool, alert: bool) -> void:
	b.disabled = not enabled
	var fg: Color = Color(1.0, 0.9, 0.55) if alert else Color(0.95, 0.9, 0.76)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.4, 0.38, 0.45))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		if state == "disabled":
			sb.bg_color = Color(0.14, 0.16, 0.24, 0.55)
			sb.border_color = Color(0.32, 0.34, 0.42, 0.45)
		elif state == "hover":
			sb.bg_color = Color(0.28, 0.32, 0.46, 0.96)
			sb.border_color = Color(1.0, 0.86, 0.42)
		else:
			sb.bg_color = Color(0.22, 0.14, 0.18, 0.95) if alert else Color(0.16, 0.2, 0.3, 0.94)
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
	h_row.add_theme_constant_override("separation", 3)
	page.add_child(h_row)
	var h: Label = _label(heading, 7, col)
	h_row.add_child(h)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(col.r, col.g, col.b, 0.45)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_row.add_child(rule)

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	page.add_child(list)
	return list


func _label(text: String, font_size: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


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
	_next_btn.tooltip_text = "Bond Tree (%d Core ready)" % player.core_charges if (show_spells and tree_ready) else "Next Page"
	_prev_btn.tooltip_text = "Previous Page"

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
	_wallet_box.add_child(_wallet_entry(_sheet_icon(ICON_GOLD, Vector2(16, 16), 10), player.gold, GOLD_INK))
	_wallet_box.add_child(_wallet_entry(_sheet_icon(SHARD_SHEET, Vector2(16, 16), 10), player.hollow_shards, WIZ_COL))
	_wallet_box.add_child(_wallet_entry(_sheet_icon(SOUL_SHEET, Vector2(16, 16), 10), player.hollow_souls, Color(0.32, 0.24, 0.56)))
	_wallet_box.add_child(_wallet_entry(_sheet_icon(CORE_SHEET, Vector2(24, 24), 11), player.core_charges, OVERN_COL))


func _wallet_entry(icon: TextureRect, amount: int, num_col: Color) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.add_child(icon)
	var n: Label = _label(str(amount), 7, num_col)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(n)
	return h


func _card_style(unlocked: bool, side_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	# Opaque parchment tiles hide the book's printed dotted frame under the text
	sb.bg_color = Color(0.9, 0.86, 0.76) if unlocked else Color(0.8, 0.76, 0.66)
	sb.border_color = Color(side_col.r, side_col.g, side_col.b, 0.75) if unlocked else Color(0.55, 0.5, 0.42, 0.7)
	sb.set_border_width_all(1)
	sb.border_width_left = 2
	sb.set_corner_radius_all(1)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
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

	# Skill icon thumbnail (24x24 art shown at 1:1); locked = dim silhouette
	var icon_def: Array = PAGE_ICONS.get(pid, [ICON_TETHER, Color.WHITE])
	var icon: TextureRect = TextureRect.new()
	icon.texture = icon_def[0]
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var tint: Color = icon_def[1]
	icon.modulate = tint if unlocked else Color(0.25, 0.22, 0.2, 0.55)
	row.add_child(icon)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 3)
	v.add_child(top)

	var name_lbl: Label = _label(String(page["title"]), 7, INK if unlocked else INK_FADED)
	top.add_child(name_lbl)
	# Key binding (passives have no key; their status tag says PASSIVE instead)
	var key_text: String = String(page["key"])
	var key_lbl: Label = _label("" if key_text == "PASSIVE" else key_text, 6, side_col if unlocked else INK_FADED)
	key_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(key_lbl)

	if unlocked:
		if bool(page.get("upgradeable", false)):
			var pips: HBoxContainer = make_pip_row(grim.get_spell_level(pid), GrimoireState.MAX_SPELL_LEVEL)
			pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(pips)
		else:
			top.add_child(_label("PASSIVE", 6, Color(0.08, 0.42, 0.33)))
	else:
		top.add_child(_buy_button(pid, cost, shard_cost, soul_cost, grim))

	var desc: Label = Label.new()
	if unlocked:
		desc.text = String(page["desc"])
	else:
		desc.text = "Sealed. Awakens on Floor %d, or buy it now." % int(page["unlock_level"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(100, 0)
	desc.add_theme_font_size_override("font_size", 6)
	desc.add_theme_constant_override("line_spacing", -2)
	desc.add_theme_color_override("font_color", INK_SOFT if unlocked else INK_FADED)
	v.add_child(desc)
	return card


## Price tag: "18g 2s" (or "40g 6s 2so") in ink. Readable on parchment, greyed out when unaffordable.
func _buy_button(pid: String, cost: int, shard_cost: int, soul_cost: int, grim: GrimoireState) -> Button:
	var can_afford: bool = grim.can_buy_page(pid, player)
	var b: Button = Button.new()
	var parts: PackedStringArray = PackedStringArray()
	if cost > 0:
		parts.append("%dg" % cost)
	if shard_cost > 0:
		parts.append("%ds" % shard_cost)
	if soul_cost > 0:
		parts.append("%dso" % soul_cost)
	b.text = " ".join(parts)
	b.disabled = not can_afford
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 6)
	b.add_theme_color_override("font_color", GOLD_INK)
	b.add_theme_color_override("font_hover_color", Color(0.25, 0.15, 0.02))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.44, 0.38))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.96, 0.88, 0.62) if state == "hover" else (Color(0.86, 0.8, 0.66) if state != "disabled" else Color(0.78, 0.74, 0.64))
		sb.border_color = GOLD_INK if state != "disabled" else Color(0.55, 0.5, 0.42)
		sb.set_border_width_all(1)
		sb.content_margin_left = 3
		sb.content_margin_right = 3
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		b.add_theme_stylebox_override(state, sb)
	b.tooltip_text = "Not enough gold / shards / souls" if not can_afford else ""
	b.pressed.connect(func() -> void:
		if grim.try_buy_page(pid, player):
			refresh())
	return b


# ------------------------------------------------------------------ Bond Tree tab

func _rebuild_bond_tree(grim: GrimoireState) -> void:
	for c: Node in _tree_left_wrap.get_children():
		c.queue_free()
	for c: Node in _tree_right_wrap.get_children():
		c.queue_free()

	# --- Left page: 1 root -> 2 branches visual tree, strictly inside 187px page width
	var left_col: VBoxContainer = _make_column(_tree_left_wrap, "BOND TREE", OVERN_COL)
	left_col.add_theme_constant_override("separation", 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_pad: Control = Control.new()
	top_pad.custom_minimum_size = Vector2(0, 6)
	left_col.add_child(top_pad)

	var root_center: CenterContainer = CenterContainer.new()
	left_col.add_child(root_center)
	var root_card: PanelContainer = _build_tree_node_card("searing_bond", grim, 118)
	root_center.add_child(root_card)

	var connector: _TreeConnector = _TreeConnector.new()
	connector.custom_minimum_size = Vector2(0, 22)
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
	hint_pad.custom_minimum_size = Vector2(0, 8)
	left_col.add_child(hint_pad)
	var tip: Label = _label("Click a node to inspect or awaken.", 6, INK_FADED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(100, 0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_col.add_child(tip)

	# --- Right page: selected node details + Core Forge action, aligned to left page top
	var right_col: VBoxContainer = _make_column(_tree_right_wrap, "CORE FORGE", GOLD_INK)
	right_col.add_theme_constant_override("separation", 6)
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var r_top_pad: Control = Control.new()
	r_top_pad.custom_minimum_size = Vector2(0, 0)
	right_col.add_child(r_top_pad)

	var node_data: Dictionary = grim.get_tree_node(_selected_node)
	if node_data.is_empty():
		_selected_node = "searing_bond"
		node_data = grim.get_tree_node(_selected_node)
	var state: String = grim.tree_node_state(_selected_node)
	var meta: Array = TREE_META.get(_selected_node, [ICON_CORRUPTION, Color.WHITE, "BOND NODE", String(node_data.get("desc", ""))])
	var tint: Color = meta[1]
	var cost: int = int(node_data.get("cores", 1))

	var detail_card: PanelContainer = PanelContainer.new()
	var border_col: Color = OVERN_COL if state == "owned" else (GOLD_INK if state == "available" else Color(0.55, 0.5, 0.42))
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
	var t_lbl: Label = _label(String(node_data["title"]), 7, INK if state != "locked" else INK_FADED)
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
	action_row.add_theme_constant_override("separation", 4)
	dv.add_child(action_row)

	if state == "owned":
		action_row.add_child(_label("AWAKENED — ACTIVE", 6, Color(0.08, 0.42, 0.33)))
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
		var btn: Button = Button.new()
		btn.text = "AWAKEN (%d CORE)" % cost if cost == 1 else "AWAKEN (%d CORES)" % cost
		btn.disabled = not can_buy
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 6)
		btn.add_theme_color_override("font_color", OVERN_COL if can_buy else Color(0.5, 0.44, 0.38))
		btn.add_theme_color_override("font_hover_color", Color(0.35, 0.05, 0.08))
		btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.44, 0.38))
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			var sb: StyleBoxFlat = StyleBoxFlat.new()
			sb.bg_color = Color(0.96, 0.86, 0.68) if st == "hover" else (Color(0.9, 0.82, 0.68) if st != "disabled" else Color(0.78, 0.74, 0.64))
			sb.border_color = OVERN_COL if st != "disabled" else Color(0.55, 0.5, 0.42)
			sb.set_border_width_all(1)
			sb.content_margin_left = 4
			sb.content_margin_right = 4
			sb.content_margin_top = 1
			sb.content_margin_bottom = 1
			btn.add_theme_stylebox_override(st, sb)
		var nid: String = _selected_node
		btn.pressed.connect(func() -> void:
			if grim.try_buy_tree_node(nid, player):
				refresh())
		action_row.add_child(btn)
		if not can_buy:
			action_row.add_child(_label("Need %d Core" % cost, 6, INK_FADED))

	var core_info: PanelContainer = PanelContainer.new()
	core_info.add_theme_stylebox_override("panel", _card_style(false, Color(0.55, 0.5, 0.42)))
	right_col.add_child(core_info)
	var ci_v: VBoxContainer = VBoxContainer.new()
	ci_v.add_theme_constant_override("separation", 2)
	core_info.add_child(ci_v)
	var ci_row: HBoxContainer = HBoxContainer.new()
	ci_row.add_theme_constant_override("separation", 3)
	ci_v.add_child(ci_row)
	ci_row.add_child(_sheet_icon(CORE_SHEET, Vector2(24, 24), 11))
	ci_row.add_child(_label("Available Cores: %d" % player.core_charges, 7, INK))
	var ci_desc: Label = _label("Portal Wardens (Floors 1-4) and Bosses drop Cores. Merchant spells only cost Gold, Shards & Souls.", 6, INK_SOFT)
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

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if state == "owned":
		sb.bg_color = Color(0.92, 0.87, 0.74)
		sb.border_color = OVERN_COL if selected else Color(0.08, 0.45, 0.36, 0.9)
	elif can_buy:
		sb.bg_color = Color(0.94, 0.88, 0.72) if selected else Color(0.9, 0.84, 0.7)
		sb.border_color = OVERN_COL if selected else GOLD_INK
	else:
		sb.bg_color = Color(0.84, 0.79, 0.69) if selected else Color(0.79, 0.75, 0.65)
		sb.border_color = INK if selected else Color(0.55, 0.5, 0.42, 0.75)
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
		# Equal 50/50 branch columns inside the 187px left page
		card.custom_minimum_size = Vector2(0, 56)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 1.0
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_selected_node = node_id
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
	icon.modulate = tint if state != "locked" else Color(0.25, 0.22, 0.2, 0.55)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.add_child(icon)

	var name_lbl: Label = _label(String(data["title"]), 6, INK if state != "locked" else INK_FADED)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_lbl)

	if state == "owned":
		var ok: Label = _label("ACTIVE", 6, Color(0.08, 0.42, 0.33))
		ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ok)
	elif can_buy:
		var qwrap: CenterContainer = CenterContainer.new()
		v.add_child(qwrap)
		var qbtn: Button = Button.new()
		qbtn.text = "AWAKEN · 1C"
		qbtn.focus_mode = Control.FOCUS_NONE
		qbtn.add_theme_font_size_override("font_size", 6)
		qbtn.add_theme_color_override("font_color", OVERN_COL)
		qbtn.add_theme_color_override("font_hover_color", Color(0.35, 0.05, 0.08))
		for st: String in ["normal", "hover", "pressed"]:
			var qsb: StyleBoxFlat = StyleBoxFlat.new()
			qsb.bg_color = Color(0.98, 0.88, 0.66) if st == "hover" else Color(0.9, 0.82, 0.66)
			qsb.border_color = OVERN_COL
			qsb.set_border_width_all(1)
			qsb.content_margin_left = 3
			qsb.content_margin_right = 3
			qsb.content_margin_top = 0
			qsb.content_margin_bottom = 0
			qbtn.add_theme_stylebox_override(st, qsb)
		qbtn.pressed.connect(func() -> void:
			_selected_node = node_id
			if grim.try_buy_tree_node(node_id, player):
				refresh())
		qwrap.add_child(qbtn)
	else:
		var st_txt: String = "LOCKED" if state == "locked" else "1 CORE"
		var st_lbl: Label = _label(st_txt, 6, INK_FADED if state == "locked" else GOLD_INK)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(st_lbl)

	return card


## Draws the 1-to-2 ink/crimson-cyan tree connector snapped to the exact centers of the 3 node cards.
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
