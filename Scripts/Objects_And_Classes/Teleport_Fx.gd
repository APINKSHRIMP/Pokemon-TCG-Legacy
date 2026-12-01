class_name TeleportFx
extends RefCounted

## MEWTWO'S TELEPORT (2026-12-01), shared. First written inline for Mewtwo's exit in
## Windmill.gd: he flares white, then squeezes into a thin vertical line and is gone.
## The overworld TELEPORTING template (Abra, Kadabra, Ralts...) uses the same thing both
## ways: vanish() to leave, appear() -- the exact reverse -- to arrive.
##
## Both tween the node's own `modulate` and `scale`, so the node's scale must be its
## resting scale when they start (appear() takes the target scale from it). The tween is
## bound to the node, so freeing the node mid-effect just stops it.

const FLASH_TIME := 0.25       ## flare up to white (or fade back from it)
const SQUEEZE_TIME := 0.35     ## narrow to nothing (or widen back out)
const STRETCH := 1.6           ## how tall the line gets as it narrows
const FLASH_COLOUR := Color(4.0, 4.0, 4.0, 1.0)


## Flare white, squeeze to a line. Await `.finished` on the result; freeing the node is
## the caller's.
static func vanish(node: CanvasItem, flash: float = FLASH_TIME, squeeze: float = SQUEEZE_TIME) -> Tween:
	var base_scale: Vector2 = node.get("scale")
	var tween := node.create_tween()
	tween.tween_property(node, "modulate", FLASH_COLOUR, flash)
	tween.tween_property(node, "scale", Vector2(0.0, base_scale.y * STRETCH), squeeze) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	return tween


## The reverse: starts as a white line, widens out to the node's current scale, then
## the white drains back to its own colours.
static func appear(node: CanvasItem, flash: float = FLASH_TIME, squeeze: float = SQUEEZE_TIME) -> Tween:
	var base_scale: Vector2 = node.get("scale")
	var base_modulate := node.modulate
	node.set("scale", Vector2(0.0, base_scale.y * STRETCH))
	node.modulate = FLASH_COLOUR
	var tween := node.create_tween()
	tween.tween_property(node, "scale", base_scale, squeeze) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate", base_modulate, flash)
	return tween
