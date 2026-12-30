class_name SsAnneCutscene
extends Cutscene
## THE SS ANNE COMES IN -- Celeste Harbour, the first time the player steps outside on day 3. The view goes down to the
## west dock: the ship comes slowly in out of the open sea while the people on the pier talk, sounds her horn and stops.

const SEEN_FLAG := "ss_anne_seen_arriving"
const DAY := 3
const SHIP := "TILE_MAPS/JETTY2/SSANNE"
## Her bow is just coming into the picture to begin with.
const FROM := Vector2(900.0, 40.0)
const SAIL_TIME := 34.0
## The middle of the picture, from the ship's own corner.
const VIEW := Vector2(500.0, 130.0)
## So much smaller than usual, to get all of her in.
const VIEW_ZOOM := 0.6
const HORN := "res://Audio/SFX/Ship_Horn.ogg"
const FOAM := Color(0.93, 0.98, 1.0, 0.85)
const STEAM := Color(0.86, 0.87, 0.9, 0.7)
const FUNNELS := [Vector2(655.0, 0.0), Vector2(785.0, 0.0)]
const DOCKER := {"name": "Dock Sailor", "sprite": "Sailor", "colour": "dark_blue"}
const MATE := {"name": "Deckhand", "sprite": "Sailor", "colour": "aqua"}
const TRAVELLER := {"name": "Woman With A Suitcase", "sprite": "NPC200", "colour": "light_pink"}
const ASHORE := [
	[DOCKER, "[!] There she is! The SS Anne! All the way from Vermilion!"],
	[DOCKER, "She only comes the once a year. 300 cabins, a swimming pool, and a captain who gets seasick."],
	[TRAVELLER, "She's coming in ever so slowly, isn't she?"],
	[DOCKER, "She's 40,000 tonnes. She's got to start stopping yesterday."],
	[MATE, "Last year she didn't start until lunch. That's why there's a new pier."],
	[TRAVELLER, "Is that smoke meant to be coming out of the top?"],
	[DOCKER, "That's the smoke that you want. It's when it comes out of the side."],
	[DOCKER, "Right! Ropes! Where are the ropes?"],
	[MATE, "They were here on Monday."],
	[DOCKER, "...Who's been using them as a WASHING LINE?!"],
	[MATE, "Well, nothing else would take the duvet."],
	[DOCKER, "Get it down, then! She's nearly here! And somebody wave! It's rude if nobody waves!"],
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
	sail.tween_property(ship, "position", berth, SAIL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_everyone_looks(ship)
	for line: Array in ASHORE:
		await say(line[0], line[1])
	close_box()
	if sail.is_running():
		await sail.finished
	SoundManagerScript.play_sfx_from_path(HORN)
	await wait(2.5)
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
		var steam := _puffs(ship, STEAM, 60, 5.5)
		steam.position = at / ship.scale
		steam.direction = Vector2(0.5, -1.0)
		steam.initial_velocity_min = 9.0
		steam.initial_velocity_max = 18.0
		steam.texture = _smoke_ring()
		steam.scale_amount_min = 0.7
		steam.scale_amount_max = 1.3
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.3))
		grow.add_point(Vector2(1.0, 1.0))
		steam.scale_amount_curve = grow
	var calm := create_tween()
	calm.tween_interval(SAIL_TIME * 0.75)
	calm.tween_callback(func() -> void:
		wash.emitting = false
		bow.emitting = false)


## A soft round puff.
func _smoke_ring() -> Texture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	var puff := GradientTexture2D.new()
	puff.gradient = fade
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.width = 40
	puff.height = 40
	return puff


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
