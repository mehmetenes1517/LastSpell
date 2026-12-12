class_name CascadePopFx
extends Node2D
## Domino zincir patlaması efekti (pop-pop-pop-POP!).
## Normal halkalarda pvfx/combo-flash.png, 3+ zincirin son halkasında pvfx/frost-explosion.png oynatır!


static func spawn(parent: Node, world_pos: Vector2, finale: bool = false, mult: float = 1.0) -> Node2D:
	if parent == null:
		return null
	if finale:
		return PvfxBurst.spawn(
			parent,
			world_pos + Vector2(0, 8),
			PvfxBurst.TEX_FROST_EXPLOSION,
			Vector2(136, 104),
			Vector2(68, 80),
			25,
			40.0,
			0.55 * mult,
			Color(1.0, 0.98, 0.85, 0.96),
			0.0,
			28
		)
	return PvfxBurst.spawn(
		parent,
		world_pos,
		PvfxBurst.TEX_COMBO_FLASH,
		Vector2(48, 48),
		Vector2(24, 24),
		11,
		32.0,
		0.85 * mult,
		Color(0.82, 1.0, 1.0, 0.95),
		0.0,
		26
	)
