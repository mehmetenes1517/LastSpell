class_name RipoutBurstFx
extends Node2D
## Overn bedenden fırlarken (blood-nova) veya geri çekilirken (grapple-snap) patlayan piksel-art şok efekti.


static func spawn(parent: Node, world_pos: Vector2, yank: bool = false) -> Node2D:
	if parent == null:
		return null
	if yank:
		return PvfxBurst.spawn(
			parent,
			world_pos,
			PvfxBurst.TEX_GRAPPLE_SNAP,
			Vector2(54, 54),
			Vector2(27, 27),
			10,
			30.0,
			1.1,
			Color(0.9, 1.0, 1.0, 0.95),
			0.0,
			26
		)
	return PvfxBurst.spawn(
		parent,
		world_pos,
		PvfxBurst.TEX_BLOOD_NOVA,
		Vector2(96, 96),
		Vector2(48, 48),
		16,
		32.0,
		0.72,
		Color(1.0, 0.92, 0.92, 0.96),
		0.0,
		26
	)
