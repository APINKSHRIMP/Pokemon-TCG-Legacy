class_name GuestBed
extends Node2D
## A bed that isn't the player's own: the hotel room in Port Silver, the lodge on Southern
## Island, the bunk room in Goldridge, the EX League's hotel and Holon's guest house. The map needs a Marker2D called Bed in the middle of it, and one called Pokemon_Bed when
## it has somewhere for the follower.

const BED_MARKER := "Bed"
const POKEMON_BED_MARKER := "Pokemon_Bed"
const ROOMS := {
	"Port_Silver_Hotel_Room": {"price": 0},
	"Southern_Island_Lodge": {"price": 50},
	"Goldridge_Inn_Room": {"price": 0},
	ExLeague.HOTEL_ROOM: {"price": 0},
	"Holon_Guest_House": {"price": 0},
}
const REACH := 24.0
const WALK_AWAY := 34.0
const FADE_TIME := 1.6
const RENT_TEXT := "The room is $%d for the night. Sleep here until morning?"
const NO_MONEY_TEXT := "The room is $%d for the night. I can't afford that right now."
const NO_BED_TEXT := "%s has no bed here, so it'll leave while I sleep.\n%s"

var _map: BaseMapScene = null
var _player: Node2D = null
var _price := 0
var _asked := true
var _asleep := false


static func add_to(map: BaseMapScene) -> void:
	var room: Dictionary = ROOMS.get(map.get_map_data_name(), {})
	var spot := map.get_node_or_null(BED_MARKER) as Node2D
	if room.is_empty() or spot == null:
		return
	var bed := GuestBed.new()
	bed._map = map
	bed._player = map._player
	bed._price = room["price"]
	map.add_child(bed)
	bed.global_position = spot.global_position


func _process(_delta: float) -> void:
	if _asleep or MapManager.cutscene_active:
		return
	var away := _player.global_position.distance_to(global_position)
	if away > WALK_AWAY:
		_asked = false
	elif away < REACH and not _asked and _player.can_move and not MapManager.message_panel.visible:
		_asked = true
		_ask()


func _ask() -> void:
	if not GameState.is_night_time():
		MapManager.show_player_thought(NightRest.TOO_EARLY_TEXT.get(GameState.get_time(), NightRest.TOO_EARLY_TEXT["Evening"]))
		return
	if GameState.get_cash() < _price:
		MapManager.show_player_thought(NO_MONEY_TEXT % _price)
		return
	var prompt := RENT_TEXT % _price if _price > 0 else GameState.sleep_prompt_text()
	var follower := GameState.get_follower()
	var leaves := follower != "" and _map.get_node_or_null(POKEMON_BED_MARKER) == null \
			and not PokemonHome.sleeps_on_player_bed(follower)
	MapManager.player_speaking = true
	MapManager.show_interactable_confirm(NO_BED_TEXT % [PokemonHome.name_of(follower), prompt] if leaves else prompt,
			_sleep.bind(leaves))


func _sleep(follower_leaves: bool) -> void:
	_asleep = true
	MapManager.cutscene_active = true
	_player.lock_movement()
	GameState.going_to_bed = true
	if _price > 0:
		GameState.add_cash(-_price)
	var follower := get_tree().get_first_node_in_group(PokemonFollower.GROUP) as PokemonFollower
	if follower_leaves:
		PokemonHome.release(GameState.get_follower())
		if follower != null:
			follower.despawn()
	NightRest.settle()
	NightRest.play_bedtime_tune()
	for light in _map.find_children("*", "PointLight2D", true, false):
		(light as PointLight2D).visible = false
	if follower != null and not follower_leaves and _map.has_node(POKEMON_BED_MARKER):
		follower.set_physics_process(false)
		var bed_spot: Vector2 = (_map.get_node(POKEMON_BED_MARKER) as Node2D).global_position
		follower.face_vector(bed_spot - follower.global_position)
		follower.create_tween().tween_property(follower, "global_position", bed_spot, FADE_TIME * 0.6)
	var stood_at: Vector2 = _player.position
	var climb := create_tween()
	climb.tween_property(_player, "global_position", global_position, 0.35)
	climb.tween_callback(_player.set_direction.bind("down"))
	climb.tween_interval(0.5)
	climb.tween_property(_map, "modulate", Color.BLACK, FADE_TIME)
	await climb.finished
	NightRest.pass_night(_map.get_scene_path(), stood_at)
	SilverStory.slept()
	await _map.show_next_morning(_map._ui_layer)
	MapManager.cutscene_active = false
	SceneCache.change_scene(_map.get_scene_path())
