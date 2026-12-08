class_name BaseMapScene
extends Node2D

# ============================================================
# BASE MAP SCENE
# ============================================================
# Shared lifecycle for all overworld area scripts. Subclasses
# override the virtual getters below and optionally the hooks.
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
## Ocean_Ambience.GROUP. Spelled out, not preloaded: a preload here would compile that script
## (and the autoloads it names) in the middle of the autoloads compiling this one.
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

## ISSUE #567: how far under the Fishing Captain a sailing arrival stands (world px: about one tile).
const SAIL_ARRIVAL_GAP := 18.0

## ISSUE #567: arriving by the Fishing Captain's boat - stand just under him, facing down (no door on either side).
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
# load or an unknown entering_from. Default: beside the first door in "Door Areas".
func get_default_spawn() -> Vector2:
	for child in $"Door Areas".get_children():
		if child is CollisionShape2D:
			return to_local(_spawn_beside_door(child)[0])
	return Vector2.ZERO

# BGM .ogg path for this scene in the Morning and Afternoon. Return "" to skip BGM play.
func get_bgm_path() -> String:
	return ""

# BGM .ogg path for this scene in the Evening and at Night. "" (the default) keeps playing
# the daytime track, so a map only needs this once it has an evening track assigned.
# Nothing plays outdoors at Bedtime either way (see _bgm_now).
func get_evening_bgm_path() -> String:
	return ""

# A map with its own track per time slot: { "Morning": path, "Afternoon": path, ... } -- the
# TIME_BGM_* tables in SoundManagerScript. Overrides both getters above when not empty. A slot
# left out is silence outdoors at Bedtime; indoors the Night track carries on through Bedtime.
func get_time_bgm() -> Dictionary:
	return {}

# Which character file in NPC_and_Opponent_Data/Characters/ describes this map's
# cast -- the file's basename, e.g. "Celeste_Harbour". Return "" for a map with no
# NPCs or opponents at all. The day and time-of-day are resolved by
# CharacterSchedule, so a map never builds a data path itself any more.
func get_map_data_name() -> String:
	return ""

# Return true for outdoor maps: every world CanvasItem then wears the time-of-day colour
# grade (Time_Of_Day_Grade.gd). Maps are drawn once, in Afternoon colours.
func uses_time_of_day() -> bool:
	return false

# Interiors wear a much softer version of the grade (Time_Of_Day_Grade INTERIOR_* tables),
# use their sheet's lights sheets, and switch their PointLight2D lamps on at Evening and
# later. Override to return false for a room that should never change with the time.
func uses_interior_grade() -> bool:
	return not uses_time_of_day()

# Called after spawn resolution and before MapManager.initialise.
# Override for time-of-day tiles, date events, one-way unlocks, or
# any other scene-specific setup.
func _scene_setup() -> void:
	pass

# Return false to block menu opening for a given key type.
# Enter (is_enter=true) and Escape (is_enter=false) are passed separately
# so scenes can block only Enter (e.g. during a cutscene).
func _allow_menu_open(_is_enter: bool) -> bool:
	return true

# Called with the target scene path after finding the nearest door shape.
# Return false to cancel the transition (e.g. the arrival night keeps the player home).
# Side-effects (showing a message) are acceptable.
func _on_before_door_transition(_body: Node2D, _target: String) -> bool:
	return true

# ============================================================
# LOCKED DOORS
# ============================================================
# Doors into these buildings are locked at Bedtime -- target scene basename -> the name the
# message gives it. Only doors from outdoors lock (and the Hall's, from the Reception), so
# anyone already inside can always walk out. The player's home, the Hotel and the Windmill
# stay open.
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
## TWEAKABLE: doors locked at Bedtime with their own message rather than the one above.
const BEDTIME_LOCKED_DOOR_LINES := {
	"Ellie_House_Downstairs": "It's way past a socially acceptable time to just be dropping by now...",
	"Alexander_House_Downstairs": "The lights are off. Knocking at this hour would be a terrible way to stay friends...",
}
## Day 2 until Olly has been played (CafeBreakfastCutscene.fish_shop_locked()).
const FISH_NOT_OPEN_YET_TEXT := "The FISH door is locked. It seems it hasn't opened up yet."
## Town Hall upstairs, until the Gym Challenge is complete. Debug mode walks straight up.
const TOWN_HALL_UPSTAIRS_CLOSED_TEXT := "The way upstairs is roped off. It isn't open to the public yet."
## Town Hall upstairs after the Gym Challenge, until club membership is bought. Same words
## as the Town Hall Security guard in TownHall.json.
const TOWN_HALL_MEMBERS_ONLY_TEXT := "Only club members allowed upstairs. If you're interested then register at the desk."
const GYM_HALL_ENTRANTS_ONLY_TEXT := "Only registered entrants allowed through. Register for the Gym Hero Challenge at the desk, you'll need your Medal of Elders."

## The message for a locked door, or "" when it opens.
func _locked_door_text(target_map: String) -> String:
	if target_map == "TownHall_Upstairs" and not DebugMode.is_enabled():
		if not GameState.has_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG):
			return TOWN_HALL_UPSTAIRS_CLOSED_TEXT
		if not GameState.has_flag(GameState.TOWN_HALL_CLUB_FLAG):
			return TOWN_HALL_MEMBERS_ONLY_TEXT
	# The Gym Challenge Hall, until the $100 entry is paid at the reception desk (MapManager
	# gym_registrar). Same words as Gym Security 1 in Gym_Challenge_Reception.json.
	if target_map == "Gym_Challenge_Hall" and not DebugMode.is_enabled() \
			and not GameState.has_flag(GameState.GYM_CHALLENGE_ENTRY_FLAG):
		return GYM_HALL_ENTRANTS_ONLY_TEXT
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
	return ""

# ============================================================
# LIFECYCLE
# ============================================================

## TWEAKABLE -- true: every map (indoors too) is silent at Bedtime. false: only outdoor
## maps go quiet at Bedtime and interiors keep their evening track (the ISSUE #417 rule).
const BEDTIME_SILENT_INDOORS := false

## The BGM this map should play RIGHT NOW: the daytime track in the Morning / Afternoon, the
## evening track (falling back to the daytime one) in the Evening / at Night, and nothing at
## Bedtime - nobody is out that late (ISSUE #417), so the world is left to its ambient sounds.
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
	var bgm := _bgm_now()
	if bgm != "":
		SoundManagerScript.play_bgm(bgm, true)
	elif get_bgm_path() != "" or get_evening_bgm_path() != "" or not get_time_bgm().is_empty():
		SoundManagerScript.stop_bgm()   # ISSUE #417: Bedtime

## TWEAKABLE -- time slots in which an interior's curtains are drawn. Any node whose name
## starts with "CURTAINS" (any case, e.g. "CURTAINS", "Curtains2") is shown in these slots
## and hidden in all others.
const CURTAINS_DRAWN_TIMES := ["Evening", "Night", "Bedtime"]

## Interiors only: shows every CURTAINS node at Evening / Night / Bedtime, hides it in the
## Morning and Afternoon.
func _apply_curtains(time: String) -> void:
	var drawn := time in CURTAINS_DRAWN_TIMES
	for node in find_children("*", "CanvasItem", true, false):
		if node.name.to_upper().begins_with("CURTAINS"):
			(node as CanvasItem).visible = drawn

## TWEAKABLE -- seconds the new day's music takes to fade up after "The next morning...".
const WAKE_BGM_FADE_IN := 2.0

func _ready():
	# Time moves on as maps load too, so any points still waiting (a fish banked just before a
	# quit, say) land before anything below reads the time.
	GameState.settle_time_points()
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
	# Read now: both are cleared below. A door keeps the clock on screen across the fade; every
	# other arrival slides it in.
	var clock_slides_in: bool = from_battle or is_sleep_wakeup or GameState.use_spawn_position \
			or GameState.reopen_menu_overlay or MapManager.time_fade_in_pending
	var time_fade_in: bool = MapManager.time_fade_in_pending
	MapManager.time_fade_in_pending = false

	# For sleep: add a black overlay to the UI layer immediately so the scene is
	# covered on the first rendered frame, then fade it out after setup completes.
	# For all other transitions: snap root to transparent so it fades in normally.
	var _sleep_overlay: ColorRect = null
	if is_sleep_wakeup:
		_sleep_overlay = ColorRect.new()
		_sleep_overlay.color = Color.BLACK
		_sleep_overlay.size = get_viewport().get_visible_rect().size
		_sleep_overlay.position = Vector2.ZERO
		_ui_layer.add_child(_sleep_overlay)
	else:
		get_tree().root.set("modulate", Color(1, 1, 1, 0))

	_setup_doors()
	_setup_time_of_day_grade()
	_scene_setup()
	if uses_time_of_day() or uses_interior_grade():
		TimeOfDayGrade.style_lights(self, GameState.clock_hours())
	if not uses_time_of_day():
		_apply_curtains(GameState.get_time())

	var scene_path := get_scene_path()
	var arrival_door := _find_arrival_door(GameState.entering_from)

	# ISSUE #100 FIX: every branch below is fed by a ONE-SHOT flag, but each used to clear only its own
	# flag — so whenever a higher-priority branch won, the loser's flag survived into the next map load
	# and hijacked that spawn instead ("spawns are whack all over"). The worst offender was
	# entering_from: a door key with no matching entry in the destination fell through to the default
	# spawn and left the key set, so the NEXT map that happened to define that key teleported the
	# player to it. Resolve first, then consume ALL of them unconditionally.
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
	# returning_from_battle is deliberately NOT cleared here: MapManager.initialise() below still needs
	# it to respawn the opponent that was just fought, to resolve opponent_defeated spawn conditions,
	# and to show the post-battle dialogue. It clears the flag itself in _handle_battle_return(). 	
	# (The old code cleared it in the battle branch — i.e. BEFORE initialise — so whenever that branch
	# actually won, all three of those behaviours silently no-op'd.)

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

	if MapManager.sail_arrival_pending:   # ISSUE #567
		MapManager.sail_arrival_pending = false
		_sail_arrival()

	# AFFECTION: the follower is paid for every whole hour it has spent with you since last time.
	PokemonAffection.credit_hours()
	# EVOLUTION: one waiting from the match just won plays once the battle-return fade is done
	# and any medal from the match has been shown (it waits on BaseMapScene.medals_waiting()).
	if PokemonEvolution.has_pending():
		PokemonEvolution.run_pending(self)
	_medal_watch()   # MEDALS: announces anything earned since the player last heard (runs on, waits its turn)
	PokemonCare.watch(self)   # HUNGER, Pokémon leaving, affection level ups (runs on, waits its turn)

	# Stepping outside counts toward the café breakfast reminder calls.
	if came_outside:
		CafeBreakfastCutscene.note_exterior_return()
		RegistrationReminders.note_exterior_return()   # and the day-3 registration calls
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

	# ISSUE #53 FIX: reopen the main-menu overlay on top of the freshly-reloaded map when returning
	# from a sub-menu, so the transparent menu shows the world map behind it instead of black.
	if GameState.reopen_menu_overlay:
		GameState.reopen_menu_overlay = false
		_open_menu_overlay()

# ============================================================
# CAMERA ROOM — interiors keep the camera inside the room
# ============================================================
# The outdoor maps (the ones with a time of day) leave the camera free. Every interior
# fences it in to the room's tiles, grown by camera_room_margin() world px, so walking
# to a wall no longer drags half a screen of black into view. A map can override
# get_camera_room() outright when its tiles are not the room (e.g. scenery outside).

## TWEAKABLE per map: how far past the outermost tiles the camera may look.
func camera_room_margin() -> float:
	return 8.0


## The rect the camera stays inside, world px. Rect2() = no limits.
func get_camera_room() -> Rect2:
	if uses_time_of_day():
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
	return room.grow(camera_room_margin())


func _apply_camera_room() -> void:
	if _player != null and _player.has_method("set_camera_room"):
		_player.set_camera_room(get_camera_room())


func _exit_tree():
	if get_tree().node_added.is_connected(_on_node_added_grade):
		get_tree().node_added.disconnect(_on_node_added_grade)
	# ISSUE #57: snapshot NPC/opponent positions before this map unloads (battle, sub-menu, door) so
	# they resume from where they were instead of teleporting back to their data-file spawn on reload.
	MapManager.capture_actor_positions()
	# ISSUE #53: never leave a freed map registered as the menu overlay host.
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

## TWEAKABLE: clear gap in px between the player's collision box and the door's, so
## arriving never overlaps the door and bounces the player straight back out.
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

# ISSUE #97: the OPPONENTS/NPCS container is the parent every NPC and opponent is spawned into, so
# their data-file positions are relative to it. This used to look only at the scene root, which meant
# dragging the container under another node in the editor silently fell through to the runtime
# fallback below — a fresh container at (0,0) — and every actor in that map spawned offset by the
# container's position (this is exactly how the Card Mart shopkeeper ended up off in the corner
# instead of behind his counter). The lookup is now recursive and warns when it finds the container
# somewhere other than the root, so the next accidental reparent is visible instead of silent.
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
	# A scripted walk is a tween, not physics, so it sails straight over door areas. A
	# door firing mid-cutscene swaps the scene out from under the cutscene's awaits.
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

	# A door may point at a map that is not built yet (the Train Station's endgame
	# platforms): it stays inert until that scene exists.
	var target: String = nearest_shape.get_meta("target_scene", "")
	if target == "" or not ResourceLoader.exists(target):
		return

	var locked_text := _locked_door_text(target.get_file().get_basename())
	if locked_text != "":
		MapManager._show_message_with_ok(locked_text)
		return

	if not _on_before_door_transition(body, target):
		return

	GameState.save_player_direction(body.get_current_direction())
	body.lock_movement()
	GameState.entering_from = get_scene_path().get_file().get_basename()

	# The waves go down with the picture rather than cutting dead on the scene change.
	get_tree().call_group(MAP_AMBIENCE_GROUP, "silence", 0.5)
	var tween := create_tween()
	tween.tween_property(get_tree().current_scene, "modulate", Color.BLACK, 0.5)
	tween.tween_callback(func():
		SceneCache.change_scene(target)
	)

# ============================================================
# INPUT — main menu shortcut
# ============================================================

var _menu_canvas_layer: CanvasLayer = null
var _menu_instance: Node = null

func _input(event: InputEvent) -> void:
	# The debug placement editor owns every key while it is open -- Escape closes
	# the tool rather than opening the menu behind it, and Enter saves rather than
	# opening the menu. Both handlers are _input(), so this defers explicitly
	# instead of depending on which node the viewport happens to reach first.
	if MapManager.is_placement_tool_open() or MapManager.is_debug_menu_open():
		return

	# A dialog on screen owns Escape: it answers NO on a Yes/No question and
	# dismisses a plain message, rather than opening the main menu behind it.
	# Space/Enter reach the same box through the player's ui_accept path, which
	# runs later (_unhandled_input) — they only have to be kept out of the menu
	# shortcut below. Handled here rather than in the player script because the
	# menu shortcut lives here and would otherwise win the press.
	if UIInput.is_cancel(event) and MapManager.wants_message_input():
		get_viewport().set_input_as_handled()
		MapManager.handle_message_cancel()
		return
	# ISSUE #460: Left / Right move the Yes/No highlight on a question.
	if MapManager.wants_message_input() and UIInput.is_nav_event(event):
		if MapManager.handle_message_nav(UIInput.nav_direction(event)):
			get_viewport().set_input_as_handled()
			return
	# ISSUE #501: WASD walk the player, so they move the docked action list (and the Yes / No
	# highlight) too - they used to do nothing while a Pokémon's menu was up.
	if MapManager.wants_message_input() and not MapManager._renaming and event is InputEventKey 			and event.pressed and not event.is_echo():
		var wasd := {KEY_W: Vector2i.UP, KEY_S: Vector2i.DOWN, KEY_A: Vector2i.LEFT, KEY_D: Vector2i.RIGHT}
		var kc: Key = (event as InputEventKey).keycode
		if wasd.has(kc) and MapManager.handle_message_nav(wasd[kc]):
			get_viewport().set_input_as_handled()
			return

	# A cutscene owns the screen: no main menu until it hands control back. The
	# message-box branch above still runs first, so Escape keeps advancing the
	# cutscene's own dialogue.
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

## MEDALS: tells the player about medals (or new grades) earned since they last heard. Runs for as long
## as the map is up: whenever something medal-worthy was written (GameState.medals_dirty - the check
## scans the card files, hence the flag) and nothing else has the screen (the battle-return fade, a
## cutscene, an open message), it checks and announces each one with its art, once.
##
## INPUT LOCK (user rule): the moment a medal is earned, ALL player control is shut off
## (MapManager.hard_lock "medal") until its screen has appeared and gone. Anything already on
## screen (a message, the battle-return fade, an evolution already PLAYING) finishes first - a
## message can still be read and closed - then the medal shows, then control comes back.
## ORDER (user rule): after a match the MEDAL comes first, then the evolution - the medal takes
## the screen (the black dim), the evolution plays out on the map after it. PokemonEvolution
## waits while medals_waiting(). The awards are taken as
## soon as GameState.medals_dirty says to look, and wait in _queued_medals (static: a map change
## in between hands them to the next map, still locked).
## TWEAKABLE: poll rate, and the beat before a notice.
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
	# and crying, a fishing cast holds where it is and the sea fades out. Undone in
	# _close_menu_overlay(); a scene change out of the menu instead clears it in
	# MapManager.initialise().
	MapManager.set_overworld_paused(true)

	# The match zoom: the map is screenshotted, zoomed in on the player and blurred, then the
	# menu is built UNDER that picture (its own ground is the same picture - MenuBackdrop) and
	# the overlay fades away, so only the tiles appear. Awaitable: callers that need
	# _menu_instance straight after (the intro walkthrough) await this.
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

	# ISSUE #53 FIX (retest): register as the overlay host so the main menu can open sub-menus as
	# further overlays on top of this still-loaded map, instead of swapping the whole scene out.
	GameState.menu_overlay_host = self

func _close_menu_overlay() -> void:
	# The blurred backdrop covers the menu, the menu goes, then the picture un-zooms back into
	# the paused (so unchanged) map. Everything below runs once the map is back in view.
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
	# ISSUE #100 FIX: _open_menu_overlay() saves a menu-return position so a full scene change back into
	# this map lands the player where they opened the menu. Since ISSUE #53 the overlay closes WITHOUT
	# a scene change, so nothing ever consumed that state — it sat in GameState forever and won the
	# spawn-resolution race in _ready() (it is checked first). Every later load of this same scene —
	# returning from a battle, walking back in through a door — then teleported the player to that stale
	# spot instead of the spot in front of the trainer / the doorway. The state has served its purpose
	# the moment the overlay closes in place, so drop it here.
	if GameState.has_menu_return_state and GameState.menu_return_scene_path == get_scene_path():
		GameState.clear_menu_return_state()
	MapManager.set_overworld_paused(false)
	_player.unlock_movement()
	# ISSUE #446: the escape menu's shared track is on the global player now -- drop it so
	# a map with no music of its own does not carry the menu theme out into the world.
	SoundManagerScript.stop_bgm()
	_start_map_bgm()   # ISSUE #417
	# Packs opened from a menu over this map count towards the clock: same rule as a fish.
	MapManager.apply_time_on_map()

# ============================================================
# SUB-MENU OVERLAYS (ISSUE #53)
# ============================================================
# The map scene used to be unloaded whenever a sub-menu (deck/costume/coin/sleeves/options/info) was
# opened, so coming back to the main menu meant reloading the whole world from scratch — a long black
# screen. The only thing a sub-menu can actually change about the overworld is the player's sprite,
# so the map now stays loaded underneath: sub-menus are pushed as another CanvasLayer over it and the
# main menu layer is merely hidden. Closing a sub-menu is then instant, and the player sprite is
# refreshed in case the Costume menu changed it.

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
		# ISSUE #130: and it must stop PLAYING, or its theme runs under the sub-menu's own track.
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
		if _menu_instance.has_method("resume_music"):   # ISSUE #130
			_menu_instance.resume_music()
	# ISSUE #319: the menu only predicts in its _ready, which does not re-run when it is
	# merely re-shown. Top the pools back up for the next pick (skips anything cached).
	SceneCache.predict_menu_screens.call_deferred()
	# The Costume sub-menu can change the player's sprite; push it onto the live player node since
	# the map is no longer reloaded.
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
	# Before grading, so the boat tiles it lifts into their own layers keep their boat material.
	if not interior:
		WorldBoatBob.setup(self)
	TimeOfDayGrade.grade_tree(self, self)
	get_tree().node_added.connect(_on_node_added_grade)


## The clock moved but the slot did not (a fish), so the map stays up: nudges the colour and the
## lights to the new time. The clock itself keeps up by reading GameState.
func refresh_time_visuals() -> void:
	if not uses_time_of_day() and not uses_interior_grade():
		return
	TimeOfDayGrade.apply_clock(GameState.clock_hours(), GameState.get_time(), not uses_time_of_day())
	TimeOfDayGrade.style_lights(self, GameState.clock_hours())


# ============================================================
# OVERWORLD CLOCK — see Overworld_Clock.gd
# ============================================================

## TWEAKABLE -- seconds after waking before the clock slides in (the morning fade-up is 1.5).
const CLOCK_WAKE_DELAY := 1.5
## TWEAKABLE -- seconds the map takes to fade up after a fish moved the time slot on.
const TIME_FADE_IN_SECONDS := 0.6

## `peek`: show it straight away (back from a battle) even if the time did not move -- a
## time change peeks on its own. Otherwise it stays hidden until something triggers it.
func _add_clock(slides_in: bool, delay: float = 0.0, peek: bool = false) -> void:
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
