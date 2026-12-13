class_name AimReticle
extends Control
## 360° fare nişanı için hafif piksel art nişangah.
## Büyücü modunda soluk camgöbeği (bağlanabilir düşmanın üstünde parlar), Overn modunda kızıl elmas.

var player: Player
var _t: float = 0.0
var _window_focused: bool = true
var _mouse_inside: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window_focused = DisplayServer.window_is_focused()
	_sync_cursor_visibility()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_window_focused = true
			_sync_cursor_visibility()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_window_focused = false
			_sync_cursor_visibility()
		NOTIFICATION_WM_MOUSE_ENTER:
			_mouse_inside = true
			_sync_cursor_visibility()
		NOTIFICATION_WM_MOUSE_EXIT:
			_mouse_inside = false
			_sync_cursor_visibility()


func _process(delta: float) -> void:
	_t += delta
	_sync_cursor_visibility()
	if visible:
		queue_redraw()


func _has_ui_overlay_open() -> bool:
	var hud: HUD = get_parent() as HUD
	if hud == null:
		return false
	if hud.pause_menu_ui != null and hud.pause_menu_ui.is_open:
		return true
	if hud.grimoire_ui != null and hud.grimoire_ui.is_open:
		return true
	if hud.merchant_ui != null and hud.merchant_ui.is_open:
		return true
	if hud.dialogue_ui != null and hud.dialogue_ui.is_open:
		return true
	return false


func _is_hovering_button() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var hovered: Control = vp.gui_get_hovered_control()
	return hovered is BaseButton


func _sync_cursor_visibility() -> void:
	var tree: SceneTree = get_tree()
	var active_gameplay: bool = (
		tree != null
		and not tree.paused
		and player != null
		and is_instance_valid(player)
		and not player.is_dead
		and not player.peaceful_zone
		and not _has_ui_overlay_open()
	)
	var show_reticle: bool = active_gameplay and _window_focused and _mouse_inside and not _is_hovering_button()
	visible = show_reticle
	var want_mode: Input.MouseMode = Input.MOUSE_MODE_HIDDEN if show_reticle else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want_mode:
		Input.mouse_mode = want_mode


func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	var mp: Vector2 = get_local_mouse_position()
	var is_wiz: bool = player.form == Player.Form.WIZARD
	if is_wiz:
		var locked: bool = _hovering_tetherable()
		var r: float = (6.0 + sin(_t * 10.0) * 1.0) if locked else 4.0
		var col: Color = Color(0.65, 1.0, 0.96, 0.95) if locked else Color(0.55, 0.9, 0.9, 0.7)
		draw_arc(mp, r, 0.0, TAU, 16, col, 1.2 if locked else 1.0)
		draw_rect(Rect2(mp - Vector2(1, 1), Vector2(2, 2)), Color(0.95, 1.0, 1.0, 0.95))
	else:
		# Overn kızıl elmas nişangah
		var d: float = 5.0
		var col: Color = Color(1.0, 0.32, 0.28, 0.9)
		var pts: PackedVector2Array = PackedVector2Array([
			mp + Vector2(0, -d), mp + Vector2(d, 0), mp + Vector2(0, d), mp + Vector2(-d, 0), mp + Vector2(0, -d)
		])
		draw_polyline(pts, col, 1.2)
		draw_rect(Rect2(mp - Vector2(1, 1), Vector2(2, 2)), Color(1.0, 0.85, 0.75, 0.95))


func _hovering_tetherable() -> bool:
	if player.hollow_skills == null or player.hollow_skills.soul_tether == null:
		return false
	var st: SoulTetherSkill = player.hollow_skills.soul_tether
	var m_world: Vector2 = player.get_global_mouse_position()
	var origin: Vector2 = player.global_position + Vector2(0, -10)
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e) or e == st.anchor_a or e == st.anchor_b:
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		if not st.is_in_same_room(player.global_position, e.global_position):
			continue
		var ap: Vector2 = e.get_tether_anchor_pos() if e.has_method("get_tether_anchor_pos") else e.global_position + Vector2(0, -10)
		if origin.distance_to(ap) <= st.cast_range and m_world.distance_to(ap) <= st.cursor_snap_radius:
			return true
	return false
