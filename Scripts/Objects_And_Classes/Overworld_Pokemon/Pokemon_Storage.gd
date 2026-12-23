class_name PokemonStorage
extends RefCounted
## THE UPLINK: Bill's storage for Pokémon that won't go in a Poké Ball, reached from the phone.
## progress[KEY] = the IDs inside. They keep their flags but leave PokemonHome.roster(), so hunger,
## tiredness, loneliness and affection all stand still until they come out.

const KEY := "uplink"
const FLAG := "uplink_unlocked"
const SLOTS := 3


static func stored() -> Array:
	return (GameState.progress.get(KEY, []) as Array).duplicate()


static func has_room() -> bool:
	return stored().size() < SLOTS


## Who can go in from here: your follower, and in the Harbour anybody living at home too.
static func candidates() -> Array:
	var out: Array = []
	if GameState.get_follower() != "":
		out.append(GameState.get_follower())
	if Travel.in_harbour():
		out.append_array(PokemonHome.home_pokemon())
	return out


static func deposit(id: String) -> void:
	PokemonAffection.credit_hours()
	PokemonCare.credit_hunger()
	var inside := stored()
	inside.append(id)
	GameState.progress[KEY] = inside
	var home := PokemonHome.home_pokemon()
	home.erase(id)
	PokemonHome.forget_place(id)
	GameState.set_home_pokemon(home)
	if GameState.get_follower() == id:
		GameState.clear_follower()
		FollowingPokemon.clear_from_map()
	elif PokemonHome.in_house(MapManager._map_scene_path):
		PokemonHome.refresh_house(FollowingPokemon._player().get_parent())


## Out it comes, on your heels. Whoever was following takes its place inside.
static func withdraw(id: String) -> void:
	var inside := stored()
	inside.erase(id)
	GameState.progress[KEY] = inside
	if GameState.get_follower() != "":
		deposit(GameState.get_follower())
	var now := PokemonAffection.now_hours()
	GameState.set_pokemon_flag_values(id, {"hunger_clock": now, "affection_clock": now, "pet_clock": now})
	FollowingPokemon.take_out(id)
