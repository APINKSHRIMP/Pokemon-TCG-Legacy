extends Node

# ============================================================
# ATTACK VFX — a Gen 9 Move Animation Project animation for every attack (2026-12-04)
# ============================================================
# The animations are the Pokémon Essentials "Gen 9 Move Animation Project" pack (see credits.xlsx), converted by
# Scripts/Utilities/attack_anim_import.py into Attack_Animation_Data/Pack_Anims/*.json + Image_Assets/Attack_Anims/
# and played by Pack_Anim_Player.gd. Which animation and sound each attack plays is DATA made by
# Scripts/Utilities/attack_anim_map.py (hand choices: Attack_Animation_Data/attack_anim_aliases.txt, then rerun it):
#   attack_anim_map.json   attack name -> anim, hit extras, element, reaction, sound, flags
#   attack_anim_meta.json  element colours, battle sounds, Special Condition / heal / power / super-attack anims
#
# WHEN IT PLAYS
#   - A damaging attack plays at the moment of the hit: play_attack_hit() hands over to play_hit().
#   - A non-damaging attack plays at the "X used Y!" beat, in place of the old Card_FX gesture.
#   - A Special Condition plays its animation when it actually lands (Card_FX.status -> play_status).
# play_attack_intent() records the attack as PENDING for its attacker; the first hit by that attacker
# in the same turn consumes it, so a second hit (both Defending Pokémon, a bench hit...) is a plain lunge.
#
# HOW IT PLAYS
#   The animation moves the attacker and defender itself (its battler cells drive the Card_FX ghosts) and draws
#   its sprites, backgrounds and foregrounds over the board. At its impact frame the defender REACTS -- a flash
#   and a lingering tint in the attack's ELEMENT colour and a knock-back / spin / toss / jolt... Weakness and
#   Resistance double / halve it and keep their green / red flash. DRAMA and SUPER ATTACKS add flashes, shakes
#   and explosions on top. All times go through GameState.match_time().


var main   # Main_Match_Core_Gameplay_Script

const DATA_DIR := "res://Attack_Animation_Data/"
const FX_Z := 160
const DIM_Z := 138                # under the card ghosts (140), over the rest of the board
const FLASH_Z := 158              # over the card ghosts, under the effects
const AFTERIMAGE_Z := 139
const FALLBACK_CARD_W := 265.0    # card width used when a card's node can't be measured
const PREVIEW_DAMAGE := 30        # what the debugger's knock-back pretends a damaging attack did


const PACK_PLAYER := preload("res://Scripts/Main_Match_Gameplay_Scripts/Pack_Anim_Player.gd")
## 2026-12-05 (user): the OLD Mystery Dungeon animations, for attacks swapped back to them (see OLD / NEW SWAPS below).
const LEGACY_PLAYER := preload("res://Scripts/Main_Match_Gameplay_Scripts/Legacy_Attack_VFX.gd")
const SWAPS_FILE := "attack_anim_swaps.json"
## An attack the map doesn't know (a new card) plays its type's animation.
const TYPE_FALLBACK := {"Grass": "Move:RAZORLEAF", "Fire": "Move:EMBER", "Water": "Move:WATERGUN",
	"Lightning": "Move:THUNDERSHOCK", "Psychic": "Move:CONFUSION", "Fighting": "Move:KARATECHOP",
	"Darkness": "Move:BITE", "Metal": "Move:METALCLAW", "Colorless": "Move:TACKLE", "Dragon": "Move:DRAGONBREATH"}
const TYPE_ELEMENT := {"Grass": "grass", "Fire": "fire", "Water": "water", "Lightning": "electric",
	"Psychic": "psychic", "Fighting": "fighting", "Darkness": "dark", "Metal": "metal", "Colorless": "normal",
	"Dragon": "dragon"}
## Ground-shaking moves: every other Pokémon in play jolts for QUAKE_TIME while they play.
## ISSUE #582: pack moves that act on the USER but whose battler motion sits on the target cell ("t") in the pack data
## (Minimize - Hide / Minimize shrank the DEFENDING Pokemon). Their "t" motion is played on the attacker instead.
const SELF_T_MOVES := ["MINIMIZE"]
## ISSUE #597: pack moves whose cells are flagged "behind" in the pack data but must be drawn OVER the cards (Metronome's
## waving hands went behind Clefairy).
const FRONT_MOVES := ["METRONOME"]
const QUAKE_MOVES := ["EARTHQUAKE", "MAGNITUDE", "FISSURE", "BULLDOZE", "PRECIPICEBLADES", "HIGHHORSEPOWER",
	"STOMPINGTANTRUM", "TECTONICRAGE"]
const QUAKE_TIME := 0.8
## A "recoil" attack (the attacker is hurt by its own hit): the attacker shudders red after it.
const RECOIL_TIME := 0.4
const RECOIL_PX := 8.0
const OVERLAP_PX := 8.0           # how far the cards overlap at the bump (Do the Wave)


# ── TWEAKABLE: defender reactions ──────────────────────────────────────────────────────
const KNOCK_PX := 22.0
const KNOCK_OUT := 0.07
const KNOCK_SETTLE := 0.22
const WIGGLE := [0.14, -0.10, 0.06, -0.03, 0.0]
const WIGGLE_STEP := 0.05
const HEAVY_MULT := 1.7
const MULTI_GAP := 0.13           # seconds between the hits of a multi-hit reaction
const LIFT_PX := 70.0
## ISSUE #487: Seismic Toss ("toss" react). TWEAKABLE, base seconds / px. The defender shoots up off the
## top of the screen spinning (UP), stays gone (HANG), comes spinning back down into its spot (DOWN) and
## squashes on landing (SETTLE).
const TOSS_UP := 0.3
const TOSS_HANG := 1.0
const TOSS_DOWN := 0.35
const TOSS_SETTLE := 0.45
const TOSS_LAND := TOSS_UP + TOSS_HANG + TOSS_DOWN
const TOSS_HEIGHT := 1500.0
const TOSS_SPINS_UP := 3.0
const TOSS_SPINS_DOWN := 3.0
const TOSS_SHAKE := 12.0
const TOSS_BANG_CLIP := "Rock Smash"
const JOLT_PX := 7.0
const JOLT_STEP := 0.035
const QUAKE_PX := 7.0
const QUAKE_STEP := 0.04
const FLASH_IN := 0.06            # the flash holds this long, then fades into the linger tint
const FLASH_FADE := 0.22
const WEAK_MULT := 2.0
const RESIST_MULT := 0.5
const FLASH_WEAK := Color(2.2, 3.0, 2.2, 1.0)
const FLASH_RESIST := Color(3.0, 2.1, 2.1, 1.0)
const FLASH_ZERO_RESIST := Color(1.7, 1.0, 1.0, 1.0)
const FLASH_PLAIN := Color(3.0, 3.0, 3.0, 1.0)

# ── TWEAKABLE: bench hits ──────────────────────────────────────────────────────────────
const BENCH_GAP := 0.22           # a benched Pokémon's hit starts at least this long after the last one's
const BENCH_LEAD := 0.16          # how long a bench hit holds the game up (the rest plays on behind)
const BENCH_SIZE := 0.6           # a bench hit's effect, as a share of the attack's own impact effect

# ── TWEAKABLE: sound (Gen 4 move clips, Audio/SFX/Attacks -- see attack_sfx_import.py) ──
const SFX_DIR := "res://Audio/SFX/Attacks/"
const SFX_BUS := "SFX"
const MOVE_DB := -2.0             # the attack's own move sound
const HIT_DB := -7.0              # the "hit" / "super effective" / "not very effective" thump on damage
const BENCH_DB := -10.0           # a benched Pokémon's hit
const STAT_DB := -5.0             # stat rise / fall arpeggios
const STATUS_DB := -4.0           # a Special Condition landing
const HIT_DELAY := 0.04           # the hit thump trails the impact by this much
const PITCH_JITTER := 0.03        # each play is pitched up to +/- this, so repeats don't sound identical
const SFX_MAX_LEN := 2.4          # no single clip plays longer than this...
const SFX_TAIL := 0.6             # ...or this long past the end of the animation
const SFX_FADE := 0.25            # fade when a clip is cut short
const SFX_CUT_FADE := 0.05        # fade when the build-up hands over to the hit
const MAX_VOICES := 16
# AUDIT 2026-11-18: sound fitted to the animation. TWEAKABLE.
const SFX_END_TAIL := 0.45        # a move sound still playing this long (real s) after its animation has ended fades out
const SFX_END_FADE := 0.3         # ...over this long
const SFX_ALIGN_SLACK := 0.08     # a build-up whose own hit would land this much before the visual impact starts later instead
const SFX_RUN_GAP := 0.35         # AUDIT 2026-11-19: clip onsets closer than this are one run of hits (Swift's three stars)

# ── TWEAKABLE: screen ──────────────────────────────────────────────────────────────────
const DIM_IN := 0.18
const DIM_OUT := 0.25
const SCREEN_FLASH_ALPHA := 0.55
const SCREEN_FLASH_TIME := 0.32
const SCREEN_SHAKE_TIME := 0.42

# ── DRAMA: big attacks hit harder (2026-11-06, user request) ─────────────────────────────────────
# Every damaging hit gets a "drama" score 0..1 from its damage and Energy cost (Solar Beam, Fire Blast,
# Double-Edge... near 1; a 10-damage jab 0). It scales the screen shake, the defender's knockback, and
# from DRAMA_FLASH_FROM up adds one soft full-screen flash in the attack's colour; from DRAMA_BENCH_FROM
# the defender's bench rattles too. Weakness adds DRAMA_WEAK_BONUS. TWEAKABLE.
# Epilepsy-friendly: at most ONE flash per hit, never above DRAMA_FLASH_ALPHA_MAX, always fading out over
# at least DRAMA_FLASH_TIME, never strobing (multi-hits flash once), colours brightness-capped.
const DRAMA_DMG_FLOOR := 30.0       # damage at or under this adds nothing
const DRAMA_DMG_CEIL := 120.0       # damage at or over this is full drama
const DRAMA_DMG_WEIGHT := 0.65      # the rest of the score is the Energy cost (1 -> 0, 4+ -> 1)
const DRAMA_WEAK_BONUS := 0.2
const DRAMA_SHAKE_FROM := 0.3       # below this no extra shake is added
const DRAMA_SHAKE_MAX := 10.0       # px of shake added at full drama (recipes with their own shake are scaled instead)
const DRAMA_SHAKE_BOOST := 0.6      # a recipe's own shake x (1 + this * drama)
const DRAMA_KNOCK_BOOST := 0.9      # knockback x (1 + this * drama)
const DRAMA_FLASH_FROM := 0.55
const DRAMA_FLASH_ALPHA_MAX := 0.22
const DRAMA_FLASH_TIME := 0.45
const DRAMA_BENCH_FROM := 0.8
const SCREEN_SHAKE_STEP := 0.03

# ── SUPER ATTACKS (2026-11-17, user request) ──────────────────────────────────────────────────
# Attacks with a printed cost of MEGA_COST+ Energy (5 is the most any card asks: Groudon Star's Ground Slash,
# Kyogre Star's Sheer Cold, Hyper Beam, Solarbeam...) are escalated on top of their own recipe:
#   CHARGE-UP before it plays: heavy dim, the attacker swells / shivers / pulses in its colour, particles and
#     rings stream into it, a building rumble and a charge sound.
#   The recipe's effects play MEGA_SIZE bigger.
#   IMPACT: hit-stop, a camera punch-in, ONE strong flash (fades out smoothly - never strobes), a long heavy
#     shake, shockwave rings, a chain of explosions + debris on the defender, a boom, both sides rattle and the
#     defender is knocked much further.
# All TWEAKABLE. Skipped (like every effect) with reduce-motion / instant match speed.
const MEGA_COST := 5                  # printed Energy cost from which an attack is a super attack
const MEGA_EXTRA := []                # attack names that count anyway (lower case)
const MEGA_WINDUP := 1.1              # seconds of charge-up before the attack plays
const MEGA_DIM := 0.62                # how dark the board goes (0..0.9)
const MEGA_GROW := 1.22               # attacker scale at the top of the charge
const MEGA_SHIVER_PX := 5.0           # attacker shiver at the end of the charge
const MEGA_RUMBLE_PX := 5.0           # screen rumble building through the charge
const MEGA_INFLOW := 80               # particles streaming into the attacker
const MEGA_SIZE := 1.35               # every effect of the attack's own recipe x this
const MEGA_HITSTOP := 0.09            # real seconds the world freezes on impact (0 = off)
const MEGA_HITSTOP_SCALE := 0.04      # ...at this fraction of normal speed
const MEGA_ZOOM := 1.06               # camera punch-in on impact (1.0 = off)
const MEGA_ZOOM_IN := 0.07
const MEGA_ZOOM_OUT := 0.5
const MEGA_FLASH_ALPHA := 0.5         # ONE flash per super hit, fading over MEGA_FLASH_TIME
const MEGA_FLASH_TIME := 0.75
const MEGA_SHAKE_PX := 34.0
const MEGA_SHAKE_TIME := 1.15
const MEGA_RINGS := 2                 # shockwave rings
const MEGA_RING_TIME := 0.7
const MEGA_RING_GAP := 0.12
const MEGA_BLASTS := 3                # explosions on / around the defender (the pack's Explosion)
const MEGA_BLAST_SIZE := 1.5          # the first one's size (the rest are half)
const MEGA_WINDUP_SIZE := 1.4         # the charge-up animation's size on the attacker
const MEGA_BLAST_GAP := 0.09
const MEGA_DEBRIS := 110              # debris particles thrown off the defender
const MEGA_KNOCK := 1.8               # defender knockback x this (on top of DRAMA)
const MEGA_RATTLE_PX := 16.0          # every other Pokemon in play jolts this far
const MEGA_CHARGE_CLIP := "Focus Energy"
const MEGA_BOOM_CLIP := "Explosion"
const MEGA_RUMBLE_CLIP := "Earthquake"
const MEGA_BOOM_DB := -3.0
const MEGA_RUMBLE_DB := -12.0


## ISSUE #383: fade used when a multi-hit clip is cut down to its first hit.
const SFX_ONE_HIT_FADE := 0.04


var _map: Dictionary = {}
var _meta: Dictionary = {}
var _elements: Dictionary = {}
var _status: Dictionary = {}       # Special Condition -> anim
var _status_sfx: Dictionary = {}   # Special Condition -> clip
var _status_elem: Dictionary = {}  # Special Condition -> element
var _special: Dictionary = {}      # "heal" / "power" / "mega_windup" / "mega_blast" / "bench_default" -> anim
var _by_anim: Dictionary = {}      # anim -> every attack that plays it, A-Z (debugger)
var _layer: Node2D = null
var pack   # Pack_Anim_Player
var legacy   # Legacy_Attack_VFX -- the old animations, for swapped attacks (null if its data is missing)
var _swaps: Dictionary = {}       # attack name -> true: plays its OLD animation in game
var _declared: Dictionary = {}    # {"name", "turn"} of the last attack declared (set_pending)
## {"attacker", "attack", "turn", "played"} -- see the header.
var _pending: Dictionary = {}
## The attack playing right now -- bench hits copy its effect. {"recipe", "attacker", "turn"}
var _last_play: Dictionary = {}
var _bench_next := 0.0
var _sfx: Dictionary = {}         # clip -> {dur, hit, onsets}
var _sounds: Dictionary = {}      # role -> clip ("hit", "hit_weak", "bench", "stat_up"...)
var _streams: Dictionary = {}     # clip -> AudioStream
var _voices := 0
var _last_hit_sound := -10.0
var _shake_users := 0
var _shake_base := Vector2.ZERO


## A countdown other coroutines can wait on: add() per job started, finish() per job done.
class _Join extends RefCounted:
	signal done
	var n := 0
	func add() -> void:
		n += 1
	func finish() -> void:
		n -= 1
		if n <= 0:
			done.emit()
	func wait_all() -> void:
		if n > 0:
			await done


## One playing animation.
class _Ctx extends RefCounted:
	var attacker: card_object
	var defender: card_object
	var recipe: Dictionary
	var elem: Dictionary = {}
	var a_rect: Rect2
	var d_rect: Rect2
	var dir: Vector2 = Vector2.RIGHT
	var react: Dictionary = {}
	var impact_done := false
	var jobs: _Join = _Join.new()      # reactions, screen effects -- waited for before the play ends
	var sprites: Array = []
	var sfx_start: AudioStreamPlayer = null   # the build-up, cut when the impact lands
	var sfx_plan: Dictionary = {}             # what plays at the impact
	var sfx_players: Array = []               # AUDIT 2026-11-18: every move sound of this play (faded out after it ends)

func _ready() -> void:
	_layer = Node2D.new()
	_layer.name = "AttackVFXLayer"
	_layer.z_index = FX_Z
	_layer.z_as_relative = false
	main.add_child(_layer)
	pack = PACK_PLAYER.new()
	pack.name = "PackAnimPlayer"
	pack.vfx = self
	add_child(pack)
	_map = _load_json("attack_anim_map.json")
	_meta = _load_json("attack_anim_meta.json")
	_elements = _meta.get("elements", {})
	_status = _meta.get("status", {})
	_status_sfx = _meta.get("status_sfx", {})
	_status_elem = _meta.get("status_element", {})
	_special = _meta.get("special", {})
	_sounds = _meta.get("sounds", {})
	_sfx = _load_json("sfx_manifest.json")
	for n in attack_names():
		var an := str(_map[n].get("anim", ""))
		if an != "":
			if not _by_anim.has(an):
				_by_anim[an] = []
			(_by_anim[an] as Array).append(n)
	_warm_materials()   # ISSUE #524
	set_process(false)
	_setup_legacy()
	# ISSUE #388: decks that loaded before this node existed.
	if main.get("_vfx_prewarm_backlog") is Array and not (main._vfx_prewarm_backlog as Array).is_empty():
		prewarm_uids(main._vfx_prewarm_backlog)
		main._vfx_prewarm_backlog.clear()
	print("ATTACK VFX: ", pack.anim_names().size(), " pack animations, ", _map.size(), " attacks")


# ============================================================
# ISSUE #388: PREWARM -- every sheet and sound an attack can play used to load() synchronously the first
# time it played, mid-animation, which is the stutter. When a deck loads, every attack of every Pokemon in
# it (plus the Special Condition / heal / power animations) is resolved to its sheet + sound paths, and those
# load on a background thread ONE request at a time while the match plays.
# ============================================================
var _prewarm_queue: Array = []           # [kind, key, path] -- kind "tex" (key = graphic) / "sfx" (key = clip)
var _prewarm_seen: Dictionary = {}       # path -> true
var _prewarm_current: Array = []
var _prewarm_status_done := false


func prewarm_uids(uids: Array) -> void:
	if _map.is_empty():
		return
	var recipes: Array = []
	if not _prewarm_status_done:
		_prewarm_status_done = true
		for k in _status:
			recipes.append(_status_recipe(k))
		recipes.append(_special_recipe("heal", "heal", ""))
		recipes.append(_special_recipe("power", "normal", str(_special.get("power_sfx", ""))))
	var seen_uid := {}
	for uid in uids:
		if seen_uid.has(uid):
			continue
		seen_uid[uid] = true
		var meta = main.get_card_metadata(str(uid))
		if not (meta is Dictionary) or str(meta.get("supertype", "")) != "Pokémon":
			continue
		var types: Array = meta.get("types", ["Colorless"])
		for atk in meta.get("attacks", []):
			var cost := int(atk.get("convertedEnergyCost", (atk.get("cost", []) as Array).size()))
			recipes.append(recipe_by_name(str(atk.get("name", "")).strip_edges(), str(types[0]) if not types.is_empty() else "Colorless", cost))
	var before := _prewarm_queue.size()
	for r in recipes:
		_prewarm_recipe(r)
	set_process(true)
	if legacy != null and not _swaps.is_empty():
		legacy.prewarm_uids(uids)   # only the swapped attacks' old frames


func _prewarm_recipe(r: Dictionary) -> void:
	if r.is_empty():
		return
	var clip := str(r.get("_sfx", ""))
	if clip != "" and not _streams.has(clip):
		_prewarm_add("sfx", clip, SFX_DIR + clip + ".ogg")
		var one := _one_hit(clip)
		if one != "" and not _streams.has(one):
			_prewarm_add("sfx", one, SFX_DIR + one + ".ogg")
	for n in _anims_of(r):
		for g in pack.graphics_of(pack.anim(n)):
			if not pack.has_texture(g):
				_prewarm_add("tex", g, pack.IMG_DIR + g)


func _prewarm_add(kind: String, key: String, path: String) -> void:
	if _prewarm_seen.has(path):
		return
	_prewarm_seen[path] = true
	_prewarm_queue.append([kind, key, path])


func _process(_delta: float) -> void:
	if _prewarm_current.is_empty():
		if _prewarm_queue.is_empty():
			set_process(false)
			return
		_prewarm_current = _prewarm_queue.pop_front()
		# 2026-11-21: headless runs load on the main thread (SceneCache.threads_ok - the dummy renderer's texture
		# owner isn't thread-safe), one file per frame.
		if SceneCache.threads_ok() and ResourceLoader.load_threaded_request(str(_prewarm_current[2])) != OK:
			_prewarm_current = []
		if SceneCache.threads_ok():
			return
	var path := str(_prewarm_current[2])
	var res: Resource = null
	if SceneCache.threads_ok():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		res = ResourceLoader.load_threaded_get(path) if st == ResourceLoader.THREAD_LOAD_LOADED else null
	elif ResourceLoader.exists(path):
		res = load(path)
	var kind := str(_prewarm_current[0])
	var key := str(_prewarm_current[1])
	_prewarm_current = []
	if kind == "sfx":
		if not _streams.has(key) and res is AudioStream:
			_streams[key] = res
	elif res is Texture2D and not pack.has_texture(key):
		pack.put_texture(key, res)


## ISSUE #524: each blend shader and the particles compiled the first time an effect drew with them - a hitch in
## the middle of that attack. Draw each once, invisibly, as the match opens.
func _warm_materials() -> void:
	var warm: Array = pack.warm(_layer)
	var parts := CPUParticles2D.new()
	parts.amount = 1
	parts.modulate = Color(1, 1, 1, 0.004)
	parts.position = Vector2(-50, -50)
	_layer.add_child(parts)
	warm.append(parts)
	get_tree().create_timer(0.5).timeout.connect(func():
		for n in warm:
			if is_instance_valid(n): n.queue_free())


## ISSUE #524: an animation nobody's deck had (every attack in the DEL tester, a copied attack) loads its sheets and
## sounds here, before it starts, so a cold start waits once up front and then runs smoothly.
func _load_recipe_now(recipe: Dictionary, mega: bool) -> void:
	var t0 := Time.get_ticks_usec()
	var names := _anims_of(recipe)
	var clips: Array = [str(recipe.get("_sfx", ""))]
	if mega:
		names.append_array([str(_special.get("mega_windup", "")), str(_special.get("mega_blast", ""))])
		clips.append_array([MEGA_CHARGE_CLIP, MEGA_BOOM_CLIP, MEGA_RUMBLE_CLIP])
	var loaded := 0
	for n in names:
		for g in pack.graphics_of(pack.anim(n)):
			if not pack.has_texture(g):
				pack.texture(g)
				loaded += 1
	for clip in clips:
		if clip != "" and not _streams.has(clip) and _sfx.has(clip):
			_sfx_stream(clip)
			loaded += 1
		var one := _one_hit(clip) if clip != "" else ""
		if one != "" and not _streams.has(one):
			_sfx_stream(one)
			loaded += 1
	if loaded > 0:
		pass


func _load_json(file: String) -> Dictionary:
	var f := FileAccess.open(DATA_DIR + file, FileAccess.READ)
	if f == null:
		push_warning("ATTACK VFX: missing " + DATA_DIR + file)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


# ============================================================
# ENTRY POINTS (main)
# ============================================================

## The attack has just been declared. Remember it for the hit that follows.
func set_pending(attacker: card_object, attack: Dictionary) -> void:
	_pending = {"attacker": attacker, "attack": attack, "turn": main.turn_number, "played": false}
	_declared = {"name": str(attack.get("name", "")).strip_edges(), "turn": main.turn_number}
	if legacy != null:
		if is_swapped(_declared["name"]):
			legacy.set_pending(attacker, attack)
		else:
			legacy._pending = {}


## ISSUE #385: a "flip N coins, X damage times the number of heads" attack tells the pending attack how
## many heads came up, so the effect and its sound play once per head (3 heads = 3 slashes) instead of
## the recipe's fixed count.
func set_pending_hits(attacker: card_object, heads: int) -> void:
	if _pending.is_empty() or _pending["attacker"] != attacker:
		return
	_pending["hits"] = maxi(0, heads)
	if legacy != null:
		legacy.set_pending_hits(attacker, heads)


## ISSUE #396: true when all of the attack's damage goes to a Pokemon the attacker chooses (map "choose").
func is_chosen_target_attack(attack: Dictionary) -> bool:
	return bool(_map.get(str(attack.get("name", "")).strip_edges(), {}).get("choose", false))


## ISSUE #385: the recipe with its hit count (reaction, sound repeats and the animation's extra hits) set to
## the heads actually flipped.
func _apply_hits(recipe: Dictionary, hits: int) -> Dictionary:
	if hits <= 0 or recipe.is_empty():
		return recipe
	var r := recipe.duplicate(true)
	if int(r.get("hits", 1)) > 1 or hits > 1:
		r["hits"] = hits
		r["react"] = "multi" if hits > 1 else str(r.get("react", "knock")).replace("multi", "knock")
	return r


## The pending attack for this hit, if it belongs to `attacker` and this turn -- and it is used up.
func take_pending(attacker: card_object, defender: card_object) -> Dictionary:
	if _pending.is_empty() or attacker == null or defender == null or attacker == defender:
		return {}
	if _pending["attacker"] != attacker or int(_pending["turn"]) != main.turn_number:
		return {}
	var p := _pending
	_pending = {}
	return p


## A non-damaging attack: plays at the "X used Y!" beat. False when there is nothing to play, so the
## caller falls back to the Card_FX gesture.
func play_intent(attacker: card_object, defender: card_object, attack: Dictionary) -> bool:
	if not _enabled():
		return false
	if _use_legacy(attack):
		if not _pending.is_empty() and _pending["attacker"] == attacker:
			_pending["played"] = true
		_last_play = {}
		print("ATTACK VFX: intent '", attack.get("name", ""), "' -> OLD animation (swapped)")
		return await legacy.play_intent(attacker, defender, attack)
	var recipe := recipe_for(attacker, attack)
	if recipe.is_empty():
		return false
	if is_mega(attack):
		recipe["_mega"] = true   # SUPER ATTACKS
	if not _pending.is_empty() and _pending["attacker"] == attacker:
		_pending["played"] = true
	_last_play = {"recipe": recipe, "attacker": attacker, "turn": main.turn_number}
	print("ATTACK VFX: intent '", attack.get("name", ""), "' -> ", recipe.get("_id", "?"))
	await play(attacker, defender, recipe, {})
	return true


## A damaging hit. `pend` comes from take_pending().
func play_hit(attacker: card_object, defender: card_object, pend: Dictionary, damage: int, weak: bool, resisted: bool) -> void:
	var react := {"damage": damage, "weak": weak, "resisted": resisted,
		"drama": drama_of(pend.get("attack", {}), damage, weak)}
	if not _enabled():
		await main.attack_hit_motion(attacker, defender, damage, weak, resisted, true)
		return
	if _use_legacy(pend.get("attack", {})):
		legacy.take_pending(attacker, defender)   # its own copy of this attack is used up too
		_last_play = {}
		await legacy.play_hit(attacker, defender, pend, damage, weak, resisted)
		return
	# Scripted attacks: their own routine instead of a recipe (see DO THE WAVE below).
	if str(pend["attack"].get("name", "")).to_lower() in WAVE_ATTACKS:
		await play_do_the_wave(attacker, defender, react)
		return
	var recipe := recipe_for(attacker, pend["attack"])
	if pend.has("hits"):
		recipe = _apply_hits(recipe, int(pend["hits"]))   # ISSUE #385
	if not recipe.is_empty() and is_mega(pend["attack"]):
		recipe["_mega"] = true   # SUPER ATTACKS
	if not recipe.is_empty():
		_last_play = {"recipe": recipe, "attacker": attacker, "turn": main.turn_number}
	if bool(pend.get("played", false)) or recipe.is_empty():
		# The effect already played at the declare beat (an attack whose damage is all in its text):
		# only the defender's reaction now.
		var ctx := _make_ctx(attacker, defender, recipe if not recipe.is_empty() else {"react": "knock"}, react)
		if ctx != null:
			_impact(ctx)
			await ctx.jobs.wait_all()
		return
	print("ATTACK VFX: hit '", pend["attack"].get("name", ""), "' -> ", recipe.get("_id", "?"), " damage ", damage)
	await play(attacker, defender, recipe, react)


## DRAMA: how big a hit this is, 0..1, from its damage and Energy cost (see DRAMA_* above).
static func drama_of(attack: Dictionary, damage: int, weak: bool) -> float:
	if damage <= 0:
		return 0.0
	var cost := int(attack.get("convertedEnergyCost", (attack.get("cost", []) as Array).size()))
	var d_part := clampf((float(damage) - DRAMA_DMG_FLOOR) / (DRAMA_DMG_CEIL - DRAMA_DMG_FLOOR), 0.0, 1.0)
	var c_part := clampf(float(cost - 1) / 3.0, 0.0, 1.0)
	var d := DRAMA_DMG_WEIGHT * d_part + (1.0 - DRAMA_DMG_WEIGHT) * c_part
	if weak:
		d += DRAMA_WEAK_BONUS
	return clampf(d, 0.0, 1.0)


## A benched Pokémon has just taken `damage` (Card_Ops.apply_bench_damage). Plays the part of the attack's
## animation that lands on the target on it (or Pound, if the attack has none) while it flashes and shakes in
## the attack's element colour. Returns once the hit has landed (the rest plays on), and never sooner than
## BENCH_GAP after the previous bench hit started, so a whole bench goes off one card at a time.
func bench_hit(pokemon: card_object, damage: int, from_attack: bool) -> void:
	if not _enabled() or pokemon == null:
		return
	# A swapped attack's bench hits are the old small copies of its old effect.
	if from_attack and legacy != null and int(_declared.get("turn", -1)) == main.turn_number and is_swapped(str(_declared.get("name", ""))):
		if not _pending.is_empty() and not bool(_pending.get("played", false)) and _pending["attacker"] != pokemon \
				and is_chosen_target_attack(_pending["attack"]):
			_pending = {}   # ISSUE #396: legacy plays the whole chosen-target effect from its own copy
		await legacy.bench_hit(pokemon, damage, from_attack)
		return
	var now := Time.get_ticks_msec() / 1000.0
	var start := maxf(now, _bench_next)
	_bench_next = start + GameState.match_time(BENCH_GAP)
	if start > now:
		await get_tree().create_timer(start - now).timeout
		if _bail():
			return
	# ISSUE #396: a chosen-target attack (Stare...) held its effect back from the declare beat; the
	# Pokemon it chose is benched, so the WHOLE effect plays here, on that Pokemon.
	if from_attack and not _pending.is_empty() and not bool(_pending.get("played", false)) \
			and int(_pending["turn"]) == main.turn_number and _pending["attacker"] != pokemon \
			and is_chosen_target_attack(_pending["attack"]):
		var pend := _pending
		_pending = {}
		var full := recipe_for(pend["attacker"], pend["attack"])
		if not full.is_empty():
			_last_play = {"recipe": full, "attacker": pend["attacker"], "turn": main.turn_number}
			await play(pend["attacker"], pokemon, full, {"damage": damage})
			return
	var src: Dictionary = {}
	if from_attack and not _last_play.is_empty() and int(_last_play["turn"]) == main.turn_number:
		src = _last_play["recipe"]
	var anim := str(src.get("anim", ""))
	if anim == "" or not pack.has_target_cells(pack.anim(anim)):
		anim = str(_special.get("bench_default", "Move:POUND"))
	var mini := {"_id": "bench " + anim, "anim": anim, "react": "shake", "_bench": true,
		"element": src.get("element", "normal")}
	# Any card on the other side will do as the "attacker": it only sets which way the animation faces.
	var other: card_object = main.player_active_pokemon if pokemon.is_owner_opp(main) else main.opponent_active_pokemon
	if _last_play.has("attacker") and _last_play["attacker"] != null and _last_play["attacker"] != pokemon:
		other = _last_play["attacker"]
	if other == null or other == pokemon:
		other = main.opponent_active_pokemon if pokemon.is_owner_opp(main) else main.player_active_pokemon
	print("ATTACK VFX: bench hit on ", pokemon.metadata.get("name", "?"), " -> ", anim)
	play(other if other != null else pokemon, pokemon, mini, {"damage": damage})
	await _wait(BENCH_LEAD)


## A Special Condition has landed on `card` (Card_FX.status). Fire and forget.
func play_status(card: card_object, kind: String) -> void:
	if not _enabled():
		return
	var r := _status_recipe(kind)
	if r.is_empty():
		return
	await play(card, card, r, {})


## AUDIT 2026-11-17: a Pokemon Power being used - the power-up animation on the Pokemon, with its sound.
func play_power(pokemon: card_object) -> void:
	if pokemon == null or not _enabled():
		return
	var r := _special_recipe("power", "normal", str(_special.get("power_sfx", "")))
	if r.is_empty():
		return
	await play(pokemon, pokemon, r, {})


## ISSUE #384: `card` has just been healed (Card_Ops.heal_pokemon - Potion, Super Potion, every heal that goes
## through it). Plays the heal animation on the card itself, without a sound (heal_pokemon already plays the heal
## chime). Skipped when a heal ATTACK (Recover...) just played its own animation on this card. Fire and forget.
func play_heal(card: card_object) -> void:
	if not _enabled() or card == null:
		return
	if not _last_play.is_empty() and int(_last_play["turn"]) == main.turn_number and _last_play.get("attacker") == card \
			and str((_last_play["recipe"] as Dictionary).get("element", "")) == "heal":
		return
	var recipe := _special_recipe("heal", "heal", "")
	if recipe.is_empty():
		return
	await play(card, card, recipe, {})


## The debugger: `name` exactly as the map has it, played with the attack's own type and cost, then its
## first Special Condition. Ignores reduce-motion so it can always be seen.
## `which`: "new" / "old" plays that version; "" plays whichever the game uses (its swap).
func preview_attack(name: String, attacker: card_object, defender: card_object, which: String = "") -> void:
	if which == "old" or (which == "" and is_swapped(name)):
		if legacy != null:
			print("ATTACK VFX: preview '", name, "' -> OLD animation")
			await legacy.preview_attack(name, attacker, defender)
		return
	if name.to_lower() in WAVE_ATTACKS:
		print("ATTACK VFX: preview '", name, "' -> scripted Do the Wave")
		await play_do_the_wave(attacker, defender, {"damage": PREVIEW_DAMAGE})
		return
	var info: Dictionary = _map.get(name, {})
	var recipe := recipe_by_name(name, str(info.get("type", "Colorless")), int(info.get("cost", 1)))
	if not recipe.is_empty() and (int(info.get("cost", 1)) >= MEGA_COST or name.to_lower() in MEGA_EXTRA):
		recipe["_mega"] = true   # SUPER ATTACKS: the tester shows the escalation too
	var react := {"damage": PREVIEW_DAMAGE} if bool(info.get("dmg", false)) else {}
	print("ATTACK VFX: preview '", name, "' -> ", recipe.get("_id", "?"))
	_last_play = {"recipe": recipe, "attacker": attacker, "turn": main.turn_number}
	await play(attacker, defender, recipe, react)
	# Attacks that damage the Bench: each of the defender's benched Pokémon takes its hit in turn.
	if bool(info.get("bench", false)):
		_bench_next = 0.0
		for card in _bench_of(defender):
			await bench_hit(card, PREVIEW_DAMAGE, true)
		await _wait(0.5)
	var st: Array = info.get("status", [])
	if not st.is_empty():
		await preview_status(defender, str(st[0]))


func preview_status(card: card_object, kind: String) -> void:
	if not _status.has(kind):
		return
	if main.card_fx != null:
		main.card_fx.status(card, kind)   # the card's own sway / tint -- which also plays the animation
		await _wait(1.6)
	else:
		await play(card, card, _status_recipe(kind), {})


func _enabled() -> bool:
	return main != null and not _map.is_empty() and not GameState.is_motion_reduced() \
		and GameState.match_time(1.0) > 0.02


# ============================================================
# OLD / NEW SWAPS (2026-12-05, user)
# ============================================================
# The pre-Gen 9 Mystery Dungeon animations live on in Legacy_Attack_VFX.gd (the old Attack_VFX, frozen). An
# attack listed in Attack_Animation_Data/attack_anim_swaps.json plays its OLD animation in game: its declare
# beat, hit, bench hits and Do the Wave all go to `legacy`. Statuses, powers and heals always play the new ones.
# The DEL attack animation tester plays both versions and toggles the swap (it writes the file -- a dev tool,
# res:// is only writable from the editor).

func _setup_legacy() -> void:
	var sw := _load_json(SWAPS_FILE)
	for n in sw.get("swapped", []):
		_swaps[str(n)] = true
	if not FileAccess.file_exists(DATA_DIR + "vfx_recipes.json"):
		return
	legacy = LEGACY_PLAYER.new()
	legacy.name = "LegacyAttackVFX"
	legacy.main = main
	legacy.owner_vfx = self
	add_child(legacy)
	if not _swaps.is_empty():
		print("ATTACK VFX: ", _swaps.size(), " attack(s) swapped to their OLD animation: ", ", ".join(swapped_names()))


func is_swapped(name: String) -> bool:
	return _swaps.has(name.strip_edges())


func _use_legacy(attack: Dictionary) -> bool:
	return legacy != null and is_swapped(str(attack.get("name", "")))


func swapped_names() -> Array:
	var k := _swaps.keys()
	k.sort_custom(func(a, b): return str(a).naturalnocasecmp_to(str(b)) < 0)
	return k


func has_legacy() -> bool:
	return legacy != null


## Debugger: the OLD recipe an attack plays (its id, body, reaction...), with the attack's own type and cost.
func legacy_recipe(name: String) -> Dictionary:
	if legacy == null:
		return {}
	var info: Dictionary = _map.get(name, {})
	var old_info: Dictionary = legacy.attack_info(name)
	var t := str(info.get("type", old_info.get("type", "Colorless")))
	var c := int(info.get("cost", old_info.get("cost", 1)))
	return legacy.recipe_by_name(name, t, c)


## Turns an attack's swap on / off and saves the list.
func set_swapped(name: String, on: bool) -> bool:
	name = name.strip_edges()
	if on:
		_swaps[name] = true
	else:
		_swaps.erase(name)
	var f := FileAccess.open(DATA_DIR + SWAPS_FILE, FileAccess.WRITE)
	if f == null:
		push_warning("ATTACK VFX: can't write " + DATA_DIR + SWAPS_FILE + " (" + error_string(FileAccess.get_open_error()) + ")")
		return false
	f.store_string(JSON.stringify({"_note": "Attacks that play their OLD (pre-Gen 9) animation. Toggled in the DEL attack animation tester.",
		"swapped": swapped_names()}, "\t"))
	f.close()
	print("ATTACK VFX: '", name, "' now plays its ", "OLD" if on else "NEW", " animation")
	return true


# ============================================================
# CHOOSING AN ANIMATION
# ============================================================
# A recipe is {"_id", "anim", "extras" (the "X hit 2..N" animations of a multi-hit move), "hits", "element",
# "react", "move", "power", "recoil", "_sfx", "_sfx_len", "sfx_start"}, built from the attack's map entry.


func recipe_for(attacker: card_object, attack: Dictionary) -> Dictionary:
	var name := str(attack.get("name", "")).strip_edges()
	var types: Array = attacker.get_effective_types() if attacker != null else []
	var t: String = str(types[0]) if not types.is_empty() else "Colorless"
	var cost := int(attack.get("convertedEnergyCost", (attack.get("cost", []) as Array).size()))
	return recipe_by_name(name, t, cost)


## Also used by the debugger, with the attack's own type and cost from the map.
func recipe_by_name(name: String, type: String, cost: int) -> Dictionary:
	var m: Dictionary = _map.get(name, {})
	if m.is_empty():
		var anim := str(TYPE_FALLBACK.get(type, TYPE_FALLBACK["Colorless"]))
		m = {"anim": anim, "move": anim.trim_prefix("Move:"), "element": str(TYPE_ELEMENT.get(type, "normal")), "cost": cost}
	return _recipe_from(m)


func _recipe_from(m: Dictionary) -> Dictionary:
	var anim := str(m.get("anim", ""))
	if anim == "":
		return {}
	var extras: Array = m.get("hits", [])
	# ISSUE #608: a card attack lands ONCE unless it says otherwise. The "X hit 2..N" extras of a multi-hit
	# move (Tail Slap, Fury Swipes...) are only played when a coin-flip attack reports its heads through
	# set_pending_hits() -> _apply_hits(). Before, every attack aliased to such a move (Tail Whap, Tail Rap,
	# Fin Smack, Snap Tail...) played all 5 hits.
	var r := {"_id": anim, "anim": anim, "extras": extras.duplicate(), "hits": 1,
		"element": str(m.get("element", "normal")), "react": str(m.get("react", "knock")), "move": str(m.get("move", ""))}
	for k in ["power", "recoil", "sfx_start"]:
		if m.has(k):
			r[k] = m[k]
	if m.has("sfx"):
		r["_sfx"] = str(m["sfx"])
	if m.has("sfx_len"):
		r["_sfx_len"] = float(m["sfx_len"])   # ISSUE #383: play only the first hit of the clip
	return r


## The debugger's "Animations" list: an animation as the first attack that uses it plays it (its element,
## reaction and sound), or plain.
func recipe_by_id(rid: String) -> Dictionary:
	if _by_anim.has(rid):
		var r := _recipe_from(_map[_by_anim[rid][0]])
		r["_id"] = rid
		return r
	if pack.anim(rid).is_empty():
		return {}
	return {"_id": rid, "anim": rid, "extras": [], "hits": 1, "element": "normal", "react": "knock"}


func _status_recipe(kind: String) -> Dictionary:
	if not _status.has(kind):
		return {}
	return {"_id": "status " + kind, "anim": str(_status[kind]), "hits": 1, "react": "none",
		"element": str(_status_elem.get(kind, "normal")), "_sfx": str(_status_sfx.get(kind, "")), "sfx_start": true}


func _special_recipe(key: String, element: String, clip: String) -> Dictionary:
	var anim := str(_special.get(key, ""))
	if anim == "":
		return {}
	var r := {"_id": key + " " + anim, "anim": anim, "hits": 1, "react": "none", "element": element, "sfx_start": true}
	if clip != "":
		r["_sfx"] = clip
	return r


## Every animation a recipe plays: its own, then its extra hits.
func _anims_of(r: Dictionary) -> Array:
	var out: Array = []
	if str(r.get("anim", "")) != "":
		out.append(str(r["anim"]))
	for x in r.get("extras", []):
		out.append(str(x))
	return out


## The extra hits of a multi-hit play: hits - 1 of the "X hit 2..N" animations, the last repeating; the move's
## own animation again when it has none.
func _extras_for(r: Dictionary) -> Array:
	var n := maxi(0, int(r.get("hits", 1)) - 1)
	var list: Array = r.get("extras", [])
	var out: Array = []
	for i in n:
		out.append(str(list[mini(i, list.size() - 1)]) if not list.is_empty() else str(r.get("anim", "")))
	return out


## Debugger / map lookups.
func attack_names() -> Array:
	var names := _map.keys()
	names.sort_custom(func(a, b): return str(a).naturalnocasecmp_to(str(b)) < 0)
	return names

func attack_info(name: String) -> Dictionary:
	return _map.get(name, {})


## Every pack animation the debugger can play (the OppMove: copies are left out: the player mirrors Move: itself).
func recipe_ids() -> Array:
	return pack.anim_names().filter(func(n): return not str(n).begins_with("OppMove:"))

## Debugger: the attacks that play `anim`.
func anim_users(anim: String) -> Array:
	return _by_anim.get(anim, [])

func status_kinds() -> Array:
	return _status.keys()


# ============================================================
# PLAYING
# ============================================================


func _make_ctx(attacker: card_object, defender: card_object, recipe: Dictionary, react: Dictionary) -> _Ctx:
	var ctx := _Ctx.new()
	ctx.attacker = attacker
	ctx.defender = defender if defender != null else attacker
	ctx.recipe = recipe
	ctx.elem = _elements.get(str(recipe.get("element", "normal")), {})
	ctx.a_rect = _card_rect(attacker)
	ctx.d_rect = _card_rect(ctx.defender)
	ctx.react = react
	if ctx.a_rect.size == Vector2.ZERO and ctx.d_rect.size == Vector2.ZERO:
		return null
	if ctx.a_rect.size == Vector2.ZERO:
		ctx.a_rect = ctx.d_rect
	if ctx.d_rect.size == Vector2.ZERO:
		ctx.d_rect = ctx.a_rect
	var d: Vector2 = ctx.d_rect.get_center() - ctx.a_rect.get_center()
	if d.length() > 1.0:
		ctx.dir = d.normalized()
	elif attacker.is_owner_opp(main):
		ctx.dir = Vector2.LEFT   # a status on the opponent's card: face their way
	return ctx


## Plays `recipe` from `attacker` at `defender`. `react` is {"damage", "weak", "resisted", "drama"} for a hit
## (the defender reacts at the animation's impact frame), or empty for none.
func play(attacker: card_object, defender: card_object, recipe: Dictionary, react: Dictionary) -> void:
	if attacker == null or recipe.is_empty():
		return
	var bench := bool(recipe.get("_bench", false))
	var mega := bool(recipe.get("_mega", false)) and not bench
	_load_recipe_now(recipe, mega)   # ISSUE #524
	var ctx := _make_ctx(attacker, defender, recipe, react)
	if ctx == null:
		return
	var a: Dictionary = pack.anim(str(recipe.get("anim", "")))
	var self_only: bool = ctx.defender == ctx.attacker or bool(a.get("self", false))
	var extras := _extras_for(recipe)
	if not (recipe.get("extras", []) as Array).is_empty():
		print("ISSUE #608 FIX ACTIVE: '", recipe.get("_id", "?"), "' plays ", 1 + extras.size(), " hit(s) (multi-hit extras only on coin heads)")
	var est: float = pack.length_of(a)
	for x in extras:
		est += pack.length_of(pack.anim(x))
	var dim_rect: ColorRect = null
	if mega:
		dim_rect = _dim_start(ctx, MEGA_DIM, est + 0.8 + MEGA_WINDUP)
		await _mega_windup(ctx)
		if _bail():
			_cleanup(ctx)
			if dim_rect != null and is_instance_valid(dim_rect):
				dim_rect.queue_free()
			return
	_sfx_begin(ctx, est, pack.impact_of(a), self_only)
	if str(recipe.get("move", "")) in QUAKE_MOVES and not bench:
		_quake(ctx, GameState.match_time(QUAKE_TIME))
	var g: Dictionary = pack.geometry(ctx.a_rect, ctx.d_rect, (MEGA_SIZE if mega else 1.0) * (BENCH_SIZE if bench else 1.0))
	var damaging := not ctx.react.is_empty() and ctx.defender != ctx.attacker
	var user: card_object = null if bench else ctx.attacker
	var target: card_object = ctx.defender if ctx.defender != ctx.attacker else null
	var self_t: bool = str(recipe.get("move", "")) in SELF_T_MOVES and not bench   # ISSUE #582
	if self_t:
		print("ISSUE #582 FIX ACTIVE: ", recipe.get("move", ""), " moves the user only")
	if str(recipe.get("move", "")) in FRONT_MOVES:
		print("ISSUE #597 FIX ACTIVE: ", recipe.get("move", ""), " drawn over the cards")
	await pack.play(a, g, {"on_impact": func() -> void: _impact(ctx), "user": user, "target": target,
		"only_target": bench, "target_hold": func() -> bool: return damaging and ctx.impact_done, "self_t": self_t,
		"all_front": str(recipe.get("move", "")) in FRONT_MOVES})   # ISSUE #597
	for x in extras:
		if _bail():
			break
		await pack.play(pack.anim(x), g, {"user": user, "target": target, "only_target": bench,
			"target_hold": func() -> bool: return damaging})
	# A hit whose animation never reached the target still lands.
	_impact(ctx)
	if bool(recipe.get("recoil", false)) and not bench and main.card_fx != null:
		_recoil(ctx)
	await ctx.jobs.wait_all()
	if dim_rect != null:
		await _dim_end(dim_rect)
	_sfx_end_with_anim(ctx)   # AUDIT 2026-11-18
	_cleanup(ctx)


## Hurt by its own attack: the attacker shudders and flushes red.
func _recoil(ctx: _Ctx) -> void:
	ctx.jobs.add()
	var dir := ctx.dir
	await main.card_fx.motion(ctx.attacker, GameState.match_time(RECOIL_TIME), func(e: Dictionary, f: float) -> void:
		var amp := RECOIL_PX * (1.0 - f)
		e["offset"] = -dir * amp * absf(sin(f * 18.0))
		e["tint"] = Color.WHITE.lerp(Color(1.6, 0.7, 0.7), sin(f * PI) * 0.8))
	ctx.jobs.finish()


## AUDIT 2026-11-18: the animation is over - any of its move sounds still playing get SFX_END_TAIL more, then fade.
## (The clip after the impact used to run on for up to SFX_MAX_LEN whatever the animation did: a 2.4 s Gust
## clip under a 1.1 s Gust.)
func _sfx_end_with_anim(ctx: _Ctx) -> void:
	ctx.sfx_plan = {}
	var live: Array = ctx.sfx_players.filter(func(p): return is_instance_valid(p) and not p.has_meta("released"))
	ctx.sfx_players.clear()
	if live.is_empty():
		return
	await get_tree().create_timer(SFX_END_TAIL).timeout
	for p in live:
		if is_instance_valid(p) and not p.has_meta("released"):
			_sfx_stop(p, SFX_END_FADE)


# ============================================================
# DEFENDER REACTIONS
# ============================================================

## The defender reacts once, when the first impact step starts (or on the bump).
func _impact(ctx: _Ctx) -> void:
	if ctx.impact_done:
		return
	ctx.impact_done = true
	_sfx_impact(ctx)
	var screen: Dictionary = ctx.recipe.get("screen", {})
	var drama := float(ctx.react.get("drama", 0.0))
	if bool(ctx.recipe.get("_bench", false)):
		drama = 0.0
	var shake := 0.0
	if bool(ctx.recipe.get("_mega", false)) and not bool(ctx.recipe.get("_bench", false)):
		_mega_impact(ctx)   # SUPER ATTACKS: its own flash, shake, explosions... (one flash only)
		drama = maxf(drama, 1.0)
		shake = MEGA_SHAKE_PX
	else:
		if screen.has("flash"):
			_screen_flash(ctx, Color(str(screen["flash"])))
		elif drama >= DRAMA_FLASH_FROM:
			_drama_flash(ctx, drama)
		shake = float(screen.get("shake", 0.0))
		if shake > 0.0:
			shake *= 1.0 + DRAMA_SHAKE_BOOST * drama
		elif drama >= DRAMA_SHAKE_FROM:
			shake = DRAMA_SHAKE_MAX * drama
		if shake > 0.0:
			_screen_shake(ctx, shake)
	if drama >= DRAMA_BENCH_FROM and main.card_fx != null and ctx.defender != null:
		for c in _bench_of(ctx.defender):
			if c != null:
				main.card_fx.jolt(c, QUAKE_PX * drama, QUAKE_STEP, maxi(2, int(0.35 / QUAKE_STEP)))
	if drama > 0.0:
		print("ATTACK VFX DRAMA: ", snappedf(drama, 0.01), " shake ", snappedf(shake, 0.1))
	if ctx.defender == null or ctx.defender == ctx.attacker:
		return
	ctx.jobs.add()
	_react_now(ctx)


func _react_now(ctx: _Ctx) -> void:
	await _react(ctx)
	ctx.jobs.finish()


func _react(ctx: _Ctx) -> void:
	var fx = main.card_fx
	if fx == null:
		return
	var hit := not ctx.react.is_empty()
	var damage := int(ctx.react.get("damage", 0))
	var weak := bool(ctx.react.get("weak", false))
	var resisted := bool(ctx.react.get("resisted", false))
	var mult: float = WEAK_MULT if weak else (RESIST_MULT if resisted else 1.0)
	var style := str(ctx.recipe.get("react", "knock"))
	if str(ctx.recipe.get("power", "")) == "heavy":
		mult *= HEAVY_MULT
	var moving := hit and damage > 0
	if not moving:
		style = "none"
	# Colour: the hit flash, then the element's lingering tint. Weakness / Resistance keep their colours.
	var flash: Color = _elem_colour(ctx, "flash", FLASH_PLAIN)
	if weak:
		flash = FLASH_WEAK
	elif resisted:
		flash = FLASH_RESIST if damage > 0 else FLASH_ZERO_RESIST
	var flashing := hit and (damage > 0 or resisted)
	var linger: Color = _elem_colour(ctx, "linger", Color.WHITE)
	var linger_mode := str(ctx.elem.get("linger_mode", "fade"))
	var linger_time := float(ctx.elem.get("linger_time", 0.0))
	if not bool(ctx.recipe.get("linger", true)) or not ctx.elem.has("linger"):
		linger_time = 0.0
	if not hit and linger_time <= 0.0:
		return
	if not hit:
		linger_time = maxf(linger_time, 0.5)
	var hits := maxi(1, int(ctx.recipe.get("hits", 1)))
	var dir := ctx.dir
	mult *= 1.0 + DRAMA_KNOCK_BOOST * float(ctx.react.get("drama", 0.0))   # DRAMA: big hits knock further
	if bool(ctx.recipe.get("_mega", false)):
		mult *= MEGA_KNOCK   # SUPER ATTACKS
	var kb := dir * KNOCK_PX * mult
	var style_time := 0.0
	match style:
		"none": style_time = 0.0
		"multi": style_time = MULTI_GAP * float(hits) + KNOCK_SETTLE
		"spin": style_time = 0.55
		"lift": style_time = 0.6
		"toss": style_time = TOSS_LAND + TOSS_SETTLE
		"squash", "squeeze": style_time = 0.5
		"jolt", "shake": style_time = 0.55
		"freeze": style_time = 0.3
		_: style_time = KNOCK_OUT + maxf(KNOCK_SETTLE, WIGGLE_STEP * WIGGLE.size())
	var base_total := maxf(style_time, (FLASH_FADE if flashing else 0.0) + linger_time)
	if base_total <= 0.0:
		return
	var total := GameState.match_time(base_total)
	var fn := func(e: Dictionary, f: float) -> void:
		var t := f * base_total   # base seconds, so the shapes below read in the TWEAKABLE units
		# ---- motion ----
		var off := Vector2.ZERO
		var rot := 0.0
		var sc := Vector2.ONE
		match style:
			"knock":
				off = _knock(kb, t)
				rot = _wiggle(t, mult)
			"multi":
				for i in hits:
					var ti := t - MULTI_GAP * float(i)
					if ti >= 0.0:
						off += _knock(kb * 0.55, ti)
				rot = _wiggle(t - MULTI_GAP * float(hits - 1), mult * 0.7)
			"spin":
				off = _knock(kb, t)
				rot = TAU * _ease_out(clampf(t / 0.5, 0.0, 1.0))
			"lift":
				if t < 0.2:
					off = Vector2(0, -LIFT_PX * _ease_out(t / 0.2))
					rot = 0.1 * (t / 0.2)
				elif t < 0.28:
					off = Vector2(0, -LIFT_PX)
					rot = 0.1
				elif t < 0.36:
					var p := (t - 0.28) / 0.08
					off = Vector2(0, -LIFT_PX * (1.0 - p * p))
					rot = 0.1 * (1.0 - p)
				else:
					var p := clampf((t - 0.36) / 0.24, 0.0, 1.0)
					sc = Vector2(1.0 + 0.12 * (1.0 - p) * cos(p * 9.0), 1.0 - 0.16 * (1.0 - p) * cos(p * 9.0))
					off = Vector2(0, 4.0 * (1.0 - p))
			"toss":
				# ISSUE #487: up and away, gone, back down hard, squash.
				if t < TOSS_UP:
					var p := t / TOSS_UP
					off = Vector2(0, -TOSS_HEIGHT * p * p)
					rot = TAU * TOSS_SPINS_UP * p
				elif t < TOSS_UP + TOSS_HANG:
					off = Vector2(0, -TOSS_HEIGHT)
				elif t < TOSS_LAND:
					var p := (t - TOSS_UP - TOSS_HANG) / TOSS_DOWN
					off = Vector2(0, -TOSS_HEIGHT * (1.0 - p * p))
					rot = -TAU * TOSS_SPINS_DOWN * (1.0 - p)
				else:
					var p := clampf((t - TOSS_LAND) / TOSS_SETTLE, 0.0, 1.0)
					sc = Vector2(1.0 + 0.2 * (1.0 - p) * cos(p * 9.0), 1.0 - 0.26 * (1.0 - p) * cos(p * 9.0))
					off = Vector2(0, 6.0 * (1.0 - p))
			"squash":
				var p := clampf(t / 0.5, 0.0, 1.0)
				var k := (1.0 - p) * cos(p * 12.0)
				sc = Vector2(1.0 + 0.18 * k * mult * 0.7, 1.0 - 0.24 * k * mult * 0.7)
				off = _knock(kb * 0.5, t) + Vector2(0, 10.0 * maxf(k, 0.0))
			"squeeze":
				var p := clampf(t / 0.5, 0.0, 1.0)
				sc = Vector2(1.0 - 0.14 * absf(sin(p * TAU)) * (1.0 - p * 0.5), 1.0 + 0.04 * absf(sin(p * TAU)))
			"jolt":
				var i := int(t / JOLT_STEP)
				var amp := JOLT_PX * mult * clampf(1.0 - t / 0.55, 0.0, 1.0)
				off = Vector2(amp if i % 2 == 0 else -amp, (amp * 0.3) if i % 3 == 0 else 0.0)
			"shake":
				var amp := 6.0 * mult * clampf(1.0 - t / 0.55, 0.0, 1.0)
				off = Vector2(sin(t * 60.0) * amp, cos(t * 47.0) * amp * 0.5)
			"freeze":
				var amp := 3.0 * clampf(1.0 - t / 0.3, 0.0, 1.0)
				off = Vector2(sin(t * 80.0) * amp, 0.0)
		e["offset"] = off
		e["rot"] = rot
		e["scale"] = sc
		# ---- colour ----
		var col := Color.WHITE
		var lt := t
		if flashing:
			if t < FLASH_IN:
				col = flash
			elif t < FLASH_FADE:
				col = flash.lerp(_linger_at(linger, linger_mode, 0.0, linger_time), (t - FLASH_IN) / (FLASH_FADE - FLASH_IN))
			lt = t - FLASH_FADE
		if lt >= 0.0 and (not flashing or t >= FLASH_FADE):
			col = _linger_at(linger, linger_mode, lt, linger_time)
		if style == "multi" and flashing:
			for i in range(1, hits):
				var ti := t - MULTI_GAP * float(i)
				if ti >= 0.0 and ti < FLASH_IN:
					col = flash
		e["tint"] = col
	if style == "toss":
		_toss_landing(ctx)
	await fx.motion(ctx.defender, total, fn)


## ISSUE #487: the crash back down - the screen shakes, every Pokémon on the defender's bench jolts and
## the bang plays, the moment the tossed card lands.
func _toss_landing(ctx: _Ctx) -> void:
	await get_tree().create_timer(GameState.match_time(TOSS_LAND)).timeout
	if _bail():
		return
	_screen_shake(ctx, TOSS_SHAKE)
	_sfx_play(TOSS_BANG_CLIP, 0.0, -1.0, HIT_DB, 0.9)
	var fx = main.card_fx
	if fx != null:
		var count := maxi(2, int(0.5 / QUAKE_STEP))
		for c in _bench_of(ctx.defender):
			if c != null:
				fx.jolt(c, QUAKE_PX * 1.6, QUAKE_STEP, count)


func _knock(kb: Vector2, t: float) -> Vector2:
	if t <= 0.0:
		return Vector2.ZERO
	if t < KNOCK_OUT:
		return kb * _ease_out(t / KNOCK_OUT)
	var p := clampf((t - KNOCK_OUT) / KNOCK_SETTLE, 0.0, 1.0)
	return kb * (1.0 - (0.5 - 0.5 * cos(p * PI)))


func _wiggle(t: float, mult: float) -> float:
	var s := t - KNOCK_OUT
	if s < 0.0:
		return 0.0
	var i := int(s / WIGGLE_STEP)
	if i >= WIGGLE.size() - 1:
		return 0.0
	var fr := (s - float(i) * WIGGLE_STEP) / WIGGLE_STEP
	return lerpf(float(WIGGLE[i]), float(WIGGLE[i + 1]), fr) * mult


## The lingering element tint `t` seconds after the flash.
func _linger_at(c: Color, mode: String, t: float, dur: float) -> Color:
	if dur <= 0.0:
		return Color.WHITE
	var k := clampf(1.0 - t / dur, 0.0, 1.0)
	match mode:
		"flicker":
			k *= 1.0 if int(t / 0.06) % 2 == 0 else 0.25
		"pulse":
			k *= 0.55 + 0.45 * cos(t * 12.0)
	return Color.WHITE.lerp(c, k)


# ============================================================
# SOUND
# ============================================================
# Every recipe has a Gen 4 move clip ("sfx"; an attack that IS a game move overrides it with its own,
# "_sfx"). Each clip knows where its main hit lands ("hit", from attack_sfx_import.py), so:
#   - a clip with a build-up (Fire Blast's spinning wheel, Thunderbolt's charge) starts as the animation
#     starts -- skipping into it if the animation reaches its impact sooner -- and cuts to the hit the
#     moment the impact lands; a move split into "part 1" / "part 2" plays part 1, then part 2 on impact
#   - a clip that IS the hit (Tackle, Mega Punch) plays on the impact / bump
#   - a multi-hit reaction plays the move's single-hit take once per hit
#   - a non-damaging or power-up attack just plays its clip from the start
# Damage adds the battle "hit" thump (super effective / not very effective for Weakness / Resistance).

## True when move sounds are playing -- main skips its old generic damage / status sounds then.
func sfx_on() -> bool:
	return _enabled() and not _sfx.is_empty()


## Debugger: every clip, its analysis, and a plain play of it.
func sound_clips() -> Array:
	var k := _sfx.keys()
	k.sort_custom(func(x, y): return str(x).naturalnocasecmp_to(str(y)) < 0)
	return k

func sound_info(clip: String) -> Dictionary:
	return _sfx.get(clip, {})

func audition(clip: String) -> void:
	_sfx_play(clip, 0.0, -1.0, MOVE_DB, 1.0)


## True if a hit thump played in the last moment (main's generic damage sound would double it).
func hit_sound_recent() -> bool:
	if legacy != null and legacy.hit_sound_recent():
		return true
	return Time.get_ticks_msec() / 1000.0 - _last_hit_sound < 1.5


## ISSUE #544: Gen 4 move clips that are really some Pokémon's cry. The ATTACKER's own cry plays instead,
## treated per move. TWEAKABLE: pitch, db (on top of MOVE_DB), cut (seconds, 0 = whole cry), repeats,
## gap, and the bus effects - drive (distortion 0..1), reverb (room 0..1), echo (delay seconds, 0 = none),
## fx (0..1, default 1: scales how loud the reverb / echo tail is - Roar was far too echoey at 1).
const CRY_MOVES := {
	"Growl":       {"pitch": 0.8,  "db": -3.0, "cut": 0.45},                                   # small, quick, lowered
	"Roar":        {"pitch": 0.85, "db": 2.0,  "reverb": 0.9, "echo": 0.18, "fx": 0.2},         # long and echoey (tail -80%)
	"Hyper Voice": {"pitch": 1.0,  "db": 4.0,  "drive": 0.55},                                  # loud and distorted
	"Uproar":      {"pitch": 1.1,  "db": 2.0,  "drive": 0.3, "repeats": 3, "gap": 0.22},       # a rowdy burst
	"Howl":        {"pitch": 0.9,  "db": 0.0,  "reverb": 0.7},
	"Chatter":     {"pitch": 1.35, "db": -1.0, "cut": 0.3, "repeats": 3, "gap": 0.14},
	"Roar of Time": {"pitch": 0.7, "db": 3.0,  "drive": 0.35, "reverb": 0.95, "echo": 0.25},
}


## ISSUE #544: plays the attacker's cry for a CRY_MOVES clip. FALSE when the attacker has no cry, so the
## move's own clip plays as before.
func _play_attack_cry(ctx: _Ctx, clip: String) -> bool:
	if ctx.attacker == null or not CRY_MOVES.has(clip):
		return false
	var stream: AudioStream = SoundManagerScript.cry_stream_for(ctx.attacker)
	if stream == null:
		return false
	var spec: Dictionary = CRY_MOVES[clip]
	var bus := _cry_fx_bus(clip, spec)
	var pitch := float(spec.get("pitch", 1.0)) * float(ctx.recipe.get("sfx_pitch", 1.0))
	var db := MOVE_DB + float(spec.get("db", 0.0))
	var cut := float(spec.get("cut", 0.0))
	var repeats := int(spec.get("repeats", 1))
	_cry_burst(ctx, stream, bus, pitch, db, cut, repeats, float(spec.get("gap", 0.2)))
	return true


func _cry_burst(ctx: _Ctx, stream: AudioStream, bus: String, pitch: float, db: float, cut: float, repeats: int, gap: float) -> void:
	for i in repeats:
		if _voices >= MAX_VOICES or _bail():
			return
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = bus
		p.volume_db = db
		p.pitch_scale = maxf(0.1, pitch * (1.0 + 0.05 * float(i % 2)))
		add_child(p)
		_voices += 1
		p.finished.connect(func() -> void: _sfx_release(p))
		p.play()
		ctx.sfx_players.append(p)
		var full: float = stream.get_length() / p.pitch_scale
		var length: float = minf(cut, full) if cut > 0.0 else full
		# The reverb / echo tail rings on after the voice itself, so an effected cry is held a little longer.
		_sfx_stop_after(p, length + SFX_FADE + (0.6 if bus != SoundManagerScript.CRIES_BUS else 0.1))
		if i < repeats - 1:
			await get_tree().create_timer(maxf(GameState.match_time(gap), 0.05)).timeout


## A bus per CRY_MOVES entry with its distortion / reverb / echo, sent to the Cries bus so the Options
## "Cries" slider still sets the level. Built once; a plain entry just uses the Cries bus.
func _cry_fx_bus(clip: String, spec: Dictionary) -> String:
	var drive := float(spec.get("drive", 0.0))
	var room := float(spec.get("reverb", 0.0))
	var echo := float(spec.get("echo", 0.0))
	var fx := clampf(float(spec.get("fx", 1.0)), 0.01, 1.0)
	if drive <= 0.0 and room <= 0.0 and echo <= 0.0:
		return SoundManagerScript.CRIES_BUS
	var bus_name := "AttackCry_" + clip.replace(" ", "")
	if AudioServer.get_bus_index(bus_name) != -1:
		return bus_name
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, SoundManagerScript.CRIES_BUS)
	if drive > 0.0:
		var d := AudioEffectDistortion.new()
		d.mode = AudioEffectDistortion.MODE_OVERDRIVE
		d.drive = drive
		d.post_gain = -4.0 * drive
		AudioServer.add_bus_effect(idx, d)
	if echo > 0.0:
		var e := AudioEffectDelay.new()
		e.tap1_active = true
		e.tap1_delay_ms = echo * 1000.0
		e.tap1_level_db = -8.0 + linear_to_db(fx)
		e.tap2_active = true
		e.tap2_delay_ms = echo * 2000.0
		e.tap2_level_db = -14.0 + linear_to_db(fx)
		e.feedback_active = false
		AudioServer.add_bus_effect(idx, e)
	if room > 0.0:
		var r := AudioEffectReverb.new()
		r.room_size = room
		r.wet = (0.35 + 0.25 * room) * fx
		r.dry = 1.0
		AudioServer.add_bus_effect(idx, r)
	return bus_name


func _sfx_begin(ctx: _Ctx, est: float, est_imp_base: float, self_only: bool) -> void:
	var clip := str(ctx.recipe.get("_sfx", ctx.recipe.get("sfx", "")))
	if clip == "" or not _sfx.has(clip):
		return
	# ISSUE #544: a move clip that is a cry -> the attacker's own cry, treated for the move.
	if _play_attack_cry(ctx, clip):
		return
	var info: Dictionary = _sfx[clip]
	var pitch := float(ctx.recipe.get("sfx_pitch", 1.0))
	var db: float = STATUS_DB if ctx.attacker == ctx.defender else MOVE_DB
	var est_real := GameState.match_time(est)
	var hit := float(info.get("hit", 0.0))
	var base := clip.trim_suffix(" part 1").trim_suffix(" part 2")
	var split := _sfx.has(base + " part 1") and _sfx.has(base + " part 2")
	# AUDIT 2026-11-18: a non-damaging attack with an effect ON the defender (Sleep Powder, Confuse Ray, Attract...)
	# now lines its clip's main hit up with that effect like a damaging one does - it used to play from the start
	# and was cut at the animation's end, often before its hit (236 attacks). Clips without a build-up keep
	# starting with the animation. "sfx_start" recipes (the attacker IS the sound: Screech, Hyper Voice,
	# Growl...) always play from the start.
	# AUDIT 2026-11-19: "sfx_align" recipes (Hyper Beam, Sonic Boom, Stomp...) line a no-build-up clip up with the
	# impact even at 0 damage, the way their damaging versions already did - they used to sound 0.3-1.1 s early.
	var aligned := not ctx.react.is_empty() or hit > 0.2 or split or bool(ctx.recipe.get("sfx_align", false))
	var from_start := bool(ctx.recipe.get("sfx_start", false))
	if ctx.attacker == ctx.defender or self_only or not aligned or from_start:
		var dur := float(info.get("dur", 1.0))
		var from := 0.0
		# AUDIT 2026-11-19: a self-side clip whose main hit comes after the animation is over (Charge, Wish, Nasty
		# Plot, Baton Pass...) used to fade before its hit was ever heard: skip in so the hit lands as it ends.
		if ctx.attacker != ctx.defender and (self_only or from_start) and hit > 0.2 \
				and hit / pitch > est_real + SFX_ALIGN_SLACK:
			from = hit - est_real * pitch
			print("AUDIT 2026-11-19 FIX ACTIVE: ", clip, " skipped ", snappedf(from, 0.01), "s so its hit lands at the end")
		var cap := (dur - from) / pitch
		if ctx.attacker == ctx.defender or ctx.react.is_empty():
			cap = minf(cap, est_real + SFX_TAIL)
		ctx.sfx_players.append(_sfx_play(clip, from, cap, db, pitch))
		return
	var hits := int(ctx.recipe.get("hits", 1))
	var one := _one_hit(clip)
	var est_imp := GameState.match_time(est_imp_base)
	# AUDIT 2026-11-18: a recipe with a long charge before its hit (Selfdestruct's gather, Dragon Rage's roar) and a
	# clip that only starts at the hit gets "sfx_windup" played from the start, cut when the impact lands.
	var windup := str(ctx.recipe.get("sfx_windup", ""))
	if windup != "" and _sfx.has(windup) and not split and hit <= 0.2:
		ctx.sfx_start = _sfx_play(windup, 0.0, -1.0, db - 3.0, 1.0)
		ctx.sfx_players.append(ctx.sfx_start)
	if hits > 1 and one != "":
		ctx.sfx_plan = {"multi": one, "hits": hits, "pitch": pitch, "db": db, "len": float(ctx.recipe.get("_sfx_len", -1.0))}
		return
	if hits == 1 and ctx.recipe.has("_sfx_len") and one != "":
		# ISSUE #383: one head -> one punch.
		ctx.sfx_plan = {"multi": one, "hits": 1, "pitch": pitch, "db": db, "len": float(ctx.recipe["_sfx_len"])}
		return
	if split:
		var d1 := float(_sfx[base + " part 1"].get("dur", 0.0))
		_sfx_build_up(ctx, base + " part 1", d1, d1 / pitch, est_imp, db, pitch)
		ctx.sfx_plan = {"clip": base + " part 2", "from": 0.0, "pitch": pitch, "db": db}
		return
	if hit > 0.2:
		# AUDIT 2026-11-19: a multi-hit recipe lines up the FIRST hit of the clip's last run of hits (Swift's three
		# stars, Twineedle's two jabs) with the first visual hit - lining up the last one put the rest before it.
		if hits > 1:
			hit = _run_start(info)
		_sfx_build_up(ctx, clip, hit, hit / pitch, est_imp, db, pitch)
		ctx.sfx_plan = {"clip": clip, "from": maxf(0.0, hit - 0.02), "pitch": pitch, "db": db}
	else:
		ctx.sfx_plan = {"clip": clip, "from": 0.0, "pitch": pitch, "db": db}


## AUDIT 2026-11-18: the build-up of `clip`, whose hit is `hit` clip-seconds in (`hit_real` real seconds at this pitch),
## so that hit lands on the estimated impact `est_imp`: skipped into when the animation is quicker, and STARTED LATER
## when it is slower - it used to start with the animation anyway, so its hit sounded early and again at the impact.
## AUDIT 2026-11-19: the first onset of the run of quick hits (onsets < SFX_RUN_GAP apart) that ends at the clip's "hit".
func _run_start(info: Dictionary) -> float:
	var hit := float(info.get("hit", 0.0))
	var onsets: Array = info.get("onsets", [])
	var start := hit
	for i in range(onsets.size() - 1, -1, -1):
		var o := float(onsets[i])
		if o > hit + 0.001:
			continue
		if start - o > SFX_RUN_GAP:
			break
		start = o
	return start


func _sfx_build_up(ctx: _Ctx, clip: String, hit: float, hit_real: float, est_imp: float, db: float, pitch: float) -> void:
	var late := est_imp - hit_real
	if late <= SFX_ALIGN_SLACK:
		ctx.sfx_start = _sfx_play(clip, maxf(0.0, (hit_real - est_imp) * pitch), -1.0, db, pitch)
		ctx.sfx_players.append(ctx.sfx_start)
		return
	await get_tree().create_timer(late).timeout
	if ctx.impact_done or _bail():
		return
	if ctx.sfx_start != null and is_instance_valid(ctx.sfx_start):
		_sfx_stop(ctx.sfx_start, SFX_CUT_FADE)   # a windup gives way to the move's own build-up
	ctx.sfx_start = _sfx_play(clip, 0.0, -1.0, db, pitch)
	ctx.sfx_players.append(ctx.sfx_start)


func _sfx_impact(ctx: _Ctx) -> void:
	if ctx.sfx_start != null and is_instance_valid(ctx.sfx_start):
		_sfx_stop(ctx.sfx_start, SFX_CUT_FADE)
	ctx.sfx_start = null
	var plan := ctx.sfx_plan
	ctx.sfx_plan = {}
	if plan.has("multi"):
		_sfx_repeat(str(plan["multi"]), int(plan["hits"]), float(plan["pitch"]), float(plan["db"]), float(plan.get("len", -1.0)), ctx)
	elif plan.has("clip"):
		ctx.sfx_players.append(_sfx_play(str(plan["clip"]), float(plan["from"]), SFX_MAX_LEN, float(plan["db"]), float(plan["pitch"])))
	# The battle "hit" thump on damage.
	var damage := int(ctx.react.get("damage", 0))
	var resisted := bool(ctx.react.get("resisted", false))
	if ctx.react.is_empty() or (damage <= 0 and not resisted) or ctx.defender == ctx.attacker:
		return
	var role := "hit"
	if bool(ctx.react.get("weak", false)):
		role = "hit_weak"
	elif resisted:
		role = "hit_resist"
	var bench := bool(ctx.recipe.get("_bench", false))
	if bench:
		role = "bench"
	_last_hit_sound = Time.get_ticks_msec() / 1000.0
	_sfx_later(str(_sounds.get(role, "")), HIT_DELAY, BENCH_DB if bench else HIT_DB, 1.08 if bench else 1.0)


func _sfx_later(clip: String, delay: float, db: float, pitch: float) -> void:
	if clip == "":
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	_sfx_play(clip, 0.0, -1.0, db, pitch)


## One hit per reaction hit, MULTI_GAP apart (match-time scaled, like the reaction itself).
## ISSUE #383: `length` > 0 cuts each repeat to that many seconds (Comet Punch: one punch per head).
func _sfx_repeat(clip: String, hits: int, pitch: float, db: float, length: float = -1.0, ctx: _Ctx = null) -> void:
	if length > 0.0:
		pass
	# AUDIT 2026-11-19: a "1hit" clip with a lead-in before its hit (Pin Missile 1hit 0.93 s, Double Slap 1hit
	# 0.58 s) starts at that hit, so every repeat lands on its reaction hit instead of that late.
	var from := 0.0
	if length <= 0.0:
		from = maxf(0.0, float(_sfx.get(clip, {}).get("hit", 0.0)) - 0.02)
	for i in hits:
		var pl := _sfx_play(clip, from, -1.0, db, pitch * (1.0 + 0.04 * float(i % 2)))
		if ctx != null and pl != null:
			ctx.sfx_players.append(pl)   # AUDIT 2026-11-18
		if length > 0.0 and pl != null:
			_sfx_cut_at(pl, length / maxf(pl.pitch_scale, 0.1))
		if i < hits - 1:
			await get_tree().create_timer(maxf(GameState.match_time(MULTI_GAP), 0.03)).timeout


## Plays `clip` from `from` seconds, for at most `length` seconds (fading out) when length > 0.
func _sfx_play(clip: String, from: float, length: float, db: float, pitch: float) -> AudioStreamPlayer:
	if clip == "" or _voices >= MAX_VOICES:
		return null
	var stream := _sfx_stream(clip)
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = SFX_BUS
	p.volume_db = db
	p.pitch_scale = maxf(0.1, pitch * randf_range(1.0 - PITCH_JITTER, 1.0 + PITCH_JITTER))
	add_child(p)
	_voices += 1
	p.finished.connect(func() -> void: _sfx_release(p))
	p.play(clampf(from, 0.0, maxf(0.0, float(_sfx.get(clip, {}).get("dur", 0.0)) - 0.02)))
	if length <= 0.0:
		# Uncapped: still released on a timer in case `finished` never comes (a muted / dummy audio driver).
		length = float(_sfx.get(clip, {}).get("dur", 1.0)) / p.pitch_scale + SFX_FADE + 0.1
	_sfx_stop_after(p, length)
	return p


## ISSUE #383: a hard-ish cut (SFX_ONE_HIT_FADE) right at the end of the first hit, before the next one in the clip.
func _sfx_cut_at(p: AudioStreamPlayer, at: float) -> void:
	await get_tree().create_timer(maxf(at, 0.01)).timeout
	if is_instance_valid(p):
		_sfx_stop(p, SFX_ONE_HIT_FADE)


func _sfx_stop_after(p: AudioStreamPlayer, length: float) -> void:
	await get_tree().create_timer(maxf(length - SFX_FADE, 0.01)).timeout
	if is_instance_valid(p):   # it may have finished and been freed already
		_sfx_stop(p, SFX_FADE)


func _sfx_stop(p: Variant, fade: float) -> void:
	if not is_instance_valid(p) or p.has_meta("released"):
		return
	var tw: Tween = p.create_tween()
	tw.tween_property(p, "volume_db", -60.0, maxf(fade, 0.01))
	await tw.finished
	_sfx_release(p)


func _sfx_release(p: Variant) -> void:
	if not is_instance_valid(p) or p.has_meta("released"):
		return
	p.set_meta("released", true)
	_voices = maxi(0, _voices - 1)
	p.stop()
	p.queue_free()


func _sfx_stream(clip: String) -> AudioStream:
	if not _streams.has(clip):
		var s = load(SFX_DIR + clip + ".ogg")
		_streams[clip] = s if s is AudioStream else null
		if _streams[clip] == null:
			push_warning("ATTACK VFX: no sound " + clip)
	return _streams[clip]


## "Fury Attack" / "Fury Attack 1hit" / "Fury Attack 2hits" -> "Fury Attack 1hit", if the pack has one.
func _one_hit(clip: String) -> String:
	var base := clip.trim_suffix(" 1hit").trim_suffix(" 2hits")
	return base + " 1hit" if _sfx.has(base + " 1hit") else ""


# ============================================================
# SCREEN
# ============================================================

func _screen_rect() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	var tl: Vector2 = main.get_global_transform().affine_inverse() * Vector2.ZERO
	return Rect2(tl - Vector2(60, 60), vs + Vector2(120, 120))


func _overlay(colour: Color, z: int) -> ColorRect:
	var r := ColorRect.new()
	r.color = colour
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sr := _screen_rect()
	r.position = sr.position
	r.size = sr.size
	r.z_index = z
	r.z_as_relative = false
	main.add_child(r)
	return r


## Darkens the board under the two Actives (their ghosts sit above the dim) for `hold` base seconds.
func _dim_start(ctx: _Ctx, amount: float, hold: float) -> ColorRect:
	var r := _overlay(Color(0, 0, 0, 0), DIM_Z)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", clampf(amount, 0.0, 0.9), GameState.match_time(DIM_IN))
	# Keep both Actives above the dim the whole time.
	if main.card_fx != null:
		for c in [ctx.attacker, ctx.defender]:
			if c != null:
				main.card_fx.motion(c, GameState.match_time(hold), func(_e: Dictionary, _f: float) -> void: pass)
	return r


func _dim_end(r: ColorRect) -> void:
	if not is_instance_valid(r):
		return
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, GameState.match_time(DIM_OUT))
	await tw.finished
	if is_instance_valid(r):
		r.queue_free()


## DRAMA: one soft flash in the attack's own colour (brightness-capped, gentle fade - see DRAMA_*).
func _drama_flash(ctx: _Ctx, drama: float) -> void:
	var c: Color = _elem_colour(ctx, "glow", Color.WHITE)
	var m := maxf(c.r, maxf(c.g, c.b))
	if m > 1.0:
		c = Color(c.r / m, c.g / m, c.b / m)
	c = c.lerp(Color.WHITE, 0.35)
	var r := _overlay(Color(c.r, c.g, c.b, DRAMA_FLASH_ALPHA_MAX * drama), FLASH_Z)
	ctx.jobs.add()
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, GameState.match_time(DRAMA_FLASH_TIME)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(r.queue_free)
	tw.tween_callback(ctx.jobs.finish)


func _screen_flash(ctx: _Ctx, colour: Color) -> void:
	var r := _overlay(Color(colour.r, colour.g, colour.b, SCREEN_FLASH_ALPHA), FLASH_Z)
	ctx.jobs.add()
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, GameState.match_time(SCREEN_FLASH_TIME)).set_ease(Tween.EASE_OUT)
	tw.tween_callback(r.queue_free)
	tw.tween_callback(ctx.jobs.finish)


## Shakes the whole board (main) by up to `px` for `base_time` seconds, then puts it back exactly where it was.
func _screen_shake(ctx: _Ctx, px: float, base_time: float = SCREEN_SHAKE_TIME) -> void:
	if not main is Control:
		return
	if _shake_users == 0:
		_shake_base = main.position
	_shake_users += 1
	ctx.jobs.add()
	var dur := GameState.match_time(base_time)
	var step := func(f: float) -> void:
		if not is_instance_valid(main):
			return
		var amp := px * (1.0 - f)
		var i := int(f * dur / maxf(SCREEN_SHAKE_STEP, 0.001))
		main.position = _shake_base + Vector2(amp if i % 2 == 0 else -amp, (amp * 0.6) * (1.0 if i % 3 == 0 else -1.0))
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, maxf(dur, 0.01))
	await tw.finished
	_shake_users -= 1
	if _shake_users <= 0 and is_instance_valid(main):
		_shake_users = 0
		main.position = _shake_base
	ctx.jobs.finish()


func _quake(ctx: _Ctx, dur: float) -> void:
	var fx = main.card_fx
	if fx == null:
		return
	var count := maxi(2, int(dur / QUAKE_STEP))
	var cards: Array = [main.player_active_pokemon, main.opponent_active_pokemon]
	cards.append_array(main.player_bench)
	cards.append_array(main.opponent_bench)
	for c in cards:
		# The defender is already being knocked about by the hit -- leave it to that.
		if c != null and c != ctx.attacker and not (c == ctx.defender and not ctx.react.is_empty()):
			fx.jolt(c, QUAKE_PX, QUAKE_STEP, count)


func _bench_of(card: card_object) -> Array:
	if card == null:
		return []
	return main.opponent_bench if card.is_owner_opp(main) else main.player_bench


func _both_active(a: card_object, d: card_object) -> bool:
	var actives := [main.player_active_pokemon, main.opponent_active_pokemon]
	return a in actives and d in actives


## An element colour: "#rrggbb", or [r, g, b] where values over 1 brighten (the hit flashes).
func _elem_colour(ctx: _Ctx, key: String, fallback: Color) -> Color:
	if not ctx.elem.has(key):
		return fallback
	var v = ctx.elem[key]
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]), 1.0)
	return Color(str(v))


func _card_rect(card: card_object) -> Rect2:
	if card == null:
		return Rect2()
	# ISSUE #464: the card's place ON THE BOARD first. A Potion's heal (and any effect fired while a
	# target-pick screen is still up) found the big copy in the centred selection view instead, so the
	# effect played in the middle of the screen. The selection copy is only the fallback.
	var node: Control = main.find_card_ui_for_object(card, true)
	if node == null or not is_instance_valid(node) or not node.is_visible_in_tree():
		node = main.find_card_ui_for_object(card)
		if node != null and is_instance_valid(node) and node.is_visible_in_tree():
			pass
	if node == null or not is_instance_valid(node) or not node.is_visible_in_tree():
		return Rect2()
	var sz: Vector2 = node.size * node.get_global_transform().get_scale()
	if sz.x <= 1.0:
		sz = Vector2(FALLBACK_CARD_W, FALLBACK_CARD_W * 1.385)
	return Rect2(node.global_position, sz)


# ============================================================
# DO THE WAVE (2026-11-10) - scripted, replaces the old Surf recipe
# ============================================================
# 1) The attacker's Bench does a Mexican wave: each benched Pokémon jumps WAVE_HOPS times, the next
#    one starting as the one before is about to start its second jump (they overlap).
# 2) WAVE_PAUSE after the last jump lands, the whole Bench AND the Active lean in and charge the
#    Defending Pokémon, all colliding at the same instant.
# 3) The slam scales with how many joined in (0..5 benched): flash, board shake, knockback and the
#    defender's Bench jolting all grow from a small bump (1 benched) to a huge smash (5).
# All times are base seconds (GameState.match_time scales them). TWEAKABLE: every WAVE_* below.
const WAVE_ATTACKS := ["do the wave"]
const WAVE_HOP_PX := 28.0          # how high each jump goes
const WAVE_HOP_TIME := 0.24        # one jump, up and back down
const WAVE_HOPS := 3
const WAVE_STAGGER := 0.2          # the next card's start, after this one's (just before its 2nd jump)
const WAVE_PAUSE := 0.2            # after the last jump lands, before the charge
const WAVE_WINDUP := 0.10          # lean back...
const WAVE_WINDUP_PX := 14.0
const WAVE_DART := 0.14            # ...charge in (everyone collides at the end of this)...
const WAVE_RETURN := 0.34          # ...and bounce home
const WAVE_LEAN := 0.3             # share of the angle to the defender each card tilts its top towards it
const WAVE_BOUNCE_PX := 30.0       # extra rebound off the defender at full power
const WAVE_KNOCK := [16.0, 130.0]  # defender knockback px: 1 benched .. 5 benched
const WAVE_SPIN := [0.08, 0.45]    # defender's wobble (radians)
const WAVE_REACT_TIME := [0.4, 0.85]
const WAVE_SHAKE := [4.0, 32.0]    # board shake px
const WAVE_SHAKE_TIME := [0.25, 0.75]
const WAVE_FLASH := [0.12, 0.8]    # white flash alpha
const WAVE_FLASH_TIME := [0.18, 0.55]
const WAVE_BENCH_JOLT_FROM := 0.5  # power at/over which the defender's Bench jolts too
const WAVE_BANG_FROM := 0.4        # power at/over which the bang plays over the hit thump
# The wave's notes: every jump plays a short blip, each benched card one step further up this list
# (semitones), so a full Bench rings out an arpeggiated chord before the charge. Default = a major
# chord: root, 3rd, 5th, octave, 10th. A strict "+4 semitones each" would be [0, 4, 8, 12, 16]
# (an augmented chord). TWEAKABLE: the steps, the clip, its volume.
## Magikarp's Splash (Audio/SFX/Attacks): its FIRST hop only - loud for 0.3s, gone by 0.45s, the
## second hop starts at 0.75s - cut at WAVE_NOTE_LEN with the usual fade.
const WAVE_NOTE_CLIP := "Splash"
const WAVE_NOTE_LEN := 0.4
const WAVE_NOTE_STEPS := [0, 4, 7, 12, 16]
const WAVE_NOTE_DB := -8.0


static func _wave_lerp(pair: Array, t: float) -> float:
	return lerpf(float(pair[0]), float(pair[1]), clampf(t, 0.0, 1.0))


func play_do_the_wave(attacker: card_object, defender: card_object, react: Dictionary) -> void:
	var fx = main.card_fx
	if fx == null or attacker == null:
		return
	var bench: Array = _bench_of(attacker).filter(func(c): return c != null and _card_rect(c).size != Vector2.ZERO)
	var n := bench.size()
	var power := clampf(float(n) / 5.0, 0.0, 1.0)
	print("DO THE WAVE: ", n, " benched, power ", snappedf(power, 0.01))
	# 1) The wave.
	if n > 0:
		var hop_total := GameState.match_time(WAVE_HOP_TIME * WAVE_HOPS)
		var stagger := GameState.match_time(WAVE_STAGGER)
		for i in n:
			_wave_hop_later(bench[i], stagger * float(i), hop_total)
			_wave_notes_later(i, stagger * float(i), hop_total / float(WAVE_HOPS))
		var wave_len := stagger * float(n - 1) + hop_total
		# The attacker bounces the whole way through: up with the first benched card's first jump,
		# down as the last one lands - whole jumps, each stretched a touch so it ends exactly on time.
		var one_hop := hop_total / float(WAVE_HOPS)
		var attacker_hops := maxi(WAVE_HOPS, int(round(wave_len / maxf(one_hop, 0.001))))
		_wave_hop_later(attacker, 0.0, wave_len, attacker_hops)
		if wave_len > 0.0:
			await get_tree().create_timer(wave_len).timeout
		if _bail():
			return
	await _wait(WAVE_PAUSE)
	if _bail():
		return
	# 2) The charge: everyone at once.
	var ctx := _make_ctx(attacker, defender, {"_id": "DoTheWave", "react": "knock", "element": "normal"}, react)
	if ctx == null or defender == null or defender == attacker:
		return
	var d_rect := ctx.d_rect
	var hitters: Array = [attacker]
	hitters.append_array(bench)
	var join := _Join.new()
	for c in hitters:
		join.add()
		_wave_charge(c, d_rect, power, join)
	await _wait(WAVE_WINDUP + WAVE_DART)
	if _bail():
		return
	# 3) The slam.
	_wave_impact(ctx, power)
	await join.wait_all()
	await ctx.jobs.wait_all()
	_cleanup(ctx)


## `card` jumps `hops` times (WAVE_HOPS for a benched card) across `total` real seconds, starting
## `delay` real seconds from now.
func _wave_hop_later(card: card_object, delay: float, total: float, hops: int = WAVE_HOPS) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if _bail():
			return
	var hop := total / float(maxi(hops, 1))
	var fn := func(e: Dictionary, f: float) -> void:
		var t := f * total
		var p := fmod(t, hop) / maxf(hop, 0.001)
		var up := sin(PI * p)
		e["offset"] = Vector2(0.0, -WAVE_HOP_PX * up)
		# A little stretch in the air, a little squash on each landing.
		var land := clampf(1.0 - p / 0.12, 0.0, 1.0) + clampf((p - 0.88) / 0.12, 0.0, 1.0)
		e["scale"] = Vector2(1.0 - 0.03 * up + 0.05 * land, 1.0 + 0.05 * up - 0.06 * land)
		e["z"] = 4
	await main.card_fx.motion(card, total, fn)


## Benched card `index`'s note, once at the start of each of its jumps (`hop` real seconds apart),
## its pitch WAVE_NOTE_STEPS[index] semitones up, so the cards' notes overlap into a chord.
func _wave_notes_later(index: int, delay: float, hop: float) -> void:
	if not sfx_on() or not _sfx.has(WAVE_NOTE_CLIP):
		return
	var semis: float = float(WAVE_NOTE_STEPS[mini(index, WAVE_NOTE_STEPS.size() - 1)])
	if index >= WAVE_NOTE_STEPS.size():
		semis += 12.0 * float(index - WAVE_NOTE_STEPS.size() + 1)   # more than 5: carry on an octave up
	var pitch := pow(2.0, semis / 12.0)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	for j in WAVE_HOPS:
		if _bail():
			return
		# Shorter in real time as the pitch rises, so a higher note never runs into its second hop.
		# A quick cut (_sfx_cut_at), not the long fade, or the second hop leaks in on the high notes.
		var pl := _sfx_play(WAVE_NOTE_CLIP, 0.0, -1.0, WAVE_NOTE_DB, pitch)
		if pl != null:
			_sfx_cut_at(pl, WAVE_NOTE_LEN / maxf(pl.pitch_scale, 0.1))
		if j < WAVE_HOPS - 1:
			await get_tree().create_timer(maxf(hop, 0.01)).timeout


## One card's lean-back, charge into the defender and bounce home. Every card's collision lands at
## WAVE_WINDUP + WAVE_DART, whatever the distance it has to cover.
func _wave_charge(card: card_object, d_rect: Rect2, power: float, join: _Join) -> void:
	var r := _card_rect(card)
	if r.size == Vector2.ZERO:
		join.finish()
		return
	var v := d_rect.get_center() - r.get_center()
	var dist := v.length()
	var dir: Vector2 = v / dist if dist > 1.0 else Vector2.RIGHT
	var reach: float = absf(dir.x) * (r.size.x + d_rect.size.x) / 2.0 + absf(dir.y) * (r.size.y + d_rect.size.y) / 2.0
	var hit_at := dir * maxf(0.0, dist - reach + OVERLAP_PX)
	# Lean the card's TOP towards the defender (straight up = 0).
	var lean := wrapf(dir.angle() + PI / 2.0, -PI, PI) * WAVE_LEAN
	var w := GameState.match_time(WAVE_WINDUP)
	var d := GameState.match_time(WAVE_DART)
	var back := GameState.match_time(WAVE_RETURN)
	var total := w + d + back
	var bounce := WAVE_BOUNCE_PX * power
	var fn := func(e: Dictionary, f: float) -> void:
		var t := f * total
		e["z"] = 8
		if t < w:
			var p := sin(t / maxf(w, 0.001) * PI / 2.0)
			e["offset"] = -dir * WAVE_WINDUP_PX * p
			e["rot"] = lean * p
		elif t < w + d:
			var p := (t - w) / maxf(d, 0.001)
			e["offset"] = (-dir * WAVE_WINDUP_PX).lerp(hit_at, p * p)
			e["rot"] = lean
			e["scale"] = Vector2(1.0 + 0.04 * p, 1.0 - 0.03 * p)
		else:
			var p := clampf((t - w - d) / maxf(back, 0.001), 0.0, 1.0)
			e["offset"] = hit_at.lerp(Vector2.ZERO, _ease_out_back(p)) - dir * bounce * sin(p * PI)
			e["rot"] = lerpf(lean, 0.0, p)
			e["scale"] = Vector2.ONE
	await main.card_fx.motion(card, total, fn)
	join.finish()


## The collision: sound, white flash, board shake, the defender knocked back (and its Bench jolted on
## a big one) - all scaled by `power` (benched count / 5).
func _wave_impact(ctx: _Ctx, power: float) -> void:
	var damage := int(ctx.react.get("damage", 0))
	var weak := bool(ctx.react.get("weak", false))
	var resisted := bool(ctx.react.get("resisted", false))
	# Sound: the hit thump (main's own damage sound stands down), plus a bang on the bigger slams.
	_last_hit_sound = Time.get_ticks_msec() / 1000.0
	var role := "hit_weak" if weak else ("hit_resist" if resisted else "hit")
	_sfx_later(str(_sounds.get(role, "")), HIT_DELAY, HIT_DB, 1.0)
	if power >= WAVE_BANG_FROM:
		_sfx_play(TOSS_BANG_CLIP, 0.0, -1.0, HIT_DB + lerpf(-6.0, 2.0, power), lerpf(1.15, 0.8, power))
	# White flash.
	var flash := _overlay(Color(1, 1, 1, _wave_lerp(WAVE_FLASH, power)), FLASH_Z)
	ctx.jobs.add()
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, GameState.match_time(_wave_lerp(WAVE_FLASH_TIME, power))).set_ease(Tween.EASE_OUT)
	tw.tween_callback(flash.queue_free)
	tw.tween_callback(ctx.jobs.finish)
	# Board shake.
	_screen_shake(ctx, _wave_lerp(WAVE_SHAKE, power), _wave_lerp(WAVE_SHAKE_TIME, power))
	# The defender's Bench feels it on the big ones.
	var fx = main.card_fx
	if fx != null and power >= WAVE_BENCH_JOLT_FROM:
		var count := maxi(2, int(_wave_lerp(WAVE_SHAKE_TIME, power) / QUAKE_STEP))
		for c in _bench_of(ctx.defender):
			if c != null:
				fx.jolt(c, QUAKE_PX * (1.0 + 2.0 * power), QUAKE_STEP, count)
	if fx == null or damage <= 0 and not resisted:
		return
	# The defender: knocked back hard, wobbles, white then back to normal.
	var mult: float = WEAK_MULT if weak else (RESIST_MULT if resisted else 1.0)
	var kb := ctx.dir * _wave_lerp(WAVE_KNOCK, power) * mult
	var spin := _wave_lerp(WAVE_SPIN, power) * (1.0 if ctx.dir.x >= 0.0 else -1.0)
	var col: Color = FLASH_WEAK if weak else (FLASH_RESIST if resisted else FLASH_PLAIN)
	var base_total := _wave_lerp(WAVE_REACT_TIME, power)
	var total := GameState.match_time(base_total)
	var out_t := 0.06 + 0.04 * power
	var fn := func(e: Dictionary, f: float) -> void:
		var t := f * base_total
		if t < out_t:
			var p := _ease_out(t / out_t)
			e["offset"] = kb * p
			e["rot"] = spin * p
			e["scale"] = Vector2(1.0 - 0.08 * power * p, 1.0 + 0.06 * power * p)
		else:
			var p := clampf((t - out_t) / maxf(base_total - out_t, 0.001), 0.0, 1.0)
			var settle := (1.0 - p) * cos(p * PI * 2.5)
			e["offset"] = kb * maxf(settle, -0.25)
			e["rot"] = spin * settle
			e["scale"] = Vector2.ONE
		e["tint"] = col if t < FLASH_IN else col.lerp(Color.WHITE, clampf((t - FLASH_IN) / FLASH_FADE, 0.0, 1.0))
		e["z"] = 2
	ctx.jobs.add()
	_wave_react(ctx, total, fn)


func _wave_react(ctx: _Ctx, total: float, fn: Callable) -> void:
	await main.card_fx.motion(ctx.defender, total, fn)
	ctx.jobs.finish()


# ============================================================
# SUPER ATTACKS (see MEGA_* at the top)
# ============================================================

## True for an attack that costs MEGA_COST+ Energy (printed), or is listed in MEGA_EXTRA.
static func is_mega(attack: Dictionary) -> bool:
	if attack.is_empty():
		return false
	var cost := maxi(int(attack.get("convertedEnergyCost", 0)), (attack.get("cost", []) as Array).size())
	return cost >= MEGA_COST or str(attack.get("name", "")).strip_edges().to_lower() in MEGA_EXTRA


## The charge-up: the attacker swells, shivers and pulses while energy streams into it and the screen rumbles.
func _mega_windup(ctx: _Ctx) -> void:
	var t := GameState.match_time(MEGA_WINDUP)
	if t <= 0.0:
		return
	print("SUPER ATTACK: charge-up '", ctx.recipe.get("_id", "?"), "'")
	_mega_snap("charge", MEGA_WINDUP * 0.7)
	_sfx_play(MEGA_CHARGE_CLIP, 0.0, t + 0.2, MOVE_DB, 0.85)
	var glow: Color = _elem_colour(ctx, "glow", Color.WHITE)
	var soft := _soft_colour(glow)
	if main.card_fx != null:
		var shiver := MEGA_SHIVER_PX
		main.card_fx.motion(ctx.attacker, t, func(e: Dictionary, f: float) -> void:
			var g: float
			if f < 0.82:
				g = lerpf(1.0, MEGA_GROW, _ease_out(f / 0.82))
			else:
				g = lerpf(MEGA_GROW, 1.0, (f - 0.82) / 0.18)
			e["scale"] = Vector2(g, g)
			var pulse := 0.5 + 0.5 * sin(f * TAU * 4.0)
			e["tint"] = Color.WHITE.lerp(glow, clampf(f * 1.6, 0.0, 1.0) * (0.35 + 0.45 * pulse))
			e["offset"] = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shiver * f * f)
	_screen_rumble(ctx, MEGA_RUMBLE_PX, MEGA_WINDUP)
	_mega_inflow(ctx, soft, t)
	var wa: Dictionary = pack.anim(str(_special.get("mega_windup", "")))
	if not wa.is_empty():
		ctx.jobs.add()
		_pack_job(ctx, wa, pack.geometry(ctx.a_rect, ctx.a_rect, MEGA_WINDUP_SIZE), {"no_bodies": true})
	await _wait(MEGA_WINDUP)


func _pack_job(ctx: _Ctx, a: Dictionary, g: Dictionary, opts: Dictionary) -> void:
	await pack.play(a, g, opts)
	ctx.jobs.finish()


## Everything a super attack adds at the moment it lands.
func _mega_impact(ctx: _Ctx) -> void:
	print("SUPER ATTACK: impact '", ctx.recipe.get("_id", "?"), "'")
	for d in [0.05, 0.25, 0.6]:
		_mega_snap("impact", d)
	var glow: Color = _elem_colour(ctx, "glow", Color.WHITE)
	var soft := _soft_colour(glow)
	_hit_stop()
	_zoom_punch(ctx)
	_mega_flash(ctx, soft)
	_screen_shake(ctx, MEGA_SHAKE_PX, MEGA_SHAKE_TIME)
	_sfx_play(MEGA_BOOM_CLIP, maxf(0.0, float(_sfx.get(MEGA_BOOM_CLIP, {}).get("hit", 0.0)) - 0.03), 1.8, MEGA_BOOM_DB, 0.9)
	_sfx_play(MEGA_RUMBLE_CLIP, 0.0, 1.4, MEGA_RUMBLE_DB, 0.8)
	var at: Vector2 = ctx.d_rect.get_center() if ctx.defender != ctx.attacker else ctx.a_rect.get_center()
	for i in MEGA_RINGS:
		_shockwave_later(ctx, at, soft, float(i) * MEGA_RING_GAP)
	_mega_blasts(ctx, at)
	_mega_debris(ctx, at, soft)
	# Every other Pokemon in play is rattled.
	if main.card_fx != null:
		var cards: Array = [main.player_active_pokemon, main.opponent_active_pokemon]
		cards.append_array(main.player_bench)
		cards.append_array(main.opponent_bench)
		for c in cards:
			if c != null and c != ctx.attacker and c != ctx.defender:
				main.card_fx.jolt(c, MEGA_RATTLE_PX, QUAKE_STEP, maxi(4, int(0.7 / QUAKE_STEP)))


## Test only: AUTOTEST_MEGA_SNAP=1 in a watched autotest run saves a screenshot `delay` real seconds from now.
func _mega_snap(tag: String, delay: float) -> void:
	if GameState.autotest == null or not OS.has_environment("AUTOTEST_MEGA_SNAP"):
		return
	await get_tree().create_timer(GameState.match_time(delay)).timeout   # game time, like the effect itself
	if GameState.autotest != null and GameState.autotest.has_method("snap_now"):
		GameState.autotest.snap_now(tag + "_" + str(delay))


## A glow colour brought into 0..1 and lifted towards white, for flashes, rings and particles.
func _soft_colour(c: Color) -> Color:
	var m := maxf(c.r, maxf(c.g, c.b))
	if m > 1.0:
		c = Color(c.r / m, c.g / m, c.b / m)
	return c.lerp(Color.WHITE, 0.15)


## The world freezes for a split second (Engine.time_scale), then carries on. Restored from a timer that ignores
## time scale, and again in _exit_tree, so it can never stick.
var _hitstop_prev := -1.0

func _hit_stop() -> void:
	if MEGA_HITSTOP <= 0.0 or _hitstop_prev >= 0.0:
		return
	_hitstop_prev = Engine.time_scale
	Engine.time_scale = _hitstop_prev * MEGA_HITSTOP_SCALE
	get_tree().create_timer(MEGA_HITSTOP, true, false, true).timeout.connect(_end_hit_stop)


func _end_hit_stop() -> void:
	if _hitstop_prev >= 0.0:
		Engine.time_scale = _hitstop_prev
	_hitstop_prev = -1.0


func _exit_tree() -> void:
	_end_hit_stop()


## A quick punch-in of the whole board towards the impact, easing back out.
var _zooming := false

func _zoom_punch(ctx: _Ctx) -> void:
	if MEGA_ZOOM <= 1.0 or _zooming or not main is Control:
		return
	var c: Control = main
	_zooming = true
	ctx.jobs.add()
	var prev_pivot := c.pivot_offset
	var prev_scale := c.scale
	var focus: Vector2 = (ctx.d_rect.get_center() * 2.0 + ctx.a_rect.get_center()) / 3.0
	c.pivot_offset = c.get_global_transform().affine_inverse() * focus
	var tw := create_tween()
	tw.tween_property(c, "scale", prev_scale * MEGA_ZOOM, maxf(GameState.match_time(MEGA_ZOOM_IN), 0.01)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(c, "scale", prev_scale, maxf(GameState.match_time(MEGA_ZOOM_OUT), 0.01)).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if is_instance_valid(c):
		c.scale = prev_scale
		c.pivot_offset = prev_pivot
	_zooming = false
	ctx.jobs.finish()


## ONE strong flash in the attack's colour, fading out smoothly (no strobing).
func _mega_flash(ctx: _Ctx, colour: Color) -> void:
	var r := _overlay(Color(colour.r, colour.g, colour.b, MEGA_FLASH_ALPHA), FLASH_Z)
	ctx.jobs.add()
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, maxf(GameState.match_time(MEGA_FLASH_TIME), 0.01)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(r.queue_free)
	tw.tween_callback(ctx.jobs.finish)


## Shakes the board with an amplitude that BUILDS to `px` over `base_time` (the charge-up rumble).
func _screen_rumble(ctx: _Ctx, px: float, base_time: float) -> void:
	if not main is Control:
		return
	if _shake_users == 0:
		_shake_base = main.position
	_shake_users += 1
	ctx.jobs.add()
	var dur := GameState.match_time(base_time)
	var step := func(f: float) -> void:
		if not is_instance_valid(main):
			return
		var amp := px * f * f
		main.position = _shake_base + Vector2(randf_range(-amp, amp), randf_range(-amp, amp) * 0.6)
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, maxf(dur, 0.01))
	await tw.finished
	_shake_users -= 1
	if _shake_users <= 0 and is_instance_valid(main):
		_shake_users = 0
		main.position = _shake_base
	ctx.jobs.finish()


## An expanding ring in the attack's colour.
class _Shock extends Node2D:
	var radius := 0.0
	var width := 22.0
	var colour := Color.WHITE
	func _draw() -> void:
		if radius > 1.0 and colour.a > 0.01:
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, colour, width, true)


func _shockwave_later(ctx: _Ctx, at: Vector2, colour: Color, delay: float) -> void:
	ctx.jobs.add()
	if delay > 0.0:
		await _wait(delay)
	var ring := _Shock.new()
	ring.colour = colour
	_layer.add_child(ring)
	ring.global_position = at
	var reach: float = get_viewport().get_visible_rect().size.x * 0.75
	var dur := maxf(GameState.match_time(MEGA_RING_TIME), 0.01)
	var tw := ring.create_tween()
	tw.tween_method(func(f: float) -> void:
		if not is_instance_valid(ring):
			return
		ring.radius = reach * _ease_out(f)
		ring.width = lerpf(34.0, 4.0, f)
		ring.colour.a = (1.0 - f) * 0.85
		ring.queue_redraw(), 0.0, 1.0, dur)
	await tw.finished
	if is_instance_valid(ring):
		ring.queue_free()
	ctx.jobs.finish()


## The explosion frames are orange: this many degrees of hue turns them towards the attack's colour (an icy blast
## for Sheer Cold, a violet one for Psychic...). 0 for orange-ish or washed-out colours (Fire, Fighting, Colorless).
const MEGA_BLAST_BASE_HUE := 32.0

func _blast_hue(colour: Color) -> float:
	if colour.s < 0.25:
		return 0.0
	var shift := wrapf(colour.h * 360.0 - MEGA_BLAST_BASE_HUE, -180.0, 180.0)
	return 0.0 if absf(shift) < 25.0 else shift


## A big explosion on the defender, then smaller ones around it (the pack's Explosion, turned to the attack's colour).
func _mega_blasts(ctx: _Ctx, at: Vector2) -> void:
	var r: Rect2 = ctx.d_rect if ctx.defender != ctx.attacker else ctx.a_rect
	var a: Dictionary = pack.anim(str(_special.get("mega_blast", "")))
	if a.is_empty():
		return
	var hue := _blast_hue(_elem_colour(ctx, "glow", Color.WHITE))
	for i in MEGA_BLASTS:
		var pos := at
		if i > 0:
			pos += Vector2(randf_range(-0.75, 0.75) * r.size.x, randf_range(-0.55, 0.55) * r.size.y)
		var rect := Rect2(pos - r.size / 2.0, r.size)
		ctx.jobs.add()
		_blast_later(ctx, a, pack.geometry(rect, rect, MEGA_BLAST_SIZE if i == 0 else MEGA_BLAST_SIZE * 0.5), hue,
			float(i) * MEGA_BLAST_GAP)


func _blast_later(ctx: _Ctx, a: Dictionary, g: Dictionary, hue: float, delay: float) -> void:
	if delay > 0.0:
		await _wait(delay)
	await pack.play(a, g, {"no_bodies": true, "no_planes": true, "hue": hue})
	ctx.jobs.finish()


## Debris thrown off the defender in the attack's colour.
func _mega_debris(ctx: _Ctx, at: Vector2, colour: Color) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = MEGA_DEBRIS
	p.lifetime = 0.95
	p.explosiveness = 0.95
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 300.0
	p.initial_velocity_max = 760.0
	p.gravity = Vector2(0, 1500)
	p.damping_min = 120.0
	p.damping_max = 260.0
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 10.0
	# Hot white at the start, the attack's colour, then gone.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 0.95, 1.0))
	ramp.set_color(1, Color(colour.r, colour.g, colour.b, 0.0))
	ramp.add_point(0.25, Color(colour.r, colour.g, colour.b, 1.0))
	p.color_ramp = ramp
	_layer.add_child(p)
	p.global_position = at
	p.emitting = true
	ctx.sprites.append(p)
	ctx.jobs.add()
	await get_tree().create_timer(p.lifetime + 0.1).timeout
	if is_instance_valid(p):
		p.queue_free()
	ctx.jobs.finish()


## Energy streaming INTO the attacker through the charge-up.
func _mega_inflow(ctx: _Ctx, colour: Color, dur: float) -> void:
	var p := CPUParticles2D.new()
	p.amount = MEGA_INFLOW
	p.lifetime = 0.45
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = maxf(ctx.a_rect.size.x, 80.0) * 1.15
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	p.radial_accel_min = -1500.0
	p.radial_accel_max = -1100.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(colour.r, colour.g, colour.b, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 1))
	p.color_ramp = ramp
	_layer.add_child(p)
	p.global_position = ctx.a_rect.get_center()
	p.emitting = true
	ctx.sprites.append(p)
	ctx.jobs.add()
	await get_tree().create_timer(maxf(dur * 0.85, 0.05)).timeout
	if is_instance_valid(p):
		p.emitting = false
	await get_tree().create_timer(p.lifetime + 0.05).timeout
	if is_instance_valid(p):
		p.queue_free()
	ctx.jobs.finish()


func _wait(seconds: float) -> void:
	var t: float = GameState.match_time(seconds)
	if t > 0.0:
		await get_tree().create_timer(t).timeout


func _bail() -> bool:
	return main == null or not is_instance_valid(main) or main._should_bail()


func _cleanup(ctx: _Ctx) -> void:
	for spr in ctx.sprites:
		if is_instance_valid(spr):
			spr.queue_free()
	ctx.sprites.clear()


static func _ease_out(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)


static func _ease_out_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
