@tool
extends EditorPlugin

const ForgeDock := preload("res://addons/room_forge/forge_dock.gd")

var _dock: Control


func _enter_tree() -> void:
	_dock = ForgeDock.new()
	_dock.name = "Room Forge"
	add_control_to_dock(EditorPlugin.DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
