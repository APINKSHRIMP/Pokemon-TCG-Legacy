extends Node

######################################################################################################################################################
################################################################### CPU AI #########################################################################
######################################################################################################################################################
#
# This file contains all CPU decision-making, evaluation, and turn orchestration.
# All game state, signals, and node references are accessed through the main back-reference.
#

var main: Node

# ISSUE #76: Lass (base1-75, the only card with this name) is deliberately held back until every
# other CPU action has resolved, so it is skipped by the normal trainer phases and played by
# cpu_phase_play_lass_last() immediately before the attack phase.
const CpuWeights = preload("res://Scripts/Main_Match_Gameplay_Scripts/CPU_Weights.gd")   # OLD ISSUE 375 self-play tuning
const LASS_UID := "base1-75"
const CPU_PRE_DRAW_PAUSE := 0.2    # ISSUE #291: seconds between "Your opponent draws a card" and the draw itself
const CPU_POST_DRAW_PAUSE := 0.2   # ISSUE #291: seconds between the CPU's turn-start draw and its first action
# OLD ISSUE 375 lookahead (phase 1): plays out the next exchange for attack choice and retreat. rule.lookahead switches it.
const CpuLookahead = preload("res://Scripts/Main_Match_Gameplay_Scripts/CPU_Lookahead.gd")
var _lookahead = null
var _la_forced_replacement = null
const CpuPlanner = preload("res://Scripts/Main_Match_Gameplay_Scripts/CPU_Planner.gd")
var _planner = null
var _plan_cache := {}

## OLD ISSUE 375 phase 3: the multi-turn plan for the current decision point ({} when the planner is off). Cached per turn
## and phase, so each phase plans once against the board as it is at that moment.
func cpu_plan(phase: String) -> Dictionary:
	if CpuWeights.plan_turns <= 0 or main.opponent_active_pokemon == null or main.player_active_pokemon == null:
		return {}
	var key := str(main.turn_number) + ":" + phase
	if _plan_cache.has(key):
		return _plan_cache[key]
	if _planner == null:
		_planner = CpuPlanner.new(self)
	var pl: Dictionary = _planner.plan(CpuWeights.plan_turns)
	CpuWeights.plan_ms_total += float(pl.get("ms", 0.0))
	CpuWeights.plan_calls += 1
	if _plan_cache.size() > 12:
		_plan_cache.clear()
	_plan_cache[key] = pl
	if not pl.is_empty():
		var d: Dictionary = pl["desc"]
		print("OLD ISSUE 375 PLANNER [", phase, "] ", CpuWeights.plan_turns, " turns, ", pl["nodes"], " nodes, ", snappedf(pl["ms"], 0.1),
			" ms: energy→", d["energy_card"].metadata.get("name", "") if d.get("energy_card") != null else "none",
			", retreat→", d["retreat_card"].metadata.get("name", "") if d.get("retreat_card") != null else "stay",
			", gust→", d["gust_card"].metadata.get("name", "") if d.get("gust_card") != null else "none",
			", attack ", d.get("attack", ""))
	return pl

func _la():
	if _lookahead == null:
		_lookahead = CpuLookahead.new(self)
	return _lookahead

# Fix 2: CPU evaluation cache
var _cached_cpu_eval: Dictionary = {}
var _cpu_eval_dirty: bool = true

func get_cpu_evaluation() -> Dictionary:
	if _cpu_eval_dirty or _cached_cpu_eval.is_empty():
		_cached_cpu_eval = build_cpu_evaluation()
		_cpu_eval_dirty = false
	return _cached_cpu_eval.duplicate(true)

func invalidate_cpu_evaluation() -> void:
	_cpu_eval_dirty = true

func opponent_start_turn_checks() -> void:
	if main._should_bail():
		return
	# OLD ISSUE 309: Trainer locks now lift at the END of the locked side's turn (Trainer_Effects.tick_trainer_lock)
	main.turn_number += 1
	main._refresh_turn_divider()   # 2026-12-04: the turn number is on the divider label now
	await main.turn_label_gap()   # ISSUE #369
	if main._should_bail(): return
	# ISSUE #282: the mirror of the player's "Start turn" - down out of the "Opponent" caption.
	# 2026-12-04 (user): the Start / End turn floating labels are off - the divider label says whose turn it is.
	#main.show_floating_label("Start turn", main._turn_float_anchor(true), Color.WHITE, false)
	print("OPPONENT'S TURN START. TURN NUMBER IS ", main.turn_number)
	await get_tree().create_timer(GameState.match_time(0.5)).timeout
	if main._should_bail(): return
	main.opponents_turn_active = true
	main.reset_field_pokemon_turn_flags(true)
	main.card_ops.reveal_context_text = ""   # ISSUE #314: last turn's attack text never decides a reveal
	main.tutorial.on_cpu_turn_start()

	await main.show_message("Your opponent draws a card")
	if main._should_bail(): return
	# ISSUE #291: matching beat before the draw so the card doesn't fly the instant the message closes.
	await get_tree().create_timer(GameState.match_time(CPU_PRE_DRAW_PAUSE)).timeout
	if main._should_bail(): return
	var drawn_card = await main.draw_card_from_deck(true)

	if drawn_card == null:
		return

	# MATCH EFFECT: draw_count — draw extra cards at turn start (deck-out handled inside)
	for extra_draw in range(main.match_effects.turn_start_draw_count(true) - 1):
		var extra_card = await main.draw_card_from_deck(true)
		if extra_card == null:
			return

	main.refresh_hand_display(true)
	main.update_deck_icon(true)

	# ISSUE #291: a short beat after the draw lands so the CPU doesn't act the instant the card arrives.
	await get_tree().create_timer(GameState.match_time(CPU_POST_DRAW_PAUSE)).timeout
	if main._should_bail(): return

	main.powers_and_bodies.refresh_holon_veil()   # EX15 Holon Veil: recompute board-wide δ grant

	# Update Ditto Transform state
	main.powers_and_bodies.update_ditto_transform(true)
	main.powers_and_bodies.update_ditto_transform(false)
	if GameState.autotest != null: GameState.autotest.cpu_turn_start(main)   # AUTOTEST: what the CPU could play
	if main._rec() != null: main._rec().turn_start(true)   # OLD ISSUE 375 DEV: match recorder

	# ISSUE #551: Berries now run in main.inbetween_turn_checks (both sides, after every turn).

	# EX11 Holon Ruins (ex11-96 Stadium): once per turn, a player with a δ Pokemon in play may draw a
	# card, then discard a card.
	await main.trainer_effects.holon_ruins_offer_draw(true)
	if main._should_bail(): return

	# EX12 Power Tree / Strange Cave (Stadiums): once-per-turn optional actions.
	await main.trainer_effects.ex12_power_tree_offer(true)
	if main._should_bail(): return
	await main.trainer_effects.ex12_strange_cave_offer(true)
	if main._should_bail(): return

	await cpu_turn_orchestrator()
	if main._should_bail(): return

# Orchestrates all CPU decision phases in the correct order
func cpu_turn_orchestrator() -> void:
	if main._should_bail():
		return
	cpu_trainer_phase = "early"        # OLD ISSUE 373
	cpu_final_power_check = false
	cpu_undeveloped_draw = false       # ISSUE #398
	_turn_start_active = main.opponent_active_pokemon   # ISSUE #366
	cpu_v2_turn_begin()                # CPU v2: Oak count, stale-hand count, search plan reset
	# Phase 0: Activate beneficial Pokemon Powers (Rain Dance, Energy Trans, Damage Swap)
	await main.powers_and_bodies.cpu_phase_activate_powers()
	if main._should_bail(): return
	if main.opponent_turn_force_end:
		main.opponent_turn_force_end = false
		await get_tree().create_timer(GameState.match_time(0.5)).timeout
		await main.show_message("Your opponent ends their turn")
		if main._should_bail(): return
		await main.inbetween_turn_checks(false)
		return

	if main._should_bail():
		return
	# Phase 1a: Play Bill first (always highest priority)
	cpu_trainer_phase = "early"   # OLD ISSUE 373: hand-replacing draw cards wait unless the hand is stuck
	await cpu_phase_play_trainer_cards_priority()
	if main._should_bail(): return
	if main.opponent_turn_force_end:
		main.opponent_turn_force_end = false
		await get_tree().create_timer(GameState.match_time(0.5)).timeout
		await main.show_message("Your opponent ends their turn")
		if main._should_bail(): return
		await main.inbetween_turn_checks(false)
		return

	if main._should_bail():
		return
	# Phase 2: Evolution plays
	await cpu_phase_evolution()
	if main._should_bail(): return

	if main._should_bail():
		return
	# Phase 3: Bench pokemon plays (uses existing priority scoring)
	await cpu_phase_bench_play()
	if main._should_bail(): return

	# Phase 3b: Re-check Pokemon Powers now that evolutions and bench plays have resolved.
	# ISSUE base1-2 FIX ACTIVE: Phase 0 runs before Phase 2/3, so a Pokemon that only reached the
	# field this turn (e.g. Wartortle evolving into Blastoise) had its power skipped entirely until
	# the following turn. Every power that is once-per-turn guards itself with power_used_this_turn
	# (and the stadiums with their own *_used_this_turn flags), so re-running the phase only picks
	# up powers that genuinely became available after the new Pokemon hit the board.
	print("ISSUE base1-2 FIX ACTIVE: re-checking CPU powers after evolution/bench plays")
	await main.powers_and_bodies.cpu_phase_activate_powers()
	if main._should_bail(): return
	if main.opponent_turn_force_end:
		main.opponent_turn_force_end = false
		await get_tree().create_timer(GameState.match_time(0.5)).timeout
		await main.show_message("Your opponent ends their turn")
		if main._should_bail(): return
		await main.inbetween_turn_checks(false)
		return

	if main._should_bail():
		return
	# Phase 4: Build evaluation AFTER all board-altering plays have resolved
	var cpu_eval = get_cpu_evaluation()

	# Phase 4b: Play remaining trainer cards after evolutions/bench plays
	cpu_trainer_phase = "mid"
	cpu_undeveloped_draw = false   # ISSUE #398: Phases 2/3 just developed any early (stuck-hand) draw
	# ISSUE #398: cards drawn from here on (a mid-phase Trainer, a stuck-hand Oak, the late phase) are
	# developed after the late phase - the snapshot used to be taken only just before Phase 7b.
	var hand_before_mid: Array = main.opponent_hand.duplicate()
	await cpu_phase_play_trainer_cards_remaining()
	if main._should_bail(): return
	if main.opponent_turn_force_end:
		main.opponent_turn_force_end = false
		await get_tree().create_timer(GameState.match_time(0.5)).timeout
		await main.show_message("Your opponent ends their turn")
		if main._should_bail(): return
		await main.inbetween_turn_checks(false)
		return

	if main._should_bail():
		return
	# Phase 5: First retreat evaluation (before energy attachment)
	# ISSUE #367: Phase 4b's Trainers (Gust of Wind, Switch, Energy Removal...) change the board the
	# Phase 4 snapshot was built from. Retreat on the CURRENT board -- the stale one still thought
	# Pikachu faced the Gusted-away Diglett, so it fled the Staryu it could Knock Out.
	invalidate_cpu_evaluation()
	cpu_eval = get_cpu_evaluation()
	var retreat_deferred = await cpu_phase_retreat_first_pass(cpu_eval)

	# Phase 6: Energy attachment
	# ISSUE #36 FIX (retest): rebuild the evaluation immediately before energy attachment. cpu_eval
	# was built back in Phase 4 (line ~137), but Phase 5's retreat (and any Phase-4b trainer) can
	# swap the Active / change the bench afterwards. The old code carried that stale snapshot into
	# Phase 6, so energy was scored against the pre-retreat board — e.g. the CPU retreated Magnemite
	# for Raichu and then attached to the just-benched Magnemite, and bench Pokemon that existed only
	# in the fresh board had empty attack_data (→ the -200 "someone else needs this type" penalty)
	# so a fully-powered Active kept winning. Refresh so the scoring sees the real current board.
	invalidate_cpu_evaluation()
	cpu_eval = get_cpu_evaluation()

	# MATCH EFFECT: extra_energy_per_turn — loop until the per-turn limit is reached
	# (the phase early-returns once opponent_energy_played_this_turn flips or hand is empty)
	for _attach_round in range(main.match_effects.energy_attach_limit(true)):
		await cpu_phase_energy_attachment(cpu_eval)
		if main._should_bail(): return
		if main.opponent_energy_played_this_turn:
			break
		invalidate_cpu_evaluation()
		cpu_eval = get_cpu_evaluation()

	if main._should_bail():
		return
	# Phase 7: Second retreat pass (only if Phase 5 deferred pending energy)
	if retreat_deferred:
		cpu_eval = get_cpu_evaluation()
		await cpu_phase_retreat_second_pass(cpu_eval)
		if main._should_bail(): return

	if main._should_bail():
		return
	# Phase 7b: Final trainer card check (re-evaluate after energy/retreat)
	cpu_trainer_phase = "late"
	await cpu_phase_play_trainer_cards_remaining()
	if main._should_bail(): return
	if main.opponent_turn_force_end:
		main.opponent_turn_force_end = false
		await get_tree().create_timer(GameState.match_time(0.5)).timeout
		await main.show_message("Your opponent ends their turn")
		if main._should_bail(): return
		await main.inbetween_turn_checks(false)
		return

	# OLD ISSUE 373: a late draw (Oak, Birch, ...) brought new cards — develop with them like a person would
	# (evolve, bench, the Energy attachment if it hasn't been used, then any newly drawn Trainers).
	# ISSUE #398 (retest): repeat - each draw card in the late phase now stops the Trainer loop, so the new hand is
	# developed before the next Oak is even considered (capped so a deck of draw cards can't loop forever).
	var _redevelop_rounds := 0
	while _redevelop_rounds < 4 and main.opponent_hand.any(func(c): return not hand_before_mid.has(c)):
		_redevelop_rounds += 1
		hand_before_mid = main.opponent_hand.duplicate()
		await cpu_phase_evolution()
		if main._should_bail(): return
		await cpu_phase_bench_play()
		if main._should_bail(): return
		if not main.opponent_energy_played_this_turn:
			invalidate_cpu_evaluation()
			await cpu_phase_energy_attachment(get_cpu_evaluation())
			if main._should_bail(): return
		cpu_undeveloped_draw = false   # ISSUE #398: the new hand has been used - another draw card may follow
		await cpu_phase_play_trainer_cards_remaining()
		if main._should_bail(): return
		if main.opponent_turn_force_end:
			main.opponent_turn_force_end = false
			await get_tree().create_timer(GameState.match_time(0.5)).timeout
			await main.show_message("Your opponent ends their turn")
			if main._should_bail(): return
			await main.inbetween_turn_checks(false)
			return

	# Phase 7c: Final power re-check. Trainers (Rare Candy, Pokemon Breeder) and energy attachment
	# can each unlock a power that wasn't usable earlier in the turn — see ISSUE base1-2.
	print("ISSUE base1-2 FIX ACTIVE: final CPU power re-check before attack")
	cpu_final_power_check = true   # OLD ISSUE 373: turn-ending powers are only weighed here
	var energy_before_final: int = main.opponent_hand.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
	await main.powers_and_bodies.cpu_phase_activate_powers()
	cpu_final_power_check = false
	if main._should_bail(): return
	# AUDIT 2026-11-16: that pass can put Energy into the hand (Energy Stadium heads) after the Energy step - the CPU
	# then ended the turn holding a Fire Energy its Pokémon needed. Attach it now if the turn's attach is unused.
	var energy_after_final: int = main.opponent_hand.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
	if energy_after_final > energy_before_final and not main.opponent_energy_played_this_turn and not main.opponent_turn_force_end:
		print("AUDIT 2026-11-16 FIX ACTIVE: Energy arrived in the final power pass - re-running the Energy step")
		invalidate_cpu_evaluation()
		await cpu_phase_energy_attachment(get_cpu_evaluation())
		if main._should_bail(): return
	if main.opponent_turn_force_end:
		main.opponent_turn_force_end = false
		await get_tree().create_timer(GameState.match_time(0.5)).timeout
		await main.show_message("Your opponent ends their turn")
		if main._should_bail(): return
		await main.inbetween_turn_checks(false)
		return
	# Phase 7d: Lass is always the very last card played before attacking (ISSUE #76) — by now every
	# other Trainer the CPU wanted has been spent, so the shuffle only costs the player.
	await cpu_phase_play_lass_last()
	if main._should_bail(): return
	if main.opponent_turn_force_end:
		main.opponent_turn_force_end = false
		await get_tree().create_timer(GameState.match_time(0.5)).timeout
		await main.show_message("Your opponent ends their turn")
		if main._should_bail(): return
		await main.inbetween_turn_checks(false)
		return
	# CPU v2: lock pieces held back earlier this turn (Dark Vileplume, Aerodactyl, Muk) go on now, last of all.
	if cpu_lock_deferred:
		cpu_lock_pass = true
		await cpu_phase_evolution()
		cpu_lock_pass = false
		cpu_lock_deferred = false
		if main._should_bail(): return

	invalidate_cpu_evaluation()
	cpu_eval = get_cpu_evaluation()

	if main._should_bail():
		return
	# Phase 8: Attack decision (must always be last)
	await cpu_phase_attack(cpu_eval)
	if main._should_bail(): return

	if main._should_bail():
		return
	await get_tree().create_timer(GameState.match_time(0.5)).timeout
	if main._should_bail(): return
	await main.show_message("Your opponent ends their turn")
	if main._should_bail(): return
	await main.inbetween_turn_checks(false)
	if main._should_bail(): return

# CPU plays any valid evolutions from hand onto field pokemon using pair scoring
func opponent_setup_pokemon_from_hand() -> void:
	var selected_pokemon = select_opponent_pokemon_for_setup(main.opponent_hand)
	var active_pokemon = selected_pokemon.get("active")
	var bench_pokemon_list = selected_pokemon.get("bench", [])
	
	# Remove active pokemon from hand and set it as active
	main.opponent_hand.erase(active_pokemon)
	main.opponent_active_pokemon = active_pokemon
	main.opponent_active_pokemon.current_location = "active"
	main.opponent_active_pokemon.placed_on_field_this_turn = true
	
	# Remove bench pokemon from hand and add to bench
	for bench_pokemon in bench_pokemon_list:
		main.opponent_hand.erase(bench_pokemon)
		bench_pokemon.current_location = "bench"
		bench_pokemon.placed_on_field_this_turn = true
		main.opponent_bench.append(bench_pokemon)
	
	# Update displays
	main.display_pokemon(true)  # true = opponent
	main.refresh_hand_display(true)

# Handles start-of-turn duties then hands off to the CPU decision orchestrator
func build_cpu_evaluation() -> Dictionary:
	var eval = {}

	# Game state context (1.14, 1.15)
	eval["cpu_prizes_remaining"] = main.opponent_prize_cards.size()
	eval["player_prizes_remaining"] = main.player_prize_cards.size()
	eval["game_phase"] = "late" if (eval["cpu_prizes_remaining"] <= 2 or eval["player_prizes_remaining"] <= 2) else "early"

	# KO threat assessment (1.1, 1.2, 1.3)
	eval.merge(evaluate_ko_threats())

	# Per-pokemon data: energy requirements, evolution potential, attack readiness
	eval["pokemon_data"] = {}
	var all_cpu_pokemon = get_all_cpu_field_pokemon()
	for pokemon in all_cpu_pokemon:
		var key = pokemon.get_instance_id()
		eval["pokemon_data"][key] = evaluate_single_pokemon(pokemon)

	# CPU offensive capability (1.11, 1.13)
	eval["cpu_can_ko_player_active"] = can_cpu_ko_player_active()
	eval["has_viable_bench_attacker"] = check_viable_bench_attacker()

	return eval

# Returns an array of all CPU pokemon currently on the field (active + bench)
func get_all_cpu_field_pokemon() -> Array:
	var pokemon = []
	if main.opponent_active_pokemon != null:
		pokemon.append(main.opponent_active_pokemon)
	pokemon.append_array(main.opponent_bench)
	return pokemon

# Evaluates a single pokemon's energy requirements, attack readiness, and evolution potential
func evaluate_single_pokemon(pokemon: card_object) -> Dictionary:
	var data = {}

	# 1.4 and 1.5: Per-attack unmet energy and overall attack readiness
	var attack_data = []
	var can_attack = false
	for attack in pokemon.metadata.get("attacks", []):
		var unmet = get_unmet_energy_count(attack, pokemon)
		var damage_range = main.attack_effects.estimate_attack_damage_range(attack)
		attack_data.append({
			"name": attack.get("name", ""),
			"cost": attack.get("cost", []),
			"unmet": unmet,
			"damage_min": damage_range["min"],
			"damage_max": damage_range["max"],
			"text": attack.get("text", "")
		})
		if unmet == 0:
			can_attack = true
	data["attack_data"] = attack_data
	data["can_attack"] = can_attack

	# 1.7: Evolution in hand
	data["evolution_in_hand"] = null
	for card in main.opponent_hand:
		if main.can_evolve_from(card, pokemon):
			data["evolution_in_hand"] = card
			break

	# 1.8: Evolution in deck or prize cards
	data["evolution_in_deck_or_prizes"] = false
	if data["evolution_in_hand"] == null:
		for card in main.opponent_deck + main.opponent_prize_cards:
			if main.can_evolve_from(card, pokemon):
				data["evolution_in_deck_or_prizes"] = true
				break

	# 1.10: Can evolve further (check all sources)
	data["can_evolve_further"] = data["evolution_in_hand"] != null or data["evolution_in_deck_or_prizes"]

	# 1.9: If evolution exists, does the evolved form need more energy than currently attached
	data["evolved_form_needs_energy"] = false
	var evo_card = data["evolution_in_hand"]
	if evo_card == null:
		# Check deck/prizes for the actual card data to inspect attacks
		for card in main.opponent_deck + main.opponent_prize_cards:
			if main.can_evolve_from(card, pokemon):
				evo_card = card
				break
	if evo_card != null:
		for attack in evo_card.metadata.get("attacks", []):
			if get_unmet_energy_count(attack, pokemon) > 0:
				data["evolved_form_needs_energy"] = true
				break

	return data

# ISSUE #107: damage a Pokemon is GUARANTEED to take from its own Special Conditions between now and
# the opponent's next attack. process_status_between_turns() runs for both Actives at the end of every
# turn, so exactly one tick lands in that window.
#
# Only certainties are counted. Poison always ticks (scaled by the poison_damage_multiplier match
# effect, and 20 not 10 for Toxic). Burn counts only under modern rules, where it is unconditional —
# under base-set rules burn is a coin flip, so it is not guaranteed and must not inflate a "this WILL
# die" judgement.
func status_damage_before_next_attack(pokemon: card_object, is_opponent: bool) -> int:
	if pokemon == null:
		return 0
	var total = 0
	if pokemon.is_poisoned:
		total += main.match_effects.poison_tick_damage(pokemon.poison_damage, is_opponent)
	if pokemon.is_burned and main.burn_rules == "modern_era_burn_rules":
		total += 40 if (main.powers_and_bodies.is_fiery_aura_active() or main.is_stadium_in_play("ex12-74")) else 20
	return total

# ISSUE #519: does this attack cost the attacker something (a Special Condition on itself, recoil, discarding
# its own Energy, a "can't attack next turn" lock)? Read from the printed text so every card is covered.
func _cpu_attack_self_harm(attack: Dictionary, attacker: card_object) -> bool:
	if attacker == null:
		return false
	var t: String = String(attack.get("text", "")).to_lower()
	if t == "":
		return false
	var nm: String = String(attacker.metadata.get("name", "")).to_lower()
	for cond in ["asleep", "confused", "paralyzed", "poisoned", "burned"]:
		if (nm + " is now " + cond) in t or (nm + " are now " + cond) in t or (("and " + nm + " are now") in t and cond in t):
			return true
	if "damage to itself" in t or "damage to " + nm in t:
		return true
	if "discard" in t and "energy" in t and ("attached to " + nm in t or "attached to it" in t):
		return true
	if nm + " can't attack during your next turn" in t or "can't use this attack during your next turn" in t:
		return true
	return false

# ISSUE #107: true when the CPU's Active dies to its own status alone, whatever the player does.
# Nothing the CPU spends on it (Defender, Energy, PlusPower) can change that outcome.
func cpu_active_dies_to_status() -> bool:
	var active = main.opponent_active_pokemon
	if active == null:
		return false
	return status_damage_before_next_attack(active, true) >= active.current_hp

# Parses an attack's damage string and returns min/max estimate (placeholder until full effect parsing)
func evaluate_ko_threats() -> Dictionary:
	var result = {
		"cpu_active_guaranteed_ko": false,
		"cpu_active_potential_ko": false,
		"player_bench_ko_threat": false,
		"cpu_active_dies_to_status": false,
	}

	if main.opponent_active_pokemon == null or main.player_active_pokemon == null:
		return result

	# ISSUE #107 FIX ACTIVE: the CPU's Active takes its poison/burn tick BEFORE the player's next
	# attack lands, so the HP that attack actually has to chew through is what's left after the tick.
	# Scoring against raw current_hp is why the CPU spent a Defender saving a poisoned 10-HP Pokemon
	# from a knockout that poison was going to deliver anyway.
	var status_tick = status_damage_before_next_attack(main.opponent_active_pokemon, true)
	var cpu_active_hp = max(0, main.opponent_active_pokemon.current_hp - status_tick)
	if status_tick > 0:
		pass
	if cpu_active_hp <= 0:
		# Status alone finishes it. Flag it up front (the loops below only reach the same conclusion
		# if the player's Active happens to have a usable attack) so every "is it worth investing in
		# this Pokemon?" check downstream says no. Deliberately NOT an early return —
		# player_bench_ko_threat still has to be evaluated for the rest of the CPU's decisions.
		result["cpu_active_guaranteed_ko"] = true
		result["cpu_active_dies_to_status"] = true

	var player_types = main.player_active_pokemon.metadata.get("types", ["Colorless"])

	# 1.1 and 1.2: Check each attack on the player's active pokemon
	for attack in main.player_active_pokemon.metadata.get("attacks", []):
		var unmet = get_unmet_energy_count(attack, main.player_active_pokemon)
		# Skip if player can't use this attack even with one more energy
		if unmet > 1:
			continue
		var damage_range = main.attack_effects.estimate_attack_damage_range(attack, main.player_active_pokemon, main.opponent_active_pokemon)
		var min_result = main.calculate_final_damage(damage_range["min"], player_types, main.opponent_active_pokemon, main.player_active_pokemon)
		var max_result = main.calculate_final_damage(damage_range["max"], player_types, main.opponent_active_pokemon, main.player_active_pokemon)

		if unmet == 0:
			# Attack is usable right now
			if min_result["damage"] >= cpu_active_hp:
				result["cpu_active_guaranteed_ko"] = true
			elif max_result["damage"] >= cpu_active_hp:
				result["cpu_active_potential_ko"] = true
		else:
			# ISSUE #23b FIX ACTIVE: attack is 1 Energy away. Only treat it as an imminent potential
			# KO if the player's Active already has SOME Energy attached — a Pokémon starting from
			# ZERO Energy is not a credible one-turn KO threat (the CPU was fleeing a healthy,
			# 5-Energy Poliwrath from a 0-Energy Starmie that couldn't attack at all).
			if main.player_active_pokemon.attached_energies.size() >= 1 and min_result["damage"] >= cpu_active_hp:
				result["cpu_active_potential_ko"] = true
			elif main.player_active_pokemon.attached_energies.size() < 1:
				pass

	# OLD ISSUE 375 FORESIGHT: knowing the player's hand and next draw, replace the guesswork about "1 Energy away" threats with
	# what the player can REALLY do next turn (attach an Energy it holds / draws, evolve with a card it holds / draws).
	if CpuWeights.cheating_cards():
		var fs := _cpu_foresight_threat(cpu_active_hp)
		result["cpu_active_guaranteed_ko"] = result["cpu_active_dies_to_status"] or fs["guaranteed"]
		result["cpu_active_potential_ko"] = fs["potential"] and not result["cpu_active_guaranteed_ko"]

	# 1.3: Check if player could retreat into a bench KO threat
	var retreat_cost = main.get_retreat_cost(main.player_active_pokemon)
	var current_energy = main.player_active_pokemon.attached_energies.size()
	# Player can retreat now, or is 1 energy away from retreating
	var player_can_retreat = current_energy >= retreat_cost or current_energy >= (retreat_cost - 1)

	if player_can_retreat:
		for bench_pokemon in main.player_bench:
			var bench_types = bench_pokemon.metadata.get("types", ["Colorless"])
			for attack in bench_pokemon.metadata.get("attacks", []):
				var unmet = get_unmet_energy_count(attack, bench_pokemon)
				# Bench pokemon needs to be ready now — player can only attach 1 energy total
				# If they spend it on retreat cost they can't also power up the bench attacker
				if unmet > 0:
					continue
				var damage_range = main.attack_effects.estimate_attack_damage_range(attack, bench_pokemon, main.opponent_active_pokemon)
				var min_result = main.calculate_final_damage(damage_range["min"], bench_types, main.opponent_active_pokemon, bench_pokemon)
				if min_result["damage"] >= cpu_active_hp:
					result["player_bench_ko_threat"] = true
					break
			if result["player_bench_ko_threat"]:
				break

	return result

## OLD ISSUE 375 FORESIGHT: what the player's Active (or what it evolves into from a card in hand / the next draw) can really do
## to our Active next turn, given whether the player holds or draws an Energy.
func _cpu_foresight_threat(cpu_hp: int) -> Dictionary:
	var out := {"guaranteed": false, "potential": false}
	var pa = main.player_active_pokemon
	var me = main.opponent_active_pokemon
	if pa == null or me == null:
		return out
	var next_draw = main.player_deck[0] if not main.player_deck.is_empty() else null
	var known: Array = main.player_hand.duplicate()
	if next_draw != null:
		known.append(next_draw)
	var energy_next: bool = known.any(func(c): return c.metadata.get("supertype", "") == "Energy")
	var forms: Array = [pa]
	var pa_name: String = pa.metadata.get("name", "")
	for c in known:
		if _ef(c) == _pn(pa_name):
			forms.append(c)
	for form in forms:
		for attack in form.metadata.get("attacks", []):
			var unmet := get_unmet_energy_count(attack, pa)
			if unmet > (1 if energy_next else 0):
				continue
			var rng_d = main.attack_effects.estimate_attack_damage_range(attack, pa, me)
			var types: Array = form.metadata.get("types", ["Colorless"])
			if int(main.calculate_final_damage(rng_d["min"], types, me, pa)["damage"]) >= cpu_hp:
				out["guaranteed"] = true
			elif int(main.calculate_final_damage(rng_d["max"], types, me, pa)["damage"]) >= cpu_hp:
				out["potential"] = true
	return out

## OLD ISSUE 375 FORESIGHT: the coins this attack will use (after a Confusion check), or [] when not cheating / no flip.
var _cpu_known_coins: Array = []
func _cpu_foresee_attack_coins(attack: Dictionary, me: card_object) -> Array:
	var tl := String(attack.get("text", "")).to_lower()
	if not ("flip" in tl):
		return []
	var offset := 1 if me.special_condition == "Confused" else 0
	var n := 1
	var m := RegEx.create_from_string("flip ([0-9]+) coins").search(tl)
	if m != null:
		n = int(m.get_string(1))
	elif "until you get tails" in tl:
		n = 12
	elif "for each" in tl and "flip a coin for each" in tl:
		n = 8
	var coins: Array = main.peek_coins(offset + n)
	return coins.slice(offset)

## With foresight: the damage this attack WILL do given the known coins (min, max) -> exact.
func _cpu_foreseen_damage(attack: Dictionary, coins: Array, mn: int, mx: int) -> int:
	if coins.is_empty() or mx <= mn:
		return mn
	var tl := String(attack.get("text", "")).to_lower()
	var heads := 0
	if "until you get tails" in tl:
		for cn in coins:
			if not cn:
				break
			heads += 1
		var per: int = maxi(10, main.attack_effects.parse_attack_base_damage(attack))
		return mini(mx, mn + per * heads)
	var m := RegEx.create_from_string("flip ([0-9]+) coins").search(tl)
	var n := int(m.get_string(1)) if m != null else 1
	for i in mini(n, coins.size()):
		if coins[i]:
			heads += 1
	return mn + int(round(float(mx - mn) * float(heads) / float(maxi(1, n))))

# Returns how many energy cards a pokemon still needs to use a specific attack
func get_unmet_energy_count(attack: Dictionary, pokemon: card_object) -> int:
	var required_cost = attack.get("cost", []).duplicate()
	# EX5 Primal Pull (Claydol ex5-2): while a Primal Pull Claydol is Active, each player's Evolved
	# Pokemon pays Colorless more Energy to use its attacks.
	if not main.is_basic_pokemon(pokemon) and main.powers_and_bodies.is_ex5_primal_pull_active():
		required_cost.append("Colorless")
	# EX14 Extra Liquid (Sceptile ex δ ex14-96): each player's Pokemon-ex pays Colorless more to attack
	# (at most 1 Extra Liquid affects any Pokemon).
	if main.is_ex_pokemon(pokemon) and main.powers_and_bodies.is_ex14_extra_liquid_active():
		required_cost.append("Colorless")
	# EX14 Star Light (Jirachi ex ex14-94): pays Colorless less for Shield Beam / Super Psy Bolt while the
	# opponent has any Pokemon-ex or Stage 2 Evolved Pokemon in play.
	var star_discount = main.powers_and_bodies.ex14_star_light_discount(pokemon, attack.get("name",""))
	for _i in range(star_discount):
		var ci = required_cost.find("Colorless")
		if ci != -1:
			required_cost.remove_at(ci)
	# EX15 Rage Aura (Rayquaza ex δ ex15-97): if you have more Prize cards left than your opponent, ignore
	# all Colorless Energy needed for Special Circuit and Sky-high Claws.
	if main.powers_and_bodies.ex15_rage_aura_ignores_colorless(pokemon, attack.get("name","")):
		required_cost = required_cost.filter(func(c): return c != "Colorless")
	if required_cost.size() == 0:
		return 0

	# ISSUE #399: the pool is a list of Energy UNITS, each the list of types that one unit may pay for
	# ("Any" = every type). Before, every TYPE a card listed counted as a separate Energy: one Rainbow
	# Energy (8 types) paid for 8 Energy, so 2 Rainbow + 1 Lightning paid Rocket's Zapdos's 4-Energy
	# Electroburn. Rainbow / Multi / Dark Metal / Crystal Energy are ONE unit with several options; DCE is
	# two Colorless units (main.get_energy_units).
	var pool: Array = []
	# gym1-47 Erika's Oddish Photosynthesis: all energy attached provides Grass instead of usual type
	var photosynthesis_on = main.powers_and_bodies.is_photosynthesis_active(pokemon)
	# NEO1 Wild Growth: Grass Energy on Grass Pokemon counts as 2 Grass
	var wild_growth_on = main.powers_and_bodies.is_wild_growth_active(main.match_effects.is_card_on_opponent_side(pokemon)) and "Grass" in pokemon.get_effective_types()   # AUDIT 2026-11-18 #27
	# MATCH EFFECT: rainbow_energy — every attached energy provides any type
	# (multi-providers like DCE provide that many "Any" units)
	var rainbow_rule_on = main.match_effects.rainbow_energy_active(main.match_effects.is_card_on_opponent_side(pokemon))
	for attached in pokemon.attached_energies:
		var units: Array = main.get_energy_units(attached)
		var n_units: int = maxi(1, units.size())
		if rainbow_rule_on:
			for _i in range(n_units):
				pool.append(["Any"])
		# Charizard Energy Burn: all energy attached to Charizard counts as Fire
		elif main.powers_and_bodies.is_energy_burn_active(pokemon):
			for _i in range(n_units):
				pool.append(["Fire"])
		# EX6 Energy Flame (Charizard ex): all Energy attached to Charizard ex counts as Fire
		elif main.powers_and_bodies.is_ex6_energy_flame_active(pokemon):
			for _i in range(n_units):
				pool.append(["Fire"])
		# EX12 Stages of Evolution (Magmar ex12-21): while Magmar is an Evolved Pokemon, all Energy
		# attached to it are Fire Energy instead of their usual types.
		elif main.powers_and_bodies.is_ex12_stages_fire_active(pokemon):
			for _i in range(n_units):
				pool.append(["Fire"])
		# ECARD1 Burning Energy (Charizard): basic Energy on this side counts as Fire this turn
		elif main.powers_and_bodies.is_ecard1_burning_energy_active(pokemon) and "Special" not in attached.metadata.get("subtypes", []):
			pool.append(["Fire"])
		# ECARD1 Dark Aura (Tyranitar): all Energy attached to Tyranitar counts as Darkness
		elif main.powers_and_bodies.is_ecard1_dark_aura_active(pokemon):
			for _i in range(n_units):
				pool.append(["Darkness"])
		# ECARD3 Rare Metal (Steelix): basic Energy attached to Steelix provides Metal instead
		elif main.powers_and_bodies.is_ecard3_rare_metal_active(pokemon) and "Special" not in attached.metadata.get("subtypes", []):
			pool.append(["Metal"])
		# ECARD3 Prismatic Body (Ditto): basic Energy attached to Ditto provides any 1 type
		elif main.powers_and_bodies.is_ecard3_prismatic_body_active(pokemon) and "Special" not in attached.metadata.get("subtypes", []):
			pool.append(["Any"])
		# ECARD2 Ion Coating (Lanturn): Lightning Energy on this Pokemon counts as Water this turn
		elif pokemon.has_effect("ecard2_ion_coating") and "Lightning" in main.get_energy_provided_by_card(attached):
			pool.append(["Water"])
		elif photosynthesis_on:
			for _i in range(n_units):
				pool.append(["Grass"])
		elif wild_growth_on:
			if "Grass" in main.get_energy_provided_by_card(attached):
				pool.append(["Grass"])
				pool.append(["Grass"])  # Wild Growth: 1 Grass Energy = 2 Grass
			else:
				pool.append_array(units)
		# Ditto Transform: all energy counts as any type
		elif pokemon.is_ditto_transformed:
			for _i in range(units.size()):
				pool.append(["Any"])
		else:
			pool.append_array(units)

	# Pass 1: typed requirements, matched to units so a flexible unit (Rainbow) is never spent on a type a
	# plain unit could have paid (augmenting-path matching - the pools are a handful of cards).
	var typed: Array = required_cost.filter(func(c): return c != "Colorless")
	var colorless_needed: int = required_cost.size() - typed.size()
	var unit_owner: Array = []
	unit_owner.resize(pool.size())
	unit_owner.fill(-1)
	var matched := 0
	for ri in range(typed.size()):
		var seen: Array = []
		seen.resize(pool.size())
		seen.fill(false)
		if _energy_match_try(ri, typed, pool, unit_owner, seen):
			matched += 1
	var unmet: int = typed.size() - matched

	# Pass 2: colorless requirements consume whatever remains
	var left: int = pool.size() - matched
	unmet += maxi(0, colorless_needed - left)
	return unmet


## ISSUE #399: one augmenting-path step of the typed-cost matching in get_unmet_energy_count.
func _energy_match_try(ri: int, typed: Array, pool: Array, unit_owner: Array, seen: Array) -> bool:
	for ui in range(pool.size()):
		if seen[ui]:
			continue
		var unit: Array = pool[ui]
		if not ("Any" in unit or typed[ri] in unit):
			continue
		seen[ui] = true
		if unit_owner[ui] == -1 or _energy_match_try(unit_owner[ui], typed, pool, unit_owner, seen):
			unit_owner[ui] = ri
			return true
	return false

# Checks if the CPU's active can KO the player's active with currently usable attacks (1.11)
func can_cpu_ko_player_active() -> bool:
	if main.opponent_active_pokemon == null or main.player_active_pokemon == null:
		return false

	var cpu_types = main.opponent_active_pokemon.get_effective_types()   # OLD ISSUE 373: Type Shift / Submerge / Eclipse count
	var player_hp = main.player_active_pokemon.current_hp

	for attack in main.opponent_active_pokemon.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, main.opponent_active_pokemon) > 0:
			continue
		var damage_range = main.attack_effects.estimate_attack_damage_range(attack)
		var result = main.calculate_final_damage(damage_range["min"], cpu_types, main.player_active_pokemon, main.opponent_active_pokemon)
		if result["damage"] >= player_hp:
			return true

	return false

# Checks if any bench pokemon is ready or near-ready to attack and can survive a hit (1.13)
func check_viable_bench_attacker() -> bool:
	if main.player_active_pokemon == null or main.opponent_active_pokemon == null:
		return false

	var player_types = main.player_active_pokemon.metadata.get("types", ["Colorless"])

	# Find the player's strongest currently usable attack damage
	var player_max_damage = 0
	for attack in main.player_active_pokemon.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, main.player_active_pokemon) > 0:
			continue
		var damage_range = main.attack_effects.estimate_attack_damage_range(attack)
		var result = main.calculate_final_damage(damage_range["max"], player_types, main.opponent_active_pokemon, main.player_active_pokemon)
		player_max_damage = max(player_max_damage, result["damage"])

	for bench_pokemon in main.opponent_bench:
		var is_ready = false
		for attack in bench_pokemon.metadata.get("attacks", []):
			var unmet = get_unmet_energy_count(attack, bench_pokemon)
			if unmet > 1:
				continue
			# Ready now, or 1 energy away with a matching energy in hand
			if unmet == 0:
				is_ready = true
				break
			for card in main.opponent_hand:
				if card.metadata.get("supertype", "").to_lower() != "energy":
					continue
				var energy_types = main.get_energy_provided_by_card(card)
				var cost = attack.get("cost", [])
				for req in cost:
					if req in energy_types or req == "Colorless":
						is_ready = true
						break
				if is_ready:
					break
			if is_ready:
				break

		if not is_ready:
			continue

		# Check if this bench pokemon would survive the player's strongest attack
		var bench_types = bench_pokemon.metadata.get("types", ["Colorless"])
		var damage_to_bench = main.calculate_final_damage(player_max_damage, player_types, bench_pokemon, main.player_active_pokemon)
		if bench_pokemon.current_hp > damage_to_bench["damage"]:
			return true

	return false

# ISSUE #440: TRANSFORM IS A MOVING TARGET. A Fossil Ditto is always a copy of whatever is
# across from it, so the player's Ditto the CPU sees NOW (a copy of the CPU's current
# Active) is not the Ditto a Benched Pokemon would meet -- that one copies the newcomer:
# its HP, types, Weakness, Resistance and attacks. Every "how would X do as my Active"
# question asks these two instead of reading the board as it stands.
func _is_cpu_side(p: card_object) -> bool:
	return p != null and (p == main.opponent_active_pokemon or p in main.opponent_bench)


## The player's Pokemon `foe` (default: the Defending Pokemon) as the CPU's `candidate` would face it.
func _foe_vs(candidate: card_object, foe: card_object = null) -> card_object:
	if foe == null:
		foe = main.player_active_pokemon
	if foe == null or candidate == null or not _is_cpu_side(candidate) or _is_cpu_side(foe):
		return foe
	return main.powers_and_bodies.project_ditto(foe, candidate)


## The CPU's own `p` as it would be against `foe` -- a Benched Fossil Ditto is a 50 HP card with
## no attacks until it comes in and copies the Defending Pokemon.
func _self_vs(p: card_object, foe: card_object = null) -> card_object:
	if foe == null:
		foe = main.player_active_pokemon
	if p == null or foe == null or not _is_cpu_side(p) or _is_cpu_side(foe):
		return p
	return main.powers_and_bodies.project_ditto(p, foe)


# R.2, R.4: Evaluates whether the energy cost of retreating is worth paying
func _any_bench_survives_player_attack() -> bool:
	if main.player_active_pokemon == null:
		return true
	for real_bench in main.opponent_bench:
		var foe: card_object = _foe_vs(real_bench)   # ISSUE #440
		var bench_pokemon: card_object = _self_vs(real_bench)
		var player_types = foe.metadata.get("types", ["Colorless"])
		var bench_hp = bench_pokemon.current_hp
		var bench_would_die = false
		for p_attack in foe.metadata.get("attacks", []):
			if get_unmet_energy_count(p_attack, foe) > 0:
				continue
			var p_range = main.attack_effects.estimate_attack_damage_range(p_attack, foe, bench_pokemon)
			var p_result = main.calculate_final_damage(p_range["min"], player_types, bench_pokemon, foe)
			if p_result["damage"] >= bench_hp:
				bench_would_die = true
				break
		if not bench_would_die:
			return true
	return false

# ISSUE #70: the best damage `pokemon` can deal to `target` THIS turn with a currently-affordable
# attack (0 unmet energy). Uses the conservative minimum roll. Returns 0 if it cannot attack.
func _best_usable_damage_against(pokemon: card_object, target: card_object) -> int:
	if pokemon == null or target == null:
		return 0
	var real_target: card_object = target
	target = _foe_vs(pokemon, target)   # ISSUE #440
	pokemon = _self_vs(pokemon, real_target)
	var types = pokemon.metadata.get("types", ["Colorless"])
	var best = 0
	for attack in pokemon.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, pokemon) > 0:
			continue
		var rng = main.attack_effects.estimate_attack_damage_range(attack, pokemon, target)
		var result = main.calculate_final_damage(rng["min"], types, target, pokemon)
		best = max(best, result["damage"])
	return best

# ISSUE #64/#65: the player Active's effective damage against `target` with any currently-usable
# attack, respecting `target`'s current Defender count. use_max picks the max roll (worst case for
# the CPU) vs the min roll (the guaranteed floor).
func _player_effective_damage_against(target: card_object, use_max: bool) -> int:
	if main.player_active_pokemon == null or target == null:
		return 0
	var foe: card_object = _foe_vs(target)   # ISSUE #440
	target = _self_vs(target)
	var ptypes = foe.metadata.get("types", ["Colorless"])
	var best = 0
	for attack in foe.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, foe) > 0:
			continue
		var rng = main.attack_effects.estimate_attack_damage_range(attack, foe, target)
		var roll = rng["max"] if use_max else rng["min"]
		var result = main.calculate_final_damage(roll, ptypes, target, foe)
		best = max(best, result["damage"])
	return best

# ISSUE #64: the player Active's maximum damage against `target` with any currently-usable attack.
func _player_max_damage_against(target: card_object) -> int:
	return _player_effective_damage_against(target, true)

# ISSUE #70: a benched Pokemon that is a clear OFFENSIVE upgrade over the current Active against the
# player's Active — it survives coming in and deals meaningfully more damage (≥+20 and ≥1.5×). Null if none.
func _offensive_retreat_target() -> card_object:
	if main.opponent_active_pokemon == null or main.player_active_pokemon == null:
		return null
	# OLD ISSUE 373: take the Knock Out — the Active can't, a Benched Pokémon can (and the retreat leaves Energy to pay).
	var ko_sub := _cpu_bench_ko_retreat_target()
	if ko_sub != null:
		return ko_sub
	var walled_sub := _cpu_walled_retreat_target()   # ISSUE #411
	if walled_sub != null:
		return walled_sub
	var active_damage = _best_usable_damage_against(main.opponent_active_pokemon, main.player_active_pokemon)
	# ISSUE #327: damage past a Knock Out is worth nothing -- if the Active already KOs, no Benched
	# Pokémon hits "harder" in any way that matters (Hitmonchan's Jab vs a 10 HP Ekans: it paid 2
	# Energy to retreat into Mewtwo for the bigger number).
	if active_damage >= _player_active_hp_to_ko():   # ISSUE #371: counts the player's Poison/Burn tick
		return null
	var best: card_object = null
	var best_damage = active_damage
	for bench_pokemon in main.opponent_bench:
		if _is_guaranteed_ko_by(bench_pokemon, main.player_active_pokemon):
			continue
		# ISSUE #365: a person doesn't swap a Pokémon that Resists the Defender for one that's Weak to
		# it just to hit a bit harder -- only when the newcomer Knocks Out straight away.
		if _type_matchup_worse(main.opponent_active_pokemon, bench_pokemon, main.player_active_pokemon) \
				and _best_usable_damage_against(bench_pokemon, main.player_active_pokemon) < _player_active_hp_to_ko():
			continue
		var bench_damage = _best_usable_damage_against(bench_pokemon, main.player_active_pokemon)
		if bench_damage >= active_damage + int(CpuWeights.g("retreat.offensive_gain", 20.0)) and bench_damage >= int(active_damage * CpuWeights.g("retreat.offensive_ratio", 1.5)) + 1 and bench_damage > best_damage:
			best = bench_pokemon
			best_damage = bench_damage
	return best

## ISSUE #411: is the CPU's Active WALLED by the Defending Pokemon - it has damaging attacks, but every one of them
## (even with Energy it doesn't have yet) is cut to 0 (Invisible Wall vs Psyburn, a Harden-style threshold...)?
## Then attaching more Energy or a setup attack (Energy Absorption) never gets anywhere.
func _cpu_active_walled(me: card_object, foe: card_object) -> bool:
	if me == null or foe == null:
		return false
	var any_damaging := false
	for attack in me.metadata.get("attacks", []):
		var rng: Dictionary = main.attack_effects.estimate_attack_damage_range(attack, me, foe)
		var hi: int = int(rng.get("max", 0))
		if hi <= 0:
			continue
		any_damaging = true
		# ISSUE #558: judged on the AVERAGE roll, not all-heads luck. Baltoy's Doubleslap (20x2 coins) into Latias δ's
		# -30 Psychic Resistance only hurts on 2 heads (10 damage, 1 in 4) - that's still a wall, and Oddish δ's sure
		# Tackle behind it is the better Active.
		var avg: int = int(rng.get("expected", hi))
		if int(main.calculate_final_damage(avg, me.get_effective_types(), foe, me).get("damage", 0)) > 0:
			return false
		if hi > avg and int(main.calculate_final_damage(hi, me.get_effective_types(), foe, me).get("damage", 0)) > 0:
			pass
	return any_damaging

## ISSUE #411: the Benched Pokemon to bring in when the Active is walled - the one that does the most damage it can
## use now (anything above 0 beats a wall), and isn't walked into a guaranteed Knock Out. Null if none / not walled.
func _cpu_walled_retreat_target() -> card_object:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if not _cpu_active_walled(me, foe):
		return null
	var best: card_object = null
	var best_dmg := 0
	for b in main.opponent_bench:
		if _is_guaranteed_ko_by(b, foe):
			continue
		var d := _best_usable_damage_against(b, foe)
		if d > best_dmg:
			best_dmg = d
			best = b
	if best != null:
		pass
	return best

# ISSUE #371: the damage the CPU's attack needs to Knock Out the player's Active this turn -- its HP
# less the Poison/Burn it is certain to take at the end of this turn (a KO there still gives the Prize).
func _player_active_hp_to_ko() -> int:
	var foe = main.player_active_pokemon
	if foe == null:
		return 0
	return maxi(0, foe.current_hp - status_damage_before_next_attack(foe, false))

# ISSUE #365: is `incoming` a worse Weakness/Resistance matchup against `foe` than `current`? Weak to
# it where `current` isn't, or `current` Resists it and `incoming` doesn't.
func _type_matchup_worse(current: card_object, incoming: card_object, foe: card_object) -> bool:
	if current == null or incoming == null or foe == null:
		return false
	var foe_types: Array = foe.get_effective_types()
	# ISSUE #440: a Transform Ditto across the table changes type with whoever comes in.
	var foe_in: card_object = _foe_vs(incoming, foe)
	var in_types: Array = foe_in.get_effective_types()
	var me_in: card_object = _self_vs(incoming, foe)
	var weak_cur := _has_type_entry(current, "weaknesses", foe_types)
	var weak_in := _has_type_entry(me_in, "weaknesses", in_types)
	if weak_in and not weak_cur:
		return true
	return _has_type_entry(current, "resistances", foe_types) and not _has_type_entry(me_in, "resistances", in_types)

func _has_type_entry(p: card_object, key: String, types: Array) -> bool:
	for e in p.metadata.get(key, []):
		if e is Dictionary and e.get("type", "") in types:
			return true
	return false

# ISSUE #366: has the CPU already moved a different Pokémon into its Active spot this turn (Switch,
# a retreat, an effect)? Then it doesn't change it again -- back-and-forth swaps waste the turn.
func _cpu_active_changed_this_turn() -> bool:
	if _turn_start_active == null or not is_instance_valid(_turn_start_active):
		return false
	if main.opponent_active_pokemon != _turn_start_active:
		return true
	return false

# OLD ISSUE 373: a Benched Pokémon that Knocks Out the player's Active this turn when the Active itself can't.
func _cpu_bench_ko_retreat_target() -> card_object:
	var foe = main.player_active_pokemon
	var me = main.opponent_active_pokemon
	if foe == null or me == null:
		return null
	# ISSUE #371: the Active "Knocks Out" when its hit plus the player's own Poison/Burn tick at the end
	# of this turn finishes the job (Weedle's 10 on a Poisoned 20 HP Farfetch'd) -- no retreat for that.
	var foe_hp: int = _player_active_hp_to_ko()
	if _best_usable_damage_against(me, foe) >= foe_hp:
		if foe_hp < foe.current_hp:
			pass
		return null
	var best: card_object = null
	var best_hp := -1
	for bp in main.opponent_bench:
		# ISSUE #440: a Transform Ditto has the newcomer's HP once it comes in.
		var pf: card_object = _foe_vs(bp, foe)
		var need: int = foe_hp if pf == foe else maxi(0, pf.current_hp - status_damage_before_next_attack(pf, false))
		if _best_usable_damage_against(bp, foe) >= need and bp.current_hp > best_hp:
			best = bp
			best_hp = bp.current_hp
	return best

# ISSUE #64: true if a benched Pokemon would survive the player's attack meaningfully better than the
# current Active (higher HP-after-hit margin). Retreating into an equally/worse-doomed Pokemon is pointless.
func _retreat_improves_survival() -> bool:
	if main.opponent_active_pokemon == null:
		return false
	var active_margin = main.opponent_active_pokemon.current_hp - _player_max_damage_against(main.opponent_active_pokemon)
	for bench_pokemon in main.opponent_bench:
		var bench_margin = bench_pokemon.current_hp - _player_max_damage_against(bench_pokemon)
		if bench_margin > active_margin:
			return true
	return false

# ISSUE #64: true if any non-doomed benched Pokemon can already attack the player's Active — used to
# justify swapping an idle (can't-attack) Active out.
func _bench_attacker_available() -> bool:
	for bench_pokemon in main.opponent_bench:
		if main.player_active_pokemon != null and _is_guaranteed_ko_by(bench_pokemon, main.player_active_pokemon):
			continue
		if _best_usable_damage_against(bench_pokemon, main.player_active_pokemon) > 0:
			return true
	return false

# Scores all (pokemon, energy_card) pairs and attaches the best one (Phase 0, 2, 3)
func evaluate_opponents_start_setup_pokemon_choices(basic_pokemon: card_object, hand: Array) -> Dictionary:
	var total_score = 0.0
	var score_breakdown = []
	
	# Apply all 5 criteria
	var criterion_1 = criterion_1_single_energy_attack(basic_pokemon)
	total_score += criterion_1.get("score_change", 0)
	score_breakdown.append(criterion_1.get("reason", ""))
	
	var criterion_2 = criterion_2_evolution_available(basic_pokemon, hand)
	total_score += criterion_2.get("score_change", 0)
	score_breakdown.append(criterion_2.get("reason", ""))
	
	var criterion_3 = criterion_3_energy_type_match(basic_pokemon, hand)
	total_score += criterion_3.get("score_change", 0)
	score_breakdown.append(criterion_3.get("reason", ""))
	
	var criterion_4 = criterion_4_pokemon_hp(basic_pokemon)
	total_score += criterion_4.get("score_change", 0)
	score_breakdown.append(criterion_4.get("reason", ""))
	
	var criterion_5 = criterion_5_attack_damage(basic_pokemon)
	total_score += criterion_5.get("score_change", 0)
	score_breakdown.append(criterion_5.get("reason", ""))

	var criterion_6 = criterion_6_bench_duplicate(basic_pokemon, hand)
	total_score += criterion_6.get("score_change", 0)
	score_breakdown.append(criterion_6.get("reason", ""))

	return {
		"pokemon_name": basic_pokemon.metadata.get("name", "Unknown"),
		"total_score": total_score,
		"breakdown": score_breakdown
	}

# Evaluates all basic pokemon, returns highest scorer as active and next 3 as bench
func select_opponent_pokemon_for_setup(hand: Array) -> Dictionary:
	var all_basic_pokemon = main.get_all_basic_pokemon(hand)
	
	if all_basic_pokemon.size() == 0:
		print("Error: No basic pokemon found in hand")
		return {"active": null, "bench": []}
	
	# Score all basic pokemon
	var scored_pokemon = []
	for pokemon in all_basic_pokemon:
		var evaluation = evaluate_opponents_start_setup_pokemon_choices(pokemon, hand)
		scored_pokemon.append({
			"pokemon": pokemon,
			"score": evaluation.get("total_score", 0),
			"breakdown": evaluation.get("breakdown", [])
		})
	
	# Sort by score (highest first)
	scored_pokemon.sort_custom(func(a, b): return a["score"] > b["score"])
	
	# First is active, next up to 3 are bench
	var active_pokemon = scored_pokemon[0]["pokemon"]
	var bench_pokemon = []
	for i in range(1, min(4, scored_pokemon.size())):
		bench_pokemon.append(scored_pokemon[i]["pokemon"])
	
	# Print results
	print("Opponent AI selected active: " + active_pokemon.metadata.get("name", "Unknown") + " (Score: " + str(int(scored_pokemon[0]["score"])) + ")")
	for reason in scored_pokemon[0]["breakdown"]:
		print("  - " + reason)
		
	print("__________________________________________________________________")
	
	print("Opponent AI selected " + str(bench_pokemon.size()) + " bench pokemon")
	for i in range(bench_pokemon.size()):
		print("  " + str(i + 1) + ". " + bench_pokemon[i].metadata.get("name", "Unknown") + " (Score: " + str(int(scored_pokemon[i + 1]["score"])) + ")")
		for reason in scored_pokemon[i+1]["breakdown"]:
			print("  - " + reason)
			
		print("__________________________________________________________________")
		
	return {
		"active": active_pokemon,
		"bench": bench_pokemon
	}

# PRIORITY CRITERION #1: Single energy attack check
# If pokemon can attack for only 1 energy: big boost (+100)
# If all attacks need 2+ energy: penalty (-50)
func criterion_1_single_energy_attack(basic_pokemon: card_object) -> Dictionary:
	var min_cost_attack = get_minimum_cost_attack(basic_pokemon)
	
	if min_cost_attack.is_empty():
		return {"score_change": 0, "reason": "No attacks found"}
	
	var min_cost = min_cost_attack.get("cost", 999)
	
	if min_cost == 1:
		return {
			"score_change": CpuWeights.g("setup.one_energy_attack", 100.0),
			"reason": "Can attack for only 1 energy. (+100 points)"
		}
	else:
		return {
			"score_change": CpuWeights.g("setup.no_one_energy_attack", -50.0),
			"reason": "Minimum attack cost is " + str(min_cost) + " energy. (-50 points)"
		}

# PRIORITY CRITERION #2: Check for evolution paths (Stage 1 and Stage 2)
# For Each Stage 1 evolution in hand that can evolve from the basic (+100)
# If there is a stage 1 that then also has a Stage 2 evolution then additional (+100)
func criterion_2_evolution_available(basic_pokemon: card_object, hand: Array) -> Dictionary:
	var score_change = 0.0
	var reason = "No evolutions in hand (+0)"
	var stage_1_list = []
	var has_stage_2_chain = false
	
	# Find all Stage 1 evolutions for this basic pokemon
	for card in hand:
		if card.metadata.has("subtypes") and card.metadata["subtypes"].has("Stage 1"):
			if main.can_evolve_from(card, basic_pokemon):
				stage_1_list.append(card)
				score_change += CpuWeights.g("setup.stage1_in_hand", 100.0)
	
	# Check if ANY of the Stage 1s has a Stage 2 evolution (only count once)
	if stage_1_list.size() > 0:
		for stage_1 in stage_1_list:
			if main.has_evolution(stage_1, hand, "Stage 2"):
				has_stage_2_chain = true
				break
		
		if has_stage_2_chain:
			score_change += CpuWeights.g("setup.stage2_chain", 100.0)
			reason = "Has " + str(stage_1_list.size()) + " Stage 1(s) with Stage 2 chain. (+"+str(score_change) +" points)"
		else:
			reason = "Has " + str(stage_1_list.size()) + " Stage 1 evolution(s) (+"+str(score_change) +" points)"
	
	return {
		"score_change": score_change,
		"reason": reason
	}
	
# PRIORITY CRITERION #3: Check if basic energy types in hand match pokemon type
# Pokemon type matches available basic energy: +30 per matching energy card
# Colorless pokemon: +15 per basic energy card in hand (flexible but lower priority)
# Pokemon type does NOT match available basic energy: -150
func criterion_3_energy_type_match(basic_pokemon: card_object, hand: Array) -> Dictionary:
	var pokemon_type = main.get_pokemon_type(basic_pokemon)
	
	# Count basic energy cards in hand
	var basic_energies_in_hand = []
	for card in hand:
		if main.is_basic_energy_card(card):
			basic_energies_in_hand.append(card)
	
	# If no basic energies at all, no match possible
	if basic_energies_in_hand.is_empty():
		return {
			"score_change": 0,
			"reason": "No basic energy cards in hand"
		}
	
	# Handle Colorless pokemon - gets +20 per basic energy available
	if pokemon_type == "Colorless":
		var score_bonus = CpuWeights.g("setup.colorless_per_energy", 15.0) * basic_energies_in_hand.size()
		return {
			"score_change": score_bonus,
			"reason": "Colorless type - " + str(basic_energies_in_hand.size()) + " basic energies available (+"+str(score_bonus) +" points)"
		}
	
	# For typed pokemon, count matching energies
	var matching_energy_count = 0
	for energy_card in basic_energies_in_hand:
		var energy_type = main.get_energy_type_from_card(energy_card)
		if energy_type == pokemon_type:
			matching_energy_count += 1
	
	# If matching energies found
	if matching_energy_count > 0:
		var score_bonus = CpuWeights.g("setup.per_matching_energy", 30.0) * matching_energy_count
		return {
			"score_change": score_bonus,
			"reason": "Has " + str(matching_energy_count) + " " + pokemon_type + " energy card(s) (+"+str(score_bonus) +" points)"
		}
	
	# No matching energy found
	return {
		"score_change": CpuWeights.g("setup.no_matching_energy", -150.0),
		"reason": "No matching " + pokemon_type + " energy in hand (-150 points)"
	}	
	
# PRIORITY CRITERION #4: Higher HP is more durable and valuable
# Score = HP * 2
# e.g 50HP = +60
# e.g 100HP = +150
func criterion_4_pokemon_hp(basic_pokemon: card_object) -> Dictionary:
	var hp = main.get_pokemon_hp(basic_pokemon)
	var score_bonus = hp * CpuWeights.g("setup.hp_mult", 2.0)
	
	return {
		"score_change": score_bonus,
		"reason": "HP: " + str(hp) + " (+" + str(int(score_bonus)) + " points)"
	}
	
# PRIORITY CRITERION #5: Damage output potential (either 1 bonus or 2 bonuses if more than 1 attack)
# 1-energy attack damage: damage * 3 (immediate threat). e.g 10 = +30, 20 = +60, 30 = +90
# Efficiency bonus (only if 2+ attacks): (highest_damage / energy_cost) * 3. e.g 4*Energy for 80 damage = +60
func criterion_5_attack_damage(basic_pokemon: card_object) -> Dictionary:
	if not basic_pokemon.metadata.has("attacks") or basic_pokemon.metadata["attacks"].size() == 0:
		return {
			"score_change": 0,
			"reason": "No attacks available"
		}
	
	var attack_count = basic_pokemon.metadata["attacks"].size()
	var score_bonus = 0.0
	var reason_parts = []
	
	# Check for 1-energy attack damage
	var min_cost_attack = get_minimum_cost_attack(basic_pokemon)
	if not min_cost_attack.is_empty() and min_cost_attack.get("cost") == 1:
		var one_energy_damage = min_cost_attack.get("damage", 0)
		var one_energy_bonus = one_energy_damage * CpuWeights.g("setup.one_energy_damage_mult", 3.0)
		score_bonus += one_energy_bonus
		reason_parts.append(str(one_energy_damage) + " damage at 1 energy (+" + str(one_energy_bonus) + " points)")
		
		# Check if the lowest cost attack has an effect (additional text)
		var attack_text = min_cost_attack.get("text", "")
		var attack_penalty = get_attack_text_penalty(attack_text, basic_pokemon.metadata.get("name", ""))
		
		if attack_penalty < 0:
			score_bonus += attack_penalty
			reason_parts.append("1-energy attack has penalty (" + str(attack_penalty) + " points)")
		elif attack_text != "":
			score_bonus += 20.0
			reason_parts.append("1-energy attack has beneficial effect (+20 points)")
	

	# Check if the lowest cost attack has an effect (additional text)	
	# Only add efficiency bonus if pokemon has 2+ attacks
	if attack_count >= 2:
		var max_attack = get_maximum_damage_attack(basic_pokemon)
		var max_damage = max_attack.get("damage", 0)
		var max_cost = max_attack.get("cost", 1)
		var attack_text = max_attack.get("text", "")
		
		# Check if highest damage attack has an effect
		var attack_penalty = get_attack_text_penalty(attack_text, basic_pokemon.metadata.get("name", ""))
		
		if attack_penalty < 0:
			score_bonus += attack_penalty
			reason_parts.append("Highest damage attack has penalty (" + str(attack_penalty) + " points)")
		elif attack_text != "":
			score_bonus += 20.0
			reason_parts.append("Highest damage attack has beneficial effect (+20 points)")
		
		# Only calculate efficiency if there's actual damage
		if max_damage > 0:
			var efficiency = float(max_damage) / float(max_cost)
			var efficiency_bonus = efficiency * CpuWeights.g("setup.efficiency_mult", 3.0)
			score_bonus += efficiency_bonus
			reason_parts.append("highest damage efficiency " + str(max_damage) + "/" + str(max_cost) + " energy (+" + str(efficiency_bonus) + " points)")
	
	var reason = "Damage: " + ", ".join(reason_parts)

	return {
		"score_change": score_bonus,
		"reason": reason
	}

# PRIORITY CRITERION #6: Penalise benching a Pokémon that already has copies on the Bench
# (dead weight — duplicate Pokémon can't all attack), unless a synergy effect on the field
# benefits from stacking that species (e.g. Nidoqueen's "20 more damage for each Nidoking
# you have in play", Magnemite-line Bench-count attacks, delta-species-count attacks).
# -75 per existing copy on the Bench, flipped to +75 per copy if synergy is detected.
func criterion_6_bench_duplicate(basic_pokemon: card_object, hand: Array) -> Dictionary:
	var name = basic_pokemon.metadata.get("name", "")
	var duplicate_count = 0
	for card in main.opponent_bench:
		if card.metadata.get("name", "") == name:
			duplicate_count += 1

	if duplicate_count == 0:
		return {"score_change": 0, "reason": "No duplicates of " + name + " already on Bench (+0)"}

	# ISSUE #2: if any synergy effect on the field benefits from stacking this species,
	# apply a FLAT +300 (not a per-copy amount) so a stack-payoff Pokémon comfortably
	# clears the bench-play thresholds (e.g. 350 for a 3-Pokémon bench). Otherwise keep
	# the per-copy dead-weight penalty (duplicates that can't all attack).
	if has_species_stacking_synergy(basic_pokemon, hand):
		return {
			"score_change": 300.0,
			"reason": "Already have " + str(duplicate_count) + " " + name + " on Bench, and a field effect benefits from the stack (flat +300 points)"
		}

	var magnitude = CpuWeights.g("setup.duplicate_penalty", 75.0) * duplicate_count
	return {
		"score_change": -magnitude,
		"reason": "Already have " + str(duplicate_count) + " " + name + " on Bench (-" + str(magnitude) + " points)"
	}

# Checks hand + bench + active for any attack/ability text that scales off how many
# copies of this Pokémon's species (by name), or of delta-species Pokémon in general,
# are in play — e.g. "for each Nidoking you have in play", "for each Magnemite ... on
# your Bench", "for each Pokémon you have in play that has δ on its card".
func has_species_stacking_synergy(basic_pokemon: card_object, hand: Array) -> bool:
	var raw_name = basic_pokemon.metadata.get("name", "")
	var is_delta = "δ" in raw_name
	var name = raw_name.replace(" δ", "").replace("δ", "").strip_edges()

	# ISSUE #2: scan the candidate itself, the whole hand, the entire Bench AND the Active
	# Pokémon's own attack/ability text — a stacking payoff can live on any of them
	# (e.g. Magnemite's own Bench-count attack, or a separate Nidoqueen already Active).
	var cards_to_check = []
	cards_to_check.append(basic_pokemon)
	cards_to_check.append_array(hand)
	cards_to_check.append_array(main.opponent_bench)
	if main.opponent_active_pokemon != null:
		cards_to_check.append(main.opponent_active_pokemon)

	for card in cards_to_check:
		var texts = []
		for attack in card.metadata.get("attacks", []):
			texts.append(str(attack.get("text", "")))
		for ability in card.metadata.get("abilities", []):
			texts.append(str(ability.get("text", "")))

		for text in texts:
			if text == "":
				continue
			var lower_text = text.to_lower()

			if is_delta and "has δ on its card" in text:
				return true

			if name != "" and name in text:
				var counts_stack = "for each" in lower_text or "you have in play" in lower_text or "on your bench" in lower_text
				var scales_effect = "more damage" in lower_text or "less damage" in lower_text or "less to retreat" in lower_text
				if counts_stack and scales_effect:
					return true

	return false

# Helper function to check attack text for negative self-inflicted effects
# Only penalizes exact patterns where energy is discarded from the attacking pokemon
# Returns the penalty score (negative value) if found, 0 if no penalty
func evaluate_evolution_pair(evo_card: card_object, target: card_object) -> Dictionary:
	var score = 0.0
	var reasons = []

	# HP improvement: new max HP minus target's CURRENT HP (accounts for damage taken)
	var current_hp = target.current_hp
	var new_max_hp = int(evo_card.metadata.get("hp", "0"))
	var hp_gain = new_max_hp - current_hp
	score += hp_gain * 1.5
	reasons.append("HP gain: +" + str(hp_gain) + " (+" + str(hp_gain * 1.5) + " pts)")

	# Attack improvement: compare best damage output
	var old_best = get_maximum_damage_attack(target)
	var new_best = get_maximum_damage_attack(evo_card)
	var old_damage = old_best.get("damage", 0)
	var new_damage = new_best.get("damage", 0)
	var damage_gain = new_damage - old_damage
	score += damage_gain * 2.0
	reasons.append("Damage gain: +" + str(damage_gain) + " (+" + str(damage_gain * 2.0) + " pts)")

	# Energy compatibility: does target's attached energy satisfy any of the evolved form's attack costs
	var has_usable_attack_after = false
	for attack in evo_card.metadata.get("attacks", []):
		if main.check_attack_requirements(attack, target):
			has_usable_attack_after = true
			break
	if has_usable_attack_after:
		score += 150.0
		reasons.append("Can attack immediately after evolving (+150 pts)")

	# ISSUE #37 FIX: penalise a POINTLESS, tempo-losing evolution. If ALL of these hold there's no
	# benefit to evolving this turn (e.g. a healthy Charmeleon with 2 Fire that can already attack,
	# facing a Rattata that can't threaten it, evolving into a Charizard that needs 4 Energy):
	#   1) Energy attachment is already used up this turn (can't pay a bigger cost now)
	#   2) The pre-evolution can already attack right now
	#   3) The evolved form CAN'T attack after evolving AND costs more Energy (higher requirement)
	#   4) The pre-evolution is not guaranteed OR potentially KO'd next turn (so its HP is fine)
	# EVOLUTION_WASTE_PENALTY is tweakable — large enough to overcome the HP/damage-gain bonuses.
	const EVOLUTION_WASTE_PENALTY := -250.0
	var energy_done_36: bool = main.opponent_energy_played_this_turn
	var target_can_attack_now := false
	for attack in target.metadata.get("attacks", []):
		if main.check_attack_requirements(attack, target):
			target_can_attack_now = true
			break
	# Cheapest attack cost of each form (higher evolved cost = higher Energy requirement)
	var target_min_cost := 9999
	for a in target.metadata.get("attacks", []):
		target_min_cost = min(target_min_cost, int(a.get("convertedEnergyCost", 0)))
	var evo_min_cost := 9999
	for a in evo_card.metadata.get("attacks", []):
		evo_min_cost = min(evo_min_cost, int(a.get("convertedEnergyCost", 0)))
	var evolved_higher_cost := evo_min_cost > target_min_cost
	# Not under KO threat next turn (only well-defined for the Active; a benched target is treated
	# as safe since it isn't the one being attacked).
	var under_threat_36 := false
	if target.current_location == "active":
		var threats_36 = evaluate_ko_threats()
		under_threat_36 = threats_36["cpu_active_guaranteed_ko"] or threats_36["cpu_active_potential_ko"]
	if energy_done_36 and target_can_attack_now and (not has_usable_attack_after) and evolved_higher_cost and (not under_threat_36):
		score += EVOLUTION_WASTE_PENALTY
		reasons.append("Pointless evolution — can attack now, can't after, energy spent, not under threat (" + str(EVOLUTION_WASTE_PENALTY) + " pts)")

	# ISSUE #330: the Active can Knock Out the Defending Pokémon right now (PlusPowers counted), but
	# the evolved form can't attack this turn -- evolving throws the sure KO away (Spearow + PlusPower
	# vs a 20 HP Pikachu, evolved into a Fearow with 1 Energy). "Can't attack" allows for the one
	# Energy still to be attached this turn, if there is one in hand.
	const EVOLUTION_LOSES_KO_PENALTY := -600.0
	if target == main.opponent_active_pokemon and main.player_active_pokemon != null \
			and _cpu_can_ko_now(main.player_active_pokemon):
		var evo_may_attack: bool = has_usable_attack_after
		if not evo_may_attack and not energy_done_36 \
				and main.opponent_hand.any(func(c): return c.metadata.get("supertype", "") == "Energy"):
			for attack in evo_card.metadata.get("attacks", []):
				if get_unmet_energy_count(attack, target) <= 1:
					evo_may_attack = true
					break
		if not evo_may_attack:
			score += EVOLUTION_LOSES_KO_PENALTY
			reasons.append("Would give up a sure Knock Out this turn (" + str(EVOLUTION_LOSES_KO_PENALTY) + " pts)")

	# CPU v2: evolving cures every Special Condition - worth most when it lets a Paralyzed / Asleep Active attack.
	if CpuWeights.on("rule.v2_locks") and target == main.opponent_active_pokemon and (target.special_condition != "" or target.is_poisoned or target.is_burned):
		var cure := 60.0 + (60.0 if target.special_condition in ["Paralyzed", "Asleep"] and has_usable_attack_after else 0.0)
		score += cure
		reasons.append("Evolving cures " + (target.special_condition if target.special_condition != "" else "Poison/Burn") + " (+" + str(cure) + " pts)")

	# Active pokemon bonus: evolving the active is more urgent
	if target.current_location == "active":
		score += 75.0
		reasons.append("Target is active pokemon (+75 pts)")

	# Existing energy investment: more attached energy means more value preserved
	var energy_count = target.attached_energies.size()
	if energy_count > 0:
		score += energy_count * 25.0
		reasons.append("Target has " + str(energy_count) + " energy attached (+" + str(energy_count * 25.0) + " pts)")

	# Future evolution chain: check hand, deck, and prize cards
	var has_next_stage_in_hand = false
	var has_next_stage_in_deck_or_prizes = false
	for card in main.opponent_hand:
		if card != evo_card and main.can_evolve_from(card, evo_card):
			has_next_stage_in_hand = true
			break
	if not has_next_stage_in_hand:
		for card in main.opponent_deck + main.opponent_prize_cards:
			if main.can_evolve_from(card, evo_card):
				has_next_stage_in_deck_or_prizes = true
				break
	if has_next_stage_in_hand:
		score += 120.0
		reasons.append("Next evolution stage in hand (+120 pts)")
	elif has_next_stage_in_deck_or_prizes:
		score += 40.0
		reasons.append("Next evolution stage in deck or prizes (+40 pts)")

	return {
		"score": score,
		"evo_card": evo_card,
		"target": target,
		"reasons": reasons
	}
			
# Computes all Phase 1 helper evaluations and returns them as a dictionary
func get_attack_text_penalty(attack_text: String, pokemon_name: String) -> int:
	if attack_text == "":
		return 0
	
	var text = attack_text
	
	# Check for "discard all" attached to THIS pokemon (-70)
	if ("Discard all Energy cards attached to " + pokemon_name in text) or \
	   ("Discard all basic Energy cards attached to " + pokemon_name in text) or \
	   ("Discard all" in text and "Energy cards attached to " + pokemon_name in text):
		return -70
	
	# Check for "discard 3" attached to THIS pokemon (-50)
	if ("Discard 3 Energy cards attached to " + pokemon_name in text) or \
	   ("Discard 3 basic Energy cards attached to " + pokemon_name in text) or \
	   ("Discard 3" in text and "Energy cards attached to " + pokemon_name in text):
		return -50
	
	# Check for "discard 2" attached to THIS pokemon (-30)
	if ("Discard 2 Energy cards attached to " + pokemon_name in text) or \
	   ("Discard 2 basic Energy cards attached to " + pokemon_name in text) or \
	   ("Discard 2" in text and "Energy cards attached to " + pokemon_name in text):
		return -30
	
	# Check for "discard 1" or "discard a" attached to THIS pokemon (-10)
	if ("Discard 1" in text and "Energy card attached to " + pokemon_name in text) or \
	   ("Discard a" in text and "Energy card attached to " + pokemon_name in text) or \
	   ("Discard a basic Energy card attached to " + pokemon_name in text):
		return -10
	
	# Check for damage reduction effects (-20)
	if "damage minus" in text.to_lower():
		return -20
	
	# Check for self-damage effects (X damage to itself = -X*0.5)
	if pokemon_name in text and "damage to itself" in text.to_lower():
		var pattern = "does "
		var lower_text = text.to_lower()
		var start_index = lower_text.find(pattern)
		
		if start_index != -1:
			start_index += pattern.length()
			var number_str = ""
			for i in range(start_index, lower_text.length()):
				var numericalchar = lower_text[i]
				if numericalchar.is_valid_int():
					number_str += numericalchar
				elif number_str != "":
					break
			
			if number_str != "":
				var damage = int(number_str)
				var penalty = int(damage * 0.5)
				return -penalty
	
	return 0

# Criterion 2 is used simply just to check which cards have an evolution available at all. However,
# This scores each pairing (evolution_card, target_pokemon) for CPU evolution decisions, not just to check if there is one at all.
# ISSUE #23b: does the CPU's Active have a usable attack (unmet == 0) whose minimum damage would
# guarantee-KO the player's current Active this turn? Used to avoid retreating when we can just win
# the exchange by attacking.
func _cpu_active_can_ko_player_active(active_data: Dictionary) -> bool:
	if main.player_active_pokemon == null:
		return false
	var player_hp = _player_active_hp_to_ko()   # ISSUE #371: counts the player's Poison/Burn tick
	for attack in active_data.get("attack_data", []):
		if attack.get("unmet", 999) == 0 and attack.get("damage_min", 0) >= player_hp:
			return true
	return false

## ISSUE #573 / #581: the retreat reasons below, then the stay-and-fight veto - a person stays in when this turn's Energy
## unlocks a sure Knock Out, or when the threat may not land and the Pokémon coming up couldn't attack this turn.
func evaluate_retreat_reasons(cpu_eval: Dictionary) -> bool:
	if not _evaluate_retreat_reasons_raw(cpu_eval):
		return false
	var _stay := _cpu_stay_and_fight_reason(cpu_eval)
	if _stay != "":
		return false
	return true

func _evaluate_retreat_reasons_raw(cpu_eval: Dictionary) -> bool:
	var active_key = main.opponent_active_pokemon.get_instance_id()
	var active_data = cpu_eval["pokemon_data"].get(active_key, {})
	var can_attack = active_data.get("can_attack", false)

	# Reason 1: Mutual guaranteed KO situation
	# Only ignore the guaranteed KO threat if WE can also guarantee a KO back
	if CpuWeights.on("rule.retreat_mutual_ko") and cpu_eval.get("cpu_active_guaranteed_ko", false) and can_attack:
		# Check if our attack is guaranteed to KO the player's active
		var player_hp = main.player_active_pokemon.current_hp
		var guaranteed_ko_player = false
		
		for attack in active_data.get("attack_data", []):
			if attack["unmet"] == 0:  # Can use this attack
				if attack["damage_min"] >= player_hp:  # Guaranteed to KO
					guaranteed_ko_player = true
					break
					
		if guaranteed_ko_player:
			print("CPU NOT retreating: mutual KO - will attack and trade")
			return false  # Don't retreat, attack instead
		else:
			# Before retreating, check if any bench pokemon would actually survive
			# If all bench options would ALSO be guaranteed KO'd, retreating is pointless
			# ISSUE #440: same test as _any_bench_survives_player_attack (Transform-aware).
			var any_bench_survives = _any_bench_survives_player_attack()
			
			if not any_bench_survives:
				print("CPU NOT retreating: all bench pokemon also face guaranteed KO")
				return false
			
			print("CPU considering retreat: guaranteed KO threat and cannot KO back")
			return true  # Do retreat, we'd lose the trade

	# Reason 2: Active is at risk of KO (potential or bench threat)
	if CpuWeights.on("rule.retreat_threatened") and (cpu_eval.get("cpu_active_potential_ko", false) or cpu_eval.get("player_bench_ko_threat", false)):
		# ISSUE #23b FIX ACTIVE: if our Active can KO the player's Active THIS turn, remove the
		# threat by attacking instead of fleeing a healthy, energised attacker (mirrors Reason 1's
		# mutual-KO logic). This stops the CPU retreating a strong Poliwrath when it could just KO
		# the low-HP Pokémon threatening it.
		if can_attack and _cpu_active_can_ko_player_active(active_data):
			return false
		# Before retreating, check if any bench pokemon would survive
		if not _any_bench_survives_player_attack():
			print("CPU NOT retreating: all bench pokemon also face KO from potential threat")
			return false
		print("CPU considering retreat: potential KO threat")
		return true

	# Reason 3: Active cannot attack and has no path to attacking within 1-2 turns
	if CpuWeights.on("rule.retreat_no_attack_path") and not can_attack:
		var nearest_attack = 999
		for attack in active_data.get("attack_data", []):
			if attack["unmet"] < nearest_attack:
				nearest_attack = attack["unmet"]

		# Count matching energy cards in hand
		var matching_energy_in_hand = 0
		for card in main.opponent_hand:
			if card.metadata.get("supertype", "").to_lower() != "energy":
				continue
			var energy_types = main.get_energy_provided_by_card(card)
			for attack in active_data.get("attack_data", []):
				for req in attack.get("cost", []):
					if req == "Colorless" or req in energy_types:
						matching_energy_in_hand += 1
						break

		if nearest_attack > matching_energy_in_hand + 1:
			# ISSUE #64: don't retreat an idle Active into a replacement that is just as doomed and can't
			# attack either. Only worthwhile if some bench Pokemon can attack, would survive, or is an
			# offensive upgrade — otherwise we just feed another Pokemon to the same KO for no gain.
			if not _bench_attacker_available() and not _retreat_improves_survival() and _offensive_retreat_target() == null:
				return false
			print("CPU considering retreat: active has no viable attack path")
			return true

	# Reason 3b — OLD ISSUE 373: shake off Confusion (or a Poison/Burn that is wearing it down) the way a person
	# would — only when the retreat is cheap, the Active can't just win the exchange, and something on the Bench
	# can attack in its place.
	if CpuWeights.on("rule.retreat_status_escape") and _cpu_status_escape_retreat(active_data):
		return true

	# Reason 4 — ISSUE #70: Offensive retreat. Even with a healthy, attacking Active, if a benched
	# Pokemon that would survive coming in can deal meaningfully MORE damage to the player's Active
	# (e.g. a powered-up Pinsir behind a Weedle only doing 10), swap it in to hit harder.
	# OLD ISSUE 373: not straight after a retreat last turn — swapping back and forth wastes Energy and tempo.
	if cpu_last_retreat_turn >= main.turn_number - 2 and _cpu_bench_ko_retreat_target() == null \
			and _cpu_walled_retreat_target() == null:   # ISSUE #411: a walled Active always gets out
		return false
	if CpuWeights.on("rule.retreat_offensive") and _offensive_retreat_target() != null:
		return true

	return false

## ISSUE #573: the most damage `form` is SURE to deal to the player's Active this turn (minimum roll, after W/R), with its
## Energy now or with one Energy from the hand attached (when this turn's attachment is still free).
func _cpu_sure_damage_with_attach(form: card_object) -> int:
	var foe = main.player_active_pokemon
	if form == null or foe == null:
		return 0
	var pools: Array = [form.attached_energies]
	if not main.opponent_energy_played_this_turn:
		for h in main.opponent_hand:
			if h.metadata.get("supertype", "") == "Energy":
				pools.append(form.attached_energies + [h])
	var saved: Array = form.attached_energies
	var best := 0
	for pool in pools:
		form.attached_energies = pool
		for a in main.get_attacks_for_card(form):
			if get_unmet_energy_count(a, form) > 0 or main.is_attack_disabled(form, a.get("name", "")):
				continue
			var mn := int(main.attack_effects.estimate_attack_damage_range(a, form, foe).get("min", 0))
			if mn > 0:
				mn = int(main.calculate_final_damage(mn, form.get_effective_types(), foe, form).get("damage", mn))
			best = maxi(best, mn)
	form.attached_energies = saved
	return best

## ISSUE #573 / #581: why the Active should stay in and attack rather than retreat ("" = no reason to stay).
##   #573: this turn's attack - with the Energy attached this turn - is a sure Knock Out of the player's Active.
##   #581: the threat is only possible (not certain), the Active can attack, and the Pokémon that would come up
##         (`incoming`, or the usual replacement pick) can't attack this turn even with this turn's Energy - retreating
##         pays Energy to put up a Pokémon that just sits there.
func _cpu_stay_and_fight_reason(cpu_eval: Dictionary, incoming: card_object = null) -> String:
	var act = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if act == null or foe == null or act.special_condition in ["Paralyzed", "Asleep"]:
		return ""
	# ISSUE #589 (user): a Knock Out that WINS THE GAME is worth a gamble. 1 Prize left, Magneton's Triple Smash needs one
	# heads in three (87.5%) to KO Bagon - a person swings for the win rather than retreat to a weaker Pokemon (the
	# Magneton was going down anyway).
	var win_odds: float = _cpu_game_winning_ko_chance(act, foe)
	if win_odds >= WIN_GAMBLE_MIN_CHANCE:
		return act.metadata.get("name", "") + " has a " + str(int(win_odds * 100.0)) + "% shot at the game-winning Knock Out"
	var poison_kills: bool = act.is_poisoned and act.current_hp <= act.poison_damage
	if poison_kills:
		return ""                                          # retreating is what saves it
	var foe_hp := _player_active_hp_to_ko()
	if foe_hp > 0 and _cpu_sure_damage_with_attach(act) >= foe_hp and _cpu_bench_ko_retreat_target() == null:
		return act.metadata.get("name", "") + " Knocks Out " + foe.metadata.get("name", "") + " this turn"
	if bool(cpu_eval.get("cpu_active_guaranteed_ko", false)):
		return ""
	if not bool(cpu_eval.get("cpu_active_potential_ko", false)) and not bool(cpu_eval.get("player_bench_ko_threat", false)):
		return ""
	var act_data: Dictionary = cpu_eval.get("pokemon_data", {}).get(act.get_instance_id(), {})
	if not bool(act_data.get("can_attack", false)):
		return ""
	if incoming == null:
		incoming = pick_best_bench_replacement(main.opponent_bench, foe, cpu_eval)
	if incoming == null or _cpu_can_attack_with_attach(incoming):
		return ""
	return "the threat may not land and " + incoming.metadata.get("name", "") + " couldn't attack this turn"

## ISSUE #589 TWEAKABLE: the smallest chance of a game-winning Knock Out that keeps the Active in to swing for it.
const WIN_GAMBLE_MIN_CHANCE := 0.5

## ISSUE #589: the chance (0..1) that `act` Knocks Out `foe` THIS turn with its best payable attack (one Energy from hand
## if this turn's attachment isn't spent) - but only when that Knock Out wins the game (the CPU's last Prize(s), or the
## player's last Pokemon). 0.0 otherwise.
func _cpu_game_winning_ko_chance(act: card_object, foe: card_object) -> float:
	if act == null or foe == null:
		return 0.0
	var prizes_for_ko := 2 if main.is_ex_pokemon(foe) else 1
	if prizes_for_ko < main.opponent_prize_cards.size() and not main.player_bench.is_empty():
		return 0.0
	var hp := _player_active_hp_to_ko()
	if hp <= 0:
		return 0.0
	var trials: Array = [null]
	if not main.opponent_energy_played_this_turn:
		for h in main.opponent_hand:
			if h.metadata.get("supertype", "") == "Energy":
				trials.append(h)
	var best := 0.0
	for e in trials:
		if e != null:
			act.attached_energies.append(e)
		for atk in main.get_attacks_for_card(act):
			if get_unmet_energy_count(atk, act) > 0 or main.is_attack_disabled(act, atk.get("name", "")):
				continue
			best = maxf(best, _cpu_ko_chance(atk, act, foe, hp))
		if e != null:
			act.attached_energies.erase(e)
	return best

## ISSUE #589: P(this attack does at least `hp` to `foe`), after Weakness/Resistance. Exact for "flip N coins: base + X per
## heads" and "N coins: X × heads" (and one-coin "+X if heads"); otherwise from the min / max / expected estimate.
func _cpu_ko_chance(atk: Dictionary, act: card_object, foe: card_object, hp: int) -> float:
	var types = act.metadata.get("types", ["Colorless"])
	var fin = func(d: int) -> int: return int(main.calculate_final_damage(d, types, foe, act)["damage"]) if d > 0 else 0
	var rng: Dictionary = main.attack_effects.estimate_attack_damage_range(atk, act, foe)
	var lo: int = fin.call(int(rng.get("min", 0)))
	var hi: int = fin.call(int(rng.get("max", 0)))
	if lo >= hp:
		return 1.0
	if hi < hp:
		return 0.0
	var t := String(atk.get("text", "")).to_lower()
	var base: int = main.attack_effects.parse_attack_base_damage(atk)
	var ds := String(atk.get("damage", ""))
	var n := 0
	var words := {"a": 1, "1": 1, "2": 2, "two": 2, "3": 3, "three": 3, "4": 4, "four": 4, "5": 5, "five": 5}
	var rx := RegEx.new()
	rx.compile("flip (a|[0-9]|two|three|four|five) coins?")
	var mt := rx.search(t)
	if mt != null:
		n = int(words.get(mt.get_string(1), 0))
	var per := 0
	var times := "×" in ds or "x" in ds
	if not times and n > 0:
		per = main.attack_effects.extract_number_before(t, "more damage for each heads")
		if per <= 0 and n == 1:
			per = main.attack_effects.extract_number_before(t, "more damage")
	if n > 0 and (times or per > 0):
		var p := 0.0
		for k in range(n + 1):
			var dmg: int = base * k if times else base + per * k
			if fin.call(dmg) >= hp:
				p += float(_binom(n, k)) / pow(2.0, n)
		return p
	return 0.5 if fin.call(int(rng.get("expected", 0))) >= hp else 0.25

func _binom(n: int, k: int) -> int:
	var r := 1
	for i in range(1, k + 1):
		r = r * (n - k + i) / i
	return r

## ISSUE #581: can `form` use any attack (damaging or not) this turn, with one Energy from the hand if still allowed?
func _cpu_can_attack_with_attach(form: card_object) -> bool:
	var pools: Array = [form.attached_energies]
	if not main.opponent_energy_played_this_turn:
		for h in main.opponent_hand:
			if h.metadata.get("supertype", "") == "Energy":
				pools.append(form.attached_energies + [h])
	var saved: Array = form.attached_energies
	var ok := false
	for pool in pools:
		form.attached_energies = pool
		for a in main.get_attacks_for_card(form):
			if get_unmet_energy_count(a, form) == 0 and not main.is_attack_disabled(form, a.get("name", "")):
				ok = true
				break
		if ok:
			break
	form.attached_energies = saved
	return ok

# OLD ISSUE 373: is the Active worth retreating purely to clear its Special Condition?
func _cpu_status_escape_retreat(active_data: Dictionary) -> bool:
	var act = main.opponent_active_pokemon
	if act == null or main.opponent_bench.is_empty():
		return false
	var cost: int = main.get_retreat_cost(act)
	if cost > 1 or act.attached_energies.size() < cost:
		return false
	if _cpu_active_can_ko_player_active(active_data):
		return false                                     # just take the KO
	if not _bench_attacker_available():
		return false
	if act.special_condition == "Confused":
		return true
	var tick := status_damage_before_next_attack(act, true)
	return tick >= 20 and act.current_hp <= tick * 3

# Helper: checks if any bench pokemon survives the player's best usable attack
func is_retreat_cost_worthwhile(cpu_eval: Dictionary) -> bool:
	var active = main.opponent_active_pokemon
	var retreat_cost = main.get_retreat_cost(active)
	var active_key = active.get_instance_id()
	var active_data = cpu_eval["pokemon_data"].get(active_key, {})

	# Free retreat is always worthwhile
	if retreat_cost == 0:
		return true

	# OLD ISSUE 373: a cheap retreat that sheds Confusion / a mounting Poison or Burn for a ready attacker.
	if _cpu_status_escape_retreat(active_data):
		return true

	# ISSUE #540: 3+ Energy is a heavy price. A Pokemon that can hit hard right now (Blastoise's Hydro Pump for 40
	# into a 60 HP Kyogre) stays in and attacks - it sets up the next Pokemon's Knock Out - unless it is certain to be
	# Knocked Out where it stands, a Benched Pokemon takes the KO this turn, or the Active is walled.
	var guaranteed_ko_now: bool = cpu_eval.get("cpu_active_guaranteed_ko", false)
	if retreat_cost >= int(CpuWeights.g("retreat.heavy_cost", 3.0)) and not guaranteed_ko_now 			and _cpu_bench_ko_retreat_target() == null and _cpu_walled_retreat_target() == null 			and main.player_active_pokemon != null:
		var hit: int = _best_usable_damage_against(active, main.player_active_pokemon)
		var foe_left: int = _player_active_hp_to_ko()
		if hit >= int(CpuWeights.g("retreat.heavy_keep_damage", 30.0)) or (hit > 0 and hit * 2 >= foe_left):
			return false

	# ISSUE #70: an offensive-upgrade retreat is worthwhile regardless of the energy lost by the
	# retreating Pokemon — the whole point is to bring the stronger bench attacker into the Active spot.
	if _offensive_retreat_target() != null:
		return true

	# Check what state the active ends up in after losing retreat cost energy
	var energy_after_retreat = active.attached_energies.size() - retreat_cost
	var can_attack_after = false
	for attack in active.metadata.get("attacks", []):
		# Simulate the energy pool after discarding retreat cost
		var simulated_pool = []
		for i in range(energy_after_retreat):
			simulated_pool.append_array(main.get_energy_provided_by_card(active.attached_energies[i]))
		var required = attack.get("cost", [])
		if simulated_pool.size() >= required.size():
			can_attack_after = true
			break

	# R.2 rule of thumb: if retreat strips more than half the energy needed for primary attack
	var max_attack = get_maximum_damage_attack(active)
	var primary_attack_cost = max_attack.get("cost", 1)
	var energy_lost_ratio = float(retreat_cost) / float(max(primary_attack_cost, 1))

	# R.4: High-investment pokemon preservation overrides the ratio check
	var guaranteed_ko = cpu_eval.get("cpu_active_guaranteed_ko", false)
	var has_evo = active_data.get("can_evolve_further", false)
	var high_investment = active.attached_energies.size() >= 3 or has_evo
	var high_hp = active.current_hp > int(active.metadata.get("hp", "0")) * 0.5

	# ISSUE #50 FIX: if the Active is DOOMED where it stands, retreating SAVES it and denies the player
	# a prize — worth the energy loss even if the incoming Active can't attack, and critical on the last
	# prize where the KO loses the game. Two doomed cases:
	#   • Poisoned and the between-turns poison tick alone will KO it — retreating leaves the Active spot,
	#     which CLEARS the poison (and all Special Conditions), so the Pokemon survives outright. Always
	#     worth it (moving any bench Pokemon up rescues the poisoned one).
	#   • Player has a guaranteed lethal attack — retreating is worth it as long as a bench Pokemon would
	#     actually survive coming up (otherwise it just delays the loss). This overrides the R.4 high-HP /
	#     high-investment requirement, which wrongly excluded low-HP doomed Pokemon like a 10-HP Sandshrew.
	var poison_will_ko = active.is_poisoned and active.current_hp <= active.poison_damage
	if CpuWeights.on("rule.retreat_poison_save") and poison_will_ko:
		return true
	if CpuWeights.on("rule.retreat_save_doomed") and guaranteed_ko and _any_bench_survives_player_attack():
		return true

	if guaranteed_ko and high_investment and high_hp:
		print("CPU retreat worthwhile: preserving high-investment pokemon")
		return true

	# ISSUE #64: don't waste a retreat swapping into an equally- or worse-doomed Pokemon. If the swap
	# neither improves our survival odds, nor upgrades our attacker, nor moves an idle (can't-attack)
	# Active out for a bench Pokemon that CAN attack, there is nothing to gain — stay put.
	var active_can_attack = active_data.get("can_attack", false)
	var swap_has_value = _retreat_improves_survival() or _offensive_retreat_target() != null or (not active_can_attack and _bench_attacker_available())
	if CpuWeights.on("rule.retreat_needs_gain") and not swap_has_value:
		return false

	# Losing more than half the energy for primary attack is generally bad
	if energy_lost_ratio > CpuWeights.g("retreat.max_energy_loss", 0.5) and not can_attack_after:
		print("CPU retreat not worthwhile: would lose " + str(retreat_cost) + " energy and cannot attack from bench")
		return false

	# If active can still contribute from the bench after retreating, it's worthwhile
	if can_attack_after:
		print("CPU retreat worthwhile: active retains enough energy to attack from bench")
		return true

	# Default: retreat is worthwhile if there's a real threat
	if guaranteed_ko:
		return true

	return false

# Evaluates whether active should retreat before energy attachment (R.1-R.4)
func cpu_phase_retreat_first_pass(cpu_eval: Dictionary) -> bool:
	if main.opponent_active_pokemon == null or main.opponent_bench.size() == 0:
		return false
	# A scripted tutorial turn retreats only when, and to whom, the script says.
	if main.tutorial.cpu_scripted():
		if main.tutorial.cpu_retreat_choice() != null:
			await execute_cpu_retreat(cpu_eval)
		return false
	# MATCH EFFECT: no_retreat — CPU never considers retreating when blocked
	# (and Olly's "rules" tutorial holds it for its first 3 turns)
	if main.match_effects.retreat_blocked(true) or main.tutorial.cpu_retreat_blocked():
		return false
	if main.opponent_retreated_this_turn:
		return false
	if _cpu_active_changed_this_turn():
		return false
	if main.opponent_active_pokemon.special_condition in ["Paralyzed", "Asleep"]:
		print("CPU cannot retreat: active is ", main.opponent_active_pokemon.special_condition)
		return false

	# OLD ISSUE 375 branch replay: retreat when it wouldn't / stay when it would (only when a retreat is affordable now).
	var _rt_able: bool = main.opponent_active_pokemon.attached_energies.size() >= main.get_retreat_cost(main.opponent_active_pokemon)
	if _rt_able and CpuWeights.branch_target > 0:
		var _rt_would: bool = evaluate_retreat_reasons(cpu_eval) and is_retreat_cost_worthwhile(cpu_eval)
		var _rt_pick := CpuWeights.branch_point("retreat", 2, 1 if _rt_would else 0, ["stay", "retreat"])
		if (_rt_pick == 1) != _rt_would:
			_branch_note()
			if _rt_pick == 1:
				await execute_cpu_retreat(cpu_eval)
			return false

	# OLD ISSUE 375 PLANNER: with the multi-turn planner on, its plan decides retreat vs stay (and who comes in).
	if CpuWeights.plan_turns > 0 and _rt_able and CpuWeights.g("plan.retreat", 1.0) > 0.0:
		var _pl_r: Dictionary = cpu_plan("retreat")
		if not _pl_r.is_empty():
			var rc = _pl_r["desc"].get("retreat_card")
			var v_stay: float = CpuPlanner.best_where(_pl_r, func(d): return d.get("retreat_card") == null)
			var v_go: float = CpuPlanner.best_where(_pl_r, func(d): return d.get("retreat_card") != null)
			var margin: float = CpuWeights.g("plan.margin", 60.0)
			var rules_go: bool = evaluate_retreat_reasons(cpu_eval) and is_retreat_cost_worthwhile(cpu_eval)
			if rules_go and v_stay - v_go >= margin:
				return false
			if not rules_go and rc != null and v_go - v_stay >= margin and rc in main.opponent_bench 				and _cpu_stay_and_fight_reason(cpu_eval, rc) == "":   # ISSUE #573/#581
				_la_forced_replacement = rc
				await execute_cpu_retreat(cpu_eval)
				_la_forced_replacement = null
				return false

	# OLD ISSUE 375 LOOKAHEAD: compare staying with each Benched Pokémon over the next exchange. Overrides the rules only when
	# the difference is clear: stay when retreating loses the exchange, retreat when a Benched Pokémon clearly wins it.
	if CpuWeights.on("rule.lookahead") and _rt_able:
		var la: Dictionary = _la().retreat_choice()
		var rules_would: bool = evaluate_retreat_reasons(cpu_eval) and is_retreat_cost_worthwhile(cpu_eval)
		var delta: float = float(la.get("delta", 0.0))
		if rules_would and delta < -CpuWeights.g("look.retreat_stay_margin", 60.0):
			return false
		if not rules_would and delta > CpuWeights.g("look.retreat_go_margin", 120.0) and la.get("best") != null:
			var _stay_la := _cpu_stay_and_fight_reason(cpu_eval, la["best"])   # ISSUE #573/#581: the rules' stay-and-fight veto holds here too
			if _stay_la != "":
				return false
			_la_forced_replacement = la["best"]
			await execute_cpu_retreat(cpu_eval)
			_la_forced_replacement = null
			return false

	# R.1: Should the active pokemon retreat?
	var should_consider = evaluate_retreat_reasons(cpu_eval)
	if not should_consider:
		return false

	var retreat_cost = main.get_retreat_cost(main.opponent_active_pokemon)
	var current_energy = main.opponent_active_pokemon.attached_energies.size()

	# R.3: Exactly 1 energy short — defer to after energy attachment
	if current_energy == retreat_cost - 1 and not main.opponent_energy_played_this_turn:
		print("CPU retreat deferred: 1 energy short, will re-evaluate after attachment")
		return true

	# R.2: Can the active actually pay retreat cost right now?
	if current_energy < retreat_cost:
		print("CPU cannot retreat: not enough energy (" + str(current_energy) + "/" + str(retreat_cost) + ")")
		return false

	# R.2 continued: Is paying the retreat cost worth the energy loss?
	if not is_retreat_cost_worthwhile(cpu_eval):
		print("CPU retreat not worthwhile: energy loss too high")
		return false

	# R.5: Pick the best replacement and execute
	await execute_cpu_retreat(cpu_eval)
	if main._should_bail(): return false
	return false

# Re-evaluates retreat after energy attachment if first pass deferred (R.3)
func cpu_phase_retreat_second_pass(cpu_eval: Dictionary) -> void:
	if main.opponent_active_pokemon == null or main.opponent_bench.size() == 0:
		return
	if main.tutorial.cpu_scripted():
		return
	# MATCH EFFECT: no_retreat — CPU never considers retreating when blocked
	if main.match_effects.retreat_blocked(true) or main.tutorial.cpu_retreat_blocked():
		return
	if main.opponent_retreated_this_turn:
		return
	if _cpu_active_changed_this_turn():
		return
	if main.opponent_active_pokemon.special_condition in ["Paralyzed", "Asleep"]:
		print("CPU retreat second pass: active is ", main.opponent_active_pokemon.special_condition)
		return

	var retreat_cost = main.get_retreat_cost(main.opponent_active_pokemon)
	var current_energy = main.opponent_active_pokemon.attached_energies.size()

	# Verify retreat is now mechanically possible after energy attachment
	if current_energy < retreat_cost:
		print("CPU retreat second pass: still cannot pay retreat cost")
		return

	# Re-check if retreat reasons still apply with updated board state
	if not evaluate_retreat_reasons(cpu_eval):
		print("CPU retreat second pass: reasons no longer apply")
		return

	# Re-check if the cost is worthwhile
	if not is_retreat_cost_worthwhile(cpu_eval):
		print("CPU retreat second pass: cost not worthwhile")
		return

	await execute_cpu_retreat(cpu_eval)
	if main._should_bail(): return
	
# Scores each bench pokemon as a potential active replacement, returns the best choice
## True when retreating into `incoming` trades one certain Knock Out for another: the Active is doomed
## (the player's guaranteed lethal attack, or the poison tick) and `incoming` would be KO'd for sure by
## the Defending Pokemon too - unless `incoming` can itself Knock Out the Defending Pokemon this turn.
func _cpu_retreat_trades_doom_for_doom(incoming: card_object, cpu_eval: Dictionary) -> bool:
	var active: card_object = main.opponent_active_pokemon
	var foe: card_object = main.player_active_pokemon
	if active == null or foe == null or incoming == null:
		return false
	var poison_kills: bool = active.is_poisoned and active.current_hp <= active.poison_damage
	var active_doomed: bool = bool(cpu_eval.get("cpu_active_guaranteed_ko", false)) or poison_kills
	if not active_doomed:
		return false
	if not _is_guaranteed_ko_by(incoming, foe):
		return false
	var ko_taker := _cpu_bench_ko_retreat_target()
	if ko_taker != null and ko_taker == incoming:
		return false   # it comes up and takes a prize first - worth it
	return true


func execute_cpu_retreat(cpu_eval: Dictionary) -> void:
	# MATCH EFFECT: no_retreat — belt-and-braces guard for any direct callers
	if main.match_effects.retreat_blocked(true) or main.tutorial.cpu_retreat_blocked():
		return
	# ISSUE #358: some opponents retreat less (or never) -- the café's Olly never, Ellie half as often.
	if not main.tutorial.cpu_scripted() and not CpuWeights.retreat_allowed():
		return
	var best_replacement = pick_best_bench_replacement(main.opponent_bench, main.player_active_pokemon, cpu_eval)
	if main.tutorial.cpu_scripted():
		best_replacement = main.tutorial.cpu_retreat_choice()

	if best_replacement == null:
		print("CPU retreat failed: no valid bench replacement")
		return

	# 2026-11-10 (user): never swap one guaranteed Knock Out for another. Whatever reason asked for this
	# retreat (save the doomed Active, high investment, lookahead...), if the Active is going down where
	# it stands AND the Pokemon coming up is going down just the same, the retreat only burns Energy -
	# stay put and spend the turn powering the Bench to hit back. The one exception: the newcomer can
	# Knock Out the Defending Pokemon this turn, which still takes a prize.
	if not main.tutorial.cpu_scripted() and _cpu_retreat_trades_doom_for_doom(best_replacement, cpu_eval):
		print("CPU RETREAT VETO: ", main.opponent_active_pokemon.metadata.get("name", ""), " and ",
			best_replacement.metadata.get("name", ""), " are both guaranteed Knock Outs - staying put")
		return

	# ECARD3 Mirage Stadium: any retreat attempt requires a coin flip — tails blocks it entirely
	var mirage_ok = await main.trainer_effects.mirage_stadium_check(true)
	if main._should_bail(): return
	if not mirage_ok:
		return

	var pre_check = await main.check_confused_retreat(main.opponent_active_pokemon, true, "pre_energy")
	if not pre_check:
		main.display_hp_circles_above_align(main.opponent_active_pokemon, true)
		await main.check_all_knockouts()
		if main._should_bail(): return
		main.display_pokemon(true)
		return
		
	# ISSUE #44 FIX: pick the retreat-cost Energy but DON'T discard it here. Previously the CPU popped
	# each Energy and called send_card_to_discard, then animate_retreat -> animate_energies_to_discard
	# discarded them AGAIN (it also erases-from-attached + appends-to-discard), so the discard pile
	# jumped by 2× the retreat cost. The player flow never pre-discards; the CPU now matches it —
	# animate_energies_to_discard (inside animate_retreat) performs the single discard + animation.
	var retreat_cost = main.get_retreat_cost(main.opponent_active_pokemon)
	# ISSUE #164: pay the retreat cost with the LEAST valuable Energy attached, not
	# whatever happens to be on top of the stack — which is how a Double Colorless
	# ended up paying a retreat while a spare basic sat underneath it.
	var discarded_energies = cpu_own_energy_discard_order(
		main.opponent_active_pokemon, retreat_cost)

	var post_check = await main.check_confused_retreat(main.opponent_active_pokemon, true, "post_energy", discarded_energies)   # ISSUE #584
	if not post_check:
		main.display_pokemon(true)
		main.display_active_pokemon_energies(true)
		return

	# [CHASE] (neo4-57 Unown [C]): player's active Unown [C] may deal 1 damage counter when CPU retreats
	await main.powers_and_bodies.check_neo4_chase(main.opponent_active_pokemon, true)
	if main._should_bail(): return
	# ECARD2 Suction Cups (Octillery): if player's Active is Octillery, discard CPU's energy when it retreats
	main.powers_and_bodies.check_suction_cups(main.opponent_active_pokemon, true)
	# EX16 Metal Gravity (Skarmory ex ex16-98): player's Active reacts to the CPU's retreat with 3 counters.
	await main.powers_and_bodies.check_ex16_metal_gravity(main.opponent_active_pokemon, true)
	if main._should_bail(): return

	# Swap positions
	var old_active = main.opponent_active_pokemon
	main.opponent_bench.erase(best_replacement)
	main.opponent_bench.append(old_active)
	old_active.current_location = "bench"
	best_replacement.current_location = "active"
	main.opponent_active_pokemon = best_replacement
	main.opponent_retreated_this_turn = true
	cpu_last_retreat_turn = main.turn_number   # OLD ISSUE 373: no back-and-forth retreating on consecutive turns

	print("CPU retreated " + old_active.metadata["name"] + " for " + best_replacement.metadata["name"])
	await main.animate_retreat(old_active, best_replacement, discarded_energies, true)
	if main._should_bail(): return
	# NEO3 Balloon Berry (neo3-60): if CPU used Balloon Berry for free retreat, discard it
	main.trainer_effects.consume_balloon_berry(old_active, true)
	main.clear_all_statuses(old_active, true)
	main.display_pokemon(true)
	main.display_active_pokemon_energies(true)

	# Update Ditto Transform after active switch
	main.powers_and_bodies.update_ditto_transform(true)
	main.powers_and_bodies.update_ditto_transform(false)

	# NEO3 Magma Pool (Magcargo neo3-33): retreating Magcargo moves 1 Fire Energy to the new Active
	await main.powers_and_bodies.check_magma_pool(old_active, main.opponent_active_pokemon, true)
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return
	# Sinkhole (Dark Dugtrio): damage to retreating Pokemon
	await main.powers_and_bodies.check_sinkhole(old_active, true)
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return
	# NEO2 Pursuit (Umbreon): if retreating opponent pokemon has pursuit_active, take 10 damage
	if old_active.pursuit_active:
		old_active.pursuit_active = false
		old_active.current_hp = max(0, old_active.current_hp - 10)
		main.display_hp_circles_above_align(old_active, true)
		await main.show_message("PURSUIT! " + old_active.metadata.get("name","").to_upper() + " TAKES 10 DAMAGE FOR RETREATING!")
		if main._should_bail(): return
		await main.check_all_knockouts()
		if main._should_bail(): return
	# NEO2 Spikes (Forretress): 10 damage to new opponent active after CPU retreat
	await main.powers_and_bodies.check_spikes(best_replacement, true)
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

	# Fix 2: Invalidate CPU evaluation cache after retreat changes board
	invalidate_cpu_evaluation()

# CPU automatically picks a random prize card and moves it to hand
func pick_best_bench_replacement(bench: Array, against_pokemon: card_object, cpu_eval: Dictionary) -> card_object:
	if _la_forced_replacement != null and _la_forced_replacement in bench:
		return _la_forced_replacement   # OLD ISSUE 375 LOOKAHEAD: the retreat was made FOR this Pokémon
	# ISSUE #8 FIX ACTIVE: don't retreat into another guaranteed KO when a survivable bench
	# option exists. score_bench_as_replacement() only ever gave a soft +100 survivability bonus,
	# so a guaranteed-KO'd attacker could still outscore a survivable one and get picked, wasting
	# the retreat cost. If at least one bench Pokemon would NOT be guaranteed KO'd by the
	# opposing active's best usable attack, guaranteed-KO candidates are excluded outright.
	# OLD ISSUE 373: a retreat made to take a Knock Out brings in the Pokémon that takes it.
	if main.opponent_active_pokemon != null and against_pokemon == main.player_active_pokemon:
		var ko_sub := _cpu_bench_ko_retreat_target()
		if CpuWeights.on("rule.replace_ko_taker") and ko_sub != null and ko_sub in bench:
			return ko_sub
		# ISSUE #411: a retreat made because the Active is walled brings in the Pokemon that gets through.
		var walled_sub := _cpu_walled_retreat_target()
		if walled_sub != null and walled_sub in bench:
			return walled_sub
	var candidates = bench
	if against_pokemon != null:
		var survivors = bench.filter(func(p): return not _is_guaranteed_ko_by(p, against_pokemon))
		# ISSUE #574: promoting after a Knock Out with a Potion in hand - a Pokémon the Potion lifts out of the KO counts
		# as a survivor (Skitty 30/50 + Potion survives Vine Whip 40; Gastly 40/40 doesn't).
		if survivors.is_empty() and main.opponent_active_pokemon == null and against_pokemon == main.player_active_pokemon:
			for p in bench:
				var h := _cpu_hand_heal_for(p)
				if h <= 0:
					continue
				p.current_hp += h
				var ok: bool = not _is_guaranteed_ko_by(p, against_pokemon)
				p.current_hp -= h
				if ok:
					survivors.append(p)
		if CpuWeights.on("rule.replace_survivor") and not survivors.is_empty() and survivors.size() < bench.size():
			candidates = survivors

	var best_replacement: card_object = null
	var best_score: float = -999.0

	for bench_pokemon in candidates:
		# ISSUE #440: scored against the Defending Pokemon as THIS newcomer would face it.
		var score = score_bench_as_replacement(bench_pokemon, _foe_vs(bench_pokemon, against_pokemon), cpu_eval)
		if score > best_score:
			best_score = score
			best_replacement = bench_pokemon

	# ISSUE #528: promoting after a Knock Out - would we just Switch / retreat this pick straight back out next turn
	# (Kangaskhan promoted, then Switch for the Hitmonchan that was on the Bench all along)? Then promote THAT one now.
	if main.opponent_active_pokemon == null and best_replacement != null and candidates.size() > 1 			and against_pokemon != null and against_pokemon == main.player_active_pokemon:
		var swap_to = _cpu_replacement_swap_target(best_replacement)
		if swap_to != null and swap_to in candidates and swap_to != best_replacement:
			best_replacement = swap_to
	# OLD ISSUE 375 branch replay: bring up a different Benched Pokémon.
	var _r_pick := CpuWeights.branch_point("replace", bench.size(), bench.find(best_replacement), bench.map(func(b): return b.metadata.get("name", "")))
	if _r_pick >= 0 and _r_pick < bench.size() and bench[_r_pick] != best_replacement:
		best_replacement = bench[_r_pick]
		_branch_note()
	return best_replacement

## ISSUE #528: with `cand` put in the empty Active spot for a moment, the Benched Pokémon the CPU's own retreat / Switch
## reasoning would swap it for (a Knock Out taker, a walled Active's way out, a clearly harder hitter). Board restored.
func _cpu_replacement_swap_target(cand: card_object) -> card_object:
	var idx: int = main.opponent_bench.find(cand)
	if idx < 0 or main.opponent_active_pokemon != null:
		return null
	main.opponent_bench.remove_at(idx)
	main.opponent_active_pokemon = cand
	invalidate_cpu_evaluation()
	var t: card_object = _offensive_retreat_target()
	main.opponent_active_pokemon = null
	main.opponent_bench.insert(idx, cand)
	invalidate_cpu_evaluation()
	return t

# True if against_pokemon has a currently-usable attack whose MINIMUM damage would knock out
# target_pokemon outright (i.e. the KO is guaranteed, not just possible on a good roll).
func _is_guaranteed_ko_by(target_pokemon: card_object, against_pokemon: card_object) -> bool:
	var real_against: card_object = against_pokemon
	against_pokemon = _foe_vs(target_pokemon, against_pokemon)   # ISSUE #440
	target_pokemon = _self_vs(target_pokemon, real_against)
	var enemy_types = against_pokemon.metadata.get("types", ["Colorless"])
	for attack in against_pokemon.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, against_pokemon) > 0:
			continue
		var damage_range = main.attack_effects.estimate_attack_damage_range(attack, against_pokemon, target_pokemon)
		var result = main.calculate_final_damage(damage_range["min"], enemy_types, target_pokemon, against_pokemon)
		if result["damage"] >= target_pokemon.current_hp:
			return true
	return false

## ISSUE #587 TWEAKABLE: share of the "can attack now" bonus a Pokemon gets when one Energy from hand makes an attack
## payable next turn, and points per point of the best damage it would do then (after W/R).
const REPLACE_NEXT_TURN_SHARE := 0.85
const REPLACE_SOON_DAMAGE_WEIGHT := 3.0

## ISSUE #587: the best damage `p` could do to `against` on our next attack - with what it has now, or with ONE Energy
## card from the CPU's hand attached first (unless this turn's attachment is already spent). {"damage", "payable"}.
func _cpu_damage_soon(p: card_object, against: card_object) -> Dictionary:
	var out := {"damage": 0.0, "payable": false}
	if p == null:
		return out
	var trials: Array = [null]
	if not (main.opponents_turn_active and main.opponent_energy_played_this_turn):
		var seen := {}
		for e in main.opponent_hand:
			if String(e.metadata.get("supertype", "")) == "Energy" and not seen.has(e.uid):
				seen[e.uid] = true
				trials.append(e)
	var types = p.metadata.get("types", ["Colorless"])
	for e in trials:
		if e != null:
			p.attached_energies.append(e)
		for attack in main.get_attacks_for_card(p):
			if get_unmet_energy_count(attack, p) > 0:
				continue
			out["payable"] = true
			var rng: Dictionary = main.attack_effects.estimate_attack_damage_range(attack, p, against)
			var dmg: float = float(rng.get("expected", rng.get("min", 0)))
			if against != null and dmg > 0.0:
				dmg = float(main.calculate_final_damage(int(dmg), types, against, p)["damage"])
			out["damage"] = maxf(float(out["damage"]), dmg)
		if e != null:
			p.attached_energies.erase(e)
	return out


# Scores a single bench pokemon as a potential active replacement considering attacks, survivability, and type matchups
func score_bench_as_replacement(bench_pokemon: card_object, against_pokemon: card_object, cpu_eval: Dictionary) -> float:
	var score = 0.0
	bench_pokemon = _self_vs(bench_pokemon, against_pokemon)   # ISSUE #440: a Benched Ditto as its copy
	var bench_key = bench_pokemon.get_instance_id()
	var bench_data = cpu_eval["pokemon_data"].get(bench_key, {})
	if bench_data.is_empty():
		bench_data = evaluate_single_pokemon(bench_pokemon)

	var bench_types = bench_pokemon.metadata.get("types", ["Colorless"])

	# Can already attack: strong preference
	if bench_data.get("can_attack", false):
		score += CpuWeights.g("replace.can_attack", 200.0)

	# Among attackers, prefer one that can KO the opposing active
	if bench_data.get("can_attack", false) and against_pokemon != null:
		for attack in bench_data.get("attack_data", []):
			if attack["unmet"] > 0:
				continue
			var result = main.calculate_final_damage(attack["damage_min"], bench_types, against_pokemon, bench_pokemon)
			if result["damage"] >= against_pokemon.current_hp:
				score += CpuWeights.g("replace.can_ko", 150.0)
				break

	# ISSUE #587: think one turn ahead like a person - with the Energy in hand attached next turn, what does this Pokemon
	# hit for? A Lanturn (Lightning + Water, Lightning in hand) that can Floodlight for 20-30 next turn beats a Totodile
	# that can only Bite for 10 now, at the same HP and more max HP. The flat "can attack now" bonus never looked at
	# HOW MUCH it hits for, nor at a payable-next-turn attack.
	var soon: Dictionary = _cpu_damage_soon(bench_pokemon, against_pokemon)
	if not bench_data.get("can_attack", false) and bool(soon["payable"]):
		score += CpuWeights.g("replace.can_attack", 200.0) * REPLACE_NEXT_TURN_SHARE
	score += float(soon["damage"]) * REPLACE_SOON_DAMAGE_WEIGHT

	# Closest to attacking if can't attack yet
	if not bench_data.get("can_attack", false):
		var lowest_unmet = 999
		for attack in bench_data.get("attack_data", []):
			if attack["unmet"] < lowest_unmet:
				lowest_unmet = attack["unmet"]
		if lowest_unmet < 999:
			score += max(0.0, CpuWeights.g("replace.near_attack", 80.0) - (lowest_unmet * 25.0))

	# Survivability: can this pokemon take a hit from the opposing active
	if against_pokemon != null:
		var enemy_types = against_pokemon.metadata.get("types", ["Colorless"])
		var enemy_max_damage = 0
		for attack in against_pokemon.metadata.get("attacks", []):
			if get_unmet_energy_count(attack, against_pokemon) > 0:
				continue
			var damage_range = main.attack_effects.estimate_attack_damage_range(attack)
			var result = main.calculate_final_damage(damage_range["max"], enemy_types, bench_pokemon, against_pokemon)
			enemy_max_damage = max(enemy_max_damage, result["damage"])
		if bench_pokemon.current_hp > enemy_max_damage:
			score += CpuWeights.g("replace.survives", 100.0)

	# Type advantage: our attacks hit the opponent's weakness
	if against_pokemon != null:
		for weakness in against_pokemon.metadata.get("weaknesses", []):
			if weakness["type"] in bench_types:
				score += CpuWeights.g("replace.hits_weakness", 75.0)
				break

	# Type disadvantage: opponent's attacks hit our weakness
	if against_pokemon != null:
		var enemy_types = against_pokemon.metadata.get("types", ["Colorless"])
		for weakness in bench_pokemon.metadata.get("weaknesses", []):
			if weakness["type"] in enemy_types:
				score -= CpuWeights.g("replace.is_weak", 60.0)
				break

	# Resistance bonus: we resist the opponent's type
	if against_pokemon != null:
		var enemy_types = against_pokemon.metadata.get("types", ["Colorless"])
		for resistance in bench_pokemon.metadata.get("resistances", []):
			if resistance["type"] in enemy_types:
				score += CpuWeights.g("replace.resists", 50.0)
				break

	# HP tiebreaker
	score += bench_pokemon.current_hp * CpuWeights.g("replace.hp", 0.1)
	# OLD ISSUE 375: learned matchup (self-play) — how this Pokémon tends to fare against that one, and why.
	score += CpuWeights.g("learn.matchup", 100.0) * cpu_learned_matchup(bench_pokemon, against_pokemon)

	return score

# Scores a single (pokemon, energy_card) pair using all Phase 2 rules
func cpu_phase_energy_attachment(cpu_eval: Dictionary) -> void:
	await main.settle_after_draw()   # ISSUE #346
	# Phase 0.1: Skip if no energy cards in hand
	var energy_cards_in_hand = []
	for card in main.opponent_hand:
		if card.metadata.get("supertype", "").to_lower() == "energy":
			energy_cards_in_hand.append(card)

	if energy_cards_in_hand.is_empty() or main.opponent_energy_played_this_turn:
		return
	# A scripted tutorial turn attaches exactly what it names (or nothing).
	var scripted_attach: Array = []
	if main.tutorial.cpu_scripted():
		scripted_attach = main.tutorial.cpu_attach_choice()
		if scripted_attach.is_empty():
			return

	# Phase 0.2: Build candidate targets (active + bench)
	var candidates = get_all_cpu_field_pokemon()

	# Phase 2: Score every (pokemon, energy_card) pair
	var scored_pairs = []
	for pokemon in candidates:
		var key = pokemon.get_instance_id()
		var pokemon_data = cpu_eval["pokemon_data"].get(key, {})
		for energy_card in energy_cards_in_hand:
			# EX14 Cursed Glare (Dusclops ex14-17): can't attach a Special Energy (except Darkness/Metal)
			# from hand to the CPU's Active while the player's Active Dusclops has this Body.
			if main.powers_and_bodies.check_ex14_cursed_glare_blocks_energy(energy_card, pokemon):
				continue
			var score = score_energy_pair(pokemon, energy_card, cpu_eval, pokemon_data)
			scored_pairs.append({
				"pokemon": pokemon,
				"energy_card": energy_card,
				"score": score
			})

	# CPU v2 (user, 2026-11-14: "don't end the turn without attaching if it can"): drop the pairs the rules would refuse
	# BEFORE choosing - the best pair used to be picked first and, if a Special Energy rule / Pure Body / Anti-Lightning /
	# type immunity / Freeze Lock refused it, the phase returned with nothing attached at all.
	scored_pairs = scored_pairs.filter(func(sp): return _cpu_attach_refused(sp["energy_card"], sp["pokemon"]) == "")
	# CPU v2: never onto something that can't use Energy at all (Clefairy Doll, a Fossil with nothing to evolve into) -
	# kept in hand it can still go on the next real attacker.
	if CpuWeights.on("rule.energy_tryon"):
		scored_pairs = scored_pairs.filter(func(sp): return not _cpu_energy_dead_target(sp["pokemon"], sp["energy_card"]))
	scored_pairs = scored_pairs.filter(func(sp): return not _cpu_one_turn_energy_wasted(sp["pokemon"], sp["energy_card"]))
	if scored_pairs.is_empty():
		print("CPU: Not attaching Energy — holding energy cards but every attachment is blocked (e.g. Cursed Glare)")
		return

	# Phase 3.1: Sort by score descending
	scored_pairs.sort_custom(func(a, b): return a["score"] > b["score"])
	var best = scored_pairs[0]

	# Phase 3.3: Tiebreaking
	best = resolve_energy_tiebreak(scored_pairs, cpu_eval)
	# OLD ISSUE 375 PLANNER: the multi-turn plan's Energy target wins when it is a legal, sane attachment.
	var _pl_e: Dictionary = cpu_plan("energy")
	var _cpu_e_target = best["pokemon"]
	if not _pl_e.is_empty() and _pl_e["desc"].get("energy_card") != null and _pl_e["desc"]["energy_card"] != _cpu_e_target \
			and float(_pl_e["value"]) - CpuPlanner.best_where(_pl_e, func(d): return d.get("energy_card") == _cpu_e_target) >= CpuWeights.g("plan.margin", 60.0):
		var pick = null
		for sp in scored_pairs:
			if sp["pokemon"] == _pl_e["desc"]["energy_card"] and float(sp["score"]) > -300.0 and (pick == null or float(sp["score"]) > float(pick["score"])):
				pick = sp
		if pick != null and pick != best:
			best = pick
	# OLD ISSUE 375 branch replay: another legal attachment, or none at all (last option).
	var _e_opts: Array = scored_pairs.filter(func(sp): return float(sp["score"]) > -500.0)
	if best in _e_opts:
		var _e_labels: Array = _e_opts.map(func(sp): return sp["energy_card"].metadata.get("name", "") + " -> " + sp["pokemon"].metadata.get("name", ""))
		_e_labels.append("no attach")
		var _e_pick := CpuWeights.branch_point("energy", _e_opts.size() + 1, _e_opts.find(best), _e_labels)
		if _e_pick != _e_opts.find(best):
			_branch_note()
			if _e_pick >= _e_opts.size():
				return
			best = _e_opts[_e_pick]

	# Phase 3.4: Always attach even if score is negative
	var target = best["pokemon"]
	var energy = best["energy_card"]
	if not scripted_attach.is_empty():
		energy = scripted_attach[0]
		target = scripted_attach[1]

	print("CPU attaching " + energy.metadata["name"] + " to " + target.metadata["name"] + " (Score: " + str(int(best["score"])) + ")")

	# Check special energy attachment restrictions
	var subtypes = energy.metadata.get("subtypes", [])
	if "Special" in subtypes:
		var attach_check = main.special_energy_effects.can_attach_to(energy, target)
		if not attach_check["allowed"]:
			print("CPU energy attachment blocked: ", attach_check["reason"])
			return
	# Pure Body (Suicune): block Water Energy if Suicune has no energies to discard
	if main.powers_and_bodies.check_pure_body_block(energy, target):
		print("CPU energy attachment blocked: Pure Body — no energy to discard")
		return
	# ECARD2 Anti-Lightning (Zapdos): can't attach Lightning Energy from hand to Zapdos
	if main.powers_and_bodies.check_anti_lightning_block(energy, target):
		print("CPU energy attachment blocked: Anti-Lightning")
		return
	# ECARD3 Water Immunity (Articuno) / Fire Immunity (Moltres): can't attach that type of Energy
	if main.powers_and_bodies.check_ecard3_type_immunity_block(energy, target):
		print("CPU energy attachment blocked: type immunity")
		return

	# EX5 Freeze Lock (Regice ex ex5-97): can't attach Energy from hand to a Freeze-Locked Pokemon
	if target.has_effect("ex5_energy_lock"):
		print("CPU energy attachment blocked: Freeze Lock")
		return

	# ISSUE #285: measure the sleeve WHERE IT SITS IN THE OPPONENT'S FAN, before the
	# erase below takes its node away. Same reasoning as the player's own attach
	# (#283) - the flight used to start at the hand container's left edge.
	var energy_from: Dictionary = main.hand_card_rect(energy, true)   # FLIGHTS: computed slot (right even if the fan is hidden)
	# Perform the attachment
	main.opponent_hand.erase(energy)
	target.attached_energies.append(energy)
	# EX5 Island Cave (ex5-89): attaching to a Water/Fighting/Metal Pokemon clears Special Conditions
	main.trainer_effects.ex5_island_cave_on_attach(target, true)
	# MATCH EFFECT: extra_energy_per_turn — flag only set once the per-turn limit is reached
	main.opponent_energy_attach_count += 1
	main.opponent_energy_played_this_turn = main.opponent_energy_attach_count >= main.match_effects.energy_attach_limit(true)
	main.opponent_energy_attached_to = target   # AUDIT 2026-11-18 #48

	# ISSUE #6 FIX ACTIVE: every CPU action follows the same three beats — announce what the
	# opponent is ABOUT to do, play the animation, then snap the board to the new state. This
	# matches how evolving already reads, so the whole turn narrates consistently.
	await main.show_message("Opponent attached " + energy.metadata["name"].to_upper() + " to their " + target.metadata["name"].to_upper() + "!")
	if main._should_bail(): return

	var energy_target_node = main.opponent_energy_container if target == main.opponent_active_pokemon else main.opponent_bench_container
	var energy_texture = main.get_card_texture(energy)
	# ISSUE #285: THE ENERGY LANDS ON ITS SLOT AND SINKS BEHIND THE POKEMON.
	#
	# Two separate faults on the bench branch. It aimed at the Pokemon's OWN
	# position - "the origin of the pokemon it's being attached to" - rather than
	# at the slot the energy ends up in, and it arrived on TOP of the card and
	# vanished, because an attached energy is drawn peeking out from BEHIND. The
	# `arrive_behind` flag (#236) is exactly that hand-off: the ghost drops to
	# ANIM_BEHIND_Z at 82% of the flight, so it slides under the card instead of
	# over it. Both branches get it - the Active's stack sits behind the card too.
	if target == main.opponent_active_pokemon:
		# ISSUE #41 FIX: fly the Energy to its EXACT final slot in the opponent Active energy stack
		# (position AND size), read off the freshly-built stack. Previously it flew to the Active card's
		# position (which for the opponent sat ~300px left of the energy stack) and then snapped over.
		var slot_rect = main.measure_and_hide_new_active_energy_slot(true)
		var slot_pos = slot_rect.get("position", main._ANIM_POS_SENTINEL)
		var slot_size = slot_rect.get("size", main.ATTACH_CARD_SIZE)
		await main.animate_card_a_to_b(main.opponent_hand_container, energy_target_node, 0.2,
			energy_texture, energy_from.get("size", main.card_scales[12]),
			slot_size, slot_pos, true,
			energy_from.get("position", main._ANIM_POS_SENTINEL))
	else:
		# ISSUE #20 / #284: the benched Pokemon's real slot rect, at its real size.
		var bench_loc = main.get_pokemon_screen_location(target)
		# MATCH FLAIR: slid in under the benched Pokemon by hand (Match_Flair tuck).
		main.flight_land_style = "tuck"
		main.flight_tuck = {"target": target, "card": energy}
		await main.animate_card_a_to_b(main.opponent_hand_container, energy_target_node, 0.2,
			energy_texture, energy_from.get("size", main.card_scales[12]),
			bench_loc.get("size", main.BENCH_CARD),
			bench_loc.get("position", main._ANIM_POS_SENTINEL), true,
			energy_from.get("position", main._ANIM_POS_SENTINEL))
	if main._should_bail(): return

	main.refresh_hand_display(true)
	main.display_pokemon(true)
	main.display_active_pokemon_energies(true)
	await get_tree().process_frame
	if main._should_bail(): return
	await main.play_energy_attached_effect(target, energy)
	if main._should_bail(): return
	
	# Apply special energy on-attach effects (Rainbow self-damage, Full Heal cure, Potion heal, etc.)
	if "Special" in subtypes:
		await main.special_energy_effects.apply_on_attach_effects(energy, target, true)
		if main._should_bail(): return
		# EX11 Delta Moon (Umbreon δ): opponent attaching a Special Energy takes 1 counter on that Pokemon.
		await main.powers_and_bodies.check_ex11_delta_moon(target, true)
		if main._should_bail(): return

	# GYM2 Blaine's Ninetales Healing Fire — heal 10 when Fire energy is attached from hand
	await main.powers_and_bodies.check_healing_fire(target, energy, true)
	if main._should_bail(): return
	# NEO2 Energy Evolution (Eevee neo2-38): on energy attach, flip for matching evo
	await main.powers_and_bodies.check_energy_evolution(target, energy, true)
	if main._should_bail(): return
	# GYM2 Sabrina's Gastly Gaseous Form — +10 HP per Psychic energy attached
	main.powers_and_bodies.refresh_gaseous_form_hp()
	# NEO3 Triggered Poison (Crobat neo3-4): if energy is attached to a pokemon with triggered_poison_active, poison it
	await main.powers_and_bodies.check_triggered_poison(target, true)
	if main._should_bail(): return
	# NEO3 Lightning Burst (Raikou neo3-13): Lightning Energy from hand -> the player switches in a Benched Pokemon
	await main.powers_and_bodies.check_lightning_burst(target, energy, true)
	if main._should_bail(): return
	# NEO4 Conductivity (Dark Ampharos neo4-1): opponent's Ampharos deals 10 to this Pokemon
	await main.powers_and_bodies.check_neo4_conductivity(target, true)   # AUDIT 2026-11-18 #135
	if main._should_bail(): return
	# NP Pure Body (Suicune): discard an energy after Water Energy attached
	await main.powers_and_bodies.check_pure_body_discard(energy, target, true)
	if main._should_bail(): return
	# ECARD2 Pokemon Park: energy attached from hand to a Benched Pokemon heals 1 damage counter
	if target != main.opponent_active_pokemon:
		main.trainer_effects.pokemon_park_on_bench_energy_attach(target, true)
	# ECARD2/ECARD3 Crystal Type: matching-type Energy attach temporarily changes the holder's type
	main.powers_and_bodies.check_crystal_type_attach(target, energy, true)
	# ECARD3 Self-healing (Flareon): Fire Energy attach from hand cures all Special Conditions
	main.powers_and_bodies.check_ecard3_self_healing(target, energy, true)
	# EX1 Natural Cure (Combusken/Grovyle/Marshtomp): matching-type Energy attach cures all Special Conditions
	main.powers_and_bodies.check_ex1_natural_cure(target, energy, true)
	# EX1 Natural Remedy (Swampert ex1-23): Water Energy attach from hand heals 1 damage counter
	main.powers_and_bodies.check_ex1_natural_remedy(target, energy, true)
	# EX12 Reactive Healing (Tangela) / Fire Remedy (Arcanine ex): on-attach body triggers.
	main.powers_and_bodies.check_ex12_reactive_healing(target, energy, true)
	main.powers_and_bodies.check_ex12_fire_remedy(target, energy, true)
	# EX7 Saturation (Quagsire ex7-26 / Wooper ex7-81): Water Energy attach clears conditions + heals
	main.powers_and_bodies.check_ex7_saturation(target, energy, true)
	# EX8 Lightning Burst (Rocket's Raikou ex ex8-108): Darkness Energy attach may switch a Defender
	await main.powers_and_bodies.check_ex8_lightning_burst(target, energy, true)

	# MATCH EFFECTS: energy_attach_halve_hp / energy_attach_full_heal
	await main.apply_energy_attach_match_effects(target, true)
	if main._should_bail(): return

	# Fix 2: Invalidate CPU evaluation cache after energy attachment
	invalidate_cpu_evaluation()
	
# Chooses and executes an attack to end the CPU turn (Phase 8)
# ISSUE #36 FIX (retest) helpers -------------------------------------------------------------------

# True if this Pokemon is certain to be KO'd before it can act on the CPU's next turn: either the
# player has a guaranteed lethal attack (cpu_active_guaranteed_ko) or it's poisoned/damaged enough
# that the between-turns poison tick alone will finish it.
func _active_is_doomed(pokemon: card_object, cpu_eval: Dictionary) -> bool:
	if cpu_eval.get("cpu_active_guaranteed_ko", false):
		return true
	# ISSUE #107: was a raw `current_hp <= poison_damage` test, which missed the poison_damage_multiplier
	# match effect and ignored burn entirely. Route through the shared helper so every status that is
	# guaranteed to tick counts.
	if status_damage_before_next_attack(pokemon, true) >= pokemon.current_hp:
		return true
	return false

# True if attaching an energy of one of `energy_types` would let this Pokemon KO the player's Active
# THIS turn (an attack that is exactly 1 energy short, unlocked by this type, that reaches lethal).
# Extracted from the original score_active_ko_threat logic so the guards above can reuse it.
func energy_enables_ko_this_turn(pokemon: card_object, energy_types: Array, pokemon_data: Dictionary) -> bool:
	if main.player_active_pokemon == null:
		return false
	var cpu_types = pokemon.metadata.get("types", ["Colorless"])
	var player_hp = main.player_active_pokemon.current_hp
	for attack in pokemon_data.get("attack_data", []):
		if attack["unmet"] != 1:
			continue
		var remaining = get_remaining_requirement(attack, pokemon)
		if remaining == "":
			continue
		var type_matches = remaining == "Colorless"
		if not type_matches:
			for provided in energy_types:
				if provided == remaining or provided == "Any":
					type_matches = true
					break
		if not type_matches:
			continue
		var result = main.calculate_final_damage(attack["damage_min"], cpu_types, main.player_active_pokemon, pokemon)
		if result["damage"] >= player_hp:
			return true
	return false

# True if the Active has every attack's energy requirement already met AND gains nothing from more
# energy — i.e. it can't evolve into an energy-hungry form and has no "does more damage for each extra
# Energy" scaling attack still under its cap. Used to deprioritise banking surplus energy on it.
func _active_fully_powered_no_benefit(pokemon: card_object, pokemon_data: Dictionary) -> bool:
	for attack in pokemon_data.get("attack_data", []):
		if attack["unmet"] > 0:
			return false
	# Evolution that would want more energy — keep powering.
	if pokemon_data.get("can_evolve_further", false) and pokemon_data.get("evolved_form_needs_energy", false):
		return false
	# Extra-energy scaling attack (Poliwag/Blastoise "does more damage for each ... Energy attached"):
	# more energy still helps, so don't treat as over-powered. Conservative text check.
	for attack in pokemon.metadata.get("attacks", []):
		var atk_text = attack.get("text", "").to_lower()
		if "more damage for each" in atk_text and "not used to pay" in atk_text:
			return false
	return true

func score_energy_pair(pokemon: card_object, energy_card: card_object, cpu_eval: Dictionary, pokemon_data: Dictionary) -> float:
	var score = 0.0
	var is_active = (pokemon == main.opponent_active_pokemon)
	var energy_types = main.get_energy_provided_by_card(energy_card)

	# ISSUE #36 FIX (retest): dominant guards that run BEFORE the additive bonuses (+90 Active, type
	# match, "needs energy", etc.) so those can't out-weigh them. These stop the CPU pouring surplus
	# Energy into the Active when a bench Pokemon could actually use it. A needy bench scores ~+90..+110,
	# so a dominant negative here guarantees the bench wins.
	if is_active:
		var _can_atk: bool = pokemon_data.get("can_attack", false)
		var _doomed: bool = _active_is_doomed(pokemon, cpu_eval)
		var _enables_ko: bool = energy_enables_ko_this_turn(pokemon, energy_types, pokemon_data)
		# (a) Active can already attack this turn but is GUARANTEED to be KO'd before its next turn
		#     (lethal player attack OR poison/lethal existing damage). Extra Energy is wasted unless it
		#     secures a KO right now — the flying poisoned 10-HP Pikachu with 3 Energy + 4 empty bench.
		if CpuWeights.on("rule.energy_doomed_guard") and _can_atk and _doomed and not _enables_ko:
			return -400.0
		# ISSUE #107 FIX ACTIVE: (a) only fired when the Active could ALREADY attack, so the CPU happily
		# poured Energy into a Pokemon that its own poison was certain to knock out before it ever got
		# to use it. Energy sunk into a Pokemon dying to status is gone whether or not it can attack —
		# only an attach that wins the KO *this* turn is worth making.
		if CpuWeights.on("rule.energy_doomed_guard") and cpu_eval.get("cpu_active_dies_to_status", false) and not _enables_ko:
			return -400.0
		# (b) Active is fully powered (every attack's Energy met) with no evolution or extra-Energy
		#     scaling benefit. Banking more on it beats nothing — let a needy bench win. The Sandshrew
		#     with 2 Energy already + empty bench Sandshrew/Diglett case.
		if CpuWeights.on("rule.energy_full_guard") and not _enables_ko and _active_fully_powered_no_benefit(pokemon, pokemon_data):
			return -300.0

	# ISSUE #177: UTILITY ENERGY IS ONLY WORTH PLAYING WHEN ITS UTILITY LANDS.
	#
	# Full Heal Energy and Potion Energy both provide a single Colorless — the
	# weakest energy in the game — and are worth holding for the turn their real
	# effect matters. The CPU was treating them as ordinary Colorless and put a
	# Full Heal Energy on a benched Dark Primeape, which has no Colorless cost to
	# pay AND cannot carry a Special Condition to be cured of.
	var util_penalty := _score_utility_energy(pokemon, energy_card, is_active, energy_types)
	if util_penalty <= -500.0:
		return util_penalty
	score += util_penalty

	# DCE restriction: only attach to pokemon with an attack requiring 2+ Colorless
	if main.trainer_effects.is_double_colorless_energy(energy_card):
		var has_2_colorless_attack = false
		for attack in pokemon.metadata.get("attacks", []):
			var colorless_count = 0
			for req in attack.get("cost", []):
				if req == "Colorless":
					colorless_count += 1
			if colorless_count >= 2:
				has_2_colorless_attack = true
				break
		if not has_2_colorless_attack:
			return -500.0  # Hard disqualification: this pokemon can't effectively use DCE

	# CPU v2 ENERGY TRY-ON (user, 2026-11-14 - the Rhyhorn turn): attach it for a moment and see whether ANY attack gets
	# closer to paid (or a scaling attack hits harder, or an evolution in hand/deck needs it). Grass then Fire then Grass
	# then Fire on a Rhyhorn that only lacked a Fighting scored as "fills a Colorless slot" every time, because the old
	# checks asked "does the cost have a Colorless slot?" not "is that slot still empty?". An Energy that pays nothing
	# goes last - any Pokémon it does help wins.
	var tryon := {}
	if CpuWeights.on("rule.energy_tryon"):
		tryon = cpu_energy_tryon(pokemon, energy_card)
		if not tryon["now"] and int(tryon["evo"]) == 0 and util_penalty <= 0.0:
			# ...except toward the retreat of a stranded Active (can't attack, can't yet pay to leave, someone to swap in).
			if is_active and not bool(pokemon_data.get("can_attack", false)) and not main.opponent_bench.is_empty() \
					and main.get_retreat_cost(pokemon) > pokemon.attached_energies.size():
				return -140.0
			return -260.0 + (6.0 if is_active else 0.0) + float(pokemon.current_hp) * 0.02
		if tryon["now"] and tryon["typed"]:
			score += 15.0     # pays a typed slot: the scarcer Energy goes where only it will do
		# Only an evolution still in the DECK could use it, and this Pokémon can already attack: a Benched Pokémon it
		# helps right now comes first (the Rhyhorn that kept taking Fighting for a Rhydon it hadn't drawn).
		if not tryon["now"] and int(tryon["evo"]) == 1 and bool(pokemon_data.get("can_attack", false)):
			score -= 120.0
		if is_active and tryon["unlock"] and _cpu_active_can_attack_or_could(pokemon):
			score += 40.0     # it attacks THIS turn

	# Flat active/bench modifier: active pokemon almost always takes priority.
	# ISSUE #36 FIX: bumped the Active bonus by +50 (40 -> 90) to put more weight on keeping the
	# Active powered up rather than feeding the bench.
	if is_active:
		score += CpuWeights.g("energy.active_bonus", 90.0)
	else:
		score -= CpuWeights.g("energy.bench_penalty", 20.0)

	# ISSUE #36 FIX: penalise attaching Energy to a DAMAGED Pokemon — it may be knocked out before
	# it can use the Energy, wasting the attach. Penalty scales with damage taken: (100 - HP%).
	# A full-HP Pokemon = 0 penalty; a 20/40 HP Magnemite (50%) = -50.
	var max_hp_35 = int(pokemon.metadata.get("hp", "0"))
	if max_hp_35 > 0:
		var hp_percent_35 = float(pokemon.current_hp) / float(max_hp_35) * 100.0
		var hp_penalty_35 = 100.0 - hp_percent_35
		if hp_penalty_35 > 0.0:
			hp_penalty_35 *= CpuWeights.g("energy.damaged_penalty", 1.0)
			score -= hp_penalty_35
	
	# 2.1, 2.2, 2.3: Energy type matching (can disqualify a pair)
	# CPU v2: an Energy that only helps a future evolution is scored by score_evolution_potential, not as a match now.
	var helps_now: bool = tryon.is_empty() or bool(tryon["now"])
	if helps_now:
		score += score_energy_type_match(pokemon, energy_types, pokemon_data, is_active)

	# 2.4, 2.5: Active pokemon needs energy
	if is_active and helps_now:
		score += score_active_needs_energy(pokemon, energy_types, pokemon_data)

	# 2.6: Active pokemon already fully powered
	if is_active:
		score += score_active_overpowered(pokemon_data, cpu_eval)

	# 2.7, 2.8, 2.9: Active pokemon under KO threat
	if is_active:
		score += score_active_ko_threat(pokemon, energy_types, pokemon_data, cpu_eval)

	# 2.10, 2.11: Evolution potential
	score += score_evolution_potential(pokemon, pokemon_data, cpu_eval, is_active)

	# 2.12, 2.13, 2.14: Bench pokemon scoring
	if not is_active:
		score += score_bench_candidate(pokemon, pokemon_data, cpu_eval)

	# 2.15: Attack self-discard consideration
	score += score_self_discard_penalty(pokemon)

	# Special energy scoring (Rainbow self-damage, Full Heal cure, etc.)
	var subtypes = energy_card.metadata.get("subtypes", [])
	if "Special" in subtypes:
		score += main.special_energy_effects.score_special_energy_attachment(energy_card, pokemon, is_active)

	# EXTRA ENERGY BEYOND COST: Score bonus for attacks like Poliwag/Blastoise that do more damage with extra energy
	if is_active:
		for attack in pokemon.metadata.get("attacks", []):
			var atk_text = attack.get("text", "").to_lower()
			if "more damage for each" in atk_text and "not used to pay" in atk_text:
				# Check if we haven't hit the cap yet
				var cost = attack.get("cost", [])
				var bonus_type = ""
				var type_keywords = ["water", "fire", "grass", "lightning", "psychic", "fighting"]
				for tkw in type_keywords:
					if tkw + " energy attached" in atk_text:
						bonus_type = tkw.capitalize()
						break
				if bonus_type != "":
					var current_of_type = 0
					for e in pokemon.attached_energies:
						if bonus_type in main.get_energy_provided_by_card(e):
							current_of_type += 1
					var needed_for_cost = 0
					for c in cost:
						if c == bonus_type:
							needed_for_cost += 1
					var extra = max(0, current_of_type - needed_for_cost)
					# Parse cap
					var cap = 99
					if "after the" in atk_text and ("don't count" in atk_text or "doesn't count" in atk_text):
						var after_pos = atk_text.find("after the")
						var after_text = atk_text.substr(after_pos + 10, 10)
						var cap_num = ""
						for ch in after_text:
							if ch.is_valid_int():
								cap_num += ch
							else:
								break
						if cap_num != "":
							cap = max(0, int(cap_num) - needed_for_cost)
					
					if extra < cap:
						# We can benefit from more energy of this type
						var provides_bonus_type = false
						for provided in energy_types:
							if provided == bonus_type:
								provides_bonus_type = true
								break
						if provides_bonus_type:
							# Check if CPU won't be KO'd next turn (no point in over-investing)
							var ko_threats = evaluate_ko_threats()
							if not ko_threats["cpu_active_guaranteed_ko"]:
								score += CpuWeights.g("energy.extra_energy_attack", 60.0)
								print("ENERGY SCORE: +60 for extra energy bonus attack on ", pokemon.metadata["name"])

	# OLD ISSUE 375 LOOKAHEAD (phase 2): what this Energy does to the next exchange — on the Active, and on a Benched
	# Pokémon that will have to take over if the Active is likely to fall.
	if CpuWeights.on("rule.lookahead") and score > -300.0:
		var la_e: float = _la().energy_value(pokemon, energy_card)
		if la_e != 0.0:
			score += la_e

	return score
	
# 2.1, 2.2, 2.3: Checks if energy type is useful for this pokemon
func score_energy_type_match(pokemon: card_object, energy_types: Array, pokemon_data: Dictionary, is_active: bool) -> float:
	var score = 0.0
	var attack_data = pokemon_data.get("attack_data", [])

	# Gather all specific (non-colorless) energy types needed across all attacks
	var needed_types = []
	for attack in attack_data:
		for req in attack.get("cost", []):
			if req != "Colorless" and req not in needed_types:
				needed_types.append(req)

	# Check if this energy provides a type that matches any attack cost
	var has_type_match = false
	for provided in energy_types:
		if provided in needed_types or provided == "Any":
			has_type_match = true
			break

	# Direct type match — this energy is exactly what the pokemon wants
	if has_type_match:
		score += CpuWeights.g("energy.type_match", 80.0) if is_active else CpuWeights.g("energy.type_match", 60.0)
		return score

	# Check if this pokemon has any attacks with unmet colorless slots
	var has_unmet_colorless_slots = false
	for attack in attack_data:
		if attack["unmet"] <= 0:
			continue
		# Count how many colorless slots exist in this attack's cost
		var colorless_in_cost = attack["cost"].count("Colorless")
		if colorless_in_cost > 0:
			has_unmet_colorless_slots = true
			break

	# Any energy can fill colorless slots — moderate positive match
	if has_unmet_colorless_slots:
		score += CpuWeights.g("energy.colorless_slot", 50.0) if is_active else CpuWeights.g("energy.colorless_slot", 35.0)
		return score

	# 2.2: Does attaching this energy fill a colorless slot and unlock an attack?
	var unlocks_via_colorless = false
	for attack in attack_data:
		if attack["unmet"] <= 0:
			continue
		var colorless_in_cost = attack["cost"].count("Colorless")
		if colorless_in_cost == 0:
			continue
		if attack["unmet"] == 1:
			var typed_unmet = attack["unmet"] - colorless_in_cost
			if typed_unmet <= 0:
				unlocks_via_colorless = true
				break

	if unlocks_via_colorless:
		score += 40.0 if is_active else 30.0
		return score

	# 2.3: Check if ANY pokemon in play needs this energy type specifically
	var any_pokemon_needs_type = false
	for field_pokemon in get_all_cpu_field_pokemon():
		if field_pokemon == pokemon:
			continue
		for attack in field_pokemon.metadata.get("attacks", []):
			for req in attack.get("cost", []):
				if req != "Colorless":
					for provided in energy_types:
						if provided == req or provided == "Any":
							any_pokemon_needs_type = true

	if any_pokemon_needs_type:
		score -= CpuWeights.g("energy.needed_elsewhere", 200.0)
		return score

	# Nobody needs this type — colorless fallback scoring
	var total_unmet_colorless = 0
	for attack in attack_data:
		if attack["unmet"] > 0:
			total_unmet_colorless += attack["cost"].count("Colorless")

	if total_unmet_colorless > 0:
		score += total_unmet_colorless * 5.0
		if is_active:
			score += 10.0
		return score

	score -= 200.0
	return score
	
# 2.4, 2.5: Active pokemon has unmet energy requirements
func score_active_needs_energy(pokemon: card_object, energy_types: Array, pokemon_data: Dictionary) -> float:
	var score = 0.0
	var attack_data = pokemon_data.get("attack_data", [])

	# 2.4: Active has at least one attack with unmet energy
	var has_unmet = false
	var lowest_unmet = 999
	for attack in attack_data:
		if attack["unmet"] > 0:
			has_unmet = true
			if attack["unmet"] < lowest_unmet:
				lowest_unmet = attack["unmet"]

	if has_unmet:
		score += CpuWeights.g("energy.active_needs", 80.0)
		# Progress bonus: the closer to unlocking, the more valuable each energy is
		if lowest_unmet <= 3:
			score += max(0.0, CpuWeights.g("energy.active_progress", 80.0) - (lowest_unmet * 20.0))

	# 2.5: Would this specific energy unlock a currently unusable attack?
	for attack in attack_data:
		if attack["unmet"] != 1:
			continue
		var remaining_type = get_remaining_requirement(attack, pokemon)
		if remaining_type == null:
			continue
		if remaining_type == "Colorless":
			score += CpuWeights.g("energy.unlocks_attack", 100.0)
			break
		for provided in energy_types:
			if provided == remaining_type or provided == "Any":
				score += CpuWeights.g("energy.unlocks_attack", 100.0)
				break

	return score
	
# Returns the energy type of the single remaining unmet requirement, or null if not exactly 1 unmet
func get_remaining_requirement(attack_info: Dictionary, pokemon: card_object) -> String:
	if attack_info["unmet"] != 1:
		return ""
	var cost = attack_info["cost"].duplicate()

	# Build the available energy pool from attached energies
	var pool = []
	for attached in pokemon.attached_energies:
		pool.append_array(main.get_energy_provided_by_card(attached))

	# Remove typed requirements that are already satisfied
	for req in cost:
		if req == "Colorless":
			continue
		var idx = pool.find(req)
		if idx != -1:
			pool.remove_at(idx)
			cost[cost.find(req)] = "_SATISFIED_"
		else:
			var any_idx = pool.find("Any")
			if any_idx != -1:
				pool.remove_at(any_idx)
				cost[cost.find(req)] = "_SATISFIED_"
			else:
				return req

	# All typed requirements met — remaining must be colorless
	for req in cost:
		if req == "Colorless":
			if pool.size() > 0:
				pool.remove_at(0)
			else:
				return "Colorless"

	return ""

# 2.6: Penalises over-investment when active is already fully powered
func score_active_overpowered(pokemon_data: Dictionary, cpu_eval: Dictionary) -> float:
	var attack_data = pokemon_data.get("attack_data", [])

	# Check if all attacks already have energy requirements met
	var all_attacks_met = true
	for attack in attack_data:
		if attack["unmet"] > 0:
			all_attacks_met = false
			break

	if not all_attacks_met:
		return 0.0

	# Exception: if this pokemon can evolve and the evolved form needs more energy
	if pokemon_data.get("can_evolve_further", false) and pokemon_data.get("evolved_form_needs_energy", false):
		return 0.0

	return CpuWeights.g("energy.overpowered", -100.0)

# 2.7, 2.8, 2.9: Adjusts score when active is threatened with KO
func score_active_ko_threat(pokemon: card_object, energy_types: Array, pokemon_data: Dictionary, cpu_eval: Dictionary) -> float:
	var score = 0.0
	var can_attack = pokemon_data.get("can_attack", false)
	var guaranteed_ko = cpu_eval.get("cpu_active_guaranteed_ko", false)
	var potential_ko = cpu_eval.get("cpu_active_potential_ko", false)
	var bench_ko_threat = cpu_eval.get("player_bench_ko_threat", false)

	if not guaranteed_ko and not potential_ko and not bench_ko_threat:
		return 0.0

	# 2.8: Check if attaching this energy would enable a KO on the player's active
	var enables_ko = false
	if main.player_active_pokemon != null:
		var cpu_types = pokemon.metadata.get("types", ["Colorless"])
		var player_hp = main.player_active_pokemon.current_hp
		var attack_data = pokemon_data.get("attack_data", [])

		for attack in attack_data:
			if attack["unmet"] != 1:
				continue
			var remaining = get_remaining_requirement(attack, pokemon)
			if remaining == "":
				continue
			var type_matches = remaining == "Colorless"
			if not type_matches:
				for provided in energy_types:
					if provided == remaining or provided == "Any":
						type_matches = true
						break
			if not type_matches:
				continue
			var result = main.calculate_final_damage(attack["damage_min"], cpu_types, main.player_active_pokemon, pokemon)
			if result["damage"] >= player_hp:
				enables_ko = true
				break

	if enables_ko:
		# Striking first is extremely valuable — override KO threat penalties
		if cpu_eval.get("cpu_prizes_remaining", 6) == 1:
			return 500.0
		return CpuWeights.g("energy.enables_ko", 250.0)

	# 2.7a: Guaranteed KO and active can already attack — don't invest further
	if guaranteed_ko and can_attack:
		# 2.9: Partial override — extra damage before going down if bench backup exists
		if cpu_eval.get("has_viable_bench_attacker", false):
			var unlocks_stronger = false
			for attack in pokemon_data.get("attack_data", []):
				if attack["unmet"] == 1:
					unlocks_stronger = true
					break
			if unlocks_stronger:
				return CpuWeights.g("energy.doomed_unlock", -80.0)
		return CpuWeights.g("energy.doomed_can_attack", -150.0)

	# 2.7c: Guaranteed KO and cannot attack yet
	if guaranteed_ko and not can_attack:
		var would_enable_attack = false
		for attack in pokemon_data.get("attack_data", []):
			if attack["unmet"] == 1:
				would_enable_attack = true
				break
		
		if not would_enable_attack:
			return CpuWeights.g("energy.doomed_no_attack", -200.0)
		else:
			return CpuWeights.g("energy.doomed_enable", -100.0)
			
	return 0.0

# 2.10, 2.11: Scores evolution potential for energy investment
func score_evolution_potential(pokemon: card_object, pokemon_data: Dictionary, cpu_eval: Dictionary, is_active: bool) -> float:
	var score = 0.0
	var has_evo_in_hand = pokemon_data.get("evolution_in_hand", null) != null
	var has_evo_in_deck = pokemon_data.get("evolution_in_deck_or_prizes", false)
	var needs_energy = pokemon_data.get("evolved_form_needs_energy", false)

	# 2.10a: Evolution in hand and evolved form needs more energy
	if has_evo_in_hand and needs_energy:
		score += CpuWeights.g("energy.evo_in_hand", 100.0)

	# 2.10b: Evolution in deck/prizes only — less certain
	elif has_evo_in_deck and needs_energy:
		score += CpuWeights.g("energy.evo_in_deck", 50.0)

	# 2.11: Active already doing its job — redirect to evolving bench pokemon
	if is_active and cpu_eval.get("cpu_can_ko_player_active", false):
		var dominated_by_bench_evo = false
		for bench_pokemon in main.opponent_bench:
			var bench_key = bench_pokemon.get_instance_id()
			var bench_data = cpu_eval["pokemon_data"].get(bench_key, {})
			var bench_has_evo = bench_data.get("evolution_in_hand", null) != null or bench_data.get("evolution_in_deck_or_prizes", false)
			var bench_needs_energy = bench_data.get("evolved_form_needs_energy", false)
			if bench_has_evo and bench_needs_energy:
				dominated_by_bench_evo = true
				break

		if dominated_by_bench_evo:
			score -= CpuWeights.g("energy.bench_evo_redirect", 70.0)

	return score

# 2.12, 2.13, 2.14: Scores bench pokemon as energy targets
func score_bench_candidate(pokemon: card_object, pokemon_data: Dictionary, cpu_eval: Dictionary) -> float:
	var score = 0.0
	var attack_data = pokemon_data.get("attack_data", [])

	# 2.12: Base score for bench pokemon with unmet energy
	var has_unmet = false
	for attack in attack_data:
		if attack["unmet"] > 0:
			has_unmet = true
			break

	if has_unmet:
		score += CpuWeights.g("energy.bench_needs", 50.0)

	# 2.13: Boost bench when active is doomed and can already attack
	var active_doomed = cpu_eval.get("cpu_active_guaranteed_ko", false)
	var active_key = main.opponent_active_pokemon.get_instance_id() if main.opponent_active_pokemon != null else -1
	var active_data = cpu_eval["pokemon_data"].get(active_key, {})
	var active_can_attack = active_data.get("can_attack", false)

	if active_doomed and active_can_attack:
		score += CpuWeights.g("energy.bench_active_doomed", 100.0)

		# Prefer bench pokemon that can survive the player's strongest usable attack
		if main.player_active_pokemon != null:
			var player_types = main.player_active_pokemon.metadata.get("types", ["Colorless"])
			var player_max_damage = 0
			for attack in main.player_active_pokemon.metadata.get("attacks", []):
				if get_unmet_energy_count(attack, main.player_active_pokemon) > 0:
					continue
				var damage_range = main.attack_effects.estimate_attack_damage_range(attack)
				var result = main.calculate_final_damage(damage_range["max"], player_types, pokemon, main.player_active_pokemon)
				player_max_damage = max(player_max_damage, result["damage"])

			if pokemon.current_hp > player_max_damage:
				score += 40.0

	# 2.14: Proximity bonus — fewer unmet energy means closer to attacking
	var lowest_unmet = 999
	for attack in attack_data:
		if attack["unmet"] > 0 and attack["unmet"] < lowest_unmet:
			lowest_unmet = attack["unmet"]

	if lowest_unmet < 999:
		score += max(0.0, CpuWeights.g("energy.bench_progress", 60.0) - (lowest_unmet * 20.0))

	return score

# 2.15: Penalises pokemon whose preferred attack discards attached energy
func score_self_discard_penalty(pokemon: card_object) -> float:
	var pokemon_name = pokemon.metadata.get("name", "")
	var max_attack = get_maximum_damage_attack(pokemon)

	if max_attack.is_empty():
		return 0.0

	var penalty = get_attack_text_penalty(max_attack.get("text", ""), pokemon_name)

	# Scale down — this is a tiebreaker, not a dealbreaker
	return penalty * 0.3

# Resolves tiebreaks when multiple pairs share the highest score (3.3)
func resolve_energy_tiebreak(scored_pairs: Array, cpu_eval: Dictionary) -> Dictionary:
	var best_score = scored_pairs[0]["score"]

	# Collect all pairs that share the top score
	var tied = []
	for pair in scored_pairs:
		if pair["score"] == best_score:
			tied.append(pair)
		else:
			break

	if tied.size() == 1:
		return tied[0]

	# Tiebreak 1: Prefer active pokemon over bench
	var active_only = tied.filter(func(p): return p["pokemon"] == main.opponent_active_pokemon)
	if active_only.size() == 1:
		return active_only[0]
	if active_only.size() > 1:
		tied = active_only

	# Tiebreak 2: Prefer pokemon closer to having a usable attack (lowest unmet)
	var best_unmet = 999
	for pair in tied:
		var key = pair["pokemon"].get_instance_id()
		var pokemon_data = cpu_eval["pokemon_data"].get(key, {})
		for attack in pokemon_data.get("attack_data", []):
			if attack["unmet"] > 0 and attack["unmet"] < best_unmet:
				best_unmet = attack["unmet"]

	var closest = tied.filter(func(p):
		var key = p["pokemon"].get_instance_id()
		var pd = cpu_eval["pokemon_data"].get(key, {})
		var lowest = 999
		for attack in pd.get("attack_data", []):
			if attack["unmet"] > 0 and attack["unmet"] < lowest:
				lowest = attack["unmet"]
		return lowest == best_unmet
	)
	if closest.size() == 1:
		return closest[0]
	if closest.size() > 1:
		tied = closest

	# Tiebreak 3: Prefer pokemon with higher remaining HP
	var best_hp = -1
	for pair in tied:
		if pair["pokemon"].current_hp > best_hp:
			best_hp = pair["pokemon"].current_hp

	for pair in tied:
		if pair["pokemon"].current_hp == best_hp:
			return pair

	return tied[0]

## SELF-KO RULES (2026-11-21, the user's soft rules). An even-trade self-KO is worth it only against a Defending
## Pokémon that is hard to Knock Out any other way - judged by OUR damage against ITS HP, and its damage against ours
## (no fixed HP number). TWEAKABLE:
const SELF_KO_MIN_HIT_SHARE := 0.5   # its HP is at least this share of the attack's damage (no 100-damage Selfdestruct on a 20 HP Basic)
const SELF_KO_TANKY_TURNS := 3       # our other attacks would need this many turns or more to Knock it Out...
                                     # ...or more turns than it needs to Knock Out our Active (it wins that race)

## Can this attack's recoil Knock Out the CPU's own Active, and if so should it still be used? Shared by
## cpu_phase_attack and the autotester's MISSED KO oracle so both judge a self-KO the same way.
## Returns {"self_ko": false} when the recoil can't KO us; otherwise self_ko=true, "certain" (no coin decides it),
## "take" (use it) and "why". Rules:
##   - never take a self-KO that hands the player the game (their Prizes run out, or we have nothing left to promote);
##   - a COIN-FLIP recoil is otherwise fine: don't throw away a Knock Out for possible self-harm;
##   - a CERTAIN self-KO is taken only when it wins the game, our Active is doomed next turn anyway, the Prize
##     exchange is in our favour, we're ahead and it's an even trade, or the target is a big one nothing else reaches.
## attack_kos = the attack's own minimum damage Knocks Out the Defending Pokémon. other_ko = another attack without
## a self-KO also Knocks it Out. attack_damage = this attack's damage to the Defending Pokémon (after W/R);
## best_other = the most damage another payable attack without a self-KO does (_cpu_best_other_damage).
func self_ko_verdict(parsed_effects: Array, attack_kos: bool, other_ko: bool, ko_threats: Dictionary, known_coins: Array = [],
		attack_damage: int = 0, best_other: int = 0) -> Dictionary:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null:
		return {"self_ko": false}
	var recoil := 0
	var certain := true
	var own_bench_dmg := 0
	var foe_bench_dmg := 0
	for e in parsed_effects:
		match String(e.get("type", "")):
			"self_damage":
				recoil += int(e.get("damage", 0))
				if String(e.get("flip", "none")) != "none":
					certain = false
			"bench_damage":
				if String(e.get("flip", "none")) != "none":
					continue   # coin-decided bench damage: not counted as a sure Prize either way
				var t := String(e.get("target", ""))
				if t in ["own_bench", "all_benches"]:
					own_bench_dmg = maxi(own_bench_dmg, int(e.get("damage", 0)))
				if t in ["main.opponent_bench", "all_benches"]:
					foe_bench_dmg = maxi(foe_bench_dmg, int(e.get("damage", 0)))
	if recoil <= 0 or recoil < int(me.current_hp):
		return {"self_ko": false}
	# COIN FORESIGHT: a one-coin recoil (Thunder Punch) whose coin it already knows is either no risk or a certain one.
	if not certain and known_coins.size() == 1:
		var recoil_side := ""
		for e in parsed_effects:
			if String(e.get("type", "")) == "self_damage":
				recoil_side = String(e.get("flip", ""))
		if recoil_side in ["heads", "tails"]:
			if bool(known_coins[0]) != (recoil_side == "heads"):
				return {"self_ko": false}
			certain = true
	var per_cpu_ko: int = main.match_effects.prizes_per_ko(true)     # the CPU taking Prizes
	var per_player_ko: int = main.match_effects.prizes_per_ko(false)
	var we_take := 0
	var they_take := (2 if main.is_ex_pokemon(me) else 1) * per_player_ko
	if attack_kos:
		we_take += (2 if main.is_ex_pokemon(foe) else 1) * per_cpu_ko
	var foe_bench_left := 0
	for b in main.player_bench:
		if foe_bench_dmg > 0 and int(b.current_hp) <= foe_bench_dmg:
			we_take += (2 if main.is_ex_pokemon(b) else 1) * per_cpu_ko
		else:
			foe_bench_left += 1
	var own_bench_left := 0
	for b in main.opponent_bench:
		if own_bench_dmg > 0 and int(b.current_hp) <= own_bench_dmg:
			they_take += (2 if main.is_ex_pokemon(b) else 1) * per_player_ko
		else:
			own_bench_left += 1
	# House rule (check_all_knockouts): both sides taking their last Prize at once is a loss for the PLAYER.
	var we_win: bool = attack_kos and (we_take >= main.opponent_prize_cards.size() or foe_bench_left == 0)
	var they_win: bool = they_take >= main.player_prize_cards.size() or own_bench_left == 0
	var out := {"self_ko": true, "certain": certain, "take": false, "why": ""}
	if they_win and not we_win:
		out["why"] = "the self-KO would lose the game"
		return out
	if not attack_kos:
		out["why"] = "no Knock Out to trade for"
		return out
	if not certain:
		out["take"] = true; out["why"] = "only a coin decides the recoil and it can't lose the game"
		return out
	var cpu_left: int = main.opponent_prize_cards.size()
	var player_left: int = main.player_prize_cards.size()
	if we_win:
		out["take"] = true; out["why"] = "the Knock Out wins the game"
	elif bool(ko_threats.get("cpu_active_guaranteed_ko", false)):
		out["take"] = true; out["why"] = "our Active is Knocked Out next turn anyway"
	elif we_take > they_take:
		out["take"] = true; out["why"] = "Prize exchange %d for %d" % [we_take, they_take]
	elif we_take == they_take and cpu_left < player_left:
		out["take"] = true; out["why"] = "ahead on Prizes, even trade"
	elif we_take == they_take and other_ko:
		out["why"] = "another attack Knocks it Out without the self-KO"
	elif we_take == they_take:
		var big := _self_ko_big_target(me, foe, attack_damage, best_other)
		out["take"] = bool(big["big"])
		out["why"] = String(big["why"])
	else:
		out["why"] = "no reason to trade our Active (%d for %d, Prizes %d v %d)" % [we_take, they_take, cpu_left, player_left]
	return out

## Is the Defending Pokémon "big" enough to trade our Active for, even-up? Compares the damage both sides can do with
## the HP both sides have left (SELF_KO_MIN_HIT_SHARE / SELF_KO_TANKY_TURNS above).
func _self_ko_big_target(me, foe, attack_damage: int, best_other: int) -> Dictionary:
	var hp: int = int(foe.current_hp)
	if attack_damage > 0 and hp < attack_damage * SELF_KO_MIN_HIT_SHARE:
		return {"big": false, "why": "overkill: a %d-damage hit for %d HP" % [attack_damage, hp]}
	var our_turns: int = 99 if best_other <= 0 else ceili(float(hp) / best_other)
	var foe_dmg: int = _cpu_foe_best_damage(foe, me)
	var their_turns: int = 99 if foe_dmg <= 0 else ceili(float(me.current_hp) / foe_dmg)
	if our_turns >= SELF_KO_TANKY_TURNS:
		if our_turns >= 99:
			return {"big": true, "why": "none of our other attacks can damage its %d HP" % hp}
		return {"big": true, "why": "our other attacks need %d turns for its %d HP" % [our_turns, hp]}
	# We hit first: it gets our_turns - 1 attacks in before our last one lands.
	if our_turns > their_turns:
		return {"big": true, "why": "it wins the slower race (%d turns for us, %d for it)" % [our_turns, their_turns]}
	return {"big": false, "why": "our other attacks Knock it Out in %d turns, before it Knocks Out our Active (%s)" % [our_turns, "never" if their_turns >= 99 else str(their_turns)]}

## The most damage the player's Active can do to the CPU's Active next turn (payable now, or 1 Energy away when it
## already has Energy - the same reach evaluate_ko_threats uses), after Weakness / Resistance.
func _cpu_foe_best_damage(foe, me) -> int:
	var best := 0
	var ftypes: Array = foe.get_effective_types()
	for a in foe.metadata.get("attacks", []):
		var unmet := get_unmet_energy_count(a, foe)
		if unmet > 1 or (unmet == 1 and foe.attached_energies.is_empty()):
			continue
		var r: Dictionary = main.attack_effects.estimate_attack_damage_range(a, foe, me)
		best = maxi(best, int(main.calculate_final_damage(r["min"], ftypes, me, foe)["damage"]))
	return best

## The most damage another payable attack (not attacks[skip]) does to the Defending Pokémon without a recoil that
## could Knock Out our own Active, after Weakness / Resistance.
func _cpu_best_other_damage(attacks: Array, skip: int, cpu_types: Array) -> int:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	var best := 0
	for j in range(attacks.size()):
		if j == skip:
			continue
		var a: Dictionary = attacks[j]
		if get_unmet_energy_count(a, me) > 0 or main.is_attack_disabled(me, a.get("name", "")) \
				or main.attack_effects.attack_unusable_reason(a, me) != "":
			continue
		var recoil := 0
		for e in main.attack_effects.parse_card_text_effects(a.get("text", ""), me.metadata.get("name", "")):
			if e.get("type", "") == "self_damage":
				recoil += int(e.get("damage", 0))
		if recoil >= int(me.current_hp):
			continue
		var r: Dictionary = main.attack_effects.estimate_attack_damage_range(a, me, foe)
		best = maxi(best, int(main.calculate_final_damage(r["min"], cpu_types, foe, me)["damage"]))
	return best


# Scores the value of parsed attack effects for CPU attack selection
# True if the defender's own abilities/body text grants outright poison immunity
# (e.g. "can't be Poisoned"). Used by the ISSUE #11 guaranteed-poison damage credit.
func _defender_prevents_poison(defender: card_object) -> bool:
	for ability in defender.metadata.get("abilities", []):
		var t = ability.get("text", "").to_lower()
		if "can't be poisoned" in t or "cannot be poisoned" in t or "prevented from being poisoned" in t:
			return true
	return false

## ISSUE #557: words in an attack's text that mean it does something besides damage. Used only when the parser
## found NO effect in the text, so an attack the parser doesn't understand is never written off as useless.
const _USELESS_UNKNOWN_EFFECT_WORDS := ["draw", "attach", "search", "heal", "remove", "bench", "switch", "shuffle",
	"prevent", "can't", "cannot", "discard", "put ", "return", "look", "choose", "move", "devolve", "energy card",
	"poison", "paraly", "asleep", "confus", "burn", "damage counter", "your opponent", "hand", "deck", "prize",
	# ISSUE #585: set-up attacks for a later hit (Screech / Crunch-style "does 20 more damage" until next turn).
	"more damage", "next turn"]

## ISSUE #557: true when `attack` would do NOTHING to the board: `max_damage` (the real calculate_final_damage, best
## coin luck) is 0 and none of its effects would land on the current Defending Pokémon -- a Special Condition it
## already has or can't get (status_would_be_blocked: Bodies, match effects, Pollen Shield...), or every effect
## on it prevented (Agility-style invincibility, Light Wave...). Self-heal, draw, Energy, Bench damage, switching,
## protection for our own Pokémon etc. still count as doing something; so does any effect we can't judge.
func _cpu_attack_does_nothing(attack: Dictionary, parsed_effects: Array, max_damage: int, utility: float) -> bool:
	var foe = main.player_active_pokemon
	if foe == null:
		return false
	if foe.is_invincible:
		max_damage = 0
	if max_damage > 0 or utility > 0.0:
		return false
	var shielded: bool = foe.is_invincible or main.attack_effects.is_protected_from_effects(foe)
	if parsed_effects.is_empty():
		var t := String(attack.get("text", "")).to_lower()
		if shielded:
			return true
		for w in _USELESS_UNKNOWN_EFFECT_WORDS:
			if w in t:
				return false
		return true
	for e in parsed_effects:
		var typ := String(e.get("type", ""))
		var tgt := String(e.get("target", ""))
		if typ in ["self_damage", "energy_discard_self"] or (typ == "status" and tgt == "self"):
			continue   # only hurts us
		if (typ == "status" and tgt == "defender") or typ == "toxic":
			if shielded:
				continue
			var st := "Toxic" if typ == "toxic" else String(e.get("status", ""))
			var has_it := false
			match st:
				"Poisoned": has_it = foe.is_poisoned
				"Toxic": has_it = foe.is_poisoned and int(foe.poison_damage) >= 20
				"Burned": has_it = foe.is_burned
				_: has_it = foe.special_condition == st
			if has_it or main.card_ops.status_would_be_blocked(foe, st, false):
				continue
			return false
		if typ in ["energy_discard_defender", "blind", "retreat_lock"]:
			if shielded or (typ == "energy_discard_defender" and foe.attached_energies.is_empty()):
				continue
			return false
		return false   # anything else does something (or we can't tell)
	return true


## ISSUE #455: a CPU-chosen switch of the Defending Pokemon must gain more than this
## (cpu_gust_gain, same units as cpu_pick_gust_target) to be worth an attack. TWEAKABLE.
const GUST_MIN_GAIN := 0.0
## ...and an attack whose switch gains nothing loses this much score (per flip chance).
const GUST_POINTLESS_PENALTY := 60.0

func score_parsed_effects(effects: Array, defender: card_object) -> float:
	var score = 0.0

	for effect in effects:
		var flip_mult = 1.0
		if effect.get("flip", "none") != "none":
			flip_mult = 0.5

		if effect["type"] == "status" and effect["target"] == "defender":
			if defender.special_condition == effect["status"]:
				continue
			match effect["status"]:
				"Paralyzed":
					score += 80.0 * flip_mult
				"Asleep":
					score += 50.0 * flip_mult
				"Confused":
					score += 40.0 * flip_mult
				"Poisoned":
					if not defender.is_poisoned:
						score += 30.0 * flip_mult
				"Burned":
					if not defender.is_burned:
						score += 25.0 * flip_mult

		if effect["type"] == "status" and effect["target"] == "self":
			match effect["status"]:
				"Confused":
					score -= 30.0 * flip_mult
				"Asleep":
					score -= 40.0 * flip_mult
				"Poisoned":
					score -= 30.0 * flip_mult
				"Burned":
					score -= 25.0 * flip_mult

		if effect["type"] == "toxic":
			if not defender.is_poisoned or defender.poison_damage < 20:
				score += 50.0 * flip_mult

		if effect["type"] == "self_damage":
			score -= effect.get("damage", 0) * 0.5 * flip_mult   # 2026-11-21: a coin-flip recoil is half as likely

		if effect["type"] == "energy_discard_self":
			var count = effect.get("count", 1)
			if count == -1:
				score -= 70.0
			else:
				score -= count * 10.0

		if effect["type"] == "energy_discard_defender":
			if defender.attached_energies.size() > 0:
				score += 25.0 * flip_mult

		if effect["type"] == "bench_damage":
			var target_bench_size = 0
			if effect["target"] == "main.opponent_bench":
				target_bench_size = main.player_bench.size()
			elif effect["target"] == "own_bench":
				target_bench_size = main.opponent_bench.size()
				score -= effect.get("damage", 0) * target_bench_size * 0.3
				continue
			elif effect["target"] == "all_benches":
				target_bench_size = main.player_bench.size()
				var own_penalty = effect.get("damage", 0) * main.opponent_bench.size() * 0.3
				score -= own_penalty
			score += effect.get("damage", 0) * target_bench_size * 0.3

		if effect["type"] == "blind":
			score += 30.0 * flip_mult

		if effect["type"] == "retreat_lock":
			score += 20.0 * flip_mult

		if effect["type"] == "draw":
			# AUDIT 2026-11-16: drawing the last card(s) means losing at the next turn's draw (the CPU used Lap Up
			# with 1 card left). Value only the cards the deck can give, and never empty it.
			var d_count: int = int(effect.get("count", 1))
			if main.opponent_deck.size() <= d_count:
				score -= 100.0
			else:
				score += 15.0 * d_count

		if effect["type"] == "self_heal":
			var max_hp = int(effects[0].get("damage", 0)) if false else 0
			var damage_on_attacker = 0
			if main.opponent_active_pokemon != null:
				var max_hp_real = int(main.opponent_active_pokemon.metadata.get("hp", "0"))
				damage_on_attacker = max_hp_real - main.opponent_active_pokemon.current_hp
			if damage_on_attacker > 0:
				score += 20.0 * flip_mult

		if effect["type"] == "invincible":
			score += 60.0 * flip_mult

		if effect["type"] == "no_damage":
			score += 40.0 * flip_mult

		if effect["type"] == "destiny_bond":
			var attacker_hp_pct = 0.0
			if main.opponent_active_pokemon != null:
				var max_hp = int(main.opponent_active_pokemon.metadata.get("hp", "0"))
				attacker_hp_pct = float(main.opponent_active_pokemon.current_hp) / max(max_hp, 1)
			if attacker_hp_pct <= 0.3:
				score += 50.0
			else:
				score += 10.0

		if effect["type"] == "shielded_damage":
			# Harden is more valuable when we expect low damage attacks next turn
			score += 25.0 * flip_mult

		if effect["type"] == "force_switch":
			if effect.get("chooser", "defender") == "attacker":
				# ISSUE #455: the CPU picks who comes up (Lure, Drag Off, Attract...). It is only worth
				# anything when one of the player's Benched Pokemon is a BETTER Defending Pokemon for us
				# than the one already there - otherwise the attack is a wasted turn (no damage) or at
				# best plain damage, and a real attack / ending the turn beats it.
				var gain: float = cpu_gust_gain(main.opponent_active_pokemon)
				if gain == -INF:
					pass   # nobody to switch to: the effect does nothing either way
				elif gain <= GUST_MIN_GAIN:
					score -= GUST_POINTLESS_PENALTY * flip_mult
				else:
					score += clampf(gain * 0.1, 10.0, 60.0) * flip_mult
			else:
				# The player picks (Whirlwind): useful if the defender has built up energy/status
				if defender.attached_energies.size() >= 2:
					score += 25.0 * flip_mult
				else:
					score += 10.0 * flip_mult


		if effect["type"] == "self_switch":
			# Value depends on board state — retreat to safety if low HP
			if main.opponent_active_pokemon != null:
				var active_hp_pct = float(main.opponent_active_pokemon.current_hp) / max(int(main.opponent_active_pokemon.metadata.get("hp", "1")), 1)
				if active_hp_pct < 0.3:
					score += 40.0  # Retreat to safety
				else:
					score -= 20.0  # Probably don't want to switch
		
		if effect["type"] == "bench_damage_single":
			if main.player_bench.size() > 0:
				score += effect.get("damage", 10) * 0.5

		if effect["type"] == "leech_seed_heal":
			var damage_on_attacker = 0
			if main.opponent_active_pokemon != null:
				var max_hp_r = int(main.opponent_active_pokemon.metadata.get("hp", "0"))
				damage_on_attacker = max_hp_r - main.opponent_active_pokemon.current_hp
			if damage_on_attacker > 0:
				score += 10.0

		if effect["type"] == "damage_reduction":
			score += 15.0

		if effect["type"] == "attack_block":
			score += 20.0 * flip_mult

		if effect["type"] == "leech_seed":
			if main.opponent_active_pokemon != null:
				var dmg = int(main.opponent_active_pokemon.metadata.get("hp", "0")) - main.opponent_active_pokemon.current_hp
				if dmg > 0:
					score += 5.0

	if defender.is_invincible:
		var defender_bonus = 0.0
		for effect in effects:
			if effect.get("target") == "defender":
				defender_bonus = 0.0
				break
		score = min(score, score - defender_bonus)

	return score
	
################################################### END OPPONENT PRIORITISE FUNCTIONALITY FUNCTIONS ##################################################
######################################################################################################################################################
 
# #######  ######   ##   ##        ######   #######    ####### #######
# ##       ##   ##  ##   ##        ##      ##     ##  ##       ##
# ##       ######   ##   ##  ##### ##      ##     ##  ##       #######
# ##       ##       ##   ##        ##      ##     ##  ##       ##
# #######  ##       #######        #######  #######   ##       #######

######################################################################################################################################################
###################################################### OPPONENT GENERAL FUNCTIONALITY FUNCTIONS ######################################################

# Load all the opponent's data
## CPU vs CPU (2026-11-21): set by mirror_next_action - score the attacks, store the pick in dry_run_attack, use nothing.
var attack_dry_run := false
var dry_run_attack := -1

func cpu_phase_attack(cpu_eval: Dictionary) -> void:
	dry_run_attack = -1
	if main.opponent_active_pokemon == null or main.player_active_pokemon == null:
		return
	if GameState.autotest != null and not attack_dry_run: GameState.autotest.cpu_attack_phase(main)   # AUTOTEST: which attacks it could use
	# ISSUE #455: set again only if this turn deliberately skips its attack. Reset HERE, not at turn start: the
	# autotester judges a turn at the start of the NEXT one, and a turn-start reset wiped the reason first, so every
	# deliberate skip was reported as SKIPPED ATTACK (Tusk Toss, Eerie Howl, Sleep Inducer in the 2026-11-06 batch).
	cpu_skip_reason = ""
	
	if main.opponent_attacked_this_turn:   # AUDIT 2026-11-18 #5: already attacked (Psymimic in the power pass)
		return
	if main.turn_number <= 1:
		print("CPU: Not attacking — it's turn " + str(main.turn_number) + " (the first player cannot attack on their first turn of the game)")
		return
	if main.tutorial.cpu_scripted() and main.tutorial.cpu_attack_choice() == "":
		return   # a scripted tutorial turn with no attack

	if main.opponent_active_pokemon.special_condition == "Paralyzed":
		print("CPU cannot attack: active is Paralyzed")
		return
	if main.opponent_active_pokemon.special_condition == "Asleep":
		print("CPU cannot attack: active is Asleep")
		return
	
	# OLD ISSUE 293: the CPU's attack list is the SAME list the player's menu is built from —
	# get_attacks_for_card() — so Sabrina's Alakazam's Psylink copies, Technical Machines, Recall,
	# Brock's Ninetales' Shapeshift form, Memory Berry etc. are all available to it. It used to read
	# metadata["attacks"] only, so the CPU could never use any granted or copied attack.
	var attacks = main.get_attacks_for_card(main.opponent_active_pokemon)

	# Check attack readiness from live board state, not stale cpu_eval
	var has_usable_attack = false
	for attack in attacks:
		if get_unmet_energy_count(attack, main.opponent_active_pokemon) == 0 and not main.is_attack_disabled(main.opponent_active_pokemon, attack.get("name", "")) \
				and main.attack_effects.attack_unusable_reason(attack, main.opponent_active_pokemon) == "":
			has_usable_attack = true
			break

	if not has_usable_attack:
		print("CPU cannot attack: no usable attacks")
		return

	var cpu_types = main.opponent_active_pokemon.get_effective_types()   # OLD ISSUE 373: Type Shift / Submerge / Eclipse count
	var player_hp = main.player_active_pokemon.current_hp
	var pokemon_name = main.opponent_active_pokemon.metadata.get("name", "")
	
	# Check if CPU is guaranteed to be KO'd next turn
	var ko_threats = evaluate_ko_threats()
	var cpu_will_be_koed = ko_threats["cpu_active_guaranteed_ko"]
	
	# Score each usable attack
	var best_attack_index = -1
	var best_attack_score = -999.0
	var attack_score_log = []  # {name, score} for every attack actually considered this turn

	for i in range(attacks.size()):
		var attack = attacks[i]
		var attack_name_lower = attack.get("name", "").to_lower()
		var attack_text = attack.get("text", "").to_lower()

		if get_unmet_energy_count(attack, main.opponent_active_pokemon) > 0:
			print("CPU: Cannot use " + attack.get("name", "") + " — not enough energy attached")
			continue
		if main.is_attack_disabled(main.opponent_active_pokemon, attack.get("name", "")):
			print("CPU: Cannot use " + attack.get("name", "") + " — disabled this turn")
			continue
		# OLD ISSUE 292: the attack's own "can't be used" condition (Dream Eater on an awake target, Lucky
		# Shot / Fling / Drag Off with no Bench to target, Retaliation without 2 counters, ...).
		var cpu_unusable: String = main.attack_effects.attack_unusable_reason(attack, main.opponent_active_pokemon)
		if cpu_unusable != "":
			continue

		# ISSUE #9 FIX ACTIVE: Metronome (and Super Metronome) print with no damage/effect text of
		# their own, so every score contribution below that reads attack_text/damage_range always
		# came out near-zero regardless of how good the copyable attack actually was — the CPU
		# effectively never valued using it. Score it instead using whichever of the defending
		# Pokemon's attacks it would actually copy (same selection the real copy effect uses).
		var damage_source_attack = attack
		if attack_name_lower in ["metronome", "super metronome"]:
			var defender_attacks_for_copy = main.get_attacks_for_card(main.player_active_pokemon)
			if not defender_attacks_for_copy.is_empty():
				var copied_attack = await main.attack_effects._choose_metronome_copy(main.opponent_active_pokemon, main.player_active_pokemon, true)
				if main._should_bail(): return
				if not copied_attack.is_empty():
					damage_source_attack = copied_attack
					attack_text = copied_attack.get("text", "").to_lower()

		var score = 0.0
		var damage_range = main.attack_effects.estimate_attack_damage_range(damage_source_attack, main.opponent_active_pokemon, main.player_active_pokemon)
		# AUDIT 2026-11-19: Super Metronome only copies on HEADS - the copied attack's damage is a coin flip, never a
		# guaranteed KO (autotester: Super Metronome beat a guaranteed Retaliate KO).
		if damage_source_attack != attack and "flip a coin" in str(attack.get("text", "")).to_lower():
			damage_range = damage_range.duplicate()
			damage_range["min"] = 0
			damage_range["expected"] = int(damage_range.get("expected", 0) / 2)
		# ISSUE #333: "this attack's damage isn't affected by (Weakness or) Resistance" (46 attacks) -- the
		# estimate took Resistance off anyway, so a Land Sonic that KOs looked like it didn't.
		var ign_weak: bool = "isn't affected by weakness" in attack_text
		var ign_res: bool = ign_weak or "isn't affected by resistance" in attack_text
		var min_result = main.calculate_final_damage(damage_range["min"], cpu_types, main.player_active_pokemon, main.opponent_active_pokemon, false, ign_weak, ign_res)
		var max_result = main.calculate_final_damage(damage_range["max"], cpu_types, main.player_active_pokemon, main.opponent_active_pokemon, false, ign_weak, ign_res)
		# ISSUE #99: coin-flip attacks have a min of 0, so scoring base damage off min valued every one
		# of them at nothing (Comet Punch with 4 Energy scored 0 and lost to Fetch). Score off the
		# AVERAGE roll instead; min/max still drive the guaranteed/potential KO tests below.
		var exp_result = main.calculate_final_damage(damage_range["expected"], cpu_types, main.player_active_pokemon, main.opponent_active_pokemon, false, ign_weak, ign_res)
		# ISSUE #495: these three used to pass no attacker, which drops PlusPower, Special Energy damage mods,
		# damage-adding Bodies and the opponent's match_effects damage rules - the CPU's KO maths disagreed with
		# the hit it then dealt (the real hit passes the attacker).
		var _min_no_atk: int = int(main.calculate_final_damage(damage_range["min"], cpu_types, main.player_active_pokemon, null, false, ign_weak, ign_res)["damage"])
		if _min_no_atk != int(min_result["damage"]):
			print("ISSUE #495 FIX ACTIVE: ", attack.get("name", ""), " min damage ", min_result["damage"], " with the attacker's modifiers (", _min_no_atk, " without)")
		var parsed_effects = main.attack_effects.parse_card_text_effects(damage_source_attack.get("text", ""), pokemon_name)

		# ISSUE #11 FIX ACTIVE: a guaranteed (no coin-flip) Poison inflict is realistically worth
		# an extra +10 damage once poison ticks between turns, but that was never factored into
		# the KO / base-damage scoring below — an attack like "0 damage, always Poisons" scored as
		# if it did zero damage at all. Credit it only when the defender isn't already poisoned and
		# has no textual poison immunity.
		var guaranteed_poison_bonus = 0
		for effect in parsed_effects:
			if effect["type"] == "status" and effect["target"] == "defender" and effect.get("status", "") == "Poisoned" and effect.get("flip", "none") == "none":
				if not main.player_active_pokemon.is_poisoned and not _defender_prevents_poison(main.player_active_pokemon):
					guaranteed_poison_bonus = 10
				break
		if guaranteed_poison_bonus > 0:
			pass
		var effective_min_damage = min_result["damage"] + guaranteed_poison_bonus
		var effective_max_damage = max_result["damage"] + guaranteed_poison_bonus
		var effective_exp_damage = exp_result["damage"] + guaranteed_poison_bonus
		# OLD ISSUE 375 FORESIGHT: knowing the coins it is about to flip, the CPU scores the damage they WILL produce.
		_cpu_known_coins = []
		if CpuWeights.cheating_coins():
			_cpu_known_coins = _cpu_foresee_attack_coins(damage_source_attack, main.opponent_active_pokemon)
			if main.opponent_active_pokemon.special_condition == "Confused" and not main.peek_coins(1).is_empty() and not main.peek_coins(1)[0]:
				effective_min_damage = 0
				effective_max_damage = 0
				effective_exp_damage = 0
			elif not _cpu_known_coins.is_empty() and effective_max_damage > effective_min_damage:
				var known_d := _cpu_foreseen_damage(damage_source_attack, _cpu_known_coins, effective_min_damage, effective_max_damage)
				effective_min_damage = known_d
				effective_max_damage = known_d
				effective_exp_damage = known_d

		# ---- GUARANTEED KO: Strongly prefer ----
		if effective_min_damage >= player_hp:
			score += CpuWeights.g("attack.guaranteed_ko", 500.0)
			score -= (effective_min_damage - player_hp) * 0.5
		# ---- POTENTIAL KO: Variable damage might KO ----
		elif effective_max_damage >= player_hp:
			score += CpuWeights.g("attack.possible_ko", 200.0)
			# ISSUE #99: a coin attack whose AVERAGE roll already kills is a far better bet than one
			# that only kills on an all-heads miracle — separate the two instead of scoring both +200.
			if effective_exp_damage >= player_hp:
				score += CpuWeights.g("attack.likely_ko", 100.0)

		# ---- BASE DAMAGE CONTRIBUTION ----
		# ISSUE #99 FIX ACTIVE: average roll, not the guaranteed floor (see exp_result above).
		score += effective_exp_damage * CpuWeights.g("attack.damage_mult", 2.0)
		if effective_exp_damage != effective_min_damage:
			pass

		# ---- STATUS CONDITION SCORING (items 6-7) ----
		var has_status_effect_only = false
		for effect in parsed_effects:
			if effect["type"] == "status" and effect["target"] == "defender":
				var status = effect["status"]
				var already_has = false
				if status in ["Paralyzed", "Asleep", "Confused"]:
					already_has = (main.player_active_pokemon.special_condition == status)
				elif status == "Poisoned":
					already_has = main.player_active_pokemon.is_poisoned
				elif status == "Burned":
					already_has = main.player_active_pokemon.is_burned
				
				if already_has:
					# Defender already has this status - strongly deprioritise this attack
					# if there's another attack available, use that instead
					score -= 100.0
					has_status_effect_only = true
				# If not already applied, the existing score_parsed_effects handles the bonus

		# ---- SELF DAMAGE VS GUARANTEED KO (items 8-9) ----
		var has_self_damage = false
		var self_damage_amount = 0
		var self_damage_chance := 1.0   # 2026-11-21: 0.5 when a coin decides the recoil (Thunder Punch, Thundertackle)
		var has_energy_discard = false
		var discard_count = 0
		for effect in parsed_effects:
			if effect["type"] == "self_damage":
				has_self_damage = true
				self_damage_amount = effect.get("damage", 0)
				if String(effect.get("flip", "none")) != "none":
					self_damage_chance = 0.5
			if effect["type"] == "energy_discard_self":
				has_energy_discard = true
				discard_count = effect.get("count", 1)
		# 2026-11-21 SELF-KO RULES: may this attack knock out our own Active, and is that trade worth it?
		var self_ko := {"self_ko": false}
		if has_self_damage:
			var sk_other: int = _cpu_best_other_damage(attacks, i, cpu_types)
			self_ko = self_ko_verdict(parsed_effects, effective_min_damage >= player_hp,
				sk_other >= player_hp, ko_threats, _cpu_known_coins, effective_min_damage, sk_other)
			if bool(self_ko["self_ko"]):
				print("SELF-KO RULES ACTIVE (2026-11-21): ", attack.get("name", ""), " -> ", "TAKE" if bool(self_ko["take"]) else "AVOID", " (", self_ko["why"], ")")
		
		# If this attack guarantees KO but has drawbacks, and another attack ALSO guarantees KO without drawbacks
		# prefer the one without drawbacks (item 8, 9)
		if min_result["damage"] >= player_hp:
			if has_energy_discard:
				score -= 50.0  # Penalise discard on guaranteed KO (prefer no-drawback KO)
			if has_self_damage:
				score -= 20.0 * self_damage_chance  # Penalise self-damage on guaranteed KO (less penalty than discard)
		
		# ---- ZAPDOS-STYLE: Both attacks have drawbacks (item 10) ----
		# Self-damage is less bad than energy discard
		if has_self_damage and not has_energy_discard:
			# Check if self-damage would KO us
			if bool(self_ko["self_ko"]):
				if not bool(self_ko["take"]):
					score -= 300.0 * (1.0 if bool(self_ko["certain"]) or "lose the game" in String(self_ko["why"]) else self_damage_chance)
			else:
				score -= self_damage_amount * 0.3 * self_damage_chance  # Light penalty
		
		if has_energy_discard:
			if discard_count == -1:
				score -= 70.0  # Heavy penalty for discard all
			else:
				score -= discard_count * 15.0
			
			# OLD ISSUE 375 (user's rule): Energy on a Pokémon that is about to be Knocked Out is lost anyway, so paying it as a
			# cost is FREE when the KO is certain and half-price when it's only possible — the long-term effect bought with
			# it (Confusion, a lock...) then wins over a risky one-turn stall.
			if cpu_will_be_koed:
				score += 70.0 if discard_count == -1 else discard_count * 15.0
			elif bool(ko_threats.get("cpu_active_potential_ko", false)):
				score += 35.0 if discard_count == -1 else discard_count * 7.5
		
		# ---- HEAL ATTACKS (item 11: Starmie/Kadabra Recover) ----
		if "remove all damage counters" in attack_text and damage_range["min"] == 0:
			var current_damage = main.opponent_active_pokemon.get_max_hp() - main.opponent_active_pokemon.current_hp
			if current_damage == 0:
				score -= 200.0  # No damage to heal - waste of attack
			elif cpu_will_be_koed:
				# Check if healing would prevent the KO
				var would_survive = false
				for player_attack in main.player_active_pokemon.metadata.get("attacks", []):
					if get_unmet_energy_count(player_attack, main.player_active_pokemon) == 0:
						var p_range = main.attack_effects.estimate_attack_damage_range(player_attack, main.player_active_pokemon, main.opponent_active_pokemon)
						var p_types = main.player_active_pokemon.metadata.get("types", ["Colorless"])
						var p_result = main.calculate_final_damage(p_range["max"], p_types, main.opponent_active_pokemon, main.player_active_pokemon)
						if p_result["damage"] < main.opponent_active_pokemon.get_max_hp():
							would_survive = true
				if would_survive:
					score += 150.0  # Healing saves us from KO
				else:
					score -= 50.0  # Healing won't save us, better to attack
			else:
				score -= 100.0  # Not in danger, prefer attacking
		
		# ---- BARRIER/INVINCIBLE ATTACKS (item 11.6: Mewtwo Barrier) ----
		if "prevent all effects of attacks, including damage" in attack_text and damage_range["min"] == 0:
			if cpu_will_be_koed:
				# Check if other attacks can KO the player
				var other_can_ko = false
				for j in range(attacks.size()):
					if j == i:
						continue
					var other_attack = attacks[j]
					if get_unmet_energy_count(other_attack, main.opponent_active_pokemon) > 0:
						continue
					var other_range = main.attack_effects.estimate_attack_damage_range(other_attack, main.opponent_active_pokemon, main.player_active_pokemon)
					var other_result = main.calculate_final_damage(other_range["min"], cpu_types, main.player_active_pokemon, main.opponent_active_pokemon)
					if other_result["damage"] >= player_hp:
						other_can_ko = true
						break
				if other_can_ko:
					score -= 100.0  # Can KO with other attack, do that instead
				else:
					score += 100.0  # Can't KO, protect ourselves
			else:
				score -= 80.0  # Not in danger, prefer attacking
		
		# ---- GYM1 (GYM HEROES) ATTACK SCORING ----
		var g1_cpu_active = main.opponent_active_pokemon
		var g1_opp_bench = main.player_bench
		# Discharge: expected damage from discarding all Lightning Energy (cancels the generic discard penalty)
		if "lightning energy cards you discarded" in attack_text:
			var g1_lc = 0
			for e in g1_cpu_active.attached_energies:
				if "Lightning" in main.get_energy_provided_by_card(e):
					g1_lc += 1
			score += 140.0 + g1_lc * 15.0 * 2.0
			if g1_lc * 30 >= player_hp:
				score += 150.0
		# Take Away: escape tool — strong when about to be KO'd, wasteful otherwise
		if "take away" in attack_name_lower:
			score += 90.0 if cpu_will_be_koed else -80.0
		# Crosscounter: counter-attack, excellent when expecting a heavy hit
		if "for double that amount" in attack_text:
			score += 120.0 if cpu_will_be_koed else 40.0
		# Fire Wall: bonus for the counter-attack setup
		if "active pokémon for 10 damage" in attack_text:
			score += 20.0
		# Shadow Images: defensive dodge shield
		if "this effect lasts until" in attack_text:
			score += 90.0 if cpu_will_be_koed else 45.0
		# Deflector: damage-halving shield
		if "divide that damage in half" in attack_text:
			score += 80.0 if cpu_will_be_koed else 40.0
		# Pain Amplifier: only worthwhile if the opponent has damaged Pokemon
		if "put a damage counter on each of your opponent" in attack_text:
			var g1_dmgd = 0
			if main.player_active_pokemon != null and main.player_active_pokemon.get_damage_counters() > 0:
				g1_dmgd += 1
			for bp in g1_opp_bench:
				if bp.get_damage_counters() > 0:
					g1_dmgd += 1
			score += (g1_dmgd * 30.0) if g1_dmgd > 0 else -80.0
		# Knockout Needle: expected bonus damage from the double coin flip
		if "30 damage plus 60 more damage" in attack_text:
			score += 30.0
			if main.player_active_pokemon != null and main.player_active_pokemon.current_hp <= 90:
				score += 60.0
		# Spread attacks: extra value for benched targets
		if ("choose up to 3 of them" in attack_text) or ("choose up to 2 of them" in attack_text) or ("that isn't water" in attack_text) or ("each grass pokémon on your opponent's bench" in attack_text) or ("10 damage to each of your opponent's pokémon" in attack_text):
			score += g1_opp_bench.size() * 12.0
		# Lucky Shot: bench-only, useless without a bench target
		if "benched pokémon and flip a coin" in attack_text:
			score += 20.0 if g1_opp_bench.size() > 0 else -150.0
		# Lava Burst: variable Fire-mill damage
		if "discard the top 5 cards" in attack_text:
			score += 25.0
		# Water Punch: expected bonus per Water Energy
		if "30 damage plus 10 damage for each heads" in attack_text:
			var g1_wc = 0
			for e in g1_cpu_active.attached_energies:
				if "Water" in main.get_energy_provided_by_card(e):
					g1_wc += 1
			score += g1_wc * 5.0 * 2.0
		# Night Spirits: expected damage scales with ghosts in play
		if "total number of sabrina's gastlys" in attack_text:
			var g1_ghosts = 0
			var g1_ghost_names = ["Sabrina's Gastly", "Sabrina's Haunter", "Sabrina's Gengar"]
			if g1_cpu_active.metadata.get("name", "") in g1_ghost_names:
				g1_ghosts += 1
			for bp in main.opponent_bench:
				if bp.metadata.get("name", "") in g1_ghost_names:
					g1_ghosts += 1
			score += g1_ghosts * 15.0 * 2.0
		# Eggsplosion: expected damage scales with attached Energy
		if "number of energy attached to erika's exeggcute" in attack_text:
			score += g1_cpu_active.attached_energies.size() * 5.0 * 2.0
		# Full Speed Charge: heavy recoil risk
		if "number of tails to" in attack_text:
			score += 80.0
			if g1_cpu_active.current_hp <= 60:
				score -= 120.0
		# Healing Pollen (Venomoth): only good when the CPU has damaged Pokemon
		if "remove 1 damage counter from each of your pokémon" in attack_text:
			var g1_team_dmg = g1_cpu_active.get_max_hp() - g1_cpu_active.current_hp
			for bp in main.opponent_bench:
				g1_team_dmg += bp.get_max_hp() - bp.current_hp
			score += min(g1_team_dmg * 0.4, 90.0) if g1_team_dmg > 0 else -100.0
		# Fairy Power / Fidget: do nothing useful for the CPU — strongly avoid
		if "return any number of your pokémon in play" in attack_text:
			score -= 90.0
		if "fidget" in attack_name_lower:
			score -= 110.0
		# Card-advantage / search utility — modest value, prefer a real attack when one is available
		if "shuffle your hand into your deck" in attack_text:
			score += 25.0 if main.opponent_hand.size() <= 3 else 5.0
		if "search your deck for a basic energy card" in attack_text:
			score += 12.0
		if "any number of pokémon named" in attack_text:
			score += 18.0
		if "search your deck for that many basic energy" in attack_text:
			score += 15.0
		if "from your discard pile and attach" in attack_text and "lightning energy" in attack_text:
			score += 20.0
		if "basic pokémon with misty in its name" in attack_text or "basic pokémon card with brock in its name" in attack_text:
			score += 15.0 if main.opponent_bench.size() < 5 else -50.0
		# Focus Energy: only set up when not under pressure
		if "focus energy" in attack_name_lower:
			score += 10.0 if not cpu_will_be_koed else -60.0

		# ---- GYM2 (GYM CHALLENGE) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("gym2-"):
			var g2c = main.opponent_active_pokemon
			# Earthdrill is unusable unless Lie Low was used last turn
			if attack_name_lower == "earthdrill" and g2c.gym2_lie_low_counter < 1:
				score -= 9999.0
			# Variable damage the estimator can't see
			if attack_name_lower == "roaring flames":
				var g2fire = 0
				for e in g2c.attached_energies:
					for pp in main.get_energy_provided_by_card(e):
						if pp == "Fire":
							g2fire += 1
				score += g2fire * 40.0
			if attack_name_lower == "thunder flare":
				score += g2c.get_damage_counters() * 20.0
			if attack_name_lower == "power ball":
				score += 30.0
			if attack_name_lower == "love lariat":
				score += 40.0
				for bp in main.opponent_bench:
					if bp.metadata.get("name", "") == "Giovanni's Nidoking":
						score += 60.0
			# Self-damage attacks: avoid when they would be suicide
			if attack_name_lower == "detonate" and g2c.current_hp <= 50:
				score -= 250.0
			if attack_name_lower == "risky attack" and g2c.current_hp <= 60:
				score -= 120.0
			if attack_name_lower == "electroburn":
				var g2l = 0
				for e in g2c.attached_energies:
					for pp in main.get_energy_provided_by_card(e):
						if pp == "Lightning":
							g2l += 1
				if g2c.current_hp <= g2l * 10:
					score -= 300.0
			# Disruption / setup utility
			if attack_name_lower == "dark wave":
				score += 30.0
			if attack_name_lower == "super removal":
				score += 25.0
			if attack_name_lower == "dragon tornado":
				score += main.player_bench.size() * 8.0
			if attack_name_lower == "intimidate":
				score += 40.0 if (main.player_active_pokemon != null and main.player_active_pokemon.get_max_hp() <= 50) else -60.0
			if attack_name_lower == "juxtapose":
				var g2self = g2c.get_max_hp() - g2c.current_hp
				var g2opp = main.player_active_pokemon.get_max_hp() - main.player_active_pokemon.current_hp
				score += float(g2self - g2opp) * 0.4
			if attack_name_lower == "giant growth" and not g2c.ditto_giant_growth:
				score += 20.0
			if attack_name_lower == "lie low":
				score += 70.0 if cpu_will_be_koed else 25.0
			# Attacks that do nothing useful for the CPU
			if attack_name_lower == "helping hand" or attack_name_lower == "psyscan":
				score -= 60.0
			if attack_name_lower == "group therapy":
				var g2heal = 0
				for bp in main.opponent_bench:
					if bp.get_damage_counters() > 0:
						g2heal += 1
				if g2c.get_damage_counters() > 0:
					g2heal += 1
				score += (g2heal * 15.0) if g2heal > 0 else -70.0

		# ---- SI1 (SOUTHERN ISLANDS) + BASEP (BASE SET PROMOS) ATTACK SCORING ----
		# SI1 attacks (all have 0 base damage in dispatch; score by utility)
		if attack_name_lower == "sharpshooter":
			score += 20.0 * min(1, main.player_bench.size())
		if attack_name_lower == "gentle song":
			var opp_e_count = main.player_active_pokemon.attached_energies.size() if main.player_active_pokemon != null else 0
			score += opp_e_count * 15.0
		if attack_name_lower == "revelation":
			score += 20.0 if main.opponent_hand.size() <= 3 else 5.0
		if attack_name_lower == "lick wounds":
			var own_dmg = main.opponent_active_pokemon.get_max_hp() - main.opponent_active_pokemon.current_hp
			score += min(own_dmg * 0.5, 50.0) if own_dmg > 0 else -80.0
		if attack_name_lower == "paradise pollen":
			score += 20.0 if (main.player_active_pokemon != null and main.player_active_pokemon.special_condition == "") else -40.0
		if attack_name_lower == "rainbow wave":
			score += 20.0
		if attack_name_lower == "strange scent":
			score += 15.0 if (main.player_active_pokemon != null and main.player_active_pokemon.special_condition == "") else -40.0
		if attack_name_lower == "tongue stretch":
			score += 15.0
		if attack_name_lower == "squirt":
			var own_dmg2 = main.opponent_active_pokemon.get_max_hp() - main.opponent_active_pokemon.current_hp
			score += min(own_dmg2 * 0.4, 40.0) if own_dmg2 > 0 else -80.0
		if attack_name_lower == "tentacle grip":
			score += 20.0
		# basep attacks (explicit scoring for attacks estimator can't fully score)
		if attack_name_lower == "sacred wing":
			score += 40.0  # expected average: 0.5×60 + 0.5×20 = 40
		if attack_name_lower == "miraculous comeback":
			var total_poke = (1 if main.opponent_active_pokemon != null else 0) + main.opponent_bench.size() \
				+ (1 if main.player_active_pokemon != null else 0) + main.player_bench.size()
			score += total_poke * 5.0
		if attack_name_lower == "pain split":
			score += main.opponent_active_pokemon.get_damage_counters() * 8.0
		if attack_name_lower == "seething anger":
			score += main.opponent_active_pokemon.get_damage_counters() * 5.0
		if attack_name_lower == "lightning rod":
			score += 10.0
		if attack_name_lower == "lightning bolt":
			var has_mark = false
			if main.player_active_pokemon != null and main.player_active_pokemon.lightning_rod_marked:
				has_mark = true
			if not has_mark:
				for bp in main.player_bench:
					if bp.lightning_rod_marked:
						has_mark = true
						break
			if has_mark:
				score += 20.0
		if attack_name_lower == "energy absorption":
			var discard_e = 0
			for c in main.opponent_discard_pile:
				if c.metadata.get("supertype", "") == "Energy":
					discard_e += 1
			score += min(discard_e * 15.0, 50.0)
		if attack_name_lower == "recharge":
			var has_lightning = false
			for e in main.opponent_active_pokemon.attached_energies:
				if "Lightning" in main.get_energy_provided_by_card(e):
					has_lightning = true
					break
			score += 25.0 if not has_lightning else 5.0
		if attack_name_lower == "let's play!":
			score += 20.0 if main.opponent_bench.size() < 5 else -50.0
		if attack_name_lower == "jump over":
			score += 10.0 * main.player_bench.size()
		if attack_name_lower == "energy control":
			var opp_e = main.player_active_pokemon.attached_energies.size() if main.player_active_pokemon != null else 0
			score += min(opp_e * 10.0, 40.0)
		if attack_name_lower == "devolution beam":
			var evolved_c = 0
			if main.player_active_pokemon != null and main.player_active_pokemon.attached_pre_evolutions.size() > 0:
				evolved_c += 1
			for bp in main.player_bench:
				if bp.attached_pre_evolutions.size() > 0:
					evolved_c += 1
			score += evolved_c * 15.0
		if attack_name_lower == "burning fire":
			var spare_fire = 0
			for e in main.opponent_active_pokemon.attached_energies:
				if "Fire" in main.get_energy_provided_by_card(e):
					spare_fire += 1
			score += min(spare_fire * 8.0, 40.0)
		if attack_name_lower == "protective flame":
			score += main.opponent_bench.size() * 10.0
		if attack_name_lower == "texture magic":
			score += 15.0
		if attack_name_lower == "paint":   # AUDIT 2026-11-18 #42: only when the foe hits one of our Weaknesses
			score += 15.0 if main.attack_effects.cpu_paint_useful() else -10.0
		if attack_name_lower == "rapid spin":
			score += 15.0

		# ---- NEO1 (NEO GENESIS) ATTACK SCORING ----
		if attack_name_lower == "riptide":
			var water_count = 0
			for c in main.opponent_discard_pile:
				if c.metadata.get("supertype","") == "Energy" and "Water" in main.get_energy_provided_by_card(c):
					water_count += 1
			score += water_count * 8.0  # scale with water in discard
		if attack_name_lower == "flower dance":
			# OLD ISSUE 323: only the CPU's OWN Bellossom count (the damage is now estimated exactly as well)
			var bellosom_count = 0
			for p in get_all_cpu_field_pokemon():
				if "Bellossom" in p.metadata.get("name",""):
					bellosom_count += 1
			score += bellosom_count * 25.0
		if attack_name_lower == "zzzap":
			var power_count = 0
			var all_field2: Array = []
			if main.player_active_pokemon != null: all_field2.append(main.player_active_pokemon)
			all_field2.append_array(main.player_bench)
			for p in all_field2:
				for ab in p.metadata.get("abilities",[]):
					if ab.get("type","") in ["Pokémon Power","Pokemon Power","Poké-Power","Poke-Power"]:
						power_count += 1
						break
			score += power_count * 15.0  # 20 damage per powered pokemon
		if attack_name_lower == "earthquake":
			var bench_penalty = main.opponent_bench.size() * 10.0
			score -= bench_penalty  # penalize own bench damage
		if attack_name_lower == "flame wheel":
			var fire_count = 0
			for e in main.opponent_active_pokemon.attached_energies:
				if "Fire" in main.get_energy_provided_by_card(e):
					fire_count += 1
			if fire_count < 3:
				score -= 9999.0  # can't use without 3 fire
		if attack_name_lower == "elemental blast":
			var has_fire = false; var has_water = false; var has_lightning = false
			for e in main.opponent_active_pokemon.attached_energies:
				var prov = main.get_energy_provided_by_card(e)
				if "Fire" in prov: has_fire = true
				if "Water" in prov: has_water = true
				if "Lightning" in prov: has_lightning = true
			if not (has_fire and has_water and has_lightning):
				score -= 9999.0  # can't use without all three
		if attack_name_lower == "chomp":
			score += main.opponent_active_pokemon.get_damage_counters() * 5.0
		if attack_name_lower == "riptide" or attack_name_lower == "blizzard":
			if main.opponent_bench.size() > 0 and attack_name_lower == "blizzard":
				score -= main.opponent_bench.size() * 5.0  # mild penalty for own bench risk
		if attack_name_lower == "endure":
			score += 30.0 if cpu_will_be_koed else -50.0
		if attack_name_lower == "eeeeeeek":
			score += 20.0 if main.opponent_hand.size() <= 2 else -50.0
		if attack_name_lower == "squaredance":
			score += 10.0
		if attack_name_lower == "super metronome":
			score += 40.0  # copying opponent attack can be very powerful
		if attack_name_lower == "screech":
			score += 15.0  # sets up future damage bonus
		if attack_name_lower == "zzzap":
			score -= 10.0 if main.opponent_bench.size() > 0 else 0.0  # penalize if own pokemon have powers too

		# ---- NEO2 (NEO DISCOVERY) ATTACK SCORING ----
		if attack_name_lower == "hydrocutter":
			var energy_count = min(3, main.opponent_active_pokemon.attached_energies.size())
			score += energy_count * 15.0  # more energy = more coin flips = more damage
		if attack_name_lower == "false swipe":
			var def_hp = main.player_active_pokemon.current_hp if main.player_active_pokemon else 0
			score += max(0, def_hp / 2.0)  # always useful; value = half current HP
		if attack_name_lower == "trample":
			var bench_count = main.player_bench.size() + main.opponent_bench.size()
			score += bench_count * 10.0  # more bench = more bonus damage
		if attack_name_lower == "crunch":
			score += 20.0  # future damage bonus is very useful
		if attack_name_lower == "sketch":
			# OLD ISSUE 323: only when the Defending Pokémon attacked last turn (same test as the attack itself)
			var sk_rec: Dictionary = main.mirror_record_on_opponent
			if not sk_rec.is_empty() and int(sk_rec.get("turn", -99)) == main.turn_number - 1 \
					and sk_rec.get("attacker_id", -2) == main.player_active_pokemon.get_instance_id() and not main.opponent_active_pokemon.placed_on_field_this_turn:
				score += float(main.attack_effects.estimate_attack_damage_range(sk_rec.get("attack", {}), main.opponent_active_pokemon, main.player_active_pokemon).get("expected", 0)) * 2.0
			else:
				score -= 200.0
		if attack_name_lower == "counter":
			score += 25.0 if cpu_will_be_koed else 10.0
		if attack_name_lower == "shockwave":
			var opp_pokemon_count = 1 + main.player_bench.size()
			score += opp_pokemon_count * 8.0  # 10 to each + force switch
		if attack_name_lower == "belly drum":
			score += 15.0 if main.opponent_active_pokemon.current_hp >= 40 else -9999.0  # needs HP to spare
		if attack_name_lower == "fury cutter":
			score += 25.0  # average expected ~30 damage
		if attack_name_lower == "burst":
			score -= main.opponent_bench.size() * 5.0  # penalize if own bench at risk
		if attack_name_lower == "electric bolt":
			if main.opponent_active_pokemon.lock_on_active:
				score += 40.0  # guaranteed hit
		if attack_name_lower == "spike barrage":
			var water_count = 0
			for e in main.opponent_active_pokemon.attached_energies:
				if "Water" in main.get_energy_provided_by_card(e):
					water_count += 1
			score += water_count * 15.0
		if attack_name_lower == "collect fire":
			var has_fire_discard = false
			for c in main.opponent_discard_pile:
				if c.metadata.get("supertype","") == "Energy" and "Fire" in main.get_energy_provided_by_card(c):
					has_fire_discard = true
					break
			if not has_fire_discard: score -= 20.0
		if attack_name_lower == "dust devil":
			var non_fighting_count = 0
			for poke in [main.player_active_pokemon] + main.player_bench + main.opponent_bench:
				if poke != null and "Fighting" not in poke.metadata.get("types",["Colorless"]):
					non_fighting_count += 1
			score += non_fighting_count * 8.0
		if attack_name_lower == "triple poison":
			score += 30.0  # 30/turn is very powerful
		if attack_name_lower == "secrete poison":
			score += 20.0  # reactive counter is situationally good
		if attack_name_lower == "harden":
			score += 15.0  # defensive setup
		if attack_name_lower == "lock-on":
			score += 30.0 if not main.opponent_active_pokemon.lock_on_active else -50.0  # only once

		# ---- EX1 (RUBY & SAPPHIRE) ATTACK SCORING ----
		if attack_name_lower == "mega throw":
			if main.is_ex_pokemon(main.player_active_pokemon):
				score += 80.0  # +40 damage bonus is huge against a 2-prize target
		if attack_name_lower == "fire stream":
			var ex1_has_fire = false
			for e in main.opponent_active_pokemon.attached_energies:
				if "Fire" in main.get_energy_provided_by_card(e):
					ex1_has_fire = true
					break
			if ex1_has_fire and main.player_bench.size() > 0:
				score += 10.0 * main.player_bench.size()  # bonus bench spread, worth the energy discard
			else:
				score -= 15.0  # no bench to hit or no Fire Energy to discard
		if attack_name_lower == "water arrow" or attack_name_lower == "lava burn":
			var ex1_lowest_bench_hp = 9999
			for bp in main.player_bench:
				if bp.current_hp < ex1_lowest_bench_hp:
					ex1_lowest_bench_hp = bp.current_hp
			if main.player_bench.size() > 0 and ex1_lowest_bench_hp <= 20:
				score += 60.0  # can snipe a near-dead Benched Pokemon for a bonus KO
		if attack_name_lower == "critical move":
			# Critical Move disables the user's own next attack — only worth it if it KOs now.
			# (Fire Spin was previously grouped here by mistake: it discards Energy, it does NOT
			# self-lock, so the generic energy-discard penalty already covers it — in base1/ex1/pop.)
			if not cpu_will_be_koed and damage_range.get("max", 0) < player_hp:
				score -= 60.0  # locking out next turn isn't worth it unless this KOs
		if attack_name_lower == "shakedown" or attack_name_lower == "knock off":
			score += 20.0 if main.player_hand.size() > 3 else 5.0  # hand disruption worth more vs a full hand
		if attack_name_lower == "repulsion":
			score += 50.0 if main.player_bench.size() > 0 else -9999.0  # does nothing without opponent Bench

		# ---- EX2 (SANDSTORM) ATTACK SCORING ----
		var ex2_defender = main.player_active_pokemon
		var ex2_def_has_condition = ex2_defender != null and (ex2_defender.special_condition != "" or ex2_defender.is_poisoned or ex2_defender.is_burned)
		var ex2_def_evolved = ex2_defender != null and ex2_defender.attached_pre_evolutions.size() > 0
		var ex2_opp_has_evolved = false
		for _p in ([main.player_active_pokemon] if main.player_active_pokemon != null else []) + main.player_bench:
			if _p.attached_pre_evolutions.size() > 0:
				ex2_opp_has_evolved = true
				break
		if attack_name_lower == "extra poison" and ex2_defender != null and main.is_ex_pokemon(ex2_defender):
			score += 40.0  # Asleep + Poisoned on a 2-prize target
		if attack_name_lower == "target slash" and ex2_defender != null and ex2_defender.metadata.get("name","") == "Seviper":
			score += 30.0
		if attack_name_lower == "super slash" and ex2_def_evolved:
			score += 30.0
		if attack_name_lower == "pester" and ex2_def_has_condition:
			score += 20.0
		if attack_name_lower == "special blow" and ex2_defender != null:
			for e in ex2_defender.attached_energies:
				if "Special" in e.metadata.get("subtypes", []):
					score += 40.0
					break
		if (attack_name_lower == "dark mind" or attack_name_lower == "thunder spear"):
			var ex2_low_bench = 9999
			for bp in main.player_bench:
				if bp.current_hp < ex2_low_bench:
					ex2_low_bench = bp.current_hp
			if main.player_bench.size() > 0 and ex2_low_bench <= 20:
				score += 40.0  # snipe a near-dead Benched Pokemon
		if attack_name_lower in ["cosmic draw", "pull down", "time spiral"]:
			score += 25.0 if ex2_opp_has_evolved else -20.0  # do nothing / little without opponent Evolved
		if attack_name_lower == "feedback" and ex2_defender != null:
			score += 5.0 * main.player_hand.size()  # scales with opponent's hand size
		if attack_name_lower == "lazy punch":
			score -= 40.0  # locks the user's own next turn for no immediate payoff
		if attack_name_lower == "super deep dive" and main.opponent_bench.size() == 0:
			score -= 9999.0  # does nothing without a Bench to switch to

		# ---- POP SERIES (pop1–pop5) ATTACK SCORING ----
		# Only attacks the generic scorer mis-values need a nudge (same approach as ex1/ex2 above).
		if main.opponent_active_pokemon.uid.begins_with("pop"):
			# Twin-blade (Armaldo ex): empty damage field → generic sees 0; it does 30 to the Active.
			if attack_name_lower == "twin-blade":
				if 30 >= player_hp:
					score += 500.0 - (30 - player_hp) * 0.5  # guaranteed KO the generic missed
				else:
					score += 60.0  # ~30 damage worth (matches the generic damage×2 contribution)
			# Wide Solarbeam (Venusaur): the "20" is BENCH damage, NOT Active — undo the generic
			# active-damage/KO scoring and value it purely as a 2-target Bench snipe.
			if attack_name_lower == "wide solarbeam":
				score = 0.0
				var wsb_kos = 0
				for bp in main.player_bench:
					if bp.current_hp <= 20:
						wsb_kos += 1
				score += 40.0 * wsb_kos + (10.0 if main.player_bench.size() > 0 else -50.0)
			# Power Bolt / Body Bolt (Minun/Plusle): 30 to an opp Pokemon with a Power/Body — nothing if none exist.
			if attack_name_lower == "power bolt" or attack_name_lower == "body bolt":
				var pb_kind = "Power" if attack_name_lower == "power bolt" else "Body"
				var pb_pool = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return p.current_hp > 0 and main.attack_effects._pop_has_ability_kind(p, pb_kind))
				if pb_pool.is_empty():
					score = -9999.0  # does nothing
				else:
					var pb_low = 9999
					for p in pb_pool:
						pb_low = min(pb_low, p.current_hp)
					score = 60.0 if pb_low <= 30 else 30.0  # bonus if it can snipe a near-dead target
			# Paralyzing Kiss (Luvdisc): no effect with only 1 Defending Pokemon (always, single battle).
			if attack_name_lower == "paralyzing kiss":
				score = -9999.0

		# ---- EX3 (EX DRAGON) ATTACK SCORING ----
		# ex3 is the first of the ~30 sets that previously had no dedicated block (audit finding: only
		# gym1/gym2/si1+basep/neo1/neo2/ex1/ex2/pop had one). All the attacks below are correctly
		# DISPATCHED (real game behavior is right) but have an EMPTY printed damage field and no
		# "flip a coin...if heads...more damage" text pattern, so the generic pre-attack scorer
		# (estimate_attack_damage_range) sees 0 potential damage and never picks them for a real
		# threat — these nudges restore the real damage value for attack SELECTION purposes only.
		if main.opponent_active_pokemon.uid.begins_with("ex3"):
			# Special Circuit (Minun) / Extra Circuit (Plusle): 20 to a chosen opp Pokemon, 40 if it has
			# a Power/Body (Special Circuit) or is a Pokemon-ex (Extra Circuit).
			if attack_name_lower == "special circuit" or attack_name_lower == "extra circuit":
				var sc_bonus_pool = main.card_ops.get_all_pokemon_in_play(false).filter(func(p):
					if attack_name_lower == "special circuit": return not p.metadata.get("abilities", []).is_empty()
					return main.is_ex_pokemon(p))
				var sc_dmg = 40 if not sc_bonus_pool.is_empty() else 20
				score += float(sc_dmg) * 2.0
				if sc_dmg >= player_hp: score += 500.0
			# Water Arrow (Seadra): 30 to a chosen opponent Pokemon.
			if attack_name_lower == "water arrow":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			# Quick Dive (Swellow): coin — heads, 50 to a chosen opponent Pokemon (no W/R).
			if attack_name_lower == "quick dive":
				score += 50.0  # ~half of the 100-damage max, matching the generic coin-flip weighting
				if 50 >= player_hp: score += 250.0
			# Random Spark (Magnemite) / Pebble Throw (Geodude): small 10-damage snipe.
			if attack_name_lower == "random spark" or attack_name_lower == "pebble throw":
				score += 20.0
			# Double Metal Ball (Forretress): puts 2 damage counters (20 damage) on the Defending Pokemon.
			if attack_name_lower == "double metal ball":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			# Breaking Impact (Girafarig): 10 damage for each Colorless in the Defender's retreat cost —
			# estimate using the player's actual retreat cost (the real target in single-battle).
			if attack_name_lower == "breaking impact":
				var bi_dmg = main.get_retreat_cost(main.player_active_pokemon) * 10
				score += float(bi_dmg) * 2.0
				if bi_dmg >= player_hp and bi_dmg > 0: score += 500.0
			# Prize Count (Absol): 20, or 40 if the CPU has MORE Prize cards left than the opponent
			# (no coin flip — the generic "+X if heads" pattern doesn't catch this condition at all).
			if attack_name_lower == "prize count":
				var pc_dmg = 40 if main.opponent_prize_cards.size() > main.player_prize_cards.size() else 20
				score += float(pc_dmg) * 2.0 - 40.0  # the base 20 was already double-counted by damage×2 above
				if pc_dmg >= player_hp: score += 500.0
			# Big Explosion (Graveler): 80 damage to EACH Active Pokemon, including its own — a huge,
			# genuinely risky attack the generic scorer completely misses (empty damage field, no
			# per-count/coin pattern). Only worth it if it KOs the opponent and doesn't KO the CPU too,
			# or if the CPU is going to lose its Active anyway this turn.
			if attack_name_lower == "big explosion":
				var be_self_survives = main.opponent_active_pokemon.current_hp > 80
				var be_kos_opp = 80 >= player_hp
				if be_kos_opp and be_self_survives:
					score += 400.0
				elif be_kos_opp and cpu_will_be_koed:
					score += 150.0  # trade is fine if the Active was dying anyway
				else:
					score -= 200.0  # avoid needlessly KO'ing our own Active

		# ---- EX4 (TEAM MAGMA VS TEAM AQUA) ATTACK SCORING ----
		# Same shape as ex3: these are correctly DISPATCHED but have an empty printed damage field
		# (or a field the generic scorer can't parse), so estimate_attack_damage_range never sees
		# their real damage for attack SELECTION purposes.
		if main.opponent_active_pokemon.uid.begins_with("ex4"):
			# Linear Attack (Groudon) / Night Attack (Poochyena/Zubat): choose 1 of opponent's
			# Pokemon, flat damage (no W/R for Bench). Random Spark already covered by the ex3 block.
			if attack_name_lower == "linear attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "night attack":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			# Dig Under (Aron): 10 to a chosen opponent Pokemon, not affected by W/R.
			if attack_name_lower == "dig under":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			# Feint Attack (Sneasel/Mightyena-line reuse, ex4 = 30, ignores W/R/Powers/Bodies entirely).
			if attack_name_lower == "feint attack":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			# Clay Curse (Claydol): 2 guaranteed damage counters (20 damage), ignoring W/R.
			if attack_name_lower == "clay curse":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			# Psymist (Baltoy): flip 2 coins, 1 damage counter (10) per heads on a chosen opponent
			# Pokemon — expected value ~10 (1 head on average).
			if attack_name_lower == "psymist":
				score += 20.0
			# Crushing Wave (Swampert ex): 40 to a chosen opponent Pokemon, then a coin-flip Energy
			# discard bonus.
			if attack_name_lower == "crushing wave":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			# Volcanic Ash (Blaziken ex): huge 100-damage snipe, but costs 2 attached Fire Energy —
			# only realistic when the attacker actually has 2 Fire Energy attached.
			if attack_name_lower == "volcanic ash":
				var va_fire = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Fire" in main.get_energy_provided_by_card(e))
				if va_fire.size() < 2:
					score = -9999.0  # does nothing without 2 Fire Energy attached
				else:
					score += 200.0
					if 100 >= player_hp: score += 500.0
			# Energy Flip (Manectric): 10 damage to a chosen Benched opponent Pokemon — only
			# meaningful if the opponent actually has a Bench to hit.
			if attack_name_lower == "energy flip":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 15.0
			# Team Play (Zangoose): 10 x Pokemon in play (both sides) with "Team Magma" in the name.
			if attack_name_lower == "team play":
				var tp_count = 0
				for p in main.card_ops.get_all_pokemon_in_play(true) + main.card_ops.get_all_pokemon_in_play(false):
					if p != null and "Team Magma" in p.metadata.get("name", ""):
						tp_count += 1
				var tp_dmg = 10 * tp_count
				score += float(tp_dmg) * 2.0
				if tp_dmg >= player_hp and tp_dmg > 0: score += 500.0
			# Pain Amplifier (Baltoy-line): 10 damage to each opponent Pokemon that already has any
			# damage counters — worthless if nothing is already damaged.
			if attack_name_lower == "pain amplifier":
				var pa_count = 0
				for p in main.card_ops.get_all_pokemon_in_play(false):
					if p != null and p.get_damage_counters() > 0:
						pa_count += 1
				if pa_count == 0:
					score = -9999.0
				else:
					score += 20.0 * pa_count

		# ---- EX5 (EX HIDDEN LEGENDS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex5"):
			# Darkness Chant (Sneasel): up to 6 guaranteed damage counters (max 60) based on the
			# CPU's own discard pile — count Pokemon cards discarded so far, capped at 6.
			if attack_name_lower == "darkness chant":
				var dc_n = 0
				for c in main.opponent_discard_pile:
					if c.metadata.get("supertype","") == "Pokémon": dc_n += 1
				dc_n = min(6, dc_n)
				var dc_dmg = dc_n * 10
				score += float(dc_dmg) * 2.0
				if dc_dmg >= player_hp and dc_dmg > 0: score += 500.0
			# Mass Destruction (Electrode): mutual KO unless Electrode has Special Energy attached —
			# only worth it as a trade when the CPU's Active would otherwise be lost or is behind.
			if attack_name_lower == "mass destruction":
				var md_has_special = false
				for e in main.opponent_active_pokemon.attached_energies:
					if "Special" in e.metadata.get("subtypes", []): md_has_special = true
				# AUDIT 2026-11-18 #93: weigh the prizes and Benches - a mutual KO wins when the player has no Bench or it takes
				# the CPU's last Prizes, loses when the CPU has no Bench or Electrode is the player's last Prize; an ex
				# Defender is 2 Prizes for 1.
				var md_prizes: int = 2 if (main.player_active_pokemon != null and main.is_ex_pokemon(main.player_active_pokemon)) else 1
				var md_cpu_wins: bool = (main.player_bench.is_empty() and not main.opponent_bench.is_empty()) or md_prizes >= main.opponent_prize_cards.size()
				var md_cpu_loses: bool = main.opponent_bench.is_empty() or main.player_prize_cards.size() <= 1
				if md_has_special:
					score = -9999.0  # does nothing
				elif md_cpu_wins and not md_cpu_loses:
					score += 1000.0
				elif md_cpu_loses:
					score = -9999.0
				elif cpu_will_be_koed:
					score += 300.0  # trading an Active that's dying anyway is good value
				elif md_prizes >= 2:
					score += 200.0  # 2 Prizes for 1
				else:
					score -= 150.0  # avoid needlessly sacrificing a healthy Active
			# Breaking Sound (Girafarig): 10 to every opponent Pokemon (Active + Bench, no W/R).
			if attack_name_lower == "breaking sound":
				var bs_count = 1 + main.player_bench.size()
				score += 20.0 * bs_count
				if 10 >= player_hp: score += 500.0
			# Bass Control (Girafarig): 30 to a chosen opponent Pokemon.
			if attack_name_lower == "bass control":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			# Super Icy Wind (Regice): 10 to every opponent Pokemon, unaffected by W/R.
			if attack_name_lower == "super icy wind":
				var siw_count = 1 + main.player_bench.size()
				score += 20.0 * siw_count
				if 10 >= player_hp: score += 500.0
			# Water Arrow (Kyogre ex): 20 to a chosen opponent Pokemon.
			if attack_name_lower == "water arrow":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			# Feint Attack (ex5 = 40, ignores W/R/Powers/Bodies entirely).
			if attack_name_lower == "feint attack":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			# Metal Ball: Skarmory line = 5 counters (50 dmg); Beldum = 1 counter (10 dmg). Both
			# guaranteed, ignoring W/R — read the count straight from the card text.
			if attack_name_lower == "metal ball":
				var mb_n = 5 if "5 damage counters" in attack.get("text","").to_lower() else 1
				var mb_dmg = mb_n * 10
				score += float(mb_dmg) * 2.0
				if mb_dmg >= player_hp: score += 500.0
			# Sweet Temptation (Cradily): pulls a Benched Pokemon into the Active slot and does 10 to
			# it — strong disruption when the opponent has a weak/low-HP Benched Pokemon to drag out.
			if attack_name_lower == "sweet temptation":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 30.0  # disruption value on top of the small guaranteed 10 damage

		# ---- EX6 (EX FIRERED & LEAFGREEN) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex6"):
			if attack_name_lower == "linear attack":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "bound crush":
				score += 100.0  # self-lock next turn tempers the raw ×2 a little
				if 60 >= player_hp: score += 500.0
			if attack_name_lower == "speed shot":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			if attack_name_lower == "tongue whip":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "dig under":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "tunneling":
				var tn_targets = min(2, main.player_bench.size())
				score += 20.0 * tn_targets
			if attack_name_lower == "breakdown":
				var bd_dmg = main.player_hand.size() * 10
				score += float(bd_dmg) * 2.0
				if bd_dmg >= player_hp and bd_dmg > 0: score += 500.0

		# ---- EX7 (EX TEAM ROCKET RETURNS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex7"):
			if attack_name_lower == "linear attack":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			if attack_name_lower == "skill dive":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "feint attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			# AUDIT 2026-11-18 #102/#107: read the per-target number ("N damage to each") - Spinning Tail and Double Tackle
			# do 20 each, Dark Drain 10; they were all scored as 10.
			if attack_name_lower == "dark drain" or attack_name_lower == "spinning tail":
				var dr_n: int = main.attack_effects.extract_number_before(attack.get("text", "").to_lower(), "damage to each")
				if dr_n <= 0: dr_n = 10
				var dr_count = 1 + main.player_bench.size()
				score += 2.0 * float(dr_n) * dr_count
				if dr_n >= player_hp: score += 500.0
			if attack_name_lower == "black suction cups":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "double tackle":
				var dt_n: int = main.attack_effects.extract_number_before(attack.get("text", "").to_lower(), "damage to each")
				if dt_n <= 0: dt_n = 20
				score += 2.0 * float(dt_n)
				if dt_n >= player_hp: score += 500.0
			if attack_name_lower == "double wing attack":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "breaking impact":
				var bi_dmg7 = main.get_retreat_cost(main.player_active_pokemon) * 20
				score += float(bi_dmg7) * 2.0
				if bi_dmg7 >= player_hp and bi_dmg7 > 0: score += 500.0
			if attack_name_lower == "night ambush":
				score += 60.0  # self-lock next turn tempers the raw ×2 a little
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "explosive evolution":
				var ee_count = 1 + main.player_bench.size()
				score += 10.0 * ee_count  # ~half value: coin-gated spread damage
			if attack_name_lower == "volcanic ash":
				if main.opponent_active_pokemon.attached_energies.size() < 2:
					score = -9999.0
				else:
					score += 120.0
					if 60 >= player_hp: score += 500.0

		# ---- EX8 (EX DEOXYS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex8"):
			if attack_name_lower == "double wing attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "split bomb" or attack_name_lower == "triple breach":
				var sb_targets = min(2 if attack_name_lower == "split bomb" else 3, 1 + main.player_bench.size())
				var sb_per = 30 if attack_name_lower == "split bomb" else 10
				score += float(sb_per) * 2.0 * sb_targets
			if attack_name_lower == "powerful hand":
				var ph_dmg = min(7, main.opponent_hand.size()) * 10
				score += float(ph_dmg) * 2.0
				if ph_dmg >= player_hp and ph_dmg > 0: score += 500.0
			if attack_name_lower == "dragon spark" or attack_name_lower == "spinning horn":
				var ds_count = 1 + main.player_bench.size()
				score += 20.0 * ds_count
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "extra curse":
				var ec_dmg = 40 if main.is_ex_pokemon(main.player_active_pokemon) else 20
				score += float(ec_dmg) * 2.0
				if ec_dmg >= player_hp: score += 500.0
			if attack_name_lower == "raging tremble":
				var rt_dmg = main.opponent_active_pokemon.get_damage_counters() * 10
				score += float(rt_dmg) * 2.0
				if rt_dmg >= player_hp and rt_dmg > 0: score += 500.0
			if attack_name_lower == "thunder spear":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "negative spark":
				var ns_pool = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return not p.metadata.get("abilities", []).is_empty())
				score += 40.0 * ns_pool.size()
			if attack_name_lower == "positive spark":
				var ps_pool = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return not p.metadata.get("abilities", []).is_empty())
				score += 40.0 * ps_pool.size()
			if attack_name_lower == "reflected beam":
				var rb_count = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return "Lunatone" in p.metadata.get("name", "")).size()
				if rb_count == 0 or main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 20.0 * rb_count
			if attack_name_lower == "energy flip":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 15.0
			if attack_name_lower == "mid-air crush":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "mega shot":
				var ms_pool = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Lightning" in main.get_energy_provided_by_card(e))
				if ms_pool.is_empty():
					score = -9999.0
				else:
					score += 160.0
					if 80 >= player_hp: score += 500.0
			if attack_name_lower == "flame jet":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			if attack_name_lower == "holy star":
				var hs_pool = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return main.is_ex_pokemon(p))
				if main.opponent_active_pokemon.attached_energies.is_empty() or hs_pool.is_empty():
					score = -9999.0
				else:
					score += 200.0 * hs_pool.size()

		# ---- EX9 (EX EMERALD) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex9"):
			if attack_name_lower == "spinning tail" or attack_name_lower == "hailstone" or attack_name_lower == "wide laser":
				var e9_count = 1 + main.player_bench.size()
				score += 20.0 * e9_count
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "snap tail":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "skill dive":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			if attack_name_lower == "water arrow":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "dig under":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "shadow beam":
				var sb9_dmg = main.opponent_active_pokemon.attached_energies.size() * 20
				score += float(sb9_dmg) * 2.0
				if sb9_dmg >= player_hp and sb9_dmg > 0: score += 500.0
			if attack_name_lower == "pure power":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "power short":
				var pshort_dmg = 50 if not main.player_active_pokemon.metadata.get("abilities", []).is_empty() else 30
				score += float(pshort_dmg) * 2.0
				if pshort_dmg >= player_hp: score += 500.0

		# ---- EX10 (EX UNSEEN FORCES) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex10"):
			if attack_name_lower == "double tack" or attack_name_lower == "telekinesis":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "splatter" or attack_name_lower == "snap tail":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "stretch kick" or attack_name_lower == "blown kiss":
				if main.player_bench.size() == 0 and attack_name_lower == "stretch kick":
					score = -9999.0
				else:
					score += 20.0
			if attack_name_lower == "sacred fire":
				score += 60.0  # coin-gated; nudge to roughly half the ×2 weighting
				if 60 >= player_hp: score += 250.0
			if attack_name_lower == "pure power":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			if attack_name_lower == "double attack":
				var da_targets = min(2, main.player_bench.size())
				score += 20.0 * da_targets
			if attack_name_lower == "spinning tail":
				var st_count = 1 + main.player_bench.size()
				score += 10.0 * st_count  # coin-gated, ~half value
			if attack_name_lower == "upward lick":
				var ul_stage2 = "Stage 2" in main.player_active_pokemon.metadata.get("subtypes", [])
				var ul_dmg = 50 if ul_stage2 else 30
				score += float(ul_dmg) * 2.0
				if ul_dmg >= player_hp: score += 500.0
			if attack_name_lower == "mudslide":
				var md_pool = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Fighting" in main.get_energy_provided_by_card(e))
				if md_pool.size() < 2:
					score = -9999.0
				else:
					score += 200.0
					if 100 >= player_hp: score += 500.0

		# ---- EX11 (EX DELTA SPECIES) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex11"):
			if attack_name_lower == "target attack":
				var ta11_dmg = 60 if main.player_active_pokemon.get_damage_counters() > 0 else 40
				score += float(ta11_dmg) * 2.0
				if ta11_dmg >= player_hp: score += 500.0
			if attack_name_lower == "psychic rage":
				var pr_dmg = main.opponent_active_pokemon.get_damage_counters() * 10
				score += float(pr_dmg) * 2.0
				if pr_dmg >= player_hp and pr_dmg > 0: score += 500.0
			if attack_name_lower == "energy bone":
				var eb_targets = min(main.opponent_active_pokemon.attached_energies.size(), 1 + main.player_bench.size())
				score += 20.0 * eb_targets
			if attack_name_lower == "feint attack":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "mist attack":
				var ma_count = 1 + main.player_bench.size()
				score += 20.0 * ma_count
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "sonic signal":
				var ss_targets = min(2, 1 + main.player_bench.size())
				score += 20.0 * ss_targets
			if attack_name_lower == "snap tail":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "linear attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "dig under" or attack_name_lower == "skill dive":
				score += 20.0
				if 10 >= player_hp: score += 500.0

		# ---- EX12 (EX LEGEND MAKER) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex12"):
			if attack_name_lower == "bound crush":
				score += 100.0
				if 60 >= player_hp: score += 500.0
			if attack_name_lower == "linear attack":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "cursed reaction":
				var cr_dmg = 40 if main.opponent_active_pokemon.react_energy_count() > 0 else 20
				score += float(cr_dmg) * 2.0
				if cr_dmg >= player_hp: score += 500.0
			if attack_name_lower == "enraged linear attack":
				var ela_dmg = main.opponent_active_pokemon.get_damage_counters() * 10
				score += float(ela_dmg) * 2.0
				if ela_dmg >= player_hp and ela_dmg > 0: score += 500.0
			if attack_name_lower == "feint attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "haunt":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "tongue whip":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "split kick" or attack_name_lower == "double tackle":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "water arrow":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "shadow tag":
				score += 100.0  # guaranteed but delayed to end of opponent's next turn
				if 70 >= player_hp: score += 300.0
			if attack_name_lower == "final laser":
				var fl_hard = main.player_prize_cards.size() == 1 and main.card_ops.get_all_pokemon_in_play(false).size() == 1
				var fl_dmg = 60 if fl_hard else 30
				score += float(fl_dmg) * 2.0
				if fl_dmg >= player_hp: score += 500.0

		# ---- EX13 (EX HOLON PHANTOMS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex13"):
			if attack_name_lower == "feint attack":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "wide laser":
				var wl_count = 1 + main.player_bench.size()
				score += 20.0 * wl_count
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "split bomb":
				var sb13_targets = min(2, 1 + main.player_bench.size())
				score += 60.0 * sb13_targets
			if attack_name_lower == "pebble throw":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 40.0
			if attack_name_lower == "water arrow":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "zzzap":
				var zz_pool = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return not p.metadata.get("abilities", []).is_empty()) + main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return not p.metadata.get("abilities", []).is_empty())
				score += 40.0 * zz_pool.size()
			if attack_name_lower == "super psywave":
				var spw_dmg = main.player_active_pokemon.attached_energies.size() * 10
				score += float(spw_dmg) * 2.0
				if spw_dmg >= player_hp and spw_dmg > 0: score += 500.0

		# ---- EX14 (EX CRYSTAL GUARDIANS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex14"):
			if attack_name_lower == "enraged linear attack":
				var ela14_dmg = main.opponent_active_pokemon.get_damage_counters() * 10
				score += float(ela14_dmg) * 2.0
				if ela14_dmg >= player_hp and ela14_dmg > 0: score += 500.0
			if attack_name_lower == "linear attack":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "dig under":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "triple needle":
				var tn14_targets = min(3, 1 + main.player_bench.size())
				score += 20.0 * tn14_targets
			if attack_name_lower == "bass control":
				score += 80.0
				if 40 >= player_hp: score += 500.0
			if attack_name_lower == "stretch vine":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 60.0
			if attack_name_lower == "feint attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "split bomb":
				var sb14_targets = min(2, 1 + main.player_bench.size())
				score += 60.0 * sb14_targets
			if attack_name_lower == "hydro shot":
				var hs14_pool = main.opponent_active_pokemon.attached_energies
				if hs14_pool.size() < 2:
					score = -9999.0
				else:
					score += 140.0
					if 70 >= player_hp: score += 500.0
			if attack_name_lower == "target attack":
				var ta14_dmg = 50 if main.player_active_pokemon.get_damage_counters() > 0 else 30
				score += float(ta14_dmg) * 2.0
				if ta14_dmg >= player_hp: score += 500.0
			if attack_name_lower == "pure power":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "leaf shade":
				var ls_dmg = main.opponent_active_pokemon.attached_energies.size() * 10
				score += float(ls_dmg) * 2.0
				if ls_dmg >= player_hp and ls_dmg > 0: score += 500.0

		# ---- EX15 (EX DRAGON FRONTIERS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex15"):
			if attack_name_lower == "linear attack":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "delta mind":
				var dm_dmg = 30 if main.player_active_pokemon.is_delta() else 10
				score += float(dm_dmg) * 2.0
				if dm_dmg >= player_hp: score += 500.0
			if attack_name_lower == "thunder spear" or attack_name_lower == "quick bind":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "dragon roar":
				score += 160.0
				if 80 >= player_hp: score += 500.0
			if attack_name_lower == "special circuit":
				var sc15_pool = not main.player_active_pokemon.metadata.get("abilities", []).is_empty()
				var sc15_dmg = 50 if sc15_pool else 30
				score += float(sc15_dmg) * 2.0
				if sc15_dmg >= player_hp: score += 500.0
			if attack_name_lower == "shock-wave":
				var sw_pool = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return p.shockwave_markers > 0)
				if sw_pool.is_empty():
					score = -9999.0
				else:
					score += 500.0  # a guaranteed KO on a marked Pokemon

		# ---- NEO3 (NEO REVELATION) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("neo3"):
			if attack_name_lower == "psychic damage":
				score += 30.0  # 3-coin EV ≈ 1.5 heads × 10
			if attack_name_lower == "present":
				score += 60.0  # rough EV across the 4 coin-triple outcomes (mostly the 40/60 damage cases)
				if 60 >= player_hp: score += 300.0
			if attack_name_lower == "sacred fire":
				score += 40.0  # coin-gated 40, ~half of the ×2 weighting
				if 40 >= player_hp: score += 250.0
			if attack_name_lower == "sharpshooting":
				score += 20.0  # coin-gated 20
				if 20 >= player_hp: score += 250.0
			if attack_name_lower == "core stream":
				var cs_pool = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return not p.attached_energies.is_empty())
				score += 20.0 * cs_pool.size()

		# ---- NEO4 (NEO DESTINY) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("neo4"):
			if attack_name_lower == "dark drain":
				var dd_count = 1 + main.player_bench.size()
				score += 10.0 * dd_count  # coin-per-target, ~half value plus self-heal upside
			if attack_name_lower == "psysplash":
				var ps_dmg = 0
				for p in main.card_ops.get_all_pokemon_in_play(false):
					if p != null: ps_dmg += p.attached_energies.size() * 10
				score += float(ps_dmg) * 1.5
			if attack_name_lower == "battle frenzy":
				var bf_targets = 1 + main.player_bench.size()
				score += 15.0 * bf_targets  # coin-per-target, both sides at risk so tempered
			if attack_name_lower == "water cannon":
				var wc_water = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Water" in main.get_energy_provided_by_card(e)).size()
				var wc_dmg = min(30, wc_water * 10)
				score += float(wc_dmg) * 2.0
				if wc_dmg >= player_hp and wc_dmg > 0: score += 500.0
			if attack_name_lower == "explosive evolution":
				var ee4_count = 1 + main.player_bench.size()
				score += 10.0 * ee4_count  # coin-gated spread damage, ~half value

		# ---- ECARD1 (EXPEDITION) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ecard1"):
			if attack_name_lower == "super psywave":
				var spw1_dmg = main.player_active_pokemon.attached_energies.size() * 10
				score += float(spw1_dmg) * 2.0
				if spw1_dmg >= player_hp and spw1_dmg > 0: score += 500.0
			if attack_name_lower == "ethereal flame":
				var ef_fire = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Fire" in main.get_energy_provided_by_card(e))
				if ef_fire.is_empty():
					score = -9999.0
				else:
					var ef_dmg = 30 + 20 * ef_fire.size()
					score += float(ef_dmg) * 2.0
					if ef_dmg >= player_hp: score += 500.0
			if attack_name_lower == "stretch kick":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 60.0

		# ---- ECARD2 (AQUAPOLIS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ecard2"):
			if attack_name_lower == "called shot":
				var cs2_grass = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Grass" in main.get_energy_provided_by_card(e)).size()
				if cs2_grass == 0 or main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += float(cs2_grass * 10) * 2.0
			if attack_name_lower == "triple bone":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 45.0  # 3-coin EV ≈ 1.5 heads × 10, doubled for weighting
			if attack_name_lower == "peck attack":
				score += 35.0  # 2-coin EV across the 20/50/confuse outcomes
				if 50 >= player_hp: score += 200.0
			if attack_name_lower == "stretch tail":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 10.0  # coin-gated 10, ~half value
			if attack_name_lower == "feint attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "long tongue" or attack_name_lower == "splatter":
				score += 20.0
				if 10 >= player_hp: score += 500.0

		# ---- ECARD3 (SKYRIDGE) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ecard3"):
			if attack_name_lower == "zzzap":
				var zz3_pool = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return not p.metadata.get("abilities", []).is_empty()) + main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return not p.metadata.get("abilities", []).is_empty())
				score += 40.0 * zz3_pool.size()
			if attack_name_lower == "dig under":
				score += 60.0
				if 30 >= player_hp: score += 500.0
			if attack_name_lower == "shell rupture":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 20.0 * main.player_bench.size()
			if attack_name_lower == "blindside":
				if main.player_active_pokemon.get_damage_counters() == 0:
					score = -9999.0
				else:
					score += 40.0
					if 20 >= player_hp: score += 500.0
			if attack_name_lower == "flitter":
				score += 20.0
				if 10 >= player_hp: score += 500.0
			if attack_name_lower == "gift of spite":
				var gs_count = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p.get_damage_counters() > 0).size()
				var gs_dmg = gs_count * 10
				score += float(gs_dmg) * 2.0
				if gs_dmg >= player_hp and gs_dmg > 0: score += 500.0
			if attack_name_lower == "antler swipe":
				score += 20.0  # coin-gated 20, either to Active or Bench
				if 20 >= player_hp: score += 250.0
			if attack_name_lower == "haunt" or attack_name_lower == "evil eye":
				score += 20.0
				if 10 >= player_hp: score += 500.0

		# ---- EX16 (EX POWER KEEPERS) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("ex16"):
			if attack_name_lower == "feint attack":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "pebble throw":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 20.0
			if attack_name_lower == "rock blast":
				var rb_fight = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Fighting" in main.get_energy_provided_by_card(e))
				if rb_fight.is_empty():
					score = -9999.0
				else:
					var rb_dmg = min(5, rb_fight.size()) * 20
					score += float(rb_dmg) * 2.0
					if rb_dmg >= player_hp: score += 500.0
			if attack_name_lower == "hydro wave":
				var hw_water = main.opponent_active_pokemon.attached_energies.filter(func(e): return "Water" in main.get_energy_provided_by_card(e))
				if hw_water.is_empty() or main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 60.0 * main.player_bench.size()

		# ---- BASE1 (BASE SET) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("base1"):
			if attack_name_lower == "super fang":
				var sf_dmg = int(ceil(main.player_active_pokemon.current_hp / 2.0 / 10.0)) * 10
				score += float(sf_dmg) * 2.0
				if sf_dmg >= player_hp and sf_dmg > 0: score += 500.0

		# ---- BASE3 (FOSSIL) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("base3"):
			if attack_name_lower == "stretch kick":
				if main.player_bench.size() == 0:
					score = -9999.0
				else:
					score += 40.0

		# ---- BASE5 (TEAM ROCKET) ATTACK SCORING ----
		if main.opponent_active_pokemon.uid.begins_with("base5"):
			if attack_name_lower == "flitter":
				score += 40.0
				if 20 >= player_hp: score += 500.0
			if attack_name_lower == "coin hurl":
				score += 20.0  # coin-gated 20
				if 20 >= player_hp: score += 250.0
			if attack_name_lower == "dig under":
				score += 20.0
				if 10 >= player_hp: score += 500.0

		# ---- GENERAL EFFECT SCORING ----
		var effect_score = score_parsed_effects(parsed_effects, main.player_active_pokemon)
		score += effect_score

		# OLD ISSUE 312: utility attacks whose effect isn't damage or a parsed rider (searches, recovery,
		# set-up, disruption) used to score ~0, so the CPU only ever used them when it had nothing else.
		var utility = cpu_utility_attack_value(attack, main.opponent_active_pokemon, main.player_active_pokemon, cpu_will_be_koed)
		if utility != 0.0:
			score += utility

		# OLD ISSUE 373: human context — a KO that wins the game or takes 2 Prizes, Special Conditions timed to the
		# board (Paralysis when their next attack would KO us, Poison on a big Pokémon that is staying in), and
		# no endless non-damaging stalling while a damaging attack is available.
		var ctx_adj := _cpu_attack_context_adjust(parsed_effects, effective_min_damage, effective_exp_damage, player_hp, ko_threats, attacks, i, attack_text)
		if ctx_adj != 0.0:
			score += ctx_adj
		# OLD ISSUE 375 PLANNER: the multi-turn plan's attack.
		var _pl_a: Dictionary = cpu_plan("attack")
		var _pl_atk: String = String(_pl_a["desc"].get("attack", "")) if not _pl_a.is_empty() else ""
		if _pl_atk != "" and _pl_atk == String(attack.get("name", "")) \
				and float(_pl_a["value"]) - CpuPlanner.best_where(_pl_a, func(d): return String(d.get("attack", "")) != _pl_atk) >= CpuWeights.g("plan.margin", 60.0):
			score += CpuWeights.g("plan.attack_bonus", 250.0)
		# OLD ISSUE 375 LOOKAHEAD: the next exchange — KO set-ups, being KO'd back, what they promote after our KO.
		if CpuWeights.on("rule.lookahead"):
			var la_v: float = _la().attack_value(damage_source_attack, main.opponent_active_pokemon, main.player_active_pokemon)
			score += la_v

		# ISSUE #333: a sure Knock Out (minimum damage after W/R covers their HP) -- unless the attack is
		# flagged as doing nothing here, or its recoil would knock out our own Active too.
		# 2026-11-21: a recoil that could KO our Active only stops it being a sure KO when self_ko_verdict says so.
		var sure_ko: bool = effective_min_damage >= player_hp and score > -9000.0 \
			and not (bool(self_ko["self_ko"]) and not bool(self_ko["take"]))
		# ISSUE #455: an attack whose ONLY effect is the CPU choosing a Benched Pokemon to switch in
		# (Lure) and that does no damage is a wasted turn when no Benched Pokemon is a better
		# Defending Pokemon than the current one. Flagged so that, chosen or not, it is never used.
		var pointless_switch: bool = effective_exp_damage <= 0 and not parsed_effects.is_empty() \
			and parsed_effects.all(func(e): return e.get("type", "") == "force_switch" and e.get("chooser", "") == "attacker") \
			and cpu_gust_gain(main.opponent_active_pokemon) <= GUST_MIN_GAIN
		# ISSUE #557: 0 damage after EVERYTHING (W/R, Defender-type tools, Bodies, match effects - the real
		# calculate_final_damage) and no effect that would land = a wasted attack that can only backfire.
		var does_nothing: bool = _cpu_attack_does_nothing(damage_source_attack, parsed_effects, int(effective_max_damage), float(utility))
		# ISSUE #572 / #575: does the attack gamble on a coin for its Special Condition, or land one for sure?
		var flip_status := false
		var sure_status := false
		for e in parsed_effects:
			if e.get("type", "") != "status" or e.get("target", "") != "defender":
				continue
			var e_st: String = e.get("status", "")
			var e_has: bool = (main.player_active_pokemon.special_condition == e_st) if e_st in ["Paralyzed", "Asleep", "Confused"] 				else (main.player_active_pokemon.is_poisoned if e_st == "Poisoned" else (main.player_active_pokemon.is_burned if e_st == "Burned" else false))
			if e_has:
				continue
			if String(e.get("flip", "none")) != "none":
				flip_status = true
			else:
				sure_status = true
		attack_score_log.append({"name": attack.get("name", ""), "score": score, "exp": effective_exp_damage, "index": i, "ko": sure_ko, "pointless": pointless_switch, "useless": does_nothing,
			"min": int(effective_min_damage), "flip_status": flip_status, "sure_status": sure_status})
		if score > best_attack_score:
			best_attack_score = score
			best_attack_index = i

	if best_attack_index == -1:
		# 2026-11-19: every payable attack was scored as doing nothing here (Hydro Wave / Stretch Tail / Pebble Throw with
		# an empty player Bench...), so passing is deliberate - say so, or the autotester reports SKIPPED ATTACK.
		if not attack_score_log.is_empty():
			cpu_skip_reason = "no_useful_attack"
		print("CPU found no suitable attack: ", attack_score_log.map(func(r): return str(r["name"]) + "=" + str(int(r["score"]))))
		return
	# ISSUE #333: a person always takes a guaranteed Knock Out. If the best score went to an attack that
	# doesn't KO while one that does was payable, use the best-scoring KO attack instead.
	var _ko_best := {}
	var _chosen_ko := false
	for entry in attack_score_log:
		if int(entry["index"]) == best_attack_index:
			_chosen_ko = bool(entry.get("ko", false))
		if bool(entry.get("ko", false)) and (_ko_best.is_empty() or float(entry["score"]) > float(_ko_best["score"])):
			_ko_best = entry
	if not _chosen_ko and not _ko_best.is_empty():
		best_attack_index = int(_ko_best["index"])
		best_attack_score = float(_ko_best["score"])
	# ISSUE #519: the Defending Pokémon already dies to Poison/Burn between turns (poisoned Carvanha on 10 HP), so the
	# Knock Out is coming whatever we use. Damage is wasted there - an attack that hurts our own Pokémon (Foul Odor
	# confusing Gloom, recoil, discarding Energy, a lock on our next turn) loses to any payable attack that doesn't.
	var _foe_now = main.player_active_pokemon
	if _foe_now != null and status_damage_before_next_attack(_foe_now, false) >= _foe_now.current_hp \
			and _cpu_attack_self_harm(attacks[best_attack_index], main.opponent_active_pokemon):
		var _clean := {}
		for entry in attack_score_log:
			var ai := int(entry["index"])
			if float(entry["score"]) <= -9000.0 or bool(entry.get("pointless", false)):
				continue
			if _cpu_attack_self_harm(attacks[ai], main.opponent_active_pokemon):
				continue
			if _clean.is_empty() or float(entry["score"]) > float(_clean["score"]):
				_clean = entry
		if not _clean.is_empty():
			best_attack_index = int(_clean["index"])
			best_attack_score = float(_clean["score"])
	# OLD ISSUE 375 branch replay: maybe use another usable attack instead.
	var _b_opts: Array = attack_score_log.map(func(e): return int(e["index"]))
	var _b_pick := CpuWeights.branch_point("attack", _b_opts.size(), _b_opts.find(best_attack_index), attack_score_log.map(func(e): return e["name"]))
	if _b_pick >= 0 and _b_pick < _b_opts.size() and _b_opts[_b_pick] != best_attack_index:
		best_attack_index = _b_opts[_b_pick]
		_branch_note()

	# OLD ISSUE 373: track consecutive non-damaging attacks by the same Active (the stall guard reads this).
	var chosen_exp := 0
	var any_damaging := false
	for entry in attack_score_log:
		if int(entry.get("exp", 0)) > 0: any_damaging = true
		if int(entry.get("index", -1)) == best_attack_index: chosen_exp = int(entry.get("exp", 0))
	if _cpu_streak_attacker != main.opponent_active_pokemon:
		cpu_no_damage_streak = 0
	_cpu_streak_attacker = main.opponent_active_pokemon
	cpu_no_damage_streak = (cpu_no_damage_streak + 1) if (chosen_exp <= 0 and any_damaging) else 0

	# A scripted tutorial turn uses the attack it names.
	var _scripted_attack: bool = main.tutorial.cpu_scripted()
	if _scripted_attack:
		for _ti in attacks.size():
			if String(attacks[_ti].get("name", "")) == main.tutorial.cpu_attack_choice():
				best_attack_index = _ti
	# ISSUE #455: the best on offer is a switch that helps nobody - a person just ends the turn.
	if not _scripted_attack:
		for entry in attack_score_log:
			if int(entry["index"]) == best_attack_index and bool(entry.get("pointless", false)):
				cpu_skip_reason = "pointless_switch"
				return
	# ISSUE #557: the pick does 0 damage and nothing else would land (status already there / blocked, effects
	# prevented). Use the best attack that does SOMETHING; if none does, end the turn without attacking.
	if not _scripted_attack:
		var _chosen_useless := false
		var _useful := {}
		for entry in attack_score_log:
			if int(entry["index"]) == best_attack_index:
				_chosen_useless = bool(entry.get("useless", false))
			elif not bool(entry.get("useless", false)) and not bool(entry.get("pointless", false)) and float(entry["score"]) > -9000.0 \
					and (_useful.is_empty() or float(entry["score"]) > float(_useful["score"])):
				_useful = entry
		if _chosen_useless:
			if _useful.is_empty():
				cpu_skip_reason = "useless_attack"
				return
			best_attack_index = int(_useful["index"])
			best_attack_score = float(_useful["score"])
	# ISSUE #572 / #575 (user): a coin-flip Special Condition is a gamble. A person takes sure damage (Low Kick's 20 over
	# Paralyzing Gaze) or a sure condition (Smog's Poison over Lick's 50% Paralysis) instead - even when the Active is
	# going down anyway. Only a pick that isn't a sure Knock Out, and only for a payable attack that doesn't hurt us.
	if not _scripted_attack:
		var _gamble := {}
		for entry in attack_score_log:
			if int(entry["index"]) == best_attack_index:
				_gamble = entry
		if not _gamble.is_empty() and bool(_gamble.get("flip_status", false)) and not bool(_gamble.get("sure_status", false)) 				and not bool(_gamble.get("ko", false)):
			var _sure := {}
			for entry in attack_score_log:
				if int(entry["index"]) == best_attack_index or float(entry["score"]) <= -9000.0 						or bool(entry.get("useless", false)) or bool(entry.get("pointless", false)):
					continue
				if bool(entry.get("flip_status", false)) and not bool(entry.get("sure_status", false)):
					continue
				if _cpu_attack_self_harm(attacks[int(entry["index"])], main.opponent_active_pokemon):
					continue
				var more_dmg: bool = int(entry.get("min", 0)) > int(_gamble.get("min", 0))
				var sure_cond: bool = bool(entry.get("sure_status", false)) and int(entry.get("min", 0)) >= int(_gamble.get("min", 0))
				if not (more_dmg or sure_cond):
					continue
				if _sure.is_empty() or float(entry["score"]) > float(_sure["score"]):
					_sure = entry
			if not _sure.is_empty():
				best_attack_index = int(_sure["index"])
				best_attack_score = float(_sure["score"])
	# AUDIT 2026-11-16: a no-damage draw attack that empties our own deck loses the game at the next draw (Lap Up with 1
	# card left) - a person ends the turn instead. Even the only payable attack is skipped.
	if not _scripted_attack and _cpu_attack_decks_out(attacks[best_attack_index]):
		print("AUDIT 2026-11-16 FIX ACTIVE: CPU skips ", attacks[best_attack_index].get("name", ""), " - it would draw its deck empty")
		cpu_skip_reason = "deck_out_draw"
		return
	if attack_dry_run:
		dry_run_attack = best_attack_index
		return
	# Execute the chosen attack
	var chosen_attack = attacks[best_attack_index]
	var chosen_name = chosen_attack.get("name", "")
	var chosen_text = chosen_attack.get("text", "").to_lower()

	if attack_score_log.size() > 1:
		print("CPU choosing attack for " + main.opponent_active_pokemon.metadata.get("name", "") + ": " + chosen_name + " (Score: " + str(int(best_attack_score)) + ") wins over:")
		for entry in attack_score_log:
			if entry["name"] != chosen_name:
				print("  - " + entry["name"] + " (Score: " + str(int(entry["score"])) + ")")

	# ISSUE #583: a Confused attacker flips FIRST - before "used X" and the attack animation. Tails ends it there.
	if await main.attack_effects.confusion_before_declare(main.opponent_active_pokemon, true):
		main.opponent_attacked_this_turn = true
		main.display_active_pokemon_energies(true)
		return
	if main._should_bail() or main.opponent_active_pokemon == null: return

	SoundManagerScript.play_sfx(SoundManagerScript.SFX_attack_sound)
	if main.card_fx != null: main.card_fx.attack_declared(main.opponent_active_pokemon)   # ISSUE #348
	main.tutorial.on_cpu_attack_declared(main.opponent_active_pokemon, chosen_name)   # tutorial: grow the attack box
	main.cry_watch()   # MATCH CRIES: settle any board change first, so its cry can't cut the attack cry
	SoundManagerScript.play_card_cry(main.opponent_active_pokemon, SoundManagerScript.ATTACK_CRY_PITCH)   # MATCH CRIES: the attacker calls out
	await main.show_message("Opponent's " + main.opponent_active_pokemon.metadata["name"].to_upper() + " used " + chosen_name.to_upper() + "!")
	main.tutorial.on_cpu_attack_start()   # ...and shrink it before the animation
	if main._should_bail(): return
	await main.play_attack_intent(main.opponent_active_pokemon, main.player_active_pokemon, chosen_attack)   # ISSUE #348
	if main._should_bail(): return

	# Baby Pokemon rule: CPU must flip before attacking a Baby Pokemon (tails = CPU turn ends)
	if await main.attack_effects.check_baby_rule(main.player_active_pokemon, true):
		return

	# SCARE (neo4-5 Dark Feraligatr): player's active Dark Feraligatr blocks CPU Baby from attacking
	if "Baby" in main.opponent_active_pokemon.metadata.get("subtypes", []) and main.powers_and_bodies.is_scare_active(true):
		await main.show_message("SCARE! DARK FERALIGATR PREVENTS BABY POKÉMON FROM ATTACKING!")
		if main._should_bail(): return
		return

	# GYM2 Misty's Gyarados Rebellion — flip 2; both tails cancels the attack and shuffles Gyarados into deck
	if await main.powers_and_bodies.check_rebellion(main.opponent_active_pokemon, true):
		main.opponent_attacked_this_turn = true
		return

	# EX12 Pattern Distraction (Spinda ex12-26): if the opposing Active Spinda has this Body and the CPU's
	# attacker is a Basic Pokemon, flip a coin; tails cancels the attack.
	if await main.powers_and_bodies.check_ex12_pattern_distraction(main.opponent_active_pokemon, true):
		main.opponent_attacked_this_turn = true
		return

	# OLD ISSUE 291: shared pre-attack checks (Leer / Tail Wag / Intimidate / Suggestion / Smokescreen /
	# Confusion / Blindness) for EVERY attack, before any dispatched effect code runs.
	main.attack_effects.begin_attack(chosen_attack, main.opponent_active_pokemon, main.player_active_pokemon, true)
	if await main.attack_effects.run_attack_prechecks(main.opponent_active_pokemon, main.player_active_pokemon, true):
		main.attack_effects.end_attack()
		main.opponent_attacked_this_turn = true
		main.display_active_pokemon_energies(true)
		return
	if main._should_bail(): return

	# GYM1-120 Vermilion City Gym pre-attack flip (CPU side). Optional flip for Lt. Surge attacker.
	await main.maybe_vermilion_lt_surge_flip(main.opponent_active_pokemon, true)
	if main._should_bail(): return

	# EX14 Holon Circle (ex14-79 Stadium): the moment an Active uses an attack, that attack ends (all
	# effects, including damage, prevented) and Holon Circle is discarded.
	if main.is_stadium_in_play("ex14-79"):
		await main.show_message("HOLON CIRCLE! THE ATTACK HAD NO EFFECT!")
		if main._should_bail(): return
		await main.trainer_effects.remove_current_stadium("Holon Circle")
		main.opponent_attacked_this_turn = true
		return


	# GYM2 pre-processing: attack-dict modifications before dispatch
	if main.opponent_active_pokemon.uid.begins_with("gym2-"):
		if main.opponent_active_pokemon.ditto_giant_growth and chosen_name.to_lower() == "pound":
			chosen_attack = chosen_attack.duplicate()
			chosen_attack["damage"] = "30"
		if main.opponent_active_pokemon.gym2_focus_energy_active and chosen_name.to_lower() == "quick attack":
			chosen_attack = chosen_attack.duplicate()
			chosen_attack["damage"] = str(main.attack_effects.parse_attack_base_damage(chosen_attack) * 2) + "+"
			main.opponent_active_pokemon.gym2_focus_energy_active = false

	# Unified dispatch: handles GYM2, GYM1, Base1-5, and generic special attacks.
	# MATCH EFFECT: raw_damage_only — skip special dispatch so the attack falls through
	# to the generic printed-damage path with no card-text effects.
	if not main.match_effects.raw_damage_only(true):
		if await main.attack_effects.dispatch_attack(chosen_attack, main.opponent_active_pokemon, main.player_active_pokemon, true):
			return

	# OLD ISSUE 291: Tail Wag / Leer / Sand-attack / Smokescreen are handled by run_attack_prechecks above
	# (they used to be checked only here, after dispatch, so dispatched attacks ignored them).

	# Swords Dance: boost Slash damage (base Scyther = 60, ex8 Ninjask = 80)
	if main.opponent_active_pokemon.swords_dance_active and chosen_name.to_lower() == "slash":
		var sd_dmg = main.opponent_active_pokemon.swords_dance_slash_damage if main.opponent_active_pokemon.swords_dance_slash_damage > 0 else 60
		chosen_attack = chosen_attack.duplicate()
		chosen_attack["damage"] = str(sd_dmg)
		main.opponent_active_pokemon.swords_dance_active = false
		main.opponent_active_pokemon.swords_dance_slash_damage = 0
		await main.show_message("SWORDS DANCE BOOST! SLASH DOES " + str(sd_dmg) + " DAMAGE!")
		if main._should_bail(): return

	# GYM1 Focus Energy (Gnaw) / ECARD3 Focus Energy (Mega Punch): if active, double base damage
	if main.opponent_active_pokemon.focus_energy_active and chosen_name.to_lower() in ["gnaw", "mega punch"]:
		chosen_attack = chosen_attack.duplicate()
		var cpu_doubled = main.attack_effects.parse_attack_base_damage(chosen_attack) * 2
		chosen_attack["damage"] = str(cpu_doubled)
		main.opponent_active_pokemon.focus_energy_active = false
		await main.show_message("FOCUS ENERGY! " + chosen_name.to_upper() + " DOES " + str(cpu_doubled) + " DAMAGE!")
		if main._should_bail(): return
	
	if await main.attack_effects.handle_attack_confusion(main.opponent_active_pokemon, true):
		main.display_active_pokemon_energies(true)
		return
	
	if await main.attack_effects.handle_attack_blind(main.opponent_active_pokemon, true):
		main.display_active_pokemon_energies(true)
		return
	
	# Resolve variable damage with coin flips
	# MATCH EFFECT: raw_damage_only — flatten "20x"/"10+" to the printed number, no flips
	var variable_result
	if main.match_effects.raw_damage_only(true):
		variable_result = {"damage": main.attack_effects.parse_attack_base_damage(chosen_attack), "flip_result": "", "attack_failed": false, "messages": []}
	else:
		variable_result = await main.attack_effects.resolve_attack_variable_damage(chosen_attack, main.opponent_active_pokemon, main.player_active_pokemon, true)
	var resolved_base = variable_result["damage"]
	var flip_result = variable_result["flip_result"]
	
	if variable_result["attack_failed"]:
		for msg in variable_result["messages"]:
			await main.show_message(msg)
			if main._should_bail(): return
		main.opponent_attacked_this_turn = true
		var _cpu_pae1 = main.attack_effects.parse_card_text_effects(chosen_attack.get("text", ""), main.opponent_active_pokemon.metadata.get("name", ""))
		if _cpu_pae1.size() > 0:
			await main.attack_effects.apply_card_text_effects(_cpu_pae1, main.opponent_active_pokemon, main.player_active_pokemon, true, flip_result)
		if main._should_bail(): return
		await main.check_all_knockouts()
		main.attack_effects.end_attack()
		if main._should_bail(): return
		main.display_active_pokemon_energies(true)
		return

	for msg in variable_result["messages"]:
		await main.show_message(msg)
		if main._should_bail(): return

	var result = main.calculate_final_damage(resolved_base, cpu_types, main.player_active_pokemon, main.opponent_active_pokemon)
	var final_damage = result["damage"]

	# OLD ISSUE 294: an invincible Defending Pokemon only blocks the damage and the effects aimed at it —
	# the attacker's own costs and bench/self effects still resolve (see the matching player path).
	if main.check_defender_invincible(main.player_active_pokemon, false):
		pass
	else:
		final_damage = main.apply_defender_no_damage_shield(main.player_active_pokemon, final_damage, false)
		await main.display_and_apply_attack_damage(main.opponent_active_pokemon, main.player_active_pokemon, final_damage, result["modifiers"], true, resolved_base)
		if main._should_bail(): return
	
	# Store last attack for Mirror Move tracking
	main.last_attack_on_player = {"damage": final_damage, "attack": chosen_attack, "attacker_types": cpu_types}
	main.opponent_attacked_this_turn = true
	
	# MATCH EFFECT: raw_damage_only — card-text effects are skipped entirely
	var _cpu_pae2 = [] if main.match_effects.raw_damage_only(true) else main.attack_effects.parse_card_text_effects(chosen_attack.get("text", ""), main.opponent_active_pokemon.metadata.get("name", ""))

	# Clear one-shot attack boosts after any attack completes
	main.opponent_active_pokemon.clear_attack_boost_flags()
	if _cpu_pae2.size() > 0:
		await main.attack_effects.apply_card_text_effects(_cpu_pae2, main.opponent_active_pokemon, main.player_active_pokemon, true, flip_result)
	if main._should_bail(): return

	await main.check_all_knockouts()
	main.attack_effects.end_attack()
	if main._should_bail(): return
	main.display_active_pokemon_energies(true)

# CPU evaluates and plays basic pokemon from hand onto bench using threshold scoring
func get_minimum_cost_attack(pokemon_card: card_object) -> Dictionary:
	if not pokemon_card.metadata.has("attacks") or pokemon_card.metadata["attacks"].size() == 0:
		return {}
	
	var min_cost_attack = null
	var min_cost = 999
	
	for attack in pokemon_card.metadata["attacks"]:
		var cost = int(attack.get("convertedEnergyCost", 999))
		if cost < min_cost:
			min_cost = cost
			min_cost_attack = attack
	
	if min_cost_attack == null:
		return {}
	
	return {
		"cost": min_cost,
		"damage": main.attack_effects.parse_attack_base_damage(min_cost_attack),
		"attack_name": min_cost_attack.get("name", ""),
		"text": min_cost_attack.get("text", "")
	}
	
# Helper function to get the highest damage attack and return all its data
func get_maximum_damage_attack(pokemon_card: card_object) -> Dictionary:
	if not pokemon_card.metadata.has("attacks") or pokemon_card.metadata["attacks"].size() == 0:
		return {}
	
	var max_damage = 0
	var max_damage_attack = null
	
	for attack in pokemon_card.metadata["attacks"]:
		var damage = main.attack_effects.parse_attack_base_damage(attack)
		if damage > max_damage:
			max_damage = damage
			max_damage_attack = attack
	
	if max_damage_attack == null:
		return {}
	
	return {
		"damage": max_damage,
		"cost": int(max_damage_attack.get("convertedEnergyCost", 1)),
		"text": max_damage_attack.get("text", ""),
		"attack_name": max_damage_attack.get("name", "")
	}

# Main function to evaluate a basic pokemon and return a score by calling criterion 1-5 and returns the total score with breakdown reasoning
func cpu_phase_bench_play() -> void:
	await main.settle_after_draw()   # ISSUE #346
	var bench_thresholds = {0: -999, 1: int(CpuWeights.g("bench.threshold_1", 100.0)), 2: int(CpuWeights.g("bench.threshold_2", 200.0)), 3: int(CpuWeights.g("bench.threshold_3", 350.0)), 4: int(CpuWeights.g("bench.threshold_4", 500.0))}

	# OLD ISSUE 373: respect the real Bench cap (Narrow Gym 4, Giant Stump 3, match rules) — it always allowed 5.
	while main.opponent_bench.size() < main.get_max_bench_size():
		var current_bench_count = main.opponent_bench.size()
		var score_threshold = bench_thresholds.get(current_bench_count, 9999)
		# OLD ISSUE 375 (think like a person): an Active that can't attack, with no Energy in hand to fix it, needs a
		# replacement attacker coming — bench a reasonable Basic rather than holding it (autotester: a stranded
		# Venusaur sat for 15 turns while a Bulbasaur stayed in hand at "340 < 350").
		if not _cpu_active_can_attack() and not main.opponent_hand.any(func(c): return c.metadata.get("supertype", "") == "Energy"):
			score_threshold = mini(score_threshold, int(CpuWeights.g("bench.stranded_threshold", 150.0)))
		# CPU v2: Professor Oak is about to throw the hand away - a Basic benched now is a Basic kept.
		if cpu_bench_before_wipe:
			score_threshold = mini(score_threshold, int(CpuWeights.g("bench.before_wipe", 60.0)))

		# Score all basic pokemon in hand using existing priority criteria
		var best_card: card_object = null
		var best_score: float = -999.0
		var scripted_bench: bool = main.tutorial.cpu_scripted()
		if scripted_bench:
			# A scripted tutorial turn benches exactly the Basics it names.
			best_card = main.tutorial.cpu_next_card("bench")
			if best_card == null:
				break
			best_score = 99999.0
		for card in main.opponent_hand:
			if scripted_bench:
				break
			if not main.is_basic_pokemon(card):
				continue
			var result = evaluate_opponents_start_setup_pokemon_choices(card, main.opponent_hand)
			var score = result.get("total_score", 0) + 2.0 * cpu_counter_bonus(card)   # OLD ISSUE 375: learned counters
			if score > best_score:
				best_score = score
				best_card = card

		# Stop if no basic pokemon in hand or best doesn't meet threshold
		if best_card == null:
			var has_any_basic = false
			for card in main.opponent_hand:
				if main.is_basic_pokemon(card):
					has_any_basic = true
					break
			if has_any_basic:
				print("CPU: Not benching a Pokémon — bench is at " + str(current_bench_count) + "/5, but every Basic in hand scored below the threshold (" + str(score_threshold) + ")")
			# else: no Basics in hand at all, nothing to say
			break
		# OLD ISSUE 375 branch replay: bench it anyway / hold it back.
		var _bench_go: bool = best_score > score_threshold
		var _bn_pick := CpuWeights.branch_point("bench", 2, 1 if _bench_go else 0, ["hold", best_card.metadata.get("name", "")])
		if (_bn_pick == 1) != _bench_go:
			_branch_note()
			if _bn_pick == 0:
				break
		elif best_score <= score_threshold:
			print("CPU: Not benching " + best_card.metadata["name"] + " (Score: " + str(int(best_score)) + ") — below the threshold (" + str(score_threshold) + ") needed to justify a " + str(current_bench_count) + "-Pokémon bench")
			break

		# ISSUE #284/#284: the sleeve's place in the fan, before the erase frees it.
		var bench_from: Dictionary = main.hand_card_rect(best_card, true)
		# Play the pokemon onto the bench
		main.opponent_hand.erase(best_card)
		main._fresh_from_hand(best_card)   # AUDIT 2026-11-24: a card from the hand arrives undamaged
		best_card.current_location = "bench"
		best_card.placed_on_field_this_turn = true
		main.opponent_bench.append(best_card)

		print("CPU played " + best_card.metadata["name"] + " to bench (Score: " + str(int(best_score)) + ", Threshold: " + str(score_threshold) + ")")

		# MATCH CRIES (2026-11-23): the card flies FIRST; as it lands the board redraws (its cry plays - cry_watch)
		# and the message opens with it. The message used to come before the flight, so the cry did too.
		var card_texture = main.get_card_texture(best_card)
		# ISSUE #20: land on the actual next bench slot
		var bench_loc = main.get_pokemon_screen_location(best_card)
		await main.animate_card_a_to_b(main.opponent_hand_container, main.opponent_bench_container,
			0.3, card_texture, bench_from.get("size", main.card_scales[11]),
			bench_loc.get("size", main.BENCH_CARD),
			bench_loc.get("position", main._ANIM_POS_SENTINEL), false,
			bench_from.get("position", main._ANIM_POS_SENTINEL))
		if main._should_bail(): return
		main.display_pokemon(true)
		main.refresh_hand_display(true)
		await main.show_message("Opponent placed " + best_card.metadata["name"].to_upper() + " on the bench!")
		if main._should_bail(): return

		# GYM2-119 Rocket's Minefield Gym — coin flip per benched Basic from hand; tails = 20 damage
		await main.trainer_effects.gym2_minefield_gym_trigger(best_card, true)
		if main._should_bail(): return

		# GYM2 Giovanni's Persian Call the Boss — search deck for a Giovanni trainer
		await main.powers_and_bodies.trigger_call_the_boss(best_card, true)
		if main._should_bail(): return
		# NEO2 [Engage]/[Increase] (Unown [E]/[I]): on-play triggers
		if "[Engage]" in str(best_card.metadata.get("abilities",[])):
			await main.powers_and_bodies.trigger_neo2_unown_engage(best_card, true)
			if main._should_bail(): return
		elif "[Increase]" in str(best_card.metadata.get("abilities",[])):
			await main.powers_and_bodies.trigger_neo2_unown_increase(best_card, true)
			if main._should_bail(): return
		# EX4-83 Team Magma Hideout: playing a non-Team-Magma Basic from hand adds 1 damage counter
		await main.trainer_effects.ex4_team_magma_hideout_trigger(best_card, true)
		if main._should_bail(): return
		# ISSUE #428: on-bench-from-hand triggers the PLAYER's path ran and the CPU's never did -
		# Legendary Ascent was "player-side only" because of this, not because of its own code
		# (it has a full CPU branch), and the same was true of Delta Switch, Hot Plate and [Vanish].
		var subs_428: Array = best_card.metadata.get("subtypes", [])
		if "Basic" in subs_428 or "Baby" in subs_428:
			main.powers_and_bodies.check_neo4_hot_plate(best_card, true)
		if best_card.has_ability("[Vanish]"):
			await main.powers_and_bodies.trigger_neo4_vanish(best_card, true)
			if main._should_bail(): return
		if best_card.has_ability("Legendary Ascent"):
			print("ISSUE #428 FIX ACTIVE: CPU Legendary Ascent for ", best_card.metadata.get("name", ""))
		await main.powers_and_bodies.trigger_ex6_legendary_ascent(best_card, true)
		if main._should_bail(): return
		await main.powers_and_bodies.trigger_ex11_delta_switch(best_card, true)
		if main._should_bail(): return
		# EX8 Dragon Boost (Rayquaza ex ex8-102): move any number of basic Energy to Rayquaza ex
		await main.powers_and_bodies.trigger_ex8_dragon_boost(best_card, true)
		if main._should_bail(): return
		# EX12 Support Navigation (Lapras ex12-8): on benching from hand, search deck for a Supporter → hand.
		if best_card.has_ability("Support Navigation"):
			await main.powers_and_bodies.trigger_ex12_support_navigation(best_card, true)
			if main._should_bail(): return
		# EX14 Crush Chance (Tauros ex14-12): on benching from hand, may discard a Stadium card in play.
		if best_card.has_ability("Crush Chance"):
			await main.powers_and_bodies.trigger_ex14_crush_chance(best_card, true)
			if main._should_bail(): return
		# EX15 Tropical Heal (Tropius δ ex15-23): on benching from hand, remove all Special Conditions and
		# Imprison/Shock-wave markers from your Pokémon.
		if best_card.has_ability("Tropical Heal"):
			await main.powers_and_bodies.trigger_ex15_tropical_heal(best_card, true)
			if main._should_bail(): return
		# NEO3 Howl (Entei neo3-6): may discard the top 5, attach Fire Energy among them; ends the turn (OLD ISSUE 374)
		if best_card.has_ability("Howl"):
			await main.powers_and_bodies.trigger_neo3_howl(best_card, true)
			if main._should_bail(): return
		# EX16 on-bench-from-hand powers: Cursed Eyes (Absol ex), Crimson/Yellow/Blue Ray (Star Eeveelutions).
		await main.powers_and_bodies.trigger_ex16_on_bench(best_card, true)
		if main._should_bail(): return
		# POP on-bench-from-hand powers: Time Reversal (Celebi ex), Purple Ray (Espeon Star), Dark Ray (Umbreon Star).
		await main.powers_and_bodies.trigger_pop_on_bench(best_card, true)
		if main._should_bail(): return

# R.5: Selects the best bench replacement and performs the retreat
func cpu_phase_evolution() -> void:
	if main.tutorial.cpu_scripted():
		return   # the scripted tutorial turns never evolve
	if main.turn_number <= 2:
		print("CPU: Not evolving — it's turn " + str(main.turn_number) + " (neither player may evolve on their first turn of the game)")
		return

	# Check Aerodactyl's Prehistoric Power
	if main.powers_and_bodies.is_prehistoric_power_active():
		print("CPU: Evolution blocked by Prehistoric Power")
		return

	var evolution_pass = 0
	while true:
		evolution_pass += 1
		# Build list of all valid (evo_card, target) pairs and score them
		var scored_pairs = []
		var evo_cards_in_hand = []
		for card in main.opponent_hand:
			if card.metadata.get("supertype", "") == "Pokémon" and card.metadata.get("evolvesFrom", "") != "":
				evo_cards_in_hand.append(card)
			var valid_targets = main.get_valid_evolution_targets(card, true)
			for target in valid_targets:
				var result = evaluate_evolution_pair(card, target)
				scored_pairs.append(result)

		if scored_pairs.is_empty():
			if evolution_pass == 1:
				if evo_cards_in_hand.is_empty():
					print("CPU: Not evolving — no evolution cards in hand")
				else:
					var names = []
					for c in evo_cards_in_hand:
						names.append(c.metadata.get("name", "?"))
					print("CPU: Not evolving — holding " + str(names) + " but no Pokémon in play is a valid target (wrong pre-evolution, or the target was placed/evolved this turn)")
			break

		# Sort by score descending and pick the best pair
		scored_pairs.sort_custom(func(a, b): return a["score"] > b["score"])
		# CPU v2 (user, 2026-11-14): a lock piece goes on LAST - Aerodactyl after the other evolutions, Dark Vileplume after
		# the Trainers worth playing, Muk after our own Powers. Deferred ones are played by the lock pass before the attack.
		if CpuWeights.on("rule.v2_locks") and not cpu_lock_pass:
			var deferred: Array = scored_pairs.filter(func(p): return cpu_should_defer_lock(p["evo_card"], scored_pairs))
			if not deferred.is_empty():
				for p in deferred:
					print("CPU v2: holding ", p["evo_card"].metadata.get("name", ""), " (", cpu_lock_kind(p["evo_card"]), ") until the rest of the turn is done")
				cpu_lock_deferred = true
				scored_pairs = scored_pairs.filter(func(p): return not deferred.has(p))
				if scored_pairs.is_empty():
					break
		var best = scored_pairs[0]
		# CPU v2: the -600 "gives up a sure KO" / -250 "pointless" penalties used to only reorder evolutions - every legal
		# one was still played. Below -200 the CPU now keeps the card.
		if CpuWeights.on("rule.v2_locks") and float(best["score"]) < -200.0:
			print("CPU v2: not evolving ", best["target"].metadata["name"], " into ", best["evo_card"].metadata["name"], " (", int(best["score"]), ") - ", best["reasons"].back())
			break

		print("CPU evolving " + best["target"].metadata["name"] + " into " + best["evo_card"].metadata["name"] + " (Score: " + str(int(best["score"])) + ")")
		if scored_pairs.size() > 1:
			for alt in scored_pairs.slice(1):
				print("  (passed on evolving " + alt["target"].metadata["name"] + " into " + alt["evo_card"].metadata["name"] + " this pass — lower score: " + str(int(alt["score"])) + ")")
		for reason in best["reasons"]:
			print("  - " + reason)

		# ISSUE #284/#284: measured before perform_evolution takes it out of the hand.
		var evo_from: Dictionary = main.hand_card_rect(best["evo_card"], true)
		# Set the globals that perform_evolution reads from
		main.evolution_card_awaiting_target = best["evo_card"]
		main.selected_card_for_action = best["target"]
		# ISSUE #406: the evolution's "when you play this" Powers (Sneak Attack, Reel In, Summon Minions...) wait until the
		# card has been announced and has landed - _after_evolution() runs below, after the flight and evolve effect.
		await main.perform_evolution(true, true)
		if main._should_bail(): return

		# MATCH CRIES (2026-11-23): the card flies FIRST; as it replaces the pre-form the board redraws (its cry plays -
		# cry_watch), the evolve sparkle starts and the message opens, all together. The message used to come before
		# the flight, so the cry did too.
		var evo_target_node = main.opponent_active_container if best["evo_card"].current_location == "active" else main.opponent_bench_container
		var evo_scale = main.card_scales[8] if best["evo_card"].current_location == "active" else main.card_scales[11]
		var evo_texture = main.get_card_texture(best["evo_card"])
		# ISSUE #20: land on the evolving Pokémon's actual slot at its real size
		var evo_loc = main.get_pokemon_screen_location(best["evo_card"])
		main.flight_land_style = "slam"   # MATCH FLAIR: dropped and slammed onto the Pokemon
		await main.animate_card_a_to_b(main.opponent_hand_container, evo_target_node, 0.3,
			evo_texture, evo_from.get("size", evo_scale),
			evo_loc.get("size", evo_scale),
			evo_loc.get("position", main._ANIM_POS_SENTINEL), false,
			evo_from.get("position", main._ANIM_POS_SENTINEL))
		if main._should_bail(): return

		main.display_pokemon(true)
		main.display_active_pokemon_energies(true)
		main.refresh_hand_display(true)
		
		# Fix 2: Invalidate CPU evaluation cache after evolution changes board
		invalidate_cpu_evaluation()

		await get_tree().process_frame
		if main._should_bail(): return

		main.play_evolution_effect(best["evo_card"])   # not awaited: the sparkle runs under the message
		await main.show_message("Opponent evolved " + best["target"].metadata["name"].to_upper() + " into " + best["evo_card"].metadata["name"].to_upper() + "!")
		if main._should_bail(): return

		# Clean up globals
		main.evolution_card_awaiting_target = null
		main.selected_card_for_action = null

		await main._after_evolution(best["evo_card"], best["target"], true)
		if main._should_bail(): return
		invalidate_cpu_evaluation()

# Re-entrancy guard for cpu_score_trainer_card. Some scorers (Item Finder, Lass, Sabrina's
# Psychic Control) score OTHER trainers in a hand/discard pile, and those piles can contain the
# card being scored — or another copy of it — which recurses forever and overflows the stack.
# A card already on the stack scores 0.0, and nesting is capped so different copies terminate too.
var _trainer_score_stack: Array = []
const TRAINER_SCORE_MAX_DEPTH := 2

# R.1: Determines if there is a reason for the active to consider retreating
func cpu_score_trainer_card(card: card_object) -> float:
	if _trainer_score_stack.has(card) or _trainer_score_stack.size() >= TRAINER_SCORE_MAX_DEPTH:
		return 0.0
	_trainer_score_stack.append(card)
	var nested_score = _cpu_score_trainer_card_inner(card)
	_trainer_score_stack.erase(card)
	return nested_score

func _cpu_score_trainer_card_inner(card: card_object) -> float:
	var card_id = card.uid.to_lower()

	# EX1+ one-Supporter-per-turn rule: if the CPU has already played a Supporter this turn, a
	# second one is unplayable — score it far below the play threshold so the CPU keeps evaluating
	# its OTHER trainers instead of locking onto an unplayable Supporter and stopping.
	if "Supporter" in card.metadata.get("subtypes", []) and main.trainer_effects.opponent_played_supporter_this_turn:
		return -100.0

	# OLD ISSUE 373: every draw card is scored on the cards it really gives versus what the hand loses.
	if CPU_DRAW_CARDS.has(card_id):
		return _cpu_score_draw_card(card)

	# OLD ISSUE 375 (user): cards that GRANT attacks (every Technical Machine, Memory Berry) are scored by trying them on —
	# the best damage the Active could do with the card attached vs now. Some TMs heal / disrupt instead; with no damage
	# gain they fall through to their own score below.
	if "Technical Machine" in card.metadata.get("subtypes", []) or card_id in ["ecard2-128", "ex14-80"]:
		var g := _cpu_score_attack_granting(card)
		if g > 0.0:
			return g

	match card_id:
		"base1-91": return 100.0 if main.opponent_deck.size() > 3 else -100.0 # Bill: always play (never into a deck-out)
		"base1-88": return _cpu_score_professor_oak(card)
		"base1-71": return _cpu_score_computer_search(card)
		"base1-72": return _cpu_score_devolution_spray()
		"base1-73": return _cpu_score_impostor_prof_oak()
		"base1-74": return _cpu_score_item_finder()
		"base1-75": return _cpu_score_lass()
		"base1-76": return _cpu_score_pokemon_breeder()
		"base1-77": return _cpu_score_pokemon_trader()
		"base1-78": return _cpu_score_scoop_family(false, false)  # OLD ISSUE 373: Scoop Up
		"base1-79": return _cpu_score_super_energy_removal()
		"base1-80": return _cpu_score_defender()
		"base1-81": return _cpu_score_energy_retrieval()
		"base1-82": return _cpu_score_full_heal()
		"base1-83": return _cpu_score_maintenance()
		"base1-84": return _cpu_score_pluspower()
		"base1-85": return _cpu_score_pokemon_center()
		"base1-86": return _cpu_score_pokemon_flute()  # AUDIT 2026-11-23: the bait half of Flute + Gust
		"base1-87": return 60.0 # Pokedex
		"base1-89": return _cpu_score_revive()
		"base1-90": return _cpu_score_super_potion()
		"base1-92": return _cpu_score_energy_removal()
		"base1-93": return _cpu_score_gust_of_wind()
		"base1-94": return _cpu_score_potion()
		"base1-95": return _cpu_score_switch()
		"base1-70": return _cpu_score_clefairy_doll()
		"base3-58": return _cpu_score_mr_fuji()
		"base3-59": return _cpu_score_energy_fetch(1, false)  # OLD ISSUE 373: Energy Search
		"base3-60": return _cpu_score_gambler()
		"base3-61": return _cpu_score_recycle()  # ISSUE #373: scored on the best card it could fetch
		"base3-62": return _cpu_score_fossil(card)  # OLD ISSUE 375: Mysterious Fossil — scored on its evolution, like the ex Fossils
		"base2-64": return _cpu_score_poke_ball()  # Poké Ball
		"base5-15", "base5-71": return _cpu_score_here_comes_team_rocket()  # OLD ISSUE 375
		"base5-16", "base5-72": return _cpu_score_rockets_sneak_attack()
		"base5-73": return _cpu_score_the_bosss_way()
		"base5-74": return _cpu_score_challenge()
		"base5-75": return _cpu_score_ko_10_coin(false)  # OLD ISSUE 375: Digger — only to finish a Pokémon on 10 HP
		"base5-76": return _cpu_score_imposter_oaks_revenge()
		"base5-77": return _cpu_score_nightly_garbage_run()
		"base5-78": return _cpu_score_goop_gas_attack()
		"base5-79": return _cpu_score_sleep_trainer()
		# ============================ GYM1 (GYM HEROES) CPU SCORING ============================
		"gym1-15", "gym1-98": return _cpu_score_gym1_brock()
		"gym1-16", "gym1-100": return _cpu_score_gym1_erika()
		"gym1-17", "gym1-101": return _cpu_score_gym1_lt_surge()
		"gym1-18", "gym1-102": return _cpu_score_gym1_misty()
		"gym1-19": return _cpu_score_gym1_rockets_trap()
		"gym1-97": return _cpu_score_gym1_blaines_quiz()
		"gym1-99": return _cpu_score_gym1_charity()
		"gym1-105": return _cpu_score_gym1_blaines_last_resort(card)
		"gym1-106": return _cpu_score_gym1_brocks_training_method()
		"gym1-109": return _cpu_score_gym1_erikas_maids()
		"gym1-110": return _cpu_score_gym1_erikas_perfume()
		"gym1-111": return _cpu_score_gym1_good_manners(card)
		"gym1-112": return _cpu_score_gym1_lt_surges_treaty()
		"gym1-113": return _cpu_score_gym1_minion()
		"gym1-114": return _cpu_score_gym1_mistys_wrath()
		"gym1-116": return _cpu_score_gym1_recall()
		"gym1-117": return _cpu_score_gym1_sabrinas_esp()
		"gym1-118": return _cpu_score_gym1_secret_mission()
		"gym1-119": return _cpu_score_gym1_tickling_machine()
		"gym1-121": return _cpu_score_gym1_blaines_gamble()
		"gym1-122": return _cpu_score_gym1_energy_flow()
		"gym1-123": return _cpu_score_gym1_mistys_duel()
		"gym1-125": return _cpu_score_gym1_sabrinas_gaze(card)
		"gym1-126": return _cpu_score_gym1_trash_exchange()
		# ============================ GYM1 (GYM HEROES) STADIUM SCORING ============================
		"gym1-103": return _cpu_score_gym1_no_removal_gym()
		"gym1-104": return _cpu_score_gym1_rockets_training_gym()
		"gym1-107": return _cpu_score_gym1_celadon_city_gym()
		"gym1-108": return _cpu_score_gym1_cerulean_city_gym()
		"gym1-115": return _cpu_score_gym1_pewter_city_gym()
		"gym1-120": return _cpu_score_gym1_vermilion_city_gym()
		"gym1-124": return _cpu_score_gym1_narrow_gym()
		# ============================ GYM2 (GYM CHALLENGE) CPU SCORING ============================
		"gym2-17", "gym2-100": return _cpu_score_gym2_blaine(card)
		"gym2-18", "gym2-104": return _cpu_score_gym2_giovanni()
		"gym2-19", "gym2-106": return _cpu_score_gym2_koga()
		"gym2-20", "gym2-110": return _cpu_score_gym2_sabrina()
		"gym2-101": return _cpu_score_gym2_brocks_protection()
		"gym2-103": return _cpu_score_gym2_erikas_kindness()
		"gym2-105": return _cpu_score_gym2_giovannis_last_resort()
		"gym2-107": return _cpu_score_bench_insurance(35.0)  # OLD ISSUE 375: Lt. Surge's Secret Plan — fully implemented now (#309)
		"gym2-108": return _cpu_score_gym2_mistys_wish()
		"gym2-111": return _cpu_score_gym2_blaines_quiz_2()
		"gym2-112": return _cpu_score_gym2_blaines_quiz_3()
		"gym2-115": return _cpu_score_gym2_koga_ninja_trick()
		"gym2-116": return _cpu_score_gym2_master_ball()
		"gym2-117": return _cpu_score_gym2_max_revive(card)
		"gym2-118": return _cpu_score_gym2_mistys_tears(card)
		"gym2-120": return _cpu_score_gym2_rockets_secret_experiment()
		"gym2-121": return _cpu_score_gym2_sabrinas_psychic_control()
		"gym2-124": return _cpu_score_gym2_fervor()
		"gym2-125": return _cpu_score_gym2_transparent_walls()
		"gym2-126": return _cpu_score_warp_point()  # ISSUE #493
		# ============================ GYM2 (GYM CHALLENGE) STADIUM SCORING ============================
		"gym2-102": return _cpu_score_gym2_chaos_gym()
		"gym2-109": return _cpu_score_gym2_resistance_gym()
		"gym2-113": return _cpu_score_gym2_cinnabar_city_gym()
		"gym2-114": return _cpu_score_gym2_fuchsia_city_gym()
		"gym2-119": return _cpu_score_gym2_rockets_minefield_gym()
		"gym2-122": return _cpu_score_gym2_saffron_city_gym()
		"gym2-123": return _cpu_score_gym2_viridian_city_gym()
		# ============================ NEO1 (NEO GENESIS) TRAINER SCORING ============================
		"neo1-83": return 40.0   # Arcade Game: coin flip game corner, decent
		"neo1-85": return _cpu_score_neo1_energy_charge()
		"neo1-86": return _cpu_score_neo1_focus_band()
		"neo1-87": return _cpu_score_neo1_mary()
		"neo1-88": return 60.0   # PokéGear: look at top 7 for trainers, good
		"neo1-89": return _cpu_score_neo1_super_energy_retrieval()
		"neo1-90": return 50.0   # Time Capsule: recover cards, moderate
		"neo1-91": return 60.0   # Bill's Teleporter: heads draw 4
		"neo1-92": return 30.0   # Card-Flip Game: draw 2 if correct
		"neo1-93": return _cpu_score_neo1_gold_berry()
		"neo1-94": return _cpu_score_neo1_miracle_berry()
		"neo1-95": return 55.0   # New Pokédex: see top 5, rearrange
		"neo1-96": return _cpu_score_neo1_professor_elm()
		"neo1-97": return _cpu_score_sprout_tower()  # ISSUE #493: Sprout Tower (was a flat 60)
		"neo1-98": return _cpu_score_scoop_family(true, true)  # OLD ISSUE 373: Super Scoop Up
		"neo1-99": return _cpu_score_neo1_berry()
		"neo1-100": return _cpu_score_neo1_double_gust()
		"neo1-101": return _cpu_score_neo1_moo_moo_milk()
		"neo1-102": return 40.0  # Pokemon March: bench search
		"neo1-103": return _cpu_score_neo1_super_rod()
		# neo1-84 Ecogym and neo1-97 Sprout Tower handled by stadiums (scored above)
		"neo1-84": return 50.0   # Ecogym stadium: protect non-colorless energy
		# ---- NEO2 (NEO DISCOVERY) TRAINER SCORING ----
		"neo2-72": return _cpu_score_neo2_fossil_egg()
		"neo2-73": return _cpu_score_neo2_hyper_devolution_spray()
		"neo2-74": return _cpu_score_neo2_ruin_wall()
		"neo2-75": return 40.0  # Energy Ark: 2 coin flips for basic energy
		# ---- ECARD1 (EXPEDITION) TRAINER SCORING ----
		"ecard1-137": return _cpu_score_maintenance() # Bill's Maintenance: shuffle-1/draw-3, same family as Maintenance
		"ecard1-138": return 55.0  # Copycat: value depends on opponent's hand size, moderate default
		"ecard1-139": return _cpu_score_poke_ball()  # Dual Ball
		"ecard1-140": return _cpu_score_energy_removal()  # Energy Removal 2
		"ecard1-141": return 45.0  # Energy Restore: coin-flip dependent basic energy recovery
		"ecard1-142": return 55.0  # Mary's Impulse: variable draw, decent default
		"ecard1-143": return _cpu_score_poke_ball()  # Master Ball
		"ecard1-144": return 35.0  # Multi Technical Machine 01: situational, one-turn attack swap
		"ecard1-145": return _cpu_score_pokemon_center()  # Pokemon Nurse
		"ecard1-146": return _cpu_score_gust_of_wind()  # Pokemon Reversal
		"ecard1-147": return 40.0  # Power Charge: coin-flip energy recycling
		"ecard1-148": return _cpu_score_evolution_search()  # OLD ISSUE 373: Professor Elm's Training Method searches an Evolution
		"ecard1-149": return _cpu_score_professor_oak(card)  # Professor Oak's Research
		"ecard1-150": return _cpu_score_strength_charm()  # AUDIT 2026-11-18 #121
		"ecard1-151": return _cpu_score_scoop_family(true, true)  # OLD ISSUE 373: Super Scoop Up
		"ecard1-152": return _cpu_score_warp_point()  # ISSUE #493: Warp Point - the player picks their new Active, so not a gust
		"ecard1-153": return _cpu_score_energy_fetch(1, false)  # OLD ISSUE 373: Energy Search
		"ecard1-154": return _cpu_score_full_heal()
		"ecard1-155": return _cpu_score_neo1_moo_moo_milk()  # Moo-Moo Milk
		"ecard1-156": return _cpu_score_potion()
		"ecard1-157": return _cpu_score_switch()
		# ---- ECARD2 (AQUAPOLIS) TRAINER SCORING ----
		"ecard2-119", "ecard2-121", "ecard2-122", "ecard2-124", "ecard2-127", "ecard2-129", "ecard2-132", "ecard2-140":
			return 30.0  # Type Cubes: situational, one-turn attack swap onto a type-matching Pokemon
		"ecard2-120": return _cpu_score_energy_switch()  # ISSUE #493: Energy Switch (was a flat 45)
		"ecard2-123": return 65.0  # Forest Guardian: card selection with deck reshuffle, solid value
		"ecard2-125": return 35.0  # Healing Berry: passive safety net, low upfront value
		"ecard2-126": return 60.0  # Juggler: draw power at the cost of energy, good if energy-flooded
		"ecard2-128": return 40.0  # Memory Berry: situational extra attack access
		"ecard2-130": return 70.0  # Pokemon Fan Club: free bench development, high value early
		"ecard2-131": return 50.0  # Pokemon Park (Stadium): passive bench-healing utility
		"ecard2-133": return 55.0  # Seer: conditional basic energy fetch
		"ecard2-134": return _cpu_score_energy_removal()  # Super Energy Removal 2: same family as Energy Removal
		"ecard2-135": return 35.0  # Time Shard: reactive, situational energy recovery
		"ecard2-136": return _cpu_score_town_volunteers()  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"ecard2-137": return 30.0  # Traveling Salesman: only useful with TM/Tool cards in deck
		"ecard2-118": return 55.0  # Apricorn Forest (Stadium): free bench development over time
		"ecard2-138": return 20.0  # Undersea Ruins (Stadium): situational, usually self-harming
		"ecard2-139": return 40.0  # Power Plant (Stadium): energy type flexibility
		"ecard2-141": return _cpu_score_weakness_guard()  # ISSUE #493 (was a flat 40)
		# ---- ECARD3 (SKYRIDGE) TRAINER SCORING ----
		"ecard3-119": return 45.0  # Ancient Ruins (Stadium): passive card-advantage safety net
		"ecard3-120": return 55.0  # Relic Hunter: search for Supporter/Stadium, good consistency tool
		"ecard3-121": return 40.0  # Apricorn Maker: only useful with Ball cards in deck
		"ecard3-123": return 50.0  # Desert Shaman: symmetric hand refresh, situational
		"ecard3-124": return _cpu_score_poke_ball()  # Fast Ball
		"ecard3-125": return 45.0  # Fisherman: energy recovery, useful mid-late game
		"ecard3-126": return _cpu_score_poke_ball()  # Friend Ball
		"ecard3-127": return _cpu_score_potion()  # Hyper Potion
		"ecard3-128": return 35.0  # Lure Ball: coin-flip dependent Evolution recovery
		"ecard3-132": return _cpu_score_stadium_generic(card) - 10.0  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"ecard3-137": return 40.0  # Mystery Zone (Stadium): situational Evolution-for-Energy trade
		"ecard3-138": return 55.0  # Oracle: deck manipulation, solid consistency
		"ecard3-140": return 50.0  # Underground Expedition: bottom-of-deck card advantage
		"ecard3-141": return 45.0  # Underground Lake (Stadium): free bench Pokemon if Omanyte/Kabuto in discard
		"ecard3-122": return 40.0  # Crystal Shard (Tool): type-override utility, discards itself after attacking
		"ecard3-139": return 35.0  # Star Piece (Tool): situational bench-evolve trigger
		"ecard3-129", "ecard3-130", "ecard3-131", "ecard3-133", "ecard3-134", "ecard3-135", "ecard3-136":
			return 30.0  # Miracle Sphere/Mystery Plate (Technical Machines): situational, energy-combo/prize-count gated
		# ---- EX1 (RUBY & SAPPHIRE) TRAINER SCORING ----
		"ex1-80": return _cpu_score_energy_removal()  # Energy Removal 2
		"ex1-81": return 40.0  # Energy Restore: modest energy recovery
		"ex1-82": return _cpu_score_energy_switch()  # ISSUE #493: Energy Switch
		"ex1-83": return _cpu_score_energy_fetch(3, true)  # OLD ISSUE 373: Lady Outing (Supporter)
		"ex1-84": return 40.0  # Lum Berry (Tool): passive Special Condition safety net
		"ex1-85": return 45.0  # Oran Berry (Tool): passive healing safety net
		"ex1-86": return _cpu_score_poke_ball()  # Poke Ball
		"ex1-87": return _cpu_score_reversal(true)   # OLD ISSUE 375: Pokémon Reversal — flip, then the PLAYER chooses
		"ex1-88": return 50.0  # PokeNav: guaranteed card selection from top 3
		"ex1-89": return 65.0  # Professor Birch (Supporter): strong hand refill, best early/when low on cards
		"ex1-90": return _cpu_score_energy_fetch(1, false)  # OLD ISSUE 373: Energy Search
		"ex1-91": return _cpu_score_potion()  # Potion
		"ex1-92": return _cpu_score_switch()  # Switch
		# ---- EX2 (SANDSTORM) TRAINER SCORING ----
		"ex2-86": return _cpu_score_full_heal()  # Double Full Heal: same value as Full Heal
		"ex2-87": return _cpu_score_lanettes_net_search()  # AUDIT 2026-11-18 #75: by need (was a flat 55)
		"ex2-88": return _cpu_score_ex2_rare_candy()  # Rare Candy: only if a valid evolution jump exists
		"ex2-89": return _cpu_score_ex2_wallys_training()  # Wally's Training (Supporter): only if Active can evolve
		"ex2-90", "ex2-91", "ex2-92", "ex13-91", "ex13-92", "ex13-93", "ex16-84", "ex16-85", "ex16-86":
			return _cpu_score_fossil(card)  # OLD ISSUE 373: Fossils — played to evolve, not as filler
		"ex4-79", "ex4-84", "pop2-9": return 30.0  # OLD ISSUE 373: Team Aqua/Magma/Multi Technical Machine 01 (were never scored)
		# ============================ EX3 (EX DRAGON) CPU SCORING =============================
		"ex3-82": return 35.0  # Balloon Berry (Tool): free-retreat safety net
		"ex3-83": return _cpu_score_buffer_piece()  # ISSUE #560: Buffer Piece (Tool): -20 damage for a turn cycle
		"ex3-84": return 40.0  # Energy Recycle System (Item): basic Energy recovery
		"ex3-87": return _cpu_score_scoop_family(true, false, func(p): return not main.is_ex_pokemon(p))  # OLD ISSUE 373: Mr. Briney's Compassion
		"ex3-88": return 60.0  # TV Reporter (Supporter): net +2 cards
		# ── EX4 (Team Magma vs Team Aqua) ──
		"ex4-69": return 55.0  # Team Aqua Schemer (Supporter): discard 1 Pokemon, draw 3-4
		"ex4-70": return 55.0  # Team Magma Schemer (Supporter): discard 1 Pokemon, draw 3-4
		# AUDIT 2026-11-18 #83-#91: the ex4 Team trainers are scored by what they can actually find (were flat 40-55).
		"ex4-71": return _cpu_score_ex4_team_bench("Team Aqua", main.opponent_deck)   # Archie
		"ex4-72": return _cpu_score_ex4_basic_search(false, "")                         # Dual Ball
		"ex4-73": return _cpu_score_ex4_team_bench("Team Magma", main.opponent_hand + main.opponent_discard_pile)   # Maxie
		"ex4-74": return _cpu_score_strength_charm()      # AUDIT 2026-11-18 #121
		"ex4-75": return _cpu_score_ex4_basic_search(true, "Team Aqua")    # Team Aqua Ball
		"ex4-76": return _cpu_score_ex4_belt("Team Aqua")                  # Team Aqua Belt
		"ex4-77": return _cpu_score_ex4_conspirator("Team Aqua")           # Team Aqua Conspirator
		"ex4-80": return _cpu_score_ex4_basic_search(true, "Team Magma")   # Team Magma Ball
		"ex4-81": return _cpu_score_ex4_belt("Team Magma")                 # Team Magma Belt
		"ex4-82": return _cpu_score_ex4_conspirator("Team Magma")          # Team Magma Conspirator
		"ex4-85": return _cpu_score_warp_point()  # ISSUE #493: Warp Point (was a flat 40)
		# ── EX8 (EX Deoxys) ──
		"ex8-84": return _cpu_score_balloon_berry()   # AUDIT 2026-11-18 #170 (was a flat 35)
		"ex8-85": return _cpu_score_crystal_shard()  # AUDIT 2026-11-18 #117: same card as ex14-76 (was a flat 30)
		"ex8-86": return _cpu_score_ex8_energy_charge()   # AUDIT 2026-11-18 #118 (was a flat 30)
		"ex8-87": return _cpu_score_energy_fetch(3, true)  # OLD ISSUE 373: Lady Outing (Supporter)
		"ex8-88": return _cpu_score_ex8_master_ball()     # AUDIT 2026-11-18 #119 (was a flat 55)
		"ex8-90": return 55.0  # Professor Cozmo's Discovery (Supporter): draw 2-3
		"ex8-92": return _cpu_score_strength_charm()      # AUDIT 2026-11-18 #121 (was a flat 35)
		# ── EX9 (EX Emerald) — mostly ex1/ex2 reprints, mirror those scores ──
		"ex9-76": return _cpu_score_full_heal()          # Double Full Heal
		"ex9-77": return _cpu_score_lanettes_net_search()   # AUDIT 2026-11-18 #75
		"ex9-78": return 30.0                            # Lum Berry (Tool): between-turn status cure
		"ex9-79": return _cpu_score_energy_fetch(2, true)  # OLD ISSUE 373: Mr. Stone's Project (Supporter)
		"ex9-80": return 30.0                            # Oran Berry (Tool): between-turn heal 20
		"ex9-81": return 50.0                            # PokéNav
		"ex9-82": return 65.0                            # Professor Birch (Supporter)
		"ex9-83": return _cpu_score_ex2_rare_candy()     # Rare Candy
		"ex9-84": return 50.0                            # Scott (Supporter): fetch Supporters/Stadiums
		"ex9-85": return _cpu_score_ex2_wallys_training() # Wally's Training (Supporter)
		# ex9-75 Battle Frontier (Stadium) uses the generic stadium-play heuristic.
		# ── EX10 (EX Unseen Forces) ──
		"ex10-81": return 40.0                           # Energy Recycle System: recover basic Energy
		"ex10-82": return _cpu_score_energy_removal()    # Energy Removal 2
		"ex10-84": return _cpu_score_energy_switch()        # ISSUE #493: Energy Switch
		"ex10-86": return 60.0                           # Mary's Request (Supporter): draw
		"ex10-87": return 45.0                           # Poké Ball
		"ex10-88": return _cpu_score_reversal(false)   # OLD ISSUE 375: Pokémon Reversal — flip, then WE choose (was a flat 40: always played)
		"ex10-89": return _cpu_score_evolution_search()  # OLD ISSUE 373: Professor Elm's Training Method (Supporter)
		"ex10-93": return _cpu_score_warp_point()           # ISSUE #493: Warp Point
		"ex10-94": return _cpu_score_energy_fetch(1, false)  # OLD ISSUE 373: Energy Search
		"ex10-95": return _cpu_score_potion()            # Potion
		# ex10 Pokémon Tools (Curse Powder/Energy Root/Fluffy Berry/Protective Orb/Sitrus Berry/Solid Rage)
		"ex10-80": return 30.0                           # Curse Powder (Tool)
		"ex10-83": return _cpu_score_energy_root()  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"ex10-85": return 30.0                           # Fluffy Berry (Tool): free retreat
		"ex10-90": return 30.0                           # Protective Orb (Tool): no Weakness
		"ex10-91": return 35.0                           # Sitrus Berry (Tool): between-turn heal 30
		"ex10-92": return 35.0                           # Solid Rage (Tool): +20 damage while ahead on prizes
		# ── EX13 (EX Holon Phantoms) ──
		"ex13-85": return 55.0                           # Holon Adventurer (Supporter): discard 1, draw 3-4
		"ex13-86": return 40.0                           # Holon Fossil (Item): coin-flip fossil Pokemon to Bench
		"ex13-88": return _cpu_score_energy_fetch(2, true)  # OLD ISSUE 373: Mr. Stone's Project (Supporter)
		"ex13-89": return 55.0                           # Professor Cozmo's Discovery (Supporter): draw 2-3
		"ex13-90": return _cpu_score_ex2_rare_candy()    # Rare Candy
		# Holon Lake (ex13-87 Stadium) uses the generic stadium-play heuristic.
		# ── EX15 (EX Dragon Frontiers) ──
		"ex15-72": return _cpu_score_buffer_piece()  # ISSUE #560: Buffer Piece (Tool): -20 damage for a turn cycle
		"ex15-73": return 40.0  # Copycat (Supporter): draw up to opponent's hand size
		"ex15-75": return 50.0  # Holon Mentor (Supporter): fetch up to 3 Basics
		"ex15-76": return 35.0  # Island Hermit (Supporter): draw 2 (reveal up to 2 Prizes)
		"ex15-77": return _cpu_score_energy_fetch(2, true)  # OLD ISSUE 373: Mr. Stone's Project (Supporter)
		"ex15-78": return 30.0  # Old Rod (Item): coin-flip discard recovery
		"ex15-79": return _cpu_score_evolution_search()  # OLD ISSUE 373: Professor Elm's Training Method (Supporter)
		"ex15-80": return 55.0  # Professor Oak's Research (Supporter): shuffle hand, draw 5
		"ex15-81": return _cpu_score_strength_charm()     # AUDIT 2026-11-18 #121
		"ex15-82": return 60.0  # TV Reporter (Supporter): net +2 cards
		"ex15-83": return _cpu_score_switch()  # Switch (Item)
		# Holon Legacy (ex15-74 Stadium) uses the generic stadium-play heuristic.
		# ── EX16 (EX Power Keepers) — final set, all reprints ──
		"ex16-73": return 40.0                           # Energy Recycle System: recover basic Energy
		"ex16-74": return _cpu_score_energy_removal()    # Energy Removal 2
		"ex16-75": return _cpu_score_energy_switch()        # ISSUE #493: Energy Switch
		"ex16-77": return 45.0                           # Great Ball: fetch a Basic to the Bench
		"ex16-78": return 50.0                           # Master Ball: dig 7 for a Pokemon
		"ex16-80": return 55.0                           # Professor Birch (Supporter): draw to 6
		"ex16-81": return 45.0                           # Scott (Supporter): fetch up to 3 Supporters/Stadiums
		"ex16-83": return 55.0                           # Steven's Advice (Supporter): draw up to opp Pokemon count
		# Battle Frontier / Drake's / Glacia's / Phoebe's / Sidney's Stadiums use the generic stadium heuristic.
		# ── POP SERIES (pop1–pop5) — all reprints; Stadiums use the generic stadium heuristic ──
		"pop2-8": return _cpu_score_scoop_family(true, false, func(p): return not main.is_ex_pokemon(p))  # OLD ISSUE 373: Mr. Briney's Compassion
		"pop2-11": return 60.0                           # TV Reporter (Supporter): net +2 cards
		"pop4-9": return 70.0                            # Pokémon Fan Club: free bench development
		"pop5-6": return _cpu_score_maintenance()        # Bill's Maintenance: shuffle-1/draw-3
		"pop5-7": return _cpu_score_ex2_rare_candy()     # Rare Candy: only if a valid evolution jump exists
		# ── BASE SET PROMOS (basep) — Stadiums use the generic stadium heuristic ──
		"basep-16": return _cpu_score_turn_ender(false)  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"basep-40": return _cpu_score_pokemon_center()  # Pokémon Center: same effect as base1-85
		# ── NEO3 (NEO REVELATION) ──
		"neo3-60": return 35.0  # Balloon Berry (Tool): free-retreat safety net
		"neo3-62": return _cpu_score_neo3_pokemon_breeder_fields()  # only worth it if something can actually evolve
		"neo3-64": return 30.0  # Old Rod: coin-flip discard recovery
		# Healing Field / Rocket's Hideout (Stadiums) use the generic stadium heuristic.
		# ── NEO4 (NEO DESTINY) ──
		"neo4-93": return 30.0  # EXP.ALL (Tool): passive energy-save-on-KO safety net
		"neo4-94": return _cpu_score_neo4_impostor_oaks_invention()  # prize-count disruption, situational
		"neo4-96": return _cpu_score_turn_ender(true)  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"neo4-97": return 30.0  # Counterattack Claws (Tool): coin-flip retaliation, one-shot
		"neo4-98": return 45.0  # Energy Amplifier: coin-flip up to 3 basic Energy to hand
		"neo4-101": return _cpu_score_magnifier()  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"neo4-102": return _cpu_score_personality_test()  # OLD ISSUE 375
		"neo4-103": return _cpu_score_neo4_team_rockets_evil_deeds()  # hand disruption
		"neo4-104": return _cpu_score_neo4_heal_powder()  # coin-flip full cure + heal
		"neo4-105": return _cpu_score_neo4_mail_from_bill()  # only playable with < 5 cards in hand
		# Broken Ground Gym / Radio Tower / Energy Stadium / Lucky Stadium (Stadiums) use the generic heuristic.
		# ── NEO GENESIS PROMOS (np) ──
		"np-26": return _cpu_score_np_tropical_wind()  # coin-flip: heals both Actives OR sleeps both — risky
		"np-27", "np-36": return _cpu_score_np_tropical_tidal_wave()  # coin-flip Trainer wipe, favors whichever side has more in play
		# Championship Arena (Stadium) uses the generic stadium heuristic.
		# ── EX5 (EX HIDDEN LEGENDS) ──
		# AUDIT 2026-11-18 #94-#96: only when its attack does something on this board and the Active may hold it.
		"ex5-84": return _cpu_score_ex5_atm("ice generator")     # Ancient Technical Machine [Ice]
		"ex5-85": return _cpu_score_ex5_atm("stone generator")   # Ancient Technical Machine [Rock]
		"ex5-86": return _cpu_score_ex5_atm("steel generator")   # Ancient Technical Machine [Steel]
		"ex5-90": return _cpu_score_life_herb()  # Life Herb: coin-flip full cure + heal 60 (excludes ex)
		"ex5-92": return 55.0  # Steven's Advice (Supporter): draw = opponent's Pokemon in play
		# Ancient Tomb / Desert Ruins / Island Cave / Magnetic Storm (Stadiums) use the generic heuristic.
		# ── EX6 (EX FIRERED & LEAFGREEN) ──
		"ex6-87": return _cpu_score_maintenance()  # Bill's Maintenance: shuffle-1/draw-3
		"ex6-88": return 55.0  # Celio's Network (Supporter): guaranteed Basic/Evolution search
		"ex6-89": return _cpu_score_energy_removal()  # Energy Removal 2
		"ex6-90": return _cpu_score_energy_switch()  # ISSUE #493: Energy Switch
		"ex6-91": return 30.0  # EXP.ALL (Tool)
		"ex6-92": return 45.0  # Great Ball
		"ex6-93": return _cpu_score_life_herb()  # Life Herb
		"ex6-95": return _cpu_score_poke_ball()  # Poké Ball
		"ex6-96": return 20.0  # PokéDex HANDY909: deck reorder, no card advantage
		"ex6-97": return _cpu_score_gust_of_wind()  # ISSUE #493: Pokémon Reversal - same card as ecard1-146 (was a flat 40)
		"ex6-98": return 55.0  # Prof. Oak's Research (Supporter): shuffle hand, draw 5
		"ex6-99": return _cpu_score_scoop_family(true, true)  # OLD ISSUE 373: Super Scoop Up
		"ex6-100": return 45.0  # VS Seeker: recover a used Supporter
		"ex6-101": return _cpu_score_potion()  # Potion
		"ex6-102": return _cpu_score_switch()  # Switch
		# Mt. Moon (Stadium) uses the generic heuristic.
		# ── EX7 (EX TEAM ROCKET RETURNS) ──
		"ex7-83": return 40.0  # Copycat (Supporter): draw = opponent's hand size
		"ex7-84": return 50.0  # Pokémon Retriever (Rocket's Secret Machine): flexible discard-pile recovery
		"ex7-85": return _cpu_score_ex7_pow_hand_extension()  # only usable while ahead on Prizes
		"ex7-86": return 35.0  # Rocket's Admin. (Supporter): both players redraw to their Prize count
		"ex7-88": return 45.0  # Rocket's Mission (Supporter): discard 1, draw 3-4
		"ex7-89": return 40.0  # Rocket's Poké Ball: guaranteed Dark-named search
		"ex7-91": return _cpu_score_surprise_time_machine()  # OLD ISSUE 375
		"ex7-92":   # OLD ISSUE 375: Swoop! Teleporter — the deck Basic that fits the board better than one in play
			var sw := cpu_best_swoop()
			return 35.0 + float(sw["value"]) * 0.4 if float(sw["value"]) >= 25.0 else -100.0
		"ex7-93": return _cpu_score_ko_10_coin(true)  # OLD ISSUE 375: Venture Bomb — only to finish a Pokémon on 10 HP
		"ex7-111": return _cpu_score_here_comes_team_rocket()  # OLD ISSUE 375
		# Rocket's Hideout / Rocket's Tricky Gym (Stadiums) use the generic heuristic.
		# ── EX11 (EX DELTA SPECIES) ──
		"ex11-89": return 45.0  # Dual Ball: 2-coin Basic search
		"ex11-90": return 45.0  # Great Ball
		"ex11-91": return _cpu_score_holon_farmer()  # OLD ISSUE 375
		"ex11-92": return 40.0  # Holon Lass (Supporter): discard-cost Energy dig scaled by total Prizes left
		"ex11-93": return 50.0  # Holon Mentor (Supporter): discard-cost, up to 3 low-HP Basics to hand
		"ex11-95": return 35.0  # Holon Researcher (Supporter): discard-cost, 1 Metal Energy or δ Basic to hand
		"ex11-97": return _cpu_score_ex11_holon_scientist()  # discard-cost, draw up to opponent's hand size
		"ex11-98": return 40.0  # Holon Transceiver: fetch a Holon Supporter from deck or discard
		"ex11-99": return 55.0  # Master Ball: dig 7 for any Basic/Evolution, guaranteed
		"ex11-100": return _cpu_score_scoop_family(true, true)  # OLD ISSUE 373: Super Scoop Up
		"ex11-101": return _cpu_score_potion()  # Potion
		"ex11-102": return _cpu_score_switch()  # Switch
		# Holon Research Tower / Holon Ruins (Stadiums) use the generic heuristic.
		# ── EX12 (EX LEGEND MAKER) ──
		"ex12-73": return 55.0  # Fieldworker (Supporter): draw 3 (opponent may draw 1)
		"ex12-78", "ex12-79", "ex12-80": return _cpu_score_fossil(card)  # OLD ISSUE 373: Fossils
		# Cursed Stone / Full Flame / Giant Stump / Power Tree / Strange Cave (Stadiums) use the generic heuristic.
		# ── EX14 (EX CRYSTAL GUARDIANS) ──
		"ex14-71": return _cpu_score_maintenance()  # Bill's Maintenance
		"ex14-72": return 55.0  # Castaway (Supporter): Supporter + Tool + basic Energy in one
		"ex14-73": return 55.0  # Celio's Network (Supporter)
		"ex14-74": return _cpu_score_ex14_cessation_crystal()  # global Power/Body lock — good if opponent leans on abilities
		"ex14-76": return _cpu_score_crystal_shard()  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"ex14-77": return _cpu_score_full_heal()  # Double Full Heal
		"ex14-78": return 45.0  # Dual Ball
		"ex14-80": return 25.0  # Memory Berry (Tool): borrow a lower-stage attack, niche
		"ex14-81": return _cpu_score_mysterious_shard()  # OLD ISSUE 375: situational (was a flat score below the play threshold = never played)
		"ex14-82": return _cpu_score_poke_ball()  # Poké Ball
		"ex14-83": return 50.0  # PokéNav
		"ex14-84": return _cpu_score_warp_point()  # ISSUE #493: Warp Point
		"ex14-85": return _cpu_score_ex14_windstorm()  # discard opponent's Tools/Stadiums, situational
		"ex14-86": return _cpu_score_energy_fetch(1, false)  # OLD ISSUE 373: Energy Search
		"ex14-87": return _cpu_score_potion()  # Potion
		# Crystal Beach / Holon Circle (Stadiums) use the generic heuristic.
		# pop1 has no Trainer cards. pop3's only Trainers are High/Low Pressure System
		# (Stadiums), which use the generic stadium heuristic — nothing to add for either.
	# OLD ISSUE 375: the "generic stadium heuristic" the comments above refer to never existed — every unscored Stadium
	# got 0, under the play threshold, so the CPU never played one (autotester CPU-usage report).
	if main.trainer_effects.is_stadium_trainer(card):
		return _cpu_score_stadium_generic(card)
	return 0.0


# OLD ISSUE 375: Stadium value the way a person judges it — never replace your own, knocking out the opponent's is worth
# something by itself, and the card's own effect decides the rest (who it helps more on THIS board).
func _cpu_score_stadium_generic(card: card_object) -> float:
	if main.current_stadium_card != null and main.current_stadium_owner_is_opponent:
		return -50.0
	var s := 32.0
	if main.current_stadium_card != null:
		s += 13.0   # removes the player's Stadium
	var mine: Array = main.card_ops.get_all_pokemon_in_play(true)
	var theirs: Array = main.card_ops.get_all_pokemon_in_play(false)
	var has_power := func(p): return p.metadata.get("abilities", []).any(func(a): return a.get("type", "") in ["Poké-Power", "Pokémon Power", "Poke-Power"])
	match card.uid.to_lower():
		"ex12-77":   # Strange Cave: bench a fossil Pokémon from hand
			var fossils := ["Omanyte", "Kabuto", "Aerodactyl", "Aerodactyl ex", "Lileep", "Anorith"]
			if main.opponent_hand.any(func(c): return c.metadata.get("name", "") in fossils):
				return 65.0
			return s - 20.0
		"ex12-75":   # Giant Stump: bench cap 3, excess discarded (CPU's first)
			var loss_mine: int = max(0, main.opponent_bench.size() - 3)
			var loss_theirs: int = max(0, main.player_bench.size() - 3)
			return s + 20.0 * (loss_theirs - loss_mine) - (0.0 if loss_theirs > 0 else 8.0)
		"ex11-96":   # Holon Ruins: δ holders may draw-then-discard once a turn
			var d_mine := mine.filter(func(p): return "δ" in p.metadata.get("name", "") or p.metadata.get("delta", false)).size()
			var d_theirs := theirs.filter(func(p): return "δ" in p.metadata.get("name", "") or p.metadata.get("delta", false)).size()
			return s + (18.0 if d_mine > 0 else -15.0) - (12.0 if d_theirs > 0 else 0.0)
		"ex12-72":   # Cursed Stone: 1 counter between turns on every Poké-Power Pokémon
			return s + 12.0 * (theirs.filter(has_power).size() - mine.filter(has_power).size())
		"ex6-94":    # Mt. Moon: Pokémon under 70 max HP can't use Poké-Powers
			var small := func(p): return p.get_max_hp() < 70 and has_power.call(p)
			return s + 15.0 * (theirs.filter(small).size() - mine.filter(small).size())
		"ex8-91":    # AUDIT 2026-11-18 #120 Space Center: ignore Basic (non-ex, non-owner) Poké-Bodies
			var sc_body := func(p): return main.is_basic_pokemon(p) and not main.is_ex_pokemon(p) and not ("'s " in p.metadata.get("name", "")) \
				and p.metadata.get("abilities", []).any(func(a): return a.get("type", "") == "Poké-Body")
			return s + 12.0 * (theirs.filter(sc_body).size() - mine.filter(sc_body).size())
		"ex8-89":    # AUDIT 2026-11-18 #120 Meteor Falls: Active Evolved non-ex may use its pre-evolutions' attacks
			var mf_ev := func(p): return not p.attached_pre_evolutions.is_empty() and not main.is_ex_pokemon(p)
			return s + 10.0 * (mine.filter(mf_ev).size() - theirs.filter(mf_ev).size())
		"ex7-90":    # Rocket's Tricky Gym: Dark / Rocket's Pokémon may use its attacks
			var rk := func(p): return "Dark" in p.metadata.get("name", "") or "Rocket's" in p.metadata.get("name", "")
			return s + 12.0 * (mine.filter(rk).size() - theirs.filter(rk).size())
		"neo4-92":   # Broken Ground Gym: Basics / Babies pay 1 more to retreat
			var bb := func(p): return main.is_basic_pokemon(p)
			return s + 8.0 * (theirs.filter(bb).size() - mine.filter(bb).size())
		"neo3-61":   # Healing Field: either player may flip to heal their Active
			var a = main.opponent_active_pokemon
			return s + (10.0 if a != null and a.get_damage_counters() >= 2 else 0.0)
	return s


# OLD ISSUE 375: Pokémon Personality Test — the opponent has to guess Light / Dark / neither for an Evolution card; a wrong
# guess draws the CPU 3. Good odds whenever there is an Evolution card in hand and cards left to draw.
func _cpu_score_personality_test() -> float:
	var has_evo: bool = main.opponent_hand.any(func(c): return c.metadata.get("supertype", "") == "Pokémon" and not main.is_basic_pokemon(c))
	if not has_evo or main.opponent_deck.size() < 4:
		return -100.0
	return 45.0 if main.opponent_hand.size() <= 6 else 30.0


# OLD ISSUE 375: Holon Farmer — discard 1, put up to 3 basic Energy + 3 Pokémon from the discard pile back into the deck.
# Worth a Supporter when there is real material to recycle, more so as the deck runs low.
func _cpu_score_holon_farmer() -> float:
	if main.opponent_hand.size() < 2:
		return -100.0
	var e := 0
	var pk := 0
	for c in main.opponent_discard_pile:
		if c.metadata.get("supertype", "") == "Energy" and "Basic" in c.metadata.get("subtypes", []): e += 1
		elif c.metadata.get("supertype", "") == "Pokémon": pk += 1
	var n: int = min(e, 3) + min(pk, 3)
	if n < 2:
		return -100.0
	return 10.0 + n * 7.0 + (15.0 if main.opponent_deck.size() < 15 else 0.0)


# OLD ISSUE 375: Digger (coin war of 10 damage) / Venture Bomb (heads 1 counter on theirs, tails 1 on ours) — a person plays
# these to finish off a Pokémon on 10 HP, and not when our own Active / Pokémon could be the one finished instead.
func _cpu_score_ko_10_coin(any_target: bool) -> float:
	var targets: Array = main.card_ops.get_all_pokemon_in_play(false) if any_target else [main.player_active_pokemon]
	var finishing: bool = targets.any(func(p): return p != null and p.current_hp <= 10)
	var own: Array = main.card_ops.get_all_pokemon_in_play(true) if any_target else [main.opponent_active_pokemon]
	var risky: bool = own.any(func(p): return p != null and p.current_hp <= 10)
	if finishing and not risky:
		return 45.0
	return 15.0


# RARE CANDY (ex2-88): valuable only when the CPU has a Basic in play with a matching evolution in hand.
func _cpu_score_ex2_rare_candy() -> float:
	# OLD ISSUE 375: Rare Candy skips a stage — it needs a STAGE 2 in hand whose line starts at a Basic in play (the same
	# test Pokémon Breeder uses). It checked for a card that evolves DIRECTLY from the Basic (a Stage 1), so the CPU
	# played it when it was useless and held it when it mattered (autotester CPU-usage report: used 9% of chances).
	return _cpu_score_pokemon_breeder() - 25.0

# WALLY'S TRAINING (ex2-89): only useful if the Active can be evolved by a card in the deck.
func _cpu_score_ex2_wallys_training() -> float:
	var active = main.opponent_active_pokemon
	if active == null or not (active in main.get_pokemon_that_may_evolve_now(true)):   # AUDIT 2026-11-18 #76
		return -100.0
	for c in main.opponent_deck:
		if c.metadata.get("supertype","") == "Pokémon" and main.can_evolve_from(c, active):
			return 55.0
	return -100.0

func _cpu_score_neo3_pokemon_breeder_fields() -> float:
	# Only worth it if at least one non-Baby Pokemon in play can actually evolve further.
	var candidates: Array = []
	if main.opponent_active_pokemon != null: candidates.append(main.opponent_active_pokemon)
	candidates.append_array(main.opponent_bench)
	for p in candidates:
		if "Baby" in p.metadata.get("subtypes", []): continue
		for c in main.opponent_deck:
			if c.metadata.get("supertype","") == "Pokémon" and main.can_evolve_from(c, p):
				return 50.0
	return -100.0

func _cpu_score_neo4_impostor_oaks_invention() -> float:
	# Disrupts the opponent's Prize count — most valuable when the CPU is ahead and wants to
	# lock in that lead, or when the opponent is close to winning off their current Prizes.
	if main.player_prize_cards.size() <= 2: return 60.0
	return 20.0

func _cpu_score_neo4_team_rockets_evil_deeds() -> float:
	if main.player_hand.is_empty(): return -100.0
	return 40.0  # hand disruption; opponent may draw up to 2 back, so only moderate value

func _cpu_score_neo4_heal_powder() -> float:
	var active = main.opponent_active_pokemon
	if active == null: return 0.0
	if active.special_condition != "" or active.get_damage_counters() > 0: return 45.0
	return 0.0

func _cpu_score_neo4_mail_from_bill() -> float:
	if main.opponent_hand.size() >= 5: return -100.0  # unplayable
	if main.opponent_hand.size() >= 4: return 0.0  # no benefit, draws to the same count
	return 35.0

func _cpu_score_np_tropical_wind() -> float:
	# Coin-gated: heads heals both Actives (good if the CPU's Active is more damaged), tails puts
	# both Actives to sleep (a wash defensively, bad if the CPU wants to attack this turn).
	var own = main.opponent_active_pokemon
	if own == null: return 0.0
	if own.get_damage_counters() > 0: return 35.0
	return 5.0

func _cpu_score_np_tropical_tidal_wave() -> float:
	# Coin-gated: heads wipes the OPPONENT's Trainers in play, tails wipes the CPU's own
	# (excluding Supporters) — only worth it if the opponent actually has Trainer cards in play.
	var opp_trainer_count = 0
	for p in ([main.player_active_pokemon] if main.player_active_pokemon != null else []) + main.player_bench:
		for c in p.attached_cards:
			if c.metadata.get("supertype","") == "Trainer": opp_trainer_count += 1
	if main.current_stadium_card != null: opp_trainer_count += 1
	if opp_trainer_count == 0: return -50.0
	return 30.0

func _cpu_score_life_herb() -> float:
	# Coin-gated: cure Special Conditions + heal up to 60, but can't target Pokemon-ex.
	var candidates: Array = []
	if main.opponent_active_pokemon != null and not main.is_ex_pokemon(main.opponent_active_pokemon):
		candidates.append(main.opponent_active_pokemon)
	for p in main.opponent_bench:
		if not main.is_ex_pokemon(p): candidates.append(p)
	for p in candidates:
		if p.special_condition != "" or p.get_damage_counters() > 0: return 45.0
	return 0.0


func _cpu_score_ex7_pow_hand_extension() -> float:
	if main.opponent_prize_cards.size() <= main.player_prize_cards.size(): return -100.0  # unplayable
	return 35.0

func _cpu_score_ex11_holon_scientist() -> float:
	if main.opponent_hand.size() >= main.player_hand.size(): return 5.0  # discard-cost with no draw benefit
	return 20.0 + float(main.player_hand.size() - main.opponent_hand.size()) * 10.0

func _cpu_score_ex14_cessation_crystal() -> float:
	# Locks out Poke-Powers/Poke-Bodies for BOTH players — good when the opponent leans on
	# abilities more than the CPU does, bad the other way around.
	var opp_has_ability = main.player_active_pokemon != null and not main.player_active_pokemon.metadata.get("abilities", []).is_empty()
	var own_has_ability = main.opponent_active_pokemon != null and not main.opponent_active_pokemon.metadata.get("abilities", []).is_empty()
	if opp_has_ability and not own_has_ability: return 50.0
	if own_has_ability and not opp_has_ability: return -50.0
	return 10.0

func _cpu_score_ex14_windstorm() -> float:
	# OLD ISSUE 375: only the PLAYER's Tools / Stadium are targets (it counted the CPU's own Stadium too), and one good target
	# is worth the card (20 per target sat under the play threshold, so it was never played for a single target).
	var count = 0
	for p in ([main.player_active_pokemon] if main.player_active_pokemon != null else []) + main.player_bench:
		for c in p.attached_cards:
			if "Pokémon Tool" in c.metadata.get("subtypes", []): count += 1   # AUDIT 2026-11-24: the subtype is "Pokémon Tool" - "Tool" never matched, so Windstorm only ever saw the Stadium
	if main.current_stadium_card != null and not main.current_stadium_owner_is_opponent: count += 1
	if count == 0: return -100.0
	return 35.0 if count == 1 else 50.0

func _cpu_score_neo1_energy_charge() -> float:
	var energy_in_discard = 0
	for c in main.opponent_discard_pile:
		if c.metadata.get("supertype","") == "Energy":
			energy_in_discard += 1
	return 40.0 if energy_in_discard >= 2 else 10.0

func _cpu_score_neo1_focus_band() -> float:
	var active = main.opponent_active_pokemon
	if active == null: return -50.0
	# Only attach if active doesn't already have a tool
	for ac in active.attached_cards:
		if main.trainer_effects.is_attached_trainer(ac):
			return -50.0
	var hp_pct = float(active.current_hp) / max(1, active.get_max_hp())
	return 60.0 if hp_pct < 0.5 else 30.0

func _cpu_score_neo1_mary() -> float:
	var hand_size = main.opponent_hand.size()
	return 50.0 if hand_size <= 3 else 20.0

func _cpu_score_neo1_super_energy_retrieval() -> float:
	var basic_e = 0
	for c in main.opponent_discard_pile:
		if c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]):
			basic_e += 1
	if basic_e < 2: return -50.0
	# ISSUE #486: the same trade as Energy Retrieval - 2 cards out against up to 4 Energy back.
	return _er_trade_score("Super Energy Retrieval", 2, 4)

func _cpu_score_neo1_gold_berry() -> float:
	var all_cpu: Array = []
	if main.opponent_active_pokemon != null: all_cpu.append(main.opponent_active_pokemon)
	all_cpu.append_array(main.opponent_bench)
	for p in all_cpu:
		var dmg = p.get_max_hp() - p.current_hp
		# Only attach if no tool already and has 40+ damage
		var has_tool = false
		for ac in p.attached_cards:
			if main.trainer_effects.is_attached_trainer(ac): has_tool = true; break
		if not has_tool and dmg >= 40:
			return 65.0
	# Check if about to take damage
	if main.opponent_active_pokemon != null:
		for ac in main.opponent_active_pokemon.attached_cards:
			if main.trainer_effects.is_attached_trainer(ac): return -50.0
		return 35.0  # preemptive attachment
	return -50.0

func _cpu_score_neo1_miracle_berry() -> float:
	var active = main.opponent_active_pokemon
	if active == null: return -50.0
	if active.special_condition != "" or active.is_poisoned or active.is_burned:
		# Already have status — miracle berry will cure it at turn start
		for ac in active.attached_cards:
			if main.trainer_effects.is_attached_trainer(ac): return -50.0
		return 70.0
	for ac in active.attached_cards:
		if main.trainer_effects.is_attached_trainer(ac): return -50.0
	# ISSUE #494: the pre-emptive score was a flat 25 - under the play threshold, so Miracle Berry was only ever
	# attached to a Pokémon ALREADY affected (0 of 63 chances in the 2026-11-06 batch). A person puts it on ahead of
	# time when the other side can inflict a Special Condition.
	if _cpu_player_inflicts_condition():
		return 40.0
	return 20.0

func _cpu_score_neo1_professor_elm() -> float:
	var hand = main.opponent_hand
	# Only use if hand is bad (few cards or mostly unhelpful)
	if hand.size() > 5: return -20.0
	return 70.0 if hand.size() <= 3 else 40.0


func _cpu_score_neo1_berry() -> float:
	var all_cpu: Array = []
	if main.opponent_active_pokemon != null: all_cpu.append(main.opponent_active_pokemon)
	all_cpu.append_array(main.opponent_bench)
	for p in all_cpu:
		var dmg = p.get_max_hp() - p.current_hp
		var has_tool = false
		for ac in p.attached_cards:
			if main.trainer_effects.is_attached_trainer(ac): has_tool = true; break
		if not has_tool and dmg >= 20:
			return 45.0
	if main.opponent_active_pokemon != null:
		for ac in main.opponent_active_pokemon.attached_cards:
			if main.trainer_effects.is_attached_trainer(ac): return -50.0
		# ISSUE #494: a flat 25 pre-emptive score was under the play threshold (never attached ahead of time). Worth
		# it on the Active when the Defending Pokémon can hit it for 20+ and it survives the hit - Berry then heals.
		var act = main.opponent_active_pokemon
		var hit := _cpu_threat_damage(main.player_active_pokemon, act)
		if hit >= 20 and hit < act.current_hp:
			return 38.0
		return 20.0
	return -50.0

## ISSUE #494: any of the player's Pokémon in play has an attack whose text inflicts a Special Condition.
func _cpu_player_inflicts_condition() -> bool:
	for p in main.card_ops.get_all_pokemon_in_play(false):
		for a in main.get_attacks_for_card(p):
			var t: String = String(a.get("text", "")).to_lower()
			if "is now asleep" in t or "is now confused" in t or "is now paralyzed" in t or "is now poisoned" in t or "is now burned" in t:
				return true
	return false

func _cpu_score_neo1_double_gust() -> float:
	# Use when player has a weaker benched target
	var player_bench = main.player_bench
	if player_bench.size() == 0: return -50.0
	var weakest_bench_hp = 9999
	for bp in player_bench:
		weakest_bench_hp = min(weakest_bench_hp, bp.current_hp)
	var player_active_hp = main.player_active_pokemon.current_hp if main.player_active_pokemon != null else 9999
	return 60.0 if weakest_bench_hp < player_active_hp else 20.0

func _cpu_score_neo1_moo_moo_milk() -> float:
	var all_cpu: Array = []
	if main.opponent_active_pokemon != null: all_cpu.append(main.opponent_active_pokemon)
	all_cpu.append_array(main.opponent_bench)
	var max_dmg = 0
	for p in all_cpu:
		max_dmg = max(max_dmg, p.get_max_hp() - p.current_hp)
	return 50.0 if max_dmg >= 30 else 10.0

func _cpu_score_neo1_super_rod() -> float:
	var has_evo = false; var has_basic = false
	for c in main.opponent_discard_pile:
		if c.metadata.get("supertype","") == "Pokémon":
			var sub = c.metadata.get("subtypes",[])
			if "Stage 1" in sub or "Stage 2" in sub: has_evo = true
			if "Basic" in sub: has_basic = true
	return 60.0 if has_evo else (40.0 if has_basic else -50.0)

func _cpu_score_neo2_fossil_egg() -> float:
	var bench = main.opponent_bench
	if bench.size() >= main.get_max_bench_size(): return -100.0
	for c in main.opponent_hand + main.opponent_deck:
		if "Mysterious Fossil" in c.metadata.get("evolvesFrom",""):
			return 50.0
	return -50.0

func _cpu_score_neo2_hyper_devolution_spray() -> float:
	# OLD ISSUE 375: one stage down, valued on the board like Devolution Spray.
	var evolved = get_all_cpu_field_pokemon().filter(func(p): return not p.attached_pre_evolutions.is_empty())
	return 35.0 + _cpu_last_devolve_value * 0.4 if cpu_pick_devolution_spray_target(evolved, false) != null else -100.0

func _cpu_score_neo2_ruin_wall() -> float:
	if main.opponent_bench.size() >= main.get_max_bench_size(): return -100.0
	for c in main.opponent_deck:
		if "Unown" in c.metadata.get("name","") and main.is_basic_pokemon(c):
			return 45.0
	return -50.0

func _cpu_score_professor_oak(card: card_object) -> float:
	if CpuWeights.on("rule.v2_oak"):
		return _cpu_score_professor_oak_v2(card)
	var hand = main.opponent_hand
	# ISSUE #363: a known strong top 7 (seen with Pokédex) makes the refresh worth more, a weak one less.
	var known_adj: float = clampf(cpu_known_draw_delta(7) * 0.4, -40.0, 40.0)
	if known_adj != 0.0:
		pass
	if hand.size() > 5: return -50.0 + known_adj
	# Check for playable evolutions
	for c in hand:
		if c == card: continue
		# ISSUE #363: the same card is coming in the 7 drawn, so discarding this copy costs nothing.
		if cpu_knows_upcoming(c.metadata.get("name", ""), 7):
			continue
		var subtypes = c.metadata.get("subtypes", [])
		if "Stage 2" in subtypes: return -50.0
		# 2026-11-10 (user): never Oak away an evolution the board can take THIS turn or NEXT - Stage 1
		# onto a Basic in play, Stage 2 onto a Stage 1, a Basic onto its baby - even one that can't
		# evolve until next turn (just benched, evolved this turn). It used to protect only cards with
		# a target that may evolve right now, so a Stage 1 for the Basic benched this turn got discarded.
		var from := String(c.metadata.get("evolvesFrom", ""))
		if from != "":
			for p in get_all_cpu_field_pokemon():
				if p != null and String(p.metadata.get("name", "")) == from:
					print("CPU: holding Professor Oak - ", c.metadata.get("name", ""), " evolves from ", from, " in play")
					return -70.0
	if hand.size() <= 1: return 90.0 + known_adj
	if hand.size() <= 3: return 70.0 + known_adj
	if hand.size() <= 4: return 40.0 + known_adj
	return -50.0 + known_adj

# OLD ISSUE 373: Professor Elm's Training Method — worth a Supporter only if the deck holds an Evolution that fits.
func _cpu_score_evolution_search() -> float:
	var best := -1
	for c in main.opponent_deck:
		if c.metadata.get("supertype", "") == "Pokémon" and not main.is_basic_pokemon(c):
			best = maxi(best, cpu_evolution_line_state(c))
	if best >= 3: return 62.0
	if best >= 1: return 45.0
	if best == 0: return 25.0
	return -100.0

func _cpu_score_computer_search(card: card_object) -> float:
	if CpuWeights.on("rule.v2_search"):
		return _cpu_score_computer_search_v2(card)
	if main.opponent_hand.size() < 3: return 0.0
	return 60.0

func _cpu_score_devolution_spray() -> float:
	# OLD ISSUE 375: valued on the board (cpu_devolve_value), not just "has a Special Condition".
	var evolved = get_all_cpu_field_pokemon().filter(func(p): return not p.attached_pre_evolutions.is_empty())
	var best := cpu_pick_devolution_spray_target(evolved, true)
	return 35.0 + _cpu_last_devolve_value * 0.4 if best != null else -100.0

var _cpu_last_devolve_value := 0.0

## OLD ISSUE 375 (user: think like a person): the CPU's evolved Pokémon most worth devolving, or null if none is worth it
## (value >= 30). to_basic: Devolution Spray can strip every stage; one-stage effects (Hyper Devolution Spray) pass false.
func cpu_pick_devolution_spray_target(pool: Array, to_basic: bool = true) -> card_object:
	var best: card_object = null
	_cpu_last_devolve_value = 0.0
	for p in pool:
		if p.attached_pre_evolutions.is_empty():
			continue
		var lower: card_object = p.attached_pre_evolutions[0] if to_basic else p.attached_pre_evolutions.back()
		var v := cpu_devolve_value(p, lower)
		if v >= 30.0 and v > _cpu_last_devolve_value:
			_cpu_last_devolve_value = v
			best = p
	return best


## OLD ISSUE 375: what devolving `p` down to `lower` is worth. The user's cases: it sheds a Special Condition that would
## kill it (Poison on its last 10 HP) or stop it attacking (Paralysis / Sleep) or risk it (Confusion) — best when the
## lower form can still attack; the lower form can Knock Out the Defending Pokémon when the current form can't; or a
## different evolution in hand to re-evolve into. Costs: the HP lost, and a lower form that just gets KO'd next turn.
func cpu_devolve_value(p: card_object, lower: card_object) -> float:
	if p == null or lower == null:
		return -INF
	var foe = main.player_active_pokemon
	var is_active: bool = p == main.opponent_active_pokemon
	var carried: int = p.get_max_hp() - p.current_hp
	var lower_hp: int = lower.get_max_hp() - carried
	if lower_hp <= 0:
		return -INF
	var s := 0.0
	if is_active:
		var lower_dmg := _cpu_best_damage(lower, p.attached_energies, foe)
		var cur_dmg := 0 if p.special_condition in ["Paralyzed", "Asleep"] else _cpu_best_damage(p, p.attached_energies, foe)
		match p.special_condition:
			"Paralyzed", "Asleep": s += 45.0 if lower_dmg > 0 else 15.0
			"Confused": s += 25.0
		if p.is_poisoned: s += 45.0 if p.current_hp <= 10 else 12.0
		if p.is_burned: s += 8.0
		if foe != null and cur_dmg < foe.current_hp and lower_dmg >= foe.current_hp:
			s += 60.0
		if foe != null and _player_effective_damage_against(lower, true) >= lower_hp:
			s -= 40.0
	var lower_name: String = lower.metadata.get("name", "")
	for h in main.opponent_hand:
		if _ef(h) == _pn(lower_name) and h.metadata.get("name", "") != p.metadata.get("name", ""):
			s += 20.0
			break
	s -= maxf(0.0, float(p.get_max_hp() - lower.get_max_hp())) * 0.25
	return s


## OLD ISSUE 375: best damage `form` would do to `foe` with `energies` attached (after Weakness / Resistance).
func _cpu_best_damage(form: card_object, energies: Array, foe: card_object) -> int:
	if form == null or foe == null:
		return 0
	var saved: Array = form.attached_energies
	form.attached_energies = energies
	var best := 0
	for a in main.get_attacks_for_card(form):
		if get_unmet_energy_count(a, form) > 0:
			continue
		var ex := int(main.attack_effects.estimate_attack_damage_range(a, form, foe).get("expected", 0))
		if ex > 0:
			ex = int(main.calculate_final_damage(ex, form.get_effective_types(), foe, form).get("damage", ex))
		best = maxi(best, ex)
	form.attached_energies = saved
	return best


## OLD ISSUE 375: Surprise! Time Machine — devolve one stage, then evolve into a DIFFERENT card from the deck. Worth it when
## the deck holds an evolution that hits harder (or Knocks Out), is a Pokémon-ex, or fixes a bad Weakness matchup.
## OLD ISSUE 375: an attack-granting card (TM / Memory Berry) tried on the Active: 75 if it makes a KO possible, more for a
## bigger damage gain, 0 when it adds no damage (caller falls back to the card's own score).
func _cpu_score_attack_granting(card: card_object) -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null or not _cpu_active_can_attack_or_could(me):
		return 0.0
	var before := _cpu_best_damage(me, me.attached_energies, foe)
	me.attached_cards.append(card)
	var after := _cpu_best_damage(me, me.attached_energies, foe)
	me.attached_cards.erase(card)
	var gain := after - before
	if after >= foe.current_hp and before < foe.current_hp:
		return 75.0
	if gain >= 20:
		return 45.0 + gain * 0.2
	if gain >= 10:
		return 32.0
	return 0.0


## The Active isn't blocked from attacking this turn by a Special Condition / first turn.
func _cpu_active_can_attack_or_could(me: card_object) -> bool:
	return main.turn_number > 1 and me.special_condition not in ["Paralyzed", "Asleep"]

## OLD ISSUE 375 (user): Swoop! Teleporter — the best (in-play Basic -> deck Basic) swap: {"value", "target", "new"}. Shared by
## the play score and the effect's choice. Value: a Stage 1/2 in hand that needs the new Basic (and none in play), the
## Energy already attached powering the new Basic's attacks but not the old one's, and damage gained vs the Defending
## Pokémon. Throwing away a Basic whose own evolution is in hand costs a lot; it must survive the damage it inherits.
func cpu_best_swoop() -> Dictionary:
	var out := {"value": 0.0, "target": null, "new": null}
	var foe = main.player_active_pokemon
	var in_play: Array = get_all_cpu_field_pokemon().filter(func(c): return c.attached_pre_evolutions.is_empty() and "Basic" in c.metadata.get("subtypes", []) and not main.is_ex_pokemon(c))
	var deck_b: Array = main.opponent_deck.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon" and "Basic" in c.metadata.get("subtypes", []) and not main.is_ex_pokemon(c))
	var names_in_play: Array = []
	for c in get_all_cpu_field_pokemon():
		names_in_play.append(c.metadata.get("name", ""))
	for o in in_play:
		var carried: int = o.get_max_hp() - o.current_hp
		var o_name: String = o.metadata.get("name", "")
		var o_line_in_hand: bool = main.opponent_hand.any(func(h): return _ef(h) == _pn(o_name))
		var o_dmg := _cpu_best_damage(o, o.attached_energies, foe)
		var w := 1.0 if o == main.opponent_active_pokemon else 0.25
		for n in deck_b:
			var n_name: String = n.metadata.get("name", "")
			if n_name == o_name or n.get_max_hp() - carried <= 0:
				continue
			var v := 0.0
			if n_name not in names_in_play and main.opponent_hand.any(func(h): return _ef(h) == _pn(n_name)):
				v += 40.0
			if o_line_in_hand:
				v -= 40.0
			var n_dmg := _cpu_best_damage(n, o.attached_energies, foe)
			if n_dmg > 0 and o_dmg == 0 and not o.attached_energies.is_empty():
				v += 30.0
			v += float(n_dmg - o_dmg) * 0.5 * w
			if v > float(out["value"]):
				out = {"value": v, "target": o, "new": n}
	return out

## OLD ISSUE 375: Pokémon Reversal — a coin-flip gust. When the CPU picks the target it's worth half of Gust of Wind's value
## (KO / strand a Benched Pokémon). When the PLAYER picks (ex1-87) it only helps to push away an Active that threatens
## to Knock Out the CPU while the player's Bench holds nothing as dangerous.
func _cpu_score_reversal(player_chooses: bool) -> float:
	if main.player_bench.is_empty():
		return -100.0
	if not player_chooses:
		var g := _cpu_score_gust_of_wind()
		return g * 0.5 + 5.0 if g > 0.0 else -100.0
	var me = main.opponent_active_pokemon
	if me == null:
		return -100.0
	var threat: bool = _player_effective_damage_against(me, true) >= me.current_hp
	if not threat:
		return -100.0
	return 35.0

## OLD ISSUE 375 (user): Here Comes Team Rocket! lets BOTH players choose their Prizes from now on. It's worth it to the
## side about to take Prizes — the CPU can Knock Out this turn, or it is ahead in the Prize race. Never twice.
func _cpu_score_here_comes_team_rocket() -> float:
	if main.opponent_prizes_face_up:
		return -100.0
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	var ko_now: bool = me != null and foe != null and _cpu_active_can_attack() and _cpu_best_damage(me, me.attached_energies, foe) >= foe.current_hp
	if ko_now or main.opponent_prize_cards.size() < main.player_prize_cards.size():
		return 34.0
	return -100.0

func _cpu_score_surprise_time_machine() -> float:
	var foe = main.player_active_pokemon
	var best := 0.0
	for p in get_all_cpu_field_pokemon():
		if p.attached_pre_evolutions.is_empty():
			continue
		var lower: card_object = p.attached_pre_evolutions.back()
		var carried: int = p.get_max_hp() - p.current_hp
		var cur_dmg := _cpu_best_damage(p, p.attached_energies, foe)
		for c in main.opponent_deck:
			if _ef(c) != _pn(lower.metadata.get("name", "")) or c.metadata.get("name", "") == p.metadata.get("name", ""):
				continue
			if c.get_max_hp() - carried <= 0:
				continue
			var cd := _cpu_best_damage(c, p.attached_energies, foe)
			var v := float(cd - cur_dmg) + float(c.get_max_hp() - p.get_max_hp()) * 0.3
			if main.is_ex_pokemon(c): v += 15.0
			if foe != null and cd >= foe.current_hp and cur_dmg < foe.current_hp: v += 60.0
			if foe != null:
				var ft: Array = foe.get_effective_types()
				var weak_now: bool = p.metadata.get("weaknesses", []).any(func(w): return w.get("type", "") in ft)
				var weak_new: bool = c.metadata.get("weaknesses", []).any(func(w): return w.get("type", "") in ft)
				if weak_now and not weak_new: v += 20.0
			best = maxf(best, v)
	return 35.0 + best * 0.5 if best >= 20.0 else -100.0

func _cpu_score_impostor_prof_oak() -> float:
	# CPU v2 (think like a person): the deck-out play - they shuffle their hand in and must draw 7; with fewer than 8
	# cards left (hand included) they run out next turn or the one after.
	if CpuWeights.on("rule.v2_search") and main.player_deck.size() + main.player_hand.size() <= 8:
		print("CPU v2: Impostor Professor Oak for the deck-out (", main.player_deck.size() + main.player_hand.size(), " cards left)")
		return 95.0
	if main.player_hand.size() >= 7:
		return 50.0 + (main.player_hand.size() - 7) * 10.0
	return 0.0

func _cpu_score_item_finder() -> float:
	if main.opponent_hand.size() < 3: return 0.0
	var trainers_in_discard = []
	for c in main.opponent_discard_pile:
		if main.trainer_effects.is_trainer_card(c):
			trainers_in_discard.append(c)
	if trainers_in_discard.size() == 0: return 0.0
	# CPU v2: same rule as Computer Search - a Trainer the board needs now, worth more than the two discards.
	if CpuWeights.on("rule.v2_search"):
		var src: card_object = null
		for h in main.opponent_hand:
			if h.metadata.get("name", "") == "Item Finder":
				src = h
				break
		var plan := cpu_plan_search(src, trainers_in_discard, 2)
		if plan.is_empty() or float(plan["net"]) < CpuWeights.g("search.cs_min_net", CPU_SEARCH_MIN_NET):
			return 10.0
		return clampf(40.0 + float(plan["net"]) * 0.6, 40.0, 95.0)
	var best = 0.0
	for t in trainers_in_discard:
		best = max(best, cpu_score_trainer_card(t))
	return best if best >= 50.0 else 0.0

# ISSUE #76 FIX: Lass shuffles BOTH players' Trainer cards into their decks, so it is only worth
# playing when the player has a hand worth gutting and the CPU has little of its own to lose.
#
# FIX 2 (retest): the first formula multiplied by our OWN hand size, so the ideal case — a hand of
# nothing but Lass against a full player hand — scored 7 and never fired. Own hand size is irrelevant;
# what matters is how many cards the player loses versus how many of our own Trainers get shuffled
# away with them. The formula the user specified:
#
#     value = player hand size - 2.5 * (our own Trainers, EXCLUDING copies of Lass)
#     play Lass when value >= LASS_MIN_VALUE (3)
#
# Duplicate Lasses are excluded because they would be shuffled away by this one anyway, so they cost
# nothing. Worked examples: player 7 / our Trainers 0 -> 7.0 play (the user's case); 7 / 1 -> 4.5 play;
# 7 / 2 -> 2.0 hold; 3 / 0 -> 3.0 play; 2 / 0 -> 2.0 hold. Note the threshold also subsumes the old
# "never against a player holding fewer than 3 cards" gate, since value can never reach 3 in that case.
const LASS_TRAINER_PENALTY := 2.5   # cards of value lost per own non-Lass Trainer shuffled away
const LASS_MIN_VALUE := 3.0         # play Lass only when the net value reaches this
const LASS_MAX_TRAINER_FRACTION := 0.2  # hard rule from the original issue: never with a Trainer-heavy hand
func _cpu_score_lass() -> float:
	var own_hand = main.opponent_hand.size()
	var own_trainers = 0
	for c in main.opponent_hand:
		if c.uid == LASS_UID:
			continue  # ignore Lass itself and any duplicates
		if main.trainer_effects.is_trainer_card(c):
			own_trainers += 1
	var player_hand = main.player_hand.size()

	# Hard rule from the original issue text: a hand that is more than a fifth Trainers costs us more
	# than it costs the player. Uses the same non-Lass count, so a hand of only Lasses always passes.
	# The ratio is measured against the hand as it will be AFTER Lass is played — this Lass goes to the
	# discard, so counting it in the denominator understated the fraction by one card.
	var hand_after_lass = own_hand - 1
	if hand_after_lass > 0 and float(own_trainers) / float(hand_after_lass) > LASS_MAX_TRAINER_FRACTION:
		return -100.0

	var value = float(player_hand) - (float(own_trainers) * LASS_TRAINER_PENALTY)
	if value < LASS_MIN_VALUE:
		return -100.0
	# Above the bar: scale the score with how far past it we are (35 at the threshold, capped at 65).
	return 35.0 + min(value - LASS_MIN_VALUE, 60.0) / 2.0

func _cpu_score_pokemon_breeder() -> float:
	# ISSUE #403: only Pokemon the rules let evolve right now (not turn 1-2, not played this turn, no evolve lock).
	var may_evolve: Array = main.get_pokemon_that_may_evolve_now(true)
	for card in main.opponent_hand:
		var subtypes = card.metadata.get("subtypes", [])
		if "Stage 2" in subtypes:
			for p in may_evolve:
				if main.is_basic_pokemon(p) and main.trainer_effects._basic_matches_stage2(p, card):
					return 100.0
	return -100.0

func _cpu_score_pokemon_trader() -> float:
	# OLD ISSUE 375 LAB FINDING (247k branch replays): the CPU held Pokémon Trader far too often — playing it beat holding
	# it in EVERY situation (z +7.4, n 6,023). It used to score only when a duplicate of an in-play Basic sat in hand.
	# Now: trade the least useful Pokémon in hand for the most useful one left in the deck (the same pickers the effect
	# itself uses), worth playing whenever that is not a downgrade.
	if CpuWeights.on("rule.trainer_value_fix"):
		var hand_mons: Array = main.opponent_hand.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon")
		var deck_mons: Array = main.opponent_deck.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon")
		if hand_mons.is_empty() or deck_mons.is_empty():
			return 0.0
		var worst := INF
		for c in hand_mons:
			worst = minf(worst, cpu_rank_keep_value(c))
		var best := -INF
		for c in deck_mons:
			best = maxf(best, cpu_rank_keep_value(c))
		var gain := best - worst
		return clampf(CpuWeights.g("trainer.trader_base", 40.0) + gain * 0.5, 0.0, 85.0)
	for card in main.opponent_hand:
		if card.metadata.get("supertype", "").to_lower() != "pokémon": continue
		if main.is_basic_pokemon(card):
			var name = card.metadata.get("name", "")
			var already_in_play = false
			if main.opponent_active_pokemon != null and main.opponent_active_pokemon.metadata.get("name", "") == name:
				already_in_play = true
			for bp in main.opponent_bench:
				if bp.metadata.get("name", "") == name: already_in_play = true
			if already_in_play: return 70.0
	return 0.0


func _cpu_score_super_energy_removal() -> float:
	if main.player_active_pokemon == null: return 0.0
	var p_energy = main.player_active_pokemon.attached_energies.size()
	# Check own energy available
	var own_energy = false
	if main.opponent_active_pokemon != null and main.opponent_active_pokemon.attached_energies.size() > 0:
		own_energy = true
	for bp in main.opponent_bench:
		if bp.attached_energies.size() > 0: own_energy = true
	if not own_energy: return 0.0
	# OLD ISSUE 373: worth our own Energy only when it really sets the player back.
	if p_energy >= 2 and cpu_removal_delays_attack(main.player_active_pokemon, 2): return 90.0
	if p_energy >= 3: return 70.0
	if p_energy >= 2: return 45.0
	return 0.0

# ISSUE #66: only play Defender(s) when the maths says it actually prevents a knockout. Do NOT use it
# on a hit that wouldn't KO anyway, and do NOT waste it when the KO is guaranteed even with every
# Defender stacked. Handles stacking (each Defender is -20) — the trainer loop re-scores after each
# attach, so returning a high score keeps attaching until the KO is prevented (or nothing left).
## ISSUE #560: the player Active's best damage against `target` NEXT turn - attacks it can already pay for, plus
## ones it can pay after its one Energy attachment.
func _cpu_incoming_next_turn(target: card_object) -> int:
	if main.player_active_pokemon == null or target == null:
		return 0
	var foe: card_object = _foe_vs(target)
	target = _self_vs(target)
	var best := 0
	for attack in foe.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, foe) > 1:
			continue
		var rng = main.attack_effects.estimate_attack_damage_range(attack, foe, target)
		best = maxi(best, int(main.calculate_final_damage(int(rng["max"]), foe.metadata.get("types", ["Colorless"]), target, foe)["damage"]))
	return best


## ISSUE #560 (user rule): Buffer Piece (-20 damage until the end of the opponent's next turn) goes on the Active only
## when it stops a Knock Out, or when the hit is over 20 and still won't Knock Out after the -20. Otherwise held.
func _cpu_score_buffer_piece() -> float:
	var active: card_object = main.opponent_active_pokemon
	if active == null or main.player_active_pokemon == null:
		return 0.0
	for ac in active.attached_cards:
		if "Pokémon Tool" in ac.metadata.get("subtypes", []):
			return 0.0   # the Tool slot is taken - it would go to the Bench, where it does nothing this turn
	var effective_hp: int = active.current_hp - status_damage_before_next_attack(active, true)
	if effective_hp <= 0:
		return 0.0
	var hit: int = _cpu_incoming_next_turn(active)
	var after: int = maxi(hit - 20, 0)
	var score := 0.0
	if hit >= effective_hp and after < effective_hp:
		score = 90.0   # stops a Knock Out
	elif hit > 20 and after < effective_hp:
		score = CpuWeights.g("trainer.defender_any_hit", 45.0)   # softens a big hit
	return score


func _cpu_score_defender() -> float:
	var active = main.opponent_active_pokemon
	if active == null or main.player_active_pokemon == null: return 0.0

	# ISSUE #107 FIX ACTIVE: a Defender only blunts the player's ATTACK — it does nothing about poison
	# or burn. The HP that has to survive the attack is what's left after this turn's status tick, and
	# if the tick alone is lethal the Defender is thrown away entirely. This is the reported case: a
	# poisoned Active on 10 HP got a Defender to "save" it from an attack, then died to the poison.
	var status_tick = status_damage_before_next_attack(active, true)
	var effective_hp = active.current_hp - status_tick
	if effective_hp <= 0:
		return 0.0

	# Damage the player can do to us right now (respecting Defenders already attached).
	var incoming_max_now = _player_effective_damage_against(active, true)
	# OLD ISSUE 375 LAB FINDING: playing Defender beat holding it in every situation (z +5.4, n 10,272) — 20 less damage on
	# each hit adds up even when it doesn't stop a Knock Out this turn. ISSUE #66's "only to prevent a KO" hold is
	# overturned by the data (kept switchable: rule.trainer_value_fix).
	var def_fix: bool = CpuWeights.on("rule.trainer_value_fix")
	var def_any_hit: float = CpuWeights.g("trainer.defender_any_hit", 45.0) if (def_fix and incoming_max_now > 0) else 0.0
	# ISSUE #66: if the incoming attack can't KO us even on its best roll, don't waste a Defender.
	if incoming_max_now < effective_hp:
		# ISSUE #560 (user rule): a -20 card is only worth it when the hit is bigger than 20 (counting the Energy the
		# player can attach next turn) - against a Pokemon that does 0-20 it is thrown away.
		var next_turn_hit: int = _cpu_incoming_next_turn(active)
		if next_turn_hit <= 20:
			return 0.0
		return def_any_hit

	# Count Defenders we could still attach this turn.
	var defenders_in_hand = 0
	for c in main.opponent_hand:
		if c.metadata.get("name", "").to_lower() == "defender":
			defenders_in_hand += 1
	if defenders_in_hand <= 0:
		return 0.0

	# Simulate stacking ALL remaining Defenders and see how the KO maths changes.
	var saved_count = active.defender_count
	var saved_turns = active.defender_turns_remaining
	active.defender_count = saved_count + defenders_in_hand
	if active.defender_turns_remaining < 0:
		active.defender_turns_remaining = 0
	var incoming_max_full = _player_effective_damage_against(active, true)
	var incoming_min_full = _player_effective_damage_against(active, false)
	active.defender_count = saved_count
	active.defender_turns_remaining = saved_turns

	# Full stack guarantees survival (even the worst roll is survived) — clearly worth it.
	if incoming_max_full < effective_hp:
		return 95.0
	# Even the guaranteed (min-roll) damage still KOs through every Defender — nothing can be saved, don't waste.
	if incoming_min_full >= effective_hp:
		return 0.0
	# In-between (a coin-flip attack): the stack converts a certain KO into a survivable chance — play it.
	return 80.0

## ISSUE #486: Energy Retrieval is a TRADE - the card it makes the CPU discard against the (up to) two
## basic Energy it brings back. It used to fire whenever the hand was short of Energy, and so threw away
## the one Fire Energy the CPU needed to fetch a Grass Energy it did not.
##   - the card it would discard (its normal discard pick) is valued on the keep scale (0-100);
##   - each Energy it would take back (the two the board needs most) is worth 20 + its need when the
##     board uses that type, and next to nothing when nothing does;
##   - only one basic Energy in the discard: played only with no other Energy in hand AND that Energy
##     finishing an attack's cost;
##   - two: played only when what comes back is worth more than what goes (two needed Energy for an
##     Energy nothing uses = yes; Professor Oak / Bill / a live Stage 2 for two Energy nobody needs = no).
func _cpu_score_energy_retrieval() -> float:
	return _er_trade_score("Energy Retrieval", 1, 2)


## ISSUE #486: the shared trade - discard `n_discard` cards from hand, take back up to `n_take` basic
## Energy. Energy Retrieval (1 for 2) and Super Energy Retrieval (2 for 4) both use it.
func _er_trade_score(card_name: String, n_discard: int, n_take: int) -> float:
	var er_card: card_object = null
	for c in main.opponent_hand:
		if c.metadata.get("name", "") == card_name:
			er_card = c
			break
	var others: Array = main.opponent_hand.filter(func(c): return c != er_card)
	if others.size() < n_discard:
		return 0.0
	var basics: Array = main.opponent_discard_pile.filter(func(c): return main.is_basic_energy_card(c))
	if basics.is_empty():
		return 0.0
	basics.sort_custom(func(x, y): return cpu_energy_need_value(x) > cpu_energy_need_value(y))
	var taken: Array = basics.slice(0, mini(n_take, basics.size()))
	var picks: Array = main.trainer_effects.cpu_get_discard_priority(others, n_discard, er_card)
	if picks.size() < n_discard:
		return 0.0
	var lost: card_object = picks[0]
	var lost_value := 0.0
	for pc in picks:
		lost_value += main.trainer_effects._score_card_for_discard(pc)
	var gain := 0.0
	for e in taken:
		gain += _er_retrieved_value(e)
	if CpuWeights.on("rule.energy_tryon") and taken.all(func(e): return cpu_energy_fetch_value(e) <= 0.0):
		print("CPU v2: ", card_name, " held - the Energy in hand already covers every cost")
		return 0.0
	var hand_energy: int = others.filter(func(c): return c.metadata.get("supertype", "") == "Energy" and not (c in picks)).size()
	if taken.size() == 1:
		if hand_energy > 0 or not _er_energy_finishes_attack(taken[0]):
			return 0.0
	if gain <= lost_value:
		return 0.0
	return clampf(30.0 + (gain - lost_value) * 0.8, 20.0, 75.0)


## ISSUE #486: one Energy coming back from the discard, on the discard-keep scale. A type the board
## still needs is worth 20 + its need; one nothing uses is nearly worthless.
func _er_retrieved_value(e: card_object) -> float:
	# CPU v2: worth only what the hand's own Energy doesn't already cover (Ellie retrieved 4 Energy into a hand of 6).
	if CpuWeights.on("rule.energy_tryon"):
		var fv := cpu_energy_fetch_value(e)
		return 8.0 if fv <= 0.0 else 25.0 + fv
	var need := cpu_energy_need_value(e)   # 10 base, +6 per unmet typed cost it pays, +1 per Colorless
	if need <= 10.5:
		return 8.0
	return 20.0 + minf(need, 50.0)


## ISSUE #486: would attaching this Energy complete an attack's cost on one of the CPU's Pokémon?
func _er_energy_finishes_attack(e: card_object) -> bool:
	var provided: Array = main.get_energy_provided_by_card(e)
	for p in get_all_cpu_field_pokemon():
		for atk in p.metadata.get("attacks", []):
			if get_unmet_energy_count(atk, p) != 1:
				continue
			for c in atk.get("cost", []):
				if c in provided or c == "Colorless":
					return true
	return false

func _cpu_score_full_heal() -> float:
	if main.opponent_active_pokemon == null: return 0.0
	match main.opponent_active_pokemon.special_condition:
		"Paralyzed": return 100.0
		"Confused": return 80.0
		"Asleep": return 60.0
	if main.opponent_active_pokemon.is_poisoned: return 40.0
	return 0.0

func _cpu_score_maintenance() -> float:
	if main.opponent_hand.size() < 4: return 0.0
	# ISSUE #363: after a Pokédex the CPU knows what it is about to draw. A shuffle throws that away, so
	# it is worth more when the known cards are poor (5 Energy with plenty in hand) and a waste when
	# they are good (a Bill on top -- draw into it first).
	var delta := cpu_known_draw_delta(5)
	if delta != 0.0:
		var v: float = 30.0 - clampf(delta * 0.5, -40.0, 40.0)
		return v
	return 30.0

# ── ISSUE #363: what the CPU knows about the top of its own deck ──────────────────────────────────
# Pokédex / New Pokédex show it the next cards in order. Remembered as card references; a card that
# has since been drawn drops off the front, and anything else out of place (a shuffle) forgets it all.
var _known_top: Array = []

func cpu_note_known_top(cards: Array) -> void:
	_known_top = cards.duplicate()

## The cards still known to be on top of the CPU's deck, top first. [] when it knows nothing.
func cpu_known_top() -> Array:
	var deck: Array = main.opponent_deck
	# CPU v2 (user, 2026-11-14): foresight on - the CPU knows its whole deck order (read-only: callers never edit it).
	if CpuWeights.cheat_cards >= 1.0:
		return deck
	while not _known_top.is_empty() and not deck.has(_known_top[0]):
		_known_top.pop_front()        # drawn (or otherwise taken) since
	for i in _known_top.size():
		if i >= deck.size() or deck[i] != _known_top[i]:
			_known_top.clear()        # shuffled / reordered since
			break
	return _known_top

## How much better (+) or worse (-) the next `n` known draws are than a random card from the rest of the
## deck, summed, on the Pokédex priority scale. 0.0 when nothing is known.
var _cpu_in_draw_delta := false   # CPU v2: draw-quality -> card need -> Oak need -> draw-quality would recurse forever
func cpu_known_draw_delta(n: int) -> float:
	if _cpu_in_draw_delta:
		return 0.0
	_cpu_in_draw_delta = true
	var d := _cpu_known_draw_delta_inner(n)
	_cpu_in_draw_delta = false
	return d

func _cpu_known_draw_delta_inner(n: int) -> float:
	var known: Array = cpu_known_top()
	if known.is_empty():
		return 0.0
	# CPU v2: each distinct card is rated once (a 60-card deck is ~20 different cards), and with foresight - when "known"
	# is the whole deck - the next n draws are compared with the deck's real average (it used to fall back to a flat 40).
	var deck: Array = main.opponent_deck
	var rated := {}
	var rate := func(c: card_object) -> float:
		var u: String = c.uid
		if not rated.has(u):
			rated[u] = main.trainer_effects._cpu_pokedex_priority(c)
		return float(rated[u])
	var rest: Array = deck.slice(mini(n, known.size())) if known.size() >= deck.size() else deck.filter(func(c): return not known.has(c))
	var avg := 0.0
	for c in rest:
		avg += rate.call(c)
	avg = avg / float(rest.size()) if not rest.is_empty() else 40.0
	var delta := 0.0
	for i in mini(n, known.size()):
		delta += float(rate.call(known[i])) - avg
	return delta

## ISSUE #363: is a card with this name among the next `n` known draws? (Safe to discard the copy in hand.)
func cpu_knows_upcoming(card_name: String, n: int) -> bool:
	var known: Array = cpu_known_top()
	for i in mini(n, known.size()):
		if known[i].metadata.get("name", "") == card_name:
			return true
	return false

# ISSUE #71: PlusPower only helps if we actually attack for damage this turn. Don't play it when the
# CPU can't attack (first turn of the game, Paralyzed/Asleep) or its only usable attack does 0 damage.
func _cpu_score_pluspower() -> float:
	var active = main.opponent_active_pokemon
	if active == null or main.player_active_pokemon == null: return 0.0
	# First player can't attack on turn 1 — PlusPower would just expire unused.
	if main.turn_number <= 1:
		return 0.0
	# Paralyzed/Asleep Active can't attack this turn.
	if active.special_condition in ["Paralyzed", "Asleep"]:
		return 0.0
	# ISSUE #326/#454: PlusPower is added AFTER Weakness/Resistance, so its effect is a flat +10 on
	# top of what the attack already does (ISSUE #495: calculate_final_damage is given the attacker,
	# so the PlusPowers already attached are in its result). A human only spends one when it
	# turns a non-KO into a KO, or at least cuts the number of hits the KO needs -- never when
	# the attack already KOs, and never for +10 that changes nothing (Jab 20 vs 40 HP: 2 hits
	# with or without it).
	var hp: int = main.player_active_pokemon.current_hp
	var types = active.metadata.get("types", ["Colorless"])
	var has_damaging_attack = false
	var already_ko = false
	var enables_ko = false
	var fewer_hits = false
	# ISSUE #523: a final stand. Our Active is Knocked Out next turn whatever happens, so a CHANCE at a Knock Out
	# now (Twineedle's 2 heads + every PlusPower in hand) beats a sure hit that doesn't finish them. Counts every
	# PlusPower still in hand, so the first one is played on the promise of the rest.
	var doomed: bool = bool(evaluate_ko_threats().get("cpu_active_guaranteed_ko", false))
	var pp_held: int = main.opponent_hand.filter(func(c): return String(c.metadata.get("name", "")) == "PlusPower").size()
	var gamble_ko := false
	for attack in active.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, active) > 0: continue
		var dmg_range = main.attack_effects.estimate_attack_damage_range(attack, active, main.player_active_pokemon)
		if doomed and pp_held > 0:
			var best_case: int = int(main.calculate_final_damage(dmg_range["max"], types, main.player_active_pokemon, active)["damage"])
			if best_case > 0 and best_case < hp and best_case + 10 * pp_held >= hp:
				gamble_ko = true
		var result_without = main.calculate_final_damage(dmg_range["min"], types, main.player_active_pokemon, active)
		if result_without["damage"] <= 0:
			continue  # a 0-damage attack gains nothing from PlusPower
		has_damaging_attack = true
		var now: int = int(result_without["damage"])   # ISSUE #495: the attached PlusPowers (`have`) are in it now
		if now >= hp:
			already_ko = true
		elif now + 10 >= hp:
			enables_ko = true
		elif ceili(float(hp) / float(now + 10)) < ceili(float(hp) / float(now)):
			fewer_hits = true
	if not has_damaging_attack and not gamble_ko:
		return 0.0
	if already_ko:
		return 0.0
	if enables_ko:
		return 90.0
	if gamble_ko:
		return 85.0
	if fewer_hits:
		# CPU v2 (think like a person): 3 hits -> 2 hits now is the same KO turn as saving it for the finishing blow, and a
		# held PlusPower can still go on another attacker if this one retreats or falls. Play it only when this is the
		# Active's last attack anyway.
		if CpuWeights.on("rule.v2_search") and not bool(evaluate_ko_threats().get("cpu_active_guaranteed_ko", false)):
			return 20.0
		return 30.0
	return 0.0

func _cpu_score_pokemon_center() -> float:
	# OLD ISSUE 373: healed damage against the Energy it strips (only from the damaged Pokémon), plus a big bonus when
	# it rescues the Active from a Knock Out. Damage Swap parks counters on Energy-free Pokémon first, so the two
	# work together the way a stall deck intends.
	var healed := 0
	var energy_lost := 0
	var saves := false
	var threats := evaluate_ko_threats()
	for p in get_all_cpu_field_pokemon():
		var dmg: int = p.get_max_hp() - p.current_hp
		if dmg <= 0:
			continue
		healed += dmg
		energy_lost += p.attached_energies.size()
		if p == main.opponent_active_pokemon and bool(threats.get("cpu_active_guaranteed_ko", false)) \
				and not bool(threats.get("cpu_active_dies_to_status", false)) and _cpu_heal_prevents_ko(p, dmg):
			saves = true
	if healed == 0:
		return -100.0
	var v := float(healed) * 0.6 - float(energy_lost) * 14.0 + (60.0 if saves else 0.0)
	if v < 20.0:
		return -50.0
	return clampf(25.0 + v * 0.5, 31.0, 90.0)

func _cpu_score_revive() -> float:
	if main.opponent_bench.size() >= main.get_max_bench_size(): return 0.0
	for c in main.opponent_discard_pile:
		if main.is_basic_pokemon(c):
			var result = evaluate_opponents_start_setup_pokemon_choices(c, main.opponent_hand)
			if result.get("total_score", 0) >= 250:
				return 70.0
	return 0.0

func _cpu_score_super_potion() -> float:
	return _cpu_score_heal_item(40, true)   # OLD ISSUE 373

func _cpu_score_energy_removal() -> float:
	if main.player_active_pokemon == null: return 0.0
	var e = main.player_active_pokemon.attached_energies.size()
	if e == 0: return 0.0
	# OLD ISSUE 373: the real question is whether it stops (or delays) the player's next attack.
	if cpu_removal_delays_attack(main.player_active_pokemon, 1):
		return 80.0 if evaluate_ko_threats().get("cpu_active_guaranteed_ko", false) or evaluate_ko_threats().get("cpu_active_potential_ko", false) else 65.0
	if e >= 2: return 50.0
	return 30.0

# OLD ISSUE 373: true if removing the `count` most valuable Energy from `target` leaves its best damaging attack
# 2+ Energy short — i.e. the player can't just attach one and attack next turn.
func cpu_removal_delays_attack(target: card_object, count: int) -> bool:
	if target == null or target.attached_energies.is_empty():
		return false
	var saved: Array = target.attached_energies
	var best_before := 999
	for atk in target.metadata.get("attacks", []):
		if int(main.attack_effects.estimate_attack_damage_range(atk, target, main.opponent_active_pokemon).get("max", 0)) <= 0:
			continue
		best_before = mini(best_before, get_unmet_energy_count(atk, target))
	if best_before > 1:
		return false                                    # not a threat next turn anyway
	var trimmed: Array = saved.duplicate()
	for _i in range(count):
		target.attached_energies = trimmed
		var pick = cpu_pick_energy_to_discard_from(target)
		if pick == null:
			break
		trimmed.erase(pick)
	target.attached_energies = trimmed
	var best_after := 999
	for atk in target.metadata.get("attacks", []):
		if int(main.attack_effects.estimate_attack_damage_range(atk, target, main.opponent_active_pokemon).get("max", 0)) <= 0:
			continue
		best_after = mini(best_after, get_unmet_energy_count(atk, target))
	target.attached_energies = saved
	return best_after >= 2

func _cpu_score_gust_of_wind() -> float:
	if main.player_bench.size() == 0: return 0.0
	var _pl_g: Dictionary = cpu_plan("trainer")
	if not _pl_g.is_empty() and _pl_g["desc"].get("gust_card") != null and _pl_g["desc"]["gust_card"] in main.player_bench \
			and float(_pl_g["value"]) - CpuPlanner.best_where(_pl_g, func(d): return d.get("gust_card") == null) >= CpuWeights.g("plan.margin", 60.0):
		return CpuWeights.g("plan.gust_score", 90.0)   # OLD ISSUE 375 PLANNER: the plan gusts this turn
	var la_gust := 0.0
	if CpuWeights.on("rule.lookahead") and CpuWeights.g("look.gust", 1.0) > 0.0:
		var gv: Dictionary = _la().gust_value()
		var gain: float = float(gv.get("v", 0.0)) * CpuWeights.g("look.gust", 1.0)
		if gain > CpuWeights.g("look.gust_min", 40.0):
			la_gust = clampf(30.0 + gain * 0.25, 30.0, 95.0)
	var base_gust := _cpu_score_gust_of_wind_base()
	return maxf(base_gust, la_gust)


func _cpu_score_gust_of_wind_base() -> float:
	# OLD ISSUE 451: if the player's Active is already a sure KO, a gust only earns its place when the
	# Benched Pokémon it drags up is worth more to knock out (more Prizes, evolved, Energy on it).
	var active_ko: bool = main.player_active_pokemon != null and _cpu_can_ko_now(main.player_active_pokemon)
	for bp in main.player_bench:
		if active_ko and _gust_ko_worth(bp) <= _gust_ko_worth(main.player_active_pokemon):
			continue
		if _cpu_can_ko_now(bp):
			return 95.0 if main.is_ex_pokemon(bp) or main.opponent_prize_cards.size() <= 1 else 85.0
	# OLD ISSUE 373: the stall gust — the player's Active is about to KO ours, so drag up a Benched Pokémon that
	# can't attack and can't easily retreat, buying turns.
	if evaluate_ko_threats().get("cpu_active_guaranteed_ko", false):
		for bp in main.player_bench:
			var can_hit := false
			for atk in bp.metadata.get("attacks", []):
				if get_unmet_energy_count(atk, bp) <= 1:
					can_hit = true
					break
			if not can_hit and main.get_retreat_cost(bp) > bp.attached_energies.size():
				return 60.0
	return 0.0


## AUDIT 2026-11-23 (the "Bait and Switch" deck, 4 Flutes + 4 Gusts): Pokémon Flute was hard-coded never to be
## played (0 of 560 chances). A person plays it as bait: put one of the player's Basics from their discard onto
## their Bench, Gust of Wind it up, knock it out for a Prize. Only when the whole combo is on THIS turn (a playable
## Gust in hand, an attack ready that KOs the bait) and the player's Active isn't already a sure Knock Out.
func _cpu_score_pokemon_flute() -> float:
	if main.player_bench.size() >= main.get_max_bench_size() or not _cpu_active_can_attack():
		return -100.0
	if main.player_active_pokemon != null and _cpu_can_ko_now(main.player_active_pokemon):
		return -100.0   # just knock out the Active - the bait gives nothing more
	var gust_ready := false
	for c in main.opponent_hand:
		if c.uid.to_lower() == "base1-93" and main.trainer_effects.validate_trainer_can_be_played(c, true) == "":
			gust_ready = true
			break
	if not gust_ready:
		return -100.0
	var basics: Array = main.player_discard_pile.filter(func(c): return main.is_basic_pokemon(c))
	if cpu_flute_pick(basics, true) == null:
		return -100.0
	return FLUTE_BAIT_SCORE


## Which of the player's discarded Basics the CPU's Flute puts on their Bench: the lowest-HP one its Active
## can knock out this turn, counting up to FLUTE_MAX_PLUSPOWER PlusPowers from hand (+10 each, after Weakness).
## `ko_only` = null when none can be; otherwise falls back to the lowest HP.
func cpu_flute_pick(basics: Array, ko_only: bool = false) -> card_object:
	var best: card_object = null
	var best_ko := false
	var plus: int = mini(FLUTE_MAX_PLUSPOWER, main.opponent_hand.filter(func(h): return h.uid.to_lower() == "base1-84").size())
	for c in basics:
		var saved_hp: int = c.current_hp
		c.current_hp = maxi(1, c.get_max_hp() - 10 * plus)   # it comes back undamaged; PlusPowers make up the rest
		var ko := _cpu_can_ko_now(c)
		var hp: int = c.get_max_hp()
		c.current_hp = saved_hp
		if ko_only and not ko:
			continue
		if best == null or (ko and not best_ko) or (ko == best_ko and hp < best.get_max_hp()):
			best = c
			best_ko = ko
	return best


## AUDIT 2026-11-23: Sabrina's Gaze shuffles both hands away and redraws the SAME number, so it never refills a
## small hand - the old "play it on a 1-2 card hand" rule meant it was almost never played (2 of 468 chances).
## A person plays it to swap a hand of dead cards for fresh ones: most of the rest of the hand does nothing
## now (spare Energy past the one attach, Basics with no Bench room, evolutions with nothing in play to go on,
## Trainers not worth playing), and nothing in it matters this turn.
func _cpu_score_gym1_sabrinas_gaze(card: card_object) -> float:
	var others: Array = main.opponent_hand.filter(func(c): return c != card)
	if others.size() < GAZE_MIN_HAND:
		return -50.0
	var dead := 0
	var dead_names: Array = []
	var energy_counted: bool = bool(main.opponent_energy_played_this_turn)
	var room: int = main.get_max_bench_size() - main.opponent_bench.size()
	var in_play: Array = []
	for p in get_all_cpu_field_pokemon():
		in_play.append(String(p.metadata.get("name", "")))
	for c in others:
		if bool(cpu_card_need(c, others).get("urgent", false)):
			return -60.0                     # it changes this turn's attack or survival - keep it
		var st: String = c.metadata.get("supertype", "")
		var alive := false
		if st == "Energy":
			alive = not energy_counted       # only one attach a turn - the rest wait anyway
			energy_counted = true
		elif st == "Pokémon":
			if main.is_basic_pokemon(c):
				alive = room > 0
				room -= 1
			else:                            # goes on now, or next turn onto something already in play
				alive = not main.get_valid_evolution_targets(c, true).is_empty() 						or String(c.metadata.get("evolvesFrom", "")) in in_play
		elif main.trainer_effects.is_trainer_card(c):
			alive = c.uid != card.uid and cpu_score_trainer_card(c) > CPU_TRAINER_PLAY_THRESHOLD
		if not alive:
			dead += 1
			dead_names.append(c.metadata.get("name", ""))
	var share := float(dead) / float(others.size())
	if cpu_hand_is_stuck(card):
		share = maxf(share, 0.8)
	if share < GAZE_DEAD_SHARE:
		return -50.0
	print("CPU: Sabrina's Gaze - %d of %d cards in hand are dead: %s" % [dead, others.size(), ", ".join(dead_names)])
	return clampf(35.0 + 40.0 * share, 40.0, 75.0)

## Can the CPU's Active Knock Out `target` this turn with an attack it can already pay for
## (as if `target` were the Defending Pokémon; minimum damage, PlusPowers attached counted)?
func _cpu_can_ko_now(target: card_object) -> bool:
	var me = main.opponent_active_pokemon
	if me == null or target == null:
		return false
	var types = me.metadata.get("types", ["Colorless"])
	for attack in me.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, me) > 0: continue
		var dmg_range = main.attack_effects.estimate_attack_damage_range(attack, me, target)
		var result = main.calculate_final_damage(dmg_range["min"], types, target, me)
		if result["damage"] > 0 and int(result["damage"]) >= target.current_hp:   # ISSUE #495: PlusPower comes in with the attacker
			return true
	return false


## OLD ISSUE 451: what knocking `p` out is worth, for comparing two KO targets: Prizes first, then
## the investment it carries (an Evolution, its Energy).
func _gust_ko_worth(p: card_object) -> float:
	var prizes := 2.0 if main.is_ex_pokemon(p) else 1.0
	var evolved := 0.0 if main.is_basic_pokemon(p) else 25.0
	return prizes * 100.0 + evolved + float(p.attached_energies.size()) * 15.0

func _cpu_score_potion() -> float:
	return _cpu_score_heal_item(20, false)

# OLD ISSUE 373: a heal item is spent when it rescues a Pokémon from a Knock Out (or nearly so); otherwise it is held.
func _cpu_score_heal_item(amount: int, costs_energy: bool) -> float:
	var act = main.opponent_active_pokemon
	if act == null: return 0.0
	var pool: Array = get_all_cpu_field_pokemon()
	if costs_energy:
		pool = pool.filter(func(p): return not p.attached_energies.is_empty())
	var best = cpu_pick_heal_target(pool, amount)
	if best == null: return -50.0
	# ISSUE #576: a Benched Pokémon the heal rescues - from the player's Bench damage, or as the next Active behind a doomed one.
	if best != act:
		var why := _cpu_bench_heal_rescue(best, mini(amount, best.get_max_hp() - best.current_hp))
		if why != "":
			return 70.0
	var threats := evaluate_ko_threats()
	# OLD ISSUE 375 LOOKAHEAD: heal when it turns "KO'd by their reply" into "survives" — and only then.
	if best == act and CpuWeights.on("rule.lookahead") and CpuWeights.g("look.heal", 1.0) > 0.0:
		var hv: float = _la().heal_value(mini(amount, act.get_max_hp() - act.current_hp)) * CpuWeights.g("look.heal", 1.0)
		if hv > CpuWeights.g("look.heal_min", 40.0):
			return clampf(40.0 + hv * 0.2, 40.0, 90.0)
	if best == act and bool(threats.get("cpu_active_guaranteed_ko", false)):
		if not bool(threats.get("cpu_active_dies_to_status", false)) and _cpu_heal_prevents_ko(act, mini(amount, act.get_max_hp() - act.current_hp)):
			return 85.0
		return -50.0                                        # doesn't save it — keep the card
	var missing: int = best.get_max_hp() - best.current_hp
	if missing >= amount and best == act and bool(threats.get("cpu_active_potential_ko", false)):
		return 45.0
	if missing >= amount * 2 and not costs_energy:
		return 32.0
	return -50.0

## ISSUE #539: the CPU holds an evolution card that can go on its Active right now (rules allow it this turn).
func _cpu_active_evolves_from_hand() -> bool:
	var act = main.opponent_active_pokemon
	if act == null:
		return false
	for c in main.opponent_hand:
		if c.metadata.get("supertype", "") != "Pokémon" or main.is_basic_pokemon(c):
			continue
		if act in main.get_valid_evolution_targets(c, true):
			return true
	return false

func _cpu_score_switch() -> float:
	if main.opponent_bench.size() == 0: return 0.0
	var act = main.opponent_active_pokemon
	if act == null: return 0.0
	# OLD ISSUE 373: Switch is the ONLY way out of Paralysis / Sleep, and a free way out of Confusion — that is where
	# a person spends it. For an ordinary retreat, keep it if the retreat itself is free.
	if act.special_condition in ["Paralyzed", "Asleep"] and (_bench_attacker_available() or evaluate_ko_threats().get("cpu_active_guaranteed_ko", false)):
		return 80.0
	if act.special_condition == "Confused" and _bench_attacker_available():
		return 60.0
	# ISSUE #366: one change of Active a turn. A Switch after a retreat / an earlier Switch (or a
	# retreat after this Switch -- see _cpu_active_changed_this_turn) just shuffles the same two
	# Pokémon back and forth.
	if main.opponent_retreated_this_turn or _cpu_active_changed_this_turn():
		return 0.0
	# ISSUE #539: an evolution in hand for the Active comes FIRST (it used to Switch Wartortle out in the early
	# Trainer pass, then evolve it on the Bench). The mid/late passes look at Switch again on the evolved board.
	if _cpu_active_evolves_from_hand():
		return 0.0
	invalidate_cpu_evaluation()
	var cpu_eval = get_cpu_evaluation()
	if evaluate_retreat_reasons(cpu_eval):
		if main.get_retreat_cost(act) == 0 and not main.opponent_retreated_this_turn:
			return 0.0
		# ISSUE #366: the same "is the swap worth anything" test the retreat itself has to pass.
		var act_data: Dictionary = cpu_eval["pokemon_data"].get(act.get_instance_id(), {})
		var gain: bool = _retreat_improves_survival() or _offensive_retreat_target() != null \
			or (not act_data.get("can_attack", false) and _bench_attacker_available()) \
			or cpu_eval.get("cpu_active_guaranteed_ko", false)
		if not gain:
			return 0.0
		return 70.0
	return 0.0

# ============================ ISSUE #493: SITUATIONAL SCORES FOR BLIND-PLAYED TRAINERS ============================
# The autotester's CPU-usage report showed these played on ~100% of the turns they were legal. Each had a FLAT score
# above the play threshold (29.9), so the CPU spent them whether they helped or not: an Energy moved for nothing,
# Warp Point pulling our own ready attacker out of the Active spot or freeing a Paralyzed Defending Pokémon, Weakness
# Guard on a Pokémon nobody can hit for Weakness, Sprout Tower cutting our own Colorless attacks. Each now reads the
# board the way a person would before spending the card.

## A Pokémon (either side) has an attack it can pay for right now.
func _cpu_mon_ready(p) -> bool:
	if p == null:
		return false
	for a in main.get_attacks_for_card(p):
		if get_unmet_energy_count(a, p) <= 0 and not main.is_attack_disabled(p, a.get("name", "")):
			return true
	return false

## `attacker`'s best expected damage to `target` with an attack it can pay for now or after one more Energy
## (its owner's attachment next turn).
func _cpu_threat_damage(attacker, target) -> int:
	if attacker == null or target == null:
		return 0
	var best := 0
	for a in main.get_attacks_for_card(attacker):
		if get_unmet_energy_count(a, attacker) > 1:
			continue
		var ex := int(main.attack_effects.estimate_attack_damage_range(a, attacker, target).get("expected", 0))
		if ex > 0:
			ex = int(main.calculate_final_damage(ex, attacker.get_effective_types(), target, attacker).get("damage", ex))
		best = maxi(best, ex)
	return best

## Energy Switch (ecard2-120, ex1-82, ex6-90, ex10-84, ex16-75): the one basic-Energy move that brings a Pokémon
## closer to an attack it can't pay for yet, taken from a Pokémon that doesn't need it - the same planner the
## Energy-moving Powers use. {} = no move worth a card. A dry run: the board is restored exactly (order included).
func cpu_energy_switch_plan() -> Dictionary:
	var mons: Array = get_all_cpu_field_pokemon()
	var snap := {}
	var locs := {}
	for p in mons:
		snap[p] = p.attached_energies.duplicate()
		for e in p.attached_energies:
			locs[e] = e.current_location
	var pool := func(p): return p.attached_energies.filter(func(e): return main.attack_effects.gym1_is_basic_energy(e))
	var moves: Array = main.powers_and_bodies.r4_cpu_plan_energy_moves(mons, pool, 1)
	for p in snap:
		p.attached_energies.assign(snap[p])
	for e in locs:
		e.current_location = locs[e]
	return moves[0] if not moves.is_empty() else {}

func _cpu_score_energy_switch() -> float:
	var plan := cpu_energy_switch_plan()
	if plan.is_empty():
		return -100.0
	return 65.0 if plan["to"] == main.opponent_active_pokemon else 42.0

## Warp Point (ecard1-152, ex4-85, ex10-93, ex14-84, gym2-126): the player swaps their Active for a Benched Pokémon
## of THEIR choice, then we must swap ours if we have a Bench. Worth a card when our own switch is wanted (the Switch
## reasoning: a Special Condition, about to be Knocked Out, a better attacker waiting) and/or it strands their only
## ready attacker on the Bench. It counts against the card when it frees their Active from a Special Condition, or
## drags our own ready attacker out of the Active spot for nothing.
func _cpu_score_warp_point() -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null:
		return -100.0
	var s := 0.0
	if not main.opponent_bench.is_empty():
		var own := _cpu_score_switch()
		if own > 0.0:
			s += own
		elif _cpu_mon_ready(me):
			s -= 60.0
		else:
			s -= 10.0
	if foe != null and not main.player_bench.is_empty():
		if foe.special_condition != "" or foe.is_poisoned or foe.is_burned:
			s -= 50.0
		elif _cpu_mon_ready(foe) and not main.player_bench.any(func(bp): return _cpu_mon_ready(bp)):
			s += 40.0
	if s > CPU_TRAINER_PLAY_THRESHOLD:
		print("ISSUE #493 FIX ACTIVE: Warp Point worth playing (", int(s), ")")
	return s if s > 0.0 else -100.0

## Weakness Guard (ecard2-141, always put on our Active): only when the Defending Pokémon hits that Weakness - by how
## much damage it saves, most when it turns a Knock Out into a survival.
func _cpu_score_weakness_guard() -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null or me.temporary_weakness == "NONE_ECARD2_WEAKNESS_GUARD":
		return -100.0
	var before := _cpu_threat_damage(foe, me)
	var saved: String = me.temporary_weakness
	me.temporary_weakness = "NONE_ECARD2_WEAKNESS_GUARD"
	var after := _cpu_threat_damage(foe, me)
	me.temporary_weakness = saved
	# A Knock Out it stops is worth the card however few points that takes (Bubble 20 into a 20 HP Charmander).
	if before >= me.current_hp and after < me.current_hp:
		print("ISSUE #493 FIX ACTIVE: Weakness Guard stops a Knock Out on ", me.metadata.get("name", ""))
		return 80.0
	if before - after < 20 or after >= me.current_hp:
		return -100.0   # saves too little, or it's Knocked Out with or without the Weakness
	print("ISSUE #493 FIX ACTIVE: Weakness Guard saves ", before - after, " damage on ", me.metadata.get("name", ""))
	return 40.0 + float(before - after) * 0.2

## Sprout Tower (neo1-97): every Colorless Pokémon's attacks do 30 less - a wall against their Colorless Active,
## a handicap on ours.
func _cpu_score_sprout_tower() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var mine := 0
	var theirs := 0
	for p in get_all_cpu_field_pokemon():
		if "Colorless" in p.get_effective_types(): mine += 1
	for p in main.card_ops.get_all_pokemon_in_play(false):
		if "Colorless" in p.get_effective_types(): theirs += 1
	var s := 8.0 * float(theirs - mine)
	if main.player_active_pokemon != null and "Colorless" in main.player_active_pokemon.get_effective_types():
		s += 45.0
	if main.opponent_active_pokemon != null and "Colorless" in main.opponent_active_pokemon.get_effective_types():
		s -= 60.0
	if main.current_stadium_card != null:
		s += 10.0   # also removes the player's Stadium
	if s > CPU_TRAINER_PLAY_THRESHOLD:
		print("ISSUE #493 FIX ACTIVE: Sprout Tower worth playing (", int(s), ")")
	return s if s > CPU_TRAINER_PLAY_THRESHOLD else -50.0

# OLD ISSUE 373: Energy Search / Lady Outing / Mr. Stone's Project — worth playing when the board is short of Energy the
# hand can't supply (a Supporter has to beat the other Supporters on that basis). `n` = cards fetched.
func _cpu_score_energy_fetch(n: int, supporter: bool) -> float:
	if not main.opponent_deck.any(func(c): return c.metadata.get("supertype", "") == "Energy" and "Basic" in c.metadata.get("subtypes", [])):
		return -100.0
	var hand_e: int = main.opponent_hand.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
	var need := 0
	for p in get_all_cpu_field_pokemon():
		need += main.powers_and_bodies._cpu_unmet_energy(p)
	# ISSUE #555 (user's rule): Energy Search is basically always played - no reason to sit on it - unless the deck is
	# running thin. prizes = the CPU's Prize cards left; deck > prizes*10: always. deck < prizes*10 - 10: only when the
	# Energy is needed (the Active can't attack, or nothing would be attached this turn). In between: play unless the
	# deck is at risk of running out this match (about 3 cards a Prize still to take, plus a margin).
	if not supporter and n == 1:
		var prizes: int = maxi(1, main.opponent_prize_cards.size())
		var deck_n: int = main.opponent_deck.size()
		var act = main.opponent_active_pokemon
		var needed: bool = (act != null and not _cpu_mon_ready(act)) or (hand_e == 0 and not main.opponent_energy_played_this_turn)
		var verdict := ""
		if deck_n > prizes * 10:
			verdict = "always"
		elif deck_n < prizes * 10 - 10:
			verdict = "needed" if needed else "hold"
		else:
			verdict = "always" if (needed or deck_n >= prizes * 3 + 8) else "hold"
		if verdict == "hold":
			return -50.0
		return 75.0 if needed else 55.0
	# CPU v2 (user, 2026-11-14): Energy Search with three Energy already in hand. When the hand's Energy covers every
	# cost the board is building towards, hold it for the turn an Energy is really missing.
	if CpuWeights.on("rule.energy_tryon"):
		var best_fv := 0.0
		var seen := {}
		for c in main.opponent_deck:
			if c.metadata.get("supertype", "") == "Energy" and "Basic" in c.metadata.get("subtypes", []) and not seen.has(c.metadata.get("name", "")):
				seen[c.metadata.get("name", "")] = true
				best_fv = maxf(best_fv, cpu_energy_fetch_value(c))
		if best_fv <= 0.0 and hand_e >= 1:
			return 18.0 if not supporter else 5.0
		if best_fv > 0.0:
			var v2 := 30.0 + best_fv + (20.0 if hand_e == 0 and not main.opponent_energy_played_this_turn else 0.0)
			return clampf(v2 - (10.0 if supporter else 0.0), 15.0, 80.0)
	# OLD ISSUE 375 LAB FINDING: playing Energy Search beat holding it (z +3.8, n 3,399) — it scored 20-25, under the play
	# threshold, whenever Energy was already in hand. Banking Energy and thinning the deck is worth a card.
	var es_fix: bool = CpuWeights.on("rule.trainer_value_fix") and not supporter
	if need <= 0:
		return (CpuWeights.g("trainer.energy_fetch_idle", 32.0) if es_fix else 20.0) if not supporter else 10.0
	var short := need - hand_e
	var v := 25.0 + (CpuWeights.g("trainer.energy_fetch_bonus", 10.0) if es_fix else 0.0)
	if hand_e == 0 and not main.opponent_energy_played_this_turn: v += 45.0
	elif short > 0: v += minf(float(short), float(n)) * 12.0
	if supporter: v -= 10.0
	return clampf(v, 15.0, 75.0)

# OLD ISSUE 373: a Fossil is worth benching when its evolution is in hand (or still in the deck); otherwise it is
# only a bench token.
func _cpu_score_fossil(card: card_object) -> float:
	if main.opponent_bench.size() >= main.get_max_bench_size():
		return -100.0
	var fname: String = card.metadata.get("name", "")
	if main.opponent_hand.any(func(c): return _ef(c) == _pn(fname)):
		return 75.0
	if main.opponent_deck.any(func(c): return _ef(c) == _pn(fname)) and main.opponent_bench.size() < 4:
		return 40.0
	return _cpu_score_clefairy_doll()

func _cpu_score_clefairy_doll() -> float:
	return _cpu_score_bench_insurance(40.0)


# ISSUE #373: Recycle is only as good as the best card in the discard it can put back on top (never another
# Recycle), and the coin halves it. TWEAKABLE: RECYCLE_KEEP_FLOOR -- a keep value at or under this is a card
# a person wouldn't spend Recycle (and their next draw) on.
const RECYCLE_KEEP_FLOOR := 40.0
func _cpu_score_recycle() -> float:
	var pool: Array = cpu_recycle_candidates()
	if pool.is_empty():
		return -100.0
	var best := -INF
	for c in pool:
		best = maxf(best, cpu_rank_keep_value(c))
	var v: float = clampf(best - RECYCLE_KEEP_FLOOR, -100.0, 60.0)
	return v

## ISSUE #373: the discard-pile cards Recycle could usefully return -- anything but a Recycle.
func cpu_recycle_candidates() -> Array:
	return main.opponent_discard_pile.filter(func(c): return c.metadata.get("name", "") != "Recycle")

# OLD ISSUE 375: bench tokens / bluffs are insurance — a person plays one when losing the Active would leave them with
# nothing (0-1 Benched Pokémon), not as filler. The old 20 was under the play threshold, so they were never played.
func _cpu_score_bench_insurance(value: float) -> float:
	if main.opponent_bench.size() >= main.get_max_bench_size():
		return -100.0
	if main.opponent_bench.is_empty():
		return value
	if main.opponent_bench.size() == 1:
		return value - 6.0
	return -100.0


## OLD ISSUE 375: can the CPU's Active actually attack this turn (status, Energy)?
func _cpu_active_can_attack() -> bool:
	var me = main.opponent_active_pokemon
	if me == null or main.turn_number <= 1 or me.special_condition in ["Paralyzed", "Asleep"]:
		return false
	for a in main.get_attacks_for_card(me):
		if get_unmet_energy_count(a, me) == 0 and not main.is_attack_disabled(me, a.get("name", "")):
			return true
	return false


# OLD ISSUE 375: Town Volunteers — shuffle 5 Pokémon / basic Energy from the discard pile back into the deck.
func _cpu_score_town_volunteers() -> float:
	var n := 0
	for c in main.opponent_discard_pile:
		var st: String = c.metadata.get("supertype", "")
		if st == "Pokémon" or (st == "Energy" and "Basic" in c.metadata.get("subtypes", [])):
			n += 1
	if n >= 3 and main.opponent_deck.size() <= 20: return 45.0
	if n >= 5: return 32.0
	return 15.0


# OLD ISSUE 375: Energy Root — +20 HP (no Poké-Powers/Bodies). Best when 20 HP takes the Active out of KO range.
func _cpu_score_energy_root() -> float:
	var me = main.opponent_active_pokemon
	if me == null or main.is_ex_pokemon(me) or not me.attached_cards.is_empty() or "Dark" in me.metadata.get("name", ""):
		return 10.0
	if not me.metadata.get("abilities", []).is_empty():
		return 10.0   # it would switch off the Pokémon's own Power / Body
	var hit := _player_effective_damage_against(me, true)
	if hit >= me.current_hp and hit < me.current_hp + 20:
		return 55.0
	return 32.0


# OLD ISSUE 375: Computer Error / Thought Wave Machine end the turn — only when the CPU can't attack anyway.
func _cpu_score_turn_ender(strips_energy: bool) -> float:
	if _cpu_active_can_attack():
		return -100.0
	if strips_energy:
		var foe = main.player_active_pokemon
		return 45.0 if foe != null and foe.attached_energies.size() >= 2 else 15.0
	return 40.0 if main.opponent_hand.size() <= 4 and main.opponent_deck.size() > 8 else 15.0


# OLD ISSUE 375: Magnifier — ignore Resistance for this turn's attack.
func _cpu_score_magnifier() -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null or not _cpu_active_can_attack():
		return -100.0
	var my_types: Array = me.get_effective_types()
	for r in foe.metadata.get("resistances", []):
		if r.get("type", "") in my_types:
			return 40.0
	return 10.0


# OLD ISSUE 375: Crystal Shard — the holder becomes Colorless: worth it when the opponent's Active hits our Weakness.
func _cpu_score_crystal_shard() -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null or not me.attached_cards.is_empty():
		return 10.0
	var foe_types: Array = foe.get_effective_types()
	for w in me.metadata.get("weaknesses", []):
		if w.get("type", "") in foe_types:
			return 45.0
	return 10.0


# OLD ISSUE 375: Mysterious Shard — the holder takes nothing from Pokémon-ex attacks next turn.
func _cpu_score_mysterious_shard() -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null or main.is_ex_pokemon(me) or not me.attached_cards.is_empty():
		return 10.0
	return 55.0 if main.is_ex_pokemon(foe) else 10.0

# CPU plays highest-priority trainer cards (Bill first)
func cpu_phase_play_trainer_cards_priority() -> void:
	await main.settle_after_draw()   # ISSUE #346
	# Check trainer lock (Psyduck Headache)
	if main.trainer_effects.opponent_trainer_locked:
		print("CPU: Trainer cards locked this turn (Headache)")
		return
	# A scripted tutorial turn (Tutorial_Director.NEWBY_CPU_PLAN) plays exactly its Trainers.
	if main.tutorial.cpu_scripted():
		var scripted = main.tutorial.cpu_next_card("trainers")
		while scripted != null:
			await main.trainer_effects.play_trainer_card(scripted, true)
			if main._should_bail(): return
			scripted = main.tutorial.cpu_next_card("trainers")
		return
	var played = true
	while played:
		played = false
		var best_card: card_object = null
		var best_score: float = CPU_TRAINER_PLAY_THRESHOLD   # OLD ISSUE 375: was a hard-coded 29.9 (the tunable never applied)
		# MATCH EFFECT: trainer_discard_cost — demand more value when each trainer costs cards
		best_score += 10.0 * main.match_effects.trainer_discard_cost(true)

		var trainer_scores = {}
		for card in main.opponent_hand:
			if not main.trainer_effects.is_trainer_card(card): continue
			if card.uid == LASS_UID: continue  # ISSUE #76: Lass is held back until cpu_phase_play_lass_last()
			var score = cpu_score_trainer_for_play(card)  # OLD ISSUE 373
			trainer_scores[card] = score
			if score > best_score:
				best_score = score
				best_card = card

		# OLD ISSUE 375 branch replay: play a different (playable) Trainer, or none, instead.
		var _t_opts: Array = [null]
		for _tc in trainer_scores:
			if main.trainer_effects.validate_trainer_can_be_played(_tc, true) == "":
				_t_opts.append(_tc)
		if best_card == null or best_card in _t_opts:
			var _t_pick := CpuWeights.branch_point("trainer", _t_opts.size(), _t_opts.find(best_card),
				_t_opts.map(func(c): return "none" if c == null else c.metadata.get("name", "")))
			if _t_pick != _t_opts.find(best_card):
				best_card = _t_opts[_t_pick]
				_branch_note()
				if best_card != null:
					trainer_scores[best_card] = trainer_scores.get(best_card, 0.0)

		if best_card != null:
			# Validate the card can actually be played before committing
			var validation_error = main.trainer_effects.validate_trainer_can_be_played(best_card, true)
			if validation_error != "":
				print("CPU: Would play " + best_card.metadata["name"] + " (Score: " + str(int(trainer_scores[best_card])) + ") but cannot — " + validation_error)
				# Skip this card and continue looking
				# Mark it so we don't try it again this loop
				main.opponent_hand.erase(best_card)
				main.opponent_hand.append(best_card)  # Move to end
				break
			print("CPU playing trainer card " + best_card.metadata["name"] + " (Score: " + str(int(trainer_scores[best_card])) + ")")
			var _was_replacer := cpu_is_hand_replacer(best_card)
			if await _cpu_bench_before_wipe(best_card):
				if main._should_bail(): return
				# The bench changed (a Basic for a Stage 1 in hand?) - score Oak again before throwing the hand away.
				if cpu_score_trainer_for_play(best_card) <= CPU_TRAINER_PLAY_THRESHOLD:
					print("CPU v2: not playing ", best_card.metadata["name"], " after all - the new bench makes the hand worth keeping")
					played = true
					continue
			if main._should_bail(): return
			await main.trainer_effects.play_trainer_card(best_card, true)
			if main._should_bail(): return
			if main.opponent_turn_force_end:
				return  # turn was force-ended by a trainer card; let the orchestrator wrap up
			if _was_replacer:
				cpu_undeveloped_draw = true   # ISSUE #398: develop the new hand before another Oak
				cpu_replacers_this_turn += 1  # CPU v2: a second one this turn only into a dead hand
			played = true
		elif not trainer_scores.is_empty():
			for card in trainer_scores:
				print("CPU: Not playing " + card.metadata["name"] + " (Score: " + str(int(trainer_scores[card])) + ") — below the threshold (" + str(int(best_score)) + ") to be worth using this turn")

# CPU re-evaluates and plays remaining trainer cards
func cpu_phase_play_trainer_cards_remaining() -> void:
	await main.settle_after_draw()   # ISSUE #346
	if main.tutorial.cpu_scripted():
		return   # a scripted tutorial turn played its Trainers in the priority phase
	# Check trainer lock (Psyduck Headache)
	if main.trainer_effects.opponent_trainer_locked:
		return
	var played = true
	while played:
		played = false
		var best_card: card_object = null
		var best_score: float = CPU_TRAINER_PLAY_THRESHOLD   # OLD ISSUE 375: was a hard-coded 29.9 (the tunable never applied)
		# MATCH EFFECT: trainer_discard_cost — demand more value when each trainer costs cards
		best_score += 10.0 * main.match_effects.trainer_discard_cost(true)

		for card in main.opponent_hand:
			if not main.trainer_effects.is_trainer_card(card): continue
			if card.uid == LASS_UID: continue  # ISSUE #76: Lass is held back until cpu_phase_play_lass_last()
			var score = cpu_score_trainer_for_play(card)  # OLD ISSUE 373
			if score > best_score:
				best_score = score
				best_card = card

		if best_card != null:
			# Validate the card can actually be played before committing
			var validation_error = main.trainer_effects.validate_trainer_can_be_played(best_card, true)
			if validation_error != "":
				print("CPU: Would play " + best_card.metadata["name"] + " (Score: " + str(int(best_score)) + ") but cannot — " + validation_error)
				break
			print("CPU playing trainer card " + best_card.metadata["name"] + " (Score: " + str(int(best_score)) + ") [post-energy/retreat re-check]")
			var _was_replacer := cpu_is_hand_replacer(best_card)
			if await _cpu_bench_before_wipe(best_card):
				if main._should_bail(): return
				# The bench changed (a Basic for a Stage 1 in hand?) - score Oak again before throwing the hand away.
				if cpu_score_trainer_for_play(best_card) <= CPU_TRAINER_PLAY_THRESHOLD:
					print("CPU v2: not playing ", best_card.metadata["name"], " after all - the new bench makes the hand worth keeping")
					played = true
					continue
			if main._should_bail(): return
			await main.trainer_effects.play_trainer_card(best_card, true)
			if main._should_bail(): return
			if main.opponent_turn_force_end:
				return  # turn was force-ended by a trainer card; let the orchestrator wrap up
			if _was_replacer:
				# ISSUE #398 (retest): stop here so the orchestrator evolves / benches / attaches with the new hand
				# before any further Trainer - it used to loop straight into a second Oak.
				cpu_undeveloped_draw = true
				cpu_replacers_this_turn += 1  # CPU v2
				return
			played = true

# ISSUE #76 FIX: Lass is played LAST, after every other action of the turn has resolved (powers,
# evolutions, bench plays, every other trainer, energy attachment, retreats) and immediately before
# the attack. Playing it earlier throws away the CPU's own Trainers before it has had the chance to
# use them — e.g. holding Energy Search, Pokemon Trader and Bill, it should spend all three first
# and only then force the shuffle.
func cpu_phase_play_lass_last() -> void:
	if main.trainer_effects.opponent_trainer_locked or main.tutorial.cpu_scripted():
		return
	var lass_card: card_object = null
	for card in main.opponent_hand:
		if card.uid == LASS_UID:
			lass_card = card
			break
	if lass_card == null:
		return

	var threshold = 29.9
	# MATCH EFFECT: trainer_discard_cost — demand more value when each trainer costs cards
	threshold += 10.0 * main.match_effects.trainer_discard_cost(true)
	var score = cpu_score_trainer_card(lass_card)
	if score <= threshold:
		return

	var validation_error = main.trainer_effects.validate_trainer_can_be_played(lass_card, true)
	if validation_error != "":
		return

	await main.trainer_effects.play_trainer_card(lass_card, true)

# CPU search deck helpers
func cpu_search_deck_for_best_card(deck: Array) -> card_object:
	# Priority: draw trainers > evolution cards > energy > basic pokemon
	var explored = CpuWeights.explore_pick(deck)
	if explored != null:
		return explored
	# CPU v2 (user, 2026-11-14): the card the board needs right now (never Bill when anything else is wanted).
	if CpuWeights.on("rule.v2_search") and not deck.is_empty():
		return cpu_pick_by_need(deck)
	var best: card_object = null
	var best_score = -1.0
	for card in deck:
		var score = 0.0
		var name = card.metadata.get("name", "").to_lower()
		if name == "bill": score = 100.0
		elif name == "professor oak" and main.opponent_hand.size() <= 3: score = 90.0
		elif card.metadata.get("supertype", "").to_lower() == "pokémon" and not main.is_basic_pokemon(card):
			var targets = main.get_valid_evolution_targets(card, true)
			if targets.size() > 0: score = 80.0
		elif card.metadata.get("supertype", "").to_lower() == "energy": score = 50.0
		elif main.is_basic_pokemon(card) and main.opponent_bench.size() < 3: score = 40.0
		score += cpu_synergy_bonus(card) + cpu_counter_bonus(card)   # OLD ISSUE 375: learned card synergy / counters
		if score > best_score:
			best_score = score
			best = card
	return best

func cpu_search_deck_for_best_pokemon(pokemon_list: Array) -> card_object:
	var explored = CpuWeights.explore_pick(pokemon_list)
	if explored != null:
		return explored
	var best: card_object = null
	var best_score = -1.0
	for card in pokemon_list:
		var score = 0.0
		if not main.is_basic_pokemon(card):
			var targets = main.get_valid_evolution_targets(card, true)
			if targets.size() > 0: score = 80.0
			else: score = 20.0
		else:
			var result = evaluate_opponents_start_setup_pokemon_choices(card, main.opponent_hand)
			score = result.get("total_score", 0) / 10.0
		score += cpu_synergy_bonus(card) + cpu_counter_bonus(card)   # OLD ISSUE 375: learned card synergy / counters
		if CpuWeights.on("rule.v2_search"):
			score += float(cpu_card_need(card)["v"])   # CPU v2: what the board needs right now comes first
		if score > best_score:
			best_score = score
			best = card
	return best

######################################################################################################################################################
############################################ SHARED CPU DECISION LIBRARY (Workstream A) ##############################################################
######################################################################################################################################################
# Canonical, human-like ranking helpers reused by ALL card effects so the opponent never "just picks the
# first option." Effect code should call these via main.cpu_ai.* instead of taking pool[0] / bench[0] / a
# trivial lambda. Convention: HIGHER score = more valuable to the CPU (except cpu_get_discard_priority, which
# returns the cards it is most willing to GIVE UP first). Per-card synergy tuning goes in
# cpu_decision_override() — filled in incrementally during manual playtesting.

# Additive per-card nudge for specific synergies discovered during playtesting. Default 0.0.
# Positive = value this card MORE in the given context; negative = less. `context` is a short tag such as
# "keep", "discard", "snipe". Add `match card.uid:` entries here as perfect-combo cases are found in testing.
func cpu_decision_override(_card: card_object, _context: String) -> float:
	# OLD ISSUE 373: combo pieces a person holds on to (contexts "keep" and "discard" are both higher = keep).
	if _card == null or not (_context in ["keep", "discard"]):
		return 0.0
	var uid := _card.uid.to_lower()
	var cname: String = _card.metadata.get("name", "")
	var field: Array = get_all_cpu_field_pokemon()
	var has_power := func(power: String) -> bool:
		return field.any(func(p): return p.metadata.get("abilities", []).any(func(ab): return ab.get("name", "") == power))
	# Rare Candy / Pokémon Breeder: gold while a Stage 2 line is alive.
	if uid in ["ex2-88", "ex9-83", "ex13-90", "pop5-7", "base1-76"]:
		var s2_alive: bool = main.opponent_hand.any(func(c): return "Stage 2" in c.metadata.get("subtypes", []) and cpu_evolution_line_state(c) >= 1) 			or main.opponent_deck.any(func(c): return "Stage 2" in c.metadata.get("subtypes", []) and field.any(func(p): return main.is_basic_pokemon(p) and main.trainer_effects._basic_matches_stage2(p, c)))
		return 45.0 if s2_alive else 0.0
	# Double Colorless / multi-type Energy: two cards' worth of Energy.
	if cname in ["Double Colorless Energy", "Rainbow Energy", "Multi Energy", "Double Rainbow Energy"]:
		return 15.0
	# Pokémon Center with a Damage Swap engine (or a big Energy-free wall) in play.
	if uid in ["base1-85", "basep-40", "ecard1-145"] and has_power.call("Damage Swap"):
		return 30.0
	# Scoop Up family with a high-HP Pokémon in play.
	if uid in ["base1-78", "neo1-98", "ecard1-151", "ex6-99", "ex11-100"] and field.any(func(p): return p.get_max_hp() >= 100):
		return 15.0
	# Rain Dance / Energy Trans: their Energy type is the engine.
	if _card.metadata.get("supertype", "") == "Energy":
		if has_power.call("Rain Dance") and "Water" in main.get_energy_provided_by_card(_card): return 20.0
		if has_power.call("Energy Trans") and "Grass" in main.get_energy_provided_by_card(_card): return 15.0
	# Answers a person holds for the right moment even when they do nothing this turn.
	if cname in ["Gust of Wind", "Pokémon Reversal", "Double Gust", "Warp Point"]:
		return 25.0
	if cname in ["Super Energy Removal", "Energy Removal", "Energy Removal 2", "Super Energy Removal 2", "PlusPower", "Defender", "Switch", "Full Heal"]:
		return 12.0
	# Draw / search cards are worth holding for the turn the hand runs dry.
	if CPU_DRAW_CARDS.has(uid) or uid in ["base1-91", "base1-71", "base1-74", "ex6-88", "ex14-73"]:
		return 15.0
	return 0.0

# OLD ISSUE 375 (learned synergy): how much `card` fits what the CPU already has — summed from the self-play synergy
# table (CpuWeights.synergy(): pairs that win more together than apart) over its Pokémon in play (full weight) and the
# rest of its hand (half weight). Scaled by the tunable "search.synergy". 0 when no table is loaded.
func cpu_synergy_bonus(card: card_object) -> float:
	if card == null:
		return 0.0
	var table: Dictionary = CpuWeights.synergy()
	if table.is_empty():
		return 0.0
	var row = table.get(card.uid.to_lower(), null)
	if not (row is Dictionary) or row.is_empty():
		return 0.0
	var seen := {card.uid.to_lower(): true}
	var total := 0.0
	for p in get_all_cpu_field_pokemon():
		var u: String = p.uid.to_lower()
		if not seen.has(u):
			seen[u] = true
			total += float(row.get(u, 0.0))
	for c in main.opponent_hand:
		var u2: String = c.uid.to_lower()
		if not seen.has(u2):
			seen[u2] = true
			total += 0.5 * float(row.get(u2, 0.0))
	return clampf(total * CpuWeights.g("search.synergy", 1.0), -40.0, 40.0)

# ───────────── OLD ISSUE 375: LEARNED MATCHUPS (self-play) ─────────────
# Live relations between two Pokémon — the "why" facts the learner combines with card traits. The autotester records
# exactly these for training (Autotest_Runner tune mode), so play and training always agree.
func cpu_rel_features(me: card_object, foe: card_object) -> Array:
	var out: Array = []
	if me == null or foe == null:
		return out
	var my_types: Array = me.get_effective_types()
	var foe_types: Array = foe.get_effective_types()
	if foe.metadata.get("weaknesses", []).any(func(x): return x.get("type", "") in my_types): out.append("hits_weak")
	if me.metadata.get("weaknesses", []).any(func(x): return x.get("type", "") in foe_types): out.append("is_weak")
	if foe.metadata.get("resistances", []).any(func(x): return x.get("type", "") in my_types): out.append("resisted")
	if me.metadata.get("resistances", []).any(func(x): return x.get("type", "") in foe_types): out.append("resists")
	if _cpu_max_printed_vs(me, foe) >= foe.current_hp: out.append("i_ohko")
	if _cpu_max_printed_vs(foe, me) >= me.current_hp: out.append("they_ohko")
	if me.current_hp >= foe.current_hp * 1.5: out.append("hp_adv")
	elif me.current_hp * 1.5 <= foe.current_hp: out.append("hp_dis")
	if foe.special_condition != "" or foe.is_poisoned or foe.is_burned: out.append("foe_status")
	return out

## Best damage any of a's attacks could do to d (Energy not required — what the matchup threatens).
func _cpu_max_printed_vs(a: card_object, d: card_object) -> int:
	var best := 0
	for atk in a.metadata.get("attacks", []):
		var mx := int(main.attack_effects.estimate_attack_damage_range(atk, a, d).get("max", 0))
		if mx > 0:
			mx = int(main.calculate_final_damage(mx, a.get_effective_types(), d, a).get("damage", mx))
		best = maxi(best, mx)
	return best

## Learned value of `me` facing `foe` (~1.0 = a Knock Out's worth of swing per exchange). 0 with no learned table.
func cpu_learned_matchup(me: card_object, foe: card_object) -> float:
	var L: Dictionary = CpuWeights.learned()
	if L.is_empty() or me == null or foe == null:
		return 0.0
	var w: Dictionary = L.get("w", {})
	var cards: Dictionary = L.get("cards", {})
	var mf: Array = cards.get(me.uid.to_lower(), [])
	var ff: Array = cards.get(foe.uid.to_lower(), [])
	var s := 0.0
	for m in mf:
		for f in ff:
			s += float(w.get("A|%s|%s" % [m, f], 0.0))
	for r in cpu_rel_features(me, foe):
		s += float(w.get("R|" + r, 0.0))
		for f in ff:
			s += float(w.get("R|%s|%s" % [r, f], 0.0))
	return s

## Learned value of using `attack` (by `me`, the CPU's Active) on `foe` this turn — status vs big Pokémon, bench damage vs
## a Bench of stallers / Power holders, gust vs stranded attackers... 0 with no learned table or an unknown attack.
func cpu_learned_attack_value(me: card_object, attack: Dictionary, foe: card_object) -> float:
	var L: Dictionary = CpuWeights.learned()
	if L.is_empty() or me == null or foe == null:
		return 0.0
	var at: Array = L.get("attacks", {}).get(me.uid.to_lower() + "|" + String(attack.get("name", "")).to_lower(), [])
	if at.is_empty():
		return 0.0
	var w: Dictionary = L.get("w", {})
	var cards: Dictionary = L.get("cards", {})
	var ff: Array = cards.get(foe.uid.to_lower(), [])
	var bench_keep: Array = L.get("bench_traits", [])
	var bench := {}
	for b in main.player_bench:
		for tr in cards.get(b.uid.to_lower(), []):
			if tr in bench_keep:
				bench[tr] = true
	if main.player_bench.is_empty():
		bench["empty"] = true
	var rel := cpu_rel_features(me, foe)
	var s := 0.0
	for a in at:
		for f in ff:
			s += float(w.get("B|%s|%s" % [a, f], 0.0))
		for b in bench:
			s += float(w.get("BB|%s|%s" % [a, b], 0.0))
		for r in rel:
			s += float(w.get("BR|%s|%s" % [a, r], 0.0))
	return s

# OLD ISSUE 375 branch replay: the board when a lab branch fired (what the alternative choice is judged against).
func _branch_ctx() -> Dictionary:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	return {"turn": main.turn_number, "ahead": main.player_prize_cards.size() - main.opponent_prize_cards.size(),
		"me": me.uid.to_lower() if me != null else "", "foe": foe.uid.to_lower() if foe != null else "",
		"rel": cpu_rel_features(me, foe) if me != null and foe != null else [],
		"hand": main.opponent_hand.size(), "bench": main.opponent_bench.size(), "foe_bench": main.player_bench.size()}

func _branch_note() -> void:
	if CpuWeights.needs_branch_ctx():
		CpuWeights.branch_record["ctx"] = _branch_ctx()

# OLD ISSUE 375 LEARNED COUNTERS: the player's play style read from PUBLIC information (their Pokémon in play + discard pile),
# using the trait list shipped with the counter table — the same definitions the lab trains with (cpu_learner.opp_style).
func cpu_opp_style() -> Array:
	var tab: Dictionary = CpuWeights.counters()
	var traits: Dictionary = tab.get("traits", {})
	var seen := {}
	for p in main.card_ops.get_all_pokemon_in_play(false):
		seen[p.uid.to_lower()] = true
	for c in main.player_discard_pile:
		seen[c.uid.to_lower()] = true
	var trainers := 0
	var pokemon := 0
	var flags := {}
	for u in seen:
		var tr: Array = traits.get(u, [])
		if "super:trainer" in tr: trainers += 1
		if tr.any(func(x): return String(x).begins_with("stage:")): pokemon += 1
		if "stage:1" in tr or "stage:2" in tr: flags["opp:evolves"] = true
		if "atk:bench" in tr: flags["opp:bench_dmg"] = true
		if "power" in tr: flags["opp:powers"] = true
		if "atk:staller" in tr: flags["opp:stall"] = true
		if "hp:vhi" in tr: flags["opp:high_hp"] = true
	if trainers >= 3: flags["opp:trainers"] = true
	if pokemon >= 6: flags["opp:many_pokemon"] = true
	return flags.keys()

## How much `card` counters what the player has shown (card-vs-card table + trait-vs-style table). 0 with no table.
func cpu_counter_bonus(card: card_object) -> float:
	if card == null:
		return 0.0
	var tab: Dictionary = CpuWeights.counters()
	if tab.is_empty():
		return 0.0
	var uid := card.uid.to_lower()
	var total := 0.0
	var row = tab.get("cards", {}).get(uid, null)
	if row is Dictionary and not row.is_empty():
		var seen := {}
		for p in main.card_ops.get_all_pokemon_in_play(false):
			seen[p.uid.to_lower()] = true
		for c in main.player_discard_pile:
			seen[c.uid.to_lower()] = true
		for u in seen:
			total += float(row.get(u, 0.0))
	var style_tab: Dictionary = tab.get("style", {})
	if not style_tab.is_empty():
		var styles := cpu_opp_style()
		for tr in tab.get("traits", {}).get(uid, []):
			var srow = style_tab.get(tr, null)
			if srow is Dictionary:
				for s in styles:
					total += float(srow.get(s, 0.0))
	return clampf(total * CpuWeights.g("search.counter", 1.0), -40.0, 40.0)

# ───────────── OLD ISSUE 375 DEV: SHADOW CPU (what the CPU would do in the PLAYER's seat) ─────────────
# The CPU's code reads the opponent_* side, so the two sides' match data is swapped, the normal scoring functions are
# asked (nothing is executed), and the sides are swapped straight back — all in one frame, no awaits in between.
const _SHADOW_FIELDS := ["active_pokemon", "hand", "bench", "deck", "discard_pile", "prize_cards", "energy_played_this_turn",
	"retreated_this_turn", "attacked_this_turn", "energy_attach_count", "prizes_face_up", "blaine_double_attach_used",
	"turn_force_end"]

func _shadow_swap() -> void:
	for f in _SHADOW_FIELDS:
		var a = main.get("player_" + f)
		main.set("player_" + f, main.get("opponent_" + f))
		main.set("opponent_" + f, a)
	invalidate_cpu_evaluation()


func shadow_player_decisions() -> Dictionary:
	if main.player_active_pokemon == null or main.opponent_active_pokemon == null:
		return {}
	_shadow_swap()
	var out := {}
	out = _shadow_evaluate()
	_shadow_swap()   # always restored, whatever the evaluation returned
	return out


func _shadow_evaluate() -> Dictionary:
	var out := {}
	var me = main.opponent_active_pokemon   # (the player's Active, while swapped)
	var foe = main.player_active_pokemon
	var cpu_eval: Dictionary = build_cpu_evaluation()
	# Energy: the best (Pokémon, Energy) pair.
	if not main.opponent_energy_played_this_turn:
		var best_s := -INF
		for e in main.opponent_hand:
			if e.metadata.get("supertype", "") != "Energy":
				continue
			for p in get_all_cpu_field_pokemon():
				var pd: Dictionary = cpu_eval["pokemon_data"].get(p.get_instance_id(), {})
				var s := score_energy_pair(p, e, cpu_eval, pd)
				if s > best_s:
					best_s = s
					out["energy"] = {"energy": e.uid, "target": p.uid, "target_name": p.metadata.get("name", ""), "score": int(s)}
	# Retreat: would the CPU retreat, and into what?
	if not main.opponent_bench.is_empty() and not main.opponent_retreated_this_turn:
		var would: bool = evaluate_retreat_reasons(cpu_eval) and is_retreat_cost_worthwhile(cpu_eval) \
			and me.attached_energies.size() >= main.get_retreat_cost(me) and not (me.special_condition in ["Paralyzed", "Asleep"])
		var to = pick_best_bench_replacement(main.opponent_bench, foe, cpu_eval) if would else null
		out["retreat"] = {"would": would, "to": to.uid if to != null else "", "to_name": to.metadata.get("name", "") if to != null else ""}
	# Trainers: the CPU's score for each one in hand (played above the threshold).
	var trs: Array = []
	for c in main.opponent_hand:
		if main.trainer_effects.is_trainer_card(c):
			var s2 := cpu_score_trainer_for_play(c)
			trs.append({"uid": c.uid, "name": c.metadata.get("name", ""), "score": int(s2), "play": s2 > CPU_TRAINER_PLAY_THRESHOLD})
	out["trainers"] = trs
	# Bench: the best Basic and whether it clears the bench threshold.
	var best_b = null
	var best_bs := -INF
	for c in main.opponent_hand:
		if main.is_basic_pokemon(c):
			var bs: float = float(evaluate_opponents_start_setup_pokemon_choices(c, main.opponent_hand).get("total_score", 0))
			if bs > best_bs:
				best_bs = bs
				best_b = c
	if best_b != null:
		out["bench"] = {"uid": best_b.uid, "name": best_b.metadata.get("name", ""), "score": int(best_bs), "bench_size": main.opponent_bench.size()}
	# Evolution: the best pair.
	var best_ev := -INF
	for c in main.opponent_hand:
		for tgt in main.get_valid_evolution_targets(c, true):
			var r: Dictionary = evaluate_evolution_pair(c, tgt)
			if float(r.get("score", 0)) > best_ev:
				best_ev = float(r.get("score", 0))
				out["evolve"] = {"card": c.uid, "target": tgt.uid, "target_name": tgt.metadata.get("name", ""), "score": int(best_ev)}
	# Attack: the CPU's main attack terms (damage, KO, context, lookahead) for each usable attack.
	var atks: Array = []
	var types: Array = me.get_effective_types()
	for a in main.get_attacks_for_card(me):
		if get_unmet_energy_count(a, me) > 0 or main.is_attack_disabled(me, a.get("name", "")) or main.attack_effects.attack_unusable_reason(a, me) != "":
			continue
		var rng: Dictionary = main.attack_effects.estimate_attack_damage_range(a, me, foe)
		var mn := int(main.calculate_final_damage(rng["min"], types, foe, me).get("damage", 0))
		var ex := int(main.calculate_final_damage(rng["expected"], types, foe, me).get("damage", 0))
		var mx := int(main.calculate_final_damage(rng["max"], types, foe, me).get("damage", 0))
		var sc := float(ex) * 2.0
		if mn >= foe.current_hp:
			sc += 500.0
		elif mx >= foe.current_hp:
			sc += 200.0
		var effs: Array = main.attack_effects.parse_card_text_effects(a.get("text", ""), me.metadata.get("name", ""))
		# 2026-11-24: mirror cpu_phase_attack's drawback terms (overkill trim, Energy discard, recoil on a sure KO). Without
		# them the shadow claimed the CPU would Flamethrower a target Slash already KOs; the real scorer never does
		# (CPU_Scenarios sc_ko_*). Analyser-only - this function never picks a move.
		if mn >= foe.current_hp:
			sc -= (mn - foe.current_hp) * 0.5
		for e in effs:
			if e.get("type", "") == "energy_discard_self":
				var n := int(e.get("count", 1))
				sc -= 70.0 if n == -1 else n * 15.0
				if mn >= foe.current_hp:
					sc -= 50.0
			elif e.get("type", "") == "self_damage" and mn >= foe.current_hp:
				sc -= 20.0 * (0.5 if String(e.get("flip", "none")) != "none" else 1.0)
		sc += _cpu_attack_context_adjust(effs, mn, ex, foe.current_hp, evaluate_ko_threats(), main.get_attacks_for_card(me), main.get_attacks_for_card(me).find(a), String(a.get("text", "")).to_lower())
		if CpuWeights.on("rule.lookahead"):
			sc += _la().attack_value(a, me, foe)
		atks.append({"name": a.get("name", ""), "score": int(sc), "exp": ex})
	atks.sort_custom(func(x, y): return x["score"] > y["score"])
	out["attacks"] = atks
	return out

# ── CPU vs CPU (2026-11-21) ─────────────────────────────────────────────────────────────────────────────
# A SECOND CPU_AI instance (the autotester's --bot=cpu) plays the PLAYER's side: each step the two sides' match data
# is swapped, the real CPU decision functions pick the next action for "its" side, and the sides are swapped back.
# The bot then performs that action through the normal game controls. Its own instance, so the real CPU's per-turn
# memory (Oak count, search plan, stall streak...) is never touched. Prompts the action opens are still answered by
# the bot, steered to the target chosen here (`target`).
## TWEAKABLE: the most Trainer cards the mirror plays in one turn (a guard against a loop of failing plays).
const MIRROR_MAX_TRAINERS := 10

## The next thing to do: {"kind": "trainer"|"evolve"|"bench"|"energy"|"retreat"|"attack"|"end", "card", "target", "index"}.
## `tried`: card uids already attempted this turn (skipped). `trainers_played`: count this turn.
func mirror_next_action(tried: Dictionary, retreated: bool, trainers_played: int, playable: Dictionary, can_retreat_now: bool) -> Dictionary:
	if main.player_active_pokemon == null or main.opponent_active_pokemon == null:
		return {"kind": "end"}
	_shadow_swap()
	main.cpu_ai.invalidate_cpu_evaluation()
	var out: Dictionary = {}
	out = await _mirror_decide(tried, retreated, trainers_played, playable, can_retreat_now)
	_shadow_swap()
	attack_dry_run = false
	main.cpu_ai.invalidate_cpu_evaluation()
	return out


## `playable` (instance ids of the Trainers the rules let the player play now) and `can_retreat_now` are worked out by the
## bot BEFORE the swap - those checks read the player_* side.
func _mirror_decide(tried: Dictionary, retreated: bool, trainers_played: int, playable: Dictionary, can_retreat_now: bool) -> Dictionary:
	var me = main.opponent_active_pokemon   # (the player's Active while swapped)
	var foe = main.player_active_pokemon
	var cpu_eval: Dictionary = get_cpu_evaluation()
	var energy_done: bool = main.opponent_energy_played_this_turn
	# Trainers: "early" until the Energy is down, then "late" (Oak and friends wait for the attach, ISSUE #398).
	if trainers_played < MIRROR_MAX_TRAINERS:
		cpu_trainer_phase = "late" if energy_done else "early"
		var best_t = null
		var best_ts := CPU_TRAINER_PLAY_THRESHOLD
		for c in main.opponent_hand:
			if tried.has(c.get_instance_id()) or not playable.has(c.get_instance_id()):
				continue
			var s := cpu_score_trainer_for_play(c)
			if s > best_ts:
				best_ts = s
				best_t = c
		if best_t != null:
			return {"kind": "trainer", "card": best_t, "why": "score %d" % int(best_ts)}
	# Evolution: the CPU's best pair (kept below -200, CPU v2).
	if not main.powers_and_bodies.is_prehistoric_power_active():
		var best_e := {}
		for c in main.opponent_hand:
			if tried.has(c.get_instance_id()):
				continue
			for tgt in main.get_valid_evolution_targets(c, true):
				var r: Dictionary = evaluate_evolution_pair(c, tgt)
				if best_e.is_empty() or float(r.get("score", 0)) > float(best_e["score"]):
					best_e = {"card": c, "target": tgt, "score": float(r.get("score", 0))}
		if not best_e.is_empty() and float(best_e["score"]) >= -200.0:
			return {"kind": "evolve", "card": best_e["card"], "target": best_e["target"], "why": "score %d" % int(best_e["score"])}
	# Bench: the CPU's bench thresholds (cpu_phase_bench_play).
	if main.opponent_bench.size() < main.get_max_bench_size():
		var th := {0: -999, 1: int(CpuWeights.g("bench.threshold_1", 100.0)), 2: int(CpuWeights.g("bench.threshold_2", 200.0)),
			3: int(CpuWeights.g("bench.threshold_3", 350.0)), 4: int(CpuWeights.g("bench.threshold_4", 500.0))}
		var need: int = int(th.get(main.opponent_bench.size(), 9999))
		if not _cpu_active_can_attack() and not main.opponent_hand.any(func(c): return c.metadata.get("supertype", "") == "Energy"):
			need = mini(need, int(CpuWeights.g("bench.stranded_threshold", 150.0)))
		var best_b = null
		var best_bs := -INF
		for c in main.opponent_hand:
			if tried.has(c.get_instance_id()) or not main.is_basic_pokemon(c):
				continue
			var bs: float = float(evaluate_opponents_start_setup_pokemon_choices(c, main.opponent_hand).get("total_score", 0)) + 2.0 * cpu_counter_bonus(c)
			if bs > best_bs:
				best_bs = bs
				best_b = c
		if best_b != null and best_bs >= need:
			return {"kind": "bench", "card": best_b, "why": "score %d >= %d" % [int(best_bs), need]}
	# Energy: the CPU's best (Pokémon, Energy) pair, same filters as cpu_phase_energy_attachment.
	if not energy_done:
		var pairs: Array = []
		for p in get_all_cpu_field_pokemon():
			var pd: Dictionary = cpu_eval["pokemon_data"].get(p.get_instance_id(), {})
			for e in main.opponent_hand:
				if e.metadata.get("supertype", "").to_lower() != "energy" or tried.has(e.get_instance_id()):
					continue
				if main.powers_and_bodies.check_ex14_cursed_glare_blocks_energy(e, p) or _cpu_attach_refused(e, p) != "":
					continue
				if CpuWeights.on("rule.energy_tryon") and _cpu_energy_dead_target(p, e):
					continue
				if _cpu_one_turn_energy_wasted(p, e):
					continue
				pairs.append({"pokemon": p, "energy_card": e, "score": score_energy_pair(p, e, cpu_eval, pd)})
		if not pairs.is_empty():
			pairs.sort_custom(func(a, b): return a["score"] > b["score"])
			var best_p: Dictionary = resolve_energy_tiebreak(pairs, cpu_eval)
			return {"kind": "energy", "card": best_p["energy_card"], "target": best_p["pokemon"], "why": "score %d" % int(best_p["score"])}
	# Retreat: the rules (+ the lookahead's clear overrides), as in cpu_phase_retreat_first_pass.
	if not retreated and not main.opponent_bench.is_empty() and not (me.special_condition in ["Paralyzed", "Asleep"]) \
			and can_retreat_now and me.attached_energies.size() >= main.get_retreat_cost(me):
		var would: bool = evaluate_retreat_reasons(cpu_eval) and is_retreat_cost_worthwhile(cpu_eval)
		var to = null
		if CpuWeights.on("rule.lookahead"):
			var la: Dictionary = _la().retreat_choice()
			var delta: float = float(la.get("delta", 0.0))
			if would and delta < -CpuWeights.g("look.retreat_stay_margin", 60.0):
				would = false
			elif not would and delta > CpuWeights.g("look.retreat_go_margin", 120.0) and la.get("best") != null:
				would = true
				to = la["best"]
		if would:
			if to == null:
				to = pick_best_bench_replacement(main.opponent_bench, foe, cpu_eval)
			if to != null:
				return {"kind": "retreat", "target": to, "why": "retreat rules"}
	# Attack: the real attack scorer, dry run.
	attack_dry_run = true
	await cpu_phase_attack(cpu_eval)
	attack_dry_run = false
	if dry_run_attack >= 0:
		return {"kind": "attack", "index": dry_run_attack}
	return {"kind": "end", "why": cpu_skip_reason}


# KEEP VALUE — how much the CPU wants to ADD this card to hand / keep it / fetch it from deck or discard.
# Used for deck search, recover-to-hand, "take a card", and keep-vs-discard framing. Higher = better.
func cpu_rank_keep_value(card: card_object) -> float:
	if card == null:
		return -INF
	var score := 40.0
	var supertype: String = card.metadata.get("supertype", "").to_lower()
	if supertype == "energy":
		# Energy the current attacker actually needs beats surplus energy.
		score = 45.0 + _cpu_energy_need_score(card)
	elif supertype == "trainer":
		score = 30.0 + clampf(cpu_score_trainer_card(card), -20.0, 60.0)
	elif supertype == "pokémon" or supertype == "pokemon":
		if main.is_basic_pokemon(card):
			score = 55.0 if main.opponent_bench.size() < 5 else 25.0
			if _cpu_hand_has_evolution_of(card):
				score += 25.0  # completes an evolution line the CPU is holding
		else:
			# An Evolution card is only useful if its base is already in play or in hand — else it's dead weight.
			if _cpu_has_evolution_base(card):
				score = 85.0 if "Stage 2" in card.metadata.get("subtypes", []) else 75.0
			else:
				score = 20.0
	return score + cpu_decision_override(card, "keep") + cpu_synergy_bonus(card) + cpu_counter_bonus(card)

# Pick the single best card to fetch/keep/take from a pool (deck search, recover, "put a card into your hand").
func cpu_pick_best_keep(pool: Array) -> card_object:
	var explored = CpuWeights.explore_pick(pool)   # self-play exploration only (tuner); null in the real game
	if explored != null:
		return explored
	var best: card_object = null
	var best_s := -INF
	var use_need: bool = CpuWeights.on("rule.v2_search") and pool.size() <= 70
	for c in pool:
		var s := cpu_rank_keep_value(c)
		if use_need:
			s += float(cpu_card_need(c)["v"]) * 0.8   # CPU v2: what the board needs right now comes first
		if s > best_s:
			best_s = s
			best = c
	# OLD ISSUE 375 branch replay: take a different card.
	var _f_pick := CpuWeights.branch_point("fetch", pool.size(), pool.find(best), pool.map(func(c): return c.metadata.get("name", "") if c != null else ""))
	if _f_pick >= 0 and _f_pick < pool.size() and pool[_f_pick] != best:
		best = pool[_f_pick]
		_branch_note()
	return best

# ISSUE #177: how much to add (or take off) for Full Heal Energy / Potion Energy.
#
# Both are Colorless providers whose value is in the effect they fire ON ATTACH.
# The rule the player set: play them when the effect actually does something, OR
# when the Colorless they provide is genuinely needed. If neither is true they are
# the worst energy in hand and something else should go down instead.
#
# Returns a score contribution. -600 is a hard disqualification, matching the DCE
# guard below it, and is only returned when the card can do literally nothing for
# this target and the CPU has another energy it could attach instead.
## ISSUE #402: does the CPU hold a BASIC Energy (other than `exclude`) that would move `pokemon` closer to one of its
## attacks - a type its unmet costs name, or any type when an unmet attack still has a Colorless slot? Used to keep
## Rainbow / Potion / Full Heal Energy for when they're actually needed.
func cpu_hand_has_useful_basic(pokemon: card_object, exclude: card_object) -> bool:
	if pokemon == null:
		return false
	var attacks: Array = main.get_attacks_for_card(pokemon)
	var unmet_now: Array = attacks.map(func(a): return get_unmet_energy_count(a, pokemon))
	if not unmet_now.any(func(u): return u > 0):
		return false
	for c in main.opponent_hand:
		if c == exclude or c.metadata.get("supertype", "") != "Energy" or "Special" in c.metadata.get("subtypes", []):
			continue
		# Try it on: does this basic actually pay one more unit of some attack's cost?
		pokemon.attached_energies.append(c)
		var helps := false
		for i in attacks.size():
			if int(unmet_now[i]) > 0 and get_unmet_energy_count(attacks[i], pokemon) < int(unmet_now[i]):
				helps = true
				break
		pokemon.attached_energies.erase(c)
		if helps:
			return true
	return false

func _score_utility_energy(pokemon: card_object, energy_card: card_object,
		is_active: bool, energy_types: Array) -> float:
	var energy_name := String(energy_card.metadata.get("name", ""))
	if energy_name not in ["Full Heal Energy", "Potion Energy", "Heal Energy"]:
		return 0.0

	# Would the Colorless it provides move this Pokemon closer to an attack?
	var energy_needed := false
	for atk in main.get_attacks_for_card(pokemon):
		if get_unmet_energy_count(atk, pokemon) > 0:
			energy_needed = true
			break

	var effect_lands := false
	if energy_name == "Full Heal Energy":
		# Only the Active can hold a Special Condition, so a bench attach can never
		# cure anything.
		effect_lands = is_active and (pokemon.special_condition != ""
			or pokemon.is_poisoned or pokemon.is_burned)
	elif energy_name == "Heal Energy":
		# EX8 Heal Energy: heals 10 and cures - no effect on a Pokemon-ex.
		effect_lands = not main.is_ex_pokemon(pokemon) and (pokemon.current_hp < pokemon.get_max_hp()
			or (is_active and (pokemon.special_condition != "" or pokemon.is_poisoned or pokemon.is_burned)))
	else:
		var max_hp: int = int(pokemon.metadata.get("hp", "0"))
		effect_lands = max_hp > 0 and pokemon.current_hp < max_hp

	if effect_lands and energy_needed:
		return 60.0            # both halves of the card pay off — play it now
	if effect_lands:
		return 30.0            # worth it for the cure / heal alone
	# ISSUE #402: with nothing to heal / cure, a basic Energy in hand that does the same job goes down instead -
	# the utility card is saved for the turn its effect lands.
	if cpu_hand_has_useful_basic(pokemon, energy_card):
		return -150.0
	if energy_needed:
		# The Colorless is wanted, but a plain basic would do the same job without
		# spending the card's effect. Mild penalty so any other energy wins a tie.
		return -35.0
	return -600.0              # provides nothing and cures nothing


# ISSUE #165: WHICH DAMAGED POKEMON THE CPU HEALS.
#
# Every healing Trainer used to take `damaged[0]` — the first entry of
# build_field_pokemon_array, which is a BENCH Pokemon. The reported case: the CPU
# potioned a 30/70 benched Pokemon while its 30/60 Active was staring down an
# attack that would knock it out next turn. The bench Pokemon was a smaller
# fraction of its maximum, but nothing was going to happen to it.
#
# So the fraction is the LAST thing considered. What matters, in order:
#   1. Does this heal actually SAVE the Active from a knockout it is otherwise
#      certain to take? Nothing else a heal can do is worth as much.
#   2. Is this the Active at all, and is it under threat? Even a heal that does
#      not fully save it buys a turn or forces a bigger attack.
#   3. How much of the heal is not wasted — healing 20 into a Pokemon missing 10
#      throws half of it away.
#   4. How valuable the Pokemon is (threat score), then the damage fraction.
#
# `heal_amount` is what the card will actually restore, so the same ranker works
# for Potion (20), Super Potion (40) and the rest.
func cpu_rank_heal_target(pokemon: card_object, heal_amount: int) -> float:
	if pokemon == null:
		return -INF
	var max_hp: int = int(pokemon.metadata.get("hp", "0"))
	if max_hp <= 0 or pokemon.current_hp >= max_hp:
		return -INF

	var missing: int = max_hp - pokemon.current_hp
	var effective: int = mini(heal_amount, missing)
	var score := float(effective) * 4.0

	var is_active: bool = (pokemon == main.opponent_active_pokemon)
	if is_active:
		var threats := evaluate_ko_threats()
		var doomed_by_status: bool = bool(threats.get("cpu_active_dies_to_status", false))
		if bool(threats.get("cpu_active_guaranteed_ko", false)):
			# A heal that clears the incoming damage is the whole point of the card.
			# One that does not — including a status death, which no heal prevents —
			# is still worth something, but not a rescue.
			if not doomed_by_status and _cpu_heal_prevents_ko(pokemon, effective):
				score += 2000.0
			else:
				score += 250.0
		elif bool(threats.get("cpu_active_potential_ko", false)):
			score += 600.0
		else:
			score += 120.0        # the Active is simply the Pokemon in the firing line

	elif _cpu_bench_heal_rescue(pokemon, effective) != "":
		score += 500.0        # ISSUE #576: it saves a Benched Pokémon from a Knock Out that is coming for it
	score += _cpu_threat_score(pokemon) * 0.5
	# The damage FRACTION is the tiebreak, not the headline — a nearly-dead bench
	# Pokemon nobody can reach is not an emergency.
	score += (float(missing) / float(max_hp)) * 20.0
	return score


# ISSUE #165: true when `heal` lifts the CPU's Active out of range of every attack
# the player can actually use right now. Mirrors evaluate_ko_threats' arithmetic —
# status damage lands BEFORE the player's attack, so it comes off first.
func _cpu_heal_prevents_ko(pokemon: card_object, heal: int) -> bool:
	if main.player_active_pokemon == null:
		return true
	var max_hp: int = int(pokemon.metadata.get("hp", "0"))
	var tick: int = status_damage_before_next_attack(pokemon, true)
	var hp_after: int = mini(pokemon.current_hp + heal, max_hp) - tick
	if hp_after <= 0:
		return false
	var player_types = main.player_active_pokemon.metadata.get("types", ["Colorless"])
	for attack in main.player_active_pokemon.metadata.get("attacks", []):
		if get_unmet_energy_count(attack, main.player_active_pokemon) != 0:
			continue
		var rng = main.attack_effects.estimate_attack_damage_range(attack, main.player_active_pokemon, pokemon)
		var worst = main.calculate_final_damage(rng["min"], player_types, pokemon, main.player_active_pokemon)
		if int(worst["damage"]) >= hp_after:
			return false
	return true


## ISSUE #576: the most damage the player's Active can put on one of OUR Benched Pokémon next turn ("does 20 damage to
## 1 of your opponent's Benched Pokémon", "10 damage to each of your opponent's Benched Pokémon"...). Attacks payable now,
## or 1 Energy away when the Active already has Energy. Read from the wording, so every set is covered.
func _player_bench_hit() -> int:
	var pa = main.player_active_pokemon
	if pa == null:
		return 0
	var re := RegEx.create_from_string("([0-9]+) damage to (?:each of|1 of|2 of|3 of|that|each|any)")
	var best := 0
	for atk in main.get_attacks_for_card(pa):
		var unmet: int = get_unmet_energy_count(atk, pa)
		if unmet > 1 or (unmet == 1 and pa.attached_energies.is_empty()):
			continue
		var t := String(atk.get("text", "")).to_lower()
		var to_our_bench: bool = "your opponent's benched" in t or "each player's bench" in t or "both yours and your opponent's" in t 			or ("1 of your opponent's pokémon" in t and "damage to that" in t)
		if not to_our_bench:
			continue
		var r = re.search(t)
		if r != null:
			best = maxi(best, int(r.get_string(1)))
	return best

## ISSUE #576: why healing `p` (a Benched Pokémon) by `heal` saves it ("" = it doesn't):
##   - the player's Bench damage would Knock it Out where it sits, and the heal lifts it out of range;
##   - our Active is a sure Knock Out, `p` is the Pokémon we'd promote, and the heal lets it survive the same attack.
func _cpu_bench_heal_rescue(p: card_object, heal: int) -> String:
	if p == null or heal <= 0 or p == main.opponent_active_pokemon or not (p in main.opponent_bench):
		return ""
	var hit := _player_bench_hit()
	if hit > 0 and hit >= p.current_hp and hit < p.current_hp + heal:
		return "out of reach of " + str(hit) + " Bench damage"
	var foe = main.player_active_pokemon
	if foe == null or main.opponent_active_pokemon == null:
		return ""
	if not bool(evaluate_ko_threats().get("cpu_active_guaranteed_ko", false)):
		return ""
	if not _is_guaranteed_ko_by(p, foe):
		return ""
	p.current_hp += heal
	var survives: bool = not _is_guaranteed_ko_by(p, foe)
	var next_up = pick_best_bench_replacement(main.opponent_bench, foe, get_cpu_evaluation()) if survives else null
	p.current_hp -= heal
	if survives and next_up == p:
		return "it comes up next and survives " + foe.metadata.get("name", "") + "'s attack"
	return ""

## ISSUE #574: how much a heal Trainer in the CPU's hand can take off `p` right now (Potion and the like; 0 = none).
func _cpu_hand_heal_for(p: card_object) -> int:
	var re := RegEx.create_from_string("remove (?:up to )?([0-9]+) damage counters? from (?:1 of your|that|your own)")
	var best := 0
	for c in main.opponent_hand:
		if c.metadata.get("supertype", "") != "Trainer":
			continue
		var t := " ".join(PackedStringArray(c.metadata.get("rules", []))).to_lower()
		if "flip" in t or "each of your" in t:
			continue
		var r = re.search(t)
		if r == null:
			continue
		if "discard" in t and p.attached_energies.is_empty():
			continue
		if main.trainer_effects.validate_trainer_can_be_played(c, true) != "":
			continue
		best = maxi(best, int(r.get_string(1)) * 10)
	return mini(best, p.get_max_hp() - p.current_hp)

# ISSUE #165: the best of `pool` to heal, or null when nothing can benefit.
func cpu_pick_heal_target(pool: Array, heal_amount: int) -> card_object:
	var best: card_object = null
	var best_s := -INF
	for p in pool:
		var v := cpu_rank_heal_target(p, heal_amount)
		if v > best_s:
			best_s = v
			best = p
	return best


# ISSUE #164: WHICH OF ITS **OWN** ENERGY THE CPU GIVES UP.
#
# Retreating, paying an attack's discard cost and answering an opponent's energy
# removal all used to take `attached_energies[0]` or "the top of the stack" — the
# arbitrary attachment order. That routinely threw away a Double Colorless while a
# plain Fire Energy sat beside it doing nothing.
#
# The rule the player asked for, in order of weight:
#   1. NEVER shed an Energy that is holding up an attack when another Energy is
#      not. This outranks everything else: the CPU keeping a fancy Energy it
#      cannot attack with is worse than losing it.
#   2. Among Energy that costs the same number of attacks, the SPECIAL one is
#      worth more than a basic — a multi-provider (Double Colorless, Rainbow,
#      Multi, Dark Metal, R) most of all, because it is doing two cards' work.
#   3. Basic Energy of a type none of the card's attacks name is the cheapest
#      thing on the Pokemon.
#
# `cpu_own_energy_value()` is the score (higher = keep it); the two helpers below
# turn that into a pick or an ordering.
func cpu_own_energy_value(pokemon: card_object, energy: card_object) -> float:
	if energy == null:
		return 0.0
	var score := 0.0

	# 1. How many of this Pokemon's attacks stop being payable without it.
	if pokemon != null:
		var payable_now := 0
		var payable_without := 0
		var without: Array = pokemon.attached_energies.duplicate()
		without.erase(energy)
		var saved: Array = pokemon.attached_energies
		for atk in main.get_attacks_for_card(pokemon):
			if get_unmet_energy_count(atk, pokemon) == 0:
				payable_now += 1
		# get_unmet_energy_count reads attached_energies directly, so the list is
		# swapped for the test and put straight back. Nothing awaits in between.
		pokemon.attached_energies = without
		for atk2 in main.get_attacks_for_card(pokemon):
			if get_unmet_energy_count(atk2, pokemon) == 0:
				payable_without += 1
		pokemon.attached_energies = saved
		score += float(maxi(payable_now - payable_without, 0)) * 1000.0

	# 2. Specialness. A multi-provider is two cards in one.
	var provided: Array = main.get_energy_provided_by_card(energy)
	if "Special" in energy.metadata.get("subtypes", []):
		score += 60.0
	if provided.size() > 1:
		score += 40.0

	# 3. Does its type appear in any printed cost at all?
	if pokemon != null:
		var needed: Array = []
		for atk3 in pokemon.metadata.get("attacks", []):
			for cost_type in atk3.get("cost", []):
				if cost_type != "Colorless" and cost_type not in needed:
					needed.append(cost_type)
		for t in provided:
			if t in needed:
				score += 10.0
				break
	return score


# ISSUE #164: the single least valuable Energy on one of the CPU's own Pokemon.
func cpu_pick_own_energy_to_discard(pokemon: card_object) -> card_object:
	if pokemon == null or pokemon.attached_energies.is_empty():
		return null
	var worst: card_object = pokemon.attached_energies[0]
	var worst_s := INF
	for e in pokemon.attached_energies:
		var v := cpu_own_energy_value(pokemon, e)
		if v < worst_s:
			worst_s = v
			worst = e
	return worst


# ISSUE #164: `count` Energy to give up, cheapest first. Used by retreat, which
# pays several at once — scoring them one at a time and taking the N worst is a
# good enough approximation and far cheaper than re-scoring after each removal.
func cpu_own_energy_discard_order(pokemon: card_object, count: int) -> Array:
	if pokemon == null or count <= 0:
		return []
	var ranked: Array = pokemon.attached_energies.duplicate()
	ranked.sort_custom(func(a, b):
		return cpu_own_energy_value(pokemon, a) < cpu_own_energy_value(pokemon, b))
	return ranked.slice(0, mini(count, ranked.size()))


# ENERGY DISCARD TARGETING — when the CPU is the ATTACKER and an effect lets the attacker choose one
# Energy to discard from a Pokemon (Whirlpool, Hyper Beam, etc.), pick the player's MOST valuable
# Energy to strip. Special Energy (Double Colorless, Rainbow, …) is the biggest disruption because it
# is flexible and hard to replace; otherwise favour a basic Energy whose type the target's attacks
# actually need. Returns null only if the target has no Energy attached.
func cpu_pick_energy_to_discard_from(target: card_object) -> card_object:
	if target == null or target.attached_energies.size() == 0:
		return null
	# Collect the Energy types this Pokemon's attacks require (Colorless ignored — any Energy pays it).
	var needed_types: Array = []
	for atk in target.metadata.get("attacks", []):
		for cost_type in atk.get("cost", []):
			if cost_type != "Colorless" and cost_type not in needed_types:
				needed_types.append(cost_type)
	var best: card_object = null
	var best_s := -INF
	for e in target.attached_energies:
		var s := 5.0                                                  # base value of any Energy
		if "Special" in e.metadata.get("subtypes", []):
			s += 100.0                                                # special Energy = biggest loss
		for provided in main.get_energy_provided_by_card(e):
			if provided in needed_types:
				s += 20.0                                             # matches an attack cost they rely on
		if s > best_s:
			best_s = s
			best = e
	return best

# SNIPE / DAMAGE TARGET — rank a Pokemon as a target for `damage`. Prefers a guaranteed KO (especially a
# 2-prize ex), then weakening the biggest threat, with lowest-HP as the final tiebreak.
func cpu_rank_snipe_target(pokemon: card_object, damage: int) -> float:
	if pokemon == null:
		return -INF
	var score := 0.0
	if damage >= pokemon.current_hp:
		score += 1000.0                                            # guaranteed KO — best outcome
		if main.is_ex_pokemon(pokemon):
			score += 150.0                                        # KO a 2-prize card if possible
	else:
		score += float(damage)                                    # progress toward a future KO
		score += _cpu_threat_score(pokemon)                       # prefer softening a real threat
		if main.is_ex_pokemon(pokemon):
			score += 60.0
		# ISSUE #377: set up the NEXT Knock Out -- leaving a Pokémon on 10-20 HP (one Curse / one more bench
		# hit away) beats chipping a healthy one. Dark Mind hit the highest-HP Benched Pokémon over one on 20.
		score += maxf(0.0, 70.0 - float(pokemon.current_hp - damage))
	score -= float(pokemon.current_hp) * 0.1                      # lowest-HP tiebreak among equals
	return score + cpu_decision_override(pokemon, "snipe")

## ISSUE #377: Gengar's Curse -- which damage counter to move, from which of the player's Pokémon to which.
## {"from", "to", "why"} or {} when no move helps. In order: a Knock Out (an ex first); bring the Defending
## Pokémon into this turn's attack range; leave a Pokémon one counter / one bench hit from a KO; else pile
## onto the Defending Pokémon. The counter always comes off the Pokémon furthest from being Knocked Out,
## never one this turn's attack is about to KO (healing it would save it).
func cpu_pick_curse_move() -> Dictionary:
	var mine: Array = []
	if main.player_active_pokemon != null:
		mine.append(main.player_active_pokemon)
	mine.append_array(main.player_bench)
	if mine.size() < 2:
		return {}
	var foe = main.player_active_pokemon
	var me = main.opponent_active_pokemon
	var atk_dmg: int = _best_usable_damage_against(me, foe) if (me != null and foe != null and _cpu_active_can_attack()) else 0
	var best := {}
	var best_s := -INF
	for src in mine:
		if src.get_damage_counters() <= 0:
			continue
		var src_pen := 0.0
		if src == foe and atk_dmg > 0 and atk_dmg >= _player_active_hp_to_ko() and atk_dmg < _player_active_hp_to_ko() + 10:
			src_pen = 900.0                         # healing it would undo this turn's KO
		src_pen += maxf(0.0, 80.0 - float(src.current_hp)) * 2.0   # don't pull a near-KO Pokémon back to safety
		for dst in mine:
			if dst == src:
				continue
			var s := 0.0
			var why := ""
			if dst.current_hp <= 10:
				s = 1000.0 + (150.0 if main.is_ex_pokemon(dst) else 0.0)
				why = "knock out"
			elif dst == foe and atk_dmg > 0 and atk_dmg < _player_active_hp_to_ko() and atk_dmg >= _player_active_hp_to_ko() - 10:
				s = 800.0
				why = "brings the Defending Pokemon into KO range"
			elif dst.current_hp <= 20:
				s = 300.0 + (60.0 if main.is_ex_pokemon(dst) else 0.0)
				why = "one counter from a KO next turn"
			else:
				s = 100.0 - float(dst.current_hp) * 0.5 + (25.0 if dst == foe else 0.0)
				why = "chip"
			s -= src_pen
			if s > best_s:
				best_s = s
				best = {"from": src, "to": dst, "why": why}
	if best_s <= 0.0:
		return {}
	return best

# Pick the best Pokemon in `pool` to hit for `damage` (skips already-KO'd). Returns null if pool empty.
func cpu_pick_snipe_target(pool: Array, damage: int) -> card_object:
	var best: card_object = null
	var best_s := -INF
	for p in pool:
		if p == null or p.current_hp <= 0:
			continue
		var s := cpu_rank_snipe_target(p, damage)
		if s > best_s:
			best_s = s
			best = p
	return best

# OLD ISSUE 300: how much the CPU wants a given Energy card back (Energy Conversion & co.) — need for its
# Pokémon's unpaid attack costs, plus a bump for special Energy.
func cpu_energy_need_value(energy: card_object) -> float:
	if energy == null:
		return -INF
	var v := 10.0
	if "Special" in energy.metadata.get("subtypes", []):
		v += 15.0
	var provided: Array = main.get_energy_provided_by_card(energy)
	for p in get_all_cpu_field_pokemon():
		for atk in p.metadata.get("attacks", []):
			if get_unmet_energy_count(atk, p) <= 0:
				continue
			for c in atk.get("cost", []):
				if c in provided: v += 6.0
				elif c == "Colorless": v += 1.0
	return v

# OLD ISSUE 300: the attacking type that matters most on one side of the board. `cpu_side` = the CPU's own
# Pokémon (Conversion 1: make the player WEAK to it); false = the player's (Conversion 2: RESIST it).
# Weighted by each Pokémon's threat, Active counted double; falls back to the first legal type.
func cpu_dominant_attack_type(cpu_side: bool, legal: Array) -> String:
	var field: Array = []
	var act = main.opponent_active_pokemon if cpu_side else main.player_active_pokemon
	if act != null: field.append(act)
	field.append_array(main.opponent_bench if cpu_side else main.player_bench)
	var weight := {}
	for p in field:
		var w := 1.0 + _cpu_threat_score(p) * 0.1
		if p == act: w *= 2.0
		for t in p.get_effective_types():
			if t in legal:
				weight[t] = weight.get(t, 0.0) + w
	var best := ""
	var best_w := -1.0
	for t in weight:
		if weight[t] > best_w:
			best_w = weight[t]
			best = t
	return best if best != "" else legal[0]

# OLD ISSUE 300: the most damage the CPU's Active can do to `target` this/next turn (0 if none). Used to
# avoid healing a player Pokémon the CPU is about to Knock Out.
func cpu_best_damage_vs(target: card_object) -> int:
	var me = main.opponent_active_pokemon
	if me == null or target == null:
		return 0
	var best := 0
	for atk in main.get_attacks_for_card(me):
		if get_unmet_energy_count(atk, me) > 1:
			continue
		var r = main.attack_effects.estimate_attack_damage_range(atk, me, target)
		var d = int(main.calculate_final_damage(int(r.get("max", 0)), me.get_effective_types(), target, me)["damage"])
		best = max(best, d)
	return best

# OLD ISSUE 312: board-aware value of a utility attack (no damage, nothing the text parser scores). Positive
# when the effect actually helps right now, negative when it would do nothing or hurt. Comparable to the
# damage scale used by cpu_phase_attack (score ≈ 2 × damage).
# AUDIT 2026-11-18 #94-#96: what an Ancient Technical Machine attack does on this board (-50 = nothing).
#   Ice Generator: discards the player's Trainers in play (Tools / TMs on their Pokémon, their Stadium) + a shield.
#   Stone Generator: devolves each of the player's Evolved Pokémon.
#   Steel Generator: needs a Power/Body on the player's Active and basic Energy elsewhere on their side to move onto it.
func _cpu_atm_attack_value(n: String) -> float:
	var foe_field: Array = main.card_ops.get_all_pokemon_in_play(false)
	match n:
		"ice generator":
			var k := 0
			for p in foe_field:
				k += p.attached_cards.filter(func(c): return c.metadata.get("supertype", "") == "Trainer").size()
			if main.current_stadium_card != null and not main.current_stadium_owner_is_opponent:
				k += 1
			return 40.0 + 15.0 * float(k) if k > 0 else -50.0
		"stone generator":
			var ev := foe_field.filter(func(p): return not p.attached_pre_evolutions.is_empty()).size()
			return 30.0 + 20.0 * float(ev) if ev > 0 else -50.0
		"steel generator":
			var fa = main.player_active_pokemon
			if fa == null or fa.metadata.get("abilities", []).is_empty():
				return -50.0
			for p in foe_field:
				if p != fa and p.attached_energies.any(func(e): return main.attack_effects.gym1_is_basic_energy(e)):
					return 35.0
			return -50.0
	return -50.0

func _cpu_score_ex5_atm(attack_name: String) -> float:
	var act = main.opponent_active_pokemon
	if act == null or main.is_basic_pokemon(act) or main.is_ex_pokemon(act) or "'s " in act.metadata.get("name", ""):
		return -100.0
	var v := _cpu_atm_attack_value(attack_name)
	return -100.0 if v <= 0.0 else clampf(v, 31.0, 75.0)

func cpu_utility_attack_value(attack: Dictionary, me: card_object, foe: card_object, doomed: bool) -> float:
	var n: String = attack.get("name", "").to_lower()
	var t: String = attack.get("text", "").to_lower()
	var hand = main.opponent_hand
	var deck = main.opponent_deck
	var discard = main.opponent_discard_pile
	var bench = main.opponent_bench
	var room = main.get_max_bench_size() - bench.size()
	var counters = me.get_damage_counters() if me != null else 0
	var need := 0
	for p in get_all_cpu_field_pokemon():
		need = max(need, main.powers_and_bodies._cpu_unmet_energy(p))
	var draw_value = func(k: int) -> float:
		if deck.size() <= k: return -200.0
		return float(min(k, max(0, 8 - hand.size()))) * 12.0
	match n:
		"ice generator", "stone generator", "steel generator":   # AUDIT 2026-11-18 #94-#96
			return _cpu_atm_attack_value(n)
		"call for family", "call for friend", "sprout", "jellyfish pod", "messenger":
			var hits = deck.filter(func(c): return main.is_basic_pokemon(c) or c.metadata.get("supertype", "") in ["Pokémon", "Pokemon"]).size()
			if hits == 0: return -60.0
			if n == "jellyfish pod" or n == "messenger": return 25.0
			if room <= 0: return -100.0
			return 45.0 if bench.size() <= 2 else 20.0
		"fetch", "dizziness", "psychic exchange":
			if n == "psychic exchange":
				return 35.0 if hand.size() <= 2 and deck.size() > 6 else -15.0
			return draw_value.call(1)
		"grasping vine":
			return draw_value.call(2) * 0.5
		"third eye":
			return draw_value.call(3) - 15.0
		"moonwatching", "energy support", "sleight of hand":
			return 30.0 if need > 0 else -10.0
		"afternoon nap", "stoke":
			return 35.0 if need > 0 else 10.0
		"charge", "plasma":
			var lt = discard.filter(func(c): return c.metadata.get("supertype", "") == "Energy" and "Lightning" in main.get_energy_provided_by_card(c)).size()
			return (30.0 if need > 0 else 8.0) if lt > 0 else -40.0
		"growth":
			var g = hand.filter(func(c): return c.metadata.get("supertype", "") == "Energy" and "Grass" in main.get_energy_provided_by_card(c)).size()
			return 0.5 * min(2, g) * (25.0 if need > 0 else 8.0)
		"energy conversion":
			var en = discard.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
			if me != null and me.current_hp <= 10: return -300.0
			return min(2, en) * 15.0 - 10.0
		"scavenge":
			var best := 0.0
			for c in discard:
				if c.metadata.get("supertype", "") == "Trainer":
					best = max(best, cpu_score_trainer_card(c))
			return best * 0.4 - 15.0
		"errand-running":
			return 18.0 if deck.any(func(c): return c.metadata.get("supertype", "") == "Trainer") else -30.0
		"recover":
			return float(counters) * 8.0 if counters >= 3 else -20.0
		"naptime":
			return 0.5 * min(3, counters) * 8.0 - 10.0
		"healing pollen":
			var damaged = get_all_cpu_field_pokemon().filter(func(p): return p.get_damage_counters() > 0).size()
			if "flip 3 coins" in t:
				return damaged * 12.0
			return 0.5 * min(4, counters) * 8.0
		"amnesia":
			if foe == null: return 0.0
			var top := 0
			for a in main.get_attacks_for_card(foe):
				if get_unmet_energy_count(a, foe) <= 1:
					top = max(top, int(main.attack_effects.estimate_attack_damage_range(a, foe, me).get("max", 0)))
			return float(top) * 0.8
		"suggestion":
			return 25.0 if foe != null and foe.special_condition == "" else 5.0
		"conversion 1":
			return 25.0 if foe != null and not foe.metadata.get("weaknesses", []).is_empty() else -50.0
		"conversion 2":
			return 20.0 if not doomed else 0.0
		"swords dance":
			return -20.0 if doomed else 35.0
		"mirror move":
			var rec: Dictionary = main.mirror_record_on_opponent
			if not rec.is_empty() and me != null and rec.get("defender_id", -1) == me.get_instance_id() and int(rec.get("turn", -99)) == main.turn_number - 1:
				var md = int(rec.get("damage", 0))
				return md * 2.0 + (500.0 if foe != null and md >= foe.current_hp else 0.0)
			return -100.0
		"vanish":
			return 60.0 if doomed and not bench.is_empty() else -40.0
		"fairy power":
			var hurt = get_all_cpu_field_pokemon().filter(func(p): return p.current_hp * 2 <= p.get_max_hp() and p.attached_energies.size() <= 1).size()
			return 0.5 * hurt * 25.0 - 5.0
		"rapid evolution":
			return 80.0 if deck.any(func(c): return c.metadata.get("name", "") in ["Gyarados", "Dark Gyarados"]) else -50.0
		"lunar power":
			return 30.0
		"invigorate":
			var own = discard.filter(func(c): return main.is_basic_pokemon(c)).size()
			return 25.0 if own > 0 and room > 0 else -60.0
		"prophecy", "mischief":
			return 3.0
		"pranks", "false charity", "surprise":
			return 12.0 if main.player_hand.size() > 0 or main.player_discard_pile.size() > 0 else 0.0
		"crosscounter", "mirror shell", "shadow images", "deflector":
			return -10.0 if doomed else 25.0
		"damage shift":
			var movable = get_all_cpu_field_pokemon().filter(func(p): return p.get_damage_counters() > 0).size()
			return movable * 20.0
		"life drain":
			if foe == null or foe.current_hp <= 10: return -50.0
			return 0.5 * float(foe.current_hp - 10) * 2.0
		"summon storm":
			var mine = get_all_cpu_field_pokemon().size() - 1
			var theirs = (1 if main.player_active_pokemon != null else 0) + main.player_bench.size()
			return 0.25 * 40.0 * float(theirs - mine)
		"spiral dive":
			var tgt = (1 if main.player_active_pokemon != null else 0) + main.player_bench.size()
			return tgt * 15.0
		"lucky shot":
			return 25.0 if not main.player_bench.is_empty() else -100.0
		"magic darts":
			return 30.0
	# OLD ISSUE 323: neo1-4 / ecard1-3 utility attacks (none of these was valued before, so the CPU only used them
	# when nothing else was usable).
	var top_foe := 0
	if foe != null and me != null:
		for fa in main.get_attacks_for_card(foe):
			if get_unmet_energy_count(fa, foe) <= 1:
				top_foe = max(top_foe, int(main.attack_effects.estimate_attack_damage_range(fa, foe, me).get("max", 0)))
	var field: Array = get_all_cpu_field_pokemon()
	var best_missing := 0
	for p in field: best_missing = max(best_missing, p.get_max_hp() - p.current_hp)
	var damaged_n = field.filter(func(p): return p.get_damage_counters() > 0).size()
	var deck_has = func(f: Callable) -> bool: return deck.any(f)
	var basic_e = func(c): return c.metadata.get("supertype", "") == "Energy" and "Special" not in c.metadata.get("subtypes", [])
	var opp_prizes = main.player_prize_cards.size()
	match n:
		"sweet nectar":
			return best_missing * 0.4 if best_missing > 0 else -40.0
		"bind wound":
			return min(20, best_missing) * 0.5 if best_missing > 0 else -40.0
		"healing light", "healing dust":
			return damaged_n * 9.0 if damaged_n > 0 else -40.0
		"healing water":
			var bm := 0
			for bp in bench: bm = max(bm, bp.get_max_hp() - bp.current_hp)
			return min(bm, me.attached_energies.filter(func(e): return "Water" in main.get_energy_provided_by_card(e)).size() * 10) * 0.8 if bm > 0 else -40.0
		"energy heal":
			return 8.0 if field.any(func(p): return p.get_damage_counters() > 0 and not p.attached_energies.is_empty()) else -40.0
		"nap":
			var nn = main.attack_effects.extract_number_before(t, "damage counter")
			return float(min(counters, nn if nn > 0 else 1)) * 8.0 if counters > 0 else -40.0
		"deep dive", "milk drink":
			return min(counters, 2) * 8.0 if counters > 0 else -40.0
		"energy healing":
			return min(counters * 10, me.attached_energies.size() * 20) * 0.8 if counters > 0 else -40.0
		"empathic healing":
			return field.filter(func(p): return p.get_damage_counters() > 0 and p.get_effective_types().any(func(x): return x in me.get_effective_types())).size() * 12.0 - 5.0
		"wash away":
			var wb := -INF
			for bp in bench: wb = max(wb, bp.get_damage_counters() * 10.0 - bp.attached_energies.size() * 15.0)
			return (0.5 * wb) if wb > 0 else -40.0
		"sweet scent":
			return 8.0 if damaged_n > 0 else -5.0
		"evolutionary spore":
			var es = field.filter(func(p): return ("Hoppip" in p.metadata.get("name", "") or "Skiploom" in p.metadata.get("name", "")) and deck.any(func(c): return main.can_evolve_from(c, p))).size()
			return es * 35.0 if es > 0 else -60.0
		"hatch", "sunbathe", "spore evolution":
			var ev_ok = deck.any(func(c): return main.can_evolve_from(c, me))
			return (60.0 if n == "spore evolution" else 35.0) if ev_ok else -60.0
		"water of evolution":
			return 80.0 if hand.any(func(c): return c.metadata.get("name", "") == "Omastar") else -100.0
		"evolution song":
			return 25.0 if field.any(func(p): return deck.any(func(c): return main.can_evolve_from(c, p))) else -30.0
		"perish song":
			if foe != null and foe.special_condition == "Asleep" and foe.has_effect("night_eyes") and int(foe.get_effect_data("night_eyes")) == main.turn_number - 2:
				return 600.0
			return -100.0
		"night eyes":
			return 10.0
		"terrorize":
			return float(top_foe) * 0.8 if foe != null and "Basic" in foe.metadata.get("subtypes", []) else -60.0
		"freeze", "scary face", "tickling vines", "leer":
			return float(top_foe) * 0.5
		"mean look", "spider web":
			return 12.0
		"sputter":
			var pw = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return p.metadata.get("abilities", []).any(func(ab): return ab.get("type", "") in ["Pokémon Power", "Poké-Power"])).size()
			return 10.0 + pw * 10.0
		"growl", "negative ion", "charm":
			return 0.0 if doomed else 12.0
		"pollen shield":
			return 10.0
		"light wave", "dodge", "pulse guard", "reflect shield", "armor up":
			return 30.0 if doomed else 8.0
		"energy cycle":
			return 10.0 if foe != null and not foe.attached_energies.is_empty() and not main.player_bench.is_empty() else -40.0
		"pilfer":
			return 60.0 if doomed else -40.0
		"static electricity":
			var mp = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p.metadata.get("name", "") == "Mareep").size() + main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return p.metadata.get("name", "") == "Mareep").size()
			return mp * (25.0 if need > 0 else 5.0)
		"attract current":
			return 30.0 if need > 0 else 5.0
		"baton pass":
			return 25.0 if bench.any(func(p): return "Grass" in p.get_effective_types()) and doomed else -10.0
		"gold scale":
			return draw_value.call(2) - 10.0
		"dragon bond":
			return 40.0 if deck.any(func(c): return c.metadata.get("name", "") in ["Gyarados", "Dark Gyarados", "Shining Gyarados"]) else -40.0
		"grab", "swipe":
			return 22.0 if main.card_ops.get_all_pokemon_in_play(false).any(func(p): return p.attached_cards.any(func(ac): return main.trainer_effects.is_attached_trainer(ac))) else -40.0
		"psykiss":
			return 15.0 if main.card_ops.get_all_pokemon_in_play(false).any(func(p): return p.attached_energies.any(func(e): return "Special" in e.metadata.get("subtypes", []))) else -40.0
		"tusk toss":
			return 40.0 if not main.player_bench.is_empty() else -60.0
		"eerie howl":
			return 15.0 if main.player_bench.size() < main.get_max_bench_size() else -40.0
		"threaten", "incinerate", "rob", "spy", "data sort", "fish out", "provoke", "flipper stroke", "foresight", "searchlight":
			return 6.0
		"flash touch":
			return 15.0 if not bench.is_empty() else -50.0
		"call back":
			return 12.0 if main.player_bench.size() < main.get_max_bench_size() and main.player_discard_pile.any(func(c): return main.is_basic_pokemon(c)) else -40.0
		"warm up", "energy support":
			return (30.0 if need > 0 else 8.0) if not bench.is_empty() else -40.0
		"return home":
			return 15.0 if bench.any(func(p): return p.get_damage_counters() >= 2) else -20.0
		"guiding flame":
			return 30.0 if room > 0 and discard.any(func(c): return main.is_basic_pokemon(c)) else -50.0
		"mysterious wing":
			return 12.0 if discard.any(func(c): return c.metadata.get("supertype", "") == "Pokémon") else 0.0
		"reflected sunlight", "growth spurt", "sudden growth":
			return (25.0 if need > 0 else 5.0) if hand.any(func(c): return c.metadata.get("supertype", "") == "Energy") else -40.0
		"prehistoric water":
			return 30.0 if main.card_ops.get_all_pokemon_in_play(false).any(func(p): return not p.attached_pre_evolutions.is_empty()) else -50.0
		"energy catch", "energy recall":
			return (30.0 if need > 0 else 8.0) if discard.any(basic_e) else -40.0
		"energy draw", "energy plant", "charge up", "minor errand-running":
			return (30.0 if need > 0 else 8.0) if deck.any(func(c): return c.metadata.get("supertype", "") == "Energy") else -40.0
		"energy patch":
			return 8.0
		"energy recycle":
			return 6.0 if discard.any(basic_e) else -40.0
		"limited delivery":
			return 20.0 if deck_has.call(func(c): return "Technical Machine" in c.metadata.get("subtypes", []) or "Pokémon Tool" in c.metadata.get("subtypes", [])) else -40.0
		"assist":
			return 30.0 if deck_has.call(func(c): return "Supporter" in c.metadata.get("subtypes", [])) else -40.0
		"baby outing", "fishing tail":
			return 20.0
		"sleep inducer":
			return 35.0 if not main.player_bench.is_empty() else -60.0
		"paint trick":
			return 15.0
		"destructive roar":
			return 15.0 if main.card_ops.get_all_pokemon_in_play(false).any(func(p): return not p.attached_energies.is_empty()) else -40.0
		"mountain eater":
			return 8.0
		"desert burn", "stone crush", "retro cave", "healing oasis":
			if opp_prizes >= 5: return 25.0
			if (n in ["desert burn", "stone crush"] and opp_prizes == 1) or (n in ["retro cave", "healing oasis"] and opp_prizes == 2): return 45.0
			return -100.0
		"signs of evolution":
			return 15.0 if deck.any(func(c): return _ef(c) == _pn(me.metadata.get("name", ""))) else -40.0
		"shadow hand", "warp hole", "bounce off", "star back":
			return 5.0
		"focus energy":
			return -20.0 if doomed else 30.0
	return 0.0

# OLD ISSUE 307: the biggest BASE damage (before Weakness/Resistance) the CPU's Active can do this turn with
# an attack it can already pay for — the follow-up damage a gust (Fragrance Trap) sets up.
func cpu_best_damage_vs_any() -> int:
	var me = main.opponent_active_pokemon
	if me == null:
		return 0
	var best := 0
	for atk in main.get_attacks_for_card(me):
		if get_unmet_energy_count(atk, me) > 0:
			continue
		best = max(best, int(main.attack_effects.estimate_attack_damage_range(atk, me, null).get("max", 0)))
	return best

# OLD ISSUE 300: where to park a PLAYER Energy card the CPU is moving (Magnetic Lines) — the player's Benched
# Pokemon that gains the least from it: no attack that needs its type, and the lowest threat.
func cpu_pick_energy_dump_target(pool: Array, energy: card_object) -> card_object:
	var best: card_object = null
	var best_s := -INF
	var provided: Array = main.get_energy_provided_by_card(energy) if energy != null else []
	for p in pool:
		if p == null or p.current_hp <= 0:
			continue
		var s := 0.0
		for atk in p.metadata.get("attacks", []):
			for c in atk.get("cost", []):
				if c in provided: s -= 40.0
				elif c == "Colorless": s -= 10.0
		s -= _cpu_threat_score(p)
		if s > best_s:
			best_s = s
			best = p
	return best if best != null else (pool[0] if not pool.is_empty() else null)

# OLD ISSUE 310: which of the PLAYER's Pokémon to strip Energy from (Energy Removal, Super Energy Removal):
# the Active first (it attacks next turn), weighted by threat, and especially one that drops below the
# cost of its best attack.
func cpu_pick_energy_removal_target(pool: Array) -> card_object:
	var best: card_object = null
	var best_s := -INF
	for p in pool:
		if p == null or p.attached_energies.is_empty():
			continue
		var s := _cpu_threat_score(p)
		if p == main.player_active_pokemon: s += 40.0
		for atk in p.metadata.get("attacks", []):
			if get_unmet_energy_count(atk, p) == 0 and p.attached_energies.size() <= atk.get("cost", []).size():
				s += 35.0   # one card off and this attack is gone
				break
		if s > best_s:
			best_s = s
			best = p
	return best

# OLD ISSUE 300: GUST TARGET — which of the PLAYER's Benched Pokemon the CPU should drag into the Active spot
# (Drag Off, Flytrap, Lure, Gust of Wind...). `damage` is the attack's follow-up damage to the new
# Defending Pokemon (0 for a pure gust); `attacker` lets Weakness/Resistance/PlusPower count.
# Priorities: 1) a Knock Out with the follow-up damage (Pokemon-ex = 2 Prizes, worth more);
# 2) a Pokemon that is stranded once Active — no attack it can pay for, and a costly retreat;
# 3) otherwise keep the player's ready attackers on the Bench and pull up the weakest-hitting one.
func cpu_pick_gust_target(pool: Array, damage: int = 0, attacker: card_object = null) -> card_object:
	var best: card_object = null
	var best_s := -INF
	for p in pool:
		if p == null or p.current_hp <= 0:
			continue
		var s := _gust_target_score(p, damage, attacker, false)
		if s > best_s:
			best_s = s
			best = p
	return best


## ISSUE #455: how much better for the CPU the best Benched target is than the Defending Pokemon
## it already faces (> 0 = switching helps). Same scoring as cpu_pick_gust_target, with the current
## Active scored as if it were a candidate - so "leave it where it is" competes on equal terms.
## -INF when there is nothing to switch to.
func cpu_gust_gain(attacker: card_object = null, damage: int = 0) -> float:
	var cur: card_object = main.player_active_pokemon
	if cur == null or main.player_bench.is_empty():
		return -INF
	var best := -INF
	for p in main.player_bench:
		if p != null and p.current_hp > 0:
			best = maxf(best, _gust_target_score(p, damage, attacker, false))
	if best == -INF:
		return -INF
	return best - _gust_target_score(cur, damage, attacker, true)


## One candidate's worth as the new Defending Pokemon (see cpu_pick_gust_target). `is_current`
## scores the Pokemon that is ALREADY Active: the Bench-only bonuses (planner pick, lookahead
## exchange, learned matchup) are computed for it too, so the comparison is like for like.
func _gust_target_score(p: card_object, damage: int, attacker: card_object, is_current: bool) -> float:
	var s := 0.0
	if damage > 0:
		var dmg := damage
		if attacker != null:
			dmg = int(main.calculate_final_damage(damage, attacker.get_effective_types(), p, attacker)["damage"])
		if dmg >= p.current_hp:
			s += 1000.0 + (500.0 if main.is_ex_pokemon(p) else 0.0)
		else:
			s += float(dmg) * 2.0
	var can_attack := false
	for atk in p.metadata.get("attacks", []):
		if get_unmet_energy_count(atk, p) == 0:
			can_attack = true
			break
	if not can_attack:
		s += 120.0
		s += float(main.get_retreat_cost(p)) * 30.0          # harder to escape = longer stranded
	else:
		s -= _cpu_threat_score(p)                            # don't hand the player its best attacker
	s += cpu_decision_override(p, "gust")
	# OLD ISSUE 375 PLANNER: the planned Gust target.
	var _pl_t: Dictionary = cpu_plan("trainer")
	if not _pl_t.is_empty() and _pl_t["desc"].get("gust_card") == p:
		s += 5000.0
	# OLD ISSUE 375 LOOKAHEAD: the exchange our Active would have against this target.
	if CpuWeights.on("rule.lookahead") and CpuWeights.g("look.gust", 1.0) > 0.0 and (is_current or p in main.player_bench):
		var gme = attacker if attacker != null else main.opponent_active_pokemon
		s += _la().exchange(gme, p, true, 0) * CpuWeights.g("look.gust_pick", 1.0)
	# OLD ISSUE 375: learned matchup — drag up what OUR Active fares best against.
	var gust_me = attacker if attacker != null else main.opponent_active_pokemon
	if gust_me != null and (is_current or p in main.player_bench):
		s += CpuWeights.g("learn.gust", 100.0) * cpu_learned_matchup(gust_me, p)
	return s

# OWN-POKEMON BENEFIT RECIPIENT — rank one of the CPU's own Pokemon (active or bench) as the target for
# a beneficial effect: attaching/moving Energy onto it, healing it, evolving it, or switching it in.
# `benefit` selects the weighting: "energy" (which Pokemon most needs this Energy to attack), "heal"
# (most damaged, but not if healing would be wasted on an already-healthy Pokemon), "evolve" (prefers
# the Active, since evolving the Active is immediately useful), "switch_in" (delegates to the existing
# bench-replacement scorer, which already weighs type matchup/HP/retreat cost).
func cpu_rank_benefit_recipient(pokemon: card_object, benefit: String, context_energy: card_object = null) -> float:
	if pokemon == null or pokemon.current_hp <= 0:
		return -INF
	var score := 10.0
	match benefit:
		"energy":
			var is_active: bool = (pokemon == main.opponent_active_pokemon)
			score += 20.0 if is_active else 0.0                   # the Active can use it THIS turn
			var best_unmet := 0
			for atk in pokemon.metadata.get("attacks", []):
				var unmet = get_unmet_energy_count(atk, pokemon)
				if unmet > 0:
					best_unmet = max(best_unmet, unmet)
					if context_energy != null:
						var provided = main.get_energy_provided_by_card(context_energy)
						for c in atk.get("cost", []):
							if c in provided: score += 15.0
							elif c == "Colorless": score += 5.0
			score += float(best_unmet) * 8.0                      # prefer the Pokemon furthest from attacking
		"heal":
			var missing = pokemon.get_max_hp() - pokemon.current_hp
			if missing <= 0:
				return -INF                                       # never waste healing on full HP
			score += float(missing)
			if pokemon == main.opponent_active_pokemon:
				score += 15.0                                     # the Active is under immediate threat
		"evolve":
			score += 25.0 if pokemon == main.opponent_active_pokemon else 0.0
		_:
			pass
	return score + cpu_decision_override(pokemon, "benefit_" + benefit)

# Pick the best of the CPU's own Pokemon to receive a benefit (see cpu_rank_benefit_recipient).
func cpu_pick_benefit_recipient(pool: Array, benefit: String, context_energy: card_object = null) -> card_object:
	var best: card_object = null
	var best_s := -INF
	for p in pool:
		var s := cpu_rank_benefit_recipient(p, benefit, context_energy)
		if s > best_s:
			best_s = s
			best = p
	return best

# ── Internal scoring helpers ──────────────────────────────────────────────────────────────────────

# Rough measure of how much damage a Pokemon threatens (its best attack's max estimate). Used to prefer
# weakening genuine attackers over inert Pokemon.
func _cpu_threat_score(pokemon: card_object) -> float:
	if pokemon == null:
		return 0.0
	var best := 0
	for atk in pokemon.metadata.get("attacks", []):
		var r = main.attack_effects.estimate_attack_damage_range(atk, pokemon, null)
		best = max(best, int(r.get("max", 0)))
	return float(best) * 0.5

# How much a given energy card advances the CPU's Active attacker toward an attack it can't yet afford.
func _cpu_energy_need_score(energy_card: card_object) -> float:
	var attacker = main.opponent_active_pokemon
	if attacker == null or energy_card == null:
		return 0.0
	var provided = main.get_energy_provided_by_card(energy_card)
	if provided.is_empty():
		return 0.0
	var need := 0.0
	for atk in attacker.metadata.get("attacks", []):
		if get_unmet_energy_count(atk, attacker) <= 0:
			continue                                              # already affordable — this energy doesn't unlock it
		for c in atk.get("cost", []):
			if c in provided:
				need += 12.0                                      # fills a typed requirement
			elif c == "Colorless":
				need += 4.0                                       # fills a Colorless slot
	return min(need, 45.0)

# True if the CPU is holding an Evolution card that evolves from this Basic (so keeping the Basic completes a line).
func _cpu_hand_has_evolution_of(basic: card_object) -> bool:
	var nm := str(basic.metadata.get("name", ""))
	for c in main.opponent_hand:
		if _ef(c) == _pn(nm):
			return true
	return false

# True if this Evolution card's pre-evolution is already in play or in the CPU's hand (so it isn't a dead card).
func _cpu_has_evolution_base(evo: card_object) -> bool:
	var base := str(evo.metadata.get("evolvesFrom", ""))
	if base == "":
		return false
	if main.opponent_active_pokemon != null and main.opponent_active_pokemon.metadata.get("name", "") == base:
		return true
	for bp in main.opponent_bench:
		if bp.metadata.get("name", "") == base:
			return true
	for c in main.opponent_hand:
		if c.metadata.get("name", "") == base:
			return true
	return false

######################################################################################################################################################
################################################ HUMAN-PLAY LAYER (OLD ISSUE 373) ######################################################################
######################################################################################################################################################
# OLD ISSUE 373: the opponent should sequence its turn the way a person would.
#   * Hand-replacing draw cards (Professor Oak, Oak's Research, Professor Elm, Gambler, Copycat, Desert Shaman,
#     Rocket's Admin.) wait until everything else worth doing has been done — Bill, searches, evolutions, benching,
#     the Energy attachment — unless the hand is stuck, in which case they go first to dig for plays.
#   * Draw Supporters are scored on how many cards they REALLY give (Birch with a full hand draws nothing, Steven's
#     Advice against a lone Active draws 1) minus what the hand loses (a held Stage 2 line, needed Energy).
#   * After a late draw the CPU develops again (evolve, bench, attach) instead of passing with a fresh hand.

const CPU_TRAINER_PLAY_THRESHOLD_BASE := 29.9
## TWEAKABLE (AUDIT 2026-11-23): Pokémon Flute's score when the Flute + Gust + Knock Out bait is on this turn.
const FLUTE_BAIT_SCORE := 80.0
## TWEAKABLE: most PlusPowers from hand the Flute bait may count on to make the Knock Out.
const FLUTE_MAX_PLUSPOWER := 2
## TWEAKABLE: Sabrina's Gaze - fewest OTHER cards in hand worth swapping, and the share of them that must be dead
## (can't be used now or next turn) to make it worth playing.
const GAZE_MIN_HAND := 3
const GAZE_DEAD_SHARE := 0.6
var CPU_TRAINER_PLAY_THRESHOLD: float:
	get: return CpuWeights.g("trainer.play_threshold", CPU_TRAINER_PLAY_THRESHOLD_BASE)
# The trainer phase the orchestrator is running: "early" (before evolutions/bench), "mid" (after them, before the
# Energy attachment) or "late" (after Energy and retreat).
var cpu_trainer_phase := "late"
var cpu_no_damage_streak := 0        # consecutive CPU attacks that did no damage while a damaging one was available
## ISSUE #455: why the CPU chose not to attack this turn ("" = it did not choose to skip). The
## autotester reads it so a deliberate skip is not flagged as a missed attack.
var cpu_skip_reason: String = ""
var cpu_last_retreat_turn := -99     # main.turn_number of the CPU's last voluntary retreat
var _turn_start_active: card_object = null   # ISSUE #366: the CPU's Active when its turn began
var cpu_final_power_check := false   # true only for the last power pass before the attack (turn-ending powers)
var cpu_undeveloped_draw := false    # ISSUE #398: a hand-replacer was just played; develop the new hand before another

# How each draw card treats the hand: "wipe" discards it, "shuffle" shuffles it back, "add" keeps it,
# "discard1" costs 1 card from hand.
const CPU_DRAW_CARDS := {
	"base1-88": "wipe",
	"ecard1-149": "shuffle", "ex6-98": "shuffle", "ex15-80": "shuffle", "neo1-96": "shuffle", "base3-60": "shuffle",
	"ecard1-138": "shuffle", "ex7-83": "shuffle", "ex15-73": "shuffle", "ecard3-123": "shuffle", "ex7-86": "shuffle",
	"ex1-89": "add", "ex9-82": "add", "ex16-80": "add", "ex5-92": "add", "ex16-83": "add",
	"ex3-88": "add", "ex15-82": "add", "pop2-11": "add", "ex8-90": "add", "ex13-89": "add", "ex12-73": "add",
	"ex10-86": "add", "ecard1-142": "add", "neo4-105": "add", "neo1-91": "add",
	"ex11-97": "discard1", "ex13-85": "discard1", "ex7-88": "discard1", "ex4-69": "discard1", "ex4-70": "discard1",
}

var _cpu_streak_attacker: card_object = null

# OLD ISSUE 373: situational attack adjustment (see cpu_phase_attack). Same scale as the rest of the attack scoring
# (score ≈ 2 × damage, +500 for a guaranteed KO).
func _cpu_attack_context_adjust(parsed_effects: Array, min_dmg: int, exp_dmg: int, player_hp: int, ko_threats: Dictionary, attacks: Array, index: int, text: String = "") -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null:
		return 0.0
	var adj := 0.0
	var kos := min_dmg >= player_hp
	if kos:
		var prizes_for_ko := 2 if main.is_ex_pokemon(foe) else 1
		if prizes_for_ko >= main.opponent_prize_cards.size() or main.player_bench.is_empty():
			adj += 1000.0                                  # this Knock Out wins the game
		elif prizes_for_ko == 2:
			adj += CpuWeights.g("attack.two_prize_ko", 80.0)
	var guaranteed: bool = bool(ko_threats.get("cpu_active_guaranteed_ko", false))
	var potential: bool = bool(ko_threats.get("cpu_active_potential_ko", false))
	var foe_max := _player_effective_damage_against(me, true)
	for e in parsed_effects:
		# OLD ISSUE 375 (think like a person): a condition the attack puts on OUR OWN Pokémon (Foul Odor, Dream Dance,
		# Outrage...) is a cost — the CPU used to count only the half that hit the player.
		if e.get("type", "") == "status" and e.get("target", "") == "self" and not kos:
			var sst: String = e.get("status", "")
			var already_self: bool = (me.special_condition == sst) if sst in ["Paralyzed", "Asleep", "Confused"] else ((me.is_poisoned) if sst == "Poisoned" else (me.is_burned if sst == "Burned" else false))
			if not already_self:
				var my_best := float(_cpu_best_damage(me, me.attached_energies, foe))
				var my_retreat: int = main.get_retreat_cost(me)
				var cost := 0.0
				match sst:
					"Confused": cost = 15.0 + minf(my_best, 60.0) * 0.3 * (1.5 if my_retreat >= 2 else 1.0)
					"Asleep": cost = 20.0 + minf(my_best, 60.0) * 0.35
					"Paralyzed": cost = 30.0 + minf(my_best, 60.0) * 0.5
					"Poisoned": cost = 15.0
					"Burned": cost = 12.0
				if guaranteed: cost *= 0.3   # going down next turn anyway
				adj -= cost * (0.5 if e.get("flip", "none") != "none" else 1.0)
			continue
		if e.get("type", "") != "status" or e.get("target", "") != "defender":
			continue
		var st: String = e.get("status", "")
		var already: bool = (foe.special_condition == st) if st in ["Paralyzed", "Asleep", "Confused"] else ((foe.is_poisoned) if st == "Poisoned" else (foe.is_burned if st == "Burned" else false))
		if already:
			continue
		var mult := 0.5 if e.get("flip", "none") != "none" else 1.0
		if e.get("flip", "none") != "none" and not _cpu_known_coins.is_empty():
			mult = 1.0 if (bool(_cpu_known_coins[0]) == (e.get("flip", "") == "heads")) else 0.0   # OLD ISSUE 375 FORESIGHT
		if kos:
			# A Knocked Out Pokémon keeps no Special Condition — don't let it decide between two KOs.
			var base_v := {"Paralyzed": 80.0, "Asleep": 50.0, "Confused": 40.0, "Poisoned": 30.0, "Burned": 25.0}
			adj -= float(base_v.get(st, 0.0)) * mult
			continue
		# OLD ISSUE 375 (the user's rule — think like a person): a condition is worth what it stops, for as long as it STICKS.
		#   Paralysis = one turn: their next attack and retreat are stopped. Best on a cheap retreater (which would just
		#               walk out of Confusion) — and only half as good when it's a coin flip.
		#   Confusion = until they retreat / evolve: each attack has a 50% chance to fail and hurt themselves. It sticks to
		#               a big, expensive-to-retreat Pokémon, or one that's about to KO us (they won't want to retreat it),
		#               or one with nowhere to retreat to — then it beats a risky one-turn stall, ESPECIALLY when we're
		#               going down anyway (its 50% stop on that attack is guaranteed, the flip isn't).
		var v := cpu_status_value(st, exp_dmg, ko_threats) * CpuWeights.g("attack.status_value", 1.0)
		adj += v * mult
	# Defensive "prevent all damage done to this Pokémon" attacks (Scrunch, Agility-style, ...): the right play when
	# the next attack would Knock us Out and we can't Knock them Out first; a wasted turn otherwise. (Mewtwo's
	# Barrier wording is scored separately in cpu_phase_attack.)
	if text != "" and "prevent all effects of attacks, including damage" not in text and "prevent all damage done to" in text 			and ("done to " + me.metadata.get("name", "").to_lower() in text or "this pokémon" in text) and not kos:
		var flip_w := 0.5 if "flip" in text else 1.0
		if guaranteed and not bool(ko_threats.get("cpu_active_dies_to_status", false)): adj += CpuWeights.g("attack.protect_when_doomed", 70.0) * flip_w
		elif potential: adj += CpuWeights.g("attack.protect_when_threatened", 30.0) * flip_w
		elif exp_dmg <= 0: adj -= 25.0

	# OLD ISSUE 375 (the user's rule): "damage done to this Pokémon during your opponent's next turn is reduced by N"
	# (Teary Eyes, Minimize...). Compare what the reduction SAVES (as a share of our HP) with what our best other attack
	# DEALS (as a share of their HP). A 120 HP opponent hitting our 40 HP Teddiursa for 20: Teary Eyes saves 50% of our HP,
	# Scratch deals 8% of theirs — stall, and spend the turns attaching / evolving / building the Bench instead.
	var defensive_ok := false
	var tl := text.to_lower()
	if not kos and "reduced by" in tl and ("during your opponent's next turn" in tl or "during your opponent’s next turn" in tl) and "damage done to" in tl:
		var red: int = main.attack_effects.extract_number_before(tl, " (after applying") if "(after applying" in tl else 0
		if red <= 0:
			var m := RegEx.create_from_string("reduced by ([0-9]+)")
			var r = m.search(tl)
			red = int(r.get_string(1)) if r != null else 0
		var incoming := foe_max
		if red > 0 and incoming > 0:
			var saved := float(mini(red, incoming))
			var best_alt := 0.0
			for j in range(attacks.size()):
				if j == index or get_unmet_energy_count(attacks[j], me) > 0 or main.is_attack_disabled(me, attacks[j].get("name", "")):
					continue
				best_alt = maxf(best_alt, float(main.attack_effects.estimate_attack_damage_range(attacks[j], me, foe).get("expected", 0)))
			var save_share := saved / maxf(1.0, float(me.current_hp))
			var deal_share := best_alt / maxf(1.0, float(foe.current_hp))
			var building: bool = main.opponent_bench.size() > 0 or main.opponent_hand.any(func(c): return c.metadata.get("supertype", "") == "Pokémon")
			var bonus := (save_share - deal_share) * CpuWeights.g("attack.damage_reduction_stall", 100.0) * (1.0 if saved >= incoming * 0.5 else 0.5) + (10.0 if building else 0.0)
			if bonus > 0.0:
				defensive_ok = true
			adj += bonus

	# OLD ISSUE 375 (user: "think like a human"): SETUP attacks. Early, on an undeveloped board, a person fills the Bench /
	# evolves / accelerates Energy rather than poking for 10-20. Matched on wording, so every card that says the same
	# thing is covered (Call for Friends, Look for Friends, Ascension, Hatch, Fast Evolution, Collect, Energy Stream...).
	if not kos and tl != "":
		var setup := _cpu_setup_attack_value(tl, me, guaranteed) * CpuWeights.g("attack.setup_value", 1.0)
		if setup > 0.0:
			adj += setup

	# OLD ISSUE 375: learned attack value (self-play) — e.g. poison vs high HP, Paralysis vs a Power holder, bench damage vs
	# a Bench of stallers. 0 until a learned table exists.
	adj += CpuWeights.g("learn.attack", 100.0) * cpu_learned_attack_value(me, attacks[index], foe)

	# Stall guard: a non-damaging attack again while a damaging one is available.
	if exp_dmg <= 0 and not kos and cpu_no_damage_streak > 0 and _cpu_streak_attacker == me:
		var damaging_alt := false
		for j in range(attacks.size()):
			if j == index or get_unmet_energy_count(attacks[j], me) > 0 or main.is_attack_disabled(me, attacks[j].get("name", "")):
				continue
			if int(main.attack_effects.estimate_attack_damage_range(attacks[j], me, foe).get("expected", 0)) > 0:
				damaging_alt = true
				break
		if damaging_alt:
			adj -= CpuWeights.g("attack.stall_penalty", 45.0) * cpu_no_damage_streak * (0.5 if defensive_ok else 1.0)   # OLD ISSUE 375: a justified stall is penalised less
	return adj

## OLD ISSUE 375 (the user's rule — think like a person): what inflicting Special Condition `st` on the player's Active is
## worth right now — what it stops, for as long as it STICKS. Shared by attack choice (_cpu_attack_context_adjust)
## and every "choose 1 Special Condition" effect (Attack_Effects.choose_special_condition), so the same reasoning
## applies to every card. Coin flips are NOT applied here (callers multiply by 0.5).
func cpu_status_value(st: String, exp_dmg: int, ko_threats: Dictionary) -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null:
		return 0.0
	var guaranteed: bool = bool(ko_threats.get("cpu_active_guaranteed_ko", false))
	var potential: bool = bool(ko_threats.get("cpu_active_potential_ko", false))
	var foe_max := _player_effective_damage_against(me, true)
	var threat_stop := CpuWeights.g("status.stop_lethal", 90.0) if guaranteed else (CpuWeights.g("status.stop_threat", 45.0) if potential else 0.0)   # value of stopping their next attack
	var retreat: int = main.get_retreat_cost(foe)
	var stays := 1.0                                                           # turns it likely stays Active
	if main.player_bench.is_empty():
		stays = 4.0
	else:
		if retreat >= 2: stays += 1.0
		if retreat >= 3: stays += 1.0
		if foe.current_hp - exp_dmg >= 80: stays += 1.0
		if guaranteed or potential: stays += 1.0                                 # they'll keep attacking with it
		if retreat <= 1 and not (guaranteed or potential): stays = 1.0           # they'll just retreat out of it
		stays = minf(stays, 4.0)
	var per_turn := 8.0 + minf(float(foe_max), 60.0) * 0.25                   # self-damage + half their attacks lost
	var v := 0.0
	match st:
		"Paralyzed":
			v = (threat_stop + 10.0 * min(retreat, 3) + (10.0 if foe_max > 0 else 0.0)) * CpuWeights.g("status.paralysis", 1.0)
		"Asleep":
			v = threat_stop * 0.5 + 6.0 * min(retreat, 3) + (6.0 if foe_max > 0 else 0.0) + per_turn * 0.5 * (stays - 1.0)
		"Confused":
			v = (threat_stop * 0.5 + per_turn * stays) * CpuWeights.g("status.confusion", 1.0)
		"Poisoned", "Burned":
			# Chip damage pays off on a big Pokémon that stays in, not on one we KO next turn anyway.
			var left: int = foe.current_hp - exp_dmg
			if left <= exp_dmg: v = -10.0
			else: v = (6.0 if st == "Poisoned" else 5.0) * stays + (6.0 if foe.current_hp >= 80 else 0.0)
	if foe_max == 0 and foe.attached_energies.is_empty() and st in ["Paralyzed", "Asleep", "Confused"]:
		v -= 25.0                                                              # it can't attack anyway
	return v


## OLD ISSUE 375: the CPU's pick for "choose 1 Special Condition" — the condition worth the most on this board.
func cpu_pick_status(allowed: Array) -> String:
	var foe = main.player_active_pokemon
	var threats := evaluate_ko_threats()
	var best := ""
	var best_v := -INF
	for st in allowed:
		if foe != null and ((st in ["Paralyzed", "Asleep", "Confused"] and foe.special_condition == st) or (st == "Poisoned" and foe.is_poisoned) or (st == "Burned" and foe.is_burned)):
			continue
		var v := cpu_status_value(st, 0, threats)
		if v > best_v:
			best_v = v
			best = st
	return best


## OLD ISSUE 375: what a setup attack's effect is worth on THIS board (0 when it isn't a setup attack).
func _cpu_setup_attack_value(tl: String, me: card_object, doomed: bool) -> float:
	var flip := 0.5 if "flip a coin" in tl else 1.0
	var bench: int = main.opponent_bench.size()
	var room: int = main.get_max_bench_size() - bench
	var deck: Array = main.opponent_deck
	var v := 0.0
	if "search your deck" in tl and "onto your bench" in tl:
		if room > 0 and deck.any(func(c): return main.is_basic_pokemon(c)):
			v = 35.0 if bench <= 1 else (20.0 if bench <= 3 else 6.0)
	elif "search your deck for a card that evolves from" in tl and ("put it onto" in tl or "attach that card to" in tl):
		var my_name: String = me.metadata.get("name", "")
		if deck.any(func(c): return _ef(c) == _pn(my_name)):
			v = 45.0 * (0.5 if doomed else 1.0)
	elif ("search your deck" in tl or "reveal cards from your deck until" in tl) and "into your hand" in tl:
		v = 14.0 + (10.0 if main.opponent_hand.size() <= 3 else 0.0)
	elif tl.begins_with("draw "):
		var n: int = main.attack_effects.extract_number_before(tl, " card")
		if n > 0 and main.opponent_deck.size() > n + 3:
			v = float(n) * (7.0 if main.opponent_hand.size() <= 4 else 3.0)
	elif "attach" in tl and "energy" in tl and ("discard pile" in tl or "from your deck" in tl):
		var need := 0
		for p in get_all_cpu_field_pokemon():
			need += main.powers_and_bodies._cpu_unmet_energy(p)
		v = 16.0 if need > 0 else 3.0
	elif "from your discard pile into your hand" in tl:
		v = 12.0
	return v * flip

## ISSUE #413: a Trainer that attaches to a Pokemon to change this turn's attack or the next incoming one.
func cpu_is_attach_for_turn(card: card_object) -> bool:
	if card == null:
		return false
	var cname: String = card.metadata.get("name", "")
	return cname in ["PlusPower", "Defender"] or "Technical Machine" in card.metadata.get("subtypes", [])

func cpu_is_hand_replacer(card: card_object) -> bool:
	return card != null and CPU_DRAW_CARDS.get(card.uid.to_lower(), "") in ["wipe", "shuffle"]

# Expected number of NEW cards a draw card puts in hand (before any discard cost).
func _cpu_draw_card_count(uid: String, hand_others: int) -> float:
	match uid:
		"base1-88", "neo1-96": return 7.0
		"ecard1-149", "ex6-98", "ex15-80": return 5.0
		"base3-60": return 4.5
		"ecard1-138", "ex7-83", "ex15-73": return float(main.player_hand.size())
		"ecard3-123": return 4.0
		"ex7-86": return float(main.opponent_prize_cards.size())
		"ex1-89", "ex9-82", "ex16-80": return float(maxi(0, 6 - hand_others))
		"ex5-92", "ex16-83": return float(main.card_ops.get_all_pokemon_in_play(false).size())
		"ex3-88", "ex15-82", "pop2-11": return 2.0          # draw 3, discard the worst 1
		"ex8-90", "ex13-89": return 2.5
		"ex12-73": return 2.5                                 # draw 3, the player may draw 1
		"ex10-86":
			var s2 = get_all_cpu_field_pokemon().any(func(p): return "Stage 2" in p.metadata.get("subtypes", []))
			return 1.0 if s2 else 3.0
		"ecard1-142": return 2.0
		"neo1-91": return 2.0                                 # heads: draw 4
		"neo4-105": return float(maxi(0, 4 - hand_others))
		"ex11-97": return float(maxi(0, main.player_hand.size() - maxi(0, hand_others - 1)))
		"ex13-85", "ex7-88", "ex4-69", "ex4-70": return 3.0
	return 0.0

# What the CPU gives up if the rest of its hand is discarded / shuffled away (higher = worse to lose).
func cpu_hand_loss_value(exclude: card_object) -> float:
	var loss := 0.0
	for c in main.opponent_hand:
		if c == exclude or cpu_is_hand_replacer(c):
			continue
		var keep: float = main.trainer_effects._score_card_for_discard(c)
		loss += maxf(0.0, keep - 30.0) * 0.35
	return loss

# Cards in hand the CPU can still do something useful with this turn (bench, evolve, attach, a worthwhile trainer).
func cpu_hand_actionable_count(exclude: card_object) -> int:
	var n := 0
	var room = main.get_max_bench_size() - main.opponent_bench.size()
	for c in main.opponent_hand:
		if c == exclude:
			continue
		var st: String = c.metadata.get("supertype", "")
		if st == "Pokémon":
			if main.is_basic_pokemon(c):
				if room > 0: n += 1
			elif not main.get_valid_evolution_targets(c, true).is_empty():
				n += 1
		elif st == "Energy":
			if not main.opponent_energy_played_this_turn: n += 1
		elif main.trainer_effects.is_trainer_card(c):
			if c.uid == LASS_UID or cpu_is_hand_replacer(c):
				continue
			if cpu_score_trainer_card(c) > CPU_TRAINER_PLAY_THRESHOLD:
				n += 1
	return n

# True when nothing in hand can be used this turn — the moment to throw it away for a new one.
func cpu_hand_is_stuck(exclude: card_object = null) -> bool:
	return cpu_hand_actionable_count(exclude) == 0

# OLD ISSUE 373: board-aware score for every draw card in CPU_DRAW_CARDS.
func _cpu_score_draw_card(card: card_object) -> float:
	var uid := card.uid.to_lower()
	var mode: String = CPU_DRAW_CARDS.get(uid, "add")
	if uid == "base1-88" and CpuWeights.on("rule.v2_oak"):
		return _cpu_score_professor_oak_v2(card)   # CPU v2
	var hand_others: int = main.opponent_hand.size() - 1
	var new_cards := _cpu_draw_card_count(uid, hand_others)
	var deck_n: int = main.opponent_deck.size()
	if mode in ["wipe", "shuffle"]:
		deck_n += hand_others if mode == "shuffle" else 0
	# Never draw ourselves out of the game.
	if new_cards >= float(deck_n) - 1.0:
		return -100.0
	if new_cards <= 0.0:
		return -100.0
	# ISSUE #508 (user rule): Steven's Advice draws one card per Pokémon the player has in play, so it is
	# worth more the longer it is held. 3+ cards: any time. 2: only when losing badly (2+ Prizes behind), the
	# hand is otherwise empty with no Energy attached yet, or the Active is about to be Knocked Out. 1: only
	# as a last resort - a dead hand facing a guaranteed Knock Out.
	if uid in ["ex5-92", "ex16-83"] and new_cards < 3.0:
		var thr: Dictionary = evaluate_ko_threats()
		var about_to_die: bool = bool(thr.get("cpu_active_guaranteed_ko", false))
		var at_risk: bool = about_to_die or bool(thr.get("cpu_active_potential_ko", false))
		var losing_badly: bool = main.opponent_prize_cards.size() - main.player_prize_cards.size() >= 2
		var empty_no_energy: bool = hand_others == 0 and not main.opponent_energy_played_this_turn
		var ok: bool
		if new_cards >= 2.0:
			ok = losing_badly or empty_no_energy or at_risk
		else:
			ok = about_to_die and cpu_hand_is_stuck(card)
		if not ok:
			return -100.0
	var hand_after := float(hand_others) + new_cards
	if mode in ["wipe", "shuffle"]:
		hand_after = new_cards
	# Each new card is worth less once the hand is already big.
	var per := 12.0 if hand_after <= 8.0 else 6.0
	var score := 20.0 + new_cards * per
	match mode:
		"wipe":
			score -= cpu_hand_loss_value(card)
			if cpu_hand_is_stuck(card): score += 15.0
			# ISSUE #398 / 2026-11-10 (user): never wipe away an evolution the board can take THIS turn or
			# NEXT turn - a Stage 1 for a Basic in play, a Stage 2 for a Stage 1, a Basic for its baby - even
			# when it can't go on until next turn (the Basic was benched or evolved this turn). It used to
			# check only "can evolve right now" and only cost -40, so a Stage 1 for a just-benched Basic was
			# discarded. Now it is a hard no.
			var in_play: Array = []
			for p in get_all_cpu_field_pokemon():
				if p != null:
					in_play.append(String(p.metadata.get("name", "")))
			for c in main.opponent_hand:
				if c == card or c.metadata.get("supertype", "") != "Pokémon":
					continue
				var from := String(c.metadata.get("evolvesFrom", ""))
				if from != "" and from in in_play:
					print("CPU OAK FIX: not wiping the hand - ", c.metadata.get("name", ""), " evolves from ", from, " in play")
					return -100.0
		"shuffle":
			score -= cpu_hand_loss_value(card) * 0.7
			if cpu_hand_is_stuck(card): score += 15.0
			if uid == "base3-60": score -= 15.0                                   # Gambler: tails = 1 card
			# CPU v2: Gambler averages 4.5 cards - shuffling away 4+ cards (even poor ones) for that is a loss on average.
			if uid == "base3-60" and CpuWeights.on("rule.v2_oak") and hand_others >= 4:
				score -= float(hand_others - 3) * 12.0
			if uid == "neo1-96": score -= 5.0                                     # Elm: no more Trainers this turn
			if uid == "ecard3-123" and main.player_hand.size() <= 3: score -= 10.0  # Desert Shaman refills them too
			if uid == "ex7-86" and main.player_prize_cards.size() > main.opponent_prize_cards.size(): score -= 15.0
		"discard1":
			var pool: Array = main.opponent_hand.filter(func(c): return c != card)
			if uid in ["ex4-69", "ex4-70"]:
				pool = pool.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon")
			if pool.is_empty():
				return -100.0
			var cheapest := INF
			for c in pool:
				cheapest = minf(cheapest, main.trainer_effects._score_card_for_discard(c))
			score -= maxf(0.0, cheapest - 25.0) * 0.4
	if uid == "ex12-73" or uid == "ecard3-123": score -= 3.0
	return clampf(score, -100.0, 95.0)

# OLD ISSUE 373: the score used when the CPU decides what to PLAY (the plain cpu_score_trainer_card is also used for
# keep/discard decisions, where "not now" must not read as "worthless").
func cpu_score_trainer_for_play(card: card_object) -> float:
	var s := cpu_score_trainer_card(card)
	if s <= CPU_TRAINER_PLAY_THRESHOLD:
		return s
	# 2026-11-21 COIN FORESIGHT (an opponent ticked "Coin foresight"): a Trainer that does nothing on tails (Poké Ball,
	# Energy Removal 2, Super Scoop Up...) is held when it knows the next coin is tails.
	if CpuWeights.cheating_coins():
		var rules = card.metadata.get("rules", [])
		var t: String = (" ".join(rules) if rules is Array else str(rules)).to_lower()
		if "flip a coin. if heads" in t and not "if tails" in t and not "flip 2" in t and not "until you get tails" in t:
			var next: Array = main.peek_coins(1)
			if not next.is_empty() and not bool(next[0]):
				print("COIN FORESIGHT: CPU holds ", card.metadata.get("name", ""), " - it knows the coin lands tails")
				return -50.0
	# ISSUE #413: cards that go ON a Pokemon for this turn's attack / the opponent's next one (PlusPower, Defender,
	# Technical Machines) are scored against the board as it is NOW - played before evolving / attaching / retreating
	# they backed a Pokemon that then changed (PlusPower on an Active that then evolved and couldn't attack).
	if cpu_trainer_phase != "late" and cpu_is_attach_for_turn(card):
		return -50.0
	# CPU v2 (think like a person): Computer Search that would throw away an Energy we could attach this turn waits until
	# the attach is done (attach one, then discard the spares) - unless what it fetches IS Energy (a DCE must come first).
	if CpuWeights.on("rule.v2_search") and card.uid.to_lower() == "base1-71" and cpu_trainer_phase != "late" \
			and not main.opponent_energy_played_this_turn and _cpu_search_plan.get("source") == card \
			and main.opponent_hand.size() >= 4:   # after the attach it must still have 2 cards to discard
		var tgt: card_object = _cpu_search_plan["card"]
		if tgt.metadata.get("supertype", "") != "Energy":   # evolutions / Trainers still land before the attack (late redevelop)
			for d in _cpu_search_plan["discards"]:
				if d.metadata.get("supertype", "") == "Energy" and get_all_cpu_field_pokemon().any(func(p): return cpu_energy_tryon(p, d)["now"]):
					print("CPU v2: Computer Search waits until the Energy is attached (it would discard ", d.metadata.get("name", ""), ")")
					return -50.0
	if CpuWeights.on("rule.hold_draw_cards") and cpu_is_hand_replacer(card):
		var stuck := cpu_hand_is_stuck(card)
		var reason := ""
		# CPU v2 (user, 2026-11-14): a second Oak in the same turn only when the hand it would throw away is completely
		# dead. Two Potions, four Energy and an Oak is NOT dead - attach next turn, Potion after their attack, see the draw.
		if CpuWeights.on("rule.v2_oak") and cpu_replacers_this_turn >= 1 and not cpu_hand_is_dead(card):
			print("CPU v2: holding ", card.metadata.get("name", ""), " - already refreshed the hand this turn and it isn't dead")
			return -60.0
		# ISSUE #398: a card that throws the hand away (Professor Oak, Birch...) waits for the LATE phase -
		# after Bill and the other Trainers, evolving, benching, the Energy attachment and retreat - unless
		# nothing in the hand can be used at all. It used to be allowed in the "mid" phase whenever there
		# was no Energy left to attach, which threw away playable Basics / evolutions the CPU then never
		# got to play (the orchestrator only re-developed after the late phase).
		if cpu_trainer_phase in ["early", "mid"] and not stuck:
			reason = "develop the board first" if cpu_trainer_phase == "early" else "use the hand first (bench, evolve, attach, other Trainers)"
		# ISSUE #398 (retest): a draw card just refilled the hand and the orchestrator hasn't developed with it
		# yet - Oak straight into a second Oak threw away the Pokemon/Energy it had just drawn.
		elif cpu_undeveloped_draw and not stuck:
			reason = "play the cards it just drew first"
		else:
			for c in main.opponent_hand:
				if c == card or not main.trainer_effects.is_trainer_card(c) or c.uid == LASS_UID or cpu_is_hand_replacer(c):
					continue
				if cpu_score_trainer_card(c) > CPU_TRAINER_PLAY_THRESHOLD:
					reason = "play " + c.metadata.get("name", "") + " first"
					break
		if reason != "":
			return -50.0
	return s

# Rank how good it is to "scoop" one of the CPU's own Pokémon back to hand. `returns_all` = Super Scoop Up /
# Mr. Briney (everything comes back) vs Scoop Up (only the Basic; the rest is discarded). Higher = better; a value
# below ~40 means "keep the card for a real emergency".
func cpu_scoop_value(p: card_object, returns_all: bool) -> float:
	if p == null:
		return -INF
	var active = main.opponent_active_pokemon
	if p == active and main.opponent_bench.is_empty():
		return -INF
	var max_hp := p.get_max_hp()
	var missing := max_hp - p.current_hp
	var v := 0.0
	if p == active:
		var threats := evaluate_ko_threats()
		if bool(threats.get("cpu_active_guaranteed_ko", false)):
			v += 90.0                                   # saves a Prize
		elif bool(threats.get("cpu_active_potential_ko", false)):
			v += 45.0
		if p.special_condition in ["Paralyzed", "Asleep"]: v += 25.0
		elif p.special_condition == "Confused" or p.is_poisoned or p.is_burned: v += 10.0
	elif p.current_hp <= 20 and main.powers_and_bodies._player_can_damage_cpu_bench():
		v += 40.0
	# Damage wiped. A big-HP Pokémon that is badly hurt is the textbook scoop.
	v += float(missing) * 0.5
	if missing * 2 < max_hp and v < 60.0:
		v -= 30.0                                         # not hurt enough to spend the card on
	# Rebuild cost.
	if returns_all:
		v -= p.attached_energies.size() * 6.0 + p.attached_pre_evolutions.size() * 8.0
	else:
		v -= p.attached_energies.size() * 22.0 + p.attached_pre_evolutions.size() * 18.0
		v -= p.attached_cards.size() * 8.0
	if main.is_ex_pokemon(p): v += 15.0                  # a 2-Prize body
	return v

func cpu_pick_scoop_target(pool: Array, returns_all: bool, min_value: float = 40.0) -> card_object:
	var best: card_object = null
	var best_v := min_value
	for p in pool:
		var v := cpu_scoop_value(p, returns_all)
		if v > best_v:
			best_v = v
			best = p
	return best

func _cpu_score_scoop_family(returns_all: bool, coin: bool, pool_filter: Callable = Callable()) -> float:
	var pool: Array = get_all_cpu_field_pokemon()
	if pool_filter.is_valid():
		pool = pool.filter(pool_filter)
	var best_v := -INF
	for p in pool:
		best_v = maxf(best_v, cpu_scoop_value(p, returns_all))
	if best_v < 40.0:
		return -50.0
	return clampf(30.0 + best_v * (0.35 if coin else 0.5), 31.0, 90.0)

# How "alive" an Evolution card is: 3 = its pre-evolution is in play, 2 = in hand, 1 = (Stage 2) the Basic of its
# line is in play/hand, 0 = only the deck can supply it, -1 = no route left at all.
func cpu_evolution_line_state(evo: card_object) -> int:
	var base := _pn(str(evo.metadata.get("evolvesFrom", "")))   # ISSUE #564: "Totodile" matches Totodile δ
	if base == "":
		return -1
	var field: Array = get_all_cpu_field_pokemon()
	if field.any(func(p): return _pn(p.metadata.get("name", "")) == base):
		return 3
	if main.opponent_hand.any(func(c): return c != evo and _pn(c.metadata.get("name", "")) == base):
		return 2
	if "Stage 2" in evo.metadata.get("subtypes", []):
		for p in field:
			if main.is_basic_pokemon(p) and main.trainer_effects._basic_matches_stage2(p, evo):
				return 3 if main.opponent_hand.any(func(c): return c.uid.to_lower() in ["ex2-88", "ex9-83", "ex13-90", "pop5-7"] or c.uid.to_lower() == "base1-76") else 1
		for c in main.opponent_hand:
			if main.is_basic_pokemon(c) and main.trainer_effects._basic_matches_stage2(c, evo):
				return 1
	if main.opponent_deck.any(func(c): return _pn(c.metadata.get("name", "")) == base):
		return 0
	return -1


## ISSUE #564: names with the δ stripped (main.evo_plain_name), so the CPU's evolution maths treats "Croconaw δ
## evolves from Totodile" as fitting a Totodile δ - the same rule can_evolve_from has used since #543.
static func _pn(n) -> String:
	return str(n).replace(" δ", "").replace("δ", "").strip_edges()

static func _ef(c) -> String:
	return _pn(c.metadata.get("evolvesFrom", "")) if c != null else ""

# Value of an Energy card in hand to the CPU's whole board (higher = keep).
func cpu_hand_energy_keep(energy: card_object) -> float:
	var hand_energy: Array = main.opponent_hand.filter(func(c): return c.metadata.get("supertype", "") == "Energy")
	if hand_energy.size() <= 1 and not main.opponent_energy_played_this_turn:
		return 90.0
	var need := cpu_energy_need_value(energy)          # 10 base, +6 per unmet typed cost it pays, +15 special
	# Copies of the same Energy beyond the first are worth less.
	var same := hand_energy.filter(func(c): return c.metadata.get("name", "") == energy.metadata.get("name", "")).size()
	var v := 20.0 + minf(need, 50.0)
	if same >= 3: v -= 20.0
	elif same == 2: v -= 8.0
	if hand_energy.size() >= 4: v -= 15.0
	return clampf(v, 10.0, 85.0)

# OLD ISSUE 373: take a face-up Prize the CPU wants rather than a random one (face-down Prizes stay random).
# OLD ISSUE 375 (user): the CPU does NOT know its face-down Prizes — those are picked at random. Only Prizes it can see
# (an effect turned them over, or Here Comes Team Rocket! put its side face up) are chosen on purpose.
func cpu_pick_prize(prizes: Array) -> card_object:
	if CpuWeights.cheating_cards():
		return cpu_pick_best_keep(prizes)
	var face_up: Array = prizes.filter(func(c): return main.prize_is_face_up(c, true))
	var face_down: Array = prizes.filter(func(c): return not main.prize_is_face_up(c, true))
	if face_up.is_empty():
		return prizes[randi() % prizes.size()]
	var best = cpu_pick_best_keep(face_up)
	if face_down.is_empty() or cpu_rank_keep_value(best) >= 55.0:
		return best
	return face_down[randi() % face_down.size()]

############################################### Section G: POKEMON POWER SYSTEM ######################################################################

# Opens the Pokemon Power selection menu
func opponent_take_prize_card() -> void:
	if main.opponent_prize_cards.size() == 0:
		return
	
	# OLD ISSUE 373: a face-up Prize (Island Hermit, Card-Flip Game, ...) is taken on purpose when it is worth it.
	var chosen_card = cpu_pick_prize(main.opponent_prize_cards)
	
	await main.show_message("OPPONENT TAKES A PRIZE CARD!")
	if main._should_bail(): return
	await main.take_prize_card(chosen_card, true)
	if main._should_bail(): return

################################################## END OPPONENT PRIORITISE FUNCTIONALITY FUNCTIONS ###################################################
######################################################################################################################################################

######################################################################################################################################################
#  ########  ######     ##     ########  ##    ##  ########  ######          &&&&&&&          #######    #######  ##      ##  ########  ######    #######
#     ##     ##   ##   ####       ##     ###   ##  ##        ##   ##        &&      &         ##    ##  ##     ## ##      ##  ##        ##   ##  ##
#     ##     ######   ##  ##      ##     ## ## ##  ########  ######    ###  &&&&&&      ###   #######   ##     ## ##  ##  ##  ########  ######    #######
#     ##     ##  ##  ########     ##     ##  ####  ##        ##  ##        &&     &&&         ##        ##     ## ## #### ##  ##        ##  ##         ##
#     ##     ##   ## ##      ## #######  ##   ###  ########  ##   ##        &&&&&& &          ##         #######   ###  ###   ########  ##   ##  #######
######################################################################################################################################################
##################################################### TRAINER CARD & POKEMON POWER FUNCTIONS ########################################################

############################################### Section A: HELPER FUNCTIONS #########################################################################

# Returns true if the Pokemon has any status condition that blocks Pokemon Powers



# Chooses bench damage targets sorted by lowest HP first (maximize KOs)
func cpu_choose_bench_damage_targets(count: int, damage_per: int) -> Array:
	var bench = main.player_bench
	if bench.size() == 0:
		return []
	var targets = bench.duplicate()
	targets.sort_custom(func(a, b): return a.current_hp < b.current_hp)
	return targets.slice(0, min(count, targets.size()))


######################################################################################################################################################
############################################## BASE3 (FOSSIL) CPU SCORING ############################################################################
######################################################################################################################################################

func _cpu_score_mr_fuji() -> float:
	# Good if a bench pokemon is heavily damaged
	var best_damage = 0
	for bp in main.opponent_bench:
		var dmg = int(bp.metadata.get("hp", "0")) - bp.current_hp
		if dmg > best_damage:
			best_damage = dmg
	if best_damage >= 40:
		return 50.0 + best_damage
	if best_damage >= 20:
		return 20.0
	return -50.0  # No damaged bench pokemon, not useful

func _cpu_score_gambler() -> float:
	var hand = main.opponent_hand
	# Only gamble if hand is very small (desperate for cards)
	if hand.size() <= 2:
		return 60.0
	if hand.size() <= 3:
		return 30.0
	# With bigger hands, risk of losing good cards is too high
	return -50.0

# AUDIT 2026-11-18 #75: Lanette's Net Search - worth it by how many different-type Basics the deck can give that the
# Bench has room for, less when the hand already holds Basics to bench; never with nothing to find.
func _cpu_score_lanettes_net_search() -> float:
	var types := {}
	for c in main.opponent_deck:
		if main.is_basic_pokemon(c) and "Baby" not in c.metadata.get("subtypes", []) and not c.metadata.get("types", []).is_empty():
			types[c.metadata.get("types")[0]] = true
	if types.is_empty():
		return -100.0
	var room: int = main.get_max_bench_size() - main.opponent_bench.size()
	var hand_basics: int = main.opponent_hand.filter(func(c): return main.is_basic_pokemon(c)).size()
	var useful: int = mini(mini(types.size(), 3), maxi(0, room - hand_basics))
	if useful <= 0:
		return 15.0   # still fills the hand with evolution bases, but low
	return clampf(35.0 + 10.0 * float(useful) - 5.0 * float(hand_basics), 31.0, 70.0)

# AUDIT 2026-11-18 #83/#85: Archie / Maxie - a Team Pokémon from `pool` straight onto the Bench as a Basic. Useless with a
# full Bench or nothing to find; best when it skips evolving (a Stage 1 / Stage 2), worse when the Stage 2 lands at <= 20 HP.
func _cpu_score_ex4_team_bench(team: String, pool: Array) -> float:
	if main.opponent_bench.size() >= main.get_max_bench_size():
		return -100.0
	var cands: Array = pool.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon" and team in c.metadata.get("name", ""))
	if cands.is_empty():
		return -100.0
	var s := 45.0
	for c in cands:
		var st: Array = c.metadata.get("subtypes", [])
		if "Stage 2" in st:
			s = maxf(s, 70.0 if int(c.metadata.get("hp", "0")) > 40 else 30.0)
		elif "Stage 1" in st:
			s = maxf(s, 65.0)
	return s

# AUDIT 2026-11-18 #84/#86/#89: Dual Ball / Team Aqua Ball / Team Magma Ball - a (coin-flip) Basic / Team search: useless
# when the deck has nothing it can find; better with an empty-ish Bench.
func _cpu_score_ex4_basic_search(any_stage: bool, team: String) -> float:
	var cands: Array = main.opponent_deck.filter(func(c):
		if c.metadata.get("supertype", "") != "Pokémon": return false
		if team != "" and not (team in c.metadata.get("name", "")): return false
		return any_stage or main.is_basic_pokemon(c))
	if cands.is_empty():
		return -100.0
	var room: int = main.get_max_bench_size() - main.opponent_bench.size()
	var s := 32.0 + 6.0 * float(mini(room, 3))
	if get_all_cpu_field_pokemon().size() <= 2: s += 10.0
	return clampf(s, 31.0, 60.0)

# AUDIT 2026-11-18 #87/#90: Team Aqua / Magma Belt - only works when a Team Pokémon of that team in play (the Active best)
# has an evolution left in the deck.
func _cpu_score_ex4_belt(team: String) -> float:
	var best := -100.0
	for p in get_all_cpu_field_pokemon():
		if not (team in p.metadata.get("name", "")):
			continue
		if p.attached_cards.any(func(t): return "Pokémon Tool" in t.metadata.get("subtypes", [])):
			continue
		if main.opponent_deck.any(func(c): return c.metadata.get("supertype", "") == "Pokémon" and main.can_evolve_from(c, p)):
			best = maxf(best, 50.0 if p == main.opponent_active_pokemon else 35.0)
	return best

# AUDIT 2026-11-18 #88/#91: Team Aqua / Magma Conspirator - up to 2 Basic Team Pokémon / basic Energy from the deck.
func _cpu_score_ex4_conspirator(team: String) -> float:
	var n := 0
	var energy_need := 0.0
	for c in main.opponent_deck:
		if c.metadata.get("supertype", "") == "Pokémon" and main.is_basic_pokemon(c) and team in c.metadata.get("name", ""):
			n += 1
		elif main.attack_effects.gym1_is_basic_energy(c):
			n += 1
			energy_need = maxf(energy_need, cpu_energy_need_value(c))
	if n == 0:
		return -100.0
	var s := 35.0 + (10.0 if n >= 2 else 0.0) + clampf(energy_need - 10.0, 0.0, 20.0)
	if main.opponent_bench.size() < main.get_max_bench_size(): s += 5.0
	return clampf(s, 31.0, 70.0)

# AUDIT 2026-11-18 #118: Energy Charge - (coin flip) 2 Energy cards from the discard back into the deck. Only worth a card
# when the discard holds Energy and the deck is running short of it.
func _cpu_score_ex8_energy_charge() -> float:
	var k: int = main.opponent_discard_pile.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
	if k == 0:
		return -100.0
	var deck_e: int = main.opponent_deck.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
	if deck_e > 4:
		return 10.0
	return 25.0 + 10.0 * float(mini(2, k))

# AUDIT 2026-11-18 #119: Master Ball - a Basic or Evolution card from the top 7. Scored like the other Pokémon searches
# (no coin flip, so a little better); never with a thin deck or no Pokémon left in it.
func _cpu_score_ex8_master_ball() -> float:
	if main.opponent_deck.size() < 2 or not main.opponent_deck.any(func(c): return c.metadata.get("supertype", "") == "Pokémon"):
		return -100.0
	return clampf(_cpu_score_poke_ball() + 8.0, -100.0, 75.0)

# AUDIT 2026-11-18 #121: Strength Charm (+10 to the Active, discarded at the end of the turn its holder attacks) - best on
# an Active that attacks this turn when the +10 turns it into a KO; a weak play otherwise.
func _cpu_score_strength_charm() -> float:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null:
		return 10.0
	if me.attached_cards.any(func(t): return "Pokémon Tool" in t.metadata.get("subtypes", [])):
		return -100.0
	var best: int = main.attack_effects.r4_best_payable_damage(me)
	if best <= 0 or main.turn_number <= 1:
		return 15.0
	if main.attack_effects.r4_would_ko(me, foe, best + 10) and not main.attack_effects.r4_would_ko(me, foe, best):
		return 70.0
	return 25.0

# AUDIT 2026-11-18 #170: Balloon Berry (free retreat once) - worth it on an Active that is stuck (Retreat Cost 2+) and
# wants out; pointless at Retreat Cost 0.
func _cpu_score_balloon_berry() -> float:
	var act = main.opponent_active_pokemon
	if act == null or act.attached_cards.any(func(t): return "Pokémon Tool" in t.metadata.get("subtypes", [])):
		return -100.0
	var rc: int = main.get_retreat_cost(act)
	if rc <= 0:
		return -100.0
	if rc >= 2 and main.attack_effects.r4_cpu_wants_self_switch(act):
		return 60.0
	return 20.0 + 5.0 * float(rc)

func _cpu_score_poke_ball() -> float:
	# Poké Ball: coin flip search for any Basic or Evolution card
	# Good when CPU needs evolutions or bench setup, but coin-flip dependent (50% fail)
	var bench = main.opponent_bench
	var hand = main.opponent_hand
	# CPU v2: a free (coin-flip) search - worth playing whenever a Pokémon in the deck is wanted at all; with foresight
	# it knows the flip is fair but the deck holds what it needs.
	if CpuWeights.on("rule.v2_search"):
		var need := cpu_best_need(main.opponent_deck.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon"))
		if need >= 12.0:
			return clampf(30.0 + need * 0.5, 31.0, 80.0)
		return 20.0
	# Higher priority if bench is empty or CPU has evolutions to find
	var has_evolvable = false
	var all_pokemon = get_all_cpu_field_pokemon()
	for p in all_pokemon:
		var evolves_to = p.metadata.get("evolvesTo", [])
		if evolves_to.size() > 0:
			has_evolvable = true
			break
	if bench.size() < 2:
		return 55.0  # Need bench presence
	if has_evolvable:
		return 45.0  # Might find evolution
	return 25.0  # Low priority filler

######################################################################################################################################################
############################################ BASE5 (TEAM ROCKET) CPU TRAINER SCORING #################################################################
######################################################################################################################################################

func _cpu_score_rockets_sneak_attack() -> float:
	var player_hand = main.player_hand
	var has_trainer = false
	for c in player_hand:
		if c.metadata.get("supertype", "") == "Trainer":
			has_trainer = true
			break
	if not has_trainer:
		return -100.0  # Can't play
	return 70.0  # Removing a trainer is strong disruption

func _cpu_score_the_bosss_way() -> float:
	var deck = main.opponent_deck
	for card in deck:
		var name = card.metadata.get("name", "")
		var subtypes = card.metadata.get("subtypes", [])
		if name.begins_with("Dark ") and card.metadata.get("supertype", "") == "Pokémon":
			if "Stage 1" in subtypes or "Stage 2" in subtypes:
				# Check if we have matching basic on field
				var all_cpu = get_all_cpu_field_pokemon()
				for p in all_cpu:
					if main.can_evolve_from(card, p):   # ISSUE #432
						return 85.0  # Can evolve immediately next turn
				return 60.0  # Good to have in hand
	return -100.0  # No Dark evolutions in deck

func _cpu_score_challenge() -> float:
	var cpu_bench = main.opponent_bench
	var cpu_deck = main.opponent_deck
	if cpu_bench.size() >= main.get_max_bench_size():
		return 50.0  # Bench full, we'll draw 2 if declined
	# Check if CPU has basics in deck
	var has_basics = false
	for card in cpu_deck:
		if main.is_basic_pokemon(card):
			has_basics = true
			break
	if has_basics and cpu_bench.size() < 3:
		return 40.0  # Might benefit if accepted
	return 50.0  # Draw 2 if declined is decent

func _cpu_score_imposter_oaks_revenge() -> float:
	if main.opponent_hand.size() < 2:
		return -100.0  # Need at least 1 to discard
	if main.player_hand.size() >= 6:
		return 75.0  # Big disruption
	if main.player_hand.size() >= 4:
		return 50.0
	return 10.0  # Not worth it if player has few cards

func _cpu_score_nightly_garbage_run() -> float:
	var discard = main.opponent_discard_pile
	var valid_count = 0
	for card in discard:
		if card.metadata.get("supertype", "") == "Pokémon" or main.is_basic_energy_card(card):
			valid_count += 1
	if valid_count == 0:
		return -100.0
	if valid_count >= 3:
		return 65.0
	return 40.0

func _cpu_score_goop_gas_attack() -> float:
	# Good if opponent has active powers (check player's field)
	var player_pokemon: Array = []
	if main.player_active_pokemon != null:
		player_pokemon.append(main.player_active_pokemon)
	player_pokemon.append_array(main.player_bench)
	
	for p in player_pokemon:
		var abilities = p.metadata.get("abilities", [])
		if abilities.size() > 0:
			return 70.0  # Opponent has powers, worth shutting down
	return -10.0  # No powers to block

func _cpu_score_sleep_trainer() -> float:
	var defender = main.player_active_pokemon
	if defender == null:
		return -100.0
	if defender.special_condition != "":
		return -20.0  # Already has a condition
	return 30.0  # 50% chance of sleep, moderate value

######################################################################################################################################################
######################################################## GYM1 (GYM HEROES) CPU SCORING ##############################################################
######################################################################################################################################################

func _cpu_score_gym1_brock() -> float:
	# Heal 10 from each damaged. Total healing scales with number damaged.
	var damaged_count = 0
	for p in get_all_cpu_field_pokemon():
		if p.current_hp < int(p.metadata.get("hp", "0")):
			damaged_count += 1
	if damaged_count == 0:
		return -100.0
	# 30 base, +15 per additional damaged
	return 30.0 + 15.0 * damaged_count

func _cpu_score_gym1_erika() -> float:
	var hand = main.opponent_hand
	if hand.size() >= 6:
		return -50.0  # Don't overdraw; symmetric refill
	if hand.size() <= 2:
		return 55.0
	return 25.0

func _cpu_score_gym1_lt_surge() -> float:
	# Useful if our current active is bad against the player's active.
	if main.opponent_active_pokemon == null:
		return -100.0
	if main.opponent_bench.size() >= main.get_max_bench_size():
		return -100.0
	var has_basic = false
	for c in main.opponent_hand:
		if main.is_basic_pokemon(c):
			has_basic = true
			break
	if not has_basic:
		return -100.0
	# Score higher when our active is in trouble
	var max_hp = int(main.opponent_active_pokemon.metadata.get("hp", "0"))
	if main.opponent_active_pokemon.current_hp <= max_hp / 3:
		return 55.0
	var ko_threats = evaluate_ko_threats()
	if ko_threats.get("cpu_active_guaranteed_ko", false):
		return 50.0
	return 5.0

func _cpu_score_gym1_misty() -> float:
	# Only useful if we have a Misty-named active that's set to attack and we can spare 2 cards.
	if main.opponent_active_pokemon == null:
		return -100.0
	if not ("Misty" in main.opponent_active_pokemon.metadata.get("name", "")):
		return -100.0
	if main.opponent_hand.size() < 4:
		return -50.0  # Don't strip the hand too thin
	# Is the +20 going to KO?
	if main.player_active_pokemon != null:
		for attack in main.opponent_active_pokemon.metadata.get("attacks", []):
			if get_unmet_energy_count(attack, main.opponent_active_pokemon) > 0:
				continue
			var dmg_range = main.attack_effects.estimate_attack_damage_range(attack, main.opponent_active_pokemon, main.player_active_pokemon)
			var types = main.opponent_active_pokemon.metadata.get("types", ["Colorless"])
			var result = main.calculate_final_damage(dmg_range["min"], types, main.player_active_pokemon, main.opponent_active_pokemon)
			if result["damage"] + 20 >= main.player_active_pokemon.current_hp and result["damage"] < main.player_active_pokemon.current_hp:
				return 90.0  # Boost guarantees KO
	return 25.0

func _cpu_score_gym1_rockets_trap() -> float:
	if main.player_hand.size() == 0:
		return -100.0
	# Coin-flip dependent. Mild disruption.
	return 25.0 + min(3, main.player_hand.size()) * 5.0

func _cpu_score_gym1_blaines_quiz() -> float:
	# OLD ISSUE 375: not 50/50 — the player has to guess a Pokémon's printed LENGTH, which they'll usually miss, so the CPU
	# usually draws 2. (Was a flat 15, under the play threshold: never played.)
	return _cpu_score_quiz(0.8, 2, true)


# OLD ISSUE 375: the Blaine's Quizzes as the draw cards they really are — `cpu_win` = chance the player guesses wrong.
func _cpu_score_quiz(cpu_win: float, cards: int, needs_pokemon: bool) -> float:
	if main.opponent_hand.size() >= 7 or main.opponent_deck.size() <= cards + 2:
		return -20.0
	if needs_pokemon and not main.opponent_hand.any(func(c): return c.metadata.get("supertype", "") == "Pokémon"):
		return -100.0
	# Expected cards for us minus (weighted) cards for them.
	return 20.0 + (cpu_win * cards - (1.0 - cpu_win) * cards * 0.5) * 15.0

func _cpu_score_gym1_charity() -> float:
	# CPU never reduces own outgoing damage, so this card provides no benefit to CPU.
	return -100.0

func _cpu_score_gym1_blaines_last_resort(card: card_object) -> float:
	# Only playable when hand has no other cards (validation checks this).
	for c in main.opponent_hand:
		if c != card:
			return -100.0
	return 100.0  # Free 5-card refill

func _cpu_score_gym1_brocks_training_method() -> float:
	var deck = main.opponent_deck
	for c in deck:
		if c.metadata.get("supertype", "") == "Pokémon" and "Brock" in c.metadata.get("name", ""):
			return 75.0
	return -100.0

func _cpu_score_gym1_erikas_maids() -> float:
	if main.opponent_hand.size() < 4:
		return -50.0  # Don't strip hand
	var deck = main.opponent_deck
	for c in deck:
		if c.metadata.get("supertype", "") == "Pokémon" and "Erika" in c.metadata.get("name", ""):
			return 65.0
	return -100.0

func _cpu_score_gym1_erikas_perfume() -> float:
	# CPU v2 (think like a person): pull a weak Basic out of their hand onto the Bench when we can then Gust it up (or
	# hit the Bench) and Knock it Out for an easy Prize. Foresight lets the CPU see their hand; otherwise it never plays.
	if not (CpuWeights.on("rule.v2_search") and CpuWeights.cheat_cards >= 1.0):
		return -100.0
	var me = main.opponent_active_pokemon
	if me == null or main.player_bench.size() >= main.get_max_bench_size() or not _cpu_active_can_attack():
		return -100.0
	var has_gust: bool = main.opponent_hand.any(func(c): return c.metadata.get("name", "") in ["Gust of Wind", "Pokémon Reversal"])
	if not has_gust:
		return -100.0
	var foe = main.player_active_pokemon
	if foe != null and _cpu_best_damage(me, me.attached_energies, foe) >= foe.current_hp:
		return -100.0   # we already take a Prize this turn
	for c in main.player_hand:
		if main.is_basic_pokemon(c) and _cpu_best_damage(me, me.attached_energies, c) >= c.get_max_hp():
			print("CPU v2: Erika's Perfume - benching their ", c.metadata.get("name", ""), " to Gust and Knock Out")
			return 55.0
	return -100.0

func _cpu_score_gym1_good_manners(card: card_object) -> float:
	# Only playable if no Basic in hand. Score very high in that case.
	for c in main.opponent_hand:
		if c == card:
			continue
		if main.is_basic_pokemon(c):
			return -100.0
	# Check deck has basics
	for c in main.opponent_deck:
		if main.is_basic_pokemon(c):
			return 80.0
	return -100.0

func _cpu_score_gym1_lt_surges_treaty() -> float:
	# The OPPONENT (player) chooses. Heuristic: if CPU is behind on prizes, the player will likely deny prizes (let CPU draw 1).
	# Either way: outcome is mildly positive (1 prize OR 1 draw). Moderate but symmetric.
	# OLD ISSUE 375 LAB FINDING: a flat 20 sat under the play threshold, so it was NEVER played (0 of 279 chances) while the
	# branch replays had playing it ahead (z +2.2). A free Prize-or-card is worth a card slot.
	if CpuWeights.on("rule.trainer_value_fix"):
		return CpuWeights.g("trainer.treaty", 35.0)
	return 20.0

func _cpu_score_gym1_minion() -> float:
	if main.player_bench.size() == 0:
		return 0.0  # Coin flip with no payoff bench
	# 25% chance both heads. Strong disruption if it lands. Risk: turn ends.
	return 30.0

func _cpu_score_gym1_mistys_wrath() -> float:
	if main.opponent_deck.size() == 0:
		return -100.0
	# Strong: see top 7, pick 2, but throw away 5. Worth it when hand is medium and deck is healthy.
	if main.opponent_hand.size() <= 3:
		return 55.0
	if main.opponent_hand.size() <= 5:
		return 35.0
	return 10.0

func _cpu_score_gym1_recall() -> float:
	# ISSUE #494: it was a flat -100 ("the CPU doesn't consider pre-evolution attacks") - never played, 0 of 832
	# chances. It does now: Recall sets gym1_recall_active, and get_attacks_for_card() then lists the Basic / Stage 1
	# cards' attacks, which the CPU's attack choice already reads. Tried on like a TM: worth it when an older attack
	# Knocks Out, or hits clearly harder, with the Energy already attached.
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null or me.attached_pre_evolutions.is_empty() or me.gym1_recall_active or not _cpu_active_can_attack_or_could(me):
		return -100.0
	var before := _cpu_best_damage(me, me.attached_energies, foe)
	me.gym1_recall_active = true
	var after := _cpu_best_damage(me, me.attached_energies, foe)
	me.gym1_recall_active = false
	if after >= foe.current_hp and before < foe.current_hp:
		return 75.0
	if after - before >= 20:
		return 45.0 + float(after - before) * 0.2
	return -100.0

func _cpu_score_gym1_sabrinas_esp() -> float:
	# Needs a Sabrina-named pokemon in play
	var has_sabrina = false
	for p in get_all_cpu_field_pokemon():
		if "Sabrina" in p.metadata.get("name", ""):
			has_sabrina = true
			break
	if not has_sabrina:
		return -100.0
	return 30.0

func _cpu_score_gym1_secret_mission() -> float:
	# Look at opp hand (info) + discard-and-draw cycling. Worth more when our hand has dead cards.
	if main.opponent_hand.size() <= 2:
		return -20.0
	return 35.0

func _cpu_score_gym1_tickling_machine() -> float:
	# Massive disruption on heads (player's whole hand). Risk: tails ends turn.
	# Score scales with how disruptive it is — bigger player hand = better target.
	if main.player_hand.size() == 0:
		return -100.0
	# Only consider once attacking phase is unlikely to be wasted: i.e. we've already attacked / can't KO.
	# For simplicity, only play it when player has 4+ cards in hand.
	if main.player_hand.size() >= 4:
		return 45.0
	return 10.0

func _cpu_score_gym1_blaines_gamble() -> float:
	if main.opponent_hand.size() < 3:
		return -50.0  # too risky with a thin hand
	if main.opponent_hand.size() >= 5:
		return 40.0
	return 15.0

func _cpu_score_gym1_energy_flow() -> float:
	# CPU only uses this on heavily-damaged bench (to save energies). Score based on that.
	var any_target = false
	for p in get_all_cpu_field_pokemon():
		if p.attached_energies.size() == 0:
			continue
		var max_hp = int(p.metadata.get("hp", "0"))
		if p.current_hp <= max_hp / 2:
			any_target = true
			break
	if not any_target:
		return -100.0
	return 40.0

func _cpu_score_gym1_mistys_duel() -> float:
	# Coin flip; winner gets a fresh hand. Worth playing when our hand is thin OR very large.
	if main.opponent_hand.size() <= 2:
		return 45.0
	if main.opponent_hand.size() >= 7:
		return 35.0
	return 10.0

func _cpu_score_gym1_trash_exchange() -> float:
	# Shuffle discard into deck and discard top X. Net deck recovery if discard has good cards.
	if main.opponent_discard_pile.size() < 4:
		return -50.0
	# Score scales with discard usefulness
	var useful = 0
	for c in main.opponent_discard_pile:
		var st = c.metadata.get("supertype", "")
		if st == "Pokémon" or st == "Energy":
			useful += 1
	if useful >= 6:
		return 40.0
	return 15.0

######################################################################################################################################################
###################################################### GYM2 (GYM CHALLENGE) CPU SCORING #############################################################
######################################################################################################################################################

func _cpu_score_gym2_blaine(card: card_object) -> float:
	# Needs unused energy attach, 2 Fire energy in hand, and a Blaine in play
	if main.opponent_energy_played_this_turn or main.opponent_blaine_double_attach_used:
		return -100.0
	var fire = 0
	for c in main.opponent_hand:
		if c == card:
			continue
		if c.metadata.get("supertype", "") == "Energy" and c.metadata.get("name", "") == "Fire Energy":
			fire += 1
	if fire < 2:
		return -100.0
	var has_blaine = false
	for p in get_all_cpu_field_pokemon():
		if "Blaine" in p.metadata.get("name", ""):
			has_blaine = true
			break
	if not has_blaine:
		return -100.0
	return 80.0  # Double-attach is very strong

func _cpu_score_gym2_giovanni() -> float:
	# Useful only if we have a Giovanni pokemon AND a hand evolution that would otherwise be blocked
	var has_giovanni = false
	for p in get_all_cpu_field_pokemon():
		if "Giovanni" in p.metadata.get("name", ""):
			has_giovanni = true
			break
	if not has_giovanni:
		return -100.0
	# Check hand for a Giovanni evolution
	for c in main.opponent_hand:
		if c.metadata.get("supertype", "") != "Pokémon":
			continue
		if "Giovanni" not in c.metadata.get("name", ""):
			continue
		var subs = c.metadata.get("subtypes", [])
		if "Stage 1" in subs or "Stage 2" in subs:
			return 60.0
	return -50.0

func _cpu_score_gym2_koga() -> float:
	# Worth playing if we have a Koga active about to attack the player
	if main.opponent_active_pokemon == null or main.player_active_pokemon == null:
		return -100.0
	if not ("Koga" in main.opponent_active_pokemon.metadata.get("name", "")):
		return -100.0
	# Already poisoned? Less useful
	if main.player_active_pokemon.is_poisoned:
		return 5.0
	# Check if we can actually attack this turn
	for atk in main.opponent_active_pokemon.metadata.get("attacks", []):
		if get_unmet_energy_count(atk, main.opponent_active_pokemon) == 0:
			return 55.0
	return 10.0

func _cpu_score_gym2_sabrina() -> float:
	# Useful when an inactive Sabrina has stockpiled energy that another Sabrina needs
	var sabs: Array = []
	for p in get_all_cpu_field_pokemon():
		if "Sabrina" in p.metadata.get("name", ""):
			sabs.append(p)
	if sabs.size() < 2:
		return -100.0
	# Score if any source has >= 2 energies and at least one other Sabrina has 0
	var has_loaded = false
	var has_empty = false
	for s in sabs:
		if s.attached_energies.size() >= 2:
			has_loaded = true
		if s.attached_energies.size() == 0:
			has_empty = true
	if has_loaded and has_empty:
		return 55.0
	return 5.0

func _cpu_score_gym2_brocks_protection() -> float:
	var has_brock = false
	var loaded = false
	for p in get_all_cpu_field_pokemon():
		if "Brock" in p.metadata.get("name", ""):
			has_brock = true
			if p.attached_energies.size() >= 2:
				loaded = true
	if not has_brock:
		return -100.0
	# More valuable when there's an energy stockpile to protect
	if loaded:
		return 40.0
	return 15.0

func _cpu_score_gym2_erikas_kindness() -> float:
	# Total healing benefit minus the benefit to the player
	var cpu_dmg = 0
	var player_dmg = 0
	for p in get_all_cpu_field_pokemon():
		var dmg = int(p.metadata.get("hp", "0")) - p.current_hp
		if dmg > 0:
			cpu_dmg += min(20, dmg)
	for p in [main.player_active_pokemon] + main.player_bench:
		if p == null:
			continue
		var dmg2 = int(p.metadata.get("hp", "0")) - p.current_hp
		if dmg2 > 0:
			player_dmg += min(20, dmg2)
	var net = cpu_dmg - player_dmg
	if cpu_dmg == 0:
		return -50.0
	if net >= 20:
		return 50.0
	if net >= 0:
		return 20.0
	return -20.0

func _cpu_score_gym2_giovannis_last_resort() -> float:
	# Heals a Giovanni pokemon fully but discards hand. Worth it only when CPU is desperate and Giovanni is heavily damaged.
	var best_damage = 0
	for p in get_all_cpu_field_pokemon():
		if "Giovanni" not in p.metadata.get("name", ""):
			continue
		var dmg = int(p.metadata.get("hp", "0")) - p.current_hp
		if dmg > best_damage:
			best_damage = dmg
	if best_damage < 40:
		return -100.0
	# Hand discard cost
	if main.opponent_hand.size() >= 5:
		return -30.0
	if best_damage >= 80:
		return 60.0
	return 20.0

func _cpu_score_gym2_mistys_wish() -> float:
	# Mild: drawing 1 OR a prize swap. Not high impact.
	if main.opponent_prize_cards.size() == 0:
		return -100.0
	if main.opponent_hand.size() <= 3:
		return 20.0
	return 10.0

func _cpu_score_gym2_blaines_quiz_2() -> float:
	return _cpu_score_quiz(0.67, 2, false)   # OLD ISSUE 375: a 3-way guess (Energy / Trainer / Pokémon)

func _cpu_score_gym2_blaines_quiz_3() -> float:
	return _cpu_score_quiz(0.5, 3, true)   # OLD ISSUE 375: name the card from one of its attacks

func _cpu_score_gym2_koga_ninja_trick() -> float:
	# Need a Koga-named active
	if main.opponent_active_pokemon == null:
		return -100.0
	if not ("Koga" in main.opponent_active_pokemon.metadata.get("name", "")):
		return -100.0
	# Useful when the bench has a stronger defender to swap to
	if main.opponent_bench.size() == 0:
		return 0.0
	return 35.0

func _cpu_score_gym2_master_ball() -> float:
	if main.opponent_deck.size() == 0:
		return -100.0
	# CPU v2: worth what the best Pokémon it can find is needed for. With foresight it knows the top 7 exactly.
	if CpuWeights.on("rule.v2_search"):
		var pool: Array = cpu_next_draws(7) if not cpu_known_top().is_empty() else main.opponent_deck
		var need := cpu_best_need(pool.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon"))
		return 32.0 + need * 0.6 if need >= 15.0 else 15.0
	# Strong tutor — 7 cards is a lot of pickup space
	if main.opponent_hand.size() <= 4:
		return 65.0
	return 35.0

func _cpu_score_gym2_max_revive(card: card_object) -> float:
	if main.opponent_bench.size() >= main.get_max_bench_size():
		return -100.0
	# Need 2 Energy in hand
	var e = 0
	for c in main.opponent_hand:
		if c == card:
			continue
		if c.metadata.get("supertype", "") == "Energy":
			e += 1
	if e < 2:
		return -100.0
	# Useful when a strong basic is in discard
	var best_score = 0
	for c in main.opponent_discard_pile:
		if main.is_basic_pokemon(c):
			var result = evaluate_opponents_start_setup_pokemon_choices(c, main.opponent_hand)
			best_score = max(best_score, result.get("total_score", 0))
	if best_score >= 250:
		return 55.0
	if best_score > 0:
		return 25.0
	return -100.0

func _cpu_score_gym2_mistys_tears(card: card_object) -> float:
	# Discard 1 → search 2 Water Energy. Need water-aligned attackers in play.
	var avail = 0
	for c in main.opponent_hand:
		if c != card:
			avail += 1
	if avail < 1:
		return -100.0
	# Any Water Energy still in deck?
	var has_water = false
	for c in main.opponent_deck:
		if c.metadata.get("supertype", "") == "Energy" and c.metadata.get("name", "") == "Water Energy":
			has_water = true
			break
	if not has_water:
		return -100.0
	# Want a Water-type attacker on field
	for p in get_all_cpu_field_pokemon():
		if "Water" in p.metadata.get("types", []):
			return 55.0
	return 10.0

func _cpu_score_gym2_rockets_secret_experiment() -> float:
	# OLD ISSUE 375 (user: think like a person): heads = take ANY card from the deck; tails = no Trainers until the end of
	# next turn. Worth it when the deck holds something the board really needs, and when few Trainers in hand would be
	# locked out — so it is naturally played after the other Trainers this turn (they score higher).
	if CpuWeights.on("rule.v2_search"):
		var need := cpu_best_need(main.opponent_deck)
		var held: int = main.opponent_hand.filter(func(c): return c.metadata.get("supertype", "") == "Trainer").size() - 1
		var v := 22.0 + need * 0.5 - float(maxi(0, held)) * 6.0
		return v if need >= 35.0 and v > CPU_TRAINER_PLAY_THRESHOLD else -50.0
	var want := 0.0
	var names: Array = []
	for p in get_all_cpu_field_pokemon():
		names.append(p.metadata.get("name", ""))
	if main.opponent_deck.any(func(c): return c.metadata.get("evolvesFrom", "") in names):
		want = maxf(want, 30.0)                                   # an evolution for something in play
	var need := 0
	for p in get_all_cpu_field_pokemon():
		need += main.powers_and_bodies._cpu_unmet_energy(p)
	var hand_e: int = main.opponent_hand.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
	if need > 0 and hand_e == 0 and main.opponent_deck.any(func(c): return c.metadata.get("supertype", "") == "Energy"):
		want = maxf(want, 28.0)                                   # the Energy it is missing
	if main.opponent_bench.size() <= 1 and main.opponent_deck.any(func(c): return main.is_basic_pokemon(c)):
		want = maxf(want, 25.0)                                   # bench insurance
	if want <= 0.0:
		return -100.0
	var locked := 0
	for c in main.opponent_hand:
		if c.uid.to_lower() != "gym2-120" and main.trainer_effects.is_trainer_card(c):
			locked += 1
	return 18.0 + want - 7.0 * locked + (8.0 if main.opponent_hand.size() <= 2 else 0.0)

func _cpu_score_gym2_sabrinas_psychic_control() -> float:
	# 50% to use one of player's discarded trainers. Score based on what's there.
	var opp_discard = main.player_discard_pile
	var best = 0.0
	for c in opp_discard:
		if not main.trainer_effects.is_trainer_card(c):
			continue
		if main.trainer_effects.is_attached_trainer(c) or main.trainer_effects.is_bench_token_trainer(c) or main.trainer_effects.is_stadium_trainer(c):
			continue
		best = max(best, cpu_score_trainer_card(c))
	if best <= 30:
		return -50.0
	return best * 0.5  # half the value (50% chance)

func _cpu_score_gym2_fervor() -> float:
	# Top-3 reveal; Fire Energy to hand, rest to discard. Worth it if Fire is a major energy type for our deck.
	var fire_in_deck = 0
	for c in main.opponent_deck:
		if c.metadata.get("supertype", "") == "Energy" and c.metadata.get("name", "") == "Fire Energy":
			fire_in_deck += 1
	if fire_in_deck == 0:
		return -100.0
	# Probability-ish weighting
	if fire_in_deck >= 8:
		return 40.0
	if fire_in_deck >= 4:
		return 20.0
	return 5.0

func _cpu_score_gym2_transparent_walls() -> float:
	# Useful when the player has bench-damage attacks or we're protecting setup.
	if main.opponent_bench.size() <= 1:
		return -20.0
	# Check if any of our bench is at risk (low HP)
	for bp in main.opponent_bench:
		var max_hp = int(bp.metadata.get("hp", "0"))
		if bp.current_hp <= max_hp / 2:
			return 50.0
	return 20.0

# gym2-126 Warp Point: scored by _cpu_score_warp_point() with the other four Warp Points (ISSUE #493).

############################################# GYM1 (GYM HEROES) STADIUM SCORING #####################################################

# Returns the number of CPU pokemon in play (active + bench) whose name contains the given substring.
func _cpu_count_named_pokemon_in_play(name_substring: String) -> int:
	var n = 0
	if main.opponent_active_pokemon != null and name_substring in main.opponent_active_pokemon.metadata.get("name", ""):
		n += 1
	for bp in main.opponent_bench:
		if name_substring in bp.metadata.get("name", ""):
			n += 1
	return n

# Returns the count of player pokemon in play whose name contains the substring (for "stadium helps opponent" checks)
func _player_count_named_pokemon_in_play(name_substring: String) -> int:
	var n = 0
	if main.player_active_pokemon != null and name_substring in main.player_active_pokemon.metadata.get("name", ""):
		n += 1
	for bp in main.player_bench:
		if name_substring in bp.metadata.get("name", ""):
			n += 1
	return n

# Generic check: does the current stadium already benefit the CPU? If yes, avoid overwriting it.
func _cpu_current_stadium_helps_cpu() -> bool:
	if main.current_stadium_card == null:
		return false
	# If CPU played the current stadium, assume it's helpful to them
	if main.current_stadium_owner_is_opponent:
		return true
	# Otherwise check: if the active stadium is one of the synergy stadiums and CPU has matching pokemon
	var uid = main.current_stadium_card.uid.to_lower()
	match uid:
		"gym1-104": return false  # +1 retreat on Active hurts both equally; usually neutral
		"gym1-108": return _cpu_count_named_pokemon_in_play("Misty") > 0
		"gym1-115": return _cpu_count_named_pokemon_in_play("Brock") > 0
		"gym1-120": return _cpu_count_named_pokemon_in_play("Lt. Surge") > 0
	return false

# gym1-103 No Removal Gym — taxes opponent's Energy Removal/Super Energy Removal cards 2 hand discards each.
# Only useful if player is likely to use those. Assume modest base value.
func _cpu_score_gym1_no_removal_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	# Mild value — disrupts player removal cards. Higher if our active has lots of energy invested.
	var score = 15.0
	if main.opponent_active_pokemon != null:
		score += float(main.opponent_active_pokemon.attached_energies.size()) * 8.0
	return score

# gym1-104 Rocket's Training Gym — +1 retreat for both Active pokemon. Helps the side whose Active has high cost already.
func _cpu_score_gym1_rockets_training_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	# Bad if our own active needs to retreat soon; good if player's active wants to retreat
	if main.opponent_active_pokemon == null:
		return 0.0
	var our_cost = main.opponent_active_pokemon.metadata.get("retreatCost", []).size()
	var player_cost = 0
	if main.player_active_pokemon != null:
		player_cost = main.player_active_pokemon.metadata.get("retreatCost", []).size()
	# Score = how much it hurts player relative to us
	return float(player_cost - our_cost) * 12.0 + 5.0

# gym1-107 Celadon City Gym — needs Erika pokemon in deck/play to be valuable
func _cpu_score_gym1_celadon_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var erika_in_play = _cpu_count_named_pokemon_in_play("Erika")
	var erika_in_deck_hand = 0
	for c in main.opponent_deck:
		if "Erika" in c.metadata.get("name", ""):
			erika_in_deck_hand += 1
	for c in main.opponent_hand:
		if "Erika" in c.metadata.get("name", ""):
			erika_in_deck_hand += 1
	if erika_in_play == 0 and erika_in_deck_hand == 0:
		return -100.0
	return 20.0 + erika_in_play * 25.0 + erika_in_deck_hand * 5.0

# gym1-108 Cerulean City Gym — Misty-named pokemon retreat -1
func _cpu_score_gym1_cerulean_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var misty_count = _cpu_count_named_pokemon_in_play("Misty")
	var player_misty = _player_count_named_pokemon_in_play("Misty")
	if misty_count == 0 and player_misty == 0:
		return -100.0
	# Helps both sides equally, prefer if CPU has more
	return (misty_count - player_misty) * 30.0 + 10.0

# gym1-115 Pewter City Gym — Brock-named pokemon ignore resistance
func _cpu_score_gym1_pewter_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var brock_count = _cpu_count_named_pokemon_in_play("Brock")
	var player_brock = _player_count_named_pokemon_in_play("Brock")
	if brock_count == 0 and player_brock == 0:
		return -100.0
	return (brock_count - player_brock) * 30.0 + 10.0

# gym1-120 Vermilion City Gym — Lt. Surge attackers may flip for +10 / -10 self
func _cpu_score_gym1_vermilion_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var surge_count = _cpu_count_named_pokemon_in_play("Lt. Surge")
	var player_surge = _player_count_named_pokemon_in_play("Lt. Surge")
	if surge_count == 0 and player_surge == 0:
		return -100.0
	return (surge_count - player_surge) * 30.0 + 10.0

# gym1-124 Narrow Gym — bench cap reduced to 4. Good when opponent has 5 bench (forces a return).
func _cpu_score_gym1_narrow_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	# Bad if CPU itself has 5 bench
	if main.opponent_bench.size() >= 5:
		return -100.0
	var score = 0.0
	if main.player_bench.size() >= 5:
		score += 60.0  # forces player to return one
	# Score by how much CPU has bench room headroom vs player
	score += float(main.player_bench.size() - main.opponent_bench.size()) * 10.0
	return score

############################################# GYM2 (GYM CHALLENGE) STADIUM SCORING ##################################################

# gym2-102 Chaos Gym — Every non-stadium trainer played has a 50% chance of fizzling.
# Good when player relies on trainers heavily AND CPU has few trainers in hand (so it doesn't backfire).
func _cpu_score_gym2_chaos_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	# Count trainers in CPU's own hand vs estimate of player's reliance
	var cpu_trainers_in_hand = 0
	for c in main.opponent_hand:
		if main.trainer_effects.is_trainer_card(c) and not main.trainer_effects.is_stadium_trainer(c):
			cpu_trainers_in_hand += 1
	# Heuristic: each CPU trainer-in-hand is -10 (fizzle risk); player hand size > 5 is +5 each over (probably has trainers)
	var score = 25.0
	score -= cpu_trainers_in_hand * 10.0
	if main.player_hand.size() > 5:
		score += (main.player_hand.size() - 5) * 5.0
	return score

# gym2-109 Resistance Gym — All Resistance reduced by 20. Helps whichever side ATTACKS pokemon with Resistance.
# Hard to tell at score time who'll benefit more; assume neutral-positive when player's active has resistance.
func _cpu_score_gym2_resistance_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var score = 5.0
	# +25 if player's active has resistance
	if main.player_active_pokemon != null and main.player_active_pokemon.metadata.get("resistances", []).size() > 0:
		score += 25.0
	# -25 if CPU's active has resistance (we'd lose protection)
	if main.opponent_active_pokemon != null and main.opponent_active_pokemon.metadata.get("resistances", []).size() > 0:
		score -= 25.0
	return score

# gym2-113 Cinnabar City Gym — Water Pokemon ignore Weakness vs Blaine pokemon. Useful for Blaine decks vs Water threats.
func _cpu_score_gym2_cinnabar_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var cpu_blaine = _cpu_count_named_pokemon_in_play("Blaine")
	var player_blaine = _player_count_named_pokemon_in_play("Blaine")
	if cpu_blaine == 0 and player_blaine == 0:
		return -100.0
	# Cinnabar HURTS the side with Blaine pokemon (their Weakness to Water becomes ignored), so prefer ONLY if player has Blaine and CPU doesn't
	# Wait — re-read: "Ignore Weakness when a Water Pokemon does damage to a Blaine pokemon"
	# So a Water attacker getting +0 instead of doubled means LESS damage to the Blaine defender. This HELPS the Blaine side.
	# So CPU plays it if CPU has Blaine pokemon (especially Fire types — Blaine pokemon are weak to Water).
	return (cpu_blaine - player_blaine) * 30.0 + 10.0

# gym2-114 Fuchsia City Gym — once-per-turn Koga shuffle recovery
func _cpu_score_gym2_fuchsia_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var cpu_koga = _cpu_count_named_pokemon_in_play("Koga")
	var koga_in_deck_hand = 0
	for c in main.opponent_deck:
		if "Koga" in c.metadata.get("name", ""):
			koga_in_deck_hand += 1
	for c in main.opponent_hand:
		if "Koga" in c.metadata.get("name", ""):
			koga_in_deck_hand += 1
	if cpu_koga == 0 and koga_in_deck_hand == 0:
		return -100.0
	return 15.0 + cpu_koga * 20.0 + koga_in_deck_hand * 3.0

# gym2-119 Rocket's Minefield Gym — coin flip per Basic benched from hand; tails = 20 damage
# Good when CPU has its bench mostly set up and player is still benching pokemon.
func _cpu_score_gym2_rockets_minefield_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	# Bad if CPU still has many Basics in hand to bench
	var cpu_basics_in_hand = 0
	for c in main.opponent_hand:
		if main.is_basic_pokemon(c):
			cpu_basics_in_hand += 1
	var score = 30.0
	score -= cpu_basics_in_hand * 12.0
	# Better if our bench is already set up
	if main.opponent_bench.size() >= 3:
		score += 15.0
	return score

# gym2-122 Saffron City Gym — return basic Energy from Sabrina pokemon to hand (recycle)
func _cpu_score_gym2_saffron_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var cpu_sabrina = _cpu_count_named_pokemon_in_play("Sabrina")
	var sabrina_in_deck_hand = 0
	for c in main.opponent_deck:
		if "Sabrina" in c.metadata.get("name", ""):
			sabrina_in_deck_hand += 1
	for c in main.opponent_hand:
		if "Sabrina" in c.metadata.get("name", ""):
			sabrina_in_deck_hand += 1
	if cpu_sabrina == 0 and sabrina_in_deck_hand == 0:
		return -100.0
	return 10.0 + cpu_sabrina * 20.0 + sabrina_in_deck_hand * 2.0

# gym2-123 Viridian City Gym — Giovanni pokemon heal 20 (or 10) when evolving
func _cpu_score_gym2_viridian_city_gym() -> float:
	if _cpu_current_stadium_helps_cpu():
		return -50.0
	var cpu_giovanni = _cpu_count_named_pokemon_in_play("Giovanni")
	var giovanni_in_deck_hand = 0
	for c in main.opponent_deck:
		if "Giovanni" in c.metadata.get("name", ""):
			giovanni_in_deck_hand += 1
	for c in main.opponent_hand:
		if "Giovanni" in c.metadata.get("name", ""):
			giovanni_in_deck_hand += 1
	if cpu_giovanni == 0 and giovanni_in_deck_hand == 0:
		return -100.0
	return 15.0 + cpu_giovanni * 15.0 + giovanni_in_deck_hand * 3.0


######################################################################################################################################################
################################## CPU v2 (2026-11-14): FORESIGHT, ENERGY TRY-ON, CARD NEED, SEARCH PLANS, OAK DISCIPLINE ###########################
######################################################################################################################################################
# The user's rules (2026-11-14, "think like a human, analyse every card"):
#   * Energy goes where it actually PAYS a cost (Grass on a Rhyhorn whose Colorless slots are full does nothing).
#   * Computer Search & co. are played only when a card in the deck is needed RIGHT NOW (Stage 2 onto a Stage 1, Oak
#     onto a stale hand, a DCE that unlocks an attack, a Basic for the Stage 1 in hand, a status-curing evolution, a KO-
#     saving Trainer, a KO-making PlusPower...) and that need beats what the discards cost. Never for Bill.
#   * One hand-replacer (Oak) a turn unless the new hand is completely dead.
#   * Foresight: the CPU sees its own deck order and Prizes (CpuWeights.cheat_cards, on by default) and plans with it.
# Switches (CpuWeights rules, all on): rule.energy_tryon, rule.v2_search, rule.v2_oak, rule.v2_discard.

var cpu_replacers_this_turn := 0     # Oak-style hand replacers the CPU has played this turn
var cpu_stale_turns := 0             # consecutive CPU turns that began with nothing playable in hand except Energy
var _cpu_search_plan: Dictionary = {}  # {"source", "card", "discards", "turn"} - what a search Trainer was played for

const CPU_ANSWER_TRAINERS := ["Potion", "Super Potion", "Switch", "Gust of Wind", "Defender", "PlusPower", "Scoop Up",
	"Super Scoop Up", "Full Heal", "Energy Removal", "Super Energy Removal", "Pokémon Center", "Bill", "Computer Search",
	"Item Finder", "Energy Retrieval", "Super Energy Retrieval", "Energy Search", "Pokémon Breeder", "Revive", "Mr. Fuji",
	"Pokémon Trader", "Poké Ball", "Master Ball", "Devolution Spray", "Pokédex", "Maintenance"]


# ── turn bookkeeping ────────────────────────────────────────────────────────────────────────────────────────────────
## Called at the top of every CPU turn (cpu_turn_orchestrator).
func cpu_v2_turn_begin() -> void:
	cpu_replacers_this_turn = 0
	_cpu_search_plan = {}
	if _cpu_hand_nonenergy_actionable() == 0:
		cpu_stale_turns += 1
	else:
		cpu_stale_turns = 0
	if cpu_stale_turns > 0:
		print("CPU v2: hand stale for ", cpu_stale_turns, " turn(s)")

## Non-Energy cards in hand the CPU can use this turn (bench a Basic, evolve, a Trainer worth playing).
func _cpu_hand_nonenergy_actionable() -> int:
	var n := 0
	var room: bool = main.opponent_bench.size() < main.get_max_bench_size()
	for c in main.opponent_hand:
		var st: String = c.metadata.get("supertype", "")
		if st == "Pokémon":
			if main.is_basic_pokemon(c):
				if room: n += 1
			elif not main.get_valid_evolution_targets(c, true).is_empty():
				n += 1
		elif st == "Trainer":
			if c.uid != LASS_UID and cpu_score_trainer_card(c) > CPU_TRAINER_PLAY_THRESHOLD:
				n += 1
	return n


# ── foresight ───────────────────────────────────────────────────────────────────────────────────────────────────────

## The next `n` cards the CPU will draw, if it knows them (foresight, or a Pokédex look) - else [].
func cpu_next_draws(n: int) -> Array:
	var known: Array = cpu_known_top()
	return known.slice(0, mini(n, known.size()))

## Is a card named `card_name` among the next `n` draws the CPU knows about?
func cpu_coming_soon(card_name: String, n: int) -> bool:
	for c in cpu_next_draws(n):
		if c.metadata.get("name", "") == card_name:
			return true
	return false


# ── Energy try-on ───────────────────────────────────────────────────────────────────────────────────────────────────
## Attach `energy` to `pokemon` for a moment and see what it really does: "now" = some attack is closer to paid (or a
## scaling attack hits harder), "unlock" = an attack becomes usable, "typed" = it pays a typed slot, "evo" = it only helps
## an evolution (2 = one in hand, 1 = one in the deck).
func cpu_energy_tryon(pokemon: card_object, energy: card_object) -> Dictionary:
	var out := {"now": false, "unlock": false, "unlock_dmg": 0, "typed": false, "evo": 0}
	if pokemon == null or energy == null:
		return out
	var attacks: Array = main.get_attacks_for_card(pokemon)
	var before: Array = []
	var before_t: Array = []
	for a in attacks:
		before.append(get_unmet_energy_count(a, pokemon))
		before_t.append(get_unmet_energy_count(_cpu_typed_only(a), pokemon))
	pokemon.attached_energies.append(energy)
	for i in attacks.size():
		var after := get_unmet_energy_count(attacks[i], pokemon)
		if after < int(before[i]):
			out["now"] = true
			if get_unmet_energy_count(_cpu_typed_only(attacks[i]), pokemon) < int(before_t[i]):
				out["typed"] = true
			if after == 0:
				out["unlock"] = true
				var foe = main.player_active_pokemon
				var ex := int(main.attack_effects.estimate_attack_damage_range(attacks[i], pokemon, foe).get("expected", 0))
				out["unlock_dmg"] = maxi(int(out["unlock_dmg"]), ex)
	pokemon.attached_energies.erase(energy)
	if not out["now"]:
		for i in attacks.size():
			if int(before[i]) == 0 and _cpu_attack_scales_with_energy(attacks[i], pokemon, energy):
				out["now"] = true
				break
	if not out["now"]:
		out["evo"] = _cpu_energy_helps_evolution(pokemon, energy)
	return out

func _cpu_typed_only(attack: Dictionary) -> Dictionary:
	return {"name": attack.get("name", ""), "cost": attack.get("cost", []).filter(func(c): return c != "Colorless")}

## An attack that does more damage for each extra Energy of this kind on the attacker, still under its cap.
func _cpu_attack_scales_with_energy(attack: Dictionary, pokemon: card_object, energy: card_object) -> bool:
	var t := String(attack.get("text", "")).to_lower()
	if not ("for each" in t and "energy attached to" in t):
		return false
	var nm := String(pokemon.metadata.get("name", "")).to_lower()
	if not ("energy attached to " + nm in t or "energy attached to this pokémon" in t):
		return false
	var provided: Array = main.get_energy_provided_by_card(energy)
	var typed := ""
	for tk in ["grass", "fire", "water", "lightning", "psychic", "fighting", "darkness", "metal"]:
		if "for each " + tk + " energy" in t:
			typed = tk.capitalize()
	if typed != "" and not (typed in provided or "Any" in provided):
		return false
	var cap := 99
	var m := RegEx.create_from_string("can't add more than ([0-9]+)")
	var r = m.search(t)
	if r != null:
		cap = int(r.get_string(1)) / 10
	var extra := 0
	for e in pokemon.attached_energies:
		if typed == "" or typed in main.get_energy_provided_by_card(e):
			extra += 1
	extra -= attack.get("cost", []).filter(func(c): return typed == "" or c == typed).size()
	return extra < cap

## 2 = an evolution in hand would get closer to an attack with this Energy, 1 = one still in the deck, 0 = neither.
func _cpu_energy_helps_evolution(pokemon: card_object, energy: card_object) -> int:
	var names := [String(pokemon.metadata.get("name", ""))]
	var best := 0
	for depth in 2:   # Stage 1, then Stage 2
		var next_names: Array = []
		for src in [main.opponent_hand, main.opponent_deck]:
			for evo in src:
				if not (String(evo.metadata.get("evolvesFrom", "")) in names):
					continue
				next_names.append(String(evo.metadata.get("name", "")))
				var saved: Array = evo.attached_energies
				evo.attached_energies = pokemon.attached_energies.duplicate()
				var helps := false
				for a in main.get_attacks_for_card(evo):
					var b := get_unmet_energy_count(a, evo)
					if b <= 0:
						continue
					evo.attached_energies.append(energy)
					var af := get_unmet_energy_count(a, evo)
					evo.attached_energies.pop_back()
					if af < b:
						helps = true
						break
				evo.attached_energies = saved
				if helps:
					best = maxi(best, 2 if src == main.opponent_hand else 1)
		if best == 2 or next_names.is_empty():
			break
		names = next_names
	return best


# ── Energy deficit (which Energy the board is still SHORT of, after what the hand already holds) ─────────────────────
## The form a Pokémon is building towards: an evolution in hand takes over the plan.
func _cpu_goal_form(p: card_object) -> card_object:
	for c in main.opponent_hand:
		if _ef(c) == _pn(String(p.metadata.get("name", ""))):
			return c
	return p

## The attack a form is building towards: its best-damage attack (an effect-only attack is the fallback goal).
func _cpu_goal_attack(form: card_object) -> Dictionary:
	var best: Dictionary = {}
	var best_v := -1.0
	for a in main.get_attacks_for_card(form):
		var r: Dictionary = main.attack_effects.estimate_attack_damage_range(a, form, main.player_active_pokemon)
		var v := float(r.get("expected", 0)) + float(a.get("cost", []).size()) * 0.1   # ties -> the bigger attack
		if float(r.get("expected", 0)) <= 0:
			v = 5.0 + float(a.get("cost", []).size()) * 0.1
		if v > best_v:
			best_v = v
			best = a
	return best

## How much fetching / keeping Energy `e` is worth: does any Pokémon still need it once the hand's other Energy has
## been handed out? 0 = the hand already covers everything it could do.
func cpu_energy_fetch_value(e: card_object, ignore_hand: Array = []) -> float:
	if e == null:
		return 0.0
	var field: Array = get_all_cpu_field_pokemon()
	var hand_e: Array = main.opponent_hand.filter(func(c): return c != e and c.metadata.get("supertype", "") == "Energy" and not ignore_hand.has(c))
	var forms: Array = []
	var saved: Array = []
	for p in field:
		var f: card_object = _cpu_goal_form(p)
		if forms.has(f):
			f = p
		forms.append(f)
		saved.append(f.attached_energies)
		f.attached_energies = p.attached_energies.duplicate()
	var goals: Array = []
	for f in forms:
		goals.append(_cpu_goal_attack(f))
	# Hand Energy goes to the Active's plan first, then the Bench.
	for i in forms.size():
		if goals[i].is_empty():
			continue
		for h in hand_e.duplicate():
			var b := get_unmet_energy_count(goals[i], forms[i])
			if b <= 0:
				break
			forms[i].attached_energies.append(h)
			if get_unmet_energy_count(goals[i], forms[i]) < b:
				hand_e.erase(h)
			else:
				forms[i].attached_energies.pop_back()
	var best := 0.0
	for i in forms.size():
		if goals[i].is_empty():
			continue
		var b := get_unmet_energy_count(goals[i], forms[i])
		if b <= 0:
			continue
		var bt := get_unmet_energy_count(_cpu_typed_only(goals[i]), forms[i])
		forms[i].attached_energies.append(e)
		var a := get_unmet_energy_count(goals[i], forms[i])
		var at := get_unmet_energy_count(_cpu_typed_only(goals[i]), forms[i])
		forms[i].attached_energies.pop_back()
		if a < b:
			var w := (30.0 if field[i] == main.opponent_active_pokemon else 18.0) + (15.0 if a == 0 else 0.0) - float(a) * 3.0 + (6.0 if at < bt else 0.0)
			best = maxf(best, w)
	for i in forms.size():
		forms[i].attached_energies = saved[i]
	return best


# ── DCE: is anything going to use it? ───────────────────────────────────────────────────────────────────────────────
## Keep value of a DCE in hand: 88 = something in play / hand / the next known draws uses 2+ Colorless, 65 = only the
## deck still holds such a Pokémon (a person knows their own list), 15 = nothing in the deck ever will.
func cpu_dce_keep_value() -> float:
	if cpu_dce_useful():
		return 88.0
	for c in main.opponent_deck:
		if c.metadata.get("supertype", "") == "Pokémon" and main.get_attacks_for_card(c).any(func(a): return a.get("cost", []).count("Colorless") >= 2):
			return 65.0
	return 15.0

func cpu_dce_useful() -> bool:
	var forms: Array = get_all_cpu_field_pokemon()
	for c in main.opponent_hand:
		if c.metadata.get("supertype", "") == "Pokémon":
			forms.append(c)
	for c in cpu_next_draws(4):
		if c.metadata.get("supertype", "") == "Pokémon":
			forms.append(c)
	for p in forms:
		var in_play: bool = p == main.opponent_active_pokemon or main.opponent_bench.has(p)
		for a in main.get_attacks_for_card(p):
			if a.get("cost", []).count("Colorless") < 2:
				continue
			if not in_play or get_unmet_energy_count(a, p) >= 2:
				return true
	return false


# ── Stage 2 / evolution holding (the user's rule) ──────────────────────────────────────────────────────────────────
## Should the CPU refuse to throw `evo` away (Oak, Computer Search discards)? Stage 2s are kept unless the line is dead,
## the hand has been stuck for a while, foresight shows the missing piece isn't coming soon, or the CPU is about to lose.
func cpu_hold_evolution(evo: card_object) -> bool:
	if evo == null or evo.metadata.get("supertype", "") != "Pokémon" or main.is_basic_pokemon(evo):
		return false
	var state := cpu_evolution_line_state(evo)
	if state < 0:
		return false
	if state == 3:
		return true                               # it goes on this turn or next
	var losing: bool = main.player_prize_cards.size() <= 1 or main.player_prize_cards.size() + 2 <= main.opponent_prize_cards.size()
	var piece := String(evo.metadata.get("evolvesFrom", ""))   # the card it is waiting for
	var coming: bool = cpu_coming_soon(piece, 2)
	if not coming and "Stage 2" in evo.metadata.get("subtypes", []) and state <= 1:
		for c in cpu_next_draws(2):
			if main.is_basic_pokemon(c) and main.trainer_effects._basic_matches_stage2(c, evo):
				coming = true
	var foresight: bool = not cpu_known_top().is_empty()
	if coming:
		return true
	if losing:
		return false
	if foresight:
		# It can see the next draws and the piece isn't in them: stuck for 2+ turns. Keep it only while the hand is fresh.
		return state >= 1 and cpu_stale_turns == 0
	return state >= 1 and cpu_stale_turns < 2

## Every other card in hand is useless (bar Energy for next turn) - the only time a second Oak in one turn is right.
func cpu_hand_is_dead(exclude: card_object) -> bool:
	var room: bool = main.opponent_bench.size() < main.get_max_bench_size()
	for c in main.opponent_hand:
		if c == exclude:
			continue
		var st: String = c.metadata.get("supertype", "")
		if st == "Energy":
			if main.trainer_effects.is_double_colorless_energy(c) and cpu_dce_useful():
				return false
			if not main.opponent_energy_played_this_turn:
				return false
			continue
		if st == "Pokémon":
			if main.is_basic_pokemon(c):
				if room: return false
			elif cpu_evolution_line_state(c) >= 1:
				return false
			continue
		if cpu_is_hand_replacer(c) or c.uid == LASS_UID:
			continue
		if String(c.metadata.get("name", "")) in CPU_ANSWER_TRAINERS:
			return false
		if cpu_score_trainer_card(c) > 0.0:
			return false
	return true


# ── discard cost on the search scale ────────────────────────────────────────────────────────────────────────────────
func _cpu_discard_loss(c: card_object) -> float:
	return maxf(0.0, main.trainer_effects._score_card_for_discard(c) - 25.0) * 0.6


# ── CARD NEED: what a card is worth if it were in hand RIGHT NOW ────────────────────────────────────────────────────
## {"v": value (0 = nothing, ~60 strong, ~100 game-changing), "urgent": it changes THIS turn's attack / survival,
##  "why": text}. `remaining` = the hand as it will be (for draw cards like Oak), null = the current hand.
func cpu_card_need(card: card_object, remaining = null) -> Dictionary:
	if card == null:
		return {"v": 0.0, "urgent": false, "why": ""}
	var ck := _cpu_v2_board_key() + "|need|" + str(card.get_instance_id())
	if remaining is Array:
		for h in remaining:
			ck += "," + str(h.get_instance_id())
	else:
		ck += "|hand"
	if _cpu_v2_cache.has(ck):
		return _cpu_v2_cache[ck]
	var res := _cpu_card_need_uncached(card, remaining)
	if not _cpu_in_draw_delta:   # values worked out inside the draw-quality check skip foresight - don't keep them
		_cpu_v2_cache[ck] = res
	return res

func _cpu_card_need_uncached(card: card_object, remaining = null) -> Dictionary:
	var out := {"v": 0.0, "urgent": false, "why": ""}
	var hand: Array = remaining if remaining is Array else main.opponent_hand
	var st: String = card.metadata.get("supertype", "")
	var nm: String = card.metadata.get("name", "")
	var me = main.opponent_active_pokemon
	var threats: Dictionary = _cpu_v2_threats()
	var doomed: bool = me != null and bool(threats.get("cpu_active_guaranteed_ko", false)) and not bool(threats.get("cpu_active_dies_to_status", false))
	var ko_prizes := (2 if me != null and main.is_ex_pokemon(me) else 1)
	var about_to_lose: bool = doomed and (main.player_prize_cards.size() <= ko_prizes or main.opponent_bench.is_empty())
	if st == "Pokémon":
		if main.is_basic_pokemon(card):
			_cpu_need_basic(card, hand, out, about_to_lose)
		else:
			_cpu_need_evolution(card, out, doomed)
	elif st == "Energy":
		_cpu_need_energy(card, hand, out)
	else:
		_cpu_need_trainer(card, hand, out, doomed, about_to_lose, remaining)
	# Coming anyway: the same card is the next draw - setup can wait a turn, an urgent need can't. (Not for a search: the
	# search shuffles the deck, so what it "knows" about the next draw stops being true.)
	if not (remaining is Array) and not out["urgent"] and float(out["v"]) > 0.0 and cpu_coming_soon(nm, 1):
		out["v"] = float(out["v"]) * 0.4
		out["why"] += " (drawn next turn anyway)"
	# Already holding one that does the job.
	if float(out["v"]) > 0.0 and st != "Energy" and hand.any(func(h): return h != card and h.metadata.get("name", "") == nm):
		out["v"] = float(out["v"]) * 0.25
		out["why"] += " (one already in hand)"
	return out

func _cpu_need_basic(card: card_object, hand: Array, out: Dictionary, about_to_lose: bool) -> void:
	var bench_n: int = main.opponent_bench.size()
	if bench_n >= main.get_max_bench_size():
		return
	var nm: String = card.metadata.get("name", "")
	var in_play: bool = get_all_cpu_field_pokemon().any(func(p): return p.metadata.get("name", "") == nm)
	var v := 0.0
	if not in_play:
		for h in hand:
			if _ef(h) == _pn(nm):
				v = maxf(v, 50.0)
				out["why"] = "Basic for the " + String(h.metadata.get("name", "")) + " in hand"
			elif "Stage 2" in h.metadata.get("subtypes", []) and main.trainer_effects._basic_matches_stage2(card, h):
				v = maxf(v, 35.0)
				out["why"] = "start of the " + String(h.metadata.get("name", "")) + " line"
	if bench_n == 0:
		v += 70.0 if about_to_lose else 22.0   # insurance only becomes urgent when the Active is about to fall
		out["why"] += " bench insurance"
		out["urgent"] = about_to_lose
	out["v"] = v

func _cpu_need_evolution(card: card_object, out: Dictionary, doomed: bool) -> void:
	var targets: Array = main.get_valid_evolution_targets(card, true)
	var is_s2: bool = "Stage 2" in card.metadata.get("subtypes", [])
	if targets.is_empty():
		# Pokémon Breeder in hand + a Basic that may evolve now.
		if is_s2 and main.opponent_hand.any(func(h): return h.uid.to_lower() == "base1-76"):
			for p in main.get_pokemon_that_may_evolve_now(true):
				if main.is_basic_pokemon(p) and main.trainer_effects._basic_matches_stage2(p, card):
					out["v"] = 55.0
					out["why"] = "Breeder onto " + String(p.metadata.get("name", ""))
					return
		if cpu_evolution_line_state(card) == 3:
			out["v"] = 12.0      # its base came into play this turn: next turn
			out["why"] = "evolves next turn"
		return
	var foe = main.player_active_pokemon
	var best := 0.0
	for t in targets:
		var v := 68.0 if is_s2 else 42.0
		var why := "evolve " + String(t.metadata.get("name", ""))
		var evo_hp: int = card.get_max_hp() - (t.get_max_hp() - t.current_hp)
		if t == main.opponent_active_pokemon and foe != null:
			var stopped: bool = t.special_condition in ["Paralyzed", "Asleep"]
			if t.special_condition != "" or t.is_poisoned or t.is_burned:
				v += 30.0 + (15.0 if stopped else 0.0)
				why += ", cures " + (t.special_condition if t.special_condition != "" else "Poison/Burn")
				out["urgent"] = true
			var before: int = 0 if stopped else _cpu_best_damage_with_attach(t, t.attached_energies, foe)
			var after: int = _cpu_best_damage_with_attach(card, t.attached_energies, foe) if main.turn_number > 1 else 0
			if after > 0:
				v += 10.0         # it can attack this turn as the new form
			if after > before:
				v += minf(float(after - before), 80.0) * 0.5
				out["urgent"] = true
			if after >= foe.current_hp and before < foe.current_hp:
				v += 45.0
				why += ", Knocks Out " + String(foe.metadata.get("name", ""))
			var incoming := _player_effective_damage_against(t, true)
			if doomed and incoming < evo_hp:
				v += 30.0
				why += ", survives the next attack"
				out["urgent"] = true
		else:
			var saved: Array = card.attached_energies
			card.attached_energies = t.attached_energies.duplicate()
			var lowest := 99
			for a in main.get_attacks_for_card(card):
				lowest = mini(lowest, get_unmet_energy_count(a, card))
			card.attached_energies = saved
			v += 22.0 if lowest == 0 else (10.0 if lowest == 1 else 0.0)
		v += maxf(0.0, float(card.get_max_hp() - t.get_max_hp())) * 0.15
		if v > best:
			best = v
			out["why"] = why
	out["v"] = best

func _cpu_need_energy(card: card_object, hand: Array, out: Dictionary) -> void:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	var fetch := cpu_energy_fetch_value(card)
	if main.opponent_energy_played_this_turn:
		out["v"] = fetch * 0.3
		out["why"] = "Energy for next turn"
		return
	# Unlocks the Active's attack THIS turn where no Energy in hand does.
	if me != null and foe != null and _cpu_active_can_attack_or_could(me) and not _cpu_active_can_attack():
		var tr := cpu_energy_tryon(me, card)
		if tr["unlock"]:
			var hand_unlocks := false
			# ...unless an Energy already in hand unlocks an attack that hits as hard (a basic that only opens Lullaby
			# doesn't replace the DCE that opens Pound).
			for h in hand:
				if h != card and h.metadata.get("supertype", "") == "Energy":
					var htr := cpu_energy_tryon(me, h)
					if htr["unlock"] and int(htr["unlock_dmg"]) >= int(tr["unlock_dmg"]):
						hand_unlocks = true
						break
			if not hand_unlocks:
				var dmg: int = int(main.calculate_final_damage(int(tr["unlock_dmg"]), me.get_effective_types(), foe, me).get("damage", 0))
				out["v"] = 45.0 + (45.0 if dmg >= foe.current_hp else minf(float(dmg), 60.0) * 0.3)
				out["urgent"] = true
				out["why"] = String(card.metadata.get("name", "")) + " lets " + String(me.metadata.get("name", "")) + " attack now"
				return
	out["v"] = fetch * 0.5   # basic Energy that does not unlock an attack now: a plain draw, never worth a Computer Search
	out["why"] = "Energy the board is short of" if fetch > 0.0 else ""

func _cpu_need_trainer(card: card_object, hand: Array, out: Dictionary, doomed: bool, about_to_lose: bool, remaining = null) -> void:
	var nm: String = card.metadata.get("name", "")
	var uid := card.uid.to_lower()
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	var can_hit: bool = me != null and foe != null and _cpu_active_can_attack()
	if uid == "base1-91" or nm == "Bill":
		out["v"] = 0.0   # the user's rule: never search for Bill (2 discarded for +2 drawn is a net loss)
		return
	if cpu_is_hand_replacer(card) and CPU_DRAW_CARDS.get(uid, "") == "wipe":
		out["v"] = _cpu_oak_need(card, hand, not (remaining is Array))
		out["why"] = "Oak onto a " + str(hand.size()) + "-card hand"
		return
	match nm:
		"PlusPower":
			if can_hit:
				var dmg := _cpu_best_damage(me, me.attached_energies, foe)
				if dmg > 0 and dmg < foe.current_hp and dmg + 10 >= foe.current_hp:
					out["v"] = 72.0 + (40.0 if main.opponent_prize_cards.size() <= (2 if main.is_ex_pokemon(foe) else 1) else 0.0)
					out["urgent"] = true
					out["why"] = "PlusPower turns " + str(dmg) + " into a Knock Out"
		"Gust of Wind":
			if can_hit and _cpu_best_damage(me, me.attached_energies, foe) < foe.current_hp:
				for b in main.player_bench:
					if _cpu_best_damage(me, me.attached_energies, b) >= b.current_hp:
						out["v"] = maxf(float(out["v"]), 62.0 + (40.0 if main.opponent_prize_cards.size() <= 1 else 0.0) + (15.0 if main.is_ex_pokemon(b) else 0.0))
						out["urgent"] = true
						out["why"] = "Gust " + String(b.metadata.get("name", "")) + " for a Knock Out"
			if about_to_lose and float(out["v"]) < 60.0:
				for b in main.player_bench:
					if _cpu_damage_from(b, me) < me.current_hp:
						out["v"] = 60.0
						out["urgent"] = true
						out["why"] = "Gust away the attacker that wins them the game"
						break
		"Pokémon Center":
			out["v"] = maxf(0.0, _cpu_score_pokemon_center() - 35.0) * 1.4
			out["why"] = "big heal"
		"Full Heal":
			if me != null and me.special_condition in ["Paralyzed", "Asleep"] and me.attached_energies.size() > 0:
				out["v"] = 35.0
				out["urgent"] = true
				out["why"] = "cure so it can attack"
	if doomed and me != null and float(out["v"]) < 45.0:
		var saves := false
		match nm:
			"Potion":
				saves = _cpu_heal_prevents_ko(me, mini(20, me.get_max_hp() - me.current_hp))
			"Super Potion":
				saves = me.attached_energies.size() > 0 and _cpu_heal_prevents_ko(me, mini(40, me.get_max_hp() - me.current_hp))
			"Defender":
				saves = _player_effective_damage_against(me, false) - 20 < me.current_hp - status_damage_before_next_attack(me, true)
			"Switch":
				saves = main.opponent_bench.any(func(b): return _player_effective_damage_against(b, true) < b.current_hp)
			"Scoop Up", "Super Scoop Up":
				saves = not main.opponent_bench.is_empty()
			"Energy Removal", "Super Energy Removal":
				saves = foe != null and cpu_removal_delays_attack(foe, 1 if nm == "Energy Removal" else 2)
		if saves:
			out["v"] = 80.0 if about_to_lose else 45.0
			out["urgent"] = true
			out["why"] = nm + " saves the Active from the Knock Out"

## Damage `attacker` (the player's) could do to `target` with what it has attached.
func _cpu_damage_from(attacker: card_object, target: card_object) -> int:
	if attacker == null or target == null:
		return 0
	var best := 0
	for a in main.get_attacks_for_card(attacker):
		if get_unmet_energy_count(a, attacker) > 0:
			continue
		var ex := int(main.attack_effects.estimate_attack_damage_range(a, attacker, target).get("max", 0))
		best = maxi(best, int(main.calculate_final_damage(ex, attacker.get_effective_types(), target, attacker).get("damage", ex)))
	return best

## Professor Oak onto `hand` (the cards that would still be there): 7 fresh cards against what the wipe throws away.
func _cpu_oak_need(card: card_object, hand: Array, use_foresight: bool = true) -> float:
	var others: Array = hand.filter(func(c): return c != card)
	if main.opponent_deck.size() <= 9:
		return 0.0
	var loss := 0.0
	for c in others:
		if c.metadata.get("supertype", "") == "Pokémon" and not main.is_basic_pokemon(c) and cpu_hold_evolution(c):
			return 0.0
		loss += _cpu_discard_loss(c)
	var v := 62.0 - loss - maxf(0.0, float(others.size()) - 2.0) * 6.0
	if use_foresight:
		v += clampf(cpu_known_draw_delta(7) * 0.3, -30.0, 30.0)
	return maxf(0.0, v)


# ── SEARCH PLANS: which deck card to take, what to throw away, and whether it's worth it at all ─────────────────────
## Partner cards in hand a target needs kept (the Stage 1 a fetched Basic is for, Breeder for a Stage 2...).
func _cpu_need_partners(target: card_object) -> Array:
	var keep: Array = []
	var nm: String = target.metadata.get("name", "")
	for h in main.opponent_hand:
		if _ef(h) == _pn(nm):
			keep.append(h)
		elif "Stage 2" in target.metadata.get("subtypes", []) and h.uid.to_lower() == "base1-76":
			keep.append(h)
	return keep

## The best card in `pool` for `source` (a search Trainer) that costs `discard_n` other hand cards.
## {"card", "net", "need", "why", "discards", "cost"} - net = need - discard cost. {} when nothing qualifies.
func cpu_plan_search(source: card_object, pool: Array, discard_n: int) -> Dictionary:
	var others: Array = main.opponent_hand.filter(func(c): return c != source)
	if others.size() < discard_n or pool.is_empty():
		return {}
	var ck := _cpu_v2_board_key() + "|plan|" + str(source.get_instance_id() if source != null else 0) + "|" + str(pool.size()) + "|" + str(discard_n)
	if _cpu_v2_cache.has(ck):
		return _cpu_v2_cache[ck]
	var res := _cpu_plan_search_uncached(source, pool, discard_n, others)
	_cpu_v2_cache[ck] = res
	return res

func _cpu_plan_search_uncached(source: card_object, pool: Array, discard_n: int, others: Array) -> Dictionary:
	var seen := {}
	var best: Dictionary = {}
	for c in pool:
		var u: String = c.uid.to_lower()
		if seen.has(u):
			continue
		seen[u] = true
		var protect: Array = _cpu_need_partners(c)
		var disc: Array = []
		if discard_n > 0:
			disc = main.trainer_effects.cpu_get_discard_priority(others.filter(func(h): return not protect.has(h)), discard_n, source)
			if disc.size() < discard_n:
				continue
		var remaining: Array = others.filter(func(h): return not disc.has(h))
		var need := cpu_card_need(c, remaining)
		var cost := 0.0
		for d in disc:
			cost += _cpu_discard_loss(d)
		var net: float = float(need["v"]) - cost + cpu_rank_keep_value(c) * 0.05
		if best.is_empty() or net > float(best["net"]):
			best = {"card": c, "net": net, "need": float(need["v"]), "why": need["why"], "discards": disc, "cost": cost}
	return best

## Computer Search: play it only for a real need that beats the two discards (and the search held for later).
const CPU_SEARCH_MIN_NET := 32.0      # TWEAKABLE: net value a Computer Search must reach to be played
func _cpu_score_computer_search_v2(card: card_object) -> float:
	if main.opponent_hand.size() < 3 or main.opponent_deck.is_empty():
		return -100.0
	var plan := cpu_plan_search(card, main.opponent_deck, 2)
	if plan.is_empty():
		return -100.0
	var net: float = float(plan["net"])
	if net < CpuWeights.g("search.cs_min_net", CPU_SEARCH_MIN_NET):
		print("CPU v2: holding Computer Search - best is ", plan["card"].metadata.get("name", ""), " (need ", int(plan["need"]), ", discards cost ", int(plan["cost"]), ")")
		return 10.0
	_cpu_search_plan = {"source": card, "card": plan["card"], "discards": plan["discards"], "turn": main.turn_number}
	print("CPU v2: Computer Search for ", plan["card"].metadata.get("name", ""), " - ", plan["why"], " (net ", int(net), ")")
	return clampf(40.0 + net * 0.6, 40.0, 95.0)

## Used by the Computer Search effect: the planned pick + discards when still valid, else a fresh plan.
func cpu_computer_search_choice(played: card_object) -> Dictionary:
	var hand: Array = main.opponent_hand
	if not _cpu_search_plan.is_empty() and _cpu_search_plan.get("source") == played and int(_cpu_search_plan.get("turn", -1)) == main.turn_number \
			and main.opponent_deck.has(_cpu_search_plan["card"]) and _cpu_search_plan["discards"].all(func(d): return hand.has(d) and d != played):
		var p := _cpu_search_plan
		_cpu_search_plan = {}
		return p
	return cpu_plan_search(played, main.opponent_deck, 2)

## Best card for a free search (no discard cost) from `pool` - need first, keep value as tie-break; never Bill if
## anything else is wanted.
func cpu_pick_by_need(pool: Array) -> card_object:
	var best: card_object = null
	var best_v := -INF
	var seen := {}
	for c in pool:
		var u: String = c.uid.to_lower()
		if seen.has(u):
			continue
		seen[u] = true
		var v: float = float(cpu_card_need(c)["v"]) + cpu_rank_keep_value(c) * 0.15
		if c.metadata.get("name", "") == "Bill":
			v -= 20.0
		if v > best_v:
			best_v = v
			best = c
	return best

## The best need among `pool` (search Trainer scoring).
func cpu_best_need(pool: Array) -> float:
	var best := 0.0
	var seen := {}
	for c in pool:
		var u: String = c.uid.to_lower()
		if seen.has(u):
			continue
		seen[u] = true
		best = maxf(best, float(cpu_card_need(c)["v"]))
	return best

## CPU v2 Professor Oak: seven fresh cards against what the wipe throws away. Stage 2s are kept by the user's rule
## (cpu_hold_evolution), an evolution coming back in the 7 known draws costs nothing, and a second Oak in hand (or one
## about to be drawn) makes playing this one nearly free.
## ISSUE #532: no attack for the Active this turn, no Energy in hand that would give it one (or the attach is used),
## and the top card of the deck isn't an Energy (a deliberate peek, user 2026-11-30).
func _cpu_energy_starved() -> bool:
	var act = main.opponent_active_pokemon
	if act == null or _cpu_mon_ready(act):
		return false
	if not main.opponent_energy_played_this_turn:
		for h in main.opponent_hand:
			if h.metadata.get("supertype", "") == "Energy":
				return false
	if main.opponent_deck.is_empty():
		return false
	return main.opponent_deck[0].metadata.get("supertype", "") != "Energy"

func _cpu_score_professor_oak_v2(card: card_object) -> float:
	var others: Array = main.opponent_hand.filter(func(c): return c != card)
	if main.opponent_deck.size() <= 9:
		return -100.0
	var known_adj: float = clampf(cpu_known_draw_delta(7) * 0.4, -40.0, 40.0)
	# ISSUE #532: Energy-starved - the Active can't attack, no Energy in hand can change that this turn, and (the user
	# lets the CPU peek here) the next card isn't an Energy either. Waiting another turn just feeds the Active to the
	# player; a fresh seven is worth the held evolutions (the two Golems).
	if _cpu_energy_starved():
		return 90.0
	var in_play: Array = []
	for p in get_all_cpu_field_pokemon():
		in_play.append(String(p.metadata.get("name", "")))
	var loss := 0.0
	var copies := 0
	for c in others:
		var cname: String = c.metadata.get("name", "")
		if cname == card.metadata.get("name", ""):
			copies += 1
			continue
		if c.metadata.get("supertype", "") == "Pokémon":
			if cpu_knows_upcoming(cname, 7):
				continue                     # it comes straight back in the seven
			if not main.is_basic_pokemon(c) and cpu_hold_evolution(c):
				print("CPU v2: holding Professor Oak - keeping ", cname)
				return -60.0
			var from := String(c.metadata.get("evolvesFrom", ""))
			if from != "" and from in in_play:
				print("CPU v2: holding Professor Oak - ", cname, " evolves from ", from, " in play")
				return -70.0
		loss += _cpu_discard_loss(c)
	var v := 92.0 - loss - maxf(0.0, float(others.size() - copies) - 2.0) * 7.0
	if cpu_hand_is_stuck(card):
		v += 15.0
	if copies > 0:
		v += 8.0                             # the other copy is still there for later
	elif cpu_coming_soon(card.metadata.get("name", ""), 2):
		v += 15.0                            # a second Oak is about to be drawn - two in hand is one dead card
	return clampf(v + known_adj, -100.0, 95.0)

## Best damage `form` could do this turn with `energies` plus (if the attach is still free) the best Energy from hand.
func _cpu_best_damage_with_attach(form: card_object, energies: Array, foe: card_object) -> int:
	var best := _cpu_best_damage(form, energies, foe)
	if main.opponent_energy_played_this_turn:
		return best
	for h in main.opponent_hand:
		if h.metadata.get("supertype", "") == "Energy":
			best = maxi(best, _cpu_best_damage(form, energies + [h], foe))
	return best


# ── LOCK PIECES (user, 2026-11-14): Dark Vileplume after the Trainers, Aerodactyl after the other evolutions ──────────
var cpu_lock_deferred := false   # a lock piece was held back this turn
var cpu_lock_pass := false       # the end-of-turn pass that plays them

## "trainer" (Hay Fever: no Trainers for anyone), "evolve" (Prehistoric Power: no more evolving), "power" (Toxic Gas,
## Stench...: Powers off for both sides), "" = not a lock. Read from the Power / Body text, so every set is covered.
func cpu_lock_kind(card: card_object) -> String:
	if card == null:
		return ""
	for ab in card.metadata.get("abilities", []):
		var t := String(ab.get("text", "")).to_lower()
		if "no trainer cards can be played" in t or ("each player" in t and "trainer card" in t and ("can't" in t or "cannot" in t)):
			return "trainer"
		if "no more evolution cards can be played" in t or ("evolution cards" in t and "can't be played" in t):
			return "evolve"
		if "ignore all pokémon powers" in t or ("each player's pokémon" in t and "can't use any poké-powers" in t):
			return "power"
	return ""

## Should `evo` wait for the lock pass? Only when something the lock would block is still worth doing this turn.
func cpu_should_defer_lock(evo: card_object, pairs: Array) -> bool:
	match cpu_lock_kind(evo):
		"trainer":
			for c in main.opponent_hand:
				if main.trainer_effects.is_trainer_card(c) and c.uid != LASS_UID and cpu_score_trainer_card(c) > CPU_TRAINER_PLAY_THRESHOLD \
						and main.trainer_effects.validate_trainer_can_be_played(c, true) == "":
					return true
			return false
		"evolve":
			return pairs.any(func(p): return cpu_lock_kind(p["evo_card"]) != "evolve" and float(p["score"]) > 0.0)
		"power":
			for p in get_all_cpu_field_pokemon():
				for ab in p.metadata.get("abilities", []):
					if String(ab.get("type", "")) in ["Pokémon Power", "Poké-Power"] and not p.power_used_this_turn:
						return true
			return false
	return false


# ── CPU v2 cache: the search planner is asked many times a turn (play loop, hand-stuck checks, discard scoring) on
# the same board. Results are kept until anything a plan depends on changes. ──────────────────────────────────────
var _cpu_v2_cache: Dictionary = {}
var _cpu_v2_cache_key := ""

func _cpu_v2_board_key() -> String:
	var k := str(main.turn_number) + ":" + str(main.opponent_energy_played_this_turn) + ":" + str(main.opponent_deck.size()) + ":" + str(main.opponent_discard_pile.size())
	for c in main.opponent_hand:
		k += "," + str(c.get_instance_id())
	for p in get_all_cpu_field_pokemon():
		k += ";" + str(p.get_instance_id()) + "/" + str(p.current_hp) + "/" + str(p.attached_energies.size()) + "/" + p.special_condition + str(p.is_poisoned)
	var f = main.player_active_pokemon
	if f != null:
		k += "|" + str(f.get_instance_id()) + "/" + str(f.current_hp) + "/" + str(f.attached_energies.size())
	k += "|" + str(main.player_bench.size()) + "|" + str(main.player_hand.size()) + "|" + str(main.opponent_prize_cards.size()) + str(main.player_prize_cards.size())
	if k != _cpu_v2_cache_key:
		_cpu_v2_cache_key = k
		_cpu_v2_cache.clear()
	return k

func _cpu_v2_threats() -> Dictionary:
	var ck := _cpu_v2_board_key() + "|threats"
	if not _cpu_v2_cache.has(ck):
		_cpu_v2_cache[ck] = evaluate_ko_threats()
	return _cpu_v2_cache[ck]

## CPU v2: why the rules would refuse attaching `energy` to `target` from hand ("" = allowed). The same checks the
## attach itself makes in cpu_phase_energy_attachment.
func _cpu_attach_refused(energy: card_object, target: card_object) -> String:
	if "Special" in energy.metadata.get("subtypes", []):
		var chk: Dictionary = main.special_energy_effects.can_attach_to(energy, target)
		if not chk.get("allowed", true):
			return String(chk.get("reason", "special"))
	if main.powers_and_bodies.check_pure_body_block(energy, target):
		return "Pure Body"
	if main.powers_and_bodies.check_anti_lightning_block(energy, target):
		return "Anti-Lightning"
	if main.powers_and_bodies.check_ecard3_type_immunity_block(energy, target):
		return "type immunity"
	if target.has_effect("ex5_energy_lock"):
		return "Freeze Lock"
	return ""


## CPU v2 (think like a person): bench the Basics in hand before Professor Oak discards them.
var cpu_bench_before_wipe := false
func _cpu_bench_before_wipe(card: card_object) -> bool:
	if not CpuWeights.on("rule.v2_oak") or CPU_DRAW_CARDS.get(card.uid.to_lower(), "") != "wipe":
		return false
	if main.opponent_bench.size() >= main.get_max_bench_size() or not main.opponent_hand.any(func(c): return c != card and main.is_basic_pokemon(c)):
		return false
	print("CPU v2: benching Basics before ", card.metadata.get("name", ""), " throws them away")
	var before: int = main.opponent_bench.size()
	cpu_bench_before_wipe = true
	await cpu_phase_bench_play()
	cpu_bench_before_wipe = false
	return main.opponent_bench.size() != before

## CPU v2: a target that can never use this Energy - a bench token / attack-less Pokémon with no evolution that could.
## AUDIT 2026-11-16: get_attacks_for_card() is EMPTY while an attack lock holds (Power Saver, Mark of Antiquity,
## Intimidating Ring/Armor), so Team Magma's Groudon / Team Aqua's Kyogre counted as "can never use Energy" and the CPU
## sat 13+ turns holding Energy. Only a Pokémon with no PRINTED attacks (and nothing granting one) is dead.
func _cpu_energy_dead_target(p: card_object, e: card_object) -> bool:
	if not p.is_bench_token:
		if not p.metadata.get("attacks", []).is_empty() or not main.get_attacks_for_card(p).is_empty():
			return false
	return _cpu_energy_helps_evolution(p, e) == 0

## AUDIT 2026-11-16: true when `atk` does no damage and its "draw N cards" would empty the CPU's deck.
func _cpu_attack_decks_out(atk: Dictionary) -> bool:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null or foe == null:
		return false
	var draws := 0
	for e in main.attack_effects.parse_card_text_effects(String(atk.get("text", "")), me.metadata.get("name", "")):
		if e.get("type", "") == "draw":
			draws += int(e.get("count", 1))
	if draws <= 0 or main.opponent_deck.size() > draws:
		return false
	return int(main.attack_effects.estimate_attack_damage_range(atk, me, foe).get("max", 0)) <= 0

## AUDIT 2026-11-16: R / Boost / Miracle Energy are discarded at the end of the turn (they used to stay forever).
## Only worth attaching to the Active, when it can attack this turn and the Energy adds damage (unlocks an attack,
## or R Energy's +10).
func _cpu_one_turn_energy_wasted(p: card_object, e: card_object) -> bool:
	# AUDIT 2026-11-24: Aqua / Magma Energy are one-turn Energy too ("At the end of your turn, discard"), but they are
	# discarded by gym1_end_of_turn_cleanup, not must_discard_end_of_turn, so this gate let the CPU waste them.
	var e_name: String = e.metadata.get("name", "")
	if not (main.special_energy_effects.must_discard_end_of_turn(e_name) or e_name in ["Aqua Energy", "Magma Energy"]):
		return false
	var foe = main.player_active_pokemon
	if p != main.opponent_active_pokemon or foe == null or not _cpu_active_can_attack_or_could(p):
		return true
	var with_e: Array = p.attached_energies.duplicate()
	with_e.append(e)
	return _cpu_best_damage(p, with_e, foe) <= _cpu_best_damage(p, p.attached_energies, foe)


######################################################################################################################################################
## ISSUE #556: FIRST OR SECOND. The CPU won the opening toss and picks. In this game the side going first can't attack on
## its first turn, so going SECOND means attacking first (with one Energy); going FIRST means an extra Energy before the
## first attack lands, the first chance to disrupt the opponent's hand, and the first chance to retreat out of a bad
## matchup. A plain points tally, positive = go first. TWEAKABLE via CpuWeights ("first.*").
######################################################################################################################################################
const FIRST_PICK_DISRUPTION := ["Lass", "Here Comes Team Rocket!", "Rocket's Sneak Attack", "Rocket's Admin.",
	"Impostor Professor Oak", "Imposter Oak's Revenge", "Impostor Professor Oak's Invention"]

func cpu_choose_go_first() -> bool:
	var me: card_object = main.opponent_active_pokemon
	var foe: card_object = main.player_active_pokemon
	var score: float = CpuWeights.g("first.base", 0.5)   # a slight lean: the first Energy and Supporter are yours
	var why: Array = []
	# Can the Active hit on its first turn with one Energy, and how hard?
	var one_energy_best := 0
	var has_one_energy_attack := false
	if me != null:
		for attack in me.metadata.get("attacks", []):
			if (attack.get("cost", []) as Array).size() > 1:
				continue
			has_one_energy_attack = true
			var rng: Dictionary = main.attack_effects.estimate_attack_damage_range(attack, me, foe)
			var dmg: int = int(main.calculate_final_damage(int(rng.get("expected", rng.get("max", 0))), me.get_effective_types(), foe, me).get("damage", 0)) if foe != null else int(rng.get("expected", 0))
			one_energy_best = maxi(one_energy_best, dmg)
	if me != null and not has_one_energy_attack:
		score += CpuWeights.g("first.no_cheap_attack", 2.0)
		why.append("no 1-Energy attack - build up first")
	elif foe != null and one_energy_best > 0:
		var foe_hp: int = maxi(foe.current_hp, 1)
		if one_energy_best >= 30 or one_energy_best * 2 >= foe_hp:
			score -= CpuWeights.g("first.strong_opener", 3.0)
			why.append("1-Energy hit for %d into %d HP - attack first by going second" % [one_energy_best, foe_hp])
	# Would the player's Active hit the CPU hard on ITS first turn (the CPU going first)?
	if me != null and foe != null:
		var threat := 0
		for attack in foe.metadata.get("attacks", []):
			if (attack.get("cost", []) as Array).size() > 1:
				continue
			var r2: Dictionary = main.attack_effects.estimate_attack_damage_range(attack, foe, me)
			threat = maxi(threat, int(main.calculate_final_damage(int(r2.get("expected", r2.get("max", 0))), foe.get_effective_types(), me, foe).get("damage", 0)))
		var weak_to_foe := false
		for w in me.metadata.get("weaknesses", []):
			if str(w.get("type", "")) in foe.get_effective_types():
				weak_to_foe = true
		if threat * 2 >= maxi(me.current_hp, 1) or weak_to_foe:
			var cheap_retreat: bool = main.get_retreat_cost(me) <= 1 and not main.opponent_bench.is_empty()
			if cheap_retreat:
				score += CpuWeights.g("first.retreat_out", 1.5)
				why.append("bad matchup, cheap retreat - go first and switch out")
			else:
				score -= CpuWeights.g("first.dodge_opener", 1.5)
				why.append("bad matchup, can't retreat - go second so it isn't hit straight away")
	# Hand disruption wants to land before the player has built anything.
	var disrupt := 0
	for card in main.opponent_hand:
		if str(card.metadata.get("name", "")) in FIRST_PICK_DISRUPTION:
			disrupt += 1
	if disrupt > 0:
		score += CpuWeights.g("first.per_disruption", 2.0) * disrupt + (CpuWeights.g("first.disruption_pile", 3.0) if disrupt >= 2 else 0.0)
		why.append("%d hand-disruption card(s)" % disrupt)
	var go_first: bool = score > 0.0
	return go_first
