class_name EvoItemPickup
extends CharacterBody2D
# A CharacterBody2D that never moves, like PokemonBedSpot: the player's InteractionArea
# never reports a StaticBody2D, and the collision exceptions stop it blocking the player.

## AN EVOLUTION ITEM LYING ON THE GROUND (2026-12-01). One per entry in
## NPC_and_Opponent_Data/Pokemon/Evo_Item_Pickups.json for this map, built by
## spawn_for_map() from MapManager.initialise(). It bobs gently over a little shadow and
## twinkles now and then so it reads as "something to pick up". Space while standing at
## it (Player_Object_Script, group TALK_GROUP) hands it over through
## MapManager.give_evo_item() -- the 3D spinning reveal -- and sets the story flag
## EvoItems.FOUND_FLAG_PREFIX + id, so it never comes back.

const GROUP := "evo_item_pickups"
## The group the player's InteractionArea treats as talkable (Player INTERACT_GROUPS).
const TALK_GROUP := "evo_item_pickups_talkable"

# ---- tweakables (WORLD px; the camera is 2.5x) -------------------------------
## The 32px icon drawn at half size: 16 world px = 40 on screen.
const ART_SCALE := 0.5
const BOB_PIXELS := 1.5
const BOB_PERIOD := 1.6
const BODY_SIZE := Vector2(16, 12)
const SHADOW_SIZE := Vector2(10, 3)
const SHADOW_COLOUR := Color(0, 0, 0, 0.25)
## A small white four-point star flashes on it every TWINKLE_MIN..MAX seconds.
const TWINKLE_MIN := 1.5
const TWINKLE_MAX := 4.0
const TWINKLE_TIME := 0.35
const TWINKLE_SIZE := 3.0
# -----------------------------------------------------------------------------

var pickup_id: String = ""
var item_id: String = ""
## FOOD (2026-12-01): set instead of item_id for a food lying on the ground ("food" in the json).
var food_name: String = ""
var count: int = 1

var _sprite: Sprite2D = null
var _time: float = 0.0
var _twinkle_in: float = 2.0
var _twinkle_t: float = -1.0
var _twinkle_at: Vector2 = Vector2.ZERO
var _taken: bool = false


## Builds every not-yet-collected pickup for `map_data` under `map_root`, drawn just under
## the Player node (the same place the bedroom's bed spots go).
static func spawn_for_map(map_root: Node, map_data: String) -> Array:
	var out: Array = []
	for old in map_root.get_tree().get_nodes_in_group(GROUP):
		old.queue_free()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(EvoItems.PICKUPS_PATH))
	if not (parsed is Dictionary):
		return out
	var player := map_root.get_node_or_null("Player")
	for entry in parsed.get(map_data, []):
		if not (entry is Dictionary):
			continue
		var id := str(entry.get("id", ""))
		var item := EvoItems.normalise(str(entry.get("item", "")))
		var food := str(entry.get("food", ""))
		var at = entry.get("at", [])
		if food != "" and not (food in PokemonPrefs.food_names()):
			food = ""
		if id == "" or (item == "" and food == "") or not (at is Array) or at.size() < 2:
			push_warning("EvoItemPickup: bad entry on %s: %s" % [map_data, entry])
			continue
		if GameState.has_flag(EvoItems.FOUND_FLAG_PREFIX + id):
			continue
		var needs := str(entry.get("requires", ""))
		if needs != "" and not GameState.has_flag(needs):
			continue
		var p := EvoItemPickup.new()
		p.pickup_id = id
		p.item_id = item
		p.food_name = food
		p.count = maxi(1, int(entry.get("count", 1)))
		p.name = "EvoItem_" + id
		p.position = Vector2(float(at[0]), float(at[1]))
		map_root.add_child(p)
		if player != null:
			map_root.move_child(p, player.get_index())
		out.append(p)
	return out


## A pickup that is not saved anywhere (the debug menu's "drop one here").
static func drop_test(map_root: Node, at: Vector2, item: String) -> EvoItemPickup:
	var p := EvoItemPickup.new()
	p.pickup_id = ""
	p.item_id = EvoItems.normalise(item)
	p.position = at
	map_root.add_child(p)
	var player := map_root.get_node_or_null("Player")
	if player != null:
		map_root.move_child(p, player.get_index())
	return p


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(TALK_GROUP)
	collision_layer = 4
	collision_mask = 0
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 0
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(ART_SCALE, ART_SCALE)
	var path := FollowingPokemon.food_art_path(food_name) if food_name != "" else EvoItems.art_path(item_id)
	if path != "" and ResourceLoader.exists(path):
		_sprite.texture = load(path)
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = BODY_SIZE
	shape.position = Vector2(0, -BODY_SIZE.y * 0.5)
	add_child(shape)
	var player := get_tree().get_first_node_in_group("player") as PhysicsBody2D
	if player != null:
		player.add_collision_exception_with(self)
		add_collision_exception_with(player)
	_time = randf() * BOB_PERIOD
	_twinkle_in = randf_range(0.3, TWINKLE_MAX)
	_place_sprite()


func _place_sprite() -> void:
	var half_h := 32.0 * ART_SCALE * 0.5
	var bob := sin(_time / BOB_PERIOD * TAU) * BOB_PIXELS
	_sprite.position = Vector2(0, -half_h - BOB_PIXELS - 1.0 + roundf(bob))


func _process(delta: float) -> void:
	_time += delta
	_place_sprite()
	if _twinkle_t >= 0.0:
		_twinkle_t += delta
		if _twinkle_t > TWINKLE_TIME:
			_twinkle_t = -1.0
	else:
		_twinkle_in -= delta
		if _twinkle_in <= 0.0:
			_twinkle_in = randf_range(TWINKLE_MIN, TWINKLE_MAX)
			_twinkle_t = 0.0
			_twinkle_at = _sprite.position + Vector2(randf_range(-5, 5), randf_range(-5, 5))
	queue_redraw()


func _draw() -> void:
	# The shadow stays on the ground while the item bobs.
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(Vector2(cos(a) * SHADOW_SIZE.x * 0.5, sin(a) * SHADOW_SIZE.y * 0.5 - 1.0))
	draw_colored_polygon(pts, SHADOW_COLOUR)
	if _twinkle_t >= 0.0:
		var k := sin(_twinkle_t / TWINKLE_TIME * PI)
		var r := TWINKLE_SIZE * k
		var c := Color(1, 1, 1, k)
		draw_line(_twinkle_at - Vector2(r, 0), _twinkle_at + Vector2(r, 0), c, 1.0)
		draw_line(_twinkle_at - Vector2(0, r), _twinkle_at + Vector2(0, r), c, 1.0)


## Is this something Space can talk to right now? (Player_Object_Script asks.)
func is_talkable() -> bool:
	return not _taken


## Space at it: the reveal, the flag, gone.
func interact() -> void:
	if _taken or MapManager.message_panel == null or MapManager.message_panel.visible:
		return
	_taken = true
	remove_from_group(TALK_GROUP)
	if pickup_id != "":
		GameState.set_flag(EvoItems.FOUND_FLAG_PREFIX + pickup_id)
	visible = false
	if food_name != "":
		MapManager.give_food(food_name, count, "You found %s!" % MapManager.food_phrase(food_name, count))
	else:
		MapManager.give_evo_item(item_id, count, "You found %s!" % EvoItems.phrase(item_id, count))
	queue_free()
