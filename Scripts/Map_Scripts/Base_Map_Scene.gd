class_name BaseMapScene
extends Node2D

# ============================================================
# BASE MAP SCENE
# ============================================================
# Shared lifecycle for all overworld area scripts.
#
# Universal behaviour handled here:
#   - Fade in / fade out
#   - Door area setup (collision, signal connection)
#   - Spawn position resolution (menu return → shop return →
#     battle return → arrival door → default fallback)
#   - Save current location to GameState
#   - MapManager.initialise() call
#   - _input() main-menu exit shortcut
#   - _on_door_entered() fade-black scene transition
#   - Moving-in visibility helper
#   - Time-of-day colour grade (outdoor maps)
# ============================================================

const TimeOfDayGrade = preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const WorldBoatBob = preload("res://Scripts/Global_Scripts/World_Boat_Bob.gd")
const OverworldClock = preload("res://Scripts/Global_Scripts/Overworld_Clock.gd")
## Ocean_Ambience.GROUP.
const MAP_AMBIENCE_GROUP := "map_ambience"
## The clock _add_clock put up; the time-slot banner leaves when it does.
var _clock: Control = null

@onready var _player: CharacterBody2D = $Player
@onready var _ui_layer: CanvasLayer = $UILAYER

# ============================================================
# VIRTUAL INTERFACE — subclasses must / should override
# ============================================================

# Return the full res:// path of this scene's .tscn file.
func get_scene_path() -> String:
	push_error("BaseMapScene: get_scene_path() not overridden in " + name)
	return ""

const SAIL_ARRIVAL_GAP := 18.0

func _sail_arrival() -> void:
	for npc in get_tree().get_nodes_in_group("npcs"):
		if not is_ancestor_of(npc) or str(npc.get("npc_type")) != "fishing_captain":
			continue
		_player.global_position = (npc as Node2D).global_position + Vector2(0.0, SAIL_ARRIVAL_GAP)
		_player.set_direction("down")
		_apply_camera_room()
		GameState.save_current_location(get_scene_path(), _player.position)
		return

# Fallback spawn (in this scene's local space) when no arrival door matches — a first
# load or an unknown entering_from.
func get_default_spawn() -> Vector2:
	for child in $"Door Areas".get_children():
		if child is CollisionShape2D:
			return to_local(_spawn_beside_door(child)[0])
	return Vector2.ZERO

# BGM .ogg path for this scene in the Morning and Afternoon.
func get_bgm_path() -> String:
	return ""

# BGM .ogg path for this scene in the Evening and at Night.
func get_evening_bgm_path() -> String:
	return ""

# A map with its own track per time slot: { "Morning": path, "Afternoon": path, ... } -- the
# TIME_BGM_* tables in SoundManagerScript.
func get_time_bgm() -> Dictionary:
	return {}

# Which character file in NPC_and_Opponent_Data/Characters/ describes this map's
# cast -- the file's basename, e.g.
func get_map_data_name() -> String:
	return ""

# Return true for outdoor maps: every world CanvasItem then wears the time-of-day colour
# grade (Time_Of_Day_Grade.gd).
func uses_time_of_day() -> bool:
	return false

# Interiors wear a much softer version of the grade (Time_Of_Day_Grade INTERIOR_* tables),
# use their sheet's lights sheets, and switch their PointLight2D lamps on at Evening and
# later.
func uses_interior_grade() -> bool:
	return not uses_time_of_day()

# Called after spawn resolution and before MapManager.initialise.
func _scene_setup() -> void:
	pass

# Return false to block menu opening for a given key type.
func _allow_menu_open(_is_enter: bool) -> bool:
	return true

# Return true to leave an evolution earned in the match just played for the next map.
func _holds_evolution() -> bool:
	return false

# Called with the target scene path after finding the nearest door shape.
func _on_before_door_transition(_body: Node2D, _target: String) -> bool:
	return true

# ============================================================
# LOCKED DOORS
# ============================================================
# Doors into these buildings are locked at Bedtime -- target scene basename -> the name the
# message gives it.
const BEDTIME_LOCKED_DOORS := {
	"Fish_Shop":          "FISH",
	"Card_Mart":          "Card Mart",
	"Rocket_Mart":        "Rocket Mart",
	"Gym_Challenge_Reception": "Gym Challenge Reception",
	"Gym_Challenge_Hall": "Gym Challenge Hall",
	"TrainStation":       "Train Station",
	"TownHall":           "Town Hall",
	"Cafe":               "Cafe",
}
const DOOR_CLOSED_FOR_NIGHT_TEXT := "The %s door is locked. It's closed for the night."
const BEDTIME_LOCKED_DOOR_LINES := {
	"Ellie_House_Downstairs": "It's way past a socially acceptable time to just be dropping by now...",
	"Alexander_House_Downstairs": "The lights are off. Knocking at this hour would be a terrible way to stay friends...",
}
## Friends' houses are locked while nobody is in.
const NOBODY_HOME_LINES := {
	"Ellie_House_Downstairs": "The door's locked. Ellie and Olly must both be out.",
	"Alexander_House_Downstairs": "The door's locked. It doesn't look like Alexander's in.",
}
const SNOOPING_TEXT := "Going upstairs in their house to snoop around uninvited would be really weird..."
## Day 2 until Olly has been played (CafeBreakfastCutscene.fish_shop_locked()).
const FISH_NOT_OPEN_YET_TEXT := "The FISH door is locked. It seems it hasn't opened up yet."
## Town Hall upstairs, until the Gym Challenge is complete.
const TOWN_HALL_UPSTAIRS_CLOSED_TEXT := "The way upstairs is roped off. It isn't open to the public yet."
## Town Hall upstairs after the Gym Challenge, until club membership is bought.
const TOWN_HALL_MEMBERS_ONLY_TEXT := "Only club members allowed upstairs. If you're interested then register at the desk."
## The Gym Plaza is still being built until this date.
const GYM_PLAZA_OPEN_DATE := 9
const GYM_PLAZA_CLOSED_TEXT := "Gym Plaza is closed for finishing touches! We're still hanging the banners and nobody can find the ladder. Come back on day %d!"
const GYM_CHALLENGE_START_DATE := 13
const GYM_HALL_NOT_STARTED_TEXT := "The Gym Hero Challenge starts on day %d. The hall is locked until then."
const GYM_HALL_ENTRANTS_ONLY_TEXT := "Only registered entrants allowed through. Register for the Gym Hero Challenge at the desk, you'll need your Medal of Elders."

## The message for a locked door, or "" when it opens.
func _locked_door_text(target_map: String) -> String:
	if Chapter.locked_door_text(target_map) != "":
		return Chapter.locked_door_text(target_map)
	if SilverStory.blocked_text(get_map_data_name(), target_map) != "":
		return SilverStory.blocked_text(get_map_data_name(), target_map)
	if Goldridge.blocked_text(get_map_data_name(), target_map) != "":
		return Goldridge.blocked_text(get_map_data_name(), target_map)
	if ExLeague.blocked_text(get_map_data_name(), target_map) != "":
		return ExLeague.blocked_text(get_map_data_name(), target_map)
	if Travel.locked_text(get_map_data_name(), target_map) != "":
		return Travel.locked_text(get_map_data_name(), target_map)
	if target_map == "TownHall_Upstairs" and not DebugMode.is_enabled():
		if not GameState.has_flag(GameState.TOWN_HALL_CLUB_OPEN_FLAG):
			return TOWN_HALL_UPSTAIRS_CLOSED_TEXT
		if not GameState.has_flag(GameState.TOWN_HALL_CLUB_FLAG):
			return TOWN_HALL_MEMBERS_ONLY_TEXT
	# The Gym Challenge Hall, until the $100 entry is paid at the reception desk (MapManager
	# gym_registrar).
	if target_map == "Gym_Challenge_Hall" and not DebugMode.is_enabled() \
			and not GameState.has_flag(GameState.GYM_CHALLENGE_ENTRY_FLAG):
		return GYM_HALL_ENTRANTS_ONLY_TEXT
	if target_map == "Gym_Challenge_Hall" and not DebugMode.is_enabled() \
			and GameState.get_date() < GYM_CHALLENGE_START_DATE:
		return GYM_HALL_NOT_STARTED_TEXT % GYM_CHALLENGE_START_DATE
	if target_map == "Gym_Plaza" and get_map_data_name() == "Verdant_Forest" and not DebugMode.is_enabled() \
			and GameState.get_date() < GYM_PLAZA_OPEN_DATE:
		return GYM_PLAZA_CLOSED_TEXT % GYM_PLAZA_OPEN_DATE
	# Coming back from inside the same building (Fish_Shop_Downstairs -> Fish_Shop).
	if get_scene_path().get_file().get_basename().begins_with(target_map):
		return ""
	if target_map == "Fish_Shop" and CafeBreakfastCutscene.fish_shop_locked():
		return FISH_NOT_OPEN_YET_TEXT
	if GameState.get_time() == "Bedtime" and (uses_time_of_day() or target_map == "Gym_Challenge_Hall"):
		if BEDTIME_LOCKED_DOOR_LINES.has(target_map):
			return BEDTIME_LOCKED_DOOR_LINES[target_map]
		if BEDTIME_LOCKED_DOORS.has(target_map):
			return DOOR_CLOSED_FOR_NIGHT_TEXT % BEDTIME_LOCKED_DOORS[target_map]
	if NOBODY_HOME_LINES.has(target_map) and not DebugMode.is_enabled():
		var cast := CharacterSchedule.cast_for(target_map, GameState.get_date(), GameState.get_time(),
				Callable(MapManager, "evaluate_condition"))
		if cast["npcs"].is_empty():
			return NOBODY_HOME_LINES[target_map]
	return ""

# ============================================================
# LIFECYCLE
# ============================================================

const BEDTIME_SILENT_INDOORS := false

func _bgm_now() -> String:
	var time := GameState.get_time()
	var by_time := get_time_bgm()
	if by_time.has(time):
		return String(by_time[time])
	if not by_time.is_empty() and time == "Bedtime" and not uses_time_of_day() \
			and not BEDTIME_SILENT_INDOORS:
		return String(by_time.get("Night", ""))
	if time == "Bedtime":
		# The open sea's "BGM" is its ambience (waves), not music - it carries on.
		if get_bgm_path() == SoundManagerScript.BGM_SEA_SOUNDS:
			return get_bgm_path()
		if uses_time_of_day() or BEDTIME_SILENT_INDOORS:
			return ""
	if time == "Evening" or GameState.is_night_time(time):
		var evening := get_evening_bgm_path()
		if evening != "":
			return evening
	return get_bgm_path()

## Starts this map's music, or stops whatever is still playing (a battle's, the last map's) when it has none now.
func _start_map_bgm() -> void:
	if SoundManagerScript.phone_track != "":
		SoundManagerScript.play_bgm(SoundManagerScript.bgm_path(SoundManagerScript.phone_track), true)
		return
	var bgm := _bgm_now()
	if bgm != "":
		SoundManagerScript.play_bgm(bgm, true)
	elif get_bgm_path() != "" or get_evening_bgm_path() != "" or not get_time_bgm().is_empty():
		SoundManagerScript.stop_bgm()

## Any node whose name starts with "CURTAINS" (any case, e.g.
const CURTAINS_DRAWN_TIMES := ["Evening", "Night", "Bedtime"]

## Interiors only: shows every CURTAINS node at Evening / Night / Bedtime, hides it in the
## Morning and Afternoon.
func _apply_curtains(time: String) -> void:
	var drawn := time in CURTAINS_DRAWN_TIMES
	for node in find_children("*", "CanvasItem", true, false):
		if node.name.to_upper().begins_with("CURTAINS"):
			(node as CanvasItem).visible = drawn

## A map picture that takes the mouse eats any tap landing on it, so tap-to-move never sees it.
## The UI layer keeps its own rules.
func _let_taps_through(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasLayer or child is BaseButton:
			continue
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_let_taps_through(child)


const WAKE_BGM_FADE_IN := 2.0

func _ready():
	# Time moves on as maps load too, so any points still waiting (a fish banked just before a
	# quit, say) land before anything below reads the time.
	GameState.settle_time_points()
	SilverStory.note_day()
	IslandStory.note_day(get_map_data_name())
	SoundManagerScript.phone_track = ""
	GameState.going_to_bed = false   # woken up: the clock may peek again
	var is_sleep_wakeup := GameState.sleep_wakeup_fade
	GameState.sleep_wakeup_fade = false
	if is_sleep_wakeup:
		# The bed faded the night's music out; the new day's track starts silent and fades up.
		SoundManagerScript.fade_bgm(0.0, 0.0)
		_start_map_bgm()
		SoundManagerScript.fade_bgm(1.0, WAKE_BGM_FADE_IN)
	else:
		_start_map_bgm()
	# Read now: MapManager.initialise() below consumes the battle-return flag.
	var from_battle: bool = GameState.returning_from_battle
	var came_outside: bool = uses_time_of_day() and GameState.last_map_was_interior
	# Read now: both are cleared below.
	var clock_slides_in: bool = from_battle or is_sleep_wakeup or GameState.use_spawn_position \
			or GameState.reopen_menu_overlay or MapManager.time_fade_in_pending
	var time_fade_in: bool = MapManager.time_fade_in_pending
	MapManager.time_fade_in_pending = false

	# For sleep: add a black overlay to the UI layer immediately so the scene is
	# covered on the first rendered frame, then fade it out after setup completes.
	var _sleep_overlay: ColorRect = null
	if is_sleep_wakeup:
		_sleep_overlay = ColorRect.new()
		_sleep_overlay.color = Color.BLACK
		_sleep_overlay.size = get_viewport().get_visible_rect().size
		_sleep_overlay.position = Vector2.ZERO
		_ui_layer.add_child(_sleep_overlay)
	else:
		get_tree().root.set("modulate", Color(1, 1, 1, 0))

	_let_taps_through(self)
	_setup_doors()
	_setup_time_of_day_grade()
	_scene_setup()
	if uses_time_of_day() or uses_interior_grade():
		TimeOfDayGrade.style_lights(self, GameState.clock_hours())
	LivingMap.add_to(self, _player)
	if not uses_time_of_day():
		_apply_curtains(GameState.get_time())

	var scene_path := get_scene_path()
	var arrival_door := _find_arrival_door(GameState.entering_from)

	# The worst offender was entering_from: a door key with no matching entry in the destination fell
	# through to the default spawn and left the key set, so the NEXT map that happened to define that
	# key teleported the player to it.
	var resolved_spawn: Vector2
	var resolved_dir: String = GameState.get_player_direction()
	var spawn_source: String
	if GameState.has_menu_return_state and GameState.menu_return_scene_path == scene_path:
		resolved_spawn = GameState.menu_return_position
		resolved_dir   = GameState.menu_return_direction
		spawn_source   = "menu_return"
	elif GameState.use_spawn_position:
		resolved_spawn = GameState.spawn_position
		spawn_source   = "shop_return"
	elif GameState.returning_from_battle:
		resolved_spawn = GameState.player_position
		spawn_source   = "battle_return"
	elif GameState.arrive_at_marker != "" and get_node_or_null(GameState.arrive_at_marker) is Node2D:
		var marker := get_node(GameState.arrive_at_marker) as Node2D
		resolved_spawn = _player.get_parent().to_local(marker.global_position)
		resolved_dir   = "down"
		spawn_source   = "marker:" + GameState.arrive_at_marker
	elif arrival_door != null:
		var placed: Array = _spawn_beside_door(arrival_door)
		resolved_spawn = _player.get_parent().to_local(placed[0])
		resolved_dir   = placed[1]
		spawn_source   = "door:" + GameState.entering_from
	else:
		resolved_spawn = get_default_spawn()
		spawn_source   = "default"

	_player.position = resolved_spawn
	_player.set_direction(resolved_dir)
	_apply_camera_room()

	# Menu-return state is only ever consumed by the scene it names, so clear it only on a match —
	# a different map must not eat a pending return into another one.
	if GameState.menu_return_scene_path == scene_path:
		GameState.clear_menu_return_state()
	GameState.use_spawn_position = false
	GameState.entering_from      = ""
	GameState.arrive_at_marker   = ""
	# returning_from_battle is deliberately NOT cleared here: MapManager.initialise() below still needs
	# it to respawn the opponent that was just fought, to resolve opponent_defeated spawn conditions,
	# and to show the post-battle dialogue.

	GameState.save_current_location(scene_path, _player.position)
	# Uncovers this map's area on the phone map (World_Map.gd).
	WorldMap.note_visit(scene_path)

	MapManager.initialise(
		_player,
		_get_opponents_container(),
		_ui_layer,
		get_map_data_name(),
		[],
		scene_path,
		[]
	)

	GuestBed.add_to(self)
	Dolls.fill(self)
	if not ExDays.begin_on(self) and not SilverStory.begin_on(self) and not GoldDays.begin_on(self) and not SilverDays.begin_on(self):
		IslandStory.begin_on(self)
		SmallScene.wait_on(self)

	if MapManager.sail_arrival_pending:
		MapManager.sail_arrival_pending = false
		_sail_arrival()

	# AFFECTION: the follower is paid for every whole hour it has spent with you since last time.
	PokemonAffection.credit_hours()
	# EVOLUTION: one waiting from the match just won plays once the battle-return fade is done
	# and any medal from the match has been shown (it waits on BaseMapScene.medals_waiting()).
	if PokemonEvolution.has_pending() and not _holds_evolution():
		PokemonEvolution.run_pending(self)
	_medal_watch()   # MEDALS: announces anything earned since the player last heard (runs on, waits its turn)
	PokemonCare.watch(self)   # HUNGER, Pokémon leaving, affection level ups (runs on, waits its turn)

	# Stepping outside counts toward the café breakfast reminder calls.
	if came_outside:
		CafeBreakfastCutscene.note_exterior_return()
		RegistrationReminders.note_exterior_return()   # and the day-3 registration calls
		ForestReopening.note_exterior_return()   # and Alexander's day-5 "are you coming?"
	GameState.last_map_was_interior = not uses_time_of_day()
	_add_clock(clock_slides_in, CLOCK_WAKE_DELAY if is_sleep_wakeup else 0.0, from_battle)
	# The slot changed since the player last saw a map, however that happened: the banner.
	var now_time := GameState.get_time()
	if GameState.last_seen_time != "" and now_time != GameState.last_seen_time:
		TimeOfDayBanner.play(_ui_layer, now_time, OverworldClock.banner_rest_y(TimeOfDayBanner.REST_POS.y), _clock)
	GameState.last_seen_time = now_time
	if time_fade_in:
		_play_time_fade_in()

	await get_tree().process_frame
	if _sleep_overlay != null:
		var tween := create_tween()
		tween.tween_property(_sleep_overlay, "modulate:a", 0.0, 1.5)
		tween.tween_callback(_sleep_overlay.queue_free)

	if GameState.reopen_menu_overlay:
		GameState.reopen_menu_overlay = false
		_open_menu_overlay()

# ============================================================
# CAMERA ROOM — interiors keep the camera inside the room
# ============================================================
# The outdoor maps (the ones with a time of day) leave the camera free.

func camera_room_margin() -> float:
	return 8.0


## False on outdoor maps with ragged edges, where the camera simply follows the player.
func camera_stays_on_map() -> bool:
	return not uses_time_of_day()


## The rect the camera stays inside, world px.
func get_camera_room() -> Rect2:
	if not camera_stays_on_map():
		return Rect2()
	var room := Rect2()
	for layer in find_children("*", "TileMapLayer", true, false):
		var tl := layer as TileMapLayer
		if tl.tile_set == null:
			continue
		var used: Rect2i = tl.get_used_rect()
		if used.size == Vector2i.ZERO:
			continue
		var half: Vector2 = Vector2(tl.tile_set.tile_size) * 0.5
		var a: Vector2 = tl.to_global(tl.map_to_local(used.position) - half)
		var b: Vector2 = tl.to_global(tl.map_to_local(used.end - Vector2i.ONE) + half)
		var r := Rect2(a, b - a).abs()
		room = r if room.size == Vector2.ZERO else room.merge(r)
	if room.size == Vector2.ZERO:
		return room
	return room if uses_time_of_day() else room.grow(camera_room_margin())


func _apply_camera_room() -> void:
	if _player != null and _player.has_method("set_camera_room"):
		_player.set_camera_room(get_camera_room())


func _exit_tree():
	if get_tree().node_added.is_connected(_on_node_added_grade):
		get_tree().node_added.disconnect(_on_node_added_grade)
	MapManager.capture_actor_positions()
	# never leave a freed map registered as the menu overlay host.
	if GameState.menu_overlay_host == self:
		GameState.menu_overlay_host = null

# ============================================================
# DOORS
# ============================================================

# ------------------------------------------------------------
# DOOR-BASED SPAWNING
# ------------------------------------------------------------
# Every map link is two-way: the player always arrives at the door in this map that
# leads back to the map they just left (matched by target_scene basename against
# GameState.entering_from), so no map hardcodes spawn coordinates any more.
#
# Each door says which side of it the player appears on with metadata/spawn_side:
#   "below" (default) -- outdoor doors into buildings, an interior door at the top of a room
#   "above"           -- an interior exit at the bottom of the room
#   "left" / "right"  -- side doors and stairs
# The player is centred on the door along the other axis and faces away from it.

const DOOR_SPAWN_GAP := 5.0

const _FACING_FOR_SIDE := {"below": "down", "above": "up", "left": "left", "right": "right"}

func _find_arrival_door(from_map: String) -> CollisionShape2D:
	if from_map == "":
		return null
	for child in $"Door Areas".get_children():
		if child is CollisionShape2D and child.has_meta("target_scene"):
			if String(child.get_meta("target_scene")).get_file().get_basename() == from_map:
				return child
	return null

## Returns [global_position, facing] for the player standing beside `door`.
func _spawn_beside_door(door: CollisionShape2D) -> Array:
	var side: String = door.get_meta("spawn_side", "below")
	if not _FACING_FOR_SIDE.has(side):
		push_warning("BaseMapScene: door %s has unknown spawn_side '%s' -- using below" % [door.name, side])
		side = "below"

	var door_half := Vector2.ZERO
	if door.shape is RectangleShape2D:
		door_half = (door.shape as RectangleShape2D).size * 0.5 * door.global_scale.abs()
	var door_centre := door.global_position

	# The player's own collision box, relative to the player's origin.
	var body_offset := Vector2.ZERO
	var body_half := Vector2(8, 11.5)
	var body_shape := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body_shape != null and body_shape.shape is RectangleShape2D:
		body_offset = body_shape.position * _player.global_scale
		body_half = (body_shape.shape as RectangleShape2D).size * 0.5 * _player.global_scale.abs()

	var pos := door_centre - body_offset
	match side:
		"below": pos.y = door_centre.y + door_half.y + DOOR_SPAWN_GAP + body_half.y - body_offset.y
		"above": pos.y = door_centre.y - door_half.y - DOOR_SPAWN_GAP - body_half.y - body_offset.y
		"left":  pos.x = door_centre.x - door_half.x - DOOR_SPAWN_GAP - body_half.x - body_offset.x
		"right": pos.x = door_centre.x + door_half.x + DOOR_SPAWN_GAP + body_half.x - body_offset.x
	return [pos, _FACING_FOR_SIDE[side]]

func _setup_doors():
	var door_areas := $"Door Areas"
	door_areas.collision_layer = 3
	door_areas.collision_mask  = 2
	door_areas.monitoring      = true
	door_areas.monitorable     = true
	door_areas.body_entered.connect(_on_door_entered)

func _get_opponents_container() -> Node2D:
	for container_name in ["OPPONENTS", "NPCS"]:
		if has_node(container_name):
			return get_node(container_name) as Node2D
		var nested := find_child(container_name, true, false)
		if nested is Node2D:
			push_warning("BaseMapScene: '%s' container in %s is not a direct child of the scene root "
				% [container_name, name] + "(found at '%s') — actor positions are relative to it, so "
				% get_path_to(nested) + "check the shop/NPC placements in that scene.")
			return nested as Node2D
	# Interior scenes (Gym Reception/Hall) have no container in the .tscn — create at runtime
	var c := Node2D.new()
	c.name = "OPPONENTS"
	c.z_index = 1
	add_child(c)
	return c

func _on_door_entered(body: Node2D):
	if not body.is_in_group("player"):
		return
	# A scripted walk is a tween, not physics, so it sails straight over door areas.
	if MapManager.cutscene_active:
		return

	var door_area := $"Door Areas"
	var nearest_shape: CollisionShape2D = null
	var nearest_dist := INF
	for child in door_area.get_children():
		# A disabled shape is a door switched off (a placeholder not yet placed) -- it must
		# never win the nearest-door pick for a door the player really walked into.
		if child is CollisionShape2D and not child.disabled:
			var dist: float = child.global_position.distance_to(body.global_position)
			if dist < nearest_dist:
				nearest_dist = dist
				nearest_shape = child

	if nearest_shape == null:
		return

	var target: String = nearest_shape.get_meta("target_scene", "")
	if target == "":
		return

	_door_touched = nearest_shape
	var locked_text := _locked_door_text(target.get_file().get_basename())
	if locked_text != "":
		step_back_from_door()
		SilverStory.say_at_door(locked_text)
		return

	if Travel.takes_over(self, target.get_file().get_basename()):
		return
	# A door may point at a map that is not built yet: it stays inert until that scene exists.
	if not ResourceLoader.exists(target):
		step_back_from_door()
		return
	if not _on_before_door_transition(body, target):
		step_back_from_door()
		return
	enter_scene(target)


const STEP_BACK_TIME := 0.12
var _door_touched: CollisionShape2D = null

## A door that won't open puts the player back in front of it: behind it is only the edge of the map.
func step_back_from_door() -> void:
	var spot: Vector2 = _spawn_beside_door(_door_touched)[0]
	if _door_touched.get_meta("spawn_side", "below") in ["left", "right"]:
		spot.y = _player.global_position.y
	else:
		spot.x = _player.global_position.x
	create_tween().tween_property(_player, "global_position", spot, STEP_BACK_TIME)


## Through a door: fades the map out and loads `target`.
func enter_scene(target: String) -> void:
	GameState.save_player_direction(_player.get_current_direction())
	_player.lock_movement()
	GameState.entering_from = get_scene_path().get_file().get_basename()

	# The waves go down with the picture rather than cutting dead on the scene change.
	get_tree().call_group(MAP_AMBIENCE_GROUP, "silence", 0.5)
	var tween := create_tween()
	tween.tween_property(get_tree().current_scene, "modulate", Color.BLACK, 0.5)
	tween.tween_callback(func():
		SceneCache.change_scene(target)
	)

const NEXT_MORNING_FONT := "res://UI_Themes/Baloo2-ExtraBold.ttf"

## "The next morning..." fading in and out in the middle of a black screen, on `layer`.
func show_next_morning(layer: Node) -> void:
	var label := Label.new()
	# The arrival night of "I know the rules a bit" sleeps in to the afternoon.
	label.text = "The next afternoon..." if GameState.get_time() == "Afternoon" else "The next morning..."
	label.add_theme_font_override("font", load(NEXT_MORNING_FONT))
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = get_viewport().get_visible_rect().size
	label.position = Vector2.ZERO
	label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	layer.add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "modulate", Color.WHITE, 0.5)
	tween.tween_interval(1.5)
	tween.tween_property(label, "modulate", Color(1.0, 1.0, 1.0, 0.0), 0.5)
	await tween.finished

# ============================================================
# INPUT — main menu shortcut
# ============================================================

var _menu_canvas_layer: CanvasLayer = null
var _menu_instance: Node = null

func _input(event: InputEvent) -> void:
	# The debug placement editor owns every key while it is open -- Escape closes
	# the tool rather than opening the menu behind it, and Enter saves rather than
	# opening the menu.
	if MapManager.is_placement_tool_open() or MapManager.is_debug_menu_open():
		return

	# A dialog on screen owns Escape: it answers NO on a Yes/No question and
	# dismisses a plain message, rather than opening the main menu behind it.
	if UIInput.is_cancel(event) and MapManager.wants_message_input():
		get_viewport().set_input_as_handled()
		MapManager.handle_message_cancel()
		return
	if MapManager.wants_message_input() and UIInput.is_nav_event(event):
		if MapManager.handle_message_nav(UIInput.nav_direction(event)):
			get_viewport().set_input_as_handled()
			return
	if MapManager.wants_message_input() and not MapManager._renaming and event is InputEventKey 			and event.pressed and not event.is_echo():
		var wasd := {KEY_W: Vector2i.UP, KEY_S: Vector2i.DOWN, KEY_A: Vector2i.LEFT, KEY_D: Vector2i.RIGHT}
		var kc: Key = (event as InputEventKey).keycode
		if wasd.has(kc) and MapManager.handle_message_nav(wasd[kc]):
			get_viewport().set_input_as_handled()
			return

	# A cutscene owns the screen: no main menu until it hands control back.
	if MapManager.cutscene_active:
		return

	# Pad Start opens the menu like Escape does (B does not - it is the back button).
	var is_start: bool = UIInput.is_pause(event)
	if not is_start and not (event is InputEventKey and event.pressed and not event.is_echo()):
		return
	var is_enter: bool = not is_start and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER)
	var is_escape: bool = is_start or event.keycode == KEY_ESCAPE
	if not (is_enter or is_escape):
		return
	if is_enter and MapManager.wants_message_input():
		return
	if _menu_canvas_layer != null or _menu_opening or MenuTransition.is_active():
		return   # the open menu handles its own Escape (never swallowed by the lock below)
	# A medal waiting to be shown / an evolution: no menu until it is over.
	if MapManager.is_hard_locked():
		get_viewport().set_input_as_handled()
		return
	if not _allow_menu_open(is_enter):
		return
	get_viewport().set_input_as_handled()
	_open_menu_overlay()

## MEDALS: tells the player about medals (or new grades) earned since they last heard.
##
## Anything already on screen (a message, the battle-return fade, an evolution already PLAYING)
## finishes first - a message can still be read and closed - then the medal shows, then control
## comes back.
const MEDAL_POLL := 0.1
const MEDAL_NOTICE_DELAY_S := 0.6
var _medal_notice_up: bool = false
static var _queued_medals: Array = []

## True from the moment a medal is earned until its screen has closed (PokemonEvolution waits on it).
static func medals_waiting() -> bool:
	return not _queued_medals.is_empty()

func _medal_screen_busy() -> bool:
	if MatchTransition.is_returning() or MapManager.cutscene_active or _medal_notice_up or MapManager.is_debug_menu_open():
		return true
	if PokemonEvolution.is_playing():
		return true
	var panel = MapManager.message_panel
	return panel != null and is_instance_valid(panel) and panel.visible


func _medal_watch() -> void:
	if GameState.test_match_mode or GameState.autotest != null:
		return
	await get_tree().process_frame
	while is_inside_tree():
		if GameState.medals_dirty and not MapManager.is_debug_menu_open():
			var fresh: Array = MedalData.take_new_awards()
			GameState.medals_dirty = false   # take_new_awards saves, which re-flags it
			if not fresh.is_empty():
				_queued_medals.append_array(fresh)
		if not _queued_medals.is_empty():
			MapManager.hard_lock("medal")
			if not _medal_screen_busy():
				await get_tree().create_timer(MEDAL_NOTICE_DELAY_S).timeout
				if not is_inside_tree():
					return
				if not _medal_screen_busy():
					# Kept in the queue until shown, so medals_waiting() holds the evolution back.
					var awards: Array = _queued_medals.duplicate()
					_medal_notice_up = true
					await MedalReveal.play(self, awards)   # the spinning 3D medal; press / click to move on
					_medal_notice_up = false
					for a in awards:
						_queued_medals.erase(a)
					if _queued_medals.is_empty():
						MapManager.hard_unlock("medal")
		await get_tree().create_timer(MEDAL_POLL).timeout


func _open_menu_overlay() -> void:
	var scene_path := get_scene_path()
	GameState.save_menu_return_state(scene_path, _player.position, _player.get_current_direction())
	GameState.save_current_location(scene_path, _player.position)
	SoundManagerScript.stop_bgm()
	_player.lock_movement()
	# Pause means pause: NPCs stop walking their patrols, overworld Pokemon stop moving
	# and crying, a fishing cast holds where it is and the sea fades out.
	MapManager.set_overworld_paused(true)

	# The match zoom: the map is screenshotted, zoomed in on the player and blurred, then the
	# menu is built UNDER that picture (its own ground is the same picture - MenuBackdrop) and
	# the overlay fades away, so only the tiles appear.
	_menu_opening = true
	await MenuTransition.zoom_in(_player, _build_menu_overlay)
	_menu_opening = false


var _menu_opening: bool = false
var _menu_closing: bool = false


func _build_menu_overlay() -> void:
	_menu_canvas_layer = CanvasLayer.new()
	_menu_canvas_layer.layer = 10
	add_child(_menu_canvas_layer)

	var menu_packed: PackedScene = SceneCache.get_packed_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")
	if menu_packed == null:
		menu_packed = load("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")
	var menu_instance: Node = menu_packed.instantiate()
	menu_instance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_instance.is_overlay = true
	menu_instance.close_overlay_callback = _close_menu_overlay
	_menu_canvas_layer.add_child(menu_instance)
	_menu_instance = menu_instance

	GameState.menu_overlay_host = self

func _close_menu_overlay() -> void:
	# The blurred backdrop covers the menu, the menu goes, then the picture un-zooms back into
	# the paused (so unchanged) map.
	if _menu_closing:
		return
	_menu_closing = true
	if _menu_canvas_layer != null and is_instance_valid(_menu_canvas_layer):
		await MenuTransition.zoom_out_overlay(_free_menu_layers)
	else:
		MenuBackdrop.clear()
	_menu_closing = false
	_free_menu_layers()   # no-op after the transition; the fallback when there was no backdrop
	_menu_instance = null
	if GameState.menu_overlay_host == self:
		GameState.menu_overlay_host = null
	if GameState.has_menu_return_state and GameState.menu_return_scene_path == get_scene_path():
		GameState.clear_menu_return_state()
	MapManager.set_overworld_paused(false)
	_player.unlock_movement()
	SoundManagerScript.stop_bgm()
	_start_map_bgm()
	# Packs opened from a menu over this map count towards the clock: same rule as a fish.
	MapManager.apply_time_on_map()

# ============================================================
# ============================================================
# The only thing a sub-menu can actually change about the overworld is the player's sprite, so the map
# now stays loaded underneath: sub-menus are pushed as another CanvasLayer over it and the main menu
# layer is merely hidden.

var _submenu_canvas_layer: CanvasLayer = null


## Tears down the main menu and any sub-menu over it (no animation).
func _free_menu_layers() -> void:
	close_submenu_overlay(false)
	if _menu_canvas_layer != null and is_instance_valid(_menu_canvas_layer):
		_menu_canvas_layer.queue_free()
		_menu_canvas_layer = null
	_menu_instance = null

func open_submenu_overlay(scene_path: String) -> void:
	if scene_path == "":
		return
	close_submenu_overlay(false)
	if _menu_canvas_layer != null and is_instance_valid(_menu_canvas_layer):
		_menu_canvas_layer.visible = false   # keep the main menu loaded, just out of sight
	# The hidden main menu must also stop listening for Escape/Enter, or its handler would close the
	# whole menu at the same time as the sub-menu's own back handler.
	if _menu_instance != null and is_instance_valid(_menu_instance):
		_menu_instance.set_process_input(false)
		if _menu_instance.has_method("pause_music"):
			_menu_instance.pause_music()

	_submenu_canvas_layer = CanvasLayer.new()
	_submenu_canvas_layer.layer = 11
	add_child(_submenu_canvas_layer)

	var packed: PackedScene = SceneCache.get_packed_scene(scene_path)
	if packed == null:
		packed = load(scene_path)
	if packed == null:
		push_error("BaseMapScene: could not load sub-menu scene " + scene_path)
		close_submenu_overlay(true)
		return
	var instance: Node = packed.instantiate()
	if instance is Control:
		instance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_submenu_canvas_layer.add_child(instance)

# restore_menu: true when returning to the main menu (the normal "back" path), false when the whole
# menu stack is being torn down.
func close_submenu_overlay(restore_menu: bool = true) -> void:
	if _submenu_canvas_layer != null and is_instance_valid(_submenu_canvas_layer):
		_submenu_canvas_layer.queue_free()
	_submenu_canvas_layer = null
	if not restore_menu:
		return
	if _menu_canvas_layer != null and is_instance_valid(_menu_canvas_layer):
		_menu_canvas_layer.visible = true
	if _menu_instance != null and is_instance_valid(_menu_instance):
		_menu_instance.set_process_input(true)
		if _menu_instance.has_method("back_from_submenu"):
			_menu_instance.back_from_submenu()
	# Top the pools back up for the next pick (skips anything cached).
	SceneCache.predict_menu_screens.call_deferred()
	if _player != null and is_instance_valid(_player) and _player.has_method("refresh_sprite"):
		_player.refresh_sprite()

# ============================================================
# TIME-OF-DAY GRADE — see Time_Of_Day_Grade.gd
# ============================================================

# Sets the grade globals for this map (the softer interior grade indoors, identity for a room
# that opts out), grades everything already in the scene, then catches anything spawned
# later -- NPCs, Pokemon, cutscene actors -- as it enters.
func _setup_time_of_day_grade() -> void:
	var interior := not uses_time_of_day()
	if interior and not uses_interior_grade():
		TimeOfDayGrade.apply_identity()
		return
	TimeOfDayGrade.apply_clock(GameState.clock_hours(), GameState.get_time(), interior)
	# Boats rock on the sea, and whoever stands on a deck rocks with it (World_Boat_Bob.gd).
	if not interior:
		WorldBoatBob.setup(self)
	TimeOfDayGrade.grade_tree(self, self)
	get_tree().node_added.connect(_on_node_added_grade)


## The clock moved but the slot did not (a fish), so the map stays up: nudges the colour and the
## lights to the new time.
func refresh_time_visuals() -> void:
	if not uses_time_of_day() and not uses_interior_grade():
		return
	TimeOfDayGrade.apply_clock(GameState.clock_hours(), GameState.get_time(), not uses_time_of_day())
	TimeOfDayGrade.style_lights(self, GameState.clock_hours())


# ============================================================
# OVERWORLD CLOCK — see Overworld_Clock.gd
# ============================================================

const CLOCK_WAKE_DELAY := 1.5
const TIME_FADE_IN_SECONDS := 0.6

## `peek`: show it straight away (back from a battle) even if the time did not move -- a
## time change peeks on its own.
func _add_clock(slides_in: bool, delay: float = 0.0, peek: bool = false) -> void:
	if Travel.clock_hidden():
		return
	var clock := OverworldClock.new()
	clock.start_hidden = slides_in
	clock.start_delay = delay
	clock.peek_on_start = peek
	_ui_layer.add_child(clock)
	_clock = clock


## The second half of MapManager's time-slot blackout: the rebuilt map comes up out of black,
## then any FISH milestone call that catch reached rings.
func _play_time_fade_in() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	var sheet := ColorRect.new()
	sheet.color = Color.BLACK
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sheet)
	add_child(layer)
	var tween := sheet.create_tween()
	tween.tween_property(sheet, "color:a", 0.0, TIME_FADE_IN_SECONDS)
	tween.tween_callback(layer.queue_free)
	tween.tween_callback(func(): MapManager.ring_fish_shop_calls())

func _on_node_added_grade(node: Node) -> void:
	if is_ancestor_of(node):
		TimeOfDayGrade.grade_node(node, self)
