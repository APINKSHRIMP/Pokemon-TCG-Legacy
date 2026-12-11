extends Node

######################################################################################################################################################
########################################################## POWERS AND BODIES EFFECTS ###############################################################
######################################################################################################################################################
#
# This file contains Pokémon Powers, Pokémon Bodies, and related helpers.
#

var main: Node
const CpuWeights = preload("res://Scripts/Main_Match_Gameplay_Scripts/CPU_Weights.gd")   # CPU v2 rule switches

# ── Power dispatch registry ────────────────────────────────────────────────────
# Maps ability name → async Callable(pokemon).
var _power_dispatch: Dictionary = {}
var _power_dispatch_ready := false

func _ensure_power_dispatch_ready() -> void:
	if _power_dispatch_ready:
		return
	_power_dispatch_ready = true
	_register_all_powers()
	# Neo1 and Neo2 powers are registered via _register_neo1_powers() / _register_neo2_powers() called from _register_all_powers()
	_validate_power_dispatch()

# Cheap load-time integrity check (no UID refactor, per project decision).
func _validate_power_dispatch() -> void:
	var bad := 0
	for k in _power_dispatch.keys():
		var h = _power_dispatch[k]
		if not (h is Callable) or not (h as Callable).is_valid():
			push_warning("POWER DISPATCH: invalid handler for ability '" + str(k) + "'")
			bad += 1

func _register_all_powers() -> void:
	_power_dispatch["Flip Face-Down Card"]   = func(p):
		await main.card_ops.reveal_secret_plan(p, p == main.opponent_active_pokemon or p in main.opponent_bench)
		await main.card_ops.reveal_pending_secret_plans()
	_power_dispatch["Damage Swap"]           = func(p): await power_damage_swap(p)
	_power_dispatch["Rain Dance"]            = func(p): await power_rain_dance(p)
	_power_dispatch["Energy Trans"]          = func(p): await power_energy_trans(p)
	_power_dispatch["Buzzap"]                = func(p): await power_buzzap(p)
	_power_dispatch["Discard"]               = func(p): await power_bench_token_discard(p)
	_power_dispatch["Shift"]                 = func(p): await power_shift(p)
	_power_dispatch["Heal"]                  = func(p): await power_heal_vileplume(p)
	_power_dispatch["Peek"]                  = func(p): await power_peek(p)
	_power_dispatch["Step In"]               = func(p): await power_step_in(p)
	_power_dispatch["Curse"]                 = func(p): await power_curse(p)
	_power_dispatch["Strange Behavior"]      = func(p): await power_strange_behavior(p)
	_power_dispatch["Cowardice"]             = func(p): await power_cowardice(p)
	_power_dispatch["Evolutionary Light"]    = func(p): await power_evolutionary_light(p)
	_power_dispatch["Pollen Stench"]         = func(p): await power_pollen_stench(p)
	_power_dispatch["Matter Exchange"]       = func(p): await power_matter_exchange(p)
	_power_dispatch["Gather Fire"]           = func(p): await power_gather_fire(p)
	_power_dispatch["Long-Distance Hypnosis"]= func(p): await power_long_distance_hypnosis(p)
	_power_dispatch["Trickery"]              = func(p): await power_trickery(p)
	_power_dispatch["Celadon City Gym"]      = func(p): await main.trainer_effects.gym1_celadon_activate(false)
	_power_dispatch["Fuchsia City Gym"]      = func(p): await main.trainer_effects.gym2_fuchsia_activate(false)
	_power_dispatch["Saffron City Gym"]      = func(p): await main.trainer_effects.gym2_saffron_activate(false)
	_power_dispatch["Energy Charge"]         = func(p): await power_energy_charge(p)
	_power_dispatch["Fragrance Trap"]        = func(p): await power_fragrance_trap(p)
	_power_dispatch["Natural Healing"]       = func(p): await power_natural_healing(p)
	_power_dispatch["Shapeshift"]            = func(p): await power_shapeshift(p)
	_power_dispatch["Discard Form"]          = func(p): await power_shapeshift_discard(p)
	_power_dispatch["Soak Up"]               = func(p): await power_soak_up(p)
	_power_dispatch["Emerge"]                = func(p): await power_emerge(p)
	_power_dispatch["Special Delivery"]     = func(p): await power_special_delivery(p)
	_power_dispatch["Solar Power"]          = func(p): await power_solar_power(p)
	_power_dispatch["[Join]"]               = func(p): await power_join_unown(p)
	_power_dispatch["Lucky Stadium"]        = func(p):
		if main.current_stadium_card != null and main.current_stadium_card.uid.to_lower() == StadiumIds.NEO4_LUCKY_STADIUM:
			await main.trainer_effects.neo4_lucky_stadium_activate(false)
		else:
			await main.trainer_effects.basep_lucky_stadium_activate(false)
	_power_dispatch["Healing Field"]        = func(p): await main.trainer_effects.neo3_healing_field_activate(false)
	# It is fired from perform_evolution via trigger_chain_reaction_after_evolution, NOT offered in the
	# manual power menu, so it is intentionally NOT registered in _power_dispatch.
	_register_neo1_powers()
	_register_neo2_powers()
	_register_neo3_powers()
	_register_neo4_powers()
	_register_np_powers()
	_register_ecard1_powers()
	_register_ecard2_powers()
	_register_ecard3_powers()
	_register_ex1_powers()
	_register_ex2_powers()
	_register_ex3_powers()
	_register_ex4_powers()
	_register_ex5_powers()
	_register_ex6_powers()
	_register_ex7_powers()
	_register_ex8_powers()
	_register_ex9_powers()
	_register_ex10_powers()
	_register_ex11_powers()
	_register_ex12_powers()
	_register_ex13_powers()
	_register_ex14_powers()
	_register_ex15_powers()
	_register_ex16_powers()

# ── On-damage and pre-KO event hooks ──────────────────────────────────────────
# Each Callable is fired after active-pokemon damage resolves (on_damage) or just
# before a KO'd pokemon's discard sequence begins (pre_ko).
var _on_damage_hooks: Array = []
var _pre_ko_hooks: Array = []

# Damage-modifier hooks: called from Main.calculate_final_damage AFTER Weakness/Resistance. All NEW
# passive damage-modifying bodies from ecard2 onward register a hook here; do not edit
# calculate_final_damage directly.
var _damage_modifier_hooks: Array = []

func register_on_damage_hook(fn: Callable) -> void:
	_on_damage_hooks.append(fn)


var _pre_wr_pass := false
func run_pre_wr_hooks(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	_pre_wr_pass = true
	if damage > 0:
		damage = _hook_ex1_intimidating_fang(damage, attacker, defender, modifiers)
		damage = _hook_ex8_hunch(damage, attacker, defender, modifiers)
		damage = _hook_ex8_lazy_aura(damage, attacker, defender, modifiers)
		damage = _hook_ex8_intimidating_pattern(damage, attacker, defender, modifiers)
		damage = _hook_ex8_vigorous_aura(damage, attacker, defender, modifiers)
		damage = _hook_ex9_blaze(damage, attacker, defender, modifiers)
		damage = _hook_ex10_stages_hitmonlee(damage, attacker, defender, modifiers)
		damage = _hook_ex10_danger_perception(damage, attacker, defender, modifiers)
		damage = _hook_ex11_reversal_aura(damage, attacker, defender, modifiers)
		damage = _hook_ex12_ancient_fang(damage, attacker, defender, modifiers)
		damage = _hook_ex12_paranoid(damage, attacker, defender, modifiers)
		damage = _hook_ex13_delta_reactor(damage, attacker, defender, modifiers)
		damage = _hook_ex14_water_pressure(damage, attacker, defender, modifiers)
		damage = _hook_ex15_battle_aura(damage, attacker, defender, modifiers)
		damage = _hook_ex6_power_gene(damage, attacker, defender, modifiers)
		damage = _hook_ex15_extra_feather(damage, attacker, defender, modifiers)
		damage = _hook_ex15_extra_smoke(damage, attacker, defender, modifiers)
		damage = _hook_ex10_solid_rage(damage, attacker, defender, modifiers)
		damage = _hook_ecard1_strength_charm(damage, attacker, defender, modifiers)
		damage = _hook_dragon_dance(damage, attacker, defender, modifiers)
		damage = _hook_ex8_bay_dance(damage, attacker, defender, modifiers)
	_pre_wr_pass = false
	return max(0, damage)

func run_damage_modifier_hooks(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	for fn in _damage_modifier_hooks:
		damage = fn.call(damage, attacker, defender, modifiers)
	return damage

func _register_all_power_hooks() -> void:
	_on_damage_hooks.clear()
	_pre_ko_hooks.clear()
	_damage_modifier_hooks.clear()
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ecard1_reduction_bodies(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ecard1_strength_charm(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ecard2_reduction_bodies(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ecard3_thick_shell(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex1_intimidating_fang(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex1_hard_cocoon(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex2_glowing_screen(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex2_safeguard(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex3_buffer_piece(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex3_sand_guard(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex3_energy_guard(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex3_power_pinchers(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex3_wonder_guard(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex4_shell_retreat(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex5_crust(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex5_ice_wall(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex5_core_guard(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex5_overzealous(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex5_silver_wind(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex6_power_gene(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex6_energy_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex6_magic_odds(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex6_magic_evens(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex7_powder_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex7_dense(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex7_darkness_guard(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex7_holy_shield(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_hunch(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_dark_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_lazy_aura(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_fast_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_intimidating_pattern(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_vigorous_aura(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_hard_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_bay_dance(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_dragon_dance(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex9_blaze(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex9_mist(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex9_rai_shield(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_pivot_throw(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_psychic_shield(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex14_mysterious_shard(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex14_delta_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex14_water_pressure(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex14_hard_rock(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex14_overzealous(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex15_battle_aura(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex15_extra_feather(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex15_armor(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex15_extra_smoke(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex16_drakes_stadium(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex16_glalie_synergy(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex16_sableye_synergy(dmg, atk, def, mods))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex14_fluffy_fur(def, atk, dmg, is_def_opp))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex8_advanced_armor(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex10_thick_fat(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex10_extra_tight(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex10_stages_electabuzz(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex10_stages_hitmonlee(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex10_danger_perception(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex10_solid_rage(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex11_holon_gl(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex11_reversal_aura(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex11_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex12_reactive_protection(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex12_ancient_shell(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex12_ancient_fang(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex12_paranoid(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex12_reactive_shield(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex12_ex_shield(dmg, atk, def, mods))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ex13_delta_reactor(dmg, atk, def, mods))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex10_stages_hitmontop(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex10_silver_sparkle(def, atk, is_def_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_ex10_spiral_swirl(poke, atk, is_poke_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_ex10_golden_wing(poke, atk, is_poke_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_exp_all(poke, atk, is_poke_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_ex10_curse_powder(poke, atk, is_poke_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_strikes_back(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_restless_sleep(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_pollen_defense(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_energy_drain(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_shock_blast(def, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_scram(def, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_flee(def, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_koga_poison(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_bolt(def, atk, dmg, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_neo2_counter(def, atk, dmg, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_neo2_secrete_poison(def, atk, dmg, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_neo4_fluffy_wool(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_neo4_counters(def, atk, is_def_opp))
	_damage_modifier_hooks.append(func(dmg, atk, def, mods): return _hook_ecard2_fluff(dmg, atk, def, mods))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex1_rough_skin(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex2_poison_payback(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex2_fire_veil(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex2_jagged_stone(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex7_spiny(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex7_dark_scale(def, atk, is_def_opp))
	_on_damage_hooks.append(func(def, atk, dmg, is_def_opp): await check_ex7_knockout_gas(def, atk, is_def_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_ex5_energy_grounding(poke, atk, is_poke_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_final_beam(poke, atk, is_poke_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_ex12_shadow_curse(poke, atk, is_poke_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await check_ex12_reactive_recharge(poke, atk, is_poke_opp))
	_pre_ko_hooks.append(func(poke, atk, is_poke_opp): await main.trainer_effects.check_time_shard(poke, atk, is_poke_opp))

# Fires all on-damage hooks in registration order.
func dispatch_on_damage(defender: card_object, attacker: card_object, damage: int, is_def_opp: bool) -> void:
	for fn in _on_damage_hooks:
		if main._should_bail(): return
		await fn.call(defender, attacker, damage, is_def_opp)
		# If a preceding hook switched the defender out of the Active spot (e.g. Flee), stop —
		# later hooks must not keep applying effects (like status) to a stale reference for a
		# Pokemon that is no longer the one being attacked.
		var still_active = defender == (main.opponent_active_pokemon if is_def_opp else main.player_active_pokemon)
		if not still_active:
			return

# Fires all pre-KO hooks.
func dispatch_pre_ko(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	for fn in _pre_ko_hooks:
		if main._should_bail(): return
		await fn.call(pokemon, attacker, is_pokemon_opp)

# GYM2 Koga (gym2-19/106) poison: a Koga-named attacker that dealt damage this turn poisons the defender.
func check_koga_poison(defender: card_object, attacker: card_object, is_def_opp: bool) -> void:
	if attacker == null or defender == null:
		return
	var attacker_owner_is_opp = (attacker == main.opponent_active_pokemon)
	var koga_on = main.opponent_koga_poison_active if attacker_owner_is_opp else main.player_koga_poison_active
	if not koga_on:
		return
	if not ("Koga" in attacker.metadata.get("name", "")):
		return
	if defender.is_poisoned or defender.current_hp <= 0:
		return
	main.card_ops.apply_status(defender, "Poisoned", is_def_opp)

# EX6 Mt.
# ── every "can't" names the card and effect causing it ────────────────────────────────────
## Poké-Powers / Bodies whose holder locks something (Powers, evolving, retreating...).
const POWER_LOCK_ABILITIES := ["Toxic Gas", "Dark Gaze", "Lazy", "Overpowering Fang", "Intimidating Ring",
	"Intimidating Armor", "Wise Aura", "Extra Liquid", "Stench", "Rear Sensor", "Sol Shade", "Luna Shade",
	"Delta Reserve", "Dual Aura", "Scare"]

## "Aerodactyl's Prehistoric Power" for the first Pokemon in `among` (default: everything in play, Actives first)
## that has one of `abilities` working; `fallback` when none does.
func lock_cause_text(abilities: Array, among: Array = [], fallback: String = "") -> String:
	var pool: Array = among
	if pool.is_empty():
		for mon in [main.player_active_pokemon, main.opponent_active_pokemon]:
			if mon != null: pool.append(mon)
		pool.append_array(main.player_bench)
		pool.append_array(main.opponent_bench)
	for p in pool:
		if p == null:
			continue
		for ab in abilities:
			if p.has_ability(ab) and not r4_status_blocks_ability(p):
				return String(p.metadata.get("name", "")) + "'s " + String(ab)
	return fallback

## Why `pokemon` can't use `ability` right now, naming the card / effect ("" when it can).
func power_block_reason(pokemon: card_object, ability: Dictionary) -> String:
	if pokemon == null:
		return ""
	var nm: String = String(pokemon.metadata.get("name", ""))
	var an: String = String(ability.get("name", "this Power"))
	var head: String = nm + " can't use " + an
	main.note_590("Power reason: " + nm + " / " + an)
	var exempt: bool = an in ["[Bear]", "[Yield]", "[Search]", "[Tell]"]
	if pokemon.power_used_this_turn and _is_once_per_turn_power(ability):
		return nm + " has already used " + an + " this turn!"
	if not exempt and r4_status_blocks_ability(pokemon):
		var cond: String = String(pokemon.special_condition)
		if cond == "" or cond == "None":
			cond = "Poisoned" if pokemon.is_poisoned else ("Burned" if pokemon.is_burned else "affected by a Special Condition")
		return nm + " is " + cond + " and can't use " + an + "!"
	if mt_moon_blocks_power(pokemon):
		return head + " due to the Mt. Moon Stadium (Pokémon with less than 70 HP)!"
	if pokemon.power_disabled_until_end_of_next_turn:
		return head + pokemon.due_to("power_disabled_until_end_of_next_turn") + "!"
	if pokemon.has_effect("ex10_power_lock"):
		return head + pokemon.due_to("ex10_power_lock") + "!"
	if pokemon.imprison_markers > 0:
		return head + " due to an Imprison marker!"
	if pokemon.gaze_suppressed:
		return head + pokemon.due_to("gaze_suppressed") + "!"
	for ac in pokemon.attached_cards:
		if ac.uid.to_lower() == "ex10-83":
			return head + " due to Energy Root!"
	if main.goop_gas_active:
		return head + main.side_due_to("goop_gas_active") + "!"
	var is_opp: bool = pokemon.is_owner_opp(main)
	if main.shield_beam_lock_opp if is_opp else main.shield_beam_lock_player:
		return head + main.side_due_to("shield_beam_lock_opp" if is_opp else "shield_beam_lock_player") + "!"
	if is_cessation_crystal_active():
		return head + " due to Cessation Crystal!"
	if is_ex15_holon_legacy_active() and pokemon.is_delta():
		return head + " due to the Holon Legacy Stadium!"
	if battle_frontier_disables(pokemon):
		return head + " due to the Battle Frontier Stadium!"
	var lock: String = lock_cause_text(POWER_LOCK_ABILITIES)
	if lock != "":
		return head + " due to " + lock + "!"
	return head + " right now!"

func mt_moon_blocks_power(pokemon: card_object) -> bool:
	if pokemon == null:
		return false
	if not main.is_stadium_in_play(StadiumIds.MT_MOON):
		return false
	return pokemon.get_max_hp() < 70

#  • Poké-BODIES (ecard / ex / pop) keep working while the Pokémon is Asleep, Confused, Paralyzed, Burned or Poisoned —
#    every gate here switched them off on Asleep/Confused/Paralyzed (Lazy, Stench, Wise Aura, Safeguard, Intimidating
#    Fang, Rough Skin ... all stopped working on a sleeping holder).
#  • Poké-POWERS printed "can't be used if X is affected by a Special Condition" also stop on Poisoned / Burned (the
#    gate only knew Asleep/Confused/Paralyzed).
#  • Base-era "Pokémon Powers" keep the old rule (Asleep / Confused / Paralyzed).
func r4_ability_is_body_only(p: card_object) -> bool:
	var abs: Array = p.metadata.get("abilities", [])
	if abs.is_empty(): return false
	for a in abs:
		if a.get("type", "") != "Poké-Body": return false
	return true

func r4_status_blocks_ability(p: card_object) -> bool:
	if p == null: return true
	if r4_ability_is_body_only(p): return false
	if p.is_status_blocked(): return true
	if p.is_poisoned or p.is_burned:
		for a in p.metadata.get("abilities", []):
			if "affected by a special condition" in a.get("text", "").to_lower(): return true
	return false

func is_power_blocked_by_status(pokemon: card_object) -> bool:
	if pokemon == null:
		return true
	var body_only := r4_ability_is_body_only(pokemon)
	# ecard2 Dark Impact (Houndoom-15): target can't use Poké-Powers until end of its owner's next turn
	if pokemon.has_effect("ecard2_dark_impact_power_lock") and not body_only:
		return true
	if r4_status_blocks_ability(pokemon):
		return true
	# It only looked at Special Conditions, so Muk's Toxic Gas, Goop Gas Attack and Stare / Dark Wave-style
	# shutdowns left those Powers working.
	if pokemon.power_disabled_until_end_of_next_turn:
		return true
	if is_toxic_gas_active() and not pokemon.has_ability("Toxic Gas"):
		return true
	if body_only and body_lock_active(pokemon):
		return true
	return false

# Full power-blocker check: status conditions, Toxic Gas, Goop Gas, and temporary disable flag.
func _cpu_power_locked(pokemon: card_object) -> bool:
	return is_power_blocked_by_status(pokemon) or is_power_blocked(pokemon)

func is_power_blocked(pokemon: card_object, works_through_status: bool = false) -> bool:
	if pokemon == null:
		return true
	if not works_through_status and r4_status_blocks_ability(pokemon):
		return true
	var body_only := r4_ability_is_body_only(pokemon)
	if body_only and body_lock_active(pokemon):
		return true
	if is_toxic_gas_active():
		return true
	if main.goop_gas_active:
		return true
	if pokemon.power_disabled_until_end_of_next_turn:
		return true
	# EX15 Imprison (Gardevoir ex δ ex15-93): a Pokémon with any Imprison marker can't use Powers/Bodies.
	if pokemon.imprison_markers > 0:
		return true
	# EX15 Holon Legacy (ex15-74 Stadium): each Pokémon that has δ on its card (both sides) can't use any
	# Poké-Powers.
	if is_ex15_holon_legacy_active() and pokemon.is_delta() and not body_only:   # [P]
		return true
	# ECARD3 Dark Gaze (Umbreon): while Umbreon is Active on either side, Benched Pokemon
	# (both sides) can't use Poké-Powers.
	if pokemon != main.player_active_pokemon and pokemon != main.opponent_active_pokemon:
		var pa = main.player_active_pokemon
		var oa = main.opponent_active_pokemon
		if not body_only and ((pa != null and pa.has_ability("Dark Gaze") and not r4_status_blocks_ability(pa)) or (oa != null and oa.has_ability("Dark Gaze") and not r4_status_blocks_ability(oa))):   # [P]
			return true
	# EX1 Lazy (Slaking): while Slaking is a side's Active, the OPPOSING side's Pokemon (both
	# Active and Benched) can't use Poké-Powers.
	var pokemon_is_opp = pokemon.is_owner_opp(main)
	if not body_only and (main.shield_beam_lock_opp if pokemon_is_opp else main.shield_beam_lock_player):   # [P]
		return true
	var opposing_active = main.player_active_pokemon if pokemon_is_opp else main.opponent_active_pokemon
	if not body_only and opposing_active != null and opposing_active.has_ability("Lazy") and not r4_status_blocks_ability(opposing_active):   # [P]
		return true
	# EX9 Battle Frontier (ex9-75 Stadium): Colorless/Darkness/Metal Evolved Pokemon can't use Poké-Powers.
	if battle_frontier_disables(pokemon):
		return true
	# ex10 Black Cry (Umbreon ex): the affected Defender can't use Poké-Powers during the opponent's next turn.
	if pokemon.has_effect("ex10_power_lock") and not body_only:   # [P]
		return true
	# ex10 Energy Root (Pokémon Tool ex10-83): holder can't use Poké-Powers or Poké-Bodies.
	for ac in pokemon.attached_cards:
		if ac.uid.to_lower() == "ex10-83":
			return true
	# EX14 Cessation Crystal (ex14-74 Pokémon Tool): while attached to an Active Pokémon (either side),
	# no Pokémon (both players) can use Poké-Powers or Poké-Bodies.
	if is_cessation_crystal_active():
		return true
	# ex10 Overpowering Fang (Feraligatr ex): while a holder is a side's Active, each player's Pokemon
	# (excluding Pokemon-ex) can't use Poké-Powers or Poké-Bodies.
	if not main.is_ex_pokemon(pokemon):
		var pa3 = main.player_active_pokemon
		var oa3 = main.opponent_active_pokemon
		if (pa3 != null and pa3.has_ability("Overpowering Fang") and not r4_status_blocks_ability(pa3)) or (oa3 != null and oa3.has_ability("Overpowering Fang") and not r4_status_blocks_ability(oa3)):
			return true
	# ex10 Intimidating Ring (Ursaring): while a holder is a side's Active, the OPPOSING side's Basic
	# Pokemon can't use Poké-Powers.
	var st_ir = pokemon.metadata.get("subtypes", [])
	if "Basic" in st_ir:
		var poke_is_opp_ir = pokemon.is_owner_opp(main)
		var opp_active_ir = main.player_active_pokemon if poke_is_opp_ir else main.opponent_active_pokemon
		if not body_only and opp_active_ir != null and opp_active_ir.has_ability("Intimidating Ring") and not r4_status_blocks_ability(opp_active_ir):   # [P]
			return true
		# EX14 Intimidating Armor (Aggron ex ex14-89): while Aggron ex is a side's Active, the OPPOSING
		# side's Basic Pokemon can't use Poké-Powers or Poké-Bodies (attack lock handled in get_attacks_for_card).
		if opp_active_ir != null and opp_active_ir.has_ability("Intimidating Armor") and not r4_status_blocks_ability(opp_active_ir):
			return true
	# EX9 Wise Aura (Medicham ex ex9-95): while a Medicham ex with Wise Aura is a side's Active, each
	# Pokemon EXCLUDING Pokemon-ex (both sides) can't use Poké-Powers.
	if not main.is_ex_pokemon(pokemon):
		var pa2 = main.player_active_pokemon
		var oa2 = main.opponent_active_pokemon
		if not body_only and ((pa2 != null and pa2.has_ability("Wise Aura") and not r4_status_blocks_ability(pa2)) or (oa2 != null and oa2.has_ability("Wise Aura") and not r4_status_blocks_ability(oa2))):   # [P]
			return true
	# EX14 Extra Liquid (Sceptile ex δ ex14-96): each player's Pokemon-ex can't use any Poké-Powers while a
	# Sceptile ex with Extra Liquid is in play (either side).
	if main.is_ex_pokemon(pokemon) and is_ex14_extra_liquid_active() and not body_only:   # [P]
		return true
	# EX12 Stench (Muk ex12-11): while a Muk with Stench is a side's Active, EACH player's Pokemon
	# (both sides) can't use Poké-Powers.
	var pa_st = main.player_active_pokemon
	var oa_st = main.opponent_active_pokemon
	if not body_only and ((pa_st != null and pa_st.has_ability("Stench") and not r4_status_blocks_ability(pa_st)) or (oa_st != null and oa_st.has_ability("Stench") and not r4_status_blocks_ability(oa_st))):   # [P]
		return true
	# EX12 Rear Sensor (Girafarig ex12-16): while a Girafarig with Rear Sensor is in play (either side),
	# each player's ACTIVE Basic Pokemon (excluding Pokemon-ex) can't use Poké-Powers.
	if not body_only and not main.is_ex_pokemon(pokemon) and "Basic" in pokemon.metadata.get("subtypes", []) and (pokemon == pa_st or pokemon == oa_st):   # [P]
		for side_rs in [false, true]:
			for p in main.card_ops.get_all_pokemon_in_play(side_rs):
				if p.has_ability("Rear Sensor") and not r4_status_blocks_ability(p):
					return true
	# EX12 Sol Shade (Lunatone ex12-20): while a Lunatone with Sol Shade whose owner also has a Solrock
	# in play is in play, each player's Fire Pokemon (excluding Pokemon-ex) can't use Poké-Powers.
	if not body_only and not main.is_ex_pokemon(pokemon) and "Fire" in pokemon.get_effective_types():   # [P]
		for side_ss in [false, true]:
			for p in main.card_ops.get_all_pokemon_in_play(side_ss):
				if p.has_ability("Sol Shade") and not r4_status_blocks_ability(p):
					if main.card_ops.get_all_pokemon_in_play(side_ss).any(func(q): return q.metadata.get("name","") == "Solrock"):
						return true
	# EX12 Luna Shade (Solrock ex12-25): while a Solrock with Luna Shade whose owner also has a Lunatone
	# in play is in play, each player's Colorless Pokemon (excluding Pokemon-ex) can't use Poké-Powers.
	if not body_only and not main.is_ex_pokemon(pokemon) and "Colorless" in pokemon.get_effective_types():   # [P]
		for side_ls in [false, true]:
			for p in main.card_ops.get_all_pokemon_in_play(side_ls):
				if p.has_ability("Luna Shade") and not r4_status_blocks_ability(p):
					if main.card_ops.get_all_pokemon_in_play(side_ls).any(func(q): return q.metadata.get("name","") == "Lunatone"):
						return true
	# EX13 Delta Reserve (Pidgeot ex13-14): while a Pidgeot with this Body has any Holon Energy card
	# attached, each player's Pokemon that does NOT have δ on its card can't use Poké-Powers.
	if not body_only and not pokemon.is_delta():   # [P]
		for side_dr in [false, true]:
			for p in main.card_ops.get_all_pokemon_in_play(side_dr):
				if p.has_ability("Delta Reserve") and p.holon_energy_count() > 0 and not r4_status_blocks_ability(p):
					return true
	return false

# EX13 Dual Aura (Latias/Latios ex13-11/12): while a player has both a Latias-line and a Latios-line
# Pokemon in play (and one of them has the active Dual Aura Body), each player's Evolved Pokemon
# (excluding Pokemon-ex) can't use any Poké-Bodies.
func _ex13_dual_aura_active() -> bool:
	for side in [false, true]:
		var mine = main.card_ops.get_all_pokemon_in_play(side)
		var has_latias = mine.any(func(p): return "Latias" in p.metadata.get("name",""))
		var has_latios = mine.any(func(p): return "Latios" in p.metadata.get("name",""))
		if has_latias and has_latios and mine.any(func(p): return p.has_ability("Dual Aura") and not r4_status_blocks_ability(p)):
			return true
	return false

# Returns true if this Pokemon can't use its Poké-Body right now: either the shared power/body gate
# blocks it, or EX13 Dual Aura is suppressing Evolved non-ex bodies.
func is_body_blocked(pokemon: card_object) -> bool:
	if pokemon == null:
		return true
	if is_power_blocked(pokemon):
		return true
	return body_lock_active(pokemon)


# The gates run hundreds of times a turn - the debug line prints once per turn per lock.
var _note_425_seen: Dictionary = {}
func _note_425(msg: String) -> void:
	var key := "%d:%s" % [main.turn_number, msg]
	if not _note_425_seen.has(key):
		_note_425_seen[key] = true


## (is_power_blocked / is_power_blocked_by_status) for a Pokémon whose abilities are all
## Bodies - so every Body in every set obeys them, not just the ex13 ones that asked
## is_body_blocked():
##   - ecard3 Ancient Wind (Aerodactyl): "ignore all Poké-Bodies until the end of your turn".
##     The marker was set but nothing ever read it.
##   - ex13 Dual Aura (Latias / Latios): Evolved non-ex Pokémon can't use Poké-Bodies.
func body_lock_active(pokemon: card_object) -> bool:
	if pokemon == null:
		return false
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.has_effect("ecard3_ancient_wind_ignore_bodies"):
				_note_425("Ancient Wind is ignoring Poke-Bodies")
				return true
	if not main.is_basic_pokemon(pokemon) and not main.is_ex_pokemon(pokemon) and _ex13_dual_aura_active():
		_note_425("Dual Aura is stopping Evolved non-ex Poke-Bodies")
		return true
	if ex8_space_center_ignores_body(pokemon):
		return true
	return false

# Returns true if a card is a trainer card

func is_energy_burn_active(pokemon: card_object) -> bool:
	if pokemon == null:
		return false
	var name = pokemon.metadata.get("name", "")
	if name != "Charizard":
		return false
	# Check if it has the Energy Burn ability
	var abilities = pokemon.metadata.get("abilities", [])
	for ability in abilities:
		if ability.get("name", "") == "Energy Burn":
			# Blocked by status
			if is_power_blocked_by_status(pokemon):
				return false
			return true
	return false

# EX6 Energy Flame (Charizard ex ex6-105): all Energy attached to Charizard ex is Fire Energy instead
# of its usual type.
func is_ex6_energy_flame_active(pokemon: card_object) -> bool:
	if pokemon == null:
		return false
	return pokemon.has_ability("Energy Flame")

# ECARD1 Burning Energy (Charizard ecard1-6): while active for a side, all basic Energy
# attached to that side's Pokemon counts as Fire for the rest of the turn.
func is_ecard1_burning_energy_active(pokemon: card_object) -> bool:
	if pokemon == null: return false
	var is_opponent = pokemon.is_owner_opp(main)
	return main.opponent_ecard1_burning_energy_active if is_opponent else main.player_ecard1_burning_energy_active

# ECARD1 Dark Aura (Tyranitar ecard1-29/66): all Energy attached to Tyranitar counts as Darkness
func is_ecard1_dark_aura_active(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if pokemon.metadata.get("name", "") != "Tyranitar": return false
	for ability in pokemon.metadata.get("abilities", []):
		if ability.get("name", "") == "Dark Aura":
			if is_power_blocked_by_status(pokemon): return false
			return true
	return false

# EX6 Fiery Aura (Rapidash ex6-13): true if a Rapidash with Fiery Aura is a side's Active Pokemon.
func is_fiery_aura_active() -> bool:
	for active in [main.player_active_pokemon, main.opponent_active_pokemon]:
		if active != null and active.has_ability("Fiery Aura") and not is_power_blocked_by_status(active):
			return true
	return false

# EX6 Spiral (Poliwrath ex6-11): true if a Poliwrath with Spiral is Active on the side OPPOSING the
# given pokemon (so that pokemon's Confused status prevents its retreat).
func is_ex6_spiral_blocking(pokemon: card_object) -> bool:
	if pokemon == null:
		return false
	if pokemon.special_condition != "Confused":
		return false
	var pokemon_is_opp = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
	var opposing_active = main.player_active_pokemon if pokemon_is_opp else main.opponent_active_pokemon
	return opposing_active != null and opposing_active.has_ability("Spiral") and not is_power_blocked_by_status(opposing_active)

# ECARD3 Rare Metal (Steelix): all basic Energy attached to Steelix provides Metal instead
func is_ecard3_rare_metal_active(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if not pokemon.has_ability("Rare Metal"): return false
	return not is_power_blocked_by_status(pokemon)

# ECARD3 Prismatic Body (Ditto): each basic Energy attached to Ditto provides every type,
# but only 1 Energy at a time (i.e. it can pay for any single Colorless-equivalent cost slot,
# not multiple types simultaneously from the same card)
func is_ecard3_prismatic_body_active(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if not pokemon.has_ability("Prismatic Body"): return false
	return not is_power_blocked_by_status(pokemon)

# Resets power_used_this_turn for all pokemon on one side

func reset_power_used_flags(is_opponent: bool) -> void:
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if active != null:
		active.reset_power_used()
	for bp in bench:
		bp.reset_power_used()
	# Refresh Gaseous Form HP each turn in case Toxic Gas / Goop Gas state changed
	refresh_gaseous_form_hp()

# Discards PlusPower from a pokemon at end of turn


## Is this ability a POWER the player can activate right now?
##
## Lifted out of open_power_menu() so the on-board power buttons added in the UI
## overhaul apply exactly the same gates the old POWER menu did.
##
## Poke-BODIES are excluded: they are passive and there is nothing to press.
func is_power_usable(pokemon: card_object, ability: Dictionary) -> bool:
	if pokemon == null:
		return false

	var ability_type: String = ability.get("type", "")
	if ability_type != "Pokémon Power" and ability_type != "Pokemon Power" \
			and ability_type != "Poké-Power" and ability_type != "Poke-Power":
		return false

	var ability_name: String = ability.get("name", "")
	if ability_name == main.card_ops.SECRET_PLAN_FLIP:
		return pokemon.secret_plan_face_down
	if ability_name == "Discard":
		return pokemon.is_bench_token and not pokemon.is_owner_opp(main)
	if ability_name == "Discard Form":
		return pokemon.shapeshift_form_card != null and not pokemon.is_owner_opp(main)
	# Only abilities with a registered activation function are offerable —
	# passives and not-yet-implemented powers simply are not in _power_dispatch.
	_ensure_power_dispatch_ready()
	if not _power_dispatch.has(ability_name):
		return false

	if is_toxic_gas_active():
		return false
	# Moon.
	if is_power_blocked(pokemon, ability_name in ["[Bear]", "[Yield]", "[Search]", "[Tell]"]):
		return false
	if pokemon.power_disabled_until_end_of_next_turn:
		return false
	if pokemon.gaze_suppressed:
		return false
	if "Baby" in pokemon.metadata.get("subtypes", []) and is_scare_active(false):
		return false
	# Asleep, Confused, or Paralyzed".
	if ability_name not in ["[Bear]", "[Yield]", "[Search]", "[Tell]"] and is_power_blocked_by_status(pokemon):
		return false
	if mt_moon_blocks_power(pokemon):
		return false
	# Only Powers whose text says "once during your turn" / "once per turn" - Rain Dance, Energy Trans, Damage
	# Swap... never set the flag.
	if pokemon.power_used_this_turn and _is_once_per_turn_power(ability):
		return false
	return true


func _is_once_per_turn_power(ability: Dictionary) -> bool:
	var t: String = str(ability.get("text", "")).to_lower()
	return "once during your turn" in t or "once per turn" in t or "once during each of your turns" in t


## Every activatable power on one Pokemon, as { "pokemon", "ability" } entries.
func usable_powers_for(pokemon: card_object) -> Array:
	var out: Array = []
	if pokemon == null:
		return out
	for ability in pokemon.metadata.get("abilities", []):
		if is_power_usable(pokemon, ability):
			out.append({ "pokemon": pokemon, "ability": ability })
	return out


## Every POWER printed on the card, usable or not, so the board can show a
## disabled row rather than hiding the ability outright — a player needs to see
## that the Pokemon HAS a power they cannot use this turn.
func printed_powers_for(pokemon: card_object) -> Array:
	var out: Array = []
	if pokemon == null:
		return out
	_ensure_power_dispatch_ready()
	for ability in pokemon.metadata.get("abilities", []):
		var t: String = ability.get("type", "")
		if t == "Pokémon Power" or t == "Pokemon Power" or t == "Poké-Power" or t == "Poke-Power":
			if _power_dispatch.has(ability.get("name", "")):
				out.append({ "pokemon": pokemon, "ability": ability })
	out.append_array(extra_actions_for(pokemon))
	return out


func stadium_actions_for_player() -> Array:
	var out: Array = []
	if main.current_stadium_card == null:
		return out
	# GYM1-107 Celadon City Gym (Stadium): treat as an activatable power.
	if main.trainer_effects.gym1_celadon_has_target(false):
		out.append({"name": "Celadon City Gym", "type": "Stadium", "text": "Discard an Energy from one of your Erika Pokemon to cure it of all status conditions."})

	# GYM2-114 Fuchsia City Gym (Stadium): once-per-turn flip → heads shuffles a Koga pokemon into deck
	if main.trainer_effects.gym2_fuchsia_has_target(false):
		out.append({"name": "Fuchsia City Gym", "type": "Stadium", "text": "Flip a coin. Heads: shuffle 1 of your Koga Pokemon (with all attached cards) into your deck."})

	# GYM2-122 Saffron City Gym (Stadium): return 1 basic Energy from a Sabrina pokemon to hand (unlimited)
	if main.trainer_effects.gym2_saffron_has_target(false):
		out.append({"name": "Saffron City Gym", "type": "Stadium", "text": "Return 1 basic Energy from a Sabrina Pokemon to your hand."})

	# basep-41 Lucky Stadium: per-turn flip to draw a card
	if main.trainer_effects.basep_lucky_stadium_has_target(false):
		out.append({"name": "Lucky Stadium", "type": "Stadium", "text": "Flip a coin. If heads, draw 1 card."})

	# neo3-61 Healing Field: once per turn, flip — heads removes 2 damage counters from your Active
	if main.trainer_effects.neo3_healing_field_active():
		out.append({"name": "Healing Field", "type": "Stadium", "text": "Flip a coin. If heads, remove 2 damage counters from your Active Pokemon."})

	# neo4-95 Radio Tower: once per turn, look at the top 2 cards of your deck
	if main.trainer_effects.neo4_radio_tower_active():
		out.append({"name": "Radio Tower", "type": "Stadium", "text": "Look at the top 2 cards of your deck and put them back in the same order."})

	# neo4-99 Energy Stadium: once per turn, flip — heads put a basic Energy from discard to hand
	if main.trainer_effects.neo4_energy_stadium_active():
		out.append({"name": "Energy Stadium", "type": "Stadium", "text": "Flip a coin. If heads, put a basic Energy from your discard pile into your hand."})

	# neo4-100 Lucky Stadium: once per turn, flip — heads draw a card (reuses the Lucky Stadium dispatch)
	if main.trainer_effects.neo4_lucky_stadium_active():
		out.append({"name": "Lucky Stadium", "type": "Stadium", "text": "Flip a coin. If heads, draw 1 card."})

	# ecard2-118 Apricorn Forest: once per turn, if bench isn't full, flip to bench a matching-type Basic
	if main.trainer_effects.apricorn_forest_active(false):
		out.append({"name": "Apricorn Forest", "type": "Stadium", "text": "Flip a coin. If heads, reveal a basic Energy from hand and search your deck for a matching-type Basic Pokemon to bench."})

	# ecard2-138 Undersea Ruins: once per turn, flip to devolve one of your own Evolved Pokemon
	if main.trainer_effects.undersea_ruins_active(false):
		out.append({"name": "Undersea Ruins", "type": "Stadium", "text": "Flip a coin. If heads, devolve one of your Evolved Pokemon."})

	# ecard2-139 Power Plant: once per turn, discard a basic Energy to swap for one from your discard pile
	if main.trainer_effects.power_plant_active(false):
		out.append({"name": "Power Plant", "type": "Stadium", "text": "Discard a basic Energy card to put a different basic Energy from your discard pile into your hand."})

	# ecard3-119 Ancient Ruins: once per turn, if no Supporter played, reveal hand — if no Supporter shown, draw a card
	if main.trainer_effects.ancient_ruins_active(false):
		out.append({"name": "Ancient Ruins", "type": "Stadium", "text": "Reveal your hand. If there is no Supporter card there, draw a card."})

	# ecard3-137 Mystery Zone: once per turn, if you have an Evolution card in hand, search for a basic Energy then return an Evolution card to your deck
	if main.trainer_effects.mystery_zone_active(false):
		out.append({"name": "Mystery Zone", "type": "Stadium", "text": "Search your deck for a basic Energy card, then put an Evolution card from your hand into your deck."})

	# ecard3-141 Underground Lake: once per turn, put an Omanyte or Kabuto from discard onto your Bench
	if main.trainer_effects.underground_lake_active(false):
		out.append({"name": "Underground Lake", "type": "Stadium", "text": "Put an Omanyte or Kabuto from your discard pile onto your Bench."})

	if main.trainer_effects.holon_ruins_has_target(false):
		out.append({"name": "Holon Ruins", "type": "Stadium", "text": "Draw a card, then discard a card."})
	if main.trainer_effects.ex12_power_tree_has_target(false):
		out.append({"name": "Power Tree", "type": "Stadium", "text": "Put a basic Energy card from your discard pile into your hand."})
	if main.trainer_effects.ex12_strange_cave_has_target(false):
		out.append({"name": "Strange Cave", "type": "Stadium", "text": "Put an Omanyte, Kabuto, Aerodactyl, Lileep or Anorith from your hand onto your Bench."})

	return out


const STADIUM_ACTION_NAMES := {
	"gym1-107": "Celadon City Gym", "gym2-114": "Fuchsia City Gym", "gym2-122": "Saffron City Gym",
	"basep-41": "Lucky Stadium", "neo3-61": "Healing Field", "neo4-95": "Radio Tower",
	"neo4-99": "Energy Stadium", "neo4-100": "Lucky Stadium", "ecard2-118": "Apricorn Forest",
	"ecard2-138": "Undersea Ruins", "ecard2-139": "Power Plant", "ecard3-119": "Ancient Ruins",
	"ecard3-137": "Mystery Zone", "ecard3-141": "Underground Lake", "ex11-96": "Holon Ruins",
	"ex12-76": "Power Tree", "ex12-77": "Strange Cave",
}

## Empty when the Stadium has no click-to-use effect.
func stadium_action_entries_for_player() -> Array:
	var out: Array = []
	var st: card_object = main.current_stadium_card
	if st == null:
		return out
	var uid: String = st.uid.to_lower()
	if not STADIUM_ACTION_NAMES.has(uid):
		return out
	var st_name: String = str(st.metadata.get("name", STADIUM_ACTION_NAMES[uid]))
	var action_name: String = STADIUM_ACTION_NAMES[uid]
	var live: Dictionary = {}
	for ab in stadium_actions_for_player():
		if str(ab.get("name", "")) == action_name:
			live = ab
	var ability: Dictionary = live if not live.is_empty() else {"name": action_name, "type": "Stadium", "text": ""}
	var used: bool = _player_stadium_used(uid)
	var reason := ""
	if not main._player_can_act_now():
		reason = "You can't use " + st_name + " right now"
	elif used:
		reason = st_name + " effect already used this turn"
	elif live.is_empty():
		reason = _stadium_block_reason(uid, st_name)
	out.append({"ability": ability, "usable": reason == "", "used": used, "reason": reason})
	return out


func _player_stadium_used(uid: String) -> bool:
	match uid:
		"gym1-107": return main.player_celadon_used_this_turn
		"gym2-114": return main.player_fuchsia_used_this_turn
		"basep-41": return main.player_lucky_stadium_used_this_turn
		"neo3-61": return main.player_healing_field_used_this_turn
		"neo4-95", "neo4-99", "neo4-100": return main.player_neo4_stadium_used_this_turn
		"ecard2-118": return main.player_apricorn_forest_used_this_turn
		"ecard2-138": return main.player_undersea_ruins_used_this_turn
		"ecard2-139": return main.player_power_plant_used_this_turn
		"ecard3-119": return main.player_ancient_ruins_used_this_turn
		"ecard3-137": return main.player_mystery_zone_used_this_turn
		"ecard3-141": return main.player_underground_lake_used_this_turn
		"ex11-96", "ex12-76", "ex12-77": return main.player_turn_stadium_used_this_turn
	return false


## Public information only (board, discard, the player's own hand) - never the deck or Prizes.
func _stadium_block_reason(uid: String, st_name: String) -> String:
	var discard: Array = main.player_discard_pile
	match uid:
		"ex12-76":
			for c in discard:
				if c.metadata.get("supertype", "") == "Energy" and "Special" in c.metadata.get("subtypes", []):
					return "You have a Special Energy card in your discard pile"
			return "There's no basic Energy card in your discard pile"
		"ex12-77":
			if main.player_bench.size() >= main.get_max_bench_size():
				return "Your Bench is full"
			return "You have no Omanyte, Kabuto, Aerodactyl, Lileep or Anorith in your hand"
		"ex11-96":
			if not main.card_ops.get_all_pokemon_in_play(false).any(func(p): return p.is_delta()):
				return "You have no δ Pokémon in play"
			return "Your deck is empty"
		"ecard3-141":
			if main.player_bench.size() >= main.get_max_bench_size():
				return "Your Bench is full"
			return "There's no Omanyte or Kabuto in your discard pile"
		"gym1-107":
			return "None of your Erika's Pokémon can use it right now"
		"gym2-114":
			return "You have no Koga's Pokémon in play"
		"gym2-122":
			return "None of your Sabrina's Pokémon has a basic Energy attached"
	return "Nothing can use " + st_name + " right now"


## Shown as rows on the Pokemon itself (printed_powers_for), like a Power.
func extra_actions_for(pokemon: card_object) -> Array:
	var out: Array = []
	if pokemon == null or pokemon.is_owner_opp(main):
		return out
	if pokemon.is_bench_token:
		out.append({"pokemon": pokemon, "ability": {"name": "Discard", "type": "Pokémon Power", "text": "Discard this card from play."}})
	if pokemon.shapeshift_form_card != null:
		out.append({"pokemon": pokemon, "ability": {"name": "Discard Form", "type": "Pokémon Power", "text": "Discard the Evolution card attached as a Shapeshift form."}})
	return out


func open_power_menu() -> void:
	if main._rec() != null and not main.opponents_turn_active:
		main._rec().decision("power_menu", {})
	if main.opponents_turn_active:
		return
	
	# Scan for available powers
	var available_powers = []
	var all_pokemon = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	
	# Check if Toxic Gas is active (blocks all non-Toxic-Gas powers)
	var toxic_gas_active = is_toxic_gas_active()
	
	for pokemon in all_pokemon:
		var abilities = pokemon.metadata.get("abilities", [])
		for ability in abilities:
			var ability_type = ability.get("type", "")
			if ability_type != "Pokémon Power" and ability_type != "Pokemon Power" and ability_type != "Poké-Power" and ability_type != "Poke-Power":
				continue
			var ability_name = ability.get("name", "")
			# Only offer abilities that have a registered activation function — passives (and
			# not-yet-implemented powers) simply aren't in _power_dispatch, so they never
			# appear here.
			_ensure_power_dispatch_ready()
			if not _power_dispatch.has(ability_name):
				continue
			if ability_name == main.card_ops.SECRET_PLAN_FLIP:
				if pokemon.secret_plan_face_down:
					available_powers.append({"pokemon": pokemon, "ability": ability})
				continue
			# Toxic Gas blocks all other powers
			if toxic_gas_active:
				continue
			# Dark Arbok Stare: power disabled temporarily
			if pokemon.power_disabled_until_end_of_next_turn:
				continue
			# NEO2 Gaze (Igglybuff): suppress this pokemon's power for the turn
			if pokemon.gaze_suppressed:
				continue
			# SCARE (neo4-5 Dark Feraligatr): opponent's active Feraligatr blocks Baby Pokémon powers
			if "Baby" in pokemon.metadata.get("subtypes", []) and is_scare_active(false):
				continue
			# Check if usable
			if is_power_blocked_by_status(pokemon):
				continue
			# EX6 Mt.
			if mt_moon_blocks_power(pokemon):
				continue
			available_powers.append({"pokemon": pokemon, "ability": ability})
	
	if available_powers.size() == 0:
		# Also check for bench tokens with voluntary discard (their ability is in rules text, not abilities field)
		for bp in main.player_bench:
			if bp.is_bench_token:
				available_powers.append({"pokemon": bp, "ability": {"name": "Discard", "type": "Pokémon Power", "text": "Discard this card from your bench."}})
		# Check active pokemon too
		if main.player_active_pokemon != null and main.player_active_pokemon.is_bench_token:
			available_powers.append({"pokemon": main.player_active_pokemon, "ability": {"name": "Discard", "type": "Pokémon Power", "text": "Discard this card."}})
	else:
		# Add bench token discards if they weren't already found via abilities
		for bp in main.player_bench:
			if bp.is_bench_token:
				var already_added = false
				for p in available_powers:
					if p["pokemon"] == bp:
						already_added = true
						break
				if not already_added:
					available_powers.append({"pokemon": bp, "ability": {"name": "Discard", "type": "Pokémon Power", "text": "Discard this card from your bench."}})
		# Check active too
		if main.player_active_pokemon != null and main.player_active_pokemon.is_bench_token:
			var already_added = false
			for p in available_powers:
				if p["pokemon"] == main.player_active_pokemon:
					already_added = true
					break
			if not already_added:
				available_powers.append({"pokemon": main.player_active_pokemon, "ability": {"name": "Discard", "type": "Pokémon Power", "text": "Discard this card."}})
	
	for st_ability in stadium_actions_for_player():
		available_powers.append({"pokemon": null, "ability": st_ability})

	# Brock's Ninetales Shapeshift discard option — only when a form is attached
	for p_check in all_pokemon:
		if p_check.shapeshift_form_card != null:
			available_powers.append({"pokemon": p_check, "ability": {"name": "Discard Form", "type": "Pokémon Power", "text": "Discard the Evolution card attached as a Shapeshift form."}})

	if available_powers.size() == 0:
		await main.show_message("No Pokemon Powers available!")
		return

	var labels: Array = []
	for power_info in available_powers:
		var pk = power_info["pokemon"]
		var ab = power_info["ability"]
		labels.append(("Stadium · " if pk == null else String(pk.metadata.get("name", "")) + " · ") + String(ab.get("name", "")))
	labels.append("Cancel")
	var pick: int = await main.pick_option("USE WHICH POWER?", labels, labels.size() - 1)
	if main._should_bail() or pick < 0 or pick >= available_powers.size():
		return
	await activate_power(available_powers[pick]["pokemon"], available_powers[pick]["ability"])

# Activates a specific Pokemon Power

func activate_power(pokemon: card_object, ability: Dictionary) -> void:
	# A power pressed inside the bench view / viewer: the look-only screen closes first, so the
	# power's own picker (Evolutionary Light's deck search...) is a real selection screen and the
	# shake plays on the board card, not on a view copy that is about to be torn down.
	if not main.opponents_turn_active and (main.bench_view_active or main.pokemon_preview_active):
		main.hide_selection_mode_display_main()
	main.hide_attack_buttons()
	_ensure_power_dispatch_ready()
	# EX6 Mt.
	if mt_moon_blocks_power(pokemon):
		if not main.opponents_turn_active:
			await main.show_message(power_block_reason(pokemon, ability).to_upper())
		return
	var ability_name = ability.get("name", "")
	# Rules actions exempt.
	if pokemon != null and ability_name not in [main.card_ops.SECRET_PLAN_FLIP, "Discard", "Discard Form"] 			and str(ability.get("type", "")) in ["Pokémon Power", "Pokemon Power", "Poké-Power", "Poke-Power"] 			and is_power_blocked(pokemon, ability_name in ["[Bear]", "[Yield]", "[Search]", "[Tell]"]):
		if not main.opponents_turn_active:
			await main.show_message(power_block_reason(pokemon, ability).to_upper())
		return
	if GameState.autotest != null: GameState.autotest.note("power", pokemon.uid if pokemon != null else "stadium", ability_name, main.opponents_turn_active)
	card_object.set_source((String(pokemon.metadata.get("name", "")) + "'s " if pokemon != null else "") + String(ability_name),
		pokemon.get_instance_id() if pokemon != null else -1)
	if pokemon != null and main.card_fx != null and not main.opponents_turn_active: main.card_fx.power_used(pokemon)
	if _power_dispatch.has(ability_name):
		neo3_power_resolving = true
		# Otherwise it plays as before (animation + sound).
		var pw_done := [false]
		var pw_run := func() -> void:
			await _power_dispatch[ability_name].call(pokemon)
			pw_done[0] = true
		pw_run.call()   # runs up to its first wait, this frame
		if pokemon != null and main.attack_vfx != null and not main.opponents_turn_active:
			if _selection_screen_open():
				pass
			else:
				main.attack_vfx.play_power(pokemon)
		while not pw_done[0]:
			await main.get_tree().process_frame
			if main._should_bail():
				neo3_power_resolving = false
				return
		neo3_power_resolving = false
		# EX14 Dark Eyes (Shiftry ex ex14-97): after the opponent's Pokemon uses a Poké-Power, the opposing
		# Shiftry ex puts 2 damage counters on it.
		await check_ex14_dark_eyes(pokemon)
		if not main.opponents_turn_active and not main._should_bail():
			if pokemon != null and pokemon.power_used_this_turn and _is_once_per_turn_power(ability):
				pass
			main.display_pokemon(false)
			main._refresh_action_panels()
		return
	await main.show_message("Power not implemented: " + ability_name)

# Damage Swap (Alakazam): Move 1 damage counter between your pokemon

func power_damage_swap(alakazam: card_object) -> void:
	var all_pokemon = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	
	await main.show_message("DAMAGE SWAP: Move damage counters between your Pokemon")
	if main._should_bail(): return
	
	var keep_swapping = true
	while keep_swapping:
		# Select source (pokemon with damage)
		var sources = []
		for p in all_pokemon:
			if p.get_damage_counters() > 0:
				sources.append(p)
		if sources.size() == 0:
			await main.show_message("No Pokemon with damage!")
			if main._should_bail(): return
			break
		
		var source = await main.card_ops.prompt_select_card(sources, "DAMAGE SWAP - SOURCE", "Select a Pokemon to take damage FROM (or cancel to stop)", "SELECT", true)
		if main._should_bail(): return

		if source == null:
			break

		# Select destination (pokemon that can take 1 more without KO)
		var destinations = []
		for p in all_pokemon:
			if p == source: continue
			if p.current_hp > 10:
				destinations.append(p)

		if destinations.size() == 0:
			await main.show_message("No Pokemon can receive the damage counter!")
			if main._should_bail(): return
			break

		var dest = await main.card_ops.prompt_select_card(destinations, "DAMAGE SWAP - DESTINATION", "Select a Pokemon to move damage TO", "MOVE", true)
		if main._should_bail(): return

		if dest == null:
			break
		
		# Move 1 damage counter
		source.current_hp = mini(source.get_max_hp(), source.current_hp + 10)   # never above max
		dest.current_hp -= 10
		main.display_hp_circles_above_align(main.player_active_pokemon, false)
		main.display_pokemon(false)
		await main.show_message("Moved 1 damage counter from " + source.metadata.get("name", "") + " to " + dest.metadata.get("name", "") + "!")
		if main._should_bail(): return

# Mirrors the standard CPU energy-attach flow so every attach is visible: announce → fly the Energy
# to the ACTUAL target Pokémon → refresh the WHOLE board (display_pokemon, not just the active's
# energies, so bench attachments show) → particle effect → yield a frame so each attach renders
# before the next message pops up.
func _cpu_rain_dance_attach(target: card_object, energy: card_object) -> void:
	await main.show_message("RAIN DANCE: OPPONENT ATTACHED WATER ENERGY TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	var rd_from: Dictionary = main.hand_card_rect(energy, true)   # FLIGHTS: from its slot in the fan
	main.opponent_hand.erase(energy)
	target.attached_energies.append(energy)
	main.refresh_hand_display(true)
	var energy_target_node = main.opponent_energy_container if target == main.opponent_active_pokemon else main.opponent_bench_container
	var energy_texture = main.get_card_texture(energy)
	var rd_land: Dictionary = {}
	if target == main.opponent_active_pokemon:
		rd_land = main.measure_and_hide_new_active_energy_slot(true)
	else:
		rd_land = main.get_pokemon_screen_location(target)
	await main.animate_card_a_to_b(main.opponent_hand_container, energy_target_node, 0.2, energy_texture,
		rd_from.get("size", main.card_scales[12]), rd_land.get("size", Vector2.ZERO),
		rd_land.get("position", main._ANIM_POS_SENTINEL), true, rd_from.get("position", main._ANIM_POS_SENTINEL))
	if main._should_bail(): return
	main.display_pokemon(true)
	main.display_active_pokemon_energies(true)
	await main.play_energy_attached_effect(target, energy)
	if main._should_bail(): return
	await main.get_tree().process_frame

# Rain Dance (Blastoise): Attach Water Energy from hand to Water Pokemon

func power_rain_dance(blastoise: card_object) -> void:
	await main.show_message("RAIN DANCE: Attach Water Energy to Water Pokemon!")
	if main._should_bail(): return
	
	var keep_going = true
	while keep_going:
		# Find Water Energy in hand
		var water_energies = []
		for card in main.player_hand:
			if card.metadata.get("supertype", "").to_lower() == "energy":
				if "Water" in card.metadata.get("name", ""):
					water_energies.append(card)
		
		if water_energies.size() == 0:
			await main.show_message("No Water Energy in hand!")
			if main._should_bail(): return
			break
		
		# Find Water Pokemon
		var water_pokemon = []
		if main.player_active_pokemon != null and "Water" in main.player_active_pokemon.get_effective_types() and not main.player_active_pokemon.has_effect("ex5_energy_lock"):
			water_pokemon.append(main.player_active_pokemon)
		for bp in main.player_bench:
			if "Water" in bp.get_effective_types() and not bp.has_effect("ex5_energy_lock"):
				water_pokemon.append(bp)
		
		if water_pokemon.size() == 0:
			await main.show_message("No Water Pokemon in play!")
			if main._should_bail(): return
			break
		
		# Select target
		var target = await main.card_ops.prompt_select_card(water_pokemon, "RAIN DANCE", "Select a Water Pokemon to attach energy to (cancel to stop)", "ATTACH", true)
		if main._should_bail(): return
		
		if target == null:
			break
		
		# Attach the first water energy
		var energy = water_energies[0]
		var _atr_1050: Dictionary = main.card_ops.capture_rect_any(energy)
		main.player_hand.erase(energy)
		target.attached_energies.append(energy)
		await main.card_ops.fly_attach(energy, "hand", _atr_1050)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.refresh_hand_display(false)
		main.display_active_pokemon_energies(false)
		await main.show_message("Attached Water Energy to " + target.metadata.get("name", "") + "!")
		if main._should_bail(): return

# Energy Trans (Venusaur): Move Grass Energy between your Pokemon

func power_energy_trans(venusaur: card_object) -> void:
	await main.show_message("ENERGY TRANS: Move Grass Energy between your Pokemon!")
	if main._should_bail(): return
	
	var keep_going = true
	while keep_going:
		# Find pokemon with Grass Energy attached
		var all_pokemon = []
		if main.player_active_pokemon != null: all_pokemon.append(main.player_active_pokemon)
		all_pokemon.append_array(main.player_bench)
		
		var sources = []
		for p in all_pokemon:
			for e in p.attached_energies:
				if _is_basic_energy_of(e, "Grass"):
					if p not in sources:
						sources.append(p)
		
		if sources.size() == 0:
			await main.show_message("No Pokemon with Grass Energy!")
			if main._should_bail(): return
			break
		
		var source = await main.card_ops.prompt_select_card(sources, "ENERGY TRANS - SOURCE", "Select Pokemon to take Grass Energy from (cancel to stop)", "SELECT", true)
		if main._should_bail(): return

		if source == null:
			break

		# Find the grass energy to move
		var grass_energy: card_object = null
		for e in source.attached_energies:
			if _is_basic_energy_of(e, "Grass"):
				grass_energy = e
				break
		if grass_energy == null:
			break

		# Select destination
		var destinations = all_pokemon.filter(func(p): return p != source)
		if destinations.size() == 0:
			break

		var dest = await main.card_ops.prompt_select_card(destinations, "ENERGY TRANS - DESTINATION", "Select Pokemon to move Grass Energy to", "MOVE", true)
		if main._should_bail(): return

		if dest == null:
			break
		
		var _emr_1113: Dictionary = main.card_ops.capture_rect(grass_energy, "attached", false)
		source.attached_energies.erase(grass_energy)
		dest.attached_energies.append(grass_energy)
		await main.card_ops.fly_attach(grass_energy, "attached", _emr_1113)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_pokemon(false)
		main.display_active_pokemon_energies(false)
		await main.show_message("Moved Grass Energy from " + source.metadata.get("name", "") + " to " + dest.metadata.get("name", "") + "!")
		if main._should_bail(): return

# Buzzap (Electrode): KO Electrode, attach as energy to another pokemon

func power_buzzap(electrode: card_object) -> void:
	# Cannot use if Electrode is the last pokemon
	var total_pokemon = (1 if main.player_active_pokemon != null else 0) + main.player_bench.size()
	if total_pokemon <= 1:
		await main.show_message("Cannot use Buzzap - Electrode is your last Pokemon!")
		if main._should_bail(): return
		return
	
	await main.show_message("BUZZAP: Electrode will be Knocked Out and become Energy!")
	if main._should_bail(): return
	
	var energy_types: Array = main.available_energy_types(true)
	var chosen_type: String = await main.pick_energy_type(energy_types, "Buzzap - choose an Energy type",
		"The type of Energy Electrode will become", true)
	if main._should_bail(): return

	# Temp type_options are RefCounted and will be freed automatically when out of scope
	
	if chosen_type == "":
		return
	
	# Select target pokemon
	var targets = main.player_bench.duplicate()
	if main.player_active_pokemon != null and main.player_active_pokemon != electrode:
		targets.append(main.player_active_pokemon)
	targets.erase(electrode)
	
	if targets.size() == 0:
		return
	
	var target = await main.card_ops.prompt_select_card(targets, "BUZZAP - ATTACH TO", "Select a Pokemon to attach Electrode-Energy to", "ATTACH", false)
	if main._should_bail(): return
	
	if target == null:
		return
	
	await buzzap_knock_out_and_attach(electrode, target, chosen_type, false)


##   1. "ELECTRODE WAS KNOCKED OUT!" - only its attached cards go to the discard pile; Electrode itself
##      stays where it is (check_and_handle_knockout sees the "buzzap_type" meta);
##   2. the opponent takes the Prize (normal knockout flow);
##   3. "ELECTRODE BECAME X ENERGY!" and the card flies from its slot to the target's Energy stack;
##   4. if it was the Active, the owner then promotes a new Active.
func buzzap_knock_out_and_attach(electrode: card_object, target: card_object, energy_type: String, is_opp: bool) -> void:
	electrode.set_meta("buzzap_type", energy_type)
	electrode.current_hp = 0
	main.display_hp_circles_above_align(electrode, is_opp)
	await main.check_all_knockouts()
	if electrode.has_meta("buzzap_type"):
		electrode.remove_meta("buzzap_type")
	if main._should_bail(): return
	var active_now = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	var bench: Array = main.opponent_bench if is_opp else main.player_bench
	if electrode != active_now and not electrode in bench:
		return   # left play some other way while the knockout resolved
	await main.show_message(electrode.metadata.get("name", "").to_upper() + " BECAME " + energy_type.to_upper() + " ENERGY!")
	if main._should_bail(): return
	var from_rect: Dictionary = main._card_rect_now(electrode)
	var tex: Texture2D = main.get_card_texture(electrode)
	var was_active: bool = electrode == active_now
	if was_active:
		main.set_active_slot_visible(is_opp, false)
		if is_opp:
			main.opponent_active_pokemon = null
		else:
			main.player_active_pokemon = null
	else:
		bench.erase(electrode)
	main.display_pokemon(is_opp)
	var to_node: Control = main.find_card_ui_for_object(target)
	if to_node == null:
		to_node = main.opponent_active_container if is_opp else main.player_active_container
	var target_is_active: bool = target == (main.opponent_active_pokemon if is_opp else main.player_active_pokemon)
	var to_size: Vector2 = main.ACTIVE_CARD if target_is_active else main.BENCH_CARD
	await main.animate_card_a_to_b(to_node, to_node, BUZZAP_FLIGHT, tex,
		from_rect.get("size", main.BENCH_CARD), to_size, main._ANIM_POS_SENTINEL, true,
		from_rect.get("position", main._ANIM_POS_SENTINEL))
	if main._should_bail(): return
	_buzzap_attach_electrode(electrode, target, energy_type, is_opp)
	if was_active:
		await main.handle_post_knockout(is_opp)
	main.cpu_ai.invalidate_cpu_evaluation()

const BUZZAP_FLIGHT := 0.4


func _buzzap_attach_electrode(electrode: card_object, target: card_object, energy_type: String, is_opp: bool) -> void:
	var discard: Array = main.opponent_discard_pile if is_opp else main.player_discard_pile
	discard.erase(electrode)
	electrode.current_location = "attached"
	electrode.current_hp = electrode.get_max_hp()
	electrode.is_electrode_energy = true
	electrode.electrode_energy_type = energy_type
	target.attached_energies.append(electrode)
	main.card_ops.fly_attach(electrode, "discard", {})
	main.play_energy_attach_sfx()
	main.update_discard_pile_display(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)

# Discard bench token (Clefairy Doll voluntary discard)

func power_bench_token_discard(token: card_object) -> void:
	var was_active = (token == main.player_active_pokemon)
	main.card_ops.fly_pokemon_leaving(token, "discard", false)
	
	if was_active:
		# Remove from active slot
		main.player_active_pokemon = null
	else:
		main.player_bench.erase(token)
	
	main.send_card_to_discard(token, false)
	main.display_pokemon(false)
	main.display_active_pokemon_energies(false)
	await main.show_message(token.metadata.get("name", "") + " was voluntarily discarded!")
	if main._should_bail(): return
	
	# If it was active, force a bench replacement (no prize awarded)
	if was_active:
		if main.player_bench.size() == 0:
			await main.show_message("No Pokemon remaining!")
			if main._should_bail(): return
			main.game_end_logic(true)  # true = player loses
			return
		main.knockout_bench_selection_active = true
		main.show_enlarged_array_selection_mode(main.player_bench)
		main.cancel_button.visible = false
		main.header_label.text = "Choose new active Pokémon"
		main.hint_label.text = "Your active was discarded - select a replacement"
		main.action_button.text = "Set active"
		main.action_button.disabled = true
		main.action_button.theme = main.theme_disabled
		await main.knockout_replacement_chosen
		if main._should_bail(): return
		main.display_active_pokemon_energies(false)


############################################### Section K: JUNGLE SET POWERS ###############################################################


# Venomoth's Shift can only copy the type of ANOTHER Pokémon in play, so the CPU picks from this
# set.
func _collect_types_in_play() -> Array:
	var types: Array = []
	var all_pokemon: Array = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	if main.opponent_active_pokemon != null:
		all_pokemon.append(main.opponent_active_pokemon)
	all_pokemon.append_array(main.opponent_bench)
	for p in all_pokemon:
		for t in p.metadata.get("types", []):
			if t != "Colorless" and t not in types:
				types.append(t)
	return types

# "does 10 more damage for each Fire Pokémon in play")?
func _shift_type_count_synergy_in_play() -> bool:
	var cpu_pokemon: Array = []
	if main.opponent_active_pokemon != null:
		cpu_pokemon.append(main.opponent_active_pokemon)
	cpu_pokemon.append_array(main.opponent_bench)
	for p in cpu_pokemon:
		var texts: Array = []
		for atk in p.metadata.get("attacks", []):
			texts.append(atk.get("text", ""))
		for ab in p.metadata.get("abilities", []):
			texts.append(ab.get("text", ""))
		for t in texts:
			var low = str(t).to_lower()
			if "for each" in low and "type" in low and ("in play" in low or "bench" in low):
				return true
	return false

# Shift (Venomoth): Change Venomoth's type to match another Pokemon in play
func power_shift(venomoth: card_object) -> void:
	if is_power_blocked_by_status(venomoth):
		await main.show_message("SHIFT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	
	if venomoth.power_used_this_turn:
		await main.show_message("SHIFT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	# Find all unique types from pokemon in play (excluding Colorless)
	var all_pokemon = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	if main.opponent_active_pokemon != null:
		all_pokemon.append(main.opponent_active_pokemon)
	all_pokemon.append_array(main.opponent_bench)
	
	var available_types: Array = []
	for p in all_pokemon:
		if p == venomoth: continue
		for ptype in p.get_effective_types():
			if ptype != "Colorless" and ptype not in available_types:
				available_types.append(ptype)
	
	if available_types.size() == 0:
		await main.show_message("NO TYPES AVAILABLE TO SHIFT TO!")
		if main._should_bail(): return
		return
	
	var chosen_type: String = await main.pick_energy_type(available_types, "Shift: choose a new type",
		"The type Venomoth will become", true)
	if main._should_bail(): return
	if chosen_type == "":
		return

	venomoth.temporary_type = chosen_type
	venomoth.power_used_this_turn = true
	await main.show_message("VENOMOTH SHIFTED TO " + chosen_type.to_upper() + " TYPE!")
	if main._should_bail(): return

# Heal (Vileplume): Flip coin, heads = remove 1 damage counter from 1 of your Pokemon
func power_heal_vileplume(vileplume: card_object) -> void:
	if is_power_blocked_by_status(vileplume):
		await main.show_message("HEAL IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	
	if vileplume.power_used_this_turn:
		await main.show_message("HEAL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	vileplume.power_used_this_turn = true
	
	await main.show_message("HEAL: FLIPPING COIN...")
	if main._should_bail(): return
	# Activated only via the player's power menu — player flips.
	var coin = await main.flip_coin(false, false)
	
	if not coin:
		await main.show_message("TAILS! HEAL FAILED!")
		if main._should_bail(): return
		return
	
	# Find pokemon with damage
	var damaged = []
	if main.player_active_pokemon != null and main.player_active_pokemon.current_hp < main.player_active_pokemon.get_max_hp():
		damaged.append(main.player_active_pokemon)
	for bp in main.player_bench:
		if bp.current_hp < bp.get_max_hp():
			damaged.append(bp)
	
	if damaged.size() == 0:
		await main.show_message("NO POKEMON WITH DAMAGE!")
		if main._should_bail(): return
		return
	
	var target = await main.card_ops.prompt_select_card(damaged, "HEAL: CHOOSE POKEMON", "Select a Pokemon to remove 1 damage counter from", "HEAL", false)
	if main._should_bail(): return
	
	if target != null:
		# MATCH EFFECTS: no_healing / healing_multiplier gate
		var rule_heal = main.match_effects.modify_heal_amount(10, main.match_effects.is_card_on_opponent_side(target))
		if rule_heal <= 0:
			await main.show_message("SPECIAL MATCH RULE: HEALING IS BLOCKED!")
			if main._should_bail(): return
			return
		target.current_hp = min(target.get_max_hp(), target.current_hp + rule_heal)
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
		main.display_hp_circles_above_align(target, false)
		await main.show_message("HEALED " + str(rule_heal) + " HP FROM " + target.metadata.get("name", "").to_upper() + "!")
		if main._should_bail(): return

# Peek (Mankey): Look at top card of either deck, random card from opponent hand, or a prize card
func power_peek(mankey: card_object) -> void:
	if is_power_blocked_by_status(mankey):
		await main.show_message("PEEK IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	
	if mankey.power_used_this_turn:
		await main.show_message("PEEK ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	mankey.power_used_this_turn = true
	
	var options = ["Top of your deck", "Top of opponent's deck", "Random card from opponent's hand", "One of your Prizes", "One of opponent's Prizes"]
	var selected: int = await main.pick_option("PEEK: WHAT WILL YOU LOOK AT?", options)
	if main._should_bail(): return
	
	var peeked_card: card_object = null
	var peek_source = ""
	
	match selected:
		0: # Top of your deck
			if main.player_deck.size() > 0:
				peeked_card = main.player_deck[0]
				peek_source = "TOP OF YOUR DECK"
		1: # Top of opponent's deck
			if main.opponent_deck.size() > 0:
				peeked_card = main.opponent_deck[0]
				peek_source = "TOP OF OPPONENT\'S DECK"
		2: # Random from opponent's hand
			if main.opponent_hand.size() > 0:
				var rand_idx = randi() % main.opponent_hand.size()
				peeked_card = main.opponent_hand[rand_idx]
				peek_source = "OPPONENT\'S HAND"
		3:
			if main.player_prize_cards.size() > 0:
				var idx3 = await _choose_prize_slot(main.player_prize_cards.size(), "PEEK: WHICH OF YOUR PRIZES?")
				if main._should_bail(): return
				peeked_card = main.player_prize_cards[idx3]
				peek_source = "YOUR PRIZE #" + str(idx3 + 1)
		4: # One of opponent's prizes
			if main.opponent_prize_cards.size() > 0:
				var idx4 = await _choose_prize_slot(main.opponent_prize_cards.size(), "PEEK: WHICH OF THE OPPONENT'S PRIZES?")
				if main._should_bail(): return
				peeked_card = main.opponent_prize_cards[idx4]
				peek_source = "OPPONENT\'S PRIZE #" + str(idx4 + 1)
	
	if peeked_card != null:
		# The hand-built one never set a selection mode, so its OK button fell through to "play this card from your
		# hand", refused, and the screen could never close (autotester soft-lock).
		await main.card_ops.show_cards([peeked_card], "PEEK: " + peek_source, peeked_card.metadata.get("name", "Unknown"))
		if main._should_bail(): return
	else:
		await main.show_message("NOTHING TO PEEK AT!")
		if main._should_bail(): return

######################################################################################################################################################
############################################## BASE3 (FOSSIL) POWERS AND BODIES ######################################################################
######################################################################################################################################################

# STEP IN (Dragonite): Switch from bench to active.
func power_step_in(dragonite: card_object) -> void:
	if dragonite.power_used_this_turn:
		await main.show_message("STEP IN ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	if dragonite.current_location != "bench":
		await main.show_message("DRAGONITE MUST BE ON THE BENCH!")
		if main._should_bail(): return
		return
	
	if dragonite not in main.player_bench:
		await main.show_message("DRAGONITE MUST BE ON YOUR BENCH!")
		if main._should_bail(): return
		return
	
	dragonite.power_used_this_turn = true
	
	var old_active = main.player_active_pokemon
	
	await main.show_message("STEP IN: DRAGONITE SWITCHES IN!")
	if main._should_bail(): return

	await main.animate_retreat(old_active, dragonite, [], false, true)
	if main._should_bail(): return

# CURSE (Gengar): Move 1 damage counter from one opponent pokemon to another.
## The caller handles any Knock Out.
const CURSE_LABEL_GAP := 0.35
func move_damage_counter_animated(source: card_object, dest: card_object) -> void:
	var src_opp: bool = source.is_owner_opp(main)
	var dst_opp: bool = dest.is_owner_opp(main)
	source.current_hp = min(source.get_max_hp(), source.current_hp + 10)
	main.float_label_over(source, "+10", Color(0.35, 1.0, 0.45), src_opp)
	main.refresh_pokemon_hp_display(source, src_opp)
	await get_tree().create_timer(GameState.match_time(CURSE_LABEL_GAP)).timeout
	if main._should_bail(): return
	dest.current_hp = max(0, dest.current_hp - 10)
	main.float_label_over(dest, "-10", Color.RED, dst_opp)
	main.refresh_pokemon_hp_display(dest, dst_opp)
	await get_tree().create_timer(GameState.match_time(CURSE_LABEL_GAP)).timeout

func power_curse(gengar: card_object) -> void:
	if gengar.power_used_this_turn:
		await main.show_message("CURSE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	# Get all opponent's pokemon with damage
	var opponent_pokemon: Array = []
	if main.opponent_active_pokemon != null:
		opponent_pokemon.append(main.opponent_active_pokemon)
	opponent_pokemon.append_array(main.opponent_bench)
	
	var sources: Array = []
	for p in opponent_pokemon:
		if p.get_damage_counters() > 0:
			sources.append(p)
	
	if sources.size() == 0:
		await main.show_message("NO OPPONENT POKEMON HAVE DAMAGE!")
		if main._should_bail(): return
		return
	
	if opponent_pokemon.size() < 2:
		await main.show_message("OPPONENT NEEDS 2+ POKEMON FOR CURSE!")
		if main._should_bail(): return
		return
	
	# Select source (take damage FROM)
	var source = await main.card_ops.prompt_select_card(sources, "CURSE: SELECT SOURCE", "Remove 1 damage counter from this Pokemon", "SELECT", true)
	if main._should_bail(): return

	if source == null:
		return

	# Select destination (move damage TO) — can KO
	var destinations: Array = []
	for p in opponent_pokemon:
		if p != source:
			destinations.append(p)

	if destinations.size() == 0:
		return

	var dest = await main.card_ops.prompt_select_card(destinations, "CURSE: SELECT TARGET", "Move the damage counter TO this Pokemon (can KO)", "CURSE", true)
	if main._should_bail(): return

	if dest == null:
		return
	
	gengar.power_used_this_turn = true
	await move_damage_counter_animated(source, dest)
	if main._should_bail(): return
	await main.show_message("CURSE: MOVED A DAMAGE COUNTER FROM " + source.metadata.get("name", "").to_upper() + " TO " + dest.metadata.get("name", "").to_upper() + "!")
	if main._should_bail(): return
	
	# Check if the curse KO'd the target
	if dest.current_hp <= 0:
		await main.check_all_knockouts()
		if main._should_bail(): return

# STRANGE BEHAVIOR (Slowbro): Move damage TO Slowbro from your other pokemon, as often as you like
func power_strange_behavior(slowbro: card_object) -> void:
	if is_power_blocked_by_status(slowbro):
		await main.show_message("STRANGE BEHAVIOR BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	
	await main.show_message("STRANGE BEHAVIOR: MOVE DAMAGE TO SLOWBRO")
	if main._should_bail(): return
	
	var keep_moving = true
	while keep_moving:
		# Find player pokemon with damage (excluding Slowbro)
		var all_pokemon: Array = []
		if main.player_active_pokemon != null:
			all_pokemon.append(main.player_active_pokemon)
		all_pokemon.append_array(main.player_bench)
		
		var sources: Array = []
		for p in all_pokemon:
			if p == slowbro:
				continue
			if p.get_damage_counters() > 0:
				sources.append(p)
		
		if sources.size() == 0:
			await main.show_message("NO OTHER POKEMON HAVE DAMAGE!")
			if main._should_bail(): return
			break
		
		# Check if Slowbro would be KO'd
		if slowbro.current_hp <= 10:
			await main.show_message("SLOWBRO CAN'T TAKE MORE DAMAGE WITHOUT BEING KO'D!")
			if main._should_bail(): return
			break
		
		var source = await main.card_ops.prompt_select_card(sources, "STRANGE BEHAVIOR", "Move 1 damage counter TO Slowbro from this Pokemon (cancel to stop)", "MOVE DAMAGE", true)
		if main._should_bail(): return

		if source == null:
			break
		
		source.current_hp = min(source.get_max_hp(), source.current_hp + 10)
		slowbro.current_hp = max(0, slowbro.current_hp - 10)
		
		var source_is_opp = (source == main.opponent_active_pokemon or source in main.opponent_bench)
		main.display_hp_circles_above_align(source, source_is_opp)
		var slowbro_is_opp = (slowbro == main.opponent_active_pokemon or slowbro in main.opponent_bench)
		main.display_hp_circles_above_align(slowbro, slowbro_is_opp)
		

# COWARDICE (Tentacool): Return Tentacool to hand.
func power_cowardice(tentacool: card_object) -> void:
	if is_power_blocked_by_status(tentacool):
		await main.show_message("COWARDICE BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	
	if tentacool.placed_on_field_this_turn:
		await main.show_message("CAN'T USE COWARDICE ON THE TURN TENTACOOL WAS PLAYED!")
		if main._should_bail(): return
		return
	
	# Tentacool must be on bench or active
	var is_active = (tentacool == main.player_active_pokemon)
	
	if is_active and main.player_bench.size() == 0:
		await main.show_message("CAN'T RETURN ACTIVE WITH EMPTY BENCH!")
		if main._should_bail(): return
		return
	
	# Discard all attached cards
	var discard = main.player_discard_pile
	for e in tentacool.attached_energies:
		e.current_location = "discard"
		discard.append(e)
		await main.card_ops.fly_card(e, "attached", "discard", false, -1, {})
	tentacool.attached_energies.clear()
	for pre in tentacool.attached_pre_evolutions:
		pre.current_location = "discard"
		discard.append(pre)
		await main.card_ops.fly_card(pre, "attached", "discard", false, -1, {})
	main.card_ops.release_special_forms(tentacool, false, "discard")
	tentacool.attached_pre_evolutions.clear()
	for ac in tentacool.attached_cards:
		ac.current_location = "discard"
		discard.append(ac)
		await main.card_ops.fly_card(ac, "attached", "discard", false, -1, {})
	tentacool.attached_cards.clear()
	
	# Return to hand
	if is_active:
		var cw_r: Dictionary = main.card_ops.capture_rect(tentacool, "play", false)
		main.player_active_pokemon = null
		# Need to promote a bench pokemon
		tentacool.current_location = "hand"
		main.player_hand.append(tentacool)
		await main.card_ops.fly_card(tentacool, "play", "hand", false, -1, cw_r)
		main.card_ops.reset_returned_pokemon(tentacool, false)
		await main.show_message("COWARDICE: TENTACOOL RETURNED TO HAND!")
		if main._should_bail(): return
		# Handle post-knockout style replacement
		await main.handle_post_knockout(false)
		if main._should_bail(): return
	else:
		var _fr1: Dictionary = main.card_ops.capture_rect(tentacool, "play", false)
		main.player_bench.erase(tentacool)
		tentacool.current_location = "hand"
		main.player_hand.append(tentacool)
		await main.card_ops.fly_card(tentacool, "play", "hand", false, -1, _fr1)
		main.card_ops.reset_returned_pokemon(tentacool, false)
		await main.show_message("COWARDICE: TENTACOOL RETURNED TO HAND!")
		if main._should_bail(): return
	
	main.display_pokemon(false)
	main.refresh_hand_display(false)
	main.display_active_pokemon_energies(false)
	main.update_discard_pile_display(false)

############################################### PASSIVE POWER/BODY HOOKS (called from main) #########################################################

# DITTO TRANSFORM: Apply/revert Transform based on active status
# Called after any switch, KO, or start of turn to keep Transform in sync
func update_ditto_transform(is_opponent: bool) -> void:
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var opposing_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	
	# Check if Toxic Gas shuts it down
	var toxic_gas = is_toxic_gas_active()
	
	# First: revert any benched Dittos that are still transformed
	for bp in bench:
		if bp != null and bp.is_ditto_transformed:
			bp.revert_ditto_transform()
	
	# Second: handle active
	if active == null or opposing_active == null:
		return
	
	# only a Pokémon with the "Transform" Pokémon Power (Fossil Ditto). It used to
	# match on the NAME "Ditto", so ex11/pop3 "Duplicate", ecard3 "Prismatic Body", ex6 "Form
	# Variation" Dittos were all wrongly turned into copies of the Defending Pokémon too.
	if not is_transform_ditto(active):
		return
	
	# Ditto is blocked by status (Asleep, Confused, Paralyzed)
	if active.special_condition in ["Asleep", "Confused", "Paralyzed"]:
		if active.is_ditto_transformed:
			active.revert_ditto_transform()
			main.display_pokemon(is_opponent)
			main.display_active_pokemon_energies(is_opponent)
		return
	
	# Toxic Gas blocks Transform
	if toxic_gas:
		if active.is_ditto_transformed:
			active.revert_ditto_transform()
			main.display_pokemon(is_opponent)
			main.display_active_pokemon_energies(is_opponent)
		return
	
	# Check if already transformed into the current opposing active
	if active.is_ditto_transformed:
		if active.ditto_transform_uid == opposing_active.uid:
			# Already transformed into this exact card — no change needed
			return
		else:
			# Opposing active changed — revert and re-transform
			active.revert_ditto_transform()
	
	# Apply Transform: copy the opposing active's metadata
	active.apply_ditto_transform(opposing_active.metadata, opposing_active.uid)
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)

## Ditto keeps its own abilities while it is a copy, so this reads the same transformed or
## not.
func is_transform_ditto(p: card_object) -> bool:
	if p == null:
		return false
	var abilities: Array = p.ditto_original_metadata.get("abilities", []) if p.is_ditto_transformed 			else p.metadata.get("abilities", [])
	for ability in abilities:
		if ability is Dictionary and ability.get("name", "") == "Transform":
			return true
	return false


## The same tests update_ditto_transform() applies.
func ditto_can_transform(p: card_object) -> bool:
	if not is_transform_ditto(p):
		return false
	if p.special_condition in ["Asleep", "Confused", "Paralyzed"]:
		return false
	return not is_toxic_gas_active()


## Returns `ditto` itself when it can't Transform or already copies `onto`.
var _ditto_projection_cache: Dictionary = {}

func project_ditto(ditto: card_object, onto: card_object) -> card_object:
	if ditto == null or onto == null or ditto == onto or not ditto_can_transform(ditto):
		return ditto
	if ditto.is_ditto_transformed and ditto.ditto_transform_uid == onto.uid:
		return ditto
	var key: String = "%d:%d" % [ditto.get_instance_id(), onto.get_instance_id()]
	var sig: String = "%s|%s|%d|%d|%d|%s" % [ditto.uid, onto.uid, ditto.current_hp,
			ditto.attached_energies.size(), ditto.attached_cards.size(), ditto.special_condition]
	var hit = _ditto_projection_cache.get(key, null)
	if hit != null and hit[0] == sig:
		return hit[1]
	var base_uid: String = ditto.ditto_original_uid if ditto.is_ditto_transformed else ditto.uid
	var base_meta: Dictionary = ditto.ditto_original_metadata if ditto.is_ditto_transformed else ditto.metadata
	var clone := card_object.new(base_uid, base_meta)
	var damage: int = ditto.get_max_hp() - ditto.current_hp
	clone.match_hp_shift = ditto.match_hp_shift
	clone.current_hp = maxi(1, clone.get_max_hp() - damage)
	clone.attached_energies = ditto.attached_energies   # shared on purpose: read-only, and an
	clone.attached_cards = ditto.attached_cards         # Energy the CPU test-attaches shows up
	clone.attached_pre_evolutions = ditto.attached_pre_evolutions
	clone.special_condition = ditto.special_condition
	clone.current_location = ditto.current_location
	clone.apply_ditto_transform(onto.metadata, onto.uid)
	if _ditto_projection_cache.size() > 64:
		_ditto_projection_cache.clear()
	_ditto_projection_cache[key] = [sig, clone]
	return clone

# Called when Ditto leaves play (KO, Scoop Up, Mr.
func revert_ditto_if_needed(pokemon: card_object) -> void:
	if pokemon != null and pokemon.is_ditto_transformed:
		pokemon.revert_ditto_transform()

# TRANSPARENCY (Haunter): When Haunter is attacked, flip coin.
func check_transparency(defender: card_object) -> bool:
	if defender == null:
		return false
	# Every later call during the same attack (damage step, status step, bounce/discard effects...) reuses
	# the first result instead of flipping again.
	var ae = main.attack_effects
	var key = defender.get_instance_id()
	if ae.is_attack_in_progress() and ae._transparency_results.has(key):
		return ae._transparency_results[key]
	var res: bool = await _check_transparency_flip(defender)
	if ae.is_attack_in_progress():
		ae._transparency_results[key] = res
	return res

func _check_transparency_flip(defender: card_object) -> bool:
	var abilities = defender.metadata.get("abilities", [])
	for ability in abilities:
		if ability.get("name", "") != "Transparency":
			continue
		if is_power_blocked(defender):
			return false
		# Defender (Haunter's controller) is the one flipping.
		var defender_is_opp: bool = defender == main.opponent_active_pokemon
		var coin = await main.flip_coin(false, defender_is_opp)
		if coin:
			await main.show_message("TRANSPARENCY: ATTACK BLOCKED!")
			if main._should_bail(): return true
			return true
		else:
			await main.show_message("TRANSPARENCY: TAILS! ATTACK HITS!")
			if main._should_bail(): return false
			return false
	return false

# KABUTO ARMOR (Kabuto): Halve incoming damage (rounded down to nearest 10)
# Called during damage calculation.
func apply_kabuto_armor(defender: card_object, damage: int) -> int:
	if defender == null:
		return damage
	var abilities = defender.metadata.get("abilities", [])
	for ability in abilities:
		if ability.get("name", "") != "Kabuto Armor":
			continue
		if is_power_blocked_by_status(defender):
			return damage
		if is_toxic_gas_active():
			return damage
		var halved = int(floor(damage / 2.0 / 10.0)) * 10
		return halved
	return damage

# PREHISTORIC POWER (Aerodactyl): Block all evolution card plays
# Returns true if evolution should be blocked
func is_prehistoric_power_active() -> bool:
	# Check both sides for Aerodactyl with Prehistoric Power
	var all_pokemon: Array = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	if main.opponent_active_pokemon != null:
		all_pokemon.append(main.opponent_active_pokemon)
	all_pokemon.append_array(main.opponent_bench)
	
	for p in all_pokemon:
		var abilities = p.metadata.get("abilities", [])
		for ability in abilities:
			if ability.get("name", "") != "Prehistoric Power":
				continue
			if is_power_blocked_by_status(p):
				continue
			if is_toxic_gas_active():
				continue
			return true
	return false

# TOXIC GAS (Muk): Ignore all other Pokemon Powers
# Returns true if Toxic Gas is currently active
func is_toxic_gas_active() -> bool:
	# MATCH EFFECT: powers_blocked — all Powers/Bodies disabled for the whole match
	if main.match_effects.powers_blocked():
		return true
	# Goop Gas Attack trainer also disables all powers
	if main.goop_gas_active:
		return true
	var all_pokemon: Array = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	if main.opponent_active_pokemon != null:
		all_pokemon.append(main.opponent_active_pokemon)
	all_pokemon.append_array(main.opponent_bench)
	
	for p in all_pokemon:
		var abilities = p.metadata.get("abilities", [])
		for ability in abilities:
			if ability.get("name", "") != "Toxic Gas":
				continue
			# Toxic Gas is blocked by its own status conditions
			if p.special_condition in ["Paralyzed", "Asleep", "Confused"]:
				continue
			return true
	return false

# CLAIRVOYANCE (Omanyte): Opponent plays with hand face up
# Returns true if Clairvoyance is active (used for UI display)
func is_clairvoyance_active() -> bool:
	# Check player's side for Omanyte with Clairvoyance
	var all_pokemon: Array = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	
	for p in all_pokemon:
		var abilities = p.metadata.get("abilities", [])
		for ability in abilities:
			if ability.get("name", "") != "Clairvoyance":
				continue
			if is_power_blocked(p):
				continue
			return true
	return false

############################################### Section H: CPU POWER ACTIVATION ######################################################################

# CPU activates beneficial powers at start of turn

func cpu_phase_activate_powers() -> void:
	# Note: Toxic Gas blocks individual powers.
	var toxic_gas = is_toxic_gas_active()

	# basep-41 Lucky Stadium: CPU always flips for a free draw
	if main.trainer_effects.basep_lucky_stadium_has_target(true):
		await main.trainer_effects.basep_lucky_stadium_activate(true)
		if main._should_bail(): return

	# neo3-61 Healing Field: CPU uses if its Active pokemon has damage
	if main.trainer_effects.neo3_healing_field_active(true):
		if main.opponent_active_pokemon != null and main.opponent_active_pokemon.current_hp < main.opponent_active_pokemon.get_max_hp():
			await main.trainer_effects.neo3_healing_field_activate(true)
			if main._should_bail(): return

	# ecard2-118 Apricorn Forest: CPU always uses when available (free chance at a bench Pokemon)
	if main.trainer_effects.apricorn_forest_active(true):
		await main.trainer_effects.apricorn_forest_activate(true)
		if main._should_bail(): return

	# ecard2-138 Undersea Ruins: CPU only devolves if the resulting Pre-Evolution can still attack
	# usefully — heuristic: only devolve a Pokemon that's heavily damaged relative to the
	# pre-evolution's own max HP (protecting a low-HP body isn't worth it, so skip that case)
	if main.trainer_effects.undersea_ruins_active(true):
		var active2 = main.opponent_active_pokemon
		var bench2 = main.opponent_bench
		var all_own2: Array = []
		if active2 != null: all_own2.append(active2)
		all_own2.append_array(bench2)
		var worth_it = false
		for p in all_own2:
			if p.attached_pre_evolutions.size() > 0 and p.current_hp < p.get_max_hp() * 0.4:
				worth_it = true
				break
		if worth_it:
			await main.trainer_effects.undersea_ruins_activate(true)
			if main._should_bail(): return

	# ecard2-139 Power Plant: CPU uses if it has a spare basic Energy card to trade away
	if main.trainer_effects.power_plant_active(true):
		var hand_basics = main.opponent_hand.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Special" not in c.metadata.get("subtypes",[]))
		if main.opponent_hand.size() > 1 and hand_basics.size() > 0:
			await main.trainer_effects.power_plant_activate(true)
			if main._should_bail(): return

	# ecard3-119 Ancient Ruins: CPU always uses when available (free chance at a card, no real cost)
	if main.trainer_effects.ancient_ruins_active(true):
		await main.trainer_effects.ancient_ruins_activate(true)
		if main._should_bail(): return

	# ecard3-137 Mystery Zone: CPU uses if it has a spare Evolution card in hand it can afford to lose
	if main.trainer_effects.mystery_zone_active(true):
		await main.trainer_effects.mystery_zone_activate(true)
		if main._should_bail(): return

	# ecard3-141 Underground Lake: CPU always uses when available (free bench Pokemon)
	if main.trainer_effects.underground_lake_active(true):
		await main.trainer_effects.underground_lake_activate(true)
		if main._should_bail(): return

	# basep-5 Special Delivery (Dragonite): CPU draws if deck not empty
	if not toxic_gas:
		var dragonite = _find_cpu_pokemon_with_power("Special Delivery")
		if dragonite != null and not _cpu_power_locked(dragonite) and not dragonite.power_used_this_turn:
			if main.opponent_deck.size() > 0:
				await announce_cpu_power(dragonite, "Special Delivery")
				if main._should_bail(): return
				await power_special_delivery(dragonite)
				if main._should_bail(): return

	# basep-11 Chain Reaction (Eevee): NOT triggered here.

	# basep-13 Solar Power (Venusaur): cures BOTH Actives of Asleep / Confused / Paralyzed / Poisoned.
	if not toxic_gas:
		var venusaur = _find_cpu_pokemon_with_power("Solar Power")
		if venusaur != null and not _cpu_power_locked(venusaur) and not venusaur.power_used_this_turn:
			var own_sev: int = _solar_power_severity(main.opponent_active_pokemon)
			var opp_sev: int = _solar_power_severity(main.player_active_pokemon)
			if own_sev > opp_sev:
				await announce_cpu_power(venusaur, "Solar Power")
				if main._should_bail(): return
				await power_solar_power(venusaur)
				if main._should_bail(): return

	# GYM1-107 Celadon City Gym (Stadium): activate if CPU has a status-afflicted Erika pokemon with energy.
	if main.trainer_effects.gym1_celadon_has_target(true):
		await main.trainer_effects.gym1_celadon_activate(true)
		if main._should_bail(): return

	# GYM2-114 Fuchsia City Gym (Stadium): activate if CPU has a damaged Koga pokemon worth recovering.
	if main.trainer_effects.gym2_fuchsia_has_target(true):
		var fuchsia_should_use = false
		var fuchsia_candidates: Array = []
		if main.opponent_active_pokemon != null and "Koga" in main.opponent_active_pokemon.metadata.get("name", ""):
			fuchsia_candidates.append(main.opponent_active_pokemon)
		for bp in main.opponent_bench:
			if "Koga" in bp.metadata.get("name", ""):
				fuchsia_candidates.append(bp)
		for p in fuchsia_candidates:
			var dmg = p.get_max_hp() - p.current_hp
			if dmg >= 40:
				fuchsia_should_use = true
				break
		if fuchsia_should_use:
			await main.trainer_effects.gym2_fuchsia_activate(true)
			if main._should_bail(): return

	# GYM2-122 Saffron City Gym (Stadium): return basic Energy to hand from Sabrina pokemon.
	while main.trainer_effects.gym2_saffron_has_target(true):
		var saffron_used = false
		var active = main.opponent_active_pokemon
		var sabrina_targets: Array = []
		if active != null and "Sabrina" in active.metadata.get("name", ""):
			sabrina_targets.append(active)
		for bp in main.opponent_bench:
			if "Sabrina" in bp.metadata.get("name", ""):
				sabrina_targets.append(bp)
		var any_excess = false
		for p in sabrina_targets:
			# Excess energy = more attached than the highest-cost attack
			var max_cost = 0
			for atk in p.metadata.get("attacks", []):
				var c = atk.get("cost", []).size()
				if c > max_cost:
					max_cost = c
			var basics = 0
			for e in p.attached_energies:
				if main.is_basic_energy_card(e):
					basics += 1
			if basics > max_cost:
				any_excess = true
				break
		if not any_excess:
			break
		await main.trainer_effects.gym2_saffron_activate(true)
		if main._should_bail(): return
		saffron_used = true

	# Rain Dance: attach all Water Energy to Water Pokemon
	var blastoise = _find_cpu_pokemon_with_power("Rain Dance")
	if blastoise != null and not _cpu_power_locked(blastoise) and not toxic_gas:
		var rain_dance_announced = false
		var keep_going = true
		while keep_going:
			keep_going = false
			var water_energy: card_object = null
			for card in main.opponent_hand:
				if card.metadata.get("supertype", "").to_lower() == "energy" and "Water" in card.metadata.get("name", ""):
					water_energy = card
					break
			if water_energy == null:
				break
			# Find best Water Pokemon target
			var best_target: card_object = null
			var best_unmet = 999
			var all_pokemon = main.cpu_ai.get_all_cpu_field_pokemon()
			for p in all_pokemon:
				if "Water" not in p.get_effective_types() or p.has_effect("ex5_energy_lock"):
					continue
				for attack in p.metadata.get("attacks", []):
					var unmet = main.cpu_ai.get_unmet_energy_count(attack, p)
					if unmet > 0 and unmet < best_unmet:
						best_unmet = unmet
						best_target = p
			if best_target == null:
				break
			# Tracked with a local flag rather than power_used_this_turn — Rain Dance may be used any
			# number of times per turn, so that flag must stay clear.
			if not rain_dance_announced:
				rain_dance_announced = true
				await announce_cpu_power(blastoise, "Rain Dance")
				if main._should_bail(): return
			await _cpu_rain_dance_attach(best_target, water_energy)
			if main._should_bail(): return
			keep_going = true

		# Second pass: Rain Dance can attach unlimited Water Energy per turn, but the loop above
		# only fills genuine unmet attack costs and then stops.
		keep_going = true
		while keep_going:
			keep_going = false
			var water_energy2: card_object = null
			for card in main.opponent_hand:
				if card.metadata.get("supertype", "").to_lower() == "energy" and "Water" in card.metadata.get("name", ""):
					water_energy2 = card
					break
			if water_energy2 == null:
				break
			var stack_target: card_object = null
			var all_pokemon2 = main.cpu_ai.get_all_cpu_field_pokemon()
			for p in all_pokemon2:
				if "Water" not in p.get_effective_types() or p.has_effect("ex5_energy_lock"):
					continue
				if _water_pokemon_has_stacking_room(p):
					stack_target = p
					break
			if stack_target == null:
				break
			if not rain_dance_announced:
				rain_dance_announced = true
				await announce_cpu_power(blastoise, "Rain Dance")
				if main._should_bail(): return
			await _cpu_rain_dance_attach(stack_target, water_energy2)
			if main._should_bail(): return
			keep_going = true

	# Energy Trans: consolidate Grass Energy to the pokemon that needs it most
	var venusaur = _find_cpu_pokemon_with_power("Energy Trans")
	if venusaur != null and not _cpu_power_locked(venusaur) and not toxic_gas:
		# Find pokemon that needs Grass Energy most
		var all_pokemon = main.cpu_ai.get_all_cpu_field_pokemon()
		var best_target: card_object = null
		var best_unmet = 999
		for p in all_pokemon:
			for attack in p.metadata.get("attacks", []):
				var unmet = main.cpu_ai.get_unmet_energy_count(attack, p)
				if unmet > 0 and unmet < best_unmet:
					for req in attack.get("cost", []):
						if req == "Grass":
							best_unmet = unmet
							best_target = p
							break
		var et_announced := false
		var et_moves := 0
		while best_target != null and et_moves < 8:
			var src: card_object = null
			var best_sur := 0
			for p in all_pokemon:
				if p == best_target:
					continue
				var sur = _cpu_type_surplus(p, "Grass")
				if sur > best_sur:
					best_sur = sur
					src = p
			if src == null:
				break
			var e_mv: card_object = null
			for e in src.attached_energies:
				if _is_basic_energy_of(e, "Grass"):
					e_mv = e
					break
			if e_mv == null:
				break
			if not et_announced:
				et_announced = true
				await announce_cpu_power(venusaur, "Energy Trans")
				if main._should_bail(): return
			await main.show_message("GRASS ENERGY MOVES TO " + best_target.metadata.get("name", "").to_upper() + "!")
			if main._should_bail(): return
			var _emr_2290: Dictionary = main.card_ops.capture_rect(e_mv, "attached", false)
			src.attached_energies.erase(e_mv)
			best_target.attached_energies.append(e_mv)
			await main.card_ops.fly_attach(e_mv, "attached", _emr_2290)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			main.display_pokemon(true)
			main.display_active_pokemon_energies(true)
			et_moves += 1
			# re-evaluate: does the target still need Grass?
			var still_needs := false
			for attack in best_target.metadata.get("attacks", []):
				if main.cpu_ai.get_unmet_energy_count(attack, best_target) > 0 and "Grass" in attack.get("cost", []):
					still_needs = true
					break
			if not still_needs:
				break
	
	# Vileplume Heal: CPU tries to heal damaged pokemon
	var vileplume = _find_cpu_pokemon_with_power("Heal")
	if vileplume != null and not _cpu_power_locked(vileplume) and not toxic_gas and not vileplume.power_used_this_turn:
		# Only use if there's damage to heal
		var all_cpu = main.cpu_ai.get_all_cpu_field_pokemon()
		var most_damaged: card_object = main.cpu_ai.cpu_pick_heal_target(all_cpu, 10)
		var most_damage = (most_damaged.get_max_hp() - most_damaged.current_hp) if most_damaged != null else 0
		if most_damaged != null and most_damage > 0 and main.match_effects.modify_heal_amount(10, true) > 0:
			vileplume.power_used_this_turn = true
			await announce_cpu_power(vileplume, "Heal")            # 1. announce
			if main._should_bail(): return
			var coin = await main.flip_coin(false, true)           # 2. resolve
			if main._should_bail(): return
			if coin:
				await main.show_message("HEADS! " + most_damaged.metadata.get("name", "").to_upper() + " RECOVERS 10 HP!")   # 3. explain
				if main._should_bail(): return
				await main.card_ops.heal_pokemon(most_damaged, 10, true)
				if main._should_bail(): return
			else:
				await main.show_message("TAILS! HEAL FAILED!")
				if main._should_bail(): return
	
	# Venomoth Shift: CPU shifts to the type that gives best coverage
	var venomoth = _find_cpu_pokemon_with_power("Shift")
	if venomoth != null and not _cpu_power_locked(venomoth) and not toxic_gas and not venomoth.power_used_this_turn:
		# Venomoth is the ACTIVE (so its shifted type can exploit the player's Weakness when it
		# attacks), OR some effect in play scales with "for each <type> ... in play/on the Bench".
		var venomoth_is_active = (venomoth == main.opponent_active_pokemon)
		if venomoth_is_active or _shift_type_count_synergy_in_play():
			var types_in_play := _collect_types_in_play()
			var player_weaknesses = main.player_active_pokemon.metadata.get("weaknesses", []) if main.player_active_pokemon != null else []
			var target_type := ""
			for w in player_weaknesses:
				var wt = w.get("type", "")
				if wt != "" and wt != "Colorless" and wt in types_in_play:
					target_type = wt
					break
			if target_type != "":
				venomoth.power_used_this_turn = true
				await announce_cpu_power(venomoth, "Shift")
				if main._should_bail(): return
				await main.show_message("VENOMOTH CHANGED TO " + target_type.to_upper() + " TYPE!")
				if main._should_bail(): return
				venomoth.temporary_type = target_type
	
	
	# Damage Swap (Alakazam): shuffle damage counters to dodge incoming knockouts.
	var alakazam = _find_cpu_pokemon_with_power("Damage Swap")
	if alakazam == null:
		pass
	elif toxic_gas:
		pass
	elif _cpu_power_locked(alakazam):
		pass
	else:
		await cpu_damage_swap(alakazam)
		if main._should_bail(): return
	
	# Buzzap (Electrode): KO Electrode to become 2 energy of chosen type on another pokemon
	# CPU uses Buzzap when: another pokemon is 2+ energy short of attacking, Electrode is on bench,
	# and there are enough total pokemon to survive the prize loss
	var electrode_buzzap = _find_cpu_pokemon_with_power("Buzzap")
	if electrode_buzzap != null and not toxic_gas:
		if not _cpu_power_locked(electrode_buzzap):
			var total_pokemon = (1 if main.opponent_active_pokemon != null else 0) + main.opponent_bench.size()
			if total_pokemon > 1 and electrode_buzzap != main.opponent_active_pokemon:
				# Find a pokemon that needs 2+ energy to attack
				var best_target: card_object = null
				var best_type: String = ""
				var best_unmet = 0
				var all_cpu = main.cpu_ai.get_all_cpu_field_pokemon()
				for p in all_cpu:
					if p == electrode_buzzap:
						continue
					for attack in p.metadata.get("attacks", []):
						var unmet = main.cpu_ai.get_unmet_energy_count(attack, p)
						if unmet >= 2 and unmet > best_unmet:
							# Find what type is needed most
							var cost = attack.get("cost", [])
							var type_counts = {}
							for c in cost:
								if c != "Colorless":
									type_counts[c] = type_counts.get(c, 0) + 1
							if type_counts.size() > 0:
								var needed_type = ""
								var needed_count = 0
								for t in type_counts:
									if type_counts[t] > needed_count:
										needed_count = type_counts[t]
										needed_type = t
								best_target = p
								best_type = needed_type
								best_unmet = unmet
							else:
								# All colorless cost — provide Lightning (Electrode's type)
								best_target = p
								best_type = "Lightning"
								best_unmet = unmet
				
				if best_target != null and best_type != "":
					await announce_cpu_power(electrode_buzzap, "Buzzap")
					if main._should_bail(): return
					await main.show_message("ELECTRODE BECOMES " + best_type.to_upper() + " ENERGY FOR " + best_target.metadata.get("name", "").to_upper() + "!")
					if main._should_bail(): return
					await buzzap_knock_out_and_attach(electrode_buzzap, best_target, best_type, true)
					if main._should_bail(): return
	
	# --- BASE3 POWERS ---
	
	# Step In (Dragonite): Switch to active if better than current active
	var dragonite = _find_cpu_bench_pokemon_with_power("Step In")
	if dragonite != null and not dragonite.power_used_this_turn:
		if not _cpu_power_locked(dragonite) and not is_toxic_gas_active():
			var active = main.opponent_active_pokemon
			if active != null:
				# Switch in if Dragonite has better attack readiness
				var dragonite_ready = false
				for attack in dragonite.metadata.get("attacks", []):
					if main.cpu_ai.get_unmet_energy_count(attack, dragonite) == 0:
						dragonite_ready = true
						break
				var active_hp_pct = float(active.current_hp) / float(max(1, active.get_max_hp()))
				var active_ready := false
				for attack in active.metadata.get("attacks", []):
					if main.cpu_ai.get_unmet_energy_count(attack, active) == 0:
						active_ready = true
						break
				var active_stuck = active.special_condition in ["Asleep", "Paralyzed", "Confused"]
				if dragonite_ready and (active_hp_pct < 0.4 or active_stuck or not active_ready):
					# Active is low, Dragonite is ready — switch.
					dragonite.power_used_this_turn = true
					await announce_cpu_power(dragonite, "Step In")
					if main._should_bail(): return
					await main.show_message("DRAGONITE SWITCHES IN!")
					if main._should_bail(): return
					var old_active = main.opponent_active_pokemon
					await main.animate_retreat(old_active, dragonite, [], true, true)
					if main._should_bail(): return
	
	# Curse (Gengar): move 1 damage counter between the player's Pokémon.
	for gengar in main.cpu_ai.get_all_cpu_field_pokemon():
		if not gengar.has_ability("Curse") or gengar.power_used_this_turn:
			continue
		if _cpu_power_locked(gengar) or is_toxic_gas_active():
			continue
		var move: Dictionary = main.cpu_ai.cpu_pick_curse_move()
		if move.is_empty():
			break
		var best_source: card_object = move["from"]
		var best_dest: card_object = move["to"]
		gengar.power_used_this_turn = true
		await announce_cpu_power(gengar, "Curse")
		if main._should_bail(): return
		await main.show_message("CURSE: A DAMAGE COUNTER MOVES FROM " + best_source.metadata.get("name", "").to_upper()
			+ " TO " + best_dest.metadata.get("name", "").to_upper() + "!")
		if main._should_bail(): return
		await move_damage_counter_animated(best_source, best_dest)
		if main._should_bail(): return
		if best_dest.current_hp <= 0:
			await main.check_all_knockouts()
			if main._should_bail(): return

	# Strange Behavior (Slowbro): Move damage off CPU active to Slowbro
	var slowbro = _find_cpu_pokemon_with_power("Strange Behavior")
	if slowbro != null and not _cpu_power_locked(slowbro) and not is_toxic_gas_active():
		var active = main.opponent_active_pokemon
		if active != null and active != slowbro:
			var active_damage = active.get_max_hp() - active.current_hp
			# Announce -> explain -> move + animate, and only when there is something to move.
			if active_damage >= 10 and slowbro.current_hp > 10:
				await announce_cpu_power(slowbro, "Strange Behavior")
				if main._should_bail(): return
				await main.show_message("DAMAGE MOVES FROM " + active.metadata.get("name", "").to_upper() + " ONTO SLOWBRO!")
				if main._should_bail(): return
				while active_damage >= 10 and slowbro.current_hp > 10:
					active.current_hp += 10
					slowbro.current_hp -= 10
					active_damage -= 10
				main.display_hp_circles_above_align(active, true)
				main.display_hp_circles_above_align(slowbro, true)
	
	# Cowardice (Tentacool): CPU returns Tentacool if badly damaged
	var tentacool = _find_cpu_pokemon_with_power("Cowardice")
	if tentacool != null and not _cpu_power_locked(tentacool) and not is_toxic_gas_active():
		var tc_safe = tentacool != main.opponent_active_pokemon or not main.opponent_bench.is_empty()
		if not tc_safe:
			pass
		if not tentacool.placed_on_field_this_turn and tc_safe:
			var max_hp = tentacool.get_max_hp()
			if tentacool.current_hp <= max_hp / 2:
				await announce_cpu_power(tentacool, "Cowardice")
				if main._should_bail(): return
				await main.show_message("TENTACOOL RETURNS TO ITS OWNER'S HAND!")
				if main._should_bail(): return
				# Return to hand
				var discard = main.opponent_discard_pile
				for e in tentacool.attached_energies:
					e.current_location = "discard"
					discard.append(e)
					await main.card_ops.fly_card(e, "attached", "discard", true, -1, {})
				tentacool.attached_energies.clear()
				for pre in tentacool.attached_pre_evolutions:
					pre.current_location = "discard"
					discard.append(pre)
					await main.card_ops.fly_card(pre, "attached", "discard", true, -1, {})
				main.card_ops.release_special_forms(tentacool, true, "discard")
				tentacool.attached_pre_evolutions.clear()
				for ac in tentacool.attached_cards:
					ac.current_location = "discard"
					discard.append(ac)
					await main.card_ops.fly_card(ac, "attached", "discard", true, -1, {})
				tentacool.attached_cards.clear()

				var is_active = (tentacool == main.opponent_active_pokemon)
				if is_active:
					main.opponent_active_pokemon = null
				else:
					main.opponent_bench.erase(tentacool)
				tentacool.current_location = "hand"
				main.opponent_hand.append(tentacool)
				await main.card_ops.fly_card(tentacool, "play", "hand", true, -1, {})
				main.card_ops.reset_returned_pokemon(tentacool, true)
				main.update_discard_pile_display(true)
				main.display_pokemon(true)
				main.refresh_hand_display(true)
				if is_active:
					await main.handle_post_knockout(true)
					if main._should_bail(): return
	
	# --- BASE5 CPU POWER ACTIVATIONS ---
	
	# Evolutionary Light (Dark Dragonair): Search deck for Evolution card
	var dragonair = _find_cpu_pokemon_with_power("Evolutionary Light")
	if dragonair != null and not dragonair.power_used_this_turn and not dragonair.power_disabled_until_end_of_next_turn:
		if not _cpu_power_locked(dragonair) and not toxic_gas:
			var cpu_deck = main.opponent_deck
			var evolutions: Array = []
			for card in cpu_deck:
				var subtypes = card.metadata.get("subtypes", [])
				if "Stage 1" in subtypes or "Stage 2" in subtypes:
					evolutions.append(card)
			if evolutions.size() > 0:
				var all_cpu = main.cpu_ai.get_all_cpu_field_pokemon()
				var fitting: Array = []
				for evo in evolutions:
					var evolves_from = evo.metadata.get("evolvesFrom", "")
					for p in all_cpu + main.opponent_hand:
						if p.metadata.get("name", "") == evolves_from:
							fitting.append(evo)
							break
				var best: card_object = main.cpu_ai.cpu_search_deck_for_best_pokemon(fitting if not fitting.is_empty() else evolutions)
				if best == null:
					best = evolutions[0]
				dragonair.power_used_this_turn = true
				await announce_cpu_power(dragonair, "Evolutionary Light")
				if main._should_bail(): return
				await main.show_message("SEARCHED THE DECK AND FOUND " + best.metadata.get("name", "").to_upper() + "!")
				if main._should_bail(): return
				cpu_deck.erase(best)
				best.current_location = "hand"
				main.opponent_hand.append(best)
				await main.card_ops.fly_card(best, "deck", "hand", true, -1, {})
				var dragonair_text: String = main.card_ops.ability_text(dragonair)
				await main.card_ops.reveal_searched_cards([best], true, dragonair_text)
				if main._should_bail(): return
				cpu_deck.shuffle()
				main.refresh_hand_display(true)
	
	# Matter Exchange (Dark Kadabra): Discard 1, draw 1
	var kadabra = _find_cpu_pokemon_with_power("Matter Exchange")
	if kadabra != null and not kadabra.power_used_this_turn and not kadabra.power_disabled_until_end_of_next_turn:
		if not _cpu_power_locked(kadabra) and not toxic_gas:
			if main.opponent_hand.size() >= 2 and main.opponent_deck.size() > 0:
				var to_discard = main.trainer_effects.cpu_get_discard_priority(main.opponent_hand, 1)
				# CPU v2 (think like a person): only cycle a card that is really junk (spare Energy, a dead line, a
				# duplicate Basic) - and, with foresight, only when the card it draws is worth having.
				if to_discard.size() > 0 and CpuWeights.on("rule.v2_discard"):
					var junk: float = main.trainer_effects._score_card_for_discard(to_discard[0])
					var nxt: Array = main.cpu_ai.cpu_next_draws(1)
					if junk >= 40.0 or (not nxt.is_empty() and main.cpu_ai.cpu_rank_keep_value(nxt[0]) < 30.0):
						to_discard = []
				if to_discard.size() > 0:
					kadabra.power_used_this_turn = true
					await announce_cpu_power(kadabra, "Matter Exchange")
					if main._should_bail(): return
					await main.show_message("A CARD IS DISCARDED AND ANOTHER IS DRAWN!")
					if main._should_bail(): return
					var card = to_discard[0]
					var me_r: Dictionary = main.card_ops.capture_rect(card, "hand", true)
					main.opponent_hand.erase(card)
					card.current_location = "discard"
					main.opponent_discard_pile.append(card)
					main.refresh_hand_display(true)
					await main.card_ops.fly_card(card, "hand", "discard", true, -1, me_r)
					if main._should_bail(): return
					main.update_discard_pile_display(true)
					await main.card_ops.draw_n(true, 1)
					if main._should_bail(): return
	
	# Pollen Stench (Dark Gloom): Flip for confusion
	var gloom = _find_cpu_pokemon_with_power("Pollen Stench")
	if gloom != null and not gloom.power_used_this_turn and not gloom.power_disabled_until_end_of_next_turn:
		if not _cpu_power_locked(gloom) and not toxic_gas:
			var ps_cpu_act = main.opponent_active_pokemon
			var ps_free = ps_cpu_act != null and (ps_cpu_act.special_condition == "Confused" or main.cpu_ai.cpu_best_damage_vs_any() == 0)
			if ps_free and main.player_active_pokemon != null and main.player_active_pokemon.special_condition != "Confused":
				gloom.power_used_this_turn = true
				await announce_cpu_power(gloom, "Pollen Stench")
				if main._should_bail(): return
				# CPU's Gloom — opponent flips.
				var coin = await main.flip_coin(false, true)
				if main._should_bail(): return
				if coin:
					await main.show_message("HEADS! THE DEFENDING POKEMON IS NOW CONFUSED!")
					if main._should_bail(): return
					main.card_ops.apply_status(main.player_active_pokemon, "Confused", false)
				else:
					# Tails: own active confused
					var cpu_active = main.opponent_active_pokemon
					if cpu_active != null:
						await main.show_message("TAILS! " + cpu_active.metadata.get("name", "").to_upper() + " IS NOW CONFUSED!")
						if main._should_bail(): return
						main.card_ops.apply_status(cpu_active, "Confused", true)
	
	# Gather Fire (Charmander): Move Fire Energy from another Pokemon
	var charmander = _find_cpu_pokemon_with_power("Gather Fire")
	if charmander != null and not charmander.power_used_this_turn and not charmander.power_disabled_until_end_of_next_turn:
		if not _cpu_power_locked(charmander) and not toxic_gas:
			var all_cpu = main.cpu_ai.get_all_cpu_field_pokemon()
			var best_source: card_object = null
			var best_energy: card_object = null
			if _cpu_unmet_energy(charmander) > 0:
				var best_sur := 0
				for p in all_cpu:
					if p == charmander:
						continue
					var sur = _cpu_type_surplus(p, "Fire")
					if sur > best_sur:
						best_sur = sur
						best_source = p
				if best_source != null:
					for e in best_source.attached_energies:
						if _is_basic_energy_of(e, "Fire"):
							best_energy = e
							break
			if best_source != null and best_energy != null:
				charmander.power_used_this_turn = true
				await announce_cpu_power(charmander, "Gather Fire")
				if main._should_bail(): return
				await main.show_message("FIRE ENERGY MOVES TO CHARMANDER!")
				if main._should_bail(): return
				var _emr_2693: Dictionary = main.card_ops.capture_rect(best_energy, "attached", false)
				best_source.attached_energies.erase(best_energy)
				charmander.attached_energies.append(best_energy)
				await main.card_ops.fly_attach(best_energy, "attached", _emr_2693)
				if main._should_bail(): return
				main.play_energy_attach_sfx()
				main.display_pokemon(true)
				main.display_active_pokemon_energies(true)
				main.cpu_ai.invalidate_cpu_evaluation()
	
	# Long-Distance Hypnosis (Drowzee): Flip for sleep
	var drowzee = _find_cpu_pokemon_with_power("Long-Distance Hypnosis")
	if drowzee != null and not drowzee.power_used_this_turn and not drowzee.power_disabled_until_end_of_next_turn:
		if not _cpu_power_locked(drowzee) and not toxic_gas:
			var ldh_act = main.opponent_active_pokemon
			var ldh_free = ldh_act != null and (ldh_act.special_condition == "Asleep" or main.cpu_ai.cpu_best_damage_vs_any() == 0)
			if ldh_free and main.player_active_pokemon != null and main.player_active_pokemon.special_condition in ["", "Confused"]:
				drowzee.power_used_this_turn = true
				await announce_cpu_power(drowzee, "Long-Distance Hypnosis")
				if main._should_bail(): return
				# CPU's Drowzee — opponent flips.
				var coin = await main.flip_coin(false, true)
				if main._should_bail(): return
				if coin:
					await main.show_message("HEADS! THE DEFENDING POKEMON FALLS ASLEEP!")
					if main._should_bail(): return
					main.card_ops.apply_status(main.player_active_pokemon, "Asleep", false)
				else:
					var cpu_active = main.opponent_active_pokemon
					if cpu_active != null:
						await main.show_message("TAILS! " + cpu_active.metadata.get("name", "").to_upper() + " FALLS ASLEEP!")
						if main._should_bail(): return
						main.card_ops.apply_status(cpu_active, "Asleep", true)
	
	# Trickery (Rattata): Switch prize with top of deck — CPU uses if deck top might be better
	var rattata = _find_cpu_pokemon_with_power("Trickery")
	if rattata != null and not rattata.power_used_this_turn and not rattata.power_disabled_until_end_of_next_turn:
		if not _cpu_power_locked(rattata) and not toxic_gas:
			if main.opponent_prize_cards.size() > 0 and main.opponent_deck.size() > 0:
				# Simple heuristic: use if prizes > 3 remaining (more chances to improve)
				if main.opponent_prize_cards.size() >= 3:
					rattata.power_used_this_turn = true
					await announce_cpu_power(rattata, "Trickery")
					if main._should_bail(): return
					await main.show_message("A PRIZE CARD IS SWAPPED WITH THE TOP CARD OF THE DECK!")
					if main._should_bail(): return
					var top_card = main.opponent_deck[0]
					var prize_idx = randi() % main.opponent_prize_cards.size()   # face down - any one is as good
					await animate_prize_deck_swap(true, prize_idx)
					if main._should_bail(): return
					main.opponent_deck.erase(top_card)
					var prize_card = main.opponent_prize_cards[prize_idx]
					main.opponent_prize_cards[prize_idx] = top_card
					main.opponent_deck.insert(0, prize_card)
					top_card.current_location = "prize"
					prize_card.current_location = "deck"
					main.display_prize_cards(true)
					main.update_deck_icon(true)

	# --- GYM1 + GYM2 POWERS ---
	await cpu_phase_gym_powers()
	if main._should_bail(): return

	# --- NEO1 POWERS ---
	await cpu_phase_neo1_powers()
	if main._should_bail(): return
	# --- NEO2 POWERS ---
	await cpu_phase_neo2_powers()
	if main._should_bail(): return
	# --- NEO3 POWERS ---
	await cpu_phase_neo3_powers()
	if main._should_bail(): return
	# --- NEO4 POWERS ---
	await cpu_phase_neo4_powers()
	if main._should_bail(): return
	# --- NP POWERS ---
	await cpu_phase_np_powers()
	if main._should_bail(): return
	# --- ECARD1 POWERS ---
	await cpu_phase_ecard1_powers()
	if main._should_bail(): return
	await cpu_phase_ecard2_powers()
	if main._should_bail(): return
	await cpu_phase_ecard3_powers()
	if main._should_bail(): return
	await cpu_phase_ex1_powers()
	if main._should_bail(): return
	await cpu_phase_ex2_powers()
	if main._should_bail(): return
	await cpu_phase_ex3_powers()
	if main._should_bail(): return
	await cpu_phase_ex4_powers()
	if main._should_bail(): return
	await cpu_phase_ex5_powers()
	if main._should_bail(): return
	await cpu_phase_ex6_powers()
	if main._should_bail(): return
	await cpu_phase_ex7_powers()
	if main._should_bail(): return
	await cpu_phase_ex8_powers()
	if main._should_bail(): return
	await cpu_phase_ex9_powers()
	if main._should_bail(): return
	await cpu_phase_ex10_powers()
	if main._should_bail(): return
	await cpu_phase_ex11_powers()
	if main._should_bail(): return
	await cpu_phase_ex12_powers()
	if main._should_bail(): return
	await cpu_phase_ex13_powers()
	if main._should_bail(): return
	await cpu_phase_ex14_powers()
	if main._should_bail(): return
	await cpu_phase_ex15_powers()
	if main._should_bail(): return
	await cpu_phase_ex16_powers()
	if main._should_bail(): return
	if not main.opponent_turn_force_end:
		await cpu_phase_human_powers()
		if main._should_bail(): return


# ── CPU DAMAGE SWAP (base1-1 Alakazam) ───────────────────────────────────────
# Moves damage counters off whichever CPU Pokemon is about to be Knocked Out and onto the one with
# the most HP to spare.
func cpu_damage_swap(alakazam: card_object) -> void:
	var moved := 0
	var active = main.opponent_active_pokemon

	if active != null:
		var incoming = _estimate_incoming_damage_to_cpu_active()
		# Move counters until the Active survives the player's best attack (or we run out of room)
		while active.current_hp <= incoming and active.current_hp < active.get_max_hp():
			var dest = _damage_swap_best_destination(active)
			if dest == null:
				break
			active.current_hp += 10
			dest.current_hp -= 10
			moved += 1

	# A benched Pokemon 2 counters from death is worth protecting if the player can hit the bench
	if _player_can_damage_cpu_bench():
		for bp in main.opponent_bench:
			while bp.current_hp <= 20 and bp.current_hp < bp.get_max_hp():
				var bench_dest = _damage_swap_best_destination(bp)
				if bench_dest == null:
					break
				bp.current_hp += 10
				bench_dest.current_hp -= 10
				moved += 1

	if active != null:
		while active.current_hp < active.get_max_hp():
			var sponge = _damage_swap_sponge(active)
			if sponge == null:
				break
			active.current_hp += 10
			sponge.current_hp -= 10
			moved += 1
		if moved > 0:
			pass

	if moved > 0:
		# The counters are already moved in the model above; the board only repaints after the messages
		# so the player sees the explanation before the HP changes.
		await announce_cpu_power(alakazam, "Damage Swap")
		if main._should_bail(): return
		var counters = "1 DAMAGE COUNTER" if moved == 1 else str(moved) + " DAMAGE COUNTERS"
		await main.show_message(counters + " ARE MOVED AROUND!")
		if main._should_bail(): return
		main.display_hp_circles_above_align(main.opponent_active_pokemon, true)
		main.display_pokemon(true)
	else:
		pass

# The biggest hit the player's Active could land on the CPU's Active right now, counting attacks
# that are 1 Energy short (the player attaches one Energy per turn, so those are live next turn).
func _estimate_incoming_damage_to_cpu_active() -> int:
	var attacker = main.player_active_pokemon
	var target = main.opponent_active_pokemon
	if attacker == null or target == null:
		return 0
	var attacker_types = attacker.metadata.get("types", ["Colorless"])
	var worst := 0
	for attack in attacker.metadata.get("attacks", []):
		if main.cpu_ai.get_unmet_energy_count(attack, attacker) > 1:
			continue
		var damage_range = main.attack_effects.estimate_attack_damage_range(attack, attacker, target)
		var result = main.calculate_final_damage(damage_range["max"], attacker_types, target)
		worst = max(worst, int(result["damage"]))
	return worst

# True if any player attack that's ready (or 1 Energy away) reaches the CPU's Bench.
func _player_can_damage_cpu_bench() -> bool:
	var attacker = main.player_active_pokemon
	if attacker == null:
		return false
	for attack in attacker.metadata.get("attacks", []):
		if main.cpu_ai.get_unmet_energy_count(attack, attacker) > 1:
			continue
		var text = attack.get("text", "").to_lower()
		if "benched" in text and "damage to" in text:
			return true
	return false

# Null when none is safe.
func _damage_swap_sponge(exclude: card_object) -> card_object:
	var bench_risk := _player_can_damage_cpu_bench()
	var best: card_object = null
	var best_s := -INF
	for p in main.opponent_bench:
		if p == exclude:
			continue
		var after: int = p.current_hp - 10
		var threat: int = main.cpu_ai._player_max_damage_against(p)
		if after <= threat + 10 or after <= 10:
			continue
		if bench_risk and after <= 30:
			continue
		var s: float = float(after) - p.attached_energies.size() * 40.0
		if s > best_s:
			best_s = s
			best = p
	return best

# The CPU Pokemon best able to absorb one more damage counter without being Knocked Out.
func _damage_swap_best_destination(exclude: card_object) -> card_object:
	var best: card_object = null
	for p in main.cpu_ai.get_all_cpu_field_pokemon():
		if p == exclude or p == main.opponent_active_pokemon:
			continue
		if p.current_hp <= 10:
			continue
		if best == null or p.current_hp > best.current_hp:
			best = p
	return best

# Helper to find a CPU pokemon with a specific power name

#
# The player had no idea what was happening: the CPU's Vileplume Heal just flipped a coin out of
# nowhere and then said "Vileplume Heal: Tails! Failed!". Every activated CPU power should read as:
#   1. announce   — "Opponent used VILEPLUME's HEAL Power!"   (this helper, click to clear)
#   2. resolve    — coin flips / choices happen
#   3. explain    — a message saying what the power is about to do (click to clear)
#   4. animate    — heal/damage/draw/energy-move visuals
#
# Call this FIRST, before any flip or state change, in every CPU power branch.
func _selection_screen_open() -> bool:
	return main.card_selection_mode_enabled or main.is_pokemon_selection_mode_active() or main.option_pick_active() 		or main.trainer_discard_selection_active or main.trainer_deck_search_active or main.trainer_pokemon_selection_active 		or main.energy_type_selection_active or main.type_pick_open

func announce_cpu_power(pokemon: card_object, power_name: String) -> void:
	if pokemon == null:
		return
	if GameState.autotest != null: GameState.autotest.note("power", pokemon.uid, power_name, true)
	var pokemon_name: String = pokemon.metadata.get("name", "POKEMON")
	card_object.set_source(String(pokemon_name) + "'s " + power_name, pokemon.get_instance_id())
	if main.card_fx != null: main.card_fx.power_used(pokemon)
	if main.attack_vfx != null:
		await main.attack_vfx.play_power(pokemon)
		if main._should_bail(): return
	await main.show_message("OPPONENT USED " + pokemon_name.to_upper() + "'S " + power_name.to_upper() + " POWER!")

func _find_cpu_pokemon_with_power(power_name: String) -> card_object:
	var all_pokemon = main.cpu_ai.get_all_cpu_field_pokemon()
	for p in all_pokemon:
		for ability in p.metadata.get("abilities", []):
			if ability.get("name", "") == power_name:
				return p
	return null

# True if this Pokemon has an attack that keeps scaling with extra Water Energy beyond its cost
# (e.g.
func _water_pokemon_has_stacking_room(p: card_object) -> bool:
	for attack in p.metadata.get("attacks", []):
		var atk_text = attack.get("text", "").to_lower()
		if "more damage for each" not in atk_text or "not used to pay" not in atk_text:
			continue
		if "water energy attached" not in atk_text:
			continue
		var needed_for_cost = 0
		for c in attack.get("cost", []):
			if c == "Water":
				needed_for_cost += 1
		var current_of_type = 0
		for e in p.attached_energies:
			if "Water" in main.get_energy_provided_by_card(e):
				current_of_type += 1
		var extra = max(0, current_of_type - needed_for_cost)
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
				cap = int(cap_num)
		if extra < cap:
			return true
	return false

# Helper to find a CPU bench pokemon with a specific power name
func _find_cpu_bench_pokemon_with_power(power_name: String) -> card_object:
	for p in main.opponent_bench:
		for ability in p.metadata.get("abilities", []):
			if ability.get("name", "") == power_name:
				return p
	return null

############################################### Section I: MACHAMP STRIKES BACK HOOK #################################################################

# Called after damage is applied to a pokemon - checks for Machamp's Strikes Back

func check_strikes_back(damaged_pokemon: card_object, attacker: card_object, is_damaged_opponent: bool) -> void:
	if damaged_pokemon == null or attacker == null or attacker == damaged_pokemon:
		return   # "your OPPONENT's attack" — never its own confusion damage
	var abilities = damaged_pokemon.metadata.get("abilities", [])
	for ability in abilities:
		if ability.get("name", "") != "Strikes Back":
			continue
		if is_power_blocked_by_status(damaged_pokemon):
			return
		# Deal 10 damage to the attacker, ignoring weakness/resistance
		attacker.current_hp = max(0, attacker.current_hp - 10)
		var attacker_is_opp = not is_damaged_opponent
		main.display_hp_circles_above_align(attacker, attacker_is_opp)
		# Show floating label for the -10HP on the attacker
		var attacker_label_pos = Vector2(1030, 300) if attacker_is_opp else Vector2(530, 300)
		main.show_floating_label("-10HP", attacker_label_pos, Color.RED, true)
		await main.show_message(damaged_pokemon.metadata.get("name", "") + "'s STRIKES BACK dealt 10 damage to " + attacker.metadata.get("name", "") + "!")

############################################### Section J: DOUBLE COLORLESS ENERGY HANDLING ##########################################################

# Check if a card is Double Colorless Energy (Special Energy)

######################################################################################################################################################
################################################### BASE5 (TEAM ROCKET) POWERS AND BODIES ############################################################
######################################################################################################################################################

# --- HAY FEVER CHECK ---
func is_hay_fever_active() -> bool:
	# Check if any Dark Vileplume in play has Hay Fever active
	# Goop Gas also disables this
	if main.goop_gas_active:
		return false
	var all_pokemon: Array = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	if main.opponent_active_pokemon != null:
		all_pokemon.append(main.opponent_active_pokemon)
	all_pokemon.append_array(main.opponent_bench)
	for p in all_pokemon:
		for ability in p.metadata.get("abilities", []):
			if ability.get("name", "") == "Hay Fever":
				if not is_power_blocked_by_status(p):
					return true
	return false

# --- SINKHOLE: Called when opponent's active retreats ---
func check_sinkhole(retreating_pokemon: card_object, is_retreating_opponent: bool) -> void:
	# Sinkhole triggers on the OPPOSING side's retreat
	# Find Dark Dugtrio on the side that is NOT retreating
	var dugtrio: card_object = null
	if is_retreating_opponent:
		# Opponent is retreating, check player's side for Dugtrio
		var player_all: Array = []
		if main.player_active_pokemon != null:
			player_all.append(main.player_active_pokemon)
		player_all.append_array(main.player_bench)
		for p in player_all:
			for ability in p.metadata.get("abilities", []):
				if ability.get("name", "") == "Sinkhole":
					dugtrio = p
					break
			if dugtrio != null:
				break
	else:
		# Player is retreating, check opponent's side for Dugtrio
		var opp_all: Array = []
		if main.opponent_active_pokemon != null:
			opp_all.append(main.opponent_active_pokemon)
		opp_all.append_array(main.opponent_bench)
		for p in opp_all:
			for ability in p.metadata.get("abilities", []):
				if ability.get("name", "") == "Sinkhole":
					dugtrio = p
					break
			if dugtrio != null:
				break
	
	if dugtrio == null:
		return
	if is_power_blocked_by_status(dugtrio):
		return
	if is_toxic_gas_active() or main.goop_gas_active:
		return

	# Dugtrio's controller (Sinkhole owner) flips — opposite of retreating side.
	var coin = await main.flip_coin(false, not is_retreating_opponent)
	if not coin:
		# Tails: 20 damage to retreating pokemon (no W/R)
		retreating_pokemon.current_hp = max(0, retreating_pokemon.current_hp - 20)
		main.display_hp_circles_above_align(retreating_pokemon, is_retreating_opponent)
		await main.show_message("SINKHOLE! 20 DAMAGE TO " + retreating_pokemon.metadata.get("name", "").to_upper() + "!")
		if main._should_bail(): return
		await main.check_all_knockouts()
		if main._should_bail(): return
	else:
		await main.show_message("SINKHOLE: HEADS! NO DAMAGE!")
		if main._should_bail(): return

# --- SNEAK ATTACK: When Dark Golbat played from hand, 10 damage to chosen opponent Pokemon ---
func trigger_sneak_attack(golbat: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	
	var all_targets: Array = []
	if is_opponent:
		if main.player_active_pokemon != null:
			all_targets.append(main.player_active_pokemon)
		all_targets.append_array(main.player_bench)
	else:
		if main.opponent_active_pokemon != null:
			all_targets.append(main.opponent_active_pokemon)
		all_targets.append_array(main.opponent_bench)
	
	if all_targets.size() == 0:
		return
	
	await main.show_message("SNEAK ATTACK!")
	if main._should_bail(): return
	
	var selected: card_object = null
	
	if not is_opponent:
		selected = await main.card_ops.prompt_select_card(all_targets, "CHOOSE POKÉMON FOR SNEAK ATTACK", "Cancel to skip", "SELECT", true)
		if main._should_bail(): return
	else:
		# CPU: prefer a target this ~10 damage (before W/R) can KO, else the biggest threat.
		selected = main.cpu_ai.cpu_pick_snipe_target(all_targets, 10)
	
	if selected == null:
		return
	
	# 10 damage WITH Weakness and Resistance
	var golbat_types = golbat.get_effective_types()
	var result = main.calculate_final_damage(10, golbat_types, selected)
	selected.current_hp = max(0, selected.current_hp - result["damage"])
	
	var is_target_opp = !is_opponent
	main.display_hp_circles_above_align(selected, is_target_opp)
	await main.show_message("SNEAK ATTACK: " + str(result["damage"]) + " DAMAGE TO " + selected.metadata.get("name", "").to_upper() + "!")
	if main._should_bail(): return
	
	await main.check_all_knockouts()
	if main._should_bail(): return

# The player chooses from slot buttons; the CPU (which can't see them either) picks at random.
func _choose_face_down_prize(prizes: Array, chooser_is_opp: bool, message: String) -> int:
	var slots: Array = []
	for i in range(prizes.size()):
		if not prizes[i].prize_face_up:
			slots.append(i)
	if slots.is_empty():
		return -1
	if chooser_is_opp or slots.size() == 1:
		return slots[randi() % slots.size()]
	var labels: Array = []
	for i in slots:
		labels.append("PRIZE " + str(i + 1))
	var pick = await main.trainer_effects.prompt_option_buttons(message, labels)
	return slots[clampi(pick, 0, slots.size() - 1)]

# Surge's Treaty...).
func _choose_prize_slot(count: int, message: String) -> int:
	if count <= 1:
		return 0
	var labels: Array = []
	for i in range(count):
		labels.append("PRIZE " + str(i + 1))
	var pick = await main.trainer_effects.prompt_option_buttons(message, labels)
	return clampi(pick, 0, count - 1)

# --- FINAL BEAM: When Dark Gyarados is KO'd, flip heads = 20×Water Energy damage to attacker ---
func check_final_beam(gyarados: card_object, attacker: card_object, is_gyarados_opponent: bool) -> void:
	if gyarados == null or attacker == null:
		return
	
	var has_final_beam = false
	for ability in gyarados.metadata.get("abilities", []):
		if ability.get("name", "") == "Final Beam":
			has_final_beam = true
			break
	
	if not has_final_beam:
		return
	if is_power_blocked_by_status(gyarados):
		return
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	
	# Count Water Energy
	var water_count = 0
	for e in gyarados.attached_energies:
		var provided = main.get_energy_provided_by_card(e)
		if "Water" in provided:
			water_count += 1
	
	if water_count == 0:
		return

	# Gyarados (Final Beam) owner flips on its own KO.
	var coin = await main.flip_coin(false, is_gyarados_opponent)
	if coin:
		var damage = 20 * water_count
		# Apply with W/R
		var gyarados_types = gyarados.metadata.get("types", ["Colorless"])
		var result = main.calculate_final_damage(damage, gyarados_types, attacker)
		attacker.current_hp = max(0, attacker.current_hp - result["damage"])
		main.display_hp_circles_above_align(attacker, !is_gyarados_opponent)
		await main.show_message("FINAL BEAM! " + str(result["damage"]) + " DAMAGE TO " + attacker.metadata.get("name", "").to_upper() + "!")
		if main._should_bail(): return
	else:
		await main.show_message("FINAL BEAM: TAILS! NO EFFECT!")
		if main._should_bail(): return

# --- SUMMON MINIONS: When Dark Dragonite played from hand, search deck for up to 2 basics ---
func trigger_summon_minions(dragonite: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var bench = main.opponent_bench if is_opponent else main.player_bench
	
	if bench.size() >= main.get_max_bench_size():
		await main.show_message("BENCH IS FULL! CAN'T SUMMON MINIONS!")
		if main._should_bail(): return
		return
	
	var basics: Array = []
	for card in deck:
		if main.is_basic_pokemon(card):
			basics.append(card)
	
	if basics.size() == 0:
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "NO BASIC POKÉMON IN DECK!")
		if main._should_bail(): return
		return
	
	await main.show_message("SUMMON MINIONS!")
	if main._should_bail(): return
	
	var picks_remaining = min(2, main.get_max_bench_size() - bench.size())
	var player_picks: Array = []
	if not is_opponent:
		player_picks = await main.card_ops.prompt_select_cards(deck.filter(func(c): return main.is_basic_pokemon(c)), 0, picks_remaining,
			"SUMMON MINIONS", "Choose up to " + str(picks_remaining) + " Basic Pokémon for your Bench", "BENCH")
		if main._should_bail(): return

	main.card_ops.begin_bench_batch()   # MATCH CRIES: one at a time, each cries, one message for all
	for i in range(picks_remaining):
		var remaining_basics: Array = []
		for card in deck:
			if main.is_basic_pokemon(card):
				remaining_basics.append(card)
		if remaining_basics.size() == 0:
			break
		
		var pick: card_object = null
		
		if not is_opponent:
			if i >= player_picks.size():
				break
			pick = player_picks[i]
		else:
			pick = main.cpu_ai.cpu_search_deck_for_best_pokemon(remaining_basics)
			if pick == null:
				pick = remaining_basics[0]
		
		if pick != null:
			deck.erase(pick)
			main.card_ops.place_on_bench(pick, is_opponent)

		if bench.size() >= main.get_max_bench_size():
			break
	main.update_deck_icon(is_opponent)
	var sm_placed: Array = await main.card_ops.end_bench_batch()
	if main._should_bail(): return

	deck.shuffle()
	main.display_pokemon(is_opponent)
	main.update_deck_icon(is_opponent)
	if sm_placed.is_empty():
		await main.show_message("NO POKÉMON WERE SUMMONED!")
	else:
		await main.card_ops.show_bench_added(sm_placed)
	if main._should_bail(): return

# --- REEL IN: When Dark Slowbro played from hand, retrieve up to 3 Pokemon/Evolution from discard ---
func trigger_reel_in(slowbro: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var hand = main.opponent_hand if is_opponent else main.player_hand
	
	var valid: Array = []
	for card in discard:
		var supertype = card.metadata.get("supertype", "")
		var subtypes = card.metadata.get("subtypes", [])
		if supertype == "Pokémon":
			valid.append(card)
	
	if valid.size() == 0:
		await main.show_message("NO POKÉMON IN DISCARD!")
		if main._should_bail(): return
		return
	
	await main.show_message("REEL IN!")
	if main._should_bail(): return
	
	var max_picks = min(3, valid.size())
	var chosen: Array = []
	
	if not is_opponent:
		chosen = await main.card_ops.prompt_select_cards(valid, 0, max_picks, "REEL IN", "Choose up to " + str(max_picks) + " cards", "SELECT")
		if main._should_bail(): return
	else:
		# CPU picks evolution cards first
		valid.sort_custom(func(a, b):
			var a_is_evo = "Stage" in str(a.metadata.get("subtypes", []))
			var b_is_evo = "Stage" in str(b.metadata.get("subtypes", []))
			return a_is_evo and not b_is_evo
		)
		for i in range(max_picks):
			chosen.append(valid[i])
	
	for card in chosen:
		discard.erase(card)
		card.current_location = "hand"
		hand.append(card)
		await main.card_ops.fly_card(card, "discard", "hand", is_opponent, -1, {})
	
	main.refresh_hand_display(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("RETRIEVED " + str(chosen.size()) + " CARD(S) FROM DISCARD!")
	if main._should_bail(): return

# --- EVOLUTIONARY LIGHT (Dark Dragonair): Search deck for Evolution, put in hand ---
func power_evolutionary_light(pokemon: card_object) -> void:
	if is_power_blocked_by_status(pokemon):
		await main.show_message("POWER BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("POWER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	var deck = main.player_deck
	var evolutions: Array = []
	for card in deck:
		var subtypes = card.metadata.get("subtypes", [])
		if card.metadata.get("supertype", "") == "Pokémon" and ("Stage 1" in subtypes or "Stage 2" in subtypes):
			evolutions.append(card)
	
	if evolutions.size() == 0:
		pokemon.power_used_this_turn = true
		await main.card_ops.reveal_nothing_fits(false, deck, "NO EVOLUTION CARDS IN DECK!")
		if main._should_bail(): return
		return
	
	pokemon.power_used_this_turn = true
	
	var selected = await main.card_ops.prompt_select_card(evolutions, "CHOOSE AN EVOLUTION CARD", "", "SELECT", false, true)
	if main._should_bail(): return
	
	if selected == null:
		pokemon.power_used_this_turn = false
		return
	
	deck.erase(selected)
	selected.current_location = "hand"
	main.player_hand.append(selected)
	await main.card_ops.fly_card(selected, "deck", "hand", false, -1, {})
	deck.shuffle()
	
	main.refresh_hand_display(false)
	main.update_deck_icon(false)
	await main.show_message("ADDED " + selected.metadata.get("name", "").to_upper() + " TO HAND!")
	if main._should_bail(): return

# --- POLLEN STENCH (Dark Gloom): Flip, heads=defender confused, tails=self confused ---
func power_pollen_stench(pokemon: card_object) -> void:
	if is_power_blocked_by_status(pokemon):
		await main.show_message("POWER BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("POWER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	pokemon.power_used_this_turn = true
	# Player-activated Power — player flips.
	var coin = await main.flip_coin(false, false)

	if coin:
		var defender = main.opponent_active_pokemon
		if defender != null:
			main.card_ops.apply_status(defender, "Confused", true)
			await main.show_message("HEADS! " + defender.metadata.get("name", "").to_upper() + " IS NOW CONFUSED!")
			if main._should_bail(): return
	else:
		var active = main.player_active_pokemon
		if active != null:
			main.card_ops.apply_status(active, "Confused", false)
			await main.show_message("TAILS! " + active.metadata.get("name", "").to_upper() + " IS NOW CONFUSED!")
			if main._should_bail(): return

# --- MATTER EXCHANGE (Dark Kadabra): Discard 1 from hand, draw 1 ---
func power_matter_exchange(pokemon: card_object) -> void:
	if is_power_blocked_by_status(pokemon):
		await main.show_message("POWER BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("POWER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	if main.player_hand.size() == 0:
		await main.show_message("NO CARDS IN HAND TO DISCARD!")
		if main._should_bail(): return
		return
	
	if main.player_deck.size() == 0:
		await main.show_message("NO CARDS IN DECK TO DRAW!")
		if main._should_bail(): return
		return
	
	pokemon.power_used_this_turn = true
	
	# Player selects card to discard
	var selected = await main.card_ops.prompt_select_card(main.player_hand, "CHOOSE A CARD TO DISCARD", "", "DISCARD", false)
	if main._should_bail(): return

	if selected == null:
		pokemon.power_used_this_turn = false
		return
	
	var me_r: Dictionary = main.card_ops.capture_rect(selected, "hand", false)
	main.player_hand.erase(selected)
	selected.current_location = "discard"
	main.player_discard_pile.append(selected)
	main.refresh_hand_display(false)
	await main.card_ops.fly_card(selected, "hand", "discard", false, -1, me_r)
	if main._should_bail(): return
	main.update_discard_pile_display(false)
	
	await main.card_ops.draw_n(false, 1)
	if main._should_bail(): return
	await main.show_message("MATTER EXCHANGE: DISCARDED 1, DREW 1!")
	if main._should_bail(): return

# --- GATHER FIRE (Charmander): Move 1 Fire Energy from another Pokemon to self ---
func power_gather_fire(pokemon: card_object) -> void:
	if is_power_blocked_by_status(pokemon):
		await main.show_message("POWER BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("POWER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	# Find other pokemon with Fire Energy
	var sources: Array = []
	var all_pokemon: Array = []
	if main.player_active_pokemon != null:
		all_pokemon.append(main.player_active_pokemon)
	all_pokemon.append_array(main.player_bench)
	
	for p in all_pokemon:
		if p == pokemon:
			continue
		for e in p.attached_energies:
			if _is_basic_energy_of(e, "Fire"):
				sources.append(p)
				break
	
	if sources.size() == 0:
		await main.show_message("NO OTHER POKÉMON WITH FIRE ENERGY!")
		if main._should_bail(): return
		return
	
	pokemon.power_used_this_turn = true
	
	# Player chooses source
	var source = await main.card_ops.prompt_select_card(sources, "CHOOSE POKÉMON TO TAKE FIRE ENERGY FROM", "", "SELECT", false)
	if main._should_bail(): return

	if source == null:
		pokemon.power_used_this_turn = false
		return
	
	# Move 1 Fire Energy
	for e in source.attached_energies:
		if _is_basic_energy_of(e, "Fire"):
			var _emr_3529: Dictionary = main.card_ops.capture_rect(e, "attached", false)
			source.attached_energies.erase(e)
			pokemon.attached_energies.append(e)
			await main.card_ops.fly_attach(e, "attached", _emr_3529)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			break
	
	main.display_pokemon(false)
	main.display_active_pokemon_energies(false)
	await main.show_message("GATHERED FIRE ENERGY FROM " + source.metadata.get("name", "").to_upper() + "!")
	if main._should_bail(): return

# --- LONG-DISTANCE HYPNOSIS (Drowzee): Flip, heads=defender asleep, tails=self asleep ---
func power_long_distance_hypnosis(pokemon: card_object) -> void:
	if is_power_blocked_by_status(pokemon):
		await main.show_message("POWER BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("POWER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	pokemon.power_used_this_turn = true
	# Player-activated Power — player flips.
	var coin = await main.flip_coin(false, false)

	if coin:
		var defender = main.opponent_active_pokemon
		if defender != null:
			main.card_ops.apply_status(defender, "Asleep", true)
			await main.show_message("HEADS! " + defender.metadata.get("name", "").to_upper() + " IS NOW ASLEEP!")
			if main._should_bail(): return
	else:
		var active = main.player_active_pokemon
		if active != null:
			main.card_ops.apply_status(active, "Asleep", false)
			await main.show_message("TAILS! " + active.metadata.get("name", "").to_upper() + " IS NOW ASLEEP!")
			if main._should_bail(): return

# --- TRICKERY (Rattata): Switch 1 prize with top of deck ---
## Call BEFORE swapping the arrays (it measures the Prize's real slot), then refresh the prizes and deck icon.
func animate_prize_deck_swap(is_opponent: bool, prize_idx: int) -> void:
	var cont: Container = main.opponent_prize_container if is_opponent else main.player_prize_container
	var deck_icon: Control = main.opponent_deck_icon if is_opponent else main.player_deck_icon
	var back: Texture2D = main.opponent_card_back_texture if is_opponent else main.card_back_texture
	if prize_idx < 0 or prize_idx >= cont.get_child_count() or back == null:
		return
	var slot: Control = cont.get_child(prize_idx)
	var p_pos: Vector2 = slot.global_position
	var p_size: Vector2 = slot.size
	var d_pos: Vector2 = deck_icon.global_position
	var d_size: Vector2 = deck_icon.size
	slot.modulate.a = 0.0   # the slot is "empty" while its card is in the air
	await main.animate_card_a_to_b(deck_icon, deck_icon, 0.3, back, p_size, d_size, d_pos, false, p_pos)
	if main._should_bail(): return
	await main.animate_card_a_to_b(deck_icon, cont, 0.3, back, d_size, p_size, p_pos, false, d_pos)
	if is_instance_valid(slot):
		slot.modulate.a = 1.0

func power_trickery(pokemon: card_object) -> void:
	if is_power_blocked_by_status(pokemon):
		await main.show_message("POWER BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("POWER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	
	if main.player_deck.size() == 0:
		await main.show_message("NO CARDS IN DECK!")
		if main._should_bail(): return
		return
	
	if main.player_prize_cards.size() == 0:
		await main.show_message("NO PRIZE CARDS!")
		if main._should_bail(): return
		return
	
	pokemon.power_used_this_turn = true
	
	var prize_idx = await _choose_prize_slot(main.player_prize_cards.size(), "TRICKERY: SWAP WHICH PRIZE WITH THE TOP OF YOUR DECK?")
	if main._should_bail(): return
	var selected_prize = main.player_prize_cards[prize_idx]

	# Swap with top of deck
	var top_deck = main.player_deck[0]
	await animate_prize_deck_swap(false, prize_idx)
	if main._should_bail(): return

	main.player_prize_cards[prize_idx] = top_deck
	main.player_deck[0] = selected_prize

	main.display_prize_cards(false)
	main.update_deck_icon(false)
	await main.show_message("TRICKERY: SWAPPED PRIZE WITH TOP OF DECK!")
	if main._should_bail(): return

# --- STICKY GOO (Dark Muk): Check for +2 retreat cost ---
func get_sticky_goo_cost(is_opponent: bool) -> int:
	# Sticky Goo: opponent pays 2 more to retreat if Dark Muk is their opponent's active
	# "As long as Dark Muk is your Active Pokémon"
	var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if opp_active == null:
		return 0
	for ability in opp_active.metadata.get("abilities", []):
		if ability.get("name", "") == "Sticky Goo":
			if not is_power_blocked_by_status(opp_active) and not is_toxic_gas_active() and not main.goop_gas_active:
				return 2
	return 0

# --- FRENZY (Dark Primeape): +30 damage when confused ---
func check_frenzy_bonus(attacker: card_object) -> int:
	if attacker == null:
		return 0
	if attacker.special_condition != "Confused":
		return 0
	for ability in attacker.metadata.get("abilities", []):
		if ability.get("name", "") == "Frenzy":
			if not is_toxic_gas_active() and not main.goop_gas_active:
				return 30
	return 0

######################################################################################################################################################
######################################################## GYM1 (GYM HEROES) POWERS AND BODIES ########################################################
######################################################################################################################################################

# Returns true if `pokemon` carries the named ability AND the ability is currently usable.
func _power_active_on(pokemon: card_object, power_name: String, works_through_status: bool = false) -> bool:
	if pokemon == null or pokemon.current_hp <= 0:
		return false
	if is_toxic_gas_active() or main.goop_gas_active:
		return false
	if pokemon.power_disabled_until_end_of_next_turn:
		return false
	var has_it: bool = false
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == power_name:
			has_it = true
			break
	if not has_it:
		return false
	if not works_through_status and is_power_blocked_by_status(pokemon):
		return false
	return true

# Helper: locate a Pokemon Power on a side by ability name.
func _find_pokemon_with_power_on_side(power_name: String, is_opponent: bool) -> card_object:
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if active != null:
		for ab in active.metadata.get("abilities", []):
			if ab.get("name", "") == power_name:
				return active
	for bp in bench:
		for ab in bp.metadata.get("abilities", []):
			if ab.get("name", "") == power_name:
				return bp
	return null

# --- gym1-2 Brock's Rhydon — Bench Guard --- When a benched Pokemon on Rhydon's side takes damage,
# owner may redirect 10 of that damage to Rhydon.
func check_bench_guard(damaged_pokemon: card_object, damage: int, owner_is_opp: bool) -> int:
	if damaged_pokemon == null or damage <= 0:
		return damage
	# Find a benched Brock's Rhydon on the SAME side as the damaged pokemon
	var bench = main.opponent_bench if owner_is_opp else main.player_bench
	if damaged_pokemon not in bench:
		return damage
	var rhydon: card_object = null
	for bp in bench:
		if bp == damaged_pokemon:
			continue
		if _power_active_on(bp, "Bench Guard", false):
			rhydon = bp
			break
	if rhydon == null:
		return damage
	# Player opt-in vs CPU automatic
	var redirect: bool = false
	if owner_is_opp:
		# CPU: redirect if Rhydon has enough HP buffer (more than 20) and the bench pokemon is more valuable
		if rhydon.current_hp > 20:
			redirect = true
	else:
		redirect = await main.trainer_effects.gym1_prompt_yes_no(rhydon, "BENCH GUARD", \
			rhydon.metadata.get("name", "") + " may take 10 damage instead?", "REDIRECT", "DECLINE")
		if main._should_bail(): return damage
	if not redirect:
		return damage
	# Redirect 10 to Rhydon (capped at the actual damage)
	var redirected: int = min(10, damage)
	rhydon.current_hp = max(0, rhydon.current_hp - redirected)
	main.display_hp_circles_above_align(rhydon, owner_is_opp)
	await main.show_message("BENCH GUARD: " + rhydon.metadata.get("name", "").to_upper() + " TOOK " + str(redirected) + " DAMAGE INSTEAD!")
	if main._should_bail(): return damage - redirected
	return damage - redirected

# --- gym1-5 Erika's Vileplume — Pollen Defense --- When an attack damages Vileplume (your Active),
# flip; heads -> opponent's Active becomes Confused.
func check_pollen_defense(damaged_pokemon: card_object, attacker: card_object, is_damaged_opp: bool) -> void:
	if damaged_pokemon == null or attacker == null:
		return
	if damaged_pokemon != (main.opponent_active_pokemon if is_damaged_opp else main.player_active_pokemon):
		return
	if not _power_active_on(damaged_pokemon, "Pollen Defense", true):
		return
	var defender_is_player: bool = not is_damaged_opp
	var coin = await main.flip_coin(false, is_damaged_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("POLLEN DEFENSE: TAILS!")
		return
	if attacker.special_condition == "Confused":
		await main.show_message("POLLEN DEFENSE: " + attacker.metadata.get("name", "").to_upper() + " IS ALREADY CONFUSED!")
		return
	if attacker.is_bench_token:
		return
	# Snorlax Thick Skinned check
	for ab in attacker.metadata.get("abilities", []):
		if ab.get("name", "") == "Thick Skinned" and not is_toxic_gas_active():
			await main.show_message("THICK SKINNED PREVENTS CONFUSION!")
			return
	main.card_ops.apply_status(attacker, "Confused", not is_damaged_opp)
	await main.show_message("POLLEN DEFENSE: " + attacker.metadata.get("name", "").to_upper() + " IS NOW CONFUSED!")
	if main._should_bail(): return

# --- gym1-8 Lt.
func power_energy_charge(magneton: card_object) -> void:
	if magneton == null:
		return
	# Surge's Magneton is your Active Pokémon" — the player could use it from the Bench.
	if magneton != main.player_active_pokemon and magneton != main.opponent_active_pokemon:
		await main.show_message("ENERGY CHARGE ONLY WORKS WHILE LT. SURGE'S MAGNETON IS ACTIVE!")
		return
	var is_opp: bool = (magneton == main.opponent_active_pokemon)
	# Build list of sources (any of your other pokemon that has a Lightning energy)
	var sources: Array = []
	var bench = main.opponent_bench if is_opp else main.player_bench
	for bp in bench:
		if bp == magneton:
			continue
		for e in bp.attached_energies:
			if _is_basic_energy_of(e, "Lightning"):
				sources.append(bp)
				break
	if sources.size() == 0:
		if not is_opp:
			await main.show_message("NO LIGHTNING ENERGY ON YOUR OTHER POKEMON!")
		return
	var source: card_object = null
	if is_opp:
		var best_sur := 0
		for sp in sources:
			var sur = _cpu_type_surplus(sp, "Lightning")
			if sur > best_sur:
				best_sur = sur
				source = sp
		if source == null:
			return
	else:
		if sources.size() == 1:
			source = sources[0]
		else:
			source = await main.card_ops.prompt_select_card(sources, "ENERGY CHARGE", "Choose a Pokemon to take Lightning Energy from", "SELECT", true)
			if main._should_bail(): return
		if source == null:
			return
	# Move one Lightning energy
	var moved: card_object = null
	for e in source.attached_energies:
		if _is_basic_energy_of(e, "Lightning"):
			moved = e
			break
	if moved == null:
		return
	var _emr_3819: Dictionary = main.card_ops.capture_rect(moved, "attached", false)
	source.attached_energies.erase(moved)
	magneton.attached_energies.append(moved)
	await main.card_ops.fly_attach(moved, "attached", _emr_3819)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("ENERGY CHARGE: MOVED LIGHTNING ENERGY TO " + magneton.metadata.get("name", "").to_upper() + "!")
	if main._should_bail(): return
	# Energy Charge is multi-use per turn — DO NOT set power_used_this_turn

# --- gym1-10 Misty's Tentacruel — Flee --- After damage hits Tentacruel as Active, owner may switch with
# a bench pokemon to prevent other effects.
func check_flee(damaged_pokemon: card_object, is_damaged_opp: bool) -> bool:
	if damaged_pokemon == null or damaged_pokemon.current_hp <= 0:
		return false
	if damaged_pokemon != (main.opponent_active_pokemon if is_damaged_opp else main.player_active_pokemon):
		return false
	if not _power_active_on(damaged_pokemon, "Flee", false):
		return false
	var bench = main.opponent_bench if is_damaged_opp else main.player_bench
	if bench.size() == 0:
		return false
	var do_flee: bool = false
	if is_damaged_opp:
		# CPU: flee if HP is critical or there's a healthier replacement
		var hp_pct = float(damaged_pokemon.current_hp) / max(1, damaged_pokemon.get_max_hp())
		if hp_pct <= 0.4:
			do_flee = true
	else:
		do_flee = await main.trainer_effects.gym1_prompt_yes_no(damaged_pokemon, "FLEE", \
			"Switch " + damaged_pokemon.metadata.get("name", "") + " with a bench Pokemon?", "FLEE", "STAY")
		if main._should_bail(): return false
	if not do_flee:
		return false
	# Choose replacement
	var replacement: card_object = null
	if is_damaged_opp:
		replacement = main.cpu_ai.pick_best_bench_replacement(bench, main.player_active_pokemon, main.cpu_ai.get_cpu_evaluation())
		if replacement == null:
			replacement = bench[0]
	else:
		if bench.size() == 1:
			replacement = bench[0]
		else:
			replacement = await main.card_ops.prompt_select_card(bench, "FLEE", "Choose a bench Pokemon to switch to", "SELECT", false)
			if main._should_bail(): return false
		if replacement == null:
			return false
	await main.animate_retreat(damaged_pokemon, replacement, [], is_damaged_opp, true)
	if main._should_bail(): return true
	return true

# --- gym1-12 Rocket's Moltres — Rebirth --- When Moltres is KO'd, owner
# may return it to hand instead of discarding.
func check_rebirth(pokemon: card_object, is_opp: bool) -> bool:
	if pokemon == null:
		return false
	# Look for the Rebirth ability
	var has_it: bool = false
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Rebirth":
			has_it = true
			break
	if not has_it:
		return false
	# Blocked by status / toxic gas
	if pokemon.special_condition in ["Paralyzed", "Asleep", "Confused"]:
		return false
	if is_toxic_gas_active() or main.goop_gas_active:
		return false
	var do_rebirth: bool = false
	if is_opp:
		do_rebirth = true  # CPU always rebirths
	else:
		do_rebirth = await main.trainer_effects.gym1_prompt_yes_no(pokemon, "REBIRTH", \
			"Return " + pokemon.metadata.get("name", "") + " to your hand instead of discarding?", "REBIRTH", "DISCARD")
		if main._should_bail(): return false
	if not do_rebirth:
		return false
	# Return Moltres to hand (attached cards/energies/pre-evos all go to discard)
	var discard_pile = main.opponent_discard_pile if is_opp else main.player_discard_pile
	for e in pokemon.attached_energies:
		e.current_location = "discard"
		discard_pile.append(e)
		await main.card_ops.fly_card(e, "attached", "discard", is_opp, -1, {})
	pokemon.attached_energies.clear()
	for c in pokemon.attached_cards:
		c.current_location = "discard"
		discard_pile.append(c)
		await main.card_ops.fly_card(c, "attached", "discard", is_opp, -1, {})
	pokemon.attached_cards.clear()
	for pre in pokemon.attached_pre_evolutions:
		pre.current_location = "discard"
		discard_pile.append(pre)
		await main.card_ops.fly_card(pre, "attached", "discard", is_opp, -1, {})
	main.card_ops.release_special_forms(pokemon, is_opp, "discard")
	pokemon.attached_pre_evolutions.clear()
	pokemon.current_hp = pokemon.get_max_hp()
	pokemon.special_condition = ""
	pokemon.is_poisoned = false
	pokemon.is_burned = false
	pokemon.pluspower_count = 0
	pokemon.defender_count = 0
	pokemon.defender_turns_remaining = -1
	pokemon.current_location = "hand"
	var hand = main.opponent_hand if is_opp else main.player_hand
	hand.append(pokemon)
	await main.card_ops.fly_card(pokemon, "play", "hand", is_opp)
	main.refresh_hand_display(is_opp)
	main.update_discard_pile_display(is_opp)
	await main.show_message("REBIRTH: " + pokemon.metadata.get("name", "").to_upper() + " RETURNED TO HAND!")
	if main._should_bail(): return true
	return true

# --- gym1-26 Erika's Victreebel — Fragrance Trap ---
# Once/turn: flip; heads, switch one of opponent's bench with their Active.
func power_fragrance_trap(victreebel: card_object) -> void:
	if victreebel == null or victreebel.power_used_this_turn:
		return
	var is_opp: bool = (victreebel == main.opponent_active_pokemon or victreebel in main.opponent_bench)
	var opp_bench = main.player_bench if is_opp else main.opponent_bench
	if opp_bench.size() == 0:
		if not is_opp:
			await main.show_message("OPPONENT HAS NO BENCHED POKEMON!")
		return
	if await main.trainer_effects.switch_blocked(not is_opp):
		return
	victreebel.power_used_this_turn = true
	# Owner flips
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("FRAGRANCE TRAP: TAILS!")
		return
	# Choose opponent's bench pokemon to bring up
	var target: card_object = null
	if is_opp:
		target = main.cpu_ai.cpu_pick_gust_target(main.player_bench, main.cpu_ai.cpu_best_damage_vs_any(), main.opponent_active_pokemon)
	else:
		target = await main.card_ops.prompt_select_card(opp_bench, "FRAGRANCE TRAP", "Choose an opponent bench Pokemon to bring up", "SELECT", false)
		if main._should_bail(): return
	if target == null:
		return
	# Swap target with opponent's Active
	var opp_active_var = "player_active_pokemon" if is_opp else "opponent_active_pokemon"
	var old_active = main.player_active_pokemon if is_opp else main.opponent_active_pokemon
	if old_active == null:
		return
	await main.animate_retreat(old_active, target, [], not is_opp, true)
	if main._should_bail(): return

# --- gym1-29 Misty's Cloyster — Shell Armor --- Passive: -10
# damage (after W/R).
func apply_shell_armor(defender: card_object, damage: int) -> int:
	if defender == null or damage <= 0:
		return damage
	if not _power_active_on(defender, "Shell Armor", false):
		return damage
	var reduced: int = max(0, damage - 10)
	return reduced

# --- gym1-33 Rocket's Snorlax — Restless Sleep --- If opp's attack damages Snorlax while Snorlax is Asleep, deal 20 to attacker.
func check_restless_sleep(damaged_pokemon: card_object, attacker: card_object, is_damaged_opp: bool) -> void:
	if damaged_pokemon == null or attacker == null:
		return
	if damaged_pokemon.special_condition != "Asleep":
		return
	# Card-side check
	var has_it: bool = false
	for ab in damaged_pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Restless Sleep":
			has_it = true
			break
	if not has_it:
		return
	if is_power_blocked(damaged_pokemon, true) or attacker == damaged_pokemon:
		return
	attacker.current_hp = max(0, attacker.current_hp - 20)
	var attacker_is_opp: bool = not is_damaged_opp
	main.display_hp_circles_above_align(attacker, attacker_is_opp)
	var label_pos = Vector2(1030, 300) if attacker_is_opp else Vector2(530, 300)
	main.show_floating_label("-20HP", label_pos, Color.RED, true)
	await main.show_message("RESTLESS SLEEP: " + attacker.metadata.get("name", "").to_upper() + " TOOK 20 DAMAGE!")
	if main._should_bail(): return

# --- gym1-42 Erika's Dratini — Strange Barrier ---
# When a Basic Pokemon attack (any side, including own) does ≥20 to Dratini (after W/R), reduce to 10.
func apply_strange_barrier(defender: card_object, attacker: card_object, damage: int) -> int:
	if defender == null or attacker == null or damage < 20:
		return damage
	if not _power_active_on(defender, "Strange Barrier", false):
		return damage
	# Attacker must be a Basic Pokemon (Stage 1/2 attackers are NOT capped)
	var subtypes = attacker.metadata.get("subtypes", [])
	if "Basic" not in subtypes:
		return damage
	return 10

# --- gym1-47 Erika's Oddish — Photosynthesis --- All
# attached energy provides Grass.
func is_photosynthesis_active(pokemon: card_object) -> bool:
	if pokemon == null:
		return false
	if is_toxic_gas_active() or main.goop_gas_active:
		return false
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Photosynthesis":
			return true
	return false

# --- gym1-65 Blaine's Vulpix — Natural Healing ---
# Once/turn: remove 1 damage counter (10 HP).
func power_natural_healing(vulpix: card_object) -> void:
	if vulpix == null or vulpix.power_used_this_turn:
		return
	var max_hp = vulpix.get_max_hp()
	if vulpix.current_hp >= max_hp:
		if not (vulpix == main.opponent_active_pokemon or vulpix in main.opponent_bench):
			await main.show_message(vulpix.metadata.get("name", "").to_upper() + " HAS NO DAMAGE TO HEAL!")
		return
	var is_opp: bool = (vulpix == main.opponent_active_pokemon or vulpix in main.opponent_bench)
	# MATCH EFFECTS: no_healing / healing_multiplier gate (don't consume the power if blocked)
	var rule_heal = main.match_effects.modify_heal_amount(10, is_opp)
	if rule_heal <= 0:
		if not is_opp:
			await main.show_message("SPECIAL MATCH RULE: HEALING IS BLOCKED!")
		return
	vulpix.power_used_this_turn = true
	var actual_heal = min(rule_heal, max_hp - vulpix.current_hp)
	vulpix.current_hp = min(max_hp, vulpix.current_hp + rule_heal)
	main.display_hp_circles_above_align(vulpix, is_opp)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
	await main.show_message("NATURAL HEALING: " + vulpix.metadata.get("name", "").to_upper() + " HEALED " + str(actual_heal) + " HP!")
	if main._should_bail(): return

######################################################################################################################################################
######################################################## GYM2 (GYM CHALLENGE) POWERS AND BODIES #####################################################
######################################################################################################################################################

# --- gym2-3 Brock's Ninetales — Shapeshift --- Active: attach Evolution card from hand; Ninetales uses that card's
# attacks instead of its own.
func _cpu_pick_shapeshift_form(ninetales: card_object) -> card_object:
	if ninetales == null or ninetales.shapeshift_form_card != null:
		return null
	var own_best := 0
	for atk in ninetales.metadata.get("attacks", []):
		if main.cpu_ai.get_unmet_energy_count(atk, ninetales) == 0:
			own_best = max(own_best, main.attack_effects.parse_attack_base_damage(atk))
	var dmg_on: int = ninetales.get_max_hp() - ninetales.current_hp
	var foe_types: Array = main.player_active_pokemon.get_effective_types() if main.player_active_pokemon != null else []
	var chosen: card_object = null
	var best_s := float(own_best)
	for ev in main.opponent_hand:
		var sts = ev.metadata.get("subtypes", [])
		if ev.metadata.get("supertype", "").to_lower() not in ["pokémon", "pokemon"] or not ("Stage 1" in sts or "Stage 2" in sts):
			continue
		if not main.get_valid_evolution_targets(ev, true).is_empty():
			continue
		if ev.get_max_hp() <= dmg_on:
			continue   # the form would be Knocked Out by the damage already on Ninetales
		var weak := 0.0
		for w in ev.metadata.get("weaknesses", []):
			if w.get("type", "") in foe_types: weak = 15.0
		for atk in ev.metadata.get("attacks", []):
			if main.cpu_ai.get_unmet_energy_count(atk, ninetales) > 0:
				continue
			var s := float(main.attack_effects.parse_attack_base_damage(atk)) - weak
			if s > best_s:
				best_s = s
				chosen = ev
	return chosen

func power_shapeshift(ninetales: card_object) -> void:
	if ninetales == null:
		return
	# If form already attached, decline new attach (card says "attach an Evolution card" — implicit one form at a time per current setup)
	var is_opp: bool = (ninetales == main.opponent_active_pokemon or ninetales in main.opponent_bench)
	var hand = main.opponent_hand if is_opp else main.player_hand
	var evolutions: Array = []
	for c in hand:
		if c.metadata.get("supertype", "").to_lower() != "pokémon" and c.metadata.get("supertype", "").to_lower() != "pokemon":
			continue
		var sts = c.metadata.get("subtypes", [])
		if "Stage 1" in sts or "Stage 2" in sts:
			evolutions.append(c)
	if evolutions.size() == 0:
		if not is_opp:
			await main.show_message("NO EVOLUTION CARDS IN HAND!")
		return
	var chosen: card_object = null
	if is_opp:
		chosen = _cpu_pick_shapeshift_form(ninetales)
		if chosen == null:
			return
	else:
		if evolutions.size() == 1:
			chosen = evolutions[0]
		else:
			chosen = await main.card_ops.prompt_select_card(evolutions, "SHAPESHIFT", "Choose an Evolution card to attach as a form", "SELECT", true)
			if main._should_bail(): return
		if chosen == null:
			return
	# Discard previous form if any (restoring Ninetales first)
	if ninetales.shapeshift_form_card != null:
		var prev_form = ninetales.shapeshift_form_card
		var discard_pile = main.opponent_discard_pile if is_opp else main.player_discard_pile
		_shapeshift_restore(ninetales)
		prev_form.current_location = "discard"
		discard_pile.append(prev_form)
		main.card_ops.fly_card(prev_form, "attached", "discard", is_opp, -1, main.card_ops.capture_rect(ninetales, "play", is_opp))
		main.update_discard_pile_display(is_opp)
	# Attach new form
	hand.erase(chosen)
	chosen.current_location = "attached"
	ninetales.shapeshift_form_card = chosen
	ninetales.shapeshift_form_uid = chosen.uid
	ninetales.shapeshift_form_metadata = chosen.metadata.duplicate(true)
	_shapeshift_apply(ninetales, chosen)
	ninetales.power_used_this_turn = true
	main.display_pokemon(is_opp)
	main.display_hp_circles_above_align(ninetales, is_opp)
	main.refresh_hand_display(is_opp)
	await main.show_message("SHAPESHIFT: " + ninetales.metadata.get("name", "").to_upper() + " IS NOW " + chosen.metadata.get("name", "").to_upper() + "!")
	if main._should_bail(): return

# It keeps its own Pokémon Power (Shapeshift) and its damage counters carry over.
const SHAPESHIFT_FIELDS := ["name", "hp", "types", "weaknesses", "resistances", "retreatCost", "convertedRetreatCost", "attacks"]

func _shapeshift_apply(ninetales: card_object, form: card_object) -> void:
	var counters = ninetales.get_max_hp() - ninetales.current_hp
	var orig := {}
	for k in SHAPESHIFT_FIELDS:
		orig[k] = ninetales.metadata.get(k)
		var v = form.metadata.get(k)
		if v == null:
			ninetales.metadata.erase(k)
		else:
			ninetales.metadata[k] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	ninetales.metadata["_shapeshift_original"] = orig
	ninetales.current_hp = ninetales.get_max_hp() - counters

func _shapeshift_restore(ninetales: card_object) -> void:
	if not ninetales.metadata.has("_shapeshift_original"):
		return
	var counters = ninetales.get_max_hp() - ninetales.current_hp
	var orig: Dictionary = ninetales.metadata["_shapeshift_original"]
	for k in orig:
		if orig[k] == null:
			ninetales.metadata.erase(k)
		else:
			ninetales.metadata[k] = orig[k]
	ninetales.metadata.erase("_shapeshift_original")
	ninetales.current_hp = max(0, ninetales.get_max_hp() - counters)

# Active: discard the attached Shapeshift form (counts as a free action per card text)
func power_shapeshift_discard(ninetales: card_object) -> void:
	if ninetales == null or ninetales.shapeshift_form_card == null:
		return
	var is_opp: bool = (ninetales == main.opponent_active_pokemon or ninetales in main.opponent_bench)
	var prev_form = ninetales.shapeshift_form_card
	var discard_pile = main.opponent_discard_pile if is_opp else main.player_discard_pile
	prev_form.current_location = "discard"
	discard_pile.append(prev_form)
	main.card_ops.fly_card(prev_form, "attached", "discard", is_opp, -1, main.card_ops.capture_rect(ninetales, "play", is_opp))
	_shapeshift_restore(ninetales)
	ninetales.shapeshift_form_card = null
	ninetales.shapeshift_form_uid = ""
	ninetales.shapeshift_form_metadata = {}
	main.update_discard_pile_display(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("SHAPESHIFT FORM DISCARDED!")
	if main._should_bail(): return
	await main.check_all_knockouts()   # losing a bigger form's HP can leave Ninetales with none

# If Ninetales gets Asleep/Confused/Paralyzed, all attached forms are discarded.
func shapeshift_check_status_discard(pokemon: card_object) -> void:
	if pokemon == null or pokemon.shapeshift_form_card == null:
		return
	if pokemon.special_condition in ["Asleep", "Confused", "Paralyzed"]:
		var is_opp: bool = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
		var prev_form = pokemon.shapeshift_form_card
		var discard_pile = main.opponent_discard_pile if is_opp else main.player_discard_pile
		prev_form.current_location = "discard"
		discard_pile.append(prev_form)
		main.card_ops.fly_card(prev_form, "attached", "discard", is_opp, -1, main.card_ops.capture_rect(pokemon, "play", is_opp))
		_shapeshift_restore(pokemon)
		pokemon.shapeshift_form_card = null
		pokemon.shapeshift_form_uid = ""
		pokemon.shapeshift_form_metadata = {}
		main.update_discard_pile_display(is_opp)
		main.display_pokemon(is_opp)
		await main.show_message("SHAPESHIFT FORM DISCARDED DUE TO STATUS!")

# --- gym2-6 Giovanni's Machamp — Fortitude --- When Machamp would be KO'd by an
# opponent's attack, flip; heads, survive with 10 HP.
func check_fortitude(pokemon: card_object) -> bool:
	if pokemon == null or pokemon.current_hp > 0:
		return false
	var has_it: bool = false
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Fortitude":
			has_it = true
			break
	if not has_it:
		return false
	if is_power_blocked_by_status(pokemon):
		return false
	# Owner flips
	var is_opp: bool = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
	var ae = main.attack_effects
	if not ae.is_attack_in_progress() or ae.current_attacker_is_opponent == is_opp:
		return false
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return false
	if not coin:
		await main.show_message("FORTITUDE: TAILS!")
		return false
	pokemon.current_hp = 10
	main.display_hp_circles_above_align(pokemon, is_opp)
	await main.show_message("FORTITUDE: " + pokemon.metadata.get("name", "").to_upper() + " SURVIVED WITH 10 HP!")
	if main._should_bail(): return true
	return true

# --- gym2-8 Giovanni's Persian — Call the Boss ---
# When Persian comes into play from hand, owner may search deck for a Giovanni trainer card.
func trigger_call_the_boss(persian: card_object, is_opp: bool) -> void:
	if persian == null:
		return
	var has_it: bool = false
	for ab in persian.metadata.get("abilities", []):
		if ab.get("name", "") == "Call the Boss":
			has_it = true
			break
	if not has_it:
		return
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var hand = main.opponent_hand if is_opp else main.player_hand
	var giovanni_cards: Array = []
	for c in deck:
		if c.metadata.get("name", "") == "Giovanni":
			giovanni_cards.append(c)
	if giovanni_cards.size() == 0:
		return
	var do_search: bool = false
	if is_opp:
		do_search = true
	else:
		do_search = await main.trainer_effects.gym1_prompt_yes_no(persian, "CALL THE BOSS", \
			"Search deck for a Giovanni trainer card?", "SEARCH", "DECLINE")
		if main._should_bail(): return
	if not do_search:
		return
	# CPU + Player flow: pick the first Giovanni
	var chosen: card_object = giovanni_cards[0]
	if not is_opp and giovanni_cards.size() > 1:
		chosen = await main.card_ops.prompt_select_card(giovanni_cards, "CALL THE BOSS", "Choose a Giovanni card to take", "SELECT", true, true)
		if main._should_bail(): return
		if chosen == null:
			return
	deck.erase(chosen)
	chosen.current_location = "hand"
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "hand", is_opp, -1, {})
	var persian_text: String = main.card_ops.ability_text(persian)
	await main.card_ops.reveal_searched_cards([chosen], is_opp, persian_text)
	if main._should_bail(): return
	deck.shuffle()
	main.refresh_hand_display(is_opp)
	main.update_deck_icon(is_opp)
	await main.show_message("CALL THE BOSS: TOOK GIOVANNI FROM DECK!")
	if main._should_bail(): return

# --- gym2-13 Misty's Gyarados — Rebellion --- When Gyarados attacks, flip 2 coins.
func check_rebellion(attacker: card_object, is_opp: bool) -> bool:
	if attacker == null:
		return false
	var has_it: bool = false
	for ab in attacker.metadata.get("abilities", []):
		if ab.get("name", "") == "Rebellion":
			has_it = true
			break
	if not has_it:
		return false
	if is_toxic_gas_active() or main.goop_gas_active:
		return false
	# Owner flips
	var attacker_is_player: bool = not is_opp
	var c1 = await main.flip_coin(false, is_opp)
	if main._should_bail(): return false
	var c2 = await main.flip_coin(false, is_opp)
	if main._should_bail(): return false
	if c1 or c2:
		await main.show_message("REBELLION: AT LEAST ONE HEADS — ATTACK PROCEEDS!")
		return false
	await main.show_message("REBELLION: TWO TAILS — ATTACK FIZZLES!")
	if main._should_bail(): return true
	# Shuffle Gyarados + attached into deck
	var deck = main.opponent_deck if is_opp else main.player_deck
	for e in attacker.attached_energies:
		e.current_location = "deck"
		deck.append(e)
		await main.card_ops.fly_card(e, "attached", "deck", is_opp, -1, {})
	attacker.attached_energies.clear()
	for c in attacker.attached_cards:
		c.current_location = "deck"
		deck.append(c)
		await main.card_ops.fly_card(c, "attached", "deck", is_opp, -1, {})
	attacker.attached_cards.clear()
	for pre in attacker.attached_pre_evolutions:
		pre.current_location = "deck"
		deck.append(pre)
		await main.card_ops.fly_card(pre, "attached", "deck", is_opp, -1, {})
	main.card_ops.release_special_forms(attacker, is_opp, "deck")
	attacker.attached_pre_evolutions.clear()
	attacker.current_hp = attacker.get_max_hp()
	attacker.special_condition = ""
	attacker.is_poisoned = false
	attacker.is_burned = false
	attacker.pluspower_count = 0
	attacker.defender_count = 0
	attacker.defender_turns_remaining = -1
	attacker.current_location = "deck"
	if attacker == main.opponent_active_pokemon:
		main.opponent_active_pokemon = null
	elif attacker == main.player_active_pokemon:
		main.player_active_pokemon = null
	elif attacker in main.opponent_bench:
		main.opponent_bench.erase(attacker)
	elif attacker in main.player_bench:
		main.player_bench.erase(attacker)
	deck.append(attacker)
	await main.card_ops.fly_card(attacker, "play", "deck", false, int(is_opp), {})
	deck.shuffle()
	main.display_pokemon(is_opp)
	main.update_deck_icon(is_opp)
	await main.show_message("MISTY'S GYARADOS WAS SHUFFLED INTO DECK!")
	if main._should_bail(): return true
	# If Gyarados was the active, post-KO logic triggers (must pick new active)
	if (is_opp and main.opponent_active_pokemon == null) or (not is_opp and main.player_active_pokemon == null):
		await main.handle_post_knockout(is_opp)
	return true

# --- gym2-16 Sabrina's Alakazam — Psylink --- Alakazam always has a copy of every attack of your
# Psychic Pokemon in play, with their original cost.
func get_psylink_attacks(alakazam: card_object, is_alakazam_opp: bool) -> Array:
	var attacks: Array = alakazam.metadata.get("attacks", []).duplicate()
	if not _power_active_on(alakazam, "Psylink", false):
		return attacks
	var own_field: Array = []
	var own_active = main.opponent_active_pokemon if is_alakazam_opp else main.player_active_pokemon
	var own_bench = main.opponent_bench if is_alakazam_opp else main.player_bench
	if own_active != null:
		own_field.append(own_active)
	own_field.append_array(own_bench)
	for p in own_field:
		if p == alakazam:
			continue
		if "Psychic" not in p.metadata.get("types", []):
			continue
		for atk in p.metadata.get("attacks", []):
			attacks.append(atk)
	return attacks

# --- gym2-21 Blaine's Ninetales — Healing Fire --- When a Fire energy is attached
# to Ninetales from hand, remove 1 damage counter.
func check_healing_fire(pokemon: card_object, energy: card_object, is_opp: bool) -> void:
	if pokemon == null or energy == null:
		return
	if not _power_active_on(pokemon, "Healing Fire", false):
		return
	# Energy must provide Fire
	var provided = main.get_energy_provided_by_card(energy)
	if "Fire" not in provided:
		return
	var max_hp = pokemon.get_max_hp()
	if pokemon.current_hp >= max_hp:
		return
	# MATCH EFFECTS: no_healing / healing_multiplier gate
	var rule_heal = main.match_effects.modify_heal_amount(10, is_opp)
	if rule_heal <= 0:
		return
	var actual_heal = min(rule_heal, max_hp - pokemon.current_hp)
	pokemon.current_hp = min(max_hp, pokemon.current_hp + rule_heal)
	main.display_hp_circles_above_align(pokemon, is_opp)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
	await main.show_message("HEALING FIRE: " + pokemon.metadata.get("name", "").to_upper() + " HEALED " + str(actual_heal) + " HP!")
	if main._should_bail(): return

# --- gym2-26 Koga's Muk — Energy Drain --- When an opp attack damages Muk, flip;
# heads, discard 1 energy from the attacker.
func check_energy_drain(damaged_pokemon: card_object, attacker: card_object, is_damaged_opp: bool) -> void:
	if damaged_pokemon == null or attacker == null or attacker == damaged_pokemon:
		return   # "an OPPONENT's attack"
	var has_it: bool = false
	for ab in damaged_pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Energy Drain":
			has_it = true
			break
	if not has_it:
		return
	if damaged_pokemon.special_condition in ["Asleep", "Confused", "Paralyzed"]:
		return
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	if attacker.attached_energies.size() == 0:
		return
	# Owner of Muk flips
	var defender_is_player: bool = not is_damaged_opp
	var coin = await main.flip_coin(false, is_damaged_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("ENERGY DRAIN: TAILS!")
		return
	# Owner of Muk chooses which energy to discard
	var chosen_energy: card_object = null
	if defender_is_player:
		chosen_energy = await main.card_ops.prompt_select_card(attacker.attached_energies, "ENERGY DRAIN", "Choose 1 energy on the attacker to discard", "SELECT", false)
		if main._should_bail(): return
	else:
		chosen_energy = main.cpu_ai.cpu_pick_energy_to_discard_from(attacker)
		if chosen_energy == null:
			chosen_energy = attacker.attached_energies[0]
	if chosen_energy == null:
		return
	var _fr1: Dictionary = main.card_ops.capture_rect(chosen_energy, "attached", not is_damaged_opp)
	attacker.attached_energies.erase(chosen_energy)
	chosen_energy.current_location = "discard"
	var attacker_is_opp: bool = not is_damaged_opp
	var discard_pile = main.opponent_discard_pile if attacker_is_opp else main.player_discard_pile
	discard_pile.append(chosen_energy)
	await main.card_ops.fly_card(chosen_energy, "attached", "discard", attacker_is_opp, -1, _fr1)
	main.display_active_pokemon_energies(attacker_is_opp)
	main.update_discard_pile_display(attacker_is_opp)
	await main.show_message("ENERGY DRAIN: DISCARDED " + chosen_energy.metadata.get("name", "").to_upper() + "!")
	if main._should_bail(): return

# --- gym2-35 Brock's Primeape — Scram --- If Primeape ever has exactly 10 HP left,
# shuffle it (and attached cards) into deck.
func check_scram(pokemon: card_object, is_opp: bool) -> bool:
	if pokemon == null:
		return false
	if pokemon.current_hp != 10:
		return false
	var has_it: bool = false
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Scram":
			has_it = true
			break
	if not has_it:
		return false
	if pokemon.special_condition in ["Asleep", "Confused", "Paralyzed"]:
		return false
	if is_toxic_gas_active() or main.goop_gas_active:
		return false
	# Shuffle into deck
	var deck = main.opponent_deck if is_opp else main.player_deck
	for e in pokemon.attached_energies:
		e.current_location = "deck"
		deck.append(e)
		await main.card_ops.fly_card(e, "attached", "deck", is_opp, -1, {})
	pokemon.attached_energies.clear()
	for c in pokemon.attached_cards:
		c.current_location = "deck"
		deck.append(c)
		await main.card_ops.fly_card(c, "attached", "deck", is_opp, -1, {})
	pokemon.attached_cards.clear()
	for pre in pokemon.attached_pre_evolutions:
		pre.current_location = "deck"
		deck.append(pre)
		await main.card_ops.fly_card(pre, "attached", "deck", is_opp, -1, {})
	main.card_ops.release_special_forms(pokemon, is_opp, "deck")
	pokemon.attached_pre_evolutions.clear()
	main.card_ops.reset_returned_pokemon(pokemon, is_opp)
	var scram_was_active: bool = pokemon == main.opponent_active_pokemon or pokemon == main.player_active_pokemon
	pokemon.current_hp = pokemon.get_max_hp()
	pokemon.current_location = "deck"
	if pokemon == main.opponent_active_pokemon:
		main.opponent_active_pokemon = null
	elif pokemon == main.player_active_pokemon:
		main.player_active_pokemon = null
	elif pokemon in main.opponent_bench:
		main.opponent_bench.erase(pokemon)
	elif pokemon in main.player_bench:
		main.player_bench.erase(pokemon)
	deck.append(pokemon)
	await main.card_ops.fly_card(pokemon, "play", "deck", false, int(is_opp), {})
	deck.shuffle()
	main.display_pokemon(is_opp)
	main.update_deck_icon(is_opp)
	await main.show_message("SCRAM: " + pokemon.metadata.get("name", "").to_upper() + " WAS SHUFFLED INTO DECK!")
	if main._should_bail(): return true
	if scram_was_active:
		await main.handle_post_knockout(is_opp)
	return true

# Swept from check_all_knockouts, before the KO pass.
var _scram_sweeping := false
func sweep_scram() -> void:
	if _scram_sweeping:
		return
	_scram_sweeping = true
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.current_hp == 10 and p.has_ability("Scram"):
				await check_scram(p, side)
				if main._should_bail(): break
	_scram_sweeping = false

# --- gym2-38 Erika's Bellsprout — Soak Up ---
# Once/turn: move up to 2 Grass energy from your other pokemon to Bellsprout.
func power_soak_up(bellsprout: card_object) -> void:
	if bellsprout == null or bellsprout.power_used_this_turn:
		return
	var is_opp: bool = (bellsprout == main.opponent_active_pokemon or bellsprout in main.opponent_bench)
	# Build source pokemon list (any of your other pokemon with Grass energy)
	var moved_count := 0
	if not is_opp:
		# MULTI-SELECT: the Grass Energy themselves, up to 2, from any of your other Pokémon, on one screen
		var su_pool: Array = []
		for p in main.card_ops.get_all_pokemon_in_play(false):
			if p == bellsprout: continue
			for e in p.attached_energies:
				if _is_basic_energy_of(e, "Grass"): su_pool.append(e)
		var su_picks: Array = await main.card_ops.prompt_select_cards(su_pool, 0, 2, "SOAK UP", "Choose up to 2 Grass Energy to move to " + bellsprout.metadata.get("name","").to_upper(), "MOVE")
		if main._should_bail(): return
		for e in su_picks:
			var _emr_4546: Dictionary = main.card_ops.capture_rect(e, "attached", false)
			for p in main.card_ops.get_all_pokemon_in_play(false):
				if e in p.attached_energies:
					p.attached_energies.erase(e)
					break
			bellsprout.attached_energies.append(e)
			await main.card_ops.fly_attach(e, "attached", _emr_4546)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			moved_count += 1
		main.display_active_pokemon_energies(false)
		main.display_pokemon(false)
	for _i in range(2 if is_opp else 0):
		var sources: Array = []
		var active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
		var bench = main.opponent_bench if is_opp else main.player_bench
		var all_p: Array = []
		if active != null:
			all_p.append(active)
		all_p.append_array(bench)
		for p in all_p:
			if p == bellsprout:
				continue
			for e in p.attached_energies:
				if _is_basic_energy_of(e, "Grass"):
					sources.append(p)
					break
		if sources.size() == 0:
			break
		var source: card_object = null
		if is_opp:
			var best_sur := 0
			for sp in sources:
				var sur = _cpu_type_surplus(sp, "Grass")
				if sur > best_sur:
					best_sur = sur
					source = sp
			if source == null:
				break
		else:
			if sources.size() == 1:
				source = sources[0]
			else:
				source = await main.card_ops.prompt_select_card(sources, "SOAK UP (" + str(moved_count) + "/2)", "Choose a Pokemon to take Grass Energy from (or cancel to stop)", "SELECT", true)
				if main._should_bail(): return
			if source == null:
				break
		var moved: card_object = null
		for e in source.attached_energies:
			if _is_basic_energy_of(e, "Grass"):
				moved = e
				break
		if moved == null:
			break
		var _emr_4595: Dictionary = main.card_ops.capture_rect(moved, "attached", false)
		source.attached_energies.erase(moved)
		bellsprout.attached_energies.append(moved)
		await main.card_ops.fly_attach(moved, "attached", _emr_4595)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		moved_count += 1
		main.display_active_pokemon_energies(is_opp)
		main.display_pokemon(is_opp)
	bellsprout.power_used_this_turn = true
	if moved_count > 0:
		await main.show_message("SOAK UP: MOVED " + str(moved_count) + " GRASS ENERGY!")
		if main._should_bail(): return
	elif not is_opp:
		await main.show_message("NO GRASS ENERGY TO MOVE!")

# --- gym2-41 Erika's Ivysaur — Relaxing Scent ---
# While Ivysaur is your Active Pokemon, all damage (after W/R) to any pokemon is halved (round up to nearest 10).
func is_relaxing_scent_active_on_side(is_opp: bool) -> bool:
	var active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if active == null:
		return false
	return _power_active_on(active, "Relaxing Scent", false)

func apply_relaxing_scent(damage: int) -> int:
	if damage <= 0:
		return damage
	if not (is_relaxing_scent_active_on_side(true) or is_relaxing_scent_active_on_side(false)):
		return damage
	# Round UP to nearest 10
	var half = int(ceil(damage / 2.0 / 10.0)) * 10
	return half

# --- gym2-47 Koga's Kakuna — Emerge ---
# Once/turn: flip heads, search deck for "Koga's Beedrill" and evolve Kakuna into it (free, bypasses placed-this-turn).
func power_emerge(kakuna: card_object) -> void:
	if kakuna == null or kakuna.power_used_this_turn:
		return
	var is_opp: bool = (kakuna == main.opponent_active_pokemon or kakuna in main.opponent_bench)
	var deck = main.opponent_deck if is_opp else main.player_deck
	# Find Koga's Beedrill in deck
	var beedrills: Array = []
	for c in deck:
		if c.metadata.get("name", "") == "Koga's Beedrill" and c.metadata.get("evolvesFrom", "") == "Koga's Kakuna":
			beedrills.append(c)
	if beedrills.size() == 0:
		if not is_opp:
			kakuna.power_used_this_turn = true
			await main.card_ops.reveal_nothing_fits(is_opp, deck, "NO KOGA'S BEEDRILL IN DECK!")
		return
	kakuna.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("EMERGE: TAILS!")
		return
	var beedrill: card_object = beedrills[0]
	deck.erase(beedrill)
	main.evolution_card_awaiting_target = beedrill
	main.selected_card_for_action = kakuna
	await main.perform_evolution(is_opp)
	if main._should_bail(): return
	main.evolution_card_awaiting_target = null
	main.selected_card_for_action = null
	deck.shuffle()
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.update_deck_icon(is_opp)
	await main.show_message("EMERGE: KAKUNA EVOLVED INTO KOGA'S BEEDRILL!")
	if main._should_bail(): return

# --- gym2-52 Lt.
func check_shock_blast(damaged_pokemon: card_object, is_damaged_opp: bool) -> void:
	if damaged_pokemon == null:
		return
	if damaged_pokemon != (main.opponent_active_pokemon if is_damaged_opp else main.player_active_pokemon):
		return
	var has_it: bool = false
	for ab in damaged_pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Shock Blast":
			has_it = true
			break
	if not has_it:
		return
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	var defender_is_player: bool = not is_damaged_opp
	var coin = await main.flip_coin(false, is_damaged_opp)
	if main._should_bail(): return
	if coin:
		await main.show_message("SHOCK BLAST: HEADS — NO EFFECT!")
		return
	# Tails: 20 to BOTH actives
	var both: Array = []
	if main.player_active_pokemon != null:
		both.append({"p": main.player_active_pokemon, "is_opp": false})
	if main.opponent_active_pokemon != null:
		both.append({"p": main.opponent_active_pokemon, "is_opp": true})
	for info in both:
		var p = info["p"]
		p.current_hp = max(0, p.current_hp - 20)
		main.display_hp_circles_above_align(p, info["is_opp"])
		var lbl_pos = Vector2(1030, 300) if info["is_opp"] else Vector2(530, 300)
		main.show_floating_label("-20HP", lbl_pos, Color.RED, true)
	await main.show_message("SHOCK BLAST: TAILS — 20 DAMAGE TO BOTH ACTIVES!")
	if main._should_bail(): return

# --- gym2-97 Sabrina's Gastly — Gaseous Form --- +10 HP per Psychic energy
# attached.
func compute_gaseous_form_bonus_hp(pokemon: card_object) -> int:
	if pokemon == null:
		return 0
	var has_it: bool = false
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Gaseous Form":
			has_it = true
			break
	if not has_it:
		return 0
	if is_toxic_gas_active() or main.goop_gas_active:
		return 0
	var psy := 0
	for e in pokemon.attached_energies:
		if "Psychic" in main.get_energy_provided_by_card(e):
			psy += 1
	return psy * 10

# Recomputes max_hp_override for any pokemon with Gaseous Form when its energies change.
func refresh_gaseous_form_hp() -> void:
	var all_p: Array = []
	if main.player_active_pokemon != null:
		all_p.append(main.player_active_pokemon)
	all_p.append_array(main.player_bench)
	if main.opponent_active_pokemon != null:
		all_p.append(main.opponent_active_pokemon)
	all_p.append_array(main.opponent_bench)
	for p in all_p:
		var bonus = compute_gaseous_form_bonus_hp(p)
		if bonus > 0:
			var base = int(p.metadata.get("hp", "0"))
			var new_max = base + bonus
			# Preserve damage taken when raising/lowering the cap
			var damage_taken = max(0, p.get_max_hp() - p.current_hp)
			p.max_hp_override = new_max
			p.current_hp = max(0, p.get_max_hp() - damage_taken)
		else:
			# Only clear override if it was set BY Gaseous Form (use ability presence check)
			var has_it: bool = false
			for ab in p.metadata.get("abilities", []):
				if ab.get("name", "") == "Gaseous Form":
					has_it = true
					break
			if has_it and p.max_hp_override > 0:
				var base2 = int(p.metadata.get("hp", "0"))
				var damage_taken2 = max(0, p.get_max_hp() - p.current_hp)
				p.max_hp_override = 0
				p.current_hp = max(0, p.get_max_hp() - damage_taken2)

# Recomputes max_hp_override for Dark-named pokemon under Rocket's Hideout (neo3 stadium, +20 HP).
func refresh_rockets_hideout_hp() -> void:
	var all_p: Array = []
	if main.player_active_pokemon != null:
		all_p.append(main.player_active_pokemon)
	all_p.append_array(main.player_bench)
	if main.opponent_active_pokemon != null:
		all_p.append(main.opponent_active_pokemon)
	all_p.append_array(main.opponent_bench)
	for p in all_p:
		# Both are stadiums (mutually exclusive), so at most one bonus is ever non-zero.
		var bonus = main.trainer_effects.rockets_hideout_bonus_hp(p) + main.trainer_effects.low_pressure_bonus_hp(p)
		if bonus > 0:
			var base = int(p.metadata.get("hp", "0"))
			var new_max = base + bonus
			# Preserve damage taken when raising/lowering the cap
			var damage_taken = max(0, p.get_max_hp() - p.current_hp)
			p.max_hp_override = new_max
			p.current_hp = max(0, p.get_max_hp() - damage_taken)
		else:
			# Only clear an override that could have been set by a stadium HP bonus (Dark-named for
			# Rocket's Hideout, Grass/Lightning-typed for Low Pressure System). Never touch a
			# Gaseous Form override (that system owns its own holders and refreshes separately).
			var has_gaseous = false
			for ab in p.metadata.get("abilities", []):
				if ab.get("name", "") == "Gaseous Form":
					has_gaseous = true
					break
			var eff_types = p.get_effective_types()
			var stadium_eligible = "Dark" in p.metadata.get("name", "") or "Grass" in eff_types or "Lightning" in eff_types
			if stadium_eligible and p.max_hp_override > 0 and not has_gaseous:
				var base2 = int(p.metadata.get("hp", "0"))
				var damage_taken2 = max(0, p.get_max_hp() - p.current_hp)
				p.max_hp_override = 0
				p.current_hp = max(0, p.get_max_hp() - damage_taken2)

######################################################################################################################################################
######################################################## GYM1 + GYM2 CPU POWER ACTIVATIONS ###########################################################
######################################################################################################################################################

# Called from cpu_phase_activate_powers() to activate gym1/gym2 active powers in CPU's turn.
func cpu_phase_gym_powers() -> void:
	# --- Energy Charge (gym1-8 Lt. Surge's Magneton) ---
	var magneton = _find_pokemon_with_power_on_side("Energy Charge", true)
	if magneton != null and magneton == main.opponent_active_pokemon and _power_active_on(magneton, "Energy Charge", false):
		# A local flag, deliberately not power_used_this_turn -- that must stay clear for an
		# unlimited-use power.
		var energy_charge_announced: bool = false
		var keep_going: bool = true
		while keep_going:
			keep_going = false
			# Find a bench source with Lightning energy
			var src: card_object = null
			for bp in main.opponent_bench:
				if _cpu_type_surplus(bp, "Lightning") > 0:
					src = bp
					break
			if src == null:
				break
			# Only consolidate if Magneton actually needs Lightning
			if _cpu_unmet_energy(magneton) == 0:
				break
			if not energy_charge_announced:
				energy_charge_announced = true
				await announce_cpu_power(magneton, "Energy Charge")
				if main._should_bail(): return
			await power_energy_charge(magneton)
			if main._should_bail(): return
			keep_going = true

	# --- Fragrance Trap (gym1-26 Erika's Victreebel) ---
	var victreebel = _find_pokemon_with_power_on_side("Fragrance Trap", true)
	if victreebel != null and not victreebel.power_used_this_turn and _power_active_on(victreebel, "Fragrance Trap", false):
		if main.player_bench.size() > 0 and main.player_active_pokemon != null:
			if _cpu_fragrance_trap_worth():
				await announce_cpu_power(victreebel, "Fragrance Trap")
				if main._should_bail(): return
				await power_fragrance_trap(victreebel)
				if main._should_bail(): return

	# --- Natural Healing (gym1-65 Blaine's Vulpix) ---
	var vulpix = _find_pokemon_with_power_on_side("Natural Healing", true)
	if vulpix != null and not vulpix.power_used_this_turn and _power_active_on(vulpix, "Natural Healing", false):
		if vulpix.current_hp < vulpix.get_max_hp():
			await announce_cpu_power(vulpix, "Natural Healing")
			if main._should_bail(): return
			await power_natural_healing(vulpix)
			if main._should_bail(): return

	# --- Shapeshift (gym2-3 Brock's Ninetales) ---
	var ninetales = _find_pokemon_with_power_on_side("Shapeshift", true)
	if ninetales != null and not ninetales.power_used_this_turn and _power_active_on(ninetales, "Shapeshift", false):
		# Use if CPU has any evolution card in hand
		var has_evo: bool = false
		for c in main.opponent_hand:
			if c.metadata.get("supertype", "").to_lower() in ["pokémon", "pokemon"]:
				var sts = c.metadata.get("subtypes", [])
				if "Stage 1" in sts or "Stage 2" in sts:
					has_evo = true
					break
		if has_evo and ninetales.shapeshift_form_card == null and _cpu_pick_shapeshift_form(ninetales) != null:
			await announce_cpu_power(ninetales, "Shapeshift")
			if main._should_bail(): return
			await power_shapeshift(ninetales)
			if main._should_bail(): return

	# --- Soak Up (gym2-38 Erika's Bellsprout) ---
	var bellsprout = _find_pokemon_with_power_on_side("Soak Up", true)
	if bellsprout != null and not bellsprout.power_used_this_turn and _power_active_on(bellsprout, "Soak Up", false):
		# Use if any other CPU pokemon has Grass energy and Bellsprout still needs energy
		if _cpu_unmet_energy(bellsprout) > 0:
			var has_grass: bool = false
			var all_p: Array = []
			if main.opponent_active_pokemon != null:
				all_p.append(main.opponent_active_pokemon)
			all_p.append_array(main.opponent_bench)
			for p in all_p:
				if p == bellsprout:
					continue
				if _cpu_type_surplus(p, "Grass") > 0 and p.attached_energies.any(func(e): return _is_basic_energy_of(e, "Grass")):
					has_grass = true
					break
			if has_grass:
				await announce_cpu_power(bellsprout, "Soak Up")
				if main._should_bail(): return
				await power_soak_up(bellsprout)
				if main._should_bail(): return

	# --- Emerge (gym2-47 Koga's Kakuna) ---
	var kakuna = _find_pokemon_with_power_on_side("Emerge", true)
	if kakuna != null and not kakuna.power_used_this_turn and _power_active_on(kakuna, "Emerge", false):
		# Use if Koga's Beedrill exists in deck
		var has_beedrill: bool = false
		for c in main.opponent_deck:
			if c.metadata.get("name", "") == "Koga's Beedrill" and c.metadata.get("evolvesFrom", "") == "Koga's Kakuna":
				has_beedrill = true
				break
		if has_beedrill:
			await announce_cpu_power(kakuna, "Emerge")
			if main._should_bail(): return
			await power_emerge(kakuna)
			if main._should_bail(): return

func _is_basic_energy_of(e: card_object, energy_type: String) -> bool:
	if e == null or e.metadata.get("supertype", "") != "Energy":
		return false
	if "Basic" not in e.metadata.get("subtypes", []):
		return false
	return energy_type in main.get_energy_provided_by_card(e)

# Used for every CPU "move Energy between your Pokemon" decision so it stops stripping Energy a Pokemon still
# needs (Energy Trans, Gather Fire, Soak Up, Energy Charge).
func _cpu_type_surplus(p: card_object, energy_type: String) -> int:
	if p == null:
		return 0
	var have := 0
	for e in p.attached_energies:
		if _is_basic_energy_of(e, energy_type):
			have += 1
	if p == main.opponent_active_pokemon and main.cpu_ai.evaluate_ko_threats().get("cpu_active_guaranteed_ko", false):
		return have
	var need := 0
	for atk in p.metadata.get("attacks", []):
		need = max(need, atk.get("cost", []).count(energy_type))
	var by_type: int = max(0, have - need)
	if by_type <= 0:
		return 0
	# Now each Energy is taken off for real (temporarily) and must leave every attack the Pokemon can use
	# right now still usable - and, for the Active, must not push it further from attacking.
	var saved: Array = p.attached_energies.duplicate()
	var attacks: Array = main.get_attacks_for_card(p)
	var before: Array = []
	for atk in attacks:
		before.append(main.cpu_ai.get_unmet_energy_count(atk, p))
	var spare := 0
	for e in saved:
		if spare >= by_type:
			break
		if not _is_basic_energy_of(e, energy_type):
			continue
		p.attached_energies.erase(e)
		if _cpu_energy_loss_hurts(p, attacks, before):
			p.attached_energies.append(e)
			break
		spare += 1
	p.attached_energies = saved
	if spare < by_type:
		pass
	return spare


func _cpu_energy_loss_hurts(p: card_object, attacks: Array, before: Array) -> bool:
	var best_before := 9999
	var best_after := 9999
	for i in range(attacks.size()):
		var u: int = main.cpu_ai.get_unmet_energy_count(attacks[i], p)
		if int(before[i]) == 0 and u > 0:
			return true
		best_before = mini(best_before, int(before[i]))
		best_after = mini(best_after, u)
	return p == main.opponent_active_pokemon and best_after > best_before

# Helper: cumulative unmet energy across all of a pokemon's attacks (cheap CPU heuristic)
func _cpu_unmet_energy(p: card_object) -> int:
	var best := 9999
	for atk in p.metadata.get("attacks", []):
		var u = main.cpu_ai.get_unmet_energy_count(atk, p)
		if u < best:
			best = u
	return best if best < 9999 else 0

######################################################################################################################################################
############################################################## BASEP POWERS & BODIES ###############################################################
######################################################################################################################################################

# SPECIAL DELIVERY (basep-5 Dragonite): draw 1 card, then put 1 card from hand on top of deck
func power_special_delivery(pokemon: card_object) -> void:
	if is_power_blocked(pokemon):
		await main.show_message("SPECIAL DELIVERY IS BLOCKED!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("SPECIAL DELIVERY ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var is_opponent = pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench
	await main.show_message("SPECIAL DELIVERY: DRAWING A CARD...")
	if main._should_bail(): return
	await main.card_ops.draw_n(is_opponent, 1)
	if main._should_bail(): return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if hand.size() == 0:
		return
	var chosen: card_object
	if is_opponent:
		# CPU: put the least-useful card back on top (lowest-priority card, e.g. excess energy)
		chosen = hand[hand.size() - 1]
	else:
		chosen = await main.card_ops.prompt_select_card(hand, "SPECIAL DELIVERY — PUT ON TOP OF DECK", "Choose a card to put on top of your deck", "PLACE", false)
		if main._should_bail(): return
		if chosen == null:
			chosen = hand[hand.size() - 1]
	var _fr1: Dictionary = main.card_ops.capture_rect(chosen, "hand", is_opponent)
	hand.erase(chosen)
	chosen.current_location = "deck"
	deck.push_front(chosen)
	await main.card_ops.fly_card(chosen, "hand", "deck", is_opponent, -1, _fr1)
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("SPECIAL DELIVERY! CARD PLACED ON TOP OF DECK!")
	if main._should_bail(): return

func _solar_power_severity(p) -> int:
	if p == null:
		return 0
	var s := 0
	match p.special_condition:
		"Paralyzed", "Asleep": s = 3
		"Confused": s = 2
	if p.is_poisoned:
		s += 1
		if p.poison_damage > 10:
			s += 1
	return s

# SOLAR POWER (basep-13 Venusaur): clear all status from both Active Pokemon
func power_solar_power(pokemon: card_object) -> void:
	if is_power_blocked(pokemon):
		await main.show_message("SOLAR POWER IS BLOCKED!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("SOLAR POWER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var player_active = main.player_active_pokemon
	var opp_active = main.opponent_active_pokemon
	if player_active != null:
		main.clear_all_statuses(player_active, false)
	if opp_active != null:
		main.clear_all_statuses(opp_active, true)
	await main.show_message("SOLAR POWER! ALL STATUS CONDITIONS CURED!")
	if main._should_bail(): return

# [JOIN] (basep-38 Unown J): if all 4 Unown (J, O, I, Dragon) are on bench, search deck for any card
func power_join_unown(pokemon: card_object) -> void:
	if is_power_blocked(pokemon):
		await main.show_message("[JOIN] IS BLOCKED!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("[JOIN] ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var is_opponent = pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var required = ["Unown [J]", "Unown [O]", "Unown [I]", "Unown Dragon"]
	var found: Array = []
	for bp in bench:
		var bname = bp.metadata.get("name", "")
		if bname in required:
			found.append(bname)
	for req in required:
		if req not in found:
			await main.show_message("[JOIN] REQUIRES ALL 4 UNOWN (J, O, I, DRAGON) ON YOUR BENCH!")
			if main._should_bail(): return
			return
	pokemon.power_used_this_turn = true
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var hand = main.opponent_hand if is_opponent else main.player_hand
	if deck.size() == 0:
		await main.show_message("DECK IS EMPTY!")
		if main._should_bail(): return
		return
	var join_pool: Array = deck.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon")
	if join_pool.is_empty():
		deck.shuffle()
		main.update_deck_icon(is_opponent)
		await main.show_message("[JOIN]: NO POKEMON IN THE DECK!")
		if main._should_bail(): return
		return
	var chosen: card_object
	if is_opponent:
		chosen = main.cpu_ai.cpu_pick_best_keep(join_pool)
	else:
		chosen = await main.card_ops.prompt_select_card(join_pool, "[JOIN] — SEARCH YOUR DECK", "Choose a Basic Pokémon or Evolution card to put into your hand", "TAKE", false, true)
		if main._should_bail(): return
		if chosen == null:
			return
	deck.erase(chosen)
	chosen.current_location = "hand"
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "hand", is_opponent, -1, {})
	var pokemon_text: String = main.card_ops.ability_text(pokemon)
	await main.card_ops.reveal_searched_cards([chosen], is_opponent, pokemon_text)
	if main._should_bail(): return
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("[JOIN]! FOUND " + chosen.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# BOLT (basep-34 Entei): on-damage hook — if damaged but not KO'd, flip; heads = shuffle into deck
func check_bolt(damaged: card_object, attacker: card_object, damage: int, is_damaged_opp: bool) -> void:
	if damaged == null or damage <= 0:
		return
	if damaged.current_hp <= 0:
		return
	if not damaged.has_ability("Bolt"):
		return
	if is_power_blocked(damaged):
		return
	await main.show_message("BOLT! " + damaged.metadata.get("name","").to_upper() + " FLIPPING TO ESCAPE...")
	if main._should_bail(): return
	var coin = await main.flip_coin(false, is_damaged_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! ENTEI STAYS!")
		if main._should_bail(): return
		return
	# Heads — shuffle Entei and all attached cards into its deck
	var deck = main.opponent_deck if is_damaged_opp else main.player_deck
	var bench = main.opponent_bench if is_damaged_opp else main.player_bench
	var is_active = (damaged == (main.opponent_active_pokemon if is_damaged_opp else main.player_active_pokemon))
	for e in damaged.attached_energies:
		e.current_location = "deck"
		deck.append(e)
		await main.card_ops.fly_card(e, "attached", "deck", is_damaged_opp, -1, {})
	damaged.attached_energies.clear()
	for pre in damaged.attached_pre_evolutions:
		pre.current_location = "deck"
		deck.append(pre)
		await main.card_ops.fly_card(pre, "attached", "deck", is_damaged_opp, -1, {})
	main.card_ops.release_special_forms(damaged, is_damaged_opp, "deck")
	damaged.attached_pre_evolutions.clear()
	for ac in damaged.attached_cards:
		ac.current_location = "deck"
		deck.append(ac)
		await main.card_ops.fly_card(ac, "attached", "deck", is_damaged_opp, -1, {})
	damaged.attached_cards.clear()
	main.clear_all_statuses(damaged, is_damaged_opp)
	damaged.current_hp = damaged.get_max_hp()
	damaged.current_location = "deck"
	deck.append(damaged)
	main.card_ops.fly_card(damaged, "play", "deck", is_damaged_opp, -1, {})
	deck.shuffle()
	if is_active:
		if is_damaged_opp:
			main.opponent_active_pokemon = null
		else:
			main.player_active_pokemon = null
	else:
		bench.erase(damaged)
	main.display_pokemon(is_damaged_opp)
	main.update_deck_icon(is_damaged_opp)
	await main.show_message("BOLT! ENTEI SHUFFLED INTO THE DECK!")
	if main._should_bail(): return
	if is_active:
		await main.handle_post_knockout(is_damaged_opp)
	if main._should_bail(): return

# NEUTRAL SHIELD (basep-47 Mew): prevent all effects from Evolved Pokemon
# Returns true if the attack should be blocked (caller must check this)
func check_neutral_shield(defender: card_object, attacker: card_object) -> bool:
	if defender == null or attacker == null:
		return false
	if not defender.has_ability("Neutral Shield"):
		return false
	if is_power_blocked(defender):
		return false
	var subtypes = attacker.metadata.get("subtypes", [])
	if "Stage 1" in subtypes or "Stage 2" in subtypes:
		return true
	return false

# AURORA VEIL (basep-48 Articuno): bench Pokemon immune to damage while Articuno is active
# Returns true if bench damage is blocked (caller must skip the damage)
func check_aurora_veil(bench_owner_is_opp: bool) -> bool:
	var active = main.opponent_active_pokemon if bench_owner_is_opp else main.player_active_pokemon
	if active == null:
		return false
	if not active.has_ability("Aurora Veil"):
		return false
	if is_power_blocked(active):
		return false
	return true

# Correct card text: "This power can only be used when a Pokémon evolves.
func power_chain_reaction(eevee: card_object) -> void:
	if eevee == null or eevee.metadata.get("name", "") != "Eevee":
		return
	if is_power_blocked_by_status(eevee) or eevee.power_used_this_turn:
		return
	var is_opp: bool = (eevee == main.opponent_active_pokemon or eevee in main.opponent_bench)
	var deck = main.opponent_deck if is_opp else main.player_deck
	var bench = main.opponent_bench if is_opp else main.player_bench
	# Search the DECK for a card that evolves from Eevee
	var available_evo: Array = []
	for c in deck:
		if c.metadata.get("evolvesFrom", "") == "Eevee":
			available_evo.append(c)
	if available_evo.size() == 0:
		return
	# Player may decline; CPU auto-uses (picks the highest-HP evolution)
	var chosen_evo: card_object = null
	if is_opp:
		chosen_evo = available_evo[0]
		for c in available_evo:
			if int(c.metadata.get("hp", "0")) > int(chosen_evo.metadata.get("hp", "0")):
				chosen_evo = c
	else:
		chosen_evo = await main.card_ops.prompt_select_card(available_evo, "CHAIN REACTION: EVOLVE EEVEE", "Search your deck for an Eevee evolution (cancel to skip)", "EVOLVE", true)
		if main._should_bail(): return
		if chosen_evo == null:
			return
	eevee.power_used_this_turn = true
	# Perform evolution (mirrors perform_evolution in Main, incl.
	var damage_taken = maxi(0, eevee.get_max_hp() - eevee.current_hp)
	chosen_evo.attached_energies = eevee.attached_energies.duplicate()
	eevee.attached_energies.clear()
	chosen_evo.attached_cards = eevee.attached_cards.duplicate()
	eevee.attached_cards.clear()
	chosen_evo.defender_turns_remaining = eevee.defender_turns_remaining
	chosen_evo.defender_count = eevee.defender_count
	chosen_evo.pluspower_count = eevee.pluspower_count
	chosen_evo.attached_pre_evolutions = eevee.attached_pre_evolutions.duplicate()
	eevee.attached_pre_evolutions.clear()
	chosen_evo.attached_pre_evolutions.append(eevee)
	chosen_evo.current_hp = max(1, chosen_evo.get_max_hp() - damage_taken)
	chosen_evo.placed_on_field_this_turn = true
	deck.erase(chosen_evo)
	chosen_evo.current_location = eevee.current_location
	var is_active_slot = (eevee == (main.opponent_active_pokemon if is_opp else main.player_active_pokemon))
	if is_active_slot:
		if is_opp:
			main.opponent_active_pokemon = chosen_evo
		else:
			main.player_active_pokemon = chosen_evo
	else:
		var bench_idx = bench.find(eevee)
		if bench_idx >= 0:
			bench[bench_idx] = chosen_evo
	main.clear_all_statuses(eevee, is_opp)
	deck.shuffle()
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.refresh_hand_display(is_opp)
	await main.card_ops.fly_card(chosen_evo, "deck", "play", is_opp)
	if main._should_bail(): return
	await main.play_evolution_effect(chosen_evo)
	if main._should_bail(): return
	await main.show_message("CHAIN REACTION: EEVEE EVOLVED INTO " + chosen_evo.metadata.get("name", "").to_upper() + "!")
	if main._should_bail(): return

# "When a Pokémon evolves" any in-play Eevee with Chain Reaction (either side) may use its power.
func trigger_chain_reaction_after_evolution() -> void:
	if is_toxic_gas_active():
		return
	# Snapshot the in-play Eevees up front (the list mutates as they evolve).
	var candidates: Array = []
	for side_is_opp in [false, true]:
		var active = main.opponent_active_pokemon if side_is_opp else main.player_active_pokemon
		var bench = main.opponent_bench if side_is_opp else main.player_bench
		if active != null and active.metadata.get("name", "") == "Eevee" and active.has_ability("Chain Reaction"):
			candidates.append(active)
		for bp in bench:
			if bp.metadata.get("name", "") == "Eevee" and bp.has_ability("Chain Reaction"):
				candidates.append(bp)
	for eevee in candidates:
		# Re-validate: still in play, unused, not status-blocked
		if eevee.power_used_this_turn or is_power_blocked_by_status(eevee):
			continue
		if eevee.current_location != "active" and eevee.current_location != "bench":
			continue
		await power_chain_reaction(eevee)
		if main._should_bail(): return

# PURE BODY (basep-53/np-30 Suicune): attaching a Water Energy to Suicune forces it to discard one of
# its own attached energies; if Suicune has none attached, Water Energy can't be attached at all.

# GUARD (basep-49 Snorlax): defending Pokemon can't retreat while Snorlax is active
# Returns true if retreat should be blocked (called from can_retreat)
func check_guard_body(is_retreating_opp: bool) -> bool:
	# The OPPOSING active Pokémon is the one that might have Guard
	var blocking_active = main.player_active_pokemon if is_retreating_opp else main.opponent_active_pokemon
	if blocking_active == null:
		return false
	# Snorlax Guard (basep-49) and Cradily Super Suction Cups (ex2-3) both block the opposing
	# Active from retreating while they are Active.
	if not (blocking_active.has_ability("Guard") or blocking_active.has_ability("Super Suction Cups")):
		return false
	if is_power_blocked(blocking_active):
		return false
	return true

######################################################################################################################################################
############################################################## NEO1 (NEO GENESIS) POWERS & BODIES ####################################################
######################################################################################################################################################

# ── Register neo1 powers in the dispatch ──────────────────────────────────────────────────────────────────────────────────────────────────────────────
func _register_neo1_powers() -> void:
	_power_dispatch["Downpour"]           = func(p): await power_neo1_downpour(p)
	_power_dispatch["Fire Recharge"]      = func(p): await power_neo1_fire_recharge(p)
	_power_dispatch["Glaring Gaze"]       = func(p): await power_neo1_glaring_gaze(p)
	_power_dispatch["Playful Punch"]      = func(p): await power_neo1_playful_punch(p)

# Called from _register_all_powers at startup

# ── Passive checks (called directly from Main / Attack_Effects) ────────────────────────────────────────────────────────────────────────────────────────

func is_wild_growth_active(side_is_opp: bool) -> bool:
	for p in main.card_ops.get_all_pokemon_in_play(side_is_opp):
		if _power_active_on(p, "Wild Growth", false):
			return true
	return false

# FINAL BLOW (neo1-6 Heracross): if HP ≤ 20, Megahorn does 120 instead of 60
func get_final_blow_damage(attacker: card_object, attack_name: String, base_damage: int) -> int:
	if attack_name.to_lower() != "megahorn":
		return base_damage
	if not _power_active_on(attacker, "Final Blow", false):
		return base_damage
	if attacker.current_hp > 20:
		return base_damage
	return 120

# HYDROELECTRIC POWER (neo1-38 Lanturn): Floodlight does +10 per extra Water Energy
func get_hydroelectric_bonus(attacker: card_object, attack_name: String) -> int:
	if attack_name.to_lower() != "floodlight":
		return 0
	if not _power_active_on(attacker, "Hydroelectric Power", false):
		return 0
	var attack_cost_water = 0
	for ab in attacker.metadata.get("attacks", []):
		if ab.get("name", "").to_lower() == "floodlight":
			for c in ab.get("cost", []):
				if c == "Water":
					attack_cost_water += 1
			break
	var attached_water = 0
	for e in attacker.attached_energies:
		if "Water" in main.get_energy_provided_by_card(e):
			attached_water += 1
	var extra = max(0, attached_water - attack_cost_water)
	return extra * 10

# SPROUT TOWER (neo1-97 Stadium): Colorless Pokemon attacks reduced by 30
func apply_sprout_tower_reduction(attacker: card_object, damage: int) -> int:
	if not main.is_stadium_in_play(StadiumIds.SPROUT_TOWER):
		return damage
	var types = attacker.metadata.get("types", ["Colorless"])
	if types.is_empty() or types[0] != "Colorless":
		return damage
	return max(0, damage - 30)

# MIND GAMES (neo1-14 Slowking): when opponent plays Trainer, flip — heads: cancel it
# Returns true if the trainer is cancelled (caller must abort trainer effect)
func check_mind_games(is_opponent_playing_trainer: bool) -> bool:
	if is_power_blocked_by_status(null):
		return false
	var mind_games_side = main.opponent_active_pokemon if is_opponent_playing_trainer else main.player_active_pokemon
	var opp_side_bench = main.opponent_bench if is_opponent_playing_trainer else main.player_bench
	var mind_games_pokemon: card_object = null
	var check_bench = main.player_bench if is_opponent_playing_trainer else main.opponent_bench
	var check_active = main.player_active_pokemon if is_opponent_playing_trainer else main.opponent_active_pokemon
	if check_active != null and _power_active_on(check_active, "Mind Games", false):
		mind_games_pokemon = check_active
	if mind_games_pokemon == null:
		for bp in check_bench:
			if _power_active_on(bp, "Mind Games", false):
				mind_games_pokemon = bp
				break
	if mind_games_pokemon == null:
		return false
	var slowking_is_opp = (mind_games_pokemon == main.opponent_active_pokemon or mind_games_pokemon in main.opponent_bench)
	var coin = await main.flip_coin(is_opponent_playing_trainer, slowking_is_opp)
	if main._should_bail(): return false
	if coin:
		await main.show_message("MIND GAMES! " + mind_games_pokemon.metadata.get("name","").to_upper() + " CANCELLED THE TRAINER CARD! IT GOES BACK ON TOP OF DECK!")
		if main._should_bail(): return false
		return true
	await main.show_message("MIND GAMES: TAILS — TRAINER CARD PROCEEDS!")
	if main._should_bail(): return false
	return false

# Check Focus Band (neo1-86 Tool): when KO'd by opponent's attack, flip — heads: survive at 10 HP
func check_focus_band(pokemon: card_object, is_opp: bool) -> bool:
	if pokemon == null or pokemon.current_hp > 0:
		return false
	for card in pokemon.attached_cards:
		if card.metadata.get("name", "") == "Focus Band":
			var coin = await main.flip_coin(false, is_opp)
			if main._should_bail(): return false
			if coin:
				pokemon.current_hp = 10
				main.display_hp_circles_above_align(pokemon, is_opp)
				var _fr1: Dictionary = main.card_ops.capture_rect(card, "attached", is_opp)
				pokemon.attached_cards.erase(card)
				card.current_location = "discard"
				var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
				discard.append(card)
				await main.card_ops.fly_card(card, "attached", "discard", is_opp, -1, _fr1)
				main.update_discard_pile_display(is_opp)
				await main.show_message("FOCUS BAND! " + pokemon.metadata.get("name","").to_upper() + " SURVIVED WITH 10 HP!")
				if main._should_bail(): return false
				return true
			else:
				await main.show_message("FOCUS BAND: TAILS! " + pokemon.metadata.get("name","").to_upper() + " IS KNOCKED OUT!")
				if main._should_bail(): return false
				var _fr2: Dictionary = main.card_ops.capture_rect(card, "attached", is_opp)
				pokemon.attached_cards.erase(card)
				card.current_location = "discard"
				var discard2 = main.opponent_discard_pile if is_opp else main.player_discard_pile
				discard2.append(card)
				await main.card_ops.fly_card(card, "attached", "discard", is_opp, -1, _fr2)
			break
	return false

func process_char_counters_between_turns() -> void:
	for side in [false, true]:
		for pokemon in main.card_ops.get_all_pokemon_in_play(side):
			if main._should_bail(): return
			if not pokemon.has_char_counter or pokemon.current_hp <= 0:
				continue
			await main.show_message("CHAR COUNTER ON " + pokemon.metadata.get("name","").to_upper() + "! FLIPPING...")
			if main._should_bail(): return
			var coin = await main.flip_coin(false, side)
			if main._should_bail(): return
			if not coin:
				await main.attack_effects.gym1_place_counters(pokemon, 20, side)
				await main.show_message("TAILS! CHAR PUT 2 DAMAGE COUNTERS ON " + pokemon.metadata.get("name","").to_upper() + "!")
				if main._should_bail(): return
	await main.check_all_knockouts()

# Process Pokemon Tools between turns: Gold Berry, Miracle Berry, Berry.
func process_turn_start_tools_and_counters(is_opponent: bool) -> void:
	var all_poke: Array = []
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if active != null: all_poke.append(active)
	all_poke.append_array(bench)
	for pokemon in all_poke:
		if main._should_bail(): return
		var poke_is_opp = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
		# Tool processing for this side's pokemon only
		if poke_is_opp == is_opponent:
			for tool in pokemon.attached_cards.duplicate():
				if main._should_bail(): return
				var tool_name = tool.metadata.get("name", "")
				var max_hp = pokemon.get_max_hp()
				if tool_name == "Gold Berry":
					# MATCH EFFECTS: healing gate — berry is NOT consumed while healing is blocked
					if max_hp - pokemon.current_hp >= 40 and main.match_effects.modify_heal_amount(40, is_opponent) > 0:
						pokemon.current_hp = min(max_hp, pokemon.current_hp + main.match_effects.modify_heal_amount(40, is_opponent))
						SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
						main.display_hp_circles_above_align(pokemon, is_opponent)
						var _fr1: Dictionary = main.card_ops.capture_rect(tool, "attached", is_opponent)
						pokemon.attached_cards.erase(tool)
						tool.current_location = "discard"
						var dp = main.opponent_discard_pile if is_opponent else main.player_discard_pile
						dp.append(tool)
						await main.card_ops.fly_card(tool, "attached", "discard", is_opponent, -1, _fr1)
						main.update_discard_pile_display(is_opponent)
						main.display_pokemon(is_opponent)
						main.trainer_effects.display_attached_trainer_cards(is_opponent)
						await main.show_message("GOLD BERRY! " + pokemon.metadata.get("name","").to_upper() + " HEALED 40 HP!")
						if main._should_bail(): return
				elif tool_name == "Berry":
					# MATCH EFFECTS: healing gate — berry is NOT consumed while healing is blocked
					if max_hp - pokemon.current_hp >= 20 and main.match_effects.modify_heal_amount(20, is_opponent) > 0:
						pokemon.current_hp = min(max_hp, pokemon.current_hp + main.match_effects.modify_heal_amount(20, is_opponent))
						SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
						main.display_hp_circles_above_align(pokemon, is_opponent)
						var _fr2: Dictionary = main.card_ops.capture_rect(tool, "attached", is_opponent)
						pokemon.attached_cards.erase(tool)
						tool.current_location = "discard"
						var dp2 = main.opponent_discard_pile if is_opponent else main.player_discard_pile
						dp2.append(tool)
						await main.card_ops.fly_card(tool, "attached", "discard", is_opponent, -1, _fr2)
						main.update_discard_pile_display(is_opponent)
						main.display_pokemon(is_opponent)
						main.trainer_effects.display_attached_trainer_cards(is_opponent)
						await main.show_message("BERRY! " + pokemon.metadata.get("name","").to_upper() + " HEALED 20 HP!")
						if main._should_bail(): return
				elif tool_name == "Miracle Berry":
					if pokemon.special_condition != "" or pokemon.is_poisoned or pokemon.is_burned:
						main.clear_all_statuses(pokemon, is_opponent)
						var _fr3: Dictionary = main.card_ops.capture_rect(tool, "attached", is_opponent)
						pokemon.attached_cards.erase(tool)
						tool.current_location = "discard"
						var dp3 = main.opponent_discard_pile if is_opponent else main.player_discard_pile
						dp3.append(tool)
						await main.card_ops.fly_card(tool, "attached", "discard", is_opponent, -1, _fr3)
						main.update_discard_pile_display(is_opponent)
						main.display_pokemon(is_opponent)
						main.trainer_effects.display_attached_trainer_cards(is_opponent)
						await main.show_message("MIRACLE BERRY! " + pokemon.metadata.get("name","").to_upper() + " CURED OF ALL STATUS CONDITIONS!")
						if main._should_bail(): return

# Clear jaw_clamp_locked at end of opponent's turn (called when clearing retreat flags)
func clear_neo1_flags_end_of_turn(is_opponent: bool) -> void:
	for p in main.card_ops.get_all_pokemon_in_play(is_opponent):
		p.endure_active = false   # Endure lasted through the opponent's turn that just ended
		# Screech / Crunch: placed by the side whose turn just ended, valid until the end of that side's
		# NEXT turn — only a bonus placed on an earlier turn expires now.
		if p.screech_damage_bonus > 0 and p.screech_set_turn != main.turn_number:
			p.screech_damage_bonus = 0
			p.screech_set_turn = -1
	# Jaw Clamp / Sticky Nectar locked the side whose turn just ended — it has now had that turn.
	for p in main.card_ops.get_all_pokemon_in_play(not is_opponent):
		p.jaw_clamp_locked = false

# ── On-play triggers ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

# BERSERK (neo1-4 Feraligatr): on-play flip — heads: discard top 5 opponent deck; tails: discard top 5 own deck
func trigger_neo1_berserk(pokemon: card_object, is_opp: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if coin:
		var deck = main.player_deck if is_opp else main.opponent_deck
		var discard = main.player_discard_pile if is_opp else main.opponent_discard_pile
		var target_is_opp = not is_opp
		var n = min(5, deck.size())
		for i in range(n):
			var c = deck[0]
			deck.remove_at(0)
			c.current_location = "discard"
			discard.append(c)
			await main.card_ops.fly_card(c, "deck", "discard", target_is_opp)
		main.update_discard_pile_display(target_is_opp)
		main.update_deck_icon(target_is_opp)
		await main.show_message("BERSERK! HEADS! DISCARDED TOP " + str(n) + " CARDS FROM OPPONENT'S DECK!")
	else:
		var deck = main.opponent_deck if is_opp else main.player_deck
		var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
		var n = min(5, deck.size())
		for i in range(n):
			var c = deck[0]
			deck.remove_at(0)
			c.current_location = "discard"
			discard.append(c)
			await main.card_ops.fly_card(c, "deck", "discard", is_opp)
		main.update_discard_pile_display(is_opp)
		main.update_deck_icon(is_opp)
		await main.show_message("BERSERK! TAILS! DISCARDED TOP " + str(n) + " CARDS FROM YOUR OWN DECK!")
	if main._should_bail(): return

# HERBAL SCENT (neo1-10 Meganium): on-play flip — heads: remove all damage from all Grass Pokemon in play
func trigger_neo1_herbal_scent(pokemon: card_object, is_opp: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var do_flip: bool = false
	if is_opp:
		do_flip = true
	else:
		do_flip = await main.trainer_effects.gym1_prompt_yes_no(pokemon, "HERBAL SCENT", "Flip a coin? Heads = heal all Grass Pokemon!", "FLIP", "SKIP")
		if main._should_bail(): return
	if not do_flip: return
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("HERBAL SCENT: TAILS!")
		if main._should_bail(): return
		return
	var all_poke: Array = []
	if main.player_active_pokemon != null: all_poke.append({"p": main.player_active_pokemon, "opp": false})
	if main.opponent_active_pokemon != null: all_poke.append({"p": main.opponent_active_pokemon, "opp": true})
	for bp in main.player_bench: all_poke.append({"p": bp, "opp": false})
	for bp in main.opponent_bench: all_poke.append({"p": bp, "opp": true})
	var healed_count = 0
	for entry in all_poke:
		var p = entry["p"]
		if "Grass" in p.metadata.get("types", []):
			p.current_hp = p.get_max_hp()
			main.display_hp_circles_above_align(p, entry["opp"])
			healed_count += 1
	if healed_count > 0:
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_heal_sound)
	await main.show_message("HERBAL SCENT! HEADS! FULLY HEALED " + str(healed_count) + " GRASS POKEMON!")
	if main._should_bail(): return

# FIRE BOOST (neo1-18 Typhlosion): on-play flip — heads: search deck for up to 4 Fire Energy, attach to self
func trigger_neo1_fire_boost(pokemon: card_object, is_opp: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var do_flip: bool = false
	if is_opp:
		do_flip = true
	else:
		do_flip = await main.trainer_effects.gym1_prompt_yes_no(pokemon, "FIRE BOOST", "Flip a coin? Heads = attach up to 4 Fire Energy from deck!", "FLIP", "SKIP")
		if main._should_bail(): return
	if not do_flip: return
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("FIRE BOOST: TAILS!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var fire_in_deck: Array = []
	for c in deck:
		if main.is_typed_energy_card(c, "Fire"):
			fire_in_deck.append(c)
	if fire_in_deck.size() == 0:
		await main.card_ops.reveal_nothing_fits(is_opp, deck, "FIRE BOOST: HEADS! BUT NO FIRE ENERGY IN DECK!")
		if main._should_bail(): return
		return
	var fb_cards: Array = fire_in_deck.slice(0, mini(4, fire_in_deck.size()))
	if not is_opp:
		fb_cards = await main.card_ops.prompt_select_cards(fire_in_deck, 0, mini(4, fire_in_deck.size()), "FIRE BOOST", "Choose up to 4 Fire Energy to attach to Typhlosion", "ATTACH", false, true)
		if main._should_bail(): return
	var picks = fb_cards.size()
	for i in range(picks):
		var e = fb_cards[i]
		deck.erase(e)
		e.current_location = "attached"
		pokemon.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "deck", {})
		if main._should_bail(): return
		main.play_energy_attach_sfx()
	deck.shuffle()
	main.display_active_pokemon_energies(is_opp)
	main.update_deck_icon(is_opp)
	await main.show_message("FIRE BOOST! HEADS! ATTACHED " + str(picks) + " FIRE ENERGY TO TYPHLOSION!")
	if main._should_bail(): return

# ── Active power implementations ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

# DOWNPOUR (neo1-5 Feraligatr): discard a Water Energy from hand as often as you like
func power_neo1_downpour(pokemon: card_object) -> void:
	var is_opp = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
	if is_power_blocked_by_status(pokemon):
		if not is_opp: await main.show_message("DOWNPOUR BLOCKED BY STATUS!")
		return
	var hand = main.opponent_hand if is_opp else main.player_hand
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var water_in_hand: Array = []
	for c in hand:
		if c.metadata.get("supertype","") == "Energy" and "Water" in main.get_energy_provided_by_card(c):
			water_in_hand.append(c)
	if water_in_hand.size() == 0:
		if not is_opp: await main.show_message("NO WATER ENERGY IN HAND TO DISCARD!")
		return
	if is_opp:
		var e = water_in_hand[0]
		var _fr1: Dictionary = main.card_ops.capture_rect(e, "hand", is_opp)
		hand.erase(e)
		e.current_location = "discard"
		discard.append(e)
		await main.card_ops.fly_card(e, "hand", "discard", is_opp, -1, _fr1)
		main.refresh_hand_display(is_opp)
		main.update_discard_pile_display(is_opp)
		await main.show_message("DOWNPOUR: DISCARDED A WATER ENERGY!")
		if main._should_bail(): return
	else:
		var e = await main.card_ops.prompt_select_card(water_in_hand, "DOWNPOUR: DISCARD WATER ENERGY", "Choose a Water Energy to discard (increases Riptide damage)", "DISCARD", true)
		if main._should_bail(): return
		if e == null: return
		var _fr2: Dictionary = main.card_ops.capture_rect(e, "hand", is_opp)
		hand.erase(e)
		e.current_location = "discard"
		discard.append(e)
		await main.card_ops.fly_card(e, "hand", "discard", is_opp, -1, _fr2)
		main.refresh_hand_display(is_opp)
		main.update_discard_pile_display(is_opp)
		await main.show_message("DOWNPOUR: DISCARDED A WATER ENERGY!")
		if main._should_bail(): return

# FIRE RECHARGE (neo1-17 Typhlosion): flip — heads: attach Fire Energy from discard to a Fire Pokemon
func power_neo1_fire_recharge(pokemon: card_object) -> void:
	var is_opp = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
	if is_power_blocked_by_status(pokemon):
		if not is_opp: await main.show_message("FIRE RECHARGE BLOCKED BY STATUS!")
		return
	if pokemon.power_used_this_turn:
		if not is_opp: await main.show_message("FIRE RECHARGE ALREADY USED THIS TURN!")
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("FIRE RECHARGE: TAILS!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var fire_in_discard: Array = []
	for c in discard:
		if main.is_typed_energy_card(c, "Fire"):
			fire_in_discard.append(c)
	if fire_in_discard.size() == 0:
		await main.show_message("FIRE RECHARGE: HEADS! BUT NO FIRE ENERGY IN DISCARD!")
		if main._should_bail(): return
		return
	var fire_poke: Array = []
	var all_p: Array = []
	if main.opponent_active_pokemon != null and is_opp: all_p.append(main.opponent_active_pokemon)
	if main.player_active_pokemon != null and not is_opp: all_p.append(main.player_active_pokemon)
	all_p.append_array(main.opponent_bench if is_opp else main.player_bench)
	for p in all_p:
		if "Fire" in p.metadata.get("types", []):
			fire_poke.append(p)
	if fire_poke.size() == 0:
		await main.show_message("FIRE RECHARGE: HEADS! BUT NO FIRE POKEMON IN PLAY!")
		if main._should_bail(): return
		return
	var target: card_object = null
	var energy: card_object = null
	if is_opp:
		energy = fire_in_discard[0]
		target = main.cpu_ai.cpu_pick_benefit_recipient(fire_poke, "energy", energy)
		if target == null: target = fire_poke[0]
	else:
		if fire_poke.size() == 1: target = fire_poke[0]
		else:
			target = await main.card_ops.prompt_select_card(fire_poke, "FIRE RECHARGE: CHOOSE TARGET", "Choose a Fire Pokemon to attach energy to", "SELECT", false)
			if main._should_bail(): return
		if target == null: return
		if fire_in_discard.size() == 1: energy = fire_in_discard[0]
		else:
			energy = await main.card_ops.prompt_select_card(fire_in_discard, "FIRE RECHARGE: CHOOSE ENERGY", "Choose a Fire Energy from discard", "ATTACH", false)
			if main._should_bail(): return
		if energy == null: return
	discard.erase(energy)
	energy.current_location = "attached"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(is_opp)
	main.update_discard_pile_display(is_opp)
	await main.show_message("FIRE RECHARGE! ATTACHED FIRE ENERGY TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# GLARING GAZE (neo1-42 Noctowl): flip — heads: look at opp hand, remove 1 trainer to deck
func power_neo1_glaring_gaze(pokemon: card_object) -> void:
	var is_opp = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
	if is_power_blocked_by_status(pokemon):
		if not is_opp: await main.show_message("GLARING GAZE BLOCKED BY STATUS!")
		return
	if pokemon.power_used_this_turn:
		if not is_opp: await main.show_message("GLARING GAZE ALREADY USED THIS TURN!")
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("GLARING GAZE: TAILS!")
		if main._should_bail(): return
		return
	var opp_hand = main.player_hand if is_opp else main.opponent_hand
	var opp_deck = main.player_deck if is_opp else main.opponent_deck
	await main.attack_effects._reveal_opp_hand(is_opp, "GLARING GAZE")
	if main._should_bail(): return
	var trainers: Array = []
	for c in opp_hand:
		if c.metadata.get("supertype","") == "Trainer":
			trainers.append(c)
	if trainers.size() == 0:
		await main.show_message("GLARING GAZE: HEADS! BUT OPPONENT HAS NO TRAINER CARDS!")
		if main._should_bail(): return
		return
	await main.show_message("GLARING GAZE: HEADS! LOOKING AT OPPONENT'S HAND...")
	if main._should_bail(): return
	var target: card_object = null
	if is_opp:
		# Deny the opponent whichever Trainer card is most valuable to them.
		target = trainers[0]
		for c in trainers:
			if main.cpu_ai.cpu_score_trainer_card(c) > main.cpu_ai.cpu_score_trainer_card(target): target = c
	else:
		target = await main.card_ops.prompt_select_card(trainers, "GLARING GAZE: CHOOSE TRAINER", "Choose a Trainer card to shuffle into opponent's deck", "SELECT", false)
		if main._should_bail(): return
	if target == null: return
	var _fr1: Dictionary = main.card_ops.capture_rect(target, "hand", not (is_opp))
	opp_hand.erase(target)
	target.current_location = "deck"
	opp_deck.append(target)
	await main.card_ops.fly_card(target, "hand", "deck", not (is_opp), -1, _fr1)
	opp_deck.shuffle()
	main.refresh_hand_display(not is_opp)
	main.update_deck_icon(not is_opp)
	await main.show_message("GLARING GAZE! SHUFFLED " + target.metadata.get("name","").to_upper() + " INTO OPPONENT'S DECK!")
	if main._should_bail(): return

# PLAYFUL PUNCH (neo1-22 Elekid): you may flip — heads: 20 damage to the opponent's Active (apply W/R).
func power_neo1_playful_punch(pokemon: card_object) -> void:
	var is_opp = (pokemon == main.opponent_active_pokemon or pokemon in main.opponent_bench)
	if is_power_blocked_by_status(pokemon):
		if not is_opp: await main.show_message("PLAYFUL PUNCH BLOCKED BY STATUS!")
		return
	if pokemon.power_used_this_turn:
		if not is_opp: await main.show_message("PLAYFUL PUNCH ALREADY USED THIS TURN!")
		return
	# it did 20 straight off EVERY Pokémon in play (both sides, Benches too) and never ended the turn.
	if not is_opp:
		var pp_yes = await main.trainer_effects.gym1_prompt_yes_no(pokemon, "PLAYFUL PUNCH", "Flip a coin? Heads: 20 damage to your opponent's Active. Either way, your turn ends.", "FLIP", "CANCEL")
		if main._should_bail(): return
		if not pp_yes: return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	var target = main.player_active_pokemon if is_opp else main.opponent_active_pokemon
	if not coin:
		await main.show_message("PLAYFUL PUNCH: TAILS!")
		if main._should_bail(): return
	elif target != null:
		var pp_res = main.calculate_final_damage(20, pokemon.get_effective_types(), target, pokemon)
		var pp_dmg: int = int(pp_res["damage"])
		target.current_hp = max(0, target.current_hp - pp_dmg)
		main.display_hp_circles_above_align(target, not is_opp)
		await main.show_message("PLAYFUL PUNCH! HEADS! " + str(pp_dmg) + " DAMAGE TO " + target.metadata.get("name","").to_upper() + "!")
		if main._should_bail(): return
		await main.check_all_knockouts()
		if main._should_bail(): return
	await main.show_message("PLAYFUL PUNCH ENDS THE TURN!")
	if main._should_bail(): return
	if is_opp:
		main.opponent_turn_force_end = true
	else:
		await main.get_tree().create_timer(GameState.match_time(0.4)).timeout
		main.player_end_turn_checks()

# ── CPU activations for neo1 powers ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
######################################################################################################################################################
##################################################### NEO2 (NEO DISCOVERY) POWERS & BODIES ##########################################################
######################################################################################################################################################

func _register_neo2_powers() -> void:
	# Active powers — player-activatable
	_power_dispatch["[Find]"]          = func(p): await power_neo2_unown_find(p)
	_power_dispatch["[Undo]"]          = func(p): await power_neo2_unown_undo(p)
	_power_dispatch["[Observe]"]       = func(p): await power_neo2_unown_observe(p)
	_power_dispatch["Gaze"]            = func(p): await power_neo2_gaze(p)
	_power_dispatch["Revive Friends"]  = func(p): await power_neo2_revive_friends(p)
	_power_dispatch["Revive Fossil"]   = func(p): await power_neo2_revive_fossil(p)

# ─── PASSIVE DAMAGE BONUSES ──────────────────────────────────────────────────

# [Anger] (Unown [A]): Hidden Power does +10 per damage counter on Unown [A] (one [A] max)
func get_unown_anger_bonus(attacker: card_object, is_opponent: bool) -> int:
	if "Unown" not in attacker.metadata.get("name",""):
		return 0
	if is_toxic_gas_active() or main.goop_gas_active: return 0
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var all_poke: Array = []
	if active != null: all_poke.append(active)
	all_poke.append_array(bench)
	var unown_a: card_object = null
	var count = 0
	for p in all_poke:
		if "Unown [A]" in p.metadata.get("name","") or "[Anger]" in str(p.metadata.get("abilities",[])):
			for ab in p.metadata.get("abilities",[]):
				if ab.get("name","") == "[Anger]":
					if p.gaze_suppressed: continue
					count += 1
					if unown_a == null:
						unown_a = p
	if unown_a == null:
		return 0
	if is_power_blocked_by_status(unown_a):
		return 0
	var damage_counters = unown_a.get_damage_counters()
	return damage_counters * 10

# FROG SONG (Politoed neo2-8/27): if 4+ poliwag-line in play, Politoed's attacks do +40
func get_frog_song_bonus(attacker: card_object) -> int:
	if not attacker.has_ability("Frog Song"):
		return 0
	if is_power_blocked_by_status(attacker): return 0
	if is_toxic_gas_active() or main.goop_gas_active: return 0
	if attacker.gaze_suppressed: return 0
	var names = ["Poliwag", "Poliwhirl", "Poliwrath", "Politoed"]
	var count = 0
	var all_poke: Array = []
	if main.player_active_pokemon: all_poke.append(main.player_active_pokemon)
	if main.opponent_active_pokemon: all_poke.append(main.opponent_active_pokemon)
	all_poke.append_array(main.player_bench)
	all_poke.append_array(main.opponent_bench)
	for p in all_poke:
		if p.metadata.get("name","") in names:
			count += 1
	if count > 3:
		return 40
	return 0

# UNOWN TYPE REDUCTIONS: [D]/[M]/[N] — reduce damage from Darkness/Metal/Colorless pokemon by 30
func apply_unown_type_reductions(attacker_pokemon: card_object, defending_pokemon: card_object, damage: int, modifiers: Array) -> int:
	if attacker_pokemon == null or damage <= 0:
		return damage
	if is_toxic_gas_active() or main.goop_gas_active:
		return damage
	var atk_types = attacker_pokemon.metadata.get("types", ["Colorless"])
	# Determine defender's side
	var def_is_player = (defending_pokemon == main.player_active_pokemon or defending_pokemon in main.player_bench)
	var def_bench = main.player_bench if def_is_player else main.opponent_bench
	var def_active = main.player_active_pokemon if def_is_player else main.opponent_active_pokemon
	var def_all: Array = []
	if def_active != null: def_all.append(def_active)
	def_all.append_array(def_bench)
	# [Darkness] — Unown [D]
	if "Darkness" in atk_types:
		var d_count = 0
		for p in def_all:
			for ab in p.metadata.get("abilities",[]):
				if ab.get("name","") == "[Darkness]" and not p.gaze_suppressed:
					d_count += 1
		if d_count == 1:
			damage = max(0, damage - 30)
			modifiers.append("UNOWN [D] -30")
	# [Metal] — Unown [M]
	if "Metal" in atk_types:
		var m_count = 0
		for p in def_all:
			for ab in p.metadata.get("abilities",[]):
				if ab.get("name","") == "[Metal]" and not p.gaze_suppressed:
					m_count += 1
		if m_count == 1:
			damage = max(0, damage - 30)
			modifiers.append("UNOWN [M] -30")
	# [Normal] — Unown [N]
	if "Colorless" in atk_types:
		var n_count = 0
		for p in def_all:
			for ab in p.metadata.get("abilities",[]):
				if ab.get("name","") == "[Normal]" and not p.gaze_suppressed:
					n_count += 1
		if n_count == 1:
			damage = max(0, damage - 30)
			modifiers.append("UNOWN [N] -30")
	return damage

# ─── ON-DAMAGE HOOKS ─────────────────────────────────────────────────────────

# COUNTER (Wobbuffet): if damaged and counter_active, flip — heads: deal equal damage back to attacker
func check_neo2_counter(defender: card_object, attacker: card_object, damage: int, is_def_opp: bool) -> void:
	if not defender.counter_active or damage <= 0 or attacker == null:
		return
	defender.counter_active = false
	if is_toxic_gas_active() or main.goop_gas_active: return
	if is_power_blocked_by_status(defender): return
	var coin = await main.flip_coin(false, is_def_opp)
	if main._should_bail(): return
	if coin:
		attacker.current_hp = max(0, attacker.current_hp - damage)
		var atk_is_opp = not is_def_opp
		main.display_hp_circles_above_align(attacker, atk_is_opp)
		main.show_floating_label("-" + str(damage) + "HP", Vector2(530 if atk_is_opp else 1030, 300), Color.ORANGE, true)
		await main.show_message("COUNTER! " + defender.metadata.get("name","").to_upper() + " DEALS " + str(damage) + " DAMAGE BACK!")
		if main._should_bail(): return
	else:
		await main.show_message("TAILS! COUNTER FAILED!")
		if main._should_bail(): return

# SECRETE POISON (Kakuna): if damaged with secrete_poison_active, attacker poisoned + 10 to each opp bench
func check_neo2_secrete_poison(defender: card_object, attacker: card_object, damage: int, is_def_opp: bool) -> void:
	if not defender.secrete_poison_active or damage <= 0 or attacker == null:
		return
	defender.secrete_poison_active = false
	if is_toxic_gas_active() or main.goop_gas_active: return
	main.card_ops.apply_status(attacker, "Poisoned", not is_def_opp)
	await main.show_message("SECRETE POISON! " + attacker.metadata.get("name","").to_upper() + " IS POISONED!")
	if main._should_bail(): return
	var opp_bench = main.player_bench if is_def_opp else main.opponent_bench
	for bp in opp_bench:
		if bp.current_hp > 0:
			await main.card_ops.apply_bench_damage(bp, 10, not is_def_opp)
	await main.check_all_knockouts()
	if main._should_bail(): return

# ─── SPIKES (Forretress neo2-2/21): 10 damage to bench→active switch target ─
func check_spikes(new_active: card_object, is_new_active_opp: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var forretress_bench = main.opponent_bench if not is_new_active_opp else main.player_bench
	var forretress_active = main.opponent_active_pokemon if not is_new_active_opp else main.player_active_pokemon
	var forretress_side: Array = []
	if forretress_active != null: forretress_side.append(forretress_active)
	forretress_side.append_array(forretress_bench)
	for p in forretress_side:
		if "Forretress" not in p.metadata.get("name",""):
			continue
		if is_power_blocked_by_status(p):
			continue
		if p.gaze_suppressed:
			continue
		var has_spikes = false
		for ab in p.metadata.get("abilities",[]):
			if ab.get("name","") == "Spikes":
				has_spikes = true
				break
		if not has_spikes:
			continue
		if new_active.current_hp > 0:
			new_active.current_hp = max(0, new_active.current_hp - 10)
			main.display_hp_circles_above_align(new_active, is_new_active_opp)
			main.show_floating_label("-10HP", Vector2(530 if is_new_active_opp else 1030, 300), Color.WHITE, true)
			await main.show_message("SPIKES! " + p.metadata.get("name","").to_upper() + " DEALS 10 DAMAGE TO " + new_active.metadata.get("name","").to_upper() + "!")
			if main._should_bail(): return
		break

# ─── ENERGY EVOLUTION (Eevee neo2-38): on energy attach, flip for matching evo
func check_energy_evolution(eevee: card_object, energy: card_object, is_opponent: bool) -> void:
	if "Eevee" not in eevee.metadata.get("name",""):
		return
	var has_ee = false
	for ab in eevee.metadata.get("abilities",[]):
		if ab.get("name","") == "Energy Evolution":
			has_ee = true
			break
	if not has_ee: return
	if is_power_blocked_by_status(eevee): return
	if is_toxic_gas_active() or main.goop_gas_active: return
	if eevee.gaze_suppressed: return
	var energy_types = main.get_energy_provided_by_card(energy)
	if energy_types.is_empty(): return
	# neo2 Eevee flips a coin (heads = evolve); ex10 Eevee has no coin and is "you may" (optional).
	var ee_text := ""
	for ab in eevee.metadata.get("abilities", []):
		if ab.get("name","") == "Energy Evolution": ee_text = ab.get("text","").to_lower()
	if "flip a coin" in ee_text:
		var coin = await main.flip_coin(false, is_opponent)
		if main._should_bail(): return
		if not coin:
			await main.show_message("ENERGY EVOLUTION: TAILS! NO EVOLUTION!")
			if main._should_bail(): return
			return
	else:
		# Optional: let the player decline; the CPU always evolves when a target exists.
		if not is_opponent:
			var do_it = await main.trainer_effects.gym1_prompt_yes_no(eevee, "ENERGY EVOLUTION", "Search your deck to evolve Eevee?", "YES", "NO")
			if main._should_bail(): return
			if not do_it: return
	var energy_type = energy_types[0]
	await main.show_message("ENERGY EVOLUTION! SEARCHING FOR " + energy_type.to_upper() + "-TYPE EVO...")
	if main._should_bail(): return
	var evo_filter = func(c: card_object) -> bool:
		if "evolvesFrom" not in c.metadata or c.metadata["evolvesFrom"] != "Eevee":
			return false
		var evo_types = c.metadata.get("types",[])
		return energy_type in evo_types
	var found = await main.card_ops.search_deck_to_hand(is_opponent, evo_filter, "ENERGY EVOLUTION: CHOOSE EVO OF MATCHING TYPE", 1)
	if main._should_bail(): return
	if found.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opponent, (main.opponent_deck if is_opponent else main.player_deck), "NO MATCHING EVOLUTION FOUND IN DECK!")
		if main._should_bail(): return
		return
	var evo_card: card_object = found[0]
	# It now goes through the real evolution path (perform_evolution).
	await main.attack_effects.r3_evolve_with(eevee, evo_card, is_opponent)
	if main._should_bail(): return
	(main.opponent_deck if is_opponent else main.player_deck).shuffle()
	main.update_deck_icon(is_opponent)
	await main.show_message("ENERGY EVOLUTION! EEVEE EVOLVED INTO " + evo_card.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# ─── ACTIVE POWERS ────────────────────────────────────────────────────────────

# [FIND] (Unown [F]): if F,I,N,D all on bench, search deck for a Trainer
func power_neo2_unown_find(unown_f: card_object) -> void:
	if unown_f.power_used_this_turn: return
	var bench = main.player_bench
	var names_on_bench = bench.map(func(p): return p.metadata.get("name",""))
	var has_i = names_on_bench.any(func(n): return "Unown [I]" in n)
	var has_n = names_on_bench.any(func(n): return "Unown [N]" in n)
	var has_d = names_on_bench.any(func(n): return "Unown [D]" in n)
	if not (has_i and has_n and has_d):
		await main.show_message("[FIND] REQUIRES UNOWN [F], [I], [N], AND [D] ON BENCH!")
		if main._should_bail(): return
		return
	unown_f.power_used_this_turn = true
	var found = await main.card_ops.search_deck_to_hand(false, func(c): return c.metadata.get("supertype","") == "Trainer", "[FIND]: CHOOSE A TRAINER CARD", 1)
	if main._should_bail(): return
	if found.is_empty():
		await main.card_ops.reveal_nothing_fits(false, main.player_deck, "NO TRAINER CARD FOUND IN DECK!")
		if main._should_bail(): return
		return
	await main.show_message("[FIND]! TRAINER CARD ADDED TO HAND!")
	if main._should_bail(): return

# [UNDO] (Unown [U]): if U,N,D,O all on bench, return active + attachments to hand
func power_neo2_unown_undo(unown_u: card_object) -> void:
	if unown_u.power_used_this_turn: return
	var is_opp: bool = unown_u.is_owner_opp(main)
	var bench = main.opponent_bench if is_opp else main.player_bench
	var names_on_bench = bench.map(func(p): return p.metadata.get("name",""))
	var has_u = names_on_bench.any(func(n): return "Unown [U]" in n)
	var has_n = names_on_bench.any(func(n): return "Unown [N]" in n)
	var has_d = names_on_bench.any(func(n): return "Unown [D]" in n)
	var has_o = names_on_bench.any(func(n): return "Unown [O]" in n)
	if not (has_u and has_n and has_d and has_o):
		if not is_opp:
			await main.show_message("[UNDO] REQUIRES UNOWN [U], [N], [D], AND [O] ON YOUR BENCH!")
			if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if active == null:
		return
	if bench.is_empty():
		if not is_opp:
			await main.show_message("[UNDO]: YOU HAVE NO BENCHED POKEMON TO REPLACE YOUR ACTIVE!")
			if main._should_bail(): return
		return
	if not is_opp:
		var yes = await main.trainer_effects.gym1_prompt_yes_no(unown_u, "[UNDO]", "Return " + active.metadata.get("name","") + " and all cards attached to it to your hand?", "YES", "NO")
		if main._should_bail(): return
		if not yes: return
	else:
		await announce_cpu_power(unown_u, "[Undo]")
		if main._should_bail(): return
	unown_u.power_used_this_turn = true
	var aname: String = active.metadata.get("name","")
	await main.attack_effects.gym1_return_pokemon_to_hand(active, is_opp)
	if main._should_bail(): return
	main.refresh_hand_display(is_opp)
	await main.show_message("[UNDO]! " + aname.to_upper() + " AND ITS CARDS RETURNED TO HAND!")
	if main._should_bail(): return
	await main.handle_post_knockout(is_opp)
	if main._should_bail(): return

# [OBSERVE] (Unown [O]): look at top 5 of opponent's deck
func power_neo2_unown_observe(unown_o: card_object) -> void:
	if unown_o.power_used_this_turn: return
	unown_o.power_used_this_turn = true
	# Now: the deck of the user's opponent; only the human gets a screen.
	var is_opp = unown_o.is_owner_opp(main)
	var deck = main.player_deck if is_opp else main.opponent_deck
	if deck.is_empty():
		await main.show_message("OPPONENT'S DECK IS EMPTY!")
		if main._should_bail(): return
		return
	var top5 = []
	for i in range(min(5, deck.size())):
		top5.append(deck[i])
	if is_opp:
		await main.show_message("[OBSERVE]! YOUR OPPONENT LOOKED AT THE TOP " + str(top5.size()) + " CARDS OF YOUR DECK.")
		if main._should_bail(): return
		return
	await main.card_ops.show_cards(top5, "[OBSERVE]: OPPONENT'S TOP " + str(top5.size()), "They go back in the same order")
	if main._should_bail(): return

# GAZE (Igglybuff neo2-40): choose 1 opponent bench pokemon with a power; suppress its power until EOT
func power_neo2_gaze(igglybuff: card_object) -> void:
	if igglybuff.power_used_this_turn: return
	var opp_bench = main.opponent_bench
	var valid_targets: Array = []
	for bp in opp_bench:
		for ab in bp.metadata.get("abilities",[]):
			if ab.get("type","") in ["Pokémon Power","Pokemon Power","Poké-Power","Poke-Power"]:
				valid_targets.append(bp)
				break
	if valid_targets.is_empty():
		await main.show_message("GAZE: NO OPPONENT BENCH POKEMON WITH A POWER!")
		if main._should_bail(): return
		return
	igglybuff.power_used_this_turn = true
	var target: card_object = null
	target = await main.card_ops.prompt_select_card(valid_targets, "GAZE", "Choose opponent bench pokemon to suppress", "SELECT", true)
	if main._should_bail(): return
	if target == null: return
	target.gaze_suppressed = true
	await main.show_message("GAZE! " + target.metadata.get("name","").to_upper() + "'S POWER IS SUPPRESSED THIS TURN!")
	if main._should_bail(): return

# REVIVE FRIENDS (Kabuto neo2-56): flip — if heads, search deck for Kabuto and bench it
func power_neo2_revive_friends(kabuto: card_object) -> void:
	if kabuto.power_used_this_turn: return
	if is_power_blocked_by_status(kabuto): return
	var is_opponent = (kabuto == main.opponent_active_pokemon or kabuto in main.opponent_bench)
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.size() >= main.get_max_bench_size():
		await main.show_message("REVIVE FRIENDS: BENCH IS FULL!")
		if main._should_bail(): return
		return
	kabuto.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! REVIVE FRIENDS FAILED!")
		if main._should_bail(): return
		return
	# Treat the new Kabuto as a Basic" — the Kabuto it finds is a Stage 1, so the old is_basic_pokemon filter meant this Power
	# could never find anything (autotester CPU-usage report: used 0 times).
	var found = await main.card_ops.search_deck_to_hand(is_opponent, func(c): return c.metadata.get("name","") == "Kabuto" and c.metadata.get("supertype","") == "Pokémon", "REVIVE FRIENDS: CHOOSE KABUTO TO BENCH", 1)
	if main._should_bail(): return
	if found.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opponent, (main.opponent_deck if is_opponent else main.player_deck), "NO KABUTO FOUND IN DECK!")
		if main._should_bail(): return
		return
	var new_kabuto = found[0]
	var hand = main.opponent_hand if is_opponent else main.player_hand
	hand.erase(new_kabuto)
	var placed = main.card_ops.place_on_bench(new_kabuto, is_opponent)
	if placed:
		await main.show_message("REVIVE FRIENDS! KABUTO JOINED THE BENCH!")
		if main._should_bail(): return

# REVIVE FOSSIL (Omanyte neo2-60): flip — if heads, search deck for any fossil evo, bench it as Basic
func power_neo2_revive_fossil(omanyte: card_object) -> void:
	if omanyte.power_used_this_turn: return
	if is_power_blocked_by_status(omanyte): return
	var is_opponent = (omanyte == main.opponent_active_pokemon or omanyte in main.opponent_bench)
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.size() >= main.get_max_bench_size():
		await main.show_message("REVIVE FOSSIL: BENCH IS FULL!")
		if main._should_bail(): return
		return
	omanyte.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! REVIVE FOSSIL FAILED!")
		if main._should_bail(): return
		return
	var fossil_filter = func(c: card_object) -> bool:
		return "Mysterious Fossil" in c.metadata.get("evolvesFrom","") and "Stage 1" in c.metadata.get("subtypes",[])
	var found = await main.card_ops.search_deck_to_hand(is_opponent, fossil_filter, "REVIVE FOSSIL: CHOOSE FOSSIL POKEMON TO BENCH", 1)
	if main._should_bail(): return
	if found.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opponent, (main.opponent_deck if is_opponent else main.player_deck), "NO FOSSIL POKEMON FOUND IN DECK!")
		if main._should_bail(): return
		return
	var fossil_poke = found[0]
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var _fr1: Dictionary = main.card_ops.capture_rect(fossil_poke, "hand", is_opponent)
	hand.erase(fossil_poke)
	fossil_poke.placed_on_field_this_turn = true
	fossil_poke.current_location = "bench"
	fossil_poke.current_hp = fossil_poke.get_max_hp()
	bench.append(fossil_poke)
	await main.card_ops.fly_card(fossil_poke, "hand", "play", is_opponent, -1, _fr1)
	main.display_pokemon(is_opponent)
	await main.show_message("REVIVE FOSSIL! " + fossil_poke.metadata.get("name","").to_upper() + " WAS PLACED ON THE BENCH!")
	if main._should_bail(): return

# ─── ON-PLAY TRIGGERS ────────────────────────────────────────────────────────

# [ENGAGE] (Unown [E] neo2-67): when played, both sides may shuffle and draw 4
func trigger_neo2_unown_engage(unown_e: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var has_engage = false
	for ab in unown_e.metadata.get("abilities",[]):
		if ab.get("name","") == "[Engage]":
			has_engage = true
			break
	if not has_engage: return
	await main.show_message("[ENGAGE]! UNOWN [E] WAS PLAYED!")
	if main._should_bail(): return
	# Opponent of the player who played it can choose to draw
	var opp_of_player = not is_opponent
	var opp_hand = main.opponent_hand if opp_of_player else main.player_hand
	var opp_deck = main.opponent_deck if opp_of_player else main.player_deck
	# Each side now decides its own: the human is asked, the CPU redraws a small hand.
	var should_opp_draw = false
	if opp_of_player:  # the CPU decides for itself
		should_opp_draw = (opp_hand.size() < 5)
	else:
		should_opp_draw = await main.trainer_effects.gym1_prompt_yes_no(main.player_active_pokemon, "[ENGAGE]", "Your opponent played Unown [E]. Shuffle your hand into your deck and draw 4 cards?", "YES", "NO")
		if main._should_bail(): return
	if should_opp_draw and opp_deck.size() > 0:
		var _hj: Array = main.card_ops.lift_cards(opp_hand, "hand", opp_of_player)
		for c in opp_hand.duplicate():
			c.current_location = "deck"
			opp_deck.append(c)
		opp_hand.clear()
		opp_deck.shuffle()
		main.refresh_hand_display(opp_of_player)
		await main.card_ops.fly_lifted(_hj, "deck", opp_of_player)
		if main._should_bail(): return
		main.update_deck_icon(opp_of_player)
		await main.card_ops.draw_n(opp_of_player, 4)
		if main._should_bail(): return
		main.refresh_hand_display(opp_of_player)
		await main.show_message("[ENGAGE]: OPPONENT SHUFFLED AND DREW 4!")
		if main._should_bail(): return
	# Player who played it always gets the option
	var player_hand = main.opponent_hand if is_opponent else main.player_hand
	var player_deck = main.opponent_deck if is_opponent else main.player_deck
	var should_draw = false
	if is_opponent:
		should_draw = (player_hand.size() < 5)
	else:
		should_draw = await main.trainer_effects.gym1_prompt_yes_no(unown_e, "[ENGAGE]", "Shuffle your hand into your deck and draw 4 cards?", "YES", "NO")
		if main._should_bail(): return
	if should_draw and player_deck.size() > 0:
		var _hj: Array = main.card_ops.lift_cards(player_hand, "hand", is_opponent)
		for c in player_hand.duplicate():
			c.current_location = "deck"
			player_deck.append(c)
		player_hand.clear()
		player_deck.shuffle()
		main.refresh_hand_display(is_opponent)
		await main.card_ops.fly_lifted(_hj, "deck", is_opponent)
		if main._should_bail(): return
		main.update_deck_icon(is_opponent)
		await main.card_ops.draw_n(is_opponent, 4)
		if main._should_bail(): return
		main.refresh_hand_display(is_opponent)
		await main.show_message("[ENGAGE]: " + ("OPPONENT" if is_opponent else "YOU") + " SHUFFLED AND DREW 4!")
		if main._should_bail(): return

# [INCREASE] (Unown [I] neo2-68): when played, may search deck for any Unown and bench it
func trigger_neo2_unown_increase(unown_i: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var has_inc = false
	for ab in unown_i.metadata.get("abilities",[]):
		if ab.get("name","") == "[Increase]":
			has_inc = true
			break
	if not has_inc: return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.size() >= main.get_max_bench_size():
		return
	var found = await main.card_ops.search_deck_to_hand(is_opponent, func(c): return "Unown" in c.metadata.get("name","") and main.is_basic_pokemon(c), "[INCREASE]: CHOOSE AN UNOWN TO BENCH", 1)
	if main._should_bail(): return
	if found.is_empty():
		return
	var new_unown = found[0]
	var hand = main.opponent_hand if is_opponent else main.player_hand
	hand.erase(new_unown)
	var placed = main.card_ops.place_on_bench(new_unown, is_opponent)
	if placed:
		await main.show_message("[INCREASE]! " + new_unown.metadata.get("name","").to_upper() + " PLACED ON BENCH!")
		if main._should_bail(): return

# ─── FLAG CLEARING ────────────────────────────────────────────────────────────

func clear_neo2_flags_end_of_turn(is_opponent: bool) -> void:
	# Its own protections (Counter, Secrete Poison, Slime) lasted through the turn that just ended.
	for p in main.card_ops.get_all_pokemon_in_play(is_opponent):
		p.counter_active = false
		p.secrete_poison_active = false
		p.slime_active = false
		p.gaze_suppressed = false
	for p in main.card_ops.get_all_pokemon_in_play(not is_opponent):
		p.pursuit_active = false

# ─── CPU PHASE ────────────────────────────────────────────────────────────────

func cpu_phase_neo2_powers() -> void:
	var toxic = is_toxic_gas_active()
	if toxic: return
	# Revive Friends (Kabuto): use if bench not full and Kabuto in deck
	var kabuto = _find_cpu_pokemon_with_power("Revive Friends")
	if kabuto != null and not kabuto.power_used_this_turn and not _cpu_power_locked(kabuto):
		if main.opponent_bench.size() < main.get_max_bench_size():
			var has_kabuto_in_deck = false
			for c in main.opponent_deck:
				if c.metadata.get("name","") == "Kabuto" and c.metadata.get("supertype","") == "Pokémon":
					has_kabuto_in_deck = true
					break
			if has_kabuto_in_deck:
				await announce_cpu_power(kabuto, "Revive Friends")
				if main._should_bail(): return
				await power_neo2_revive_friends(kabuto)
				if main._should_bail(): return
	# Revive Fossil (Omanyte): use if bench not full and fossil in deck
	var omanyte = _find_cpu_pokemon_with_power("Revive Fossil")
	if omanyte != null and not omanyte.power_used_this_turn and not _cpu_power_locked(omanyte):
		if main.opponent_bench.size() < main.get_max_bench_size():
			var has_fossil = false
			for c in main.opponent_deck:
				if "Mysterious Fossil" in c.metadata.get("evolvesFrom",""):
					has_fossil = true
					break
			if has_fossil:
				await announce_cpu_power(omanyte, "Revive Fossil")
				if main._should_bail(): return
				await power_neo2_revive_fossil(omanyte)
				if main._should_bail(): return
	# [Find] (Unown [F]): use if FIND combo on bench and CPU needs a trainer
	var find_combo = _check_unown_combo_on_cpu_bench(["[F]","[I]","[N]","[D]"])
	if find_combo:
		var unown_f = _find_cpu_pokemon_with_power("[Find]")
		if unown_f != null and not unown_f.power_used_this_turn:
			await announce_cpu_power(unown_f, "[Find]")
			if main._should_bail(): return
			await power_neo2_unown_find(unown_f)
			if main._should_bail(): return
	# Gaze (Igglybuff): use if opponent has a powerful bench power
	var igglybuff = _find_cpu_pokemon_with_power("Gaze")
	if igglybuff != null and not igglybuff.power_used_this_turn and not _cpu_power_locked(igglybuff):
		var opp_bench_powers: Array = []
		for bp in main.player_bench:
			for ab in bp.metadata.get("abilities",[]):
				if ab.get("type","") in ["Pokémon Power","Pokemon Power","Poké-Power","Poke-Power"] and not ab.get("name","") in ["Spikes", "Frog Song"]:
					opp_bench_powers.append(bp)
					break
		if not opp_bench_powers.is_empty():
			igglybuff.power_used_this_turn = true
			var target = opp_bench_powers[0]
			target.gaze_suppressed = true
			await main.show_message("GAZE! OPPONENT'S " + target.metadata.get("name","").to_upper() + "'S POWER IS SUPPRESSED!")
			if main._should_bail(): return

func _check_unown_combo_on_cpu_bench(letters: Array) -> bool:
	var all_opp: Array = []
	if main.opponent_active_pokemon: all_opp.append(main.opponent_active_pokemon)
	all_opp.append_array(main.opponent_bench)
	for letter in letters:
		var found = false
		for p in all_opp:
			if letter in p.metadata.get("name",""):
				found = true
				break
		if not found: return false
	return true

func cpu_phase_neo1_powers() -> void:
	var toxic = is_toxic_gas_active()
	if toxic: return
	# Fire Recharge (Typhlosion): flip to attach Fire from discard
	var typhlosion = _find_cpu_pokemon_with_power("Fire Recharge")
	if typhlosion != null and not typhlosion.power_used_this_turn and not _cpu_power_locked(typhlosion):
		var fire_in_discard = false
		for c in main.opponent_discard_pile:
			if c.metadata.get("supertype","") == "Energy" and "Fire" in main.get_energy_provided_by_card(c):
				fire_in_discard = true
				break
		var fr_needy: bool = main.card_ops.get_all_pokemon_in_play(true).any(func(p): return "Fire" in p.metadata.get("types", []) and _r4_min_unmet(p) > 0 and _r4_min_unmet(p) < 99)
		if fire_in_discard and fr_needy:
			await announce_cpu_power(typhlosion, "Fire Recharge")
			if main._should_bail(): return
			await power_neo1_fire_recharge(typhlosion)
			if main._should_bail(): return
	# Glaring Gaze (Noctowl): use if player has trainers in hand
	var noctowl = _find_cpu_pokemon_with_power("Glaring Gaze")
	if noctowl != null and not noctowl.power_used_this_turn and not _cpu_power_locked(noctowl):
		var player_has_trainer = false
		for c in main.player_hand:
			if c.metadata.get("supertype","") == "Trainer":
				player_has_trainer = true
				break
		if player_has_trainer:
			await announce_cpu_power(noctowl, "Glaring Gaze")
			if main._should_bail(): return
			await power_neo1_glaring_gaze(noctowl)
			if main._should_bail(): return
	# Downpour (Feraligatr): discard surplus water from hand to boost Riptide
	# Keeps at least 1 water in hand as a buffer; stops if Riptide already KOs the target
	var feraligtr = _find_cpu_pokemon_with_power("Downpour")
	if feraligtr != null and not _cpu_power_locked(feraligtr):
		var has_riptide = false
		for atk in feraligtr.metadata.get("attacks", []):
			if atk.get("name","").to_lower() == "riptide":
				has_riptide = true
				break
		if has_riptide:
			var water_in_discard = 0
			for c in main.opponent_discard_pile:
				if c.metadata.get("supertype","") == "Energy" and "Water" in main.get_energy_provided_by_card(c):
					water_in_discard += 1
			var opp_active_hp = main.player_active_pokemon.current_hp if main.player_active_pokemon != null else 999
			var downpour_announced: bool = false
			var discarded = 0
			while discarded < 3:
				var water_hand_count = 0
				for c in main.opponent_hand:
					if c.metadata.get("supertype","") == "Energy" and "Water" in main.get_energy_provided_by_card(c):
						water_hand_count += 1
				if water_hand_count <= 1:
					break
				if 10 + (water_in_discard + discarded) * 10 >= opp_active_hp:
					break
				if not downpour_announced:
					downpour_announced = true
					await announce_cpu_power(feraligtr, "Downpour")
					if main._should_bail(): return
				await power_neo1_downpour(feraligtr)
				if main._should_bail(): return
				discarded += 1
	var elekid = _find_cpu_pokemon_with_power("Playful Punch")
	if elekid != null and not elekid.power_used_this_turn and not _cpu_power_locked(elekid):
		var pp_use := false
		var pp_t = main.player_active_pokemon
		if pp_t != null and int(main.calculate_final_damage(20, elekid.get_effective_types(), pp_t, elekid)["damage"]) >= pp_t.current_hp:
			pp_use = true
		var pp_act = main.opponent_active_pokemon
		if not pp_use and pp_act != null and main.cpu_ai.cpu_final_power_check:
			pp_use = not main.get_attacks_for_card(pp_act).any(func(a): return main.cpu_ai.get_unmet_energy_count(a, pp_act) == 0)
		if pp_use:
			await announce_cpu_power(elekid, "Playful Punch")
			if main._should_bail(): return
			await power_neo1_playful_punch(elekid)
			if main._should_bail(): return

######################################################################################################################################################
##################################################### NEO3 (NEO REVELATION) POWERS & BODIES ##########################################################
######################################################################################################################################################

func _register_neo3_powers() -> void:
	_power_dispatch["Electromagnetic Power"] = func(p): await power_neo3_electromagnetic_power(p)
	_power_dispatch["Energy Converter"]     = func(p): await power_neo3_energy_converter(p)
	_power_dispatch["Submerge"]             = func(p): await power_neo3_submerge(p)
	_power_dispatch["[Bear]"]               = func(p): await power_neo3_unown_bear(p)
	_power_dispatch["[Yield]"]              = func(p): await power_neo3_unown_yield(p)

# ── PASSIVE BODIES ──────────────────────────────────────────────────────────────


# LIGHTNING BURST (neo3-13 Raikou): whenever you attach a Lightning Energy card from your hand to Raikou, if your
# opponent has any Benched Pokémon, HE OR SHE chooses 1 of them and switches it with the Defending Pokémon.
func check_lightning_burst(pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if pokemon == null or energy_card == null: return
	if not pokemon.uid.begins_with("neo3-"): return
	if not pokemon.has_ability("Lightning Burst"): return
	if pokemon.gaze_suppressed or is_power_blocked(pokemon): return
	if "Lightning" not in main.get_energy_provided_by_card(energy_card): return
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	if opp_bench.is_empty(): return
	await main.show_message("LIGHTNING BURST! YOUR OPPONENT MUST SWITCH IN A BENCHED POKEMON!" if not is_opponent else "LIGHTNING BURST! SWITCH IN ONE OF YOUR BENCHED POKEMON!")
	if main._should_bail(): return
	await main.attack_effects.apply_force_switch({"type": "force_switch", "target": "defender", "chooser": "defender", "flip": "none"}, is_opponent)

# MAGMA POOL (neo3-33 Magcargo): if Magcargo is your Active Pokémon and moves to the Bench, remove 1 Fire Energy
# card attached to Magcargo, if any, and attach it to the new Active Pokémon.
func check_magma_pool(retreating: card_object, new_active: card_object, is_opponent: bool) -> void:
	if retreating == null or new_active == null: return
	if not retreating.has_ability("Magma Pool"): return
	if retreating.gaze_suppressed or is_power_blocked(retreating): return
	var mp_fire: Array = retreating.attached_energies.filter(func(e): return "Fire" in main.get_energy_provided_by_card(e))
	if mp_fire.is_empty(): return
	var mp_e = await main.attack_effects.r4_pick_own_energy(retreating, mp_fire, is_opponent, "MAGMA POOL: MOVE WHICH FIRE ENERGY TO THE NEW ACTIVE?")
	if main._should_bail() or mp_e == null: return
	var _emr_6616: Dictionary = main.card_ops.capture_rect(mp_e, "attached", false)
	retreating.attached_energies.erase(mp_e)
	mp_e.current_location = "active"
	new_active.attached_energies.append(mp_e)
	await main.card_ops.fly_attach(mp_e, "attached", _emr_6616)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	await main.show_message("MAGMA POOL! MOVED " + mp_e.metadata.get("name","").to_upper() + " TO " + new_active.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# [KEEP] (neo3-58 Unown [K]): your opponent's attacks, Pokémon Powers and Trainer cards can't discard Energy cards
# from your Pokémon with Unown in their names. was written as a Murkrow-only Trainer block and never
# called.
func keep_protects_energy(holder: card_object) -> bool:
	if holder == null or "Unown" not in holder.metadata.get("name",""):
		return false
	var owner_is_opp = holder.is_owner_opp(main)
	if main.opponents_turn_active == owner_is_opp:
		return false   # the owner's own effects can still discard
	for p in main.card_ops.get_all_pokemon_in_play(owner_is_opp):
		if p.has_ability("[Keep]") and not p.gaze_suppressed and not is_power_blocked(p):
			return true
	return false

# ALLERGIC POLLEN (neo3-35 Parasect): as long as Parasect is in play, cards in any player's discard pile are not
# affected by attacks or Pokémon Powers. was written as "poison the attacker" (and never called).
var neo3_power_resolving: bool = false
func is_allergic_pollen_active() -> bool:
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.has_ability("Allergic Pollen") and not p.gaze_suppressed and not is_power_blocked(p):
				return true
	return false

# True when an attack or Pokémon Power is resolving right now and Allergic Pollen shields the discard piles.
func allergic_pollen_blocks_discard() -> bool:
	if not (main.attack_effects.is_attack_in_progress() or neo3_power_resolving):
		return false
	return is_allergic_pollen_active()

# HARD SHELL (neo3-51 Shuckle): if damage is ≤ 40, reduce it to 10
# Called from calculate_final_damage in Main_Match after all modifiers.
func apply_hard_shell(defender: card_object, damage: int, modifiers_applied: Array) -> int:
	if defender == null: return damage
	for ab in defender.metadata.get("abilities",[]):
		if ab.get("name","") == "Hard Shell":
			if not defender.gaze_suppressed and not is_power_blocked_by_status(defender):
				if not is_toxic_gas_active() and not main.goop_gas_active:
					if damage <= 40:
						modifiers_applied.append("Hard Shell (→10)")
						return 10
	return damage

# ── NEO3 FLAG CLEARING ─────────────────────────────────────────────────────────

func clear_neo3_flags_end_of_turn(is_opponent: bool) -> void:
	# Its own next-turn protections expire now; Triggered Poison and Dark Tentacle sit on the Pokémon the
	# attack hit and last through that Pokémon's owner's turn, so they are cleared on the side whose turn just
	# ended.
	clear_neo3_energy_converter()
	for p in main.card_ops.get_all_pokemon_in_play(is_opponent):
		p.submerge_active = false
		p.neo4_prevent_high_damage = 0
		p.neo4_counter_flip_20 = false
		p.neo4_prevent_bench_damage = false
	for p in main.card_ops.get_all_pokemon_in_play(not is_opponent):
		p.triggered_poison_active = false
		p.neo4_cant_evolve_next_turn = false

# ── NEO4 FLAG CLEARING ─────────────────────────────────────────────────────────
# Clears per-turn neo4 flags for the side that just finished their own turn.
# is_opponent: true = clear opponent's pokemon, false = clear player's pokemon.
func clear_neo4_flags_end_of_turn(is_opponent: bool) -> void:
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var all_poke: Array = []
	if active != null: all_poke.append(active)
	all_poke.append_array(bench)
	for p in all_poke:
		p.perform_damage_stored = 0

# ── TRIGGERED POISON (neo3-4 Crobat) ─────────────────────────────────────────

func check_triggered_poison(pokemon: card_object, is_opponent: bool) -> void:
	if pokemon == null: return
	if pokemon.triggered_poison_active and not pokemon.is_poisoned:
		pokemon.is_poisoned = true
		pokemon.poison_damage = 10
		pokemon.triggered_poison_active = false
		main.update_status_icons(pokemon, is_opponent)

# ── TIME TRAVEL (neo3-3 Celebi) ───────────────────────────────────────────────

# Called just before a KO in check_and_handle_knockout.
func check_time_travel(pokemon: card_object, is_opponent: bool) -> bool:
	if pokemon == null: return false
	var has_tt = false
	for ab in pokemon.metadata.get("abilities",[]):
		if ab.get("name","") == "Time Travel":
			has_tt = true
			break
	if not has_tt: return false
	if is_power_blocked_by_status(pokemon): return false
	if is_toxic_gas_active() or main.goop_gas_active: return false
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return false
	if not coin:
		await main.show_message("TIME TRAVEL: TAILS — " + pokemon.metadata.get("name","").to_upper() + " IS KNOCKED OUT!")
		if main._should_bail(): return false
		return false
	# Heads: shuffle Celebi + all attached cards into deck
	var own_deck = main.opponent_deck if is_opponent else main.player_deck
	var all_attached: Array = []
	all_attached.append_array(pokemon.attached_energies)
	all_attached.append_array(pokemon.attached_cards)
	all_attached.append_array(pokemon.attached_pre_evolutions)
	for c in all_attached:
		c.current_location = "deck"
		own_deck.append(c)
		main.card_ops.fly_card(c, "attached", "deck", is_opponent)
	pokemon.attached_energies.clear()
	pokemon.attached_cards.clear()
	main.card_ops.release_special_forms(pokemon, is_opponent, "deck")
	pokemon.attached_pre_evolutions.clear()
	pokemon.current_hp = pokemon.get_max_hp()
	pokemon.current_location = "deck"
	own_deck.append(pokemon)
	main.card_ops.fly_card(pokemon, "play", "deck", is_opponent, -1, {})
	own_deck.shuffle()
	# Remove from active/bench
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if own_active == pokemon:
		if is_opponent:
			main.opponent_active_pokemon = null
		else:
			main.player_active_pokemon = null
	else:
		var own_bench = main.opponent_bench if is_opponent else main.player_bench
		own_bench.erase(pokemon)
	main.update_deck_icon(is_opponent)
	await main.show_message("TIME TRAVEL! HEADS! " + pokemon.metadata.get("name","").to_upper() + " WAS SHUFFLED BACK INTO THE DECK!")
	if main._should_bail(): return true
	return true

# ── ACTIVE POWERS ─────────────────────────────────────────────────────────────
# Rewritten from the printed text.

# SOFTBOILED (neo3-2 Blissey): when you play Blissey from your hand (evolving Chansey), you may flip a coin.
func trigger_neo3_softboiled(blissey: card_object, is_opponent: bool) -> void:
	if blissey == null or not blissey.has_ability("Softboiled"): return
	if blissey.gaze_suppressed or is_power_blocked(blissey): return
	if blissey.get_damage_counters() <= 0: return
	if not is_opponent:
		var sb_yes = await main.trainer_effects.gym1_prompt_yes_no(blissey, "SOFTBOILED", "Flip a coin? Heads: remove 8 damage counters from Blissey. Tails: remove 4.", "FLIP", "NO")
		if main._should_bail(): return
		if not sb_yes: return
	else:
		await announce_cpu_power(blissey, "Softboiled")
		if main._should_bail(): return
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	var amt = 80 if coin else 40
	await main.card_ops.heal_pokemon(blissey, amt, is_opponent)
	if main._should_bail(): return
	await main.show_message("SOFTBOILED! " + ("HEADS" if coin else "TAILS") + " — REMOVED UP TO " + str(amt / 10) + " DAMAGE COUNTERS FROM BLISSEY!")
	if main._should_bail(): return

# HOWL (neo3-6 Entei): when you play Entei from your hand, you may discard the top 5 cards of your deck.
func trigger_neo3_howl(entei: card_object, is_opponent: bool) -> void:
	if entei == null or not entei.has_ability("Howl"): return
	if entei.gaze_suppressed or is_power_blocked(entei): return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if deck.is_empty(): return
	if is_opponent:
		# CPU: only when its Active has no attack it can pay for this turn anyway (the power ends the turn) and the
		# deck can spare 5 cards.
		var hw_act = main.opponent_active_pokemon
		var hw_can_attack = hw_act != null and main.get_attacks_for_card(hw_act).any(func(a): return main.cpu_ai.get_unmet_energy_count(a, hw_act) == 0)
		if hw_can_attack or deck.size() < 15: return
		await announce_cpu_power(entei, "Howl")
		if main._should_bail(): return
	else:
		var hw_yes = await main.trainer_effects.gym1_prompt_yes_no(entei, "HOWL", "Discard the top 5 cards of your deck and attach any Fire Energy among them to your Fire Pokémon? This ends your turn.", "HOWL", "NO")
		if main._should_bail(): return
		if not hw_yes: return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var milled: Array = []
	for i in range(min(5, deck.size())):
		var c: card_object = deck.pop_front()
		c.current_location = "discard"
		discard.append(c)
		await main.card_ops.fly_card(c, "deck", "discard", is_opponent, -1, {})
		milled.append(c)
	main.update_deck_icon(is_opponent)
	main.update_discard_pile_display(is_opponent)
	# Both players see what was discarded.
	await main.card_ops.choose_card(milled, false, "HOWL", "The top " + str(milled.size()) + " cards of " + ("your opponent's" if is_opponent else "your") + " deck were discarded", "OK", true, Callable(), true)
	if main._should_bail(): return
	var fire_cards = milled.filter(func(c): return c.metadata.get("supertype","") == "Energy" and c.metadata.get("name","") == "Fire Energy")
	var fire_mons = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return "Fire" in p.get_effective_types())
	var attached = 0
	if not fire_mons.is_empty():
		for e in fire_cards:
			var t: card_object = null
			if is_opponent:
				t = main.cpu_ai.cpu_pick_benefit_recipient(fire_mons, "energy", e)
				if t == null: t = fire_mons[0]
			elif fire_mons.size() == 1:
				t = fire_mons[0]
			else:
				t = await main.card_ops.choose_card(fire_mons, false, "HOWL", "Attach " + e.metadata.get("name","") + " to which Fire Pokémon?", "ATTACH", false)
				if main._should_bail(): return
				if t == null: t = fire_mons[0]
			discard.erase(e)
			e.current_location = "active" if t == (main.opponent_active_pokemon if is_opponent else main.player_active_pokemon) else "bench"
			t.attached_energies.append(e)
			await main.card_ops.fly_attach(e, "discard", {})
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			attached += 1
		main.update_discard_pile_display(is_opponent)
		main.display_pokemon(is_opponent)
		main.display_active_pokemon_energies(is_opponent)
	await main.show_message("HOWL! ATTACHED " + str(attached) + " FIRE ENERGY — THE TURN ENDS!")
	if main._should_bail(): return
	if is_opponent:
		main.opponent_turn_force_end = true
	else:
		await main.get_tree().create_timer(GameState.match_time(0.4)).timeout
		main.player_end_turn_checks()

# ELECTROMAGNETIC POWER (neo3-10 Magneton): as often as you like during your turn (before your attack), move 1 Energy
# card attached to 1 of your Magnemite / Magneton / Dark Magneton to a different one of them.
const NEO3_EM_NAMES := ["Magnemite", "Magneton", "Dark Magneton"]
func power_neo3_electromagnetic_power(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked(pokemon):
		if not is_opponent:
			await main.show_message("ELECTROMAGNETIC POWER IS BLOCKED!")
		return
	var mags = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return p.metadata.get("name","") in NEO3_EM_NAMES)
	var sources = mags.filter(func(p): return not p.attached_energies.is_empty())
	if mags.size() < 2 or sources.is_empty():
		if not is_opponent:
			await main.show_message("ELECTROMAGNETIC POWER: NO ENERGY TO MOVE BETWEEN YOUR MAGNEMITE / MAGNETON!")
		return
	if is_opponent:
		var em_moves = r4_cpu_plan_energy_moves(sources, func(p): return p.attached_energies, -1, false, mags)
		if em_moves.is_empty(): return
		main.play_energy_attach_sfx()
		main.display_pokemon(true)
		main.display_active_pokemon_energies(true)
		await main.show_message("ELECTROMAGNETIC POWER! MOVED " + str(em_moves.size()) + " ENERGY!")
		return
	var src = sources[0] if sources.size() == 1 else await main.card_ops.choose_card(sources, false, "ELECTROMAGNETIC POWER", "Move an Energy FROM which Pokémon?", "SELECT", true)
	if main._should_bail() or src == null: return
	var e = src.attached_energies[0] if src.attached_energies.size() == 1 else await main.card_ops.choose_card(src.attached_energies.duplicate(), false, "ELECTROMAGNETIC POWER", "Move which Energy card?", "SELECT", true)
	if main._should_bail() or e == null: return
	var dests = mags.filter(func(p): return p != src)
	var dst = dests[0] if dests.size() == 1 else await main.card_ops.choose_card(dests, false, "ELECTROMAGNETIC POWER", "Move " + e.metadata.get("name","") + " TO which Pokémon?", "ATTACH", true)
	if main._should_bail() or dst == null: return
	var _emr_6887: Dictionary = main.card_ops.capture_rect(e, "attached", false)
	src.attached_energies.erase(e)
	e.current_location = "active" if dst == main.player_active_pokemon else "bench"
	dst.attached_energies.append(e)
	await main.card_ops.fly_attach(e, "attached", _emr_6887)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(false)
	main.display_active_pokemon_energies(false)
	await main.show_message("ELECTROMAGNETIC POWER! MOVED " + e.metadata.get("name","").to_upper() + " TO " + dst.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# ENERGY CONVERTER (neo3-12 Porygon2): once during your turn, choose 1 basic Energy card attached to 1 of your Pokémon
# and an Energy type; that card is that type until the end of your turn (or until Porygon2 becomes Asleep, Confused or
# Paralyzed).
var neo3_converted_energies: Array = []
const NEO3_ENERGY_TYPES := ["Grass", "Fire", "Water", "Lightning", "Psychic", "Fighting", "Darkness", "Metal"]
func power_neo3_energy_converter(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked(pokemon):
		if not is_opponent: await main.show_message("ENERGY CONVERTER IS BLOCKED!")
		return
	if pokemon.power_used_this_turn:
		if not is_opponent: await main.show_message("ENERGY CONVERTER: ALREADY USED THIS TURN!")
		return
	if is_opponent:
		var plan: Dictionary = cpu_energy_converter_plan(pokemon)
		if plan.is_empty():
			return
		await announce_cpu_power(pokemon, "Energy Converter")
		if main._should_bail(): return
		var ce: card_object = plan["energy"]
		ce.set_meta("neo3_converted_type", plan["type"])
		ce.set_meta("neo3_converter_src", pokemon)
		if ce not in neo3_converted_energies:
			neo3_converted_energies.append(ce)
		pokemon.power_used_this_turn = true
		main.display_active_pokemon_energies(true)
		await main.show_message("ENERGY CONVERTER! " + ce.metadata.get("name","").to_upper() + " IS " + str(plan["type"]).to_upper() + " ENERGY UNTIL THE END OF THE TURN!")
		if main._should_bail(): return
		main.cpu_ai.invalidate_cpu_evaluation()
		return
	var pool: Array = []
	for p in main.card_ops.get_all_pokemon_in_play(false):
		for e in p.attached_energies:
			if "Basic" in e.metadata.get("subtypes", []) and e.metadata.get("supertype","") == "Energy":
				pool.append(e)
	if pool.is_empty():
		await main.show_message("ENERGY CONVERTER: NO BASIC ENERGY ATTACHED TO YOUR POKEMON!")
		return
	var e: card_object = await main.card_ops.choose_card(pool, false, "ENERGY CONVERTER", "Choose a basic Energy card attached to your Pokémon", "SELECT", true)
	if main._should_bail() or e == null: return
	var ec_types: Array = NEO3_ENERGY_TYPES.filter(func(x): return x in main.available_energy_types())
	var idx: int = await main.trainer_effects.prompt_option_buttons("ENERGY CONVERTER: TREAT " + e.metadata.get("name","").to_upper() + " AS WHICH TYPE?", ec_types)
	if main._should_bail(): return
	var t: String = ec_types[clampi(idx, 0, ec_types.size() - 1)]
	e.set_meta("neo3_converted_type", t)
	e.set_meta("neo3_converter_src", pokemon)
	if e not in neo3_converted_energies:
		neo3_converted_energies.append(e)
	pokemon.power_used_this_turn = true
	main.display_pokemon(false)
	main.display_active_pokemon_energies(false)
	await main.show_message("ENERGY CONVERTER! " + e.metadata.get("name","").to_upper() + " IS " + t.to_upper() + " ENERGY UNTIL THE END OF YOUR TURN!")
	if main._should_bail(): return

# Energy Converter override for one basic Energy card ("" = none / lapsed).
func neo3_converted_type(energy_card: card_object) -> String:
	if energy_card == null or not energy_card.has_meta("neo3_converted_type"):
		return ""
	var src = energy_card.get_meta("neo3_converter_src", null)
	if src == null or is_power_blocked_by_status(src):
		return ""
	if not (src in main.card_ops.get_all_pokemon_in_play(false) or src in main.card_ops.get_all_pokemon_in_play(true)):
		return ""
	return str(energy_card.get_meta("neo3_converted_type"))

func clear_neo3_energy_converter() -> void:
	for e in neo3_converted_energies:
		if e.has_meta("neo3_converted_type"): e.remove_meta("neo3_converted_type")
		if e.has_meta("neo3_converter_src"): e.remove_meta("neo3_converter_src")
	neo3_converted_energies.clear()

# SUBMERGE (neo3-32 Lanturn): once during your turn, Lanturn's type is Water until the end of your turn; it changes back
# if Lanturn becomes Asleep, Confused or Paralyzed (card_object.get_effective_types reads the "neo3_submerge" effect).
func power_neo3_submerge(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked(pokemon):
		if not is_opponent: await main.show_message("SUBMERGE IS BLOCKED!")
		return
	if pokemon.power_used_this_turn:
		if not is_opponent: await main.show_message("SUBMERGE: ALREADY USED THIS TURN!")
		return
	pokemon.submerge_active = true
	# It is only a type change for this turn.
	pokemon.set_effect("neo3_submerge", "end_of_own_turn", "Water")
	pokemon.power_used_this_turn = true
	main.display_pokemon(is_opponent)
	await main.show_message("SUBMERGE! " + pokemon.metadata.get("name","").to_upper() + " IS WATER TYPE UNTIL THE END OF THE TURN!")
	if main._should_bail(): return

# [BEAR] (neo3-39 Unown [B]): once during your turn, move 1 damage counter from 1 of your Pokémon with Unown in its name
# to Unown [B].
func power_neo3_unown_bear(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked(pokemon, true):
		if not is_opponent: await main.show_message("[BEAR] IS BLOCKED!")
		return
	if pokemon.power_used_this_turn:
		if not is_opponent: await main.show_message("[BEAR]: ALREADY USED THIS TURN!")
		return
	if pokemon.current_hp <= 10:
		if not is_opponent: await main.show_message("[BEAR] CAN'T BE USED — UNOWN [B] HAS ONLY 10 HP LEFT!")
		return
	var sources = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return p != pokemon and "Unown" in p.metadata.get("name","") and p.get_damage_counters() > 0)
	if sources.is_empty():
		if not is_opponent: await main.show_message("[BEAR]: NONE OF YOUR OTHER UNOWN HAVE DAMAGE COUNTERS!")
		return
	var src: card_object = null
	if is_opponent:
		src = sources[0]
		for p in sources:
			if p.current_hp < src.current_hp: src = p
	else:
		src = sources[0] if sources.size() == 1 else await main.card_ops.choose_card(sources, false, "[BEAR]", "Move 1 damage counter FROM which Unown to Unown [B]?", "SELECT", true)
		if main._should_bail() or src == null: return
	pokemon.power_used_this_turn = true
	src.current_hp = min(src.get_max_hp(), src.current_hp + 10)
	pokemon.current_hp = max(0, pokemon.current_hp - 10)
	main.display_hp_circles_above_align(src, is_opponent)
	main.display_hp_circles_above_align(pokemon, is_opponent)
	await main.show_message("[BEAR]! MOVED 1 DAMAGE COUNTER FROM " + src.metadata.get("name","").to_upper() + " TO UNOWN [B]!")
	if main._should_bail(): return

# [YIELD] (neo3-40 Unown [Y]): once during your turn, flip a coin.
func power_neo3_unown_yield(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked(pokemon, true):
		if not is_opponent: await main.show_message("[YIELD] IS BLOCKED!")
		return
	if pokemon.power_used_this_turn:
		if not is_opponent: await main.show_message("[YIELD]: ALREADY USED THIS TURN!")
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if not coin:
		await main.show_message("[YIELD]: TAILS!")
		return
	var pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Energy" and c.metadata.get("name","") == "Psychic Energy")
	var unowns = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return "Unown" in p.metadata.get("name",""))
	if pool.is_empty() or unowns.is_empty():
		deck.shuffle(); main.update_deck_icon(is_opponent)
		await main.show_message("[YIELD]: NO PSYCHIC ENERGY IN YOUR DECK!")
		return
	var e: card_object = pool[0] if is_opponent else await main.card_ops.choose_card(pool, false, "[YIELD]", "Choose a Psychic Energy card", "SELECT", false, Callable(), true)
	if main._should_bail(): return
	if e == null: e = pool[0]
	var t: card_object = null
	if is_opponent:
		t = main.cpu_ai.cpu_pick_benefit_recipient(unowns, "energy", e)
		if t == null: t = unowns[0]
	else:
		t = unowns[0] if unowns.size() == 1 else await main.card_ops.choose_card(unowns, false, "[YIELD]", "Attach it to which Unown?", "ATTACH", false)
		if main._should_bail(): return
		if t == null: t = unowns[0]
	deck.erase(e)
	e.current_location = "active" if t == (main.opponent_active_pokemon if is_opponent else main.player_active_pokemon) else "bench"
	t.attached_energies.append(e)
	await main.card_ops.fly_attach(e, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	await main.show_message("[YIELD]! HEADS — ATTACHED A PSYCHIC ENERGY TO " + t.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# ── CPU PHASE ─────────────────────────────────────────────────────────────────

func cpu_phase_neo3_powers() -> void:
	if is_toxic_gas_active(): return
	# Electromagnetic Power (Magneton): rebalance Energy among its Magnemite / Magneton line when a move completes an attack.
	var magneton = _find_cpu_pokemon_with_power("Electromagnetic Power")
	if magneton != null and not is_power_blocked(magneton):
		await power_neo3_electromagnetic_power(magneton)
		if main._should_bail(): return
	# [Bear] Unown: move a counter off a badly hurt Unown when [B] can take it.
	var unown_bear = _find_cpu_pokemon_with_power("[Bear]")
	if unown_bear != null and not unown_bear.power_used_this_turn and not is_power_blocked(unown_bear, true) and unown_bear.current_hp > 30:
		var bear_src = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p != unown_bear and "Unown" in p.metadata.get("name","") and p.current_hp <= 20 and p.get_damage_counters() > 0)
		if not bear_src.is_empty():
			await announce_cpu_power(unown_bear, "[Bear]")
			if main._should_bail(): return
			await power_neo3_unown_bear(unown_bear)
			if main._should_bail(): return
	# [Yield] Unown: always worth a flip for a Psychic Energy.
	var unown_yield = _find_cpu_pokemon_with_power("[Yield]")
	if unown_yield != null and not unown_yield.power_used_this_turn and not is_power_blocked(unown_yield, true):
		if main.opponent_deck.any(func(c): return c.metadata.get("name","") == "Psychic Energy"):
			await announce_cpu_power(unown_yield, "[Yield]")
			if main._should_bail(): return
			await power_neo3_unown_yield(unown_yield)
			if main._should_bail(): return

######################################################################################################################################################
############################################################## NEO4 (NEO DESTINY) POWERS ############################################################
######################################################################################################################################################

func _register_neo4_powers() -> void:
	# Active powers
	_power_dispatch["Spatial Distortion"] = func(p): await power_neo4_spatial_distortion(p)
	_power_dispatch["Cunning"]            = func(p): await power_neo4_cunning(p)
	_power_dispatch["Drive Off"]          = func(p): await power_neo4_drive_off(p)
	_power_dispatch["[Give]"]             = func(p): await power_neo4_give(p)
	_power_dispatch["[Want]"]             = func(p): await power_neo4_want(p)
	_power_dispatch["[Help]"]             = func(p): await power_neo4_help(p)
	_power_dispatch["[Quicken]"]          = func(p): await power_neo4_quicken(p)
	_power_dispatch["[Laugh]"]            = func(p): await power_neo4_laugh(p)
	_power_dispatch["[Search]"]           = func(p): await power_neo4_search(p)
	_power_dispatch["[Tell]"]             = func(p): await power_neo4_tell(p)
	# Stadium per-turn activatable entries
	_power_dispatch["Radio Tower"]        = func(p): await main.trainer_effects.neo4_radio_tower_activate(false)
	_power_dispatch["Energy Stadium"]     = func(p): await main.trainer_effects.neo4_energy_stadium_activate(false)

# Helper: standard once-per-turn power preamble.
func _neo4_power_ready(pokemon: card_object, label: String) -> bool:
	if is_power_blocked(pokemon):
		await main.show_message(label + ": BLOCKED!")
		return false
	if pokemon.power_used_this_turn:
		await main.show_message(label + ": ALREADY USED THIS TURN!")
		return false
	return true

# SPATIAL DISTORTION (neo4-8 Dark Porygon2): flip heads, put a Stadium from discard into play
func power_neo4_spatial_distortion(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if not await _neo4_power_ready(pokemon, "SPATIAL DISTORTION"): return
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	pokemon.power_used_this_turn = true
	if not coin:
		await main.show_message("SPATIAL DISTORTION: TAILS!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var stadiums: Array = []
	for c in discard:
		if main.trainer_effects.is_stadium_trainer(c):
			stadiums.append(c)
	if stadiums.is_empty():
		await main.show_message("SPATIAL DISTORTION: NO STADIUM IN DISCARD!")
		if main._should_bail(): return
		return
	var chosen: card_object = main.cpu_ai.cpu_pick_best_keep(stadiums) if is_opponent else stadiums[0]
	if not is_opponent:
		chosen = await main.card_ops.prompt_select_card(stadiums, "SPATIAL DISTORTION!", "Choose a Stadium from your discard to put into play", "SELECT", false)
		if main._should_bail(): return
		if chosen == null: chosen = stadiums[0]
	discard.erase(chosen)
	await main.trainer_effects.resolve_stadium_trainer(chosen, is_opponent)
	if main._should_bail(): return
	await main.show_message("SPATIAL DISTORTION! HEADS! " + chosen.metadata.get("name","").to_upper() + " IS IN PLAY!")
	if main._should_bail(): return

# CUNNING (neo4-20 Dark Slowking): flip heads, look at top of opp deck; may shuffle opp deck
func power_neo4_cunning(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if not await _neo4_power_ready(pokemon, "CUNNING"): return
	# neo4 Dark Slowking's Cunning gates on a coin flip; ex7 Dark Slowking's Cunning does not.
	var cunning_text = ""
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name","") == "Cunning":
			cunning_text = ab.get("text","").to_lower()
			break
	pokemon.power_used_this_turn = true
	if "flip a coin" in cunning_text:
		var coin = await main.flip_coin(false, is_opponent)
		if main._should_bail(): return
		if not coin:
			await main.show_message("CUNNING: TAILS!")
			if main._should_bail(): return
			return
	var opp_deck = main.player_deck if is_opponent else main.opponent_deck
	if opp_deck.is_empty():
		await main.show_message("CUNNING: OPPONENT'S DECK IS EMPTY!")
		if main._should_bail(): return
		return
	# Now the player sees the card and decides; the CPU looks privately and shuffles away a card that would help the player.
	var top: card_object = opp_deck[0]
	var do_shuffle := false
	if is_opponent:
		await main.show_message("CUNNING! YOUR OPPONENT LOOKED AT THE TOP CARD OF YOUR DECK.")
		if main._should_bail(): return
		do_shuffle = main.attack_effects._r4_player_card_value(top) >= 50.0
	else:
		await main.trainer_effects.show_card_with_message(top, "CUNNING! THE TOP CARD OF YOUR OPPONENT'S DECK IS " + top.metadata.get("name","").to_upper() + ".")
		if main._should_bail(): return
		do_shuffle = await main.trainer_effects.gym1_prompt_yes_no(pokemon, "CUNNING", "Have your opponent shuffle their deck?", "SHUFFLE", "LEAVE IT")
		if main._should_bail(): return
	if do_shuffle:
		opp_deck.shuffle()
		main.update_deck_icon(not is_opponent)
		await main.show_message("CUNNING! " + ("YOUR" if is_opponent else "THE OPPONENT'S") + " DECK WAS SHUFFLED!")
	if main._should_bail(): return

# DRIVE OFF (neo4-12 Light Arcanine): while Active, opp chooses a benched and switches with Defending
func power_neo4_drive_off(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if pokemon != own_active:
		await main.show_message("DRIVE OFF: ONLY WORKS WHILE ACTIVE!")
		if main._should_bail(): return
		return
	if not await _neo4_power_ready(pokemon, "DRIVE OFF"): return
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	if opp_bench.is_empty():
		await main.show_message("DRIVE OFF: OPPONENT HAS NO BENCH!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	await main.attack_effects.apply_force_switch({"chooser": "defender"}, is_opponent)
	if main._should_bail(): return
	await main.show_message("DRIVE OFF! OPPONENT SWITCHED THEIR ACTIVE POKEMON!")
	if main._should_bail(): return

# True when every listed Unown is on `is_opp`'s Bench.
func _neo4_unown_word_on_bench(is_opp: bool, letters: Array) -> bool:
	var bench = main.opponent_bench if is_opp else main.player_bench
	var names: Array = bench.map(func(p): return p.metadata.get("name",""))
	for l in letters:
		if ("Unown [" + l + "]") not in names:
			return false
	return true

func _neo4_unown_word_ready(pokemon: card_object, label: String, letters: Array) -> bool:
	if _neo4_unown_word_on_bench(pokemon.is_owner_opp(main), letters):
		return true
	if not pokemon.is_owner_opp(main):
		var need: Array = letters.map(func(l): return "UNOWN [" + l + "]")
		await main.show_message(label + " NEEDS " + ", ".join(need) + " ON YOUR BENCH!")
	return false

func power_neo4_give(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if not await _neo4_power_ready(pokemon, "[GIVE]"): return
	if not await _neo4_unown_word_ready(pokemon, "[GIVE]", ["G", "I", "V", "E"]): return
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	pokemon.power_used_this_turn = true
	if not coin:
		await main.show_message("[GIVE]: TAILS!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var give_pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]))
	if give_pool.is_empty():
		deck.shuffle(); main.update_deck_icon(is_opponent)
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "[GIVE]: NO BASIC ENERGY IN DECK!")
		if main._should_bail(): return
		return
	var basic_e: card_object = main.cpu_ai.cpu_pick_best_keep(give_pool) if is_opponent else await main.card_ops.choose_card(give_pool, false, "[GIVE]", "Choose a basic Energy card from your deck", "SELECT", false, Callable(), true)
	if main._should_bail(): return
	if basic_e == null: basic_e = give_pool[0]
	var targets = main.attack_effects._neo4_opp_targets(not is_opponent)  # own side
	if targets.is_empty():
		return
	var target: card_object = main.cpu_ai.cpu_pick_benefit_recipient(targets, "energy", basic_e) if is_opponent else targets[0]
	if not is_opponent:
		target = await main.card_ops.prompt_select_card(targets, "[GIVE]!", "Choose a Pokemon to attach a basic Energy to", "SELECT", false)
		if main._should_bail(): return
		if target == null: target = targets[0]
	deck.erase(basic_e)
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	basic_e.current_location = "active" if target == own_active else "bench"
	target.attached_energies.append(basic_e)
	await main.card_ops.fly_attach(basic_e, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	await main.show_message("[GIVE]! HEADS! ENERGY ATTACHED TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# [WANT] (neo4-29 Unown [W]): flip heads, put a Trainer from discard into hand
func power_neo4_want(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if not await _neo4_power_ready(pokemon, "[WANT]"): return
	if not await _neo4_unown_word_ready(pokemon, "[WANT]", ["W", "A", "N", "T"]): return
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	pokemon.power_used_this_turn = true
	if not coin:
		await main.show_message("[WANT]: TAILS!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var trainers: Array = []
	for c in discard:
		if c.metadata.get("supertype","") == "Trainer":
			trainers.append(c)
	if trainers.is_empty():
		await main.show_message("[WANT]: NO TRAINER IN DISCARD!")
		if main._should_bail(): return
		return
	var chosen: card_object = main.cpu_ai.cpu_pick_best_keep(trainers) if is_opponent else trainers[0]
	if not is_opponent:
		chosen = await main.card_ops.prompt_select_card(trainers, "[WANT]!", "Choose a Trainer from your discard", "SELECT", false)
		if main._should_bail(): return
		if chosen == null: chosen = trainers[0]
	discard.erase(chosen)
	chosen.current_location = "hand"
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "discard", "hand", is_opponent, -1, {})
	main.update_discard_pile_display(is_opponent)
	main.refresh_hand_display(is_opponent)
	await main.show_message("[WANT]! HEADS! " + chosen.metadata.get("name","").to_upper() + " RETURNED TO HAND!")
	if main._should_bail(): return

# [HELP] (neo4-28 Unown [H]): shuffle hand into deck, draw a new hand of same size
func power_neo4_help(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if not await _neo4_power_ready(pokemon, "[HELP]"): return
	if not await _neo4_unown_word_ready(pokemon, "[HELP]", ["H", "E", "L", "P"]): return
	pokemon.power_used_this_turn = true
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var n = hand.size()
	var _hj: Array = main.card_ops.lift_cards(hand, "hand", is_opponent)
	for c in hand.duplicate():
		c.current_location = "deck"
		deck.append(c)
	hand.clear()
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	await main.card_ops.fly_lifted(_hj, "deck", is_opponent)
	if main._should_bail(): return
	await main.card_ops.draw_n(is_opponent, n)
	if main._should_bail(): return
	main.update_deck_icon(is_opponent)
	main.refresh_hand_display(is_opponent)
	await main.show_message("[HELP]! SHUFFLED HAND AND DREW " + str(n) + " NEW CARDS!")
	if main._should_bail(): return

# [QUICKEN] (neo4-59 Unown [Q]): flip heads, prevent all effects to your Unown next turn (invincible)
func power_neo4_quicken(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	# usable even if statused — only check toxic gas / disable
	if is_toxic_gas_active() or main.goop_gas_active or pokemon.power_disabled_until_end_of_next_turn:
		await main.show_message("[QUICKEN]: BLOCKED!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("[QUICKEN]: ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("[QUICKEN]: TAILS!")
		if main._should_bail(): return
		return
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var own_bench = main.opponent_bench if is_opponent else main.player_bench
	var all_own: Array = []
	if own_active != null: all_own.append(own_active)
	all_own.append_array(own_bench)
	for p in all_own:
		if "Unown" in p.metadata.get("name",""):
			p.is_invincible = true
			main.update_status_icons(p, is_opponent)
	await main.show_message("[QUICKEN]! HEADS! YOUR UNOWN ARE PROTECTED NEXT TURN!")
	if main._should_bail(): return

# [LAUGH] (neo4-86 Unown [L]): flip heads, each player shuffles their deck
func power_neo4_laugh(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_toxic_gas_active() or main.goop_gas_active or pokemon.power_disabled_until_end_of_next_turn:
		await main.show_message("[LAUGH]: BLOCKED!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("[LAUGH]: ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("[LAUGH]: TAILS!")
		if main._should_bail(): return
		return
	main.player_deck.shuffle()
	main.opponent_deck.shuffle()
	main.update_deck_icon(false)
	main.update_deck_icon(true)
	await main.show_message("[LAUGH]! HEADS! BOTH DECKS SHUFFLED!")
	if main._should_bail(): return

# [SEARCH] (neo4-87 Unown [S]): look at 1 of your Prize cards (flavor)
func power_neo4_search(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if pokemon.power_used_this_turn:
		if not is_opponent: await main.show_message("[SEARCH]: ALREADY USED THIS TURN!")
		return
	var prizes = main.opponent_prize_cards if is_opponent else main.player_prize_cards
	if prizes.is_empty():
		if not is_opponent: await main.show_message("[SEARCH]: NO PRIZE CARDS!")
		return
	pokemon.power_used_this_turn = true
	# Printed: "look at 1 of your Prize cards.
	if is_opponent:
		await main.show_message("[SEARCH]! YOUR OPPONENT LOOKED AT ONE OF THEIR PRIZE CARDS.")
		return
	var idx: int = await _choose_prize_slot(prizes.size(), "[SEARCH]: LOOK AT WHICH PRIZE CARD?")
	if main._should_bail(): return
	await main.trainer_effects.show_card_with_message(prizes[idx], "[SEARCH]! PRIZE " + str(idx + 1) + " IS " + prizes[idx].metadata.get("name","").to_upper() + ". IT GOES BACK FACE DOWN.")
	if main._should_bail(): return

# [TELL] (neo4-88 Unown [T]): flip a coin.
func power_neo4_tell(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if pokemon.power_used_this_turn:
		if not is_opponent: await main.show_message("[TELL]: ALREADY USED THIS TURN!")
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("[TELL]: TAILS!")
		if main._should_bail(): return
		return
	# The human now sees the hand that is revealed to them: the CPU's hand when the player uses it (theirs is shown to
	# the CPU), or the CPU's hand when the CPU uses it ("show your hand to your opponent").
	var shown = main.opponent_hand
	if shown.is_empty():
		await main.show_message("[TELL]! HEADS — " + ("YOUR OPPONENT HAS" if not is_opponent else "THE OPPONENT HAS") + " NO CARDS IN HAND.")
	else:
		await main.card_ops.show_cards(shown, "[TELL]", "Your opponent's hand" if not is_opponent else "Your opponent shows you their hand")
	if main._should_bail(): return
	await main.show_message("[TELL]! " + ("YOUR HAND WAS SHOWN TO YOUR OPPONENT." if not is_opponent else "YOUR OPPONENT LOOKED AT YOUR HAND."))
	if main._should_bail(): return

# ── NEO4 PLAY-FROM-HAND TRIGGERS ──────────────────────────────────────────────

# SURPRISE BITE (neo4-2 Dark Crobat): when played from hand, 20 to a chosen opp Pokemon (no W/R)
func trigger_neo4_surprise_bite(crobat: card_object, is_opponent: bool) -> void:
	if is_power_blocked(crobat):
		return
	var targets = main.attack_effects._neo4_opp_targets(is_opponent)
	if targets.is_empty():
		return
	var target: card_object = targets[0]
	if not is_opponent:
		target = await main.card_ops.prompt_select_card(targets, "SURPRISE BITE!", "Choose an opponent's Pokemon for 20 damage", "SELECT", false)
		if main._should_bail(): return
		if target == null: target = targets[0]
	else:
		target = main.cpu_ai.cpu_pick_snipe_target(targets, 20)
	await main.card_ops.apply_bench_damage(target, 20, not is_opponent, false)
	main.display_pokemon(not is_opponent)
	await main.show_message("SURPRISE BITE! 20 DAMAGE TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# GIFT (neo4-15 Light Togetic): when played, each player may search deck for a Pokemon Tool to hand
func trigger_neo4_gift(togetic: card_object, is_opponent: bool) -> void:
	if is_power_blocked(togetic):
		return
	await _neo4_search_tool_to_hand(not is_opponent, not is_opponent)
	if main._should_bail(): return
	# You search
	await _neo4_search_tool_to_hand(is_opponent, is_opponent)
	if main._should_bail(): return
	await main.show_message("GIFT! EACH PLAYER MAY HAVE SEARCHED FOR A POKEMON TOOL!")
	if main._should_bail(): return

func _neo4_search_tool_to_hand(side_is_opponent: bool, auto: bool) -> void:
	var deck = main.opponent_deck if side_is_opponent else main.player_deck
	var hand = main.opponent_hand if side_is_opponent else main.player_hand
	var tools: Array = []
	for c in deck:
		if c.metadata.get("supertype","") == "Trainer" and "Pokémon Tool" in c.metadata.get("subtypes",[]):
			tools.append(c)
	if tools.is_empty():
		return
	var chosen: card_object = tools[0]
	if not auto:
		chosen = await main.card_ops.prompt_select_card(tools, "GIFT!", "You may take a Pokemon Tool from your deck", "SELECT", true)
		if main._should_bail(): return
		if chosen == null:
			deck.shuffle()   # "each player who searched shuffles"
			return
	else:
		var best = main.cpu_ai.cpu_pick_best_keep(tools)
		if best != null: chosen = best
		await main.card_ops.show_cards([chosen], "GIFT!", "Your opponent took " + chosen.metadata.get("name", ""))
		if main._should_bail(): return
	deck.erase(chosen)
	chosen.current_location = "hand"
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "hand", side_is_opponent, -1, {})
	deck.shuffle()
	main.update_deck_icon(side_is_opponent)
	main.refresh_hand_display(side_is_opponent)

# TAG TEAM (neo4-25 Light Machamp): when played on bench, heal Active 30 and switch Machamp to Active
func trigger_neo4_tag_team(machamp: card_object, is_opponent: bool) -> void:
	var own_bench = main.opponent_bench if is_opponent else main.player_bench
	if machamp not in own_bench:
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != null and main.attack_effects.active_switch_locked(is_opponent):
		var held_heal = min(30, active.get_max_hp() - active.current_hp)
		active.current_hp += held_heal
		main.display_hp_circles_above_align(active, is_opponent)
		await main.trainer_effects.switch_blocked(is_opponent)
		return
	if active != null:
		var heal = min(30, active.get_max_hp() - active.current_hp)
		active.current_hp += heal
		main.display_hp_circles_above_align(active, is_opponent)
		await main.animate_retreat(active, machamp, [], is_opponent, true)
		if main._should_bail(): return
	else:
		var tt_from: Dictionary = main.card_ops.capture_rect(machamp, "play", is_opponent)
		own_bench.erase(machamp)
		machamp.current_location = "active"
		if is_opponent:
			main.opponent_active_pokemon = machamp
		else:
			main.player_active_pokemon = machamp
		main.card_ops.fly_card(machamp, "play", "play", is_opponent, -1, tt_from)
		main.display_pokemon(is_opponent)
		main.display_active_pokemon_energies(is_opponent)
	await main.show_message("TAG TEAM! " + machamp.metadata.get("name","").to_upper() + " SWITCHED IN, ACTIVE HEALED!")
	if main._should_bail(): return

# [VANISH] (neo4-89 Unown [V]): when played from hand, flip heads return another Unown to hand (discard attachments)
func trigger_neo4_vanish(unown_v: card_object, is_opponent: bool) -> void:
	if is_power_blocked(unown_v):
		return
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var own_bench = main.opponent_bench if is_opponent else main.player_bench
	var unowns: Array = []
	if own_active != null and own_active != unown_v and "Unown" in own_active.metadata.get("name",""):
		unowns.append(own_active)
	for bp in own_bench:
		if bp != unown_v and "Unown" in bp.metadata.get("name",""):
			unowns.append(bp)
	if unowns.is_empty():
		return
	var cpu_pick: card_object = null
	if is_opponent:
		var best_s := -INF
		for u in unowns:
			var dmg: int = u.get_max_hp() - u.current_hp
			if dmg <= 0:
				continue
			var s := float(dmg) - 15.0 * float(u.attached_energies.size()) - (25.0 if u == own_active else 0.0)
			if s > best_s:
				best_s = s
				cpu_pick = u
	if not await _r4_power_may(unown_v, is_opponent, "[VANISH]", "Flip a coin to return another Unown to your hand?", cpu_pick != null):
		return
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("[VANISH]: TAILS!")
		if main._should_bail(): return
		return
	var chosen: card_object = cpu_pick if cpu_pick != null else unowns[0]
	if not is_opponent:
		chosen = await main.card_ops.prompt_select_card(unowns, "[VANISH]!", "Choose an Unown to return to your hand", "SELECT", false)
		if main._should_bail(): return
		if chosen == null: chosen = unowns[0]
	# Discard attachments, return the Unown to hand
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	for c in chosen.attached_energies + chosen.attached_cards + chosen.attached_pre_evolutions:
		c.current_location = "discard"
		discard.append(c)
		await main.card_ops.fly_card(c, "attached", "discard", is_opponent, -1, {})
	chosen.attached_energies.clear()
	chosen.attached_cards.clear()
	main.card_ops.release_special_forms(chosen, is_opponent, "discard")
	chosen.attached_pre_evolutions.clear()
	var hand = main.opponent_hand if is_opponent else main.player_hand
	if own_active == chosen:
		if is_opponent: main.opponent_active_pokemon = null
		else: main.player_active_pokemon = null
	else:
		own_bench.erase(chosen)
	main.card_ops.reset_returned_pokemon(chosen, is_opponent)
	chosen.current_hp = chosen.get_max_hp()
	chosen.current_location = "hand"
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "play", "hand", is_opponent, -1, {})
	main.display_pokemon(is_opponent)
	main.refresh_hand_display(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("[VANISH]! HEADS! " + chosen.metadata.get("name","").to_upper() + " RETURNED TO HAND!")
	if main._should_bail(): return
	if own_active == chosen:
		await main.handle_post_knockout(is_opponent)
		if main._should_bail(): return

# ── NEO4 PASSIVE HOOKS ────────────────────────────────────────────────────────

# CONDUCTIVITY (neo4-1 Dark Ampharos): when opponent attaches Energy to a Pokemon, 10 to that Pokemon (no W/R)
# Called from energy-attachment sites. `target` received energy; `target_is_opponent` = target's side.
func check_neo4_conductivity(target: card_object, target_is_opponent: bool) -> void:
	if target == null: return
	# Dark Ampharos belongs to the side opposing the attacher (= opposing the target's owner)
	var amp_active = main.player_active_pokemon if target_is_opponent else main.opponent_active_pokemon
	var amp_bench = main.player_bench if target_is_opponent else main.opponent_bench
	var amphs: Array = []
	if amp_active != null and amp_active.has_ability("Conductivity"): amphs.append(amp_active)
	for bp in amp_bench:
		if bp.has_ability("Conductivity"): amphs.append(bp)
	if amphs.size() != 1:
		return  # stops working with more than 1 Dark Ampharos
	var amp = amphs[0]
	if is_power_blocked_by_status(amp) or is_toxic_gas_active() or main.goop_gas_active:
		return
	await main.card_ops.apply_bench_damage(target, 10, target_is_opponent, false)
	if main._should_bail(): return
	main.display_pokemon(target_is_opponent)
	await main.check_all_knockouts()

# HOT PLATE (neo4-18 Dark Magcargo): when a Basic/Baby is benched from hand, active Magcargo deals 10 to it
func check_neo4_hot_plate(benched: card_object, benched_is_opponent: bool) -> void:
	if benched == null: return
	for side_opp in [false, true]:
		var active = main.opponent_active_pokemon if side_opp else main.player_active_pokemon
		if active != null and active.has_ability("Hot Plate"):
			if not is_power_blocked_by_status(active) and not is_toxic_gas_active() and not main.goop_gas_active:
				main.card_ops.apply_bench_damage(benched, 10, benched_is_opponent, false)
				main.display_pokemon(benched_is_opponent)
				return

# FLUFFY WOOL (neo4-26 Light Piloswine): if Active Piloswine damaged by attack, flip heads attacker Asleep
func check_neo4_fluffy_wool(defender: card_object, attacker: card_object, is_def_opp: bool) -> void:
	if defender == null or attacker == null: return
	if not defender.has_ability("Fluffy Wool"): return
	var own_active = main.opponent_active_pokemon if is_def_opp else main.player_active_pokemon
	if defender != own_active: return
	if is_power_blocked(defender) or defender.is_status_blocked(): return
	var coin = await main.flip_coin(false, is_def_opp)
	if main._should_bail(): return
	if coin:
		main.card_ops.apply_status(attacker, "Asleep", not is_def_opp)
		await main.show_message("FLUFFY WOOL! " + attacker.metadata.get("name","").to_upper() + " FELL ASLEEP!")
		if main._should_bail(): return

# REFLECT SHIELD / COUNTERATTACK CLAWS: if Active was damaged, flip → 20/2-counters to attacker
func check_neo4_counters(defender: card_object, attacker: card_object, is_def_opp: bool) -> void:
	if defender == null or attacker == null: return
	# Counterattack Claws (neo4-97 Tool)
	var has_claws = false
	for ac in defender.attached_cards:
		if ac.uid.to_lower() == "neo4-97":
			has_claws = true
			break
	if has_claws:
		var own_active = main.opponent_active_pokemon if is_def_opp else main.player_active_pokemon
		if defender == own_active:
			var coin2 = await main.flip_coin(false, is_def_opp)
			if main._should_bail(): return
			if coin2:
				await main.card_ops.apply_bench_damage(attacker, 20, not is_def_opp)
				main.display_pokemon(not is_def_opp)
				await main.show_message("COUNTERATTACK CLAWS! 20 DAMAGE TO " + attacker.metadata.get("name","").to_upper() + "!")
			# Discard the claws
			for ac in defender.attached_cards.duplicate():
				if ac.uid.to_lower() == "neo4-97":
					var _fr1: Dictionary = main.card_ops.capture_rect(ac, "attached", is_def_opp)
					defender.attached_cards.erase(ac)
					var discard = main.opponent_discard_pile if is_def_opp else main.player_discard_pile
					ac.current_location = "discard"
					discard.append(ac)
					await main.card_ops.fly_card(ac, "attached", "discard", is_def_opp, -1, _fr1)
			main.trainer_effects.display_attached_trainer_cards(is_def_opp)
			main.update_discard_pile_display(is_def_opp)
			if main._should_bail(): return

# SCARE (neo4-5 Dark Feraligatr): while Active and not A/C/P, opponent's Baby Pokémon can't attack
# and their Pokémon Powers stop working. victim_is_opponent = the side being suppressed.
func is_scare_active(victim_is_opponent: bool) -> bool:
	var opp_active = main.player_active_pokemon if victim_is_opponent else main.opponent_active_pokemon
	if opp_active == null: return false
	if not opp_active.has_ability("Scare"): return false
	if is_power_blocked_by_status(opp_active) or is_toxic_gas_active() or main.goop_gas_active: return false
	return true

# DEEP SLEEP (neo4-6 Dark Gengar): while any Dark Gengar is in play and not A/C/P,
# sleeping Pokémon flip 2 coins — must get BOTH heads to wake up (either tails = still asleep).
func is_deep_sleep_active() -> bool:
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		var bench = main.opponent_bench if side else main.player_bench
		if active != null and active.has_ability("Deep Sleep") and not is_power_blocked_by_status(active) and not is_toxic_gas_active() and not main.goop_gas_active:
			return true
		for bp in bench:
			if bp.has_ability("Deep Sleep") and not is_power_blocked_by_status(bp) and not is_toxic_gas_active() and not main.goop_gas_active:
				return true
	return false

# MIRACULOUS WIND (neo4-14 Light Dragonite): while Active and not A/C/P, all Special Energy
# provides only Colorless and their passive effects (Darkness bonus, Metal reduction) are suppressed.
func is_miraculous_wind_active() -> bool:
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if active != null and active.has_ability("Miraculous Wind") and not is_power_blocked_by_status(active) and not is_toxic_gas_active() and not main.goop_gas_active:
			return true
	return false

# [CHASE] (neo4-57 Unown [C]): when opponent retreats, flip — heads puts 1 damage counter (with W/R)
# retreating_is_opponent: true if the CPU/opponent is retreating
func check_neo4_chase(retreating_pokemon: card_object, retreating_is_opponent: bool) -> void:
	if retreating_pokemon == null: return
	var chase_active = main.player_active_pokemon if retreating_is_opponent else main.opponent_active_pokemon
	if chase_active == null: return
	if not chase_active.has_ability("[Chase]"): return
	if is_power_blocked_by_status(chase_active) or is_toxic_gas_active() or main.goop_gas_active: return
	var coin = await main.flip_coin(false, not retreating_is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("[CHASE]! TAILS — NO DAMAGE.")
		if main._should_bail(): return
		return
	# Apply 10 damage with Weakness and Resistance (Unown [C] is Psychic)
	var attacker_types = ["Psychic"]
	var result = main.calculate_final_damage(10, attacker_types, retreating_pokemon, chase_active)
	retreating_pokemon.current_hp = max(0, retreating_pokemon.current_hp - result["damage"])
	main.display_hp_circles_above_align(retreating_pokemon, retreating_is_opponent)
	await main.show_message("[CHASE]! HEADS — " + retreating_pokemon.metadata.get("name","").to_upper() + " TAKES " + str(result["damage"]) + " DAMAGE!")
	if main._should_bail(): return

# [PERFORM] (neo4-58 Unown [P]): if Unown [P] was damaged while Active last turn, Hidden Power
# does that much more damage.
func get_perform_bonus(attacker: card_object, is_opponent: bool) -> int:
	if attacker == null: return 0
	if "Unown [P]" not in attacker.metadata.get("name", ""): return 0
	if not attacker.has_ability("[Perform]"): return 0
	# [Perform] works even if Confused but still blocked by Asleep/Paralyzed
	var sc = attacker.special_condition
	if sc == "Asleep" or sc == "Paralyzed": return 0
	if is_toxic_gas_active() or main.goop_gas_active: return 0
	return attacker.perform_damage_stored

# [XXXXX] (neo4-30 Unown [X]): when any of your Unown uses Hidden Power, flip until tails,
# add 10 per heads.
func get_xxxxx_bonus(attacker: card_object, is_opponent: bool) -> int:
	if attacker == null: return 0
	if "Unown" not in attacker.metadata.get("name", ""): return 0
	if main.xxxxx_used_this_turn: return 0
	# Check if any Unown [X] is on the attacker's side, not A/C/P
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var own_bench = main.opponent_bench if is_opponent else main.player_bench
	var has_x: bool = false
	if own_active != null and own_active.has_ability("[XXXXX]") and not is_power_blocked_by_status(own_active):
		has_x = true
	if not has_x:
		for bp in own_bench:
			if bp.has_ability("[XXXXX]") and not is_power_blocked_by_status(bp):
				has_x = true
				break
	if not has_x: return 0
	return -1  # sentinel: caller must flip until tails

# CPU activation of neo4 stadium effects (called from cpu_phase_activate_powers)
func cpu_phase_neo4_powers() -> void:
	if main.trainer_effects.neo4_lucky_stadium_active(true) and main.opponent_deck.size() > 2:
		await main.trainer_effects.neo4_lucky_stadium_activate(true)
		if main._should_bail(): return
	if main.trainer_effects.neo4_energy_stadium_active(true):
		await main.trainer_effects.neo4_energy_stadium_activate(true)
		if main._should_bail(): return
	if main.trainer_effects.neo4_radio_tower_active(true):
		await main.trainer_effects.neo4_radio_tower_activate(true)
		if main._should_bail(): return

######################################################################################################################################################
######################################################## NP (NINTENDO PROMOS) POWERS AND BODIES #######################################################
######################################################################################################################################################

func _register_np_powers() -> void:
	_power_dispatch["Magnetic Call"] = func(p): await power_magnetic_call(p)

# MAGNETIC CALL (np-22 Beldum): flip; heads → search deck for Metal Basic Pokémon → Bench
func power_magnetic_call(beldum: card_object) -> void:
	if is_power_blocked_by_status(beldum):
		await main.show_message("MAGNETIC CALL IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if beldum.power_used_this_turn:
		await main.show_message("MAGNETIC CALL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var is_opponent = (beldum == main.opponent_active_pokemon or beldum in main.opponent_bench)
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if bench.size() >= 5:
		await main.show_message("BENCH IS FULL! CANNOT USE MAGNETIC CALL!")
		if main._should_bail(): return
		return
	beldum.power_used_this_turn = true
	await main.show_message("MAGNETIC CALL!")
	if main._should_bail(): return
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! MAGNETIC CALL FAILS!")
		if main._should_bail(): return
		return
	var metal_basics: Array = []
	for c in deck:
		var subtypes = c.metadata.get("subtypes", [])
		var types = c.metadata.get("types", [])
		if "Basic" in subtypes and "Metal" in types:
			metal_basics.append(c)
	if metal_basics.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "HEADS! BUT NO METAL BASIC POKÉMON IN DECK!")
		if main._should_bail(): return
		deck.shuffle(); main.update_deck_icon(is_opponent)
		return
	var chosen: card_object
	if is_opponent:
		chosen = main.cpu_ai.cpu_pick_best_keep(metal_basics)
	else:
		chosen = await main.card_ops.prompt_select_card(metal_basics, "MAGNETIC CALL", "Choose a Metal Basic Pokémon to bench", "BENCH", false)
		if main._should_bail(): return
	if chosen == null:
		deck.shuffle(); main.update_deck_icon(is_opponent)
		return
	deck.erase(chosen)
	chosen.current_location = "bench"
	bench.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "play", is_opponent, -1, {})
	deck.shuffle(); main.update_deck_icon(is_opponent)
	main.display_pokemon(is_opponent)
	await main.show_message("HEADS! " + chosen.metadata.get("name", "").to_upper() + " PLACED ON BENCH!")
	if main._should_bail(): return

# NP FRENZY (np-37/38/39 Kyogre/Groudon/Rayquaza ex): +40 damage if specific opponent legendary in play
func get_np_frenzy_bonus(attacker: card_object, is_opponent: bool) -> int:
	if attacker == null: return 0
	if is_power_blocked(attacker): return 0
	var attacker_name = attacker.metadata.get("name", "").to_lower()
	var triggers: Array = []
	if "kyogre" in attacker_name:
		for ab in attacker.metadata.get("abilities", []):
			if ab.get("name", "") == "Frenzy" and ab.get("type", "") in ["Poké-Body", "Poke-Body"]:
				triggers = ["Groudon", "Groudon ex", "Rayquaza", "Rayquaza ex"]
				break
	elif "groudon" in attacker_name:
		for ab in attacker.metadata.get("abilities", []):
			if ab.get("name", "") == "Frenzy" and ab.get("type", "") in ["Poké-Body", "Poke-Body"]:
				triggers = ["Kyogre", "Kyogre ex", "Rayquaza", "Rayquaza ex"]
				break
	elif "rayquaza" in attacker_name:
		for ab in attacker.metadata.get("abilities", []):
			if ab.get("name", "") == "Frenzy" and ab.get("type", "") in ["Poké-Body", "Poke-Body"]:
				triggers = ["Kyogre", "Kyogre ex", "Groudon", "Groudon ex"]
				break
	if triggers.is_empty(): return 0
	var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	var all_opp: Array = []
	if opp_active != null: all_opp.append(opp_active)
	all_opp.append_array(opp_bench)
	for p in all_opp:
		var pname = p.metadata.get("name", "")
		for t in triggers:
			if t == pname:
				return 40
	return 0

# PURE BODY (np-30/basep-53 Suicune): when Water Energy attached from hand, discard one energy from Suicune.
func check_pure_body_block(energy_card: card_object, target_pokemon: card_object) -> bool:
	if target_pokemon == null: return false
	if is_power_blocked(target_pokemon): return false
	for ab in target_pokemon.metadata.get("abilities", []):
		if ab.get("name", "") != "Pure Body": continue
		# Guarded type is the holder's own base type (Suicune=Water, Entei=Fire, etc.)
		var guarded_types = target_pokemon.metadata.get("types", [])
		var energy_name = energy_card.metadata.get("name", "")
		var provided = main.special_energy_effects.get_energy_types_provided(energy_name)
		if provided.is_empty():
			provided = energy_card.metadata.get("types", [])
		for t in guarded_types:
			if t in provided:
				return target_pokemon.attached_energies.is_empty()
	return false

# Trigger Pure Body discard after a matching-type Energy is attached.
func check_pure_body_discard(energy_card: card_object, target_pokemon: card_object, is_opponent: bool) -> void:
	if target_pokemon == null: return
	if is_power_blocked(target_pokemon): return
	for ab in target_pokemon.metadata.get("abilities", []):
		if ab.get("name", "") != "Pure Body": continue
		var guarded_types = target_pokemon.metadata.get("types", [])
		var energy_name = energy_card.metadata.get("name", "")
		var provided = main.special_energy_effects.get_energy_types_provided(energy_name)
		if provided.is_empty():
			provided = energy_card.metadata.get("types", [])
		var matched = false
		for t in guarded_types:
			if t in provided: matched = true
		if not matched: return
		if target_pokemon.attached_energies.is_empty(): return
		var to_discard: card_object = null
		if is_opponent:
			to_discard = target_pokemon.attached_energies[0]
		else:
			if target_pokemon.attached_energies.size() == 1:
				to_discard = target_pokemon.attached_energies[0]
			else:
				to_discard = await main.card_ops.prompt_select_card(target_pokemon.attached_energies.duplicate(), "PURE BODY", "Choose an energy to discard from " + target_pokemon.metadata.get("name",""), "DISCARD", false)
				if main._should_bail(): return
				if to_discard == null:
					to_discard = target_pokemon.attached_energies[0]
		main.card_ops.discard_energy_from_pokemon(to_discard, is_opponent)
		main.display_active_pokemon_energies(is_opponent)
		await main.show_message("PURE BODY! AN ENERGY WAS DISCARDED FROM " + target_pokemon.metadata.get("name","").to_upper() + "!")
		if main._should_bail(): return
		return

# RAIN DISH / BURNING AURA: passive body effects between turns
func apply_np_between_turn_bodies() -> void:
	# EX2 Primal Lock (Aerodactyl ex): strip any Pokemon Tools from the opponent's Pokemon.
	await apply_ex2_primal_lock_removal()
	if main._should_bail(): return

	# EX14 Extra Noise (Exploud ex ex14-92): while it is Active, put 1 damage counter on each of the
	# opponent's Pokemon-ex between turns.
	await check_ex14_extra_noise()
	if main._should_bail(): return

	# EX15 Bedhead (Snorlax δ ex15-10) + Sand Damage (Flygon ex δ ex15-92): between-turns bodies.
	await check_ex15_bedhead()
	if main._should_bail(): return
	await check_ex15_sand_damage()
	if main._should_bail(): return

	# EX16 Synergy Effect (Altaria ex16-2): if Drake's Stadium is in play, remove 1 counter from Altaria.
	await check_ex16_altaria_synergy()
	if main._should_bail(): return

	# EX12 Reactive Aroma (Roselia ex12-42): while a Roselia with React Energy attached is in play, remove 1
	# damage counter from each of your Pokemon (excluding ex) that has React Energy attached.
	for side in [false, true]:
		var has_active_aroma = false
		for rp in main.card_ops.get_all_pokemon_in_play(side):
			if rp.has_ability("Reactive Aroma") and rp.react_energy_count() > 0 and not is_power_blocked_by_status(rp) and not is_toxic_gas_active() and not main.goop_gas_active:
				has_active_aroma = true
				break
		if not has_active_aroma:
			continue
		var healed_any = false
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.current_hp <= 0 or main.is_ex_pokemon(p): continue
			if p.react_energy_count() > 0 and p.current_hp < p.get_max_hp():
				p.current_hp = min(p.get_max_hp(), p.current_hp + 10)
				main.display_hp_circles_above_align(p, side)
				healed_any = true
		if healed_any:
			await main.show_message("REACTIVE AROMA! REMOVED 1 DAMAGE COUNTER FROM EACH REACT-ENERGY POKEMON!")
			if main._should_bail(): return

	# EX12 Icy Aura (Walrein ex ex12-89): while Walrein ex is your Active, put 1 damage counter on each
	# Active Pokemon (both yours and your opponent's) between turns, excluding Water Pokemon.
	for side in [false, true]:
		var w_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if w_active == null or w_active.current_hp <= 0: continue
		if not w_active.has_ability("Icy Aura") or is_power_blocked_by_status(w_active): continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		for both in [false, true]:
			var act = main.opponent_active_pokemon if both else main.player_active_pokemon
			if act == null or act.current_hp <= 0: continue
			if "Water" in act.get_effective_types(): continue
			act.current_hp = max(0, act.current_hp - 10)
			main.display_hp_circles_above_align(act, both)
		await main.show_message("ICY AURA! 1 DAMAGE COUNTER ON EACH NON-WATER ACTIVE POKEMON!")
		if main._should_bail(): return
		await main.check_all_knockouts()
		if main._should_bail(): return

	# EX12 Cursed Stone (ex12-72 Stadium): at any time between turns, each player puts 1 damage counter on
	# his or her Pokemon that has a Poké-Power.
	if main.is_stadium_in_play("ex12-72"):
		var any_cursed = false
		for side in [false, true]:
			for p in main.card_ops.get_all_pokemon_in_play(side):
				if p.current_hp <= 0: continue
				var has_power = false
				for ab in p.metadata.get("abilities", []):
					var at = ab.get("type","")
					if at in ["Poké-Power", "Poke-Power", "Pokémon Power", "Pokemon Power"]:
						has_power = true; break
				if has_power:
					p.current_hp = max(0, p.current_hp - 10)
					main.display_hp_circles_above_align(p, side)
					any_cursed = true
		if any_cursed:
			await main.show_message("CURSED STONE! 1 DAMAGE COUNTER ON EACH POKEMON WITH A POKÉ-POWER!")
			if main._should_bail(): return
			await main.check_all_knockouts()
			if main._should_bail(): return
	# RAIN DISH (np-20 Ludicolo): remove 1 damage counter from Ludicolo between turns
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		var bench_arr = main.opponent_bench if side else main.player_bench
		var all_poke: Array = []
		if active != null: all_poke.append(active)
		all_poke.append_array(bench_arr)
		for p in all_poke:
			if p.current_hp <= 0: continue
			if is_toxic_gas_active() or main.goop_gas_active: continue
			if is_power_blocked_by_status(p): continue
			for ab in p.metadata.get("abilities", []):
				if ab.get("name", "") in ["Rain Dish", "Spongy Stone"]:
					var max_hp = p.get_max_hp()
					if p.current_hp < max_hp:
						p.current_hp = min(max_hp, p.current_hp + 10)
						main.display_hp_circles_above_align(p, side)
						await main.show_message(ab.get("name","").to_upper() + "! " + p.metadata.get("name","").to_upper() + " RECOVERED 10 HP!")
						if main._should_bail(): return

	# EX5 HEALING STONE (Regirock ex ex5-98): at any time between turns, remove 1 damage counter from
	# Regirock ex (wherever it is in play).
	for side in [false, true]:
		var active_h = main.opponent_active_pokemon if side else main.player_active_pokemon
		var bench_h = main.opponent_bench if side else main.player_bench
		var all_h: Array = []
		if active_h != null: all_h.append(active_h)
		all_h.append_array(bench_h)
		for p in all_h:
			if p.current_hp <= 0: continue
			if is_toxic_gas_active() or main.goop_gas_active: continue
			if is_power_blocked_by_status(p): continue
			if p.has_ability("Healing Stone"):
				var max_hp = p.get_max_hp()
				if p.current_hp < max_hp:
					p.current_hp = min(max_hp, p.current_hp + 10)
					main.display_hp_circles_above_align(p, side)
					await main.show_message("HEALING STONE! " + p.metadata.get("name","").to_upper() + " REMOVED 1 DAMAGE COUNTER!")
					if main._should_bail(): return

	# ex10 HEALING AROMA (Meganium ex10-9): while Meganium is your Active, remove 1 damage counter from
	# each Pokemon (excluding Pokemon-ex) on BOTH sides between turns.
	for side in [false, true]:
		var mega = main.opponent_active_pokemon if side else main.player_active_pokemon
		if mega == null or mega.current_hp <= 0: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(mega): continue
		if not mega.has_ability("Healing Aroma"): continue
		for both in [false, true]:
			for p in main.card_ops.get_all_pokemon_in_play(both):
				if p == null or p.current_hp <= 0: continue
				if main.is_ex_pokemon(p): continue
				var mh = p.get_max_hp()
				if p.current_hp < mh:
					p.current_hp = min(mh, p.current_hp + 10)
					main.display_hp_circles_above_align(p, both)
		await main.show_message("HEALING AROMA! REMOVED 1 DAMAGE COUNTER FROM EACH POKEMON!")
		if main._should_bail(): return

	# ex10 SITRUS BERRY (Pokémon Tool ex10-91): between turns, if the holder has at least 3 damage
	# counters, remove 3 and discard Sitrus Berry.
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p == null or p.current_hp <= 0: continue
			var berry: card_object = null
			for ac in p.attached_cards:
				if ac.uid.to_lower() == "ex10-91": berry = ac
			if berry == null: continue
			if p.get_damage_counters() >= 3:
				var mh2 = p.get_max_hp()
				p.current_hp = min(mh2, p.current_hp + 30)
				main.display_hp_circles_above_align(p, side)
				var br_r: Dictionary = main.card_ops.capture_rect(berry, "attached", side)
				p.attached_cards.erase(berry)
				await main.card_ops.send_to_discard(berry, side, false, null, false)
				await main.card_ops.fly_card(berry, "attached", "discard", side, -1, br_r)
				main.trainer_effects.display_attached_trainer_cards(side)
				await main.show_message("SITRUS BERRY! REMOVED 3 DAMAGE COUNTERS FROM " + p.metadata.get("name","").to_upper() + "!")
				if main._should_bail(): return

	# EX5 DESERT RUINS (ex5-88 Stadium): between turns each player puts 1 damage counter on their own
	# Pokemon-ex whose maximum HP is at least 100.
	if main.is_stadium_in_play(StadiumIds.DESERT_RUINS):
		for side in [false, true]:
			for p in main.card_ops.get_all_pokemon_in_play(side):
				if p.current_hp <= 0: continue
				if main.is_ex_pokemon(p) and p.get_max_hp() >= 100:
					p.current_hp = max(0, p.current_hp - 10)
					main.display_hp_circles_above_align(p, side)
			await main.check_all_knockouts()
			if main._should_bail(): return
		await main.show_message("DESERT RUINS! DAMAGE COUNTERS PLACED ON POKEMON-EX!")
		if main._should_bail(): return

	# BURNING AURA (np-34 Typhlosion): while Active, put 1 damage counter on EACH Active between turns
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if active == null: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(active): continue
		for ab in active.metadata.get("abilities", []):
			if ab.get("name", "") == "Burning Aura":
				var opp_active = main.player_active_pokemon if side else main.opponent_active_pokemon
				active.current_hp = max(0, active.current_hp - 10)
				main.display_hp_circles_above_align(active, side)
				if opp_active != null:
					opp_active.current_hp = max(0, opp_active.current_hp - 10)
					main.display_hp_circles_above_align(opp_active, not side)
				await main.show_message("BURNING AURA! BOTH ACTIVE POKÉMON TAKE 10 DAMAGE!")
				if main._should_bail(): return
				await main.check_all_knockouts()
				if main._should_bail(): return
				break

	# EX11 DELTA STORM (Sandslash δ): while Active, put 1 damage counter on each of the opponent's
	# Pokemon-ex between turns.
	for side in [false, true]:
		var ds_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if ds_active == null or ds_active.current_hp <= 0: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(ds_active): continue
		if ds_active.has_ability("Delta Storm"):
			var ds_opp = not side
			var ds_placed = false
			for p in main.card_ops.get_all_pokemon_in_play(ds_opp):
				if p.current_hp <= 0: continue
				if main.is_ex_pokemon(p):
					p.current_hp = max(0, p.current_hp - 10)
					main.display_hp_circles_above_align(p, ds_opp)
					ds_placed = true
			if ds_placed:
				await main.show_message("DELTA STORM! A DAMAGE COUNTER ON EACH OPPONENT POKÉMON-EX!")
				if main._should_bail(): return
				await main.check_all_knockouts()
				if main._should_bail(): return

	# EX11 BODY ODOR (Weezing): while Active, put 1 damage counter on each of the opponent's Pokemon
	# that has any Poké-Bodies between turns.
	for side in [false, true]:
		var bo_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if bo_active == null or bo_active.current_hp <= 0: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(bo_active): continue
		if bo_active.has_ability("Body Odor"):
			var bo_opp = not side
			var bo_placed = false
			for p in main.card_ops.get_all_pokemon_in_play(bo_opp):
				if p.current_hp <= 0: continue
				if _ex11_has_poke_body(p):
					p.current_hp = max(0, p.current_hp - 10)
					main.display_hp_circles_above_align(p, bo_opp)
					bo_placed = true
			if bo_placed:
				await main.show_message("BODY ODOR! A DAMAGE COUNTER ON EACH OPPONENT POKÉMON WITH A POKÉ-BODY!")
				if main._should_bail(): return
				await main.check_all_knockouts()
				if main._should_bail(): return

	# EX6 SOOTH DUST (Butterfree ex6-2): while Active, remove 1 damage counter from EACH of your Pokemon.
	for side in [false, true]:
		var sd_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if sd_active == null: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(sd_active): continue
		if sd_active.has_ability("Sooth Dust"):
			var healed = false
			for p in main.card_ops.get_all_pokemon_in_play(side):
				if p.current_hp <= 0: continue
				if p.current_hp < p.get_max_hp():
					p.current_hp = min(p.get_max_hp(), p.current_hp + 10)
					main.display_hp_circles_above_align(p, side)
					healed = true
			if healed:
				await main.show_message("SOOTH DUST! REMOVED 1 DAMAGE COUNTER FROM EACH OF YOUR POKEMON!")
				if main._should_bail(): return

	# EX6 REST UP (Snorlax ex6-15): if Snorlax remains Asleep between turns, remove 2 damage counters
	# (remove 1 if there is only 1).
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.current_hp <= 0: continue
			if p.has_ability("Rest Up") and p.special_condition == "Asleep" and not is_power_blocked(p, true):
				var missing = p.get_max_hp() - p.current_hp
				if missing > 0:
					var heal = min(missing, 20)
					p.current_hp += heal
					main.display_hp_circles_above_align(p, side)
					await main.show_message("REST UP! " + p.metadata.get("name","").to_upper() + " REMOVED DAMAGE COUNTERS WHILE ASLEEP!")
					if main._should_bail(): return

	# EX6 ACID SAMPLER (Victreebel ex6-17): while Active, put 1 damage counter on each Defending Pokemon.
	for side in [false, true]:
		var as_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if as_active == null: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(as_active): continue
		if as_active.has_ability("Acid Sampler"):
			var opp_active = main.player_active_pokemon if side else main.opponent_active_pokemon
			if opp_active != null and opp_active.current_hp > 0:
				opp_active.current_hp = max(0, opp_active.current_hp - 10)
				main.display_hp_circles_above_align(opp_active, not side)
				await main.show_message("ACID SAMPLER! 1 DAMAGE COUNTER ON THE DEFENDING POKEMON!")
				if main._should_bail(): return
				await main.check_all_knockouts()
				if main._should_bail(): return

	# EX6 EERIE AURA (Hypno ex6-25): while Active, put 2 damage counters on each Pokemon that remains
	# Asleep between turns (both sides).
	for side in [false, true]:
		var ea_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if ea_active == null: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(ea_active): continue
		if ea_active.has_ability("Eerie Aura"):
			var hit = false
			for s2 in [false, true]:
				for p in main.card_ops.get_all_pokemon_in_play(s2):
					if p.current_hp > 0 and p.special_condition == "Asleep":
						p.current_hp = max(0, p.current_hp - 20)
						main.display_hp_circles_above_align(p, s2)
						hit = true
			if hit:
				await main.show_message("EERIE AURA! 2 DAMAGE COUNTERS ON EACH ASLEEP POKEMON!")
				if main._should_bail(): return
				await main.check_all_knockouts()
				if main._should_bail(): return
			break

	# EX7 SAND DAMAGE (Dark Tyranitar ex7-20): while Active, put 1 damage counter on each of the
	# opponent's Benched Basic Pokemon between turns.
	for side in [false, true]:
		var st_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if st_active == null: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(st_active): continue
		if st_active.has_ability("Sand Damage"):
			var opp_bench = main.player_bench if side else main.opponent_bench
			var hit_sd = false
			for p in opp_bench:
				if p.current_hp > 0 and "Basic" in p.metadata.get("subtypes", []):
					p.current_hp = max(0, p.current_hp - 10)
					main.display_hp_circles_above_align(p, not side)
					hit_sd = true
			if hit_sd:
				await main.show_message("SAND DAMAGE! 1 DAMAGE COUNTER ON EACH BENCHED BASIC POKEMON!")
				if main._should_bail(): return
				await main.check_all_knockouts()
				if main._should_bail(): return
			break

	# EX7 METHANE LEAK (Dark Weezing ex7-42): while Active, put 1 damage counter on each Pokemon (both
	# sides) that remains Poisoned between turns.
	for side in [false, true]:
		var ml_active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if ml_active == null: continue
		if is_toxic_gas_active() or main.goop_gas_active: continue
		if is_power_blocked_by_status(ml_active): continue
		if ml_active.has_ability("Methane Leak"):
			var hit_ml = false
			for s2 in [false, true]:
				for p in main.card_ops.get_all_pokemon_in_play(s2):
					if p.current_hp > 0 and p.is_poisoned:
						p.current_hp = max(0, p.current_hp - 10)
						main.display_hp_circles_above_align(p, s2)
						hit_ml = true
			if hit_ml:
				await main.show_message("METHANE LEAK! 1 DAMAGE COUNTER ON EACH POISONED POKEMON!")
				if main._should_bail(): return
				await main.check_all_knockouts()
				if main._should_bail(): return
			break

	# EX7 DARK HEALER (Rocket's Snorlax ex ex7-104): while it has any Darkness Energy attached, remove
	# 1 damage counter from Rocket's Snorlax ex between turns.
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.current_hp <= 0: continue
			if is_toxic_gas_active() or main.goop_gas_active: continue
			if is_power_blocked_by_status(p): continue
			if p.has_ability("Dark Healer") and _ex7_has_darkness_energy(p):
				if p.current_hp < p.get_max_hp():
					p.current_hp = min(p.get_max_hp(), p.current_hp + 10)
					main.display_hp_circles_above_align(p, side)
					await main.show_message("DARK HEALER! " + p.metadata.get("name","").to_upper() + " REMOVED 1 DAMAGE COUNTER!")
					if main._should_bail(): return

# SYNCHRONIZED LIFT (np-31/32/33 Moltres/Articuno/Zapdos ex): free retreat if specific partners in play
func check_synchronized_lift(pokemon: card_object, is_opponent: bool) -> bool:
	if pokemon == null: return false
	if is_toxic_gas_active() or main.goop_gas_active: return false
	if is_power_blocked_by_status(pokemon): return false
	var ab_text = ""
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("name", "") == "Synchronized Lift":
			ab_text = ab.get("text", "").to_lower()
			break
	if ab_text == "": return false
	var bench_arr = main.opponent_bench if is_opponent else main.player_bench
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var all_own: Array = []
	if own_active != null: all_own.append(own_active)
	all_own.append_array(bench_arr)
	var has_articuno = false
	var has_zapdos = false
	var has_moltres = false
	for p in all_own:
		var pname = p.metadata.get("name", "").to_lower()
		if "articuno ex" in pname: has_articuno = true
		if "zapdos ex" in pname: has_zapdos = true
		if "moltres ex" in pname: has_moltres = true
	if "articuno ex" in ab_text and not has_articuno: return false
	if "zapdos ex" in ab_text and not has_zapdos: return false
	if "moltres ex" in ab_text and not has_moltres: return false
	return true

# CPU phase for NP active powers (Magnetic Call)
func cpu_phase_np_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var all_opp: Array = []
	if main.opponent_active_pokemon != null: all_opp.append(main.opponent_active_pokemon)
	all_opp.append_array(main.opponent_bench)
	for p in all_opp:
		if p.power_used_this_turn: continue
		if _cpu_power_locked(p): continue
		for ab in p.metadata.get("abilities", []):
			if ab.get("name", "") == "Magnetic Call":
				if main.opponent_bench.size() < 5:
					var has_metal_basic = main.opponent_deck.any(func(c):
						return "Basic" in c.metadata.get("subtypes", []) and "Metal" in c.metadata.get("types", []))
					if has_metal_basic:
						await announce_cpu_power(p, "Magnetic Call")
						if main._should_bail(): return
						await power_magnetic_call(p)
						if main._should_bail(): return

######################################################################################################################################################
##################################################### ECARD1 (EXPEDITION) POWERS #####################################################################
######################################################################################################################################################

func _register_ecard1_powers() -> void:
	_power_dispatch["Beating Wings"]     = func(p): await power_ecard1_beating_wings(p)
	_power_dispatch["Burning Energy"]    = func(p): await power_ecard1_burning_energy(p)
	_power_dispatch["Chaos Move"]        = func(p): await power_ecard1_chaos_move(p)
	_power_dispatch["Energy Connect"]    = func(p): await power_ecard1_energy_connect(p)
	_power_dispatch["Harvest Bounty"]    = func(p): await power_ecard1_harvest_bounty(p)
	_power_dispatch["Heat Up"]           = func(p): await power_ecard1_heat_up(p)
	_power_dispatch["Jet Stream"]        = func(p): await power_ecard1_jet_stream(p)
	_power_dispatch["Major Tsunami"]     = func(p): await power_ecard1_major_tsunami(p)
	_power_dispatch["Miraculous Powder"] = func(p): await power_ecard1_miraculous_powder(p)
	_power_dispatch["Moonlight"]         = func(p): await power_ecard1_moonlight(p)
	_power_dispatch["Plunge"]            = func(p): await power_ecard1_plunge(p)
	_power_dispatch["Poison Pollen"]     = func(p): await power_ecard1_poison_pollen(p)
	_power_dispatch["Psymimic"]          = func(p): await power_ecard1_psymimic(p)
	_power_dispatch["Soothing Aroma"]    = func(p): await power_ecard1_soothing_aroma(p)
	_power_dispatch["Tailwind"]          = func(p): await power_ecard1_tailwind(p)
	_power_dispatch["Terraforming"]      = func(p): await power_ecard1_terraforming(p)
	# Rock Body (Golem), Dark Aura (Tyranitar) and Exoskeleton (Metapod) are Poké-Bodies —
	# handled passively via is_ecard1_dark_aura_active()/calculate_final_damage, not this dispatch.

# BEATING WINGS (Pidgeot ecard1-23): once per turn, if Pidgeot is Active, shuffle 1 Benched Pokemon + attachments into deck
func power_ecard1_beating_wings(pidgeot: card_object) -> void:
	var is_opponent = pidgeot.is_owner_opp(main)
	if is_power_blocked_by_status(pidgeot):
		await main.show_message("BEATING WINGS IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pidgeot.power_used_this_turn:
		await main.show_message("BEATING WINGS ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != pidgeot:
		await main.show_message("BEATING WINGS REQUIRES PIDGEOT TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if bench.is_empty():
		await main.show_message("NO BENCHED POKEMON TO SHUFFLE!")
		if main._should_bail(): return
		return
	var target: card_object = null
	if is_opponent:
		# CPU: reclaim the worst-condition bench Pokemon (lowest HP ratio) rather than a random pick
		var worst_ratio = 2.0
		for bp in bench:
			var ratio = float(bp.current_hp) / float(max(1, bp.get_max_hp()))
			if ratio < worst_ratio:
				worst_ratio = ratio
				target = bp
	else:
		target = await main.card_ops.prompt_select_card(bench, "BEATING WINGS", "Select a Benched Pokemon to shuffle into your deck", "SHUFFLE", false)
		if main._should_bail(): return
	if target == null: return
	pidgeot.power_used_this_turn = true
	for e in target.attached_energies:
		e.current_location = "deck"
		deck.append(e)
		await main.card_ops.fly_card(e, "attached", "deck", is_opponent, -1, {})
	target.attached_energies.clear()
	for pre in target.attached_pre_evolutions:
		pre.current_location = "deck"
		main.card_ops.reset_returned_pokemon(pre, is_opponent)
		deck.append(pre)
		await main.card_ops.fly_card(pre, "attached", "deck", is_opponent, -1, {})
	main.card_ops.release_special_forms(target, is_opponent, "deck")
	target.attached_pre_evolutions.clear()
	for ac in target.attached_cards:
		ac.current_location = "deck"
		deck.append(ac)
		await main.card_ops.fly_card(ac, "attached", "deck", is_opponent, -1, {})
	target.attached_cards.clear()
	var _fr1: Dictionary = main.card_ops.capture_rect(target, "play", is_opponent)
	bench.erase(target)
	target.current_location = "deck"
	main.clear_all_statuses(target, is_opponent)
	main.card_ops.reset_returned_pokemon(target, is_opponent)
	deck.append(target)
	await main.card_ops.fly_card(target, "play", "deck", is_opponent, -1, _fr1)
	deck.shuffle()
	main.display_pokemon(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("BEATING WINGS! " + target.metadata.get("name","").to_upper() + " SHUFFLED INTO DECK!")
	if main._should_bail(): return

# BURNING ENERGY (Charizard ecard1-6): once per turn, all basic Energy on your side counts as Fire this turn
func power_ecard1_burning_energy(charizard: card_object) -> void:
	var is_opponent = charizard.is_owner_opp(main)
	if is_power_blocked_by_status(charizard):
		await main.show_message("BURNING ENERGY IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if charizard.power_used_this_turn:
		await main.show_message("BURNING ENERGY ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	charizard.power_used_this_turn = true
	if is_opponent:
		main.opponent_ecard1_burning_energy_active = true
	else:
		main.player_ecard1_burning_energy_active = true
	await main.show_message("BURNING ENERGY! ALL BASIC ENERGY COUNTS AS FIRE THIS TURN!")
	if main._should_bail(): return

# CHAOS MOVE (Gengar ecard1-13): once per turn, if opponent has 3 or fewer Prizes, move 1 damage counter between any two Pokemon
func power_ecard1_chaos_move(gengar: card_object) -> void:
	var is_opponent = gengar.is_owner_opp(main)
	if is_power_blocked_by_status(gengar):
		await main.show_message("CHAOS MOVE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if gengar.power_used_this_turn:
		await main.show_message("CHAOS MOVE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var opp_prizes = main.player_prize_cards if is_opponent else main.opponent_prize_cards
	if opp_prizes.size() > 3:
		await main.show_message("CHAOS MOVE REQUIRES OPPONENT TO HAVE 3 OR FEWER PRIZES!")
		if main._should_bail(): return
		return
	var all_pokemon: Array = []
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		var bench_arr = main.opponent_bench if side else main.player_bench
		if active != null: all_pokemon.append(active)
		all_pokemon.append_array(bench_arr)
	var sources = all_pokemon.filter(func(p): return p.get_damage_counters() > 0)
	if sources.is_empty():
		await main.show_message("NO POKEMON HAS DAMAGE TO MOVE!")
		if main._should_bail(): return
		return
	var source: card_object = null
	var dest: card_object = null
	if is_opponent:
		var plan: Array = _cpu_chaos_move_pair()
		if plan.is_empty():
			return
		source = plan[0]
		dest = plan[1]
	else:
		source = await main.card_ops.prompt_select_card(sources, "CHAOS MOVE - SOURCE", "Select a Pokemon to move a damage counter FROM", "SELECT", true)
		if main._should_bail(): return
		if source == null: return
		var dests = all_pokemon.filter(func(p): return p != source)
		dest = await main.card_ops.prompt_select_card(dests, "CHAOS MOVE - DESTINATION", "Select a Pokemon to move the damage counter TO", "MOVE", true)
		if main._should_bail(): return
	if source == null or dest == null: return
	gengar.power_used_this_turn = true
	if move_damage_counters(source, dest, 1, "Chaos Move") <= 0: return
	await main.show_message("CHAOS MOVE! DAMAGE COUNTER MOVED FROM " + source.metadata.get("name","").to_upper() + " TO " + dest.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# ENERGY CONNECT (Ampharos ecard1-2): repeatable, move a basic Energy from a Benched Pokemon to your Active
func power_ecard1_energy_connect(ampharos: card_object) -> void:
	var is_opponent = ampharos.is_owner_opp(main)
	if is_power_blocked_by_status(ampharos):
		await main.show_message("ENERGY CONNECT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if active == null: return
	if is_opponent:
		var moves: Array = _cpu_energy_connect_plan(false)
		for m in moves:
			var mr: Dictionary = main.card_ops.capture_rect(m["e"], "attached", true)
			m["from"].attached_energies.erase(m["e"])
			m["to"].attached_energies.append(m["e"])
			await main.card_ops.fly_attach(m["e"], "attached", mr)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
		if not moves.is_empty():
			main.display_active_pokemon_energies(true)
			main.display_pokemon(true)
			await main.show_message("ENERGY CONNECT! MOVED " + str(moves.size()) + " ENERGY TO " + active.metadata.get("name","").to_upper() + "!")
		return
	var keep_going = true
	while keep_going:
		var sources = bench.filter(func(p): return p.attached_energies.any(func(e): return e.metadata.get("supertype","") == "Energy" and "Special" not in e.metadata.get("subtypes",[])))
		if sources.is_empty():
			if not is_opponent:
				await main.show_message("NO BENCHED ENERGY TO MOVE!")
				if main._should_bail(): return
			break
		var source: card_object = null
		if is_opponent:
			# Take from whichever benched source needs the Energy LEAST (safest to drain).
			source = sources[0]
			for s in sources:
				if main.cpu_ai.cpu_rank_benefit_recipient(s, "energy") < main.cpu_ai.cpu_rank_benefit_recipient(source, "energy"):
					source = s
		else:
			source = await main.card_ops.prompt_select_card(sources, "ENERGY CONNECT", "Select a Benched Pokemon to move Energy from (cancel to stop)", "SELECT", true)
			if main._should_bail(): return
		if source == null: break
		var basics = source.attached_energies.filter(func(e): return e.metadata.get("supertype","") == "Energy" and "Special" not in e.metadata.get("subtypes",[]))
		var energy: card_object = null
		if is_opponent:
			energy = basics[0]
		else:
			energy = await main.card_ops.prompt_select_card(basics, "ENERGY CONNECT", "Select the Energy to move", "SELECT", true)
			if main._should_bail(): return
		if energy == null: break
		var _emr_8553: Dictionary = main.card_ops.capture_rect(energy, "attached", false)
		source.attached_energies.erase(energy)
		active.attached_energies.append(energy)
		await main.card_ops.fly_attach(energy, "attached", _emr_8553)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(is_opponent)
		main.display_pokemon(is_opponent)
		await main.show_message("ENERGY CONNECT! " + energy.metadata.get("name","").to_upper() + " MOVED TO " + active.metadata.get("name","").to_upper() + "!")
		if main._should_bail(): return
		if is_opponent:
			keep_going = false

# The planner leaves the moves undone here, in order; `dry` asks for one helpful move only (the decide-before-
# announce check).
func _cpu_energy_connect_plan(dry: bool) -> Array:
	var act = main.opponent_active_pokemon
	if act == null or main.opponent_bench.is_empty():
		return []
	var pool = func(p): return p.attached_energies.filter(func(e): return e.metadata.get("supertype","") == "Energy" and "Special" not in e.metadata.get("subtypes",[]))
	var moves: Array = r4_cpu_plan_energy_moves(main.opponent_bench, pool, 1 if dry else -1, false, [act])
	for i in range(moves.size() - 1, -1, -1):
		moves[i]["to"].attached_energies.erase(moves[i]["e"])
		moves[i]["from"].attached_energies.append(moves[i]["e"])
	return moves

# HARVEST BOUNTY (Venusaur ecard1-30): once per turn, attach an extra basic Energy from hand to your Active
func power_ecard1_harvest_bounty(venusaur: card_object) -> void:
	var is_opponent = venusaur.is_owner_opp(main)
	if is_power_blocked_by_status(venusaur):
		await main.show_message("HARVEST BOUNTY IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if venusaur.power_used_this_turn:
		await main.show_message("HARVEST BOUNTY ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null: return
	# The extra card may be ANY Energy card (Special too).
	var attached_to = main.opponent_energy_attached_to if is_opponent else main.player_energy_attached_to
	if attached_to == null or attached_to != active:
		await main.show_message("HARVEST BOUNTY: ATTACH AN ENERGY TO YOUR ACTIVE POKEMON FIRST!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var basics = hand.filter(func(c): return c.metadata.get("supertype","") == "Energy")
	if basics.is_empty():
		await main.show_message("NO ENERGY IN HAND!")
		if main._should_bail(): return
		return
	var chosen: card_object = null
	if is_opponent:
		var hb_best := -INF
		for c in basics:
			var v: float = main.cpu_ai.cpu_energy_need_value(c)
			if v > hb_best:
				hb_best = v
				chosen = c
		if chosen == null: chosen = main.cpu_ai.cpu_pick_best_keep(basics)
	else:
		chosen = await main.card_ops.prompt_select_card(basics, "HARVEST BOUNTY", "Select an Energy card to attach to your Active", "ATTACH", true)
		if main._should_bail(): return
	if chosen == null: return
	venusaur.power_used_this_turn = true
	var _atr_8569: Dictionary = main.card_ops.capture_rect_any(chosen)
	hand.erase(chosen)
	chosen.current_location = "active"
	active.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "hand", _atr_8569)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.refresh_hand_display(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	if "Special" in chosen.metadata.get("subtypes", []):
		await main.special_energy_effects.apply_on_attach_effects(chosen, active, is_opponent)
		if main._should_bail(): return
	await main.show_message("HARVEST BOUNTY! " + chosen.metadata.get("name","").to_upper() + " ATTACHED TO " + active.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# HEAT UP (Typhlosion ecard1-28): once per turn, if opponent has more total Energy attached, search deck for 1 Fire Energy and bench-attach it
func power_ecard1_heat_up(typhlosion: card_object) -> void:
	var is_opponent = typhlosion.is_owner_opp(main)
	if is_power_blocked_by_status(typhlosion):
		await main.show_message("HEAT UP IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if typhlosion.power_used_this_turn:
		await main.show_message("HEAT UP ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var own_bench = main.opponent_bench if is_opponent else main.player_bench
	var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	var own_total = 0
	var all_own: Array = []
	if own_active != null: all_own.append(own_active)
	all_own.append_array(own_bench)
	for p in all_own: own_total += p.attached_energies.size()
	var opp_total = 0
	var all_opp: Array = []
	if opp_active != null: all_opp.append(opp_active)
	all_opp.append_array(opp_bench)
	for p in all_opp: opp_total += p.attached_energies.size()
	typhlosion.power_used_this_turn = true
	if opp_total <= own_total:
		await main.show_message("HEAT UP! OPPONENT DOESN'T HAVE MORE ENERGY — NO EFFECT!")
		if main._should_bail(): return
		return
	if own_bench.is_empty():
		await main.show_message("HEAT UP! NO BENCHED POKEMON TO ATTACH ENERGY TO!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var fire_energies = deck.filter(func(c): return c.metadata.get("name","") == "Fire Energy")
	if fire_energies.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "HEAT UP! NO FIRE ENERGY IN DECK!")
		if main._should_bail(): return
		deck.shuffle()
		return
	var target: card_object = null
	if is_opponent:
		target = main.cpu_ai.cpu_pick_benefit_recipient(own_bench, "energy", fire_energies[0])
		if target == null: target = own_bench[0]
	else:
		target = await main.card_ops.prompt_select_card(own_bench, "HEAT UP", "Select a Benched Pokemon to attach Fire Energy to", "ATTACH", false)
		if main._should_bail(): return
	if target == null:
		deck.shuffle()
		return
	var energy = fire_energies[0]
	deck.erase(energy)
	energy.current_location = "bench"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	main.display_pokemon(is_opponent)
	await main.show_message("HEAT UP! FIRE ENERGY ATTACHED TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# JET STREAM (Blastoise ecard1-4): once per turn if Blastoise is Active, flip; heads discard own Energy then 1 opponent Energy
func power_ecard1_jet_stream(blastoise: card_object) -> void:
	var is_opponent = blastoise.is_owner_opp(main)
	if is_power_blocked_by_status(blastoise):
		await main.show_message("JET STREAM IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if blastoise.power_used_this_turn:
		await main.show_message("JET STREAM ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != blastoise:
		await main.show_message("JET STREAM REQUIRES BLASTOISE TO BE ACTIVE!")
		if main._should_bail(): return
		return
	blastoise.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! JET STREAM HAD NO EFFECT!")
		if main._should_bail(): return
		return
	# Blastoise's owner picks which of its own Energy goes, then "choose 1 of them" on the Defending Pokémon is the
	# Blastoise player's choice too.
	if blastoise.attached_energies.size() > 0:
		var own_e = await main.attack_effects.r4_pick_own_energy(blastoise, blastoise.attached_energies.duplicate(), is_opponent, "JET STREAM: DISCARD AN ENERGY FROM BLASTOISE")
		if main._should_bail(): return
		main.card_ops.discard_energy_from_pokemon(own_e, is_opponent)
		main.display_active_pokemon_energies(is_opponent)
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defender != null and defender.attached_energies.size() > 0:
		var opp_e = await main.attack_effects.r3_pick_defender_energy(defender, is_opponent, "JET STREAM: DISCARD AN ENERGY FROM THE DEFENDING POKEMON")
		if main._should_bail(): return
		if opp_e == null: opp_e = defender.attached_energies[0]
		main.card_ops.discard_energy_from_pokemon(opp_e, not is_opponent)
		main.display_active_pokemon_energies(not is_opponent)
	await main.show_message("HEADS! JET STREAM DISCARDED ENERGY FROM BOTH ACTIVES!")
	if main._should_bail(): return

# MAJOR TSUNAMI (Feraligatr ecard1-12): once per turn if Feraligatr is Active, force-switch opponent's Active, then switch Feraligatr with your bench
func power_ecard1_major_tsunami(feraligatr: card_object) -> void:
	var is_opponent = feraligatr.is_owner_opp(main)
	if is_power_blocked_by_status(feraligatr):
		await main.show_message("MAJOR TSUNAMI IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if feraligatr.power_used_this_turn:
		await main.show_message("MAJOR TSUNAMI ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != feraligatr:
		await main.show_message("MAJOR TSUNAMI REQUIRES FERALIGATR TO BE ACTIVE!")
		if main._should_bail(): return
		return
	feraligatr.power_used_this_turn = true
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	var opp_target_is_opp = not is_opponent
	if opp_bench.size() > 0 and await main.trainer_effects.switch_blocked(opp_target_is_opp):
		opp_bench = []
	if opp_bench.size() > 0:
		var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
		var new_opp_active: card_object = null
		if opp_target_is_opp:
			var cpu_eval = main.cpu_ai.get_cpu_evaluation()
			new_opp_active = main.cpu_ai.pick_best_bench_replacement(opp_bench, main.player_active_pokemon, cpu_eval)
			if new_opp_active == null: new_opp_active = opp_bench[0]
		else:
			new_opp_active = await main.card_ops.prompt_select_card(opp_bench, "MAJOR TSUNAMI", "Opponent switches: select a Benched Pokemon", "SWITCH", false)
			if main._should_bail(): return
		if new_opp_active != null:
			opp_bench.erase(new_opp_active)
			opp_bench.append(opp_active)
			opp_active.current_location = "bench"
			new_opp_active.current_location = "active"
			if opp_target_is_opp:
				main.opponent_active_pokemon = new_opp_active
			else:
				main.player_active_pokemon = new_opp_active
			await main.animate_retreat(opp_active, new_opp_active, [], opp_target_is_opp, true)
			if main._should_bail(): return
			main.clear_all_statuses(opp_active, opp_target_is_opp)
			main.display_pokemon(opp_target_is_opp)
			main.display_active_pokemon_energies(opp_target_is_opp)
	var own_bench = main.opponent_bench if is_opponent else main.player_bench
	if own_bench.size() > 0:
		var new_own_active: card_object = null
		if is_opponent:
			var cpu_eval2 = main.cpu_ai.get_cpu_evaluation()
			new_own_active = main.cpu_ai.pick_best_bench_replacement(own_bench, main.player_active_pokemon, cpu_eval2)
			if new_own_active == null: new_own_active = own_bench[0]
		else:
			new_own_active = await main.card_ops.prompt_select_card(own_bench, "MAJOR TSUNAMI", "Select a Benched Pokemon to switch Feraligatr with", "SWITCH", false)
			if main._should_bail(): return
		if new_own_active != null:
			own_bench.erase(new_own_active)
			own_bench.append(feraligatr)
			feraligatr.current_location = "bench"
			new_own_active.current_location = "active"
			if is_opponent:
				main.opponent_active_pokemon = new_own_active
			else:
				main.player_active_pokemon = new_own_active
			await main.animate_retreat(feraligatr, new_own_active, [], is_opponent, true)
			if main._should_bail(): return
			main.clear_all_statuses(feraligatr, is_opponent)
			main.display_pokemon(is_opponent)
			main.display_active_pokemon_energies(is_opponent)
	await main.show_message("MAJOR TSUNAMI!")
	if main._should_bail(): return

# MIRACULOUS POWDER (Butterfree ecard1-5): once per turn, remove all Special Conditions from your Active
func power_ecard1_miraculous_powder(butterfree: card_object) -> void:
	var is_opponent = butterfree.is_owner_opp(main)
	if is_power_blocked_by_status(butterfree):
		await main.show_message("MIRACULOUS POWDER IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if butterfree.power_used_this_turn:
		await main.show_message("MIRACULOUS POWDER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null: return
	butterfree.power_used_this_turn = true
	var had_status = active.special_condition != "" or active.is_poisoned
	main.clear_all_statuses(active, is_opponent)
	if had_status:
		await main.show_message("MIRACULOUS POWDER! ALL SPECIAL CONDITIONS REMOVED!")
	else:
		await main.show_message("MIRACULOUS POWDER! NO CONDITIONS TO REMOVE!")
	if main._should_bail(): return

# MOONLIGHT (Clefable ecard1-7): once per turn, put a hand card back on deck, then search deck for a basic Energy
func power_ecard1_moonlight(clefable: card_object) -> void:
	var is_opponent = clefable.is_owner_opp(main)
	if is_power_blocked_by_status(clefable):
		await main.show_message("MOONLIGHT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if clefable.power_used_this_turn:
		await main.show_message("MOONLIGHT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	if hand.is_empty():
		await main.show_message("NO CARDS IN HAND!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var card_to_return: card_object = await main.card_ops.choose_card(hand, is_opponent,
			"MOONLIGHT", "Select a card to put back on your deck", "SELECT", true, func(_c): return 0.0)
	if main._should_bail(): return
	if card_to_return == null: return
	clefable.power_used_this_turn = true
	var _fr1: Dictionary = main.card_ops.capture_rect(card_to_return, "hand", is_opponent)
	hand.erase(card_to_return)
	card_to_return.current_location = "deck"
	deck.insert(0, card_to_return)
	await main.card_ops.fly_card(card_to_return, "hand", "deck", is_opponent, -1, _fr1)
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	var basic_energies = deck.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Special" not in c.metadata.get("subtypes",[]))
	if basic_energies.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "MOONLIGHT! NO BASIC ENERGY IN DECK!")
		if main._should_bail(): return
		deck.shuffle()
		main.update_deck_icon(is_opponent)
		return
	var chosen: card_object = await main.card_ops.choose_card(basic_energies, is_opponent,
			"MOONLIGHT", "Select a basic Energy to add to hand", "SELECT", false, Callable(), true)
	if main._should_bail(): return
	if chosen != null:
		deck.erase(chosen)
		chosen.current_location = "hand"
		hand.append(chosen)
		await main.card_ops.fly_card(chosen, "deck", "hand", is_opponent, -1, {})
		var clefable_text: String = main.card_ops.ability_text(clefable)
		await main.card_ops.reveal_searched_cards([chosen], is_opponent, clefable_text)
		if main._should_bail(): return
		main.refresh_hand_display(is_opponent)
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	await main.show_message("MOONLIGHT! ADDED " + (chosen.metadata.get("name","").to_upper() if chosen != null else "NOTHING") + " TO HAND!")
	if main._should_bail(): return

# PLUNGE (Poliwrath ecard1-24): once per turn if Poliwrath on Bench, flip; heads move all Active's Energy to Poliwrath, then switch in
func power_ecard1_plunge(poliwrath: card_object) -> void:
	var is_opponent = poliwrath.is_owner_opp(main)
	if is_power_blocked_by_status(poliwrath):
		await main.show_message("PLUNGE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if poliwrath.power_used_this_turn:
		await main.show_message("PLUNGE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if poliwrath not in bench:
		await main.show_message("PLUNGE REQUIRES POLIWRATH TO BE ON YOUR BENCH!")
		if main._should_bail(): return
		return
	if await main.trainer_effects.switch_blocked(is_opponent):
		return
	poliwrath.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! PLUNGE HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null: return
	for e in active.attached_energies.duplicate():
		var _emr_8887: Dictionary = main.card_ops.capture_rect(e, "attached", false)
		active.attached_energies.erase(e)
		poliwrath.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "attached", _emr_8887)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
	bench.erase(poliwrath)
	bench.append(active)
	active.current_location = "bench"
	poliwrath.current_location = "active"
	if is_opponent:
		main.opponent_active_pokemon = poliwrath
	else:
		main.player_active_pokemon = poliwrath
	await main.animate_retreat(active, poliwrath, [], is_opponent, true)
	if main._should_bail(): return
	main.clear_all_statuses(active, is_opponent)
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	await main.show_message("HEADS! PLUNGE! POLIWRATH SWITCHED IN WITH ALL ENERGY!")
	if main._should_bail(): return

# POISON POLLEN (Vileplume ecard1-31): once per turn, flip; heads Poison the Defending Pokemon
func power_ecard1_poison_pollen(vileplume: card_object) -> void:
	var is_opponent = vileplume.is_owner_opp(main)
	if is_power_blocked_by_status(vileplume):
		await main.show_message("POISON POLLEN IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if vileplume.power_used_this_turn:
		await main.show_message("POISON POLLEN ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defender == null: return
	vileplume.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! POISON POLLEN HAD NO EFFECT!")
		if main._should_bail(): return
		return
	main.card_ops.apply_status(defender, "Poisoned", not is_opponent)
	main.update_status_icons(defender, not is_opponent)
	await main.show_message("HEADS! DEFENDING POKEMON IS POISONED!")
	if main._should_bail(): return

# PSYMIMIC (Alakazam ecard1-1): once per turn, instead of attacking, choose 1 of your opponent's
# Pokémon's attacks (any of their Pokémon — Active or Benched, per card text) and copy it.
func power_ecard1_psymimic(alakazam: card_object) -> void:
	var is_opponent = alakazam.is_owner_opp(main)
	if is_power_blocked_by_status(alakazam):
		await main.show_message("PSYMIMIC IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if alakazam.power_used_this_turn:
		await main.show_message("PSYMIMIC ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != alakazam:
		await main.show_message("PSYMIMIC REQUIRES ALAKAZAM TO BE ACTIVE!")
		if main._should_bail(): return
		return
	if main.turn_number <= 1:
		await main.show_message("YOU CAN'T ATTACK ON THE FIRST TURN!")
		return
	if main.opponent_attacked_this_turn if is_opponent else main.player_attacked_this_turn:
		await main.show_message("ALAKAZAM ALREADY ATTACKED THIS TURN!")
		return
	var lock_reason: String = main.attack_effects.attack_unusable_reason({}, alakazam)
	if lock_reason != "":
		await main.show_message(lock_reason.to_upper())
		return
	var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	if opp_active == null: return
	var opp_pokemon: Array = [opp_active]
	opp_pokemon.append_array(opp_bench)
	var candidate_attacks: Array = []
	var seen_names: Dictionary = {}
	for p in opp_pokemon:
		for atk in main.get_attacks_for_card(p):
			var n = atk.get("name", "")
			# Only offer attacks Alakazam can actually pay for — per card text the copied attack's
			# cost is paid from Alakazam's own energy, so an unaffordable attack is never a real choice.
			if n != "" and not seen_names.has(n) and main.cpu_ai.get_unmet_energy_count(atk, alakazam) == 0 					and main.attack_effects.attack_unusable_reason(atk, alakazam) == "":
				seen_names[n] = true
				candidate_attacks.append(atk)
	if candidate_attacks.is_empty():
		await main.show_message("NO AFFORDABLE ATTACKS TO COPY!")
		if main._should_bail(): return
		return
	var cpu_rank = func(atk: Dictionary) -> float:
		var dmg_range = main.attack_effects.estimate_attack_damage_range(atk, alakazam, opp_active)
		var result = main.calculate_final_damage(dmg_range["max"], alakazam.metadata.get("types", ["Colorless"]), opp_active, alakazam)
		var score = float(result["damage"])
		var parsed = main.attack_effects.parse_card_text_effects(atk.get("text", ""), alakazam.metadata.get("name", ""))
		score += main.cpu_ai.score_parsed_effects(parsed, opp_active)
		return score
	var chosen_attack = await main.attack_effects.choose_attack_from_pool(candidate_attacks, is_opponent, cpu_rank)
	if chosen_attack.is_empty(): return
	alakazam.power_used_this_turn = true
	await main.show_message("PSYMIMIC! COPYING " + chosen_attack.get("name","").to_upper() + "!")
	if main._should_bail(): return
	var ae = main.attack_effects
	ae.begin_attack(chosen_attack, alakazam, opp_active, is_opponent)
	if await ae.run_attack_prechecks(alakazam, opp_active, is_opponent):
		if main._should_bail(): return
		await ae._attack_finish(false, 0, chosen_attack, alakazam.get_effective_types(), is_opponent)
	else:
		if main._should_bail(): return
		var def_now = ae.current_defender if ae.current_defender != null else opp_active
		await ae.execute_copied_attack(chosen_attack, alakazam, def_now, is_opponent, true)
	if main._should_bail(): return
	if is_opponent:
		main.opponent_attacked_this_turn = true
		main.opponent_turn_force_end = true
	else:
		main.player_attacked_this_turn = true

# Value = healing its own Pokémon (more when it is near a KO) + damaging the player's (a KO is worth most, the
# Active a little more).
func _cpu_chaos_move_pair() -> Array:
	var own: Array = main.card_ops.get_all_pokemon_in_play(true)
	var foe: Array = main.card_ops.get_all_pokemon_in_play(false)
	var best: Array = []
	var best_v := 0.0
	var dest_value = func(d: card_object) -> float:
		var v := 6.0 + (4.0 if d == main.player_active_pokemon else 0.0)
		if d.current_hp <= 10:
			v += 100.0 + 20.0 * float(5 - main.player_prize_cards.size())
		return v
	for s in own:
		if s.current_hp >= s.get_max_hp():
			continue
		var heal_v := 10.0 + (20.0 if s.current_hp <= 30 else 0.0)
		for d in foe:
			var v: float = heal_v + dest_value.call(d)
			if v > best_v:
				best_v = v
				best = [s, d]
	# A counter moved between two of the player's Pokémon only when it Knocks one Out.
	for s in foe:
		if s.current_hp >= s.get_max_hp():
			continue
		for d in foe:
			if d == s or d.current_hp > 10:
				continue
			var v2: float = dest_value.call(d) - 10.0
			if v2 > best_v:
				best_v = v2
				best = [s, d]
	return best

# SOOTHING AROMA (Meganium ecard1-18): once per turn, flip; heads remove 1 damage counter from each of your damaged Pokemon
func power_ecard1_soothing_aroma(meganium: card_object) -> void:
	var is_opponent = meganium.is_owner_opp(main)
	if is_power_blocked_by_status(meganium):
		await main.show_message("SOOTHING AROMA IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if meganium.power_used_this_turn:
		await main.show_message("SOOTHING AROMA ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	meganium.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! SOOTHING AROMA HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var all_pokemon: Array = []
	if active != null: all_pokemon.append(active)
	all_pokemon.append_array(bench)
	var healed_any = false
	for p in all_pokemon:
		if p.current_hp < p.get_max_hp():
			p.current_hp = min(p.get_max_hp(), p.current_hp + 10)
			main.display_hp_circles_above_align(p, is_opponent)
			healed_any = true
	main.display_pokemon(is_opponent)
	if healed_any:
		await main.show_message("HEADS! SOOTHING AROMA! ALL DAMAGED POKEMON HEALED 10 HP!")
	else:
		await main.show_message("HEADS! BUT NO POKEMON HAD DAMAGE!")
	if main._should_bail(): return

# TAILWIND (Dragonite ecard1-9): once per turn, if Dragonite is on your Bench, your Active's Retreat Cost becomes 0
func power_ecard1_tailwind(dragonite: card_object) -> void:
	var is_opponent = dragonite.is_owner_opp(main)
	if is_power_blocked_by_status(dragonite):
		await main.show_message("TAILWIND IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if dragonite.power_used_this_turn:
		await main.show_message("TAILWIND ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if dragonite not in bench:
		await main.show_message("TAILWIND REQUIRES DRAGONITE TO BE ON YOUR BENCH!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null: return
	dragonite.power_used_this_turn = true
	active.set_effect("ecard1_tailwind", "end_of_own_turn")
	await main.show_message("TAILWIND! " + active.metadata.get("name","").to_upper() + "'S RETREAT COST IS NOW 0!")
	if main._should_bail(): return

# TERRAFORMING (Machamp ecard1-16): once per turn, look at the top 4 cards of your deck; you may move 1 to the top
# TERRAFORMING (Machamp ecard1-16): once per turn, look at the top 4 cards of your deck and rearrange them as you
# like.
func power_ecard1_terraforming(machamp: card_object) -> void:
	var is_opponent = machamp.is_owner_opp(main)
	if is_power_blocked_by_status(machamp):
		await main.show_message("TERRAFORMING IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if machamp.power_used_this_turn:
		await main.show_message("TERRAFORMING ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if deck.is_empty():
		await main.show_message("DECK IS EMPTY!")
		if main._should_bail(): return
		return
	machamp.power_used_this_turn = true
	# N from the text: ecard1 Machamp 4, ex16 Aggron 5 (it shares this handler and was given 4).
	var tf_n: int = 4
	var tf_m = RegExMatch.new()
	var tf_rx := RegEx.new()
	tf_rx.compile("top (\\d+) cards")
	tf_m = tf_rx.search(main.card_ops.ability_text(machamp).to_lower())
	if tf_m != null:
		tf_n = int(tf_m.get_string(1))
	var count = mini(tf_n, deck.size())
	await main.show_message("TERRAFORMING: LOOKING AT TOP " + str(count) + " CARDS!")
	if main._should_bail(): return
	await main.attack_effects.r3_reorder_top(is_opponent, count, is_opponent, "TERRAFORMING - TOP OF DECK FIRST")
	if main._should_bail(): return

# CPU phase for ECARD1 active powers
func cpu_phase_ecard1_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	var poison_pollen = _find_cpu_pokemon_with_power("Poison Pollen")
	if poison_pollen != null and not poison_pollen.power_used_this_turn and not _cpu_power_locked(poison_pollen):
		await announce_cpu_power(poison_pollen, "Poison Pollen")
		if main._should_bail(): return
		await power_ecard1_poison_pollen(poison_pollen)
		if main._should_bail(): return

	var miraculous_powder = _find_cpu_pokemon_with_power("Miraculous Powder")
	if miraculous_powder != null and not miraculous_powder.power_used_this_turn and not _cpu_power_locked(miraculous_powder):
		if main.opponent_active_pokemon != null and (main.opponent_active_pokemon.special_condition != "" or main.opponent_active_pokemon.is_poisoned):
			await announce_cpu_power(miraculous_powder, "Miraculous Powder")
			if main._should_bail(): return
			await power_ecard1_miraculous_powder(miraculous_powder)
			if main._should_bail(): return

	var soothing_aroma = _find_cpu_pokemon_with_power("Soothing Aroma")
	if soothing_aroma != null and not soothing_aroma.power_used_this_turn and not _cpu_power_locked(soothing_aroma):
		var any_opp_damaged = false
		var all_opp_p: Array = []
		if main.opponent_active_pokemon != null: all_opp_p.append(main.opponent_active_pokemon)
		all_opp_p.append_array(main.opponent_bench)
		for p in all_opp_p:
			if p.current_hp < p.get_max_hp(): any_opp_damaged = true
		if any_opp_damaged:
			await announce_cpu_power(soothing_aroma, "Soothing Aroma")
			if main._should_bail(): return
			await power_ecard1_soothing_aroma(soothing_aroma)
			if main._should_bail(): return

	var jet_stream = _find_cpu_pokemon_with_power("Jet Stream")
	if jet_stream != null and jet_stream == main.opponent_active_pokemon and not jet_stream.power_used_this_turn and not _cpu_power_locked(jet_stream):
		if main.player_active_pokemon != null and main.player_active_pokemon.attached_energies.size() > 0 and _cpu_jet_stream_worth(jet_stream):
			await announce_cpu_power(jet_stream, "Jet Stream")
			if main._should_bail(): return
			await power_ecard1_jet_stream(jet_stream)
			if main._should_bail(): return

	var harvest_bounty = _find_cpu_pokemon_with_power("Harvest Bounty")
	if harvest_bounty != null and not harvest_bounty.power_used_this_turn and not _cpu_power_locked(harvest_bounty):
		var has_basic_energy_in_hand = main.opponent_hand.any(func(c): return c.metadata.get("supertype","") == "Energy")
		if has_basic_energy_in_hand and main.opponent_energy_attached_to != null and main.opponent_energy_attached_to == main.opponent_active_pokemon:
			await announce_cpu_power(harvest_bounty, "Harvest Bounty")
			if main._should_bail(): return
			await power_ecard1_harvest_bounty(harvest_bounty)
			if main._should_bail(): return

	var energy_connect = _find_cpu_pokemon_with_power("Energy Connect")
	if energy_connect != null and not _cpu_power_locked(energy_connect) and not _cpu_energy_connect_plan(true).is_empty():
		await announce_cpu_power(energy_connect, "Energy Connect")
		if main._should_bail(): return
		await power_ecard1_energy_connect(energy_connect)
		if main._should_bail(): return

	var tailwind = _find_cpu_bench_pokemon_with_power("Tailwind")
	if tailwind != null and not tailwind.power_used_this_turn and not _cpu_power_locked(tailwind):
		if main.opponent_active_pokemon != null and main.get_retreat_cost(main.opponent_active_pokemon) > 0:
			await announce_cpu_power(tailwind, "Tailwind")
			if main._should_bail(): return
			await power_ecard1_tailwind(tailwind)
			if main._should_bail(): return

	var chaos_move = _find_cpu_pokemon_with_power("Chaos Move")
	if chaos_move != null and not chaos_move.power_used_this_turn and not _cpu_power_locked(chaos_move):
		if main.player_prize_cards.size() <= 3 and not _cpu_chaos_move_pair().is_empty():
			await announce_cpu_power(chaos_move, "Chaos Move")
			if main._should_bail(): return
			await power_ecard1_chaos_move(chaos_move)
			if main._should_bail(): return

	var beating_wings = _find_cpu_pokemon_with_power("Beating Wings")
	if beating_wings != null and beating_wings == main.opponent_active_pokemon and not beating_wings.power_used_this_turn and not _cpu_power_locked(beating_wings):
		# Only worth it to reclaim a bench Pokemon that's badly damaged and not pulling its weight
		var worst_ratio = 1.0
		for bp in main.opponent_bench:
			var ratio = float(bp.current_hp) / float(max(1, bp.get_max_hp()))
			if ratio < worst_ratio:
				worst_ratio = ratio
		if worst_ratio < 0.35:
			await announce_cpu_power(beating_wings, "Beating Wings")
			if main._should_bail(): return
			await power_ecard1_beating_wings(beating_wings)
			if main._should_bail(): return

	var burning_energy = _find_cpu_pokemon_with_power("Burning Energy")
	if burning_energy != null and not burning_energy.power_used_this_turn and not _cpu_power_locked(burning_energy):
		# Only useful if the CPU's Active has a Fire-cost attack it currently can't pay for
		var needs_fire = false
		if main.opponent_active_pokemon != null:
			for atk in main.opponent_active_pokemon.metadata.get("attacks", []):
				if "Fire" in atk.get("cost", []) and main.cpu_ai.get_unmet_energy_count(atk, main.opponent_active_pokemon) > 0:
					needs_fire = true
					break
		if needs_fire:
			await announce_cpu_power(burning_energy, "Burning Energy")
			if main._should_bail(): return
			await power_ecard1_burning_energy(burning_energy)
			if main._should_bail(): return

	var heat_up = _find_cpu_pokemon_with_power("Heat Up")
	if heat_up != null and not heat_up.power_used_this_turn and not _cpu_power_locked(heat_up):
		var own_total = 0
		var all_own: Array = []
		if main.opponent_active_pokemon != null: all_own.append(main.opponent_active_pokemon)
		all_own.append_array(main.opponent_bench)
		for p in all_own: own_total += p.attached_energies.size()
		var opp_total = 0
		var all_opp: Array = []
		if main.player_active_pokemon != null: all_opp.append(main.player_active_pokemon)
		all_opp.append_array(main.player_bench)
		for p in all_opp: opp_total += p.attached_energies.size()
		# Matches the power's own no-op condition — don't waste the once-per-turn use on a fizzle
		if opp_total > own_total and main.opponent_bench.size() > 0:
			await announce_cpu_power(heat_up, "Heat Up")
			if main._should_bail(): return
			await power_ecard1_heat_up(heat_up)
			if main._should_bail(): return

	var major_tsunami = _find_cpu_pokemon_with_power("Major Tsunami")
	if major_tsunami != null and major_tsunami == main.opponent_active_pokemon and not major_tsunami.power_used_this_turn and not _cpu_power_locked(major_tsunami):
		# Use it defensively: disrupt the opponent's setup while retreating a badly-hurt Feraligatr
		var hp_ratio = float(major_tsunami.current_hp) / float(max(1, major_tsunami.get_max_hp()))
		if hp_ratio < 0.5 and main.opponent_bench.size() > 0:
			await announce_cpu_power(major_tsunami, "Major Tsunami")
			if main._should_bail(): return
			await power_ecard1_major_tsunami(major_tsunami)
			if main._should_bail(): return

	var moonlight = _find_cpu_pokemon_with_power("Moonlight")
	if moonlight != null and not moonlight.power_used_this_turn and not _cpu_power_locked(moonlight):
		var has_basic_energy_in_deck = main.opponent_deck.any(func(c): return c.metadata.get("supertype","") == "Energy" and "Special" not in c.metadata.get("subtypes",[]))
		# Don't sacrifice the CPU's only card in hand, and don't bother if there's nothing to fetch
		if main.opponent_hand.size() >= 2 and has_basic_energy_in_deck:
			await announce_cpu_power(moonlight, "Moonlight")
			if main._should_bail(): return
			await power_ecard1_moonlight(moonlight)
			if main._should_bail(): return

	var plunge = _find_cpu_bench_pokemon_with_power("Plunge")
	if plunge != null and not plunge.power_used_this_turn and not _cpu_power_locked(plunge):
		var current_active = main.opponent_active_pokemon
		if current_active != null and current_active.attached_energies.size() > 0:
			var hp_ratio = float(current_active.current_hp) / float(max(1, current_active.get_max_hp()))
			# Preserve the Active's energy investment onto Poliwrath before the Active gets KO'd
			if hp_ratio < 0.4:
				await announce_cpu_power(plunge, "Plunge")
				if main._should_bail(): return
				await power_ecard1_plunge(plunge)
				if main._should_bail(): return

	var psymimic = _find_cpu_pokemon_with_power("Psymimic")
	if psymimic != null and psymimic == main.opponent_active_pokemon and not psymimic.power_used_this_turn and not _cpu_power_locked(psymimic) 			and main.cpu_ai.cpu_final_power_check and main.turn_number > 1 and not main.opponent_attacked_this_turn 			and main.attack_effects.attack_unusable_reason({}, psymimic) == "":
		var opp_target = main.player_active_pokemon
		if opp_target != null:
			# Compare Alakazam's own best attack against the best attack it could copy; only use
			# Psymimic if copying is clearly better than attacking normally this turn.
			var own_best_score = 0.0
			for atk in psymimic.metadata.get("attacks", []):
				if main.cpu_ai.get_unmet_energy_count(atk, psymimic) == 0:
					var dmg_range = main.attack_effects.estimate_attack_damage_range(atk, psymimic, opp_target)
					var result = main.calculate_final_damage(dmg_range["max"], psymimic.metadata.get("types", ["Colorless"]), opp_target, psymimic)
					own_best_score = max(own_best_score, float(result["damage"]))
			var pool: Array = []
			var seen: Dictionary = {}
			var opp_field: Array = [opp_target]
			opp_field.append_array(main.player_bench)
			for p in opp_field:
				for atk in main.get_attacks_for_card(p):
					var n = atk.get("name", "")
					if n != "" and not seen.has(n) and main.cpu_ai.get_unmet_energy_count(atk, psymimic) == 0:
						seen[n] = true
						pool.append(atk)
			var best_copy_score = 0.0
			for atk in pool:
				var dmg_range2 = main.attack_effects.estimate_attack_damage_range(atk, psymimic, opp_target)
				var result2 = main.calculate_final_damage(dmg_range2["max"], psymimic.metadata.get("types", ["Colorless"]), opp_target, psymimic)
				best_copy_score = max(best_copy_score, float(result2["damage"]))
			if best_copy_score > own_best_score * 1.3:
				await announce_cpu_power(psymimic, "Psymimic")
				if main._should_bail(): return
				await power_ecard1_psymimic(psymimic)
				if main._should_bail(): return

	var terraforming = _find_cpu_pokemon_with_power("Terraforming")
	if terraforming != null and not terraforming.power_used_this_turn and not _cpu_power_locked(terraforming):
		await announce_cpu_power(terraforming, "Terraforming")
		if main._should_bail(): return
		await power_ecard1_terraforming(terraforming)
		if main._should_bail(): return

######################################################################################################################################################
################################################## DAMAGE-MODIFIER HOOK EXEMPLARS (Phase 3) ##########################################################
######################################################################################################################################################

# Flat unconditional damage-reduction Poké-Bodies (Exoskeleton/Rock Body/Vase Body/etc.), after
# W/R.
const _FLAT_REDUCTION_BODY_NAMES := ["Exoskeleton", "Rock Body", "Vase Body", "Solid Shell"]
func _hook_ecard1_reduction_bodies(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if ex8_space_center_ignores_body(defender):
		return damage
	for ability in defender.metadata.get("abilities", []):
		var ab_name = ability.get("name", "")
		if ab_name in _FLAT_REDUCTION_BODY_NAMES:
			# EX15 Cloyster δ also has a "Solid Shell" Body but it PREVENTS bench damage (not a flat
			# reduction) — its text has no "reduced by", so skip it here (handled in apply_bench_damage).
			if "reduced by" not in ability.get("text","").to_lower():
				continue
			var amount = main.attack_effects.extract_number_before(ability.get("text","").to_lower(), "(after applying")
			if amount <= 0: amount = 20
			var r = min(damage, amount)
			modifiers.append(ab_name.to_upper() + " -" + str(r))
			return damage - r
	return damage

# THICK SHELL (Kabuto, ecard3): -10 damage after W/R, but ONLY from Evolved Pokemon attackers
func _hook_ecard3_thick_shell(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if not defender.has_ability("Thick Shell"):
		return damage
	if main.is_basic_pokemon(attacker):
		return damage
	var r = min(damage, 10)
	modifiers.append("THICK SHELL -" + str(r))
	return damage - r

# EX3 Buffer Piece (ex3-83, Pokemon Tool): -20 damage after W/R while attached to the defender.
func _hook_ex3_buffer_piece(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	for ac in defender.attached_cards:
		if ac.uid.to_lower() in ["ex3-83", "ex15-72"]:   # ex15-72 = reprinted Buffer Piece
			var r = min(damage, 20)
			modifiers.append("BUFFER PIECE -" + str(r))
			return damage - r
	return damage

# EX3 Sand Guard (Flygon ex3-15, Poke-Body): flip a coin; heads reduces the damage by 20 (after W/R).
func _hook_ex3_sand_guard(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if not defender.has_ability("Sand Guard"):
		return damage
	if randi() % 2 == 0:
		modifiers.append("SAND GUARD FLIP: TAILS")
		return damage
	var r = min(damage, 20)
	modifiers.append("SAND GUARD FLIP: HEADS -" + str(r))
	return damage - r

# EX3 Energy Guard (Shelgon ex3-41, Poke-Body): -10 after W/R while any basic Energy is attached.
func _hook_ex3_energy_guard(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if not defender.has_ability("Energy Guard"):
		return damage
	var has_basic = false
	for e in defender.attached_energies:
		if "Basic" in e.metadata.get("subtypes", []):
			has_basic = true
			break
	if not has_basic:
		return damage
	var r = min(damage, 10)
	modifiers.append("ENERGY GUARD -" + str(r))
	return damage - r

# Strength Charm (ecard1-150 / ex4-74): +10 to attacker's damage once; flags itself for end-of-turn discard.
func _hook_ecard1_strength_charm(damage: int, attacker: card_object, _defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or attacker == null:
		return damage
	for ac in attacker.attached_cards:
		if ac.uid.to_lower() in ["ecard1-150", "ex4-74", "ex8-92", "ex15-81"]:
			if (ac.uid.to_lower() in ["ex8-92", "ex15-81"]) != _pre_wr_pass:
				return damage
			modifiers.append("STRENGTH CHARM +10")
			attacker.set_effect("ecard1_strength_charm_triggered", "end_of_own_turn")
			return damage + 10
	return damage

# ECARD2 Poké-Bodies: Dense Body (Slowbro, -20 vs Basic non-Baby attackers), Energy Barrier
# (Mr.
func _hook_ecard2_reduction_bodies(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if is_power_blocked(defender):
		return damage
	for ability in defender.metadata.get("abilities", []):
		var ab_name = ability.get("name", "")
		if ab_name == "Dense Body":
			if attacker != null:
				var atk_subtypes = attacker.metadata.get("subtypes", [])
				if "Basic" in atk_subtypes and "Baby" not in atk_subtypes:
					var r = min(damage, 20)
					modifiers.append("DENSE BODY -" + str(r))
					return damage - r
		elif ab_name == "Energy Barrier":
			var basic_count = 0
			for e in defender.attached_energies:
				if e.metadata.get("supertype","") == "Energy" and "Special" not in e.metadata.get("subtypes",[]):
					basic_count += 1
			var r2 = min(damage, min(20, basic_count * 10))
			if r2 > 0:
				modifiers.append("ENERGY BARRIER -" + str(r2))
				return damage - r2
	return damage

######################################################################################################################################################
######################################################### ECARD2 (AQUAPOLIS) POWERS/BODIES ###########################################################
######################################################################################################################################################

func _register_ecard2_powers() -> void:
	_power_dispatch["Bubble Turn"]        = func(p): await power_ecard2_bubble_turn(p)
	_power_dispatch["Flower Supplement"]  = func(p): await power_ecard2_flower_supplement(p)
	_power_dispatch["Happy Healing"]      = func(p): await power_ecard2_happy_healing(p)
	_power_dispatch["Super Dynamo"]       = func(p): await power_ecard2_super_dynamo(p)
	_power_dispatch["Energy Return"]      = func(p): await power_ecard2_energy_return(p)
	_power_dispatch["Sleep Pendulum"]     = func(p): await power_ecard2_sleep_pendulum(p)
	_power_dispatch["Water Cyclone"]      = func(p): await power_ecard2_water_cyclone(p)
	_power_dispatch["Ion Coating"]        = func(p): await power_ecard2_ion_coating(p)
	_power_dispatch["Magnetic Flow"]      = func(p): await power_ecard2_magnetic_flow(p)
	_power_dispatch["Earth Rage"]         = func(p): await power_ecard2_earth_rage(p)
	_power_dispatch["Backup"]             = func(p): await power_ecard2_backup(p)
	_power_dispatch["Strange Tentacles"]  = func(p): await power_ecard2_strange_tentacles(p)
	_power_dispatch["Miracle Shift"]      = func(p): await power_ecard2_miracle_shift(p)
	_power_dispatch["Dark Moon"]          = func(p): await power_ecard2_dark_moon(p)
	_power_dispatch["Fragrance Trap"]     = func(p):
		if p.uid.begins_with("gym1-"): await power_fragrance_trap(p)
		else: await power_ecard2_fragrance_trap(p)
	_power_dispatch["Scavenger Hunt"]     = func(p): await power_ecard2_scavenger_hunt(p)
	_power_dispatch["Apricorn Forest"]    = func(p): await main.trainer_effects.apricorn_forest_activate(false)
	_power_dispatch["Undersea Ruins"]     = func(p): await main.trainer_effects.undersea_ruins_activate(false)
	_power_dispatch["Power Plant"]        = func(p): await main.trainer_effects.power_plant_activate(false)
	_power_dispatch["Ancient Ruins"]      = func(p): await main.trainer_effects.ancient_ruins_activate(false)
	_power_dispatch["Mystery Zone"]       = func(p): await main.trainer_effects.mystery_zone_activate(false)
	_power_dispatch["Underground Lake"]   = func(p): await main.trainer_effects.underground_lake_activate(false)
	_power_dispatch["Holon Ruins"]        = func(p): await main.trainer_effects.holon_ruins_offer_draw(false)
	_power_dispatch["Power Tree"]         = func(p): await main.trainer_effects.ex12_power_tree_offer(false)
	_power_dispatch["Strange Cave"]       = func(p): await main.trainer_effects.ex12_strange_cave_offer(false)
	# Extreme Speed/Heavyweight/Lightweight/Conductive Body/Gluey Slime (retreat cost),
	# Pure Body/Poison Resistance/Anti-Lightning (attach/status blocks), Dense Body/Energy Barrier
	# (damage reduction), Fluff (on-damage), Suction Cups (on-retreat), Enervating Pollen
	# (resistance), and Crystal Type are all Poké-Bodies — handled passively via hooks, not dispatch.

# BUBBLE TURN (Azumarill): once per turn, if on Bench, flip; heads return self + attachments to hand
func power_ecard2_bubble_turn(azumarill: card_object) -> void:
	var is_opponent = azumarill.is_owner_opp(main)
	if is_power_blocked_by_status(azumarill):
		await main.show_message("BUBBLE TURN IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if azumarill.power_used_this_turn:
		await main.show_message("BUBBLE TURN ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if azumarill not in bench:
		await main.show_message("BUBBLE TURN REQUIRES AZUMARILL TO BE ON YOUR BENCH!")
		if main._should_bail(): return
		return
	azumarill.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! BUBBLE TURN HAD NO EFFECT!")
		if main._should_bail(): return
		return
	# The hand-rolled version left the Marill underneath behind — it vanished from the game (autotester: "Marill in no zone")
	# — and never reset Azumarill's damage.
	await main.attack_effects.gym1_return_pokemon_to_hand(azumarill, is_opponent)
	main.refresh_hand_display(is_opponent)
	await main.show_message("HEADS! AZUMARILL AND ITS CARDS RETURNED TO HAND!")
	if main._should_bail(): return

# FLOWER SUPPLEMENT (Bellossom): once per turn, flip; heads attach 1 basic Energy from hand to a Benched Pokemon
func power_ecard2_flower_supplement(bellossom: card_object) -> void:
	var is_opponent = bellossom.is_owner_opp(main)
	if is_power_blocked_by_status(bellossom):
		await main.show_message("FLOWER SUPPLEMENT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if bellossom.power_used_this_turn:
		await main.show_message("FLOWER SUPPLEMENT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.is_empty():
		await main.show_message("NO BENCHED POKEMON!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var basics = hand.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c))
	if basics.is_empty():
		await main.show_message("NO BASIC ENERGY IN HAND!")
		if main._should_bail(): return
		return
	bellossom.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! FLOWER SUPPLEMENT HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var energy: card_object = basics[0]
	var target: card_object = bench[0]
	if is_opponent:
		target = main.cpu_ai.cpu_pick_benefit_recipient(bench, "energy")
		if target == null: target = bench[0]
		var fs_e = main.attack_effects._r3_cpu_needed_energy(basics, target)
		energy = fs_e if fs_e != null else basics[0]
	if not is_opponent:
		if basics.size() > 1:
			energy = await main.card_ops.prompt_select_card(basics, "FLOWER SUPPLEMENT", "Select a basic Energy to attach", "SELECT", false)
			if main._should_bail(): return
			if energy == null: return
		if bench.size() > 1:
			target = await main.card_ops.prompt_select_card(bench, "FLOWER SUPPLEMENT", "Select a Benched Pokemon to attach it to", "ATTACH", false)
			if main._should_bail(): return
			if target == null: return
	var _atr_9514: Dictionary = main.card_ops.capture_rect_any(energy)
	hand.erase(energy)
	energy.current_location = "bench"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "hand", _atr_9514)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.refresh_hand_display(is_opponent)
	main.display_pokemon(is_opponent)
	await main.show_message("HEADS! " + energy.metadata.get("name","").to_upper() + " ATTACHED TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# HAPPY HEALING (Blissey): once per turn, choose a Benched Pokemon, flip; heads heal it by Blissey's own Energy count
func power_ecard2_happy_healing(blissey: card_object) -> void:
	var is_opponent = blissey.is_owner_opp(main)
	if is_power_blocked_by_status(blissey):
		await main.show_message("HAPPY HEALING IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if blissey.power_used_this_turn:
		await main.show_message("HAPPY HEALING ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.is_empty():
		await main.show_message("NO BENCHED POKEMON!")
		if main._should_bail(): return
		return
	var target: card_object = main.cpu_ai.cpu_pick_benefit_recipient(bench, "heal")
	if target == null: target = bench[0]
	if not is_opponent and bench.size() > 1:
		target = await main.card_ops.prompt_select_card(bench, "HAPPY HEALING", "Select a Benched Pokemon to heal", "SELECT", false)
		if main._should_bail(): return
		if target == null: return
	blissey.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! HAPPY HEALING HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var heal = main.attack_effects.r4_energy_amount(blissey) * 10
	if heal > 0:
		await main.card_ops.heal_pokemon(target, heal, is_opponent)
		if main._should_bail(): return
	await main.show_message("HEADS! HEALED " + str(heal) + " HP FROM " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# SUPER DYNAMO (Electrode): once per turn if Active, flip; heads attach a Lightning Energy from discard to any own Pokemon
func power_ecard2_super_dynamo(electrode: card_object) -> void:
	var is_opponent = electrode.is_owner_opp(main)
	if is_power_blocked_by_status(electrode):
		await main.show_message("SUPER DYNAMO IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if electrode.power_used_this_turn:
		await main.show_message("SUPER DYNAMO ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != electrode:
		await main.show_message("SUPER DYNAMO REQUIRES ELECTRODE TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var lightning_e = discard.filter(func(c): return main.is_typed_energy_card(c, "Lightning"))
	if lightning_e.is_empty():
		await main.show_message("NO LIGHTNING ENERGY IN DISCARD PILE!")
		if main._should_bail(): return
		return
	electrode.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! SUPER DYNAMO HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var all_own = build_field_pokemon_array_ecard2(is_opponent)
	var energy: card_object = lightning_e[0]
	var target: card_object = electrode
	if is_opponent:
		var sd_t = main.cpu_ai.cpu_pick_benefit_recipient(all_own, "energy", energy)
		if sd_t != null: target = sd_t
	if not is_opponent:
		if lightning_e.size() > 1:
			energy = await main.card_ops.prompt_select_card(lightning_e, "SUPER DYNAMO", "Select a Lightning Energy to attach", "SELECT", false, true)
			if main._should_bail(): return
			if energy == null: return
		target = await main.card_ops.prompt_select_card(all_own, "SUPER DYNAMO", "Select a Pokemon to attach it to", "ATTACH", false)
		if main._should_bail(): return
		if target == null: return
	discard.erase(energy)
	energy.current_location = "active" if target.current_location == "active" else "bench"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.update_discard_pile_display(is_opponent)
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	await main.show_message("HEADS! " + energy.metadata.get("name","").to_upper() + " ATTACHED TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# ENERGY RETURN (Espeon): repeatable, return an Energy attached to any own Pokemon to hand
func power_ecard2_energy_return(espeon: card_object) -> void:
	var is_opponent = espeon.is_owner_opp(main)
	if is_power_blocked_by_status(espeon):
		await main.show_message("ENERGY RETURN IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var keep_going = true
	while keep_going:
		var all_own = build_field_pokemon_array_ecard2(is_opponent)
		var sources = all_own.filter(func(p): return p.attached_energies.size() > 0)
		if sources.is_empty():
			if not is_opponent:
				await main.show_message("NO ENERGY TO RETURN!")
				if main._should_bail(): return
			break
		var source: card_object = null
		var er_pick: Dictionary = _cpu_energy_return_pick() if is_opponent else {}
		if is_opponent:
			if er_pick.is_empty(): break
			source = er_pick["source"]
		else:
			source = await main.card_ops.prompt_select_card(sources, "ENERGY RETURN", "Select a Pokemon to return Energy from (cancel to stop)", "SELECT", true)
			if main._should_bail(): return
		if source == null: break
		var energy: card_object = null
		if is_opponent:
			energy = er_pick["energy"]
		else:
			energy = await main.card_ops.prompt_select_card(source.attached_energies, "ENERGY RETURN", "Select the Energy to return", "SELECT", true)
			if main._should_bail(): return
		if energy == null: break
		var _fr1: Dictionary = main.card_ops.capture_rect(energy, "attached", is_opponent)
		source.attached_energies.erase(energy)
		energy.current_location = "hand"
		hand.append(energy)
		await main.card_ops.fly_card(energy, "attached", "hand", is_opponent, -1, _fr1)
		main.refresh_hand_display(is_opponent)
		main.display_pokemon(is_opponent)
		main.display_active_pokemon_energies(is_opponent)
		await main.show_message("ENERGY RETURN! " + energy.metadata.get("name","").to_upper() + " RETURNED TO HAND!")
		if main._should_bail(): return
		if is_opponent:
			keep_going = false

# SLEEP PENDULUM (Hypno): once per turn, if Active, make the Defending Pokemon Asleep (no flip)
func power_ecard2_sleep_pendulum(hypno: card_object) -> void:
	var is_opponent = hypno.is_owner_opp(main)
	if is_power_blocked_by_status(hypno):
		await main.show_message("SLEEP PENDULUM IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if hypno.power_used_this_turn:
		await main.show_message("SLEEP PENDULUM ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != hypno:
		await main.show_message("SLEEP PENDULUM REQUIRES HYPNO TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defender == null: return
	hypno.power_used_this_turn = true
	main.card_ops.apply_status(defender, "Asleep", not is_opponent)
	main.update_status_icons(defender, not is_opponent)
	await main.show_message("SLEEP PENDULUM! DEFENDING POKEMON IS NOW ASLEEP!")
	if main._should_bail(): return

# WATER CYCLONE (Kingdra): repeatable, move a Water Energy from Active to a Benched Pokemon
func power_ecard2_water_cyclone(kingdra: card_object) -> void:
	var is_opponent = kingdra.is_owner_opp(main)
	if is_power_blocked_by_status(kingdra):
		await main.show_message("WATER CYCLONE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if active == null or bench.is_empty(): return
	var keep_going = true
	while keep_going:
		var water_e = active.attached_energies.filter(func(e): return "Water" in main.get_energy_provided_by_card(e))
		if water_e.is_empty():
			if not is_opponent:
				await main.show_message("NO WATER ENERGY ON YOUR ACTIVE!")
				if main._should_bail(): return
			break
		var energy: card_object = null
		var target: card_object = null
		if is_opponent:
			energy = water_e[0]
			target = main.cpu_ai.cpu_pick_benefit_recipient(bench, "energy", energy)
		else:
			energy = await main.card_ops.prompt_select_card(water_e, "WATER CYCLONE", "Select a Water Energy to move (cancel to stop)", "SELECT", true)
			if main._should_bail(): return
			if energy == null: break
			target = await main.card_ops.prompt_select_card(bench, "WATER CYCLONE", "Select a Benched Pokemon to move it to", "MOVE", true)
			if main._should_bail(): return
			if target == null: break
		var _emr_9744: Dictionary = main.card_ops.capture_rect(energy, "attached", false)
		active.attached_energies.erase(energy)
		target.attached_energies.append(energy)
		await main.card_ops.fly_attach(energy, "attached", _emr_9744)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(is_opponent)
		main.display_pokemon(is_opponent)
		await main.show_message("WATER CYCLONE! ENERGY MOVED TO " + target.metadata.get("name","").to_upper() + "!")
		if main._should_bail(): return
		if is_opponent:
			keep_going = false

# ION COATING (Lanturn): once per turn, all Lightning Energy attached to your Active becomes Water for the rest of the turn
func power_ecard2_ion_coating(lanturn: card_object) -> void:
	var is_opponent = lanturn.is_owner_opp(main)
	if is_power_blocked_by_status(lanturn):
		await main.show_message("ION COATING IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if lanturn.power_used_this_turn:
		await main.show_message("ION COATING ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null: return
	lanturn.power_used_this_turn = true
	active.set_effect("ecard2_ion_coating", "end_of_own_turn")
	await main.show_message("ION COATING! ALL LIGHTNING ENERGY ON YOUR ACTIVE COUNTS AS WATER THIS TURN!")
	if main._should_bail(): return

# MAGNETIC FLOW (Magneton): once per turn if Active, flip; heads swap 1 energy card between 2 chosen opponent Pokemon
func power_ecard2_magnetic_flow(magneton: card_object) -> void:
	var is_opponent = magneton.is_owner_opp(main)
	if is_power_blocked_by_status(magneton):
		await main.show_message("MAGNETIC FLOW IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if magneton.power_used_this_turn:
		await main.show_message("MAGNETIC FLOW ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != magneton:
		await main.show_message("MAGNETIC FLOW REQUIRES MAGNETON TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	var opp_field: Array = []
	if opp_active != null: opp_field.append(opp_active)
	opp_field.append_array(opp_bench)
	var with_energy = opp_field.filter(func(p): return p.attached_energies.size() > 0)
	if with_energy.size() < 2:
		await main.show_message("OPPONENT NEEDS 2 POKEMON WITH ENERGY!")
		if main._should_bail(): return
		return
	magneton.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! MAGNETIC FLOW HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var pokemon_a: card_object = with_energy[0]
	var pokemon_b: card_object = with_energy[1]
	var mf_plan: Dictionary = _cpu_magnetic_flow_plan() if is_opponent else {}
	if is_opponent:
		if mf_plan.is_empty():
			return
		pokemon_a = mf_plan["a"]
		pokemon_b = mf_plan["b"]
	if not is_opponent:
		# MULTI-SELECT: both Pokemon on one screen
		var mfl_picks: Array = await main.card_ops.prompt_select_cards(with_energy, 2, 2, "MAGNETIC FLOW", "Choose the 2 Pokemon to swap an Energy between", "SELECT")
		if main._should_bail(): return
		if mfl_picks.size() < 2: return
		pokemon_a = mfl_picks[0]
		pokemon_b = mfl_picks[1]
	var energy_a: card_object = null
	var energy_b: card_object = null
	if is_opponent:
		energy_a = mf_plan["ea"]
		energy_b = mf_plan["eb"]
	else:
		energy_a = await main.attack_effects.r3_pick_defender_energy(pokemon_a, is_opponent, "MAGNETIC FLOW: ENERGY ON " + pokemon_a.metadata.get("name","").to_upper())
		if main._should_bail(): return
		energy_b = await main.attack_effects.r3_pick_defender_energy(pokemon_b, is_opponent, "MAGNETIC FLOW: ENERGY ON " + pokemon_b.metadata.get("name","").to_upper())
		if main._should_bail(): return
	if energy_a == null: energy_a = pokemon_a.attached_energies[0]
	if energy_b == null: energy_b = pokemon_b.attached_energies[0]
	var _emr_9825: Dictionary = main.card_ops.capture_rect(energy_a, "attached", false)
	pokemon_a.attached_energies.erase(energy_a)
	var _emr_9824: Dictionary = main.card_ops.capture_rect(energy_b, "attached", false)
	pokemon_b.attached_energies.erase(energy_b)
	pokemon_a.attached_energies.append(energy_b)
	await main.card_ops.fly_attach(energy_b, "attached", _emr_9824)
	if main._should_bail(): return
	pokemon_b.attached_energies.append(energy_a)
	await main.card_ops.fly_attach(energy_a, "attached", _emr_9825)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(not is_opponent)
	main.display_active_pokemon_energies(not is_opponent)
	await main.show_message("HEADS! ENERGY SWAPPED BETWEEN " + pokemon_a.metadata.get("name","").to_upper() + " AND " + pokemon_b.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

func _cpu_magnetic_flow_plan() -> Dictionary:
	var field: Array = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return p.attached_energies.size() > 0)
	if field.size() < 2:
		return {}
	var best := {}
	var best_v := 0.0
	for i in range(field.size()):
		for j in range(i + 1, field.size()):
			var a: card_object = field[i]
			var b: card_object = field[j]
			var wa := 2.0 if a == main.player_active_pokemon else 1.0
			var wb := 2.0 if b == main.player_active_pokemon else 1.0
			var a0 := _r4_min_unmet(a)
			var b0 := _r4_min_unmet(b)
			for ea in a.attached_energies.duplicate():
				for eb in b.attached_energies.duplicate():
					a.attached_energies.erase(ea)
					b.attached_energies.erase(eb)
					a.attached_energies.append(eb)
					b.attached_energies.append(ea)
					var v := float(mini(_r4_min_unmet(a), 9) - mini(a0, 9)) * wa + float(mini(_r4_min_unmet(b), 9) - mini(b0, 9)) * wb
					a.attached_energies.erase(eb)
					b.attached_energies.erase(ea)
					a.attached_energies.append(ea)
					b.attached_energies.append(eb)
					if v > best_v:
						best_v = v
						best = {"a": a, "b": b, "ea": ea, "eb": eb}
	return best

# EARTH RAGE (Nidoking): once per turn if Active, flip; heads put a damage counter on EACH opponent Benched Pokemon
func power_ecard2_earth_rage(nidoking: card_object) -> void:
	var is_opponent = nidoking.is_owner_opp(main)
	if is_power_blocked_by_status(nidoking):
		await main.show_message("EARTH RAGE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if nidoking.power_used_this_turn:
		await main.show_message("EARTH RAGE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != nidoking:
		await main.show_message("EARTH RAGE REQUIRES NIDOKING TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	if opp_bench.is_empty():
		await main.show_message("OPPONENT HAS NO BENCHED POKEMON!")
		if main._should_bail(): return
		return
	nidoking.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! EARTH RAGE HAD NO EFFECT!")
		if main._should_bail(): return
		return
	for bp in opp_bench:
		await main.card_ops.apply_bench_damage(bp, 10, not is_opponent, false)
	await main.show_message("HEADS! A DAMAGE COUNTER WAS PUT ON EACH OF OPPONENT'S BENCHED POKEMON!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# BACKUP (Porygon2): once per turn, draw until the hand holds the card's number.
func backup_hand_target(porygon2: card_object) -> int:
	for ab in porygon2.metadata.get("abilities", []):
		if ab is Dictionary and String(ab.get("name", "")) == "Backup":
			var rx := RegEx.new()
			rx.compile("until you have (\\d+)")
			var m := rx.search(String(ab.get("text", "")).to_lower())
			if m != null:
				return int(m.get_string(1))
	return 3

func power_ecard2_backup(porygon2: card_object) -> void:
	var is_opponent = porygon2.is_owner_opp(main)
	if is_power_blocked_by_status(porygon2):
		await main.show_message("BACKUP IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if porygon2.power_used_this_turn:
		await main.show_message("BACKUP ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var target := backup_hand_target(porygon2)
	if hand.size() >= target:
		await main.show_message("YOU ALREADY HAVE " + str(target) + " OR MORE CARDS IN HAND!")
		if main._should_bail(): return
		return
	porygon2.power_used_this_turn = true
	var to_draw = target - hand.size()
	if to_draw > 0:
		await main.card_ops.draw_n(is_opponent, to_draw)
		if main._should_bail(): return
	await main.show_message("BACKUP! DREW UP TO " + str(target) + " CARDS IN HAND!")
	if main._should_bail(): return

## The CPU used it every time it could (103 of 103 chances) with nothing to gain.
func _cpu_strange_tentacles_worth(own_active, defender) -> bool:
	if own_active == null or defender == null or defender.attached_energies.size() >= own_active.attached_energies.size():
		return false
	var pool: Array = main.player_discard_pile.filter(func(c): return c.metadata.get("supertype", "") == "Energy")
	if pool.is_empty():
		return false
	var e = pool[0]
	var ai = main.cpu_ai
	var dmg_before: int = ai._cpu_best_damage(own_active, own_active.attached_energies, defender)
	var threat_before: int = ai._cpu_threat_damage(defender, own_active)
	defender.attached_energies.append(e)
	var dmg_after: int = ai._cpu_best_damage(own_active, own_active.attached_energies, defender)
	var threat_after: int = ai._cpu_threat_damage(defender, own_active)
	defender.attached_energies.erase(e)
	if dmg_after <= dmg_before:
		return false
	if dmg_after >= defender.current_hp and dmg_before < defender.current_hp:
		return true
	return threat_after <= threat_before

## Switching frees a Defending Pokemon from its Special Condition, so that one stays put unless the swap sets up a
## Knock Out.
func _cpu_fragrance_trap_worth() -> bool:
	var ai = main.cpu_ai
	var gain: float = ai.cpu_gust_gain(main.opponent_active_pokemon, ai.cpu_best_damage_vs_any())
	var cur = main.player_active_pokemon
	if cur != null and (cur.special_condition != "" or cur.is_poisoned or cur.is_burned) and gain < 500.0:
		return false
	return gain > 0.0   # CPU_AI.GUST_MIN_GAIN

# STRANGE TENTACLES (Tentacruel): once per turn, if Defending has less Energy than your Active,
# may take an Energy from opponent's discard and attach it to the Defending Pokemon
func power_ecard2_strange_tentacles(tentacruel: card_object) -> void:
	var is_opponent = tentacruel.is_owner_opp(main)
	if is_power_blocked_by_status(tentacruel):
		await main.show_message("STRANGE TENTACLES IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if tentacruel.power_used_this_turn:
		await main.show_message("STRANGE TENTACLES ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if own_active == null or defender == null: return
	if defender.attached_energies.size() >= own_active.attached_energies.size():
		await main.show_message("DEFENDING POKEMON DOESN'T HAVE LESS ENERGY THAN YOUR ACTIVE!")
		if main._should_bail(): return
		return
	var opp_discard = main.player_discard_pile if is_opponent else main.opponent_discard_pile
	var candidates = opp_discard.filter(func(c): return c.metadata.get("supertype","") == "Energy")
	if candidates.is_empty():
		await main.show_message("NO ENERGY IN OPPONENT'S DISCARD PILE!")
		if main._should_bail(): return
		return
	var chosen: card_object = candidates[0]
	if not is_opponent and candidates.size() > 1:
		chosen = await main.card_ops.prompt_select_card(candidates, "STRANGE TENTACLES", "Select an Energy to attach to the Defending Pokemon (optional)", "ATTACH", true)
		if main._should_bail(): return
		if chosen == null: return
	tentacruel.power_used_this_turn = true
	opp_discard.erase(chosen)
	chosen.current_location = "active"
	defender.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(not is_opponent)
	main.display_active_pokemon_energies(not is_opponent)
	main.update_discard_pile_display(not is_opponent)
	await main.show_message("STRANGE TENTACLES! " + chosen.metadata.get("name","").to_upper() + " ATTACHED TO THE DEFENDING POKEMON!")
	if main._should_bail(): return

# MIRACLE SHIFT (Togetic): once per turn, discard a basic Energy from own Pokemon, then attach a
# basic Energy from discard to that same Pokemon
func power_ecard2_miracle_shift(togetic: card_object) -> void:
	var is_opponent = togetic.is_owner_opp(main)
	if is_power_blocked_by_status(togetic):
		await main.show_message("MIRACLE SHIFT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if togetic.power_used_this_turn:
		await main.show_message("MIRACLE SHIFT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var all_own = build_field_pokemon_array_ecard2(is_opponent)
	var sources = all_own.filter(func(p): return p.attached_energies.filter(func(e): return main.attack_effects.gym1_is_basic_energy(e)).size() > 0)
	if sources.is_empty():
		await main.show_message("NO BASIC ENERGY TO DISCARD!")
		if main._should_bail(): return
		return
	var ms_plan: Dictionary = _cpu_miracle_shift_plan() if is_opponent else {}
	if is_opponent and ms_plan.is_empty():
		return
	var target: card_object = ms_plan["target"] if is_opponent else sources[0]
	if not is_opponent and sources.size() > 1:
		target = await main.card_ops.prompt_select_card(sources, "MIRACLE SHIFT", "Select a Pokemon to shift Energy on", "SELECT", false)
		if main._should_bail(): return
		if target == null: return
	var basics = target.attached_energies.filter(func(e): return main.attack_effects.gym1_is_basic_energy(e))
	var to_discard: card_object = basics[0]
	if is_opponent:
		to_discard = ms_plan["out"]
	elif basics.size() > 1:
		to_discard = await main.card_ops.prompt_select_card(basics, "MIRACLE SHIFT", "Select the Energy to discard", "DISCARD", false)
		if main._should_bail(): return
		if to_discard == null: return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	togetic.power_used_this_turn = true
	main.card_ops.discard_energy_from_pokemon(to_discard, is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	var discard_basics_before = discard.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c))
	if discard_basics_before.is_empty():
		await main.show_message("NO BASIC ENERGY IN DISCARD TO ATTACH!")
		if main._should_bail(): return
		return
	var new_energy: card_object = discard_basics_before[0]
	if is_opponent and ms_plan["in"] in discard_basics_before:
		new_energy = ms_plan["in"]
	if not is_opponent and discard_basics_before.size() > 1:
		new_energy = await main.card_ops.prompt_select_card(discard_basics_before, "MIRACLE SHIFT", "Select a basic Energy to attach", "ATTACH", false, true)
		if main._should_bail(): return
		if new_energy == null: return
	discard.erase(new_energy)
	new_energy.current_location = target.current_location
	target.attached_energies.append(new_energy)
	await main.card_ops.fly_attach(new_energy, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("MIRACLE SHIFT! " + new_energy.metadata.get("name","").to_upper() + " ATTACHED TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

func _cpu_miracle_shift_plan() -> Dictionary:
	var pile: Array = main.opponent_discard_pile.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c))
	var best := {}
	var best_v := 0.0
	for p in build_field_pokemon_array_ecard2(true):
		var before := _r4_min_unmet(p)
		if before <= 0 or before >= 99:
			continue
		for e in p.attached_energies.filter(func(x): return main.attack_effects.gym1_is_basic_energy(x)):
			var cands: Array = pile.duplicate()
			cands.append(e)
			var seen := {}
			for d in cands:
				var nm: String = d.metadata.get("name", "")
				if seen.has(nm) or nm == e.metadata.get("name", ""):
					continue
				seen[nm] = true
				p.attached_energies.erase(e)
				p.attached_energies.append(d)
				var after := _r4_min_unmet(p)
				p.attached_energies.erase(d)
				p.attached_energies.append(e)
				if after >= before:
					continue
				var v := float(before - after) * 50.0 + (30.0 if p == main.opponent_active_pokemon else 0.0)
				if v > best_v:
					best_v = v
					best = {"target": p, "out": e, "in": d}
	return best

func _cpu_energy_return_pick() -> Dictionary:
	var src: card_object = null
	var worst := 0.3
	for p in build_field_pokemon_array_ecard2(true):
		if p.attached_energies.is_empty():
			continue
		var r := float(p.current_hp) / float(maxi(1, p.get_max_hp()))
		if r < worst:
			worst = r
			src = p
	if src == null:
		return {}
	var best: card_object = src.attached_energies[0]
	var best_v := -INF
	for e in src.attached_energies:
		var v: float = main.cpu_ai.cpu_energy_need_value(e)
		if v > best_v:
			best_v = v
			best = e
	return {"source": src, "energy": best}

# DARK MOON (Umbreon): while Active with Darkness Energy attached, once per turn, look at
# opponent's hand and shuffle up to (Darkness Energy count) cards into their deck; they draw that many
func power_ecard2_dark_moon(umbreon: card_object) -> void:
	var is_opponent = umbreon.is_owner_opp(main)
	if is_power_blocked_by_status(umbreon):
		await main.show_message("DARK MOON IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if umbreon.power_used_this_turn:
		await main.show_message("DARK MOON ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active != umbreon:
		await main.show_message("DARK MOON REQUIRES UMBREON TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var darkness_count = 0
	for e in umbreon.attached_energies:
		if "Darkness" in main.get_energy_provided_by_card(e): darkness_count += 1
	if darkness_count <= 0:
		await main.show_message("DARK MOON REQUIRES A DARKNESS ENERGY ATTACHED!")
		if main._should_bail(): return
		return
	var opp_hand = main.player_hand if is_opponent else main.opponent_hand
	var opp_deck = main.player_deck if is_opponent else main.opponent_deck
	if opp_hand.is_empty():
		await main.show_message("OPPONENT HAS NO CARDS IN HAND!")
		if main._should_bail(): return
		return
	umbreon.power_used_this_turn = true
	var want = min(darkness_count, opp_hand.size())
	var chosen: Array = []
	if is_opponent:
		var dm_sorted: Array = opp_hand.duplicate()
		dm_sorted.sort_custom(func(x, y): return main.cpu_ai.cpu_rank_keep_value(x) > main.cpu_ai.cpu_rank_keep_value(y))
		for i in range(want): chosen.append(dm_sorted[i])
	else:
		chosen = await main.card_ops.prompt_select_cards(opp_hand.duplicate(), 0, want, "DARK MOON",
			"Choose up to " + str(want) + " cards from your opponent's hand to shuffle into their deck", "SELECT")
		if main._should_bail(): return
	var dm_jobs: Array = main.card_ops.lift_cards(chosen, "hand", not is_opponent)
	for c in chosen:
		opp_hand.erase(c)
		c.current_location = "deck"
		opp_deck.append(c)
	opp_deck.shuffle()
	main.refresh_hand_display(not is_opponent)
	await main.card_ops.fly_lifted(dm_jobs, "deck", not is_opponent)
	if main._should_bail(): return
	main.update_deck_icon(not is_opponent)
	if chosen.size() > 0:
		await main.card_ops.draw_n(not is_opponent, chosen.size())
		if main._should_bail(): return
	await main.show_message("DARK MOON! SHUFFLED " + str(chosen.size()) + " CARD(S) FROM OPPONENT'S HAND!")
	if main._should_bail(): return

# FRAGRANCE TRAP (Victreebel): once per turn, flip; heads choose opponent Benched Pokemon, switch it with the Defending Pokemon
func power_ecard2_fragrance_trap(victreebel: card_object) -> void:
	var is_opponent = victreebel.is_owner_opp(main)
	if is_power_blocked_by_status(victreebel):
		await main.show_message("FRAGRANCE TRAP IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if victreebel.power_used_this_turn:
		await main.show_message("FRAGRANCE TRAP ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if opp_bench.is_empty() or opp_active == null:
		await main.show_message("OPPONENT HAS NO BENCHED POKEMON!")
		if main._should_bail(): return
		return
	if await main.trainer_effects.switch_blocked(not is_opponent):
		return
	victreebel.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! FRAGRANCE TRAP HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var chosen: card_object = opp_bench[0]
	if is_opponent:
		var ft_pick = main.cpu_ai.cpu_pick_gust_target(opp_bench, main.cpu_ai.cpu_best_damage_vs_any(), main.opponent_active_pokemon)
		if ft_pick != null:
			chosen = ft_pick
	if not is_opponent and opp_bench.size() > 1:
		chosen = await main.card_ops.prompt_select_card(opp_bench, "FRAGRANCE TRAP", "Choose an opponent Benched Pokemon to switch in", "SWITCH", false)
		if main._should_bail(): return
		if chosen == null: return
	opp_bench.erase(chosen)
	opp_bench.append(opp_active)
	opp_active.current_location = "bench"
	chosen.current_location = "active"
	if is_opponent:
		main.player_active_pokemon = chosen
	else:
		main.opponent_active_pokemon = chosen
	await main.animate_retreat(opp_active, chosen, [], not is_opponent, true)
	if main._should_bail(): return
	main.clear_all_statuses(opp_active, not is_opponent)
	main.display_pokemon(not is_opponent)
	main.display_active_pokemon_energies(not is_opponent)
	await main.show_message("HEADS! " + chosen.metadata.get("name","").to_upper() + " SWITCHED IN!")
	if main._should_bail(): return

# SCAVENGER HUNT (Furret): once per turn, put 2 hand cards into deck, then search deck for an Energy card to hand
func power_ecard2_scavenger_hunt(furret: card_object) -> void:
	var is_opponent = furret.is_owner_opp(main)
	if is_power_blocked_by_status(furret):
		await main.show_message("SCAVENGER HUNT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if furret.power_used_this_turn:
		await main.show_message("SCAVENGER HUNT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	if hand.size() < 2:
		await main.show_message("NOT ENOUGH CARDS IN HAND!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var to_deck: Array = []
	if is_opponent:
		to_deck = cpu_get_discard_priority_ecard2(hand, 2)
	else:
		await main.trainer_effects.player_select_cards_to_discard(hand, 2, "SCAVENGER HUNT", "Select 2 cards to put into your deck")
		if main._should_bail(): return
		to_deck = main.trainer_discard_selected.duplicate()
		main.trainer_discard_selected.clear()
	furret.power_used_this_turn = true
	for c in to_deck:
		var _fr1: Dictionary = main.card_ops.capture_rect(c, "hand", is_opponent)
		hand.erase(c)
		c.current_location = "deck"
		deck.append(c)
		await main.card_ops.fly_card(c, "hand", "deck", is_opponent, -1, _fr1)
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	var energies = deck.filter(func(c): return c.metadata.get("supertype","") == "Energy")
	if energies.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "SCAVENGER HUNT! NO ENERGY CARDS IN DECK!")
		if main._should_bail(): return
		return
	var chosen: card_object = energies[0]
	if is_opponent:
		var sh_best := -INF
		for e in energies:
			var v: float = main.cpu_ai.cpu_energy_need_value(e)
			if v > sh_best:
				sh_best = v
				chosen = e
	if not is_opponent and energies.size() > 1:
		chosen = await main.card_ops.prompt_select_card(energies, "SCAVENGER HUNT", "Select an Energy card to add to hand", "SELECT", false, true)
		if main._should_bail(): return
		if chosen == null: return
	deck.erase(chosen)
	chosen.current_location = "hand"
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "hand", is_opponent, -1, {})
	var furret_text: String = main.card_ops.ability_text(furret)
	await main.card_ops.reveal_searched_cards([chosen], is_opponent, furret_text)
	if main._should_bail(): return
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("SCAVENGER HUNT! ADDED " + chosen.metadata.get("name","").to_upper() + " TO HAND!")
	if main._should_bail(): return

func _cpu_scavenger_hunt_worth() -> bool:
	var best_deck := -INF
	for c in main.opponent_deck:
		if c.metadata.get("supertype","") == "Energy":
			best_deck = maxf(best_deck, main.cpu_ai.cpu_energy_need_value(c))
	if best_deck < 16.0:   # 10 = baseline (nothing unpaid needs it)
		return false
	var best_hand := -INF
	var junk := 0
	for c in main.opponent_hand:
		if c.metadata.get("supertype","") == "Energy":
			best_hand = maxf(best_hand, main.cpu_ai.cpu_energy_need_value(c))
			if main.cpu_ai.cpu_energy_need_value(c) <= 12.0:
				junk += 1
		elif main.cpu_ai.cpu_rank_keep_value(c) < 40.0:
			junk += 1
	return best_hand < best_deck and junk >= 2

# ── Small shared helpers for ecard2 ──────────────────────────────────────────────

# Same shape as build_field_pokemon_array (Trainer_Effects.gd) — local copy avoids a cross-script
# call for a trivial array build used repeatedly above.
func build_field_pokemon_array_ecard2(is_opponent: bool) -> Array:
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var result: Array = []
	if active != null: result.append(active)
	result.append_array(bench)
	return result

# Simple CPU discard-priority fallback for Scavenger Hunt (lowest-value-first), mirroring the
# general spirit of Trainer_Effects.cpu_get_discard_priority without depending on its internals.
func cpu_get_discard_priority_ecard2(hand: Array, count: int) -> Array:
	var pool = hand.duplicate()
	var keep = func(c: card_object) -> float:
		var v: float = main.cpu_ai.cpu_rank_keep_value(c)
		return v
	pool.sort_custom(func(a, b): return keep.call(a) < keep.call(b))
	var result: Array = []
	for i in range(min(count, pool.size())):
		result.append(pool[i])
	return result

# ── Passive Poké-Body helpers ─────────────────────────────────────────────────────

# ANTI-LIGHTNING (Zapdos): can't attach Lightning Energy from hand to Zapdos.
func check_anti_lightning_block(energy_card: card_object, target_pokemon: card_object) -> bool:
	if target_pokemon == null: return false
	if is_power_blocked(target_pokemon): return false
	if not target_pokemon.has_ability("Anti-Lightning"): return false
	var energy_name = energy_card.metadata.get("name", "")
	var provided = main.special_energy_effects.get_energy_types_provided(energy_name)
	if provided.is_empty():
		provided = energy_card.metadata.get("types", [])
	return "Lightning" in provided

# ECARD3 Water Immunity (Articuno) / Fire Immunity (Moltres): can't attach that type of Energy
# from hand.
const _TYPE_IMMUNITY_BODY_NAMES := {"Water Immunity": "Water", "Fire Immunity": "Fire"}
func check_ecard3_type_immunity_block(energy_card: card_object, target_pokemon: card_object) -> bool:
	if target_pokemon == null: return false
	if is_power_blocked(target_pokemon): return false
	var guarded_type = ""
	for ab_name in _TYPE_IMMUNITY_BODY_NAMES:
		if target_pokemon.has_ability(ab_name):
			guarded_type = _TYPE_IMMUNITY_BODY_NAMES[ab_name]
			break
	if guarded_type == "": return false
	var energy_name = energy_card.metadata.get("name", "")
	var provided = main.special_energy_effects.get_energy_types_provided(energy_name)
	if provided.is_empty():
		provided = energy_card.metadata.get("types", [])
	return guarded_type in provided

# SUCTION CUPS (Octillery): while Active, when the Defending Pokemon retreats, discard all its Energy
# cards as it goes to the Bench.
func check_suction_cups(retreating_pokemon: card_object, retreating_is_opponent: bool) -> void:
	if retreating_pokemon == null: return
	var opposing_active = main.player_active_pokemon if retreating_is_opponent else main.opponent_active_pokemon
	if opposing_active == null: return
	if not opposing_active.has_ability("Suction Cups"): return
	if is_power_blocked(opposing_active): return
	if retreating_pokemon.attached_energies.is_empty(): return
	var discard = main.opponent_discard_pile if retreating_is_opponent else main.player_discard_pile
	for e in retreating_pokemon.attached_energies.duplicate():
		var _fr1: Dictionary = main.card_ops.capture_rect(e, "attached", retreating_is_opponent)
		retreating_pokemon.attached_energies.erase(e)
		e.current_location = "discard"
		discard.append(e)
		main.card_ops.fly_card(e, "attached", "discard", retreating_is_opponent, -1, _fr1)
	main.display_active_pokemon_energies(retreating_is_opponent)
	main.update_discard_pile_display(retreating_is_opponent)

# FLUFF (Jumpluff ecard2-H13): during the opponent's turn, if Jumpluff would be damaged or affected
# by an opponent's attack and it ALREADY has a damage counter, flip; heads prevents ALL effects of
# that attack, damage included.
func ecard2_fluff_precheck(defender: card_object, is_def_opp: bool, serial: int) -> void:
	if defender == null or not defender.has_ability("Fluff"): return
	if is_power_blocked(defender) or ex8_space_center_ignores_body(defender): return
	if defender.current_hp >= defender.get_max_hp(): return   # needs a damage counter already
	var coin = await main.flip_coin(false, is_def_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("FLUFF: TAILS!")
		return
	defender.set_effect("ecard2_fluff_heads", "end_of_opponent_turn", serial)
	await main.show_message("FLUFF! HEADS - " + defender.metadata.get("name", "").to_upper() + " IS PROTECTED FROM THIS ATTACK!")

func _hook_ecard2_fluff(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or not defender.has_effect("ecard2_fluff_heads"):
		return damage
	if int(defender.get_effect_data("ecard2_fluff_heads")) != main.attack_effects.attack_serial:
		return damage
	modifiers.append("FLUFF (PREVENTED)")
	return 0

# ENERVATING POLLEN (Gloom): true if any Gloom is in play (either side) with its Body active
func is_enervating_pollen_active() -> bool:
	var all_field: Array = []
	if main.player_active_pokemon != null: all_field.append(main.player_active_pokemon)
	all_field.append_array(main.player_bench)
	if main.opponent_active_pokemon != null: all_field.append(main.opponent_active_pokemon)
	all_field.append_array(main.opponent_bench)
	for p in all_field:
		if p.has_ability("Enervating Pollen") and not is_power_blocked(p):
			return true
	return false

# CPU phase for ECARD2 active powers
func cpu_phase_ecard2_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	var bubble_turn = _find_cpu_bench_pokemon_with_power("Bubble Turn")
	if bubble_turn != null and not bubble_turn.power_used_this_turn and not _cpu_power_locked(bubble_turn):
		# Only worth retreating to hand if it's significantly damaged (protect the investment)
		if bubble_turn.current_hp < bubble_turn.get_max_hp() * 0.4:
			await announce_cpu_power(bubble_turn, "Bubble Turn")
			if main._should_bail(): return
			await power_ecard2_bubble_turn(bubble_turn)
			if main._should_bail(): return

	var flower_supplement = _find_cpu_pokemon_with_power("Flower Supplement")
	if flower_supplement != null and not flower_supplement.power_used_this_turn and not _cpu_power_locked(flower_supplement):
		if main.opponent_bench.size() > 0 and main.opponent_hand.any(func(c): return main.attack_effects.gym1_is_basic_energy(c)):
			await announce_cpu_power(flower_supplement, "Flower Supplement")
			if main._should_bail(): return
			await power_ecard2_flower_supplement(flower_supplement)
			if main._should_bail(): return

	var happy_healing = _find_cpu_pokemon_with_power("Happy Healing")
	if happy_healing != null and not happy_healing.power_used_this_turn and not _cpu_power_locked(happy_healing):
		var damaged_bench = main.opponent_bench.filter(func(p): return p.current_hp < p.get_max_hp())
		if damaged_bench.size() > 0 and happy_healing.attached_energies.size() > 0:
			await announce_cpu_power(happy_healing, "Happy Healing")
			if main._should_bail(): return
			await power_ecard2_happy_healing(happy_healing)
			if main._should_bail(): return

	var super_dynamo = _find_cpu_pokemon_with_power("Super Dynamo")
	if super_dynamo != null and super_dynamo == main.opponent_active_pokemon and not super_dynamo.power_used_this_turn and not _cpu_power_locked(super_dynamo) \
			and main.opponent_discard_pile.any(func(c): return main.is_typed_energy_card(c, "Lightning")):
		await announce_cpu_power(super_dynamo, "Super Dynamo")
		if main._should_bail(): return
		await power_ecard2_super_dynamo(super_dynamo)
		if main._should_bail(): return

	var energy_return = _find_cpu_pokemon_with_power("Energy Return")
	if energy_return != null and not _cpu_power_locked(energy_return):
		# Only pull energy back if it's from a heavily-damaged Pokemon worth abandoning
		if not _cpu_energy_return_pick().is_empty():
			await announce_cpu_power(energy_return, "Energy Return")
			if main._should_bail(): return
			await power_ecard2_energy_return(energy_return)
			if main._should_bail(): return

	var sleep_pendulum = _find_cpu_pokemon_with_power("Sleep Pendulum")
	if sleep_pendulum != null and sleep_pendulum == main.opponent_active_pokemon and not sleep_pendulum.power_used_this_turn and not _cpu_power_locked(sleep_pendulum):
		if main.player_active_pokemon != null and main.player_active_pokemon.special_condition == "":
			await announce_cpu_power(sleep_pendulum, "Sleep Pendulum")
			if main._should_bail(): return
			await power_ecard2_sleep_pendulum(sleep_pendulum)
			if main._should_bail(): return

	var water_cyclone = _find_cpu_pokemon_with_power("Water Cyclone")
	if water_cyclone != null and water_cyclone == main.opponent_active_pokemon and not _cpu_power_locked(water_cyclone):
		if water_cyclone.current_hp < water_cyclone.get_max_hp() * 0.3 and main.opponent_bench.size() > 0:
			await announce_cpu_power(water_cyclone, "Water Cyclone")
			if main._should_bail(): return
			await power_ecard2_water_cyclone(water_cyclone)
			if main._should_bail(): return

	var ion_coating = _find_cpu_pokemon_with_power("Ion Coating")
	if ion_coating != null and main.opponent_active_pokemon != null and not ion_coating.power_used_this_turn and not _cpu_power_locked(ion_coating):
		var ic_act = main.opponent_active_pokemon
		var needs_water = false
		if not ic_act.has_effect("ecard2_ion_coating"):
			var ic_before := _r4_min_unmet(ic_act)
			ic_act.set_effect("ecard2_ion_coating", "end_of_own_turn")
			var ic_after := _r4_min_unmet(ic_act)
			ic_act.clear_effect("ecard2_ion_coating")
			needs_water = ic_after < ic_before
		if needs_water:
			await announce_cpu_power(ion_coating, "Ion Coating")
			if main._should_bail(): return
			await power_ecard2_ion_coating(ion_coating)
			if main._should_bail(): return

	var magnetic_flow = _find_cpu_pokemon_with_power("Magnetic Flow")
	if magnetic_flow != null and magnetic_flow == main.opponent_active_pokemon and not magnetic_flow.power_used_this_turn and not _cpu_power_locked(magnetic_flow):
		if not _cpu_magnetic_flow_plan().is_empty():
			await announce_cpu_power(magnetic_flow, "Magnetic Flow")
			if main._should_bail(): return
			await power_ecard2_magnetic_flow(magnetic_flow)
			if main._should_bail(): return

	var earth_rage = _find_cpu_pokemon_with_power("Earth Rage")
	if earth_rage != null and earth_rage == main.opponent_active_pokemon and not earth_rage.power_used_this_turn and not _cpu_power_locked(earth_rage):
		if main.player_bench.size() > 0:
			await announce_cpu_power(earth_rage, "Earth Rage")
			if main._should_bail(): return
			await power_ecard2_earth_rage(earth_rage)
			if main._should_bail(): return

	var backup = _find_cpu_pokemon_with_power("Backup")
	if backup != null and not backup.power_used_this_turn and not _cpu_power_locked(backup):
		# the card's own target (3 or 6); "may draw", so never draw into a deck-out.
		var bk_draw: int = backup_hand_target(backup) - main.opponent_hand.size()
		if bk_draw > 0 and main.opponent_deck.size() > bk_draw:
			await announce_cpu_power(backup, "Backup")
			if main._should_bail(): return
			await power_ecard2_backup(backup)
			if main._should_bail(): return

	var strange_tentacles = _find_cpu_pokemon_with_power("Strange Tentacles")
	if strange_tentacles != null and not strange_tentacles.power_used_this_turn and not _cpu_power_locked(strange_tentacles) 			and _cpu_strange_tentacles_worth(main.opponent_active_pokemon, main.player_active_pokemon):
		await announce_cpu_power(strange_tentacles, "Strange Tentacles")
		if main._should_bail(): return
		await power_ecard2_strange_tentacles(strange_tentacles)
		if main._should_bail(): return

	var miracle_shift = _find_cpu_pokemon_with_power("Miracle Shift")
	if miracle_shift != null and not miracle_shift.power_used_this_turn and not _cpu_power_locked(miracle_shift):
		if not _cpu_miracle_shift_plan().is_empty():
			await announce_cpu_power(miracle_shift, "Miracle Shift")
			if main._should_bail(): return
			await power_ecard2_miracle_shift(miracle_shift)
			if main._should_bail(): return

	var dark_moon = _find_cpu_pokemon_with_power("Dark Moon")
	if dark_moon != null and dark_moon == main.opponent_active_pokemon and not dark_moon.power_used_this_turn and not _cpu_power_locked(dark_moon):
		var dm_top := -INF
		for c in main.player_hand:
			dm_top = maxf(dm_top, main.cpu_ai.cpu_rank_keep_value(c))
		if main.player_hand.size() > 0 and dm_top >= 60.0:
			await announce_cpu_power(dark_moon, "Dark Moon")
			if main._should_bail(): return
			await power_ecard2_dark_moon(dark_moon)
			if main._should_bail(): return

	var fragrance_trap = _find_cpu_pokemon_with_power("Fragrance Trap")
	if fragrance_trap != null and not fragrance_trap.uid.begins_with("gym1-") and not fragrance_trap.power_used_this_turn and not _cpu_power_locked(fragrance_trap):
		if main.player_bench.size() > 0 and _cpu_fragrance_trap_worth():
			await announce_cpu_power(fragrance_trap, "Fragrance Trap")
			if main._should_bail(): return
			await power_ecard2_fragrance_trap(fragrance_trap)
			if main._should_bail(): return

	var scavenger_hunt = _find_cpu_pokemon_with_power("Scavenger Hunt")
	if scavenger_hunt != null and not scavenger_hunt.power_used_this_turn and not _cpu_power_locked(scavenger_hunt):
		if main.opponent_hand.size() >= 2 and _cpu_scavenger_hunt_worth():
			await announce_cpu_power(scavenger_hunt, "Scavenger Hunt")
			if main._should_bail(): return
			await power_ecard2_scavenger_hunt(scavenger_hunt)
			if main._should_bail(): return

# CRYSTAL TYPE (ecard2 Kingdra/Lugia/Nidoking, ecard3 Celebi/Charizard/Crobat/Golem/Ho-oh/Kabutops):
# whenever a matching-type basic Energy is attached from hand, the holder's type (color) becomes that
# Energy's type until the end of the holder's own turn. Eligible types are per-card (from each card's
# own printed ability text) — kept as a lookup here since they don't follow a derivable pattern.
const CRYSTAL_TYPE_ELIGIBLE := {
	"Kingdra": ["Water", "Lightning", "Psychic"],
	"Lugia": ["Fire", "Water", "Psychic"],
	"Nidoking": ["Grass", "Lightning", "Fire"],
	"Celebi": ["Grass", "Water", "Psychic"],
	"Charizard": ["Fire", "Lightning", "Fighting"],
	"Crobat": ["Grass", "Fire", "Psychic"],
	"Golem": ["Grass", "Fire", "Fighting"],
	"Ho-oh": ["Fire", "Water", "Lightning"],
	"Kabutops": ["Water", "Lightning", "Fighting"],
}

func check_crystal_type_attach(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null: return
	if is_power_blocked(target_pokemon): return
	if not target_pokemon.has_ability("Crystal Type"): return
	var pname = target_pokemon.metadata.get("name", "")
	if not CRYSTAL_TYPE_ELIGIBLE.has(pname): return
	if not main.attack_effects.gym1_is_basic_energy(energy_card): return
	var energy_type = main.get_energy_provided_by_card(energy_card)
	var eligible = CRYSTAL_TYPE_ELIGIBLE[pname]
	var matched = ""
	for t in energy_type:
		if t in eligible:
			matched = t
			break
	if matched == "": return
	target_pokemon.set_effect("crystal_type_active", "end_of_own_turn", matched)

######################################################################################################################################################
######################################################### ECARD3 (SKYRIDGE) POWERS/BODIES #############################################################
######################################################################################################################################################

func _register_ecard3_powers() -> void:
	_power_dispatch["Ancient Wind"]     = func(p): await power_ecard3_ancient_wind(p)
	_power_dispatch["Energy Jump"]      = func(p): await power_ecard3_energy_jump(p)
	_power_dispatch["Carry Off"]        = func(p): await power_ecard3_carry_off(p)
	_power_dispatch["Evolution Helper"] = func(p): await power_ecard3_evolution_helper(p)
	_power_dispatch["Strange Spiral"]   = func(p): await power_ecard3_strange_spiral(p)
	_power_dispatch["Good Neighbor"]    = func(p): await power_ecard3_good_neighbor(p)
	_power_dispatch["Investigate"]      = func(p): await power_ecard3_investigate(p)
	_power_dispatch["Reconstruction"]   = func(p): await power_ecard3_reconstruction(p)
	_power_dispatch["Lolling About"]    = func(p): await power_ecard3_lolling_about(p)
	# Water Immunity/Fire Immunity (energy-attach blocks), Self-healing (on-attach cure),
	# Primal Aura/Primal Stare (evolution blocks), Immunity (status-application block),
	# Rare Metal/Prismatic Body (CPU energy-pool heuristics), Dark Gaze (bench power block),
	# Synchronicity (no-op — TM attach was never type-restricted for non-Cube TMs), Thick Shell/
	# Exoskeleton/Vase Body (damage-modifier hooks), Mirror Coat (apply_status hook), Psychoflow/
	# Slippery Skin (retreat cost hooks), Pure Body (already generic via own-type matching), and
	# Crystal Type (Celebi already covered by the existing CRYSTAL_TYPE_ELIGIBLE table) are all
	# Poké-Bodies — handled passively via hooks, not dispatch.

# ANCIENT WIND (Aerodactyl): once per turn, if Active, may ignore all Poké-Bodies until end of turn
func power_ecard3_ancient_wind(aerodactyl: card_object) -> void:
	var is_opponent = aerodactyl.is_owner_opp(main)
	if is_power_blocked(aerodactyl, false):
		await main.show_message("ANCIENT WIND IS BLOCKED!")
		if main._should_bail(): return
		return
	if aerodactyl.power_used_this_turn:
		await main.show_message("ANCIENT WIND ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if aerodactyl != active:
		await main.show_message("AERODACTYL MUST BE YOUR ACTIVE POKEMON!")
		if main._should_bail(): return
		return
	aerodactyl.power_used_this_turn = true
	aerodactyl.set_effect("ecard3_ancient_wind_ignore_bodies", "end_of_own_turn")
	await main.show_message("ANCIENT WIND! ALL POKE-BODIES ARE IGNORED UNTIL THE END OF YOUR TURN!")
	if main._should_bail(): return

# ENERGY JUMP (Alakazam): once per turn, move an Energy card from 1 of your Pokemon to another
func power_ecard3_energy_jump(alakazam: card_object) -> void:
	var is_opponent = alakazam.is_owner_opp(main)
	if is_power_blocked(alakazam, false):
		await main.show_message("ENERGY JUMP IS BLOCKED!")
		if main._should_bail(): return
		return
	if alakazam.power_used_this_turn:
		await main.show_message("ENERGY JUMP ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var all_own: Array = []
	if active != null: all_own.append(active)
	all_own.append_array(bench)
	var sources = all_own.filter(func(p): return p.attached_energies.size() > 0)
	if sources.is_empty():
		await main.show_message("NO ENERGY TO MOVE!")
		if main._should_bail(): return
		return
	var source: card_object = sources[0]
	if is_opponent:
		for s in sources:
			if main.cpu_ai.cpu_rank_benefit_recipient(s, "energy") < main.cpu_ai.cpu_rank_benefit_recipient(source, "energy"):
				source = s
	var energy: card_object = source.attached_energies[0]
	if not is_opponent:
		source = await main.card_ops.prompt_select_card(sources, "ENERGY JUMP", "Select a Pokemon to move Energy from", "SELECT", false)
		if main._should_bail(): return
		if source == null: return
		energy = await main.card_ops.prompt_select_card(source.attached_energies, "ENERGY JUMP", "Select the Energy card to move", "SELECT", false)
		if main._should_bail(): return
		if energy == null: return
	var targets = all_own.filter(func(p): return p != source)
	if targets.is_empty(): return
	var target: card_object = main.cpu_ai.cpu_pick_benefit_recipient(targets, "energy", energy) if is_opponent else targets[0]
	if target == null: target = targets[0]
	if not is_opponent and targets.size() > 1:
		target = await main.card_ops.prompt_select_card(targets, "ENERGY JUMP", "Select a Pokemon to move the Energy to", "ATTACH", false)
		if main._should_bail(): return
		if target == null: return
	alakazam.power_used_this_turn = true
	var _emr_10602: Dictionary = main.card_ops.capture_rect(energy, "attached", false)
	source.attached_energies.erase(energy)
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "attached", _emr_10602)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	await main.show_message("ENERGY JUMP! MOVED TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# CARRY OFF (Crobat): once per turn, flip; heads look at opponent's hand, choose a Baby/Basic/
# Evolution card there, shuffle it into their deck
func power_ecard3_carry_off(crobat: card_object) -> void:
	var is_opponent = crobat.is_owner_opp(main)
	if is_power_blocked(crobat, false):
		await main.show_message("CARRY OFF IS BLOCKED!")
		if main._should_bail(): return
		return
	if crobat.power_used_this_turn:
		await main.show_message("CARRY OFF ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	crobat.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("CARRY OFF! TAILS — NO EFFECT!")
		if main._should_bail(): return
		return
	var opp_hand = main.player_hand if is_opponent else main.opponent_hand
	await main.attack_effects._reveal_opp_hand(is_opponent, "CARRY OFF")
	if main._should_bail(): return
	var candidates = opp_hand.filter(func(c): return c.metadata.get("supertype","") == "Pokémon")
	if candidates.is_empty():
		await main.show_message("HEADS! BUT NO POKEMON CARDS IN OPPONENT'S HAND!")
		if main._should_bail(): return
		return
	var chosen: card_object = candidates[0]
	if is_opponent:
		var in_play_names: Array = main.card_ops.get_all_pokemon_in_play(false).map(func(p): return p.metadata.get("name", ""))
		var co_best := -INF
		for c in candidates:
			var st: Array = c.metadata.get("subtypes", [])
			var v := 40.0
			if "Baby" in st: v = 20.0
			elif "Stage 2" in st or "Stage 1" in st:
				v = 60.0 + (10.0 if "Stage 2" in st else 0.0)
				if c.metadata.get("evolvesFrom", "") in in_play_names: v += 50.0
			elif main.player_bench.size() < main.get_max_bench_size(): v += 10.0
			v += float(int(c.metadata.get("hp", "0"))) * 0.05
			if v > co_best:
				co_best = v
				chosen = c
	if not is_opponent:
		chosen = await main.card_ops.prompt_select_card(candidates, "CARRY OFF", "Choose a card from your opponent's hand to shuffle into their deck", "SELECT", false)
		if main._should_bail(): return
		if chosen == null: return
	var opp_deck = main.player_deck if is_opponent else main.opponent_deck
	var _fr1: Dictionary = main.card_ops.capture_rect(chosen, "hand", not (is_opponent))
	opp_hand.erase(chosen)
	chosen.current_location = "deck"
	opp_deck.append(chosen)
	await main.card_ops.fly_card(chosen, "hand", "deck", not (is_opponent), -1, _fr1)
	opp_deck.shuffle()
	main.refresh_hand_display(not is_opponent)
	main.update_deck_icon(not is_opponent)
	await main.show_message("CARRY OFF! " + chosen.metadata.get("name","").to_upper() + " WAS SHUFFLED INTO THE OPPONENT'S DECK!")
	if main._should_bail(): return

# EVOLUTION HELPER (Nidoqueen): once per turn, if Nidoqueen is on your bench, search deck for a
# card that evolves from your Active and attach it (counts as evolving)
func power_ecard3_evolution_helper(nidoqueen: card_object) -> void:
	var is_opponent = nidoqueen.is_owner_opp(main)
	if is_power_blocked(nidoqueen, false):
		await main.show_message("EVOLUTION HELPER IS BLOCKED!")
		if main._should_bail(): return
		return
	if nidoqueen.power_used_this_turn:
		await main.show_message("EVOLUTION HELPER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if nidoqueen not in bench:
		await main.show_message("NIDOQUEEN MUST BE ON YOUR BENCH!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null:
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var active_name = active.metadata.get("name", "")
	var candidates = deck.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon" and main.can_evolve_from(c, active))
	if candidates.is_empty():
		nidoqueen.power_used_this_turn = true
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "NO EVOLUTION CARD FOR " + active_name.to_upper() + " IN DECK!")
		if main._should_bail(): return
		return
	nidoqueen.power_used_this_turn = true
	var evo_card: card_object = main.cpu_ai.cpu_pick_best_keep(candidates) if is_opponent else candidates[0]
	if not is_opponent and candidates.size() > 1:
		evo_card = await main.card_ops.prompt_select_card(candidates, "EVOLUTION HELPER", "Choose an Evolution card", "EVOLVE", false)
		if main._should_bail(): return
		if evo_card == null: return
	await main.attack_effects.r3_evolve_with(active, evo_card, is_opponent)
	if main._should_bail(): return
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	await main.show_message("EVOLUTION HELPER! " + active_name.to_upper() + " EVOLVED INTO " + evo_card.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# STRANGE SPIRAL (Poliwrath): once per turn, if Active, may discard a basic Energy attached to
# itself to Confuse the Defending Pokemon
func power_ecard3_strange_spiral(poliwrath: card_object) -> void:
	var is_opponent = poliwrath.is_owner_opp(main)
	if is_power_blocked(poliwrath, false):
		await main.show_message("STRANGE SPIRAL IS BLOCKED!")
		if main._should_bail(): return
		return
	if poliwrath.power_used_this_turn:
		await main.show_message("STRANGE SPIRAL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if poliwrath != active:
		await main.show_message("POLIWRATH MUST BE YOUR ACTIVE POKEMON!")
		if main._should_bail(): return
		return
	var basics = poliwrath.attached_energies.filter(func(e): return main.attack_effects.gym1_is_basic_energy(e))
	if basics.is_empty():
		await main.show_message("NO BASIC ENERGY ATTACHED TO DISCARD!")
		if main._should_bail(): return
		return
	var energy: card_object = basics[0]
	if is_opponent:
		var ss_e = _cpu_strange_spiral_energy(poliwrath)
		if ss_e == null:
			return
		energy = ss_e
	elif basics.size() > 1:
		energy = await main.card_ops.prompt_select_card(basics, "STRANGE SPIRAL", "Choose a basic Energy to discard", "DISCARD", false)
		if main._should_bail(): return
		if energy == null: return
	poliwrath.power_used_this_turn = true
	poliwrath.attached_energies.erase(energy)
	main.card_ops.discard_energy_from_pokemon(energy, is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defender != null:
		main.card_ops.apply_status(defender, "Confused", not is_opponent)
		main.update_status_icons(defender, not is_opponent)
	await main.show_message("STRANGE SPIRAL! THE DEFENDING POKEMON IS CONFUSED!")
	if main._should_bail(): return

# GOOD NEIGHBOR (Wigglytuff): once per turn, if on your bench, flip; heads each player removes
# up to 2 damage counters from their Active
var _good_neighbor_turn: Dictionary = {}

func power_ecard3_good_neighbor(wigglytuff: card_object) -> void:
	var is_opponent = wigglytuff.is_owner_opp(main)
	if is_power_blocked(wigglytuff, false):
		await main.show_message("GOOD NEIGHBOR IS BLOCKED!")
		if main._should_bail(): return
		return
	if wigglytuff.power_used_this_turn:
		await main.show_message("GOOD NEIGHBOR ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if wigglytuff not in bench:
		await main.show_message("WIGGLYTUFF MUST BE ON YOUR BENCH!")
		if main._should_bail(): return
		return
	if int(_good_neighbor_turn.get(is_opponent, -1)) == main.turn_number:
		await main.show_message("GOOD NEIGHBOR WAS ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	_good_neighbor_turn[is_opponent] = main.turn_number
	wigglytuff.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("GOOD NEIGHBOR! TAILS — NO EFFECT!")
		if main._should_bail(): return
		return
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var opp_active = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	for entry in [[own_active, is_opponent], [opp_active, not is_opponent]]:
		var p: card_object = entry[0]
		var p_is_opp: bool = entry[1]
		if p != null and p.current_hp < p.get_max_hp():
			var heal = min(20, p.get_max_hp() - p.current_hp)
			await main.card_ops.heal_pokemon(p, heal, p_is_opp)
			if main._should_bail(): return
	await main.show_message("GOOD NEIGHBOR! HEADS — BOTH ACTIVE POKEMON HEALED UP TO 20!")
	if main._should_bail(): return

# If it can't attack anyway, the least useful basic Energy.
func _cpu_strange_spiral_energy(poliwrath: card_object) -> card_object:
	var basics: Array = poliwrath.attached_energies.filter(func(e): return main.attack_effects.gym1_is_basic_energy(e))
	if basics.is_empty():
		return null
	var could_attack: bool = _cpu_active_can_attack(poliwrath)
	var best: card_object = null
	var best_v := INF
	for e in basics:
		poliwrath.attached_energies.erase(e)
		var still: bool = _cpu_active_can_attack(poliwrath)
		poliwrath.attached_energies.append(e)
		if could_attack and not still:
			continue
		var v: float = main.cpu_ai.cpu_own_energy_value(poliwrath, e)
		if v < best_v:
			best_v = v
			best = e
	return best

func _cpu_jet_stream_worth(blastoise: card_object) -> bool:
	var could: bool = _cpu_active_can_attack(blastoise)
	var spare := blastoise.attached_energies.is_empty() or not could
	for e in blastoise.attached_energies.duplicate():
		if spare: break
		blastoise.attached_energies.erase(e)
		spare = _cpu_active_can_attack(blastoise)
		blastoise.attached_energies.append(e)
	var foe = main.player_active_pokemon
	var deny := false
	if foe != null and _r4_min_unmet(foe) == 0:
		for e in foe.attached_energies.duplicate():
			foe.attached_energies.erase(e)
			var u := _r4_min_unmet(foe)
			foe.attached_energies.append(e)
			if u > 0:
				deny = true
				break
	return spare or deny

func _cpu_good_neighbor_worth() -> bool:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null:
		return false
	var mine: int = mini(20, me.get_max_hp() - me.current_hp)
	if mine <= 0:
		return false
	var theirs: int = 0 if foe == null else mini(20, foe.get_max_hp() - foe.current_hp)
	if foe != null and theirs > 0:
		var reach: int = main.cpu_ai.cpu_best_damage_vs(foe)
		if reach >= foe.current_hp and reach < foe.current_hp + theirs:
			return false
	return mine > theirs

func _cpu_active_can_attack(p: card_object) -> bool:
	if p == null or main.turn_number <= 1 or main.opponent_attacked_this_turn:
		return false
	for atk in main.get_attacks_for_card(p):
		if main.cpu_ai.get_unmet_energy_count(atk, p) == 0 and not main.is_attack_disabled(p, atk.get("name", "")) \
				and main.attack_effects.attack_unusable_reason(atk, p) == "":
			return true
	return false

# INVESTIGATE (Noctowl): once per turn, look at the top 2 cards of any player's deck, or up to 2
# of any player's Prizes; put back in the same order (read-only, informational)
func power_ecard3_investigate(noctowl: card_object) -> void:
	var is_opponent = noctowl.is_owner_opp(main)
	if is_power_blocked(noctowl, false):
		await main.show_message("INVESTIGATE IS BLOCKED!")
		if main._should_bail(): return
		return
	if noctowl.power_used_this_turn:
		await main.show_message("INVESTIGATE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	noctowl.power_used_this_turn = true
	if is_opponent:
		await main.show_message("INVESTIGATE: YOUR OPPONENT LOOKED AT THE TOP 2 CARDS OF YOUR DECK.")
		if main._should_bail(): return
		return
	# The player now picks what to look at, and sees the cards.
	var opts = ["TOP 2 OF YOUR DECK", "TOP 2 OF OPPONENT'S DECK", "UP TO 2 OF YOUR PRIZES", "UP TO 2 OF OPPONENT'S PRIZES"]
	var pick: int = await main.trainer_effects.prompt_option_buttons("INVESTIGATE: LOOK AT WHAT?", opts)
	if main._should_bail(): return
	match pick:
		0, 1:
			var top_cards = main.card_ops.peek_top_n(pick == 1, 2)
			if top_cards.is_empty():
				await main.show_message("THAT DECK IS EMPTY!")
				return
			await main.card_ops.show_cards(top_cards, "INVESTIGATE — " + opts[pick], "They go back in the same order")
		_:
			var prizes = main.player_prize_cards if pick == 2 else main.opponent_prize_cards
			if prizes.is_empty():
				await main.show_message("NO PRIZE CARDS THERE!")
				return
			# The Prize array itself → shown face down: pick the slots blind, then see them.
			var chosen: Array = await main.card_ops.prompt_select_cards(prizes, 1, 2, "INVESTIGATE — CHOOSE UP TO 2 PRIZES", "Pick which face-down Prize cards to look at", "LOOK")
			if main._should_bail(): return
			if not chosen.is_empty():
				await main.card_ops.show_cards(chosen, "INVESTIGATE — THE PRIZE CARDS", "They go back face down")
	if main._should_bail(): return

# RECONSTRUCTION (Buried Fossil): once per turn, if you have a basic Energy in hand, search deck
# for an Omanyte or Kabuto to hand, then put a basic Energy from hand into the deck and shuffle
func power_ecard3_reconstruction(fossil: card_object) -> void:
	var is_opponent = fossil.is_owner_opp(main)
	if is_power_blocked(fossil, false):
		await main.show_message("RECONSTRUCTION IS BLOCKED!")
		if main._should_bail(): return
		return
	if fossil.power_used_this_turn:
		await main.show_message("RECONSTRUCTION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var hand_basics = hand.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c))
	if hand_basics.is_empty():
		await main.show_message("NO BASIC ENERGY IN HAND!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var candidates = deck.filter(func(c): return c.metadata.get("name","") in ["Omanyte","Kabuto"])
	if candidates.is_empty():
		fossil.power_used_this_turn = true
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "NO OMANYTE OR KABUTO IN DECK!")
		if main._should_bail(): return
		return
	fossil.power_used_this_turn = true
	var chosen: card_object = main.cpu_ai.cpu_pick_best_keep(candidates) if is_opponent else candidates[0]
	if not is_opponent and candidates.size() > 1:
		chosen = await main.card_ops.prompt_select_card(candidates, "RECONSTRUCTION", "Choose Omanyte or Kabuto", "SELECT", false)
		if main._should_bail(): return
		if chosen == null: chosen = candidates[0]
	deck.erase(chosen)
	chosen.current_location = "hand"
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "hand", is_opponent, -1, {})
	var fossil_text: String = main.card_ops.ability_text(fossil)
	await main.card_ops.reveal_searched_cards([chosen], is_opponent, fossil_text)
	if main._should_bail(): return
	hand_basics = hand.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c) and c != chosen)
	var to_return: card_object = hand_basics[0] if hand_basics.size() > 0 else null
	if to_return != null:
		if not is_opponent and hand_basics.size() > 1:
			to_return = await main.card_ops.prompt_select_card(hand_basics, "RECONSTRUCTION", "Choose a basic Energy to put into your deck", "RETURN", false)
			if main._should_bail(): return
			if to_return == null: to_return = hand_basics[0]
		var _fr1: Dictionary = main.card_ops.capture_rect(to_return, "hand", is_opponent)
		hand.erase(to_return)
		to_return.current_location = "deck"
		deck.append(to_return)
		await main.card_ops.fly_card(to_return, "hand", "deck", is_opponent, -1, _fr1)
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("RECONSTRUCTION! FOUND " + chosen.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# LOLLING ABOUT (Snorlax): once per turn, if Active, may remove 1 damage counter — Snorlax becomes Asleep
func power_ecard3_lolling_about(snorlax: card_object) -> void:
	var is_opponent = snorlax.is_owner_opp(main)
	if is_power_blocked(snorlax, false):
		await main.show_message("LOLLING ABOUT IS BLOCKED!")
		if main._should_bail(): return
		return
	if snorlax.power_used_this_turn:
		await main.show_message("LOLLING ABOUT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if snorlax != active:
		await main.show_message("SNORLAX MUST BE YOUR ACTIVE POKEMON!")
		if main._should_bail(): return
		return
	snorlax.power_used_this_turn = true
	await main.card_ops.heal_pokemon(snorlax, 10, is_opponent)
	if main._should_bail(): return
	main.card_ops.apply_status(snorlax, "Asleep", is_opponent)
	main.update_status_icons(snorlax, is_opponent)
	await main.show_message("LOLLING ABOUT! SNORLAX REMOVED A DAMAGE COUNTER AND FELL ASLEEP!")
	if main._should_bail(): return

######################################################################################################################################################
######################################################### ECARD3 EVOLVE-FROM-HAND TRIGGERS #############################################################
######################################################################################################################################################

# ENERGY RECHARGE (Arcanine): when played from hand to evolve your Active, may flip 3 coins —
# for each heads, choose a basic Energy from discard and attach it to Arcanine
func trigger_ecard3_energy_recharge(arcanine: card_object, is_opponent: bool) -> void:
	if is_power_blocked(arcanine): return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if arcanine != active: return
	var er_disc = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	if not await _r4_power_may(arcanine, is_opponent, "ENERGY RECHARGE", "Flip 3 coins? For each heads, attach a basic Energy from your discard pile to Arcanine.", er_disc.any(func(c): return main.attack_effects.gym1_is_basic_energy(c))): return
	var heads = 0
	var _flips11390: Array = await main.flip_coins_batch(3, is_opponent)
	for i in range(3):
		if _flips11390[i]: heads += 1
	if main._should_bail(): return
	if heads == 0:
		await main.show_message("ENERGY RECHARGE! NO HEADS — NO EFFECT!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var attached_n = 0
	var er_picks: Array = []
	if not is_opponent:
		er_picks = await main.card_ops.prompt_select_cards(discard.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c)), heads, heads,
			"ENERGY RECHARGE", "Choose " + str(heads) + " basic Energy to attach", "ATTACH")
		if main._should_bail(): return
	for i in range(heads):
		var basics = discard.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c))
		if basics.is_empty(): break
		var chosen: card_object = null
		if is_opponent:
			chosen = main.cpu_ai.cpu_pick_best_keep(basics)
		elif i < er_picks.size():
			chosen = er_picks[i]
		if chosen == null: break
		discard.erase(chosen)
		arcanine.attached_energies.append(chosen)
		await main.card_ops.fly_attach(chosen, "discard", {})
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		attached_n += 1
	main.display_active_pokemon_energies(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message(str(heads) + " HEADS! ATTACHED " + str(attached_n) + " ENERGY TO ARCANINE!")
	if main._should_bail(): return

# VENOM SPRAY (Beedrill): when played from hand to evolve your Active, Defending Pokemon is now Paralyzed and Poisoned
func trigger_ecard3_venom_spray(beedrill: card_object, is_opponent: bool) -> void:
	if is_power_blocked(beedrill): return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if beedrill != active: return
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defender == null: return
	main.card_ops.apply_status(defender, "Paralyzed", not is_opponent)
	main.card_ops.apply_status(defender, "Poisoned", not is_opponent)
	main.update_status_icons(defender, not is_opponent)
	await main.show_message("VENOM SPRAY! THE DEFENDING POKEMON IS PARALYZED AND POISONED!")
	if main._should_bail(): return

# MANIPULATE (Gengar): when played from hand to evolve your Active, may put a Basic (non-Baby)
# from discard onto your bench, then flip 3 for basic Energy from discard onto it
func trigger_ecard3_manipulate(gengar: card_object, is_opponent: bool) -> void:
	if is_power_blocked(gengar): return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if gengar != active: return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.size() >= main.get_max_bench_size(): return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var candidates = discard.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and "Basic" in c.metadata.get("subtypes",[]) and "Baby" not in c.metadata.get("subtypes",[]))
	if candidates.is_empty(): return
	var do_it = is_opponent
	if not is_opponent:
		do_it = await main.trainer_effects.gym1_prompt_yes_no(gengar, "MANIPULATE", "Put a Basic Pokemon from your discard pile onto your Bench?", "YES", "NO")
		if main._should_bail(): return
	if not do_it: return
	var chosen: card_object = main.cpu_ai.cpu_pick_best_keep(candidates) if is_opponent else candidates[0]
	if not is_opponent and candidates.size() > 1:
		chosen = await main.card_ops.prompt_select_card(candidates, "MANIPULATE", "Choose a Basic Pokemon", "BENCH", false)
		if main._should_bail(): return
		if chosen == null: return
	discard.erase(chosen)
	chosen.current_location = "bench"
	chosen.current_hp = chosen.get_max_hp()
	bench.append(chosen)
	await main.card_ops.fly_card(chosen, "discard", "play", is_opponent, -1, {})
	main.display_pokemon(is_opponent)
	main.update_discard_pile_display(is_opponent)
	var heads = 0
	var _flips11468: Array = await main.flip_coins_batch(3, is_opponent)
	for i in range(3):
		if _flips11468[i]: heads += 1
	if main._should_bail(): return
	var attached_n = 0
	var mp_picks: Array = []
	if not is_opponent:
		mp_picks = await main.card_ops.prompt_select_cards(discard.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c)), heads, heads,
			"MANIPULATE", "Choose " + str(heads) + " basic Energy to attach", "ATTACH")
		if main._should_bail(): return
	for i in range(heads):
		var basics = discard.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c))
		if basics.is_empty(): break
		var e: card_object = null
		if is_opponent:
			e = main.cpu_ai.cpu_pick_best_keep(basics)
		elif i < mp_picks.size():
			e = mp_picks[i]
		if e == null: break
		discard.erase(e)
		chosen.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "discard", {})
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		attached_n += 1
	main.display_active_pokemon_energies(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("MANIPULATE! " + chosen.metadata.get("name","").to_upper() + " BENCHED WITH " + str(attached_n) + " ENERGY!")
	if main._should_bail(): return

# FLAME VAPOR (Gyarados): when played from hand to evolve your Active, may flip 2 — for each
# heads, discard an Energy attached to the Defending Pokemon
func trigger_ecard3_flame_vapor(gyarados: card_object, is_opponent: bool) -> void:
	if is_power_blocked(gyarados): return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if gyarados != active: return
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defender == null: return
	if not await _r4_power_may(gyarados, is_opponent, "FLAME VAPOR", "Flip 2 coins? For each heads, discard an Energy attached to the Defending Pokémon.", not defender.attached_energies.is_empty()): return
	var heads = 0
	var _flips11508: Array = await main.flip_coins_batch(2, is_opponent)
	for i in range(2):
		if _flips11508[i]: heads += 1
	if main._should_bail(): return
	if heads == 0:
		await main.show_message("FLAME VAPOR! NO HEADS — NO EFFECT!")
		if main._should_bail(): return
		return
	var discarded = 0
	var fv_picks: Array = []
	if not is_opponent and not defender.attached_energies.is_empty():
		fv_picks = await main.card_ops.prompt_select_cards(defender.attached_energies.duplicate(), heads, heads,
			"FLAME VAPOR", "Choose " + str(heads) + " Energy to discard from the Defending Pokemon", "DISCARD")
		if main._should_bail(): return
	for i in range(heads):
		if defender.attached_energies.is_empty(): break
		var e: card_object = defender.attached_energies[0]
		if is_opponent:
			e = await main.attack_effects.r3_pick_defender_energy(defender, true, "")
			if e == null: break
		else:
			if i >= fv_picks.size(): break
			e = fv_picks[i]
		defender.attached_energies.erase(e)
		main.card_ops.discard_energy_from_pokemon(e, not is_opponent)
		discarded += 1
	main.display_active_pokemon_energies(not is_opponent)
	await main.show_message(str(heads) + " HEADS! DISCARDED " + str(discarded) + " ENERGY FROM THE DEFENDING POKEMON!")
	if main._should_bail(): return

# STREAMING MANTLE (Magcargo): when played from hand to evolve your Active, may discard the top 3
# of your deck then shuffle 3 basic Energy from discard into your deck — if you do, opponent does the same
func trigger_ecard3_streaming_mantle(magcargo: card_object, is_opponent: bool) -> void:
	if is_power_blocked(magcargo): return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if magcargo != active: return
	var do_it = is_opponent
	if is_opponent:
		var own_b: int = main.opponent_discard_pile.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c)).size()
		var foe_b: int = main.player_discard_pile.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c)).size()
		do_it = main.opponent_deck.size() > 10 and own_b >= 3 and (own_b >= foe_b or main.player_deck.size() <= main.opponent_deck.size())
	if not is_opponent:
		do_it = await main.trainer_effects.gym1_prompt_yes_no(magcargo, "STREAMING MANTLE", "Discard the top 3 of your deck and shuffle 3 basic Energy from discard into your deck?", "YES", "NO")
		if main._should_bail(): return
	if not do_it: return
	for side in [is_opponent, not is_opponent]:
		var deck = main.opponent_deck if side else main.player_deck
		var discard = main.opponent_discard_pile if side else main.player_discard_pile
		var moved_top = 0
		for i in range(3):
			if deck.is_empty(): break
			var c = deck.pop_front()
			c.current_location = "discard"
			discard.append(c)
			await main.card_ops.fly_card(c, "deck", "discard", side, -1, {})
			moved_top += 1
		var basics = discard.filter(func(c): return main.attack_effects.gym1_is_basic_energy(c))
		var want = min(3, basics.size())
		var sm_picks: Array = []
		if side:
			for i in range(want):
				var left: Array = basics.filter(func(c): return c not in sm_picks)
				var best = main.cpu_ai.cpu_pick_best_keep(left)
				sm_picks.append(best if best != null else left[0])
		else:
			sm_picks = await main.card_ops.prompt_select_cards(basics, want, want, "STREAMING MANTLE", "Choose " + str(want) + " basic Energy from your discard pile to shuffle into your deck", "SHUFFLE IN")
			if main._should_bail(): return
		for e in sm_picks:
			discard.erase(e)
			e.current_location = "deck"
			deck.append(e)
			await main.card_ops.fly_card(e, "discard", "deck", side, -1, {})
		deck.shuffle()
		main.update_deck_icon(side)
		main.update_discard_pile_display(side)
	await main.show_message("STREAMING MANTLE! BOTH PLAYERS DISCARDED 3 AND SHUFFLED BASIC ENERGY BACK IN!")
	if main._should_bail(): return

# ATTRACT ENERGY (Magneton): when played from hand to evolve 1 of your Pokemon, may move any
# number of basic Energy attached to your OTHER Pokemon onto Magneton
func trigger_ecard3_attract_energy(magneton: card_object, is_opponent: bool) -> void:
	if is_power_blocked(magneton): return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	var all_own: Array = []
	if active != null: all_own.append(active)
	all_own.append_array(bench)
	if magneton not in all_own: return
	var others = all_own.filter(func(p): return p != magneton and p.attached_energies.filter(func(e): return main.attack_effects.gym1_is_basic_energy(e)).size() > 0)
	if others.is_empty(): return
	var moved = 0
	if is_opponent:
		# #65: only Energy that brings Magneton's attacks closer to payable (r4 planner), and never one the Active
		# needs for its own cheapest attack unless Magneton IS the Active - it moved every basic Energy.
		var own_act = main.opponent_active_pokemon
		var ae_pool = func(p: card_object) -> Array:
			var bs: Array = p.attached_energies.filter(func(x): return main.attack_effects.gym1_is_basic_energy(x))
			if p == own_act and own_act != magneton:
				var base_u := _r4_min_unmet(p)
				bs = bs.filter(func(x):
					p.attached_energies.erase(x)
					var u := _r4_min_unmet(p)
					p.attached_energies.append(x)
					return u <= base_u)
			return bs
		var ae_moves: Array = r4_cpu_plan_energy_moves(others, ae_pool, -1, false, [magneton])
		for i in range(ae_moves.size() - 1, -1, -1):
			ae_moves[i]["to"].attached_energies.erase(ae_moves[i]["e"])
			ae_moves[i]["from"].attached_energies.append(ae_moves[i]["e"])
		for m in ae_moves:
			var e: card_object = m["e"]
			var _emr_11125: Dictionary = main.card_ops.capture_rect(e, "attached", true)
			m["from"].attached_energies.erase(e)
			magneton.attached_energies.append(e)
			await main.card_ops.fly_attach(e, "attached", _emr_11125)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			moved += 1
	else:
		# #156: "any number" on ONE screen - every basic Energy on your other Pokémon (0 = don't use it).
		var ae_cards: Array = []
		for p in all_own:
			if p != magneton:
				ae_cards.append_array(p.attached_energies.filter(func(e): return main.attack_effects.gym1_is_basic_energy(e)))
		var ae_picks: Array = await main.card_ops.prompt_select_cards(ae_cards, 0, ae_cards.size(), "ATTRACT ENERGY", "Choose any number of basic Energy to move onto Magneton", "MOVE")
		if main._should_bail(): return
		for e in ae_picks:
			var source: card_object = null
			for p in all_own:
				if e in p.attached_energies:
					source = p
					break
			if source == null: continue
			var _emr_11144: Dictionary = main.card_ops.capture_rect(e, "attached", false)
			source.attached_energies.erase(e)
			magneton.attached_energies.append(e)
			await main.card_ops.fly_attach(e, "attached", _emr_11144)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			moved += 1
	if moved > 0:
		main.display_active_pokemon_energies(is_opponent)
		await main.show_message("ATTRACT ENERGY! MOVED " + str(moved) + " ENERGY TO MAGNETON!")
		if main._should_bail(): return

######################################################################################################################################################
######################################################### ECARD3 PASSIVE BODY HELPERS #################################################################
######################################################################################################################################################

# SELF-HEALING (Flareon): whenever a Fire Energy card is attached from hand to Flareon, remove
# all Special Conditions affecting it.
func check_ecard3_self_healing(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null: return
	if is_power_blocked(target_pokemon): return
	if not target_pokemon.has_ability("Self-healing"): return
	if not main.attack_effects.gym1_is_basic_energy(energy_card): return
	if "Fire" not in main.get_energy_provided_by_card(energy_card): return
	main.clear_all_statuses(target_pokemon, is_opponent)

######################################################################################################################################################
######################################################### ECARD3 CPU ACTIVE-POWER TRIGGERS #############################################################
######################################################################################################################################################

func cpu_phase_ecard3_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	var ancient_wind = _find_cpu_pokemon_with_power("Ancient Wind")
	if ancient_wind != null and main.opponent_active_pokemon == ancient_wind and not ancient_wind.power_used_this_turn and not _cpu_power_locked(ancient_wind):
		await announce_cpu_power(ancient_wind, "Ancient Wind")
		if main._should_bail(): return
		await power_ecard3_ancient_wind(ancient_wind)
		if main._should_bail(): return

	var carry_off = _find_cpu_pokemon_with_power("Carry Off")
	if carry_off == null: carry_off = _find_cpu_bench_pokemon_with_power("Carry Off")
	if carry_off != null and not carry_off.power_used_this_turn and not _cpu_power_locked(carry_off):
		await announce_cpu_power(carry_off, "Carry Off")
		if main._should_bail(): return
		await power_ecard3_carry_off(carry_off)
		if main._should_bail(): return

	var evo_helper = _find_cpu_bench_pokemon_with_power("Evolution Helper")
	if evo_helper != null and not evo_helper.power_used_this_turn and not _cpu_power_locked(evo_helper):
		if main.opponent_active_pokemon != null:
			await announce_cpu_power(evo_helper, "Evolution Helper")
			if main._should_bail(): return
			await power_ecard3_evolution_helper(evo_helper)
			if main._should_bail(): return

	var strange_spiral = _find_cpu_pokemon_with_power("Strange Spiral")
	if strange_spiral != null and main.opponent_active_pokemon == strange_spiral and not strange_spiral.power_used_this_turn and not _cpu_power_locked(strange_spiral):
		if _cpu_strange_spiral_energy(strange_spiral) != null and main.player_active_pokemon != null and main.player_active_pokemon.special_condition == "":
			await announce_cpu_power(strange_spiral, "Strange Spiral")
			if main._should_bail(): return
			await power_ecard3_strange_spiral(strange_spiral)
			if main._should_bail(): return

	var good_neighbor = _find_cpu_bench_pokemon_with_power("Good Neighbor")
	if good_neighbor != null and not good_neighbor.power_used_this_turn and not _cpu_power_locked(good_neighbor):
		if _cpu_good_neighbor_worth() and int(_good_neighbor_turn.get(true, -1)) != main.turn_number:
			await announce_cpu_power(good_neighbor, "Good Neighbor")
			if main._should_bail(): return
			await power_ecard3_good_neighbor(good_neighbor)
			if main._should_bail(): return

	var reconstruction = _find_cpu_pokemon_with_power("Reconstruction")
	if reconstruction == null: reconstruction = _find_cpu_bench_pokemon_with_power("Reconstruction")
	if reconstruction != null and not reconstruction.power_used_this_turn and not _cpu_power_locked(reconstruction):
		await announce_cpu_power(reconstruction, "Reconstruction")
		if main._should_bail(): return
		await power_ecard3_reconstruction(reconstruction)
		if main._should_bail(): return

	var lolling_about = _find_cpu_pokemon_with_power("Lolling About")
	if lolling_about != null and main.opponent_active_pokemon == lolling_about and not lolling_about.power_used_this_turn and not _cpu_power_locked(lolling_about):
		if lolling_about.current_hp < lolling_about.get_max_hp() and main.opponent_active_pokemon.special_condition == "" \
				and main.cpu_ai.cpu_final_power_check and not _cpu_active_can_attack(lolling_about):
			await announce_cpu_power(lolling_about, "Lolling About")
			if main._should_bail(): return
			await power_ecard3_lolling_about(lolling_about)
			if main._should_bail(): return

	# Investigate stays unused by the CPU (look-only, no board-state trigger).

######################################################################################################################################################
######################################################### EX1 (RUBY & SAPPHIRE) POWERS AND BODIES ###################################################
######################################################################################################################################################
#
# Energy Trans (Sceptile) reuses the existing global "Energy Trans" dispatch entry (Venusaur) —
# no new registration needed.

func _register_ex1_powers() -> void:
	_power_dispatch["Firestarter"] = func(p): await power_ex1_firestarter(p)
	_power_dispatch["Energy Draw"] = func(p): await power_ex1_energy_draw(p)
	_power_dispatch["Psy Shadow"]  = func(p): await power_ex1_psy_shadow(p)
	_power_dispatch["Water Call"]  = func(p): await power_ex1_water_call(p)
	_power_dispatch["Drive Off"]   = func(p): await power_ex1_drive_off(p)

# FIRESTARTER (Blaziken): once per turn, may attach a Fire Energy from the discard pile to 1 of
# your Benched Pokemon.
func power_ex1_firestarter(blaziken: card_object) -> void:
	if is_power_blocked_by_status(blaziken):
		await main.show_message("FIRESTARTER IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if blaziken.power_used_this_turn:
		await main.show_message("FIRESTARTER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var fire_energies = main.player_discard_pile.filter(func(c): return main.is_typed_energy_card(c, "Fire"))
	if fire_energies.is_empty():
		await main.show_message("NO FIRE ENERGY IN THE DISCARD PILE!")
		if main._should_bail(): return
		return
	if main.player_bench.is_empty():
		await main.show_message("NO BENCHED POKEMON!")
		if main._should_bail(): return
		return
	var target = await main.card_ops.prompt_select_card(main.player_bench, "FIRESTARTER", "Choose a Benched Pokemon to attach Fire Energy to (cancel to stop)", "SELECT", true)
	if main._should_bail(): return
	if target == null: return
	var chosen = await main.card_ops.prompt_select_card(fire_energies, "FIRESTARTER", "Choose a Fire Energy from the discard pile", "ATTACH", false)
	if main._should_bail(): return
	if chosen == null: return
	blaziken.power_used_this_turn = true
	main.player_discard_pile.erase(chosen)
	chosen.current_location = "attached"
	target.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(false)
	main.update_discard_pile_display(false)
	await main.show_message("FIRESTARTER! ATTACHED " + chosen.metadata.get("name","").to_upper() + " TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

func cpu_ex1_firestarter(blaziken: card_object) -> void:
	var fire_energies = main.opponent_discard_pile.filter(func(c): return main.is_typed_energy_card(c, "Fire"))
	if fire_energies.is_empty() or main.opponent_bench.is_empty(): return
	blaziken.power_used_this_turn = true
	# Now the Benched Pokemon the Energy helps most, and the Fire card it needs (basic before special).
	var chosen = main.attack_effects._r3_cpu_needed_energy(fire_energies, null)
	if chosen == null: chosen = fire_energies[0]
	var target = main.cpu_ai.cpu_pick_benefit_recipient(main.opponent_bench, "energy", chosen)
	if target == null: target = main.opponent_bench[0]
	main.opponent_discard_pile.erase(chosen)
	chosen.current_location = "attached"
	target.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "discard", {})
	if main._should_bail(): return
	await main.show_message("FIRESTARTER! A FIRE ENERGY WAS ATTACHED TO "
		+ target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(true)
	main.update_discard_pile_display(true)

# ENERGY DRAW (Delcatty): once per turn, may discard 1 Energy from hand, then draw up to 3 cards.
func power_ex1_energy_draw(delcatty: card_object) -> void:
	if is_power_blocked_by_status(delcatty):
		await main.show_message("ENERGY DRAW IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if delcatty.power_used_this_turn:
		await main.show_message("ENERGY DRAW ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var energies = main.player_hand.filter(func(c): return c.metadata.get("supertype","") == "Energy")
	if energies.is_empty():
		await main.show_message("NO ENERGY CARDS IN HAND!")
		if main._should_bail(): return
		return
	var chosen = await main.card_ops.prompt_select_card(energies, "ENERGY DRAW", "Choose an Energy card from your hand to discard (cancel to stop)", "DISCARD", true)
	if main._should_bail(): return
	if chosen == null: return
	delcatty.power_used_this_turn = true
	main.player_hand.erase(chosen)
	await main.card_ops.send_to_discard(chosen, false, true)
	if main._should_bail(): return
	main.refresh_hand_display(false)
	var ed_n = await main.attack_effects.r3_choose_count(false, "ENERGY DRAW: DRAW HOW MANY?", min(3, main.player_deck.size()), 3)
	if main._should_bail(): return
	await main.card_ops.draw_n(false, ed_n)
	if main._should_bail(): return
	await main.show_message("ENERGY DRAW! DISCARDED AN ENERGY AND DREW " + str(ed_n) + " CARD(S)!")
	if main._should_bail(): return

func cpu_ex1_energy_draw(delcatty: card_object) -> void:
	var energies = main.opponent_hand.filter(func(c): return c.metadata.get("supertype","") == "Energy")
	if energies.is_empty() or main.opponent_hand.size() < 2: return
	# discard its least useful Energy (was the first one) and never draw itself out of cards.
	var ed_n = min(3, max(0, main.opponent_deck.size() - 2))
	if ed_n <= 0: return
	var chosen = energies[0]
	for e in energies:
		if main.cpu_ai.cpu_rank_keep_value(e) < main.cpu_ai.cpu_rank_keep_value(chosen): chosen = e
	delcatty.power_used_this_turn = true
	await main.show_message("ENERGY DRAW! THE OPPONENT DISCARDS AN ENERGY AND DRAWS " + str(ed_n) + " CARD(S)!")
	if main._should_bail(): return
	await main.card_ops.send_to_discard(chosen, true, false)
	if main._should_bail(): return
	main.refresh_hand_display(true)
	await main.card_ops.draw_n(true, ed_n)
	if main._should_bail(): return

# PSY SHADOW (Gardevoir): once per turn, may search deck for a Psychic Energy, attach it to 1 of
# your Pokemon (get_all_pokemon_in_play), and put 2 damage counters on that Pokemon.
func power_ex1_psy_shadow(gardevoir: card_object) -> void:
	if is_power_blocked_by_status(gardevoir):
		await main.show_message("PSY SHADOW IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if gardevoir.power_used_this_turn:
		await main.show_message("PSY SHADOW ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var psychic_in_deck = main.player_deck.filter(func(c): return _r4_is_psychic_energy_card(c))
	if psychic_in_deck.is_empty():
		await main.show_message("NO PSYCHIC ENERGY IN YOUR DECK!")
		if main._should_bail(): return
		return
	var targets = main.card_ops.get_all_pokemon_in_play(false)
	if targets.is_empty(): return
	var target = targets[0] if targets.size() == 1 else await main.card_ops.prompt_select_card(targets, "PSY SHADOW", "Choose a Pokemon to attach Psychic Energy to (cancel to stop)", "SELECT", true)
	if main._should_bail(): return
	if target == null: return
	gardevoir.power_used_this_turn = true
	var chosen = psychic_in_deck[0]
	main.player_deck.erase(chosen)
	chosen.current_location = "attached"
	target.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.player_deck.shuffle()
	main.display_active_pokemon_energies(false)
	main.update_deck_icon(false)
	target.current_hp = max(0, target.current_hp - 20)
	main.display_hp_circles_above_align(target, false)
	await main.show_message("PSY SHADOW! ATTACHED PSYCHIC ENERGY AND PUT 2 DAMAGE COUNTERS ON " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

func cpu_ex1_psy_shadow(gardevoir: card_object) -> void:
	var target = _r4_cpu_psy_shadow_target()
	if target == null: return
	var psychic_in_deck = main.opponent_deck.filter(func(c): return _r4_is_psychic_energy_card(c))
	gardevoir.power_used_this_turn = true
	var chosen = psychic_in_deck[0]
	main.opponent_deck.erase(chosen)
	chosen.current_location = "attached"
	target.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "deck", {})
	if main._should_bail(): return
	main.opponent_deck.shuffle()
	target.current_hp = max(0, target.current_hp - 20)
	await _r4_cpu_psy_shadow_finish(target)

func _r4_cpu_psy_shadow_target() -> card_object:
	var psychic_in_deck = main.opponent_deck.filter(func(c): return _r4_is_psychic_energy_card(c))
	if psychic_in_deck.is_empty(): return null
	# Now the Pokemon that needs a Psychic Energy most and can take 2 counters with room to spare (never one an
	# attack could then finish off).
	var targets = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p.current_hp > 20 + PSY_SHADOW_CPU_HP_MARGIN)
	if targets.is_empty(): return null
	var target: card_object = null
	var ps_best := -INF
	for p in targets:
		var needs := false
		for at in p.metadata.get("attacks", []):
			if main.cpu_ai.get_unmet_energy_count(at, p) > 0 and ("Psychic" in at.get("cost", []) or "Colorless" in at.get("cost", [])): needs = true
		if not needs: continue
		var s: float = main.cpu_ai.cpu_rank_benefit_recipient(p, "energy", psychic_in_deck[0])
		if s > ps_best:
			ps_best = s
			target = p
	return target

func _r4_cpu_psy_shadow_finish(target: card_object) -> void:
	await main.show_message("PSY SHADOW! A PSYCHIC ENERGY WAS ATTACHED TO "
		+ target.metadata.get("name","").to_upper() + ", PUTTING 2 DAMAGE COUNTERS ON IT!")
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(true)
	main.update_deck_icon(true)
	main.display_hp_circles_above_align(target, true)
	await main.check_all_knockouts()
	if main._should_bail(): return

# Psy Shadow: "a Psychic Energy card" = a basic Psychic Energy (not Rainbow/Multi/Holon cards that also provide it).
func _r4_is_psychic_energy_card(c: card_object) -> bool:
	return c.metadata.get("supertype", "") == "Energy" and "Basic" in c.metadata.get("subtypes", []) and "Psychic" in main.get_energy_provided_by_card(c)

const PSY_SHADOW_CPU_HP_MARGIN := 30

# WATER CALL (Swampert): once per turn, may attach a Water Energy from hand to your Active
# Pokemon.
func power_ex1_water_call(swampert: card_object) -> void:
	if is_power_blocked_by_status(swampert):
		await main.show_message("WATER CALL IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if swampert.power_used_this_turn:
		await main.show_message("WATER CALL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var water_in_hand = main.player_hand.filter(func(c): return main.is_typed_energy_card(c, "Water"))
	if water_in_hand.is_empty():
		await main.show_message("NO WATER ENERGY IN YOUR HAND!")
		if main._should_bail(): return
		return
	var actives = main.card_ops.get_active_pokemon(false)
	if actives.is_empty(): return
	var target = actives[0]
	var chosen = await main.card_ops.prompt_select_card(water_in_hand, "WATER CALL", "Choose a Water Energy card to attach to your Active Pokemon (cancel to stop)", "ATTACH", true)
	if main._should_bail(): return
	if chosen == null: return
	swampert.power_used_this_turn = true
	var _atr_11438: Dictionary = main.card_ops.capture_rect_any(chosen)
	main.player_hand.erase(chosen)
	chosen.current_location = "attached"
	target.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "hand", _atr_11438)
	if main._should_bail(): return
	on_effect_attach_from_hand(target, chosen, false)
	main.play_energy_attach_sfx()
	main.refresh_hand_display(false)
	main.display_active_pokemon_energies(false)
	await main.show_message("WATER CALL! ATTACHED " + chosen.metadata.get("name","").to_upper() + " TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

func cpu_ex1_water_call(swampert: card_object) -> void:
	var water_in_hand = main.opponent_hand.filter(func(c): return main.is_typed_energy_card(c, "Water"))
	if water_in_hand.is_empty(): return
	var target = main.opponent_active_pokemon
	if target == null: return
	swampert.power_used_this_turn = true
	var chosen = main.attack_effects._r3_cpu_needed_energy(water_in_hand, target)
	if chosen == null: chosen = water_in_hand[0]
	var _atr_11456: Dictionary = main.card_ops.capture_rect_any(chosen)
	main.opponent_hand.erase(chosen)
	chosen.current_location = "attached"
	target.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "hand", _atr_11456)
	if main._should_bail(): return
	on_effect_attach_from_hand(target, chosen, true)
	await main.show_message("WATER CALL! A WATER ENERGY WAS ATTACHED TO "
		+ target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.refresh_hand_display(true)
	main.display_active_pokemon_energies(true)

# DRIVE OFF (Swellow): once per turn, if Swellow is your Active Pokemon, may switch 1 Defending
# Pokemon with 1 of the opponent's Benched Pokemon.
func power_ex1_drive_off(swellow: card_object) -> void:
	if is_power_blocked_by_status(swellow):
		await main.show_message("DRIVE OFF IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if swellow != main.player_active_pokemon:
		await main.show_message("SWELLOW MUST BE YOUR ACTIVE POKEMON!")
		if main._should_bail(): return
		return
	if swellow.power_used_this_turn:
		await main.show_message("DRIVE OFF ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var defending = main.card_ops.get_defending_pokemon(false)
	if defending.is_empty(): return
	if main.opponent_bench.is_empty():
		await main.show_message("OPPONENT HAS NO BENCHED POKEMON!")
		if main._should_bail(): return
		return
	swellow.power_used_this_turn = true
	var cpu_eval = main.cpu_ai.get_cpu_evaluation()
	var new_active = main.cpu_ai.pick_best_bench_replacement(main.opponent_bench, main.player_active_pokemon, cpu_eval)
	if new_active == null:
		new_active = main.opponent_bench[0]
	# Reuse the canonical bench->active swap (handles current_location, status-clear on the
	# Pokemon leaving Active, and both display refreshes). attacker_is_opp=false → target is the
	# opponent, so their chosen benched Pokemon (new_active) becomes their Active.
	await main.attack_effects._force_bench_to_active(new_active, false)
	await main.show_message("DRIVE OFF! OPPONENT SWITCHED IN " + new_active.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# CPU-side Drive Off: since the "opponent" being forced to switch is the human player, the human
# is prompted directly for their replacement (the codebase only auto-picks via heuristic when the
# deciding side has no real UI to prompt — see power_ex1_drive_off's comment above).
func cpu_ex1_drive_off(swellow: card_object) -> void:
	if main.player_active_pokemon == null or main.player_bench.is_empty(): return
	# Now only when the player's Active is the problem: it can Knock Out the CPU's Active, or it is the player's
	# biggest threat, and it isn't under a Special Condition the CPU wants to keep.
	if not _r4_cpu_drive_off_wanted(): return
	swellow.power_used_this_turn = true
	var new_active = await main.card_ops.prompt_select_card(main.player_bench, "DRIVE OFF", "The opponent's Swellow used Drive Off — choose your replacement", "SWITCH", false)
	if main._should_bail(): return
	if new_active == null:
		new_active = main.player_bench[0]
	# attacker_is_opp=true → target is the player, so their chosen benched Pokemon becomes Active.
	# say what is about to happen, THEN move the Pokemon.
	await main.show_message("DRIVE OFF! " + new_active.metadata.get("name","").to_upper()
		+ " IS SWITCHED IN!")
	if main._should_bail(): return
	await main.attack_effects._force_bench_to_active(new_active, true)

func _r4_cpu_drive_off_wanted() -> bool:
	var pa = main.player_active_pokemon
	if pa == null or main.player_bench.is_empty() or main.attack_effects.active_switch_locked(false): return false
	if pa.special_condition != "" or pa.is_poisoned or pa.is_burned: return false
	var threats = main.cpu_ai.evaluate_ko_threats()
	var danger: bool = threats.get("cpu_active_guaranteed_ko", false) or threats.get("cpu_active_potential_ko", false)
	var top_threat := true
	for b in main.player_bench:
		if main.cpu_ai._cpu_threat_score(b) > main.cpu_ai._cpu_threat_score(pa): top_threat = false
	return danger or top_threat

# LAZY (Slaking): registered directly in is_power_blocked() above (symmetric with Dark Gaze).

# INTIMIDATING FANG (Mightyena): while Mightyena is a side's Active, damage done to that side's
# Pokemon by an opponent's attack is reduced by 10.
func _hook_ex1_intimidating_fang(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	var defender_is_opp = defender.is_owner_opp(main)
	var own_active = main.opponent_active_pokemon if defender_is_opp else main.player_active_pokemon
	if own_active == null or not own_active.has_ability("Intimidating Fang"):
		return damage
	var if_after: bool = "after applying" in own_active.get_ability("Intimidating Fang").get("text", "").to_lower()
	if if_after == _pre_wr_pass:
		return damage
	if is_power_blocked_by_status(own_active):
		return damage
	var r = min(damage, 10)
	modifiers.append("INTIMIDATING FANG -" + str(r))
	return damage - r

# HARD COCOON (Cascoon / Silcoon): during the opponent's turn, if the holder would be damaged by an
# attack (after W/R), flip a coin; heads reduces that damage by 30.
func _hook_ex1_hard_cocoon(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if not defender.has_ability("Hard Cocoon"):
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if randi() % 2 == 0:
		modifiers.append("HARD COCOON FLIP: TAILS")
		return damage
	var r = min(damage, 30)
	modifiers.append("HARD COCOON FLIP: HEADS -" + str(r))
	return damage - r

# ROUGH SKIN (Sharpedo: 2 counters / Carvanha: 1 counter): if the holder is Active and damaged by
# an opponent's attack (even if KO'd), put N damage counters on the Attacking Pokemon.
func check_ex1_rough_skin(damaged_pokemon: card_object, attacker: card_object, is_damaged_opponent: bool) -> void:
	if damaged_pokemon == null or attacker == null:
		return
	var ability = damaged_pokemon.get_ability("Rough Skin")
	if ability.is_empty():
		return
	if is_power_blocked_by_status(damaged_pokemon):
		return
	var text = ability.get("text", "").to_lower()
	var amount = 2
	var pos = text.find("put ")
	if pos != -1:
		var after = text.substr(pos + 4)
		var num_str = ""
		for ch in after:
			if ch.is_valid_int():
				num_str += ch
			else:
				break
		if num_str != "":
			amount = int(num_str)
	var dmg = amount * 10
	attacker.current_hp = max(0, attacker.current_hp - dmg)
	var attacker_is_opp = not is_damaged_opponent
	main.display_hp_circles_above_align(attacker, attacker_is_opp)
	var attacker_label_pos = Vector2(1030, 300) if attacker_is_opp else Vector2(530, 300)
	main.show_floating_label("-" + str(dmg) + "HP", attacker_label_pos, Color.WHITE, true)
	await main.show_message(damaged_pokemon.metadata.get("name", "").to_upper() + "'S ROUGH SKIN DEALT " + str(dmg) + " DAMAGE TO " + attacker.metadata.get("name", "").to_upper() + "!")

# WITHERING DUST (Beautifly): true if Beautifly is in play on EITHER side (Active or Benched)
# and not status-blocked.
func is_ex1_withering_dust_in_play() -> bool:
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.has_ability("Withering Dust") and not is_power_blocked_by_status(p):
				return true
	return false

# NATURAL CURE (Combusken / Grovyle / Marshtomp): when you attach a matching-type Energy card
# from your hand, remove all Special Conditions.
func check_ex1_natural_cure(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null: return
	if is_power_blocked(target_pokemon): return
	if not target_pokemon.has_ability("Natural Cure"): return
	var holder_types = target_pokemon.metadata.get("types", [])
	var provided = main.get_energy_provided_by_card(energy_card)
	var matches = false
	for t in holder_types:
		if t in provided:
			matches = true
			break
	if not matches: return
	# "remove all Special Conditions" - only those (clear_all_statuses also wiped shields / Leer / Conversion...).
	main.cure_special_conditions(target_pokemon, is_opponent)

# NATURAL REMEDY (Swampert ex1-23): when you attach a Water Energy card from your hand, remove 1 damage counter.
func on_effect_attach_from_hand(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	check_ex1_natural_cure(target_pokemon, energy_card, is_opponent)
	check_ex1_natural_remedy(target_pokemon, energy_card, is_opponent)

func check_ex1_natural_remedy(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null: return
	if is_power_blocked(target_pokemon): return
	if not target_pokemon.has_ability("Natural Remedy"): return
	if "Water" not in main.get_energy_provided_by_card(energy_card): return
	if target_pokemon.has_effect("ex1_natural_remedy_used"): return
	if target_pokemon.current_hp >= target_pokemon.get_max_hp(): return
	target_pokemon.set_effect("ex1_natural_remedy_used", "end_of_own_turn")
	target_pokemon.current_hp = min(target_pokemon.get_max_hp(), target_pokemon.current_hp + 10)
	main.display_hp_circles_above_align(target_pokemon, is_opponent)

######################################################################################################################################################
######################################################### EX1 CPU ACTIVE-POWER TRIGGERS ##############################################################
######################################################################################################################################################

func cpu_phase_ex1_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	var blaziken = _find_cpu_pokemon_with_power("Firestarter")
	if blaziken != null and not blaziken.power_used_this_turn and not _cpu_power_locked(blaziken):
		await announce_cpu_power(blaziken, "Firestarter")
		if main._should_bail(): return
		await cpu_ex1_firestarter(blaziken)
		if main._should_bail(): return

	var delcatty = _find_cpu_pokemon_with_power("Energy Draw")
	if delcatty != null and not delcatty.power_used_this_turn and not _cpu_power_locked(delcatty) \
			and main.opponent_deck.size() > 2 and main.opponent_hand.size() >= 2 and main.opponent_hand.any(func(c): return c.metadata.get("supertype","") == "Energy"):
		await announce_cpu_power(delcatty, "Energy Draw")
		if main._should_bail(): return
		await cpu_ex1_energy_draw(delcatty)
		if main._should_bail(): return

	var gardevoir = _find_cpu_pokemon_with_power("Psy Shadow")
	if gardevoir != null and not gardevoir.power_used_this_turn and not _cpu_power_locked(gardevoir) and _r4_cpu_psy_shadow_target() != null:
		await announce_cpu_power(gardevoir, "Psy Shadow")
		if main._should_bail(): return
		await cpu_ex1_psy_shadow(gardevoir)
		if main._should_bail(): return

	var swampert = _find_cpu_pokemon_with_power("Water Call")
	if swampert != null and not swampert.power_used_this_turn and not _cpu_power_locked(swampert):
		await announce_cpu_power(swampert, "Water Call")
		if main._should_bail(): return
		await cpu_ex1_water_call(swampert)
		if main._should_bail(): return

	var swellow = _find_cpu_pokemon_with_power("Drive Off")
	if swellow != null and main.opponent_active_pokemon == swellow and not swellow.power_used_this_turn and not _cpu_power_locked(swellow) and _r4_cpu_drive_off_wanted():
		await announce_cpu_power(swellow, "Drive Off")
		if main._should_bail(): return
		await cpu_ex1_drive_off(swellow)
		if main._should_bail(): return

######################################################################################################################################################
##################################################### EX2 (SANDSTORM) POWERS & BODIES ################################################################
######################################################################################################################################################
# Auto-handled by existing name-based machinery (no ex2 code needed):
#   Rain Dish (Ludicolo/Lombre/Lotad)    -> apply_np_between_turn_bodies() name loop (+ Spongy Stone added there)
#   Exoskeleton (Kabuto)                 -> _FLAT_REDUCTION_BODY_NAMES flat -20 modifier hook
#   Intimidating Fang (Arbok)            -> _hook_ex1_intimidating_fang (has_ability check, -10)
#   Poison Resistance (Zangoose)         -> Card_Ops.apply_status name block

func _register_ex2_powers() -> void:
	_power_dispatch["Baby Evolution"] = func(p): await power_ex2_baby_evolution(p)
	_power_dispatch["Lunar Eclipse"]  = func(p): await power_ex2_eclipse(p, "Solrock", "Darkness")
	_power_dispatch["Solar Eclipse"]  = func(p): await power_ex2_eclipse(p, "Lunatone", "Fire")
	_power_dispatch["Fan Away"]       = func(p): await power_ex2_fan_away(p)
	_power_dispatch["Chaos Flash"]    = func(p): await power_ex2_chaos_flash(p)
	_power_dispatch["Healing Wind"]   = func(p): await power_ex2_healing_wind(p)

# True if a named Pokemon is in play (Active or Bench) on the given side.
func _ex2_named_in_play(is_opponent: bool, poke_name: String) -> bool:
	for p in main.card_ops.get_all_pokemon_in_play(is_opponent):
		if p.metadata.get("name","") == poke_name:
			return true
	return false

# BABY EVOLUTION (Pichu/Azurill/Elekid/Wynaut): once per turn, put the named Evolution from your
# hand onto this baby (counts as evolving) and remove all damage counters from it.
func power_ex2_baby_evolution(baby: card_object) -> void:
	var is_opponent = baby.is_owner_opp(main)
	if is_power_blocked_by_status(baby):
		await main.show_message("BABY EVOLUTION IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if baby.power_used_this_turn:
		await main.show_message("BABY EVOLUTION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	# Parse the evolution's name from the ability text ("put Pikachu from your hand onto ...").
	var ability = baby.get_ability("Baby Evolution")
	var text = ability.get("text", "")
	var evo_name = ""
	var lo = text.to_lower()
	var p1 = lo.find("put ")
	var p2 = lo.find(" from your hand")
	if p1 != -1 and p2 != -1 and p2 > p1:
		evo_name = text.substr(p1 + 4, p2 - (p1 + 4)).strip_edges()
	var hand = main.opponent_hand if is_opponent else main.player_hand
	# Tyrogue lists three names ("Hitmonlee, Hitmonchan, or Hitmontop") and never matched; δ cards
	# ("Pikachu δ") never matched a plain "Pikachu".
	var evo_names = _ex2_baby_evo_names(evo_name)
	var matches = hand.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","").replace(" δ","").strip_edges() in evo_names)
	if matches.is_empty():
		await main.show_message("BABY EVOLUTION: NO " + evo_name.to_upper() + " IN HAND!")
		if main._should_bail(): return
		return
	var evo_card = matches[0]
	if matches.size() > 1:
		if is_opponent:
			evo_card = main.cpu_ai.cpu_pick_best_keep(matches)
		else:
			evo_card = await main.card_ops.choose_card(matches, false, "BABY EVOLUTION", "Evolve into which card?", "EVOLVE", true)
			if main._should_bail(): return
			if evo_card == null: return
	baby.power_used_this_turn = true
	await main.trainer_effects._ex2_do_evolution(evo_card, baby, is_opponent, hand)
	evo_card.current_hp = evo_card.get_max_hp()
	main.display_pokemon(is_opponent)
	main.display_hp_circles_above_align(evo_card, is_opponent)
	await main.show_message("BABY EVOLUTION! EVOLVED INTO " + evo_name.to_upper() + " AND HEALED FULLY!")
	if main._should_bail(): return

# Baby Evolution's target list: "Pikachu" -> ["Pikachu"]; "Hitmonlee, Hitmonchan, or Hitmontop" -> all three.
func _ex2_baby_evo_names(evo_text: String) -> Array:
	var out: Array = []
	for part in evo_text.replace(", or ", ",").replace(" or ", ",").split(","):
		var nm = part.strip_edges()
		if nm != "": out.append(nm)
	return out

# LUNAR / SOLAR ECLIPSE (Lunatone / Solrock): once per turn, if the partner is in play, change this
# Pokemon's type until the end of your turn.
func power_ex2_eclipse(pokemon: card_object, partner_name: String, new_type: String) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("ECLIPSE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("ECLIPSE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	if not _ex2_named_in_play(is_opponent, partner_name):
		await main.show_message("ECLIPSE REQUIRES " + partner_name.to_upper() + " IN PLAY!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	pokemon.set_effect("ex2_type_override", "end_of_own_turn", new_type)
	main.display_pokemon(is_opponent)
	await main.show_message(pokemon.metadata.get("name","").to_upper() + "'S TYPE IS NOW " + new_type.to_upper() + " UNTIL END OF TURN!")
	if main._should_bail(): return

# FAN AWAY (Shiftry): once per turn, flip a coin; if heads, return 1 Energy attached to the
# Defending Pokemon to your opponent's hand.
func power_ex2_fan_away(shiftry: card_object) -> void:
	var is_opponent = shiftry.is_owner_opp(main)
	if is_power_blocked_by_status(shiftry):
		await main.show_message("FAN AWAY IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if shiftry.power_used_this_turn:
		await main.show_message("FAN AWAY ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	shiftry.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! FAN AWAY HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var defending = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defending == null or defending.attached_energies.is_empty():
		await main.show_message("HEADS! BUT THE DEFENDING POKEMON HAS NO ENERGY!")
		if main._should_bail(): return
		return
	var target_is_opp = not is_opponent
	if main.card_ops.energy_removal_blocked(defending, target_is_opp, is_opponent):
		return
	var chosen = await main.attack_effects.r3_pick_defender_energy(defending, is_opponent, "FAN AWAY: RETURN AN ENERGY TO YOUR OPPONENT'S HAND")
	if main._should_bail(): return
	if chosen == null: return
	var _fr1: Dictionary = main.card_ops.capture_rect(chosen, "attached", not (is_opponent))
	defending.attached_energies.erase(chosen)
	chosen.current_location = "hand"
	var opp_hand = main.player_hand if is_opponent else main.opponent_hand
	opp_hand.append(chosen)
	await main.card_ops.fly_card(chosen, "attached", "hand", not (is_opponent), -1, _fr1)
	main.display_active_pokemon_energies(target_is_opp)
	main.refresh_hand_display(target_is_opp)
	await main.show_message("HEADS! FAN AWAY RETURNED " + chosen.metadata.get("name","").to_upper() + " TO YOUR OPPONENT'S HAND!")
	if main._should_bail(): return

# CHAOS FLASH (Golduck): once per turn, if Golduck is your Active Pokemon, flip a coin; if heads,
# the Defending Pokemon is now Confused.
func power_ex2_chaos_flash(golduck: card_object) -> void:
	var is_opponent = golduck.is_owner_opp(main)
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if golduck != own_active:
		await main.show_message("CHAOS FLASH REQUIRES GOLDUCK TO BE ACTIVE!")
		if main._should_bail(): return
		return
	if is_power_blocked_by_status(golduck):
		await main.show_message("CHAOS FLASH IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if golduck.power_used_this_turn:
		await main.show_message("CHAOS FLASH ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	golduck.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! CHAOS FLASH HAD NO EFFECT!")
		if main._should_bail(): return
		return
	var defending = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defending != null:
		main.card_ops.apply_status(defending, "Confused", not is_opponent)
	await main.show_message("HEADS! THE DEFENDING POKEMON IS NOW CONFUSED!")
	if main._should_bail(): return

# HEALING WIND (Xatu): once per turn, remove 1 damage counter from each of your Active Pokemon.
func power_ex2_healing_wind(xatu: card_object) -> void:
	var is_opponent = xatu.is_owner_opp(main)
	if is_power_blocked_by_status(xatu):
		await main.show_message("HEALING WIND IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if xatu.power_used_this_turn:
		await main.show_message("HEALING WIND ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	xatu.power_used_this_turn = true
	for p in main.card_ops.get_active_pokemon(is_opponent):
		if p.current_hp < p.get_max_hp():
			p.current_hp = min(p.get_max_hp(), p.current_hp + 10)
			main.display_hp_circles_above_align(p, is_opponent)
	await main.show_message("HEALING WIND! REMOVED 1 DAMAGE COUNTER FROM EACH OF YOUR ACTIVE POKEMON!")
	if main._should_bail(): return

# ── EX6 passive damage-modifier bodies ─────────────────────────────────────────────────────────

# POWER GENE (Nidoking ex6-8): while a Nidoking is in play on the attacker's side, attacks by the
# Nidoran family (excluding Nidoking) do 10 more damage to the Defending Pokemon.
func _hook_ex6_power_gene(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null or defender == null:
		return damage
	if attacker.metadata.get("name","") not in ["Nidoran ♀", "Nidorina", "Nidoqueen", "Nidoran ♂", "Nidorino"]:
		return damage
	if defender != main.player_active_pokemon and defender != main.opponent_active_pokemon:
		return damage
	var atk_is_opp = (attacker == main.opponent_active_pokemon or attacker in main.opponent_bench)
	for p in main.card_ops.get_all_pokemon_in_play(atk_is_opp):
		if p.has_ability("Power Gene") and not is_power_blocked_by_status(p):
			modifiers.append("POWER GENE +10")
			return damage + 10
	return damage

# ENERGY PROTECTION (Metapod ex6-39): damage to Metapod is reduced by 10 for each Energy attached to
# Metapod (max 30).
func _hook_ex6_energy_protection(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if not defender.has_ability("Energy Protection") or is_power_blocked_by_status(defender):
		return damage
	var r = min(30, 10 * main.attack_effects.r4_energy_amount(defender))
	r = min(r, damage)
	if r > 0:
		modifiers.append("ENERGY PROTECTION -" + str(r))
	return damage - r

# MAGIC ODDS (Mr.
func _hook_ex6_magic_odds(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if not defender.has_ability("Magic Odds") or is_power_blocked_by_status(defender):
		return damage
	if damage in [10, 30, 50, 70, 90, 110, 130, 150, 170]:
		modifiers.append("MAGIC ODDS - DAMAGE PREVENTED")
		return 0
	return damage

# MAGIC EVENS (Mr.
func _hook_ex6_magic_evens(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if not defender.has_ability("Magic Evens") or is_power_blocked_by_status(defender):
		return damage
	if damage in [20, 40, 60, 80, 100, 120, 140, 160, 180]:
		modifiers.append("MAGIC EVENS - DAMAGE PREVENTED")
		return 0
	return damage

# ── EX2 passive bodies ─────────────────────────────────────────────────────────────────────────

# POISON PAYBACK (Cacturne / Cacnea): if this Pokemon is Active and damaged by an opponent's attack
# (even if KO'd), the Attacking Pokemon is now Poisoned.
func check_ex2_poison_payback(damaged_pokemon: card_object, attacker: card_object, is_damaged_opponent: bool) -> void:
	if damaged_pokemon == null or attacker == null:
		return
	if not damaged_pokemon.has_ability("Poison Payback"):
		return
	if is_power_blocked_by_status(damaged_pokemon):
		return
	main.card_ops.apply_status(attacker, "Poisoned", not is_damaged_opponent)
	await main.show_message(damaged_pokemon.metadata.get("name","").to_upper() + "'S POISON PAYBACK POISONED " + attacker.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# FIRE VEIL (Arcanine / Growlithe): if this Pokemon is Active and damaged by an opponent's attack
# (even if KO'd), the Attacking Pokemon is now Burned.
func check_ex2_fire_veil(damaged_pokemon: card_object, attacker: card_object, is_damaged_opponent: bool) -> void:
	if damaged_pokemon == null or attacker == null:
		return
	if not damaged_pokemon.has_ability("Fire Veil"):
		return
	if is_power_blocked_by_status(damaged_pokemon):
		return
	main.card_ops.apply_status(attacker, "Burned", not is_damaged_opponent)
	await main.show_message(damaged_pokemon.metadata.get("name","").to_upper() + "'S FIRE VEIL BURNED " + attacker.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# JAGGED STONE (Claw Fossil): if this is your Active and damaged by an opponent's attack (even if
# KO'd), put 1 damage counter on the Attacking Pokemon.
func check_ex2_jagged_stone(damaged_pokemon: card_object, attacker: card_object, is_damaged_opponent: bool) -> void:
	if damaged_pokemon == null or attacker == null:
		return
	if not damaged_pokemon.has_ability("Jagged Stone"):
		return
	if is_power_blocked_by_status(damaged_pokemon):
		return
	attacker.current_hp = max(0, attacker.current_hp - 10)
	var attacker_is_opp = not is_damaged_opponent
	main.display_hp_circles_above_align(attacker, attacker_is_opp)
	main.show_floating_label("-10", Vector2(1030, 300) if attacker_is_opp else Vector2(530, 300), Color.WHITE, true)
	await main.show_message(damaged_pokemon.metadata.get("name","").to_upper() + "'S JAGGED STONE PUT 1 DAMAGE COUNTER ON " + attacker.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# GLOWING SCREEN (Illumise): while Volbeat is in play on Illumise's side, damage to Illumise from
# Fighting and Darkness Pokemon is reduced by 30 (capped at 30 total).
func _hook_ex2_glowing_screen(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Glowing Screen"):
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	var defender_is_opp = defender.is_owner_opp(main)
	if not _ex2_named_in_play(defender_is_opp, "Volbeat"):
		return damage
	var atypes = attacker.get_effective_types()
	if "Fighting" not in atypes and "Darkness" not in atypes:
		return damage
	var r = min(damage, 30)
	modifiers.append("GLOWING SCREEN -" + str(r))
	return damage - r

# SAFEGUARD (Wobbuffet): prevent all effects of attacks, including damage, done by the opponent's
# Pokemon-ex.
func _hook_ex2_safeguard(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Safeguard"):
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if not main.is_ex_pokemon(attacker):
		return damage
	modifiers.append("SAFEGUARD (NO EFFECT FROM EX)")
	return 0

# PRIMAL VEIL (Armaldo): true if either side has an Active Armaldo with this body (blocks Supporters
# for BOTH players). Checked in the trainer play/validation gates.
func is_ex2_primal_veil_active() -> bool:
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if active != null and active.has_ability("Primal Veil") and not is_power_blocked_by_status(active):
			return true
	return false

# PRIMAL LOCK (Aerodactyl ex): true if the side OPPOSING `tool_player_is_opp` has Aerodactyl ex
# (with this body) in play — that player can't play Pokemon Tool cards.
func is_ex2_primal_lock_blocking(tool_player_is_opp: bool) -> bool:
	var blocker_side = not tool_player_is_opp
	for p in main.card_ops.get_all_pokemon_in_play(blocker_side):
		if p.has_ability("Primal Lock") and not is_power_blocked_by_status(p):
			return true
	return false

# Discards any Pokemon Tool cards attached to the opponent's Pokemon while Primal Lock is in play.
func apply_ex2_primal_lock_removal() -> void:
	for side in [false, true]:
		# `side` has Aerodactyl ex → strip tools from the OTHER side
		var has_lock = false
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.has_ability("Primal Lock") and not is_power_blocked_by_status(p):
				has_lock = true
				break
		if not has_lock:
			continue
		var victim_side = not side
		var discard = main.opponent_discard_pile if victim_side else main.player_discard_pile
		for p in main.card_ops.get_all_pokemon_in_play(victim_side):
			for ac in p.attached_cards.duplicate():
				if "Pokémon Tool" in ac.metadata.get("subtypes", []):
					var _fr1: Dictionary = main.card_ops.capture_rect(ac, "attached", victim_side)
					p.attached_cards.erase(ac)
					ac.current_location = "discard"
					discard.append(ac)
					await main.card_ops.fly_card(ac, "attached", "discard", victim_side, -1, _fr1)
					main.trainer_effects.display_attached_trainer_cards(victim_side)
					main.update_discard_pile_display(victim_side)
					await main.show_message("PRIMAL LOCK DISCARDED " + ac.metadata.get("name","").to_upper() + "!")
					if main._should_bail(): return

# ── CPU activation for ex2 active powers ─────────────────────────────────────────────────────────
func cpu_phase_ex2_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	# Baby Evolution: evolve whenever the CPU holds the evolution in hand.
	for baby in main.card_ops.get_all_pokemon_in_play(true):
		if baby.has_ability("Baby Evolution") and not baby.power_used_this_turn and not is_power_blocked(baby):
			var ability = baby.get_ability("Baby Evolution")
			var lo = ability.get("text","").to_lower()
			var p1 = lo.find("put ")
			var p2 = lo.find(" from your hand")
			if p1 != -1 and p2 != -1 and p2 > p1:
				var evo_names = _ex2_baby_evo_names(ability.get("text","").substr(p1 + 4, p2 - (p1 + 4)).strip_edges())
				var has_it = main.opponent_hand.any(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","").replace(" δ","").strip_edges() in evo_names)
				if has_it:
					await announce_cpu_power(baby, "Baby Evolution")
					if main._should_bail(): return
					await power_ex2_baby_evolution(baby)
					if main._should_bail(): return

	# Fan Away: disrupt whenever the Defending Pokemon has Energy attached.
	var shiftry = _find_cpu_pokemon_with_power("Fan Away")
	if shiftry != null and not shiftry.power_used_this_turn and not _cpu_power_locked(shiftry):
		if main.player_active_pokemon != null and not main.player_active_pokemon.attached_energies.is_empty():
			await announce_cpu_power(shiftry, "Fan Away")
			if main._should_bail(): return
			await cpu_ex2_fan_away(shiftry)
			if main._should_bail(): return

	# Chaos Flash: use whenever Golduck is the CPU's Active.
	var golduck = _find_cpu_pokemon_with_power("Chaos Flash")
	var cf_def = main.player_active_pokemon
	if golduck != null and main.opponent_active_pokemon == golduck and not golduck.power_used_this_turn and not _cpu_power_locked(golduck) and cf_def != null and cf_def.special_condition != "Confused":
		await announce_cpu_power(golduck, "Chaos Flash")
		if main._should_bail(): return
		await power_ex2_chaos_flash(golduck)
		if main._should_bail(): return

	# Healing Wind: use whenever an Active Pokemon is damaged.
	var xatu = _find_cpu_pokemon_with_power("Healing Wind")
	if xatu != null and not xatu.power_used_this_turn and not _cpu_power_locked(xatu):
		for p in main.card_ops.get_active_pokemon(true):
			if p.current_hp < p.get_max_hp():
				await announce_cpu_power(xatu, "Healing Wind")
				if main._should_bail(): return
				await power_ex2_healing_wind(xatu)
				break
		if main._should_bail(): return

# CPU Fan Away: pick the Defending Pokemon's most-plentiful Energy (choose_card with pool[0] default).
func cpu_ex2_fan_away(shiftry: card_object) -> void:
	await power_ex2_fan_away(shiftry)

######################################################################################################################################################
##################################################### EX3 (EX DRAGON) POWERS & BODIES ################################################################
######################################################################################################################################################
# Auto-handled by existing name-based machinery (no ex3 code needed):
#   Intimidating Fang (Salamence ex3-19) -> _hook_ex1_intimidating_fang (has_ability, -10)
#   Exoskeleton (Pineco ex3-71)          -> _FLAT_REDUCTION_BODY_NAMES flat reduction (reads -10 from text)
#   Conductivity (Ampharos ex ex3-89)    -> check_neo4_conductivity (has_ability, +1 counter on opponent attach)
#   Toxic Gas (Muk ex ex3-96)            -> is_toxic_gas_active() (has_ability "Toxic Gas")
#   Sand Guard / Energy Guard / Buffer Piece -> damage-modifier hooks (see _register_all_power_hooks)
#   Thick Skin (Roselia ex3-9)           -> Card_Ops.apply_status name block
#   Submerge (Whiscash ex3-48)           -> Card_Ops.apply_bench_damage guard
#   Levitate (Vibrava ex3-46)            -> get_retreat_cost self-reduction
#   Chain of Events (Minun/Plusle)       -> double-battle-only Poké-Body; structural no-op in single battles
func _register_ex3_powers() -> void:
	_power_dispatch["Dragon Wind"]    = func(p): await power_ex3_dragon_wind(p)
	_power_dispatch["Magnetic Field"] = func(p): await power_ex3_magnetic_field(p)
	_power_dispatch["Call for Power"] = func(p): await power_ex3_call_for_power(p)

# POWER PINCHERS (Crawdaunt ex3-3, Poké-Body): while Crawdaunt is your Active Pokemon, your attacks
# do +10 damage to the Defending Pokemon.
func _hook_ex3_power_pinchers(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or attacker == null or defender == null:
		return damage
	var atk_is_opp = attacker.is_owner_opp(main)
	var own_active = main.opponent_active_pokemon if atk_is_opp else main.player_active_pokemon
	if own_active == null or not own_active.has_ability("Power Pinchers"):
		return damage
	if is_power_blocked_by_status(own_active):
		return damage
	return damage

# Power Pinchers bonus for the pre-W/R step (main.calculate_final_damage): +10 when the attacker is its side's Active
# and that Active is a Crawdaunt with the Body.
func ex3_power_pinchers_bonus(attacker: card_object) -> int:
	if attacker == null: return 0
	var own_active = main.opponent_active_pokemon if attacker.is_owner_opp(main) else main.player_active_pokemon
	if attacker != own_active or not own_active.has_ability("Power Pinchers") or is_power_blocked_by_status(own_active):
		return 0
	return 10

# WONDER GUARD (Shedinja ex3-11, Poké-Body): prevent all damage done to Shedinja by the opponent's
# Evolved Pokemon and Pokemon-ex.
func _hook_ex3_wonder_guard(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Wonder Guard"):
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if (not main.is_basic_pokemon(attacker)) or main.is_ex_pokemon(attacker):
		modifiers.append("WONDER GUARD")
		return 0
	return damage

# DRAGON WIND (Salamence ex3-10, Poké-Power): once per turn, gust up 1 of your opponent's Benched
# Pokemon into the Active spot (you choose which Benched Pokemon).
func power_ex3_dragon_wind(salamence: card_object) -> void:
	var is_opponent = salamence.is_owner_opp(main)
	if is_power_blocked_by_status(salamence):
		await main.show_message("DRAGON WIND IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if salamence.power_used_this_turn:
		await main.show_message("DRAGON WIND ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if salamence != own_active:
		await main.show_message("DRAGON WIND ONLY WORKS WHILE SALAMENCE IS ACTIVE!")
		if main._should_bail(): return
		return
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	if opp_bench.is_empty():
		await main.show_message("DRAGON WIND: OPPONENT HAS NO BENCHED POKEMON!")
		if main._should_bail(): return
		return
	salamence.power_used_this_turn = true
	var eff = {"type": "force_switch", "target": "defender", "chooser": "attacker", "flip": "none"}
	await main.attack_effects.apply_force_switch(eff, is_opponent)
	if main._should_bail(): return

func cpu_ex3_dragon_wind(salamence: card_object, pick: card_object) -> void:
	if main.player_bench.is_empty() or pick == null or pick not in main.player_bench:
		return
	salamence.power_used_this_turn = true
	await main.show_message("DRAGON WIND! " + pick.metadata.get("name","").to_upper() + " IS DRAGGED INTO THE ACTIVE SPOT!")
	if main._should_bail(): return
	await main.attack_effects._force_bench_to_active(pick, true)

func _r4_cpu_power_gust_pick(user: card_object) -> card_object:
	var pa = main.player_active_pokemon
	if pa == null or main.player_bench.is_empty() or main.attack_effects.active_switch_locked(false):
		return null
	return main.attack_effects.r4_cpu_gust_choice(user, pa, main.player_bench, main.attack_effects.r4_best_payable_damage(user))

# MAGNETIC FIELD (Magneton ex3-17, Poké-Power): once per turn, if you have basic Energy in your
# discard pile, discard 1 card from your hand, then take up to 2 basic Energy from your discard pile
# into your hand (not the card you just discarded).
func power_ex3_magnetic_field(magneton: card_object) -> void:
	var is_opponent = magneton.is_owner_opp(main)
	if is_power_blocked_by_status(magneton):
		await main.show_message("MAGNETIC FIELD IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if magneton.power_used_this_turn:
		await main.show_message("MAGNETIC FIELD ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var hand = main.player_hand if not is_opponent else main.opponent_hand
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var basics = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
	if basics.is_empty():
		await main.show_message("MAGNETIC FIELD: NO BASIC ENERGY IN YOUR DISCARD PILE!")
		if main._should_bail(): return
		return
	if hand.is_empty():
		await main.show_message("MAGNETIC FIELD: NO CARDS IN HAND TO DISCARD!")
		if main._should_bail(): return
		return
	var to_discard = await main.card_ops.prompt_select_card(hand, "MAGNETIC FIELD", "Choose a card from your hand to discard", "DISCARD", false)
	if main._should_bail(): return
	if to_discard == null: return
	magneton.power_used_this_turn = true
	hand.erase(to_discard)
	main.refresh_hand_display(is_opponent)
	await main.card_ops.send_to_discard(to_discard, is_opponent, true)
	if main._should_bail(): return
	var moved = 0
	var mf_picks: Array = await main.card_ops.prompt_select_cards(
		discard.filter(func(c): return c != to_discard and c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", [])),
		0, 2, "MAGNETIC FIELD", "Choose up to 2 basic Energy from your discard pile", "TAKE")
	if main._should_bail(): return
	for chosen in mf_picks:
		await main.card_ops.recover_to_hand(chosen, is_opponent)
		if main._should_bail(): return
		moved += 1
	await main.show_message("MAGNETIC FIELD! RECOVERED " + str(moved) + " BASIC ENERGY TO HAND!")
	if main._should_bail(): return

func cpu_ex3_magnetic_field(magneton: card_object) -> void:
	var discard = main.opponent_discard_pile
	var basics = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
	if basics.is_empty() or main.opponent_hand.is_empty():
		return
	var mf_low = main.trainer_effects.cpu_get_discard_priority(main.opponent_hand, 1)
	var to_discard = mf_low[0] if not mf_low.is_empty() else main.opponent_hand[0]
	magneton.power_used_this_turn = true
	await main.show_message("MAGNETIC FIELD! THE OPPONENT DISCARDS A CARD TO TAKE BACK UP TO 2 BASIC ENERGY!")
	if main._should_bail(): return
	main.opponent_hand.erase(to_discard)
	main.refresh_hand_display(true)
	await main.card_ops.send_to_discard(to_discard, true, true)
	if main._should_bail(): return
	var moved = 0
	for i in range(2):
		var pool = discard.filter(func(c): return c != to_discard and c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
		if pool.is_empty(): break
		await main.card_ops.recover_to_hand(main.attack_effects._r3_cpu_needed_energy(pool, null), true)
		if main._should_bail(): return
		moved += 1

# CALL FOR POWER (Dragonite ex ex3-90, Poké-Power): as often as you like, move an Energy attached to
# 1 of your Pokemon to Dragonite ex.
func power_ex3_call_for_power(dragonite: card_object) -> void:
	var is_opponent = dragonite.is_owner_opp(main)
	if is_power_blocked_by_status(dragonite):
		await main.show_message("CALL FOR POWER IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	while true:
		var sources: Array = []
		for p in main.card_ops.get_all_pokemon_in_play(is_opponent):
			if p == dragonite:
				continue
			for e in p.attached_energies:
				sources.append({"pokemon": p, "energy": e})
		if sources.is_empty():
			await main.show_message("CALL FOR POWER: NO ENERGY TO MOVE!")
			if main._should_bail(): return
			return
		# Present the source Pokemon that still have Energy; move all of the chosen one's Energy is
		# too coarse, so choose an individual Energy card from a flat pool.
		var energy_pool: Array = []
		for s in sources:
			energy_pool.append(s["energy"])
		var chosen = await main.card_ops.choose_card(energy_pool, is_opponent, "CALL FOR POWER", "Choose an Energy to move to Dragonite ex (cancel to stop)", "MOVE", true)
		if main._should_bail(): return
		if chosen == null:
			break
		# Find and detach it from its current holder, then attach to Dragonite ex.
		for s in sources:
			if s["energy"] == chosen:
				s["pokemon"].attached_energies.erase(chosen)
				break
		chosen.current_location = "attached"
		dragonite.attached_energies.append(chosen)
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(is_opponent)
		main.display_pokemon(is_opponent)
	await main.show_message("CALL FOR POWER! MOVED ENERGY TO DRAGONITE EX!")
	if main._should_bail(): return

func cpu_ex3_call_for_power(dragonite: card_object) -> void:
	# Now it moves only what Dragonite ex still needs for its strongest attack, one card at a time, each from where
	# it is least needed, never one another Pokemon's attack depends on — and only while Dragonite ex is the Active.
	var moved = 0
	if dragonite != main.opponent_active_pokemon:
		return
	var tried: Array = []
	for _guard in range(12):
		var need_atk: Dictionary = {}
		var need_dmg := -1
		for at in dragonite.metadata.get("attacks", []):
			if main.cpu_ai.get_unmet_energy_count(at, dragonite) > 0 and main.attack_effects.parse_attack_base_damage(at) > need_dmg:
				need_dmg = main.attack_effects.parse_attack_base_damage(at)
				need_atk = at
		if need_atk.is_empty(): break
		var before = main.cpu_ai.get_unmet_energy_count(need_atk, dragonite)
		var best_e: card_object = null
		var best_p: card_object = null
		var best_v := INF
		for p in main.card_ops.get_all_pokemon_in_play(true):
			if p == dragonite: continue
			for e in p.attached_energies:
				if e in tried: continue
				var v: float = main.cpu_ai.cpu_own_energy_value(p, e)
				if v >= 1000.0: continue
				if v < best_v:
					best_v = v
					best_e = e
					best_p = p
		if best_e == null: break
		best_p.attached_energies.erase(best_e)
		dragonite.attached_energies.append(best_e)
		if main.cpu_ai.get_unmet_energy_count(need_atk, dragonite) >= before:
			# didn't help this attack — put it back and try another card
			dragonite.attached_energies.erase(best_e)
			best_p.attached_energies.append(best_e)
			tried.append(best_e)
			continue
		best_e.current_location = "attached"
		moved += 1
	if moved > 0:
		await main.show_message("CALL FOR POWER! " + str(moved)
			+ (" ENERGY WAS" if moved == 1 else " ENERGY WERE") + " MOVED TO "
			+ dragonite.metadata.get("name","").to_upper() + "!")
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(true)
		main.display_pokemon(true)

# LOOSE SHELL (Ninjask ex3-18, Poké-Power): when Ninjask evolves from hand, you may search your deck
# for Shedinja and put it onto your Bench (treated as a Basic).
func trigger_ex3_loose_shell(ninjask: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(ninjask) or is_toxic_gas_active() or main.goop_gas_active:
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.size() >= main.get_max_bench_size():
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var shedinjas = deck.filter(func(c): return c.metadata.get("name","") == "Shedinja")
	if shedinjas.is_empty():
		return
	var do_it = true
	if not is_opponent:
		do_it = await main.trainer_effects.gym1_prompt_yes_no(ninjask, "LOOSE SHELL", "Search your deck for Shedinja and put it on your Bench?", "YES", "NO")
		if main._should_bail(): return
	if not do_it:
		return
	var shedinja = shedinjas[0]
	deck.erase(shedinja)
	shedinja.current_hp = shedinja.get_max_hp()
	main.card_ops.place_on_bench(shedinja, is_opponent)
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	main.display_pokemon(is_opponent)
	await main.show_message("LOOSE SHELL! PUT SHEDINJA ONTO THE BENCH!")
	if main._should_bail(): return

# CPU activation for the ex3 active Poké-Powers.
func cpu_phase_ex3_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	var salamence = _find_cpu_pokemon_with_power("Dragon Wind")
	if salamence != null and main.opponent_active_pokemon == salamence and not salamence.power_used_this_turn and not _cpu_power_locked(salamence):
		var dw_pick = _r4_cpu_power_gust_pick(salamence)
		if dw_pick != null:
			await announce_cpu_power(salamence, "Dragon Wind")
			if main._should_bail(): return
			await cpu_ex3_dragon_wind(salamence, dw_pick)
			if main._should_bail(): return

	var magneton = _find_cpu_pokemon_with_power("Magnetic Field")
	if magneton != null and not magneton.power_used_this_turn and not _cpu_power_locked(magneton):
		await announce_cpu_power(magneton, "Magnetic Field")
		if main._should_bail(): return
		await cpu_ex3_magnetic_field(magneton)
		if main._should_bail(): return

	var dragonite = _find_cpu_pokemon_with_power("Call for Power")
	if dragonite != null and not _cpu_power_locked(dragonite) and dragonite == main.opponent_active_pokemon \
			and dragonite.metadata.get("attacks", []).any(func(at): return main.cpu_ai.get_unmet_energy_count(at, dragonite) > 0):
		await announce_cpu_power(dragonite, "Call for Power")
		if main._should_bail(): return
		await cpu_ex3_call_for_power(dragonite)
		if main._should_bail(): return

######################################################################################################################################################
################################### EX4 (TEAM MAGMA VS TEAM AQUA) POWERS & BODIES ####################################################################
######################################################################################################################################################
func _register_ex4_powers() -> void:
	_power_dispatch["Power Shift"]     = func(p): await power_ex4_energy_move(p, "Team Aqua", -1)
	_power_dispatch["Magma Switch"]    = func(p): await power_ex4_energy_move(p, "Team Magma", 1)
	_power_dispatch["Overheat"]        = func(p): await power_ex4_overheat(p)
	_power_dispatch["Auxiliary Light"] = func(p): await power_ex4_auxiliary_light(p)
	_power_dispatch["Call for Help"]   = func(p): await power_ex4_call_for_help(p)

# ── Passive bodies ──────────────────────────────────────────────────────────

# POWER SAVER (Kyogre ex4-3 / Groudon ex4-9, Poké-Body): as long as the number of Pokemon in play
# (both sides) with this Team's name is 3 or less, the holder can't attack.
func check_power_saver_blocks_attack(card: card_object) -> bool:
	if card == null or not card.has_ability("Power Saver"):
		return false
	if is_power_blocked(card):
		return false
	var team = "Team Aqua" if "Team Aqua" in card.metadata.get("name","") else "Team Magma"
	var count = 0
	for p in main.card_ops.get_all_pokemon_in_play(false):
		if team in p.metadata.get("name",""): count += 1
	for p in main.card_ops.get_all_pokemon_in_play(true):
		if team in p.metadata.get("name",""): count += 1
	return count <= 3

# SHELL RETREAT (Squirtle ex4-46, Poké-Body): while Squirtle has any Energy attached, damage done to
# it by an opponent's attack is reduced by 10 (after Weakness/Resistance).
func _hook_ex4_shell_retreat(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if not defender.has_ability("Shell Retreat"):
		return damage
	if is_power_blocked_by_status(defender):
		return damage
	if defender.attached_energies.is_empty():
		return damage
	modifiers.append("SHELL RETREAT -10")
	return max(0, damage - 10)

# ── Active powers ───────────────────────────────────────────────────────────

func _ex4_energy_pool(p: card_object, basic_only: bool) -> Array:
	if not basic_only:
		return p.attached_energies.duplicate()
	return p.attached_energies.filter(func(e): return "Basic" in e.metadata.get("subtypes", []))

# Moves up to `max_n` cards (-1 = no limit), one at a time: each from a `sources` Pokemon (Energy that Pokemon doesn't
# need — value < 1000) to the Pokemon whose attacks it brings closest to payable (the Active first).
func _r4_min_unmet(p: card_object) -> int:
	var m := 99
	for at in p.metadata.get("attacks", []):
		m = min(m, main.cpu_ai.get_unmet_energy_count(at, p))
	return m

func r4_cpu_plan_energy_moves(sources: Array, pool_fn: Callable, max_n: int, same_source: bool = false, dests: Array = [], same_dest: bool = false) -> Array:
	var moves: Array = []
	var mine = dests if not dests.is_empty() else main.card_ops.get_all_pokemon_in_play(true)
	var locked_src: card_object = null
	var locked_dst: card_object = null
	for _i in range(max_n if max_n > 0 else 8):
		var best := {}
		var best_s := -INF
		for src in sources:
			if locked_src != null and src != locked_src: continue
			for e in pool_fn.call(src):
				if main.cpu_ai.cpu_own_energy_value(src, e) >= 1000.0: continue
				for dst in mine:
					if dst == src: continue
					if locked_dst != null and dst != locked_dst: continue
					var before = _r4_min_unmet(dst)
					if before <= 0 or before >= 99: continue
					src.attached_energies.erase(e)
					dst.attached_energies.append(e)
					var after = _r4_min_unmet(dst)
					dst.attached_energies.erase(e)
					src.attached_energies.append(e)
					if after >= before: continue
					var s: float = float(before - after) * 50.0 + (100.0 if dst == main.opponent_active_pokemon else 0.0) - main.cpu_ai.cpu_own_energy_value(src, e)
					if s > best_s:
						best_s = s
						best = {"e": e, "from": src, "to": dst}
		if best.is_empty(): break
		best["from"].attached_energies.erase(best["e"])
		best["to"].attached_energies.append(best["e"])
		best["e"].current_location = "attached"
		moves.append(best)
		if same_source: locked_src = best["from"]
		if same_dest: locked_dst = best["to"]
	return moves

# POWER SHIFT (Manectric ex4-4) / MAGMA SWITCH (Claydol ex4-8): move Energy from one of your Team Pokemon to another
# of your Pokemon.
func power_ex4_energy_move(pokemon: card_object, team: String, max_move: int) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("THIS POWER IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("THIS POWER WAS ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var basic_only = (max_move == -1)
	if is_opponent:
		var cpu_src = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return team in p.metadata.get("name",""))
		var cpu_moves = r4_cpu_plan_energy_moves(cpu_src, func(p): return _ex4_energy_pool(p, basic_only), max_move, true, [], true)
		if cpu_moves.is_empty(): return
		pokemon.power_used_this_turn = true
		for i in range(cpu_moves.size() - 1, -1, -1):
			cpu_moves[i]["to"].attached_energies.erase(cpu_moves[i]["e"])
			cpu_moves[i]["from"].attached_energies.append(cpu_moves[i]["e"])
		for m in cpu_moves:
			var pm_r: Dictionary = main.card_ops.capture_rect(m["e"], "attached", true)
			m["from"].attached_energies.erase(m["e"])
			m["to"].attached_energies.append(m["e"])
			await main.card_ops.fly_attach(m["e"], "attached", pm_r)
			if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_pokemon(true)
		main.display_active_pokemon_energies(true)
		await main.show_message("MOVED " + str(cpu_moves.size()) + " ENERGY TO " + cpu_moves[0]["to"].metadata.get("name","").to_upper() + "!")
		return
	var mine = main.card_ops.get_all_pokemon_in_play(false)
	var sources = mine.filter(func(p): return (team in p.metadata.get("name","")) and _ex4_energy_pool(p, basic_only).size() > 0)
	if sources.is_empty():
		await main.show_message("NO ENERGY AVAILABLE TO MOVE!")
		if main._should_bail(): return
		return
	var source: card_object
	if sources.size() == 1:
		source = sources[0]
	else:
		source = await main.card_ops.choose_card(sources, false, "MOVE ENERGY", "Choose the Pokemon to move Energy FROM", "SELECT", false)
		if main._should_bail(): return
		if source == null: return
	var dests = mine.filter(func(p): return p != source)
	if dests.is_empty():
		await main.show_message("NO OTHER POKEMON TO MOVE ENERGY TO!")
		if main._should_bail(): return
		return
	var dest = await main.card_ops.choose_card(dests, false, "MOVE ENERGY", "Choose the Pokemon to move Energy TO", "SELECT", false)
	if main._should_bail(): return
	if dest == null: return
	var pool = _ex4_energy_pool(source, basic_only)
	var to_move: Array = []
	if max_move == 1:
		var e = pool[0] if pool.size() == 1 else await main.card_ops.choose_card(pool, false, "MOVE ENERGY", "Choose an Energy to move", "SELECT", false)
		if main._should_bail(): return
		if e == null: return
		to_move = [e]
	else:
		to_move = await main.card_ops.prompt_select_cards(pool, 0, pool.size(), "POWER SHIFT", "Choose any number of basic Energy to move", "MOVE")
		if main._should_bail(): return
		if to_move.is_empty(): return
	pokemon.power_used_this_turn = true
	for e in to_move:
		var _emr_12653: Dictionary = main.card_ops.capture_rect(e, "attached", false)
		source.attached_energies.erase(e)
		dest.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "attached", _emr_12653)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
	main.display_pokemon(false)
	main.display_active_pokemon_energies(false)
	await main.show_message("MOVED " + str(to_move.size()) + " ENERGY TO " + dest.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# OVERHEAT (Camerupt ex4-19): once per turn, take a basic Energy from your discard and attach it to
# Camerupt; put 2 damage counters on Camerupt.
func power_ex4_overheat(camerupt: card_object) -> void:
	var is_opponent = camerupt.is_owner_opp(main)
	if is_power_blocked_by_status(camerupt):
		await main.show_message("OVERHEAT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if camerupt.power_used_this_turn:
		await main.show_message("OVERHEAT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var basics = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
	if basics.is_empty():
		await main.show_message("OVERHEAT: NO BASIC ENERGY IN YOUR DISCARD PILE!")
		if main._should_bail(): return
		return
	var chosen: card_object
	if is_opponent:
		chosen = main.attack_effects._r3_cpu_needed_energy(basics, camerupt)
	else:
		chosen = await main.card_ops.choose_card(basics, false, "OVERHEAT", "Choose a basic Energy to attach to Camerupt", "ATTACH", false)
		if main._should_bail(): return
		if chosen == null: return
	camerupt.power_used_this_turn = true
	discard.erase(chosen)
	chosen.current_location = "attached"
	camerupt.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	camerupt.current_hp = max(0, camerupt.current_hp - 20)
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(is_opponent)
	main.display_hp_circles_above_align(camerupt, is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("OVERHEAT! ATTACHED AN ENERGY AND PUT 2 DAMAGE COUNTERS ON CAMERUPT!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

func cpu_ex4_overheat(camerupt: card_object) -> void:
	var discard = main.opponent_discard_pile
	var basics = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
	if basics.is_empty():
		return
	await power_ex4_overheat(camerupt)

# Overheat / Auxiliary Light cost 2 damage counters. The CPU used them every turn while HP > 20; now only
# while the holder still needs Energy for an attack and keeps PSY_SHADOW_CPU_HP_MARGIN HP spare.
func _r4_cpu_self_charge_ok(p: card_object) -> bool:
	return p != null and p.current_hp > 20 + PSY_SHADOW_CPU_HP_MARGIN and _r4_min_unmet(p) > 0 and _r4_min_unmet(p) < 99

# AUXILIARY LIGHT (Lanturn ex4-28): once per turn, attach a basic Energy from your hand to Lanturn;
# put 2 damage counters on Lanturn.
func power_ex4_auxiliary_light(lanturn: card_object) -> void:
	var is_opponent = lanturn.is_owner_opp(main)
	if is_power_blocked_by_status(lanturn):
		await main.show_message("AUXILIARY LIGHT IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if lanturn.power_used_this_turn:
		await main.show_message("AUXILIARY LIGHT ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var basics = hand.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
	if basics.is_empty():
		await main.show_message("AUXILIARY LIGHT: NO BASIC ENERGY IN YOUR HAND!")
		if main._should_bail(): return
		return
	var chosen: card_object
	if is_opponent:
		chosen = main.attack_effects._r3_cpu_needed_energy(basics, lanturn)
	else:
		chosen = await main.card_ops.choose_card(basics, false, "AUXILIARY LIGHT", "Choose a basic Energy to attach to Lanturn", "ATTACH", false)
		if main._should_bail(): return
		if chosen == null: return
	lanturn.power_used_this_turn = true
	var _atr_12688: Dictionary = main.card_ops.capture_rect_any(chosen)
	hand.erase(chosen)
	chosen.current_location = "attached"
	lanturn.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "hand", _atr_12688)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	lanturn.current_hp = max(0, lanturn.current_hp - 20)
	main.refresh_hand_display(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(is_opponent)
	main.display_hp_circles_above_align(lanturn, is_opponent)
	await main.show_message("AUXILIARY LIGHT! ATTACHED AN ENERGY AND PUT 2 DAMAGE COUNTERS ON LANTURN!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

func cpu_ex4_auxiliary_light(lanturn: card_object) -> void:
	var basics = main.opponent_hand.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
	if basics.is_empty():
		return
	await power_ex4_auxiliary_light(lanturn)

# CALL FOR HELP (Mightyena ex4-37): once per turn, if Mightyena is your Active Pokemon, search your
# deck for a Team Magma Pokemon and put it into your hand.
func power_ex4_call_for_help(mightyena: card_object) -> void:
	var is_opponent = mightyena.is_owner_opp(main)
	if is_power_blocked_by_status(mightyena):
		await main.show_message("CALL FOR HELP IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if mightyena.power_used_this_turn:
		await main.show_message("CALL FOR HELP ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var own_active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if mightyena != own_active:
		await main.show_message("CALL FOR HELP ONLY WORKS WHILE MIGHTYENA IS ACTIVE!")
		if main._should_bail(): return
		return
	mightyena.power_used_this_turn = true
	var found = await main.card_ops.search_deck_to_hand(is_opponent, func(c): return c.metadata.get("supertype","") == "Pokémon" and "Team Magma" in c.metadata.get("name",""), "CALL FOR HELP: CHOOSE A TEAM MAGMA POKEMON", 1)
	if main._should_bail(): return
	await main.show_message("CALL FOR HELP! ADDED " + str(found.size()) + " POKEMON TO HAND!")
	if main._should_bail(): return

func cpu_ex4_call_for_help(mightyena: card_object) -> void:
	await power_ex4_call_for_help(mightyena)

func cpu_phase_ex4_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	var camerupt = _find_cpu_pokemon_with_power("Overheat")
	if camerupt != null and not camerupt.power_used_this_turn and not _cpu_power_locked(camerupt) and _r4_cpu_self_charge_ok(camerupt) \
			and main.opponent_discard_pile.any(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", [])):
		await announce_cpu_power(camerupt, "Overheat")
		if main._should_bail(): return
		await cpu_ex4_overheat(camerupt)
		if main._should_bail(): return

	var lanturn = _find_cpu_pokemon_with_power("Auxiliary Light")
	if lanturn != null and not lanturn.power_used_this_turn and not _cpu_power_locked(lanturn) and _r4_cpu_self_charge_ok(lanturn) \
			and main.opponent_hand.any(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", [])):
		await announce_cpu_power(lanturn, "Auxiliary Light")
		if main._should_bail(): return
		await cpu_ex4_auxiliary_light(lanturn)
		if main._should_bail(): return

	for ps in [["Power Shift", "Team Aqua", -1], ["Magma Switch", "Team Magma", 1]]:
		var mover = _find_cpu_pokemon_with_power(ps[0])
		if mover == null or mover.power_used_this_turn or _cpu_power_locked(mover): continue
		var srcs = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return ps[1] in p.metadata.get("name",""))
		var bo: bool = ps[2] == -1
		var want := false
		for s in srcs:
			for e in _ex4_energy_pool(s, bo):
				if main.cpu_ai.cpu_own_energy_value(s, e) < 1000.0: want = true
		if not want: continue
		# dry run: is there a move that helps?
		var trial = r4_cpu_plan_energy_moves(srcs, func(p): return _ex4_energy_pool(p, bo), 1, true)
		if trial.is_empty(): continue
		trial[0]["to"].attached_energies.erase(trial[0]["e"])
		trial[0]["from"].attached_energies.append(trial[0]["e"])
		await announce_cpu_power(mover, ps[0])
		if main._should_bail(): return
		await power_ex4_energy_move(mover, ps[1], ps[2])
		if main._should_bail(): return

	var mightyena = _find_cpu_pokemon_with_power("Call for Help")
	if mightyena != null and main.opponent_active_pokemon == mightyena and not mightyena.power_used_this_turn and not _cpu_power_locked(mightyena):
		await announce_cpu_power(mightyena, "Call for Help")
		if main._should_bail(): return
		await cpu_ex4_call_for_help(mightyena)
		if main._should_bail(): return

# ══════════════════════════════════════════════════════════════════════════════
#  EX5 (EX Hidden Legends) — Poké-Powers & Poké-Bodies
#  Auto-working by existing name-based machinery (no ex5 code needed):
#    Strikes Back (Machoke ex5-41)   -> check_strikes_back
#    Safeguard (Ninetales ex5-22)    -> _hook_ex2_safeguard (damage from ex -> 0)
#    Deep Sleep (Relicanth ex5-24)   -> is_deep_sleep_active() + process_status_between_turns
#    Exoskeleton (Clamperl ex5-58 / Registeel ex ex5-99) -> _FLAT_REDUCTION_BODY_NAMES
#    Levitate (Beldum ex5-28 / Metang ex5-44) -> get_retreat_cost
#    Primal Pull (Claydol ex5-2) -> is_ex5_primal_pull_active() consulted in CPU_AI.get_unmet_energy_count
# ══════════════════════════════════════════════════════════════════════════════
func _register_ex5_powers() -> void:
	_power_dispatch["Metal Juncture"]        = func(p): await power_ex5_metal_juncture(p)
	_power_dispatch["Crush Draw"]            = func(p): await power_ex5_crush_draw(p)
	_power_dispatch["Heal Dance"]            = func(p): await power_ex5_heal_dance(p)
	_power_dispatch["Magnetic Call"]         = func(p): await power_ex5_magnetic_call(p)
	_power_dispatch["Temperamental Weather"] = func(p): await power_ex5_temperamental_weather(p)

# ── Passive damage-modifier bodies ────────────────────────────────────────────

# CRUST (Pinsir ex5-13): damage from the opponent's Basic Pokemon is reduced by 30 (after W/R).
func _hook_ex5_crust(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Crust") or is_power_blocked_by_status(defender):
		return damage
	if "Basic" in attacker.metadata.get("subtypes", []):
		# Read the reduction from the ability text (ex5 Regirock = 30, ex7 Heracross = 20).
		var red = 30
		for ab in defender.metadata.get("abilities", []):
			if ab.get("name","") == "Crust":
				var r = main.attack_effects.extract_number_before(ab.get("text","").to_lower(), "reduced by")
				if r > 0: red = r
				break
		modifiers.append("CRUST -" + str(red))
		return max(0, damage - red)
	return damage

# ICE WALL (Glalie ex5-34): damage from an attacker with any Special Energy attached is reduced by 40.
func _hook_ex5_ice_wall(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Ice Wall") or is_power_blocked_by_status(defender):
		return damage
	for e in attacker.attached_energies:
		if "Special" in e.metadata.get("subtypes", []):
			modifiers.append("ICE WALL -40")
			return max(0, damage - 40)
	return damage

# CORE GUARD (Staryu ex5-75): while a Psychic Energy is attached to Staryu, damage is reduced by 10.
func _hook_ex5_core_guard(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if not defender.has_ability("Core Guard") or is_power_blocked_by_status(defender):
		return damage
	for e in defender.attached_energies:
		if "Psychic" in main.get_energy_provided_by_card(e):
			modifiers.append("CORE GUARD -10")
			return max(0, damage - 10)
	return damage

# OVERZEALOUS (Machamp ex5-9): while the opponent has any Pokemon-ex in play, Machamp's attacks do 30
# more damage to the Defending Pokemon.
func _hook_ex5_overzealous(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or attacker == null or defender == null:
		return damage
	if not attacker.has_ability("Overzealous") or is_power_blocked_by_status(attacker):
		return damage
	var attacker_is_opp = attacker.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(not attacker_is_opp):
		if main.is_ex_pokemon(p):
			modifiers.append("OVERZEALOUS +30")
			return damage + 30
	return damage

# SILVER WIND (Masquerain ex5-20): the marked Defending Pokemon takes 30 more from attacks during the
# marker's window (set by the Silver Wind attack; cleared at end of the opponent's turn).
func _hook_ex5_silver_wind(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null:
		return damage
	if defender.has_effect("ex5_silver_wind"):
		var sw = defender.get_effect_data("ex5_silver_wind")
		var sw_turn: int = int(sw.get("turn", main.turn_number - 2)) if sw is Dictionary else main.turn_number - 2
		if main.turn_number > sw_turn + 2:
			defender.clear_effect("ex5_silver_wind")
			return damage
		if main.turn_number == sw_turn + 2:
			var bonus: int = int(sw.get("bonus", 30)) if sw is Dictionary else 30
			modifiers.append("SILVER WIND +" + str(bonus))
			return damage + bonus
	return damage

# ── Passive body helpers wired into core hooks ────────────────────────────────

# MARK OF ANTIQUITY (Groudon ex ex5-93 / Kyogre ex ex5-94): while this is a side's Active Pokemon,
# each player's Kyogre ex / Groudon ex / Rayquaza ex can't attack (per the holder's ability text).
func check_ex5_mark_of_antiquity_blocks_attack(card: card_object) -> bool:
	if card == null:
		return false
	var cname = card.metadata.get("name", "")
	if cname not in ["Kyogre ex", "Groudon ex", "Rayquaza ex"]:
		return false
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if active == null or active == card: continue
		if active.has_ability("Mark of Antiquity") and not is_power_blocked_by_status(active):
			var ab = active.get_ability("Mark of Antiquity")
			if ab != null and cname.to_lower() in ab.get("text","").to_lower():
				return true
	return false

# POWER DIFFUSION (Rhydon ex5-46): while Rhydon is a side's Active Pokemon, prevent all attack damage
# to that side's Benched Pokemon.
func is_ex5_power_diffusion_active(bench_owner_is_opp: bool) -> bool:
	var active = main.opponent_active_pokemon if bench_owner_is_opp else main.player_active_pokemon
	if active == null: return false
	return active.has_ability("Power Diffusion") and not is_power_blocked_by_status(active)

# FREEFLOATING (Tentacool ex5-77): Retreat Cost is 0 while NO Energy is attached.
func is_ex5_freefloating_free(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if not pokemon.has_ability("Freefloating") or is_power_blocked_by_status(pokemon): return false
	return pokemon.attached_energies.is_empty()

# CRYSTAL BODY (Regice ex ex5-97): prevents all effects of attacks except damage.
func has_ex5_crystal_body(pokemon: card_object) -> bool:
	if pokemon == null: return false
	return pokemon.has_ability("Crystal Body") and not is_power_blocked_by_status(pokemon)

# PRIMAL PULL (Claydol ex5-2): while a Claydol with this Poké-Body is a side's Active Pokemon, each
# player's Evolved Pokemon pays Colorless more Energy to use its attacks.
func is_ex5_primal_pull_active() -> bool:
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if active != null and active.has_ability("Primal Pull") and not is_power_blocked_by_status(active):
			return true
	return false

# BLOCK DUST (Vileplume ex ex5-100): while Vileplume ex is a side's Active, that side's OPPONENT can't
# play non-Supporter Trainer cards.
func is_ex5_block_dust_blocking(trainer_player_is_opp: bool) -> bool:
	var blocker_active = main.opponent_active_pokemon if not trainer_player_is_opp else main.player_active_pokemon
	if blocker_active == null: return false
	return blocker_active.has_ability("Block Dust") and not is_power_blocked_by_status(blocker_active)

# ── Reactive body: Energy Grounding (pre-KO hook) ─────────────────────────────

# ENERGY GROUNDING (Lanturn ex5-38): once per turn, when one of your Pokemon is Knocked Out by the
# opponent's attack, move a basic Energy that would be discarded from it onto Lanturn instead.
func check_ex5_energy_grounding(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	if pokemon == null or attacker == null:
		return
	# Only trigger when the KO is caused by the opponent (the attacker is on the other side).
	if attacker.is_owner_opp(main) == is_pokemon_opp:
		return
	var lanturn: card_object = null
	for p in main.card_ops.get_all_pokemon_in_play(is_pokemon_opp):
		if p != pokemon and p.has_ability("Energy Grounding") and not p.power_used_this_turn and not is_power_blocked_by_status(p):
			lanturn = p
			break
	if lanturn == null:
		return
	# Choose a basic Energy card" — it auto-took the first basic Energy.
	var eg_pool = pokemon.attached_energies.filter(func(e): return "Basic" in e.metadata.get("subtypes", []))
	if eg_pool.is_empty():
		return
	var basic_e: card_object = null
	if is_pokemon_opp:
		basic_e = main.attack_effects._r3_cpu_needed_energy(eg_pool, lanturn)
	else:
		basic_e = await main.card_ops.prompt_select_card(eg_pool, "ENERGY GROUNDING", "Attach a basic Energy from the Knocked Out Pokemon to Lanturn? (cancel = no)", "ATTACH", true)
		if main._should_bail(): return
	if basic_e == null:
		return
	lanturn.power_used_this_turn = true
	var _emr_13024: Dictionary = main.card_ops.capture_rect(basic_e, "attached", false)
	pokemon.attached_energies.erase(basic_e)
	basic_e.current_location = "attached"
	lanturn.attached_energies.append(basic_e)
	await main.card_ops.fly_attach(basic_e, "attached", _emr_13024)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(is_pokemon_opp)
	main.display_pokemon(is_pokemon_opp)
	await main.show_message("ENERGY GROUNDING! A BASIC ENERGY WAS MOVED TO LANTURN!")
	if main._should_bail(): return

# ── Evolve-trigger power: Healing Shower ──────────────────────────────────────

# HEALING SHOWER (Milotic ex5-12): when you play Milotic to evolve one of your Pokemon, you may remove
# all damage counters from all Pokemon (both players', excluding Pokemon-ex).
func trigger_ex5_healing_shower(milotic: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(milotic):
		return
	var do_it = true
	if not is_opponent:
		do_it = await main.trainer_effects.gym1_prompt_yes_no(milotic, "HEALING SHOWER", "Remove all damage counters from all Pokemon (excluding Pokemon-ex)?", "YES", "NO")
		if main._should_bail(): return
	else:
		var hs_mine := 0
		var hs_theirs := 0
		for p in main.card_ops.get_all_pokemon_in_play(true):
			if not main.is_ex_pokemon(p): hs_mine += p.get_max_hp() - p.current_hp
		for p in main.card_ops.get_all_pokemon_in_play(false):
			if not main.is_ex_pokemon(p): hs_theirs += p.get_max_hp() - p.current_hp
		do_it = hs_mine > hs_theirs
	if not do_it:
		return
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if main.is_ex_pokemon(p): continue
			if p.current_hp < p.get_max_hp():
				p.current_hp = p.get_max_hp()
				main.display_hp_circles_above_align(p, side)
	main.display_pokemon(false)
	main.display_pokemon(true)
	await main.show_message("HEALING SHOWER! ALL DAMAGE COUNTERS REMOVED (EXCEPT POKEMON-EX)!")
	if main._should_bail(): return

# ── Active powers ─────────────────────────────────────────────────────────────

# METAL JUNCTURE (Metagross ex5-11): as often as you like, move a Metal Energy from one of your Benched Pokemon to your Active.
func power_ex5_metal_juncture(metagross: card_object) -> void:
	var is_opponent = metagross.is_owner_opp(main)
	if is_power_blocked_by_status(metagross):
		await main.show_message("METAL JUNCTURE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if is_opponent:
		# Move bench Metal Energy the Bench doesn't need onto the Active while that brings an Active attack closer to
		# payable.
		if main.opponent_active_pokemon == null: return
		var mj_moves = r4_cpu_plan_energy_moves(main.opponent_bench, func(p): return p.attached_energies.filter(func(e): return main.is_typed_energy_card(e, "Metal")), -1, false, [main.opponent_active_pokemon])
		if mj_moves.is_empty(): return
		main.play_energy_attach_sfx()
		main.display_pokemon(true)
		main.display_active_pokemon_energies(true)
		await main.show_message("METAL JUNCTURE! MOVED " + str(mj_moves.size()) + " METAL ENERGY TO THE ACTIVE POKEMON!")
		return
	var active = main.player_active_pokemon
	if active == null:
		return
	var bench = main.player_bench
	var sources = bench.filter(func(p):
		for e in p.attached_energies:
			if main.is_typed_energy_card(e, "Metal"): return true
		return false)
	if sources.is_empty():
		await main.show_message("NO METAL ENERGY ON YOUR BENCH TO MOVE!")
		if main._should_bail(): return
		return
	var source = sources[0] if sources.size() == 1 else await main.card_ops.choose_card(sources, false, "METAL JUNCTURE", "Choose a Benched Pokemon to move Metal Energy FROM", "SELECT", true)
	if main._should_bail(): return
	if source == null: return
	var metal: card_object = null
	for e in source.attached_energies:
		if main.is_typed_energy_card(e, "Metal"):
			metal = e
			break
	if metal == null: return
	var _emr_13108: Dictionary = main.card_ops.capture_rect(metal, "attached", false)
	source.attached_energies.erase(metal)
	active.attached_energies.append(metal)
	await main.card_ops.fly_attach(metal, "attached", _emr_13108)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(false)
	main.display_active_pokemon_energies(false)
	await main.show_message("METAL JUNCTURE! MOVED A METAL ENERGY TO YOUR ACTIVE!")
	if main._should_bail(): return

# CRUSH DRAW (Walrein ex5-15): once per turn, reveal the top card of your deck; if it is a basic Energy,
# attach it to 1 of your Pokemon; otherwise put it back.
func power_ex5_crush_draw(walrein: card_object) -> void:
	var is_opponent = walrein.is_owner_opp(main)
	if is_power_blocked_by_status(walrein):
		await main.show_message("CRUSH DRAW IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if walrein.power_used_this_turn:
		await main.show_message("CRUSH DRAW ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if deck.is_empty():
		await main.show_message("CRUSH DRAW: YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	walrein.power_used_this_turn = true
	var top = deck[0]
	var is_basic_energy = top.metadata.get("supertype","") == "Energy" and "Basic" in top.metadata.get("subtypes", [])
	if not is_basic_energy:
		await main.show_message("CRUSH DRAW REVEALED " + top.metadata.get("name","").to_upper() + " — PUT BACK ON TOP!")
		if main._should_bail(): return
		return
	deck.erase(top)
	var target := walrein
	if is_opponent:
		var cd_t = main.cpu_ai.cpu_pick_benefit_recipient(main.card_ops.get_all_pokemon_in_play(true), "energy", top)
		if cd_t != null: target = cd_t
	if not is_opponent:
		var mine = main.card_ops.get_all_pokemon_in_play(false)
		if mine.size() > 1:
			target = await main.card_ops.choose_card(mine, false, "CRUSH DRAW", "Choose a Pokemon to attach the Energy to", "ATTACH", false)
			if main._should_bail(): return
			if target == null: target = walrein
	top.current_location = "attached"
	target.attached_energies.append(top)
	main.play_energy_attach_sfx()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("CRUSH DRAW! ATTACHED " + top.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# HEAL DANCE (Bellossom ex5-16): once per turn (at most 1 Heal Dance per turn across all copies),
# remove 2 damage counters from 1 of your Pokemon.
func power_ex5_heal_dance(bellossom: card_object) -> void:
	var is_opponent = bellossom.is_owner_opp(main)
	if is_power_blocked_by_status(bellossom):
		await main.show_message("HEAL DANCE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var flag_owner_used = main.opponent_ex5_heal_dance_used if is_opponent else main.player_ex5_heal_dance_used
	if bellossom.power_used_this_turn or flag_owner_used:
		await main.show_message("HEAL DANCE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var mine = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return p.current_hp < p.get_max_hp())
	if mine.is_empty():
		await main.show_message("NO DAMAGED POKEMON TO HEAL!")
		if main._should_bail(): return
		return
	var target: card_object
	if is_opponent:
		target = main.cpu_ai.cpu_pick_benefit_recipient(mine, "heal")
		if target == null: target = mine[0]
	else:
		target = await main.card_ops.choose_card(mine, false, "HEAL DANCE", "Choose a Pokemon to remove 2 damage counters from", "HEAL", false)
		if main._should_bail(): return
		if target == null: return
	bellossom.power_used_this_turn = true
	if is_opponent: main.opponent_ex5_heal_dance_used = true
	else: main.player_ex5_heal_dance_used = true
	await main.card_ops.heal_pokemon(target, 20, is_opponent)
	if main._should_bail(): return
	await main.show_message("HEAL DANCE! REMOVED 2 DAMAGE COUNTERS!")

# MAGNETIC CALL (Beldum ex5-29): once per turn, flip a coin; if heads, search deck for a Metal Basic
# Pokemon and put it on your Bench.
func power_ex5_magnetic_call(beldum: card_object) -> void:
	var is_opponent = beldum.is_owner_opp(main)
	if is_power_blocked_by_status(beldum):
		await main.show_message("MAGNETIC CALL IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if beldum.power_used_this_turn:
		await main.show_message("MAGNETIC CALL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.size() >= main.get_max_bench_size():
		await main.show_message("YOUR BENCH IS FULL!")
		if main._should_bail(): return
		return
	beldum.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("MAGNETIC CALL — TAILS!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and "Basic" in c.metadata.get("subtypes", []) and "Metal" in c.metadata.get("types", []))
	if pool.is_empty():
		await main.show_message("NO METAL BASIC POKEMON IN YOUR DECK!")
		deck.shuffle()
		if main._should_bail(): return
		return
	var chosen: card_object
	if is_opponent:
		chosen = main.cpu_ai.cpu_pick_best_keep(pool)
	else:
		chosen = await main.card_ops.choose_card(pool, false, "MAGNETIC CALL", "Choose a Metal Basic Pokemon to put on your Bench", "SELECT", true)
		if main._should_bail(): return
		if chosen == null:
			deck.shuffle()
			return
	deck.erase(chosen)
	chosen.current_hp = chosen.get_max_hp()
	main.card_ops.place_on_bench(chosen, is_opponent)
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	await main.show_message("MAGNETIC CALL! " + chosen.metadata.get("name","").to_upper() + " WAS PLACED ON THE BENCH!")
	if main._should_bail(): return

# TEMPERAMENTAL WEATHER (Castform line ex5-23/25/26/30): once per turn, search your deck for another
# named Castform form and switch it in for this one, carrying over all attachments, damage counters
# and Special Conditions; shuffle this Castform back into your deck.
func power_ex5_temperamental_weather(castform: card_object) -> void:
	var is_opponent = castform.is_owner_opp(main)
	if is_power_blocked_by_status(castform):
		await main.show_message("TEMPERAMENTAL WEATHER IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var flag_used = main.opponent_ex5_weather_used if is_opponent else main.player_ex5_weather_used
	if castform.power_used_this_turn or flag_used:
		await main.show_message("TEMPERAMENTAL WEATHER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var forms = ["Castform", "Rain Castform", "Sunny Castform", "Snow-cloud Castform"]
	var pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","") in forms and c.metadata.get("name","") != castform.metadata.get("name",""))
	if pool.is_empty():
		await main.show_message("NO OTHER CASTFORM IN YOUR DECK!")
		if main._should_bail(): return
		return
	var chosen: card_object
	if is_opponent:
		chosen = _r4_cpu_best_castform(castform, pool)
		if chosen == null: return
	else:
		chosen = await main.card_ops.choose_card(pool, false, "TEMPERAMENTAL WEATHER", "Choose a Castform to switch in", "SELECT", true)
		if main._should_bail(): return
		if chosen == null: return
	castform.power_used_this_turn = true
	if is_opponent: main.opponent_ex5_weather_used = true
	else: main.player_ex5_weather_used = true
	# Carry over runtime state to the incoming Castform.
	chosen.attached_energies = castform.attached_energies.duplicate()
	chosen.attached_pre_evolutions = castform.attached_pre_evolutions.duplicate()
	chosen.attached_cards = castform.attached_cards.duplicate()
	var max_hp_new = chosen.get_max_hp()
	var damage_taken = castform.get_max_hp() - castform.current_hp
	chosen.current_hp = max(0, max_hp_new - damage_taken)
	chosen.special_condition = castform.special_condition
	chosen.is_poisoned = castform.is_poisoned
	chosen.poison_damage = castform.poison_damage
	chosen.is_burned = castform.is_burned
	chosen.placed_on_field_this_turn = castform.placed_on_field_this_turn
	# Swap positions.
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	deck.erase(chosen)
	if castform == active:
		if is_opponent: main.opponent_active_pokemon = chosen
		else: main.player_active_pokemon = chosen
		chosen.current_location = "active"
	else:
		var idx = bench.find(castform)
		if idx != -1:
			bench[idx] = chosen
			chosen.current_location = "bench"
	castform.attached_energies.clear()
	castform.attached_pre_evolutions.clear()
	castform.attached_cards.clear()
	castform.current_hp = castform.get_max_hp()
	main.clear_all_statuses(castform, is_opponent)
	castform.current_location = "deck"
	deck.append(castform)
	main.card_ops.fly_card(castform, "play", "deck", is_opponent)
	deck.shuffle()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("TEMPERAMENTAL WEATHER! SWITCHED TO " + chosen.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	if chosen.current_hp <= 0:
		await main.check_all_knockouts()

# Returns null when no form beats the current one.
func _r4_cpu_best_castform(castform: card_object, pool: Array) -> card_object:
	var pa = main.player_active_pokemon
	var score_of = func(c: card_object) -> float:
		var keep = c.attached_energies
		c.attached_energies = castform.attached_energies
		var rank = main.attack_effects._r4_copy_rank(c, pa, true)
		var best := -INF
		for at in c.metadata.get("attacks", []):
			best = max(best, float(rank.call(at)))
		c.attached_energies = keep
		return best
	var cur: float = score_of.call(castform)
	var pick: card_object = null
	var pick_s := cur + 10.0
	var seen := {}
	for c in pool:
		var nm = c.metadata.get("name", "")
		if seen.has(nm): continue
		seen[nm] = true
		if c.get_max_hp() <= castform.get_max_hp() - castform.current_hp: continue   # would be Knocked Out
		var s: float = score_of.call(c)
		if s > pick_s:
			pick_s = s
			pick = c
	return pick

# ── CPU phase for ex5 active powers ───────────────────────────────────────────
func cpu_phase_ex5_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var walrein = _find_cpu_pokemon_with_power("Crush Draw")
	if walrein != null and not walrein.power_used_this_turn and not _cpu_power_locked(walrein):
		await announce_cpu_power(walrein, "Crush Draw")
		if main._should_bail(): return
		await power_ex5_crush_draw(walrein)
		if main._should_bail(): return
	var beldum = _find_cpu_pokemon_with_power("Magnetic Call")
	if beldum != null and not beldum.power_used_this_turn and not _cpu_power_locked(beldum):
		await announce_cpu_power(beldum, "Magnetic Call")
		if main._should_bail(): return
		await power_ex5_magnetic_call(beldum)
		if main._should_bail(): return
	var metagross = _find_cpu_pokemon_with_power("Metal Juncture")
	if metagross != null and not _cpu_power_locked(metagross) and main.opponent_active_pokemon != null:
		var mj_pool = func(p): return p.attached_energies.filter(func(e): return main.is_typed_energy_card(e, "Metal"))
		var mj_try = r4_cpu_plan_energy_moves(main.opponent_bench, mj_pool, 1, false, [main.opponent_active_pokemon])
		if not mj_try.is_empty():
			mj_try[0]["to"].attached_energies.erase(mj_try[0]["e"])
			mj_try[0]["from"].attached_energies.append(mj_try[0]["e"])
			await announce_cpu_power(metagross, "Metal Juncture")
			if main._should_bail(): return
			await power_ex5_metal_juncture(metagross)
			if main._should_bail(): return
	# Switch the Active Castform when another form's attack is clearly better against the player's Active.
	if not main.opponent_ex5_weather_used:
		var cf = main.opponent_active_pokemon
		if cf != null and cf.has_ability("Temperamental Weather") and not cf.power_used_this_turn and not _cpu_power_locked(cf):
			var forms = ["Castform", "Rain Castform", "Sunny Castform", "Snow-cloud Castform"]
			var cf_pool = main.opponent_deck.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","") in forms and c.metadata.get("name","") != cf.metadata.get("name",""))
			if _r4_cpu_best_castform(cf, cf_pool) != null:
				await announce_cpu_power(cf, "Temperamental Weather")
				if main._should_bail(): return
				await power_ex5_temperamental_weather(cf)
				if main._should_bail(): return
	var bellossom = _find_cpu_pokemon_with_power("Heal Dance")
	if bellossom != null and not bellossom.power_used_this_turn and not main.opponent_ex5_heal_dance_used and not _cpu_power_locked(bellossom):
		# Only bother if something is damaged.
		for p in main.card_ops.get_all_pokemon_in_play(true):
			if p.current_hp < p.get_max_hp():
				await announce_cpu_power(bellossom, "Heal Dance")
				if main._should_bail(): return
				await power_ex5_heal_dance(bellossom)
				break
		if main._should_bail(): return
######################################################################################################################################################
############################################################## EX6 ACTIVE POKE-POWERS ###############################################################
######################################################################################################################################################
# Energy Trans (Venusaur ex ex6-112) reuses the base-set "Energy Trans" dispatch entry (identical
# effect).

func _register_ex6_powers() -> void:
	_power_dispatch["Form Variation"]    = func(p): await power_ex6_form_variation(p)
	_power_dispatch["Quick Search"]      = func(p): await power_ex6_quick_search(p)
	_power_dispatch["Strange Behavior"]  = func(p): await power_ex6_strange_behavior(p)
	_power_dispatch["Head Trip"]         = func(p): await power_ex6_head_trip(p)
	_power_dispatch["Assistance"]        = func(p): await power_ex6_assistance(p)
	_power_dispatch["Energy Rain"]       = func(p): await power_ex6_energy_rain(p)
	_power_dispatch["Extra Energy Bomb"] = func(p): await power_ex6_extra_energy_bomb(p)

# FORM VARIATION (Ditto ex6-4): once per turn, search your discard pile for a Basic Pokemon (excluding
# Pokemon-ex and Ditto) and switch it with Ditto, carrying over all attached cards, damage counters,
# Special Conditions, and effects.
func power_ex6_form_variation(ditto: card_object) -> void:
	var is_opponent = ditto.is_owner_opp(main)
	if is_power_blocked_by_status(ditto):
		await main.show_message("FORM VARIATION IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if ditto.power_used_this_turn:
		await main.show_message("FORM VARIATION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var pool = discard.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and "Basic" in c.metadata.get("subtypes", []) and not main.is_ex_pokemon(c) and c.metadata.get("name","") != "Ditto")
	if pool.is_empty():
		await main.show_message("FORM VARIATION: NO ELIGIBLE BASIC POKEMON IN THE DISCARD PILE!")
		if main._should_bail(): return
		return
	var new_basic: card_object = null
	if is_opponent:
		new_basic = _r4_cpu_best_form(ditto, pool)
		if new_basic == null: return
	else:
		new_basic = await main.card_ops.choose_card(pool, false, "FORM VARIATION", "Choose a Basic Pokemon to become", "SELECT", true)
		if main._should_bail(): return
		if new_basic == null: return
	ditto.power_used_this_turn = true
	# Transfer all board state from Ditto onto the new Basic Pokemon.
	var counters = ditto.get_damage_counters()
	new_basic.attached_energies = ditto.attached_energies
	new_basic.attached_cards = ditto.attached_cards
	new_basic.special_condition = ditto.special_condition
	new_basic.is_poisoned = ditto.is_poisoned
	new_basic.poison_damage = ditto.poison_damage
	new_basic.is_burned = ditto.is_burned
	new_basic.active_effects = ditto.active_effects.duplicate(true)
	new_basic.disabled_attacks = ditto.disabled_attacks.duplicate(true)
	new_basic.is_blind = ditto.is_blind
	new_basic.damage_reduction_next_turn = ditto.damage_reduction_next_turn
	new_basic.damage_reduction_source_id = ditto.damage_reduction_source_id
	new_basic.attack_blocked_next_turn = ditto.attack_blocked_next_turn
	new_basic.attack_blocked_by_id = ditto.attack_blocked_by_id
	new_basic.has_char_counter = ditto.has_char_counter
	new_basic.imprison_markers = ditto.imprison_markers
	new_basic.shockwave_markers = ditto.shockwave_markers
	new_basic.power_used_this_turn = true
	new_basic.placed_on_field_this_turn = ditto.placed_on_field_this_turn
	new_basic.current_hp = max(0, new_basic.get_max_hp() - counters * 10)
	discard.erase(new_basic)
	# Put the new Basic into Ditto's board slot.
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if ditto == active:
		new_basic.current_location = "active"
		if is_opponent: main.opponent_active_pokemon = new_basic
		else: main.player_active_pokemon = new_basic
	else:
		var idx = bench.find(ditto)
		new_basic.current_location = "bench"
		if idx != -1: bench[idx] = new_basic
	# Send Ditto (now stripped of its attachments) to the discard pile.
	ditto.attached_energies = []
	ditto.attached_cards = []
	ditto.special_condition = ""
	ditto.is_poisoned = false
	ditto.is_burned = false
	ditto.current_location = "discard"
	discard.append(ditto)
	main.card_ops.fly_card(ditto, "play", "discard", is_opponent)
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("FORM VARIATION! DITTO BECAME " + new_basic.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# The candidate must survive the damage already on the holder, and its best attack — paid with the holder's Energy, typed
# as the candidate — must beat the holder's own by a margin. null = don't.
func _r4_cpu_best_form(holder: card_object, pool: Array) -> card_object:
	var pa = main.player_active_pokemon
	var score_of = func(c: card_object) -> float:
		var keep = c.attached_energies
		c.attached_energies = holder.attached_energies
		var rank = main.attack_effects._r4_copy_rank(c, pa, true)
		var best := -INF
		for at in c.metadata.get("attacks", []):
			best = max(best, float(rank.call(at)))
		c.attached_energies = keep
		return best
	var dmg_on = holder.get_max_hp() - holder.current_hp
	var pick: card_object = null
	var pick_s: float = float(score_of.call(holder)) + 10.0
	for c in pool:
		if c.get_max_hp() <= dmg_on: continue
		var s: float = float(score_of.call(c)) + float(c.get_max_hp() - dmg_on) * 0.1
		if s > pick_s:
			pick_s = s
			pick = c
	return pick

# QUICK SEARCH (Pidgeot ex6-10): once per turn, choose any 1 card from your deck and put it into your
# hand, then shuffle your deck.
var _quick_search_turn: Dictionary = {}

func power_ex6_quick_search(pidgeot: card_object) -> void:
	var is_opponent = pidgeot.is_owner_opp(main)
	if is_power_blocked_by_status(pidgeot):
		await main.show_message("QUICK SEARCH IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pidgeot.power_used_this_turn or int(_quick_search_turn.get(is_opponent, -1)) == main.turn_number:
		await main.show_message("QUICK SEARCH ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	_quick_search_turn[is_opponent] = main.turn_number
	pidgeot.power_used_this_turn = true
	var found = await main.card_ops.search_deck_to_hand(is_opponent, func(_c): return true, "QUICK SEARCH: CHOOSE ANY CARD", 1)
	if main._should_bail(): return
	await main.show_message("QUICK SEARCH! ADDED " + str(found.size()) + " CARD TO HAND!")
	if main._should_bail(): return

# STRANGE BEHAVIOR (Slowbro ex6-14): as often as you like, move 1 damage counter from 1 of your Pokemon
# to Slowbro, as long as you don't Knock Out Slowbro.
func power_ex6_strange_behavior(slowbro: card_object) -> void:
	var is_opponent = slowbro.is_owner_opp(main)
	if is_power_blocked_by_status(slowbro):
		await main.show_message("STRANGE BEHAVIOR IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if is_opponent:
		# the CPU never used it. A Benched Slowbro soaks counters off the CPU's Active (and its Pokemon-ex)
		# while it keeps STRANGE_BEHAVIOR_CPU_HP_FLOOR HP itself.
		var sb_moved := 0
		while slowbro.current_hp > STRANGE_BEHAVIOR_CPU_HP_FLOOR:
			var sb_src: card_object = null
			var oa = main.opponent_active_pokemon
			if oa != null and oa != slowbro and oa.get_damage_counters() > 0:
				sb_src = oa
			else:
				for p in main.opponent_bench:
					if p != slowbro and main.is_ex_pokemon(p) and p.get_damage_counters() > 0:
						sb_src = p
						break
			if sb_src == null: break
			sb_src.current_hp = min(sb_src.get_max_hp(), sb_src.current_hp + 10)
			slowbro.current_hp -= 10
			sb_moved += 1
		if sb_moved > 0:
			main.display_pokemon(true)
			await main.show_message("STRANGE BEHAVIOR! SLOWBRO TOOK " + str(sb_moved) + " DAMAGE COUNTER(S)!")
		return
	while true:
		if slowbro.current_hp <= 10:
			await main.show_message("STRANGE BEHAVIOR: SLOWBRO CAN'T TAKE ANY MORE DAMAGE!")
			break
		var sources = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return p != slowbro and p.get_damage_counters() > 0)
		if sources.is_empty():
			await main.show_message("STRANGE BEHAVIOR: NO DAMAGE COUNTERS TO MOVE!")
			break
		var src = await main.card_ops.choose_card(sources, false, "STRANGE BEHAVIOR", "Move a damage counter from which Pokemon? (Cancel to stop)", "SELECT", true)
		if main._should_bail(): return
		if src == null:
			break
		src.current_hp = min(src.get_max_hp(), src.current_hp + 10)
		slowbro.current_hp -= 10
		main.display_hp_circles_above_align(src, false)
		main.display_hp_circles_above_align(slowbro, false)
	main.display_pokemon(false)

const STRANGE_BEHAVIOR_CPU_HP_FLOOR := 30

# HEAD TRIP (Haunter ex6-34): once per turn, if Haunter is on your Bench, one of your Active Pokemon is
# now Confused.
func power_ex6_head_trip(haunter: card_object) -> void:
	var is_opponent = haunter.is_owner_opp(main)
	if is_power_blocked_by_status(haunter):
		await main.show_message("HEAD TRIP IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if haunter.power_used_this_turn:
		await main.show_message("HEAD TRIP ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if haunter not in bench:
		await main.show_message("HEAD TRIP ONLY WORKS WHILE HAUNTER IS ON YOUR BENCH!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null:
		return
	haunter.power_used_this_turn = true
	main.card_ops.apply_status(active, "Confused", is_opponent)
	await main.show_message("HEAD TRIP! " + active.metadata.get("name","").to_upper() + " IS NOW CONFUSED!")
	if main._should_bail(): return

# ASSISTANCE (Wigglytuff ex6-52): once per turn, if Wigglytuff is on your Bench, remove 1 Special
# Condition from 1 of your Active Pokemon.
func power_ex6_assistance(wigglytuff: card_object) -> void:
	var is_opponent = wigglytuff.is_owner_opp(main)
	if is_power_blocked_by_status(wigglytuff):
		await main.show_message("ASSISTANCE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if wigglytuff.power_used_this_turn:
		await main.show_message("ASSISTANCE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if wigglytuff not in bench:
		await main.show_message("ASSISTANCE ONLY WORKS WHILE WIGGLYTUFF IS ON YOUR BENCH!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null or (active.special_condition == "" and not active.is_poisoned and not active.is_burned):
		await main.show_message("ASSISTANCE: NO SPECIAL CONDITION TO REMOVE!")
		if main._should_bail(): return
		return
	# The owner picks which one (CPU: the worst).
	var conds: Array = []
	if active.special_condition != "": conds.append(active.special_condition)
	if active.is_poisoned: conds.append("Poisoned")
	if active.is_burned: conds.append("Burned")
	var cond: String = conds[0]
	if conds.size() > 1:
		if is_opponent:
			for pref in ["Paralyzed", "Asleep", "Confused", "Burned", "Poisoned"]:
				if pref in conds:
					cond = pref
					break
		else:
			cond = await main.attack_effects.choose_special_condition(false, "ASSISTANCE: REMOVE WHICH CONDITION?", conds[0], conds)
			if main._should_bail(): return
	wigglytuff.power_used_this_turn = true
	match cond:
		"Poisoned":
			active.is_poisoned = false
			active.poison_damage = 10
		"Burned": active.is_burned = false
		_: active.special_condition = ""
	main.update_status_icons(active, is_opponent)
	await main.show_message("ASSISTANCE! " + active.metadata.get("name","").to_upper() + " IS NO LONGER " + cond.to_upper() + "!")
	if main._should_bail(): return

# ENERGY RAIN (Blastoise ex ex6-104): as often as you like, attach a Water Energy from your hand to 1
# of your Pokemon and put 1 damage counter on that Pokemon.
func power_ex6_energy_rain(blastoise: card_object) -> void:
	var is_opponent = blastoise.is_owner_opp(main)
	if is_power_blocked_by_status(blastoise):
		await main.show_message("ENERGY RAIN IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if is_opponent:
		# Attach Water from hand to whichever Pokemon a Water brings closer to an attack, as long as it keeps
		# PSY_SHADOW_CPU_HP_MARGIN HP after the counter.
		var er_n := 0
		for _g in range(8):
			var er_w = main.opponent_hand.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []) and "Water" in main.get_energy_provided_by_card(c))
			if er_w.is_empty(): break
			var er_e = er_w[0]
			var er_t: card_object = null
			var er_best := 0
			for p in main.card_ops.get_all_pokemon_in_play(true):
				if p.current_hp <= 10 + PSY_SHADOW_CPU_HP_MARGIN: continue
				var before = _r4_min_unmet(p)
				if before <= 0 or before >= 99: continue
				p.attached_energies.append(er_e)
				var gain = before - _r4_min_unmet(p)
				p.attached_energies.erase(er_e)
				if gain > er_best or (gain == er_best and gain > 0 and p == main.opponent_active_pokemon):
					er_best = gain
					er_t = p
			if er_t == null: break
			var _atr_13617: Dictionary = main.card_ops.capture_rect_any(er_e)
			main.opponent_hand.erase(er_e)
			er_e.current_location = "attached"
			er_t.attached_energies.append(er_e)
			await main.card_ops.fly_attach(er_e, "hand", _atr_13617)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			er_t.current_hp = max(0, er_t.current_hp - 10)
			er_n += 1
		if er_n > 0:
			main.refresh_hand_display(true)
			main.display_active_pokemon_energies(true)
			main.display_pokemon(true)
			await main.show_message("ENERGY RAIN! ATTACHED " + str(er_n) + " WATER ENERGY!")
			if main._should_bail(): return
			await main.check_all_knockouts()
		return
	while true:
		var hand = main.player_hand
		var waters = hand.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []) and "Water" in main.get_energy_provided_by_card(c))
		if waters.is_empty():
			await main.show_message("ENERGY RAIN: NO WATER ENERGY IN YOUR HAND!")
			break
		var e = await main.card_ops.choose_card(waters, false, "ENERGY RAIN", "Choose a Water Energy to attach (Cancel to stop)", "ATTACH", true)
		if main._should_bail(): return
		if e == null:
			break
		var targets = main.card_ops.get_all_pokemon_in_play(false)
		var target = await main.card_ops.choose_card(targets, false, "ENERGY RAIN", "Attach the Water Energy to which Pokemon?", "SELECT", false)
		if main._should_bail(): return
		if target == null:
			target = targets[0]
		var _atr_13646: Dictionary = main.card_ops.capture_rect_any(e)
		hand.erase(e)
		e.current_location = "attached"
		target.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "hand", _atr_13646)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		target.current_hp = max(0, target.current_hp - 10)
		main.refresh_hand_display(false)
		main.display_active_pokemon_energies(false)
		main.display_pokemon(false)
		main.display_hp_circles_above_align(target, false)
		await main.check_all_knockouts()
		if main._should_bail(): return

# EXTRA ENERGY BOMB (Electrode ex ex6-107): once during your turn, discard Electrode ex and all cards
# attached to it (this counts as Knocking Out Electrode ex).
func power_ex6_extra_energy_bomb(electrode: card_object) -> void:
	var is_opponent = electrode.is_owner_opp(main)
	if is_power_blocked_by_status(electrode):
		await main.show_message("EXTRA ENERGY BOMB IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if electrode.power_used_this_turn:
		return
	electrode.power_used_this_turn = true
	# Discard Electrode ex and everything attached to it (counts as a Knock Out).
	electrode.current_hp = 0
	await main.show_message("EXTRA ENERGY BOMB! ELECTRODE EX KNOCKS ITSELF OUT!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return
	# Attach up to 5 Energy from the discard pile to your Pokemon (excluding Pokemon-ex).
	var attached = 0
	# MULTI-SELECT: up to 5 Energy picked on one screen, then a destination for each
	var eeb_picks: Array = []
	if not is_opponent and not main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return not main.is_ex_pokemon(p)).is_empty():
		eeb_picks = await main.card_ops.prompt_select_cards(main.player_discard_pile.filter(func(c): return c.metadata.get("supertype","") == "Energy"),
			0, 5, "EXTRA ENERGY BOMB", "Choose up to 5 Energy from your discard pile", "SELECT")
		if main._should_bail(): return
	for i in range(5):
		var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
		var pool = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy")
		var targets = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return not main.is_ex_pokemon(p))
		if pool.is_empty() or targets.is_empty():
			break
		var e: card_object = null
		var target: card_object = null
		if is_opponent:
			# Now each Energy goes where it helps most.
			var eb_best := -INF
			for cand in pool:
				for t in targets:
					var s: float = main.cpu_ai.cpu_rank_benefit_recipient(t, "energy", cand)
					if s > eb_best:
						eb_best = s
						e = cand
						target = t
		else:
			if i >= eeb_picks.size(): break
			e = eeb_picks[i]
			target = targets[0] if targets.size() == 1 else await main.card_ops.choose_card(targets, false, "EXTRA ENERGY BOMB", "Attach " + e.metadata.get("name","").to_upper() + " to which Pokemon?", "ATTACH", false)
			if main._should_bail(): return
			if target == null: target = targets[0]
		discard.erase(e)
		e.current_location = "attached"
		target.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "discard", {})
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		attached += 1
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("EXTRA ENERGY BOMB! ATTACHED " + str(attached) + " ENERGY FROM THE DISCARD PILE!")
	if main._should_bail(): return

func cpu_phase_ex6_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	# Quick Search: grab a card from the deck.
	var pidgeot = _find_cpu_pokemon_with_power("Quick Search")
	if pidgeot != null and not pidgeot.power_used_this_turn and not _cpu_power_locked(pidgeot) \
			and int(_quick_search_turn.get(true, -1)) != main.turn_number:
		await announce_cpu_power(pidgeot, "Quick Search")
		if main._should_bail(): return
		await power_ex6_quick_search(pidgeot)
		if main._should_bail(): return
	# Form Variation: only worth it if the discard has a strong Basic to become.
	var ditto = _find_cpu_pokemon_with_power("Form Variation")
	if ditto != null and not ditto.power_used_this_turn and not _cpu_power_locked(ditto):
		var fv_pool = main.opponent_discard_pile.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and "Basic" in c.metadata.get("subtypes", []) and not main.is_ex_pokemon(c) and c.metadata.get("name","") != "Ditto")
		if _r4_cpu_best_form(ditto, fv_pool) != null:
			await announce_cpu_power(ditto, "Form Variation")
			if main._should_bail(): return
			await power_ex6_form_variation(ditto)
			if main._should_bail(): return
	var slowbro = _find_cpu_pokemon_with_power("Strange Behavior")
	if slowbro != null and not _cpu_power_locked(slowbro) and slowbro.current_hp > STRANGE_BEHAVIOR_CPU_HP_FLOOR:
		var oa_sb = main.opponent_active_pokemon
		var sb_need = (oa_sb != null and oa_sb != slowbro and oa_sb.get_damage_counters() > 0) or main.opponent_bench.any(func(p): return p != slowbro and main.is_ex_pokemon(p) and p.get_damage_counters() > 0)
		if sb_need:
			await announce_cpu_power(slowbro, "Strange Behavior")
			if main._should_bail(): return
			await power_ex6_strange_behavior(slowbro)
			if main._should_bail(): return
	var blastoise = _find_cpu_pokemon_with_power("Energy Rain")
	if blastoise != null and not _cpu_power_locked(blastoise):
		var er_any = main.opponent_hand.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []) and "Water" in main.get_energy_provided_by_card(c))
		var er_help := false
		if not er_any.is_empty():
			for p in main.card_ops.get_all_pokemon_in_play(true):
				if p.current_hp <= 10 + PSY_SHADOW_CPU_HP_MARGIN: continue
				var b0 = _r4_min_unmet(p)
				if b0 <= 0 or b0 >= 99: continue
				p.attached_energies.append(er_any[0])
				if _r4_min_unmet(p) < b0: er_help = true
				p.attached_energies.erase(er_any[0])
		if er_help:
			await announce_cpu_power(blastoise, "Energy Rain")
			if main._should_bail(): return
			await power_ex6_energy_rain(blastoise)
			if main._should_bail(): return
	# Assistance: cure the CPU's Active if it has a Special Condition.
	var wigglytuff = _find_cpu_pokemon_with_power("Assistance")
	if wigglytuff != null and not wigglytuff.power_used_this_turn and not _cpu_power_locked(wigglytuff) and wigglytuff in main.opponent_bench:
		var oa = main.opponent_active_pokemon
		if oa != null and (oa.special_condition != "" or oa.is_poisoned or oa.is_burned):
			await announce_cpu_power(wigglytuff, "Assistance")
			if main._should_bail(): return
			await power_ex6_assistance(wigglytuff)
			if main._should_bail(): return
	# Extra Energy Bomb: fire it when the discard holds enough Energy to redeploy.
	var electrode = _find_cpu_pokemon_with_power("Extra Energy Bomb")
	if electrode != null and not electrode.power_used_this_turn and not _cpu_power_locked(electrode):
		var energy_in_discard = 0
		for c in main.opponent_discard_pile:
			if c.metadata.get("supertype","") == "Energy": energy_in_discard += 1
		# Only when the player can't win off it, Electrode ex is about to go down anyway, and there are non-ex Pokemon
		# to receive the Energy.
		var eb_doomed: bool = electrode.current_hp <= 30
		if electrode == main.opponent_active_pokemon:
			var th = main.cpu_ai.evaluate_ko_threats()
			eb_doomed = eb_doomed or th.get("cpu_active_guaranteed_ko", false)
		var eb_targets = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p != electrode and not main.is_ex_pokemon(p))
		if energy_in_discard >= 3 and eb_doomed and main.player_prize_cards.size() > 2 and not eb_targets.is_empty():
			await announce_cpu_power(electrode, "Extra Energy Bomb")
			if main._should_bail(): return
			await power_ex6_extra_energy_bomb(electrode)
			if main._should_bail(): return

# EX6 LEGENDARY ASCENT (Articuno ex6-114 / Moltres ex6-115 / Zapdos ex6-116): once during your turn,
# when you put this Pokemon from your hand onto your Bench, you may switch 1 of your Active Pokemon
# with it.
func trigger_ex6_legendary_ascent(bird: card_object, is_opponent: bool) -> void:
	if bird == null or not bird.has_ability("Legendary Ascent"):
		return
	if is_power_blocked_by_status(bird):
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bird not in bench:
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null or active == bird:
		return
	# Determine which basic Energy type this bird rallies.
	var etype = ""
	match bird.metadata.get("name", ""):
		"Articuno ex": etype = "Water"
		"Moltres ex": etype = "Fire"
		"Zapdos ex": etype = "Lightning"
	# The player now chooses; the CPU switches when the bird can attack after the move (or its Active is in danger) and
	# only moves Energy the other Pokemon don't need.
	var la_pool_fn = func(p: card_object) -> Array:
		return p.attached_energies.filter(func(e): return "Basic" in e.metadata.get("subtypes", []) and etype in main.get_energy_provided_by_card(e))
	var do_switch := false
	if is_opponent:
		var th = main.cpu_ai.evaluate_ko_threats()
		var danger: bool = th.get("cpu_active_guaranteed_ko", false) or th.get("cpu_active_potential_ko", false)
		var others = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p != bird)
		var trial = r4_cpu_plan_energy_moves(others, la_pool_fn, -1, false, [bird])
		var ready = _r4_min_unmet(bird) == 0
		for mv in trial:   # undo the dry run
			mv["to"].attached_energies.erase(mv["e"])
			mv["from"].attached_energies.append(mv["e"])
		do_switch = ready or danger or active.special_condition in ["Asleep", "Paralyzed"]
	else:
		do_switch = await main.trainer_effects.gym1_prompt_yes_no(bird, "LEGENDARY ASCENT", "Switch " + bird.metadata.get("name","") + " with your Active Pokemon?", "SWITCH", "NO")
		if main._should_bail(): return
	if not do_switch:
		return
	await main.attack_effects._force_bench_to_active(bird, not is_opponent)   # also clears the old Active's conditions
	await main.show_message("LEGENDARY ASCENT! " + bird.metadata.get("name", "").to_upper() + " SWITCHED INTO THE ACTIVE SPOT!")
	if main._should_bail(): return
	# Move any number of basic Energy of the bird's type from your Pokemon to the bird.
	if etype != "":
		var moved = 0
		if is_opponent:
			var others2 = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p != bird)
			moved = r4_cpu_plan_energy_moves(others2, la_pool_fn, -1, false, [bird]).size()
			if moved > 0: main.play_energy_attach_sfx()
		else:
			# MULTI-SELECT: "any number" on one screen
			var la_pool: Array = []
			for p in main.card_ops.get_all_pokemon_in_play(false):
				if p == bird: continue
				la_pool.append_array(la_pool_fn.call(p))
			var la_picks: Array = await main.card_ops.prompt_select_cards(la_pool, 0, la_pool.size(), "LEGENDARY ASCENT",
				"Choose any number of basic " + etype + " Energy to move to " + bird.metadata.get("name",""), "MOVE")
			if main._should_bail(): return
			for la_e in la_picks:
				var _emr_13925: Dictionary = main.card_ops.capture_rect(la_e, "attached", false)
				for p in main.card_ops.get_all_pokemon_in_play(false):
					if la_e in p.attached_energies:
						p.attached_energies.erase(la_e)
						break
				bird.attached_energies.append(la_e)
				await main.card_ops.fly_attach(la_e, "attached", _emr_13925)
				if main._should_bail(): return
				main.play_energy_attach_sfx()
				moved += 1
				main.display_pokemon(false)
				main.display_active_pokemon_energies(false)
		if moved > 0:
			await main.show_message("LEGENDARY ASCENT! MOVED " + str(moved) + " " + etype.to_upper() + " ENERGY TO " + bird.metadata.get("name", "").to_upper() + "!")
			if main._should_bail(): return
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(not is_opponent)

# ════════════════════════════════════════════════════════════════════════════════
# EX7 — EX TEAM ROCKET RETURNS  (Powers & Bodies)
# ════════════════════════════════════════════════════════════════════════════════

func _register_ex7_powers() -> void:
	_power_dispatch["Black Beam"]           = func(p): await power_ex7_black_beam(p)
	_power_dispatch["Darkness Navigation"]  = func(p): await power_ex7_darkness_navigation(p)
	_power_dispatch["Dark Trance"]          = func(p): await power_ex7_dark_trance(p)
	_power_dispatch["Gift Exchange"]        = func(p): await power_ex7_gift_exchange(p)
	_power_dispatch["Fire Breath"]          = func(p): await power_ex7_fire_breath(p)
	_power_dispatch["Dark Spell"]           = func(p): await power_ex7_dark_spell(p)
	_power_dispatch["Ripples"]              = func(p): await power_ex7_ripples(p)

# Returns true if the Pokémon has any Darkness Energy attached (basic or providing Darkness).
func _ex7_has_darkness_energy(pokemon: card_object) -> bool:
	if pokemon == null: return false
	for e in pokemon.attached_energies:
		if "Darkness" in main.get_energy_provided_by_card(e):
			return true
	return false

# ── Active Powers ─────────────────────────────────────────────────────────────

# BLACK BEAM (Dark Crobat ex7-3): once per turn, if Active, choose 1 Defending Pokémon — it is Poisoned.
func power_ex7_black_beam(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("BLACK BEAM IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("BLACK BEAM ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if pokemon != active:
		await main.show_message("BLACK BEAM REQUIRES DARK CROBAT TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_defending_pokemon(is_opponent)
	if pool.is_empty():
		return
	pokemon.power_used_this_turn = true
	var target: card_object = main.cpu_ai.cpu_pick_snipe_target(pool, 0) if is_opponent else pool[0]
	if target == null: target = pool[0]
	if not is_opponent and pool.size() > 1:
		target = await main.card_ops.choose_card(pool, is_opponent, "BLACK BEAM", "Choose a Defending Pokémon to Poison", "SELECT", false, Callable(), true)
		if main._should_bail(): return
		if target == null: target = pool[0]
	main.card_ops.apply_status(target, "Poisoned", not is_opponent)
	await main.show_message("BLACK BEAM! THE DEFENDING POKÉMON IS NOW POISONED!")
	if main._should_bail(): return

# DARKNESS NAVIGATION (Dark Electrode ex7-4): once per turn, if it has no Energy attached, search deck
# for a Darkness or Dark Metal Energy and attach it to Dark Electrode; shuffle.
func power_ex7_darkness_navigation(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("DARKNESS NAVIGATION IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("DARKNESS NAVIGATION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	if not pokemon.attached_energies.is_empty():
		await main.show_message("DARKNESS NAVIGATION NEEDS DARK ELECTRODE TO HAVE NO ENERGY!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var pool = deck.filter(func(c): return main.is_typed_energy_card(c, "Darkness"))
	if pool.is_empty():
		pokemon.power_used_this_turn = true
		await main.card_ops.reveal_nothing_fits(is_opponent, deck, "NO DARKNESS ENERGY IN DECK!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var chosen: card_object = null
	if is_opponent:
		chosen = main.cpu_ai.cpu_pick_best_keep(pool)
	else:
		chosen = await main.card_ops.choose_card(pool, is_opponent, "DARKNESS NAVIGATION", "Choose a Darkness/Dark Metal Energy", "ATTACH", false, Callable(), true)
		if main._should_bail(): return
		if chosen == null: chosen = pool[0]
	deck.erase(chosen)
	chosen.current_location = "attached"
	pokemon.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	deck.shuffle()
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("DARKNESS NAVIGATION! ATTACHED " + chosen.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# DARK TRANCE (Dark Dragonite ex7-15): as often as you like, move a Darkness Energy from 1 of your
# Pokémon to another.
func power_ex7_dark_trance(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("DARK TRANCE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if is_opponent:
		# Shared Energy-move planner (Darkness Energy nobody needs -> where it helps).
		var dt_moves = r4_cpu_plan_energy_moves(main.card_ops.get_all_pokemon_in_play(true), func(p): return p.attached_energies.filter(func(e): return "Darkness" in main.get_energy_provided_by_card(e)), -1)
		if not dt_moves.is_empty():
			main.play_energy_attach_sfx()
			main.display_active_pokemon_energies(true)
			main.display_pokemon(true)
			await main.show_message("DARK TRANCE! MOVED " + str(dt_moves.size()) + " DARKNESS ENERGY!")
		return
	while true:
		var mine = main.card_ops.get_all_pokemon_in_play(is_opponent)
		var sources = mine.filter(func(c): return _ex7_has_darkness_energy(c))
		if sources.is_empty():
			await main.show_message("NO DARKNESS ENERGY TO MOVE!")
			if main._should_bail(): return
			return
		var src = await main.card_ops.choose_card(sources, is_opponent, "DARK TRANCE", "Move Darkness Energy FROM which Pokémon? (Cancel to stop)", "SELECT", true, Callable(), true)
		if main._should_bail(): return
		if src == null:
			return
		var dests = mine.filter(func(c): return c != src)
		if dests.is_empty():
			return
		var dst = await main.card_ops.choose_card(dests, is_opponent, "DARK TRANCE", "Move Darkness Energy TO which Pokémon?", "SELECT", true, Callable(), true)
		if main._should_bail(): return
		if dst == null:
			continue
		var dt_pool = src.attached_energies.filter(func(e): return "Darkness" in main.get_energy_provided_by_card(e))
		var dark_e: card_object = dt_pool[0] if not dt_pool.is_empty() else null
		var dt_names := {}
		for e in dt_pool: dt_names[e.metadata.get("name","")] = true
		if dt_names.size() > 1:
			dark_e = await main.card_ops.prompt_select_card(dt_pool, "DARK TRANCE", "Move which Darkness Energy?", "MOVE", false)
			if main._should_bail(): return
			if dark_e == null: dark_e = dt_pool[0]
		if dark_e == null:
			continue
		var _emr_14083: Dictionary = main.card_ops.capture_rect(dark_e, "attached", false)
		src.attached_energies.erase(dark_e)
		dst.attached_energies.append(dark_e)
		await main.card_ops.fly_attach(dark_e, "attached", _emr_14083)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(is_opponent)
		main.display_pokemon(is_opponent)
		await main.show_message("DARK TRANCE! MOVED A DARKNESS ENERGY!")
		if main._should_bail(): return

# GIFT EXCHANGE (Delibird ex7-21): once per turn, if Active, shuffle 1 card from your hand into your
# deck, then draw a card.
func power_ex7_gift_exchange(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("GIFT EXCHANGE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("GIFT EXCHANGE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if pokemon != active:
		await main.show_message("GIFT EXCHANGE REQUIRES DELIBIRD TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opponent else main.player_hand
	if hand.is_empty():
		await main.show_message("NO CARDS IN HAND!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var pick: card_object = null
	if is_opponent:
		var priority = main.trainer_effects.cpu_get_discard_priority(hand, 1)
		pick = priority[0] if not priority.is_empty() else hand[0]
	else:
		pick = await main.card_ops.choose_card(hand, is_opponent, "GIFT EXCHANGE", "Shuffle a card into your deck", "SELECT", false, Callable(), true)
		if main._should_bail(): return
		if pick == null: pick = hand[0]
	var ge_r: Dictionary = main.card_ops.capture_rect(pick, "hand", is_opponent)
	hand.erase(pick)
	pick.current_location = "deck"
	deck.append(pick)
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	await main.card_ops.fly_card(pick, "hand", "deck", is_opponent, -1, ge_r)
	if main._should_bail(): return
	main.update_deck_icon(is_opponent)
	await main.card_ops.draw_n(is_opponent, 1)
	if main._should_bail(): return
	await main.show_message("GIFT EXCHANGE! SHUFFLED 1 CARD AND DREW 1!")
	if main._should_bail(): return

# FIRE BREATH (Dark Houndoom ex7-37): once per turn, if Active, flip a coin — if heads, a chosen
# Defending Pokémon is Burned.
func power_ex7_fire_breath(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("FIRE BREATH IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("FIRE BREATH ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if pokemon != active:
		await main.show_message("FIRE BREATH REQUIRES DARK HOUNDOOM TO BE ACTIVE!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! FIRE BREATH FAILED!")
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_defending_pokemon(is_opponent)
	if pool.is_empty():
		return
	var target: card_object = main.cpu_ai.cpu_pick_snipe_target(pool, 0) if is_opponent else pool[0]
	if target == null: target = pool[0]
	if not is_opponent and pool.size() > 1:
		target = await main.card_ops.choose_card(pool, is_opponent, "FIRE BREATH", "Choose a Defending Pokémon to Burn", "SELECT", false, Callable(), true)
		if main._should_bail(): return
		if target == null: target = pool[0]
	main.card_ops.apply_status(target, "Burned", not is_opponent)
	await main.show_message("FIRE BREATH! THE DEFENDING POKÉMON IS NOW BURNED!")
	if main._should_bail(): return

# DARK SPELL (Misdreavus ex7-25): once per turn, if Active, flip a coin — if heads, put 1 damage
# counter on 1 of the opponent's Pokémon.
func power_ex7_dark_spell(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("DARK SPELL IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("DARK SPELL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if pokemon != active:
		await main.show_message("DARK SPELL REQUIRES MISDREAVUS TO BE ACTIVE!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! DARK SPELL FAILED!")
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_all_pokemon_in_play(not is_opponent)
	if pool.is_empty():
		return
	var target: card_object = null
	if is_opponent:
		target = main.cpu_ai.cpu_pick_snipe_target(pool, 10)
		if target == null: target = pool[0]
	else:
		target = await main.card_ops.choose_card(pool, is_opponent, "DARK SPELL", "Put 1 damage counter on which Pokémon?", "SELECT", false, Callable(), true)
		if main._should_bail(): return
		if target == null: target = pool[0]
	target.current_hp = max(0, target.current_hp - 10)
	main.display_hp_circles_above_align(target, not is_opponent)
	await main.show_message("DARK SPELL! 1 DAMAGE COUNTER PLACED!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# RIPPLES (Mantine ex7-45): once per turn, remove 1 damage counter from 1 of your Pokémon (not Mantine).
func power_ex7_ripples(pokemon: card_object) -> void:
	var is_opponent = pokemon.is_owner_opp(main)
	if is_power_blocked_by_status(pokemon):
		await main.show_message("RIPPLES IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if pokemon.power_used_this_turn:
		await main.show_message("RIPPLES ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(c): return c != pokemon and c.current_hp < c.get_max_hp())
	if pool.is_empty():
		await main.show_message("NO DAMAGED POKÉMON TO HEAL!")
		if main._should_bail(): return
		return
	pokemon.power_used_this_turn = true
	var target: card_object = null
	if is_opponent:
		target = main.cpu_ai.cpu_pick_benefit_recipient(pool, "heal")
		if target == null: target = pool[0]
	else:
		target = await main.card_ops.choose_card(pool, is_opponent, "RIPPLES", "Remove 1 damage counter from which Pokémon?", "SELECT", false, Callable(), true)
		if main._should_bail(): return
		if target == null: target = pool[0]
	target.current_hp = min(target.get_max_hp(), target.current_hp + 10)
	main.display_hp_circles_above_align(target, is_opponent)
	await main.show_message("RIPPLES! REMOVED 1 DAMAGE COUNTER!")
	if main._should_bail(): return

# ── CPU active-power triggers ───────────────────────────────────────────────────
func cpu_phase_ex7_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var oa = main.opponent_active_pokemon
	# Black Beam: poison the player's Active.
	var crobat = _find_cpu_pokemon_with_power("Black Beam")
	if crobat != null and crobat == oa and not crobat.power_used_this_turn and not _cpu_power_locked(crobat):
		var pa = main.player_active_pokemon
		if pa != null and not pa.is_poisoned:
			await announce_cpu_power(crobat, "Black Beam")
			if main._should_bail(): return
			await power_ex7_black_beam(crobat)
			if main._should_bail(): return
	# Darkness Navigation: ramp Dark Electrode.
	var electrode = _find_cpu_pokemon_with_power("Darkness Navigation")
	if electrode != null and electrode.attached_energies.is_empty() and not electrode.power_used_this_turn and not _cpu_power_locked(electrode):
		await announce_cpu_power(electrode, "Darkness Navigation")
		if main._should_bail(): return
		await power_ex7_darkness_navigation(electrode)
		if main._should_bail(): return
	# Gift Exchange: cycle a card.
	var delibird = _find_cpu_pokemon_with_power("Gift Exchange")
	if delibird != null and delibird == oa and not delibird.power_used_this_turn and not _cpu_power_locked(delibird) and not main.opponent_hand.is_empty():
		await announce_cpu_power(delibird, "Gift Exchange")
		if main._should_bail(): return
		await power_ex7_gift_exchange(delibird)
		if main._should_bail(): return
	# Fire Breath: try to Burn the player's Active.
	var houndoom = _find_cpu_pokemon_with_power("Fire Breath")
	if houndoom != null and houndoom == oa and not houndoom.power_used_this_turn and not _cpu_power_locked(houndoom):
		var pa2 = main.player_active_pokemon
		if pa2 != null and not pa2.is_burned:
			await announce_cpu_power(houndoom, "Fire Breath")
			if main._should_bail(): return
			await power_ex7_fire_breath(houndoom)
			if main._should_bail(): return
	# Dark Spell: chip the player.
	var misdreavus = _find_cpu_pokemon_with_power("Dark Spell")
	if misdreavus != null and misdreavus == oa and not misdreavus.power_used_this_turn and not _cpu_power_locked(misdreavus):
		await announce_cpu_power(misdreavus, "Dark Spell")
		if main._should_bail(): return
		await power_ex7_dark_spell(misdreavus)
		if main._should_bail(): return
	var dragonite_dt = _find_cpu_pokemon_with_power("Dark Trance")
	if dragonite_dt != null and not _cpu_power_locked(dragonite_dt):
		var dt_fn = func(p): return p.attached_energies.filter(func(e): return "Darkness" in main.get_energy_provided_by_card(e))
		var dt_try = r4_cpu_plan_energy_moves(main.card_ops.get_all_pokemon_in_play(true), dt_fn, 1)
		if not dt_try.is_empty():
			dt_try[0]["to"].attached_energies.erase(dt_try[0]["e"])
			dt_try[0]["from"].attached_energies.append(dt_try[0]["e"])
			await announce_cpu_power(dragonite_dt, "Dark Trance")
			if main._should_bail(): return
			await power_ex7_dark_trance(dragonite_dt)
			if main._should_bail(): return
	# Ripples: heal a damaged CPU Pokémon.
	var mantine = _find_cpu_pokemon_with_power("Ripples")
	if mantine != null and not mantine.power_used_this_turn and not _cpu_power_locked(mantine):
		var has_dmg = main.card_ops.get_all_pokemon_in_play(true).any(func(c): return c != mantine and c.current_hp < c.get_max_hp())
		if has_dmg:
			await announce_cpu_power(mantine, "Ripples")
			if main._should_bail(): return
			await power_ex7_ripples(mantine)
			if main._should_bail(): return

# ── Passive damage-modifier hooks ───────────────────────────────────────────────

# POWDER PROTECTION (Ledian ex7-23): damage from an attacker that has an owner's name (contains "'s")
# is reduced by 40.
func _hook_ex7_powder_protection(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Powder Protection") or is_power_blocked_by_status(defender):
		return damage
	if "'s" in attacker.metadata.get("name",""):
		modifiers.append("POWDER PROTECTION -40")
		return max(0, damage - 40)
	return damage

# DENSE (Slowpoke ex7-76): damage from an opponent's Evolved Pokémon is reduced by 10.
func _hook_ex7_dense(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Dense") or is_power_blocked_by_status(defender):
		return damage
	if ex8_space_center_ignores_body(defender):
		return damage
	var st = attacker.metadata.get("subtypes", [])
	if "Stage 1" in st or "Stage 2" in st:
		# Read the reduction from the body text (ex7 = 10, ex8 Numel = 20).
		var amt = 10
		for ab in defender.metadata.get("abilities", []):
			if ab.get("name","") == "Dense":
				var n = main.attack_effects.extract_number_before(ab.get("text","").to_lower(), "(after applying")
				if n <= 0:
					var rb = ab.get("text","").to_lower().find("reduced by ")
					if rb != -1:
						var num = ""
						for ch in ab.get("text","").to_lower().substr(rb + "reduced by ".length()):
							if ch.is_valid_int(): num += ch
							else: break
						if num != "": n = int(num)
				if n > 0: amt = n
				break
		modifiers.append("DENSE -" + str(amt))
		return max(0, damage - amt)
	return damage

# DARKNESS GUARD (Rocket's Zapdos ex ex7-106): while it has Darkness Energy attached, damage from an
# opponent's attack is reduced by 10.
func _hook_ex7_darkness_guard(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Darkness Guard") or is_power_blocked_by_status(defender):
		return damage
	if _ex7_has_darkness_energy(defender):
		modifiers.append("DARKNESS GUARD -10")
		return max(0, damage - 10)
	return damage

# HOLY SHIELD (Togetic ex7-14): prevent all damage from an opponent's Pokémon that has "Dark" in its
# name. (Non-damage effects are also blocked in apply_status; see ex7_blocks_status.)
func _hook_ex7_holy_shield(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null:
		return damage
	if not defender.has_ability("Holy Shield") or is_power_blocked_by_status(defender):
		return damage
	if "Dark" in attacker.metadata.get("name",""):
		modifiers.append("HOLY SHIELD (NO DAMAGE)")
		return 0
	return damage

# ── On-damage bodies ────────────────────────────────────────────────────────────

# SPINY (Qwilfish ex7-27): when damaged by an opponent's attack (even if KO'd), flip until tails; for
# each heads, put 1 damage counter on the Attacking Pokémon.
func check_ex7_spiny(defender: card_object, attacker: card_object, is_def_opp: bool) -> void:
	if defender == null or attacker == null: return
	if not defender.has_ability("Spiny") or is_power_blocked_by_status(defender): return
	var def_active = main.opponent_active_pokemon if is_def_opp else main.player_active_pokemon
	if defender != def_active: return
	var heads = 0
	while true:
		var coin = await main.flip_coin(true, is_def_opp)
		if main._should_bail(): return
		if coin: heads += 1
		else: break
	if heads > 0:
		attacker.current_hp = max(0, attacker.current_hp - heads * 10)
		main.display_hp_circles_above_align(attacker, not is_def_opp)
		await main.show_message("SPINY! " + str(heads) + " DAMAGE COUNTER(S) ON THE ATTACKER!")
		if main._should_bail(): return

# DARK SCALE (Dark Gyarados ex7-36): if KO'd by an opponent's attack, put 3 damage counters on the
# Attacking Pokémon.
func check_ex7_dark_scale(defender: card_object, attacker: card_object, is_def_opp: bool) -> void:
	if defender == null or attacker == null: return
	if not defender.has_ability("Dark Scale") or is_power_blocked_by_status(defender): return
	var def_active = main.opponent_active_pokemon if is_def_opp else main.player_active_pokemon
	if defender != def_active: return
	if defender.current_hp > 0: return
	attacker.current_hp = max(0, attacker.current_hp - 30)
	main.display_hp_circles_above_align(attacker, not is_def_opp)
	await main.show_message("DARK SCALE! 3 DAMAGE COUNTERS ON THE ATTACKER!")
	if main._should_bail(): return

# KNOCKOUT GAS (Koffing ex7-61): if KO'd by an opponent's attack, the Attacking Pokémon is now Confused
# and Poisoned.
func check_ex7_knockout_gas(defender: card_object, attacker: card_object, is_def_opp: bool) -> void:
	if defender == null or attacker == null: return
	if not defender.has_ability("Knockout Gas") or is_power_blocked_by_status(defender): return
	var def_active = main.opponent_active_pokemon if is_def_opp else main.player_active_pokemon
	if defender != def_active: return
	if defender.current_hp > 0: return
	main.card_ops.apply_status(attacker, "Confused", not is_def_opp)
	main.card_ops.apply_status(attacker, "Poisoned", not is_def_opp)
	await main.show_message("KNOCKOUT GAS! THE ATTACKING POKÉMON IS NOW CONFUSED AND POISONED!")
	if main._should_bail(): return

# ── Survive-KO body ─────────────────────────────────────────────────────────────

# BUFFER (Hoppip/Skiploom/Jumpluff): if this would be KO'd by an opponent's attack, flip a coin; if
# heads it survives with 10 HP.
func check_ex7_buffer(pokemon: card_object, is_opp: bool) -> bool:
	if pokemon == null or pokemon.current_hp > 0: return false
	if not pokemon.has_ability("Buffer") or is_power_blocked_by_status(pokemon): return false
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return false
	if coin:
		pokemon.current_hp = 10
		main.display_hp_circles_above_align(pokemon, is_opp)
		await main.show_message("BUFFER! " + pokemon.metadata.get("name","").to_upper() + " SURVIVED WITH 10 HP!")
		if main._should_bail(): return true
		return true
	return false

# ── On-attach body ──────────────────────────────────────────────────────────────

# SATURATION (Quagsire ex7-26 / Wooper ex7-81): when a Water Energy is attached from hand, remove all
# Special Conditions and N damage counters (Quagsire = 2, Wooper = 1).
func check_ex7_saturation(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null: return
	if is_power_blocked(target_pokemon): return
	if not target_pokemon.has_ability("Saturation"): return
	if "Water" not in main.get_energy_provided_by_card(energy_card): return
	main.card_ops.clear_statuses(target_pokemon, is_opponent)
	var heal = 20 if target_pokemon.metadata.get("name","") == "Quagsire" else 10
	if target_pokemon.current_hp < target_pokemon.get_max_hp():
		target_pokemon.current_hp = min(target_pokemon.get_max_hp(), target_pokemon.current_hp + heal)
	main.display_hp_circles_above_align(target_pokemon, is_opponent)

# ── Weakness immunity ("no Weakness") ───────────────────────────────────────────

# Consulted in Main.calculate_final_damage before applying Weakness.
func has_no_weakness_body(defender: card_object) -> bool:
	if defender == null: return false
	# EX13 Aqua Flower (Bellossom ex13-19): attack-granted "no Weakness during your opponent's next turn".
	if defender.has_effect("ex13_no_weakness"):
		return true
	# EX15 Holon Legacy (ex15-74 Stadium): each Pokémon with δ on its card (both sides) has no Weakness.
	if is_ex15_holon_legacy_active() and defender.is_delta():
		return true
	# EX16 Glacia's Stadium (ex16-76): each player's Water Pokémon (excluding Pokémon-ex) has no Weakness.
	if main.is_stadium_in_play(StadiumIds.GLACIAS_STADIUM) and not main.is_ex_pokemon(defender) and "Water" in defender.get_effective_types():
		return true
	if battle_frontier_disables(defender): return false
	# ex10 Protective Orb (Pokémon Tool ex10-90): the holder has no Weakness.
	for ac in defender.attached_cards:
		if ac.uid.to_lower() == "ex10-90":
			return true
	# ex10 Jynx "Stages of Evolution": no Weakness while it is an Evolved Pokemon (via Baby Evolution).
	if defender.metadata.get("name","") == "Jynx" and defender.has_ability("Stages of Evolution") and not is_power_blocked_by_status(defender):
		if not defender.attached_pre_evolutions.is_empty():
			return true
	if defender.has_ability("Dark Condition") and not is_power_blocked_by_status(defender) and _ex7_has_darkness_energy(defender):
		return true
	# EX9 Electro-guard (Minun ex9-37): no Weakness while any Lightning Energy is attached.
	if defender.has_ability("Electro-guard") and not is_power_blocked_by_status(defender):
		for e in defender.attached_energies:
			if "Lightning" in main.get_energy_provided_by_card(e):
				return true
	# EX11 Holon Energy FF + basic Fire attached: the holder has no Weakness (ignored if it's a Pokemon-ex).
	if main.special_energy_effects.ex11_holon_ff_no_weakness(defender):
		return true
	# EX12 Ancient Protection (Kabuto ex12-36): each of your Omanyte, Omastar, Kabuto, Kabutops, and
	# Kabutops ex has no Weakness while a Kabuto with this Body is in play on their side.
	if defender.metadata.get("name","") in ["Omanyte", "Omastar", "Kabuto", "Kabutops", "Kabutops ex"]:
		var ap_side = defender.is_owner_opp(main)
		for p in main.card_ops.get_all_pokemon_in_play(ap_side):
			if p.has_ability("Ancient Protection") and not is_power_blocked_by_status(p):
				return true
	var side_opp = defender.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(side_opp):
		if p.has_ability("Dragon Veil") and not is_power_blocked_by_status(p):
			return true
	# EX14 Shield Veil (Blastoise δ ex14-2): each of that side's Active Pokemon has no Weakness while a
	# Blastoise with this Body is in play on that side.
	var sv_active = main.opponent_active_pokemon if side_opp else main.player_active_pokemon
	if defender == sv_active:
		for p in main.card_ops.get_all_pokemon_in_play(side_opp):
			if p.has_ability("Shield Veil") and not is_power_blocked_by_status(p):
				return true
	# EX13 Hydro Barrier (Rayquaza δ ex13-16): while a Rayquaza with this Body has any Holon Energy card
	# attached, each of that side's Water Pokemon has no Weakness.
	if "Water" in defender.get_effective_types():
		for p in main.card_ops.get_all_pokemon_in_play(side_opp):
			if p.has_ability("Hydro Barrier") and p.holon_energy_count() > 0 and not is_body_blocked(p):
				return true
	return false

# ── Special-condition immunity bodies (consulted in Card_Ops.apply_status) ──────

# Returns true if a Special Condition must be blocked on this Pokémon by an ex7 immunity body:
#  • INSOMNIA (Drowzee ex7-54): can't be Asleep.
#  • DARK AND CLEAR (Rocket's Suicune ex ex7-105): can't be affected by any Special Condition while it
#    has Darkness Energy attached.
#  • DARKNESS VEIL (Rocket's Articuno ex ex7-96): prevents all effects (except damage) while it has
#    Darkness Energy attached — modelled as blocking Special Conditions (codebase convention).
#  • HOLY SHIELD (Togetic ex7-14): blocks effects from an attacker that has "Dark" in its name.
func ex7_blocks_status(pokemon: card_object, status: String) -> bool:
	if pokemon == null or status == "": return false
	if pokemon.has_ability("Insomnia") and status == "Asleep" and not is_power_blocked_by_status(pokemon):
		return true
	if pokemon.has_ability("Dark and Clear") and not is_power_blocked_by_status(pokemon) and _ex7_has_darkness_energy(pokemon):
		return true
	if pokemon.has_ability("Darkness Veil") and not is_power_blocked_by_status(pokemon) and _ex7_has_darkness_energy(pokemon):
		return true
	if pokemon.has_ability("Holy Shield") and not is_power_blocked_by_status(pokemon):
		var opp_active = main.player_active_pokemon if pokemon.is_owner_opp(main) else main.opponent_active_pokemon
		if opp_active != null and "Dark" in opp_active.metadata.get("name",""):
			return true
	return false

# ── Retreat body: SCRAMBLE (Rattata ex7-71) ─────────────────────────────────────
# Consulted in Main.get_retreat_cost.
func ex7_scramble_free_retreat(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if not pokemon.has_ability("Scramble") or is_power_blocked_by_status(pokemon): return false
	var opp_active = main.player_active_pokemon if pokemon.is_owner_opp(main) else main.opponent_active_pokemon
	return opp_active != null and main.is_ex_pokemon(opp_active)

# ── On-evolve triggers ──────────────────────────────────────────────────────────

# FROTH (Azumarill ex7-1): when played from hand to evolve one of your Active Pokémon, each Defending
# Pokémon is now Paralyzed (a "you may" power — auto-performed as it is purely beneficial).
func trigger_ex7_froth(azumarill: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(azumarill): return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if azumarill != active: return
	if not await _r4_power_may(azumarill, is_opponent, "FROTH", "Use Froth? Each Defending Pokémon is now Paralyzed."): return
	for dp in main.card_ops.get_defending_pokemon(is_opponent):
		if dp != null and dp.current_hp > 0:
			main.card_ops.apply_status(dp, "Paralyzed", not is_opponent)
	await main.show_message("FROTH! EACH DEFENDING POKÉMON IS NOW PARALYZED!")
	if main._should_bail(): return

# DARKEST IMPULSE (Dark Ampharos ex7-2): whenever your opponent plays an Evolution card to evolve one
# of their Pokémon, put 2 damage counters on that Pokémon.
var _darkest_impulse_turn: Dictionary = {}

func check_ex7_darkest_impulse(evolved_card: card_object, evolver_is_opponent: bool) -> void:
	if evolved_card == null: return
	# The Ampharos owner is the OPPOSITE side of the player who just evolved.
	var ampharos_side = not evolver_is_opponent
	if int(_darkest_impulse_turn.get(ampharos_side, -1)) == main.turn_number:
		return
	for p in main.card_ops.get_all_pokemon_in_play(ampharos_side):
		if p.has_ability("Darkest Impulse") and not is_power_blocked_by_status(p):
			_darkest_impulse_turn[ampharos_side] = main.turn_number
			evolved_card.current_hp = max(0, evolved_card.current_hp - 20)
			main.display_hp_circles_above_align(evolved_card, evolver_is_opponent)
			await main.show_message("DARKEST IMPULSE! 2 DAMAGE COUNTERS ON " + evolved_card.metadata.get("name","").to_upper() + "!")
			if main._should_bail(): return
			await main.check_all_knockouts()
			return  # Only 1 Darkest Impulse may fire per evolution.

# ══════════════════════════════════════════════════════════════════════════════
#                        EX8 (EX DEOXYS) POWERS & BODIES
# ══════════════════════════════════════════════════════════════════════════════
func _register_ex8_powers() -> void:
	_power_dispatch["Psychic Trace"]      = func(p): await power_ex8_psychic_trace(p)
	_power_dispatch["Wishing Star"]       = func(p): await power_ex8_wishing_star(p)
	_power_dispatch["Swing Dance"]        = func(p): await power_ex8_swing_dance(p)
	_power_dispatch["Super Connectivity"] = func(p): await power_ex8_super_connectivity(p)
	_power_dispatch["Form Change"]        = func(p): await power_ex8_form_change(p)
	_power_dispatch["Happy Dance"]        = func(p): await power_ex8_happy_dance(p)
	_power_dispatch["Smooth Over"]        = func(p): await power_ex8_smooth_over(p)
	_power_dispatch["Night Vision"]       = func(p): await power_ex8_night_vision(p)
	_power_dispatch["Fan Action"]         = func(p): await power_ex8_fan_action(p)
	_power_dispatch["Magnetic Reversal"]  = func(p): await power_ex8_magnetic_reversal(p)
	_power_dispatch["Distortion"]         = func(p): await power_ex8_distortion(p)

# PSYCHIC TRACE (Claydol ex8-5): if Active, shuffle your hand into your deck and draw a number of
# cards equal to the number of cards in your opponent's hand.
func power_ex8_psychic_trace(claydol: card_object) -> void:
	var is_opponent = claydol.is_owner_opp(main)
	if is_power_blocked_by_status(claydol):
		await main.show_message("PSYCHIC TRACE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if claydol.power_used_this_turn:
		await main.show_message("PSYCHIC TRACE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if claydol != active:
		await main.show_message("PSYCHIC TRACE REQUIRES CLAYDOL TO BE ACTIVE!")
		if main._should_bail(): return
		return
	claydol.power_used_this_turn = true
	var hand = main.opponent_hand if is_opponent else main.player_hand
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var opp_hand = main.player_hand if is_opponent else main.opponent_hand
	var draw_n = opp_hand.size()
	var _hj: Array = main.card_ops.lift_cards(hand, "hand", is_opponent)
	for c in hand.duplicate():
		c.current_location = "deck"
		deck.append(c)
	hand.clear()
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	await main.card_ops.fly_lifted(_hj, "deck", is_opponent)
	if main._should_bail(): return
	main.update_deck_icon(is_opponent)
	await main.card_ops.draw_n(is_opponent, draw_n)
	if main._should_bail(): return
	await main.show_message("PSYCHIC TRACE! DREW " + str(draw_n) + " CARD(S)!")
	if main._should_bail(): return

# WISHING STAR (Jirachi ex8-9): if Active, look at the top 5 cards of your deck, put 1 into your hand,
# shuffle.
func power_ex8_wishing_star(jirachi: card_object) -> void:
	var is_opponent = jirachi.is_owner_opp(main)
	if is_power_blocked_by_status(jirachi):
		await main.show_message("WISHING STAR IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if jirachi.power_used_this_turn:
		await main.show_message("WISHING STAR ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if jirachi != active:
		await main.show_message("WISHING STAR REQUIRES JIRACHI TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if deck.is_empty():
		await main.show_message("YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	jirachi.power_used_this_turn = true
	var top: Array = []
	for i in range(min(5, deck.size())):
		top.append(deck[i])
	var chosen: card_object
	if is_opponent:
		chosen = main.cpu_ai.cpu_pick_best_keep(top)
		if chosen == null: chosen = top[0]
	else:
		chosen = await main.card_ops.choose_card(top, false, "WISHING STAR", "Choose 1 of the top 5 cards to put into your hand", "TAKE", false, Callable(), true)
		if main._should_bail(): return
		if chosen == null: chosen = top[0]
	deck.erase(chosen)
	chosen.current_location = "hand"
	var hand = main.opponent_hand if is_opponent else main.player_hand
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "hand", is_opponent, -1, {})
	var jirachi_text: String = main.card_ops.ability_text(jirachi)
	await main.card_ops.reveal_searched_cards([chosen], is_opponent, jirachi_text)
	if main._should_bail(): return
	deck.shuffle()
	main.refresh_hand_display(is_opponent)
	main.update_deck_icon(is_opponent)
	main.card_ops.apply_status(jirachi, "Asleep", is_opponent)
	await main.show_message("WISHING STAR! JIRACHI IS NOW ASLEEP.")
	if main._should_bail(): return

# SWING DANCE (Ludicolo ex8-10): once during your turn, draw a card.
func power_ex8_swing_dance(ludicolo: card_object) -> void:
	var is_opponent = ludicolo.is_owner_opp(main)
	if is_power_blocked_by_status(ludicolo):
		await main.show_message("SWING DANCE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if ludicolo.power_used_this_turn:
		await main.show_message("SWING DANCE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	ludicolo.power_used_this_turn = true
	await main.card_ops.draw_n(is_opponent, 1)
	if main._should_bail(): return
	await main.show_message("SWING DANCE! DREW A CARD!")
	if main._should_bail(): return

# SUPER CONNECTIVITY (Metagross ex8-11): search your discard for a Psychic or Metal Energy and attach
# it to your Active Pokemon; then put 1 damage counter on that Pokemon.
func power_ex8_super_connectivity(metagross: card_object) -> void:
	var is_opponent = metagross.is_owner_opp(main)
	if is_power_blocked_by_status(metagross):
		await main.show_message("SUPER CONNECTIVITY IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if metagross.power_used_this_turn:
		await main.show_message("SUPER CONNECTIVITY ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var pool = discard.filter(func(c):
		if c.metadata.get("supertype","") != "Energy": return false
		var prov = main.get_energy_provided_by_card(c)
		return main.is_typed_energy_card(c, "Psychic") or main.is_typed_energy_card(c, "Metal"))
	if pool.is_empty():
		await main.show_message("NO PSYCHIC OR METAL ENERGY IN YOUR DISCARD!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if active == null: return
	metagross.power_used_this_turn = true
	var chosen: card_object
	if is_opponent:
		chosen = main.attack_effects._r3_cpu_needed_energy(pool, active)
	else:
		chosen = await main.card_ops.choose_card(pool, false, "SUPER CONNECTIVITY", "Choose an Energy to attach to your Active", "ATTACH", false, Callable(), true)
		if main._should_bail(): return
		if chosen == null: chosen = pool[0]
	discard.erase(chosen)
	chosen.current_location = "attached"
	active.attached_energies.append(chosen)
	await main.card_ops.fly_attach(chosen, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	active.current_hp = max(0, active.current_hp - 10)
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(is_opponent)
	main.display_hp_circles_above_align(active, is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("SUPER CONNECTIVITY! ATTACHED " + chosen.metadata.get("name","").to_upper() + " (1 DAMAGE COUNTER)!")
	if main._should_bail(): return
	await main.check_all_knockouts()

# FORM CHANGE (Deoxys ex8-16/17/18 + Deoxys ex ex8-97/98/99): search your deck for another Deoxys of
# the same name and switch it with this one, carrying over all state.
func power_ex8_form_change(deoxys: card_object) -> void:
	var is_opponent = deoxys.is_owner_opp(main)
	if is_power_blocked_by_status(deoxys):
		await main.show_message("FORM CHANGE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var flag_used = main.opponent_ex8_form_change_used if is_opponent else main.player_ex8_form_change_used
	if flag_used:
		await main.show_message("FORM CHANGE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var my_name = deoxys.metadata.get("name","")
	var pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","") == my_name and c.uid != deoxys.uid)
	if pool.is_empty():
		await main.show_message("NO OTHER " + my_name.to_upper() + " IN YOUR DECK!")
		if main._should_bail(): return
		return
	var chosen: card_object
	if is_opponent:
		chosen = _r4_cpu_best_form(deoxys, pool)
		if chosen == null: return
	else:
		chosen = await main.card_ops.choose_card(pool, false, "FORM CHANGE", "Choose a " + my_name + " to switch in", "SELECT", true, Callable(), true)
		if main._should_bail(): return
		if chosen == null: return
	if is_opponent: main.opponent_ex8_form_change_used = true
	else: main.player_ex8_form_change_used = true
	chosen.attached_energies = deoxys.attached_energies.duplicate()
	chosen.attached_pre_evolutions = deoxys.attached_pre_evolutions.duplicate()
	chosen.attached_cards = deoxys.attached_cards.duplicate()
	var max_hp_new = chosen.get_max_hp()
	var damage_taken = deoxys.get_max_hp() - deoxys.current_hp
	chosen.current_hp = max(0, max_hp_new - damage_taken)
	chosen.special_condition = deoxys.special_condition
	chosen.is_poisoned = deoxys.is_poisoned
	chosen.poison_damage = deoxys.poison_damage
	chosen.is_burned = deoxys.is_burned
	chosen.placed_on_field_this_turn = deoxys.placed_on_field_this_turn
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var bench = main.opponent_bench if is_opponent else main.player_bench
	deck.erase(chosen)
	if deoxys == active:
		if is_opponent: main.opponent_active_pokemon = chosen
		else: main.player_active_pokemon = chosen
		chosen.current_location = "active"
	else:
		var idx = bench.find(deoxys)
		if idx != -1:
			bench[idx] = chosen
			chosen.current_location = "bench"
	for dd_var in ["player_dragon_dance_src", "opponent_dragon_dance_src", "player_dragon_dance_pending_src", "opponent_dragon_dance_pending_src"]:
		if main.get(dd_var) == deoxys:
			main.set(dd_var, chosen)
	deoxys.attached_energies.clear()
	deoxys.attached_pre_evolutions.clear()
	deoxys.attached_cards.clear()
	deoxys.current_hp = deoxys.get_max_hp()
	main.clear_all_statuses(deoxys, is_opponent)
	deoxys.current_location = "deck"
	deck.append(deoxys)
	main.card_ops.fly_card(deoxys, "play", "deck", is_opponent)
	deck.shuffle()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("FORM CHANGE! SWITCHED FORM!")
	if main._should_bail(): return
	if chosen.current_hp <= 0:
		await main.check_all_knockouts()

# HAPPY DANCE (Ludicolo ex8-19): remove 1 damage counter from each of your Pokemon.
func power_ex8_happy_dance(ludicolo: card_object) -> void:
	var is_opponent = ludicolo.is_owner_opp(main)
	if is_power_blocked_by_status(ludicolo):
		await main.show_message("HAPPY DANCE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var flag_used = main.opponent_ex8_happy_dance_used if is_opponent else main.player_ex8_happy_dance_used
	if ludicolo.power_used_this_turn or flag_used:
		await main.show_message("HAPPY DANCE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	ludicolo.power_used_this_turn = true
	if is_opponent: main.opponent_ex8_happy_dance_used = true
	else: main.player_ex8_happy_dance_used = true
	for p in main.card_ops.get_all_pokemon_in_play(is_opponent):
		await main.card_ops.heal_pokemon(p, 10, is_opponent)
		if main._should_bail(): return
	await main.show_message("HAPPY DANCE! REMOVED 1 DAMAGE COUNTER FROM EACH OF YOUR POKEMON!")
	if main._should_bail(): return

# SMOOTH OVER (Magcargo ex8-20): search your deck for a card, then put it on top of your deck.
func power_ex8_smooth_over(magcargo: card_object) -> void:
	var is_opponent = magcargo.is_owner_opp(main)
	if is_power_blocked_by_status(magcargo):
		await main.show_message("SMOOTH OVER IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if magcargo.power_used_this_turn:
		await main.show_message("SMOOTH OVER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if deck.is_empty():
		await main.show_message("YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	magcargo.power_used_this_turn = true
	var chosen: card_object
	if is_opponent:
		chosen = main.cpu_ai.cpu_pick_best_keep(deck)
	else:
		chosen = await main.card_ops.choose_card(deck.duplicate(), false, "SMOOTH OVER", "Choose a card to put on top of your deck", "SELECT", false, Callable(), true)
		if main._should_bail(): return
		if chosen == null: chosen = deck[0]
	deck.erase(chosen)
	deck.shuffle()
	deck.push_front(chosen)
	main.update_deck_icon(is_opponent)
	await main.show_message("SMOOTH OVER! PLACED A CARD ON TOP OF YOUR DECK!")
	if main._should_bail(): return

# NIGHT VISION (Sableye ex8-23): if Active, look at your opponent's hand.
func power_ex8_night_vision(sableye: card_object) -> void:
	var is_opponent = sableye.is_owner_opp(main)
	if is_power_blocked_by_status(sableye):
		await main.show_message("NIGHT VISION IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if sableye.power_used_this_turn:
		await main.show_message("NIGHT VISION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if sableye != active:
		await main.show_message("NIGHT VISION REQUIRES SABLEYE TO BE ACTIVE!")
		if main._should_bail(): return
		return
	sableye.power_used_this_turn = true
	if is_opponent:
		await main.show_message("NIGHT VISION! THE OPPONENT LOOKED AT YOUR HAND.")
		if main._should_bail(): return
	else:
		var opp_hand = main.opponent_hand
		if opp_hand.is_empty():
			await main.show_message("NIGHT VISION! YOUR OPPONENT HAS NO CARDS IN HAND.")
			if main._should_bail(): return
		else:
			await main.card_ops.show_cards(opp_hand, "NIGHT VISION", "Your opponent's hand")
			if main._should_bail(): return

# FAN ACTION (Shiftry ex8-25): switch 1 of the Defending Pokemon with 1 of your opponent's Benched
# Pokemon (your opponent chooses which Benched Pokemon).
func power_ex8_fan_action(shiftry: card_object) -> void:
	var is_opponent = shiftry.is_owner_opp(main)
	if is_power_blocked_by_status(shiftry):
		await main.show_message("FAN ACTION IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if shiftry.power_used_this_turn:
		await main.show_message("FAN ACTION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	shiftry.power_used_this_turn = true
	await main.attack_effects.execute_ex3_force_switch_defender(shiftry, is_opponent)
	if main._should_bail(): return

# MAGNETIC REVERSAL (Nosepass ex8-42): if Active, flip a coin.
func power_ex8_magnetic_reversal(nosepass: card_object) -> void:
	var is_opponent = nosepass.is_owner_opp(main)
	if is_power_blocked_by_status(nosepass):
		await main.show_message("MAGNETIC REVERSAL IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if nosepass.power_used_this_turn:
		await main.show_message("MAGNETIC REVERSAL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if nosepass != active:
		await main.show_message("MAGNETIC REVERSAL REQUIRES NOSEPASS TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var mr_bench = main.player_bench if is_opponent else main.opponent_bench
	if mr_bench.is_empty() or main.attack_effects.active_switch_locked(not is_opponent):
		await main.show_message("MAGNETIC REVERSAL: NOTHING TO SWITCH!")
		if main._should_bail(): return
		return
	nosepass.power_used_this_turn = true
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return
	if coin:
		# It used the "opponent picks" switch, so the opponent chose their own replacement.
		var mr_pick: card_object = null
		if is_opponent:
			mr_pick = _r4_cpu_power_gust_pick(nosepass)
			if mr_pick == null: mr_pick = main.cpu_ai.cpu_pick_gust_target(mr_bench, 0, nosepass)
		else:
			mr_pick = await main.card_ops.prompt_select_card(mr_bench, "MAGNETIC REVERSAL", "Choose a Benched Pokemon to switch with the Defending Pokemon", "SWITCH", false)
			if main._should_bail(): return
		if mr_pick == null: mr_pick = mr_bench[0]
		await main.attack_effects._force_bench_to_active(mr_pick, is_opponent)
		await main.show_message("MAGNETIC REVERSAL! " + mr_pick.metadata.get("name","").to_upper() + " WAS PULLED INTO THE ACTIVE SPOT!")
		if main._should_bail(): return
	else:
		await main.show_message("TAILS! MAGNETIC REVERSAL FIZZLED!")
		if main._should_bail(): return

# DISTORTION (Crobat ex ex8-96): if Active, put 1 damage counter on 1 of your opponent's Pokemon.
func power_ex8_distortion(crobat: card_object) -> void:
	var is_opponent = crobat.is_owner_opp(main)
	if is_power_blocked_by_status(crobat):
		await main.show_message("DISTORTION IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if crobat.power_used_this_turn:
		await main.show_message("DISTORTION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var active = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	if crobat != active:
		await main.show_message("DISTORTION REQUIRES CROBAT EX TO BE ACTIVE!")
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_all_pokemon_in_play(not is_opponent)
	if pool.is_empty(): return
	crobat.power_used_this_turn = true
	var target: card_object
	if is_opponent:
		target = main.cpu_ai.cpu_pick_snipe_target(pool, 10)
		if target == null: target = pool[0]
	else:
		target = await main.card_ops.choose_card(pool, false, "DISTORTION", "Choose one of your opponent's Pokemon", "SELECT", false, func(c): return 100.0 - c.current_hp)
		if main._should_bail(): return
		if target == null: target = pool[0]
	target.current_hp = max(0, target.current_hp - 10)
	main.display_hp_circles_above_align(target, not is_opponent)
	main.display_pokemon(not is_opponent)
	await main.show_message("DISTORTION! PUT 1 DAMAGE COUNTER ON " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()

# ── CPU phase for ex8 active powers (safe, beneficial powers only) ─────────────
func cpu_phase_ex8_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var oa = main.opponent_active_pokemon
	var swing = _find_cpu_pokemon_with_power("Swing Dance")
	if swing != null and not swing.power_used_this_turn and not _cpu_power_locked(swing):
		await announce_cpu_power(swing, "Swing Dance")
		if main._should_bail(): return
		await power_ex8_swing_dance(swing)
		if main._should_bail(): return
	var meta = _find_cpu_pokemon_with_power("Super Connectivity")
	if meta != null and not meta.power_used_this_turn and not _cpu_power_locked(meta) and oa != null and _r4_cpu_self_charge_ok(oa):
		var has_e = main.opponent_discard_pile.any(func(c):
			if c.metadata.get("supertype","") != "Energy": return false
			var prov = main.get_energy_provided_by_card(c)
			return "Psychic" in prov or "Metal" in prov)
		if has_e:
			await announce_cpu_power(meta, "Super Connectivity")
			if main._should_bail(): return
			await power_ex8_super_connectivity(meta)
			if main._should_bail(): return
	var ludi = _find_cpu_pokemon_with_power("Happy Dance")
	if ludi != null and not ludi.power_used_this_turn and not main.opponent_ex8_happy_dance_used and not _cpu_power_locked(ludi):
		var dmgd = main.card_ops.get_all_pokemon_in_play(true).any(func(c): return c.current_hp < c.get_max_hp())
		if dmgd:
			await announce_cpu_power(ludi, "Happy Dance")
			if main._should_bail(): return
			await power_ex8_happy_dance(ludi)
			if main._should_bail(): return
	var claydol = _find_cpu_pokemon_with_power("Psychic Trace")
	if claydol != null and claydol == oa and not claydol.power_used_this_turn and not _cpu_power_locked(claydol):
		if main.player_hand.size() > main.opponent_hand.size():
			await announce_cpu_power(claydol, "Psychic Trace")
			if main._should_bail(): return
			await power_ex8_psychic_trace(claydol)
			if main._should_bail(): return
	# Smooth Over: put its best card on top of the deck for next turn's draw.
	var magcargo = _find_cpu_pokemon_with_power("Smooth Over")
	if magcargo != null and not magcargo.power_used_this_turn and not _cpu_power_locked(magcargo) and main.opponent_deck.size() > 1:
		await announce_cpu_power(magcargo, "Smooth Over")
		if main._should_bail(): return
		await power_ex8_smooth_over(magcargo)
		if main._should_bail(): return
	# Form Change: switch the Active Deoxys when another form attacks clearly better.
	var fc_mons: Array = []
	if oa != null: fc_mons.append(oa)
	fc_mons.append_array(main.opponent_bench)
	for fc_mon in fc_mons:
		if main.opponent_ex8_form_change_used: break
		if not fc_mon.has_ability("Form Change") or is_power_blocked(fc_mon): continue
		var fc_pool = main.opponent_deck.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","") == fc_mon.metadata.get("name","") and c.uid != fc_mon.uid)
		if _r4_cpu_best_form(fc_mon, fc_pool) != null:
			await announce_cpu_power(fc_mon, "Form Change")
			if main._should_bail(): return
			await power_ex8_form_change(fc_mon)
			if main._should_bail(): return
			oa = main.opponent_active_pokemon
			break
	# Fan Action: same test as Drive Off (the player picks their replacement).
	var shiftry_fa = _find_cpu_pokemon_with_power("Fan Action")
	if shiftry_fa != null and not shiftry_fa.power_used_this_turn and not _cpu_power_locked(shiftry_fa) and _r4_cpu_drive_off_wanted():
		await announce_cpu_power(shiftry_fa, "Fan Action")
		if main._should_bail(): return
		await power_ex8_fan_action(shiftry_fa)
		if main._should_bail(): return
	# Magnetic Reversal: coin-flip gust when there's a better target on the Bench.
	var nosepass = _find_cpu_pokemon_with_power("Magnetic Reversal")
	if nosepass != null and nosepass == oa and not nosepass.power_used_this_turn and not _cpu_power_locked(nosepass) and _r4_cpu_power_gust_pick(nosepass) != null:
		await announce_cpu_power(nosepass, "Magnetic Reversal")
		if main._should_bail(): return
		await power_ex8_magnetic_reversal(nosepass)
		if main._should_bail(): return
	# Wishing Star: only when Jirachi can't attack anyway (it falls Asleep).
	var jirachi = _find_cpu_pokemon_with_power("Wishing Star")
	if jirachi != null and jirachi == oa and not jirachi.power_used_this_turn and not _cpu_power_locked(jirachi) and not main.opponent_deck.is_empty() and _r4_min_unmet(jirachi) > 0:
		await announce_cpu_power(jirachi, "Wishing Star")
		if main._should_bail(): return
		await power_ex8_wishing_star(jirachi)
		if main._should_bail(): return
	var crobat = _find_cpu_pokemon_with_power("Distortion")
	if crobat != null and crobat == oa and not crobat.power_used_this_turn and not _cpu_power_locked(crobat):
		await announce_cpu_power(crobat, "Distortion")
		if main._should_bail(): return
		await power_ex8_distortion(crobat)
		if main._should_bail(): return

# ── ex8 damage-modifier hooks ─────────────────────────────────────────────────

func _hook_ex8_hunch(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if attacker.has_ability("Hunch") and not is_power_blocked_by_status(attacker) and attacker.current_hp <= 40:
		modifiers.append("HUNCH +40")
		return damage + 40
	return damage

func _hook_ex8_dark_protection(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if not defender.has_ability("Dark Protection") or is_power_blocked_by_status(defender): return damage
	var dark = 0
	for e in defender.attached_energies:
		if "Darkness" in main.get_energy_provided_by_card(e): dark += 1
	var r = min(20, min(damage, dark * 10))
	if r > 0:
		modifiers.append("DARK PROTECTION -" + str(r))
	return damage - r

func _hook_ex8_lazy_aura(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or defender == null or attacker == null: return damage
	if not defender.has_ability("Lazy Aura") or is_power_blocked_by_status(defender): return damage
	var active = main.opponent_active_pokemon if defender.is_owner_opp(main) else main.player_active_pokemon
	if defender != active: return damage
	if main.is_ex_pokemon(attacker):
		var r = min(damage, 30)
		modifiers.append("LAZY AURA -" + str(r))
		return damage - r
	return damage

func _hook_ex8_fast_protection(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not defender.has_ability("Fast Protection") or is_power_blocked_by_status(defender): return damage
	if main.is_basic_pokemon(attacker):
		modifiers.append("FAST PROTECTION (NO DAMAGE)")
		return 0
	return damage

func _hook_ex8_intimidating_pattern(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or defender == null: return damage
	if not defender.has_ability("Intimidating Pattern") or is_power_blocked_by_status(defender): return damage
	var active = main.opponent_active_pokemon if defender.is_owner_opp(main) else main.player_active_pokemon
	if defender != active: return damage
	var r = min(damage, 20)
	modifiers.append("INTIMIDATING PATTERN -" + str(r))
	return damage - r

func _hook_ex8_vigorous_aura(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null or defender == null: return damage
	if attacker != main.player_active_pokemon and attacker != main.opponent_active_pokemon: return damage
	if defender != main.player_active_pokemon and defender != main.opponent_active_pokemon: return damage
	for a in [main.player_active_pokemon, main.opponent_active_pokemon]:
		if a != null and a.has_ability("Vigorous Aura") and not is_power_blocked_by_status(a):
			modifiers.append("VIGOROUS AURA +10")
			return damage + 10
	return damage

func _hook_ex8_hard_protection(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not defender.has_ability("Hard Protection") or is_power_blocked_by_status(defender): return damage
	var atk_is_opp = (attacker == main.opponent_active_pokemon or attacker in main.opponent_bench)
	var def_is_opp = (defender == main.opponent_active_pokemon or defender in main.opponent_bench)
	if atk_is_opp == def_is_opp:
		modifiers.append("HARD PROTECTION (NO DAMAGE)")
		return 0
	return damage

func _hook_ex8_bay_dance(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	var atk_is_opp = (attacker == main.opponent_active_pokemon or attacker in main.opponent_bench)
	var active = main.opponent_active_pokemon if atk_is_opp else main.player_active_pokemon
	if attacker != active: return damage
	var boosted = main.opponent_ex8_bay_dance_active if atk_is_opp else main.player_ex8_bay_dance_active
	var bd_src = main.ex8_bay_dance_src.get(atk_is_opp, null)
	var bd_def = main.player_active_pokemon if atk_is_opp else main.opponent_active_pokemon
	if boosted and (bd_src == null or bd_src == attacker) and defender == bd_def:
		modifiers.append("BAY DANCE +30")
		return damage + 30
	return damage

# EX3/EX9 Dragon Dance: while a side's Dragon Dance buff is active, its Active Pokemon deal +N damage.
func _hook_dragon_dance(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	var atk_is_opp = (attacker == main.opponent_active_pokemon or attacker in main.opponent_bench)
	var active = main.opponent_active_pokemon if atk_is_opp else main.player_active_pokemon
	if attacker != active: return damage
	var bonus = main.opponent_dragon_dance_active if atk_is_opp else main.player_dragon_dance_active
	var dd_src = main.opponent_dragon_dance_src if atk_is_opp else main.player_dragon_dance_src
	var dd_tgt = main.opponent_dragon_dance_target if atk_is_opp else main.player_dragon_dance_target
	if bonus > 0 and (dd_src == null or dd_src == attacker) and (dd_tgt == null or dd_tgt == defender):
		modifiers.append("DRAGON DANCE +" + str(bonus))
		return damage + bonus
	return damage

func _hook_ex8_pivot_throw(damage: int, _attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if defender.has_effect("ex8_pivot_throw"):
		var amt = int(defender.get_effect_data("ex8_pivot_throw").get("amount", 10))
		modifiers.append("PIVOT THROW +" + str(amt))
		return damage + amt
	return damage

func _hook_ex8_psychic_shield(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if defender.has_effect("ex8_psychic_shield") and main.is_ex_pokemon(attacker):
		modifiers.append("PSYCHIC SHIELD (NO DAMAGE FROM EX)")
		return 0
	return damage

# EX14 Mysterious Shard (ex14-81 Pokémon Tool): prevent all effects of attacks, including damage, done to
# the holder by the opponent's Pokémon-ex.
func _hook_ex14_mysterious_shard(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not main.is_ex_pokemon(attacker): return damage
	for ac in defender.attached_cards:
		if ac.uid.to_lower() == "ex14-81":
			modifiers.append("MYSTERIOUS SHARD (NO DAMAGE FROM EX)")
			return 0
	return damage

# EX14 Cessation Crystal (ex14-74 Pokémon Tool): true while it is attached to either side's Active Pokémon.
func is_cessation_crystal_active() -> bool:
	for act in [main.player_active_pokemon, main.opponent_active_pokemon]:
		if act == null:
			continue
		for ac in act.attached_cards:
			if ac.uid.to_lower() == "ex14-74":
				return true
	return false

func _hook_ex8_advanced_armor(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if defender.has_effect("ex8_advanced_armor"):
		var st = attacker.metadata.get("subtypes", [])
		if "Stage 1" in st or "Stage 2" in st:
			modifiers.append("ADVANCED ARMOR (NO DAMAGE)")
			return 0
	return damage

# ── ex8 status-immunity, resistance, and on-attach / on-bench bodies ───────────

func ex8_blocks_status(pokemon: card_object, status: String) -> bool:
	if pokemon == null or status == "": return false
	if ex8_space_center_ignores_body(pokemon): return false
	if pokemon.has_ability("Self-control") and status == "Paralyzed" and not is_power_blocked_by_status(pokemon):
		return true
	if pokemon.has_ability("Carefree") and status == "Confused" and not is_power_blocked_by_status(pokemon):
		return true
	if pokemon.has_ability("Dragon Aura") and not is_power_blocked_by_status(pokemon):
		var has_fire = false
		var has_lightning = false
		for e in pokemon.attached_energies:
			if "Basic" not in e.metadata.get("subtypes", []): continue
			var prov = main.get_energy_provided_by_card(e)
			if "Fire" in prov: has_fire = true
			if "Lightning" in prov: has_lightning = true
		if has_fire and has_lightning:
			return true
	return false

func is_ex8_tropical_motion_active(attacker: card_object) -> bool:
	if attacker == null: return false
	var atk_is_opp = (attacker == main.opponent_active_pokemon or attacker in main.opponent_bench)
	var active = main.opponent_active_pokemon if atk_is_opp else main.player_active_pokemon
	return active != null and active.has_ability("Tropical Motion") and not is_power_blocked_by_status(active)

func is_ex8_commanding_aura_active(stadium_player_is_opp: bool) -> bool:
	var blocker_active = main.player_active_pokemon if stadium_player_is_opp else main.opponent_active_pokemon
	return blocker_active != null and blocker_active.has_ability("Commanding Aura") and not is_power_blocked_by_status(blocker_active)

# EX13 DELTA BLOCK (Golduck δ ex13-43): as long as any Stadium card with Holon in its name is in play, the
# opponent of the Golduck's owner can't play Stadium cards from hand.
func is_ex13_delta_block_active(stadium_player_is_opp: bool) -> bool:
	if main.current_stadium_card == null or "Holon" not in main.current_stadium_card.metadata.get("name",""):
		return false
	for p in main.card_ops.get_all_pokemon_in_play(not stadium_player_is_opp):
		if p.has_ability("Delta Block") and not is_body_blocked(p):
			return true
	return false

# SPACE CENTER (ex8-91 Stadium): ignore Poké-Bodies for all Basic Pokemon in play (both players),
# excluding Pokemon-ex and Pokemon that have an owner in their name.
func ex8_space_center_ignores_body(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if not main.is_stadium_in_play(StadiumIds.SPACE_CENTER): return false
	if not main.is_basic_pokemon(pokemon): return false
	if main.is_ex_pokemon(pokemon): return false
	if "'s " in pokemon.metadata.get("name",""): return false
	return true

# NATURAL CURE (Lombre ex8-34) auto-works via check_ex1_natural_cure (generic type-matched clear).

func check_ex8_lightning_burst(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null or energy_card == null: return
	if not target_pokemon.has_ability("Lightning Burst"): return
	if is_power_blocked_by_status(target_pokemon): return
	if "Darkness" not in main.get_energy_provided_by_card(energy_card): return
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	if opp_bench.is_empty(): return
	if not is_opponent:
		var do_it = await main.trainer_effects.gym1_prompt_yes_no(target_pokemon, "LIGHTNING BURST", "Switch the Defending Pokemon with one of the opponent's Bench?", "YES", "NO")
		if main._should_bail(): return
		if not do_it: return
	elif not _r4_cpu_drive_off_wanted():
		return
	await main.attack_effects.execute_ex3_force_switch_defender(target_pokemon, is_opponent)
	if main._should_bail(): return

func trigger_ex8_dragon_boost(rayquaza: card_object, is_opponent: bool) -> void:
	if rayquaza == null or not rayquaza.has_ability("Dragon Boost"): return
	var sources = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return p != rayquaza)
	# MULTI-SELECT: the player's "any number" is chosen on one screen up front
	var db_picks: Array = []
	if not is_opponent:
		var db_pool: Array = []
		for p in sources:
			for e in p.attached_energies:
				if main.is_basic_energy_card(e): db_pool.append(e)
		db_picks = await main.card_ops.prompt_select_cards(db_pool, 0, db_pool.size(), "DRAGON BOOST", "Choose any number of basic Energy to move to Rayquaza ex", "MOVE")
		if main._should_bail(): return
	while true:
		var movable: Array = []
		for p in sources:
			for e in p.attached_energies:
				if main.is_basic_energy_card(e):
					movable.append({"energy": e, "from": p})
		if movable.is_empty():
			break
		var chosen_entry
		if is_opponent:
			# was "any Benched basic Energy until Rayquaza has 3". Now Energy the others don't need, only
			# while it brings a Rayquaza ex attack closer to payable.
			var db_plan = r4_cpu_plan_energy_moves(sources, func(p): return p.attached_energies.filter(func(x): return main.is_basic_energy_card(x)), 1, false, [rayquaza])
			if db_plan.is_empty():
				break
			db_plan[0]["to"].attached_energies.erase(db_plan[0]["e"])
			db_plan[0]["from"].attached_energies.append(db_plan[0]["e"])
			chosen_entry = {"energy": db_plan[0]["e"], "from": db_plan[0]["from"]}
		else:
			if db_picks.is_empty(): break
			var pick = db_picks.pop_front()
			chosen_entry = null
			for m in movable:
				if m["energy"] == pick:
					chosen_entry = m
					break
			if chosen_entry == null: break
		var e = chosen_entry["energy"]
		var from_p = chosen_entry["from"]
		var _emr_15332: Dictionary = main.card_ops.capture_rect(e, "attached", false)
		from_p.attached_energies.erase(e)
		rayquaza.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "attached", _emr_15332)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
	main.display_pokemon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	await main.show_message("DRAGON BOOST! MOVED ENERGY TO RAYQUAZA EX!")
	if main._should_bail(): return

func refresh_ex8_sunbeam_hp() -> void:
	for side in [false, true]:
		var has_solrock = false
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.has_ability("Sunbeam") and not is_power_blocked_by_status(p) and not ex8_space_center_ignores_body(p):
				has_solrock = true
				break
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.metadata.get("name","") != "Lunatone": continue
			if has_solrock:
				if p.max_hp_override != 80:
					var dmg_taken = max(0, (p.max_hp_override if p.max_hp_override > 0 else int(p.metadata.get("hp","0"))) - p.current_hp)
					p.max_hp_override = 80
					p.current_hp = max(1, 80 - dmg_taken)
			elif p.max_hp_override == 80:
				var base = int(p.metadata.get("hp","0"))
				var dmg_taken2 = max(0, p.max_hp_override - p.current_hp)
				p.max_hp_override = 0
				p.current_hp = max(0, base - dmg_taken2)

# ══════════════════════════════════════════════════════════════════════════════
#                        EX9 (EX EMERALD) POWERS & BODIES
# ══════════════════════════════════════════════════════════════════════════════
func _register_ex9_powers() -> void:
	# Form Change (Deoxys/Deoxys ex) and Baby Evolution (Pichu) already reuse existing name-generic
	# handlers (power_ex8_form_change / power_ex2_baby_evolution) — no re-registration needed.
	_power_dispatch["Heal Dance"]    = func(p): await power_ex9_heal_dance(p)
	_power_dispatch["Water Cyclone"] = func(p): await power_ex9_water_cyclone(p)

# HEAL DANCE (Gardevoir ex9-4): once during your turn, remove 2 damage counters from 1 of your Pokemon.
func power_ex9_heal_dance(gardevoir: card_object) -> void:
	var is_opponent = gardevoir.is_owner_opp(main)
	if is_power_blocked_by_status(gardevoir):
		await main.show_message("HEAL DANCE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var hd_flag = main.opponent_ex5_heal_dance_used if is_opponent else main.player_ex5_heal_dance_used
	if gardevoir.power_used_this_turn or hd_flag:
		await main.show_message("HEAL DANCE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return p != null and p.get_damage_counters() > 0)
	if pool.is_empty():
		await main.show_message("NO DAMAGED POKEMON TO HEAL!")
		if main._should_bail(): return
		return
	var target: card_object
	if is_opponent:
		target = main.cpu_ai.cpu_pick_benefit_recipient(pool, "heal")
		if target == null: target = pool[0]
	elif pool.size() == 1:
		target = pool[0]
	else:
		target = await main.card_ops.choose_card(pool, false, "HEAL DANCE", "Choose one of your Pokemon to remove 2 damage counters from", "HEAL", false, func(c): return float(c.get_damage_counters()))
		if main._should_bail(): return
		if target == null: return
	gardevoir.power_used_this_turn = true
	if is_opponent: main.opponent_ex5_heal_dance_used = true
	else: main.player_ex5_heal_dance_used = true
	await main.card_ops.heal_pokemon(target, 20, is_opponent)
	if main._should_bail(): return
	await main.show_message("HEAL DANCE! REMOVED 2 DAMAGE COUNTERS FROM " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# WATER CYCLONE (Swampert ex9-11): as often as you like, move a Water Energy attached to 1 of your Active
# Pokemon to 1 of your Benched Pokemon.
func power_ex9_water_cyclone(swampert: card_object) -> void:
	var is_opponent = swampert.is_owner_opp(main)
	if is_power_blocked_by_status(swampert):
		await main.show_message("WATER CYCLONE IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opponent else main.player_bench
	if bench.is_empty():
		await main.show_message("NO BENCHED POKEMON TO MOVE ENERGY TO!")
		if main._should_bail(): return
		return
	if is_opponent:
		# When its Active is about to be Knocked Out and can't take a KO itself this turn, it saves the Water Energy by
		# moving it to the Benched Pokemon that need it most.
		var wc_a = main.opponent_active_pokemon
		if wc_a == null: return
		var wc_moved := 0
		for e in wc_a.attached_energies.duplicate():
			if not ("Water" in main.get_energy_provided_by_card(e)): continue
			var wc_t = main.cpu_ai.cpu_pick_benefit_recipient(bench, "energy", e)
			if wc_t == null: wc_t = bench[0]
			var _emr_15430: Dictionary = main.card_ops.capture_rect(e, "attached", false)
			wc_a.attached_energies.erase(e)
			wc_t.attached_energies.append(e)
			await main.card_ops.fly_attach(e, "attached", _emr_15430)
			if main._should_bail(): return
			main.play_energy_attach_sfx()
			wc_moved += 1
		if wc_moved > 0:
			main.display_active_pokemon_energies(true)
			main.display_pokemon(true)
			await main.show_message("WATER CYCLONE! MOVED " + str(wc_moved) + " WATER ENERGY TO THE BENCH!")
		return
	while true:
		# Gather the Water Energy currently on your Active Pokemon (single-battle: one Active).
		var water_sources: Array = []
		for ap in main.card_ops.get_active_pokemon(is_opponent):
			if ap == null: continue
			for e in ap.attached_energies:
				if "Water" in main.get_energy_provided_by_card(e):
					water_sources.append({"energy": e, "holder": ap})
		if water_sources.is_empty():
			await main.show_message("NO WATER ENERGY ON YOUR ACTIVE POKEMON!")
			if main._should_bail(): return
			return
		var energy_cards = water_sources.map(func(d): return d["energy"])
		var pick_energy = await main.card_ops.prompt_select_card(energy_cards, "WATER CYCLONE", "Choose a Water Energy to move (or cancel to stop)", "MOVE", true, true)
		if main._should_bail(): return
		if pick_energy == null: return
		var pick_holder: card_object = null
		for d in water_sources:
			if d["energy"] == pick_energy: pick_holder = d["holder"]
		var target = await main.card_ops.prompt_select_card(bench, "WATER CYCLONE", "Choose a Benched Pokemon to move it to", "ATTACH", true)
		if main._should_bail(): return
		if target == null: return
		var _emr_15461: Dictionary = main.card_ops.capture_rect(pick_energy, "attached", false)
		pick_holder.attached_energies.erase(pick_energy)
		target.attached_energies.append(pick_energy)
		await main.card_ops.fly_attach(pick_energy, "attached", _emr_15461)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(is_opponent)
		main.display_pokemon(is_opponent)
		await main.show_message("WATER CYCLONE! MOVED WATER ENERGY TO " + target.metadata.get("name","").to_upper() + "!")
		if main._should_bail(): return

func cpu_phase_ex9_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var wc_sw = _find_cpu_pokemon_with_power("Water Cyclone")
	var wc_a = main.opponent_active_pokemon
	if wc_sw != null and wc_a != null and not is_power_blocked(wc_sw) and not main.opponent_bench.is_empty() \
			and wc_a.attached_energies.any(func(e): return "Water" in main.get_energy_provided_by_card(e)):
		var th = main.cpu_ai.evaluate_ko_threats()
		var pa = main.player_active_pokemon
		var can_ko = pa != null and main.attack_effects.r4_would_ko(wc_a, pa, main.attack_effects.r4_best_payable_damage(wc_a))
		if th.get("cpu_active_guaranteed_ko", false) and not can_ko:
			await announce_cpu_power(wc_sw, "Water Cyclone")
			if main._should_bail(): return
			await power_ex9_water_cyclone(wc_sw)
			if main._should_bail(): return
	# Heal Dance (Gardevoir): heal the CPU's most-damaged Pokemon if any is damaged.
	var gard = _find_cpu_pokemon_with_power("Heal Dance")
	if gard != null and not gard.power_used_this_turn and not main.opponent_ex5_heal_dance_used and not is_power_blocked(gard):
		var any_damaged = main.card_ops.get_all_pokemon_in_play(true).any(func(p): return p != null and p.get_damage_counters() > 0)
		if any_damaged:
			await announce_cpu_power(gard, "Heal Dance")
			if main._should_bail(): return
			await power_ex9_heal_dance(gard)
			if main._should_bail(): return

# ── ex9 passive bodies ────────────────────────────────────────────────────────

# EX9 Battle Frontier (ex9-75 Stadium): a Colorless/Darkness/Metal Evolved Pokemon can't use any
# Poké-Powers or Poké-Bodies while this Stadium is in play.
func battle_frontier_disables(pokemon: card_object) -> bool:
	if pokemon == null: return false
	# ex9-75 and ex16-71 are the same card (identical text) reprinted in two sets.
	if not (main.is_stadium_in_play(StadiumIds.BATTLE_FRONTIER) or main.is_stadium_in_play(StadiumIds.BATTLE_FRONTIER_EX16)): return false
	var st = pokemon.metadata.get("subtypes", [])
	if not ("Stage 1" in st or "Stage 2" in st): return false
	var types = pokemon.get_effective_types()
	return "Colorless" in types or "Darkness" in types or "Metal" in types

# BLAZE (Blaziken ex9-1): while its own HP is 40 or less, +40 damage.
func _hook_ex9_blaze(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if battle_frontier_disables(attacker): return damage
	if attacker.has_ability("Blaze") and not is_power_blocked_by_status(attacker) and attacker.current_hp <= 40:
		modifiers.append("BLAZE +40")
		return damage + 40
	return damage

# MIST (Altaria ex ex9-90): damage from Stage 2 Evolved attackers is reduced by 30 (after W/R).
func _hook_ex9_mist(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if battle_frontier_disables(defender): return damage
	if not defender.has_ability("Mist") or is_power_blocked_by_status(defender): return damage
	if "Stage 2" in attacker.metadata.get("subtypes", []):
		var r = min(damage, 30)
		modifiers.append("MIST -" + str(r))
		return damage - r
	return damage

# RAI-SHIELD (Raichu ex ex9-97): damage from the opponent's Pokemon-ex is reduced by 30 (after W/R).
func _hook_ex9_rai_shield(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not defender.has_ability("Rai-shield") or is_power_blocked_by_status(defender): return damage
	if main.is_ex_pokemon(attacker):
		var r = min(damage, 30)
		modifiers.append("RAI-SHIELD -" + str(r))
		return damage - r
	return damage

# EX9 status-immunity bodies (consulted in Card_Ops.apply_status).
#  • MAGMA ARMOR (Camerupt ex ex9-92): can't be Asleep or Paralyzed.
#  • GREEN ESSENCE (Sceptile ex9-10): your Active Pokemon that has Grass Energy attached can't be
#    affected by any Special Conditions, as long as a Sceptile with Green Essence is in play.
func ex9_blocks_status(pokemon: card_object, status: String) -> bool:
	if pokemon == null or status == "": return false
	if pokemon.has_ability("Magma Armor") and status in ["Asleep", "Paralyzed"] and not is_power_blocked_by_status(pokemon) \
			and not battle_frontier_disables(pokemon):
		return true
	var side_opp = pokemon.is_owner_opp(main)
	var active = main.opponent_active_pokemon if side_opp else main.player_active_pokemon
	if pokemon == active:
		var has_grass = false
		for e in pokemon.attached_energies:
			if "Grass" in main.get_energy_provided_by_card(e):
				has_grass = true
				break
		if has_grass:
			for p in main.card_ops.get_all_pokemon_in_play(side_opp):
				if p.has_ability("Green Essence") and not is_power_blocked_by_status(p) and not battle_frontier_disables(p):
					return true
	return false

# EX13 CLEAR BODY (Regice ex13-27 / Regirock ex13-28 / Registeel ex13-29): the Pokemon can't be
# affected by any Special Conditions.
func ex13_blocks_status(pokemon: card_object, status: String) -> bool:
	if pokemon == null or status == "": return false
	if pokemon.has_ability("Clear Body") and not is_power_blocked_by_status(pokemon):
		return true
	return false

# DARK HOLE (Dusclops ex ex9-94 on your Bench): don't apply Darkness Weakness for your Pokemon in play.
func ex9_ignores_darkness_weakness(defender: card_object) -> bool:
	if defender == null: return false
	var side_opp = defender.is_owner_opp(main)
	var bench = main.opponent_bench if side_opp else main.player_bench
	for p in bench:
		if p != null and p.has_ability("Dark Hole") and not is_power_blocked_by_status(p):
			return true
	return false

# MYSTIC SCALE (Milotic ex ex9-96): true while a Milotic ex with Mystic Scale is anywhere in play.
func is_ex9_mystic_scale_in_play() -> bool:
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p != null and p.has_ability("Mystic Scale") and not is_power_blocked_by_status(p):
				return true
	return false

# MYSTIC SCALE second clause: discard all Technical Machine cards attached to any Pokemon in play.
func ex9_enforce_mystic_scale() -> void:
	if not is_ex9_mystic_scale_in_play(): return
	for side in [false, true]:
		var discard = main.opponent_discard_pile if side else main.player_discard_pile
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p == null: continue
			for ac in p.attached_cards.duplicate():
				if "Technical Machine" in ac.metadata.get("subtypes", []):
					var _fr1: Dictionary = main.card_ops.capture_rect(ac, "attached", side)
					p.attached_cards.erase(ac)
					ac.current_location = "discard"
					discard.append(ac)
					main.card_ops.fly_card(ac, "attached", "discard", side, -1, _fr1)
			main.update_discard_pile_display(side)

# ════════════════════════════════════════════════════════════════════════════════════════════════
# ex10 (EX Unseen Forces) — Poké-Powers & Poké-Bodies
# ════════════════════════════════════════════════════════════════════════════════════════════════
func _register_ex10_powers() -> void:
	# Baby Evolution (Cleffa/Elekid/Smoochum/Tyrogue) reuses power_ex2_baby_evolution (name-generic).
	_power_dispatch["Item Search"]      = func(p): await power_ex10_item_search(p)
	_power_dispatch["3-D Reset"]        = func(p): await power_ex10_3d_reset(p)
	_power_dispatch["Snappy Move"]      = func(p): await power_ex10_snappy_move(p)
	_power_dispatch["Makeover"]         = func(p): await power_ex10_makeover(p)
	_power_dispatch["Nurture and Heal"] = func(p): await power_ex10_nurture_and_heal(p)
	_power_dispatch["Night Cry"]        = func(p): await power_ex10_night_cry(p)
	_power_dispatch["Shuffle"]          = func(p): await power_ex10_shuffle(p)

# ITEM SEARCH (Slowking ex10-14): once per turn, search your deck for a Pokémon Tool card → hand.
func power_ex10_item_search(slowking: card_object) -> void:
	var is_opp = slowking.is_owner_opp(main)
	if is_power_blocked_by_status(slowking):
		await main.show_message("ITEM SEARCH IS BLOCKED BY A SPECIAL CONDITION!")
		if main._should_bail(): return
		return
	if slowking.power_used_this_turn:
		await main.show_message("ITEM SEARCH ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	slowking.power_used_this_turn = true
	var found = await main.card_ops.search_deck_to_hand(is_opp, func(c): return "Pokémon Tool" in c.metadata.get("subtypes", []), "ITEM SEARCH: CHOOSE A POKÉMON TOOL", 1)
	if main._should_bail(): return
	if found.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opp, (main.opponent_deck if is_opp else main.player_deck), "NO POKÉMON TOOL IN DECK!")
	else:
		await main.show_message("ITEM SEARCH! ADDED A POKÉMON TOOL TO HAND!")
	if main._should_bail(): return

# 3-D RESET (Porygon2 ex10-12): as often as you like, return a Pokémon Tool attached to 1 of your
# Pokémon to your hand.
func power_ex10_3d_reset(porygon2: card_object) -> void:
	var is_opp = porygon2.is_owner_opp(main)
	if is_power_blocked_by_status(porygon2):
		await main.show_message("3-D RESET IS BLOCKED BY A SPECIAL CONDITION!")
		if main._should_bail(): return
		return
	if is_opp:
		return   # CPU doesn't use this situational tool-recycling power.
	while true:
		var holders: Array = []
		for p in main.card_ops.get_all_pokemon_in_play(is_opp):
			for ac in p.attached_cards:
				if "Pokémon Tool" in ac.metadata.get("subtypes", []):
					holders.append({"tool": ac, "holder": p})
		if holders.is_empty():
			await main.show_message("NO POKÉMON TOOLS ATTACHED TO YOUR POKÉMON!")
			if main._should_bail(): return
			return
		var tool_cards = holders.map(func(h): return h["tool"])
		var pick = await main.card_ops.prompt_select_card(tool_cards, "3-D RESET", "Return which Pokémon Tool to your hand? (cancel to stop)", "RETURN", true, true)
		if main._should_bail(): return
		if pick == null: return
		var holder: card_object = null
		for h in holders:
			if h["tool"] == pick: holder = h["holder"]
		var _fr1: Dictionary = main.card_ops.capture_rect(pick, "attached", false)
		holder.attached_cards.erase(pick)
		pick.current_location = "hand"
		main.player_hand.append(pick)
		await main.card_ops.fly_card(pick, "attached", "hand", false, -1, _fr1)
		main.trainer_effects.display_attached_trainer_cards(is_opp)
		main.refresh_hand_display(is_opp)
		main.display_pokemon(is_opp)
		await main.show_message("3-D RESET! RETURNED " + pick.metadata.get("name","").to_upper() + " TO YOUR HAND!")
		if main._should_bail(): return

# SNAPPY MOVE (Aipom ex10-34): once per turn, if Aipom is on your Bench, draw a card, then discard all
# cards attached to Aipom and put Aipom on the bottom of your deck.
func power_ex10_snappy_move(aipom: card_object) -> void:
	var is_opp = aipom.is_owner_opp(main)
	var bench = main.opponent_bench if is_opp else main.player_bench
	if aipom not in bench:
		await main.show_message("SNAPPY MOVE CAN ONLY BE USED FROM THE BENCH!")
		if main._should_bail(): return
		return
	if is_power_blocked_by_status(aipom):
		await main.show_message("SNAPPY MOVE IS BLOCKED!")
		if main._should_bail(): return
		return
	if aipom.power_used_this_turn:
		if main._should_bail(): return
		return
	aipom.power_used_this_turn = true
	await main.card_ops.draw_n(is_opp, 1)
	if main._should_bail(): return
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	for e in aipom.attached_energies.duplicate():
		main.card_ops.discard_energy_from_pokemon(e, is_opp)
	for c in aipom.attached_cards.duplicate():
		var sm_r: Dictionary = main.card_ops.capture_rect(c, "attached", is_opp)
		aipom.attached_cards.erase(c)
		c.current_location = "discard"
		discard.append(c)
		main.card_ops.fly_card(c, "attached", "discard", is_opp, -1, sm_r)
	var _fr1: Dictionary = main.card_ops.capture_rect(aipom, "play", is_opp)
	bench.erase(aipom)
	aipom.current_hp = aipom.get_max_hp()
	aipom.special_condition = ""; aipom.is_poisoned = false; aipom.is_burned = false
	aipom.current_location = "deck"
	var deck = main.opponent_deck if is_opp else main.player_deck
	deck.append(aipom)
	await main.card_ops.fly_card(aipom, "play", "deck", is_opp, -1, _fr1)
	main.update_deck_icon(is_opp)
	main.update_discard_pile_display(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("SNAPPY MOVE! AIPOM WAS PUT ON THE BOTTOM OF YOUR DECK!")
	if main._should_bail(): return

# MAKEOVER (Smeargle ex10-48): once per turn, discard a basic Energy attached to 1 of your Pokémon
# (excluding Pokémon-ex); if you do, search your discard pile for a DIFFERENT basic Energy and attach
# it to that Pokémon.
func power_ex10_makeover(smeargle: card_object) -> void:
	var is_opp = smeargle.is_owner_opp(main)
	if is_power_blocked_by_status(smeargle):
		await main.show_message("MAKEOVER IS BLOCKED BY A SPECIAL CONDITION!")
		if main._should_bail(): return
		return
	if smeargle.power_used_this_turn:
		await main.show_message("MAKEOVER ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	if is_opp:
		# Swap an unneeded basic Energy for one from the discard that brings that Pokemon's attacks closer to payable.
		var mk = _r4_cpu_makeover_plan()
		if mk.is_empty(): return
		smeargle.power_used_this_turn = true
		var mk_p: card_object = mk["p"]
		mk_p.attached_energies.erase(mk["out"])
		main.card_ops.discard_energy_from_pokemon(mk["out"], true)
		main.opponent_discard_pile.erase(mk["in"])
		mk["in"].current_location = "attached"
		mk_p.attached_energies.append(mk["in"])
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(true)
		main.display_pokemon(true)
		main.update_discard_pile_display(true)
		await main.show_message("MAKEOVER! SWAPPED " + mk["out"].metadata.get("name","").to_upper() + " FOR " + mk["in"].metadata.get("name","").to_upper() + " ON " + mk_p.metadata.get("name","").to_upper() + "!")
		return
	var holders: Array = []
	for p in main.card_ops.get_all_pokemon_in_play(is_opp):
		if main.is_ex_pokemon(p): continue
		for e in p.attached_energies:
			if "Basic" in e.metadata.get("subtypes", []):
				holders.append({"energy": e, "holder": p})
	if holders.is_empty():
		await main.show_message("NO BASIC ENERGY TO DISCARD!")
		if main._should_bail(): return
		return
	var energy_cards = holders.map(func(h): return h["energy"])
	var pick = await main.card_ops.prompt_select_card(energy_cards, "MAKEOVER", "Discard which basic Energy?", "DISCARD", true, true)
	if main._should_bail(): return
	if pick == null: return
	var holder: card_object = null
	for h in holders:
		if h["energy"] == pick: holder = h["holder"]
	var discarded_name = pick.metadata.get("name","")
	holder.attached_energies.erase(pick)
	main.card_ops.discard_energy_from_pokemon(pick, is_opp)
	main.display_active_pokemon_energies(is_opp)
	smeargle.power_used_this_turn = true
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var pool = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]) and c.metadata.get("name","") != discarded_name)
	if pool.is_empty():
		await main.show_message("NO DIFFERENT BASIC ENERGY IN DISCARD PILE!")
		if main._should_bail(): return
		return
	var new_e = await main.card_ops.choose_card(pool, false, "MAKEOVER", "Attach which basic Energy from your discard pile?", "ATTACH", false, Callable(), true)
	if main._should_bail(): return
	if new_e == null: new_e = pool[0]
	discard.erase(new_e)
	new_e.current_location = "attached"
	holder.attached_energies.append(new_e)
	await main.card_ops.fly_attach(new_e, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	main.update_discard_pile_display(is_opp)
	await main.show_message("MAKEOVER! ATTACHED " + new_e.metadata.get("name","").to_upper() + " TO " + holder.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

func _r4_cpu_makeover_plan() -> Dictionary:
	var best := {}
	var best_gain := 0
	var disc = main.opponent_discard_pile.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]))
	if disc.is_empty(): return best
	for p in main.card_ops.get_all_pokemon_in_play(true):
		if main.is_ex_pokemon(p): continue
		var before = _r4_min_unmet(p)
		if before <= 0 or before >= 99: continue
		for idx in range(p.attached_energies.size()):
			var e = p.attached_energies[idx]
			if not ("Basic" in e.metadata.get("subtypes", [])): continue
			for ne in disc:
				if ne.metadata.get("name","") == e.metadata.get("name",""): continue
				p.attached_energies[idx] = ne
				var gain = before - _r4_min_unmet(p)
				p.attached_energies[idx] = e
				if gain > best_gain:
					best_gain = gain
					best = {"p": p, "out": e, "in": ne}
	return best

# NURTURE AND HEAL (Meganium ex ex10-106): once per turn, attach a Grass Energy from your hand to 1 of
# your Pokémon and remove 1 damage counter from that Pokémon.
func power_ex10_nurture_and_heal(meganium: card_object) -> void:
	var is_opp = meganium.is_owner_opp(main)
	if is_power_blocked_by_status(meganium):
		await main.show_message("NURTURE AND HEAL IS BLOCKED BY A SPECIAL CONDITION!")
		if main._should_bail(): return
		return
	if meganium.power_used_this_turn:
		await main.show_message("NURTURE AND HEAL ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opp else main.player_hand
	var grass = hand.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]) and "Grass" in main.get_energy_provided_by_card(c))
	if grass.is_empty():
		await main.show_message("NO GRASS ENERGY IN HAND!")
		if main._should_bail(): return
		return
	var targets = main.card_ops.get_all_pokemon_in_play(is_opp)
	var target: card_object
	if is_opp:
		# The Grass Energy goes where it helps an attack most; the heal breaks ties.
		var nh_best := -INF
		target = targets[0]
		for t in targets:
			var s: float = main.cpu_ai.cpu_rank_benefit_recipient(t, "energy", grass[0]) + (5.0 if t.get_damage_counters() > 0 else 0.0)
			if s > nh_best:
				nh_best = s
				target = t
	else:
		target = await main.card_ops.choose_card(targets, false, "NURTURE AND HEAL", "Attach Grass Energy to (and heal) which Pokémon?", "SELECT", false)
		if main._should_bail(): return
		if target == null: return
	meganium.power_used_this_turn = true
	var e = grass[0]
	var _atr_15780: Dictionary = main.card_ops.capture_rect_any(e)
	hand.erase(e)
	e.current_location = "attached"
	target.attached_energies.append(e)
	await main.card_ops.fly_attach(e, "hand", _atr_15780)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	await main.card_ops.heal_pokemon(target, 10, is_opp)
	if main._should_bail(): return
	main.refresh_hand_display(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("NURTURE AND HEAL! ATTACHED GRASS ENERGY AND REMOVED 1 DAMAGE COUNTER!")
	if main._should_bail(): return

# NIGHT CRY (Rocket's Persian ex ex10-116): once per turn, if Persian is on your Bench, search your deck
# for a Pokémon with Dark or Rocket's in its name → hand.
func power_ex10_night_cry(persian: card_object) -> void:
	var is_opp = persian.is_owner_opp(main)
	var bench = main.opponent_bench if is_opp else main.player_bench
	if persian not in bench:
		await main.show_message("NIGHT CRY CAN ONLY BE USED FROM THE BENCH!")
		if main._should_bail(): return
		return
	if persian.power_used_this_turn:
		await main.show_message("NIGHT CRY ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	persian.power_used_this_turn = true
	var found = await main.card_ops.search_deck_to_hand(is_opp, func(c): return c.metadata.get("supertype","") == "Pokémon" and ("Dark" in c.metadata.get("name","") or "Rocket's" in c.metadata.get("name","")), "NIGHT CRY: CHOOSE A DARK/ROCKET'S POKÉMON", 1)
	if main._should_bail(): return
	if found.is_empty():
		await main.card_ops.reveal_nothing_fits(is_opp, (main.opponent_deck if is_opp else main.player_deck), "NO MATCHING POKÉMON IN DECK!")
	else:
		await main.show_message("NIGHT CRY! ADDED A POKÉMON TO HAND!")
	if main._should_bail(): return

# SHUFFLE (Unown ex10-A…): once per turn, search your deck for another Unown and switch it with this
# Unown (all attachments, damage, conditions and effects transfer); put this Unown on top of your deck.
func power_ex10_shuffle(unown: card_object) -> void:
	var is_opp = unown.is_owner_opp(main)
	if is_power_blocked_by_status(unown):
		await main.show_message("SHUFFLE IS BLOCKED!")
		if main._should_bail(): return
		return
	if unown.power_used_this_turn:
		await main.show_message("SHUFFLE ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	if is_opp:
		return   # CPU skips this situational Unown-swap power.
	var deck = main.player_deck
	var pool = deck.filter(func(c): return "Unown" in c.metadata.get("name","") and c.uid != unown.uid)
	if pool.is_empty():
		unown.power_used_this_turn = true
		await main.card_ops.reveal_nothing_fits(is_opp, deck, "NO OTHER UNOWN IN DECK!")
		deck.shuffle(); main.update_deck_icon(is_opp)
		if main._should_bail(): return
		return
	var new_unown = await main.card_ops.choose_card(pool, false, "SHUFFLE", "Switch in which Unown?", "SELECT", true, Callable(), true)
	if main._should_bail(): return
	if new_unown == null:
		deck.shuffle(); main.update_deck_icon(is_opp)
		return
	unown.power_used_this_turn = true
	deck.erase(new_unown)
	# Transfer runtime state to the incoming Unown.
	new_unown.attached_energies = unown.attached_energies
	new_unown.attached_cards = unown.attached_cards
	new_unown.attached_pre_evolutions = unown.attached_pre_evolutions
	new_unown.current_hp = unown.current_hp - (unown.get_max_hp() - new_unown.get_max_hp())
	new_unown.current_hp = max(1, new_unown.current_hp)
	new_unown.special_condition = unown.special_condition
	new_unown.is_poisoned = unown.is_poisoned
	new_unown.is_burned = unown.is_burned
	# Put the swapped Unown into its play slot.
	if unown == main.player_active_pokemon:
		new_unown.current_location = "active"
		main.player_active_pokemon = new_unown
	else:
		new_unown.current_location = "bench"
		var b = main.player_bench
		var idx = b.find(unown)
		if idx != -1: b[idx] = new_unown
	# Reset the swapped-out Unown and place it on top of the deck.
	unown.attached_energies = []
	unown.attached_cards = []
	unown.attached_pre_evolutions = []
	unown.current_hp = unown.get_max_hp()
	unown.special_condition = ""; unown.is_poisoned = false; unown.is_burned = false
	unown.current_location = "deck"
	deck.push_front(unown)
	main.card_ops.fly_card(unown, "play", "deck", is_opp)
	deck.shuffle()
	deck.erase(unown)
	deck.push_front(unown)   # ensure it ends up on top after the shuffle
	main.update_deck_icon(is_opp)
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	await main.show_message("SHUFFLE! SWITCHED IN " + new_unown.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

func cpu_phase_ex10_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	# Item Search (Slowking): search a tool if the CPU still has one in its deck.
	var slowking = _find_cpu_pokemon_with_power("Item Search")
	if slowking != null and not slowking.power_used_this_turn and not _cpu_power_locked(slowking):
		if main.opponent_deck.any(func(c): return "Pokémon Tool" in c.metadata.get("subtypes", [])):
			await announce_cpu_power(slowking, "Item Search")
			if main._should_bail(): return
			await power_ex10_item_search(slowking)
			if main._should_bail(): return
	# Nurture and Heal (Meganium ex): attach Grass Energy + heal if beneficial.
	var meg = _find_cpu_pokemon_with_power("Nurture and Heal")
	if meg != null and not meg.power_used_this_turn and not _cpu_power_locked(meg):
		var has_grass = main.opponent_hand.any(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]) and "Grass" in main.get_energy_provided_by_card(c))
		if has_grass:
			await announce_cpu_power(meg, "Nurture and Heal")
			if main._should_bail(): return
			await power_ex10_nurture_and_heal(meg)
			if main._should_bail(): return
	var smeargle = _find_cpu_pokemon_with_power("Makeover")
	if smeargle != null and not smeargle.power_used_this_turn and not _cpu_power_locked(smeargle) and not _r4_cpu_makeover_plan().is_empty():
		await announce_cpu_power(smeargle, "Makeover")
		if main._should_bail(): return
		await power_ex10_makeover(smeargle)
		if main._should_bail(): return
	var aipom = _find_cpu_pokemon_with_power("Snappy Move")
	if aipom != null and aipom in main.opponent_bench and not aipom.power_used_this_turn and not _cpu_power_locked(aipom) \
			and aipom.attached_energies.is_empty() and aipom.attached_cards.is_empty() and main.opponent_deck.size() > 3 \
			and (main.opponent_bench.size() >= main.get_max_bench_size() or main.opponent_hand.size() <= 3):
		await announce_cpu_power(aipom, "Snappy Move")
		if main._should_bail(): return
		await power_ex10_snappy_move(aipom)
		if main._should_bail(): return
	# Night Cry (Rocket's Persian ex): fetch a Dark/Rocket's Pokémon from deck.
	var persian = _find_cpu_pokemon_with_power("Night Cry")
	if persian != null and not persian.power_used_this_turn and persian in main.opponent_bench:
		if main.opponent_deck.any(func(c): return c.metadata.get("supertype","") == "Pokémon" and ("Dark" in c.metadata.get("name","") or "Rocket's" in c.metadata.get("name",""))):
			await announce_cpu_power(persian, "Night Cry")
			if main._should_bail(): return
			await power_ex10_night_cry(persian)
			if main._should_bail(): return

# ── ex10 on-evolve (played-from-hand-to-evolve) power triggers ────────────────────────────────

# BLISSFUL SUPPORT (Blissey ex ex10-101): on evolve, may discard all Energy from any number of your
# Pokémon and remove all damage counters from those Pokémon.
func trigger_ex10_blissful_support(blissey: card_object, is_opponent: bool) -> void:
	var candidates = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return not p.attached_energies.is_empty() and p.get_damage_counters() > 0)
	if candidates.is_empty(): return
	var chosen: Array = []
	if is_opponent:
		# CPU: heal any Pokémon that is damaged and can spare its Energy (never the Active it needs to attack).
		for p in candidates:
			if p != main.opponent_active_pokemon and p.get_damage_counters() >= 3:
				chosen.append(p)
	else:
		for p in candidates:
			var yes = await main.trainer_effects.gym1_prompt_yes_no(p, "BLISSFUL SUPPORT", "Discard all Energy from " + p.metadata.get("name","").to_upper() + " to remove all its damage?", "YES", "NO")
			if main._should_bail(): return
			if yes: chosen.append(p)
	for p in chosen:
		for e in p.attached_energies.duplicate():
			p.attached_energies.erase(e)
			main.card_ops.discard_energy_from_pokemon(e, is_opponent)
		p.current_hp = p.get_max_hp()
		main.display_hp_circles_above_align(p, is_opponent)
	if not chosen.is_empty():
		main.display_pokemon(is_opponent)
		main.display_active_pokemon_energies(is_opponent)
		await main.show_message("BLISSFUL SUPPORT! REMOVED ALL DAMAGE FROM " + str(chosen.size()) + " POKÉMON!")
		if main._should_bail(): return

# DEVO FLASH (Espeon ex ex10-102): on evolve, choose an Evolved Pokémon on the opponent's Bench and
# remove the highest Stage Evolution card from it (put it into the opponent's hand).
func trigger_ex10_devo_flash(espeon: card_object, is_opponent: bool) -> void:
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	var pool = opp_bench.filter(func(p): var st = p.metadata.get("subtypes", []); return "Stage 1" in st or "Stage 2" in st)
	if pool.is_empty(): return
	var target: card_object
	if is_opponent:
		# Disrupt whichever opponent Pokemon is the biggest threat (an ex, or highest-damage attacker).
		target = main.cpu_ai.cpu_pick_snipe_target(pool, 0)
		if target == null: target = pool[0]
	else:
		target = await main.card_ops.choose_card(pool, false, "DEVO FLASH", "Remove the highest Evolution from which Benched Pokémon?", "SELECT", true)
		if main._should_bail(): return
		if target == null: return
	await main.attack_effects._ex2_devolve_pokemon(target, not is_opponent, "hand")
	if main._should_bail(): return

# BURSTING UP (Typhlosion ex ex10-110): on evolve, count the opponent's Benched Pokémon; search your
# deck for up to that many Fire Energy and attach them to 1 of your Fire Pokémon.
func trigger_ex10_bursting_up(typhlosion: card_object, is_opponent: bool) -> void:
	var opp_bench = main.player_bench if is_opponent else main.opponent_bench
	var n = opp_bench.size()
	if n <= 0: return
	var fire_pokemon = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return "Fire" in p.get_effective_types())
	if fire_pokemon.is_empty(): return
	var target: card_object
	if is_opponent:
		var bu_e = (main.opponent_deck.filter(func(c): return main.is_typed_energy_card(c, "Fire")))
		target = main.cpu_ai.cpu_pick_benefit_recipient(fire_pokemon, "energy", bu_e[0] if not bu_e.is_empty() else null)
		if target == null: target = typhlosion if typhlosion in fire_pokemon else fire_pokemon[0]
	else:
		target = await main.card_ops.choose_card(fire_pokemon, false, "BURSTING UP", "Attach Fire Energy to which of your Fire Pokémon?", "SELECT", false)
		if main._should_bail(): return
		if target == null: target = fire_pokemon[0]
	var deck = main.opponent_deck if is_opponent else main.player_deck
	var attached = 0
	var bu_picks: Array = []
	if not is_opponent:
		bu_picks = await main.card_ops.prompt_select_cards(deck.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]) and "Fire" in main.get_energy_provided_by_card(c)),
			0, n, "BURSTING UP", "Choose up to " + str(n) + " Fire Energy to attach", "ATTACH")
		if main._should_bail(): return
	for i in range(n):
		var pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes",[]) and "Fire" in main.get_energy_provided_by_card(c))
		if pool.is_empty(): break
		var e: card_object = pool[0]
		if not is_opponent:
			if i >= bu_picks.size(): break
			e = bu_picks[i]
		deck.erase(e)
		e.current_location = "attached"
		target.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "deck", {})
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		attached += 1
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(is_opponent)
	await main.show_message("BURSTING UP! ATTACHED " + str(attached) + " FIRE ENERGY!")
	if main._should_bail(): return

# DARKER RING (Umbreon ex ex10-112): on evolve, the opponent switches a Benched Pokémon with the
# Defending Pokémon (they choose).
func trigger_ex10_darker_ring(umbreon: card_object, is_opponent: bool) -> void:
	var def_bench = main.player_bench if is_opponent else main.opponent_bench
	if def_bench.is_empty(): return
	await main.attack_effects.apply_force_switch({"type":"force_switch","target":"defender","chooser":"attacker","flip":"none"}, is_opponent)
	if main._should_bail(): return
	await main.show_message("DARKER RING! A BENCHED POKÉMON WAS DRAGGED INTO THE ACTIVE SPOT!")
	if main._should_bail(): return

# ── ex10 damage-modifier hooks ────────────────────────────────────────────────────────────────

# True if a body on `p` is currently suppressed (Battle Frontier, Energy Root tool, or Overpowering Fang).
func ex10_body_suppressed(p: card_object) -> bool:
	if p == null: return false
	if battle_frontier_disables(p): return true
	for ac in p.attached_cards:
		if ac.uid.to_lower() == "ex10-83": return true
	if not main.is_ex_pokemon(p):
		var pa = main.player_active_pokemon
		var oa = main.opponent_active_pokemon
		if (pa != null and pa.has_ability("Overpowering Fang") and not r4_status_blocks_ability(pa)) or (oa != null and oa.has_ability("Overpowering Fang") and not r4_status_blocks_ability(oa)):
			return true
	return false

func _ex10_is_evolved(p: card_object) -> bool:
	if p == null: return false
	var st = p.metadata.get("subtypes", [])
	return "Stage 1" in st or "Stage 2" in st or not p.attached_pre_evolutions.is_empty()

# THICK FAT (Miltank ex10-42): damage from Fire and Water Pokémon is reduced by 30 (after W/R).
func _hook_ex10_thick_fat(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not defender.has_ability("Thick Fat") or is_power_blocked_by_status(defender) or ex10_body_suppressed(defender): return damage
	var at = attacker.get_effective_types()
	if "Fire" in at or "Water" in at:
		modifiers.append("THICK FAT -30")
		return max(0, damage - 30)
	return damage

# EXTRA-TIGHT (Shuckle ex10-47): prevent all damage from the opponent's Pokémon-ex.
func _hook_ex10_extra_tight(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not defender.has_ability("Extra-tight") or is_power_blocked_by_status(defender) or ex10_body_suppressed(defender): return damage
	if main.is_ex_pokemon(attacker):
		modifiers.append("EXTRA-TIGHT (no damage)")
		return 0
	return damage

# STAGES OF EVOLUTION — Electabuzz (ex10-22): while Evolved, damage from an opponent's Pokémon that has
# any Special Energy attached is reduced by 40 (after W/R).
func _hook_ex10_stages_electabuzz(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if defender.metadata.get("name","") != "Electabuzz" or not defender.has_ability("Stages of Evolution"): return damage
	if is_power_blocked_by_status(defender) or ex10_body_suppressed(defender): return damage
	if not _ex10_is_evolved(defender): return damage
	var has_special = attacker.attached_energies.any(func(e): return "Special" in e.metadata.get("subtypes", []))
	if has_special:
		modifiers.append("STAGES OF EVOLUTION -40")
		return max(0, damage - 40)
	return damage

# STAGES OF EVOLUTION — Hitmonlee (ex10-25): while Evolved, its attacks do 20 more damage (before W/R).
func _hook_ex10_stages_hitmonlee(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if attacker.metadata.get("name","") != "Hitmonlee" or not attacker.has_ability("Stages of Evolution"): return damage
	if is_power_blocked_by_status(attacker) or ex10_body_suppressed(attacker): return damage
	if not _ex10_is_evolved(attacker): return damage
	modifiers.append("STAGES OF EVOLUTION +20")
	return damage + 20

# DANGER PERCEPTION (Scizor ex ex10-108): while its remaining HP is 60 or less, +40 damage (before W/R).
func _hook_ex10_danger_perception(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if not attacker.has_ability("Danger Perception") or is_power_blocked_by_status(attacker) or ex10_body_suppressed(attacker): return damage
	if attacker.current_hp <= 60:
		modifiers.append("DANGER PERCEPTION +40")
		return damage + 40
	return damage

# SOLID RAGE (Pokémon Tool ex10-92): if the holder's side has more Prize cards left than the opponent,
# +20 damage to the Active (before W/R).
func _hook_ex10_solid_rage(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	var has_tool = false
	for ac in attacker.attached_cards:
		if ac.uid.to_lower() == "ex10-92": has_tool = true
	if not has_tool: return damage
	var atk_is_opp = attacker.is_owner_opp(main)
	var my_prizes = (main.opponent_prize_cards if atk_is_opp else main.player_prize_cards).size()
	var their_prizes = (main.player_prize_cards if atk_is_opp else main.opponent_prize_cards).size()
	if my_prizes > their_prizes:
		modifiers.append("SOLID RAGE +20")
		return damage + 20
	return damage

# ── ex10 on-damage checks ───────────────────────────────────────────────────────────────────

# STAGES OF EVOLUTION — Hitmontop (ex10-26): while Evolved, Active, and damaged by an opponent's attack
# (even if KO'd), put 2 damage counters on the Attacking Pokémon.
func check_ex10_stages_hitmontop(damaged: card_object, attacker: card_object, is_damaged_opp: bool) -> void:
	if damaged == null or attacker == null: return
	if damaged.metadata.get("name","") != "Hitmontop" or not damaged.has_ability("Stages of Evolution"): return
	if is_power_blocked_by_status(damaged) or ex10_body_suppressed(damaged): return
	if not _ex10_is_evolved(damaged): return
	var active = main.opponent_active_pokemon if is_damaged_opp else main.player_active_pokemon
	if damaged != active: return
	attacker.current_hp = max(0, attacker.current_hp - 20)
	main.display_hp_circles_above_align(attacker, not is_damaged_opp)
	await main.show_message("STAGES OF EVOLUTION! 2 DAMAGE COUNTERS ON " + attacker.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# SILVER SPARKLE (Lugia ex ex10-105): if Active and damaged by an opponent's attack (even if KO'd), flip
# a coin; if heads, return an Energy from the Attacking Pokémon to the opponent's hand.
func check_ex10_silver_sparkle(damaged: card_object, attacker: card_object, is_damaged_opp: bool) -> void:
	if damaged == null or attacker == null: return
	if not damaged.has_ability("Silver Sparkle") or is_power_blocked_by_status(damaged) or ex10_body_suppressed(damaged): return
	var active = main.opponent_active_pokemon if is_damaged_opp else main.player_active_pokemon
	if damaged != active: return
	if attacker.attached_energies.is_empty(): return
	var coin = await main.flip_coin(false, is_damaged_opp)
	if main._should_bail(): return
	if not coin: return
	var e = await main.attack_effects.r3_pick_defender_energy(attacker, is_damaged_opp, "SILVER SPARKLE: RETURN AN ENERGY")
	if main._should_bail(): return
	if e == null: return
	var _fr1: Dictionary = main.card_ops.capture_rect(e, "attached", not is_damaged_opp)
	attacker.attached_energies.erase(e)
	var attacker_is_opp = not is_damaged_opp
	var hand = main.opponent_hand if attacker_is_opp else main.player_hand
	e.current_location = "hand"
	hand.append(e)
	await main.card_ops.fly_card(e, "attached", "hand", attacker_is_opp, -1, _fr1)
	main.display_active_pokemon_energies(attacker_is_opp)
	main.refresh_hand_display(attacker_is_opp)
	await main.show_message("SILVER SPARKLE! AN ENERGY WAS RETURNED TO THE OPPONENT'S HAND!")
	if main._should_bail(): return

# ── ex10 pre-KO checks ──────────────────────────────────────────────────────────────────────

# SPIRAL SWIRL (Poliwrath ex10-11): if Active and Knocked Out by an opponent's attack, the Attacking
# Pokémon is now Confused.
func check_ex10_spiral_swirl(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	if pokemon == null or attacker == null: return
	if not pokemon.has_ability("Spiral Swirl") or is_power_blocked_by_status(pokemon) or ex10_body_suppressed(pokemon): return
	var active = main.opponent_active_pokemon if is_pokemon_opp else main.player_active_pokemon
	if pokemon != active: return
	if attacker.is_owner_opp(main) == is_pokemon_opp: return   # only when the KO came from the opponent
	main.card_ops.apply_status(attacker, "Confused", not is_pokemon_opp)
	await main.show_message("SPIRAL SWIRL! " + attacker.metadata.get("name","").to_upper() + " IS NOW CONFUSED!")
	if main._should_bail(): return

# GOLDEN WING (Ho-Oh ex ex10-104): if Ho-Oh ex would be Knocked Out by an opponent's attack, you may move up to 2 Energy
# attached to it to your Pokémon.
func legendary_body_shields(p: card_object) -> bool:
	if p == null or not p.has_ability("Legendary Body"): return false
	if p.gaze_suppressed or is_power_blocked(p, true): return false
	var is_opp = p.is_owner_opp(main)
	return p == (main.opponent_active_pokemon if is_opp else main.player_active_pokemon)

func apply_legendary_body_discards() -> void:
	for side in [false, true]:
		var act = main.opponent_active_pokemon if side else main.player_active_pokemon
		if not legendary_body_shields(act) or act.attached_cards.is_empty(): continue
		var trainers: Array = act.attached_cards.filter(func(c): return c.metadata.get("supertype","") == "Trainer")
		if trainers.is_empty(): continue
		var lb_jobs: Array = main.card_ops.lift_cards(trainers, "attached", side)
		for c in trainers:
			act.attached_cards.erase(c)
			c.current_location = "discard"
			(main.opponent_discard_pile if side else main.player_discard_pile).append(c)
		await main.card_ops.fly_lifted(lb_jobs, "discard", side)
		if main._should_bail(): return
		main.trainer_effects.display_attached_trainer_cards(side)
		main.update_discard_pile_display(side)
		await main.show_message("LEGENDARY BODY! TRAINER CARDS ATTACHED TO " + act.metadata.get("name","").to_upper() + " WERE DISCARDED!")
		if main._should_bail(): return

# (The ex-era printings have no such text.)
const OLD_DARKNESS_ENERGY_UIDS := ["neo1-104", "ecard1-158", "ecard2-142"]
func apply_old_darkness_energy_counters() -> void:
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.current_hp <= 0: continue
			if "Darkness" in p.get_effective_types() or "Dark" in p.metadata.get("name", ""): continue
			var n := 0
			for e in p.attached_energies:
				if e.uid.to_lower() in OLD_DARKNESS_ENERGY_UIDS:
					n += 1
			if n <= 0: continue
			p.current_hp = max(0, p.current_hp - 10 * n)
			main.display_hp_circles_above_align(p, side)
			await main.show_message("DARKNESS ENERGY! " + str(n) + " DAMAGE COUNTER(S) ON " + p.metadata.get("name", "").to_upper() + "!")
			if main._should_bail(): return
	await main.check_all_knockouts()

# During the opponent's turn, if your ACTIVE Pokémon would be Knocked Out by the opponent's attack, you MAY take 1
# basic Energy card attached to it and attach it to the Pokémon EXP.ALL is attached to; if you do, discard EXP.ALL.
func check_exp_all(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	if pokemon == null or attacker == null: return
	if attacker.is_owner_opp(main) == is_pokemon_opp: return
	if pokemon != (main.opponent_active_pokemon if is_pokemon_opp else main.player_active_pokemon): return
	var holder: card_object = null
	var tool: card_object = null
	for p in main.card_ops.get_all_pokemon_in_play(is_pokemon_opp):
		if p == pokemon: continue
		for ac in p.attached_cards:
			if ac.uid.to_lower() in ["neo4-93", "ex6-91"]:
				holder = p
				tool = ac
				break
		if holder != null: break
	if holder == null: return
	var basics = pokemon.attached_energies.filter(func(e): return "Basic" in e.metadata.get("subtypes", []) and e.metadata.get("supertype","") == "Energy")
	if basics.is_empty(): return
	var e: card_object = null
	if is_pokemon_opp:
		e = main.cpu_ai.cpu_pick_best_keep(basics)
		if e == null: e = basics[0]
	else:
		e = await main.card_ops.prompt_select_card(basics, "EXP.ALL", "You may move 1 basic Energy from " + pokemon.metadata.get("name","") + " to " + holder.metadata.get("name","") + " (cancel = keep EXP.ALL)", "MOVE", true)
		if main._should_bail(): return
		if e == null: return
	var xa_r: Dictionary = main.card_ops.capture_rect(tool, "attached", is_pokemon_opp)
	pokemon.attached_energies.erase(e)
	e.current_location = "bench"
	holder.attached_energies.append(e)
	main.play_energy_attach_sfx()
	holder.attached_cards.erase(tool)
	tool.current_location = "discard"
	(main.opponent_discard_pile if is_pokemon_opp else main.player_discard_pile).append(tool)
	main.card_ops.fly_card(tool, "attached", "discard", is_pokemon_opp, -1, xa_r)
	main.trainer_effects.display_attached_trainer_cards(is_pokemon_opp)
	main.display_pokemon(is_pokemon_opp)
	main.display_active_pokemon_energies(is_pokemon_opp)
	main.update_discard_pile_display(is_pokemon_opp)
	await main.show_message("EXP.ALL! MOVED " + e.metadata.get("name","").to_upper() + " TO " + holder.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

func check_ex10_golden_wing(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	if pokemon == null or attacker == null: return
	if not pokemon.has_ability("Golden Wing") or is_power_blocked_by_status(pokemon) or ex10_body_suppressed(pokemon): return
	if attacker.is_owner_opp(main) == is_pokemon_opp: return
	if pokemon.attached_energies.is_empty(): return
	var others = main.card_ops.get_all_pokemon_in_play(is_pokemon_opp).filter(func(p): return p != pokemon)
	if others.is_empty(): return
	var moved = 0
	# MULTI-SELECT: up to 2 Energy picked on one screen, then a destination for each
	var gw_picks: Array = []
	if not is_pokemon_opp:
		gw_picks = await main.card_ops.prompt_select_cards(pokemon.attached_energies.duplicate(), 0, 2, "GOLDEN WING", "Choose up to 2 Energy to move off Ho-Oh ex", "MOVE")
		if main._should_bail(): return
	while moved < 2 and not pokemon.attached_energies.is_empty():
		var target: card_object = null
		var e: card_object = null
		if is_pokemon_opp:
			var gw_best := -INF
			for ce in pokemon.attached_energies:
				for t in others:
					var s: float = main.cpu_ai.cpu_rank_benefit_recipient(t, "energy", ce)
					if s > gw_best:
						gw_best = s
						e = ce
						target = t
			if e == null: break
		else:
			if moved >= gw_picks.size(): break
			e = gw_picks[moved]
			target = others[0] if others.size() == 1 else await main.card_ops.choose_card(others, false, "GOLDEN WING", "Move " + e.metadata.get("name","").to_upper() + " to which Pokémon?", "MOVE", false)
			if main._should_bail(): return
			if target == null: break
		var _emr_16374: Dictionary = main.card_ops.capture_rect(e, "attached", false)
		pokemon.attached_energies.erase(e)
		target.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "attached", _emr_16374)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		moved += 1
	if moved > 0:
		main.display_active_pokemon_energies(is_pokemon_opp)
		main.display_pokemon(is_pokemon_opp)
		await main.show_message("GOLDEN WING! MOVED " + str(moved) + " ENERGY OFF HO-OH EX!")
		if main._should_bail(): return

# CURSE POWDER (Pokémon Tool ex10-80): if the holder is Active and Knocked Out by an opponent's attack,
# put 3 damage counters on the Attacking Pokémon.
func check_ex10_curse_powder(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	if pokemon == null or attacker == null: return
	var has_tool = false
	for ac in pokemon.attached_cards:
		if ac.uid.to_lower() == "ex10-80": has_tool = true
	if not has_tool: return
	# Only works on an Evolved Pokémon that isn't a Pokémon-ex (printed rule: otherwise the Tool is discarded).
	var subs: Array = pokemon.metadata.get("subtypes", [])
	if "Basic" in subs or "EX" in subs or "ex" in subs: return
	var active = main.opponent_active_pokemon if is_pokemon_opp else main.player_active_pokemon
	if pokemon != active: return
	if attacker.is_owner_opp(main) == is_pokemon_opp: return
	attacker.current_hp = max(0, attacker.current_hp - 30)
	main.display_hp_circles_above_align(attacker, not is_pokemon_opp)
	await main.show_message("CURSE POWDER! 3 DAMAGE COUNTERS ON " + attacker.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# INTIMIDATING RING (Ursaring ex10-18): while Ursaring is a side's Active, the OPPOSING side's Basic
# Pokémon can't attack.
func check_ex10_intimidating_ring_blocks_attack(card: card_object) -> bool:
	if card == null: return false
	if "Basic" not in card.metadata.get("subtypes", []): return false
	var card_is_opp = card.is_owner_opp(main)
	var opp_active = main.player_active_pokemon if card_is_opp else main.opponent_active_pokemon
	if opp_active != null and opp_active.has_ability("Intimidating Ring") and not is_power_blocked_by_status(opp_active) and not ex10_body_suppressed(opp_active):
		return true
	return false

# LONESOME (Houndoom ex10-7): while its side has fewer Pokémon in play than the opponent, the opponent
# can't play Trainer cards (except Supporters).
func is_ex10_lonesome_active(playing_is_opp: bool) -> bool:
	# The player affected is `playing_is_opp`; the Houndoom belongs to the OTHER side.
	var houndoom_is_opp = not playing_is_opp
	for p in main.card_ops.get_all_pokemon_in_play(houndoom_is_opp):
		if p.has_ability("Lonesome") and not is_power_blocked_by_status(p) and not ex10_body_suppressed(p):
			var mine = main.card_ops.get_all_pokemon_in_play(houndoom_is_opp).size()
			var theirs = main.card_ops.get_all_pokemon_in_play(playing_is_opp).size()
			if mine < theirs:
				return true
	return false

# ════════════════════════════════════════════════════════════════════════════════════════════════
# ex11 (EX Delta Species) — Poké-Powers & Poké-Bodies Registered LAST.
func _register_ex11_powers() -> void:
	# Baby Evolution (Azurill) reuses power_ex2_baby_evolution.
	_power_dispatch["Final Sting"]      = func(p): await power_ex11_final_sting(p)
	_power_dispatch["Delta Charge"]     = func(p): await power_ex11_delta_charge(p)
	_power_dispatch["Delta Heal"]       = func(p): await power_ex11_delta_heal(p)
	_power_dispatch["Energy Jump"]      = func(p): await power_ex11_energy_jump(p)
	_power_dispatch["Delta Control"]    = func(p): await power_ex11_delta_control(p)
	_power_dispatch["Metal Navigation"] = func(p): await power_ex11_metal_navigation(p)
	_power_dispatch["Crush Draw"]       = func(p): await power_ex11_crush_draw(p)
	_power_dispatch["Duplicate"]        = func(p): await power_ex11_duplicate(p)
	_power_dispatch["Prize Shift"]      = func(p): await power_ex11_prize_shift(p)

# Shared: is this active power currently usable (not blocked by any Special Condition, not yet used)?
func _ex11_power_ready(pokemon: card_object, power_name: String) -> bool:
	if is_power_blocked_by_status(pokemon):
		await main.show_message(power_name.to_upper() + " IS BLOCKED!")
		return false
	if pokemon.special_condition != "" or pokemon.is_poisoned or pokemon.is_burned:
		await main.show_message(power_name.to_upper() + " CAN'T BE USED — " + pokemon.metadata.get("name","").to_upper() + " HAS A SPECIAL CONDITION!")
		return false
	if pokemon.power_used_this_turn:
		await main.show_message(power_name.to_upper() + " ALREADY USED THIS TURN!")
		return false
	return true

# FINAL STING (Beedrill δ ex11-1): KO Beedrill; the Defending Pokemon is Paralyzed + Poisoned and takes 2
# damage counters instead of 1 between turns.
func power_ex11_final_sting(beedrill: card_object) -> void:
	var is_opp = beedrill.is_owner_opp(main)
	if not await _ex11_power_ready(beedrill, "Final Sting"):
		if main._should_bail(): return
		return
	var target = main.player_active_pokemon if is_opp else main.opponent_active_pokemon
	if target == null:
		await main.show_message("NO DEFENDING POKEMON!")
		if main._should_bail(): return
		return
	if not is_opp:
		var yes = await main.trainer_effects.gym1_prompt_yes_no(beedrill, "FINAL STING", "Knock Out Beedrill to Paralyze + Poison the Defending Pokemon?", "YES", "NO")
		if main._should_bail(): return
		if not yes: return
	beedrill.power_used_this_turn = true
	main.card_ops.apply_status(target, "Paralyzed", not is_opp)
	main.card_ops.apply_status(target, "Toxic", not is_opp)
	main.update_status_icons(target, not is_opp)
	await main.show_message("FINAL STING! THE DEFENDING POKEMON IS PARALYZED AND POISONED!")
	if main._should_bail(): return
	beedrill.current_hp = 0
	main.display_hp_circles_above_align(beedrill, is_opp)
	await main.show_message("BEEDRILL KNOCKED ITSELF OUT!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# DELTA CHARGE (Dragonite δ ex11-3): attach a Lightning Energy from your discard pile to a Benched Pokemon.
func power_ex11_delta_charge(dragonite: card_object) -> void:
	var is_opp = dragonite.is_owner_opp(main)
	if not await _ex11_power_ready(dragonite, "Delta Charge"):
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var pool = discard.filter(func(c): return main.is_typed_energy_card(c, "Lightning"))
	if pool.is_empty():
		await main.show_message("NO LIGHTNING ENERGY IN YOUR DISCARD PILE!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opp else main.player_bench
	if bench.is_empty():
		await main.show_message("NO BENCHED POKEMON TO ATTACH TO!")
		if main._should_bail(): return
		return
	var energy: card_object = main.cpu_ai.cpu_pick_best_keep(pool) if is_opp else await main.card_ops.choose_card(pool, false, "DELTA CHARGE", "Choose a Lightning Energy", "SELECT", false, Callable(), true)
	if main._should_bail(): return
	if energy == null: energy = pool[0]
	var target: card_object = null
	if is_opp:
		target = main.cpu_ai.cpu_pick_benefit_recipient(bench, "energy", energy)
		if target == null: target = bench[0]
	else:
		target = await main.card_ops.choose_card(bench, false, "DELTA CHARGE", "Attach to which Benched Pokemon?", "ATTACH", false)
		if main._should_bail(): return
		if target == null: return
	dragonite.power_used_this_turn = true
	discard.erase(energy)
	energy.current_location = "bench"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "discard", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.update_discard_pile_display(is_opp)
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	await main.show_message("DELTA CHARGE! ATTACHED A LIGHTNING ENERGY FROM THE DISCARD PILE!")
	if main._should_bail(): return

# DELTA HEAL (Espeon δ ex11-4): remove 1 damage counter from each of your Pokemon that has δ on its card.
func power_ex11_delta_heal(espeon: card_object) -> void:
	var is_opp = espeon.is_owner_opp(main)
	if not await _ex11_power_ready(espeon, "Delta Heal"):
		if main._should_bail(): return
		return
	espeon.power_used_this_turn = true
	var healed = false
	for p in main.card_ops.get_all_pokemon_in_play(is_opp):
		if p.current_hp <= 0: continue
		if p.is_delta() and p.current_hp < p.get_max_hp():
			await main.card_ops.heal_pokemon(p, 10, is_opp)
			if main._should_bail(): return
			healed = true
	await main.show_message("DELTA HEAL! REMOVED 1 DAMAGE COUNTER FROM EACH OF YOUR δ POKEMON!" if healed else "NO δ POKEMON TO HEAL!")
	if main._should_bail(): return

# ENERGY JUMP (Gardevoir δ ex11-6): move an Energy card attached to 1 of your Pokemon to another.
func power_ex11_energy_jump(gardevoir: card_object) -> void:
	var is_opp = gardevoir.is_owner_opp(main)
	if not await _ex11_power_ready(gardevoir, "Energy Jump"):
		if main._should_bail(): return
		return
	if is_opp:
		var ej = r4_cpu_plan_energy_moves(main.card_ops.get_all_pokemon_in_play(true), func(p): return p.attached_energies, 1)
		if ej.is_empty(): return
		gardevoir.power_used_this_turn = true
		ej[0]["to"].attached_energies.erase(ej[0]["e"])
		ej[0]["from"].attached_energies.append(ej[0]["e"])
		var ej_r: Dictionary = main.card_ops.capture_rect(ej[0]["e"], "attached", true)
		ej[0]["from"].attached_energies.erase(ej[0]["e"])
		ej[0]["to"].attached_energies.append(ej[0]["e"])
		await main.card_ops.fly_attach(ej[0]["e"], "attached", ej_r)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_pokemon(true)
		main.display_active_pokemon_energies(true)
		await main.show_message("ENERGY JUMP! MOVED AN ENERGY TO " + ej[0]["to"].metadata.get("name","").to_upper() + "!")
		return
	var mine = main.card_ops.get_all_pokemon_in_play(is_opp)
	var sources = mine.filter(func(p): return not p.attached_energies.is_empty())
	if sources.is_empty():
		await main.show_message("NO ENERGY TO MOVE!")
		if main._should_bail(): return
		return
	var src = await main.card_ops.choose_card(sources, false, "ENERGY JUMP", "Move an Energy FROM which Pokemon?", "SELECT", true)
	if main._should_bail(): return
	if src == null: return
	var energy = await main.card_ops.choose_card(src.attached_energies, false, "ENERGY JUMP", "Move which Energy?", "SELECT", true)
	if main._should_bail(): return
	if energy == null: return
	var dests = mine.filter(func(p): return p != src)
	if dests.is_empty():
		await main.show_message("NO OTHER POKEMON TO MOVE ENERGY TO!")
		if main._should_bail(): return
		return
	var dst = await main.card_ops.choose_card(dests, false, "ENERGY JUMP", "Move the Energy TO which Pokemon?", "ATTACH", true)
	if main._should_bail(): return
	if dst == null: return
	gardevoir.power_used_this_turn = true
	var _emr_16584: Dictionary = main.card_ops.capture_rect(energy, "attached", false)
	src.attached_energies.erase(energy)
	energy.current_location = "active" if dst == main.player_active_pokemon else "bench"
	dst.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "attached", _emr_16584)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	await main.show_message("ENERGY JUMP! MOVED AN ENERGY BETWEEN YOUR POKEMON!")
	if main._should_bail(): return

# DELTA CONTROL (Metagross δ ex11-11): look at the top 4 cards, choose 1 into your hand, put the other
# 3 on the bottom of your deck.
func power_ex11_delta_control(metagross: card_object) -> void:
	var is_opp = metagross.is_owner_opp(main)
	if not await _ex11_power_ready(metagross, "Delta Control"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	if deck.is_empty():
		await main.show_message("YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	var top = main.card_ops.peek_top_n(is_opp, 4)
	metagross.power_used_this_turn = true
	var chosen: card_object = null
	if is_opp:
		chosen = main.cpu_ai.cpu_pick_best_keep(top)
		if chosen == null: chosen = top[0]
	else:
		chosen = await main.card_ops.choose_card(top, false, "DELTA CONTROL", "Choose a card to put into your hand", "SELECT", false)
		if main._should_bail(): return
		if chosen == null: chosen = top[0]
	for c in top:
		deck.erase(c)
	chosen.current_location = "hand"
	var hand = main.opponent_hand if is_opp else main.player_hand
	hand.append(chosen)
	await main.card_ops.fly_card(chosen, "deck", "hand", is_opp)
	var metagross_text: String = main.card_ops.ability_text(metagross)
	await main.card_ops.reveal_searched_cards([chosen], is_opp, metagross_text)
	if main._should_bail(): return
	var dc_rest: Array = top.filter(func(c): return c != chosen)
	if not is_opp and dc_rest.size() > 1:
		dc_rest = await main.card_ops.prompt_reorder_cards(dc_rest, "DELTA CONTROL: BOTTOM OF YOUR DECK", "Click the cards in order (the LAST one clicked goes on the very bottom)")
		if main._should_bail(): return
	for c in dc_rest:
		c.current_location = "deck"
		deck.append(c)
	main.update_deck_icon(is_opp)
	main.refresh_hand_display(is_opp)
	await main.show_message("DELTA CONTROL! PUT A CARD INTO YOUR HAND!")
	if main._should_bail(): return

# METAL NAVIGATION (Starmie δ ex11-15): search your deck for a Metal Energy and attach it to Starmie.
func power_ex11_metal_navigation(starmie: card_object) -> void:
	var is_opp = starmie.is_owner_opp(main)
	if not await _ex11_power_ready(starmie, "Metal Navigation"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var pool = deck.filter(func(c): return main.is_typed_energy_card(c, "Metal"))
	if pool.is_empty():
		await main.show_message("NO METAL ENERGY IN YOUR DECK!")
		deck.shuffle(); main.update_deck_icon(is_opp)
		if main._should_bail(): return
		return
	var energy: card_object = main.cpu_ai.cpu_pick_best_keep(pool) if is_opp else await main.card_ops.choose_card(pool, false, "METAL NAVIGATION", "Choose a Metal Energy", "SELECT", false, Callable(), true)
	if main._should_bail(): return
	if energy == null: energy = pool[0]
	starmie.power_used_this_turn = true
	deck.erase(energy)
	energy.current_location = "active" if starmie == main.player_active_pokemon or starmie == main.opponent_active_pokemon else "bench"
	starmie.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	deck.shuffle()
	main.update_deck_icon(is_opp)
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	await main.show_message("METAL NAVIGATION! ATTACHED A METAL ENERGY TO STARMIE!")
	if main._should_bail(): return

# CRUSH DRAW (Tyranitar δ ex11-16): reveal the top card of your deck.
func power_ex11_crush_draw(tyranitar: card_object) -> void:
	var is_opp = tyranitar.is_owner_opp(main)
	if not await _ex11_power_ready(tyranitar, "Crush Draw"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	if deck.is_empty():
		await main.show_message("YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	tyranitar.power_used_this_turn = true
	var top = deck[0]
	await main.show_message("CRUSH DRAW! REVEALED " + top.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	var is_basic_energy = top.metadata.get("supertype","") == "Energy" and "Basic" in top.metadata.get("subtypes", [])
	if not is_basic_energy:
		await main.show_message("NOT A BASIC ENERGY — PUT BACK ON TOP.")
		if main._should_bail(): return
		return
	var mine = main.card_ops.get_all_pokemon_in_play(is_opp)
	var target: card_object = null
	if is_opp:
		target = main.cpu_ai.cpu_pick_benefit_recipient(mine, "energy", top)
		if target == null: target = mine[0] if not mine.is_empty() else null
	else:
		target = await main.card_ops.choose_card(mine, false, "CRUSH DRAW", "Attach the Energy to which Pokemon?", "ATTACH", false)
		if main._should_bail(): return
		if target == null: target = mine[0] if not mine.is_empty() else null
	if target == null: return
	deck.erase(top)
	top.current_location = "active" if target == main.player_active_pokemon or target == main.opponent_active_pokemon else "bench"
	target.attached_energies.append(top)
	await main.card_ops.fly_attach(top, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.update_deck_icon(is_opp)
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	await main.show_message("CRUSH DRAW! ATTACHED " + top.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# DUPLICATE (Ditto ex11-35 etc.): search your deck for another Ditto and switch it with this Ditto
# (carrying over all state); put this Ditto on top of your deck and shuffle.
func power_ex11_duplicate(ditto: card_object) -> void:
	var is_opp = ditto.is_owner_opp(main)
	if not await _ex11_power_ready(ditto, "Duplicate"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var pool = deck.filter(func(c): return c.metadata.get("name","") == "Ditto")
	if pool.is_empty():
		await main.show_message("NO OTHER DITTO IN YOUR DECK!")
		if main._should_bail(): return
		return
	var chosen: card_object = _r4_cpu_best_form(ditto, pool) if is_opp else await main.card_ops.choose_card(pool, false, "DUPLICATE", "Choose a Ditto to switch in", "SELECT", true)
	if main._should_bail(): return
	if chosen == null: return
	ditto.power_used_this_turn = true
	# Carry runtime state to the incoming Ditto.
	chosen.attached_energies = ditto.attached_energies.duplicate()
	chosen.attached_pre_evolutions = ditto.attached_pre_evolutions.duplicate()
	chosen.attached_cards = ditto.attached_cards.duplicate()
	var new_max = chosen.get_max_hp()
	var dmg_taken = ditto.get_max_hp() - ditto.current_hp
	chosen.current_hp = max(0, new_max - dmg_taken)
	chosen.special_condition = ditto.special_condition
	chosen.is_poisoned = ditto.is_poisoned
	chosen.poison_damage = ditto.poison_damage
	chosen.is_burned = ditto.is_burned
	chosen.placed_on_field_this_turn = ditto.placed_on_field_this_turn
	var active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	var bench = main.opponent_bench if is_opp else main.player_bench
	deck.erase(chosen)
	if ditto == active:
		if is_opp: main.opponent_active_pokemon = chosen
		else: main.player_active_pokemon = chosen
		chosen.current_location = "active"
	else:
		var idx = bench.find(ditto)
		if idx != -1:
			bench[idx] = chosen
			chosen.current_location = "bench"
	# Old Ditto goes on top of the deck, then the deck is shuffled.
	ditto.attached_energies.clear()
	ditto.attached_pre_evolutions.clear()
	ditto.attached_cards.clear()
	ditto.current_hp = ditto.get_max_hp()
	ditto.special_condition = ""
	ditto.is_poisoned = false
	ditto.is_burned = false
	ditto.current_location = "deck"
	deck.push_front(ditto)
	main.card_ops.fly_card(ditto, "play", "deck", is_opp)
	deck.shuffle()
	main.update_deck_icon(is_opp)
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	await main.show_message("DUPLICATE! SWITCHED DITTO WITH ANOTHER FROM THE DECK!")
	if main._should_bail(): return
	if chosen.current_hp <= 0:
		await main.check_all_knockouts()

# PRIZE SHIFT (Slowking ex11-28): put a card from your hand as a face-up Prize card; then take 1 of your
# face-down Prize cards into your hand.
func power_ex11_prize_shift(slowking: card_object) -> void:
	var is_opp = slowking.is_owner_opp(main)
	if not await _ex11_power_ready(slowking, "Prize Shift"):
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opp else main.player_hand
	var prizes = main.opponent_prize_cards if is_opp else main.player_prize_cards
	if hand.is_empty() or prizes.is_empty() or prizes.all(func(c): return c.prize_face_up):
		if not is_opp:
			await main.show_message("CAN'T USE PRIZE SHIFT RIGHT NOW!")
			if main._should_bail(): return
		return
	var give: card_object = null
	if is_opp:
		give = main.trainer_effects.cpu_get_discard_priority(hand, 1)[0]
		await announce_cpu_power(slowking, "Prize Shift")
		if main._should_bail(): return
	else:
		give = await main.card_ops.choose_card(hand, false, "PRIZE SHIFT", "Choose a card from your hand to place as a Prize", "SELECT", true)
		if main._should_bail(): return
	if give == null: return
	slowking.power_used_this_turn = true
	var _fr1: Dictionary = main.card_ops.capture_rect(give, "hand", is_opp)
	hand.erase(give)
	give.current_location = "prize"
	var ps_idx: int = await _choose_face_down_prize(prizes, is_opp, "PRIZE SHIFT: TAKE WHICH FACE-DOWN PRIZE?")
	if main._should_bail(): return
	if ps_idx < 0:
		hand.append(give); give.current_location = "hand"
		main.refresh_hand_display(is_opp)
		await main.show_message("ALL OF YOUR PRIZE CARDS ARE FACE UP!")
		return
	give.prize_face_up = true
	var taken = prizes[ps_idx]
	taken.prize_face_up = false
	prizes.erase(taken)
	taken.current_location = "hand"
	hand.append(taken)
	await main.card_ops.fly_card(taken, "prize", "hand", is_opp, -1, {})
	prizes.append(give)
	await main.card_ops.fly_card(give, "hand", "prize", is_opp, -1, _fr1)
	main.refresh_hand_display(is_opp)
	main.display_prize_cards(is_opp)
	await main.show_message("PRIZE SHIFT! SWAPPED A HAND CARD FOR A PRIZE CARD!")
	if main._should_bail(): return

# ── EX11 on-play / on-evolve triggers ──────────────────────────────────────────

# DELTA SWITCH (Mewtwo δ ex11-12): on benching from hand, move any number of basic Energy among your
# other Pokemon (excluding Mewtwo).
func trigger_ex11_delta_switch(mewtwo: card_object, is_opponent: bool) -> void:
	if mewtwo == null or not mewtwo.has_ability("Delta Switch"): return
	if is_opponent:
		# Rebalance basic Energy among its other Pokemon with the shared planner.
		var ds_others = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p != mewtwo)
		var ds = r4_cpu_plan_energy_moves(ds_others, func(p): return p.attached_energies.filter(func(e): return "Basic" in e.metadata.get("subtypes", [])), -1, false, ds_others)
		if not ds.is_empty():
			main.play_energy_attach_sfx()
			main.display_pokemon(true)
			main.display_active_pokemon_energies(true)
			await main.show_message("DELTA SWITCH! MOVED " + str(ds.size()) + " BASIC ENERGY!")
		return
	while true:
		var others = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return p != mewtwo)
		var sources = others.filter(func(p): return _ex11_has_basic_energy(p))
		if sources.size() == 0 or others.size() < 2:
			return
		var yes = await main.trainer_effects.gym1_prompt_yes_no(mewtwo, "DELTA SWITCH", "Move a basic Energy between your other Pokemon?", "YES", "NO")
		if main._should_bail(): return
		if not yes: return
		var src = await main.card_ops.choose_card(sources, false, "DELTA SWITCH", "Move a basic Energy FROM which Pokemon?", "SELECT", true)
		if main._should_bail(): return
		if src == null: return
		var basics = src.attached_energies.filter(func(e): return "Basic" in e.metadata.get("subtypes", []))
		if basics.is_empty(): continue
		var energy = await main.card_ops.choose_card(basics, false, "DELTA SWITCH", "Move which basic Energy?", "SELECT", true)
		if main._should_bail(): return
		if energy == null: continue
		var dests = others.filter(func(p): return p != src)
		if dests.is_empty(): return
		var dst = await main.card_ops.choose_card(dests, false, "DELTA SWITCH", "Move the Energy TO which Pokemon?", "ATTACH", true)
		if main._should_bail(): return
		if dst == null: continue
		var _emr_16859: Dictionary = main.card_ops.capture_rect(energy, "attached", false)
		src.attached_energies.erase(energy)
		energy.current_location = "active" if dst == main.player_active_pokemon else "bench"
		dst.attached_energies.append(energy)
		await main.card_ops.fly_attach(energy, "attached", _emr_16859)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		main.display_pokemon(is_opponent)
		main.display_active_pokemon_energies(is_opponent)

# EVOLUTIONARY FLAME (Flareon ex ex11-108): on evolve, the Defending Pokemon is Burned and Confused.
func trigger_ex11_evolutionary_flame(flareon: card_object, is_opponent: bool) -> void:
	if flareon == null or not flareon.has_ability("Evolutionary Flame"): return
	if is_power_blocked(flareon): return
	var target = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if target == null: return
	if not await _r4_power_may(flareon, is_opponent, "EVOLUTIONARY FLAME", "Use Evolutionary Flame? The Defending Pokémon is now Burned and Confused."): return
	main.card_ops.apply_status(target, "Burned", not is_opponent)
	main.card_ops.apply_status(target, "Confused", not is_opponent)
	main.update_status_icons(target, not is_opponent)
	await main.show_message("EVOLUTIONARY FLAME! THE DEFENDING POKEMON IS BURNED AND CONFUSED!")
	if main._should_bail(): return

# EVOLUTIONARY THUNDER (Jolteon ex ex11-109): on evolve, put 1 damage counter on each of the opponent's Pokemon.
func trigger_ex11_evolutionary_thunder(jolteon: card_object, is_opponent: bool) -> void:
	if jolteon == null or not jolteon.has_ability("Evolutionary Thunder"): return
	if is_power_blocked(jolteon): return
	if not await _r4_power_may(jolteon, is_opponent, "EVOLUTIONARY THUNDER", "Use Evolutionary Thunder? Put 1 damage counter on each of your opponent's Pokémon."): return
	var opp_side = not is_opponent
	var placed = false
	for p in main.card_ops.get_all_pokemon_in_play(opp_side):
		if p.current_hp <= 0: continue
		p.current_hp = max(0, p.current_hp - 10)
		main.display_hp_circles_above_align(p, opp_side)
		placed = true
	if placed:
		await main.show_message("EVOLUTIONARY THUNDER! A DAMAGE COUNTER ON EACH OPPONENT POKEMON!")
		if main._should_bail(): return
		await main.check_all_knockouts()
		if main._should_bail(): return

# EVOLUTIONARY SWIRL (Vaporeon ex ex11-110): on evolve, the opponent shuffles their hand into their deck
# and draws up to 4 cards.
func trigger_ex11_evolutionary_swirl(vaporeon: card_object, is_opponent: bool) -> void:
	if vaporeon == null or not vaporeon.has_ability("Evolutionary Swirl"): return
	if is_power_blocked(vaporeon): return
	var opp_is_opp = not is_opponent
	var opp_hand = main.opponent_hand if opp_is_opp else main.player_hand
	var opp_deck = main.opponent_deck if opp_is_opp else main.player_deck
	# The player is asked; the CPU uses it to strip a big hand (5+ cards).
	if is_opponent:
		if opp_hand.size() < EVOLUTIONARY_SWIRL_CPU_MIN_HAND: return
	else:
		var es_yes = await main.trainer_effects.gym1_prompt_yes_no(vaporeon, "EVOLUTIONARY SWIRL", "Make your opponent shuffle their hand into their deck and draw up to 4?", "YES", "NO")
		if main._should_bail(): return
		if not es_yes: return
	for c in opp_hand:
		c.current_location = "deck"
		opp_deck.append(c)
		await main.card_ops.fly_card(c, "hand", "deck", opp_is_opp, -1, {})
	opp_hand.clear()
	opp_deck.shuffle()
	# "your opponent draws UP TO 4" — the drawing side picks (CPU: 4 unless that would empty its deck).
	var draw = min(4, opp_deck.size())
	if opp_is_opp:
		draw = min(draw, max(0, opp_deck.size() - 1))
	else:
		draw = await main.attack_effects.r3_choose_count(false, "EVOLUTIONARY SWIRL: DRAW HOW MANY?", draw, draw)
		if main._should_bail(): return
	await main.card_ops.draw_n(opp_is_opp, draw)
	main.update_deck_icon(opp_is_opp)
	main.refresh_hand_display(opp_is_opp)
	await main.show_message("EVOLUTIONARY SWIRL! THE OPPONENT SHUFFLED THEIR HAND AWAY AND DREW " + str(draw) + " CARDS!")
	if main._should_bail(): return

const EVOLUTIONARY_SWIRL_CPU_MIN_HAND := 5

# ── EX11 passive bodies ─────────────────────────────────────────────────────────

# DELTA MOON (Umbreon δ ex11-17): when your opponent attaches a Special Energy from hand to 1 of their
# Pokemon, put 1 damage counter on that Pokemon.
func check_ex11_delta_moon(target_pokemon: card_object, attacher_is_opp: bool) -> void:
	if target_pokemon == null or target_pokemon.current_hp <= 0: return
	# Umbreon belongs to the OTHER side (the opponent of whoever attached).
	var umbreon_is_opp = not attacher_is_opp
	var has_moon = false
	for p in main.card_ops.get_all_pokemon_in_play(umbreon_is_opp):
		if p.has_ability("Delta Moon") and not is_power_blocked_by_status(p):
			has_moon = true; break
	if not has_moon: return
	target_pokemon.current_hp = max(0, target_pokemon.current_hp - 10)
	main.display_hp_circles_above_align(target_pokemon, attacher_is_opp)
	await main.show_message("DELTA MOON! A DAMAGE COUNTER WAS PLACED ON " + target_pokemon.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# SHINING HORN (Skarmory ex11-55): while Skarmory is its owner's ONLY Pokemon in play, the opponent's
# Basic Pokemon can't attack.
func check_ex11_shining_horn_blocks_attack(card: card_object) -> bool:
	if card == null: return false
	if "Basic" not in card.metadata.get("subtypes", []): return false
	var card_is_opp = card.is_owner_opp(main)
	var horn_side = not card_is_opp
	for p in main.card_ops.get_all_pokemon_in_play(horn_side):
		if p.has_ability("Shining Horn") and not is_power_blocked_by_status(p):
			if main.card_ops.get_all_pokemon_in_play(horn_side).size() == 1:
				return true
	return false

# DELTA AURA (Latias/Latios δ ex11-8/9): while its partner is in play, the paired attack costs
# Lightning + Metal + Colorless (2 fewer Colorless).
func ex11_delta_aura_adjust_attacks(card: card_object, attacks: Array) -> Array:
	if card == null or not card.has_ability("Delta Aura") or is_power_blocked_by_status(card):
		return attacks
	var side_opp = card.is_owner_opp(main)
	var name = card.metadata.get("name","")
	var partner = ""
	var target_attack = ""
	if "Latias" in name:
		partner = "Latios"; target_attack = "Extra Crush"
	elif "Latios" in name:
		partner = "Latias"; target_attack = "Psychic Force"
	else:
		return attacks
	var has_partner = false
	for p in main.card_ops.get_all_pokemon_in_play(side_opp):
		if partner in p.metadata.get("name",""):
			has_partner = true; break
	if not has_partner:
		return attacks
	var out: Array = []
	for a in attacks:
		if a.get("name","") == target_attack:
			var a2 = a.duplicate(true)
			a2["cost"] = ["Lightning", "Metal", "Colorless"]
			out.append(a2)
		else:
			out.append(a)
	return out

# BINDING AURA (Hypno ex11-23): while Hypno is the opposing Active, the opponent can't attach Energy
# from hand to an Asleep Pokemon.
func check_ex11_binding_aura_blocks_energy(target_pokemon: card_object) -> bool:
	if target_pokemon == null or target_pokemon.special_condition != "Asleep": return false
	var target_is_opp = target_pokemon.is_owner_opp(main)
	var opposing_active = main.player_active_pokemon if target_is_opp else main.opponent_active_pokemon
	if opposing_active != null and opposing_active.has_ability("Binding Aura") and not is_power_blocked_by_status(opposing_active):
		return true
	return false

# GL Energy + basic Lightning: damage from the opponent's Pokemon-ex is reduced by 10.
func _hook_ex11_holon_gl(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not main.is_ex_pokemon(attacker): return damage
	if main.special_energy_effects.ex11_holon_gl_reduce_ex(defender):
		modifiers.append("HOLON ENERGY GL (-10)")
		return max(0, damage - 10)
	return damage

# REVERSAL AURA (Hariyama ex11-44): while you have more Prize cards left than your opponent, Hariyama's
# attacks do +20 to the Active (before W/R) and damage from the Active to Hariyama is reduced by 20.
func _hook_ex11_reversal_aura(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0: return damage
	if _pre_wr_pass and attacker != null and attacker.has_ability("Reversal Aura") and not is_power_blocked_by_status(attacker) and _ex11_more_prizes(attacker):
		var opp_active = main.player_active_pokemon if attacker.is_owner_opp(main) else main.opponent_active_pokemon
		if defender == opp_active:
			modifiers.append("REVERSAL AURA (+20)")
			damage += 20
	if not _pre_wr_pass and defender != null and defender.has_ability("Reversal Aura") and not is_power_blocked_by_status(defender) and _ex11_more_prizes(defender):
		var atk_active = main.opponent_active_pokemon if defender.is_owner_opp(main) else main.player_active_pokemon
		if attacker == atk_active:
			modifiers.append("REVERSAL AURA (-20)")
			damage = max(0, damage - 20)
	return damage

# BEACON PROTECTION (Illumise ex11-45) / EXTRA PROTECTION (Volbeat ex11-56): with the partner in play,
# prevent all damage (and, at the engine's standard scope, effects) from the relevant attacker.
func _hook_ex11_protection(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if defender.has_ability("Beacon Protection") and not is_power_blocked_by_status(defender):
		if _ex11_partner_in_play(defender, "Volbeat") and "Dark" in attacker.metadata.get("name",""):
			modifiers.append("BEACON PROTECTION (NO DAMAGE)")
			return 0
	if defender.has_ability("Extra Protection") and not is_power_blocked_by_status(defender):
		if _ex11_partner_in_play(defender, "Illumise") and main.is_ex_pokemon(attacker):
			modifiers.append("EXTRA PROTECTION (NO DAMAGE)")
			return 0
	return damage

# ── EX11 helpers ─────────────────────────────────────────────────────────────────

func _ex11_has_poke_body(pokemon: card_object) -> bool:
	if pokemon == null: return false
	for ab in pokemon.metadata.get("abilities", []):
		if ab.get("type","") == "Poké-Body":
			return true
	return false

func _ex11_has_basic_energy(pokemon: card_object) -> bool:
	if pokemon == null: return false
	for e in pokemon.attached_energies:
		if "Basic" in e.metadata.get("subtypes", []):
			return true
	return false

# Does this Pokemon's side have MORE Prize cards remaining than the opponent?
func _ex11_more_prizes(pokemon: card_object) -> bool:
	if pokemon == null: return false
	var side_opp = pokemon.is_owner_opp(main)
	var mine = main.opponent_prize_cards.size() if side_opp else main.player_prize_cards.size()
	var theirs = main.player_prize_cards.size() if side_opp else main.opponent_prize_cards.size()
	return mine > theirs

# Is a Pokemon whose name contains `partner_name` in play on the same side as `pokemon`?
func _ex11_partner_in_play(pokemon: card_object, partner_name: String) -> bool:
	if pokemon == null: return false
	var side_opp = pokemon.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(side_opp):
		if partner_name in p.metadata.get("name",""):
			return true
	return false

# ── EX11 CPU power usage ──────────────────────────────────────────────────────────
func cpu_phase_ex11_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active:
		return
	# Beneficial, low-risk powers the CPU will use each turn when available.
	var metal_nav = _find_cpu_pokemon_with_power("Metal Navigation")
	if metal_nav != null and not _cpu_power_locked(metal_nav) and not metal_nav.power_used_this_turn:
		await announce_cpu_power(metal_nav, "Metal Navigation")
		if main._should_bail(): return
		await power_ex11_metal_navigation(metal_nav)
		if main._should_bail(): return
	var delta_ctrl = _find_cpu_pokemon_with_power("Delta Control")
	if delta_ctrl != null and not _cpu_power_locked(delta_ctrl) and not delta_ctrl.power_used_this_turn:
		await announce_cpu_power(delta_ctrl, "Delta Control")
		if main._should_bail(): return
		await power_ex11_delta_control(delta_ctrl)
		if main._should_bail(): return
	var crush_draw = _find_cpu_pokemon_with_power("Crush Draw")
	if crush_draw != null and not _cpu_power_locked(crush_draw) and not crush_draw.power_used_this_turn:
		await announce_cpu_power(crush_draw, "Crush Draw")
		if main._should_bail(): return
		await power_ex11_crush_draw(crush_draw)
		if main._should_bail(): return
	var delta_charge = _find_cpu_pokemon_with_power("Delta Charge")
	if delta_charge != null and not _cpu_power_locked(delta_charge) and not delta_charge.power_used_this_turn:
		await announce_cpu_power(delta_charge, "Delta Charge")
		if main._should_bail(): return
		await power_ex11_delta_charge(delta_charge)
		if main._should_bail(): return
	var ej_g = _find_cpu_pokemon_with_power("Energy Jump")
	if ej_g != null and not _cpu_power_locked(ej_g) and not ej_g.power_used_this_turn and ej_g.special_condition == "" and not ej_g.is_poisoned and not ej_g.is_burned:
		var ej_try = r4_cpu_plan_energy_moves(main.card_ops.get_all_pokemon_in_play(true), func(p): return p.attached_energies, 1)
		if not ej_try.is_empty():
			ej_try[0]["to"].attached_energies.erase(ej_try[0]["e"])
			ej_try[0]["from"].attached_energies.append(ej_try[0]["e"])
			await announce_cpu_power(ej_g, "Energy Jump")
			if main._should_bail(): return
			await power_ex11_energy_jump(ej_g)
			if main._should_bail(): return
	var dup = main.opponent_active_pokemon
	if dup != null and dup.has_ability("Duplicate") and not dup.power_used_this_turn and not _cpu_power_locked(dup) and dup.special_condition == "" and not dup.is_poisoned and not dup.is_burned:
		var dup_pool = main.opponent_deck.filter(func(c): return c.metadata.get("name","") == "Ditto")
		if _r4_cpu_best_form(dup, dup_pool) != null:
			await announce_cpu_power(dup, "Duplicate")
			if main._should_bail(): return
			await power_ex11_duplicate(dup)
			if main._should_bail(): return
	var delta_heal = _find_cpu_pokemon_with_power("Delta Heal")
	if delta_heal != null and not _cpu_power_locked(delta_heal) and not delta_heal.power_used_this_turn:
		# Only bother if some δ Pokemon is damaged.
		var any_damaged = false
		for p in main.card_ops.get_all_pokemon_in_play(true):
			if p.is_delta() and p.current_hp < p.get_max_hp() and p.current_hp > 0:
				any_damaged = true; break
		if any_damaged:
			await announce_cpu_power(delta_heal, "Delta Heal")
			if main._should_bail(): return
			await power_ex11_delta_heal(delta_heal)
			if main._should_bail(): return

######################################################################################################################################################
######################################################## EX12 (EX LEGEND MAKER) POWERS & BODIES ####################################################
######################################################################################################################################################
# Active Poké-Powers go in _power_dispatch (offered in the power menu).
func _register_ex12_powers() -> void:
	_power_dispatch["Reactive Shift"]     = func(p): await power_ex12_reactive_shift(p)
	_power_dispatch["Type Change"]        = func(p): await power_ex12_type_change(p)
	_power_dispatch["Nectar Pod"]         = func(p): await power_ex12_nectar_pod(p)
	_power_dispatch["Reactive Generator"] = func(p): await power_ex12_reactive_generator(p)
	_power_dispatch["Shady Move"]         = func(p): await power_ex12_shady_move(p)
	_power_dispatch["Emerge"]             = func(p):
		if p.uid.begins_with("gym2-"): await power_emerge(p)
		else: await power_ex12_emerge(p)
	_power_dispatch["Power Circulation"]  = func(p): await power_ex12_power_circulation(p)

# ── Passive-body helpers ──────────────────────────────────────────────────────

# REACTIVE BOOSTER (Gorebyss ex12-17): is a Gorebyss with this Body in play on `pokemon`'s side?
func is_ex12_reactive_booster_active(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if is_toxic_gas_active() or main.goop_gas_active: return false
	var side = pokemon.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(side):
		if p.has_ability("Reactive Booster") and not is_power_blocked_by_status(p):
			return true
	return false

# STAGES OF EVOLUTION (Magmar ex12-21): all Energy attached to Magmar is Fire while it is Evolved.
func is_ex12_stages_fire_active(pokemon: card_object) -> bool:
	if pokemon == null: return false
	if pokemon.metadata.get("name","") != "Magmar": return false
	if not pokemon.has_ability("Stages of Evolution"): return false
	if pokemon.attached_pre_evolutions.is_empty(): return false
	if is_toxic_gas_active() or main.goop_gas_active: return false
	return true

# ANCIENT TENTACLES (Omanyte ex12-60): attacks by your Omanyte/Omastar/Kabuto/Kabutops/Kabutops ex
# ignore Resistance while an Omanyte with this Body is in play on that side.
func is_ex12_ancient_tentacles_active(attacker: card_object) -> bool:
	if attacker == null: return false
	if attacker.metadata.get("name","") not in ["Omanyte", "Omastar", "Kabuto", "Kabutops", "Kabutops ex"]:
		return false
	var side = attacker.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(side):
		if p.has_ability("Ancient Tentacles") and not is_power_blocked_by_status(p):
			return true
	return false

# DEADLOCK (Dunsparce ex12-31): while a Dunsparce with this Body is the opposing Active, `card` (if it
# is a Dunsparce) can't attack.
func check_ex12_deadlock_blocks_attack(card: card_object) -> bool:
	if card == null or card.metadata.get("name","") != "Dunsparce": return false
	var card_is_opp = card.is_owner_opp(main)
	var opp_active = main.player_active_pokemon if card_is_opp else main.opponent_active_pokemon
	if opp_active != null and opp_active.metadata.get("name","") == "Dunsparce" and opp_active.has_ability("Deadlock") and not is_power_blocked_by_status(opp_active):
		return true
	return false

# PATTERN DISTRACTION (Spinda ex12-26): while Spinda is the opposing Active, a Basic attacker must flip
# a coin; tails cancels the attack.
func check_ex12_pattern_distraction(attacker: card_object, is_opponent: bool) -> bool:
	if attacker == null: return false
	if "Basic" not in attacker.metadata.get("subtypes", []): return false
	var defender = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if defender == null or defender.metadata.get("name","") != "Spinda" or not defender.has_ability("Pattern Distraction") or is_power_blocked_by_status(defender):
		return false
	await main.show_message("PATTERN DISTRACTION! " + attacker.metadata.get("name","").to_upper() + " MUST FLIP TO ATTACK!")
	if main._should_bail(): return false
	var coin = await main.flip_coin(false, is_opponent)
	if main._should_bail(): return false
	if coin:
		await main.show_message("HEADS! THE ATTACK CONTINUES!")
		return false
	await main.show_message("TAILS! THE ATTACK DOES NOTHING!")
	return true

# ── On-attach bodies (called from both energy-attach paths) ───────────────────

# REACTIVE HEALING (Tangela ex12-44): attaching a React Energy from hand removes all damage counters.
func check_ex12_reactive_healing(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null or energy_card == null: return
	if is_toxic_gas_active() or main.goop_gas_active: return
	if not target_pokemon.has_ability("Reactive Healing"): return
	if energy_card.metadata.get("name","") != "React Energy": return
	if target_pokemon.current_hp >= target_pokemon.get_max_hp(): return
	target_pokemon.current_hp = target_pokemon.get_max_hp()
	main.display_hp_circles_above_align(target_pokemon, is_opponent)

# FIRE REMEDY (Arcanine ex ex12-83): attaching a Fire Energy from hand removes 1 counter + all conditions.
func check_ex12_fire_remedy(target_pokemon: card_object, energy_card: card_object, is_opponent: bool) -> void:
	if target_pokemon == null or energy_card == null: return
	if is_toxic_gas_active() or main.goop_gas_active: return
	if not target_pokemon.has_ability("Fire Remedy"): return
	if "Fire" not in main.get_energy_provided_by_card(energy_card): return
	main.clear_all_statuses(target_pokemon, is_opponent)
	main.update_status_icons(target_pokemon, is_opponent)
	if target_pokemon.current_hp < target_pokemon.get_max_hp():
		target_pokemon.current_hp = min(target_pokemon.get_max_hp(), target_pokemon.current_hp + 10)
		main.display_hp_circles_above_align(target_pokemon, is_opponent)

# ── Passive damage-modifier hooks (registered in _register_all_power_hooks) ────

func _hook_ex12_reactive_protection(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if not defender.has_ability("Reactive Protection") or is_power_blocked_by_status(defender): return damage
	var r = defender.react_energy_count()
	if r <= 0: return damage
	var reduced = max(0, damage - 10 * r)
	if reduced != damage: modifiers.append("REACTIVE PROTECTION -" + str(10 * r))
	return reduced

func _hook_ex12_ancient_shell(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if not defender.has_ability("Ancient Shell") or is_power_blocked_by_status(defender): return damage
	var side = defender.is_owner_opp(main)
	var has_helper = false
	for p in main.card_ops.get_all_pokemon_in_play(side):
		if p.metadata.get("name","") in ["Omanyte", "Omastar"]:
			has_helper = true; break
	if not has_helper: return damage
	var reduced = max(0, damage - 20)
	if reduced != damage: modifiers.append("ANCIENT SHELL -20")
	return reduced

func _hook_ex12_ancient_fang(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if not attacker.has_ability("Ancient Fang") or is_power_blocked_by_status(attacker): return damage
	var side = attacker.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(side):
		if p.metadata.get("name","") in ["Kabuto", "Kabutops", "Kabutops ex"]:
			modifiers.append("ANCIENT FANG +20")
			return damage + 20
	return damage

func _hook_ex12_paranoid(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if not attacker.has_ability("Paranoid"): return damage
	if attacker.special_condition != "Confused": return damage
	modifiers.append("PARANOID +50")
	return damage + 50

func _hook_ex12_reactive_shield(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if defender.metadata.get("name","") != "Tentacruel": return damage
	if not main.is_ex_pokemon(attacker): return damage
	var side = defender.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(side):
		if p.metadata.get("name","") == "Tentacruel" and p.has_ability("Reactive Shield") and p.react_energy_count() > 0:
			modifiers.append("REACTIVE SHIELD (NO EFFECT FROM EX)")
			return 0
	return damage

func _hook_ex12_ex_shield(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if defender.has_effect("ex12_ex_shield") and main.is_ex_pokemon(attacker):
		modifiers.append("PROTECTED FROM EX")
		return 0
	return damage

# ── Active Poké-Powers ────────────────────────────────────────────────────────

# REACTIVE SHIFT (Delcatty ex12-4): move a React Energy attached to 1 of your Pokemon to another.
func power_ex12_reactive_shift(delcatty: card_object) -> void:
	var is_opp = delcatty.is_owner_opp(main)
	if not await _ex11_power_ready(delcatty, "Reactive Shift"):
		if main._should_bail(): return
		return
	if is_opp:
		var rs = r4_cpu_plan_energy_moves(main.card_ops.get_all_pokemon_in_play(true), func(p): return p.attached_energies.filter(func(e): return e.metadata.get("name","") == "React Energy"), 1)
		if rs.is_empty(): return
		delcatty.power_used_this_turn = true
		main.play_energy_attach_sfx()
		main.display_active_pokemon_energies(true)
		main.display_pokemon(true)
		await main.show_message("REACTIVE SHIFT! MOVED A REACT ENERGY!")
		return
	var mine = main.card_ops.get_all_pokemon_in_play(is_opp)
	var sources = mine.filter(func(p): return p.react_energy_count() > 0)
	if sources.is_empty():
		await main.show_message("NO REACT ENERGY TO MOVE!")
		if main._should_bail(): return
		return
	var src: card_object = sources[0] if sources.size() == 1 else await main.card_ops.choose_card(sources, false, "REACTIVE SHIFT", "Move a React Energy from which Pokemon?", "SELECT", true)
	if main._should_bail(): return
	if src == null: return
	var targets = mine.filter(func(p): return p != src)
	if targets.is_empty(): return
	var dst: card_object = targets[0] if targets.size() == 1 else await main.card_ops.choose_card(targets, false, "REACTIVE SHIFT", "Move the React Energy to which Pokemon?", "ATTACH", true)
	if main._should_bail(): return
	if dst == null: return
	var react: card_object = null
	for e in src.attached_energies:
		if e.metadata.get("name","") == "React Energy":
			react = e; break
	if react == null: return
	delcatty.power_used_this_turn = true
	var _emr_17358: Dictionary = main.card_ops.capture_rect(react, "attached", false)
	src.attached_energies.erase(react)
	react.current_location = "active" if dst == main.player_active_pokemon else "bench"
	dst.attached_energies.append(react)
	await main.card_ops.fly_attach(react, "attached", _emr_17358)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("REACTIVE SHIFT! MOVED A REACT ENERGY!")
	if main._should_bail(): return

# TYPE CHANGE (Mew ex12-10): choose 1 Defending Pokemon; Mew becomes that type until end of turn.
func power_ex12_type_change(mew: card_object) -> void:
	var is_opp = mew.is_owner_opp(main)
	if is_opp:
		var foe = main.player_active_pokemon
		if foe == null or mew.power_used_this_turn or is_power_blocked(mew):
			return
		var ft: Array = foe.get_effective_types()
		if ft.is_empty():
			return
		mew.power_used_this_turn = true
		mew.set_effect("ex2_type_override", "end_of_own_turn", ft.duplicate())
		await main.show_message("TYPE CHANGE! MEW IS NOW " + "/".join(ft).to_upper() + " TYPE!")
		return
	if not await _ex11_power_ready(mew, "Type Change"):
		if main._should_bail(): return
		return
	var defenders = main.card_ops.get_defending_pokemon(is_opp)
	if defenders.is_empty():
		await main.show_message("NO DEFENDING POKEMON!")
		if main._should_bail(): return
		return
	var chosen: card_object = defenders[0] if defenders.size() == 1 else await main.card_ops.choose_card(defenders, false, "TYPE CHANGE", "Copy the type of which Defending Pokemon?", "SELECT", false)
	if main._should_bail(): return
	if chosen == null: chosen = defenders[0]
	var t = chosen.get_effective_types()
	if t.is_empty(): return
	mew.power_used_this_turn = true
	mew.set_effect("ex2_type_override", "end_of_own_turn", t.duplicate())
	await main.show_message("TYPE CHANGE! MEW IS NOW " + "/".join(t).to_upper() + " TYPE!")
	if main._should_bail(): return

# NECTAR POD (Victreebel ex12-13): switch 1 of your opponent's Benched Stage 2 Evolved Pokemon with the
# Defending Pokemon (your opponent chooses the Defending — moot in single battle).
func power_ex12_nectar_pod(victreebel: card_object) -> void:
	var is_opp = victreebel.is_owner_opp(main)
	if not await _ex11_power_ready(victreebel, "Nectar Pod"):
		if main._should_bail(): return
		return
	var opp_bench = main.player_bench if is_opp else main.opponent_bench
	var pool = opp_bench.filter(func(p): return "Stage 2" in p.metadata.get("subtypes", []))
	if pool.is_empty():
		await main.show_message("NO BENCHED STAGE 2 POKEMON TO SWITCH IN!")
		if main._should_bail(): return
		return
	var selected: card_object = null
	if is_opp:
		selected = _r4_cpu_nectar_pod_pick()
		if selected == null: return
	else:
		selected = await main.card_ops.choose_card(pool, false, "NECTAR POD", "Switch in which of the opponent's Benched Stage 2 Pokemon?", "SELECT", true)
		if main._should_bail(): return
		if selected == null: return
	victreebel.power_used_this_turn = true
	await main.attack_effects._force_bench_to_active(selected, is_opp)
	await main.show_message("NECTAR POD! " + selected.metadata.get("name","").to_upper() + " WAS SWITCHED INTO THE ACTIVE SPOT!")
	if main._should_bail(): return

func _r4_cpu_nectar_pod_pick() -> card_object:
	var oa = main.opponent_active_pokemon
	var pa = main.player_active_pokemon
	if oa == null or pa == null or main.attack_effects.active_switch_locked(false): return null
	var pool = main.player_bench.filter(func(p): return "Stage 2" in p.metadata.get("subtypes", []))
	if pool.is_empty(): return null
	return main.attack_effects.r4_cpu_gust_choice(oa, pa, pool, main.attack_effects.r4_best_payable_damage(oa))

# The counter goes where it Knocks Out (or hurts the biggest threat) and comes off the CPU's own Pokemon that needs it
# most; if the CPU has no damage to give away, it only moves one of the player's counters when that finishes a Pokemon
# off.
func _r4_cpu_shady_move_plan() -> Dictionary:
	var theirs = main.card_ops.get_all_pokemon_in_play(false).filter(func(p): return p.current_hp > 0)
	if theirs.is_empty(): return {}
	var dst = main.cpu_ai.cpu_pick_snipe_target(theirs, 10)
	if dst == null: return {}
	var own = main.card_ops.get_all_pokemon_in_play(true).filter(func(p): return p.get_damage_counters() > 0)
	if not own.is_empty():
		var src = main.cpu_ai.cpu_pick_benefit_recipient(own, "heal")
		return {"src": src if src != null else own[0], "dst": dst}
	if dst.current_hp <= 10:
		for p in theirs:
			if p != dst and p.get_damage_counters() > 0:
				return {"src": p, "dst": dst}
	return {}

# REACTIVE GENERATOR (Huntail ex12-18): if Huntail has no React Energy attached, search your deck for a
# React Energy card and attach it to Huntail.
func power_ex12_reactive_generator(huntail: card_object) -> void:
	var is_opp = huntail.is_owner_opp(main)
	if not await _ex11_power_ready(huntail, "Reactive Generator"):
		if main._should_bail(): return
		return
	if huntail.react_energy_count() > 0:
		await main.show_message("HUNTAIL ALREADY HAS A REACT ENERGY!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var pool = deck.filter(func(c): return c.metadata.get("name","") == "React Energy")
	if pool.is_empty():
		await main.show_message("NO REACT ENERGY IN YOUR DECK!")
		deck.shuffle(); main.update_deck_icon(is_opp)
		if main._should_bail(): return
		return
	huntail.power_used_this_turn = true
	var e: card_object = main.cpu_ai.cpu_pick_best_keep(pool) if is_opp else await main.card_ops.choose_card(pool, false, "REACTIVE GENERATOR", "Choose a React Energy", "ATTACH", false, Callable(), true)
	if main._should_bail(): return
	if e == null: e = pool[0]
	deck.erase(e)
	e.current_location = "active" if huntail == (main.opponent_active_pokemon if is_opp else main.player_active_pokemon) else "bench"
	huntail.attached_energies.append(e)
	await main.card_ops.fly_attach(e, "deck", {})
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	deck.shuffle()
	main.update_deck_icon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("REACTIVE GENERATOR! ATTACHED A REACT ENERGY TO HUNTAIL!")
	if main._should_bail(): return

## A counter is 10 damage: `src` loses up to `n` of its counters (heals 10 each, never past its max) and `dst` takes the
## same number (10 each - this can Knock it Out).
func move_damage_counters(src: card_object, dst: card_object, n: int, label: String = "") -> int:
	if src == null or dst == null or src == dst:
		return 0
	var moved: int = mini(n, src.get_damage_counters())
	if moved <= 0:
		return 0
	src.current_hp = mini(src.get_max_hp(), src.current_hp + moved * 10)
	dst.current_hp = maxi(0, dst.current_hp - moved * 10)
	if main.player_bench_container != null:   # the headless scenario board has no containers
		main.display_pokemon(false)
		main.display_pokemon(true)
	return moved


# SHADY MOVE (Banette ex ex12-85): if Banette ex is Active, move 1 damage counter from either player's
# Pokemon to another Pokemon (yours or your opponent's).
func power_ex12_shady_move(banette: card_object) -> void:
	var is_opp = banette.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if banette != my_active:
		if not is_opp:
			await main.show_message("SHADY MOVE CAN ONLY BE USED WHILE BANETTE ex IS ACTIVE!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(banette, "Shady Move"):
		if main._should_bail(): return
		return
	var all_poke: Array = []
	for side in [false, true]:
		all_poke.append_array(main.card_ops.get_all_pokemon_in_play(side))
	var sources = all_poke.filter(func(p): return p.get_damage_counters() > 0)
	if sources.is_empty():
		await main.show_message("NO DAMAGE COUNTERS TO MOVE!")
		if main._should_bail(): return
		return
	var src: card_object = null
	var dst: card_object = null
	if is_opp:
		var sm = _r4_cpu_shady_move_plan()
		if sm.is_empty(): return
		src = sm["src"]
		dst = sm["dst"]
	else:
		src = await main.card_ops.choose_card(sources, false, "SHADY MOVE", "Move a damage counter FROM which Pokemon?", "SELECT", true)
		if main._should_bail(): return
		if src == null: return
		var dst_pool = all_poke.filter(func(p): return p != src and p.current_hp > 0)
		if dst_pool.is_empty(): return
		dst = await main.card_ops.choose_card(dst_pool, false, "SHADY MOVE", "Move the damage counter TO which Pokemon?", "PLACE", true)
		if main._should_bail(): return
		if dst == null: return
	banette.power_used_this_turn = true
	if move_damage_counters(src, dst, 1, "Shady Move") <= 0: return
	var who := func(p: card_object) -> String:
		return ("YOUR " if not p.is_owner_opp(main) else "THE OPPONENT'S ") + p.metadata.get("name", "").to_upper()
	await main.show_message("SHADY MOVE! 1 DAMAGE COUNTER MOVED FROM " + who.call(src) + " TO " + who.call(dst) + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# EMERGE (Cascoon ex12-30): if Cascoon is Active, flip a coin; if heads, search your deck for a card
# that evolves from Cascoon and put it onto Cascoon (this counts as evolving).
func power_ex12_emerge(cascoon: card_object) -> void:
	var is_opp = cascoon.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if cascoon != my_active:
		if not is_opp:
			await main.show_message("EMERGE CAN ONLY BE USED WHILE CASCOON IS ACTIVE!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(cascoon, "Emerge"):
		if main._should_bail(): return
		return
	cascoon.power_used_this_turn = true
	await main.show_message("EMERGE! FLIPPING A COIN...")
	if main._should_bail(): return
	var coin = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not coin:
		await main.show_message("TAILS! EMERGE FAILED!")
		if main._should_bail(): return
		return
	await main.attack_effects.execute_ex5_search_and_evolve(cascoon, is_opp, "Cascoon")
	if main._should_bail(): return

# POWER CIRCULATION (Sealeo ex12-43): search your discard pile for a basic Energy card and put it on top
# of your deck; if you do, put 1 damage counter on Sealeo.
func power_ex12_power_circulation(sealeo: card_object) -> void:
	var is_opp = sealeo.is_owner_opp(main)
	if not await _ex11_power_ready(sealeo, "Power Circulation"):
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var deck = main.opponent_deck if is_opp else main.player_deck
	var pool = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []))
	if pool.is_empty():
		await main.show_message("NO BASIC ENERGY IN YOUR DISCARD PILE!")
		if main._should_bail(): return
		return
	sealeo.power_used_this_turn = true
	var e: card_object = main.cpu_ai.cpu_pick_best_keep(pool) if is_opp else await main.card_ops.choose_card(pool, false, "POWER CIRCULATION", "Put which basic Energy on top of your deck?", "SELECT", false, Callable(), true)
	if main._should_bail(): return
	if e == null: e = pool[0]
	discard.erase(e)
	e.current_location = "deck"
	deck.push_front(e)
	await main.card_ops.fly_card(e, "discard", "deck", is_opp, -1, {})
	main.update_discard_pile_display(is_opp)
	main.update_deck_icon(is_opp)
	sealeo.current_hp = max(0, sealeo.current_hp - 10)
	main.display_hp_circles_above_align(sealeo, is_opp)
	await main.show_message("POWER CIRCULATION! PUT AN ENERGY ON TOP OF THE DECK (1 DAMAGE COUNTER ON SEALEO)!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# ── Triggered powers ──────────────────────────────────────────────────────────

# EVOLUTIONARY FAN (Shiftry ex12-12): when you evolve into Shiftry from hand, you may choose 1 of your
# Evolved Pokemon in play (excluding Shiftry) and return it and all attached cards to your hand.
func trigger_ex12_evolutionary_fan(shiftry: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var candidates = main.card_ops.get_all_pokemon_in_play(is_opponent).filter(func(p): return p != shiftry and not p.attached_pre_evolutions.is_empty() and p.metadata.get("name","") != "Shiftry")
	if candidates.is_empty(): return
	if is_opponent:
		return  # CPU skips returning its own Pokemon (situational; usually a tempo loss).
	var do_it = await main.trainer_effects.gym1_prompt_yes_no(shiftry, "EVOLUTIONARY FAN", "Return one of your Evolved Pokemon (and everything on it) to your hand?", "YES", "NO")
	if main._should_bail(): return
	if not do_it: return
	var chosen = await main.card_ops.choose_card(candidates, false, "EVOLUTIONARY FAN", "Return which Evolved Pokemon to your hand?", "RETURN", true)
	if main._should_bail(): return
	if chosen == null: return
	var chosen_is_opp = chosen.is_owner_opp(main)
	await main.attack_effects.gym1_return_pokemon_to_hand(chosen, chosen_is_opp)
	if main._should_bail(): return
	await main.show_message("EVOLUTIONARY FAN! RETURNED " + chosen.metadata.get("name","").to_upper() + " TO YOUR HAND!")
	if main._should_bail(): return

# EMERGE CHARGE (Flygon ex ex12-87): when you evolve into Flygon ex from hand, search your discard pile
# for up to 2 Energy cards and attach them to Flygon ex.
func trigger_ex12_emerge_charge(flygon: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	var attached = 0
	var ec_picks: Array = []
	if not is_opponent:
		ec_picks = await main.card_ops.prompt_select_cards(discard.filter(func(c): return c.metadata.get("supertype","") == "Energy"),
			0, 2, "EMERGE CHARGE", "Choose up to 2 Energy from your discard pile to attach", "ATTACH")
		if main._should_bail(): return
	while attached < 2:
		var pool = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy")
		if pool.is_empty(): break
		var e: card_object = null
		if is_opponent:
			e = main.attack_effects._r3_cpu_needed_energy(pool, flygon)
		else:
			if attached >= ec_picks.size(): break
			e = ec_picks[attached]
		discard.erase(e)
		e.current_location = "active" if flygon == (main.opponent_active_pokemon if is_opponent else main.player_active_pokemon) else "bench"
		flygon.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "discard", {})
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		attached += 1
	if attached > 0:
		main.update_discard_pile_display(is_opponent)
		main.display_active_pokemon_energies(is_opponent)
		main.display_pokemon(is_opponent)
		await main.show_message("EMERGE CHARGE! ATTACHED " + str(attached) + " ENERGY FROM THE DISCARD PILE!")
		if main._should_bail(): return

# SUPPORT NAVIGATION (Lapras ex12-8): when you put Lapras onto your Bench from hand, search your deck for
# a Supporter card and put it into your hand.
func trigger_ex12_support_navigation(lapras: card_object, is_opponent: bool) -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	var filter_fn = func(c): return c.metadata.get("supertype","") == "Trainer" and "Supporter" in c.metadata.get("subtypes", [])
	var found = await main.card_ops.search_deck_to_hand(is_opponent, filter_fn, "SUPPORT NAVIGATION: CHOOSE A SUPPORTER", 1)
	if main._should_bail(): return
	if found.size() > 0:
		await main.show_message("SUPPORT NAVIGATION! ADDED A SUPPORTER TO HAND!")
		if main._should_bail(): return

# ── Pre-KO powers ─────────────────────────────────────────────────────────────

# SHADOW CURSE (Gengar ex12-5): if Gengar is Knocked Out by damage from an opponent's attack, you may put
# 3 damage counters on 1 of your opponent's Pokemon.
func check_ex12_shadow_curse(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	if pokemon == null or pokemon.current_hp > 0: return
	if not pokemon.has_ability("Shadow Curse"): return
	if is_toxic_gas_active() or main.goop_gas_active: return
	# The Gengar owner targets the OTHER side.
	var target_side = not is_pokemon_opp
	var pool = main.card_ops.get_all_pokemon_in_play(target_side).filter(func(p): return p.current_hp > 0)
	if pool.is_empty(): return
	var target: card_object = null
	if is_pokemon_opp:
		target = main.cpu_ai.cpu_pick_snipe_target(pool, 30)
		if target == null: target = pool[0]
	else:
		var do_it = await main.trainer_effects.gym1_prompt_yes_no(pokemon, "SHADOW CURSE", "Put 3 damage counters on 1 of your opponent's Pokemon?", "YES", "NO")
		if main._should_bail(): return
		if not do_it: return
		target = await main.card_ops.choose_card(pool, false, "SHADOW CURSE", "Put 3 damage counters on which Pokemon?", "SELECT", false, func(c): return 100.0 - c.current_hp)
		if main._should_bail(): return
		if target == null: return
	target.current_hp = max(0, target.current_hp - 30)
	main.display_hp_circles_above_align(target, target_side)
	await main.show_message("SHADOW CURSE! 3 DAMAGE COUNTERS ON " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# REACTIVE RECHARGE (Magneton ex12-22): if Magneton is Knocked Out by damage from an opponent's attack,
# you may move any number of React Energy cards from Magneton to your Pokemon.
func check_ex12_reactive_recharge(pokemon: card_object, attacker: card_object, is_pokemon_opp: bool) -> void:
	if pokemon == null or pokemon.current_hp > 0: return
	if not pokemon.has_ability("Reactive Recharge"): return
	if is_toxic_gas_active() or main.goop_gas_active: return
	var react_cards = pokemon.attached_energies.filter(func(e): return e.metadata.get("name","") == "React Energy")
	if react_cards.is_empty(): return
	var targets = main.card_ops.get_all_pokemon_in_play(is_pokemon_opp).filter(func(p): return p != pokemon and p.current_hp > 0)
	if targets.is_empty(): return
	if not is_pokemon_opp:
		# MULTI-SELECT: "any number" of the React Energy, chosen on one screen (then a destination for each)
		react_cards = await main.card_ops.prompt_select_cards(react_cards, 0, react_cards.size(), "REACTIVE RECHARGE",
			"Choose any number of React Energy to move to your other Pokemon", "MOVE")
		if main._should_bail(): return
		if react_cards.is_empty(): return
	for react in react_cards:
		var dst: card_object = null
		if is_pokemon_opp:
			dst = main.cpu_ai.cpu_pick_benefit_recipient(targets, "energy", react)
			if dst == null: dst = targets[0]
		elif targets.size() == 1:
			dst = targets[0]
		else:
			dst = await main.card_ops.choose_card(targets, false, "REACTIVE RECHARGE", "Move this React Energy to which Pokemon?", "ATTACH", false)
			if main._should_bail(): return
			if dst == null: dst = targets[0]
		var _emr_17722: Dictionary = main.card_ops.capture_rect(react, "attached", false)
		pokemon.attached_energies.erase(react)
		var dst_is_opp = dst.is_owner_opp(main)
		react.current_location = "active" if dst == (main.opponent_active_pokemon if dst_is_opp else main.player_active_pokemon) else "bench"
		dst.attached_energies.append(react)
		await main.card_ops.fly_attach(react, "attached", _emr_17722)
		if main._should_bail(): return
		main.play_energy_attach_sfx()
	main.display_active_pokemon_energies(is_pokemon_opp)
	main.display_pokemon(is_pokemon_opp)
	await main.show_message("REACTIVE RECHARGE! MOVED MAGNETON'S REACT ENERGY!")
	if main._should_bail(): return

# ── CPU active-power triggers ─────────────────────────────────────────────────

func cpu_phase_ex12_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	# Reactive Generator (Huntail): attach a React Energy from deck if it has none.
	var huntail = _find_cpu_pokemon_with_power("Reactive Generator")
	if huntail != null and not huntail.power_used_this_turn and not _cpu_power_locked(huntail) and huntail.react_energy_count() == 0:
		await announce_cpu_power(huntail, "Reactive Generator")
		if main._should_bail(): return
		await power_ex12_reactive_generator(huntail)
		if main._should_bail(): return

	# Power Circulation (Sealeo): recycle a basic Energy from discard onto the deck (self-damage cost).
	var sealeo = _find_cpu_pokemon_with_power("Power Circulation")
	if sealeo != null and not sealeo.power_used_this_turn and not _cpu_power_locked(sealeo) and sealeo.current_hp > 10 + PSY_SHADOW_CPU_HP_MARGIN \
			and main.opponent_discard_pile.any(func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", [])):
		await announce_cpu_power(sealeo, "Power Circulation")
		if main._should_bail(): return
		await power_ex12_power_circulation(sealeo)
		if main._should_bail(): return

	# Shady Move (Banette ex): shuffle a damage counter from own Pokemon onto the opponent's Active.
	var banette = main.opponent_active_pokemon
	if banette != null and banette.has_ability("Shady Move") and not banette.power_used_this_turn and not _cpu_power_locked(banette) and not _r4_cpu_shady_move_plan().is_empty():
		await announce_cpu_power(banette, "Shady Move")
		if main._should_bail(): return
		await power_ex12_shady_move(banette)
		if main._should_bail(): return

	# Nectar Pod (Victreebel): drag one of the opponent's Benched Stage 2 Pokemon into the Active spot.
	var victreebel = _find_cpu_pokemon_with_power("Nectar Pod")
	if victreebel != null and not victreebel.power_used_this_turn and not _cpu_power_locked(victreebel):
		if _r4_cpu_nectar_pod_pick() != null:
			await announce_cpu_power(victreebel, "Nectar Pod")
			if main._should_bail(): return
			await power_ex12_nectar_pod(victreebel)
			if main._should_bail(): return

	# Emerge (Cascoon): flip to evolve into Dustox/Dustox ex from the deck.
	var cascoon = main.opponent_active_pokemon
	if cascoon != null and cascoon.has_ability("Emerge") and not cascoon.power_used_this_turn and not _cpu_power_locked(cascoon):
		await announce_cpu_power(cascoon, "Emerge")
		if main._should_bail(): return
		await power_ex12_emerge(cascoon)
		if main._should_bail(): return

	var delcatty_rs = _find_cpu_pokemon_with_power("Reactive Shift")
	if delcatty_rs != null and not delcatty_rs.power_used_this_turn and not _cpu_power_locked(delcatty_rs):
		var rs_try = r4_cpu_plan_energy_moves(main.card_ops.get_all_pokemon_in_play(true), func(p): return p.attached_energies.filter(func(e): return e.metadata.get("name","") == "React Energy"), 1)
		if not rs_try.is_empty():
			rs_try[0]["to"].attached_energies.erase(rs_try[0]["e"])
			rs_try[0]["from"].attached_energies.append(rs_try[0]["e"])
			await announce_cpu_power(delcatty_rs, "Reactive Shift")
			if main._should_bail(): return
			await power_ex12_reactive_shift(delcatty_rs)
			if main._should_bail(): return

######################################################################################################################################################
######################################################## EX13 (EX HOLON PHANTOMS) POWERS & BODIES ###################################################
######################################################################################################################################################
# Delta (δ) set.
func _register_ex13_powers() -> void:
	_power_dispatch["Delta Supply"]   = func(p): await power_ex13_delta_supply(p)
	_power_dispatch["Dragon Curse"]   = func(p): await power_ex13_dragon_curse(p)
	_power_dispatch["Poison Pollen"]  = func(p): await power_ex13_poison_pollen(p)
	_power_dispatch["Primal Light"]   = func(p): await power_ex13_primal_light(p)
	_power_dispatch["Delta Support"]  = func(p): await power_ex13_delta_support(p)
	_power_dispatch["Splash Back"]    = func(p): await power_ex13_splash_back(p)
	_power_dispatch["Psychic Vision"] = func(p): await power_ex13_psychic_vision(p)
	_power_dispatch["Driving Howl"]   = func(p): await power_ex13_driving_howl(p)

# Filter for "a basic Energy card or a δ Rainbow Energy card" (Delta Supply / Delta Support / Pichu Paste).
func _ex13_is_basic_or_delta_rainbow(c: card_object) -> bool:
	if c.metadata.get("supertype","") != "Energy": return false
	return "Basic" in c.metadata.get("subtypes", []) or c.metadata.get("name","") == "δ Rainbow Energy"

# True if the given side has a Supporter with "Holon" in its name in play (played this turn — Supporters
# stay next to the Active until end of turn).
func _ex13_holon_supporter_in_play(is_opponent: bool) -> bool:
	var played = main.trainer_effects.opponent_played_supporter_this_turn if is_opponent else main.trainer_effects.player_played_supporter_this_turn
	if not played: return false
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	for i in range(discard.size() - 1, -1, -1):
		if "Supporter" in discard[i].metadata.get("subtypes", []):
			return "Holon" in discard[i].metadata.get("name","")
	return false

# DELTA SUPPLY (Flygon δ ex13-7): attach a basic Energy or δ Rainbow Energy from your hand to 1 of your
# Pokemon that has δ on its card.
func power_ex13_delta_supply(flygon: card_object) -> void:
	var is_opp = flygon.is_owner_opp(main)
	if not await _ex11_power_ready(flygon, "Delta Supply"):
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opp else main.player_hand
	var energy_pool = hand.filter(func(c): return _ex13_is_basic_or_delta_rainbow(c))
	if energy_pool.is_empty():
		await main.show_message("NO BASIC ENERGY OR δ RAINBOW ENERGY IN HAND!")
		if main._should_bail(): return
		return
	var targets = main.card_ops.get_all_pokemon_in_play(is_opp).filter(func(p): return p.is_delta())
	if targets.is_empty():
		await main.show_message("NO δ POKEMON TO ATTACH ENERGY TO!")
		if main._should_bail(): return
		return
	var energy: card_object = null
	var target: card_object = null
	if is_opp:
		# Now the Energy/δ Pokemon pair that helps an attack most.
		var ds_best := -INF
		for ce in energy_pool:
			for t in targets:
				var s: float = main.cpu_ai.cpu_rank_benefit_recipient(t, "energy", ce)
				if s > ds_best:
					ds_best = s
					energy = ce
					target = t
		if energy == null:
			energy = energy_pool[0]
			target = targets[0]
	else:
		energy = energy_pool[0] if energy_pool.size() == 1 else await main.card_ops.choose_card(energy_pool, false, "DELTA SUPPLY", "Choose an Energy to attach", "SELECT", true)
		if main._should_bail(): return
		if energy == null: return
		target = targets[0] if targets.size() == 1 else await main.card_ops.choose_card(targets, false, "DELTA SUPPLY", "Attach it to which δ Pokemon?", "ATTACH", true)
		if main._should_bail(): return
		if target == null: return
	flygon.power_used_this_turn = true
	var _atr_17774: Dictionary = main.card_ops.capture_rect_any(energy)
	hand.erase(energy)
	energy.current_location = "active" if target == (main.opponent_active_pokemon if is_opp else main.player_active_pokemon) else "bench"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "hand", _atr_17774)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.refresh_hand_display(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("DELTA SUPPLY! ATTACHED " + energy.metadata.get("name","").to_upper() + " TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# DRAGON CURSE (Kingdra δ ex13-10): if Kingdra is your Active Pokemon, put 2 damage counters on 1 of your
# opponent's Pokemon that has δ on its card.
func power_ex13_dragon_curse(kingdra: card_object) -> void:
	var is_opp = kingdra.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if kingdra != my_active:
		if not is_opp:
			await main.show_message("DRAGON CURSE CAN ONLY BE USED WHILE KINGDRA IS ACTIVE!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(kingdra, "Dragon Curse"):
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_all_pokemon_in_play(not is_opp).filter(func(p): return p.is_delta())
	if pool.is_empty():
		await main.show_message("YOUR OPPONENT HAS NO δ POKEMON!")
		if main._should_bail(): return
		return
	var target: card_object
	if is_opp:
		target = main.cpu_ai.cpu_pick_snipe_target(pool, 20)
		if target == null: target = pool[0]
	else:
		target = pool[0] if pool.size() == 1 else await main.card_ops.choose_card(pool, false, "DRAGON CURSE", "Put 2 damage counters on which δ Pokemon?", "SELECT", false, func(c): return 100.0 - c.current_hp)
		if main._should_bail(): return
		if target == null: target = pool[0]
	kingdra.power_used_this_turn = true
	target.current_hp = max(0, target.current_hp - 20)
	main.display_hp_circles_above_align(target, not is_opp)
	main.display_pokemon(not is_opp)
	await main.show_message("DRAGON CURSE! PUT 2 DAMAGE COUNTERS ON " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# POISON POLLEN (Vileplume δ ex13-17): flip a coin.
func power_ex13_poison_pollen(vileplume: card_object) -> void:
	var is_opp = vileplume.is_owner_opp(main)
	if not await _ex11_power_ready(vileplume, "Poison Pollen"):
		if main._should_bail(): return
		return
	var defenders = main.card_ops.get_defending_pokemon(is_opp)
	if defenders.is_empty():
		await main.show_message("NO DEFENDING POKEMON!")
		if main._should_bail(): return
		return
	vileplume.power_used_this_turn = true
	await main.show_message("POISON POLLEN! FLIPPING...")
	if main._should_bail(): return
	var heads = await main.flip_coin(false, is_opp)
	if main._should_bail(): return
	if not heads:
		await main.show_message("TAILS! POISON POLLEN FIZZLED!")
		if main._should_bail(): return
		return
	var target: card_object = defenders[0] if defenders.size() == 1 else await main.card_ops.choose_card(defenders, false, "POISON POLLEN", "Poison which Defending Pokemon?", "SELECT", false)
	if main._should_bail(): return
	if target == null: target = defenders[0]
	main.card_ops.apply_status(target, "Poisoned", not is_opp)
	main.update_status_icons(target, not is_opp)
	await main.show_message("POISON POLLEN! " + target.metadata.get("name","").to_upper() + " IS NOW POISONED!")
	if main._should_bail(): return

# PRIMAL LIGHT (Aerodactyl δ ex13-35): search your deck for a basic Energy card, show it, and put it into
# your hand.
func power_ex13_primal_light(aerodactyl: card_object) -> void:
	var is_opp = aerodactyl.is_owner_opp(main)
	if not await _ex11_power_ready(aerodactyl, "Primal Light"):
		if main._should_bail(): return
		return
	aerodactyl.power_used_this_turn = true
	var found = await main.card_ops.search_deck_to_hand(is_opp, func(c): return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", []), "PRIMAL LIGHT: CHOOSE A BASIC ENERGY", 1)
	if main._should_bail(): return
	await main.show_message("PRIMAL LIGHT! ADDED A BASIC ENERGY TO HAND!" if found.size() > 0 else "NO BASIC ENERGY IN YOUR DECK!")
	if main._should_bail(): return

# DELTA SUPPORT (Chimecho δ ex13-37): if you have a Supporter card with Holon in its name in play, search
# your discard pile for a basic Energy or δ Rainbow Energy card, show it, and put it into your hand.
func power_ex13_delta_support(chimecho: card_object) -> void:
	var is_opp = chimecho.is_owner_opp(main)
	if not await _ex11_power_ready(chimecho, "Delta Support"):
		if main._should_bail(): return
		return
	if not _ex13_holon_supporter_in_play(is_opp):
		await main.show_message("DELTA SUPPORT NEEDS A HOLON SUPPORTER IN PLAY!")
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var pool = discard.filter(func(c): return _ex13_is_basic_or_delta_rainbow(c))
	if pool.is_empty():
		await main.show_message("NO BASIC ENERGY OR δ RAINBOW ENERGY IN YOUR DISCARD PILE!")
		if main._should_bail(): return
		return
	chimecho.power_used_this_turn = true
	var pick: card_object = main.cpu_ai.cpu_pick_best_keep(pool) if is_opp else await main.card_ops.choose_card(pool, false, "DELTA SUPPORT", "Choose an Energy to put into your hand", "TAKE", false, Callable(), true)
	if main._should_bail(): return
	if pick == null: pick = pool[0]
	await main.card_ops.recover_to_hand(pick, is_opp)
	if main._should_bail(): return
	await main.show_message("DELTA SUPPORT! ADDED " + pick.metadata.get("name","").to_upper() + " TO YOUR HAND!")
	if main._should_bail(): return

# SPLASH BACK (Crawdaunt ex ex13-99): if your opponent has 4 or more Benched Pokemon, choose 1 and return
# that Pokemon and all cards attached to it to his or her hand.
func power_ex13_splash_back(crawdaunt: card_object) -> void:
	var is_opp = crawdaunt.is_owner_opp(main)
	if not await _ex11_power_ready(crawdaunt, "Splash Back"):
		if main._should_bail(): return
		return
	var opp_bench = main.player_bench if is_opp else main.opponent_bench
	if opp_bench.size() < 4:
		await main.show_message("SPLASH BACK NEEDS YOUR OPPONENT TO HAVE 4+ BENCHED POKEMON!")
		if main._should_bail(): return
		return
	var target: card_object
	if is_opp:
		target = opp_bench[0]
		var sb_best := -INF
		for c in opp_bench:
			var s: float = 10.0 * main.attack_effects.r4_energy_amount(c) + main.cpu_ai._cpu_threat_score(c) + (40.0 if not c.attached_pre_evolutions.is_empty() else 0.0)
			if s > sb_best:
				sb_best = s
				target = c
	else:
		target = await main.card_ops.choose_card(opp_bench, false, "SPLASH BACK", "Return which of your opponent's Benched Pokemon to their hand?", "SELECT", true)
		if main._should_bail(): return
		if target == null: return
	crawdaunt.power_used_this_turn = true
	await main.attack_effects.gym1_return_pokemon_to_hand(target, not is_opp)
	if main._should_bail(): return
	await main.show_message("SPLASH BACK! RETURNED " + target.metadata.get("name","").to_upper() + " TO YOUR OPPONENT'S HAND!")
	if main._should_bail(): return

# PSYCHIC VISION (Mew ex ex13-100): if Mew ex is on your Bench, look at your opponent's hand.
func power_ex13_psychic_vision(mew: card_object) -> void:
	var is_opp = mew.is_owner_opp(main)
	if is_power_blocked_by_status(mew):
		await main.show_message("PSYCHIC VISION IS BLOCKED BY STATUS!")
		if main._should_bail(): return
		return
	if mew.power_used_this_turn:
		await main.show_message("PSYCHIC VISION ALREADY USED THIS TURN!")
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opp else main.player_bench
	if mew not in bench:
		if not is_opp:
			await main.show_message("PSYCHIC VISION REQUIRES MEW ex TO BE ON YOUR BENCH!")
			if main._should_bail(): return
		return
	mew.power_used_this_turn = true
	if is_opp:
		await main.show_message("PSYCHIC VISION! THE OPPONENT LOOKED AT YOUR HAND.")
		if main._should_bail(): return
	else:
		var opp_hand = main.opponent_hand
		if opp_hand.is_empty():
			await main.show_message("PSYCHIC VISION! YOUR OPPONENT HAS NO CARDS IN HAND.")
			if main._should_bail(): return
		else:
			await main.card_ops.show_cards(opp_hand, "PSYCHIC VISION", "Your opponent's hand")
			if main._should_bail(): return

# DRIVING HOWL (Mightyena ex ex13-101): choose 1 of the Defending Pokemon and switch it with 1 of your
# opponent's Benched Pokemon (your opponent chooses the Benched).
func power_ex13_driving_howl(mightyena: card_object) -> void:
	var is_opp = mightyena.is_owner_opp(main)
	if not await _ex11_power_ready(mightyena, "Driving Howl"):
		if main._should_bail(): return
		return
	var opp_bench = main.player_bench if is_opp else main.opponent_bench
	if opp_bench.is_empty():
		await main.show_message("YOUR OPPONENT HAS NO BENCHED POKEMON TO SWITCH IN!")
		if main._should_bail(): return
		return
	mightyena.power_used_this_turn = true
	await main.attack_effects.execute_ex3_force_switch_defender(mightyena, is_opp)
	if main._should_bail(): return

# DELTA REACTOR (Gyarados δ ex13-8): as long as any Stadium card with Holon in its name is in play, each of
# your Pokemon that has δ on its card does 10 more damage to the Defending Pokemon (before W/R).
func _hook_ex13_delta_reactor(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if not attacker.is_delta(): return damage
	if main.current_stadium_card == null or "Holon" not in main.current_stadium_card.metadata.get("name",""):
		return damage
	var side = attacker.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(side):
		if p.has_ability("Delta Reactor") and not is_body_blocked(p):
			modifiers.append("DELTA REACTOR +10")
			return damage + 10
	return damage

# ── CPU phase for ex13 active powers (safe/beneficial powers + high-value disruption) ──
func cpu_phase_ex13_powers() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return

	# Delta Supply (Flygon): attach a basic/δ Rainbow Energy from hand to a δ Pokemon.
	var flygon = _find_cpu_pokemon_with_power("Delta Supply")
	if flygon != null and not flygon.power_used_this_turn and not _cpu_power_locked(flygon):
		var has_e = main.opponent_hand.any(func(c): return _ex13_is_basic_or_delta_rainbow(c))
		var has_delta = main.card_ops.get_all_pokemon_in_play(true).any(func(p): return p.is_delta())
		if has_e and has_delta:
			await announce_cpu_power(flygon, "Delta Supply")
			if main._should_bail(): return
			await power_ex13_delta_supply(flygon)
			if main._should_bail(): return

	# Primal Light (Aerodactyl): fetch a basic Energy to hand.
	var aerodactyl = _find_cpu_pokemon_with_power("Primal Light")
	if aerodactyl != null and not aerodactyl.power_used_this_turn and not _cpu_power_locked(aerodactyl):
		await announce_cpu_power(aerodactyl, "Primal Light")
		if main._should_bail(): return
		await power_ex13_primal_light(aerodactyl)
		if main._should_bail(): return

	# Delta Support (Chimecho): recover a basic/δ Rainbow Energy from discard if a Holon Supporter is in play.
	var chimecho = _find_cpu_pokemon_with_power("Delta Support")
	if chimecho != null and not chimecho.power_used_this_turn and not _cpu_power_locked(chimecho):
		if _ex13_holon_supporter_in_play(true) and main.opponent_discard_pile.any(func(c): return _ex13_is_basic_or_delta_rainbow(c)):
			await announce_cpu_power(chimecho, "Delta Support")
			if main._should_bail(): return
			await power_ex13_delta_support(chimecho)
			if main._should_bail(): return

	# Dragon Curse (Kingdra Active): put 2 counters on a player δ Pokemon.
	var kingdra = main.opponent_active_pokemon
	if kingdra != null and kingdra.has_ability("Dragon Curse") and not kingdra.power_used_this_turn and not _cpu_power_locked(kingdra):
		if main.card_ops.get_all_pokemon_in_play(false).any(func(p): return p.is_delta()):
			await announce_cpu_power(kingdra, "Dragon Curse")
			if main._should_bail(): return
			await power_ex13_dragon_curse(kingdra)
			if main._should_bail(): return

	# Poison Pollen (Vileplume): flip to poison the Defending Pokemon (if not already poisoned).
	var vileplume = _find_cpu_pokemon_with_power("Poison Pollen")
	if vileplume != null and not vileplume.power_used_this_turn and not _cpu_power_locked(vileplume):
		if main.player_active_pokemon != null and not main.player_active_pokemon.is_poisoned:
			await announce_cpu_power(vileplume, "Poison Pollen")
			if main._should_bail(): return
			await power_ex13_poison_pollen(vileplume)
			if main._should_bail(): return

	# Splash Back (Crawdaunt ex): bounce a player Benched Pokemon if they have 4+ benched.
	var crawdaunt = _find_cpu_pokemon_with_power("Splash Back")
	if crawdaunt != null and not crawdaunt.power_used_this_turn and not _cpu_power_locked(crawdaunt) and main.player_bench.size() >= 4:
		await announce_cpu_power(crawdaunt, "Splash Back")
		if main._should_bail(): return
		await power_ex13_splash_back(crawdaunt)
		if main._should_bail(): return

	# Driving Howl (Mightyena ex): drag one of the player's Benched Pokemon into the Active spot.
	var mightyena = _find_cpu_pokemon_with_power("Driving Howl")
	if mightyena != null and not mightyena.power_used_this_turn and not _cpu_power_locked(mightyena) and not main.player_bench.is_empty() and _r4_cpu_drive_off_wanted():
		await announce_cpu_power(mightyena, "Driving Howl")
		if main._should_bail(): return
		await power_ex13_driving_howl(mightyena)
		if main._should_bail(): return

######################################################################################################################################################
######################################################## EX14 (CRYSTAL GUARDIANS) POWERS & BODIES ###################################################
######################################################################################################################################################
# δ set.

func _register_ex14_powers() -> void:
	_power_dispatch["Excavate"]        = func(p): await power_ex14_excavate(p)
	_power_dispatch["Spike Storm"]     = func(p): await power_ex14_spike_storm(p)
	_power_dispatch["Delta Sign"]      = func(p): await power_ex14_delta_sign(p)
	_power_dispatch["Delta Transport"] = func(p): await power_ex14_delta_transport(p)
	_power_dispatch["Echo Draw"]       = func(p): await power_ex14_echo_draw(p)
	_power_dispatch["Constrain"]       = func(p): await power_ex14_constrain(p)
	_power_dispatch["Energy Recycle"]  = func(p): await power_ex14_energy_recycle(p)

# EXCAVATE (Sableye ex14-10): once per turn, look at the top card of your deck; put it back on top or discard it.
func power_ex14_excavate(sableye: card_object) -> void:
	var is_opp = sableye.is_owner_opp(main)
	if not await _ex11_power_ready(sableye, "Excavate"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	if deck.is_empty():
		await main.show_message("YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	sableye.power_used_this_turn = true
	var top: card_object = deck[0]
	var do_discard := false
	if is_opp:
		# Discard it only when the CPU rates it below a neutral card.
		do_discard = main.cpu_ai.cpu_rank_keep_value(top) < EXCAVATE_CPU_DISCARD_BELOW
	else:
		do_discard = await main.trainer_effects.gym1_prompt_yes_no(sableye, "EXCAVATE", "Top card is " + top.metadata.get("name","") + ". Discard it?", "DISCARD", "KEEP ON TOP")
		if main._should_bail(): return
	if do_discard:
		deck.erase(top)
		await main.card_ops.send_to_discard(top, is_opp, false)
		main.update_deck_icon(is_opp)
		await main.show_message("EXCAVATE! DISCARDED " + top.metadata.get("name","").to_upper() + "!")
	else:
		await main.show_message("EXCAVATE! KEPT THE TOP CARD.")
	if main._should_bail(): return

const EXCAVATE_CPU_DISCARD_BELOW := 40.0

# SPIKE STORM (Cacturne δ ex14-15): once per turn, if Active, put 1 damage counter on 1 of your opponent's
# Pokemon that already has any damage counters on it.
func power_ex14_spike_storm(cacturne: card_object) -> void:
	var is_opp = cacturne.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if cacturne != my_active:
		if not is_opp:
			await main.show_message("SPIKE STORM CAN ONLY BE USED WHILE CACTURNE IS ACTIVE!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(cacturne, "Spike Storm"):
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_all_pokemon_in_play(not is_opp).filter(func(p): return p.get_damage_counters() > 0)
	if pool.is_empty():
		await main.show_message("NO DAMAGED OPPONENT POKEMON!")
		if main._should_bail(): return
		return
	var target: card_object
	if is_opp:
		target = main.cpu_ai.cpu_pick_snipe_target(pool, 10)
		if target == null: target = pool[0]
	else:
		target = pool[0] if pool.size() == 1 else await main.card_ops.choose_card(pool, false, "SPIKE STORM", "Put 1 damage counter on which Pokemon?", "SELECT", false, func(c): return 100.0 - c.current_hp)
		if main._should_bail(): return
		if target == null: target = pool[0]
	cacturne.power_used_this_turn = true
	target.current_hp = max(0, target.current_hp - 10)
	main.display_hp_circles_above_align(target, not is_opp)
	main.display_pokemon(not is_opp)
	await main.show_message("SPIKE STORM! 1 DAMAGE COUNTER ON " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# DELTA SIGN (Fearow δ ex14-18): once per turn, search your deck for a Pokemon that has δ on its card and
# put it into your hand.
func power_ex14_delta_sign(fearow: card_object) -> void:
	var is_opp = fearow.is_owner_opp(main)
	# "You can't use more than 1 Delta Sign Poké-Power each turn" — block if another Fearow already used it.
	for p in main.card_ops.get_all_pokemon_in_play(is_opp):
		if p != fearow and p.has_ability("Delta Sign") and p.power_used_this_turn:
			if not is_opp:
				await main.show_message("YOU'VE ALREADY USED DELTA SIGN THIS TURN!")
				if main._should_bail(): return
			return
	if not await _ex11_power_ready(fearow, "Delta Sign"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.is_delta())
	if pool.is_empty():
		await main.show_message("NO δ POKEMON IN YOUR DECK!")
		deck.shuffle()
		if main._should_bail(): return
		return
	fearow.power_used_this_turn = true
	await main.card_ops.search_deck_to_hand(is_opp, func(c): return c.metadata.get("supertype","") == "Pokémon" and c.is_delta(), "DELTA SIGN: CHOOSE A δ POKÉMON", 1)
	if main._should_bail(): return
	await main.show_message("DELTA SIGN!")
	if main._should_bail(): return

# DELTA TRANSPORT (Pelipper δ ex14-26): once per turn, if Pelipper is on your Bench, switch 1 of your
# Active Pokemon that has δ on its card with 1 of your Benched Pokemon.
func power_ex14_delta_transport(pelipper: card_object) -> void:
	var is_opp = pelipper.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if pelipper == my_active:
		if not is_opp:
			await main.show_message("DELTA TRANSPORT CAN ONLY BE USED WHILE PELIPPER IS ON THE BENCH!")
			if main._should_bail(): return
		return
	if my_active == null or not my_active.is_delta():
		if not is_opp:
			await main.show_message("YOUR ACTIVE POKEMON MUST HAVE δ TO USE DELTA TRANSPORT!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(pelipper, "Delta Transport"):
		if main._should_bail(): return
		return
	var bench = main.opponent_bench if is_opp else main.player_bench
	if bench.is_empty():
		await main.show_message("NO BENCHED POKEMON TO SWITCH TO!")
		if main._should_bail(): return
		return
	pelipper.power_used_this_turn = true
	await main.attack_effects.apply_self_switch(my_active, is_opp)
	if main._should_bail(): return

# ECHO DRAW (Swampert ex14-27): once per turn, draw a card.
func power_ex14_echo_draw(swampert: card_object) -> void:
	var is_opp = swampert.is_owner_opp(main)
	if not await _ex11_power_ready(swampert, "Echo Draw"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	if deck.is_empty():
		await main.show_message("YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	swampert.power_used_this_turn = true
	await main.card_ops.draw_n(is_opp, 1)
	if main._should_bail(): return
	await main.show_message("ECHO DRAW! DREW A CARD!")
	if main._should_bail(): return

# CONSTRAIN (Delcatty ex ex14-91): once per turn, each player discards cards until they have 6 in hand
# (the Delcatty player discards first).
func power_ex14_constrain(delcatty: card_object) -> void:
	var is_opp = delcatty.is_owner_opp(main)
	if not await _ex11_power_ready(delcatty, "Constrain"):
		if main._should_bail(): return
		return
	delcatty.power_used_this_turn = true
	await main.show_message("CONSTRAIN! EACH PLAYER DISCARDS DOWN TO 6 CARDS!")
	if main._should_bail(): return
	# The Delcatty player discards first, then the opponent.
	for side_opp in [is_opp, not is_opp]:
		var hand = main.opponent_hand if side_opp else main.player_hand
		var excess = hand.size() - 6
		if excess > 0:
			await main.card_ops.discard_from_hand(side_opp, excess)
			if main._should_bail(): return

# ENERGY RECYCLE (Swampert ex ex14-98): once per turn, search your discard pile for 3 Energy cards and
# attach them to your Pokemon in any way you like.
func power_ex14_energy_recycle(swampert: card_object) -> void:
	var is_opp = swampert.is_owner_opp(main)
	if not await _ex11_power_ready(swampert, "Energy Recycle"):
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var energies = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy")
	if energies.is_empty():
		await main.show_message("NO ENERGY IN YOUR DISCARD PILE!")
		if main._should_bail(): return
		return
	swampert.power_used_this_turn = true
	var attached = 0
	# MULTI-SELECT: all 3 Energy picked on one screen, then a destination for each
	var erc_picks: Array = []
	if not is_opp:
		erc_picks = await main.card_ops.prompt_select_cards(energies, 1, 3, "ENERGY RECYCLE", "Choose 3 Energy to attach to your Pokemon", "SELECT")
		if main._should_bail(): return
	for i in range(3):
		energies = discard.filter(func(c): return c.metadata.get("supertype","") == "Energy")
		if energies.is_empty(): break
		var targets = main.card_ops.get_all_pokemon_in_play(is_opp)
		if targets.is_empty(): break
		var e: card_object = main.cpu_ai.cpu_pick_best_keep(energies) if is_opp else (erc_picks[i] if i < erc_picks.size() else null)
		if e == null: break
		var target: card_object
		if is_opp:
			target = main.cpu_ai.cpu_pick_benefit_recipient(targets, "energy", e)
			if target == null: target = targets[0]
		else:
			target = targets[0] if targets.size() == 1 else await main.card_ops.choose_card(targets, false, "ENERGY RECYCLE", "Attach " + e.metadata.get("name","") + " to which Pokemon?", "ATTACH", false)
			if main._should_bail(): return
			if target == null: target = targets[0]
		discard.erase(e)
		e.current_location = "attached"
		target.attached_energies.append(e)
		await main.card_ops.fly_attach(e, "discard", {})
		if main._should_bail(): return
		main.play_energy_attach_sfx()
		attached += 1
	main.update_discard_pile_display(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("ENERGY RECYCLE! ATTACHED " + str(attached) + " ENERGY — YOUR TURN ENDS!")
	if main._should_bail(): return
	# "If you do, your turn ends."
	if not is_opp:
		await main.get_tree().create_timer(GameState.match_time(0.4)).timeout
		main.player_end_turn_checks()
	else:
		main.opponent_turn_force_end = true

# PEAL OF THUNDER (Charizard δ ex14-4): when you play Charizard from your hand to evolve 1 of your Pokemon,
# you may look at the top 5 cards of your deck, choose any number of Energy, and attach them to 1 of your
# Pokemon.
func trigger_ex14_peal_of_thunder(charizard: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(charizard):
		return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if deck.is_empty():
		return
	var do_it := true
	if not is_opponent:
		do_it = await main.trainer_effects.gym1_prompt_yes_no(charizard, "PEAL OF THUNDER", "Look at the top 5 cards and attach Energy from them?", "YES", "NO")
		if main._should_bail(): return
	if not do_it:
		return
	charizard.power_used_this_turn = true
	var look: Array = []
	for i in range(min(5, deck.size())):
		look.append(deck[i])
	var energies = look.filter(func(c): return c.metadata.get("supertype","") == "Energy")
	var targets = main.card_ops.get_all_pokemon_in_play(is_opponent)
	var attach_target: card_object = null
	if not energies.is_empty() and not targets.is_empty():
		if is_opponent:
			attach_target = main.cpu_ai.cpu_pick_benefit_recipient(targets, "energy", energies[0])
			if attach_target == null: attach_target = targets[0]
		else:
			attach_target = targets[0] if targets.size() == 1 else await main.card_ops.choose_card(targets, false, "PEAL OF THUNDER", "Attach the Energy to which Pokemon?", "ATTACH", false)
			if main._should_bail(): return
			if attach_target == null: attach_target = targets[0]
		energies = energies.filter(func(e): return not ("Special" in e.metadata.get("subtypes", [])) \
			or bool(main.special_energy_effects.can_attach_to(e, attach_target).get("allowed", true)))
		var chosen_energies: Array = []
		if is_opponent:
			chosen_energies = energies
		elif not energies.is_empty():
			chosen_energies = await main.card_ops.pick_from_looked_at(look, func(c): return c in energies, 0, energies.size(), "PEAL OF THUNDER — THE TOP " + str(look.size()) + " CARDS", "Choose any number of Energy to attach to " + attach_target.metadata.get("name",""), "ATTACH")
			if main._should_bail(): return
		for e in chosen_energies:
			deck.erase(e)
			look.erase(e)
			e.current_location = "attached"
			attach_target.attached_energies.append(e)
			await main.card_ops.fly_attach(e, "deck", {})
			if main._should_bail(): return
			main.play_energy_attach_sfx()
	# Discard the rest of the looked-at cards.
	for c in look:
		deck.erase(c)
		await main.card_ops.send_to_discard(c, is_opponent, false)
	deck.shuffle()
	main.update_deck_icon(is_opponent)
	main.display_active_pokemon_energies(is_opponent)
	main.display_pokemon(is_opponent)
	main.update_discard_pile_display(is_opponent)
	await main.show_message("PEAL OF THUNDER!")
	if main._should_bail(): return

# CRUSH CHANCE (Tauros ex14-12): when you put Tauros from your hand onto your Bench, you may discard a
# Stadium card in play.
func trigger_ex14_crush_chance(tauros: card_object, is_opponent: bool) -> void:
	if main.current_stadium_card == null:
		return
	if is_power_blocked_by_status(tauros):
		return
	var do_it := true
	if not is_opponent:
		do_it = await main.trainer_effects.gym1_prompt_yes_no(tauros, "CRUSH CHANCE", "Discard " + main.current_stadium_card.metadata.get("name","") + " (the Stadium in play)?", "DISCARD", "NO")
		if main._should_bail(): return
	if not do_it:
		return
	await main.trainer_effects.remove_current_stadium("Crush Chance")
	if main._should_bail(): return
	await main.show_message("CRUSH CHANCE! THE STADIUM WAS DISCARDED!")
	if main._should_bail(): return

# TIME TRAVEL (Celebi Star ex14-100): if Celebi Star would be Knocked Out by damage from an opponent's attack,
# you may flip a coin.
func check_ex14_time_travel(pokemon: card_object, attacker: card_object, is_opp: bool) -> bool:
	if pokemon == null or attacker == null:
		return false
	if not pokemon.has_ability("Time Travel"):
		return false
	# Only when Knocked Out by damage from an OPPONENT's attack.
	if attacker.is_owner_opp(main) == is_opp:
		return false
	var do_it := true
	if not is_opp:
		do_it = await main.trainer_effects.gym1_prompt_yes_no(pokemon, "TIME TRAVEL", "Flip a coin to try to save " + pokemon.metadata.get("name","") + " from the Knock Out?", "FLIP", "NO")
		if main._should_bail(): return false
	if not do_it:
		return false
	var heads = await main.flip_coin(false, is_opp)
	if main._should_bail(): return false
	if not heads:
		await main.show_message("TIME TRAVEL! TAILS — " + pokemon.metadata.get("name","").to_upper() + " IS STILL KNOCKED OUT!")
		if main._should_bail(): return false
		return false
	# Heads: discard everything attached, then put Celebi Star on the bottom of the deck.
	var discard_pile = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var deck = main.opponent_deck if is_opp else main.player_deck
	for e in pokemon.attached_energies:
		e.current_location = "discard"
		discard_pile.append(e)
		await main.card_ops.fly_card(e, "attached", "discard", is_opp, -1, {})
	pokemon.attached_energies.clear()
	for pre in pokemon.attached_pre_evolutions:
		pre.current_location = "discard"
		discard_pile.append(pre)
		await main.card_ops.fly_card(pre, "attached", "discard", is_opp, -1, {})
	main.card_ops.release_special_forms(pokemon, is_opp, "discard")
	pokemon.attached_pre_evolutions.clear()
	for ac in pokemon.attached_cards:
		ac.current_location = "discard"
		discard_pile.append(ac)
		await main.card_ops.fly_card(ac, "attached", "discard", is_opp, -1, {})
	pokemon.attached_cards.clear()
	main.clear_all_statuses(pokemon, is_opp)
	pokemon.current_hp = pokemon.get_max_hp()
	pokemon.current_location = "deck"
	deck.append(pokemon)
	main.card_ops.fly_card(pokemon, "play", "deck", is_opp)
	main.update_discard_pile_display(is_opp)
	main.update_deck_icon(is_opp)
	await main.show_message("TIME TRAVEL! HEADS — " + pokemon.metadata.get("name","").to_upper() + " RETURNS TO THE BOTTOM OF THE DECK!")
	if main._should_bail(): return true
	return true

# ── ex14 passive-body helpers & damage hooks ──

# CURSED GLARE (Dusclops ex14-17): while Dusclops is a side's Active, the OPPOSING player can't attach any
# Special Energy (except Darkness and Metal Energy) from hand to their Active Pokemon.
func check_ex14_cursed_glare_blocks_energy(energy_card: card_object, target_pokemon: card_object) -> bool:
	if energy_card == null or target_pokemon == null:
		return false
	if "Special" not in energy_card.metadata.get("subtypes", []):
		return false
	if energy_card.metadata.get("name","") in ["Darkness Energy", "Metal Energy"]:
		return false
	var target_is_opp = target_pokemon.is_owner_opp(main)
	var target_active = main.opponent_active_pokemon if target_is_opp else main.player_active_pokemon
	if target_pokemon != target_active:
		return false
	var opp_active = main.player_active_pokemon if target_is_opp else main.opponent_active_pokemon
	return opp_active != null and opp_active.has_ability("Cursed Glare") and not is_power_blocked_by_status(opp_active)

# True while a Sceptile ex with Extra Liquid (ex14-96) is in play and usable (either side).
func is_ex14_extra_liquid_active() -> bool:
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.has_ability("Extra Liquid") and not is_power_blocked_by_status(p):
				return true
	return false


# INTIMIDATING ARMOR (Aggron ex ex14-89): the opposing Active Aggron ex prevents `card` (a Basic Pokemon)
# from attacking.
func check_ex14_intimidating_armor_blocks_attack(card: card_object) -> bool:
	if card == null:
		return false
	if "Basic" not in card.metadata.get("subtypes", []):
		return false
	var card_is_opp = card.is_owner_opp(main)
	var opp_active = main.player_active_pokemon if card_is_opp else main.opponent_active_pokemon
	return opp_active != null and opp_active.has_ability("Intimidating Armor") and not is_power_blocked_by_status(opp_active)

# STAR LIGHT (Jirachi ex ex14-94): while the opponent has any Pokemon-ex or Stage 2 Evolved Pokemon in
# play, Jirachi ex pays Colorless less to use Shield Beam or Super Psy Bolt.
func ex14_star_light_discount(pokemon: card_object, attack_name: String) -> int:
	if pokemon == null or not pokemon.has_ability("Star Light") or is_power_blocked_by_status(pokemon):
		return 0
	if attack_name.to_lower() not in ["shield beam", "super psy bolt"]:
		return 0
	var opp_is = not pokemon.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(opp_is):
		if main.is_ex_pokemon(p) or "Stage 2" in p.metadata.get("subtypes", []):
			return 1
	return 0

# DELTA PROTECTION (Camerupt ex14-3): damage from opponent's δ Pokemon reduced by 40 (after W/R).
func _hook_ex14_delta_protection(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if not defender.has_ability("Delta Protection") or is_power_blocked_by_status(defender): return damage
	if attacker.is_delta():
		var r = min(damage, 40)
		modifiers.append("DELTA PROTECTION -" + str(r))
		return damage - r
	return damage

# WATER PRESSURE (Blastoise ex14-14): while Blastoise's remaining HP is 40 or less, it does 40 more damage
# to the Defending Pokemon (before W/R).
func _hook_ex14_water_pressure(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if not attacker.has_ability("Water Pressure") or is_power_blocked_by_status(attacker): return damage
	if attacker.current_hp <= 40:
		modifiers.append("WATER PRESSURE +40")
		return damage + 40
	return damage

# HARD ROCK (Groudon ex ex14-93): while it has 1 Energy or less attached, damage to it is reduced by 20
# (after W/R).
func _hook_ex14_hard_rock(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if not defender.has_ability("Hard Rock") or is_power_blocked_by_status(defender): return damage
	if main.attack_effects.r4_energy_amount(defender) <= 1:
		var r = min(damage, 20)
		modifiers.append("HARD ROCK -" + str(r))
		return damage - r
	return damage

# OVERZEALOUS (Ludicolo δ ex14-6): if the opponent has any Pokemon-ex in play, each of Ludicolo's attacks
# does 30 more damage to the Defending Pokemon.
func _hook_ex14_overzealous(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or attacker == null: return damage
	if not attacker.has_ability("Overzealous") or is_power_blocked_by_status(attacker): return damage
	var opp_is = not attacker.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(opp_is):
		if main.is_ex_pokemon(p):
			modifiers.append("OVERZEALOUS +30")
			return damage + 30
	return damage

# FLUFFY FUR (Wigglytuff ex14-13): if Wigglytuff is Active and is damaged by an opponent's attack (even if
# Knocked Out), the Attacking Pokemon is now Asleep.
func check_ex14_fluffy_fur(defender: card_object, attacker: card_object, damage: int, is_def_opp: bool) -> void:
	if defender == null or attacker == null or damage <= 0: return
	if not defender.has_ability("Fluffy Fur") or is_power_blocked_by_status(defender): return
	var def_active = main.opponent_active_pokemon if is_def_opp else main.player_active_pokemon
	if defender != def_active: return
	if attacker.is_owner_opp(main) == is_def_opp: return   # only from an opponent's attack
	main.card_ops.apply_status(attacker, "Asleep", not is_def_opp)
	await main.show_message("FLUFFY FUR! " + attacker.metadata.get("name","").to_upper() + " IS NOW ASLEEP!")
	if main._should_bail(): return

# EXTRA NOISE (Exploud ex ex14-92): while Exploud ex is Active, put 1 damage counter on each of your
# opponent's Pokemon-ex between turns.
func check_ex14_extra_noise() -> void:
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if active == null or not active.has_ability("Extra Noise") or is_power_blocked_by_status(active):
			continue
		var opp_is = not side
		for p in main.card_ops.get_all_pokemon_in_play(opp_is):
			if main.is_ex_pokemon(p):
				p.current_hp = max(0, p.current_hp - 10)
				main.display_hp_circles_above_align(p, opp_is)
		main.display_pokemon(opp_is)
		await main.show_message("EXTRA NOISE! 1 DAMAGE COUNTER ON EACH OPPONENT'S POKEMON-EX!")
		if main._should_bail(): return
		await main.check_all_knockouts()
		if main._should_bail(): return

# DARK EYES (Shiftry ex ex14-97): after your opponent's Pokemon uses a Poke-Power, put 2 damage counters
# on that Pokemon.
func check_ex14_dark_eyes(power_user: card_object) -> void:
	if power_user == null: return
	var user_is_opp = power_user.is_owner_opp(main)
	# A Shiftry ex with Dark Eyes on the OPPOSING side reacts to this power use.
	for p in main.card_ops.get_all_pokemon_in_play(not user_is_opp):
		if p.has_ability("Dark Eyes") and not is_power_blocked_by_status(p):
			power_user.current_hp = max(0, power_user.current_hp - 20)
			main.display_hp_circles_above_align(power_user, user_is_opp)
			main.display_pokemon(user_is_opp)
			await main.show_message("DARK EYES! 2 DAMAGE COUNTERS ON " + power_user.metadata.get("name","").to_upper() + "!")
			if main._should_bail(): return
			await main.check_all_knockouts()
			return

func cpu_phase_ex14_powers() -> void:
	# Echo Draw (Swampert): always draw.
	var swampert = _find_cpu_pokemon_with_power("Echo Draw")
	if swampert != null and not swampert.power_used_this_turn and not _cpu_power_locked(swampert):
		await announce_cpu_power(swampert, "Echo Draw")
		if main._should_bail(): return
		await power_ex14_echo_draw(swampert)
		if main._should_bail(): return
	# Excavate (Sableye): dig for a better top card.
	var sableye = _find_cpu_pokemon_with_power("Excavate")
	if sableye != null and not sableye.power_used_this_turn and not _cpu_power_locked(sableye):
		await announce_cpu_power(sableye, "Excavate")
		if main._should_bail(): return
		await power_ex14_excavate(sableye)
		if main._should_bail(): return
	# Delta Sign (Fearow): fetch a δ Pokémon if the deck has one.
	var fearow = _find_cpu_pokemon_with_power("Delta Sign")
	if fearow != null and not fearow.power_used_this_turn and not _cpu_power_locked(fearow):
		if main.opponent_deck.any(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.is_delta()):
			await announce_cpu_power(fearow, "Delta Sign")
			if main._should_bail(): return
			await power_ex14_delta_sign(fearow)
			if main._should_bail(): return
	# Spike Storm (Cacturne δ): snipe a damaged Pokémon if Active.
	var cacturne = _find_cpu_pokemon_with_power("Spike Storm")
	if cacturne != null and cacturne == main.opponent_active_pokemon and not cacturne.power_used_this_turn and not _cpu_power_locked(cacturne):
		if main.card_ops.get_all_pokemon_in_play(false).any(func(c): return c.get_damage_counters() > 0):
			await announce_cpu_power(cacturne, "Spike Storm")
			if main._should_bail(): return
			await power_ex14_spike_storm(cacturne)
			if main._should_bail(): return
	# Delta Transport (Pelipper δ): only if the Active is a δ that would benefit from retreating for free.
	var pelipper = _find_cpu_pokemon_with_power("Delta Transport")
	if pelipper != null and pelipper != main.opponent_active_pokemon and not pelipper.power_used_this_turn and not _cpu_power_locked(pelipper):
		var oa = main.opponent_active_pokemon
		if oa != null and oa.is_delta() and not main.opponent_bench.is_empty() and main.attack_effects.r4_cpu_wants_self_switch(oa):
			await announce_cpu_power(pelipper, "Delta Transport")
			if main._should_bail(): return
			await power_ex14_delta_transport(pelipper)
			if main._should_bail(): return
	# Constrain (Delcatty ex): use it when the player is holding a large hand.
	var delcatty = _find_cpu_pokemon_with_power("Constrain")
	if delcatty != null and not delcatty.power_used_this_turn and not _cpu_power_locked(delcatty):
		if main.player_hand.size() > 6 and main.player_hand.size() - 6 >= main.opponent_hand.size() - 6:
			await announce_cpu_power(delcatty, "Constrain")
			if main._should_bail(): return
			await power_ex14_constrain(delcatty)
			if main._should_bail(): return

# ══════════════════════════════════════════════════════════════════════════════════════════════
# EX15 (EX Dragon Frontiers) — Poké-Powers, Poké-Bodies, and their hooks
# ══════════════════════════════════════════════════════════════════════════════════════════════

func _register_ex15_powers() -> void:
	_power_dispatch["Invitation"]         = func(p): await power_ex15_invitation(p)
	_power_dispatch["Volunteer"]          = func(p): await power_ex15_volunteer(p)
	_power_dispatch["Dozing"]             = func(p): await power_ex15_dozing(p)
	_power_dispatch["Power Circulation"]  = func(p): await power_ex15_power_circulation(p)
	_power_dispatch["Power of Evolution"] = func(p): await power_ex15_power_of_evolution(p)
	_power_dispatch["Extra Boost"]        = func(p): await power_ex15_extra_boost(p)
	_power_dispatch["Imprison"]           = func(p): await power_ex15_imprison(p)
	_power_dispatch["Fellow Boost"]       = func(p): await power_ex15_fellow_boost(p)
	_power_dispatch["Type Shift"]         = func(p): await power_ex15_type_shift(p)
	_power_dispatch["Sharing"]            = func(p): await power_ex15_sharing(p)

func _ex15_is_basic_energy(c: card_object) -> bool:
	return c.metadata.get("supertype","") == "Energy" and "Basic" in c.metadata.get("subtypes", [])

# ── Holon Legacy / Holon Veil / Rage Aura helpers ─────────────────────────────────

# EX15 Holon Legacy (ex15-74 Stadium): each Pokémon that has δ on its card (both sides) has no Weakness
# and can't use any Poké-Powers.
func is_ex15_holon_legacy_active() -> bool:
	return main.current_stadium_card != null and main.current_stadium_card.uid.to_lower() == "ex15-74"

# EX15 Holon Veil (Ampharos δ ex15-1): while an Ampharos with this Body is in play on a side, treat every
# Basic Pokémon and Evolution card in that side's deck, hand, discard pile, and play as a Pokémon that has
# δ on its card.
func _ex15_holon_veil_active(is_opp: bool) -> bool:
	if is_toxic_gas_active() or main.goop_gas_active or is_cessation_crystal_active():
		return false
	for p in main.card_ops.get_all_pokemon_in_play(is_opp):
		if p.has_ability("Holon Veil"):
			return true
	return false

func refresh_holon_veil() -> void:
	for is_opp in [false, true]:
		var active_veil = _ex15_holon_veil_active(is_opp)
		var zones: Array = []
		if is_opp:
			zones = [main.opponent_deck, main.opponent_hand, main.opponent_discard_pile, main.opponent_bench]
		else:
			zones = [main.player_deck, main.player_hand, main.player_discard_pile, main.player_bench]
		for zone in zones:
			for c in zone:
				if c.metadata.get("supertype","") == "Pokémon":
					c.granted_delta = active_veil
		var act = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
		if act != null and act.metadata.get("supertype","") == "Pokémon":
			act.granted_delta = active_veil

# EX15 Rage Aura (Rayquaza ex δ ex15-97): if you have more Prize cards left than your opponent, ignore all
# Colorless Energy needed to use Rayquaza ex's Special Circuit and Sky-high Claws attacks.
func ex15_rage_aura_ignores_colorless(pokemon: card_object, attack_name: String) -> bool:
	if pokemon == null or not pokemon.has_ability("Rage Aura") or is_power_blocked_by_status(pokemon):
		return false
	if attack_name not in ["Special Circuit", "Sky-high Claws"]:
		return false
	var is_opp = pokemon.is_owner_opp(main)
	var my_prizes = (main.opponent_prize_cards if is_opp else main.player_prize_cards).size()
	var opp_prizes = (main.player_prize_cards if is_opp else main.opponent_prize_cards).size()
	return my_prizes > opp_prizes

# ── Passive Poké-Body damage hooks ────────────────────────────────────────────────

# BATTLE AURA (Feraligatr δ ex15-2): each of your Pokémon that has δ on its card does 10 more damage to
# the Defending Pokémon (before W/R).
func _hook_ex15_battle_aura(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if not attacker.is_delta(): return damage
	var bonus = 0
	for p in main.card_ops.get_all_pokemon_in_play(attacker.is_owner_opp(main)):
		if p.has_ability("Battle Aura") and not is_power_blocked_by_status(p):
			bonus += 10
	if bonus > 0:
		modifiers.append("BATTLE AURA +" + str(bonus))
		return damage + bonus
	return damage

# EXTRA FEATHER (Xatu δ ex15-25): each of your Stage 2 Pokémon-ex does 10 more damage to the Defending
# Pokémon (before W/R).
func _hook_ex15_extra_feather(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or attacker == null: return damage
	if not ("Stage 2" in attacker.metadata.get("subtypes", []) and main.is_ex_pokemon(attacker)): return damage
	var bonus = 0
	for p in main.card_ops.get_all_pokemon_in_play(attacker.is_owner_opp(main)):
		if p.has_ability("Extra Feather") and not is_power_blocked_by_status(p):
			bonus += 10
	if bonus > 0:
		modifiers.append("EXTRA FEATHER +" + str(bonus))
		return damage + bonus
	return damage

# ARMOR (Pinsir δ ex15-9): if your opponent has 5 or more cards in hand, damage to Pinsir is reduced by
# 30 (after W/R).
func _hook_ex15_armor(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if not defender.has_ability("Armor") or is_power_blocked_by_status(defender): return damage
	var def_is_opp = defender.is_owner_opp(main)
	var opp_hand = main.player_hand if def_is_opp else main.opponent_hand
	if opp_hand.size() >= 5:
		var r = min(damage, 30)
		modifiers.append("ARMOR -" + str(r))
		return damage - r
	return damage

# EXTRA SMOKE (Kingdra ex δ ex15-94): any damage done to your Stage 2 Pokémon-ex by your opponent's
# attacks is reduced by 10 (before W/R).
func _hook_ex15_extra_smoke(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:

	if not _pre_wr_pass: return damage
	if damage <= 0 or defender == null: return damage
	if not ("Stage 2" in defender.metadata.get("subtypes", []) and main.is_ex_pokemon(defender)): return damage
	for p in main.card_ops.get_all_pokemon_in_play(defender.is_owner_opp(main)):
		if p.has_ability("Extra Smoke") and not is_power_blocked_by_status(p):
			var r = min(damage, 10)
			modifiers.append("EXTRA SMOKE -" + str(r))
			return damage - r
	return damage

# ── Between-turns Poké-Bodies ─────────────────────────────────────────────────────

# BEDHEAD (Snorlax δ ex15-10): as long as Snorlax remains Asleep between turns, put 2 damage counters on
# 1 of the Defending Pokémon.
func check_ex15_bedhead() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	for side in [false, true]:
		for snorlax in main.card_ops.get_all_pokemon_in_play(side):
			if not snorlax.has_ability("Bedhead"): continue
			if snorlax.special_condition != "Asleep": continue
			var targets = main.card_ops.get_defending_pokemon(side)
			if targets.is_empty(): continue
			var t = targets[0]
			if t == null or t.current_hp <= 0: continue
			t.current_hp = max(0, t.current_hp - 20)
			main.display_hp_circles_above_align(t, not side)
			main.display_pokemon(not side)
			await main.show_message("BEDHEAD! 2 DAMAGE COUNTERS ON " + t.metadata.get("name","").to_upper() + "!")
			if main._should_bail(): return
			await main.check_all_knockouts()
			if main._should_bail(): return

# SAND DAMAGE (Flygon ex δ ex15-92): while Flygon ex is your Active Pokémon, put 1 damage counter on each
# of your opponent's Benched Basic Pokémon between turns.
func check_ex15_sand_damage() -> void:
	if is_toxic_gas_active() or main.goop_gas_active: return
	for side in [false, true]:
		var active = main.opponent_active_pokemon if side else main.player_active_pokemon
		if active == null or not active.has_ability("Sand Damage") or is_power_blocked_by_status(active): continue
		var opp_is = not side
		var opp_bench = main.opponent_bench if opp_is else main.player_bench
		var hit_any = false
		for p in opp_bench:
			# A Poké-Body placing damage counters bypasses attack-damage prevention (like Extra Noise).
			if "Basic" in p.metadata.get("subtypes", []) and p.current_hp > 0:
				p.current_hp = max(0, p.current_hp - 10)
				main.display_hp_circles_above_align(p, opp_is)
				hit_any = true
		if hit_any:
			main.display_pokemon(opp_is)
			await main.show_message("SAND DAMAGE! 1 DAMAGE COUNTER ON EACH OPPONENT'S BENCHED BASIC POKEMON!")
			if main._should_bail(): return
			await main.check_all_knockouts()
			if main._should_bail(): return

# ── Active Poké-Powers ────────────────────────────────────────────────────────────

# INVITATION (Nidoqueen δ ex15-7): once per turn, search your deck for a Basic Pokémon or Evolution card
# and put it into your hand.
func power_ex15_invitation(nidoqueen: card_object) -> void:
	var is_opp = nidoqueen.is_owner_opp(main)
	if not await _ex11_power_ready(nidoqueen, "Invitation"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	if not deck.any(func(c): return c.metadata.get("supertype","") == "Pokémon"):
		await main.show_message("NO POKÉMON IN YOUR DECK!")
		if main._should_bail(): return
		return
	nidoqueen.power_used_this_turn = true
	await main.card_ops.search_deck_to_hand(is_opp, func(c): return c.metadata.get("supertype","") == "Pokémon", "INVITATION: CHOOSE A BASIC POKÉMON OR EVOLUTION CARD", 1)
	if main._should_bail(): return
	await main.show_message("INVITATION!")
	if main._should_bail(): return

# DOZING (Snorlax δ ex15-10): once per turn, if Snorlax is your Active, remove 2 damage counters from it
# and it is now Asleep.
func power_ex15_dozing(snorlax: card_object) -> void:
	var is_opp = snorlax.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if snorlax != my_active:
		if not is_opp:
			await main.show_message("DOZING CAN ONLY BE USED WHILE SNORLAX IS ACTIVE!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(snorlax, "Dozing"):
		if main._should_bail(): return
		return
	snorlax.power_used_this_turn = true
	await main.card_ops.heal_pokemon(snorlax, 20, is_opp)
	if main._should_bail(): return
	main.card_ops.apply_status(snorlax, "Asleep", is_opp)
	main.update_status_icons(snorlax, is_opp)
	await main.show_message("DOZING! SNORLAX HEALED 20 AND IS NOW ASLEEP!")
	if main._should_bail(): return

# POWER CIRCULATION (Mantine δ ex15-20): once per turn, search your discard pile for a basic Energy card
# and put it on top of your deck; if you do, put 1 damage counter on Mantine.
func power_ex15_power_circulation(mantine: card_object) -> void:
	var is_opp = mantine.is_owner_opp(main)
	if not await _ex11_power_ready(mantine, "Power Circulation"):
		if main._should_bail(): return
		return
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	var deck = main.opponent_deck if is_opp else main.player_deck
	var pool = discard.filter(func(c): return _ex15_is_basic_energy(c))
	if pool.is_empty():
		await main.show_message("NO BASIC ENERGY IN YOUR DISCARD PILE!")
		if main._should_bail(): return
		return
	mantine.power_used_this_turn = true
	var e: card_object = main.cpu_ai.cpu_pick_best_keep(pool) if is_opp else await main.card_ops.choose_card(pool, false, "POWER CIRCULATION", "Choose a basic Energy to put on top of your deck", "SELECT", false, Callable(), true)
	if main._should_bail(): return
	if e == null: e = pool[0]
	discard.erase(e)
	e.current_location = "deck"
	deck.push_front(e)
	await main.card_ops.fly_card(e, "discard", "deck", is_opp, -1, {})
	mantine.current_hp = max(0, mantine.current_hp - 10)
	main.update_discard_pile_display(is_opp)
	main.update_deck_icon(is_opp)
	main.display_hp_circles_above_align(mantine, is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("POWER CIRCULATION! PUT " + e.metadata.get("name","").to_upper() + " ON TOP OF YOUR DECK!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# POWER OF EVOLUTION (Electabuzz δ ex15-29): once per turn, if Electabuzz is an Evolved Pokémon, draw a
# card from the bottom of your deck.
func power_ex15_power_of_evolution(electabuzz: card_object) -> void:
	var is_opp = electabuzz.is_owner_opp(main)
	if electabuzz.attached_pre_evolutions.is_empty():
		if not is_opp:
			await main.show_message("POWER OF EVOLUTION CAN ONLY BE USED WHILE ELECTABUZZ IS EVOLVED!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(electabuzz, "Power of Evolution"):
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var hand = main.opponent_hand if is_opp else main.player_hand
	if deck.is_empty():
		await main.show_message("YOUR DECK IS EMPTY!")
		if main._should_bail(): return
		return
	electabuzz.power_used_this_turn = true
	var c: card_object = deck.pop_back()
	c.current_location = "hand"
	hand.append(c)
	await main.card_ops.fly_card(c, "deck", "hand", is_opp, -1, {})
	main.refresh_hand_display(is_opp)
	main.update_deck_icon(is_opp)
	await main.show_message("POWER OF EVOLUTION! DREW A CARD FROM THE BOTTOM OF YOUR DECK!")
	if main._should_bail(): return

# EXTRA BOOST (Altaria ex δ ex15-90): once per turn, attach a basic Energy card from your hand to 1 of your
# Stage 2 Pokémon-ex.
func power_ex15_extra_boost(altaria: card_object) -> void:
	var is_opp = altaria.is_owner_opp(main)
	if not await _ex11_power_ready(altaria, "Extra Boost"):
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opp else main.player_hand
	var energy_pool = hand.filter(func(c): return _ex15_is_basic_energy(c))
	var targets = main.card_ops.get_all_pokemon_in_play(is_opp).filter(func(p): return "Stage 2" in p.metadata.get("subtypes", []) and main.is_ex_pokemon(p))
	if energy_pool.is_empty():
		await main.show_message("NO BASIC ENERGY IN YOUR HAND!")
		if main._should_bail(): return
		return
	if targets.is_empty():
		await main.show_message("NO STAGE 2 POKÉMON-ex TO ATTACH ENERGY TO!")
		if main._should_bail(): return
		return
	var energy: card_object = null
	var target: card_object = null
	if is_opp:
		energy = main.cpu_ai.cpu_pick_best_keep(energy_pool)
		target = main.cpu_ai.cpu_pick_benefit_recipient(targets, "energy", energy)
		if target == null: target = targets[0]
	else:
		energy = energy_pool[0] if energy_pool.size() == 1 else await main.card_ops.choose_card(energy_pool, false, "EXTRA BOOST", "Choose a basic Energy to attach", "SELECT", true)
		if main._should_bail(): return
		if energy == null: return
		target = targets[0] if targets.size() == 1 else await main.card_ops.choose_card(targets, false, "EXTRA BOOST", "Attach it to which Stage 2 Pokémon-ex?", "ATTACH", true)
		if main._should_bail(): return
		if target == null: return
	altaria.power_used_this_turn = true
	var _atr_18916: Dictionary = main.card_ops.capture_rect_any(energy)
	hand.erase(energy)
	energy.current_location = "active" if target == (main.opponent_active_pokemon if is_opp else main.player_active_pokemon) else "bench"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "hand", _atr_18916)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.refresh_hand_display(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("EXTRA BOOST! ATTACHED " + energy.metadata.get("name","").to_upper() + " TO " + target.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return

# IMPRISON (Gardevoir ex δ ex15-93): once per turn, if Gardevoir ex is your Active, put an Imprison marker on
# 1 of your opponent's Pokémon.
func power_ex15_imprison(gardevoir: card_object) -> void:
	var is_opp = gardevoir.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if gardevoir != my_active:
		if not is_opp:
			await main.show_message("IMPRISON CAN ONLY BE USED WHILE GARDEVOIR ex IS ACTIVE!")
			if main._should_bail(): return
		return
	if not await _ex11_power_ready(gardevoir, "Imprison"):
		if main._should_bail(): return
		return
	var pool = main.card_ops.get_all_pokemon_in_play(not is_opp)
	if pool.is_empty():
		await main.show_message("NO OPPONENT POKÉMON!")
		if main._should_bail(): return
		return
	gardevoir.power_used_this_turn = true
	var target: card_object = null
	if is_opp:
		# CPU: prefer a Pokémon that actually has a Power/Body (worth locking); else the Active.
		for p in pool:
			if not p.metadata.get("abilities", []).is_empty():
				target = p
				break
		if target == null: target = main.player_active_pokemon if main.player_active_pokemon != null else pool[0]
	else:
		target = await main.card_ops.choose_card(pool, false, "IMPRISON", "Put an Imprison marker on which opponent's Pokémon?", "SELECT", false)
		if main._should_bail(): return
		if target == null: target = pool[0]
	target.imprison_markers += 1
	main.display_pokemon(not is_opp)
	await main.show_message("IMPRISON! " + target.metadata.get("name","").to_upper() + " CAN'T USE POKÉ-POWERS OR POKÉ-BODIES!")
	if main._should_bail(): return

# FELLOW BOOST (Latias ex δ ex15-95): once per turn, attach a basic Energy card from your hand to your Latias,
# Latias ex, Latios, or Latios ex; if you do, your turn ends.
func power_ex15_fellow_boost(latias: card_object) -> void:
	var is_opp = latias.is_owner_opp(main)
	if not await _ex11_power_ready(latias, "Fellow Boost"):
		if main._should_bail(): return
		return
	var hand = main.opponent_hand if is_opp else main.player_hand
	var energy_pool = hand.filter(func(c): return _ex15_is_basic_energy(c))
	var targets = main.card_ops.get_all_pokemon_in_play(is_opp).filter(func(p): return "Latias" in p.metadata.get("name","") or "Latios" in p.metadata.get("name",""))
	if energy_pool.is_empty():
		await main.show_message("NO BASIC ENERGY IN YOUR HAND!")
		if main._should_bail(): return
		return
	if targets.is_empty():
		await main.show_message("NO LATIAS OR LATIOS TO ATTACH ENERGY TO!")
		if main._should_bail(): return
		return
	var energy: card_object = null
	var target: card_object = null
	if is_opp:
		energy = main.cpu_ai.cpu_pick_best_keep(energy_pool)
		target = main.cpu_ai.cpu_pick_benefit_recipient(targets, "energy", energy)
		if target == null: target = targets[0]
	else:
		energy = energy_pool[0] if energy_pool.size() == 1 else await main.card_ops.choose_card(energy_pool, false, "FELLOW BOOST", "Choose a basic Energy to attach (your turn will end)", "SELECT", true)
		if main._should_bail(): return
		if energy == null: return
		target = targets[0] if targets.size() == 1 else await main.card_ops.choose_card(targets, false, "FELLOW BOOST", "Attach it to which Latias/Latios?", "ATTACH", true)
		if main._should_bail(): return
		if target == null: return
	latias.power_used_this_turn = true
	var _atr_18995: Dictionary = main.card_ops.capture_rect_any(energy)
	hand.erase(energy)
	energy.current_location = "active" if target == (main.opponent_active_pokemon if is_opp else main.player_active_pokemon) else "bench"
	target.attached_energies.append(energy)
	await main.card_ops.fly_attach(energy, "hand", _atr_18995)
	if main._should_bail(): return
	main.play_energy_attach_sfx()
	main.refresh_hand_display(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_pokemon(is_opp)
	await main.show_message("FELLOW BOOST! ATTACHED " + energy.metadata.get("name","").to_upper() + " — YOUR TURN ENDS!")
	if main._should_bail(): return
	if not is_opp:
		await main.get_tree().create_timer(GameState.match_time(0.4)).timeout
		main.player_end_turn_checks()
	else:
		main.opponent_turn_force_end = true

# TYPE SHIFT (Salamence ex δ ex15-98): once per turn, Salamence ex's type is Fire until the end of your
# turn.
func power_ex15_type_shift(salamence: card_object) -> void:
	var is_opp = salamence.is_owner_opp(main)
	if not await _ex11_power_ready(salamence, "Type Shift"):
		if main._should_bail(): return
		return
	# The target type is stated in the ability text ("...type is Fire until..." for ex15 Salamence ex;
	# "...type is Fighting until..." for ex16 Claydol ex).
	var target_type = "Fire"
	var ab_text = ""
	for ab in salamence.metadata.get("abilities", []):
		if ab.get("name","") == "Type Shift":
			ab_text = ab.get("text","").to_lower()
			break
	for t in ["Grass", "Fire", "Water", "Lightning", "Psychic", "Fighting", "Darkness", "Metal", "Colorless"]:
		if ("type is " + t.to_lower()) in ab_text:
			target_type = t
			break
	salamence.power_used_this_turn = true
	salamence.set_effect("ex2_type_override", "end_of_own_turn", target_type)
	main.display_pokemon(is_opp)
	await main.show_message("TYPE SHIFT! " + salamence.metadata.get("name","").to_upper() + " IS NOW " + target_type.to_upper() + " TYPE UNTIL THE END OF YOUR TURN!")
	if main._should_bail(): return

# SHARING (Milotic δ ex15-5): once per turn, look at your opponent's hand; you may use the effect of a
# Supporter card you find there (it stays in your opponent's hand).
func power_ex15_sharing(milotic: card_object) -> void:
	var is_opp = milotic.is_owner_opp(main)
	for p in main.card_ops.get_all_pokemon_in_play(is_opp):
		if p != milotic and p.has_ability("Sharing") and p.power_used_this_turn:
			if not is_opp:
				await main.show_message("YOU'VE ALREADY USED SHARING THIS TURN!")
				if main._should_bail(): return
			return
	if not await _ex11_power_ready(milotic, "Sharing"):
		if main._should_bail(): return
		return
	var opp_hand = main.player_hand if is_opp else main.opponent_hand
	await main.attack_effects._reveal_opp_hand(is_opp, "SHARING")
	if main._should_bail(): return
	var supporters = opp_hand.filter(func(c): return c.metadata.get("supertype","") == "Trainer" and "Supporter" in c.metadata.get("subtypes", []))
	if supporters.is_empty():
		await main.show_message("SHARING: YOUR OPPONENT HAS NO SUPPORTER CARDS IN HAND!")
		if main._should_bail(): return
		return
	milotic.power_used_this_turn = true
	var chosen: card_object = null
	if is_opp:
		# Copy the most valuable Supporter effect available.
		chosen = supporters[0]
		for c in supporters:
			if main.cpu_ai.cpu_score_trainer_card(c) > main.cpu_ai.cpu_score_trainer_card(chosen): chosen = c
	else:
		chosen = supporters[0] if supporters.size() == 1 else await main.card_ops.choose_card(supporters, false, "SHARING", "Use which Supporter's effect? (it stays in your opponent's hand)", "USE", true, Callable(), true)
		if main._should_bail(): return
		if chosen == null: return
	await main.show_message("SHARING! USING THE EFFECT OF " + chosen.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.trainer_effects.resolve_standard_trainer(chosen, is_opp)
	if main._should_bail(): return

# VOLUNTEER (Ninetales δ ex15-8): once per turn, remove 4 damage counters from Ninetales and discard
# Ninetales from Vulpix; then search your deck for Ninetales or Ninetales ex and put it onto Vulpix (this
# counts as evolving Vulpix).
func power_ex15_volunteer(ninetales: card_object) -> void:
	var is_opp = ninetales.is_owner_opp(main)
	if not await _ex11_power_ready(ninetales, "Volunteer"):
		if main._should_bail(): return
		return
	if ninetales.attached_pre_evolutions.is_empty():
		await main.show_message("VOLUNTEER NEEDS A VULPIX UNDER NINETALES!")
		if main._should_bail(): return
		return
	var deck = main.opponent_deck if is_opp else main.player_deck
	var pool = deck.filter(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","").begins_with("Ninetales") and c != ninetales)
	if pool.is_empty():
		await main.show_message("NO NINETALES IN YOUR DECK!")
		if main._should_bail(): return
		return
	if not is_opp:
		var yes = await main.trainer_effects.gym1_prompt_yes_no(ninetales, "VOLUNTEER", "Discard Ninetales and put a Ninetales from your deck onto Vulpix?", "YES", "NO")
		if main._should_bail(): return
		if not yes: return
	ninetales.power_used_this_turn = true
	# Choose the replacement (CPU prefers Ninetales ex).
	var new_top: card_object = null
	if is_opp:
		for c in pool:
			if main.is_ex_pokemon(c): new_top = c; break
		if new_top == null: new_top = pool[0]
	else:
		new_top = pool[0] if pool.size() == 1 else await main.card_ops.choose_card(pool, false, "VOLUNTEER", "Put which Pokémon onto Vulpix?", "EVOLVE", false, Callable(), true)
		if main._should_bail(): return
		if new_top == null: new_top = pool[0]
	# Remove 4 damage counters first.
	await main.card_ops.heal_pokemon(ninetales, 40, is_opp)
	if main._should_bail(): return
	# Carry damage and all attachments from the old Ninetales onto the new one; discard the old top card.
	var damage_taken = max(0, ninetales.get_max_hp() - ninetales.current_hp)
	new_top.attached_energies = ninetales.attached_energies.duplicate()
	new_top.attached_cards = ninetales.attached_cards.duplicate()
	new_top.attached_pre_evolutions = ninetales.attached_pre_evolutions.duplicate()
	new_top.special_condition = ninetales.special_condition
	new_top.is_poisoned = ninetales.is_poisoned
	new_top.is_burned = ninetales.is_burned
	new_top.placed_on_field_this_turn = true
	ninetales.attached_energies = []
	ninetales.attached_cards = []
	ninetales.attached_pre_evolutions = []
	# Swap the object in play.
	var active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	var bench = main.opponent_bench if is_opp else main.player_bench
	if ninetales == active:
		if is_opp: main.opponent_active_pokemon = new_top
		else: main.player_active_pokemon = new_top
		new_top.current_location = "active"
	else:
		var idx = bench.find(ninetales)
		if idx != -1:
			bench[idx] = new_top
		new_top.current_location = "bench"
	deck.erase(new_top)
	# Old Ninetales top card goes to discard (its attachments already moved to new_top).
	ninetales.current_location = "discard"
	var discard = main.opponent_discard_pile if is_opp else main.player_discard_pile
	discard.append(ninetales)
	main.card_ops.fly_card(ninetales, "play", "discard", is_opp)
	new_top.current_hp = max(0, new_top.get_max_hp() - damage_taken)
	deck.shuffle()
	main.update_deck_icon(is_opp)
	main.update_discard_pile_display(is_opp)
	main.display_pokemon(is_opp)
	main.display_active_pokemon_energies(is_opp)
	main.display_hp_circles_above_align(new_top, is_opp)
	refresh_holon_veil()
	await main.show_message("VOLUNTEER! PUT " + new_top.metadata.get("name","").to_upper() + " ONTO VULPIX!")
	if main._should_bail(): return

# ── On-evolve (evolve-from-hand) Poké-Powers ──────────────────────────────────────

# EVOLUTIONARY CALL (Meganium δ ex15-4): when you play Meganium to evolve, you may search your deck for up
# to 3 Basic Pokémon and/or Evolution cards and put them into your hand.
func trigger_ex15_evolutionary_call(meganium: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(meganium): return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if not deck.any(func(c): return c.metadata.get("supertype","") == "Pokémon"): return
	if not is_opponent:
		var yes = await main.trainer_effects.gym1_prompt_yes_no(meganium, "EVOLUTIONARY CALL", "Search your deck for up to 3 Basic Pokémon or Evolution cards?", "SEARCH", "NO")
		if main._should_bail(): return
		if not yes: return
	await main.card_ops.search_deck_to_hand(is_opponent, func(c): return c.metadata.get("supertype","") == "Pokémon", "EVOLUTIONARY CALL: CHOOSE UP TO 3 BASIC POKÉMON OR EVOLUTION CARDS", 3)
	if main._should_bail(): return
	await main.show_message("EVOLUTIONARY CALL!")
	if main._should_bail(): return

# PROWL (Ledian δ ex15-18): when you play Ledian to evolve, you may search your deck for any 1 card and put
# it into your hand.
func trigger_ex15_prowl(ledian: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(ledian): return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	if deck.is_empty(): return
	if not is_opponent:
		var yes = await main.trainer_effects.gym1_prompt_yes_no(ledian, "PROWL", "Search your deck for any 1 card?", "SEARCH", "NO")
		if main._should_bail(): return
		if not yes: return
	await main.card_ops.search_deck_to_hand(is_opponent, func(c): return true, "PROWL: CHOOSE ANY 1 CARD", 1)
	if main._should_bail(): return
	await main.show_message("PROWL!")
	if main._should_bail(): return

# DIG UP (Quagsire δ ex15-21): when you play Quagsire to evolve, you may search your discard pile for up to
# 2 Pokémon Tool cards and put them into your hand.
func trigger_ex15_dig_up(quagsire: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(quagsire): return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	if not discard.any(func(c): return "Pokémon Tool" in c.metadata.get("subtypes", [])): return
	var du_picks: Array = []
	if not is_opponent:
		du_picks = await main.card_ops.prompt_select_cards(discard.filter(func(c): return "Pokémon Tool" in c.metadata.get("subtypes", [])),
			0, 2, "DIG UP", "Choose up to 2 Pokémon Tools to put into your hand", "TAKE")
		if main._should_bail(): return
		if du_picks.is_empty(): return
	for i in range(2):
		var tools = discard.filter(func(c): return "Pokémon Tool" in c.metadata.get("subtypes", []))
		if tools.is_empty(): break
		var chosen: card_object = null
		if is_opponent:
			chosen = main.cpu_ai.cpu_pick_best_keep(tools)
		else:
			if i >= du_picks.size(): break
			chosen = du_picks[i]
		await main.card_ops.recover_to_hand(chosen, is_opponent)
		if main._should_bail(): return
	await main.show_message("DIG UP!")
	if main._should_bail(): return

# ── On-bench (put-from-hand) Poké-Power ───────────────────────────────────────────

# TROPICAL HEAL (Tropius δ ex15-23): when you put Tropius onto your Bench from your hand, you may remove all
# Special Conditions, Imprison markers, and Shock-wave markers from your Pokémon.
func trigger_ex15_tropical_heal(tropius: card_object, is_opponent: bool) -> void:
	if is_power_blocked_by_status(tropius): return
	if not main.card_ops.get_all_pokemon_in_play(is_opponent).any(func(p): return p.special_condition != "" or p.is_poisoned or p.is_burned or p.imprison_markers > 0 or p.shockwave_markers > 0):
		return
	if not is_opponent:
		var yes = await main.trainer_effects.gym1_prompt_yes_no(tropius, "TROPICAL HEAL", "Remove all Special Conditions and Imprison/Shock-wave markers from your Pokémon?", "YES", "NO")
		if main._should_bail(): return
		if not yes: return
	for p in main.card_ops.get_all_pokemon_in_play(is_opponent):
		main.card_ops.clear_statuses(p, is_opponent)
		p.imprison_markers = 0
		p.shockwave_markers = 0
		main.update_status_icons(p, is_opponent)
	main.display_pokemon(is_opponent)
	await main.show_message("TROPICAL HEAL! REMOVED ALL SPECIAL CONDITIONS AND MARKERS FROM YOUR POKÉMON!")
	if main._should_bail(): return

# ── CPU activation of the beneficial ex15 active powers ───────────────────────────

func cpu_phase_ex15_powers() -> void:
	# Invitation (Nidoqueen δ): fetch a Pokémon if the deck has one.
	var nidoqueen = _find_cpu_pokemon_with_power("Invitation")
	if nidoqueen != null and not nidoqueen.power_used_this_turn and not _cpu_power_locked(nidoqueen):
		if main.opponent_deck.any(func(c): return c.metadata.get("supertype","") == "Pokémon"):
			await announce_cpu_power(nidoqueen, "Invitation")
			if main._should_bail(): return
			await power_ex15_invitation(nidoqueen)
			if main._should_bail(): return
	# Power of Evolution (Electabuzz δ): draw if Evolved.
	var electabuzz = _find_cpu_pokemon_with_power("Power of Evolution")
	if electabuzz != null and not electabuzz.attached_pre_evolutions.is_empty() and not electabuzz.power_used_this_turn and not _cpu_power_locked(electabuzz):
		await announce_cpu_power(electabuzz, "Power of Evolution")
		if main._should_bail(): return
		await power_ex15_power_of_evolution(electabuzz)
		if main._should_bail(): return
	# Power Circulation (Mantine δ): recycle a basic Energy back onto the deck (only if healthy enough).
	var mantine = _find_cpu_pokemon_with_power("Power Circulation")
	if mantine != null and mantine.current_hp > 10 + PSY_SHADOW_CPU_HP_MARGIN and not mantine.power_used_this_turn and not _cpu_power_locked(mantine):
		if main.opponent_discard_pile.any(func(c): return _ex15_is_basic_energy(c)):
			await announce_cpu_power(mantine, "Power Circulation")
			if main._should_bail(): return
			await power_ex15_power_circulation(mantine)
			if main._should_bail(): return
	# Extra Boost (Altaria ex δ): attach a basic Energy to a Stage 2 Pokémon-ex.
	var altaria = _find_cpu_pokemon_with_power("Extra Boost")
	if altaria != null and not altaria.power_used_this_turn and not _cpu_power_locked(altaria):
		var has_energy = main.opponent_hand.any(func(c): return _ex15_is_basic_energy(c))
		var has_target = main.card_ops.get_all_pokemon_in_play(true).any(func(p): return "Stage 2" in p.metadata.get("subtypes", []) and main.is_ex_pokemon(p))
		if has_energy and has_target:
			await announce_cpu_power(altaria, "Extra Boost")
			if main._should_bail(): return
			await power_ex15_extra_boost(altaria)
			if main._should_bail(): return
	# Imprison (Gardevoir ex δ): lock down a player Pokémon that has a Power/Body.
	var gardevoir = _find_cpu_pokemon_with_power("Imprison")
	if gardevoir != null and gardevoir == main.opponent_active_pokemon and not gardevoir.power_used_this_turn and not _cpu_power_locked(gardevoir):
		if main.card_ops.get_all_pokemon_in_play(false).any(func(p): return not p.metadata.get("abilities", []).is_empty() and p.imprison_markers == 0):
			await announce_cpu_power(gardevoir, "Imprison")
			if main._should_bail(): return
			await power_ex15_imprison(gardevoir)
			if main._should_bail(): return
	# Trade the attack for 2 counters of healing when Snorlax can't attack this turn anyway, or is about to be Knocked
	# Out and the heal takes it out of range.
	var snorlax = main.opponent_active_pokemon
	if snorlax != null and snorlax.has_ability("Dozing") and not snorlax.power_used_this_turn and not _cpu_power_locked(snorlax) and snorlax.get_damage_counters() >= 2:
		var dz_threat = main.cpu_ai.evaluate_ko_threats()
		if _r4_min_unmet(snorlax) > 0 or dz_threat.get("cpu_active_potential_ko", false):
			await announce_cpu_power(snorlax, "Dozing")
			if main._should_bail(): return
			await power_ex15_dozing(snorlax)
			if main._should_bail(): return
	# Volunteer (Ninetales δ): upgrade to Ninetales ex if it is in the deck.
	var ninetales = _find_cpu_pokemon_with_power("Volunteer")
	if ninetales != null and not ninetales.attached_pre_evolutions.is_empty() and not ninetales.power_used_this_turn and not _cpu_power_locked(ninetales):
		if main.opponent_deck.any(func(c): return c.metadata.get("supertype","") == "Pokémon" and c.metadata.get("name","").begins_with("Ninetales") and main.is_ex_pokemon(c)):
			await announce_cpu_power(ninetales, "Volunteer")
			if main._should_bail(): return
			await power_ex15_volunteer(ninetales)
			if main._should_bail(): return

######################################################################################################################################################
############################################ EX16 (EX POWER KEEPERS) POWERS & BODIES ################################################################
######################################################################################################################################################
# Final ex-series set.
func _register_ex16_powers() -> void:
	_power_dispatch["Magnetic Redraw"]  = func(p): await power_ex16_magnetic_redraw(p)
	_power_dispatch["Poison Structure"] = func(p): await power_ex16_poison_structure(p)

# MAGNETIC REDRAW (Metagross ex ex16-95): once during your turn (before your attack), if Metagross ex is
# your Active, each player shuffles his or her hand into his or her deck, then each player draws 4 cards.
func power_ex16_magnetic_redraw(metagross: card_object) -> void:
	var is_opp = metagross.is_owner_opp(main)
	var my_active = main.opponent_active_pokemon if is_opp else main.player_active_pokemon
	if metagross != my_active:
		await main.show_message("MAGNETIC REDRAW CAN ONLY BE USED WHILE METAGROSS ex IS ACTIVE!")
		if main._should_bail(): return
		return
	if not await _ex11_power_ready(metagross, "Magnetic Redraw"):
		if main._should_bail(): return
		return
	metagross.power_used_this_turn = true
	for side in [is_opp, not is_opp]:
		var hand = main.opponent_hand if side else main.player_hand
		var deck = main.opponent_deck if side else main.player_deck
		var _hj: Array = main.card_ops.lift_cards(hand, "hand", side)
		for c in hand.duplicate():
			c.current_location = "deck"
			deck.append(c)
		hand.clear()
		deck.shuffle()
		main.refresh_hand_display(side)
		await main.card_ops.fly_lifted(_hj, "deck", side)
		if main._should_bail(): return
		await main.card_ops.draw_n(side, 4)
		if main._should_bail(): return
		main.update_deck_icon(side)
		main.refresh_hand_display(side)
	await main.show_message("MAGNETIC REDRAW! EACH PLAYER SHUFFLED THEIR HAND AND DREW 4 CARDS!")
	if main._should_bail(): return

# POISON STRUCTURE (Cacturne ex16-27): once during your turn (before your attack), if Sidney's Stadium is
# in play, you may make 1 of the Defending Pokemon Poisoned.
func power_ex16_poison_structure(cacturne: card_object) -> void:
	var is_opp = cacturne.is_owner_opp(main)
	if not main.is_stadium_in_play(StadiumIds.SIDNEYS_STADIUM):
		await main.show_message("POISON STRUCTURE NEEDS SIDNEY'S STADIUM IN PLAY!")
		if main._should_bail(): return
		return
	if not await _ex11_power_ready(cacturne, "Poison Structure"):
		if main._should_bail(): return
		return
	var defenders = main.card_ops.get_defending_pokemon(is_opp)
	if defenders.is_empty() or defenders[0] == null:
		await main.show_message("POISON STRUCTURE! NO DEFENDING POKEMON!")
		if main._should_bail(): return
		return
	cacturne.power_used_this_turn = true
	var target = defenders[0]
	main.card_ops.apply_status(target, "Poisoned", not is_opp)
	await main.show_message("POISON STRUCTURE! " + target.metadata.get("name","").to_upper() + " IS NOW POISONED!")
	if main._should_bail(): return

# CPU activation of the ex16 active powers.
func cpu_phase_ex16_powers() -> void:
	# Magnetic Redraw (Metagross ex): refresh a small/clogged hand.
	var metagross = _find_cpu_pokemon_with_power("Magnetic Redraw")
	if metagross != null and metagross == main.opponent_active_pokemon and not metagross.power_used_this_turn and not _cpu_power_locked(metagross):
		if main.opponent_hand.size() <= 2 or (main.player_hand.size() >= 7 and main.opponent_hand.size() <= 5):
			await announce_cpu_power(metagross, "Magnetic Redraw")
			if main._should_bail(): return
			await power_ex16_magnetic_redraw(metagross)
			if main._should_bail(): return
	# Poison Structure (Cacturne): poison the Defending Pokemon when Sidney's Stadium is up.
	var cacturne = _find_cpu_pokemon_with_power("Poison Structure")
	if cacturne != null and not cacturne.power_used_this_turn and not _cpu_power_locked(cacturne) and main.is_stadium_in_play(StadiumIds.SIDNEYS_STADIUM):
		var defenders = main.card_ops.get_defending_pokemon(true)
		if not defenders.is_empty() and defenders[0] != null and not defenders[0].is_poisoned:
			await announce_cpu_power(cacturne, "Poison Structure")
			if main._should_bail(): return
			await power_ex16_poison_structure(cacturne)
			if main._should_bail(): return

# CURSED EYES (Absol ex ex16-92): when you put Absol ex from your hand onto your Bench, you may move 3
# damage counters from 1 of your opponent's Pokemon to another of his or her Pokemon.
func trigger_ex16_cursed_eyes(absol: card_object, is_opponent: bool) -> void:
	if absol == null or not absol.has_ability("Cursed Eyes"): return
	if is_power_blocked(absol): return
	var opp_pokemon = main.card_ops.get_all_pokemon_in_play(not is_opponent).filter(func(p): return p.current_hp > 0)
	var sources = opp_pokemon.filter(func(p): return p.get_damage_counters() > 0)
	if sources.is_empty() or opp_pokemon.size() < 2:
		return
	var source: card_object = null
	var ce_dest: card_object = null
	if is_opponent:
		ce_dest = main.cpu_ai.cpu_pick_snipe_target(opp_pokemon, 30)
		var ce_low := INF
		for p in sources:
			if p == ce_dest: continue
			var s: float = main.cpu_ai._cpu_threat_score(p) + (100.0 if p.current_hp <= 30 else 0.0)
			if s < ce_low:
				ce_low = s
				source = p
		if source == null or ce_dest == null: return
		if not (ce_dest.current_hp <= min(3, source.get_damage_counters()) * 10 or main.cpu_ai._cpu_threat_score(ce_dest) > main.cpu_ai._cpu_threat_score(source)):
			return
	else:
		source = await main.card_ops.choose_card(sources, false, "CURSED EYES: MOVE FROM", "Choose an opponent's Pokemon to move damage FROM", "SELECT", true, func(c): return float(c.get_damage_counters()))
		if main._should_bail(): return
		if source == null: return
	var dest_pool = opp_pokemon.filter(func(p): return p != source)
	if dest_pool.is_empty(): return
	var dest: card_object = null
	if is_opponent:
		dest = ce_dest
	else:
		dest = await main.card_ops.choose_card(dest_pool, false, "CURSED EYES: MOVE TO", "Choose an opponent's Pokemon to move damage ONTO", "SELECT", true, func(c): return 100.0 - c.current_hp)
		if main._should_bail(): return
		if dest == null: return
	var move_n = min(3, source.get_damage_counters())
	source.current_hp = min(source.get_max_hp(), source.current_hp + move_n * 10)
	main.display_hp_circles_above_align(source, not is_opponent)
	dest.current_hp = max(0, dest.current_hp - move_n * 10)
	main.display_hp_circles_above_align(dest, not is_opponent)
	await main.show_message("CURSED EYES! MOVED " + str(move_n) + " DAMAGE COUNTERS TO " + dest.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# The player is asked; the CPU fires only when it comes out ahead. kind: "burn" / "confuse" / "counter" / "heal".
func _r4_power_may(holder: card_object, is_opponent: bool, title: String, question: String, cpu_wants: bool = true) -> bool:
	if is_opponent:
		return cpu_wants
	var yes = await main.trainer_effects.gym1_prompt_yes_no(holder, title, question, "YES", "NO")
	if main._should_bail(): return false
	return yes

func _r4_ray_wanted(holder: card_object, is_opponent: bool, kind: String, title: String) -> bool:
	var mine = main.opponent_active_pokemon if is_opponent else main.player_active_pokemon
	var theirs = main.player_active_pokemon if is_opponent else main.opponent_active_pokemon
	if not is_opponent:
		var yes = await main.trainer_effects.gym1_prompt_yes_no(holder, title, "Use " + title.capitalize() + "? (It affects BOTH Active Pokemon.)", "YES", "NO")
		if main._should_bail(): return false
		return yes
	if theirs == null: return false
	match kind:
		"burn":
			if theirs.is_burned: return false
			return mine == null or mine.is_burned or mine.current_hp >= theirs.current_hp + 20
		"confuse":
			if theirs.special_condition == "Confused": return false
			return mine == null or mine.special_condition == "Confused" or mine.current_hp >= theirs.current_hp + 20
		"counter":
			if theirs.current_hp <= 10 and (mine == null or mine.current_hp > 10): return true
			return mine == null or mine.current_hp >= theirs.current_hp + 20
		"heal":
			var gain_mine = 0 if mine == null else min(30, mine.get_max_hp() - mine.current_hp) + (20 if (mine.special_condition != "" or mine.is_poisoned or mine.is_burned) else 0)
			var gain_theirs = min(30, theirs.get_max_hp() - theirs.current_hp) + (20 if (theirs.special_condition != "" or theirs.is_poisoned or theirs.is_burned) else 0)
			return gain_mine > gain_theirs
	return false

# CRIMSON RAY (Flareon Star ex16-100): when you put Flareon Star onto your Bench, each Active Pokemon
# (both players') is now Burned.
func trigger_ex16_crimson_ray(flareon: card_object, is_opponent: bool) -> void:
	if flareon == null or not flareon.has_ability("Crimson Ray"): return
	if is_power_blocked(flareon): return
	if not await _r4_ray_wanted(flareon, is_opponent, "burn", "CRIMSON RAY"): return
	for side in [false, true]:
		var act = main.opponent_active_pokemon if side else main.player_active_pokemon
		if act != null and act.current_hp > 0:
			main.card_ops.apply_status(act, "Burned", side)
	await main.show_message("CRIMSON RAY! EACH ACTIVE POKEMON IS NOW BURNED!")
	if main._should_bail(): return

# YELLOW RAY (Jolteon Star ex16-101): when you put Jolteon Star onto your Bench, put 1 damage counter on
# each Active Pokemon (both players').
func trigger_ex16_yellow_ray(jolteon: card_object, is_opponent: bool) -> void:
	if jolteon == null or not jolteon.has_ability("Yellow Ray"): return
	if is_power_blocked(jolteon): return
	if not await _r4_ray_wanted(jolteon, is_opponent, "counter", "YELLOW RAY"): return
	for side in [false, true]:
		var act = main.opponent_active_pokemon if side else main.player_active_pokemon
		if act != null and act.current_hp > 0:
			act.current_hp = max(0, act.current_hp - 10)
			main.display_hp_circles_above_align(act, side)
	await main.show_message("YELLOW RAY! 1 DAMAGE COUNTER ON EACH ACTIVE POKEMON!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# BLUE RAY (Vaporeon Star ex16-102): when you put Vaporeon Star onto your Bench, remove all Special
# Conditions and 3 damage counters from each Active Pokemon (both players').
func trigger_ex16_blue_ray(vaporeon: card_object, is_opponent: bool) -> void:
	if vaporeon == null or not vaporeon.has_ability("Blue Ray"): return
	if is_power_blocked(vaporeon): return
	if not await _r4_ray_wanted(vaporeon, is_opponent, "heal", "BLUE RAY"): return
	for side in [false, true]:
		var act = main.opponent_active_pokemon if side else main.player_active_pokemon
		if act != null and act.current_hp > 0:
			main.clear_all_statuses(act, side)
			act.current_hp = min(act.get_max_hp(), act.current_hp + 30)
			main.display_hp_circles_above_align(act, side)
	await main.show_message("BLUE RAY! REMOVED ALL SPECIAL CONDITIONS AND 3 DAMAGE COUNTERS FROM EACH ACTIVE!")
	if main._should_bail(): return

# Dispatches all ex16 "when put onto your Bench from hand" powers.
func trigger_ex16_on_bench(pokemon: card_object, is_opponent: bool) -> void:
	if pokemon == null: return
	if pokemon.has_ability("Cursed Eyes"):
		await trigger_ex16_cursed_eyes(pokemon, is_opponent)
	elif pokemon.has_ability("Crimson Ray"):
		await trigger_ex16_crimson_ray(pokemon, is_opponent)
	elif pokemon.has_ability("Yellow Ray"):
		await trigger_ex16_yellow_ray(pokemon, is_opponent)
	elif pokemon.has_ability("Blue Ray"):
		await trigger_ex16_blue_ray(pokemon, is_opponent)

# CHILLING BREATH (Walrein ex ex16-99): when you play Walrein ex from your hand to evolve one of your
# Pokemon, your opponent can't play any Trainer cards from his or her hand during his or her next turn.
func trigger_ex16_chilling_breath(walrein: card_object, is_opponent: bool) -> void:
	if walrein == null or not walrein.has_ability("Chilling Breath"): return
	if is_power_blocked(walrein): return
	if not await _r4_power_may(walrein, is_opponent, "CHILLING BREATH", "Use Chilling Breath? Your opponent can't play Trainer cards from their hand during their next turn."): return
	# apply_trainer_lock(is_opponent_attacking) locks the OTHER side's Trainer play next turn.
	await main.attack_effects.apply_trainer_lock(is_opponent)
	await main.show_message("CHILLING BREATH! YOUR OPPONENT CAN'T PLAY TRAINER CARDS NEXT TURN!")
	if main._should_bail(): return

# METAL GRAVITY (Skarmory ex ex16-98): if your opponent's Active Pokemon retreats and has 40 or more
# remaining HP, put 3 damage counters on that Pokemon.
func check_ex16_metal_gravity(retreating: card_object, is_retreater_opp: bool) -> void:
	if retreating == null or retreating.current_hp < 40: return
	# The reacting Skarmory ex is the OTHER side's Active.
	var skarmory = main.player_active_pokemon if is_retreater_opp else main.opponent_active_pokemon
	if skarmory == null or not skarmory.has_ability("Metal Gravity"): return
	if is_power_blocked(skarmory): return
	if skarmory.has_effect("ex16_metal_gravity_used"): return
	skarmory.set_effect("ex16_metal_gravity_used", "end_of_opponent_turn")
	retreating.current_hp = max(0, retreating.current_hp - 30)
	main.display_hp_circles_above_align(retreating, is_retreater_opp)
	await main.show_message("METAL GRAVITY! 3 DAMAGE COUNTERS ON " + retreating.metadata.get("name","").to_upper() + "!")
	if main._should_bail(): return
	await main.check_all_knockouts()
	if main._should_bail(): return

# PSYCHIC PROTECTOR (Flygon ex ex16-94): if Flygon ex is damaged by an opponent's attack, you may discard
# up to 4 cards from your hand; any damage done to Flygon ex is reduced by 10 for each card discarded.
func check_ex16_psychic_protector(defender: card_object, damage: int) -> int:
	if defender == null or damage <= 0: return damage
	if not defender.has_ability("Psychic Protector") or is_power_blocked_by_status(defender): return damage
	var def_is_opp = defender.is_owner_opp(main)
	var hand = main.opponent_hand if def_is_opp else main.player_hand
	if hand.is_empty(): return damage
	var max_n = min(4, hand.size())
	var discard_n = 0
	if def_is_opp:
		# CPU: discard only enough to survive a lethal hit (never more than needed, never waste hand).
		if damage >= defender.current_hp:
			var needed = int(ceil(float(damage - defender.current_hp + 10) / 10.0))
			discard_n = clamp(needed, 0, max_n)
	else:
		var options: Array = ["0"]
		for i in range(1, max_n + 1):
			options.append(str(i))
		discard_n = await main.attack_effects._ex16_choose_count(options, "PSYCHIC PROTECTOR: DISCARD HOW MANY CARDS TO REDUCE DAMAGE?")
		if main._should_bail(): return damage
	if discard_n <= 0:
		return damage
	await main.card_ops.discard_from_hand(def_is_opp, discard_n)
	if main._should_bail(): return damage
	var reduction = discard_n * 10
	await main.show_message("PSYCHIC PROTECTOR! DISCARDED " + str(discard_n) + " CARDS — DAMAGE REDUCED BY " + str(reduction) + "!")
	if main._should_bail(): return max(0, damage - reduction)
	return max(0, damage - reduction)

# ALTARIA SYNERGY EFFECT (Altaria ex16-2): if Drake's Stadium is in play, remove 1 damage counter from
# Altaria between turns.
func check_ex16_altaria_synergy() -> void:
	if not main.is_stadium_in_play(StadiumIds.DRAKES_STADIUM): return
	for side in [false, true]:
		for p in main.card_ops.get_all_pokemon_in_play(side):
			if p.current_hp <= 0: continue
			if p.metadata.get("name","") != "Altaria": continue
			if not p.has_ability("Synergy Effect") or is_power_blocked(p): continue
			if p.current_hp < p.get_max_hp():
				p.current_hp = min(p.get_max_hp(), p.current_hp + 10)
				main.display_hp_circles_above_align(p, side)
				await main.show_message("SYNERGY EFFECT! REMOVED 1 DAMAGE COUNTER FROM ALTARIA!")
				if main._should_bail(): return

# ── ex16 damage-modifier bodies (registered in _register_all_power_hooks) ──

# DRAKE'S STADIUM (ex16-72): any damage done to a Colorless ACTIVE Pokemon (both sides) by an opponent's
# attack is reduced by 10 (after applying Weakness and Resistance).
func _hook_ex16_drakes_stadium(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if not main.is_stadium_in_play(StadiumIds.DRAKES_STADIUM): return damage
	if defender != main.player_active_pokemon and defender != main.opponent_active_pokemon: return damage
	if "Colorless" in defender.get_effective_types():
		var r = min(damage, 10)
		modifiers.append("DRAKE'S STADIUM -" + str(r))
		return damage - r
	return damage

# SYNERGY EFFECT (Glalie ex16-30): if Glacia's Stadium is in play, any damage done to Glalie by the
# opponent's Pokemon is reduced by 30 (after applying Weakness and Resistance).
func _hook_ex16_glalie_synergy(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null: return damage
	if defender.metadata.get("name","") != "Glalie": return damage
	if not defender.has_ability("Synergy Effect") or is_power_blocked_by_status(defender): return damage
	if not main.is_stadium_in_play(StadiumIds.GLACIAS_STADIUM): return damage
	var r = min(damage, 30)
	modifiers.append("SYNERGY EFFECT -" + str(r))
	return damage - r

# SYNERGY EFFECT (Sableye ex16-22): if Phoebe's Stadium is in play, prevent all damage done to Sableye by
# attacks from the opponent's Pokemon-ex.
func _hook_ex16_sableye_synergy(damage: int, attacker: card_object, defender: card_object, modifiers: Array) -> int:
	if damage <= 0 or defender == null or attacker == null: return damage
	if defender.metadata.get("name","") != "Sableye": return damage
	if not defender.has_ability("Synergy Effect") or is_power_blocked_by_status(defender): return damage
	if not main.is_stadium_in_play(StadiumIds.PHOEBES_STADIUM): return damage
	if main.is_ex_pokemon(attacker):
		modifiers.append("SYNERGY EFFECT NO DAMAGE")
		return 0
	return damage

# ════════════════════════════════════════════════════════════════════════════════════════════════ POP SERIES
# (pop1–pop5) POWERS & BODIES Reuse-by-name (no code here): Energy Trans (Sceptile pop4-5), Levitate (Flygon
# pop4-3), Mist (Pelipper pop5-14 → _hook_ex9_mist), Shell Retreat (Squirtle pop4-14), Insomnia (Murkrow pop1-8),
# Form Change (Deoxys pop4-2/17 → power_ex8_form_change), Golden Wing (Ho-Oh ex pop3-17 → ex10 pre-KO), Duplicate
# (Ditto pop3-12 → power_ex11_duplicate), Beating Wings (Pidgeot pop2-2 → power_ecard1_beating_wings), Mirror
# Coat (Suicune pop2-4 → Card_Ops.apply_status hook), Reactive Barrier (Mew pop4-4 → pop_blocks_status).

# REACTIVE BARRIER (Mew pop4-4): true while Mew has any React Energy attached (consulted in Card_Ops.apply_status
# to block Special Conditions from opponent attacks — the "prevent all effects, excluding damage" class).
func pop_blocks_status(pokemon: card_object) -> bool:
	if pokemon == null or is_power_blocked(pokemon): return false
	if not pokemon.has_ability("Reactive Barrier"): return false
	for e in pokemon.attached_energies:
		if e.metadata.get("name","") == "React Energy":
			return true
	return false

# TIME REVERSAL (Celebi ex pop2-17): when put onto your Bench from hand, search your discard pile for a
# card and put it on top of your deck.
func trigger_pop_time_reversal(celebi: card_object, is_opponent: bool) -> void:
	if celebi == null or not celebi.has_ability("Time Reversal"): return
	if is_power_blocked(celebi): return
	var discard = main.opponent_discard_pile if is_opponent else main.player_discard_pile
	if discard.is_empty(): return
	var chosen: card_object = null
	if is_opponent:
		chosen = main.cpu_ai.cpu_pick_best_keep(discard)
		if chosen == null: chosen = discard[0]
	else:
		chosen = await main.card_ops.choose_card(discard, false, "TIME REVERSAL", "Put a card from your discard pile on top of your deck", "SELECT", true, Callable(), true)
		if main._should_bail(): return
	if chosen == null: return
	var deck = main.opponent_deck if is_opponent else main.player_deck
	discard.erase(chosen)
	chosen.current_location = "deck"
	deck.push_front(chosen)
	await main.card_ops.fly_card(chosen, "discard", "deck", is_opponent, -1, {})
	main.update_discard_pile_display(is_opponent)
	main.update_deck_icon(is_opponent)
	await main.show_message("TIME REVERSAL! PUT " + chosen.metadata.get("name","").to_upper() + " ON TOP OF THE DECK!")
	if main._should_bail(): return

# PURPLE RAY (Espeon Star pop5-16): when put onto your Bench from hand, each Active Pokemon (both players') Confused.
func trigger_pop_purple_ray(espeon: card_object, is_opponent: bool) -> void:
	if espeon == null or not espeon.has_ability("Purple Ray"): return
	if is_power_blocked(espeon): return
	if not await _r4_ray_wanted(espeon, is_opponent, "confuse", "PURPLE RAY"): return
	for side in [false, true]:
		var act = main.opponent_active_pokemon if side else main.player_active_pokemon
		if act != null and act.current_hp > 0:
			main.card_ops.apply_status(act, "Confused", side)
	await main.show_message("PURPLE RAY! EACH ACTIVE POKEMON IS NOW CONFUSED!")
	if main._should_bail(): return

# DARK RAY (Umbreon Star pop5-17): when put onto your Bench from hand, choose 1 card from your opponent's
# hand without looking and discard it.
func trigger_pop_dark_ray(umbreon: card_object, is_opponent: bool) -> void:
	if umbreon == null or not umbreon.has_ability("Dark Ray"): return
	if is_power_blocked(umbreon): return
	var opp_hand = main.player_hand if is_opponent else main.opponent_hand
	if opp_hand.is_empty(): return
	var opp_discard = main.player_discard_pile if is_opponent else main.opponent_discard_pile
	var picked = await main.attack_effects._pick_blind_from_hand(opp_hand, is_opponent, "DARK RAY")
	if main._should_bail(): return
	if picked == null: return
	var _fr1: Dictionary = main.card_ops.capture_rect(picked, "hand", not (is_opponent))
	opp_hand.erase(picked)
	picked.current_location = "discard"
	opp_discard.append(picked)
	await main.card_ops.fly_card(picked, "hand", "discard", not (is_opponent), -1, _fr1)
	main.refresh_hand_display(not is_opponent)
	main.update_discard_pile_display(not is_opponent)
	await main.show_message("DARK RAY! DISCARDED A CARD FROM THE OPPONENT'S HAND WITHOUT LOOKING!")
	if main._should_bail(): return

# Dispatches all pop "when put onto your Bench from hand" powers.
func trigger_pop_on_bench(pokemon: card_object, is_opponent: bool) -> void:
	if pokemon == null: return
	# Only the CPU's own plays announce -- the player knows perfectly well what they just put
	# down.
	if is_opponent:
		for pop_power in ["Time Reversal", "Purple Ray", "Dark Ray"]:
			if pokemon.has_ability(pop_power):
				await announce_cpu_power(pokemon, pop_power)
				if main._should_bail(): return
				break
	if pokemon.has_ability("Time Reversal"):
		await trigger_pop_time_reversal(pokemon, is_opponent)
	elif pokemon.has_ability("Purple Ray"):
		await trigger_pop_purple_ray(pokemon, is_opponent)
	elif pokemon.has_ability("Dark Ray"):
		await trigger_pop_dark_ray(pokemon, is_opponent)

######################################################################################################################################################
######################################################################################################################################################
# Each one fires only when a person would want it.

func _cpu_power_free(p: card_object, needs_clean_status: bool = true) -> bool:
	if p == null or p.power_used_this_turn or is_power_blocked(p):
		return false
	if needs_clean_status and (p.special_condition != "" or p.is_poisoned or p.is_burned):
		return false
	return true

func _cpu_active_can_attack_now() -> bool:
	var me = main.opponent_active_pokemon
	if me == null or me.special_condition in ["Paralyzed", "Asleep"]:
		return false
	for atk in main.get_attacks_for_card(me):
		if main.cpu_ai.get_unmet_energy_count(atk, me) == 0 and not main.is_attack_disabled(me, atk.get("name", "")):
			return true
	return false

# True when changing the CPU Active's type to `new_type` makes its attacks hit Weakness or dodge Resistance.
func _cpu_type_change_helps(p: card_object, new_type: String) -> bool:
	var foe = main.player_active_pokemon
	if foe == null or p != main.opponent_active_pokemon or not _cpu_active_can_attack_now():
		return false
	var cur: Array = p.get_effective_types()
	if new_type in cur:
		return false
	var weak: Array = foe.metadata.get("weaknesses", []).map(func(w): return w.get("type", ""))
	var res: Array = foe.metadata.get("resistances", []).map(func(r): return r.get("type", ""))
	var cur_weak := cur.any(func(t): return t in weak)
	var cur_res := cur.any(func(t): return t in res)
	if new_type in weak and not cur_weak:
		return true
	if cur_res and not (new_type in res) and not cur_weak:
		return true
	return false

# Energy Converter plan for the CPU: {energy, type} that makes the Active's strongest unpaid attack payable.
func cpu_energy_converter_plan(src: card_object) -> Dictionary:
	var me = main.opponent_active_pokemon
	var foe = main.player_active_pokemon
	if me == null:
		return {}
	var best_now := 0
	for atk in main.get_attacks_for_card(me):
		if main.cpu_ai.get_unmet_energy_count(atk, me) == 0:
			best_now = maxi(best_now, int(main.attack_effects.estimate_attack_damage_range(atk, me, foe).get("expected", 0)))
	var plan := {}
	var plan_dmg := best_now
	for atk in main.get_attacks_for_card(me):
		if main.cpu_ai.get_unmet_energy_count(atk, me) == 0:
			continue
		var dmg := int(main.attack_effects.estimate_attack_damage_range(atk, me, foe).get("expected", 0))
		if dmg <= plan_dmg:
			continue
		var types: Array = []
		for c in atk.get("cost", []):
			if c != "Colorless" and c not in types: types.append(c)
		for e in me.attached_energies:
			if not ("Basic" in e.metadata.get("subtypes", [])) or e.has_meta("neo3_converted_type"):
				continue
			for t in types:
				e.set_meta("neo3_converted_type", t)
				e.set_meta("neo3_converter_src", src)
				var ok: bool = main.cpu_ai.get_unmet_energy_count(atk, me) == 0
				e.remove_meta("neo3_converted_type")
				e.remove_meta("neo3_converter_src")
				if ok:
					plan = {"energy": e, "type": t}
					plan_dmg = dmg
					break
			if plan.has("energy") and plan_dmg == dmg:
				break
	return plan

func cpu_phase_human_powers() -> void:
	if is_toxic_gas_active():
		return
	var final_check: bool = main.cpu_ai.cpu_final_power_check
	var act = main.opponent_active_pokemon
	var threats: Dictionary = main.cpu_ai.evaluate_ko_threats()

	# Type changes that hit Weakness / dodge Resistance (Type Shift, Lunar/Solar Eclipse, Submerge).
	if act != null and _cpu_power_free(act):
		for ab in act.metadata.get("abilities", []):
			var an: String = ab.get("name", "")
			var nt := ""
			match an:
				"Type Shift":
					var tx: String = ab.get("text", "").to_lower()
					for t in ["Fire", "Fighting", "Water", "Grass", "Lightning", "Psychic", "Darkness", "Metal"]:
						if ("type is " + t.to_lower()) in tx: nt = t
				"Lunar Eclipse":
					if _ex2_named_in_play(true, "Solrock"): nt = "Darkness"
				"Solar Eclipse":
					if _ex2_named_in_play(true, "Lunatone"): nt = "Fire"
				"Submerge":
					nt = "Water"
				"Type Change":
					if main.player_active_pokemon != null:
						for dt in main.player_active_pokemon.get_effective_types():
							if _cpu_type_change_helps(act, dt):
								nt = dt
			if nt != "" and _cpu_type_change_helps(act, nt):
				await announce_cpu_power(act, an)
				if main._should_bail(): return
				await _power_dispatch[an].call(act)
				if main._should_bail(): return
				main.cpu_ai.invalidate_cpu_evaluation()
				break

	# Energy Converter (Porygon2): fix a type so the best attack is payable.
	var porygon = _find_cpu_pokemon_with_power("Energy Converter")
	if porygon != null and _cpu_power_free(porygon, false) and porygon.special_condition == "":
		if not cpu_energy_converter_plan(porygon).is_empty():
			await power_neo3_energy_converter(porygon)
			if main._should_bail(): return

	# Cunning (Dark Slowking): free look; shuffles away a top card that would help the player.
	var slowking = _find_cpu_pokemon_with_power("Cunning")
	if slowking != null and _cpu_power_free(slowking) and not main.player_deck.is_empty():
		await announce_cpu_power(slowking, "Cunning")
		if main._should_bail(): return
		await power_neo4_cunning(slowking)
		if main._should_bail(): return

	# [Join]: fetch the Pokémon the CPU most wants.
	var u_join = _find_cpu_pokemon_with_power("[Join]")
	if u_join != null and _cpu_power_free(u_join, false) and u_join in main.opponent_bench:
		var names: Array = main.opponent_bench.map(func(p): return p.metadata.get("name", ""))
		if ["Unown [J]", "Unown [O]", "Unown [I]", "Unown Dragon"].all(func(n): return n in names):
			var jp: Array = main.opponent_deck.filter(func(c): return c.metadata.get("supertype", "") == "Pokémon")
			if not jp.is_empty() and main.cpu_ai.cpu_rank_keep_value(main.cpu_ai.cpu_pick_best_keep(jp)) >= 60.0:
				await announce_cpu_power(u_join, "[Join]")
				if main._should_bail(): return
				await power_join_unown(u_join)
				if main._should_bail(): return

	# [Give] / [Want] / [Help] / [Quicken] (neo4 Unown).
	var u_give = _find_cpu_pokemon_with_power("[Give]")
	if u_give != null and _cpu_power_free(u_give, false) and _neo4_unown_word_on_bench(true, ["G", "I", "V", "E"]):
		var needy: bool = main.cpu_ai.get_all_cpu_field_pokemon().any(func(p): return _cpu_unmet_energy(p) > 0)
		if needy and main.opponent_deck.any(func(c): return c.metadata.get("supertype", "") == "Energy" and "Basic" in c.metadata.get("subtypes", [])):
			await announce_cpu_power(u_give, "[Give]")
			if main._should_bail(): return
			await power_neo4_give(u_give)
			if main._should_bail(): return
	var u_want = _find_cpu_pokemon_with_power("[Want]")
	if u_want != null and _cpu_power_free(u_want, false) and _neo4_unown_word_on_bench(true, ["W", "A", "N", "T"]):
		if main.opponent_discard_pile.any(func(c): return c.metadata.get("supertype", "") == "Trainer" and main.cpu_ai.cpu_score_trainer_card(c) >= 40.0):
			await announce_cpu_power(u_want, "[Want]")
			if main._should_bail(): return
			await power_neo4_want(u_want)
			if main._should_bail(): return
	var u_help = _find_cpu_pokemon_with_power("[Help]")
	if u_help != null and _cpu_power_free(u_help, false) and _neo4_unown_word_on_bench(true, ["H", "E", "L", "P"]):
		if main.opponent_hand.size() >= 2 and main.cpu_ai.cpu_hand_is_stuck():
			await announce_cpu_power(u_help, "[Help]")
			if main._should_bail(): return
			await power_neo4_help(u_help)
			if main._should_bail(): return
	var u_quick = _find_cpu_pokemon_with_power("[Quicken]")
	if u_quick != null and not u_quick.power_used_this_turn and not is_power_blocked(u_quick, true) and final_check:
		if act != null and "Unown" in act.metadata.get("name", "") and (bool(threats.get("cpu_active_guaranteed_ko", false)) or bool(threats.get("cpu_active_potential_ko", false))):
			await announce_cpu_power(u_quick, "[Quicken]")
			if main._should_bail(): return
			await power_neo4_quicken(u_quick)
			if main._should_bail(): return

	# [Undo]: scoop the Active back when that saves a Prize or a badly hurt Pokémon.
	var u_undo = _find_cpu_pokemon_with_power("[Undo]")
	if u_undo != null and _cpu_power_free(u_undo, false) and act != null and main.cpu_ai.cpu_scoop_value(act, true) >= 60.0:
		await power_neo2_unown_undo(u_undo)
		if main._should_bail(): return
		act = main.opponent_active_pokemon

	# Spatial Distortion: bring back a Stadium that helps the CPU.
	var dpory = _find_cpu_pokemon_with_power("Spatial Distortion")
	if dpory != null and _cpu_power_free(dpory, false) and dpory.special_condition == "":
		var stads: Array = main.opponent_discard_pile.filter(func(c): return main.trainer_effects.is_stadium_trainer(c))
		if not stads.is_empty() and not main.cpu_ai._cpu_current_stadium_helps_cpu():
			if main.cpu_ai.cpu_score_trainer_card(main.cpu_ai.cpu_pick_best_keep(stads)) >= 40.0:
				await announce_cpu_power(dpory, "Spatial Distortion")
				if main._should_bail(): return
				await power_neo4_spatial_distortion(dpory)
				if main._should_bail(): return

	# Prize Shift (Slowking): trade the deadest card in hand for an unknown Prize.
	var pslow = _find_cpu_pokemon_with_power("Prize Shift")
	if pslow != null and _cpu_power_free(pslow) and not main.opponent_hand.is_empty() \
			and main.opponent_prize_cards.any(func(c): return not c.prize_face_up):
		var worst: card_object = main.trainer_effects.cpu_get_discard_priority(main.opponent_hand, 1)[0]
		if main.trainer_effects._score_card_for_discard(worst) <= 25.0:
			await power_ex11_prize_shift(pslow)
			if main._should_bail(): return

	# Final Sting (Beedrill δ): sacrifice a Benched Beedrill to Paralyze + double-Poison a Defending Pokémon that is
	# about to Knock Out our Active — only when the Prize it gives up can't decide the game.
	var bee = _find_cpu_pokemon_with_power("Final Sting")
	var foe = main.player_active_pokemon
	if bee != null and bee != act and _cpu_power_free(bee) and foe != null and foe.special_condition != "Paralyzed" \
			and bool(threats.get("cpu_active_guaranteed_ko", false)) and main.player_prize_cards.size() >= 3 \
			and (foe.current_hp <= 40 or main.cpu_ai.cpu_best_damage_vs(foe) + 20 >= foe.current_hp):
		await announce_cpu_power(bee, "Final Sting")
		if main._should_bail(): return
		await power_ex11_final_sting(bee)
		if main._should_bail(): return

	if not final_check:
		return
	# ---- turn-ending powers: only when the Active can't attack this turn anyway ----
	if _cpu_active_can_attack_now():
		return
	var swampert = _find_cpu_pokemon_with_power("Energy Recycle")
	if swampert != null and _cpu_power_free(swampert):
		var disc_e: int = main.opponent_discard_pile.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
		if disc_e >= 2 and main.cpu_ai.get_all_cpu_field_pokemon().any(func(p): return _cpu_unmet_energy(p) > 0):
			await announce_cpu_power(swampert, "Energy Recycle")
			if main._should_bail(): return
			await power_ex14_energy_recycle(swampert)
			return
	var latias = _find_cpu_pokemon_with_power("Fellow Boost")
	if latias != null and _cpu_power_free(latias) and main.opponent_hand.any(func(c): return _ex15_is_basic_energy(c)):
		var lat_needy: bool = main.cpu_ai.get_all_cpu_field_pokemon().any(func(p): return ("Latias" in p.metadata.get("name", "") or "Latios" in p.metadata.get("name", "")) and _cpu_unmet_energy(p) > 0)
		if lat_needy:
			await announce_cpu_power(latias, "Fellow Boost")
			if main._should_bail(): return
			await power_ex15_fellow_boost(latias)
			return
