class_name NpcFishCatch
extends Node2D

# ============================================================
# A FISHING CHARACTER LANDS ONE
# ============================================================
# Every character with `"fishing": true` now and then (WAIT_MIN..WAIT_MAX seconds, and
# only while they are on screen with their rod out and nobody is talking to them) gets a
# bite of their own:
#
#   [!] over their head -> the Pokémon bursts out of the water on the end of the line
#   and is swung up to the rod tip exactly like a player catch -> they react (one jump in
#   shock, two jumps of joy, or turning to show it to whoever is stood nearby) -> it
#   hops off the line and dives back in.
#
# They cannot be talked to while it plays (WorldObjectBase.fish_catch_busy). The species
# comes off the nearest fishing spot's table for the time of day; nothing on the table at
# this hour = no bite.
#
# Driven by _process, never by awaits: the player can walk through a door half way, and
# the whole rig is freed with the map.
# ============================================================

const WAIT_MIN := 70.0
const WAIT_MAX := 200.0
## Off screen, mid-talk, rod away: look again this soon.
const RETRY_MIN := 4.0
const RETRY_MAX := 10.0
## Nothing would bite here at this hour: look again after the next long wait.
const NO_FISH_SPECIES := ""
## A map with no fishing spot at all still has something in it.
const FALLBACK_SPECIES := "129_Magikarp"

## How far past the resting rod tip the line meets the water, world px: the first point
## that far out or further that is inside the nearest fishing spot's water (WATER_IN px
## in from its edge), looked for up to LINE_REACH out; LINE_OUT itself without one.
const LINE_OUT := 30.0
const LINE_REACH := 140.0
const WATER_IN := 8.0
const ROD_SWING_TIME := 0.12
const AFTER_EMOTE := 0.15
const HANG_BEFORE := 0.35
const HANG_AFTER := 0.45

const JUMP_SHOCK := {"height": 7.0, "time": 0.34, "count": 1, "hold": 0.55}
const JUMP_JOY   := {"height": 4.5, "time": 0.24, "count": 2, "hold": 0.4}
## Turning to show it off: anyone within this of them (world px).
const SHOW_RANGE := 150.0
const SHOW_HOLD := 1.3

enum Phase { EMOTE, YANK, HANG, REACT, HANG_AFTER, HOP, SINK }

var _who: WorldObjectBase = null
var _dir := "down"
var _vertical := true
## The way they face while holding the rod -- the water, or someone they are showing it to.
var _hold := "down"
var _species := ""
var _shiny := false
var _phase := Phase.EMOTE
var _t := 0.0

var _rod: Sprite2D = null
var _line: Line2D = null
var _bobber: Sprite2D = null
var _bobber_frame := 0
var _caught: Sprite2D = null
var _caught_cell := Vector2.ZERO
var _caught_scale := FishingMinigame.CAUGHT_BASE_SCALE
var _caught_row := 1
var _caught_bbox := Rect2()
var _sprite_base := Vector2.ZERO

var _react := ""
var _react_time := 0.0
var _show_facing := ""
var _turned_back := false
var _water := Vector2.ZERO
var _hop_from := Vector2.ZERO
var _hop_turned := false
var _water_material: ShaderMaterial = null
var _water_y := 0.0
var _sink_from := 0.0
var _sink_distance := 0.0


# ============================================================
# STARTING ONE
# ============================================================

static func next_wait() -> float:
	return randf_range(WAIT_MIN, WAIT_MAX)


static func retry_wait() -> float:
	return randf_range(RETRY_MIN, RETRY_MAX)


## Rod out, nobody talking to them, nothing else on, and in view.
static func can_start(who: WorldObjectBase) -> bool:
	if who == null or not is_instance_valid(who) or not who.is_inside_tree():
		return false
	if not who.rod_out() or who.fish_catch_busy:
		return false
	if MapManager.cutscene_active:
		return false
	if MapManager.message_panel != null and is_instance_valid(MapManager.message_panel) \
			and MapManager.message_panel.visible:
		return false
	var on_screen := who.get_global_transform_with_canvas().origin
	return who.get_viewport().get_visible_rect().grow(-24.0).has_point(on_screen)


## What bites for `who` right now: the nearest fishing spot's table, weighted.
static func pick_species(who: WorldObjectBase) -> String:
	var spots := FishingData.spots_for(MapManager._map_data)
	if spots.is_empty():
		return FALLBACK_SPECIES
	var spot := FishingData.spot_at(MapManager._map_data, who.global_position)
	var total := 0.0
	var rows: Array = []
	for row in FishingData.current_table(spot):
		if row is Dictionary and float(row.get("percent", 0)) > 0.0 and str(row.get("species", "")) != "":
			rows.append(row)
			total += float(row["percent"])
	var r := randf() * total
	for row: Dictionary in rows:
		r -= float(row["percent"])
		if r <= 0.0:
			return str(row["species"])
	return NO_FISH_SPECIES


## Plays one catch on `who`: `species`, or whatever is biting. False when nothing bites there at this hour.
static func play(who: WorldObjectBase, species: String = "") -> bool:
	if species == "":
		species = pick_species(who)
	if species == NO_FISH_SPECIES:
		return false
	var c := NpcFishCatch.new()
	c._who = who
	c._species = species
	who.get_parent().add_child(c)
	return true


## DEL menu: the nearest fishing character with their rod out, on screen or not.
static func nearest_fisher(from: Vector2, tree: SceneTree) -> WorldObjectBase:
	var best: WorldObjectBase = null
	var best_d := INF
	for group in ["npcs", "opponents"]:
		for n in tree.get_nodes_in_group(group):
			if n is WorldObjectBase and n.rod_out() and not n.fish_catch_busy:
				var d: float = from.distance_to(n.global_position)
				if d < best_d:
					best_d = d
					best = n
	return best


# ============================================================
# THE SCENE
# ============================================================

func _ready() -> void:
	z_as_relative = false
	_dir = _who.pinned_dir()
	_vertical = _dir == "up" or _dir == "down"
	_hold = _dir
	_shiny = OverworldPokemonData.roll_shiny()
	_sprite_base = _who.animated_sprite.position
	_who.begin_fish_catch()
	_build_rig()
	SpeechEmote.play(_who, "!")


func _process(delta: float) -> void:
	if _who == null or not is_instance_valid(_who):
		queue_free()
		return
	_t += delta
	_place_rod()
	match _phase:
		Phase.EMOTE:
			if _t >= SpeechEmote.POP_TIME + SpeechEmote.HOLD_TIME + SpeechEmote.FADE_TIME + AFTER_EMOTE:
				_haul_out()
		Phase.YANK:
			_process_yank(delta)
		Phase.HANG:
			if _t >= HANG_BEFORE:
				_start_reaction()
		Phase.REACT:
			_process_reaction()
		Phase.HANG_AFTER:
			if _t >= HANG_AFTER:
				_start_hop()
		Phase.HOP:
			_process_hop(delta)
		Phase.SINK:
			_process_sink()
	if _phase in [Phase.HANG, Phase.REACT, Phase.HANG_AFTER]:
		# Hanging off the tip wherever the rod goes -- up with a jump, round with a turn.
		_place_bobber(_tip_park())
	if _phase in [Phase.YANK, Phase.HANG, Phase.REACT, Phase.HANG_AFTER]:
		_carry_caught()
	_update_line()


func _set_phase(next: Phase) -> void:
	_phase = next
	_t = 0.0


# ------------------------------------------------------------
# 1. out of the water and up the line
# ------------------------------------------------------------

func _haul_out() -> void:
	var water := _water_point()
	_water = water
	_splash(water, "huge")
	_sfx("caught")
	SoundManagerScript.play_cry(_species)
	_line.visible = true
	_bobber.visible = true
	_place_bobber(water)
	_build_caught(water)
	var swing := _rod.create_tween()
	swing.tween_property(_rod, "rotation_degrees",
			float(FishingMinigame.ROD_RAISED_ANGLE.get(_dir, 0.0)), ROD_SWING_TIME)
	_set_phase(Phase.YANK)


func _process_yank(delta: float) -> void:
	var tip := _tip_park()
	var to_tip := tip - _bobber.global_position
	var step := FishingMinigame.CATCH_YANK_SPEED * delta
	if to_tip.length() <= step:
		_place_bobber(tip)
		_set_phase(Phase.HANG)
		return
	_place_bobber(_bobber.global_position + to_tip.normalized() * step)


# ------------------------------------------------------------
# 2. the reaction
# ------------------------------------------------------------

func _start_reaction() -> void:
	var options := ["shock", "joy"]
	_show_facing = _show_off_facing()
	if _show_facing != "":
		options.append("show")
	_react = options[randi() % options.size()]
	_turned_back = false
	match _react:
		"shock":
			_jumps(JUMP_SHOCK)
		"joy":
			_jumps(JUMP_JOY)
		"show":
			_who.animated_sprite.play("idle_" + _show_facing)
			_pose_rod(_show_facing)
			_react_time = SHOW_HOLD
	_set_phase(Phase.REACT)


func _process_reaction() -> void:
	if _t < _react_time:
		return
	if _react == "show" and not _turned_back:
		_turned_back = true
		_who.animated_sprite.play("idle_" + _dir)
		_pose_rod(_dir)
	_set_phase(Phase.HANG_AFTER)


func _jumps(cfg: Dictionary) -> void:
	var spr := _who.animated_sprite
	var tw := spr.create_tween()
	var half := float(cfg["time"]) * 0.5
	for i in int(cfg["count"]):
		tw.tween_property(spr, "position:y", _sprite_base.y - float(cfg["height"]), half) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(spr, "position:y", _sprite_base.y, half) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_react_time = float(cfg["time"]) * int(cfg["count"]) + float(cfg["hold"])


## The way to turn to show the catch to the nearest person in range -- never the water's
## way or back over their shoulder. "" = nobody to show it to.
func _show_off_facing() -> String:
	var best: Node2D = null
	var best_d := SHOW_RANGE
	for group in ["npcs", "opponents", "player"]:
		for n in get_tree().get_nodes_in_group(group):
			if n == _who or not (n is Node2D):
				continue
			var d: float = _who.global_position.distance_to(n.global_position)
			if d < best_d:
				best_d = d
				best = n
	if best == null:
		return ""
	var diff := best.global_position - _who.global_position
	var facing := ""
	if _vertical:
		facing = "right" if diff.x > 0.0 else "left"
	else:
		facing = "down" if diff.y > 0.0 else "up"
	return facing


# ------------------------------------------------------------
# 3. off the line and back in
# ------------------------------------------------------------

func _start_hop() -> void:
	_caught.rotation_degrees = 0.0
	_hop_turned = false
	_set_caught_row(int(OverworldPokemon.ROWS.get(FishingMinigame._opposite(_dir), 0)))
	_carry_caught()
	_hop_from = _caught.global_position
	_line.visible = false
	_bobber.visible = false
	var swing := _rod.create_tween()
	swing.tween_property(_rod, "rotation_degrees",
			float(FishingMinigame.ROD_REST_ANGLE.get(_dir, 0.0)), ROD_SWING_TIME)
	_set_phase(Phase.HOP)


func _process_hop(_delta: float) -> void:
	var t := clampf(_t / FishingMinigame.HOP_TIME, 0.0, 1.0)
	var height := 0.0
	var travel := 0.0
	if t < FishingMinigame.HOP_RISE:
		height = FishingMinigame.HOP_HEIGHT * sin(PI * 0.5 * (t / FishingMinigame.HOP_RISE))
		travel = 0.08 * t / FishingMinigame.HOP_RISE
	else:
		var fall := (t - FishingMinigame.HOP_RISE) / maxf(0.01, 1.0 - FishingMinigame.HOP_RISE)
		height = FishingMinigame.HOP_HEIGHT * (1.0 - fall * fall)
		travel = 0.08 + 0.92 * fall * fall
	_caught.offset.y = -height / maxf(_caught_scale, 0.01)
	# Lands with its feet where it came out of the water.
	var land := _water - Vector2(0.0, _caught_cell.y * _caught_scale * 0.5)
	_caught.global_position = _hop_from.lerp(land, travel)
	if not _hop_turned and _t >= FishingMinigame.HOP_TURN_TIME:
		_hop_turned = true
		_set_caught_row(int(OverworldPokemon.ROWS.get(_dir, 0)))
	if t >= 1.0:
		_enter_water()


func _enter_water() -> void:
	_caught.offset.y = 0.0
	_water_y = _caught.global_position.y + _caught_cell.y * _caught_scale * 0.5
	_sink_from = _caught.global_position.y
	_sink_distance = (_caught_cell.y + FishingMinigame.WATER_CLEAR_ROWS + FishingMinigame.WATER_FADE_ROWS) * _caught_scale
	_water_material = ShaderMaterial.new()
	_water_material.shader = PokemonSurfacer.water_shader()
	_water_material.set_shader_parameter("water_colour", PokemonSurfacer.WATER_COLOUR)
	_water_material.set_shader_parameter("deep_colour", PokemonSurfacer.DEEP_COLOUR)
	_water_material.set_shader_parameter("tint_rows", 8.0)
	_water_material.set_shader_parameter("above_tint", 0.0)
	_water_material.set_shader_parameter("fade_rows", FishingMinigame.WATER_FADE_ROWS)
	_water_material.set_shader_parameter("reveal_row", _caught_cell.y * 4.0)
	_water_material.set_shader_parameter("reveal_soft", 1.0)
	_caught.material = _water_material
	_update_waterline()
	_splash(Vector2(_caught.global_position.x, _water_y), "big")
	_sfx("splash")
	_set_phase(Phase.SINK)


func _process_sink() -> void:
	var t := clampf(_t / FishingMinigame.SINK_TIME, 0.0, 1.0)
	_caught.global_position.y = _sink_from + snappedf(_sink_distance * t, _caught_scale)
	_update_waterline()
	if t >= 1.0:
		_done()


func _update_waterline() -> void:
	var rows_from_cell_top := (_water_y - _caught.global_position.y
			+ _caught_cell.y * _caught_scale * 0.5) / _caught_scale
	var waterline: float = _caught_row * _caught_cell.y + rows_from_cell_top
	_water_material.set_shader_parameter("waterline_row", waterline)
	_water_material.set_shader_parameter("bottom_row",
			waterline + FishingMinigame.WATER_CLEAR_ROWS + FishingMinigame.WATER_FADE_ROWS)


func _done() -> void:
	_who.animated_sprite.position = _sprite_base
	_who.end_fish_catch()
	queue_free()


# ============================================================
# THE RIG -- rod, line, bobber and the Pokémon, placed as FishingMinigame places them
# ============================================================

func _build_rig() -> void:
	_rod = Sprite2D.new()
	_rod.centered = false
	_rod.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rod.z_as_relative = false
	_rod.z_index = FishingMinigame.ROD_Z
	add_child(_rod)
	_pose_rod(_dir, false)

	_line = Line2D.new()
	_line.width = FishingMinigame.LINE_WIDTH
	_line.default_color = FishingMinigame.LINE_NEUTRAL
	_line.z_as_relative = false
	_line.z_index = FishingMinigame.LINE_Z
	_line.visible = false
	add_child(_line)

	_bobber = Sprite2D.new()
	_bobber.centered = false
	_bobber.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bobber.z_as_relative = false
	_bobber.z_index = FishingMinigame.ROD_Z
	_bobber.visible = false
	add_child(_bobber)
	_bobber_frame = FishingMinigame.BOBBER_CAST_FRAME
	_bobber.texture = FishingArt.bobber_texture(_bobber_frame)
	_bobber.offset = -FishingArt.bobber_anchor(_bobber_frame)


## The rod as the player holds it facing `facing`: raised (a catch on it) or at rest.
func _pose_rod(facing: String, raised: bool = true) -> void:
	_hold = facing
	var vertical := _rod_vertical()
	_rod.texture = FishingArt.rod_texture(vertical)
	_rod.offset = -FishingArt.rod_pivot(vertical)
	var s: float = FishingMinigame.ROD_SCALE
	_rod.scale = Vector2(-s if facing == "left" else s, s)
	var angles: Dictionary = FishingMinigame.ROD_RAISED_ANGLE if raised else FishingMinigame.ROD_REST_ANGLE
	_rod.rotation_degrees = float(angles.get(facing, 0.0))
	_place_rod()


func _rod_vertical() -> bool:
	return _hold == "up" or _hold == "down"


## In their hands -- which go up with them when they jump.
func _place_rod() -> void:
	var lift := _who.animated_sprite.position - _sprite_base
	_rod.global_position = _who.global_position + FishingMinigame.HAND_OFFSET.get(_hold, Vector2.ZERO) + lift


func _rod_tip() -> Vector2:
	return _rod.to_global(FishingArt.rod_tip(_rod_vertical()) + _rod.offset)


## Where the line was in the water: out past the resting rod tip, in the spot's water.
func _water_point() -> Vector2:
	var out := FishingMinigame._dir_vector(_dir)
	if not _vertical:
		out = (out + Vector2.DOWN * FishingMinigame.CAST_DROP).normalized()
	var tip := _rod_tip()
	var spot := FishingData.spot_at(MapManager._map_data, _who.global_position)
	var water := FishingData.region_of(spot).grow(-WATER_IN)
	if water.size.x > 0.0 and water.size.y > 0.0:
		var reach := LINE_OUT
		while reach <= LINE_REACH:
			if water.has_point(tip + out * reach):
				return tip + out * reach
			reach += 2.0
	return tip + out * LINE_OUT


func _place_bobber(waterline: Vector2) -> void:
	_bobber.global_position = waterline


func _tip_park() -> Vector2:
	var drop := FishingArt.bobber_anchor(_bobber_frame).y - FishingArt.bobber_top(_bobber_frame).y
	return _rod_tip() + Vector2(0.0, drop)


func _update_line() -> void:
	if not _line.visible:
		return
	var tie := _bobber.to_global(FishingArt.bobber_top(_bobber_frame) + _bobber.offset)
	_line.points = PackedVector2Array([to_local(_rod_tip()), to_local(tie)])


func _build_caught(at: Vector2) -> void:
	var sheet: Texture2D = load(OverworldPokemonData.sheet_path(_species, _shiny))
	if sheet == null:
		return
	_caught = Sprite2D.new()
	_caught.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_caught.z_as_relative = false
	_caught.z_index = FishingMinigame.CAUGHT_Z
	_caught_cell = Vector2(sheet.get_width() / 4.0, sheet.get_height() / 4.0)
	var big := OverworldPokemonData.species_big_fish(_species)
	var water_size := FishingArt.fish_size(0, big).y / FishingArt.fish_size(0, false).y \
			* float(OverworldPokemonData.fish_stats(_species)["fish_size"]) * FishingData.roll_fish_size()
	_caught_scale = FishingMinigame.CAUGHT_BASE_SCALE * FishingMinigame.caught_size_factor(water_size)
	_caught.scale = Vector2(_caught_scale, _caught_scale)
	_caught.rotation_degrees = 90.0
	add_child(_caught)
	_set_caught_row(1)
	_caught.global_position = at
	PokemonGlow.attach(self, _caught, _species)


func _set_caught_row(row: int) -> void:
	if _caught == null:
		return
	_caught_row = row
	var atlas := AtlasTexture.new()
	atlas.atlas = load(OverworldPokemonData.sheet_path(_species, _shiny))
	atlas.region = Rect2(0.0, row * _caught_cell.y, _caught_cell.x, _caught_cell.y)
	atlas.filter_clip = true
	_caught.texture = atlas
	_caught_bbox = _opaque_bbox(atlas.atlas, row)


func _opaque_bbox(sheet: Texture2D, row: int) -> Rect2:
	var box := Rect2(Vector2.ZERO, _caught_cell)
	var img := sheet.get_image()
	if img == null:
		return box
	if img.is_compressed():
		img.decompress()
	var cell_w := int(_caught_cell.x)
	var cell_h := int(_caught_cell.y)
	var top := row * cell_h
	var lo := Vector2i(cell_w, cell_h)
	var hi := Vector2i(-1, -1)
	for y in cell_h:
		for x in cell_w:
			if top + y >= img.get_height() or x >= img.get_width() or img.get_pixel(x, top + y).a <= 0.0:
				continue
			lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
			hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return box
	return Rect2(Vector2(lo), Vector2(hi - lo + Vector2i.ONE))


## The top of its visible pixels on the bottom of the bobber, centred under it.
func _carry_caught() -> void:
	if _caught == null or not is_instance_valid(_caught):
		return
	var target := _bobber.to_global(FishingArt.bobber_low(_bobber_frame) + _bobber.offset)
	var basis := Transform2D(_caught.rotation, Vector2.ZERO)
	var centre := _caught_cell * 0.5
	var lo_x := INF
	var hi_x := -INF
	var top_y := INF
	for corner in [_caught_bbox.position, Vector2(_caught_bbox.end.x, _caught_bbox.position.y),
			Vector2(_caught_bbox.position.x, _caught_bbox.end.y), _caught_bbox.end]:
		var offset: Vector2 = basis.basis_xform((corner - centre) * _caught_scale)
		lo_x = minf(lo_x, offset.x)
		hi_x = maxf(hi_x, offset.x)
		top_y = minf(top_y, offset.y)
	_caught.global_position = target - Vector2((lo_x + hi_x) * 0.5, top_y)


func _splash(at: Vector2, tier: String) -> void:
	var cfg: Dictionary = FishingMinigame.FIGHT_SPLASH[tier]
	WaterRipples.fire(get_parent(), at, float(cfg["ripple"]), float(cfg["rings"]), FishingMinigame.SPLASH_Z - 1)
	PixelBurst.fire(get_parent(), at, PokemonSurfacer.SPLASH_COLOURS,
			int(cfg["count"]), float(cfg["speed"]), float(cfg["width"]), FishingMinigame.SPLASH_Z)


func _sfx(key: String) -> void:
	var path: String = FishingMinigame.SFX.get(key, "")
	if path != "" and ResourceLoader.exists(path):
		SoundManagerScript.play_sfx_from_path(path)
