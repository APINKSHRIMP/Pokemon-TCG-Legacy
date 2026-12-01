extends Node

# ============================================================
# MATCH FLAIR - the little bits of life on the match board (2026-11-30)
# ============================================================
# Not Easter eggs: small touches so a match never sits dead still. Everything here is
# cosmetic. None of it changes a game state, and all of it stands down for reduced motion.
#
#   LANDINGS (called by animate_card_a_to_b once a card has travelled):
#     "hover" - a card played WITHOUT a mouse drag (pad, keys, a click, the CPU) flies to a
#               spot just above where it lands, grown a touch with its shadow lifted, hangs
#               there for a beat, then drops into place. A mouse drag already did all that by hand.
#     "slam"  - an Evolution card: higher, a wind-up, then slammed down onto the Pokemon.
#     "tuck"  - an Energy/Tool going onto a BENCHED Pokemon: it waits beside the card, the
#               Pokemon (with its stack) is lifted up and left, the card slides in behind it,
#               and the Pokemon is set back down on top.
#   EVOLUTION  - the evolved card spins 720 degrees about a random axis (flat, side over side,
#                or end over end, showing the owner's sleeve on the back), fast then easing out,
#                with new particle work. ENERGY ATTACH gets new particles too.
#   IDLE       - in-play Pokemon fidget now and then by what is going on with them (energy,
#                damage, Special Conditions), and very rarely a hand or prize row does a wave.
# ============================================================

var main   # Main_Match_Core_Gameplay_Script

# ── TWEAKABLE: hover-drop (plays without a mouse drag) ──────────────────────
## How far above its landing spot the card hangs, as a share of its height (clamped to MIN..MAX px).
const HOVER_RISE_FRAC := 0.22
const HOVER_RISE_MIN := 16.0
const HOVER_RISE_MAX := 46.0
## How much bigger it is while hanging there (0.07 = 7%), and its shadow lift (1 = a normal flight).
const HOVER_GROW := 0.07
const HOVER_LIFT := 1.3
## The pause above the spot, and the drop (seconds, scaled by match speed).
const HOVER_TIME := 0.1
const DROP_TIME := 0.13

# ── TWEAKABLE: evolution slam + spin ─────────────────────────────────────────
const SLAM_RISE_FRAC := 0.4        # how high it hangs before the slam (share of its height)
const SLAM_RISE_MIN := 30.0
const SLAM_RISE_MAX := 110.0
const SLAM_GROW := 0.12
const SLAM_LIFT := 1.7
const SLAM_WINDUP_TIME := 0.16     # the little extra rise before it comes down
const SLAM_WINDUP_PX := 12.0
const SLAM_TIME := 0.09            # the slam itself (fast, accelerating)
const SLAM_SQUASH := 0.06          # how much it squashes on impact
const SLAM_SHAKE_PX := 3.0         # the board jolt on impact
const SLAM_SHAKE_TIME := 0.16
const EVO_SPIN_TURNS := 2.0        # 2 = 720 degrees
const EVO_SPIN_TIME := 1.25        # seconds; starts fast, eases to a stop
const EVO_SPIN_RISE_PX := 12.0     # it lifts off the board a little while it spins
const EVO_SPIN_GROW := 0.05
# ENERGY POWER UP (energy_effect)
const ENERGY_CHARGE_TIME := 0.3     # motes spiralling in before the power up
const ENERGY_CHARGE_MOTES := 18
const ENERGY_PULSE_TIME := 0.38     # the card's move after the charge (what the caller waits for)
const ENERGY_PULSE_TIMES := {"Fire": 0.4, "Water": 0.5, "Grass": 0.45, "Lightning": 0.42,
	"Psychic": 0.62, "Fighting": 0.45, "Darkness": 0.5, "Metal": 0.42}   # per type (others use ENERGY_PULSE_TIME)
const ENERGY_PULSE_GROW := 0.08
const ENERGY_PULSE_RISE_PX := 4.0
const ENERGY_BEAM_TIME := 0.55
const ENERGY_BEAM_WIDTH := 0.7      # share of the card's width
const ENERGY_BEAM_HEIGHT := 1.7     # share of the card's height
const ENERGY_GLINT_TIME := 0.32
const ENERGY_GLINT_ALPHA := 0.6
const ENERGY_PIXELS := 26
# The glow colour of each type (brighter than the UI chips: these are LIGHT).
const ENERGY_FLAIR_COLOUR := {
	"Fire": Color(1.0, 0.45, 0.15), "Water": Color(0.3, 0.65, 1.0), "Grass": Color(0.4, 0.9, 0.35),
	"Lightning": Color(1.0, 0.88, 0.25), "Psychic": Color(0.8, 0.4, 1.0), "Fighting": Color(0.9, 0.55, 0.25),
	"Darkness": Color(0.55, 0.3, 0.75), "Metal": Color(0.82, 0.87, 0.95), "Colorless": Color(1.0, 0.97, 0.9),
	"Rainbow": Color(1.0, 1.0, 1.0)}
const ENERGY_FIRE_FLAMES := 24
const ENERGY_WATER_BUBBLES := 16
const ENERGY_WATER_WOBBLE := 0.06    # how much the card squashes side to side
const ENERGY_GRASS_LEAVES := 13
const ENERGY_GRASS_TURNS := 1.2      # turns of the leaf spiral
const ENERGY_GRASS_TIME := 1.1
const ENERGY_GRASS_SWAY := 0.035     # radians
const ENERGY_SPARK_TIME := 0.5       # how long the arcs crawl over the card
const ENERGY_SHOCK_PX := 3.0         # the card's jitter
const ENERGY_PSY_RISE_PX := 12.0     # how high the card levitates
const ENERGY_PSY_SHADOW_LIFT := 1.3
const ENERGY_PSY_ORBS := 9
const ENERGY_PSY_ORB_TIME := 0.9
const ENERGY_STOMP_PX := 9.0         # how high the card lifts before it stamps
const ENERGY_STOMP_LAND := 0.45      # share of the move when it lands
const ENERGY_STOMP_SHAKE_PX := 2.5
const ENERGY_FIGHT_ROCKS := 12
const ENERGY_DARK_SMOKE := 22
const ENERGY_DARK_SHADE := 0.65      # how dark the shadow over the card gets (0..1)
const ENERGY_CLANK_PX := 2.5         # the metal ring-out shake

# ── TWEAKABLE: the bench tuck ────────────────────────────────────────────────
## Where the card waits before it goes in: shares of the card's width/height right of and
## above its final spot. 0.62 of the width clears the Pokemon once it is lifted.
const TUCK_STAGE := Vector2(0.62, -0.10)
## How far the Pokemon (and the cards already under it) is lifted: share of width/height.
const TUCK_LIFT_MOVE := Vector2(-0.45, -0.07)
const TUCK_LIFT_GROW := 0.04
const TUCK_PAUSE := 0.05
const TUCK_LIFT_TIME := 0.18
const TUCK_SLIDE_TIME := 0.22
const TUCK_SETTLE_TIME := 0.2

# ── TWEAKABLE: idle fidgets ──────────────────────────────────────────────────
## Each Pokemon waits a random IDLE_GAP_MIN..MAX seconds between fidgets, and the whole board
## waits IDLE_BOARD_GAP between any two. Nothing starts until the board has been still for
## IDLE_SETTLE_MS.
const IDLE_GAP_MIN := 8.0
const IDLE_GAP_MAX := 20.0
const IDLE_BOARD_GAP := 1.8
const IDLE_SETTLE_MS := 1200
## Energy: one tiny hop per attached Energy (capped).
const HOP_PX := 5.0
const HOP_TIME := 0.24
const HOP_MAX := 6
## Damaged but above half: one quick shake. Half or below: one slow sway.
const HURT_SHAKE_PX := 4.0
const HURT_SHAKE_TIME := 0.22
const LOW_SWAY_PX := 6.0
const LOW_SWAY_TIME := 1.3
## Special Conditions (the Active).
const POISON_SWAY_PX := 7.0
const POISON_SWAY_TIME := 1.5
const BURN_SWAY_PX := 6.0
const BURN_SWAY_TIME := 0.75
const PARALYSIS_PX := 4.0
const PARALYSIS_TIME := 0.2        # two very fast left-rights
const SLEEP_BOB_PX := 5.0
const SLEEP_BOB_TIME := 1.4
const CONFUSE_ANGLE := 0.07        # radians
const CONFUSE_TIME := 0.9
const POISON_TINT := Color(0.86, 0.66, 1.0)
const BURN_TINT := Color(1.0, 0.7, 0.6)
const PARALYSIS_TINT := Color(1.0, 0.97, 0.6)

# ── TWEAKABLE: the Mexican wave ──────────────────────────────────────────────
const WAVE_GAP_MIN := 45.0         # seconds between waves (random in this range)
const WAVE_GAP_MAX := 100.0
const WAVE_PX := 7.0
const WAVE_HOP_TIME := 0.3
const WAVE_STEP := 0.07            # delay from one card to the next

# ── State ────────────────────────────────────────────────────────────────────
var _idle_next: Dictionary = {}    # card instance id -> time (s) of its next fidget
var _idle_next_any: float = 0.0
var _wave_next: float = -1.0
var _waves: Array = []             # [node, base_y, tween]
var _headless := false
var debug_force_kind := ""     # probes only: play this type's power-up whatever the Energy is

static var _tex_dot: Texture2D = null
static var _tex_star: Texture2D = null
static var _tex_streak: Texture2D = null
static var _tex_pixel: Texture2D = null
static var _tex_beam: Texture2D = null
static var _tex_glint: Texture2D = null
static var _tex_flame: Texture2D = null
static var _tex_bubble: Texture2D = null
static var _tex_leaf: Texture2D = null
static var _tex_rock: Texture2D = null


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func _reduced() -> bool:
	return GameState.is_motion_reduced()


# ============================================================
# LANDINGS
# ============================================================

## True when a flight from `from_node` to `to_node` is a card being PLAYED from a hand onto
## the board (gets the hover-drop when it was not dragged there by the mouse).
func is_play_flight(from_node: Control, to_node: Control) -> bool:
	if main == null or from_node == null or to_node == null:
		return false
	if from_node != main.player_hand_container and from_node != main.opponent_hand_container:
		return false
	return to_node in [main.player_bench_container, main.opponent_bench_container,
		main.player_active_container, main.opponent_active_container,
		main.player_energy_container, main.opponent_energy_container,
		main.player_attached_cards_container, main.opponent_attached_cards_container]


## A flight that sinks behind a card on a bench row with no tuck set: which benched Pokemon it
## lands on (its slot's top-left is the flight's target) and which attached card it is (matched by
## texture: the newest Tool, else the newest Energy). {} when it is not landing on a bench Pokemon.
func guess_tuck(to_node: Control, target_pos: Vector2, tex: Texture2D) -> Dictionary:
	if main == null or (to_node != main.player_bench_container and to_node != main.opponent_bench_container):
		return {}
	var bench: Array = main.player_bench if to_node == main.player_bench_container else main.opponent_bench
	for p in bench:
		var loc: Dictionary = main.get_pokemon_screen_location(p)
		if loc.is_empty() or (loc["position"] as Vector2).distance_to(target_pos) > 6.0:
			continue
		var card: card_object = null
		for list in [p.attached_cards, p.attached_energies]:
			for i in range(list.size() - 1, -1, -1):
				if card == null and tex != null and main.get_card_texture(list[i]) == tex:
					card = list[i]
		print("MATCH FLAIR: bench tuck inferred onto ", p.metadata.get("name", "?"),
			" (", card.metadata.get("name", "?") if card != null else "card unknown", ")")
		return {"target": p, "card": card}
	return {}


## Where a landing style wants the flight to END (the card then does the rest in land()).
## {"stage": top-left to fly to, "lift": shadow lift on arrival, "grow": scale on arrival, ...}
## Returns {} when the style cannot run (the caller then flies the plain way).
func land_plan(style: String, target_pos: Vector2, final_size: Vector2, tuck: Dictionary) -> Dictionary:
	match style:
		"hover":
			var rise: float = clampf(final_size.y * HOVER_RISE_FRAC, HOVER_RISE_MIN, HOVER_RISE_MAX)
			return {"stage": target_pos + Vector2(0.0, -rise), "lift": HOVER_LIFT, "grow": HOVER_GROW,
				"final": target_pos}
		"slam":
			var rise: float = clampf(final_size.y * SLAM_RISE_FRAC, SLAM_RISE_MIN, SLAM_RISE_MAX)
			return {"stage": target_pos + Vector2(0.0, -rise), "lift": SLAM_LIFT, "grow": SLAM_GROW,
				"final": target_pos}
		"tuck":
			return _tuck_plan(tuck, final_size)
	return {}


## The rest of the landing, after the card has reached plan["stage"].
func land(style: String, img: Control, shadow: CardShadow, plan: Dictionary, arrive_behind: bool) -> void:
	if not is_instance_valid(img):
		if plan.has("raised"):
			_unraise(plan["raised"])
		return
	match style:
		"hover":
			await _land_hover(img, shadow, plan, arrive_behind)
		"slam":
			await _land_slam(img, shadow, plan)
		"tuck":
			await _land_tuck(img, shadow, plan)


## A flight is starting: every fidget and wave lets go at once so nothing is measured mid-hop.
func on_flight_start() -> void:
	if main != null and main.card_fx != null:
		main.card_fx.cancel_idle()
	_stop_waves()


## One frame of the travel to the stage: the straight path (the tweener eases t), growing
## and lifting into the hang.
func travel_step(t: float, img: Control, shadow: CardShadow, from_pos: Vector2, to_pos: Vector2,
		start_lift: float, end_lift: float, end_grow: float, from_size: Vector2, to_size: Vector2) -> void:
	if not is_instance_valid(img):
		return
	var sz: Vector2 = from_size.lerp(to_size, t)
	img.custom_minimum_size = sz
	img.size = sz
	var up: float = smoothstep(0.0, 0.6, t)
	img.pivot_offset = img.size * 0.5
	img.scale = Vector2.ONE * (1.0 + end_grow * up)
	_put(img, from_pos.lerp(to_pos, t))
	if is_instance_valid(shadow):
		shadow.lift = lerpf(start_lift, end_lift, up)


func _land_hover(img: Control, shadow: CardShadow, plan: Dictionary, arrive_behind: bool) -> void:
	var stage: Vector2 = plan["stage"]
	var final: Vector2 = plan["final"]
	var grow: float = plan["grow"]
	var lift: float = plan["lift"]
	var tw: Tween = main.create_tween()
	# The hang: a tiny float, so it reads as held rather than stuck.
	tw.tween_method(func(f: float) -> void:
		if is_instance_valid(img):
			_put(img, stage + Vector2(0.0, -2.0 * sin(PI * f))),
		0.0, 1.0, maxf(GameState.match_time(HOVER_TIME), 0.01))
	if arrive_behind:
		tw.tween_callback(main._sink_behind_board.bind(img))
	# The drop: accelerating, shrinking back, the shadow tightening to rest.
	tw.tween_method(func(f: float) -> void:
		if not is_instance_valid(img):
			return
		_put(img, stage.lerp(final, f))
		img.scale = Vector2.ONE * (1.0 + grow * (1.0 - f))
		if is_instance_valid(shadow):
			shadow.lift = lift * (1.0 - f),
		0.0, 1.0, maxf(GameState.match_time(DROP_TIME), 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not arrive_behind and is_instance_valid(img):
		impact(Rect2(final, img.size), 0.45, Color(1, 1, 1))


func _land_slam(img: Control, shadow: CardShadow, plan: Dictionary) -> void:
	var stage: Vector2 = plan["stage"]
	var final: Vector2 = plan["final"]
	var grow: float = plan["grow"]
	var lift: float = plan["lift"]
	var top: Vector2 = stage + Vector2(0.0, -SLAM_WINDUP_PX)
	var tw: Tween = main.create_tween()
	# Wind-up: a little higher, a little bigger.
	tw.tween_method(func(f: float) -> void:
		if not is_instance_valid(img):
			return
		_put(img, stage.lerp(top, f))
		img.scale = Vector2.ONE * (1.0 + grow + 0.02 * f)
		if is_instance_valid(shadow):
			shadow.lift = lift + 0.2 * f,
		0.0, 1.0, maxf(GameState.match_time(SLAM_WINDUP_TIME), 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# SLAM.
	tw.tween_method(func(f: float) -> void:
		if not is_instance_valid(img):
			return
		_put(img, top.lerp(final, f))
		img.scale = Vector2.ONE * (1.0 + (grow + 0.02) * (1.0 - f))
		if is_instance_valid(shadow):
			shadow.lift = (lift + 0.2) * (1.0 - f),
		0.0, 1.0, maxf(GameState.match_time(SLAM_TIME), 0.01)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_instance_valid(img):
		return
	var rect := Rect2(final, img.size)
	impact(rect, 1.0, plan.get("colour", Color(1, 1, 1)))
	_shake_board(SLAM_SHAKE_PX, SLAM_SHAKE_TIME)
	# Squash on impact, about the card's bottom edge, and spring back.
	img.pivot_offset = Vector2(img.size.x * 0.5, img.size.y)
	_put(img, final)
	var sq: Tween = main.create_tween()
	sq.tween_method(func(f: float) -> void:
		if is_instance_valid(img):
			var k: float = sin(PI * f) * SLAM_SQUASH * (1.0 - f * 0.5)
			img.scale = Vector2(1.0 + k, 1.0 - k),
		0.0, 1.0, maxf(GameState.match_time(0.14), 0.01))
	await sq.finished


# ── The bench tuck ───────────────────────────────────────────────────────────

## The bench card that `tuck["target"]` is drawn as, its stack (card_area) and the final rect of
## the card being tucked in (`tuck["card"]`, already appended to the target).
func _tuck_plan(tuck: Dictionary, final_size: Vector2) -> Dictionary:
	var target: card_object = tuck.get("target")
	var card: card_object = tuck.get("card")
	if target == null or main == null:
		return {}
	var node: Control = main.find_card_ui_for_object(target, true)
	if node == null or not is_instance_valid(node) or not node.is_visible_in_tree():
		return {}
	var stack: Control = node.get_parent() as Control
	if stack == null:
		return {}
	var loc: Dictionary = main.get_pokemon_screen_location(target)
	if loc.is_empty() or loc.get("is_active", false):
		return {}
	var r := Rect2(loc["position"], loc["size"])
	var h: float = r.size.y
	# The bench slot builder's stacking (build_pokemon_slot_with_energies_and_hp): each Energy
	# shows a strip 12% of the card tall, 1% less per extra Energy (min 10px), going UP; tools
	# sit above the Energy. The newest card is the top one, drawn furthest back.
	var n_e: int = target.attached_energies.size()
	var e_off: float = 0.0
	if n_e > 0:
		e_off = maxf(10.0, h * (0.12 - float(n_e - 1) * 0.01))
	var up: float
	if card != null and card in target.attached_cards:
		var t_off: float = e_off if e_off > 0.0 else maxf(10.0, h * 0.12)
		up = float(n_e) * e_off + float(target.attached_cards.find(card) + 1) * t_off
	else:
		up = float(maxi(n_e, 1)) * (e_off if e_off > 0.0 else maxf(10.0, h * 0.12))
	var final := r.position + Vector2(0.0, -up)
	var w: float = final_size.x
	var stage := final + Vector2(w * TUCK_STAGE.x, final_size.y * TUCK_STAGE.y)
	# The flying card's z (animate_card_a_to_b puts it at Z_CHROME + 20 on the match node).
	var ghost_z: int = UIKit.Z_CHROME + 20 + _abs_z(main)
	# The other bench Pokemon draw OVER the card from before it sets off (raising a card that
	# nothing covers yet shows no change), so it never covers a neighbour.
	var raised: Array = []   # [node, old z]
	var row: Control = stack.get_parent().get_parent() as Control if stack.get_parent() != null else null
	if row != null:
		for slot in row.get_children():
			if slot.get_child_count() == 0 or not (slot.get_child(0) is Control):
				continue
			var area := slot.get_child(0) as Control
			if area == stack:
				continue
			raised.append([area, area.z_index])
			area.z_index = ghost_z + 5 - _abs_z(area.get_parent() as CanvasItem)
	return {"stage": stage, "lift": 1.0, "grow": 0.03, "final": final,
		"stack": stack, "pokemon": node, "rect": r, "ghost_z": ghost_z, "raised": raised}


func _land_tuck(img: Control, shadow: CardShadow, plan: Dictionary) -> void:
	var stage: Vector2 = plan["stage"]
	var final: Vector2 = plan["final"]
	var stack: Control = plan["stack"]
	var r: Rect2 = plan["rect"]
	var ghost_z: int = plan["ghost_z"]
	var raised: Array = plan["raised"]
	if not is_instance_valid(img) or not is_instance_valid(stack):
		_unraise(raised)
		return
	var base_pos: Vector2 = stack.position
	var move := Vector2(r.size.x * TUCK_LIFT_MOVE.x, r.size.y * TUCK_LIFT_MOVE.y)
	var stack_old_z: int = stack.z_index
	# The lift scales round the stack's centre; put its own pivot back afterwards.
	var stack_old_pivot: Vector2 = stack.pivot_offset
	var stack_shadows: Array = []
	for c in stack.get_children():
		var s := CardShadow.on(c)
		if s != null:
			stack_shadows.append(s)

	var tw: Tween = main.create_tween()
	tw.tween_interval(maxf(GameState.match_time(TUCK_PAUSE), 0.0))
	# 1) Lift the Pokemon (and the cards under it) up and to the left.
	tw.tween_method(func(f: float) -> void:
		if is_instance_valid(stack):
			stack.pivot_offset = r.size * 0.5
			stack.position = base_pos + move * f
			stack.scale = Vector2.ONE * (1.0 + TUCK_LIFT_GROW * f)
		for s in stack_shadows:
			if is_instance_valid(s):
				(s as CardShadow).lift = f,
		0.0, 1.0, maxf(GameState.match_time(TUCK_LIFT_TIME), 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Clear of the waiting card now: it goes over everything, the card goes under it.
	tw.tween_callback(func() -> void:
		if is_instance_valid(stack):
			stack.z_index = ghost_z + 10 - _abs_z(stack.get_parent() as CanvasItem))
	# 2) Slide the card in, left and down, under the lifted stack.
	tw.tween_method(func(f: float) -> void:
		if not is_instance_valid(img):
			return
		_put(img, stage.lerp(final, f))
		img.scale = Vector2.ONE * (1.03 - 0.03 * f)
		if is_instance_valid(shadow):
			shadow.lift = 1.0 - f
			shadow.fade = 1.0 - f,
		0.0, 1.0, maxf(GameState.match_time(TUCK_SLIDE_TIME), 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 3) Set the Pokemon back down, right and down, on top of it.
	tw.tween_method(func(f: float) -> void:
		if is_instance_valid(stack):
			stack.position = base_pos + move * (1.0 - f)
			stack.scale = Vector2.ONE * (1.0 + TUCK_LIFT_GROW * (1.0 - f))
		for s in stack_shadows:
			if is_instance_valid(s):
				(s as CardShadow).lift = 1.0 - f,
		0.0, 1.0, maxf(GameState.match_time(TUCK_SETTLE_TIME), 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_instance_valid(stack):
		stack.position = base_pos
		stack.scale = Vector2.ONE
		stack.pivot_offset = stack_old_pivot
		stack.z_index = stack_old_z
	for s in stack_shadows:
		if is_instance_valid(s):
			(s as CardShadow).lift = 0.0
	_unraise(raised)
	impact(r, 0.3, Color(1, 1, 1))


func _unraise(raised: Array) -> void:
	for pair in raised:
		if is_instance_valid(pair[0]):
			(pair[0] as CanvasItem).z_index = pair[1]


# ============================================================
# EVOLUTION + ENERGY EFFECTS
# ============================================================

## The evolved card spins 720 degrees about a random axis, fast then easing to a stop, with
## sparkles rising through it and a burst as it settles.
func evolution_effect(pokemon: card_object) -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_evolve_sound)
	var loc: Dictionary = main.get_pokemon_screen_location(pokemon)
	if loc.is_empty():
		return
	var rect := Rect2(loc["position"], loc["size"])
	var col: Color = main.get_pokemon_type_colour(pokemon)
	_evo_rise(rect, col, pokemon)
	if _reduced() or main.card_fx == null:
		await get_tree().create_timer(GameState.match_time(0.8)).timeout
		_evo_burst(rect, col, pokemon)
		return
	var axis: int = randi() % 3     # 0 flat (face-on), 1 side over side, 2 end over end
	var back: Texture2D = main.opponent_card_back_texture if pokemon.is_owner_opp(main) else main.card_back_texture
	var turns: float = EVO_SPIN_TURNS
	print("MATCH FLAIR: evolution spin axis ", ["z", "y", "x"][axis], " for ", pokemon.metadata.get("name", "?"))
	await main.card_fx.motion(pokemon, GameState.match_time(EVO_SPIN_TIME), func(e: Dictionary, f: float) -> void:
		var k: float = 1.0 - pow(1.0 - f, 3.0)          # fast start, eases out to a stop
		var ang: float = TAU * turns * k
		var g: TextureRect = e["ghost"]
		if not is_instance_valid(g):
			return
		var sh := CardShadow.on(g)
		if axis == 0:
			e["rot"] = ang
		else:
			var sp := Spin3D.on(g)
			if sp == null:
				sp = Spin3D.overlay_on(g, g.texture, back, "card", axis == 2)
			sp.angle = ang
			if sh != null:
				var face: float = maxf(absf(cos(ang)), 0.08)
				sh.squash = Vector2(face, 1.0) if axis == 1 else Vector2(1.0, face)
		var lift_f: float = smoothstep(0.0, 0.2, f) * (1.0 - smoothstep(0.55, 1.0, f))
		e["offset"] = Vector2(0.0, -EVO_SPIN_RISE_PX * lift_f)
		e["scale"] = Vector2.ONE * (1.0 + EVO_SPIN_GROW * lift_f))
	_evo_burst(rect, col, pokemon)


## Energy attached - a POWER UP. Every type shares the same bones: motes spiral IN onto the Pokemon
## (the charge), a flash and two rings, then the card moves. On top, each type has its own flair:
##   Fire      flames lick up the card, embers drift off; the card glows warm and flickers
##   Water     bubbles rise and pop, droplets splash out; the card wobbles like jelly
##   Grass     leaves spiral up round the card, pollen floats; the card sways
##   Lightning electric arcs crawl over the card, sparks spit out; the card jitters with the shock
##   Psychic   orbs orbit the card, slow psychic waves; the card levitates
##   Fighting  the card stamps down: rocks burst up, dust and a jolt of the board
##   Darkness  black smoke seeps out, red glints in it; a shadow passes over the card
##   Metal     a chrome sheen sweeps across, grinding sparks, a "ting" glint; the card rings like struck metal
##   Colorless the light column, glint and pixel fountain
##   Rainbow   (Energy giving several types) the same in every colour
func energy_effect(pokemon: card_object, energy_card: card_object) -> void:
	main.play_energy_attach_sfx()
	var loc: Dictionary = main.get_pokemon_screen_location(pokemon)
	if loc.is_empty():
		return
	var rect := Rect2(loc["position"], loc["size"])
	var kind: String = _energy_kind(energy_card)
	var col: Color = ENERGY_FLAIR_COLOUR.get(kind, ENERGY_FLAIR_COLOUR["Colorless"])
	var k: float = clampf(rect.size.x / 120.0, 0.6, 2.2)
	var reduced: bool = _reduced()
	var dark: bool = kind == "Darkness"
	print("MATCH FLAIR: energy power-up (", kind, ") on ", pokemon.metadata.get("name", "?"))
	# 1. The charge: motes spiral in from all round and vanish into the card.
	if not reduced:
		_charge(rect, col, k, ENERGY_CHARGE_TIME, kind == "Rainbow")
		_card_flash(pokemon, rect, col, 0.3, ENERGY_CHARGE_TIME * 1.4)
		await get_tree().create_timer(GameState.match_time(ENERGY_CHARGE_TIME)).timeout
		if not is_inside_tree():
			return
	# 2. The power up every type shares.
	_card_flash(pokemon, rect, col, 0.5 if dark else 0.85, 0.55)
	_card_flash(pokemon, rect, Color(1, 1, 1), 0.2 if dark else 0.55, 0.18)
	var c := rect.get_center()
	if kind == "Rainbow":
		var h0: float = randf()
		for i in 3:
			_ring(c, rect.size.x * (0.22 - 0.03 * i), rect.size.x * (0.95 - 0.1 * i), 0.45 + 0.05 * i,
				Color.from_hsv(fmod(h0 + i / 3.0, 1.0), 0.75, 1.0), (4.0 - i) * k, 1.0, 0.06 * i)
	else:
		_ring(c, rect.size.x * 0.22, rect.size.x * 0.95, 0.45, col, 4.0 * k, 1.0)
		_ring(c, rect.size.x * 0.15, rect.size.x * 0.7, 0.5, Color(1, 1, 1), 2.0 * k, 0.4 if dark else 0.85, 0.07)
	# 3. The type's own flair.
	if not reduced:
		_type_flair(kind, rect, col, k)
	# 4. The card moves with the power (the rest of the sparkle plays on without waiting).
	if reduced or main.card_fx == null:
		await get_tree().create_timer(GameState.match_time(ENERGY_PULSE_TIME)).timeout
		return
	var pulse: Callable = _pulse_default
	match kind:
		"Fire": pulse = _pulse_fire
		"Water": pulse = _pulse_water
		"Grass": pulse = _pulse_grass
		"Lightning": pulse = _pulse_lightning
		"Psychic": pulse = _pulse_psychic
		"Fighting": pulse = _pulse_fighting
		"Darkness": pulse = _pulse_darkness
		"Metal": pulse = _pulse_metal
	await main.card_fx.motion(pokemon, GameState.match_time(ENERGY_PULSE_TIMES.get(kind, ENERGY_PULSE_TIME)), pulse)


## Which flair an Energy gets: the type it PROVIDES (so Darkness / Metal special Energy count as their
## type, Double Colorless is Colorless), "Rainbow" when it can be several types.
func _energy_kind(card: card_object) -> String:
	if debug_force_kind != "":
		return debug_force_kind
	if card == null or main == null:
		return "Colorless"
	var distinct: Array = []
	for t in main.get_energy_provided_by_card(card):
		var s := str(t)
		if s == "Any":
			return "Rainbow"
		if s != "Colorless" and not s in distinct:
			distinct.append(s)
	if distinct.size() >= 2:
		return "Rainbow"
	if distinct.size() == 1 and ENERGY_FLAIR_COLOUR.has(distinct[0]):
		return distinct[0]
	return "Colorless"


func _type_flair(kind: String, rect: Rect2, col: Color, k: float) -> void:
	match kind:
		"Fire":
			_flames(rect, k)
			_embers(rect, k)
		"Water":
			_bubbles(rect, k)
			_droplets(rect, k)
			_ring(rect.get_center(), rect.size.x * 0.3, rect.size.x * 1.1, 0.7, col.lightened(0.3), 2.0 * k, 0.6, 0.18)
		"Grass":
			_leaf_spiral(rect, k)
			_motes(rect, Color(1.0, 0.95, 0.5), k, 0.5)
		"Lightning":
			_sparks(rect, k)
			_spark_burst(rect, k)
			_beam(rect, col)
		"Psychic":
			_orbit_orbs(rect, col, k)
			for i in 3:
				_ring(rect.get_center(), rect.size.x * 0.3, rect.size.x * 1.15, 0.7, col.lightened(0.35), 2.0 * k, 0.7, 0.1 + 0.14 * i)
			_stars(rect, Color(1.0, 0.75, 1.0), k, 6)
		"Fighting":
			# The rocks fly when the stamping card lands (see _pulse_fighting).
			var at: float = ENERGY_PULSE_TIMES["Fighting"] * ENERGY_STOMP_LAND
			# Bound to this node (not a SceneTreeTimer), so it dies with the match - see _free_later.
			var stomp := create_tween()
			stomp.tween_interval(GameState.match_time(at))
			stomp.tween_callback(func() -> void:
				if main != null and is_instance_valid(main):
					_rocks(rect, k)
					impact(rect, 0.75, col)
					_shake_board(ENERGY_STOMP_SHAKE_PX, 0.16))
		"Darkness":
			_smoke(rect, k)
			_stars(rect, Color(1.0, 0.25, 0.4), k, 5)
			_motes(rect, col, k, 0.5)
		"Metal":
			_glint(rect, 0.95, 0.0, 0.5, ENERGY_GLINT_TIME * 1.2)
			_glint(rect, 0.7, 0.1, 0.16, ENERGY_GLINT_TIME * 1.2)
			_metal_sparks(rect, k)
			_ting(rect.position + Vector2(rect.size.x * 0.82, rect.size.y * 0.12), k)
		"Rainbow":
			_beam(rect, Color(1, 1, 1))
			_glint(rect)
			_pixel_burst(rect, Color.from_hsv(randf(), 0.8, 1.0), k, true)
			_motes(rect, Color.from_hsv(randf(), 0.6, 1.0), k, 1.0, true)
			_stars(rect, Color(1, 1, 1), k, 9)
		_:
			_beam(rect, col)
			_glint(rect)
			_pixel_burst(rect, col, k)
			_motes(rect, col, k, 1.0)
			_stars(rect, col, k, 9)


# ── The card's move per type (Card_FX.motion callbacks; f runs 0..1) ────────────────

## A quick swell then an elastic settle with one small rebound (1 at the peak).
static func _swell(f: float) -> float:
	if f < 0.3:
		return sin(f / 0.3 * PI * 0.5)
	var g: float = (f - 0.3) / 0.7
	return cos(g * PI * 1.5) * (1.0 - g)


func _pulse_default(e: Dictionary, f: float) -> void:
	var s: float = _swell(f)
	e["scale"] = Vector2.ONE * (1.0 + ENERGY_PULSE_GROW * s)
	e["offset"] = Vector2(0.0, -ENERGY_PULSE_RISE_PX * maxf(s, 0.0))


func _pulse_fire(e: Dictionary, f: float) -> void:
	_pulse_default(e, f)
	e["offset"] += Vector2(sin(f * 45.0) * 1.2 * (1.0 - f), 0.0)       # a flicker
	e["tint"] = Color.WHITE.lerp(Color(1.0, 0.84, 0.7), sin(f * PI) * 0.8)


func _pulse_water(e: Dictionary, f: float) -> void:
	var s: float = _swell(f) * 0.7
	var w: float = sin(f * PI * 3.0) * (1.0 - f) * ENERGY_WATER_WOBBLE
	e["scale"] = Vector2(1.0 + ENERGY_PULSE_GROW * s + w, 1.0 + ENERGY_PULSE_GROW * s - w)
	e["offset"] = Vector2(0.0, -3.0 * maxf(s, 0.0))


func _pulse_grass(e: Dictionary, f: float) -> void:
	_pulse_default(e, f)
	e["rot"] = sin(f * TAU * 1.5) * ENERGY_GRASS_SWAY * (1.0 - f)


func _pulse_lightning(e: Dictionary, f: float) -> void:
	_pulse_default(e, f)
	var j: float = ENERGY_SHOCK_PX * (1.0 - f) * (1.0 - f)
	e["offset"] += Vector2(sin(f * 173.0) * j, cos(f * 131.0) * j * 0.6)
	e["tint"] = Color.WHITE.lerp(Color(1.0, 1.0, 0.7), (1.0 - f) * (0.5 + 0.5 * sin(f * 90.0)) * 0.7)


func _pulse_psychic(e: Dictionary, f: float) -> void:
	var lev: float = smoothstep(0.0, 0.3, f) * (1.0 - smoothstep(0.72, 1.0, f))
	e["offset"] = Vector2(sin(f * TAU * 1.5) * 1.5 * lev, -ENERGY_PSY_RISE_PX * lev - sin(f * TAU * 2.0) * 1.5 * lev)
	e["scale"] = Vector2.ONE * (1.0 + 0.04 * lev)
	e["rot"] = sin(f * TAU) * 0.03 * lev
	e["tint"] = Color.WHITE.lerp(Color(0.93, 0.84, 1.0), lev * 0.6)
	var g = e.get("ghost")
	if g != null and is_instance_valid(g):
		var sh := CardShadow.on(g)
		if sh != null:
			sh.lift = lev * ENERGY_PSY_SHADOW_LIFT


func _pulse_fighting(e: Dictionary, f: float) -> void:
	var land: float = ENERGY_STOMP_LAND
	if f < land - 0.1:
		var u: float = smoothstep(0.0, land - 0.1, f)
		e["offset"] = Vector2(0.0, -ENERGY_STOMP_PX * u)
		e["scale"] = Vector2.ONE * (1.0 + 0.04 * u)
	elif f < land:
		var d: float = (f - (land - 0.1)) / 0.1
		e["offset"] = Vector2(0.0, -ENERGY_STOMP_PX * (1.0 - d * d))
		e["scale"] = Vector2.ONE * (1.0 + 0.04 * (1.0 - d))
	else:
		var g: float = (f - land) / (1.0 - land)
		var sq: float = cos(g * PI * 2.5) * (1.0 - g) * 0.07
		e["offset"] = Vector2.ZERO
		e["scale"] = Vector2(1.0 + sq, 1.0 - sq)


func _pulse_darkness(e: Dictionary, f: float) -> void:
	var s: float = _swell(f) * 0.5
	e["scale"] = Vector2.ONE * (1.0 + ENERGY_PULSE_GROW * s)
	e["tint"] = Color.WHITE.lerp(Color(0.38, 0.32, 0.48), sin(f * PI) * ENERGY_DARK_SHADE)


func _pulse_metal(e: Dictionary, f: float) -> void:
	var s: float = _swell(f)
	e["scale"] = Vector2.ONE * (1.0 + 0.06 * s)
	e["offset"] = Vector2(sin(f * 80.0) * ENERGY_CLANK_PX * (1.0 - f) * (1.0 - f), 0.0)
	e["tint"] = Color.WHITE.lerp(Color(0.88, 0.94, 1.0), sin(f * PI) * 0.7)


# ── Shared pieces ─────────────────────────────────────────────────────────────

## Motes of light rising off the card.
func _motes(rect: Rect2, col: Color, k: float, mult: float, rainbow := false) -> void:
	var p := _emitter(rect.get_center() + Vector2(0, rect.size.y * 0.35), _dot(), true)
	p.amount = maxi(4, int(30 * clampf(k, 0.8, 1.6) * mult))
	p.lifetime = 0.8
	p.explosiveness = 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.45, rect.size.y * 0.12)
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.initial_velocity_min = 90.0 * k
	p.initial_velocity_max = 220.0 * k
	p.damping_min = 60.0 * k
	p.damping_max = 120.0 * k
	p.tangential_accel_min = -60.0
	p.tangential_accel_max = 60.0
	p.gravity = Vector2(0, -40.0)
	p.scale_amount_min = 0.18 * k
	p.scale_amount_max = 0.42 * k
	p.scale_amount_curve = _curve_pop()
	p.color_ramp = _ramp(Color(1, 1, 1, 1), col.lightened(0.2), Color(col.r, col.g, col.b, 0.0))
	if rainbow:
		p.hue_variation_min = -0.5
		p.hue_variation_max = 0.5
	p.emitting = true
	_free_later(p, 1.5)


## Twinkle stars scattered over the card.
func _stars(rect: Rect2, col: Color, k: float, n: int) -> void:
	var stars := _emitter(rect.get_center(), _star(), true)
	stars.amount = n
	stars.lifetime = 0.6
	stars.explosiveness = 0.7
	stars.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	stars.emission_rect_extents = rect.size * 0.45
	stars.gravity = Vector2.ZERO
	stars.initial_velocity_min = 0.0
	stars.initial_velocity_max = 15.0
	stars.angular_velocity_min = -90.0
	stars.angular_velocity_max = 90.0
	stars.scale_amount_min = 0.25 * k
	stars.scale_amount_max = 0.55 * k
	stars.scale_amount_curve = _curve_twinkle()
	stars.color_ramp = _ramp(Color(1, 1, 1, 1), col.lightened(0.5), Color(col.r, col.g, col.b, 0))
	stars.emitting = true
	_free_later(stars, 1.3)


## The charge: motes start in a ring round the card and spiral in, speeding up, each with a little
## trail, shrinking to nothing as they reach the middle.
func _charge(rect: Rect2, col: Color, k: float, dur: float, rainbow := false) -> void:
	if main == null:
		return
	var c := _Charge.new()
	c.tex = _dot()
	c.colour = col.lightened(0.25)
	c.rainbow = rainbow
	var r0: float = maxf(rect.size.x, rect.size.y) * 0.75
	for i in int(ENERGY_CHARGE_MOTES * clampf(k, 0.8, 1.4)):
		c.motes.append([randf() * TAU, r0 * randf_range(0.8, 1.15), randf() * 0.35,
			randf_range(7.0, 13.0) * k, randf_range(0.6, 1.4) * (1.0 if randf() < 0.5 else -1.0)])
	c.z_index = 150
	main.add_child(c)
	_put(c, rect.get_center())
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "t", 1.0, maxf(GameState.match_time(dur), 0.01))
	tw.tween_callback(c.queue_free)


class _Charge extends Control:
	var tex: Texture2D
	var colour := Color.WHITE
	var rainbow := false
	var motes: Array = []   # [angle, radius, delay 0..1, size px, spin turns]
	var t := 0.0:
		set(v):
			t = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _draw() -> void:
		for m in motes:
			var col: Color = Color.from_hsv(float(m[0]) / TAU, 0.6, 1.0) if rainbow else colour
			for trail in 3:
				var f: float = clampf((t - float(m[2])) / (1.0 - float(m[2])) - float(trail) * 0.06, 0.0, 1.0)
				if f <= 0.0:
					continue
				var e: float = f * f * f                  # accelerating inwards
				var r: float = float(m[1]) * (1.0 - e)
				var a: float = float(m[0]) + float(m[4]) * e * PI
				var pos := Vector2(cos(a), sin(a) * 0.85) * r
				var sz: float = float(m[3]) * (1.0 - 0.7 * e) * (1.0 - 0.3 * float(trail))
				var alpha: float = smoothstep(0.0, 0.2, f) * (1.0 - 0.45 * float(trail)) * (1.0 - smoothstep(0.85, 1.0, e))
				draw_texture_rect(tex, Rect2(pos - Vector2.ONE * sz * 0.5, Vector2.ONE * sz), false,
					Color(col.r, col.g, col.b, alpha))


## A column of light shooting up out of the card and fading.
func _beam(rect: Rect2, col: Color) -> void:
	var b := TextureRect.new()
	b.texture = _beam_tex()
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_SCALE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	b.material = mat
	b.z_index = 149
	main.add_child(b)
	var sz := Vector2(rect.size.x * ENERGY_BEAM_WIDTH, rect.size.y * ENERGY_BEAM_HEIGHT)
	b.size = sz
	b.pivot_offset = Vector2(sz.x * 0.5, sz.y)
	_put(b, Vector2(rect.get_center().x - sz.x * 0.5, rect.end.y - rect.size.y * 0.15 - sz.y))
	b.modulate = Color(col.r, col.g, col.b, 0.0).lightened(0.35)
	b.scale = Vector2(0.6, 0.15)
	var d: float = maxf(GameState.match_time(ENERGY_BEAM_TIME), 0.01)
	var tw: Tween = b.create_tween()
	tw.set_parallel(true)
	tw.tween_property(b, "scale", Vector2(1.0, 1.0), d * 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "modulate:a", 0.9, d * 0.15)
	tw.chain().tween_property(b, "modulate:a", 0.0, d * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(b, "scale:x", 0.25, d * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(b.queue_free)


## A bright diagonal glint sweeping across the card face (clipped to the card).
func _glint(rect: Rect2, alpha: float = ENERGY_GLINT_ALPHA, delay: float = 0.0, width_frac: float = 0.32,
		time: float = ENERGY_GLINT_TIME) -> void:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.z_index = 151
	main.add_child(clip)
	clip.size = rect.size
	_put(clip, rect.position)
	var g := TextureRect.new()
	g.texture = _glint_tex()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	g.material = mat
	clip.add_child(g)
	var gw: float = rect.size.x * width_frac
	var gh: float = rect.size.y * 1.6
	g.size = Vector2(gw, gh)
	g.pivot_offset = g.size * 0.5
	g.rotation = deg_to_rad(22.0)
	g.modulate = Color(1, 1, 1, alpha)
	g.position = Vector2(-gw * 1.6, rect.size.y * 0.5 - gh * 0.5)
	var tw: Tween = g.create_tween()
	if delay > 0.0:
		tw.tween_interval(GameState.match_time(delay))
	tw.tween_property(g, "position:x", rect.size.x + gw * 0.6, maxf(GameState.match_time(time), 0.01)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(clip.queue_free)


## Square "pixels" pop out of the card in a fountain and fall back, flickering out.
func _pixel_burst(rect: Rect2, col: Color, k: float, rainbow := false) -> void:
	var p := _emitter(rect.get_center() - Vector2(0, rect.size.y * 0.1), _pixel(), false)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = int(ENERGY_PIXELS * clampf(k, 0.8, 1.6))
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.3, rect.size.y * 0.2)
	p.direction = Vector2(0, -1)
	p.spread = 65.0
	p.initial_velocity_min = 140.0 * k
	p.initial_velocity_max = 300.0 * k
	p.gravity = Vector2(0, 520.0 * k)
	p.damping_min = 20.0
	p.damping_max = 60.0
	p.scale_amount_min = 1.0 * k
	p.scale_amount_max = 2.0 * k
	p.scale_amount_curve = _curve_fade()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), col.lightened(0.35), col, Color(col.r, col.g, col.b, 0.0)])
	p.color_ramp = g
	p.hue_variation_min = -0.5 if rainbow else -0.03
	p.hue_variation_max = 0.5 if rainbow else 0.03
	p.emitting = true
	_free_later(p, 1.6)


# ── Type flair pieces ─────────────────────────────────────────────────────────

## FIRE: tongues of flame licking up from the bottom of the card.
func _flames(rect: Rect2, k: float) -> void:
	# Drawn SOLID (normal blend): additive flames wash out to white over a bright card.
	var p := _emitter(Vector2(rect.get_center().x, rect.end.y - rect.size.y * 0.08), _flame(), false)
	p.amount = int(ENERGY_FIRE_FLAMES * clampf(k, 0.8, 1.6))
	p.lifetime = 0.85
	p.explosiveness = 0.35
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.42, 4.0)
	p.direction = Vector2(0, -1)
	p.spread = 8.0
	p.initial_velocity_min = 90.0 * k
	p.initial_velocity_max = 200.0 * k
	p.gravity = Vector2(0, -160.0 * k)
	p.angle_min = -12.0
	p.angle_max = 12.0
	p.scale_amount_min = 0.55 * k
	p.scale_amount_max = 1.05 * k
	p.scale_amount_curve = _curve_pop()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.9, 0.35, 0.95), Color(1.0, 0.6, 0.12, 0.9),
		Color(0.95, 0.25, 0.05, 0.75), Color(0.55, 0.05, 0.0, 0.0)])
	p.color_ramp = g
	p.emitting = true
	_free_later(p, 1.3)


## FIRE: embers drifting up and away.
func _embers(rect: Rect2, k: float) -> void:
	var p := _emitter(rect.get_center() + Vector2(0, rect.size.y * 0.2), _pixel(), true)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = int(16 * clampf(k, 0.8, 1.6))
	p.lifetime = 1.1
	p.explosiveness = 0.4
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.45, rect.size.y * 0.25)
	p.direction = Vector2(0, -1)
	p.spread = 35.0
	p.initial_velocity_min = 40.0 * k
	p.initial_velocity_max = 110.0 * k
	p.gravity = Vector2(0, -40.0)
	p.damping_min = 10.0
	p.damping_max = 30.0
	p.scale_amount_min = 0.8 * k
	p.scale_amount_max = 1.6 * k
	p.scale_amount_curve = _curve_twinkle()
	p.color_ramp = _ramp(Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.55, 0.15, 1.0), Color(0.8, 0.15, 0.0, 0.0))
	p.emitting = true
	_free_later(p, 1.8)


## WATER: bubbles wobbling up, swelling, then popping.
func _bubbles(rect: Rect2, k: float) -> void:
	var p := _emitter(rect.get_center() + Vector2(0, rect.size.y * 0.25), _bubble(), true)
	p.amount = int(ENERGY_WATER_BUBBLES * clampf(k, 0.8, 1.6))
	p.lifetime = 1.0
	p.explosiveness = 0.3
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.42, rect.size.y * 0.18)
	p.direction = Vector2(0, -1)
	p.spread = 15.0
	p.initial_velocity_min = 40.0 * k
	p.initial_velocity_max = 120.0 * k
	p.gravity = Vector2(0, -60.0 * k)
	p.damping_min = 10.0
	p.damping_max = 30.0
	p.tangential_accel_min = -30.0
	p.tangential_accel_max = 30.0
	p.scale_amount_min = 0.2 * k
	p.scale_amount_max = 0.55 * k
	var c := Curve.new()                 # grows slowly, swells and pops at the very end
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(0.85, 1.0))
	c.add_point(Vector2(0.93, 1.3))
	c.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.88, 1.0])
	g.colors = PackedColorArray([Color(0.85, 0.95, 1.0, 0.9), Color(0.6, 0.85, 1.0, 0.85), Color(0.6, 0.85, 1.0, 0.0)])
	p.color_ramp = g
	p.emitting = true
	_free_later(p, 1.7)


## WATER: droplets splashing up and falling back.
func _droplets(rect: Rect2, k: float) -> void:
	var p := _emitter(rect.get_center() - Vector2(0, rect.size.y * 0.2), _dot(), true)
	p.amount = int(14 * clampf(k, 0.8, 1.6))
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.25, 4.0)
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 150.0 * k
	p.initial_velocity_max = 280.0 * k
	p.gravity = Vector2(0, 700.0 * k)
	p.scale_amount_min = 0.1 * k
	p.scale_amount_max = 0.22 * k
	p.color_ramp = _ramp(Color(1, 1, 1, 1), Color(0.55, 0.8, 1.0, 0.9), Color(0.4, 0.7, 1.0, 0.0))
	p.emitting = true
	_free_later(p, 1.2)


## GRASS: leaves spiralling up round the card, fluttering as they go.
func _leaf_spiral(rect: Rect2, k: float) -> void:
	var h := _Helix.new()
	h.tex = _leaf()
	h.aspect = 0.6
	h.rise = rect.size.y * 1.25
	h.r0 = rect.size.x * 0.35
	h.r1 = rect.size.x * 0.68
	h.flatten = 0.35
	h.turns = ENERGY_GRASS_TURNS
	h.spin_rate = 4.0
	for i in ENERGY_GRASS_LEAVES:
		var shade: Color = Color(0.3, 0.72, 0.28).lerp(Color(0.65, 0.92, 0.3), randf())
		h.items.append([TAU * float(i) / float(ENERGY_GRASS_LEAVES) + randf() * 0.4, randf_range(22.0, 32.0) * maxf(k, 0.85),
			shade, randf() * 0.35, randf() * TAU, randf() * TAU])
	h.z_index = 150
	main.add_child(h)
	_put(h, Vector2(rect.get_center().x, rect.end.y - rect.size.y * 0.1))
	var tw: Tween = h.create_tween()
	tw.tween_property(h, "t", 1.0, maxf(GameState.match_time(ENERGY_GRASS_TIME), 0.01))
	tw.tween_callback(h.queue_free)


## PSYCHIC: glowing orbs orbiting the card.
func _orbit_orbs(rect: Rect2, col: Color, k: float) -> void:
	var h := _Helix.new()
	h.tex = _dot()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	h.material = mat
	h.rise = rect.size.y * 0.12
	h.r0 = rect.size.x * 0.72
	h.r1 = rect.size.x * 0.72
	h.flatten = 0.32
	h.turns = 1.0
	h.spin_rate = 0.0
	for i in ENERGY_PSY_ORBS:
		var shade: Color = col.lerp(Color(1.0, 0.6, 0.9), randf() * 0.6).lightened(0.25)
		h.items.append([TAU * float(i) / float(ENERGY_PSY_ORBS), randf_range(18.0, 28.0) * maxf(k, 0.85), shade,
			randf() * 0.15, 0.0, 0.0])
	h.z_index = 150
	main.add_child(h)
	_put(h, rect.get_center() + Vector2(0, rect.size.y * 0.06))
	var tw: Tween = h.create_tween()
	tw.tween_property(h, "t", 1.0, maxf(GameState.match_time(ENERGY_PSY_ORB_TIME), 0.01))
	tw.tween_callback(h.queue_free)


## Things travelling a spiral round a vertical axis (seen from slightly above): grass leaves, psychic orbs.
## Each item: [start angle, size px, colour, delay 0..1, start spin, flutter phase]. Ones round the back
## are drawn first, smaller and dimmer.
class _Helix extends Control:
	var tex: Texture2D
	var items: Array = []
	var aspect := 1.0        # drawn width / height
	var rise := 0.0          # how far up it travels over its life
	var r0 := 20.0
	var r1 := 30.0
	var flatten := 0.35
	var turns := 1.0
	var spin_rate := 3.0     # self-rotation (radians over its life)
	var t := 0.0:
		set(v):
			t = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var order: Array = []
		for it in items:
			var f: float = clampf((t - float(it[3])) / (1.0 - float(it[3])), 0.0, 1.0)
			if f <= 0.0 or f >= 1.0:
				continue
			var th: float = float(it[0]) + turns * TAU * f
			var r: float = lerpf(r0, r1, f)
			var pos := Vector2(cos(th) * r, -rise * f + sin(th) * r * flatten)
			var depth: float = (sin(th) + 1.0) * 0.5          # 1 = in front of the card
			var s: float = float(it[1]) * (0.7 + 0.3 * depth)
			var a: float = smoothstep(0.0, 0.15, f) * (1.0 - smoothstep(0.75, 1.0, f)) * (0.5 + 0.5 * depth)
			var rot: float = float(it[4]) + spin_rate * f + sin(f * 7.0 + float(it[5])) * 0.5 * signf(spin_rate)
			var c: Color = it[2]
			order.append([depth, pos, s, rot, Color(c.r, c.g, c.b, a)])
		order.sort_custom(func(x, y): return x[0] < y[0])
		for o in order:
			draw_set_transform(o[1], o[3], Vector2.ONE)
			var sz := Vector2(float(o[2]) * aspect, float(o[2]))
			draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, o[4])
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## LIGHTNING: forked arcs crawling over the card, re-struck many times a second.
func _sparks(rect: Rect2, k: float) -> void:
	var s := _Sparks.new()
	s.box = rect.size
	s.width = clampf(k, 0.7, 1.6)
	s.steps = int(ENERGY_SPARK_TIME / 0.05)
	s.z_index = 151
	main.add_child(s)
	_put(s, rect.position)
	var tw: Tween = s.create_tween()
	tw.tween_property(s, "t", 1.0, maxf(GameState.match_time(ENERGY_SPARK_TIME), 0.01))
	tw.tween_callback(s.queue_free)


class _Sparks extends Control:
	var box := Vector2(100, 140)
	var width := 1.0
	var steps := 10
	var bolts: Array = []
	var _slot := -1
	var t := 0.0:
		set(v):
			t = v
			var s := int(v * float(steps))
			if s != _slot:
				_slot = s
				_roll()
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _edge_point() -> Vector2:
		var u: float = randf()
		var out: float = randf_range(-3.0, 8.0)
		match randi() % 4:
			0: return Vector2(u * box.x, -out)
			1: return Vector2(box.x + out, u * box.y)
			2: return Vector2(u * box.x, box.y + out)
		return Vector2(-out, u * box.y)

	func _jag(a: Vector2, b: Vector2, n: int) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var d: Vector2 = b - a
		var perp: Vector2 = d.orthogonal().normalized()
		for i in n + 1:
			var p: Vector2 = a + d * (float(i) / float(n))
			if i > 0 and i < n:
				p += perp * randf_range(-1.0, 1.0) * d.length() * 0.13
			pts.append(p)
		return pts

	func _roll() -> void:
		bolts.clear()
		for i in 3:
			var a := _edge_point()
			var b: Vector2 = _edge_point() if randf() < 0.5 else box * Vector2(randf_range(0.2, 0.8), randf_range(0.2, 0.8))
			var main_bolt := _jag(a, b, 7)
			bolts.append(main_bolt)
			if randf() < 0.6:
				var m: Vector2 = main_bolt[3]
				bolts.append(_jag(m, m + Vector2.from_angle(randf() * TAU) * box.x * 0.25, 3))

	func _draw() -> void:
		var alpha: float = (1.0 - smoothstep(0.65, 1.0, t)) * randf_range(0.7, 1.0)
		for pts in bolts:
			draw_polyline(pts, Color(1.0, 0.85, 0.3, 0.35 * alpha), 6.0 * width, true)
			draw_polyline(pts, Color(1.0, 1.0, 0.9, alpha), 1.8 * width, true)


## LIGHTNING: sparks spat out in every direction.
func _spark_burst(rect: Rect2, k: float) -> void:
	var p := _emitter(rect.get_center(), _streak(), true)
	p.amount = int(18 * clampf(k, 0.8, 1.6))
	p.lifetime = 0.45
	p.explosiveness = 0.85
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = rect.size * 0.4
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 180.0 * k
	p.initial_velocity_max = 380.0 * k
	p.damping_min = 200.0 * k
	p.damping_max = 320.0 * k
	p.gravity = Vector2(0, 500.0 * k)
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.15 * k
	p.scale_amount_max = 0.3 * k
	p.color_ramp = _ramp(Color(1, 1, 1, 1), Color(1.0, 0.92, 0.4, 1.0), Color(1.0, 0.8, 0.2, 0.0))
	p.emitting = true
	_free_later(p, 1.0)


## FIGHTING: chunks of rock bursting up from under the card and tumbling back down.
func _rocks(rect: Rect2, k: float) -> void:
	var p := _emitter(Vector2(rect.get_center().x, rect.end.y - 6.0), _rock(), false)
	p.amount = int(ENERGY_FIGHT_ROCKS * clampf(k, 0.8, 1.6))
	p.lifetime = 0.8
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.45, 3.0)
	p.direction = Vector2(0, -1)
	p.spread = 50.0
	p.initial_velocity_min = 220.0 * k
	p.initial_velocity_max = 420.0 * k
	p.gravity = Vector2(0, 1100.0 * k)
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.35 * k
	p.scale_amount_max = 0.75 * k
	var ci := Gradient.new()            # each rock its own shade, brown to grey
	ci.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ci.colors = PackedColorArray([Color(0.78, 0.58, 0.4), Color(0.62, 0.52, 0.44), Color(0.6, 0.6, 0.6)])
	p.color_initial_ramp = ci
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = g
	p.emitting = true
	_free_later(p, 1.4)


## DARKNESS: black smoke seeping out of the card and curling away (normal blend: light can't make dark).
func _smoke(rect: Rect2, k: float) -> void:
	var p := _emitter(rect.get_center(), _dot(), false)
	p.amount = int(ENERGY_DARK_SMOKE * clampf(k, 0.8, 1.6))
	p.lifetime = 1.0
	p.explosiveness = 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = rect.size * 0.5
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 15.0 * k
	p.initial_velocity_max = 50.0 * k
	p.gravity = Vector2(0, -30.0 * k)
	p.damping_min = 5.0
	p.damping_max = 15.0
	p.tangential_accel_min = -25.0
	p.tangential_accel_max = 25.0
	p.scale_amount_min = 0.6 * k
	p.scale_amount_max = 1.2 * k
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.3))
	c.add_point(Vector2(1.0, 1.3))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	g.colors = PackedColorArray([Color(0.1, 0.05, 0.15, 0.0), Color(0.07, 0.03, 0.11, 0.75), Color(0.04, 0.02, 0.07, 0.0)])
	p.color_ramp = g
	p.emitting = true
	_free_later(p, 1.7)


## METAL: grinding sparks shooting up off the bottom edge.
func _metal_sparks(rect: Rect2, k: float) -> void:
	var p := _emitter(Vector2(rect.get_center().x, rect.end.y - 4.0), _streak(), true)
	p.amount = int(20 * clampf(k, 0.8, 1.6))
	p.lifetime = 0.5
	p.explosiveness = 0.8
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.5, 2.0)
	p.direction = Vector2(0, -1)
	p.spread = 75.0
	p.initial_velocity_min = 200.0 * k
	p.initial_velocity_max = 400.0 * k
	p.gravity = Vector2(0, 900.0 * k)
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.15 * k
	p.scale_amount_max = 0.3 * k
	p.color_ramp = _ramp(Color(1, 1, 1, 1), Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.5, 0.2, 0.0))
	p.emitting = true
	_free_later(p, 1.0)


## METAL: one sharp "ting" of light on the card's corner.
func _ting(at: Vector2, k: float) -> void:
	var s := TextureRect.new()
	s.texture = _star()
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	s.z_index = 152
	main.add_child(s)
	var sz := Vector2.ONE * 46.0 * k
	s.size = sz
	s.pivot_offset = sz * 0.5
	_put(s, at - sz * 0.5)
	s.scale = Vector2.ONE * 0.1
	var tw: Tween = s.create_tween()
	tw.tween_interval(GameState.match_time(0.12))
	tw.tween_property(s, "scale", Vector2.ONE * 1.25, GameState.match_time(0.1)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "rotation", 0.5, GameState.match_time(0.3))
	tw.tween_property(s, "scale", Vector2.ZERO, GameState.match_time(0.2)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)


func _evo_rise(rect: Rect2, col: Color, pokemon: card_object) -> void:
	var k: float = clampf(rect.size.x / 120.0, 0.6, 2.2)
	_card_flash(pokemon, rect, col, 0.4, 0.5)
	var p := _emitter(Vector2(rect.get_center().x, rect.end.y), _dot(), true)
	p.amount = int(70 * clampf(k, 0.8, 1.8))
	p.lifetime = 1.1
	p.explosiveness = 0.25
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.5, 4.0)
	p.direction = Vector2(0, -1)
	p.spread = 8.0
	p.initial_velocity_min = rect.size.y * 0.9
	p.initial_velocity_max = rect.size.y * 2.0
	p.damping_min = rect.size.y * 0.5
	p.damping_max = rect.size.y * 1.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 0.15 * k
	p.scale_amount_max = 0.45 * k
	p.scale_amount_curve = _curve_pop()
	p.color_ramp = _ramp(Color(1, 1, 1, 0.95), col.lightened(0.25), Color(col.r, col.g, col.b, 0.0))
	p.emitting = true
	var stars := _emitter(rect.get_center(), _star(), true)
	stars.amount = int(16 * clampf(k, 0.8, 1.6))
	stars.lifetime = 0.9
	stars.explosiveness = 0.15
	stars.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	stars.emission_rect_extents = rect.size * 0.5
	stars.direction = Vector2(0, -1)
	stars.spread = 30.0
	stars.initial_velocity_min = 10.0
	stars.initial_velocity_max = 40.0
	stars.gravity = Vector2.ZERO
	stars.angular_velocity_min = -120.0
	stars.angular_velocity_max = 120.0
	stars.scale_amount_min = 0.3 * k
	stars.scale_amount_max = 0.7 * k
	stars.scale_amount_curve = _curve_twinkle()
	stars.color_ramp = _ramp(Color(1, 1, 1, 1), col.lightened(0.5), Color(1, 1, 1, 0))
	stars.emitting = true
	_free_later(p, 2.0)
	_free_later(stars, 1.8)


func _evo_burst(rect: Rect2, col: Color, pokemon: card_object) -> void:
	var k: float = clampf(rect.size.x / 120.0, 0.6, 2.2)
	_card_flash(pokemon, rect, Color(1, 1, 1), 0.7, 0.4)
	_ring(rect.get_center(), rect.size.x * 0.3, rect.size.x * 1.05, 0.5, col.lightened(0.3), 5.0 * k, 1.0)
	_ring(rect.get_center(), rect.size.x * 0.2, rect.size.x * 0.8, 0.6, Color(1, 1, 1), 2.5 * k, 1.0, 0.08)
	var p := _emitter(rect.get_center(), _streak(), true)
	p.amount = int(28 * clampf(k, 0.8, 1.6))
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = rect.size * 0.25
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 260.0 * k
	p.initial_velocity_max = 520.0 * k
	p.damping_min = 500.0 * k
	p.damping_max = 800.0 * k
	p.gravity = Vector2.ZERO
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.35 * k
	p.scale_amount_max = 0.7 * k
	p.scale_amount_curve = _curve_fade()
	p.color_ramp = _ramp(Color(1, 1, 1, 1), col.lightened(0.3), Color(col.r, col.g, col.b, 0))
	p.emitting = true
	_free_later(p, 1.0)


## A card landing: a soft ring along the board and a puff of dust out of the sides.
## `strength` 0..1 (0.45 for a played card, 1 for the evolution slam).
func impact(rect: Rect2, strength: float, col: Color) -> void:
	if _reduced() or main == null:
		return
	var k: float = clampf(rect.size.x / 120.0, 0.6, 2.2)
	_ring(rect.get_center(), rect.size.x * 0.45, rect.size.x * (0.7 + 0.5 * strength), 0.35 + 0.15 * strength,
		col.lerp(Color(1, 1, 1), 0.5), (2.0 + 3.0 * strength) * k, 0.55 + 0.35 * strength)
	var p := _emitter(Vector2(rect.get_center().x, rect.end.y - 4.0), _dot(), false)
	p.amount = int(8 + 18 * strength)
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.5, 2.0)
	p.direction = Vector2(1, -0.25)
	p.spread = 180.0
	p.initial_velocity_min = 40.0 * k
	p.initial_velocity_max = (80.0 + 120.0 * strength) * k
	p.damping_min = 150.0 * k
	p.damping_max = 260.0 * k
	p.gravity = Vector2(0, -20)
	p.scale_amount_min = 0.2 * k
	p.scale_amount_max = (0.35 + 0.25 * strength) * k
	p.scale_amount_curve = _curve_fade()
	p.color_ramp = _ramp(Color(1, 1, 1, 0.5), Color(0.92, 0.9, 1.0, 0.3), Color(1, 1, 1, 0))
	p.emitting = true
	_free_later(p, 0.9)


func _shake_board(px: float, dur: float) -> void:
	if _reduced() or main == null:
		return
	for path in ["CARD_COLLECTIONS", "ACTIVE_POKEMON"]:
		var n := main.get_node_or_null(path) as Control
		if n == null:
			continue
		var base: Vector2 = n.position
		var tw: Tween = n.create_tween()
		tw.tween_method(func(f: float) -> void:
			if is_instance_valid(n):
				var a: float = px * (1.0 - f)
				n.position = base + Vector2(sin(f * 55.0) * a, cos(f * 41.0) * a * 0.6),
			0.0, 1.0, maxf(GameState.match_time(dur), 0.01))
		tw.tween_callback(func() -> void:
			if is_instance_valid(n):
				n.position = base)


## A glow the shape of the Pokemon's card, in `col`, fading out (additive).
func _card_flash(pokemon: card_object, rect: Rect2, col: Color, peak: float, dur: float) -> void:
	var node: TextureRect = main.find_card_ui_for_object(pokemon, true)
	var tex: Texture2D = node.texture if node != null and is_instance_valid(node) else null
	_flash_rect(rect, col, peak, dur, tex)


func _card_flash_rect(rect: Rect2, col: Color, peak: float, dur: float) -> void:
	_flash_rect(rect, col, peak, dur, null)


func _flash_rect(rect: Rect2, col: Color, peak: float, dur: float, tex: Texture2D) -> void:
	if main == null:
		return
	var f: Control
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f = tr
	else:
		var cr := ColorRect.new()
		cr.color = Color.WHITE
		f = cr
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	f.material = mat
	f.z_index = 150
	main.add_child(f)
	f.size = rect.size
	_put(f, rect.position)
	f.modulate = Color(col.r, col.g, col.b, peak)
	var tw: Tween = f.create_tween()
	tw.tween_property(f, "modulate:a", 0.0, maxf(GameState.match_time(dur), 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(f.queue_free)


## An expanding ring (a shockwave seen from above, flattened a little).
func _ring(centre: Vector2, r0: float, r1: float, dur: float, col: Color, width: float, alpha: float, delay: float = 0.0) -> void:
	if main == null:
		return
	var ring := _Ring.new()
	ring.colour = col
	ring.width = width
	ring.radius = r0
	ring.alpha = 0.0 if delay > 0.0 else alpha
	ring.z_index = 150
	main.add_child(ring)
	_put(ring, centre)
	var tw: Tween = ring.create_tween()
	if delay > 0.0:
		tw.tween_interval(GameState.match_time(delay))
		tw.tween_property(ring, "alpha", alpha, 0.0)
	var d: float = maxf(GameState.match_time(dur), 0.01)
	tw.tween_property(ring, "radius", r1, d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "alpha", 0.0, d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ring, "width", width * 0.3, d)
	tw.tween_callback(ring.queue_free)


class _Ring extends Control:
	var colour := Color.WHITE
	var width := 4.0:
		set(v):
			width = v
			queue_redraw()
	var radius := 10.0:
		set(v):
			radius = v
			queue_redraw()
	var alpha := 1.0:
		set(v):
			alpha = v
			queue_redraw()
	const FLATTEN := 0.62

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _draw() -> void:
		if alpha <= 0.0:
			return
		var pts := PackedVector2Array()
		for i in 49:
			var a: float = TAU * float(i) / 48.0
			pts.append(Vector2(cos(a) * radius, sin(a) * radius * FLATTEN))
		var c := Color(colour.r, colour.g, colour.b, alpha)
		draw_polyline(pts, Color(c.r, c.g, c.b, alpha * 0.35), width * 2.6, true)
		draw_polyline(pts, c, width, true)


# ── Particle helpers ─────────────────────────────────────────────────────────

func _emitter(at: Vector2, tex: Texture2D, additive: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.texture = tex
	p.z_index = 150
	p.local_coords = false
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = mat
	main.add_child(p)
	p.global_position = at
	return p


func _free_later(n: Node, seconds: float) -> void:
	# A tween ON the node, never a SceneTreeTimer: a timer outlives the match scene, and its lambda
	# then fired on the freed node during the NEXT match's setup ("Lambda capture at index 0 was
	# freed" - the autotester's only problem, ~1 a match). A node-bound tween dies with the node.
	if n == null or not n.is_inside_tree():
		if n != null:
			n.queue_free()
		return
	var tw := n.create_tween()
	tw.tween_interval(seconds)
	tw.tween_callback(n.queue_free)


static func _ramp(a: Color, b: Color, c: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([a, b, c])
	return g


## Grows fast, then shrinks away.
static func _curve_pop() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.3))
	c.add_point(Vector2(0.15, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	return c


## In, out: a twinkle.
static func _curve_twinkle() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.0))
	c.add_point(Vector2(0.35, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	return c


static func _curve_fade() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(1.0, 0.15))
	return c


## A soft round glow (white; particles tint it).
static func _dot() -> Texture2D:
	if _tex_dot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 48
		t.height = 48
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_tex_dot = t
	return _tex_dot


## A four-point twinkle star with a soft core.
static func _star() -> Texture2D:
	if _tex_star == null:
		var n := 64
		var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var dx: float = (float(x) + 0.5) / float(n) * 2.0 - 1.0
				var dy: float = (float(y) + 0.5) / float(n) * 2.0 - 1.0
				var cross: float = exp(-absf(dy) * 16.0) * maxf(0.0, 1.0 - absf(dx)) \
					+ exp(-absf(dx) * 16.0) * maxf(0.0, 1.0 - absf(dy))
				var core: float = exp(-(dx * dx + dy * dy) * 14.0)
				var a: float = clampf(cross * 0.95 + core * 0.9, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_tex_star = ImageTexture.create_from_image(img)
	return _tex_star


## A thin streak, brightest at its head, for a burst aligned to the direction of travel.
static func _streak() -> Texture2D:
	if _tex_streak == null:
		var w := 12
		var h := 64
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var dx: float = absf((float(x) + 0.5) / float(w) * 2.0 - 1.0)
				var v: float = (float(y) + 0.5) / float(h)
				var a: float = pow(maxf(0.0, 1.0 - dx), 2.0) * pow(sin(PI * v), 0.7) * (0.35 + 0.65 * (1.0 - v))
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_tex_streak = ImageTexture.create_from_image(img)
	return _tex_streak


## A tiny solid square (drawn with nearest filtering: a retro pixel).
static func _pixel() -> Texture2D:
	if _tex_pixel == null:
		var img := Image.create_empty(3, 3, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 1))
		_tex_pixel = ImageTexture.create_from_image(img)
	return _tex_pixel


## A soft vertical column: bright at the bottom and in the middle, fading up and out to the sides.
static func _beam_tex() -> Texture2D:
	if _tex_beam == null:
		var w := 32
		var h := 128
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var dx: float = (float(x) + 0.5) / float(w) * 2.0 - 1.0
				var v: float = (float(y) + 0.5) / float(h)      # 0 top, 1 bottom
				var side: float = exp(-dx * dx * 5.0) + 0.6 * exp(-dx * dx * 40.0)
				var up: float = pow(v, 1.6) * (1.0 - smoothstep(0.88, 1.0, v))
				img.set_pixel(x, y, Color(1, 1, 1, clampf(side * up * 0.75, 0.0, 1.0)))
		_tex_beam = ImageTexture.create_from_image(img)
	return _tex_beam


## A soft vertical band (the card glint before it is rotated).
static func _glint_tex() -> Texture2D:
	if _tex_glint == null:
		var w := 32
		var img := Image.create_empty(w, 4, false, Image.FORMAT_RGBA8)
		for x in w:
			var dx: float = (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var a: float = exp(-dx * dx * 9.0) * 0.8 + exp(-dx * dx * 60.0) * 0.4
			for y in 4:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_tex_glint = ImageTexture.create_from_image(img)
	return _tex_glint


## A flame tongue: pointed tip at the top, round at the bottom, brightest in the middle.
static func _flame() -> Texture2D:
	if _tex_flame == null:
		var w := 32
		var h := 48
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var u: float = (float(x) + 0.5) / float(w) * 2.0 - 1.0
				var v: float = (float(y) + 0.5) / float(h)
				var wd: float = 0.95 * sin(PI * pow(v, 1.94))
				var a := 0.0
				if wd > 0.01:
					var e: float = absf(u) / wd
					a = clampf((1.0 - e) / 0.35, 0.0, 1.0) * (0.55 + 0.45 * clampf(1.0 - e, 0.0, 1.0))
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_tex_flame = ImageTexture.create_from_image(img)
	return _tex_flame


## A bubble: a thin bright rim, a faint inside and a highlight on the top-left.
static func _bubble() -> Texture2D:
	if _tex_bubble == null:
		var n := 48
		var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2((float(x) + 0.5) / float(n) * 2.0 - 1.0, (float(y) + 0.5) / float(n) * 2.0 - 1.0)
				var r: float = d.length()
				var rim: float = exp(-pow((r - 0.82) / 0.08, 2.0))
				var inner: float = 0.1 if r < 0.82 else 0.0
				var hl: float = exp(-(d - Vector2(-0.35, -0.35)).length_squared() * 45.0) * 0.95
				img.set_pixel(x, y, Color(1, 1, 1, clampf(rim * 0.9 + inner + hl, 0.0, 1.0)))
		_tex_bubble = ImageTexture.create_from_image(img)
	return _tex_bubble


## A leaf (grey-scale, tinted green when drawn): pointed both ends, darker midrib, faint veins, a stem.
static func _leaf() -> Texture2D:
	if _tex_leaf == null:
		var w := 24
		var h := 40
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var u: float = (float(x) + 0.5) / float(w) * 2.0 - 1.0
				var v: float = (float(y) + 0.5) / float(h) * 2.0 - 1.0
				var a := 0.0
				var bright := 1.0
				if v > 0.82:
					a = 1.0 if absf(u) < 0.1 else 0.0
					bright = 0.55
				else:
					var vv: float = (v + 1.0) / 1.82 * 2.0 - 1.0
					var wd: float = 0.9 * pow(maxf(0.0, 1.0 - vv * vv), 0.8)
					if wd > 0.01:
						var e: float = absf(u) / wd
						a = clampf((1.0 - e) / 0.15, 0.0, 1.0)
						bright = 0.72 + 0.28 * e
						if absf(u) < 0.07:
							bright = 0.5
						elif absf(fmod(vv * 3.0 + absf(u) * 2.0 + 10.0, 1.0) - 0.5) < 0.05:
							bright *= 0.85
				img.set_pixel(x, y, Color(bright, bright, bright, a))
		_tex_leaf = ImageTexture.create_from_image(img)
	return _tex_leaf


## A chunk of rock (grey-scale, shaded from the top-left, a few facets; tinted when drawn).
static func _rock() -> Texture2D:
	if _tex_rock == null:
		var n := 32
		var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2((float(x) + 0.5) / float(n) * 2.0 - 1.0, (float(y) + 0.5) / float(n) * 2.0 - 1.0)
				var r: float = d.length()
				var th: float = atan2(d.y, d.x)
				var edge: float = 0.72 + 0.12 * sin(3.0 * th + 1.3) + 0.08 * sin(5.0 * th + 0.4) + 0.05 * sin(7.0 * th + 2.1)
				var a: float = clampf((edge - r) / 0.06, 0.0, 1.0)
				var facet: float = floorf((th + PI) / (TAU / 6.0))
				var shade: float = clampf(0.6 - 0.32 * (d.x + d.y) + 0.09 * sin(facet * 2.7), 0.25, 1.0)
				img.set_pixel(x, y, Color(shade, shade, shade, a))
		_tex_rock = ImageTexture.create_from_image(img)
	return _tex_rock


# ============================================================
# IDLE FIDGETS + THE WAVE
# ============================================================

func _process(_delta: float) -> void:
	if main == null:
		return
	if not _idle_allowed():
		return
	var now := _now()
	_maybe_wave(now)
	if now < _idle_next_any or main.card_fx.idle_running() or not _waves.is_empty():
		return
	var pool: Array = []
	for p in [main.player_active_pokemon, main.opponent_active_pokemon]:
		if p != null:
			pool.append(p)
	pool.append_array(main.player_bench)
	pool.append_array(main.opponent_bench)
	pool.shuffle()
	for p in pool:
		if p == null:
			continue
		var id: int = p.get_instance_id()
		if not _idle_next.has(id):
			_idle_next[id] = now + randf_range(2.0, IDLE_GAP_MAX)
			continue
		if now < float(_idle_next[id]):
			continue
		_idle_next[id] = now + randf_range(IDLE_GAP_MIN, IDLE_GAP_MAX)
		if main.card_fx.has_ghost(p):
			continue
		if _fidget(p):
			_idle_next_any = now + IDLE_BOARD_GAP
			return


func _idle_allowed() -> bool:
	if _headless or _reduced() or main.card_fx == null:
		return false
	if main.game_is_over or main.animation_blocker.visible or main._anim_in_flight:
		return false
	if Time.get_ticks_msec() - int(main._last_anim_busy_ms) < IDLE_SETTLE_MS:
		return false
	if not main.player_bench_container.is_visible_in_tree():
		return false
	if main.coin_container.visible:
		return false
	var hd = main.hand_drag
	if hd != null and (hd.get("_dragging") or not (hd.get("_press") as Dictionary).is_empty()):
		return false
	return true


## Picks one fidget for `p` from what is going on with it. False when it has nothing to show
## (no Energy, no damage, no Special Condition: it keeps still).
func _fidget(p: card_object) -> bool:
	var opts: Array = []   # [kind, weight]
	var n_e: int = p.attached_energies.size()
	var max_hp: int = p.get_max_hp()
	var hp: int = p.current_hp
	if n_e > 0:
		opts.append(["hop", 1.0])
	if max_hp > 0 and hp < max_hp:
		opts.append(["hurt" if hp * 2 > max_hp else "low", 1.0])
	if p.is_poisoned:
		opts.append(["poison", 2.0])
	if p.is_burned:
		opts.append(["burn", 2.0])
	match p.special_condition:
		"Asleep":
			opts.append(["sleep", 2.0])
		"Paralyzed":
			opts.append(["para", 2.0])
		"Confused":
			opts.append(["confuse", 2.0])
	if opts.is_empty():
		return false
	var total: float = 0.0
	for o in opts:
		total += float(o[1])
	var roll: float = randf() * total
	var kind: String = opts[0][0]
	for o in opts:
		roll -= float(o[1])
		if roll <= 0.0:
			kind = o[0]
			break
	var fx = main.card_fx
	match kind:
		"hop":
			var n: int = mini(n_e, HOP_MAX)
			fx.idle(p, HOP_TIME * n, func(e: Dictionary, f: float) -> void:
				e["offset"] = Vector2(0.0, -absf(sin(f * float(n) * PI)) * HOP_PX))
		"hurt":
			fx.idle(p, HURT_SHAKE_TIME, func(e: Dictionary, f: float) -> void:
				e["offset"] = Vector2(sin(f * TAU) * HURT_SHAKE_PX, 0.0))
		"low":
			fx.idle(p, LOW_SWAY_TIME, func(e: Dictionary, f: float) -> void:
				e["offset"] = Vector2(sin(f * TAU) * LOW_SWAY_PX, 0.0))
		"poison":
			fx.idle(p, POISON_SWAY_TIME, func(e: Dictionary, f: float) -> void:
				e["offset"] = Vector2(sin(f * TAU) * POISON_SWAY_PX, 0.0)
				e["tint"] = Color.WHITE.lerp(POISON_TINT, sin(f * PI)))
		"burn":
			fx.idle(p, BURN_SWAY_TIME, func(e: Dictionary, f: float) -> void:
				e["offset"] = Vector2(sin(f * TAU) * BURN_SWAY_PX, 0.0)
				e["tint"] = Color.WHITE.lerp(BURN_TINT, sin(f * PI)))
		"para":
			fx.idle(p, PARALYSIS_TIME, func(e: Dictionary, f: float) -> void:
				e["offset"] = Vector2(sin(f * TAU * 2.0) * PARALYSIS_PX, 0.0)
				e["tint"] = Color.WHITE.lerp(PARALYSIS_TINT, sin(f * PI)))
		"sleep":
			fx.spawn_zs(p)
			fx.idle(p, SLEEP_BOB_TIME, func(e: Dictionary, f: float) -> void:
				e["offset"] = Vector2(0.0, -sin(f * PI) * SLEEP_BOB_PX))
		"confuse":
			fx.idle(p, CONFUSE_TIME, func(e: Dictionary, f: float) -> void:
				e["rot"] = sin(f * TAU) * CONFUSE_ANGLE)
	return true


# ── The wave ─────────────────────────────────────────────────────────────────

func _maybe_wave(now: float) -> void:
	if _wave_next < 0.0:
		_wave_next = now + randf_range(WAVE_GAP_MIN * 0.5, WAVE_GAP_MAX)
		return
	if now < _wave_next or not _waves.is_empty() or main.card_fx.idle_running():
		return
	_wave_next = now + randf_range(WAVE_GAP_MIN, WAVE_GAP_MAX)
	var rows: Array = []
	for c in [main.player_hand_container, main.opponent_hand_container,
			main.player_prize_container, main.opponent_prize_container]:
		var cards := _wave_cards(c)
		if cards.size() >= 2:
			rows.append(cards)
	if rows.is_empty():
		return
	var cards: Array = rows[randi() % rows.size()]
	if randf() < 0.5:
		cards.reverse()
	print("MATCH FLAIR: Mexican wave across ", cards.size(), " cards")
	for i in cards.size():
		var n: Control = cards[i]
		var base_y: float = n.position.y
		var sh := CardShadow.on(n)
		var tw: Tween = n.create_tween()
		tw.tween_interval(WAVE_STEP * float(i))
		tw.tween_method(func(f: float) -> void:
			if is_instance_valid(n):
				var up: float = sin(PI * f)
				n.position.y = base_y - up * WAVE_PX
				if is_instance_valid(sh):
					sh.lift = up * 0.6,
			0.0, 1.0, WAVE_HOP_TIME).set_trans(Tween.TRANS_SINE)
		var entry: Array = [n, base_y, tw, sh]
		tw.tween_callback(func() -> void:
			_end_wave_entry(entry)
			_waves.erase(entry))
		_waves.append(entry)


## The card nodes in a hand / prize row that may wave (not the empty "taken" slots), or [] when
## the row should be left alone (hidden, or the mouse is in the player's hand).
func _wave_cards(container: Control) -> Array:
	var out: Array = []
	if container == null or not container.is_visible_in_tree():
		return out
	if container == main.player_hand_container:
		if container.get_global_rect().grow(20.0).has_point(container.get_global_mouse_position()):
			return out
		var hd = main.hand_drag
		if hd != null and hd.get("bar_selected") != null:
			return out
	for c in container.get_children():
		if c is TextureRect and "card_ref" in c and c.card_ref != null and (c as Control).visible:
			out.append(c)
	return out


func _end_wave_entry(entry: Array) -> void:
	var n = entry[0]
	if is_instance_valid(n):
		(n as Control).position.y = entry[1]
	if is_instance_valid(entry[3]):
		(entry[3] as CardShadow).lift = 0.0


func _stop_waves() -> void:
	for entry in _waves:
		if entry[2] != null and (entry[2] as Tween).is_valid():
			(entry[2] as Tween).kill()
		_end_wave_entry(entry)
	_waves.clear()


# ── Helpers ──────────────────────────────────────────────────────────────────

## Puts a Control's (un-scaled) top-left at a GLOBAL point, in its parent's space - so a set
## scale/pivot grows it about its pivot instead of shifting it (see Card_FX._sync).
func _put(n: Control, at: Vector2) -> void:
	var par := n.get_parent() as CanvasItem
	n.position = at if (n.top_level or par == null) else par.get_global_transform().affine_inverse() * at


## The z a CanvasItem actually draws at (its own plus every relative ancestor's).
static func _abs_z(n: CanvasItem) -> int:
	var z: int = 0
	var c: Node = n
	while c != null and c is CanvasItem:
		var ci := c as CanvasItem
		z += ci.z_index
		if not ci.z_as_relative:
			break
		c = c.get_parent()
	return z
