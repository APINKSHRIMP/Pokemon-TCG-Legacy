extends Node
## Attacks of the Pokémon VS set (Card_Set_Data/vs1.json) that the general card-text reader can't play by itself.
##
## Every VS attack has two wordings: `printed` is what the card picture says, `text` is the same attack in the standard
## wording that Attack_Effects, the CPU and the card search read. dispatch() sees every attack with a `printed` wording
## before the attacks registered by name do, because many share their name with an older attack that does something else.
## An attack that isn't in _moves is played from its `text`.

const QUICK_ROTATION := "vs_quick_rotation"

## Trainers that are the same card as one from an earlier set.
const REPRINTS := {
	"vs1-130": "base1-94",     # Potion
	"vs1-131": "neo1-101",     # Moo-Moo Milk
	"vs1-132": "base1-82",     # Full Heal
	"vs1-133": "ecard1-146",   # Pokémon Reversal
	"vs1-134": "base1-95",     # Switch
	"vs1-135": "gym2-126",     # Warp Point
	"vs1-136": "neo1-98",      # Super Scoop Up
	"vs1-137": "gym1-122",     # Energy Flow
	"vs1-138": "neo1-85",      # Energy Charge
	"vs1-139": "neo2-75",      # Energy Ark
	"vs1-140": "ecard1-141",   # Energy Restore
	"vs1-141": "gym2-116",     # Master Ball
}

var main: Node
var fx: Node:   # Attack_Effects
	get: return main.attack_effects

@onready var _moves: Dictionary = {
	"healing touch": _healing_touch,
	"package delivery": _package_delivery,
	"sonicboom": _ignore_weakness_resistance,
	"sonic boom": _ignore_weakness_resistance,
	"powerful punch": _ignore_weakness_resistance,
	"fast kick": _ignore_weakness_resistance,
	"inflate": _inflate,
	"call will-o-wisp": _call_will_o_wisp,
	"transfer pain": _transfer_pain,
	"see through": _see_through,
	"entice": _entice,
	"swift": _swift,
	"rage kick": _rage_kick,
	"drill horn": _bench_on_heads,
	"overrun": _bench_on_heads,
	"chomp": _chomp,
	"super icy wind": _super_icy_wind,
	"ice throw": _ice_throw,
	"hydro blast": _hydro_blast,
	"torrent": _torrent,
	"aqua wave": _aqua_wave,
	"psywave": _psywave,
	"sweet song": _sweet_song,
	"giant wave": _giant_wave,
	"cotton absorb": _cotton_absorb,
	"magic dust": _magic_dust,
	"spiral dive": _spiral_dive,
	"vacuum-cut": _vacuum_cut,
	"amnesia": _amnesia,
	"pain amplifier": _pain_amplifier,
	"telekinesis": _telekinesis,
	"poison bite": _poison_bite,
	"quick rotation": _quick_rotation,
	"spinning head": _spinning_head,
	"clumsy attack": _clumsy_attack,
	"rising thunder": _rising_thunder,
	"quick stream": _quick_stream,
	"quick dive": _quick_dive,
	"slash turn": _slash_turn,
	"fury cutter": _fury_cutter,
	"super drain": _super_drain,
	"trans damage": _trans_damage,
	"healing flash": _healing_flash,
	"twister": _twister,
	"disappear": _disappear,
	"energy trick": _energy_trick,
	"drag off": _drag_off,
	"feint attack": _feint_attack,
	"damage burn": _damage_burn,
	"elemental burn": _elemental_burn,
	"dragon wave": _dragon_wave,
}


func original_uid(card: card_object) -> String:
	var uid := card.uid.to_lower()
	return REPRINTS.get(uid, uid)

## A Technical Machine's attack as `holder` uses it: its text says "this Pokémon", the rest of the game reads names.
func held_attack(atk: Dictionary, holder: card_object) -> Dictionary:
	if not atk.has("printed"):
		return atk
	var copy := atk.duplicate()
	copy["text"] = String(atk["text"]).replacen("this Pokémon", String(holder.metadata.get("name", "")))
	return copy


## Plays the attack and finishes the turn's attack. False = play it from its `text`.
func dispatch(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> bool:
	var key := String(atk.get("name", "")).to_lower()
	if key == "super metronome":
		await fx._attack_dispatch[key].call(atk, a, d, opp)
		return true
	if not _moves.has(key):
		return false
	var dealt := 0
	if not await fx._r3_stop(a, opp):
		dealt = await _moves[key].call(atk, a, d, opp)
	if main._should_bail(): return true
	await fx._attack_finish(dealt > 0, dealt, atk, a.metadata.get("types", ["Colorless"]), opp)
	return true


# ── Shared steps ──────────────────────────────────────────────────────────────────────────────────

func _own_bench(opp: bool) -> Array:
	return main.opponent_bench if opp else main.player_bench

func _foe_bench(opp: bool) -> Array:
	return main.player_bench if opp else main.opponent_bench

func _foe_active(opp: bool) -> card_object:
	return main.player_active_pokemon if opp else main.opponent_active_pokemon

func _own_all(opp: bool) -> Array:
	return main.card_ops.get_all_pokemon_in_play(opp)

func _foe_all(opp: bool) -> Array:
	return main.card_ops.get_all_pokemon_in_play(not opp)

func _named(p: card_object) -> String:
	return String(p.metadata.get("name", "")).to_upper()

func _base(atk: Dictionary) -> int:
	return fx.parse_attack_base_damage(atk)

## Ordinary attack damage to the Defending Pokémon; returns what it really took.
func _hit(a: card_object, d: card_object, opp: bool, damage: int) -> int:
	var before: int = fx.attack_damage_dealt_so_far()
	await fx.gym1_hit_active(a, d, opp, damage)
	return fx.attack_damage_dealt_so_far() - before

func _hit_each(a: card_object, targets: Array, opp: bool, damage: int) -> void:
	for t in targets.duplicate():
		await fx.hit_no_wr(a, t, opp, damage)
		if main._should_bail(): return

## One of the opponent's Pokémon: the player picks, the CPU takes the best target for that much damage.
func _pick_foe(pool: Array, opp: bool, header: String, hint: String, damage: int) -> card_object:
	if pool.size() == 1:
		return pool[0]
	if opp:
		var best: card_object = main.cpu_ai.cpu_pick_snipe_target(pool, damage)
		return best if best != null else pool[0]
	return await main.card_ops.prompt_select_card(pool, header, hint, "SELECT", false)

## One of the attacker's own Pokémon to take `damage`: the CPU gives up as little as it can.
func _pick_own_victim(pool: Array, opp: bool, header: String, damage: int) -> card_object:
	if pool.size() == 1:
		return pool[0]
	return await main.card_ops.choose_card(pool, opp, header, "Choose 1 of your own Pokémon to take %d damage" % damage, "SELECT", false,
		func(p): return (1000.0 if p.current_hp > damage else 0.0) + p.current_hp - 15.0 * p.attached_energies.size())

func _coins_bonus(atk: Dictionary, a: card_object, d: card_object, opp: bool, coins: int, per_heads: int) -> int:
	var heads := 0
	if coins > 0:
		heads = (await main.flip_coins_batch(coins, opp)).count(true)
		if main._should_bail(): return 0
	var damage := _base(atk) + heads * per_heads
	await main.show_message("%d HEADS — %d DAMAGE!" % [heads, damage])
	if main._should_bail(): return 0
	return await _hit(a, d, opp, damage)

func _heal_all(opp: bool, amount: int, title: String) -> void:
	var hurt := _own_all(opp).filter(func(p): return p.get_damage_counters() > 0)
	if hurt.is_empty():
		await main.show_message(title + "! BUT NONE OF THE POKÉMON ARE DAMAGED!")
		return
	for p in hurt:
		await main.card_ops.heal_pokemon(p, amount, opp)
		if main._should_bail(): return
	await main.show_message(title + "! EACH POKÉMON HEALED UP TO %d DAMAGE!" % amount)

func _discard_all_energy(a: card_object, opp: bool) -> void:
	for e in a.attached_energies.duplicate():
		main.card_ops.discard_energy_from_pokemon(e, opp)
	main.display_active_pokemon_energies(opp)
	main.update_discard_pile_display(opp)

## The attacker leaves play with its Energy; anything else attached to it is discarded. Its owner then promotes.
func _leave_play(a: card_object, opp: bool, to_hand: bool) -> void:
	for extra in a.attached_cards.duplicate():
		await main.card_ops.send_to_discard(extra, opp)
		if main._should_bail(): return
	a.attached_cards.clear()
	if to_hand:
		fx.gym1_return_pokemon_to_hand(a, opp)
		main.refresh_hand_display(opp)
	else:
		fx.gym1_shuffle_into_deck(a, opp)
	await main.handle_post_knockout(opp)


# ── Attacks: each returns the damage it did to the Defending Pokémon ──────────────────────────────

func _ignore_weakness_resistance(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _hit_flat(a, d, opp, _base(atk))

func _hit_flat(a: card_object, d: card_object, opp: bool, damage: int) -> int:
	var before: int = fx.attack_damage_dealt_so_far()
	await fx.hit_active_no_wr(a, d, opp, damage)
	return fx.attack_damage_dealt_so_far() - before

func _healing_touch(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	var bench := _own_bench(opp)
	if bench.is_empty():
		await main.show_message("NO BENCHED POKÉMON! HEALING TOUCH DID NOTHING!")
		return 0
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return 0
	if not heads:
		await main.show_message("TAILS! HEALING TOUCH DID NOTHING!")
		return 0
	var next: card_object = null
	if opp:
		next = main.cpu_ai.pick_best_bench_replacement(bench, main.player_active_pokemon, main.cpu_ai.build_cpu_evaluation())
	var pick: card_object = await main.card_ops.choose_card(bench, opp, "HEALING TOUCH",
		"Choose a Benched Pokémon: it heals 30 damage and becomes your Active Pokémon", "SELECT", false,
		func(p): return minf(30.0, p.get_max_hp() - p.current_hp) + (25.0 if p == next else 0.0))
	if main._should_bail() or pick == null: return 0
	await main.card_ops.heal_pokemon(pick, 30, opp)
	if main._should_bail(): return 0
	if fx.active_switch_locked(opp):
		await main.show_message(_named(a) + " IS HELD IN PLACE — IT CAN'T SWITCH!")
		return 0
	await main.animate_retreat(a, pick, [], opp, true)
	return 0

func _package_delivery(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	if _own_bench(opp).is_empty():
		await main.show_message("NO BENCHED POKÉMON! PACKAGE DELIVERY DID NOTHING!")
		return 0
	await main.show_message(_named(a) + " GOES BACK TO THE DECK FOR A PACKAGE!")
	if main._should_bail(): return 0
	fx.gym1_shuffle_into_deck(a, opp)
	var found: Array = await main.card_ops.search_deck_to_hand(opp, func(c): return c.metadata.get("supertype", "") == "Trainer", "Package Delivery: choose a Trainer card", 1)
	if main._should_bail(): return 0
	if found.is_empty():
		await main.show_message("NO TRAINER CARD WAS TAKEN!")
		if main._should_bail(): return 0
	await main.handle_post_knockout(opp)
	return 0

func _inflate(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail() or a.current_hp <= 0 or d.current_hp <= 0: return dealt
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return dealt
	if heads:
		a.damage_reduction_source_id = d.get_instance_id()
		await fx.apply_damage_reduction({"amount": 20}, a, opp)
	else:
		await main.show_message("TAILS! " + _named(a) + " DIDN'T INFLATE!")
	return dealt

func _call_will_o_wisp(_atk: Dictionary, _a: card_object, _d: card_object, opp: bool) -> int:
	var pile: Array = main.opponent_discard_pile if opp else main.player_discard_pile
	var pool := pile.filter(func(c): return c.metadata.get("supertype", "") == "Energy")
	if pool.is_empty():
		await main.show_message("THERE ARE NO ENERGY CARDS IN THE DISCARD PILE!")
		return 0
	var heads: int = (await main.flip_coins_batch(3, opp)).count(true)
	if main._should_bail(): return 0
	var n := mini(heads, pool.size())
	if n == 0:
		await main.show_message("NO HEADS! NO ENERGY COMES BACK!")
		return 0
	var picks: Array = await main.card_ops.choose_cards(pool, opp, n, n, "CALL WILL-O-WISP",
		"Choose %d Energy card(s) to put into your hand" % n, "TAKE", false, func(c): return main.cpu_ai.cpu_rank_keep_value(c))
	if main._should_bail(): return 0
	for c in picks:
		await main.card_ops.recover_to_hand(c, opp)
		if main._should_bail(): return 0
	await main.show_message("CALL WILL-O-WISP! %d ENERGY CARD(S) BACK TO THE HAND!" % picks.size())
	return 0

func _transfer_pain(_atk: Dictionary, _a: card_object, _d: card_object, opp: bool) -> int:
	var hurt := _own_all(opp).filter(func(p): return p.get_damage_counters() > 0)
	if hurt.is_empty():
		await main.show_message("THERE ARE NO DAMAGE COUNTERS TO TRANSFER!")
		return 0
	var from: card_object = hurt[0]
	if hurt.size() > 1:
		from = await main.card_ops.choose_card(hurt, opp, "TRANSFER PAIN", "Choose which of your Pokémon loses a damage counter", "SELECT", false,
			func(p): return p.get_damage_counters() + (3.0 if p.current_location == "active" else 0.0))
		if main._should_bail() or from == null: return 0
	var to: card_object = await _pick_foe(_foe_all(opp), opp, "TRANSFER PAIN", "Choose which opposing Pokémon gets the damage counter", 10)
	if main._should_bail() or to == null: return 0
	if fx.is_protected_from_effects(to):
		await main.show_message(_named(to) + " IS PROTECTED! TRANSFER PAIN HAD NO EFFECT!")
		return 0
	from.current_hp = mini(from.get_max_hp(), from.current_hp + 10)
	main.display_hp_circles_above_align(from, opp)
	main.display_pokemon(opp)
	await fx.gym1_place_counters(to, 10, not opp)
	main.display_pokemon(not opp)
	await main.show_message("A DAMAGE COUNTER MOVED FROM " + _named(from) + " TO " + _named(to) + "!")
	return 0

func _see_through(_atk: Dictionary, _a: card_object, _d: card_object, opp: bool) -> int:
	if opp:
		await main.show_message("YOUR OPPONENT LOOKED AT YOUR HAND!")
	else:
		await fx._reveal_opp_hand(false, "SEE THROUGH")
	return 0

func _entice(_atk: Dictionary, _a: card_object, _d: card_object, opp: bool) -> int:
	if not _foe_bench(opp).is_empty():
		await fx.apply_force_switch({"chooser": "attacker"}, opp)
		if main._should_bail(): return 0
	var target := _foe_active(opp)
	if target == null or target.current_hp <= 0 or fx.is_protected_from_effects(target): return 0
	if main.card_ops.status_would_be_blocked(target, "Asleep", not opp):
		await main.show_message(_named(target) + " CAN'T BE PUT TO SLEEP!")
		return 0
	main.card_ops.apply_status(target, "Asleep", not opp)
	await main.show_message(_named(target) + " IS NOW ASLEEP!")
	return 0

func _swift(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	await fx.execute_swift(a, d, opp, _base(atk))
	return _base(atk)

func _rage_kick(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return 0
	var damage := _base(atk) + (a.get_damage_counters() * 10 if heads else 0)
	await main.show_message(("HEADS! %d DAMAGE!" if heads else "TAILS! %d DAMAGE!") % damage)
	if main._should_bail(): return 0
	return await _hit(a, d, opp, damage)

func _bench_on_heads(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	await fx.execute_bench_snipe_flip(a, d, opp, _base(atk), 20)
	return _base(atk)

func _chomp(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _coins_bonus(atk, a, d, opp, a.get_damage_counters(), 10)

func _hydro_blast(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _coins_bonus(atk, a, d, opp, _energy_units(a), 10)

func _torrent(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _coins_bonus(atk, a, d, opp, 2, 10)

func _aqua_wave(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _coins_bonus(atk, a, d, opp, 2, 20)

func _energy_units(p: card_object) -> int:
	var units := 0
	for e in p.attached_energies:
		units += maxi(1, main.get_energy_unit_count(e))
	return units

func _super_icy_wind(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return 0
	if not heads:
		await main.show_message("TAILS! SUPER ICY WIND DID NOTHING!")
		return 0
	await _hit_each(a, _foe_all(opp), opp, 10)
	if main._should_bail(): return 0
	await main.show_message("HEADS! 10 DAMAGE TO EVERY OPPOSING POKÉMON!")
	return 10

func _ice_throw(_atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var foes := _foe_all(opp)
	var flips: Array = await main.flip_coins_batch(foes.size(), opp)
	if main._should_bail(): return 0
	var struck: Array = []
	for i in foes.size():
		if flips[i]: struck.append(foes[i])
	if struck.is_empty():
		await main.show_message("NO HEADS! ICE THROW MISSED!")
		return 0
	await main.show_message("ICE THROW HITS " + ", ".join(PackedStringArray(struck.map(_named))) + "!")
	if main._should_bail(): return 0
	await _hit_each(a, struck, opp, 10)
	return 10 if d in struck else 0

func _psywave(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var n: int = d.attached_energies.size()
	await main.show_message("PSYWAVE! %d ENERGY CARD(S) — %d DAMAGE!" % [n, n * _base(atk)])
	if main._should_bail() or n == 0: return 0
	return await _hit(a, d, opp, n * _base(atk))

func _sweet_song(_atk: Dictionary, _a: card_object, _d: card_object, opp: bool) -> int:
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return 0
	if heads:
		await _heal_all(opp, 10, "SWEET SONG")
	else:
		await main.show_message("TAILS! NOBODY LISTENS TO THE SONG!")
	return 0

func _healing_flash(_atk: Dictionary, _a: card_object, _d: card_object, opp: bool) -> int:
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return 0
	await _heal_all(opp, 30 if heads else 10, "HEALING FLASH")
	return 0

func _giant_wave(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail(): return dealt
	a.set_effect("cant_attack_next_turn", "end_of_next_own_turn", {})
	main.update_status_icons(a, opp)
	await main.show_message(_named(a) + " CAN'T ATTACK DURING ITS NEXT TURN!")
	return dealt

func _cotton_absorb(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var heads: int = (await main.flip_coins_batch(2, opp)).count(true)
	if main._should_bail(): return 0
	await main.show_message("GOT %d HEADS! %d DAMAGE!" % [heads, heads * _base(atk)])
	if main._should_bail() or heads == 0: return 0
	var dealt := await _hit(a, d, opp, heads * _base(atk))
	if main._should_bail(): return dealt
	await _drain(a, dealt, opp)
	return dealt

func _drain(a: card_object, dealt: int, opp: bool) -> void:
	if dealt <= 0 or a.get_damage_counters() == 0:
		return
	var before := a.current_hp
	await main.card_ops.heal_pokemon(a, dealt, opp)
	if main._should_bail() or a.current_hp <= before: return
	await main.show_message(_named(a) + " HEALED %d DAMAGE!" % (a.current_hp - before))

func _super_drain(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail() or dealt <= 0: return dealt
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return dealt
	if heads:
		await _drain(a, dealt, opp)
	else:
		await main.show_message("TAILS! NOTHING IS DRAINED!")
	return dealt

func _magic_dust(_atk: Dictionary, _a: card_object, d: card_object, opp: bool) -> int:
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return 0
	if not heads:
		await main.show_message("TAILS! MAGIC DUST HAD NO EFFECT!")
		return 0
	if fx.is_protected_from_effects(d): return 0
	var allowed := ["Asleep", "Confused", "Paralyzed", "Poisoned"]
	var status: String = await fx.choose_special_condition(opp, "MAGIC DUST!", fx.r3_cpu_best_condition(d, allowed), allowed)
	if main._should_bail(): return 0
	main.card_ops.apply_status(d, status, not opp)
	await main.show_message("MAGIC DUST! " + _named(d) + " IS NOW " + status.to_upper() + "!")
	return 0

func _spiral_dive(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	await fx.execute_spiral_dive(a, opp)
	return 10

func _vacuum_cut(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _hit_flat(a, d, opp, _vacuum_cut_damage(atk, d))

func _vacuum_cut_damage(atk: Dictionary, d: card_object) -> int:
	var resists: bool = d != null and (d.temporary_resistance != "" or not d.metadata.get("resistances", []).is_empty())
	return 40 if resists else _base(atk)

func _amnesia(_atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	if not fx.is_protected_from_effects(d):
		await fx.execute_amnesia(a, d, opp)
	return 0

func _pain_amplifier(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	await fx.execute_pain_amplifier(a, opp)
	return 0

func _telekinesis(_atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	await fx.execute_snipe_no_wr(a, d, opp, 30)
	return 30

func _quick_dive(_atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	await fx.execute_snipe_no_wr(a, d, opp, 30, true, true)
	return 30

func _feint_attack(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	var target: card_object = await _pick_foe(_foe_all(opp), opp, "FEINT ATTACK", "Choose 1 of your opponent's Pokémon to take 20 damage", 20)
	if main._should_bail() or target == null: return 0
	if target == _foe_active(opp):
		await fx.execute_swift(a, target, opp, 20)
		return 20
	await main.card_ops.apply_bench_damage(target, 20, not opp, false)
	if main._should_bail(): return 0
	await main.show_message("20 DAMAGE TO " + _named(target) + "!")
	return 0

func _poison_bite(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail() or dealt <= 0: return dealt
	if d.current_hp > 0 and not fx.is_protected_from_effects(d) and not main.card_ops.status_would_be_blocked(d, "Poisoned", not opp):
		main.card_ops.apply_status(d, "Poisoned", not opp)
		await main.show_message(_named(d) + " IS NOW POISONED!")
		if main._should_bail(): return dealt
	await _drain(a, dealt, opp)
	return dealt

func _quick_rotation(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	a.set_effect(QUICK_ROTATION, "until_benched")
	a.boost_set_turn = main.turn_number
	main.update_status_icons(a, opp)
	await main.show_message(_named(a) + " STARTS TO SPIN! ITS NEXT SPINNING HEAD DOES 40 DAMAGE!")
	return 0

func _spinning_head(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, 40 if a.has_effect(QUICK_ROTATION) else _base(atk))
	if main._should_bail(): return dealt
	a.clear_effect(QUICK_ROTATION)
	main.update_status_icons(a, opp)
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return dealt
	if heads:
		await fx.apply_self_switch(a, opp)
	else:
		await main.show_message("TAILS! " + _named(a) + " STAYS WHERE IT IS!")
	return dealt

func _clumsy_attack(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return 0
	if heads:
		return await _hit(a, d, opp, _base(atk))
	await main.show_message("TAILS! " + _named(a) + " HITS ITS OWN SIDE!")
	if main._should_bail(): return 0
	var victim: card_object = await _pick_own_victim(_own_all(opp), opp, "CLUMSY ATTACK", _base(atk))
	if main._should_bail() or victim == null: return 0
	await fx.gym1_hit_raw(victim, _base(atk), opp)
	if main._should_bail(): return 0
	await main.show_message("%d DAMAGE TO %s!" % [_base(atk), _named(victim)])
	return 0

func _rising_thunder(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail(): return dealt
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return dealt
	var bench := _foe_bench(opp) if heads else _own_bench(opp)
	if bench.is_empty():
		await main.show_message(("HEADS" if heads else "TAILS") + "! BUT THERE IS NO BENCHED POKÉMON TO HIT!")
		return dealt
	var target: card_object = null
	if heads:
		target = await _pick_foe(bench, opp, "RISING THUNDER", "HEADS! Choose an opposing Benched Pokémon to take 20 damage", 20)
	else:
		target = await _pick_own_victim(bench, opp, "RISING THUNDER", 20)
	if main._should_bail() or target == null: return dealt
	await main.card_ops.apply_bench_damage(target, 20, opp != heads)
	if main._should_bail(): return dealt
	await main.show_message("%s! 20 DAMAGE TO %s!" % ["HEADS" if heads else "TAILS", _named(target)])
	return dealt

func _quick_stream(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _hit_then_maybe_leave(atk, a, d, opp, true)

func _slash_turn(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await _hit_then_maybe_leave(atk, a, d, opp, false)

func _hit_then_maybe_leave(atk: Dictionary, a: card_object, d: card_object, opp: bool, needs_bench: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail(): return dealt
	await main.check_all_knockouts()
	if main._should_bail() or not fx._ko_alive(a): return dealt
	if needs_bench and _own_bench(opp).is_empty(): return dealt
	var heads: bool = await main.flip_coin(false, opp)
	if main._should_bail(): return dealt
	if heads:
		await main.show_message("HEADS! " + _named(a) + " STAYS IN PLAY!")
		return dealt
	await main.show_message("TAILS! " + _named(a) + " IS SHUFFLED INTO THE DECK!")
	if main._should_bail(): return dealt
	await _leave_play(a, opp, false)
	return dealt

func _disappear(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail(): return dealt
	await main.check_all_knockouts()
	if main._should_bail() or not fx._ko_alive(a): return dealt
	await main.show_message(_named(a) + " DISAPPEARS BACK TO THE HAND!")
	if main._should_bail(): return dealt
	await _leave_play(a, opp, true)
	return dealt

func _fury_cutter(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await fx.r3_table_flip(atk, a, d, opp, 4, [0, 10, 20, 40, 80])

func _trans_damage(_atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	_discard_all_energy(a, opp)
	var counters: int = a.get_damage_counters()
	if counters == 0:
		await main.show_message("THERE ARE NO DAMAGE COUNTERS TO TRANSFER!")
		return 0
	if fx.is_protected_from_effects(d):
		await main.show_message(_named(d) + " IS PROTECTED! TRANS DAMAGE HAD NO EFFECT!")
		return 0
	a.current_hp = a.get_max_hp()
	main.display_hp_circles_above_align(a, opp)
	await fx.gym1_place_counters(d, counters * 10, not opp)
	if main._should_bail(): return 0
	await main.show_message("%d DAMAGE COUNTER(S) MOVED TO %s!" % [counters, _named(d)])
	return 0

func _twister(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	await fx.execute_neo3_twister(a, d, opp, _base(atk))
	return _base(atk)

func _energy_trick(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	var dealt := await _hit(a, d, opp, _base(atk))
	if main._should_bail() or d.current_hp <= 0: return dealt
	await fx.move_defender_energy_to_bench(d, opp, "ENERGY TRICK")
	return dealt

func _drag_off(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await fx.r3_drag_off_optional(atk, a, d, opp)

func _damage_burn(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	return await fx.execute_ex4_bonus_if(a, d, opp, _base(atk), 20, "counters_ge_1")

func _elemental_burn(_atk: Dictionary, a: card_object, _d: card_object, opp: bool) -> int:
	_discard_all_energy(a, opp)
	await _hit_each(a, _foe_all(opp), opp, 20)
	if main._should_bail(): return 0
	await main.show_message("ELEMENTAL BURN! 20 DAMAGE TO EVERY OPPOSING POKÉMON!")
	return 20

func _dragon_wave(atk: Dictionary, a: card_object, d: card_object, opp: bool) -> int:
	await fx.execute_ex3_discard_two_types(a, d, opp, _base(atk), ["Fire", "Water"])
	return _base(atk)


# ── What the CPU thinks of them ───────────────────────────────────────────────────────────────────

## Damage to the Defending Pokémon as {"min", "max", "expected"}, or {} when the wording in `text` is enough.
func estimate(atk: Dictionary, a: card_object, d: card_object) -> Dictionary:
	if a == null:
		return {}
	var b := _base(atk)
	var own := a.get_damage_counters()
	match String(atk.get("name", "")).to_lower():
		"rage kick": return _spread(b, b + 10 * own, b + 5 * own)
		"chomp": return _spread(b, b + 10 * own, b + 5 * own)
		"hydro blast": return _spread(b, b + 10 * _energy_units(a), b + 5 * _energy_units(a))
		"torrent": return _spread(b, b + 20, b + 10)
		"aqua wave": return _spread(b, b + 40, b + 20)
		"fury cutter": return _spread(b, b + 80, b + 25)
		"clumsy attack": return _spread(0, b, b / 2)
		"super icy wind", "ice throw": return _spread(0, 10, 5)
		"quick dive": return _spread(0, 30, 15)
		"spiral dive": return _spread(10, 10, 10)
		"telekinesis": return _spread(30, 30, 30)
		"feint attack", "elemental burn": return _spread(20, 20, 20)
		"trans damage": return _spread(10 * own, 10 * own, 10 * own)
		"psywave":
			var n: int = 10 * d.attached_energies.size() if d != null else 0
			return _spread(n, n, n)
		"vacuum-cut":
			var v := _vacuum_cut_damage(atk, d)
			return _spread(v, v, v)
		"damage burn":
			var burn := b + (20 if d != null and d.get_damage_counters() > 0 else 0)
			return _spread(burn, burn, burn)
		"spinning head":
			if a.has_effect(QUICK_ROTATION):
				return _spread(40, 40, 40)
		"super metronome":
			var best := 0
			for p in main.card_ops.get_all_pokemon_in_play(not a.is_owner_opp(main)):
				for x in p.metadata.get("attacks", []):
					if not fx.is_copy_attack(x):
						best = maxi(best, int(fx.estimate_attack_damage_range(x, a, d).get("expected", 0)))
			return _spread(0, best, best / 2)
	return {}

func _spread(low: int, high: int, average: int) -> Dictionary:
	return {"min": low, "max": high, "expected": average}

## Score for what the attack does besides damage to the Defending Pokémon and the effects read from `text`.
func cpu_value(atk: Dictionary, me: card_object, foe: card_object, doomed: bool) -> float:
	var bench: Array = main.opponent_bench
	var foe_bench: Array = main.player_bench
	var hurt := _own_all(true).filter(func(p): return p.get_damage_counters() > 0)
	var missing: int = me.get_max_hp() - me.current_hp
	var in_reach := func(damage: int) -> bool: return foe_bench.any(func(p): return p.current_hp <= damage)
	var needs_energy: bool = _own_all(true).any(func(p): return main.powers_and_bodies._cpu_unmet_energy(p) > 0)
	match String(atk.get("name", "")).to_lower():
		"healing touch":
			if bench.is_empty(): return -60.0
			var best := 0
			for p in bench: best = maxi(best, mini(30, p.get_max_hp() - p.current_hp))
			return 0.5 * (best * 0.8 + (40.0 if doomed else -5.0))
		"package delivery":
			if bench.is_empty() or not main.opponent_deck.any(func(c): return c.metadata.get("supertype", "") == "Trainer"): return -200.0
			return 60.0 if doomed else 15.0 - 10.0 * me.attached_energies.size()
		"call will-o-wisp":
			var spent: int = main.opponent_discard_pile.filter(func(c): return c.metadata.get("supertype", "") == "Energy").size()
			return -60.0 if spent == 0 else minf(1.5, spent) * (14.0 if needs_energy else 5.0)
		"transfer pain":
			if hurt.is_empty(): return -60.0
			return 260.0 if foe.current_hp <= 10 or in_reach.call(10) else 30.0
		"see through":
			return -5.0
		"super icy wind", "ice throw":
			return foe_bench.size() * 7.0 + (60.0 if in_reach.call(10) else 0.0)
		"spiral dive":
			return foe_bench.size() * 14.0 + (150.0 if in_reach.call(10) else 0.0)
		"elemental burn":
			return foe_bench.size() * 28.0 + (150.0 if in_reach.call(20) else 0.0)
		"telekinesis":
			return 150.0 if foe.current_hp > 30 and in_reach.call(30) else 0.0
		"feint attack":
			return 150.0 if foe.current_hp > 20 and in_reach.call(20) else 0.0
		"quick dive":
			return 75.0 if foe.current_hp > 30 and in_reach.call(30) else 0.0
		"pain amplifier":
			return 150.0 if _foe_all(true).any(func(p): return p.current_hp <= 10 and p.get_damage_counters() > 0) else 0.0
		"giant wave":
			return 0.0 if doomed else -20.0
		"poison bite":
			return minf(missing, 10.0) * 0.8
		"cotton absorb":
			return minf(missing, 10.0) * 0.8
		"super drain":
			return minf(missing, 30.0) * 0.4
		"healing flash", "sweet song":
			return 0.0 if not hurt.is_empty() else -60.0
		"quick rotation":
			if doomed or me.has_effect(QUICK_ROTATION): return -60.0
			return 25.0 if me.attached_energies.size() < 2 else -10.0
		"clumsy attack":
			return -60.0 if _own_all(true).all(func(p): return p.current_hp <= 30) else -12.0
		"rising thunder":
			return 0.0 if bench.is_empty() else -10.0
		"quick stream":
			return 0.0 if bench.is_empty() else (5.0 if doomed else -15.0)
		"slash turn":
			if bench.is_empty(): return -400.0
			return 5.0 if doomed else -15.0
		"disappear":
			if bench.is_empty(): return -400.0
			return 45.0 if doomed else -10.0
		"trans damage":
			return missing * 0.5 if missing > 0 else -200.0
		"energy trick":
			return 10.0 if not foe_bench.is_empty() and not foe.attached_energies.is_empty() else 0.0
	return 0.0

## Playing a Technical Machine: worth it when its attack beats everything the Active can already do. 0 = not worth it.
func cpu_tm_score(card: card_object, me: card_object, foe: card_object) -> float:
	var doomed: bool = main.cpu_ai.evaluate_ko_threats()["cpu_active_guaranteed_ko"]
	var own := 0.0
	for atk in main.get_attacks_for_card(me):
		own = maxf(own, _worth(atk, me, foe, doomed))
	var gain := -own
	for atk in card.metadata.get("attacks", []):
		gain = maxf(gain, _worth(held_attack(atk, me), me, foe, doomed) - own)
	return 0.0 if gain < 10.0 else clampf(30.0 + gain * 0.5, 32.0, 75.0)

func _worth(atk: Dictionary, me: card_object, foe: card_object, doomed: bool) -> float:
	if main.cpu_ai.get_unmet_energy_count(atk, me) > 0 or main.is_attack_disabled(me, atk.get("name", "")) \
			or fx.attack_unusable_reason(atk, me) != "":
		return 0.0
	var text := String(atk.get("text", ""))
	var flat := "isn't affected by Weakness" in text
	var range_: Dictionary = fx.estimate_attack_damage_range(atk, me, foe)
	var dealt: int = main.calculate_final_damage(int(range_["expected"]), me.get_effective_types(), foe, me, false, flat, flat)["damage"]
	var value := minf(dealt, foe.current_hp)
	if dealt >= foe.current_hp:
		value += 60.0
	var effects: Array = fx.parse_card_text_effects(text, me.metadata.get("name", ""))
	value += main.cpu_ai.score_parsed_effects(effects, foe) * 0.4
	for e in effects:
		if e["type"] == "energy_discard_self":
			value -= 35.0 if int(e.get("count", 1)) == -1 else 8.0 * int(e.get("count", 1))
		elif e["type"] == "self_damage":
			value -= 0.3 * int(e.get("damage", 0))
	return value + main.cpu_ai.cpu_utility_attack_value(atk, me, foe, doomed) * 0.4
