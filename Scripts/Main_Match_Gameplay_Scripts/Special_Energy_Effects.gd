extends Node

######################################################################################################################################################
########################################################## SPECIAL ENERGY EFFECTS ###################################################################
######################################################################################################################################################
#
# This file handles ALL special energy card logic:
#   - What energy type(s) a special energy provides while in play
#   - On-attach effects (damage, healing, status cure, etc.)
#   - Attachment restrictions (type-locked, condition-locked)
#   - End-of-turn discard requirements (Boost Energy, etc.)
#   - Passive bonuses/drawbacks while attached (Darkness/Metal damage modifiers)
#
# All game state, signals, and node references are accessed through the main back-reference.
#
# ADDING NEW SPECIAL ENERGIES:
#   1. Add the card name to get_energy_types_provided() to define what energy it provides
#   2. Add attachment restriction logic to can_attach_to() if it has type/condition restrictions
#   3. Add on-attach effects to apply_on_attach_effects() (damage, heal, cure, etc.)
#   4. Add to must_discard_end_of_turn() if it self-discards after the turn
#   5. Add to get_damage_modifier() if it modifies outgoing/incoming damage (Darkness/Metal)
#   6. Add CPU scoring to score_special_energy_attachment() for AI decision-making
#

var main: Node

######################################################################################################################################################
############################################### ENERGY TYPE PROVISION (what types does this card provide while in play) ##############################
######################################################################################################################################################

# Returns the energy types this special energy card provides while attached/in play.
func get_energy_types_provided(card_name: String) -> Array:
	# MIRACULOUS WIND (neo4-14 Light Dragonite): all Special Energy becomes Colorless while active
	if main.powers_and_bodies.is_miraculous_wind_active():
		return ["Colorless"]
	match card_name:
		"Double Colorless Energy":
			return ["Colorless", "Colorless"]
		"Double Rainbow Energy":
			return ["Any", "Any"]
		"Rainbow Energy":
			# Counts as every type but only provides 1 energy at a time
			# Returning all types lets get_unmet_energy_count match any single typed requirement
			return ["Fire", "Water", "Grass", "Lightning", "Psychic", "Fighting"]
		"Full Heal Energy":
			return ["Colorless"]
		"Potion Energy":
			return ["Colorless"]
		"Darkness Energy":
			return ["Darkness"]
		"Metal Energy":
			return ["Metal"]
		"Recycle Energy":
			return ["Colorless"]
		"Multi Energy":
			# EX6 Multi Energy: provides every type of Energy but only 1 at a time (like Rainbow).
			return ["Fire", "Water", "Grass", "Lightning", "Psychic", "Fighting", "Darkness", "Metal"]
		"Aqua Energy":
			# Provides Water + Darkness (2 Energy at a time); attach only to Team Aqua Pokemon
			return ["Water", "Darkness"]
		"Magma Energy":
			# Provides Fighting and/or Darkness (2 Energy at a time); attach only to Team Magma Pokemon
			return ["Fighting", "Darkness"]
		"Dark Metal Energy":
			# EX7: provides Darkness and Metal, but only 1 Energy at a time (like Rainbow/Multi).
			return ["Darkness", "Metal"]
		"R Energy":
			# EX7: provides 2 Darkness Energy.
			return ["Darkness", "Darkness"]
		"Boost Energy":
			# EX8: provides 3 Colorless.
			return ["Colorless", "Colorless", "Colorless"]
		"Heal Energy":
			# EX8: provides 1 Colorless (on-attach heal handled in apply_on_attach_effects).
			return ["Colorless"]
		"Scramble Energy":
			# EX8: baseline 1 Colorless; the prize-conditional "3 of any type" form is resolved with
			# holder context in Main.get_energy_provided_by_card (this fallback is used when no holder
			# is known, e.g. deck-building previews).
			return ["Colorless"]
		"Cyclone Energy":
			# ecard3/ex10/ex16: provides 1 Colorless (on-attach forced switch handled in apply_on_attach_effects).
			return ["Colorless"]
		"Warp Energy":
			# ecard2/ex10/ex16: provides 1 Colorless (on-attach self-switch handled in apply_on_attach_effects).
			return ["Colorless"]
		"Holon Energy FF", "Holon Energy GL", "Holon Energy WP":
			# EX11: each provides 1 Colorless.
			return ["Colorless"]
		"React Energy":
			# EX12: provides 1 Colorless.
			return ["Colorless"]
		"δ Rainbow Energy":
			# EX13: provides 1 Colorless.
			return ["Colorless"]
		"Bounce Energy":
			# ecard3-142: provides Colorless Colorless (on-attach: return a basic Energy from that Pokémon to hand).
			return ["Colorless", "Colorless"]
		"Retro Energy":
			# ecard3-144: provides Colorless (on-attach to an Evolved Pokémon: may heal 2 counters and devolve it).
			return ["Colorless"]
		"Miracle Energy":
			# neo4-16: every type, 2 Energy at a time; Shining / Light Pokémon only; discarded at the end of your turn.
			return ["Any", "Any"]
		"Crystal Energy":
			# ecard2-146: 1 Energy of every type of BASIC Energy attached to its holder (Colorless with none) — resolved
			# with holder context in Main._get_energy_provided_raw; this is the no-holder fallback.
			return ["Colorless"]
		_:
			return []

# Returns true if this card name is a known special energy handled by this system
func is_known_special_energy(card_name: String) -> bool:
	return get_energy_types_provided(card_name).size() > 0

######################################################################################################################################################
############################################### ATTACHMENT RESTRICTIONS (can this energy be attached to this pokemon?) ################################
######################################################################################################################################################

# Returns {"allowed": bool, "reason": String} Called BEFORE the energy is attached.
func can_attach_to(energy_card: card_object, target_pokemon: card_object) -> Dictionary:
	var card_name = energy_card.metadata.get("name", "")

	# EX9 Cursed Glare (Cacturne ex ex9-91): while it is a side's Active, the OTHER side can't attach any
	# Special Energy (except Darkness and Metal) from hand to its Active Pokemon.
	if "Special" in energy_card.metadata.get("subtypes", []) and card_name not in ["Darkness Energy", "Metal Energy"]:
		var target_is_opp = target_pokemon.is_owner_opp(main)
		var target_active = main.opponent_active_pokemon if target_is_opp else main.player_active_pokemon
		if target_pokemon == target_active:
			var opposing_active = main.player_active_pokemon if target_is_opp else main.opponent_active_pokemon
			if opposing_active != null and opposing_active.has_ability("Cursed Glare") and not main.powers_and_bodies.is_power_blocked_by_status(opposing_active):
				return {"allowed": false, "reason": "CURSED GLARE! CAN'T ATTACH SPECIAL ENERGY TO YOUR ACTIVE POKEMON!"}

	# Pure Body (basep-53/np-30 Suicune): when attaching Water Energy to Suicune,
	# Suicune must have at least 1 energy to discard — block if it has none.
	if not main.powers_and_bodies.is_power_blocked(target_pokemon):
		for ab in target_pokemon.metadata.get("abilities", []):
			if ab.get("name", "") == "Pure Body":
				var energy_provided = get_energy_types_provided(card_name)
				if "Water" in energy_provided:
					if target_pokemon.attached_energies.is_empty():
						return {"allowed": false, "reason": "PURE BODY! " + target_pokemon.metadata.get("name", "").to_upper() + " HAS NO ENERGY TO DISCARD!"}

	return type_lock_check(energy_card, target_pokemon)


## These hold for as long as the card stays attached, so discard_now_illegal() re-runs just this when the Pokémon
## changes (evolving into a Pokémon-ex); the attach-time rules above (Cursed Glare, Pure Body) don't apply there.
func _is_evolved_pokemon(p: card_object) -> bool:
	if p == null or p.is_bench_token or not String(p.metadata.get("supertype", "")).begins_with("Pok"):
		return false
	return not main.is_basic_pokemon(p)

func type_lock_check(energy_card: card_object, target_pokemon: card_object) -> Dictionary:
	var card_name = energy_card.metadata.get("name", "")
	match card_name:
		"Rainbow Energy", "Full Heal Energy", "Potion Energy", "Double Colorless Energy", \
		"Darkness Energy", "Metal Energy", "Recycle Energy", "Multi Energy", "Dark Metal Energy", "Heal Energy", "React Energy", "δ Rainbow Energy":
			return {"allowed": true, "reason": ""}
		"Boost Energy":
			# EX8: can be attached only to an Evolved Pokemon.
			if not _is_evolved_pokemon(target_pokemon):
				return {"allowed": false, "reason": "BOOST ENERGY CAN ONLY BE ATTACHED TO AN EVOLVED POKEMON!"}
			return {"allowed": true, "reason": ""}
		"Scramble Energy":
			# EX8: can be attached only to an Evolved Pokemon (excluding Pokemon-ex).
			if not _is_evolved_pokemon(target_pokemon) or main.is_ex_pokemon(target_pokemon):
				return {"allowed": false, "reason": "SCRAMBLE ENERGY CAN ONLY BE ATTACHED TO AN EVOLVED POKEMON (NOT ex)!"}
			return {"allowed": true, "reason": ""}
		"R Energy":
			var rname = target_pokemon.metadata.get("name", "")
			if "Dark" not in rname and "Rocket's" not in rname:
				return {"allowed": false, "reason": "R ENERGY CAN ONLY BE ATTACHED TO A DARK OR ROCKET'S POKEMON!"}
			return {"allowed": true, "reason": ""}
		"Aqua Energy":
			if "Team Aqua" not in target_pokemon.metadata.get("name", ""):
				return {"allowed": false, "reason": "AQUA ENERGY CAN ONLY BE ATTACHED TO A TEAM AQUA POKEMON!"}
			return {"allowed": true, "reason": ""}
		"Magma Energy":
			if "Team Magma" not in target_pokemon.metadata.get("name", ""):
				return {"allowed": false, "reason": "MAGMA ENERGY CAN ONLY BE ATTACHED TO A TEAM MAGMA POKEMON!"}
			return {"allowed": true, "reason": ""}
		"Double Rainbow Energy":
			# Only on Evolved Pokemon, excluding Pokemon-ex
			if not _is_evolved_pokemon(target_pokemon) or main.is_ex_pokemon(target_pokemon):
				return {"allowed": false, "reason": "DOUBLE RAINBOW ENERGY CAN ONLY BE ATTACHED TO AN EVOLVED POKEMON (NOT ex)!"}
			return {"allowed": true, "reason": ""}
		"Bounce Energy":
			if not target_pokemon.attached_energies.any(func(e): return "Basic" in e.metadata.get("subtypes", []) and e.metadata.get("supertype","") == "Energy"):
				return {"allowed": false, "reason": "BOUNCE ENERGY NEEDS A POKEMON WITH BASIC ENERGY ATTACHED!"}
			return {"allowed": true, "reason": ""}
		"Miracle Energy":
			var mname = target_pokemon.metadata.get("name", "")
			if not mname.begins_with("Shining ") and not mname.begins_with("Light "):
				return {"allowed": false, "reason": "MIRACLE ENERGY CAN ONLY BE ATTACHED TO A SHINING OR LIGHT POKEMON!"}
			return {"allowed": true, "reason": ""}
		_:
			# Unknown special energy — allow by default
			return {"allowed": true, "reason": ""}
	return {"allowed": true, "reason": ""}


## Returns the names discarded.
func discard_now_illegal(pokemon: card_object, is_owner_opp: bool) -> Array:
	var dropped: Array = []
	if pokemon == null:
		return dropped
	for e in pokemon.attached_energies.duplicate():
		if not ("Special" in e.metadata.get("subtypes", [])):
			continue
		if e.metadata.get("name", "") == "Bounce Energy":
			continue
		if not bool(type_lock_check(e, pokemon).get("allowed", true)):
			# Detached here: mid-evolution the new card is not on the board yet, so the shared
			# helper (which detaches from Pokémon in play) would leave it attached.
			var il_r: Dictionary = main.card_ops.capture_rect(e, "attached", is_owner_opp)
			if il_r.is_empty():
				il_r = main.card_ops.capture_rect(pokemon, "play", is_owner_opp)
			pokemon.attached_energies.erase(e)
			main.card_ops.discard_energy_from_pokemon(e, is_owner_opp, true)
			if e in (main.opponent_discard_pile if is_owner_opp else main.player_discard_pile):
				main.card_ops.fly_card(e, "attached", "discard", is_owner_opp, -1, il_r)
			dropped.append(e.metadata.get("name", ""))
	if not dropped.is_empty():
		pass
	return dropped

######################################################################################################################################################
############################################### ON-ATTACH EFFECTS (triggered when played from hand onto a pokemon) ###################################
######################################################################################################################################################

# Applies any on-attach effects.
func apply_on_attach_effects(energy_card: card_object, target_pokemon: card_object, is_opponent: bool) -> bool:
	if GameState.autotest != null: GameState.autotest.note("energy", energy_card.uid, energy_card.metadata.get("name", ""), is_opponent)
	var card_name = energy_card.metadata.get("name", "")
	var pokemon_name = target_pokemon.metadata.get("name", "").to_upper()
	
	match card_name:
		"Rainbow Energy":
			# 10 damage to the pokemon it's attached to (no W/R)
			target_pokemon.current_hp = max(0, target_pokemon.current_hp - 10)
			main.refresh_pokemon_hp_display(target_pokemon, is_opponent)
			main.float_label_over(target_pokemon, "-10HP", Color.RED, is_opponent)
			await main.show_message("RAINBOW ENERGY DEALT 10 DAMAGE TO " + pokemon_name + "!")
			if main._should_bail(): return true
			await main.check_all_knockouts()
			if main._should_bail(): return true
			return true
		
		"Full Heal Energy":
			# Cure all status conditions when played from hand
			var had_status = target_pokemon.special_condition != "" or target_pokemon.is_poisoned or target_pokemon.is_burned
			main.clear_all_statuses(target_pokemon, is_opponent)
			if had_status:
				main.update_status_icons(target_pokemon, is_opponent)
				await main.show_message(pokemon_name + " WAS CURED OF ALL STATUS CONDITIONS!")
				if main._should_bail(): return true
			return had_status
		
		"Potion Energy":
			# Heal 1 damage counter (10 HP) when played from hand
			# MATCH EFFECTS: no_healing / healing_multiplier gate
			var max_hp = target_pokemon.get_max_hp()
			var rule_heal = main.match_effects.modify_heal_amount(10, is_opponent)
			if rule_heal > 0 and target_pokemon.current_hp < max_hp:
				var actual_heal = min(rule_heal, max_hp - target_pokemon.current_hp)
				target_pokemon.current_hp = min(max_hp, target_pokemon.current_hp + rule_heal)
				main.refresh_pokemon_hp_display(target_pokemon, is_opponent)
				SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
				main.float_label_over(target_pokemon, "+" + str(actual_heal) + "HP",
					Color.GREEN, is_opponent)
				await main.show_message("POTION ENERGY HEALED " + str(actual_heal) + " HP FROM " + pokemon_name + "!")
				if main._should_bail(): return true
				return true
			return false
		
		"Heal Energy":
			# EX8: when attached from hand, remove 1 damage counter and all Special Conditions.
			if main.is_ex_pokemon(target_pokemon):
				return false
			var applied = false
			var had_status = target_pokemon.special_condition != "" or target_pokemon.is_poisoned or target_pokemon.is_burned
			if had_status:
				main.clear_all_statuses(target_pokemon, is_opponent)
				main.update_status_icons(target_pokemon, is_opponent)
				applied = true
			var heal_max_hp = target_pokemon.get_max_hp()
			var rule_heal = main.match_effects.modify_heal_amount(10, is_opponent)
			if rule_heal > 0 and target_pokemon.current_hp < heal_max_hp:
				target_pokemon.current_hp = min(heal_max_hp, target_pokemon.current_hp + rule_heal)
				main.refresh_pokemon_hp_display(target_pokemon, is_opponent)
				applied = true
			if applied:
				await main.show_message("HEAL ENERGY! REMOVED 1 DAMAGE COUNTER AND ALL SPECIAL CONDITIONS FROM " + pokemon_name + "!")
				if main._should_bail(): return true
			return applied

		"Warp Energy":
			var w_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
			if target_pokemon != w_active: return false
			var w_bench = main.opponent_bench if is_opponent else main.player_bench
			if w_bench.is_empty(): return false
			await main.show_message("WARP ENERGY! " + pokemon_name + " MUST SWITCH WITH A BENCHED POKEMON!")
			if main._should_bail(): return true
			await main.attack_effects.apply_self_switch(target_pokemon, is_opponent)
			if main._should_bail(): return true
			return true

		"Cyclone Energy":
			# Your OPPONENT chooses the Benched Pokémon." Mandatory, both sides.
			var c_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
			if target_pokemon != c_active: return false
			var c_bench = main.player_bench if is_opponent else main.opponent_bench
			if c_bench.is_empty(): return false
			await main.show_message("CYCLONE ENERGY! " + ("YOU MUST SWITCH IN ONE OF YOUR BENCHED POKEMON!" if is_opponent else "YOUR OPPONENT MUST SWITCH IN A BENCHED POKEMON!"))
			if main._should_bail(): return true
			await main.attack_effects.apply_force_switch({"type": "force_switch", "target": "defender", "chooser": "defender", "flip": "none"}, is_opponent)
			if main._should_bail(): return true
			return true

		"Bounce Energy":
			var be_pool: Array = target_pokemon.attached_energies.filter(func(e): return e != energy_card and "Basic" in e.metadata.get("subtypes", []) and e.metadata.get("supertype","") == "Energy")
			if be_pool.is_empty(): return false
			var be_pick = await main.attack_effects.r4_pick_own_energy(target_pokemon, be_pool, is_opponent, "BOUNCE ENERGY: RETURN A BASIC ENERGY TO YOUR HAND")
			if main._should_bail(): return true
			var be_r: Dictionary = main.card_ops.capture_rect(be_pick, "attached", is_opponent)
			target_pokemon.attached_energies.erase(be_pick)
			be_pick.current_location = "hand"
			(main.opponent_hand if is_opponent else main.player_hand).append(be_pick)
			await main.card_ops.fly_card(be_pick, "attached", "hand", is_opponent, -1, be_r)
			if main._should_bail(): return true
			main.refresh_hand_display(is_opponent)
			main.display_pokemon(is_opponent)
			main.display_active_pokemon_energies(is_opponent)
			await main.show_message("BOUNCE ENERGY! " + be_pick.metadata.get("name","").to_upper() + " RETURNED TO " + ("THEIR" if is_opponent else "YOUR") + " HAND!")
			if main._should_bail(): return true
			return true

		"Retro Energy":
			if target_pokemon.attached_pre_evolutions.is_empty(): return false
			var re_yes := false
			if is_opponent:
				var re_low = target_pokemon.attached_pre_evolutions.back()
				var dmg_after = max(0, target_pokemon.get_damage_counters() * 10 - 20)
				re_yes = target_pokemon.get_damage_counters() >= 3 and re_low != null and int(re_low.metadata.get("hp", "0")) > dmg_after + 20
			else:
				re_yes = await main.trainer_effects.gym1_prompt_yes_no(target_pokemon, "RETRO ENERGY", "Remove up to 2 damage counters from " + target_pokemon.metadata.get("name","") + " and devolve it (discard its top card)?", "YES", "NO")
				if main._should_bail(): return true
			if not re_yes: return false
			await main.card_ops.heal_pokemon(target_pokemon, 20, is_opponent)
			if main._should_bail(): return true
			main.attack_effects._ex2_devolve_pokemon(target_pokemon, is_opponent, "discard")
			await main.show_message("RETRO ENERGY! " + pokemon_name + " WAS DEVOLVED!")
			if main._should_bail(): return true
			await main.check_all_knockouts()
			return true

	
	return false

######################################################################################################################################################
############################################### END-OF-TURN DISCARD (energies that must be discarded at turn end) ####################################
######################################################################################################################################################

# Returns true if this energy must be discarded at the end of the turn it was attached.
func must_discard_end_of_turn(card_name: String) -> bool:
	match card_name:
		"R Energy":
			# EX7: "When your turn ends, discard R Energy."
			return true
		"Boost Energy":
			# EX8: "Discard Boost Energy at the end of the turn it was attached."
			return true
		"Miracle Energy":
			return true
		_:
			return false

# Called during end-of-turn processing. this was never called, and it read a field cards don't have
# (attached_this_turn), so R / Boost / Miracle Energy stayed attached forever.
func process_end_of_turn_discards(is_opponent: bool) -> void:
	var all_pokemon: Array = []
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if active != null:
		all_pokemon.append(active)
	all_pokemon.append_array(bench)
	
	var discard_pile = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	
	for pokemon in all_pokemon:
		var to_remove: Array = []
		for energy in pokemon.attached_energies:
			var energy_name = energy.metadata.get("name", "")
			if must_discard_end_of_turn(energy_name):
				to_remove.append(energy)

		for energy in to_remove:
			var _fr1: Dictionary = main.card_ops.capture_rect(energy, "attached", is_opponent)
			pokemon.attached_energies.erase(energy)
			energy.current_location = "discard"
			discard_pile.append(energy)
			await main.card_ops.fly_card(energy, "attached", "discard", is_opponent, -1, _fr1)
			main.display_active_pokemon_energies(is_opponent)
			main.display_pokemon(is_opponent)
			main.update_discard_pile_display(is_opponent)
			await main.show_message(energy.metadata.get("name", "").to_upper() + " WAS DISCARDED FROM " + pokemon.metadata.get("name", "").to_upper() + "!")
			if main._should_bail(): return

######################################################################################################################################################
############################################### PASSIVE DAMAGE MODIFIERS (Darkness/Metal bonus/reduction while attached) #############################
######################################################################################################################################################

func r4_energy_damage_mod(attacker: card_object, defender: card_object, pre_wr: bool) -> int:
	if attacker == null or defender == null:
		return 0
	if main.powers_and_bodies.is_miraculous_wind_active():
		return 0
	var mod := 0
	var def_is_active: bool = defender == main.player_active_pokemon or defender == main.opponent_active_pokemon
	var atk_types: Array = attacker.get_effective_types()
	for e in attacker.attached_energies:
		var nm: String = e.metadata.get("name", "")
		var tx: String = " ".join(e.metadata.get("rules", [])).to_lower()
		var before: bool = "(before applying" in tx
		match nm:
			"Darkness Energy":
				if not def_is_active or before != pre_wr: continue
				if "ignore this effect unless" in tx and not ("Darkness" in atk_types or "Dark" in attacker.metadata.get("name", "")): continue
				mod += 10
			"R Energy":
				if def_is_active and pre_wr: mod += 10
			"Double Rainbow Energy":
				if before == pre_wr: mod -= 10
			"Metal Energy":
				# Older printings: a non-Metal holder deals 10 less (before or after W/R per the card).
				var mi = tx.find("isn't metal, whenever it damages")
				if mi != -1 and not ("Metal" in atk_types):
					var tail = tx.substr(mi)
					if ("(before applying" in tail) == pre_wr:
						mod -= 10
	if not pre_wr:
		var def_types: Array = defender.get_effective_types()
		for e in defender.attached_energies:
			if e.metadata.get("name", "") != "Metal Energy": continue
			var tx2: String = " ".join(e.metadata.get("rules", [])).to_lower()
			if "ignore this effect if" in tx2 and not ("Metal" in def_types): continue
			mod -= 10
	return mod


######################################################################################################################################################
############################################### CPU AI SCORING (how valuable is attaching this special energy?) ######################################
######################################################################################################################################################

# Returns a score adjustment for the CPU when considering attaching a special energy.
# Higher = more desirable to attach. Called from CPU_AI energy attachment scoring.
func score_special_energy_attachment(energy_card: card_object, target_pokemon: card_object, is_active: bool) -> float:
	var card_name = energy_card.metadata.get("name", "")
	var score = 0.0
	
	# First check if attachment is even allowed
	var attach_check = can_attach_to(energy_card, target_pokemon)
	if not attach_check["allowed"]:
		return -9999.0
	
	match card_name:
		"Rainbow Energy":
			# Very flexible (matches any type) but costs 10 HP
			# More valuable on high-HP pokemon and when specific typed energy is needed
			var hp_pct = float(target_pokemon.current_hp) / max(int(target_pokemon.metadata.get("hp", "1")), 1)
			if hp_pct <= 0.2:
				score -= 50.0  # Too risky on low HP pokemon
			elif target_pokemon.current_hp <= 10:
				return -9999.0  # Would KO self
			else:
				score += 30.0  # Flexible type matching is valuable
			# Extra value if this unlocks an attack (the typed requirement match is huge)
			for attack in target_pokemon.metadata.get("attacks", []):
				if main.cpu_ai.get_unmet_energy_count(attack, target_pokemon) == 1:
					score += 40.0
					break
			# Fine when no basic in hand fits (needs Lightning, holds only Fire).
			if main.cpu_ai.cpu_hand_has_useful_basic(target_pokemon, energy_card):
				score -= 200.0
		
		"Full Heal Energy":
			# Only provides Colorless, but cures status
			if target_pokemon.special_condition != "" or target_pokemon.is_poisoned or target_pokemon.is_burned:
				score += 60.0  # Curing status is very valuable
				if target_pokemon.special_condition == "Paralyzed":
					score += 20.0  # Extra priority for Paralyzed
			# Otherwise it's just a colorless energy
			score += 5.0
		
		"Potion Energy":
			# Colorless + heals 10
			var max_hp = target_pokemon.get_max_hp()
			if target_pokemon.current_hp < max_hp:
				score += 15.0  # Heal is a nice bonus
			score += 5.0  # Colorless baseline
		
		"Multi Energy":
			# EX6 Multi Energy: matches any single type, no drawback.
			score += 25.0
			if is_active:
				score += 10.0
			for attack in target_pokemon.metadata.get("attacks", []):
				if main.cpu_ai.get_unmet_energy_count(attack, target_pokemon) == 1:
					score += 40.0
					break

		"Double Colorless Energy":
			# Provides 2 colorless — always good
			score += 25.0
			if is_active:
				score += 10.0
		
		"Darkness Energy":
			score += 20.0
			if is_active:
				score += 15.0
		"Metal Energy":
			score += 20.0
			if is_active:
				score += 10.0
		"Recycle Energy":
			score += 10.0
			if is_active:
				score += 5.0
		"Aqua Energy", "Magma Energy":
			# Provides 2 Energy at once (great burst) but is discarded at end of turn, so it is only
			# worth attaching on the Active when it enables an attack this turn.
			if not is_active:
				return -50.0
			score += 20.0
			for attack in target_pokemon.metadata.get("attacks", []):
				var unmet = main.cpu_ai.get_unmet_energy_count(attack, target_pokemon)
				if unmet >= 1 and unmet <= 2:
					score += 60.0
					break
		"Double Rainbow Energy":
			# Provides 2 of any type but reduces the holder's damage by 10
			score += 30.0
			if is_active:
				score += 10.0
		"Dark Metal Energy":
			# EX7: flexible Darkness/Metal (1 at a time), no drawback.
			score += 20.0
			if is_active:
				score += 10.0
		"R Energy":
			# EX7: 2 Darkness + 10 more damage, but discarded at end of turn — only worth it on the
			# Active when it enables an attack this turn.
			if not is_active:
				return -50.0
			score += 25.0
			for attack in target_pokemon.metadata.get("attacks", []):
				var unmet = main.cpu_ai.get_unmet_energy_count(attack, target_pokemon)
				if unmet >= 1 and unmet <= 2:
					score += 60.0
					break
		"Boost Energy":
			# EX8: 3 Colorless burst but discarded at end of turn and locks retreat — only worth it on
			# the Active when it enables an attack this turn.
			if not is_active:
				return -50.0
			score += 20.0
			for attack in target_pokemon.metadata.get("attacks", []):
				var unmet = main.cpu_ai.get_unmet_energy_count(attack, target_pokemon)
				if unmet >= 1 and unmet <= 3:
					score += 60.0
					break
		"Heal Energy":
			# EX8: Colorless + heals 10 and cures status (no effect on ex).
			if not main.is_ex_pokemon(target_pokemon):
				if target_pokemon.special_condition != "" or target_pokemon.is_poisoned or target_pokemon.is_burned:
					score += 40.0
				if target_pokemon.current_hp < target_pokemon.get_max_hp():
					score += 15.0
			score += 5.0
		"Scramble Energy":
			# EX8: flexible 3-Energy while behind on Prizes; otherwise 1 Colorless.
			score += 15.0
			if is_active:
				score += 10.0
			for attack in target_pokemon.metadata.get("attacks", []):
				if main.cpu_ai.get_unmet_energy_count(attack, target_pokemon) <= 3:
					score += 30.0
					break

		"React Energy":
			# EX12: 1 Colorless, but its value spikes on ex12 cards that scale off / gate on React Energy
			# (Machamp Swift Blow, Flygon ex Reactive Blast, Aerodactyl Reactive Protection, etc.).
			score += 10.0
			if is_active:
				score += 5.0
			var rname = target_pokemon.metadata.get("name", "")
			var rtext = ""
			for ab in target_pokemon.metadata.get("abilities", []):
				rtext += ab.get("text", "")
			for atk in target_pokemon.metadata.get("attacks", []):
				rtext += atk.get("text", "")
			if "React Energy" in rtext:
				score += 25.0
			for attack in target_pokemon.metadata.get("attacks", []):
				if main.cpu_ai.get_unmet_energy_count(attack, target_pokemon) == 1:
					score += 20.0
					break

		"δ Rainbow Energy":
			# EX13: 1 Colorless normally, but every type (1 at a time) on a δ Pokémon — great flexible fuel
			# on δ, mediocre otherwise.
			if target_pokemon.is_delta():
				score += 25.0
				if is_active:
					score += 10.0
				for attack in target_pokemon.metadata.get("attacks", []):
					if main.cpu_ai.get_unmet_energy_count(attack, target_pokemon) == 1:
						score += 40.0
						break
			else:
				score += 5.0

	return score


######################################################################################################################################################
############################################### EX11 (EX DELTA SPECIES) HOLON ENERGY HELPERS #########################################################
######################################################################################################################################################
# Holon Energy FF/GL/WP each provide 1 Colorless and grant a conditional passive bonus if a matching
# basic Energy is ALSO attached.

func _has_holon_energy(pokemon: card_object, holon_name: String) -> bool:
	if pokemon == null: return false
	for e in pokemon.attached_energies:
		if e.metadata.get("name","") == holon_name:
			return true
	return false

func _has_basic_energy_type(pokemon: card_object, type_name: String) -> bool:
	if pokemon == null: return false
	for e in pokemon.attached_energies:
		if "Basic" in e.metadata.get("subtypes", []) and type_name in main.get_energy_provided_by_card(e):
			return true
	return false

# Holon Energy FF + basic Fire: the holder has no Weakness.
func ex11_holon_ff_no_weakness(pokemon: card_object) -> bool:
	if pokemon == null or main.is_ex_pokemon(pokemon): return false
	return _has_holon_energy(pokemon, "Holon Energy FF") and _has_basic_energy_type(pokemon, "Fire")

# Holon Energy FF + basic Fighting: the holder's attack damage isn't affected by Resistance.
func ex11_holon_ff_ignore_resistance(pokemon: card_object) -> bool:
	if pokemon == null or main.is_ex_pokemon(pokemon): return false
	return _has_holon_energy(pokemon, "Holon Energy FF") and _has_basic_energy_type(pokemon, "Fighting")

# Holon Energy GL + basic Grass ("can't be affected by any Special Conditions") OR Holon Energy WP +
# basic Water ("prevent all effects, excluding damage, done by your opponent").
func ex11_holon_status_immune(pokemon: card_object) -> bool:
	if pokemon == null or main.is_ex_pokemon(pokemon): return false
	if _has_holon_energy(pokemon, "Holon Energy GL") and _has_basic_energy_type(pokemon, "Grass"):
		return true
	if _has_holon_energy(pokemon, "Holon Energy WP") and _has_basic_energy_type(pokemon, "Water"):
		return true
	return false

# Holon Energy GL + basic Lightning: damage done by the opponent's Pokemon-ex is reduced by 10.
func ex11_holon_gl_reduce_ex(pokemon: card_object) -> bool:
	if pokemon == null or main.is_ex_pokemon(pokemon): return false
	return _has_holon_energy(pokemon, "Holon Energy GL") and _has_basic_energy_type(pokemon, "Lightning")

# Holon Energy WP + basic Psychic: the holder's Retreat Cost is 0.
func ex11_holon_wp_free_retreat(pokemon: card_object) -> bool:
	if pokemon == null or main.is_ex_pokemon(pokemon): return false
	return _has_holon_energy(pokemon, "Holon Energy WP") and _has_basic_energy_type(pokemon, "Psychic")
