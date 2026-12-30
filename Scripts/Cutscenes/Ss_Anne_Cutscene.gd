class_name SsAnneCutscene
extends Cutscene
## THE SS ANNE COMES IN -- Celeste Harbour, the first time the player steps outside on day 3. The view goes down to the
## west dock: the ship slides in out of the open sea, sounds her horn, slows down and stops at the pier.

const SEEN_FLAG := "ss_anne_seen_arriving"
const DAY := 3
const SHIP := "TILE_MAPS/JETTY2/SSANNE"
## Far enough out that nothing of her is in the picture to begin with.
const FROM := Vector2(1560.0, 46.0)
const SAIL_TIME := 11.0
## The middle of the picture, from the ship's own corner.
const VIEW := Vector2(500.0, 130.0)
## So much smaller than usual, to get all of her in.
const VIEW_ZOOM := 0.6
const HORN := "res://Audio/SFX/Ship_Horn.ogg"
const FOAM := Color(0.93, 0.98, 1.0, 0.85)
const STEAM := Color(0.95, 0.95, 0.97, 0.5)
const FUNNELS := [Vector2(655.0, 0.0), Vector2(785.0, 0.0)]
const DOCKER := {"name": "Dock Sailor", "sprite": "Sailor", "colour": "dark_blue"}
const ASHORE := [
	"[!] There she is! The SS Anne, all the way from Vermilion!",
	"Ropes! Where are the ropes? ...Who's been using them as a washing line?!",
]


static func is_due(map: BaseMapScene) -> bool:
	return map.get_map_data_name() == "Celeste_Harbour" and GameState.get_date() == DAY and not MapManager.cutscene_active \
			and not GameState.has_flag(SEEN_FLAG)


static func start(map: BaseMapScene) -> void:
	var cs := SsAnneCutscene.new()
	cs.install(map)
	cs.run()


func run() -> void:
	GameState.set_flag(SEEN_FLAG)
	var ship := map.get_node(SHIP) as TextureRect
	var berth := ship.position
	var view: Camera2D = player.camera
	ship.position = berth + FROM
	await wait(0.4)
	await fade_out()
	var zoom := view.zoom
	allow_skip(func() -> void:
		ship.position = berth
		view.zoom = zoom)
	view.zoom = zoom * VIEW_ZOOM
	view.offset = (ship.get_parent() as Node2D).to_global(berth + VIEW) - player.global_position
	_sea_and_steam(ship)
	await fade_in(0.8)
	SoundManagerScript.play_sfx_from_path(HORN)
	var sail := ship.create_tween()
	sail.tween_property(ship, "position", berth, SAIL_TIME).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await wait(SAIL_TIME * 0.62)
	_everyone_looks(ship)
	for line: String in ASHORE:
		await say(DOCKER, line)
	close_box()
	if sail.is_running():
		await sail.finished
	await wait(0.6)
	await fade_out()
	view.offset = Vector2.ZERO
	view.zoom = zoom
	await fade_in()
	finish()


## Foam along her side and at the bow while she moves, and steam out of the funnels.
func _sea_and_steam(ship: TextureRect) -> void:
	var wash := _puffs(ship, FOAM, 90, 1.7)
	wash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wash.emission_rect_extents = Vector2(ship.size.x * 0.38, 2.0)
	wash.position = Vector2(ship.size.x * 0.56, ship.size.y * 0.93)
	wash.direction = Vector2(1.0, 0.25)
	wash.initial_velocity_min = 6.0
	wash.initial_velocity_max = 20.0
	var bow := _puffs(ship, FOAM, 40, 1.3)
	bow.position = Vector2(ship.size.x * 0.13, ship.size.y * 0.68)
	bow.direction = Vector2(1.0, 0.7)
	bow.initial_velocity_min = 10.0
	bow.initial_velocity_max = 26.0
	for at: Vector2 in FUNNELS:
		var steam := _puffs(ship, STEAM, 14, 2.6)
		steam.position = at / ship.scale
		steam.direction = Vector2(0.5, -1.0)
		steam.initial_velocity_min = 5.0
		steam.initial_velocity_max = 11.0
		steam.scale_amount_min = 3.0
		steam.scale_amount_max = 6.0
	var calm := create_tween()
	calm.tween_interval(SAIL_TIME * 0.75)
	calm.tween_callback(func() -> void:
		wash.emitting = false
		bow.emitting = false)


func _puffs(ship: TextureRect, colour: Color, amount: int, life: float) -> CPUParticles2D:
	var puffs := CPUParticles2D.new()
	puffs.amount = amount
	puffs.lifetime = life
	puffs.local_coords = false
	puffs.spread = 18.0
	puffs.gravity = Vector2.ZERO
	puffs.scale_amount_min = 1.0
	puffs.scale_amount_max = 2.6
	puffs.color = colour
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	puffs.color_ramp = fade
	ship.add_child(puffs)
	tree_exiting.connect(func() -> void:
		if is_instance_valid(puffs):
			puffs.queue_free())
	return puffs


## Whoever is on the pier turns round to her.
func _everyone_looks(ship: TextureRect) -> void:
	var middle := ship.global_position + ship.size * ship.scale * 0.5
	for who in MapManager._opponents_container.get_children():
		if who is Node2D and who.has_method("pause_and_face") and (who as Node2D).global_position.distance_to(middle) < 700.0:
			who.pause_and_face(middle)
			tree_exiting.connect(who.resume_movement)
