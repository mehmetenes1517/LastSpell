@tool
extends Area2D
## Editor-visible door trigger for village buildings.
## Set target_scene in the Inspector to connect a building to an interior scene,
## or leave it empty to show locked_message when interacted with.

signal door_entered(target_scene: String, spawn_at_house_door: bool)

@export var building_id: String = "house"
@export_file("*.tscn") var target_scene: String = "":
	set(value):
		target_scene = value
		queue_redraw()
@export var enter_on_touch: bool = false
@export var sets_house_spawn_at_door: bool = false
@export_multiline var locked_message: String = "Locked."

var _cooldown: float = 0.0
var _wait_up_release: bool = false


func _ready() -> void:
	queue_redraw()
	if Engine.is_editor_hint():
		return
	add_to_group("building_door")
	set_meta("building_id", building_id)
	collision_layer = 1
	collision_mask = 2 if enter_on_touch else 0
	body_entered.connect(_on_body_entered)


func start_cooldown(sec: float = 0.85, require_up_release: bool = false) -> void:
	_cooldown = maxf(_cooldown, sec)
	if require_up_release:
		_wait_up_release = true


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)
	if _wait_up_release:
		if not Input.is_action_pressed("move_up"):
			_wait_up_release = false
		return
	if enter_on_touch and target_scene != "" and _cooldown <= 0.0 and Input.is_action_just_pressed("move_up"):
		for body: Node2D in get_overlapping_bodies():
			if body != null and body.is_in_group("player"):
				door_entered.emit(target_scene, sets_house_spawn_at_door)
				return


func _on_body_entered(body: Node2D) -> void:
	if Engine.is_editor_hint() or not enter_on_touch or target_scene == "":
		return
	if _cooldown > 0.0 or _wait_up_release:
		return
	if body != null and body.is_in_group("player"):
		door_entered.emit(target_scene, sets_house_spawn_at_door)


func interact(p: Node) -> void:
	if Engine.is_editor_hint() or _cooldown > 0.0:
		return
	if target_scene != "":
		door_entered.emit(target_scene, sets_house_spawn_at_door)
		return
	if locked_message != "" and p != null:
		var hud_node: Node = get_tree().get_first_node_in_group("hud")
		if hud_node != null and hud_node.has_method("show_message"):
			hud_node.call("show_message", locked_message, 2.6)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var sz: Vector2 = Vector2(22.0, 14.0)
	var cs: CollisionShape2D = get_node_or_null("Collision") as CollisionShape2D
	if cs != null and cs.shape is RectangleShape2D:
		sz = (cs.shape as RectangleShape2D).size
	var fill: Color = Color(0.25, 0.9, 1.0, 0.25) if target_scene != "" else Color(1.0, 0.72, 0.25, 0.22)
	var line: Color = Color(0.4, 0.95, 1.0, 0.85) if target_scene != "" else Color(1.0, 0.8, 0.35, 0.85)
	var r: Rect2 = Rect2(-sz * 0.5, sz)
	draw_rect(r, fill, true)
	draw_rect(r, line, false, 1.0)
