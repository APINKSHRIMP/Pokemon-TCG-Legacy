extends Node

# ============================================================
# SCENE CACHE - Autoload Singleton
#
# Preloads all map PackedScene resources during the splash screen
# so that subsequent scene transitions skip disk I/O.
#
# Also owns the TEXTURE CACHE (card art + menu art, see that section below), the
# pause-menu PREDICTION that fills it, and the FRAME BUDGET every progressive
# grid build uses.
#
# Usage:
#   SceneCache.preload_all_async()      # kick off threaded loading
#   SceneCache.is_all_loaded()          # true when every scene is ready
#   SceneCache.change_scene(path)       # uses cached PackedScene if available,
#                                       # falls back to change_scene_to_file
# ============================================================

# Every scene path that should be preloaded.
const SCENES_TO_PRELOAD: Array = [
	# First-boot setup
	"res://Scenes/Intro_And_Animation_Scenes/First_Boot_Setup_Scene.tscn",
	# Map scenes
	"res://Scenes/Map_Scenes/Celeste_Harbour.tscn",
	"res://Scenes/Map_Scenes/Verdant_Forest.tscn",
	"res://Scenes/Map_Scenes/Card_Mart.tscn",
	"res://Scenes/Map_Scenes/Rocket_Mart.tscn",
	"res://Scenes/Map_Scenes/Fish_Shop.tscn",
	"res://Scenes/Map_Scenes/Fish_Shop_Downstairs.tscn",
	"res://Scenes/Map_Scenes/Player_House_Downstairs.tscn",
	"res://Scenes/Map_Scenes/Player_House_Upstairs.tscn",
	"res://Scenes/Map_Scenes/Ellie_House_Downstairs.tscn",
	"res://Scenes/Map_Scenes/Ellie_House_Upstairs.tscn",
	"res://Scenes/Map_Scenes/Alexander_House_Downstairs.tscn",
	"res://Scenes/Map_Scenes/Alexander_House_Upstairs.tscn",
	"res://Scenes/Map_Scenes/Windmill.tscn",
	"res://Scenes/Map_Scenes/Gym_Plaza.tscn",
	"res://Scenes/Map_Scenes/Gym_Challenge_Reception.tscn",
	"res://Scenes/Map_Scenes/Gym_Challenge_Hall.tscn",
	"res://Scenes/Map_Scenes/TownHall.tscn",
	"res://Scenes/Map_Scenes/TownHall_Upstairs.tscn",
	"res://Scenes/Map_Scenes/TrainStation.tscn",
	"res://Scenes/Map_Scenes/Hotel.tscn",
	"res://Scenes/Map_Scenes/Cafe.tscn",
	"res://Scenes/Map_Scenes/DeepOceanFishing.tscn",
	"res://Scenes/Map_Scenes/ColdWaterFishing.tscn",
	"res://Scenes/Map_Scenes/EX_Camp.tscn",
	"res://Scenes/Map_Scenes/EX_Camp_Aqua_Tent.tscn",
	"res://Scenes/Map_Scenes/EX_Camp_Magma_Tent.tscn",
	"res://Scenes/Map_Scenes/EX_Card_Shop.tscn",
	"res://Scenes/Map_Scenes/EX_City.tscn",
	"res://Scenes/Map_Scenes/EX_City_Restaurant.tscn",
	"res://Scenes/Map_Scenes/EX_City_Theatre.tscn",
	"res://Scenes/Map_Scenes/EX_Desert.tscn",
	"res://Scenes/Map_Scenes/EX_Space.tscn",
	"res://Scenes/Map_Scenes/EX_Space_Centre.tscn",
	"res://Scenes/Map_Scenes/EX_Tomb_Ice.tscn",
	"res://Scenes/Map_Scenes/EX_Tomb_Rock.tscn",
	"res://Scenes/Map_Scenes/EX_Tomb_Steel.tscn",
	"res://Scenes/Map_Scenes/EX_Elite_Drake.tscn",
	"res://Scenes/Map_Scenes/EX_Elite_Final.tscn",
	"res://Scenes/Map_Scenes/EX_Elite_Glacia.tscn",
	"res://Scenes/Map_Scenes/EX_Elite_Hall.tscn",
	"res://Scenes/Map_Scenes/EX_Elite_Phoebe.tscn",
	"res://Scenes/Map_Scenes/EX_Elite_Sidney.tscn",
	"res://Scenes/Map_Scenes/EX_Hotel.tscn",
	"res://Scenes/Map_Scenes/EX_Hotel_Room.tscn",
	"res://Scenes/Map_Scenes/EX_Hub.tscn",
	"res://Scenes/Map_Scenes/EX_Airfield.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Aquarium.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Aquarium_Tunnel.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Arena.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Card_Shop.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Harbour.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Inn.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Inn_Room.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Mine.tscn",
	"res://Scenes/Map_Scenes/Goldridge_Ridge.tscn",
	"res://Scenes/Map_Scenes/Holon_Card_Shop.tscn",
	"res://Scenes/Map_Scenes/Holon_Crystal_Cave.tscn",
	"res://Scenes/Map_Scenes/Holon_Crystal_Island.tscn",
	"res://Scenes/Map_Scenes/Holon_Guest_House.tscn",
	"res://Scenes/Map_Scenes/Holon_Lab.tscn",
	"res://Scenes/Map_Scenes/Holon_Lake.tscn",
	"res://Scenes/Map_Scenes/Holon_Mirage_Forest.tscn",
	"res://Scenes/Map_Scenes/Holon_Village.tscn",
	"res://Scenes/Map_Scenes/Neo_Tournament_Hall.tscn",
	"res://Scenes/Map_Scenes/Neo_Tournament_Reception.tscn",
	"res://Scenes/Map_Scenes/Port_Silver.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Card_Mart.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Flats.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Food_Hall.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Gift_Shop.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Hotel.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Hotel_Corridor.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Hotel_Room.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Hotel_Room_Alexander.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Hotel_Room_Olly_Ellie.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Lake.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Mirror_Room.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Restaurant.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Station.tscn",
	"res://Scenes/Map_Scenes/Port_Silver_Town_Hall.tscn",
	"res://Scenes/Map_Scenes/Southern_Island.tscn",
	"res://Scenes/Map_Scenes/Southern_Island_Bait_Hut.tscn",
	"res://Scenes/Map_Scenes/Southern_Island_Card_Hut.tscn",
	"res://Scenes/Map_Scenes/Southern_Island_Gift_Hut.tscn",
	"res://Scenes/Map_Scenes/Southern_Island_Lodge.tscn",
	"res://Scenes/Map_Scenes/Train_Interior.tscn",
	# Menu scenes
	"res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Deck_Build_And_Card_View_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Costume_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Info_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Field_Guide_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Sleeves_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Options_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Coin_Case_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Pack_Purchase.tscn",
	"res://Scenes/Main_Menu_Scenes/Coin_Shop.tscn",
	"res://Scenes/Main_Menu_Scenes/Holo_Rare_Shop.tscn",
	"res://Scenes/Main_Menu_Scenes/Bulk_Sell_Shop.tscn",
	"res://Scenes/Main_Menu_Scenes/Cosmetic_Shop.tscn",
	"res://Scenes/Main_Menu_Scenes/Bag_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Medals_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Credits_Scene.tscn",
	"res://Scenes/Main_Menu_Scenes/Theme_Deck_Battle.tscn",
	# Battle scenes
	"res://Scenes/Main_Match_Gameplay_Scenes/Main_Match_Core_GamePlay_Scene.tscn",
	"res://Scenes/Main_Match_Gameplay_Scenes/Match_End_Outro_Scene.tscn",
	"res://Scenes/Main_Match_Gameplay_Scenes/Best_Of_3_Transition.tscn",
]

var _cache: Dictionary = {}            # path -> PackedScene
var _pending: Array = []               # paths still loading
var _waiting: Array = []
var _started: bool = false
var _preload_start_usec: int = 0

const PRELOAD_IN_FLIGHT := 1


# Kicks off threaded loading of every scene in SCENES_TO_PRELOAD.
func preload_all_async() -> void:
	if _started:
		return
	_started = true
	# The owned cards' images follow once the scenes are in (see _process), so they
	# never slow the splash down.
	_owned_prewarm_wanted = true
	_preload_start_usec = Time.get_ticks_usec()
	for path in SCENES_TO_PRELOAD:
		if not _cache.has(path):
			_waiting.append(path)
	_start_waiting()


func _start_waiting() -> void:
	while _pending.size() < PRELOAD_IN_FLIGHT and not _waiting.is_empty():
		var path: String = _waiting.pop_front()
		if _cache.has(path):
			continue
		if not threads_ok():
			var packed := load(path)
			if packed is PackedScene:
				_cache[path] = packed
			continue
		var err := ResourceLoader.load_threaded_request(path)
		if err != OK:
			push_warning("SceneCache: failed to start threaded load: " + path)
			continue
		_pending.append(path)
	if _started and _pending.is_empty() and _waiting.is_empty() and _preload_start_usec != 0:
		_preload_start_usec = 0


# Returns true when every requested scene has finished loading.
func is_all_loaded() -> bool:
	_drain_completed()
	return _started and _pending.is_empty() and _waiting.is_empty()


# Returns a cached PackedScene, or null if not cached.
func get_packed_scene(path: String) -> PackedScene:
	_drain_completed()
	return _cache.get(path, null)


# Switch to the given scene using a cached PackedScene if available.
func change_scene(path: String) -> int:
	_drain_completed()
	var packed: PackedScene = _cache.get(path, null)
	if packed != null:
		return get_tree().change_scene_to_packed(packed)
	# Cache miss — load synchronously now and remember for next time.
	var loaded := load(path)
	if loaded is PackedScene:
		_cache[path] = loaded
		return get_tree().change_scene_to_packed(loaded)
	return get_tree().change_scene_to_file(path)


# Move any completed threaded loads from _pending into _cache.
func _drain_completed() -> void:
	if _pending.is_empty():
		_start_waiting()
		return
	var still_pending: Array = []
	for path in _pending:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				var res := ResourceLoader.load_threaded_get(path)
				if res is PackedScene:
					_cache[path] = res
				else:
					push_warning("SceneCache: loaded resource is not a PackedScene: " + path)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("SceneCache: threaded load failed: " + path)
			_:
				still_pending.append(path)
	_pending = still_pending
	_start_waiting()


# ============================================================
# TEXTURE CACHE (card art + menu art)
#
# Loading a whole set's card images on the main thread stalls the deck builder, so they
# load in the background and stay in memory.
#
# Pools, each capped and dropping its least recently used entry. A card image is ~2 MB of
# video memory, so all ~1,600 would be over 3 GB - hence the cap rather than "cache everything".
#
# ============================================================

## Lower it if a low-end GPU runs short.
const CARD_CACHE_MAX := 300
const MENU_CACHE_MAX := 600
const COIN_CACHE_MAX := 450
const COSTUME_CACHE_MAX := 450
const SLEEVE_CACHE_MAX := 200

## Replaced one-item-per-frame, which made a 160-item grid take ~2.7 s even with
## every image in memory.
const GRID_BUILD_BUDGET_MS := 10

# The current save slot's folder — it moves when the player picks another slot.
var OWNED_CARDS_FOLDER: String:
	get: return GameState.OWNED_CARDS_FOLDER
const CARD_LIBRARY_DIR := "res://Image_Assets/Card_Image_Library/"
const COIN_FOLDER := "res://Image_Assets/Coins/"
const COSTUME_FOLDER := "res://Image_Assets/Character_Sprites/In_Battle_Sprites/"
const SLEEVE_FOLDER := "res://Image_Assets/Sleeves/"

var _pools: Dictionary = {"card": {}, "menu": {}, "coin": {}, "costume": {}, "sleeve": {}}   # pool -> {path -> Texture2D}, oldest-used first
const _POOL_MAX := {"card": CARD_CACHE_MAX, "menu": MENU_CACHE_MAX,
		"coin": COIN_CACHE_MAX, "costume": COSTUME_CACHE_MAX, "sleeve": SLEEVE_CACHE_MAX}
var _tex_pending: Dictionary = {}                              # path -> pool, threaded loads in flight
var _prewarm_queue: Array = []                                 # [path, pool] waiting to be started, oldest first
var _queued: Dictionary = {}                                   # path -> true, mirror of _prewarm_queue

const PREWARM_QUEUE_BUDGET_MS := 2
var _owned_prewarm_wanted: bool = false
var _budget_start_usec: int = 0


## The image path for a card id ("base1-4").
static func card_image_path(card_id: String) -> String:
	var card_set := card_id.split("-")[0]
	return CARD_LIBRARY_DIR + card_set + "/Large/" + AssetLookup.card_image_name(card_id) + ".webp"


## A card image, from memory when it has been loaded before.
func card_texture(path: String) -> Texture2D:
	return cached_texture(path, "card")


func prewarm_card_textures(paths: Array, now: bool = false) -> void:
	prewarm_textures(paths, "card", now)


## The texture at `path`, from `pool` when it has been loaded before. A path still
## loading in the background is waited on (it is already part-way done); anything
## else loads now and is kept. Returns null when the file does not exist.
func cached_texture(path: String, pool: String = "menu") -> Texture2D:
	var store: Dictionary = _pools[pool]
	var tex: Texture2D = store.get(path, null)
	if tex != null:
		# Re-insert so it counts as the most recently used.
		store.erase(path)
		store[path] = tex
		return tex
	if _tex_pending.has(path):
		_tex_pending.erase(path)
		tex = ResourceLoader.load_threaded_get(path) as Texture2D
	elif ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex != null:
		_store_texture(path, tex, pool)
	return tex


## Background-loads every path not already cached or loading, in order; cached_texture()
## picks the results up.
func prewarm_textures(paths: Array, pool: String = "menu", now: bool = false) -> void:
	var room: int = _POOL_MAX[pool]
	for p in paths:
		if room <= 0:
			break
		var path := String(p)
		if now:
			_request_texture(path, pool)
		elif not _queued.has(path) and not _pools[pool].has(path) and not _tex_pending.has(path):
			_queued[path] = true
			_prewarm_queue.append([path, pool])
		room -= 1


## Godot's headless "dummy" renderer keeps its texture RIDs in a NON-thread-safe owner, so a background texture
## load racing a main-thread load() (a Trainer showcase's large art) broke it: "texture_2d_initialize: Parameter t
## is null", "rid_owner ... uninitialized RID" - 190 ENGINE ERRORs in the 108k-match sim, on random turns.
static func threads_ok() -> bool:
	return DisplayServer.get_name() != "headless"


func _request_texture(path: String, pool: String) -> void:
	if _pools[pool].has(path) or _tex_pending.has(path):
		return
	if not ResourceLoader.exists(path):
		return
	if not threads_ok():
		var tex := load(path) as Texture2D
		if tex != null:
			_store_texture(path, tex, pool)
		return
	if ResourceLoader.load_threaded_request(path, "Texture2D", true) != OK:
		return
	_tex_pending[path] = pool


## Background-loads the image of every card the player owns at least one of, up to the cap.
func prewarm_owned_cards() -> void:
	var paths: Array = []
	var dir := DirAccess.open(OWNED_CARDS_FOLDER)
	if dir == null:
		return
	for fname in dir.get_files():
		if fname.ends_with("_player_owned_cards.json"):
			paths.append_array(_owned_card_paths_in_file(OWNED_CARDS_FOLDER + fname))
	prewarm_card_textures(paths)


## Image paths of every card owned at least once in one owned-cards file.
func _owned_card_paths_in_file(path: String) -> Array:
	var out: Array = []
	var data = _read_json(path)
	if not data is Dictionary:
		return out
	for entry in data.get("owned_cards", []):
		if entry is Dictionary and int(entry.get("owned", 0)) > 0:
			out.append(card_image_path(String(entry.get("card_id", ""))))
	return out


func _store_texture(path: String, tex: Texture2D, pool: String) -> void:
	var store: Dictionary = _pools[pool]
	store[path] = tex
	var cap: int = _POOL_MAX[pool]
	if store.size() <= cap:
		return
	# Over the cap: drop the least recently used.
	for old_path in store.keys().slice(0, store.size() - cap):
		store.erase(old_path)


# ============================================================
# MENU PREDICTION
#
# Called the moment the pause menu opens.
# ============================================================

func predict_menu_screens() -> void:
	var t := Time.get_ticks_usec()
	var current := GameState.current_data()

	# 1.
	var last_set := String(current.get("last_set_loaded", "base1"))
	prewarm_card_textures(_owned_card_paths_in_file(OWNED_CARDS_FOLDER + last_set + "_player_owned_cards.json"))
	var deck_name := String(current.get("deck", ""))
	if deck_name != "":
		var deck = _read_json(GameState.PLAYER_DECKS_FOLDER + deck_name + ".json")
		if deck is Array:
			var deck_paths: Array = []
			for entry in deck:
				if entry is Dictionary and entry.has("id"):
					deck_paths.append(card_image_path(String(entry["id"])))
			prewarm_card_textures(deck_paths)
	var style := String(current.get("energy_style", "Base1"))
	if GameState.ENERGY_STYLES.has(style):
		var icon_paths: Array = []
		for card_id in GameState.ENERGY_STYLES[style]:
			icon_paths.append(card_image_path(String(card_id)))
		prewarm_card_textures(icon_paths)

	# 2-4.
	var coin_paths: Array = []
	for coin in GameState.progress.get("coins", []):
		coin_paths.append(COIN_FOLDER + String(coin))
	prewarm_textures(coin_paths, "coin")
	prewarm_textures(_owned_files_in(COSTUME_FOLDER, GameState.progress.get("costumes", []), false), "costume")
	prewarm_textures(_owned_files_in(SLEEVE_FOLDER, GameState.progress.get("sleeves", []), true), "sleeve")
	# Only when something new was queued: printing is slow enough on Windows to be
	# the costliest part of a repeat call.
	if not _prewarm_queue.is_empty():
		pass


## Paths in `folder` whose file is in `owned`. Costumes are saved lower-cased while
## the files are mixed-case, and sleeves are saved without their extension, so the
## match is case-insensitive and optionally extension-free.
func _owned_files_in(folder: String, owned: Array, match_basename: bool) -> Array:
	var wanted: Dictionary = {}
	for item in owned:
		wanted[String(item).to_lower()] = true
	var out: Array = []
	for fname in _folder_files(folder):
		var key := (fname.get_basename() if match_basename else fname).to_lower()
		if wanted.has(key):
			out.append(folder + fname)
	return out


## The image files in a folder, listed once per session (the folders never change
## while the game runs).
var _folder_listing: Dictionary = {}   # folder -> PackedStringArray

func _folder_files(folder: String) -> PackedStringArray:
	if _folder_listing.has(folder):
		return _folder_listing[folder]
	var found: Dictionary = {}
	for fname in DirAccess.get_files_at(folder):
		var clean := fname.trim_suffix(".import").trim_suffix(".remap")
		if clean.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
			found[clean] = true
	var files := PackedStringArray(found.keys())
	_folder_listing[folder] = files
	return files


func _read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data


# ============================================================
# FRAME BUDGET for progressive grid builds
#
#   SceneCache.start_build_budget()
#   for item in items:
#       if not is_inside_tree(): return      # caller's own abort checks
#       _add_item(item)
#       await SceneCache.yield_if_over_budget()
# ============================================================

func start_build_budget() -> void:
	_budget_start_usec = Time.get_ticks_usec()


## Waits for the next frame only once this frame's GRID_BUILD_BUDGET_MS is spent.
func yield_if_over_budget() -> void:
	if Time.get_ticks_usec() - _budget_start_usec < GRID_BUILD_BUDGET_MS * 1000:
		return
	await get_tree().process_frame
	_budget_start_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	if _owned_prewarm_wanted and is_all_loaded():
		_owned_prewarm_wanted = false
		prewarm_owned_cards()
	# Start queued background loads, a few per frame.
	if not _prewarm_queue.is_empty():
		var start := Time.get_ticks_usec()
		var taken := 0
		while taken < _prewarm_queue.size() and Time.get_ticks_usec() - start < PREWARM_QUEUE_BUDGET_MS * 1000:
			var item: Array = _prewarm_queue[taken]
			taken += 1
			_queued.erase(item[0])
			_request_texture(item[0], item[1])
		_prewarm_queue = _prewarm_queue.slice(taken)
	if _tex_pending.is_empty():
		return
	# Move finished background loads into their pools.
	for path in _tex_pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var pool: String = _tex_pending[path]
		_tex_pending.erase(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var tex := ResourceLoader.load_threaded_get(path) as Texture2D
			if tex != null and not _pools[pool].has(path):
				_store_texture(path, tex, pool)
