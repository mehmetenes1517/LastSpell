@tool
extends Node2D
## Visual-only editor/runtime helper: starts AnimatedSprite2D playback when a generated room is
## opened in the Godot 2D Editor or instanced for preview. Contains NO gameplay or room-link logic.


func _ready() -> void:
	_play_all(self)


func _play_all(n: Node) -> void:
	if n is AnimatedSprite2D:
		var a := n as AnimatedSprite2D
		if a.sprite_frames != null and not a.is_playing():
			a.play(a.autoplay if a.autoplay != "" else "loop")
	for c in n.get_children():
		_play_all(c)
