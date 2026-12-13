class_name AimReticle
extends Control
## 360° fare nişanı için hafif piksel art nişangah.
## Büyücü modunda soluk camgöbeği (bağlanabilir düşmanın üstünde parlar), Overn modunda kızıl elmas.

var player: Player
var _t: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	visible = not get_tree().paused and player != null and is_instance_valid(player) and not player.is_dead and not player.peaceful_zone
	if visible:
		queue_redraw()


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
