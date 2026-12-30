class_name PlaneLeavesCutscene
extends Cutscene
## The player gets on one of the League's planes and it takes off. Then `next` happens.

## The middle of the runway, and how much smaller than usual to get all of it in.
const VIEW := Vector2(752.0, 690.0)
const VIEW_ZOOM := 0.66


static func start(map: BaseMapScene, colour: String, next: Callable) -> void:
	var cs := PlaneLeavesCutscene.new()
	cs.install(map)
	cs.run(colour, next)


func run(colour: String, next: Callable) -> void:
	await fade_out()
	player.visible = false
	allow_skip()
	tree_exited.connect(next)
	look_at_runway(self)
	await fade_in()
	await map.take_off(colour)
	await fade_out()
	finish()


static func look_at_runway(scene: Cutscene) -> void:
	var view: Camera2D = scene.player.camera
	view.zoom *= VIEW_ZOOM
	view.limit_enabled = false
	view.offset = VIEW - scene.player.global_position
