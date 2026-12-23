extends Node

######################################################################################################################################################
########################################################## CARD OPS — SHARED CARD OPERATIONS ########################################################
######################################################################################################################################################
#
# Canonical implementations of every repeated card-movement and state-change operation.
#
# Access via main.card_ops (set in Main_Match_Core_Gameplay_Script._ready).
#

var main: Node

# ── Universal card flight ───────────────────────────────────────────────
# Effect code that moves a card between zones itself (erase here, append there) calls this so the card is SEEN to
# move.
const FLY_SPEED := 0.3

func fly_card(card: card_object, from_zone: String, to_zone: String, side_from: bool, side_to: int = -1, from_rect: Dictionary = {}, speed: float = FLY_SPEED) -> void:
	if card == null or main._should_bail():
		return
	var to_opp: bool = side_from if side_to < 0 else bool(side_to)
	var src := _zone_rect(card, from_zone, side_from, from_rect, true)
	var from_node: Control = src["node"]
	# Face up unless BOTH ends are hidden from the player (deck / prizes / a hidden CPU hand).
	var tex: Texture2D = main.get_card_texture(card)
	if _zone_hidden(from_zone, side_from) and _zone_hidden(to_zone, to_opp):
		tex = main.opponent_card_back_texture if to_opp else main.card_back_texture
	if to_zone == "hand":
		var hand: Array = main.opponent_hand if to_opp else main.player_hand
		if card in hand:
			var hand_tex: Texture2D = tex
			if to_opp and main.hide_hidden_cards:
				hand_tex = main.opponent_card_back_texture
			mark_pile_pull(card, from_zone, side_from, to_zone, to_opp, hand_tex)
			await main.animate_card_into_hand(card, to_opp, from_node, src["rect"], speed, hand_tex)
			return
	var dst := _zone_rect(card, to_zone, to_opp, {}, false)
	var to_node: Control = dst["node"]
	if to_node == null or not is_instance_valid(to_node):
		return
	mark_pile_pull(card, from_zone, side_from, to_zone, to_opp, tex)
	var r_from: Dictionary = src["rect"]
	var r_to: Dictionary = dst["rect"]
	# A Pokemon landing in play is already drawn there (the caller redrew the board): hide it until it lands.
	var landed: Control = main.find_card_ui_for_object(card, true) if to_zone == "play" else null
	if landed != null and is_instance_valid(landed):
		landed.modulate.a = 0.0
	# MATCH FLAIR: an Energy / Tool landing on a BENCHED Pokemon is tucked in under it by hand.
	if to_zone == "attached" and main.match_flair != null:
		var holder: card_object = _holder_of(card)
		if holder != null and (holder in main.player_bench or holder in main.opponent_bench):
			main.flight_land_style = "tuck"
			main.flight_tuck = {"target": holder, "card": card}
	await main.animate_card_a_to_b(from_node if from_node != null else to_node, to_node, speed, tex,
		r_from.get("size", main.card_scales[10]), r_to.get("size", Vector2.ZERO),
		r_to.get("position", main._ANIM_POS_SENTINEL), false, r_from.get("position", main._ANIM_POS_SENTINEL))
	if landed != null and is_instance_valid(landed):
		landed.modulate.a = 1.0


## Card_Ops.note_deck_order is called by Main.update_deck_icon, so a card pulled out can be told apart from one taken
## off the top.
var _deck_seen: Dictionary = {false: [], true: []}

func note_deck_order(side_opp: bool) -> void:
	_deck_seen[side_opp] = (main.opponent_deck if side_opp else main.player_deck).duplicate()


## Milling / drawing the top N never counts; a search does.
func _pulled_from_inside(card: card_object, side_opp: bool) -> bool:
	var seen: Array = _deck_seen.get(side_opp, [])
	var idx: int = seen.find(card)
	if idx <= 0:
		return false
	var deck: Array = main.opponent_deck if side_opp else main.player_deck
	for i in idx:
		if seen[i] in deck:
			return true
	return false


##   - the deck splits open when the card is pulled from inside it (a search), not when it comes off the top;
##   - a card leaving a HIDDEN zone (deck, Prize) that the player gets to see (`tex` is its face) starts as the
##     owner's sleeve and turns over as it moves.
## fly_card calls it for every flight; Main's draw / Prize paths and the direct deck-search flights call it too.
func mark_pile_pull(card: card_object, from_zone: String, side_from: bool, to_zone: String, to_opp: bool, tex: Texture2D) -> void:
	if card == null or not (from_zone in ["deck", "prize"]):
		return
	var back: Texture2D = main.opponent_card_back_texture if side_from else main.card_back_texture
	if from_zone == "deck" and _pulled_from_inside(card, side_from):
		main.flight_deck_split = main.opponent_deck_icon if side_from else main.player_deck_icon
	if tex != null and tex != back and tex != main.opponent_card_back_texture and tex != main.card_back_texture:
		main.flight_reveal_back = back


## Call it BEFORE the card leaves its array (`from_rect` for a hand card: capture_rect).
func fly_onto_pokemon(card: card_object, from_zone: String, side_opp: bool, target: card_object, from_rect: Dictionary = {}) -> void:
	if card == null or target == null or main._should_bail():
		return
	var src := _zone_rect(card, from_zone, side_opp, from_rect, true)
	var loc: Dictionary = main.get_pokemon_screen_location(target)
	if loc.is_empty():
		return
	var to_node: Control = main.opponent_active_container if side_opp else main.player_active_container
	var tex: Texture2D = main.get_card_texture(card)
	mark_pile_pull(card, from_zone, side_opp, "play", side_opp, tex)
	main.flight_land_style = "slam"
	var r_from: Dictionary = src["rect"]
	await main.animate_card_a_to_b(src["node"] if src["node"] != null else to_node, to_node, FLY_SPEED, tex,
		r_from.get("size", main.card_scales[10]), loc["size"], loc["position"], false,
		r_from.get("position", main._ANIM_POS_SENTINEL))


## Call it BEFORE the arrays change: every rect is measured now, then the flights queue (Main serialises them), so
## it is safe to call without await from a synchronous function.
func fly_pokemon_leaving(pokemon: card_object, to_zone: String, side_opp: bool, with_attached: bool = true, side_to: int = -1) -> void:
	if pokemon == null:
		return
	var jobs: Array = []
	if with_attached:
		for c in pokemon.attached_energies + pokemon.attached_cards + pokemon.attached_pre_evolutions:
			if c is card_object and c != pokemon:
				jobs.append([c, "attached", capture_rect(c, "attached", side_opp)])
	jobs.append([pokemon, "play", capture_rect(pokemon, "play", side_opp)])
	for j in jobs:
		await fly_card(j[0], j[1], to_zone, side_opp, side_to, j[2])


## Step 1 - BEFORE the arrays change: jobs = lift_cards(cards, from_zone, side) measures where each card is (a hand
## card's slot is lifted so it is not drawn twice).
func lift_cards(cards: Array, from_zone: String, side_opp: bool) -> Array:
	var jobs: Array = []
	for c in cards:
		if c is card_object:
			jobs.append([c, from_zone, capture_rect(c, from_zone, side_opp)])
	return jobs


func fly_lifted(jobs: Array, to_zone: String, side_opp: bool, side_to: int = -1) -> void:
	if jobs.is_empty() or main._should_bail():
		return
	var spd: float = FLY_SPEED * main.draw_animation_speed_multiplier(jobs.size())
	for i in jobs.size():
		var j: Array = jobs[i]
		if i < jobs.size() - 1:
			fly_card(j[0], j[1], to_zone, side_opp, side_to, j[2], spd)
		else:
			await fly_card(j[0], j[1], to_zone, side_opp, side_to, j[2], spd)


func capture_rect_any(card: card_object) -> Dictionary:
	if card in main.player_hand:
		return capture_rect(card, "hand", false)
	if card in main.opponent_hand:
		return capture_rect(card, "hand", true)
	return {}


## The side is the holder's; from_side >= 0 when the card came from the OTHER player's pile.
func fly_attach(card: card_object, from_zone: String, from_rect: Dictionary = {}, from_side: int = -1) -> void:
	var holder: card_object = _holder_of(card)
	if holder == null:
		return
	var side: bool = holder in get_all_pokemon_in_play(true)
	var fs: bool = side if from_side < 0 else bool(from_side)
	await fly_card(card, from_zone, "attached", fs, int(side), from_rect)


## Shuffles the deck, refreshes the hand and the deck icon.
func shuffle_hand_into_deck(side_opp: bool) -> int:
	var hand: Array = main.opponent_hand if side_opp else main.player_hand
	var deck: Array = main.opponent_deck if side_opp else main.player_deck
	var n: int = hand.size()
	if n == 0:
		return 0
	var jobs := lift_cards(hand, "hand", side_opp)
	for c in hand.duplicate():
		c.current_location = "deck"
		deck.append(c)
	hand.clear()
	deck.shuffle()
	main.refresh_hand_display(side_opp)
	await fly_lifted(jobs, "deck", side_opp)
	main.update_deck_icon(side_opp)
	return n


## Where `card` is on screen right now in `zone` - call BEFORE it leaves a hand / play / attached zone and pass the
## result to fly_card as from_rect. {} for piles (fly_card uses the pile icon).
func capture_rect(card: card_object, zone: String, side_opp: bool) -> Dictionary:
	if card == null:
		return {}
	if zone == "hand":
		# Lifted: its slot goes transparent (keeping its width) so it is not drawn in the hand AND in the air.
		var hand: Array = main.opponent_hand if side_opp else main.player_hand
		return main.lift_card_from_hand(card, side_opp) if card in hand else {}
	if zone in ["play", "attached"]:
		var r: Dictionary = main._card_rect_now(card)
		if r.is_empty():
			# An attached card that is not drawn (a Benched Pokemon's Energy, a Tool) leaves from its holder.
			var who: card_object = card if zone == "play" else _holder_of(card)
			if who != null:
				r = main._card_rect_now(who)
				if r.is_empty():
					var loc: Dictionary = main.get_pokemon_screen_location(who)
					if not loc.is_empty():
						r = {"position": loc["position"], "size": loc["size"]}
		return r
	return {}


## The Pokemon in play that holds `card` (Energy, Tool, pre-evolution...), or null.
func _holder_of(card: card_object) -> card_object:
	for side in [false, true]:
		for p in get_all_pokemon_in_play(side):
			if card in p.attached_energies or card in p.attached_cards or card in p.attached_pre_evolutions:
				return p
	return null


func _zone_hidden(zone: String, side_opp: bool) -> bool:
	if zone in ["deck", "prize"]:
		return true
	return zone == "hand" and side_opp and main.hide_hidden_cards


## {node, rect} for a zone: the pile icon / container to fly from or to, and the card-sized rect on it.
func _zone_rect(card: card_object, zone: String, side_opp: bool, given: Dictionary, is_source: bool) -> Dictionary:
	var node: Control = null
	var rect: Dictionary = given
	match zone:
		"deck":
			node = main.opponent_deck_icon if side_opp else main.player_deck_icon
		"discard", "lost":
			node = main.opponent_discard_icon if side_opp else main.player_discard_icon
		"prize":
			node = main.opponent_prize_container if side_opp else main.player_prize_container
		"stadium":
			node = main.get_node_or_null("CARD_COLLECTIONS/stadium_card")
		"hand":
			node = main.opponent_hand_container if side_opp else main.player_hand_container
			if rect.is_empty() and is_source:
				rect = capture_rect(card, "hand", side_opp)
		"aside":
			# Tickling Machine's set-aside hand has no place on the board: just off the screen edge beyond the hand.
			node = main.opponent_hand_container if side_opp else main.player_hand_container
			if rect.is_empty() and node != null:
				var sz: Vector2 = main.card_scales[10]
				var y: float = -sz.y - 40.0 if side_opp else main.get_viewport().get_visible_rect().size.y + 40.0
				rect = {"position": Vector2(node.global_position.x + node.size.x * 0.5 - sz.x * 0.5, y), "size": sz}
		"play", "attached":
			node = main.opponent_active_container if side_opp else main.player_active_container
			if rect.is_empty() and not is_source and zone == "play":
				# Landing: the slot the Pokemon now belongs to (the arrays already say where), not where it is drawn.
				var loc: Dictionary = main.get_pokemon_screen_location(card)
				if not loc.is_empty():
					rect = {"position": loc["position"], "size": loc["size"]}
			if rect.is_empty():
				rect = capture_rect(card, zone, side_opp)
	if rect.is_empty() and node != null:
		rect = main.landing_rect_node(node)
	return {"node": node, "rect": rect}

# ── Drawing ───────────────────────────────────────────────────────────────────────────────

# Draw N cards from deck to hand one at a time, updating the hand display after each card.
func draw_n(is_opponent: bool, count: int) -> void:
	var speed_multiplier = main.draw_animation_speed_multiplier(count)
	var deck: Array = main.opponent_deck if is_opponent else main.player_deck
	for i in range(count):
		if deck.is_empty():
			break
		await main.draw_card_from_deck(is_opponent, speed_multiplier)
		if main._should_bail(): return
		main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)

# ── Discard ───────────────────────────────────────────────────────────────────────────────

# The data moves synchronously before the first await, so a caller that can't await (a sync helper)
# may fire it and carry on - the flights queue behind each other.
func discard_energy_animated(energy: card_object, is_owner_opp: bool) -> void:
	var holder: card_object = null
	for p in get_all_pokemon_in_play(is_owner_opp):
		if energy in p.attached_energies:
			holder = p
			break
	if holder == null and energy in (main.opponent_discard_pile if is_owner_opp else main.player_discard_pile):
		return
	var fly_rect: Dictionary = capture_rect(energy, "attached", is_owner_opp)
	discard_energy_from_pokemon(energy, is_owner_opp, false, false)   # flies below
	if holder != null:
		main.display_active_pokemon_energies(is_owner_opp)
		if holder.current_location == "bench":
			main.display_pokemon(is_owner_opp)
	if energy.current_location != "discard":
		return
	await fly_card(energy, "attached", "discard", is_owner_opp, -1, fly_rect, ENERGY_DISCARD_FLIGHT)
	main.update_discard_pile_display(is_owner_opp)

const ENERGY_DISCARD_FLIGHT := 0.2


# Routes an energy card removed from a Pokemon to the correct pile: Recycle Energy and
# Ecogym (non-Colorless) return to owner's hand; others go to discard.
func discard_energy_from_pokemon(energy: card_object, is_owner_opp: bool, is_ko_discard: bool = false, fly: bool = true) -> void:
	# Measured now, while it is still attached; the flight queues, so synchronous callers stay synchronous.
	var fly_rect: Dictionary = capture_rect(energy, "attached", is_owner_opp) if (fly and not is_ko_discard) else {}
	var do_fly: bool = fly and not is_ko_discard
	# Detach it here.
	var was_attached := false
	for side in [false, true]:
		for p in get_all_pokemon_in_play(side):
			if energy in p.attached_energies:
				if not is_ko_discard and main.powers_and_bodies.keep_protects_energy(p):
					return
				p.attached_energies.erase(energy)
				was_attached = true
	# Never discard a card twice.
	var owner_discard: Array = main.opponent_discard_pile if is_owner_opp else main.player_discard_pile
	if not was_attached and energy in owner_discard:
		return
	var card_name = energy.metadata.get("name", "")
	if card_name == "Recycle Energy":
		var hand = main.opponent_hand if is_owner_opp else main.player_hand
		energy.current_location = "hand"
		if not hand.has(energy):
			hand.append(energy)
		main.refresh_hand_display(is_owner_opp)
		if do_fly:
			fly_card(energy, "attached", "hand", is_owner_opp, -1, fly_rect)
		return
	# MATCH EFFECT: attack_energy_to_hand
	if not is_ko_discard and main.attack_effects.is_attack_in_progress() \
			and main.attack_effects.current_attacker_is_opponent == is_owner_opp \
			and main.match_effects.attack_energy_returns(main.attack_effects.current_attacker, is_owner_opp):
		var own_hand = main.opponent_hand if is_owner_opp else main.player_hand
		energy.current_location = "hand"
		if not own_hand.has(energy):
			own_hand.append(energy)
		main.refresh_hand_display(is_owner_opp)
		if do_fly:
			fly_card(energy, "attached", "hand", is_owner_opp, -1, fly_rect)
		return
	# Ecogym (neo1-84): non-Colorless energies discarded by attack/power/trainer return to owner's hand
	if not is_ko_discard and main.is_stadium_in_play(StadiumIds.ECOGYM):
		var provided = main.get_energy_provided_by_card(energy)
		var is_colorless = provided.is_empty() or (provided.size() == 1 and provided[0] == "Colorless")
		if not is_colorless:
			var hand = main.opponent_hand if is_owner_opp else main.player_hand
			energy.current_location = "hand"
			if not hand.has(energy):
				hand.append(energy)
			main.refresh_hand_display(is_owner_opp)
			if do_fly:
				fly_card(energy, "attached", "hand", is_owner_opp, -1, fly_rect)
			return
	var discard = main.opponent_discard_pile if is_owner_opp else main.player_discard_pile
	energy.current_location = "discard"
	discard.append(energy)
	if do_fly:
		fly_card(energy, "attached", "discard", is_owner_opp, -1, fly_rect)

##
## Once a card leaves play it forgets everything that happened to it - damage, Special Conditions, PlusPower/Defender,
## "until your next turn" effects, a changed type/Weakness/Resistance.
func release_special_forms(pokemon: card_object, is_opponent: bool, dest: String) -> void:
	if pokemon == null:
		return
	main.powers_and_bodies.revert_ditto_if_needed(pokemon)
	var form: card_object = pokemon.shapeshift_form_card
	if form == null:
		return
	main.powers_and_bodies._shapeshift_restore(pokemon)
	pokemon.shapeshift_form_card = null
	pokemon.shapeshift_form_uid = ""
	pokemon.shapeshift_form_metadata = {}
	var pile: Array
	match dest:
		"hand": pile = main.opponent_hand if is_opponent else main.player_hand
		"deck": pile = main.opponent_deck if is_opponent else main.player_deck
		_:
			pile = main.opponent_discard_pile if is_opponent else main.player_discard_pile
			dest = "discard"
	form.current_location = dest
	form.current_hp = form.get_max_hp()
	if form not in pile:
		pile.append(form)
	fly_card(form, "attached", dest, is_opponent, -1, {})


func reset_returned_pokemon(card: card_object, is_opponent: bool) -> void:
	main.clear_all_statuses(card, is_opponent)
	card.has_char_counter = false
	card.pluspower_count = 0
	card.defender_count = 0
	card.defender_turns_remaining = -1
	card.disabled_attacks.clear()
	card.active_effects.clear()
	card.temporary_type = ""
	card.temporary_weakness = ""
	card.temporary_resistance = ""
	card.max_hp_override = 0
	card.current_hp = card.get_max_hp()

# Move a single card to the given side's discard pile.
func send_to_discard(card: card_object, is_opponent: bool, animate: bool = false, anim_from: Control = null, fly: bool = true) -> void:
	# The move is now complete here.
	var hand: Array = main.opponent_hand if is_opponent else main.player_hand
	var in_hand: bool = card in hand
	# It now flies from wherever the card is (its zone, else what current_location still says); fly = false only for
	# a caller that has already flown it. Measured here, flown AFTER the data has moved (two callers don't await
	# this, so the move must not wait on the flight).
	var fly_zone := ""
	var fly_rect: Dictionary = {}
	if not animate and fly and card != null:
		var zone := ""
		var deck: Array = main.opponent_deck if is_opponent else main.player_deck
		if in_hand: zone = "hand"
		elif card in deck: zone = "deck"
		elif _holder_of(card) != null: zone = "attached"
		elif card in get_all_pokemon_in_play(is_opponent): zone = "play"
		else:
			match str(card.current_location):
				"deck": zone = "deck"
				"hand": zone = "hand"
				"attached": zone = "attached"
				"active", "bench": zone = "play"
		if zone != "":
			fly_zone = zone
			fly_rect = capture_rect(card, zone, is_opponent)
	if animate:
		var discard_node = main.opponent_discard_icon if is_opponent else main.player_discard_icon
		var tex = main.get_card_texture(card)
		if anim_from == null and in_hand:
			# FLIGHTS: a hand card leaves from its own (computed) slot — right even while the hand is hidden.
			var hd_from: Dictionary = main.lift_card_from_hand(card, is_opponent)
			hand.erase(card)
			main.refresh_hand_display(is_opponent)
			await main.animate_card_out_of_hand(card, is_opponent, hd_from, discard_node, 0.2, tex)
		else:
			var from_node = anim_from if anim_from != null else main.find_card_ui_for_object(card)
			if from_node == null:
				from_node = main.opponent_active_container if is_opponent else main.player_active_container
			await main.animate_card_a_to_b(from_node, discard_node, 0.2, tex, main.card_scales[10])
		if main._should_bail(): return
	if hand.has(card):
		hand.erase(card)
		main.refresh_hand_display(is_opponent)
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	if not discard.has(card):
		discard.append(card)
	card.current_location = "discard"
	if card.metadata.get("supertype", "") == "Pokémon" and card.current_hp != card.get_max_hp():
		card.current_hp = card.get_max_hp()
	if fly_zone != "":
		await fly_card(card, fly_zone, "discard", is_opponent, -1, fly_rect)
		if main._should_bail(): return
	main.update_discard_pile_display(is_opponent)


# Discard all energies and pre-evolutions attached to a pokemon.
func discard_all_attachments(pokemon: card_object, is_opponent: bool) -> void:
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var da_jobs: Array = lift_cards(pokemon.attached_pre_evolutions + pokemon.attached_cards, "attached", is_opponent)
	for card in pokemon.attached_energies.duplicate():
		discard_energy_from_pokemon(card, is_opponent)
	pokemon.attached_energies.clear()
	for card in pokemon.attached_pre_evolutions.duplicate():
		card.current_location = "discard"
		card.current_hp = card.get_max_hp()
		discard.append(card)
	release_special_forms(pokemon, is_opponent, "discard")
	pokemon.attached_pre_evolutions.clear()
	for card in pokemon.attached_cards.duplicate():
		card.current_location = "discard"
		discard.append(card)
	pokemon.attached_cards.clear()
	fly_lifted(da_jobs, "discard", is_opponent)
	main.update_discard_pile_display(is_opponent)
	main.display_active_pokemon_energies(is_opponent)

# Every attachment flies to the discard pile ONE AT A TIME, with the whole board refreshed after each
# one, so the Pokemon is visibly stripped before it leaves play.
#
# Tools/attached Trainers and pre-evolution cards are then animated the same way.
func discard_all_attachments_animated(pokemon: card_object, is_opponent: bool) -> void:
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var discard_node = main.opponent_discard_icon if is_opponent else main.player_discard_icon
	release_special_forms(pokemon, is_opponent, "discard")

	if pokemon.attached_energies.size() > 0:
		await main.animate_energies_to_discard(pokemon.attached_energies.duplicate(), pokemon, is_opponent)
		if main._should_bail(): return
		pokemon.attached_energies.clear()
		main.display_pokemon(is_opponent)

	# Tools/attached Trainers first (they sit on top of the stack), then the pre-evolution cards.
	for group in [pokemon.attached_cards, pokemon.attached_pre_evolutions]:
		for card in group.duplicate():
			# Re-resolve the source node each time — the board is rebuilt between cards.
			var from_node = main.find_card_ui_for_object(pokemon)
			group.erase(card)
			card.current_location = "discard"
			discard.append(card)
			if from_node != null:
				await main.animate_card_a_to_b(from_node, discard_node, 0.2, main.get_card_texture(card), main.card_scales[10])
				if main._should_bail(): return
			main.update_discard_pile_display(is_opponent)
			main.display_pokemon(is_opponent)
			main.display_active_pokemon_energies(is_opponent)
			await main.get_tree().create_timer(GameState.match_time(0.2)).timeout

	main.update_discard_pile_display(is_opponent)
	main.display_active_pokemon_energies(is_opponent)

# ── Hand Discard (multi-select) ───────────────────────────────────────────────────────────

# CPU or player discards N cards from their hand.
func discard_from_hand(is_opponent: bool, count: int, exclude_card: card_object = null) -> Array:
	var hand   = main.opponent_hand if is_opponent else main.player_hand
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile

	if is_opponent:
		var to_remove = main.trainer_effects.cpu_get_discard_priority(hand, count, exclude_card)
		for card in to_remove:
			var dr: Dictionary = capture_rect(card, "hand", true)
			hand.erase(card)
			card.current_location = "discard"
			discard.append(card)
			await fly_card(card, "hand", "discard", true, -1, dr)
			if main._should_bail(): return to_remove
		main.refresh_hand_display(true)
		main.update_discard_pile_display(true)
		return to_remove

	# Player multi-select
	var selectable = hand.filter(func(c): return c != exclude_card)
	if selectable.is_empty():
		return []

	var discarded = await prompt_select_cards(selectable, count, count,
		"DISCARD " + str(count) + " CARD(S)", "", "DISCARD")
	if main._should_bail(): return []
	for card in discarded:
		var dr: Dictionary = capture_rect(card, "hand", false)
		hand.erase(card)
		card.current_location = "discard"
		discard.append(card)
		await fly_card(card, "hand", "discard", false, -1, dr)
		if main._should_bail(): return discarded
	main.refresh_hand_display(false)
	main.update_discard_pile_display(false)
	return discarded

# ── Deck Search (multi-select) ────────────────────────────────────────────────────────────

# Let the active side search their deck for up to `count` cards matching filter_fn, then move
# them to hand.
func peek_top_n(is_opponent_deck: bool, n: int) -> Array:
	var deck = main.opponent_deck if is_opponent_deck else main.player_deck
	var count = min(n, deck.size())
	var top_cards: Array = []
	for i in range(count):
		top_cards.append(deck[i])
	return top_cards

func search_deck_to_hand(is_opponent: bool, filter_fn: Callable, prompt: String, count: int = 1) -> Array:
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var hand = main.opponent_hand if is_opponent else main.player_hand

	var candidates = deck.filter(filter_fn)
	if candidates.is_empty():
		return []

	var chosen: Array = []

	if is_opponent:
		# It now takes the N cards it values most (cpu_rank_keep_value: Energy its attackers need, Evolutions
		# whose base is in play, Basics while the Bench has room...).
		candidates.sort_custom(func(x, y): return main.cpu_ai.cpu_rank_keep_value(x) > main.cpu_ai.cpu_rank_keep_value(y))
		for i in range(min(count, candidates.size())):
			chosen.append(candidates[i])
	else:
		var need_text = "Select up to " + str(count) + " card(s)" if count > 1 else "Select a card"
		chosen = await prompt_select_cards(candidates, 0, count, prompt.to_upper(), need_text, "TAKE CARD", false, true)
		if main._should_bail(): return []

	for card in chosen:
		deck.erase(card)
		card.current_location = "hand"
		hand.append(card)
		await fly_card(card, "deck", "hand", is_opponent)
		if main._should_bail(): return chosen
	await reveal_searched_cards(chosen, is_opponent)
	if main._should_bail(): return chosen
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	return chosen


##
## Set by Trainer_Effects.resolve_standard_trainer (restored afterwards, so a
## Trainer played from inside an attack hands the attack's text back) and by
## Attack_Effects.dispatch_attack; cleared at the start of the CPU's turn so last
## turn's attack can never decide a reveal.
var reveal_context_text: String = ""

static func text_says_show(text: String) -> bool:
	var t := text.to_lower()
	return ("show" in t or "reveal" in t) and "opponent" in t


## Reveals them only when the resolving card's text says to; the player's own
## picks and hidden searches pass straight through. Powers do not pass through a
## dispatcher that records their text, so a Power passes its own text in
## (ability_text) and that wins over the context.
func reveal_searched_cards(cards: Array, is_opponent: bool, text_override: String = "") -> void:
	if not is_opponent or cards.is_empty():
		return
	var text: String = text_override if text_override != "" else reveal_context_text
	if not text_says_show(text):
		return
	await cpu_reveal_added_to_hand(cards)


func ability_text(card: card_object) -> String:
	if card == null:
		return ""
	var parts: PackedStringArray = []
	for ab in card.metadata.get("abilities", []):
		if ab is Dictionary:
			parts.append(String(ab.get("text", "")))
	return " ".join(parts)


##
## Each one now goes up full-screen like a played Trainer, with the message, then
## flies from that showcase into its slot in the CPU's hand.
func cpu_reveal_added_to_hand(cards: Array) -> void:
	for card in cards:
		if card == null:
			continue
		await main.trainer_effects.show_card_with_message(card,
				"Opponent added " + card.metadata.get("name", "") + " to their hand!")
		if main._should_bail(): return
		# FLIGHTS: from the showcase card into its real slot in the hand
		await main.animate_card_into_hand(card, true, main.opponent_deck_icon,
				main.showcase_card_rect(), 0.3, main.get_card_texture(card))
		if main._should_bail(): return

# ── Recover to Hand ───────────────────────────────────────────────────────────────────────

# Move a card from the discard pile back to hand with display refresh.
func recover_to_hand(card: card_object, is_opponent: bool, animate: bool = true) -> void:
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var hand    = main.opponent_hand if is_opponent else main.player_hand
	if card in discard and main.powers_and_bodies.allergic_pollen_blocks_discard():
		await main.show_message("ALLERGIC POLLEN! CARDS IN THE DISCARD PILE CAN'T BE AFFECTED!")
		return
	var from_zone: String = "discard" if card in discard else _zone_from_location(card.current_location)
	if from_zone == "" or from_zone == "hand":
		from_zone = "discard"
	discard.erase(card)
	card.current_location = "hand"
	hand.append(card)
	if animate:
		main.update_discard_pile_display(is_opponent)
		# FLIGHTS: lands on the card's real slot in the hand (not the hand box's left edge)
		await fly_card(card, from_zone, "hand", is_opponent)
		if main._should_bail(): return
	main.refresh_hand_display(is_opponent)
	main.update_discard_pile_display(is_opponent)

## For Energy Absorption and any other "attach Energy from your discard pile" effect.
func attach_energy_from_discard_animated(energy: card_object, target: card_object, is_opponent: bool) -> void:
	await attach_energy_from_pile_animated(energy, target, is_opponent, false)


## While the card is pulled out the deck glows in the Energy's type colour (yellow for Lightning), so
## the eye goes to the deck and follows the card to its slot.
const DECK_GLOW_IN := 0.18
const DECK_GLOW_OUT := 0.3
const DECK_GLOW_STRENGTH := 0.75

func attach_energy_from_deck_animated(energy: card_object, target: card_object, is_opponent: bool) -> void:
	await attach_energy_from_pile_animated(energy, target, is_opponent, true)


func attach_energy_from_pile_animated(energy: card_object, target: card_object, is_opponent: bool, from_deck: bool) -> void:
	var pile: Array
	var icon: Control
	if from_deck:
		pile = main.opponent_deck if is_opponent else main.player_deck
		icon = main.opponent_deck_icon if is_opponent else main.player_deck_icon
	else:
		pile = main.opponent_discard_pile if is_opponent else main.player_discard_pile
		icon = main.opponent_discard_icon if is_opponent else main.player_discard_icon
	var tex = main.get_card_texture(energy)
	var glow_from: Color = icon.modulate
	if from_deck:
		var types: Array = main.get_energy_provided_by_card(energy)
		var col: Color = UITheme.ENERGY_COLOUR.get(types[0] if not types.is_empty() else "Colorless", Color.WHITE)
		var tw_in := icon.create_tween()
		tw_in.tween_property(icon, "modulate", glow_from.lerp(col.lightened(0.25), DECK_GLOW_STRENGTH), GameState.scaled_duration(DECK_GLOW_IN, GameState.card_match_animation_speed))
		await tw_in.finished
	pile.erase(energy)
	energy.current_location = "attached"
	target.attached_energies.append(energy)
	if from_deck:
		main.update_deck_icon(is_opponent)
	else:
		main.update_discard_pile_display(is_opponent)
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if target == active:
		var energy_node = main.opponent_energy_container if is_opponent else main.player_energy_container
		var slot_rect: Dictionary = main.measure_and_hide_new_active_energy_slot(is_opponent)
		await main.animate_card_a_to_b(icon, energy_node, 0.3, tex, main.PILE_SIZE,
			slot_rect.get("size", main.ATTACH_CARD_SIZE), slot_rect.get("position", main._ANIM_POS_SENTINEL), true)
	else:
		var bench_node = main.opponent_bench_container if is_opponent else main.player_bench_container
		var loc: Dictionary = main.get_pokemon_screen_location(target)
		await main.animate_card_a_to_b(icon, bench_node, 0.3, tex, main.PILE_SIZE,
			loc.get("size", main.BENCH_CARD), loc.get("position", main._ANIM_POS_SENTINEL), true)
	if from_deck and is_instance_valid(icon):
		var tw_out := icon.create_tween()
		tw_out.tween_property(icon, "modulate", glow_from, GameState.scaled_duration(DECK_GLOW_OUT, GameState.card_match_animation_speed))
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)

# ── Healing ───────────────────────────────────────────────────────────────────────────────

const HEAL_BLOCK_STEP := 0.25

# Heal `amount` HP from a pokemon (clamped to max HP).
func heal_pokemon(pokemon: card_object, amount: int, is_opponent: bool) -> void:
	if amount <= 0:
		return
	# MATCH EFFECTS: no_healing zeroes the heal; healing_multiplier scales it
	amount = main.match_effects.modify_heal_amount(amount, is_opponent)
	if amount <= 0:
		main.show_floating_label("HEALING BLOCKED", Vector2(530 if !is_opponent else 1030, 300), Color.RED, true)
		return
	var max_hp = pokemon.get_max_hp()
	var actual_heal = min(amount, max_hp - pokemon.current_hp)
	if actual_heal <= 0:
		return

	SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
	if main.attack_vfx != null:
		main.attack_vfx.play_heal(pokemon)

	if not main.get_pokemon_screen_location(pokemon).is_empty():
		main.float_label_over(pokemon, "+" + str(actual_heal) + " HP", Color.GREEN, is_opponent)

	# Animate HP blocks restoring one counter at a time.
	var circles_to_restore = actual_heal / 10
	var hp_before = pokemon.current_hp
	for i in range(circles_to_restore):
		var partial_hp = hp_before + ((i + 1) * 10)
		pokemon.current_hp = min(partial_hp, hp_before + actual_heal)
		main.note_hp_feedback(pokemon)
		main.refresh_pokemon_hp_display(pokemon, is_opponent)
		await main.get_tree().create_timer(GameState.match_time(HEAL_BLOCK_STEP)).timeout
		if main._should_bail(): return
	pokemon.current_hp = min(hp_before + actual_heal, max_hp)
	main.note_hp_feedback(pokemon)
	main.refresh_pokemon_hp_display(pokemon, is_opponent)

# ── Status Conditions ─────────────────────────────────────────────────────────────────────

func status_would_be_blocked(pokemon: card_object, status: String, is_opponent: bool) -> bool:
	# MATCH EFFECT: no_status_effects — special conditions cannot be applied
	if main.match_effects.status_blocked(is_opponent, pokemon) and status != "":
		return true
	# NEO4 Flash Touch (Light Ledian): immune to special conditions while Active
	if pokemon != null and pokemon.neo4_immune_to_status and status != "":
		return true
	if pokemon != null and status != "":
		if pokemon.has_effect("status_immune"):
			return true
		var ae = main.attack_effects
		if ae != null and ae.is_attack_in_progress() and pokemon != ae.current_attacker \
				and pokemon.is_owner_opp(main) != ae.current_attacker_is_opponent and ae.is_protected_from_effects(pokemon):
			return true
	# Both were only checked in Main.apply_status_effect, so every effect that goes through THIS function
	# (Strange Powder, Long-Distance Hypnosis, Pollen Stench, Sleep!, Petal Whirlwind...) ignored them.
	if pokemon != null and status != "" and pokemon.is_bench_token:
		return true
	if pokemon != null and status in ["Asleep", "Confused", "Paralyzed", "Poisoned", "Toxic"] and pokemon.has_ability("Thick Skinned"):
		if not pokemon.is_status_blocked() and not main.powers_and_bodies.is_power_blocked(pokemon):
			return true
	# EX16 Sidney's Stadium (ex16-82): each player's Darkness Pokemon can't be Asleep, Confused, or Paralyzed.
	if pokemon != null and status in ["Asleep", "Confused", "Paralyzed"] and main.is_stadium_in_play(StadiumIds.SIDNEYS_STADIUM):
		if "Darkness" in pokemon.get_effective_types():
			return true
	# ECARD2 Poison Resistance (Scizor): can't be Poisoned (Toxic counts as Poisoned here too)
	if pokemon != null and (status == "Poisoned" or status == "Toxic") and not main.powers_and_bodies.is_power_blocked(pokemon):
		if pokemon.has_ability("Poison Resistance"):
			return true
	# ECARD3 Immunity (Machamp): prevents all Special Conditions from opponent's attacks
	if pokemon != null and status != "" and not main.powers_and_bodies.is_power_blocked(pokemon):
		if pokemon.has_ability("Immunity"):
			return true
	# EX1 Protective Dust (Dustox): card text prevents ALL non-damage attack effects, simplified
	# here to blocking Special Condition application — the same scope as Immunity/Poison
	# Resistance above, which this codebase already treats as the standard depth for this class
	# of "prevent effects from attacks" ability.
	if pokemon != null and status != "" and not main.powers_and_bodies.is_power_blocked(pokemon):
		if pokemon.has_ability("Protective Dust"):
			return true
	# EX3 Thick Skin (Roselia ex3-9): can't be affected by any Special Conditions
	if pokemon != null and status != "" and not main.powers_and_bodies.is_power_blocked(pokemon):
		if pokemon.has_ability("Thick Skin"):
			return true
	# EX5 Crystal Body (Regice ex ex5-97): prevents all effects of attacks except damage.
	if pokemon != null and status != "" and main.powers_and_bodies.has_ex5_crystal_body(pokemon):
		return true
	# EX7 immunity bodies: Insomnia (no Asleep), Dark and Clear / Darkness Veil (all, while Darkness
	# attached), Holy Shield (effects from a "Dark"-named attacker).
	if pokemon != null and status != "" and main.powers_and_bodies.ex7_blocks_status(pokemon, status):
		return true
	# EX8 immunity bodies: Self-control (no Paralysis), Carefree (no Confusion), Dragon Aura (all
	# non-damage effects while basic Fire + basic Lightning are attached).
	if pokemon != null and status != "" and main.powers_and_bodies.ex8_blocks_status(pokemon, status):
		return true
	# EX9 immunity bodies: Magma Armor (no Asleep/Paralysis), Green Essence (your Active with Grass
	# Energy can't get any Special Condition while a Sceptile with Green Essence is in play).
	if pokemon != null and status != "" and main.powers_and_bodies.ex9_blocks_status(pokemon, status):
		return true
	# EX11 Holon Energy immunity: Holon Energy GL + basic Grass ("can't be affected by any Special
	# Conditions"), or Holon Energy WP + basic Water ("prevent all effects, excluding damage, done by
	# your opponent" — modeled here as blocking Special Conditions, the same scope as Crystal Body above).
	if pokemon != null and status != "" and main.special_energy_effects.ex11_holon_status_immune(pokemon):
		return true
	# EX13 Clear Body (Regice/Regirock/Registeel): can't be affected by any Special Conditions.
	if pokemon != null and status != "" and main.powers_and_bodies.ex13_blocks_status(pokemon, status):
		return true
	# POP Reactive Barrier (Mew pop4-4): while React Energy is attached, prevent Special Conditions
	# from opponent attacks — the "prevent all effects, excluding damage" class (same scope as Crystal Body).
	if pokemon != null and status != "" and main.powers_and_bodies.pop_blocks_status(pokemon):
		return true
	return false


# Apply a named status condition to a pokemon and refresh its status icons.
func apply_status(pokemon: card_object, status: String, is_opponent: bool) -> void:
	if status_would_be_blocked(pokemon, status, is_opponent):
		return
	match status:
		"Poisoned":
			pokemon.is_poisoned = true
			pokemon.poison_damage = 10
		"Toxic":
			pokemon.is_poisoned = true
			pokemon.poison_damage = 20
		"Burned":
			pokemon.is_burned = true
		"Asleep", "Confused", "Paralyzed":
			pokemon.special_condition = status
		"Blind":
			pokemon.is_blind = true
	main.update_status_icons(pokemon, is_opponent)
	if main.attack_effects != null and status in ["Poisoned", "Toxic", "Burned", "Asleep", "Confused", "Paralyzed"]:
		main.attack_effects.note_attack_status(pokemon, "Poisoned" if status == "Toxic" else status)
	# ECARD3 Mirror Coat (Wobbuffet): if Wobbuffet becomes Poisoned or Burned, mirror that same
	# status onto the opposing Active Pokemon (approximated as "the Defending Pokemon" since this
	# function is only ever called with an attack/effect already in progress).
	if pokemon != null and (status == "Poisoned" or status == "Burned") and not main.powers_and_bodies.is_power_blocked(pokemon) and not main.powers_and_bodies.ex8_space_center_ignores_body(pokemon):
		if pokemon.has_ability("Mirror Coat"):
			var opposing_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
			if opposing_active != null and opposing_active != pokemon:
				var already_has = opposing_active.is_poisoned if status == "Poisoned" else opposing_active.is_burned
				if not already_has:
					apply_status(opposing_active, status, not is_opponent)

# Remove all status conditions from a pokemon and refresh its icons.
func clear_statuses(pokemon: card_object, is_opponent: bool) -> void:
	main.clear_all_statuses(pokemon, is_opponent)

# ── Energy Removal ────────────────────────────────────────────────────────────────────────

# Remove one energy card from `target` pokemon's attached energies and send it to discard.
func energy_removal_blocked(target: card_object, target_owner_is_opponent: bool, remover_is_opponent: bool) -> bool:
	if target == null or target_owner_is_opponent == remover_is_opponent:
		return false
	if not main.attack_effects.is_attack_in_progress() and not main.powers_and_bodies.neo3_power_resolving and main.powers_and_bodies.legendary_body_shields(target):
		main.show_floating_label("LEGENDARY BODY", main.get_pokemon_screen_location(target).get("position", Vector2(800, 300)), Color.BLUE, true)
		return true
	if not target.gym2_brocks_protection_attached:
		return false
	main.show_floating_label("BROCK'S PROTECTION", main.get_pokemon_screen_location(target).get("position", Vector2(800, 300)), Color.BLUE, true)
	return true

func remove_one_energy(target: card_object, target_owner_is_opponent: bool,
		picker_is_opponent: bool, forced_card: card_object = null, cancelable: bool = false) -> card_object:
	if target.attached_energies.is_empty():
		return null
	if energy_removal_blocked(target, target_owner_is_opponent, picker_is_opponent):
		return null

	var chosen: card_object = null

	if forced_card != null:
		chosen = forced_card
	elif picker_is_opponent:
		#
		# Which way to lean depends on WHOSE Pokemon this is. Stripping the player's
		# Energy wants their MOST valuable one (special Energy, or a type their
		# attacks rely on); paying a cost off its own Pokemon wants its LEAST
		# valuable, and never one that is holding up an attack.
		if target_owner_is_opponent:
			chosen = main.cpu_ai.cpu_pick_own_energy_to_discard(target)
		else:
			chosen = main.cpu_ai.cpu_pick_energy_to_discard_from(target)
		if chosen == null:
			chosen = target.attached_energies[0]
	else:
		# Player chooses which energy to discard.
		main.defender_energy_discard_active = true
		var restore_opponent_blocker: bool = main.opponent_blocker.visible
		main.opponent_blocker.visible = false
		main.show_enlarged_array_selection_mode(target.attached_energies)
		main.header_label.text = "Discard an energy"
		main.hint_label.text = "Choose which energy to discard"
		main.action_button.text = "Discard"
		main.action_button.disabled = true
		main.action_button.theme = main.theme_red
		main.cancel_button.visible = cancelable
		main.selected_card_for_action = null
		# Cancel emits null, as before.
		chosen = await main.defender_energy_chosen
		main.defender_energy_discard_active = false
		main.hide_selection_mode_display_main()
		main.opponent_blocker.visible = restore_opponent_blocker
		if main._should_bail(): return null

	if chosen == null:
		return null

	target.attached_energies.erase(chosen)
	if chosen.metadata.get("name", "") == "Recycle Energy":
		discard_energy_from_pokemon(chosen, target_owner_is_opponent)
		await main.show_message("RECYCLE ENERGY RETURNED TO HAND!")
		if main._should_bail(): return null
	else:
		await send_to_discard(chosen, target_owner_is_opponent, true,
			main.opponent_active_container if target_owner_is_opponent else main.player_active_container)
		if main._should_bail(): return null
	main.display_active_pokemon_energies(target_owner_is_opponent)
	return chosen

# ── Lt. Surge's Secret Plan (gym2-107) ─────────────────────────────────────────────────────
# It is flipped when it would be damaged or otherwise affected by an attack, when it becomes the Active Pokémon,
# if damage counters land on it, or whenever its owner chooses (the "Flip Face-Down Card" entry in the Power
# menu).
const SECRET_PLAN_FLIP := "Flip Face-Down Card"

func place_secret_plan_card(card: card_object, is_opponent: bool) -> card_object:
	var meta := {"name": "Face-Down Card", "supertype": "Pokémon", "subtypes": ["Basic"], "hp": "10",
		"types": ["Colorless"], "attacks": [], "retreatCost": [], "convertedRetreatCost": 0,
		"abilities": [{"name": SECRET_PLAN_FLIP, "type": "Pokémon Power",
			"text": "At any time during your turn, you may flip this card over. If it isn't a Basic Pokémon, discard it and all cards attached to it."}]}
	var stand_in := card_object.new(card.uid, meta)
	stand_in.secret_plan_face_down = true
	stand_in.secret_plan_card = card
	stand_in.current_hp = 10
	card.current_location = "secret_plan"
	place_on_bench(stand_in, is_opponent)
	return stand_in

# Flip a face-down Secret Plan card.
func reveal_secret_plan(stand_in: card_object, is_opponent: bool) -> card_object:
	if stand_in == null or not stand_in.secret_plan_face_down:
		return stand_in
	var real: card_object = stand_in.secret_plan_card
	stand_in.secret_plan_face_down = false
	var counters = max(0, stand_in.get_max_hp() - stand_in.current_hp)
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var was_active = stand_in == (main.opponent_active_pokemon if is_opponent else main.player_active_pokemon)
	await main.show_message("THE FACE-DOWN CARD IS FLIPPED: " + real.metadata.get("name", "").to_upper() + "!")
	if main.is_basic_pokemon(real):
		real.attached_energies = stand_in.attached_energies.duplicate()
		real.attached_cards = stand_in.attached_cards.duplicate()
		real.pluspower_count = stand_in.pluspower_count
		real.defender_count = stand_in.defender_count
		real.defender_turns_remaining = stand_in.defender_turns_remaining
		real.placed_on_field_this_turn = stand_in.placed_on_field_this_turn
		real.current_hp = max(0, real.get_max_hp() - counters)
		real.current_location = "active" if was_active else "bench"
		if was_active:
			if is_opponent: main.opponent_active_pokemon = real
			else: main.player_active_pokemon = real
		else:
			var i = bench.find(stand_in)
			if i != -1: bench[i] = real
		main.display_pokemon(is_opponent)
		main.display_active_pokemon_energies(is_opponent)
		return real
	# Not a Basic Pokémon: discard it and everything attached
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var sp_jobs: Array = lift_cards(stand_in.attached_energies + stand_in.attached_cards, "attached", is_opponent)
	sp_jobs.append([real, "play", capture_rect(stand_in, "play", is_opponent)])
	for e in stand_in.attached_energies:
		e.current_location = "discard"
		discard.append(e)
	for ac in stand_in.attached_cards:
		ac.current_location = "discard"
		discard.append(ac)
	real.current_location = "discard"
	discard.append(real)
	if was_active:
		if is_opponent: main.opponent_active_pokemon = null
		else: main.player_active_pokemon = null
	else:
		bench.erase(stand_in)
	main.display_pokemon(is_opponent)
	await fly_lifted(sp_jobs, "discard", is_opponent)
	if main._should_bail(): return null
	main.update_discard_pile_display(is_opponent)
	await main.show_message("IT ISN'T A BASIC POKEMON — DISCARDED!")
	return null

# Mr.
func unwrap_secret_plan(card: card_object, is_opponent: bool) -> card_object:
	if card == null or not card.secret_plan_face_down or card.secret_plan_card == null:
		return card
	var real: card_object = card.secret_plan_card
	card.secret_plan_face_down = false
	real.attached_energies = card.attached_energies.duplicate()
	real.attached_cards = card.attached_cards.duplicate()
	card.attached_energies.clear()
	card.attached_cards.clear()
	real.current_location = card.current_location
	if card == (main.opponent_active_pokemon if is_opponent else main.player_active_pokemon):
		if is_opponent: main.opponent_active_pokemon = real
		else: main.player_active_pokemon = real
	else:
		var bench: Array = main.opponent_bench if is_opponent else main.player_bench
		var i := bench.find(card)
		if i != -1: bench[i] = real
	return real


# Flip every face-down card in play that has to be revealed now: one that became an Active Pokémon or one
# that has damage counters on it.
func reveal_pending_secret_plans() -> void:
	for side in [false, true]:
		var pool: Array = get_all_pokemon_in_play(side)
		var emptied_active := false
		for p in pool:
			if p == null or not p.secret_plan_face_down:
				continue
			var is_active = p == (main.opponent_active_pokemon if side else main.player_active_pokemon)
			if is_active or p.current_hp < p.get_max_hp():
				var real = await reveal_secret_plan(p, side)
				if main._should_bail(): return
				if is_active and real == null:
					emptied_active = true
		# only promote when THIS flip emptied the Active spot (never interfere with a KO in progress)
		if emptied_active and (main.opponent_active_pokemon if side else main.player_active_pokemon) == null:
			await main.handle_post_knockout(side)
			if main._should_bail(): return

# ── Bench Placement ───────────────────────────────────────────────────────────────────────

# Place a pokemon card on the given side's bench.
## `hand_rect`: a card already taken out of the hand array measured beforehand (capture_rect(card, "hand", side)
## BEFORE hand.erase) - a hand card can only be measured while it is still in the hand.
func place_on_bench(pokemon: card_object, is_opponent: bool, hand_rect: Dictionary = {}) -> bool:
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.size() >= main.get_max_bench_size():
		return false
	var from_zone: String = _zone_from_location(pokemon.current_location)
	var from_rect: Dictionary = hand_rect
	if from_rect.is_empty() and from_zone == "hand":
		from_rect = capture_rect(pokemon, from_zone, is_opponent)
	# Fuji, Pilfer, Beating Wings before today) came back hurt, or Knocked Out at the next KO check.
	if from_zone in ["hand", "deck", "prize"]:
		main._fresh_from_hand(pokemon)
	pokemon.current_location = "bench"
	pokemon.placed_on_field_this_turn = true
	bench.append(pokemon)
	if _bench_batch_depth > 0:
		# MATCH CRIES: inside a bench batch - in the arrays now (the effect's own Bench-room checks stay right),
		# shown, flown and heard one at a time by end_bench_batch().
		_bench_batch.append({"card": pokemon, "side": is_opponent, "from_zone": from_zone, "from_rect": from_rect})
		return true
	if from_zone == "":
		main.display_pokemon(is_opponent)   # nothing to fly: it appears now, and cry_watch cries now
		main.powers_and_bodies.refresh_holon_veil()   # EX15 Holon Veil: a new bench Pokémon may gain/lose δ
		return true
	# MATCH CRIES: the board redraw would cry at take-off - hold the watcher, cry on landing instead.
	main.cry_watch_hold += 1
	main.display_pokemon(is_opponent)
	main.cry_watch_hold -= 1
	main.powers_and_bodies.refresh_holon_veil()   # EX15 Holon Veil: a new bench Pokémon may gain/lose δ
	_fly_to_bench_and_cry(pokemon, from_zone, is_opponent, from_rect)   # not awaited: callers stay synchronous
	return true


## MATCH CRIES: number of Pokemon still in the air on their way to a Bench. show_message() waits for this to reach
## 0, so "X WAS PLACED ON THE BENCH!" opens as the card lands, with its cry - not mid-flight.
var bench_landings_pending := 0

func _fly_to_bench_and_cry(pokemon: card_object, from_zone: String, is_opponent: bool, from_rect: Dictionary) -> void:
	bench_landings_pending += 1
	await fly_card(pokemon, from_zone, "play", is_opponent, -1, from_rect)
	bench_landings_pending = maxi(0, bench_landings_pending - 1)
	if not main._should_bail():
		SoundManagerScript.play_card_cry(pokemon)   # cuts an older cry: it lands NOW


# ── MATCH CRIES: bench batches ─────────────────────────────────────────────────
# Effects that put SEVERAL Pokemon onto a Bench at once (Call for Family, Challenge!, Pokemon Fan Club...):
# main.card_ops.begin_bench_batch() ... the effect's own loop, calling place_on_bench() as before ... var
# placed: Array = await main.card_ops.end_bench_batch() await main.card_ops.show_bench_added(placed)
# end_bench_batch() brings them on ONE AT A TIME: the card flies in, lands, its cry plays and is waited out,
# then the next card flies.
var _bench_batch: Array = []
var _bench_batch_depth := 0

func begin_bench_batch() -> void:
	_bench_batch_depth += 1
	main.cry_watch_hold += 1


func end_bench_batch() -> Array:
	_bench_batch_depth = maxi(0, _bench_batch_depth - 1)
	if _bench_batch_depth > 0:
		main.cry_watch_hold = maxi(0, main.cry_watch_hold - 1)
		return []
	var jobs: Array = _bench_batch.duplicate()
	_bench_batch.clear()
	var placed: Array = []
	# Take them off the board again (they were appended last, in order), then bring them on one by one.
	var sides: Dictionary = {}
	for j in jobs:
		var bench: Array = main.opponent_bench if j["side"] else main.player_bench
		bench.erase(j["card"])
		sides[j["side"]] = true
	for s in sides:
		main.display_pokemon(s)
	for i in range(jobs.size()):
		var j: Dictionary = jobs[i]
		var card: card_object = j["card"]
		var side: bool = j["side"]
		var bench: Array = main.opponent_bench if side else main.player_bench
		bench.append(card)
		placed.append(card)
		if main._should_bail():
			continue   # match ending: just put the rest back, no show
		main.display_pokemon(side)
		main.powers_and_bodies.refresh_holon_veil()   # EX15 Holon Veil: a new bench Pokémon may gain/lose δ
		if j["from_zone"] != "":
			await fly_card(card, j["from_zone"], "play", side, -1, j["from_rect"])
		if not main._should_bail():
			await main.play_cry_and_wait(card)
	main.cry_watch_hold = maxi(0, main.cry_watch_hold - 1)
	main.cry_watch()   # re-read the board quietly (everything just placed has already cried)
	return placed


## One message for everything a bench batch placed, per side: "A WAS ADDED TO THE BENCH!" /
## "A, B AND C WERE ADDED TO THE BENCH!" (the opponent's side says THE OPPONENT'S BENCH when both sides got some).
func show_bench_added(placed: Array) -> void:
	var by_side := {false: [], true: []}
	for c in placed:
		if c is card_object:
			by_side[c.is_owner_opp(main)].append(c.metadata.get("name", "").to_upper())
	var both: bool = not by_side[false].is_empty() and not by_side[true].is_empty()
	for side in [false, true]:
		var names: Array = by_side[side]
		if names.is_empty():
			continue
		var listed: String = names[0]
		if names.size() > 1:
			listed = ", ".join(PackedStringArray(names.slice(0, names.size() - 1))) + " AND " + names[-1]
		var where: String = "THE BENCH"
		if both:
			where = "THE OPPONENT'S BENCH" if side else "YOUR BENCH"
		await main.show_message(listed + (" WERE" if names.size() > 1 else " WAS") + " ADDED TO " + where + "!")
		if main._should_bail(): return


func _zone_from_location(loc: String) -> String:
	match loc:
		"deck": return "deck"
		"hand": return "hand"
		"discard": return "discard"
		"prize", "prizes", "prize_cards": return "prize"
	return ""

# ── Selection UI ──────────────────────────────────────────────────────────────────────────

# ── TRAINER UNDO - see the block above main.trainer_undo_open ─────────────────
## Does this pool show the player something hidden: their deck, any prizes, the opponent's hand?
func _pool_hidden(pool: Array, search_mode: bool) -> bool:
	if search_mode:
		return true
	for c in pool:
		if c == null or not (c is card_object):
			continue
		if str(c.current_location) in ["deck", "prize", "set_aside", "secret_plan"]:
			return true
		if c in main.player_deck or c in main.opponent_deck or c in main.player_prize_cards \
				or c in main.opponent_prize_cards or c in main.opponent_hand:
			return true
	return false


## What Cancel means on this picker.
func _undo_cancel_state(pool: Array, cancelable: bool, search_mode: bool) -> Dictionary:
	if GameState.autotest != null or main.opponents_turn_active:
		return {"cancelable": cancelable, "undo": false}
	if _pool_hidden(pool, search_mode):
		main.trainer_undo_commit("hidden cards shown")
		if cancelable:
			pass
		return {"cancelable": false, "undo": false}
	if main.trainer_undo_open:
		return {"cancelable": true, "undo": true}
	return {"cancelable": cancelable, "undo": false}


func _undo_after_prompt(undo: Dictionary, was_cancelled: bool, header: String) -> void:
	main.trainer_undo_commit("picker answered")
	if undo.get("undo", false) and was_cancelled:
		main.trainer_undo_requested = true


# Show the enlarged card selection UI and wait for the player to pick one card from `pool`.
func prompt_select_card(pool: Array, header: String, hint: String, btn_text: String, cancelable: bool, search_mode: bool = false) -> card_object:
	# Spent either way, so a later prompt (Super Potion's Energy pick, a second step) always asks
	# normally.
	var dropped: card_object = main.trainer_drop_target
	if dropped != null and not search_mode:
		main.trainer_drop_target = null
		var own_in_play := func(c): return c == main.player_active_pokemon or c in main.player_bench
		if dropped in pool and pool.all(own_in_play):
			main.trainer_undo_commit("answered by a drop")
			main.selected_card_for_action = dropped
			return dropped
	var undo := _undo_cancel_state(pool, cancelable, search_mode)
	cancelable = undo["cancelable"]
	main.last_prompt_cancelled = false
	# opponent_blocker is only meant to be visible during the opponent's turn (see
	# player_start_turn_checks/player_end_turn_checks).
	var restore_opponent_blocker = main.opponent_blocker.visible
	main.opponent_blocker.visible = false
	if search_mode:
		main.trainer_deck_search_active = true
	else:
		main.trainer_pokemon_selection_active = true
	main.show_enlarged_array_selection_mode(pool)
	main.cancel_button.visible = cancelable
	main.queue_bottom_buttons_layout()
	main.header_label.text = UITheme.normal_case(header)
	main.hint_label.text = main.fix_plurals(hint)
	main.action_button.text = UITheme.normal_case(btn_text)
	main.action_button.disabled = true
	main.action_button.theme = main.theme_disabled
	await main.trainer_target_selected
	var sel = main.selected_card_for_action
	_undo_after_prompt(undo, sel == null and main.last_prompt_cancelled, header)
	if search_mode:
		main.trainer_deck_search_active = false
	else:
		main.trainer_pokemon_selection_active = false
	main.hide_selection_mode_display_main()
	main.opponent_blocker.visible = restore_opponent_blocker
	return sel

# ── Unified chooser ─────────────────────────────────────────────────────────────
# One call site for "pick a card from a pool" that works for BOTH sides:
#  - player (is_opponent == false): shows the standard selection UI
#  - CPU (is_opponent == true): picks the highest-ranked card via cpu_rank_fn,
#    or pool[0] when no ranker is given.
# cpu_rank_fn signature: fn(card: card_object) -> float  (higher = better)
# Returns null if the pool is empty or the player cancels (when cancelable).
# NEW SETS MUST USE THIS instead of hand-writing `if is_opponent:` branches.
func choose_card(pool: Array, is_opponent: bool, header: String, hint: String,
		btn_text: String, cancelable: bool, cpu_rank_fn: Callable = Callable(),
		search_mode: bool = false) -> card_object:
	if pool.is_empty():
		return null
	if is_opponent:
		if cpu_rank_fn.is_valid():
			var best: card_object = pool[0]
			var best_score: float = -INF
			for c in pool:
				var s = float(cpu_rank_fn.call(c))
				if s > best_score:
					best_score = s
					best = c
			return best
		return pool[0]
	return await prompt_select_card(pool, header, hint, btn_text, cancelable, search_mode)

# ── Multi-select (choose several at once) ───────────────────────────────────────
# THE way any effect that makes more than one choice from the same pool asks the player: every
# pick is made on ONE screen (click to toggle, click again to un-pick) and confirmed once. Never
# loop prompt_select_card for "choose 2" / "up to 3" — that is the old one-at-a-time flow.
#   min_n / max_n — "choose 2" is (2, 2); "up to 3" is (0, 3); "1 or 2" is (1, 2). max_n is clamped
#                   to the pool, min_n to max_n, so a short pool never soft-locks the confirm button.
#   validator     — optional fn(candidate, selected_so_far) -> bool; a pick it rejects is ignored.
#   cancelable    — shows Cancel; a cancel returns [] (same as confirming with nothing picked).
# Returns the chosen cards in the order they were picked.
func prompt_select_cards(pool: Array, min_n: int, max_n: int, header: String, hint: String,
		btn_text: String = "CONFIRM", cancelable: bool = false, _search_mode: bool = false,
		validator: Callable = Callable()) -> Array:
	if pool.is_empty():
		return []
	max_n = clampi(max_n, 0, pool.size())
	min_n = clampi(min_n, 0, max_n)
	if max_n == 0:
		return []
	# TRAINER UNDO: a validator with a required pick could reject everything - keep the caller's
	# Cancel there so a hidden pool can never strand the player.
	var undo := _undo_cancel_state(pool, cancelable, _search_mode)
	if not (validator.is_valid() and min_n > 0):
		cancelable = undo["cancelable"]
	main.last_prompt_cancelled = false
	var restore_opponent_blocker = main.opponent_blocker.visible
	main.opponent_blocker.visible = false
	main.trainer_discard_selected.clear()
	main.trainer_discard_cards_needed = max_n
	main.trainer_discard_cards_min = min_n
	main.trainer_discard_validator = validator
	main.multi_select_hint_base = main.fix_plurals(hint)
	main.multi_select_btn_text = UITheme.normal_case(btn_text)
	main.trainer_discard_selection_active = true
	main.show_enlarged_array_selection_mode(pool)
	main.header_label.text = UITheme.normal_case(header)
	main.cancel_button.visible = cancelable
	main.queue_bottom_buttons_layout()
	main.refresh_multi_select_labels()
	await main.trainer_discard_selection_done
	var chosen: Array = main.trainer_discard_selected.duplicate()
	_undo_after_prompt(undo, main.last_prompt_cancelled, header)
	main.trainer_discard_selected.clear()
	main.trainer_discard_selection_active = false
	main.trainer_discard_cards_min = -1
	main.trainer_discard_validator = Callable()
	main.multi_select_hint_base = ""
	main.multi_select_btn_text = "Confirm"
	main.hide_selection_mode_display_main()
	main.opponent_blocker.visible = restore_opponent_blocker
	return chosen

# MULTI-SELECT: "put them back in any order" on ONE screen — the Pokédex reorder mode (click the
# cards in the order you want them, first click = first/top).
func prompt_reorder_cards(cards: Array, header: String, hint: String = "Click the cards in order (top of deck first)") -> Array:
	if cards.size() <= 1:
		return cards.duplicate()
	var restore_opponent_blocker = main.opponent_blocker.visible
	main.opponent_blocker.visible = false
	main.pokedex_cards = cards.duplicate()
	main.pokedex_reorder_result.clear()
	main.trainer_reorder_active = true
	main.show_enlarged_array_selection_mode(main.pokedex_cards)
	main.header_label.text = UITheme.normal_case(header)
	main.hint_label.text = hint
	main.action_button.text = "0/" + str(cards.size()) + " selected"
	main.action_button.disabled = true
	main.action_button.theme = main.theme_disabled
	main.cancel_button.visible = false
	await main.trainer_reorder_done
	var ordered: Array = main.pokedex_reorder_result.duplicate()
	main.trainer_reorder_active = false
	main.hide_selection_mode_display_main()
	main.opponent_blocker.visible = restore_opponent_blocker
	main.pokedex_cards.clear()
	main.pokedex_reorder_result.clear()
	# Safety: anything left unnumbered keeps its old relative order at the end.
	for c in cards:
		if c not in ordered:
			ordered.append(c)
	return ordered

# MULTI-SELECT validator for "different types of basic Energy": refuses a card that provides a (non-Colorless) type an
# already-picked card provides.
func pick_from_looked_at(all_cards: Array, eligible_fn: Callable, min_n: int, max_n: int, header: String, hint: String, btn_text: String = "SELECT") -> Array:
	if all_cards.is_empty():
		return []
	var eligible: Array = all_cards.filter(eligible_fn)
	if eligible.is_empty() or max_n <= 0:
		await show_cards(all_cards, header, hint + " — nothing here can be chosen")
		return []
	return await prompt_select_cards(all_cards.duplicate(), mini(min_n, eligible.size()), mini(max_n, eligible.size()), header, hint, btn_text, false, false,
		func(c, _picked): return bool(eligible_fn.call(c)))

# The CPU just gets the message.
func reveal_nothing_fits(is_opponent: bool, cards: Array, message: String, header: String = "Your deck") -> void:
	if is_opponent or GameState.autotest != null or cards.is_empty():
		await main.show_message(message)
		return
	await prompt_select_cards(cards.duplicate(), 1, 1, header, UITheme.normal_case(message), "Confirm", true, true,
		func(_c, _picked): return false)

# Always a COPY of the array, so an opponent's hand isn't drawn face down by the identity check in
# show_enlarged_array_selection_mode.
func show_cards(cards: Array, header: String, hint: String) -> void:
	if cards.is_empty():
		return
	await prompt_select_card(cards.duplicate(), header, hint + " (close to continue)", "OK", true, false)

func distinct_energy_type_validator() -> Callable:
	return func(c, picked: Array) -> bool:
		var taken: Array = []
		for p in picked:
			for t in main.get_energy_provided_by_card(p):
				if t != "Colorless": taken.append(t)
		for t in main.get_energy_provided_by_card(c):
			if t != "Colorless" and t in taken:
				return false
		return true

# MULTI-SELECT validator for "N different kinds": refuses a card whose key_fn(card) value matches
# an already-picked card's (key_fn returns e.g. a category string or card name).
func distinct_key_validator(key_fn: Callable) -> Callable:
	return func(c, picked: Array) -> bool:
		var k = key_fn.call(c)
		for p in picked:
			if key_fn.call(p) == k:
				return false
		return true

# Both-sides version of prompt_select_cards, mirroring choose_card: the CPU takes up to max_n cards
# greedily by cpu_rank_fn (pool order when none), honouring the validator.
func choose_cards(pool: Array, is_opponent: bool, min_n: int, max_n: int, header: String, hint: String,
		btn_text: String = "CONFIRM", cancelable: bool = false, cpu_rank_fn: Callable = Callable(),
		search_mode: bool = false, validator: Callable = Callable()) -> Array:
	if pool.is_empty() or max_n <= 0:
		return []
	if not is_opponent:
		return await prompt_select_cards(pool, min_n, max_n, header, hint, btn_text, cancelable, search_mode, validator)
	var ranked: Array = pool.duplicate()
	if cpu_rank_fn.is_valid():
		ranked.sort_custom(func(a, b): return float(cpu_rank_fn.call(a)) > float(cpu_rank_fn.call(b)))
	var chosen: Array = []
	for c in ranked:
		if chosen.size() >= max_n:
			break
		if validator.is_valid() and not validator.call(c, chosen.duplicate()):
			continue
		chosen.append(c)
	return chosen

# ── Bench Damage ──────────────────────────────────────────────────────────────────────────

# Apply `damage` to a bench pokemon and show a floating damage label above its bench position.
#
func apply_bench_damage(pokemon: card_object, damage: int, is_opponent: bool, from_attack: bool = true) -> void:
	if damage <= 0 or pokemon == null:
		return
	if pokemon.secret_plan_face_down:
		pokemon = await reveal_secret_plan(pokemon, is_opponent)
		if pokemon == null or main._should_bail():
			return
	if from_attack:
		# Articuno Aurora Veil (basep-48): bench immune to attack damage
		if main.powers_and_bodies.check_aurora_veil(is_opponent):
			return
		# NEO4 Ice Pillar (Light Dewgong): prevent attack damage to your benched while it is your Active
		var ip_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
		if ip_active != null and ip_active.neo4_prevent_bench_damage:
			return
		# Protective Flame / invincible flag on bench pokemon
		if pokemon.is_invincible or main.attack_effects._protective_flame_benched(pokemon):
			return
		# EX5 Power Diffusion (Rhydon ex5-46): while Rhydon is that side's Active, prevent all attack
		# damage to that side's Benched Pokemon.
		if main.powers_and_bodies.is_ex5_power_diffusion_active(is_opponent):
			return
		# On-Bench damage-prevention bodies (EX3 Submerge / ex9 Feebas Submerge / ex9 Swablu Feathery).
		if not main.powers_and_bodies.is_power_blocked(pokemon):
			for ab in pokemon.metadata.get("abilities", []):
				if ab.get("type","") != "Poké-Body": continue
				var abtext = ab.get("text","").to_lower()
				if "prevent all damage" in abtext and "bench" in abtext:
					var ae = main.attack_effects
					if "opponent's attacks" in abtext and not "both yours" in abtext and ae.is_attack_in_progress() \
							and ae.current_attacker_is_opponent == is_opponent:
						continue
					return
		# EX14 Sand Veil (Dugtrio ex14-5): prevent all attack damage to that side's Benched Pokemon while a
		# Dugtrio with this Body is in play on that side.
		for sv in main.card_ops.get_all_pokemon_in_play(is_opponent):
			if sv.has_ability("Sand Veil") and not main.powers_and_bodies.is_power_blocked(sv):
				return
		# EX15 Solid Shell (Cloyster δ ex15-14): prevent all effects of attacks (including damage) to that
		# side's Benched Pokémon that have δ on their card, while a Cloyster with this Body is in play.
		if pokemon.is_delta():
			for cs in main.card_ops.get_all_pokemon_in_play(is_opponent):
				if cs.has_ability("Solid Shell") and not main.powers_and_bodies.is_power_blocked(cs):
					return
		# GYM2 Transparent Walls (gym2-125): the protected side's Bench takes no damage from attacks.
		var walls_on = main.opponent_transparent_walls_active if is_opponent else main.player_transparent_walls_active
		if walls_on:
			return
	# GYM1 Brock's Rhydon Bench Guard — its owner may take 10 of this damage on the Rhydon instead.
	damage = await main.powers_and_bodies.check_bench_guard(pokemon, damage, is_opponent)
	if from_attack and damage > 0:
		damage = max(0, damage - main.get_defender_reduction(pokemon, damage))
		# GYM2 Erika's Ivysaur Relaxing Scent: halves damage an attack does to ANY Pokemon (round up to 10).
		damage = main.powers_and_bodies.apply_relaxing_scent(damage)
	if damage <= 0:
		return
	main.note_hp_feedback(pokemon)
	pokemon.current_hp = max(0, pokemon.current_hp - damage)
	# Attack VFX: the benched card flashes and shakes under a small copy of the attack's effect.
	if main.attack_vfx != null:
		await main.attack_vfx.bench_hit(pokemon, damage, from_attack)
		if main._should_bail(): return
	if not main.get_pokemon_screen_location(pokemon).is_empty():
		main.float_label_over(pokemon, "-" + str(damage), Color.RED, is_opponent)
	main.display_pokemon(is_opponent)

# Applies `damage` to every valid Pokémon in `targets` with a ~0.4s "Mexican wave" gap between each
# floating label — the same pacing Attack_Effects.apply_bench_damage uses for both-bench attacks — so
# earthquake-family attacks that hit a whole (single-side or both-side) bench read clearly instead of
# flashing every label at once.
func apply_bench_damage_wave(targets: Array, damage: int) -> void:
	var live: Array = []
	for bp in targets:
		if bp != null and is_instance_valid(bp) and bp.current_hp > 0:
			live.append(bp)
	for idx in range(live.size()):
		var bp = live[idx]
		var owner_is_opp = bp in main.opponent_bench
		await apply_bench_damage(bp, damage, owner_is_opp)
		if main._should_bail(): return
		# Stagger between labels (not after the final one) so the wave stays snappy.
		if idx < live.size() - 1:
			await get_tree().create_timer(GameState.match_time(0.4)).timeout
			if main._should_bail(): return

# ── Double-Battle-Ready Accessors ─────────────────────────────────────────────────────────
#
# Single battles have exactly one Active Pokemon per side.

# All of a side's Active Pokemon. [] if none in play, [active] in single battles.
func get_active_pokemon(is_opponent: bool) -> Array:
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	return [active] if active != null else []

# All of the OTHER side's Active Pokemon, relative to an attacker/effect-owner side.
# e.g. get_defending_pokemon(is_opponent) from inside an attack function returns the
# Pokemon(s) being attacked.
func get_defending_pokemon(attacker_is_opponent: bool) -> Array:
	return get_active_pokemon(not attacker_is_opponent)

# All of a side's Pokemon currently in play (Active + Bench).
func get_all_pokemon_in_play(is_opponent: bool) -> Array:
	var bench = main.opponent_bench if is_opponent else main.player_bench
	return get_active_pokemon(is_opponent) + bench
