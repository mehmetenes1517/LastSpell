class_name TutorialStep
extends RefCounted
## Abstract base class for modular, self-contained tutorial stages (OOP).
## Each concrete step encapsulates its own sub-phases, timers, cues, and completion criteria.

var completed: bool = false


func get_progress_index() -> int:
	return 0


func enter(_arena: Node) -> void:
	completed = false


func tick(_arena: Node, _delta: float) -> void:
	pass


func tick_paused(_arena: Node, _delta: float) -> void:
	pass


func on_form_changed(_arena: Node, _new_form: Player.Form) -> void:
	pass


func on_betrayed(_arena: Node) -> void:
	pass


func exit(_arena: Node) -> void:
	pass
