class_name PokemonEvolution
extends Node2D

## EVOLUTION (2026-11-24): your follower evolving, on the map, the way the handheld games do it.
##
##   "What? Spike is evolving!"                      (its name pill, OK to go on)
##   it flashes to white and a glow builds around it - the glow slowly breathes (grows and
##     shrinks) and shifts from white to a pale blue and back as it does
##   it flickers between its own white silhouette and the evolution's, faster and faster
##   it settles as the evolution's silhouette, the glow swells and BURSTS like energy
##     (blue pixels thrown outward from all around it, a white screen flash), the colour
##     comes back
##   "Congratulations! Your Spike evolved into Metapod!"   (the new species' cry)
##
## WHEN: after a match you WIN, AFTER any medal earned with it (user rule: the medal first - it
## takes the screen - then the evolution on the map). GameState.record_match_result asks
## check_after_win(); a hit is held in _pending until the map loads (BaseMapScene._ready calls
## run_pending, which waits for the battle-return fade and BaseMapScene.medals_waiting()). The
## whole time it holds MapManager.hard_lock("evolution") - nothing can be pressed but the
## lines' OK. A medal earned WHILE it plays waits for it (is_playing()).
##
## WHAT IT EVOLVES INTO: evolutions_of() reads Pokemon_Evolutions.json (made from the card
## data's evolvesFrom plus everything the cards can't know - forms, babies, later generations). The RULES for when are the CSV's
## Evolution column (PokemonPrefs.evolution_of) - NOT implemented yet: the user fills the
## column in first. Until then only the DEL menu evolves anything ("Evolve follower now" /
## "Evolve after the next win").
##
## The data side is PokemonHome.evolve(): it gets a new ID for its new species everywhere
## (follower, home list, flags - nickname, shiny, affection and counts carry over).
##
## SPEED (user 2026-11-24): every time below was halved from the first version - twice as quick.

# ---- TWEAKABLES -------------------------------------------------------------
## The first line ("" = no line, straight into the animation). %s = its name.
const EVOLVING_LINE := "What? %s is evolving!"
## The last line. %s = its name before, %s = the new species.
const EVOLVED_LINE := "Congratulations! Your %s evolved into %s!"
## Seconds: the beat after the battle-return fade before it starts; the flash to white.
const START_BEAT := 0.2
const FLASH_IN_TIME := 0.4
## The flicker between the two silhouettes: seconds per silhouette at the start and at the
## end (it speeds up between them), and how long the flicker lasts in all.
const SWAP_START := 0.21
const SWAP_END := 0.0225
const SWAP_TOTAL := 1.7
## The glow: its colour, its size (world px across) at rest, how much it swells before the burst.
const GLOW_COLOUR := Color(1.0, 0.96, 0.78)
const GLOW_SIZE := 56.0
const GLOW_SWELL := 2.0
const SWELL_TIME := 0.275
## The glow's breathing the whole time it is up: one grow-and-shrink takes GLOW_PULSE_PERIOD
## seconds and changes its size by +/- GLOW_PULSE_AMOUNT (0.1 = 10%). As it grows it shifts
## from GLOW_COLOUR to GLOW_PULSE_COLOUR, and back as it shrinks. The glow is ADDED onto the
## map, so this is bluer than it looks: on screen it reads as a very pale, washed-out light
## blue (a paler value barely shows over the warm floors).
const GLOW_PULSE_PERIOD := 1.1
const GLOW_PULSE_AMOUNT := 0.1
const GLOW_PULSE_COLOUR := Color(0.45, 0.68, 1.0)
## After the burst the glow blows out to this many times its swelled size while it fades.
const POP_SCALE := 2.6
const POP_TIME := 0.175
## THE BLUE PIXELS at the burst: how many, where they start (a ring round the Pokémon, as a
## fraction of its frame size: 0.5 = its edge), their speed outward (world px/s), how quickly
## they slow (per second), how long they last (a random life in this range, fading out), and
## their size (world px; some come out BURST_BIG_SIZE). One colour per pixel from the list.
const BURST_PIXELS := 160
const BURST_RING_MIN := 0.25
const BURST_RING_MAX := 0.55
const BURST_SPEED_MIN := 45.0
const BURST_SPEED_MAX := 150.0
const BURST_DRAG := 2.2
const BURST_LIFE_MIN := 0.45
const BURST_LIFE_MAX := 0.9
const BURST_PIXEL_SIZE := 1.5
const BURST_BIG_SIZE := 2.5
const BURST_BIG_CHANCE := 0.3
const BURST_COLOURS := [
	Color(0.86, 0.93, 1.0),    # near-white blue
	Color(0.68, 0.84, 1.0),    # light
	Color(0.50, 0.76, 1.0),
	Color(0.42, 0.86, 1.0),    # light cyan-blue
	Color(0.27, 0.60, 1.0),    # saturated
	Color(0.15, 0.45, 0.98),
	Color(0.10, 0.32, 0.90),   # deep
]
const SCREEN_FLASH_ALPHA := 0.85
const SCREEN_FLASH_TIME := 0.275
## Seconds after the burst before its colour starts coming back, how long that takes, then a
## beat before the last line.
const COLOUR_BACK_DELAY := 0.075
const COLOUR_BACK_TIME := 0.35
const END_BEAT := 0.175
## Drawn over the map's Pokémon and people.
const FX_Z := 60
# -----------------------------------------------------------------------------

const FLASH_SHADER := """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a * COLOR.a);
}
"""

static var _pending: Dictionary = {}
static var _running: bool = false
static var _playing: bool = false
## DEL menu: the next match you win evolves your follower into its first evolution.
static var debug_after_next_win: bool = false
## Recordings only (Gif_Director): no "is evolving" / "evolved" lines, just the animation.
static var silent: bool = false
static var _evo_map: Dictionary = {}
static var _evo_map_built: bool = false
static var _shader: Shader = null

var _old: Sprite2D = null
var _new: Sprite2D = null
var _glow: Sprite2D = null
## The glow's size and alpha WITHOUT the breathing (the tweens move these; _process adds the
## pulse and the white-to-blue shift on top).
var _glow_base: Vector2 = Vector2.ZERO
var _glow_alpha: float = 0.0
var _pulse_t: float = 0.0
## A group merge already turned it white: the evolution starts from the silhouette.
var _start_white: bool = false


# ============================================================
# DATA
# ============================================================

## The species this one evolves into (species keys, "010_Caterpie" -> ["011_Metapod"]), from
## EVOLUTIONS_PATH: built from the card data's evolvesFrom plus forms, babies and every line
## after the card era (2026-11-25), and hand-editable. Read once.
const EVOLUTIONS_PATH := "res://NPC_and_Opponent_Data/Pokemon/Pokemon_Evolutions.json"

## The whole map {from: [into...]} (the debug report walks it).
static func _evo_map_or_load() -> Dictionary:
	evolutions_of("")
	return _evo_map


static func evolutions_of(species_key: String) -> Array:
	if not _evo_map_built:
		_evo_map_built = true
		_evo_map = {}
		if FileAccess.file_exists(EVOLUTIONS_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(EVOLUTIONS_PATH))
			if parsed is Dictionary and parsed.get("evolutions") is Dictionary:
				_evo_map = parsed["evolutions"]
			else:
				push_error("PokemonEvolution: %s has no \"evolutions\" object" % EVOLUTIONS_PATH)
		else:
			push_error("PokemonEvolution: no %s" % EVOLUTIONS_PATH)
	return (_evo_map.get(OverworldPokemonData.species_of(species_key), []) as Array).duplicate()


## Can your Pokémon `species_key` (an ID) become `into` right now? Not when `into` has no
## overworld art. Owning another `into` already is fine (each Pokémon has its own ID).
static func can_evolve_into(species_key: String, into: String) -> bool:
	if into == "" or into == PokemonHome.species_of(species_key):
		return false
	return ResourceLoader.exists(OverworldPokemonData.sheet_path(into))


# ============================================================
# EVOLUTION RULES (2026-12-01) -- the "Legends Arceus" way
# ============================================================
# Nothing evolves on its own any more: when a Pokémon's rules are met, its action menu
# (MapManager._pokemon_menu_items) grows a rainbow EVOLVE row. The rule for becoming T is
# the CSV Evolution cell ON T's ROW (PokemonPrefs.evolution_rule_of), so a split line keeps
# one rule per branch. A cell is one or more conditions joined by "+" "&" "and" ";" or ",",
# ALL of which must hold:
#   Fire Stone / Linking Cord / Up-Grade ...  that item is in the bag (used up on evolving).
#                                    "Trade" and "Link Cable" mean the Linking Cord.
#   Affection 5                      affection level 5 or more (0-7). "Affection" alone = AFFECTION_DEFAULT.
#   Wins 10                          10 matches won with it following, since it last evolved.
#   Morning / Afternoon / Evening / Night / Bedtime   only in that time slot; Day = Morning or
#                                    Afternoon, Night includes Bedtime. Several = any of them.
#   Group 3                          GROUP EVOLUTION (2026-12-01): you're in the house and N of
#                                    this species (the one you speak to + N-1 more of YOURS) are in
#                                    the room - a follower counts. They gather, cry, glow white and
#                                    merge into one (PokemonHome.merge_group), then it evolves.
#                                    Dugtrio = Group 3, Metang / Metagross = Group 2.
#   Southern Island                  only on the Southern Island map (SOUTHERN_ISLAND_MAPS) - the
#                                    Alolan split evolutions (Alolan Exeggutor / Marowak).
#   Ice Map                          only on the ice map (ICE_MAPS) - the Hisuian split evolutions.
#   With Remoraid                    at home, with one of YOUR Remoraid in the same room. Nobody
#                                    merges (Mantyke -> Mantine). Any species name works.
#   Fish 38                          38 fish landed with it following, since it last evolved
#                                    (flag stage_fish - Finizen -> Palafin).
#   Spare                            never from the menu: it comes free with another evolution
#                                    (Shedinja turns up at home when Nincada evolves - SPARES).
#   MISSING / blank                  never (special in-game situations still to be invented).
# Anything else is reported once (push_warning) and counts as not met.

## TWEAKABLE: the level "Affection" means when the cell gives no number.
const AFFECTION_DEFAULT := 5
## TWEAKABLE: the map data names that count as the Southern Island (the map isn't built yet,
## so "Southern Island" rules can't be met until one of these exists).
const SOUTHERN_ISLAND_MAPS := ["Southern_Island"]
## TWEAKABLE: the map data names that count as the ice map (not built yet either).
const ICE_MAPS := ["Ice_Map"]
## DEL menu: the EVOLVE row offers every evolution with no rules checked (items not needed,
## but used if you have one).
static var debug_ignore_rules: bool = false
static var _warned_rules: Dictionary = {}

const _TIME_WORDS := {
	"morning": ["Morning"], "afternoon": ["Afternoon"], "evening": ["Evening"],
	"night": ["Night", "Bedtime"], "bedtime": ["Bedtime"], "day": ["Morning", "Afternoon"],
	"daytime": ["Morning", "Afternoon"], "nighttime": ["Night", "Bedtime"],
}


## The CSV cell for becoming `target` read into
## {"never": bool, "item": id or "", "affection": int, "wins": int, "times": [slots], "group": int,
##  "unknown": [words]}.
static func parse_rule(text: String) -> Dictionary:
	var rule := {"never": false, "item": "", "affection": 0, "wins": 0, "times": [], "group": 0, "places": [], "with": "", "fish": 0, "unknown": []}
	var t := text.strip_edges()
	if t == "" or t.to_upper() == "MISSING":
		rule["never"] = true
		return rule
	var spaced := t.replace("+", ",").replace("&", ",").replace(";", ",")
	spaced = RegEx.create_from_string("(?i)\\s+and\\s+").sub(spaced, ",", true)
	for raw in spaced.split(","):
		var part := (raw as String).strip_edges()
		if part == "":
			continue
		var low := part.to_lower()
		var num_m := RegEx.create_from_string("(\\d+)").search(low)
		var num := int(num_m.get_string(1)) if num_m != null else -1
		var word := RegEx.create_from_string("[^a-z ]").sub(low, "", true).strip_edges()
		if low == "missing":
			rule["never"] = true
		elif word.begins_with("affection") or word.begins_with("friendship") or word.begins_with("happiness") \
				or word.ends_with("affection"):
			rule["affection"] = num if num >= 0 else AFFECTION_DEFAULT
		elif word.begins_with("win") or word.begins_with("won") or word.begins_with("battle") \
				or word.begins_with("match") or word.ends_with("wins") or word.ends_with("battles"):
			rule["wins"] = maxi(num, 1)
		elif word.begins_with("group") or word.begins_with("together") or word.ends_with("together"):
			rule["group"] = num if num > 0 else 3
		elif word == "spare":
			rule["never"] = true
		elif word.begins_with("with "):
			rule["with"] = part.substr(part.to_lower().find("with") + 4).strip_edges()
		elif (word.begins_with("fish") or word.begins_with("catch") or word.begins_with("caught")) and num > 0:
			rule["fish"] = num
		elif word.replace(" ", "") in ["icemap", "icemaps"]:
			(rule["places"] as Array).append_array(ICE_MAPS)
		elif word.replace(" ", "") in ["southernisland", "southernislands", "southisland"]:
			(rule["places"] as Array).append_array(SOUTHERN_ISLAND_MAPS)
		elif _TIME_WORDS.has(word.replace(" ", "")):
			for slot in _TIME_WORDS[word.replace(" ", "")]:
				if not (slot in rule["times"]):
					(rule["times"] as Array).append(slot)
		elif word in ["trade", "link cable", "linkcable", "trading"]:
			rule["item"] = "linking-cord"
		elif EvoItems.normalise(part) != "":
			rule["item"] = EvoItems.normalise(part)
		else:
			(rule["unknown"] as Array).append(part)
	return rule


static func rule_for(target: String) -> Dictionary:
	var text := PokemonPrefs.evolution_rule_of(target)
	var rule := parse_rule(text)
	if not (rule["unknown"] as Array).is_empty() and not _warned_rules.has(target):
		_warned_rules[target] = true
		push_warning("PokemonEvolution: %s's Evolution cell \"%s\" has words I don't know: %s"
				% [target, text, rule["unknown"]])
	return rule


## Does Pokémon `id` meet `rule` right now? The item only has to be in the bag.
static func rule_met(id: String, rule: Dictionary) -> bool:
	if bool(rule["never"]) or not (rule["unknown"] as Array).is_empty():
		return false
	if int(rule["group"]) > 1 and group_partners(id, int(rule["group"])).size() < int(rule["group"]) - 1:
		return false
	if not (rule["places"] as Array).is_empty() and not (MapManager.get_map_data() in rule["places"]):
		return false
	if str(rule["with"]) != "" and not companion_here(id, str(rule["with"])):
		return false
	if int(rule["fish"]) > 0 and int(GameState.get_pokemon_flags(id).get("stage_fish", 0)) < int(rule["fish"]):
		return false
	if str(rule["item"]) != "" and not GameState.has_evo_item(str(rule["item"])):
		return false
	if int(rule["affection"]) > 0 and PokemonAffection.level(id) < int(rule["affection"]):
		return false
	if int(rule["wins"]) > 0 and int(GameState.get_pokemon_flags(id).get("stage_wins", 0)) < int(rule["wins"]):
		return false
	if not (rule["times"] as Array).is_empty() and not (GameState.get_time() in rule["times"]):
		return false
	return true


## GROUP EVOLUTION: up to n-1 OTHER Pokémon of yours of `id`'s species that are on this map
## with it, in the house (home wanderers, sleepers and the follower). Fewer = not ready.
static func group_partners(id: String, n: int) -> Array:
	var out: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	if n <= 1 or tree == null or not PokemonHome.in_house(MapManager._map_scene_path):
		return out
	var sp := PokemonHome.species_of(id)
	var mine := PokemonHome.roster()
	for group in [PokemonHomeWanderer.GROUP, PokemonFollower.GROUP]:
		for node in tree.get_nodes_in_group(group):
			if not (node is OverworldPokemon) or not is_instance_valid(node) or node.is_queued_for_deletion():
				continue
			var other := PokemonHome.id_of(node)
			if other == id or other in out or not (other in mine) or PokemonHome.species_of(other) != sp:
				continue
			out.append(other)
			if out.size() >= n - 1:
				return out
	return out


# ---- SPARES (user 2026-12-01: Shedinja) ---------------------------------------------
## A target whose Evolution cell is "Spare" is never offered: when its species evolves into
## anything ELSE, one joins you for free, at home. In the house it turns up in the OTHER room
## (you find it); anywhere else it's simply there when you get home.
## TWEAKABLE: said by the evolved Pokémon when it happens in the house ("" = nothing).
const SPARE_HOME_LINE := "%s glances toward the other room... Did something just move in there?"


## Called right after `from_species` evolved into `into`. Returns the new Pokémon's IDs.
static func grant_spares(from_species: String, into: String) -> Array:
	var out: Array = []
	for t in evolutions_of(from_species):
		var target := str(t)
		if target == into or not ResourceLoader.exists(OverworldPokemonData.sheet_path(target)):
			continue
		if PokemonPrefs.evolution_rule_of(target).strip_edges().to_lower() != "spare":
			continue
		out.append(PokemonHome.add_spare(target))
	return out


## "With Remoraid": you're in the house and one of YOUR Pokémon of that species (by name,
## ignoring case - "Remoraid") is on this map with `id`.
static func companion_here(id: String, species_name: String) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not PokemonHome.in_house(MapManager._map_scene_path):
		return false
	var mine := PokemonHome.roster()
	for group in [PokemonHomeWanderer.GROUP, PokemonFollower.GROUP]:
		for node in tree.get_nodes_in_group(group):
			if not (node is OverworldPokemon) or not is_instance_valid(node) or node.is_queued_for_deletion():
				continue
			var other := PokemonHome.id_of(node)
			if other != id and other in mine \
					and OverworldPokemonData.display_name(other).to_lower() == species_name.to_lower():
				return true
	return false


## Every evolution Pokémon `id` (one of yours) can do RIGHT NOW, as
## [{"into": species, "item": id or ""}], in Pokemon_Evolutions.json order. Empty = no EVOLVE row.
static func ready_targets(id: String) -> Array:
	var out: Array = []
	if id == "" or not (id in PokemonHome.roster()):
		return out
	for into in evolutions_of(id):
		if not can_evolve_into(id, str(into)):
			continue
		var rule := rule_for(str(into))
		if debug_ignore_rules:
			var item := str(rule["item"])
			out.append({"into": str(into), "item": item if GameState.has_evo_item(item) else ""})
		elif rule_met(id, rule):
			out.append({"into": str(into), "item": str(rule["item"])})
	return out


## The bag's USE: the evolutions your FOLLOWER can do right now with `item`.
static func bag_targets(item: String) -> Array:
	var follower := GameState.get_follower()
	if follower == "" or is_busy():
		return []
	var key := EvoItems.normalise(item)
	return ready_targets(follower).filter(func(o: Dictionary) -> bool: return str(o["item"]) == key)


## The bag's USE button (the menus are already closed): asks on the map, through MapManager.
static func use_from_bag(item: String) -> void:
	var options := bag_targets(item)
	if options.is_empty():
		return
	MapManager.offer_evolution(GameState.get_follower(), options)


## Yes to "Allow X to evolve into Y?": the item goes, and the evolution plays on `map_root`.
static func start_now(map_root: Node, id: String, into: String, item: String) -> void:
	if item != "":
		GameState.use_evo_item(item)
	if queue(id, into):
		run_pending(map_root)


## DEBUG ONLY: what `species_key` evolves into after a win when DEL's "evolve after next win"
## is on, "" otherwise. Real evolutions are player-chosen from the EVOLVE row, gated by the CSV
## Evolution cell on the evolved species (rule_for / ready_targets).
static func due_after_win(species_key: String) -> String:
	if debug_after_next_win:
		var targets := evolutions_of(species_key)
		return str(targets[0]) if not targets.is_empty() else ""
	return ""


## GameState.record_match_result, on a win. Queues the follower's evolution if it is due.
static func check_after_win(_test_match: bool) -> void:
	var follower := GameState.get_follower()
	if follower == "" or not _pending.is_empty():
		return
	var into := due_after_win(follower)
	if not can_evolve_into(follower, into):
		return
	debug_after_next_win = false
	_pending = {"id": follower, "into": into}


static func queue(species_key: String, into: String) -> bool:
	if not can_evolve_into(species_key, into):
		return false
	var partners: Array = []
	var n := int(rule_for(into)["group"])
	if n > 1:
		partners = group_partners(species_key, n)
		if partners.size() < n - 1 and not debug_ignore_rules:
			return false
	_pending = {"id": species_key, "into": into, "partners": partners}
	return true


static func has_pending() -> bool:
	return not _pending.is_empty()


## True from the moment one is queued until its last line is closed.
static func is_busy() -> bool:
	return _running or not _pending.is_empty()


## True only while it is actually on screen (past the wait for the fade and any medal).
static func is_playing() -> bool:
	return _playing


# ============================================================
# THE SEQUENCE
# ============================================================

## Plays the queued evolution on `map_root` (a BaseMapScene). Fire and forget.
static func run_pending(map_root: Node) -> void:
	if _running or _pending.is_empty() or map_root == null:
		return
	var p := _pending.duplicate()
	if not (str(p.get("id", "")) in PokemonHome.roster()):
		_pending = {}   # not yours any more (dismissed, or another save loaded): nothing to play
		return
	_running = true
	MapManager.hard_lock("evolution")
	var tree := map_root.get_tree()
	# The battle-return fade, any medal (earned or still being looked for), a line already up,
	# a cutscene: all go first.
	await tree.process_frame
	await tree.process_frame
	while is_instance_valid(map_root) and map_root.is_inside_tree() and _must_wait():
		MapManager.hard_lock("evolution")
		await tree.process_frame
	await tree.create_timer(START_BEAT).timeout
	# Something may have come up during the beat (a medal found late): wait again.
	while is_instance_valid(map_root) and map_root.is_inside_tree() and _must_wait():
		MapManager.hard_lock("evolution")
		await tree.process_frame
	_playing = true
	if is_instance_valid(map_root) and map_root.is_inside_tree():
		await _play(map_root, str(p["id"]), str(p["into"]), p.get("partners", []))
	else:
		PokemonHome.merge_group(str(p["id"]), p.get("partners", []))
		var gone_from := PokemonHome.species_of(str(p["id"]))
		PokemonHome.evolve(str(p["id"]), str(p["into"]))   # the map went away: still evolve it
		grant_spares(gone_from, str(p["into"]))
	_playing = false
	_pending = {}
	_running = false
	MapManager.hard_unlock("evolution")


static func _must_wait() -> bool:
	# The medal watch does not run in a T test match / the autotester, so medals_dirty would
	# never clear there: only wait on it when the watch is running.
	var medal_watch_runs: bool = not GameState.test_match_mode and GameState.autotest == null
	return MatchTransition.is_returning() or MapManager.cutscene_active \
			or (medal_watch_runs and GameState.medals_dirty) or BaseMapScene.medals_waiting() \
			or (MapManager.message_panel != null and MapManager.message_panel.visible)


## `old` is your Pokémon's ID, `into` the species it becomes.
static func _play(map_root: Node, old: String, into: String, partners: Array = []) -> void:
	var tree := map_root.get_tree()
	var name_before := PokemonHome.name_of(old)
	var shiny := PokemonHome.is_shiny(old)
	# Your follower, or (2026-12-01, the EVOLVE row) one of the Pokémon at home.
	var follower: OverworldPokemon = _node_for(tree, old)
	var at_home := follower is PokemonHomeWanderer
	if follower != null:
		follower.set_facing("down")
		# The player turns to watch it happen (user 2026-11-27).
		var watcher := tree.get_first_node_in_group("player") as Node2D
		if watcher != null and watcher.has_method("face_toward"):
			watcher.face_toward(follower.global_position)
	if EVOLVING_LINE != "" and not silent:
		await _say(tree, old, name_before, EVOLVING_LINE % name_before)
	var merged := false
	if not partners.is_empty():
		if follower != null and is_instance_valid(follower):
			await _merge_in(map_root, follower, partners)
			merged = true
		PokemonHome.merge_group(old, partners)
	if not merged:
		SoundManagerScript.play_cry(PokemonHome.species_of(old), 1.0, true)

	var at: Vector2 = Vector2.ZERO
	var fx: PokemonEvolution = null
	if follower != null and is_instance_valid(follower):
		at = follower.global_position
		fx = PokemonEvolution.new()
		map_root.add_child(fx)
		fx.global_position = follower.sprite.global_position
		fx._build(PokemonHome.species_of(old), into, shiny, follower.draw_scale())
		fx._start_white = merged
		follower.visible = false
		follower.process_mode = Node.PROCESS_MODE_DISABLED
		await fx._run()

	# The data: it IS the new species from here on.
	var old_species := PokemonHome.species_of(old)
	var new_id := PokemonHome.evolve(old, into)
	var spares := grant_spares(old_species, into)
	if follower != null and at_home:
		# Back where it stood, as the new species (the house layout moved to its new ID).
		if PokemonHome._layout.has(new_id) and PokemonHome._layout[new_id] is Dictionary:
			PokemonHome._layout[new_id]["pos"] = at
		if is_instance_valid(follower):
			follower.remove_from_group(PokemonHomeWanderer.GROUP)
			follower.queue_free()
		PokemonHome.refresh_house(map_root)
	elif follower != null:
		var player := tree.get_first_node_in_group("player") as Node2D
		PokemonFollower.spawn_for(map_root, player, at)
	if fx != null and is_instance_valid(fx):
		var out := fx.create_tween()
		out.tween_property(fx, "modulate:a", 0.0, 0.1)
		out.tween_callback(fx.queue_free)
	await tree.create_timer(END_BEAT).timeout
	SoundManagerScript.play_cry(into, 1.0, true)
	if silent:
		return
	await _say(tree, new_id, PokemonHome.name_of(new_id),
			EVOLVED_LINE % [name_before, OverworldPokemonData.display_name(into)])
	if not spares.is_empty() and PokemonHome.in_house(MapManager._map_scene_path) and SPARE_HOME_LINE != "":
		await _say(tree, new_id, PokemonHome.name_of(new_id), SPARE_HOME_LINE % PokemonHome.name_of(new_id))


# ---- GROUP MERGE (user 2026-12-01) -------------------------------------------------
## TWEAKABLE: how fast the others walk over (world px / s), how far from the one you spoke to
## they stop, the gap between the cries, how long the white-out and the merge take.
const MERGE_WALK_SPEED := 45.0
const MERGE_GATHER_GAP := 16.0
const MERGE_CRY_GAP := 0.35
const MERGE_WHITE_TIME := 0.6
const MERGE_FUSE_TIME := 0.55
const MERGE_HOLD := 0.35

## The others come to `keeper`, everyone cries, they all go white and the others melt into it.
## Leaves `keeper` white; the partner nodes are freed.
static func _merge_in(map_root: Node, keeper: OverworldPokemon, partners: Array) -> void:
	var tree := map_root.get_tree()
	var nodes: Array = []
	for id in partners:
		var n := _node_for(tree, str(id))
		if n != null:
			nodes.append(n)
	var everyone: Array = [keeper]
	everyone.append_array(nodes)
	for n in everyone:
		var o := n as OverworldPokemon
		o.set_physics_process(false)
		if o is PokemonHomeWanderer:
			var w := o as PokemonHomeWanderer
			if w.asleep:
				w.wake_up()
			w.meeting = true
		o.velocity = Vector2.ZERO
	keeper.set_facing("down")
	# 1. walk over: one each side, then below / above
	var spots := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]
	if not nodes.is_empty():
		var walk := keeper.create_tween().set_parallel(true)
		for i in nodes.size():
			var o := nodes[i] as OverworldPokemon
			var dest: Vector2 = keeper.global_position + spots[i % spots.size()] * MERGE_GATHER_GAP
			var time := clampf(o.global_position.distance_to(dest) / MERGE_WALK_SPEED, 0.3, 3.0)
			o.animating = true
			o.face_vector(dest - o.global_position)
			walk.tween_property(o, "global_position", dest, time)
		await walk.finished
	for o in nodes:
		(o as OverworldPokemon).face_vector(keeper.global_position - (o as Node2D).global_position)
	# 2. everyone cries in turn
	for o in everyone:
		SoundManagerScript.play_cry(PokemonHome.species_of(PokemonHome.id_of(o)), 1.0, true)
		await tree.create_timer(MERGE_CRY_GAP).timeout
	# 3. all go white
	var white := keeper.create_tween().set_parallel(true)
	for o in everyone:
		var mat := _flash_material()
		(o as OverworldPokemon).sprite.material = mat
		white.tween_method(func(v: float) -> void: mat.set_shader_parameter("flash", v),
				0.0, 1.0, MERGE_WHITE_TIME)
	await white.finished
	# 4. the others melt into it
	if not nodes.is_empty():
		var base_scale := keeper.scale
		var fuse := keeper.create_tween().set_parallel(true)
		for o in nodes:
			fuse.tween_property(o, "global_position", keeper.global_position, MERGE_FUSE_TIME) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fuse.tween_property(o, "modulate:a", 0.0, MERGE_FUSE_TIME)
		fuse.tween_property(keeper, "scale", base_scale * 1.15, MERGE_FUSE_TIME * 0.5)
		fuse.chain().tween_property(keeper, "scale", base_scale, MERGE_FUSE_TIME * 0.5)
		await fuse.finished
		for o in nodes:
			if is_instance_valid(o):
				(o as Node).remove_from_group(PokemonHomeWanderer.GROUP)
				(o as Node).remove_from_group(PokemonFollower.GROUP)
				(o as Node).queue_free()
	await tree.create_timer(MERGE_HOLD).timeout


## The node on the map for your Pokémon `id`: the follower or one at home; null if not here.
static func _node_for(tree: SceneTree, id: String) -> OverworldPokemon:
	for group in [PokemonFollower.GROUP, PokemonHomeWanderer.GROUP]:
		for node in tree.get_nodes_in_group(group):
			if node is OverworldPokemon and is_instance_valid(node) and not node.is_queued_for_deletion() 					and PokemonHome.id_of(node) == id and (node as OverworldPokemon).sprite != null:
				return node as OverworldPokemon
	return null


## One line with its name pill; returns once the player has closed it.
static func _say(tree: SceneTree, species_key: String, poke_name: String, text: String) -> void:
	MapManager._pokemon_say(species_key, poke_name, text)
	await tree.process_frame
	while MapManager.message_panel != null and MapManager.message_panel.visible:
		MapManager.hard_lock("evolution")
		await tree.process_frame


# ---- the visual ------------------------------------------------------------------

static func _flash_material() -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = FLASH_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	return m


## The species' front-facing first frame (row 0 = down).
func _frame_sprite(species_key: String, shiny: bool, sc: float) -> Sprite2D:
	var s := Sprite2D.new()
	var tex: Texture2D = load(OverworldPokemonData.sheet_path(species_key, shiny))
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_enabled = true
	s.region_filter_clip_enabled = true
	if tex != null:
		s.region_rect = Rect2(0, 0, tex.get_width() / 4.0, tex.get_height() / 4.0)
	s.scale = Vector2(sc, sc)
	s.material = _flash_material()
	add_child(s)
	return s


func _build(old: String, into: String, shiny: bool, sc: float) -> void:
	z_as_relative = false
	z_index = FX_Z
	_glow = Sprite2D.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_glow.texture = gt
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow_base = Vector2.ONE * (GLOW_SIZE / 64.0) * 0.6
	_glow_alpha = 0.0
	_apply_glow()
	add_child(_glow)
	_old = _frame_sprite(old, shiny, sc)
	_new = _frame_sprite(into, shiny, sc)
	_new.visible = false
	(_new.material as ShaderMaterial).set_shader_parameter("flash", 1.0)


func _run() -> void:
	var rest := Vector2.ONE * (GLOW_SIZE / 64.0)
	# 1. white, and the glow builds
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: (_old.material as ShaderMaterial).set_shader_parameter("flash", v),
			1.0 if _start_white else 0.0, 1.0, FLASH_IN_TIME)
	tw.tween_property(self, "_glow_alpha", 0.85, FLASH_IN_TIME)
	tw.tween_property(self, "_glow_base", rest, FLASH_IN_TIME).set_trans(Tween.TRANS_SINE)
	await tw.finished
	# 2. the flicker between the two silhouettes, speeding up
	var t := 0.0
	var show_new := false
	while t < SWAP_TOTAL:
		show_new = not show_new
		_old.visible = not show_new
		_new.visible = show_new
		var interval := lerpf(SWAP_START, SWAP_END, clampf(t / SWAP_TOTAL, 0.0, 1.0))
		await get_tree().create_timer(interval).timeout
		t += interval
	_old.visible = false
	_new.visible = true
	# 3. the glow swells...
	var swell := create_tween().set_parallel(true)
	swell.tween_property(self, "_glow_base", rest * GLOW_SWELL, SWELL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	swell.tween_property(self, "_glow_alpha", 1.0, SWELL_TIME)
	await swell.finished
	# 4. ...and bursts
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_evolve_sound)
	_burst()
	_screen_flash()
	var pop := create_tween().set_parallel(true)
	pop.tween_property(self, "_glow_base", rest * GLOW_SWELL * POP_SCALE, POP_TIME).set_ease(Tween.EASE_OUT)
	pop.tween_property(self, "_glow_alpha", 0.0, POP_TIME)
	# 5. its colour comes back
	var back := create_tween()
	back.tween_interval(COLOUR_BACK_DELAY)
	back.tween_method(func(v: float) -> void: (_new.material as ShaderMaterial).set_shader_parameter("flash", v),
			1.0, 0.0, COLOUR_BACK_TIME)
	await back.finished


## The glow's breathing, every frame: size pulses round _glow_base, colour swings from
## GLOW_COLOUR (smallest) to GLOW_PULSE_COLOUR (biggest). Starts small and white.
func _process(delta: float) -> void:
	if _glow == null:
		return
	_pulse_t += delta
	_apply_glow()


func _apply_glow() -> void:
	var s := -cos(TAU * _pulse_t / GLOW_PULSE_PERIOD)   # -1 smallest .. 1 biggest
	_glow.scale = _glow_base * (1.0 + GLOW_PULSE_AMOUNT * s)
	var c := GLOW_COLOUR.lerp(GLOW_PULSE_COLOUR, (s + 1.0) * 0.5)
	_glow.modulate = Color(c.r, c.g, c.b, _glow_alpha)


## The blue pixels, thrown outward from a ring all round the Pokémon. They live on the MAP (not
## this node, which fades out and goes right after), so they finish flying on their own.
func _burst() -> void:
	var size := Vector2(24, 24)
	if _new != null and _new.texture != null:
		size = _new.region_rect.size * _new.scale.abs()
	var reach := maxf(size.x, size.y)
	var pixels := _BluePixels.new()
	pixels.z_as_relative = false
	pixels.z_index = FX_Z + 1
	var parent := get_parent() if get_parent() != null else self
	parent.add_child(pixels)
	pixels.global_position = global_position
	for i in BURST_PIXELS:
		var angle := randf() * TAU
		var dir := Vector2.from_angle(angle)
		pixels.add(dir * reach * randf_range(BURST_RING_MIN, BURST_RING_MAX),
				dir * randf_range(BURST_SPEED_MIN, BURST_SPEED_MAX),
				randf_range(BURST_LIFE_MIN, BURST_LIFE_MAX),
				BURST_BIG_SIZE if randf() < BURST_BIG_CHANCE else BURST_PIXEL_SIZE,
				BURST_COLOURS[randi() % BURST_COLOURS.size()])


## Crisp square pixels flying straight out, slowing (BURST_DRAG) and fading over their life.
class _BluePixels extends Node2D:
	var _p: Array = []

	func add(pos: Vector2, vel: Vector2, life: float, size: float, colour: Color) -> void:
		_p.append({"pos": pos, "vel": vel, "life": life, "age": 0.0, "size": size, "colour": colour})

	func _process(delta: float) -> void:
		var alive: Array = []
		var slow := exp(-PokemonEvolution.BURST_DRAG * delta)
		for q in _p:
			q["age"] += delta
			if q["age"] >= q["life"]:
				continue
			q["vel"] *= slow
			q["pos"] += q["vel"] * delta
			alive.append(q)
		_p = alive
		if _p.is_empty():
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for q in _p:
			var s: float = q["size"]
			var c: Color = q["colour"]
			c.a = 1.0 - pow(float(q["age"]) / float(q["life"]), 2.0)
			var at: Vector2 = (q["pos"] as Vector2).round()
			draw_rect(Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), c)


func _screen_flash() -> void:
	var ui: Node = MapManager._ui_layer
	if ui == null or not is_instance_valid(ui):
		return
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, SCREEN_FLASH_ALPHA)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, SCREEN_FLASH_TIME)
	tw.tween_callback(r.queue_free)
