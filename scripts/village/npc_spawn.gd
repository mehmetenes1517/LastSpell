@tool
extends Marker2D
## Editor-visible NPC spawn point marker.
## Visible as a colored dot + facing arrow in the Godot 2D Editor; invisible in-game.

@export var npc_id: String = "villager":
	set(value):
		npc_id = value
		queue_redraw()
@export_enum("down", "up", "left", "right") var facing: String = "down":
	set(value):
		facing = value
		queue_redraw()
@export var patrol_route: String = ""


func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	add_to_group("npc_spawn")
	set_meta("npc_id", npc_id)
	set_meta("facing", facing)
	set_meta("patrol_route", patrol_route)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var dir: Vector2 = Vector2.DOWN
	if facing == "up":
		dir = Vector2.UP
	elif facing == "left":
		dir = Vector2.LEFT
	elif facing == "right":
		dir = Vector2.RIGHT
	draw_circle(Vector2.ZERO, 5.0, Color(0.32, 0.92, 0.55, 0.42))
	draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 16, Color(0.55, 1.0, 0.7, 0.92), 1.2)
	draw_line(Vector2.ZERO, dir * 10.0, Color(1.0, 0.92, 0.4, 0.95), 1.5)
