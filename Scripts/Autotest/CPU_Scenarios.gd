extends Node
## CPU v2 (2026-11-14) SCENARIO TESTS: hand-built boards from the user's examples, checking what the CPU decides.
## Run (project folder, Git Bash):
##   "C:/Godot/Godot_v4.6.1-stable_win64_console.exe" --headless --path . res://Scenes/Autotest/CPU_Scenarios.tscn
## Prints PASS / FAIL per scenario and a summary line "SCENARIOS: n passed, m failed". The match scene is never
## opened: Main's script is loaded onto a bare Control (out of the tree, so _ready never runs) with its helper nodes,
## and only the CPU's synchronous scorers are called. Foresight is ON here unless --fair is passed (the game default is off).

const MAIN := "res://Scripts/Main_Match_Gameplay_Scripts/Main_Match_Core_Gameplay_Script.gd"
const HELPERS := {
	"attack_effects": "res://Scripts/Main_Match_Gameplay_Scripts/Attack_Effects.gd",
	"trainer_effects": "res://Scripts/Main_Match_Gameplay_Scripts/Trainer_Effects.gd",
	"cpu_ai": "res://Scripts/Main_Match_Gameplay_Scripts/CPU_AI.gd",
	"powers_and_bodies": "res://Scripts/Main_Match_Gameplay_Scripts/Powers_And_Bodies_Effects.gd",
	"special_energy_effects": "res://Scripts/Main_Match_Gameplay_Scripts/Special_Energy_Effects.gd",
	"card_ops": "res://Scripts/Main_Match_Gameplay_Scripts/Card_Ops.gd",
	"match_effects": "res://Scripts/Main_Match_Gameplay_Scripts/Match_Effects.gd",
	"tutorial": "res://Scripts/Main_Match_Gameplay_Scripts/Tutorial_Director.gd",   # 2026-11-24: read by cpu_phase_attack (dry_attack)
}
const CpuWeights = preload("res://Scripts/Main_Match_Gameplay_Scripts/CPU_Weights.gd")

var m
var ai
var passed := 0
var failed := 0
var fails: Array = []

func _ready() -> void:
	m = Control.new()
	m.set_script(load(MAIN))
	for k in HELPERS:
		var n = load(HELPERS[k]).new()
		m.add_child(n)
		n.main = m
		m.set(k, n)
	ai = m.cpu_ai
	CpuWeights.cheat_cards = 1.0
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		if a == "--fair":
			CpuWeights.cheat_cards = 0.0   # the game's default: no foresight (scenarios marked [foresight] need it)
	for meth in get_method_list():
		var nm: String = meth["name"]
		if nm.begins_with("sc_") and (only == "" or only in nm):
			_reset()
			call(nm)
	print("SCENARIOS: ", passed, " passed, ", failed, " failed")
	for f in fails:
		print("  FAILED: ", f)
	get_tree().quit()

# ── board building ───────────────────────────────────────────────────────────────────────────────────────────────
func c(uid: String) -> card_object:
	var k := card_object.new(uid, m.get_card_metadata(uid))
	k.current_hp = k.get_max_hp()
	return k

func cards(uids: Array) -> Array:
	var out: Array = []
	for u in uids:
		out.append(c(u))
	return out

func _reset() -> void:
	m.turn_number = 7
	for side in ["player_", "opponent_"]:
		m.set(side + "active_pokemon", null)
		m.set(side + "bench", [])
		m.set(side + "hand", [])
		m.set(side + "deck", [])
		m.set(side + "discard_pile", [])
		m.set(side + "prize_cards", cards(["base1-97", "base1-97", "base1-97", "base1-97", "base1-97", "base1-97"]))
		m.set(side + "energy_played_this_turn", false)
		m.set(side + "retreated_this_turn", false)
	m.current_stadium_card = null
	m.trainer_effects.opponent_trainer_locked = false
	ai.cpu_trainer_phase = "early"
	ai.cpu_replacers_this_turn = 0
	ai.cpu_stale_turns = 0
	ai.cpu_undeveloped_draw = false
	ai._cpu_search_plan = {}
	ai._known_top = []
	ai.invalidate_cpu_evaluation()

## A Pokémon in play: energies by uid, damage taken.
func mon(uid: String, energies: Array = [], damage: int = 0) -> card_object:
	var p := c(uid)
	for e in energies:
		var ec := c(e)
		ec.current_location = "attached"
		p.attached_energies.append(ec)
	p.current_hp -= damage
	p.placed_on_field_this_turn = false
	return p

func cpu_active(p: card_object) -> card_object:
	p.current_location = "active"
	m.opponent_active_pokemon = p
	return p

func cpu_bench(p: card_object) -> card_object:
	p.current_location = "bench"
	m.opponent_bench.append(p)
	return p

func foe(p: card_object) -> card_object:
	p.current_location = "active"
	m.player_active_pokemon = p
	return p

func hand(uids: Array) -> Array:
	var h := cards(uids)
	for k in h:
		k.current_location = "hand"
	m.opponent_hand.append_array(h)
	return h

## Deck top first; padded with filler so draw cards are legal.
func deck(uids: Array, filler: String = "base1-97", pad: int = 25) -> Array:
	var d := cards(uids)
	for i in pad:
		d.append(c(filler))
	m.opponent_deck = d
	return d

func find(pile: Array, card_name: String) -> card_object:
	for k in pile:
		if k.metadata.get("name", "") == card_name:
			return k
	return null

## A check that only means something with foresight on (skipped under --fair).
func check_fs(label: String, ok: bool, detail: String = "") -> void:
	if CpuWeights.cheat_cards < 1.0:
		print("SKIP  ", label, "  [needs foresight]")
		return
	check(label, ok, detail)

func check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("PASS  ", label, ("  [" + detail + "]") if detail != "" else "")
	else:
		failed += 1
		fails.append(label + "  [" + detail + "]")
		print("FAIL  ", label, "  [", detail, "]")

## The CPU's attach choice: {"pokemon", "energy", "score"} over every hand Energy × field Pokémon.
func best_attach() -> Dictionary:
	ai.invalidate_cpu_evaluation()
	var ev: Dictionary = ai.get_cpu_evaluation()
	var best := {"score": -INF}
	for p in ai.get_all_cpu_field_pokemon():
		var pd: Dictionary = ev["pokemon_data"].get(p.get_instance_id(), {})
		for e in m.opponent_hand:
			if e.metadata.get("supertype", "") != "Energy":
				continue
			var s: float = ai.score_energy_pair(p, e, ev, pd)
			if s > float(best["score"]):
				best = {"pokemon": p, "energy": e, "score": s}
	return best

func cs_plan() -> Dictionary:
	var cs := find(m.opponent_hand, "Computer Search")
	var s: float = ai.cpu_score_trainer_for_play(cs)
	var plan: Dictionary = ai._cpu_search_plan
	return {"score": s, "card": plan.get("card"), "discards": plan.get("discards", []), "played": s > ai.CPU_TRAINER_PLAY_THRESHOLD}

func nm(k) -> String:
	return "none" if k == null else String(k.metadata.get("name", ""))

# ── the user's Computer Search examples ──────────────────────────────────────────────────────────────────────────
func sc_cs_two_energy_then_oak() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	foe(mon("base1-52", ["base1-97"]))
	hand(["base1-71", "base1-98", "base1-102"])
	deck(["base1-99", "base1-91", "base1-88", "base1-99"])
	var r := cs_plan()
	check("CS + 2 Energy -> searches Professor Oak", r["played"] and nm(r["card"]) == "Professor Oak", "score %d pick %s" % [r["score"], nm(r["card"])])

func sc_cs_wartortle_to_blastoise() -> void:
	cpu_active(mon("base1-42", ["base1-102", "base1-102", "base1-102", "base1-102"]))
	cpu_bench(mon("base1-63"))
	foe(mon("base1-56", ["base1-97"]))
	hand(["base1-71", "base1-102", "base1-102", "base1-102"])
	deck(["base1-91", "base1-88", "base1-2", "base1-63"])
	m.opponent_energy_played_this_turn = true
	var r := cs_plan()
	check("Wartortle with 4 Water -> searches Blastoise", r["played"] and nm(r["card"]) == "Blastoise", "score %d pick %s" % [r["score"], nm(r["card"])])

func sc_cs_basic_for_stage1() -> void:
	cpu_active(mon("base1-63", ["base1-102"]))
	foe(mon("base1-61"))
	hand(["base1-71", "base1-30", "base1-99", "base1-99", "base1-99", "base1-102", "base1-102", "base1-102"])
	deck(["base1-91", "base1-44", "base1-88"])
	m.opponent_energy_played_this_turn = true   # (before the attach it waits - see sc_cs_waits_for_attach)
	var r := cs_plan()
	var kept: bool = not r["discards"].any(func(k): return k.metadata.get("name", "") == "Ivysaur")
	check("6 Energy + Ivysaur, no Bulbasaur -> searches Bulbasaur, keeps Ivysaur", r["played"] and nm(r["card"]) == "Bulbasaur" and kept, "score %d pick %s" % [r["score"], nm(r["card"])])

func sc_cs_status_evolution() -> void:
	var a := cpu_active(mon("base1-46", ["base1-98", "base1-98"]))
	a.special_condition = "Confused"
	a.is_poisoned = true
	cpu_bench(mon("base1-61"))
	foe(mon("base1-63", ["base1-102"]))
	hand(["base1-71", "base1-97", "base1-97", "base1-97"])
	deck(["base1-91", "base1-24", "base1-88"])
	m.opponent_energy_played_this_turn = true
	var r := cs_plan()
	check("Confused + Poisoned Charmander -> searches Charmeleon", r["played"] and nm(r["card"]) == "Charmeleon", "score %d pick %s" % [r["score"], nm(r["card"])])

func sc_cs_dce_unlocks_ko() -> void:
	cpu_active(mon("base2-54"))
	cpu_bench(mon("base1-61"))
	foe(mon("base1-63", ["base1-102"], 20))
	hand(["base1-71", "base1-97", "base1-97", "base1-98"])
	deck(["base1-91", "base1-96", "base1-88"])
	var r := cs_plan()
	check("Jigglypuff with no Energy vs 20 HP foe -> searches DCE", r["played"] and nm(r["card"]) == "Double Colorless Energy", "score %d pick %s" % [r["score"], nm(r["card"])])

func sc_cs_never_bill() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	cpu_bench(mon("base1-61"))
	foe(mon("base1-52", ["base1-97"]))
	hand(["base1-71", "base1-98", "base1-61", "base1-94", "base1-84"])
	deck(["base1-91", "base1-91", "base1-99"])
	var r := cs_plan()
	check("Nothing needed -> Computer Search held, never Bill", not r["played"] and nm(r["card"]) != "Bill", "score %d pick %s" % [r["score"], nm(r["card"])])

func sc_cs_pluspower_ko() -> void:
	cpu_active(mon("base1-46", ["base1-98", "base1-97"]))
	cpu_bench(mon("base1-61"))
	foe(mon("base1-52", ["base1-97"], 10))   # Machop 40 HP left, Ember does 30
	hand(["base1-71", "base1-97", "base1-97", "base1-97"])
	deck(["base1-91", "base1-84", "base1-88"])
	m.opponent_energy_played_this_turn = true
	var r := cs_plan()
	check("Ember 30 vs 40 HP -> searches PlusPower", r["played"] and nm(r["card"]) == "PlusPower", "score %d pick %s" % [r["score"], nm(r["card"])])

func sc_cs_charmeleon_to_charizard() -> void:
	cpu_active(mon("base1-24", ["base1-98", "base1-98", "base1-98", "base1-98"]))
	cpu_bench(mon("base1-61"))
	foe(mon("base1-63", ["base1-102"]))
	hand(["base1-71", "base1-97", "base1-97"])
	deck(["base1-91", "base1-4", "base1-88"])
	m.opponent_energy_played_this_turn = true   # the 4th Fire went on first; then the search
	var r := cs_plan()
	check("Charmeleon with 3 Fire -> searches Charizard", r["played"] and nm(r["card"]) == "Charizard", "score %d pick %s" % [r["score"], nm(r["card"])])

# ── Professor Oak discipline ─────────────────────────────────────────────────────────────────────────────────────
func sc_second_oak_held_with_potions() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	cpu_bench(mon("base1-61"))
	foe(mon("base1-52", ["base1-97"]))
	hand(["base1-94", "base1-94", "base1-98", "base1-98", "base1-97", "base1-97", "base1-88"])
	deck(["base1-99"], "base1-99", 30)
	m.opponent_energy_played_this_turn = true
	ai.cpu_replacers_this_turn = 1
	ai.cpu_trainer_phase = "late"
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Professor Oak"))
	check("Second Oak with 2 Potions + 4 Energy -> held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

func sc_second_oak_dead_hand_ok() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	for i in 5:
		cpu_bench(mon("base1-61"))
	foe(mon("base1-52", ["base1-97"]))
	hand(["base1-98", "base1-98", "base1-97", "base1-61", "base1-88"])
	deck(["base1-99"], "base1-99", 30)
	m.opponent_energy_played_this_turn = true
	ai.cpu_replacers_this_turn = 1
	ai.cpu_trainer_phase = "late"
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Professor Oak"))
	check("Second Oak into a dead hand (Energy used, bench full) -> played", s > ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

func sc_oak_keeps_stage2_when_piece_coming() -> void:
	cpu_active(mon("base1-63", ["base1-102"]))
	foe(mon("base1-61"))
	hand(["base1-2", "base1-98", "base1-88"])
	deck(["base1-42", "base1-99"])
	m.opponent_energy_played_this_turn = true
	ai.cpu_trainer_phase = "late"
	var s: float = ai.cpu_score_trainer_card(find(m.opponent_hand, "Professor Oak"))
	check("Blastoise in hand, Wartortle is the next draw -> no Oak", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

func sc_oak_dumps_stuck_stage2() -> void:
	cpu_active(mon("base1-63", ["base1-102"]))
	foe(mon("base1-61"))
	hand(["base1-2", "base1-98", "base1-88"])
	deck(["base1-99", "base1-99", "base1-99"])
	m.opponent_energy_played_this_turn = true
	ai.cpu_stale_turns = 2
	ai.cpu_trainer_phase = "late"
	var s: float = ai.cpu_score_trainer_card(find(m.opponent_hand, "Professor Oak"))
	check("Blastoise stuck (no Wartortle coming, hand stale) -> Oak allowed", s > ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

func sc_oak_now_when_second_oak_coming() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	foe(mon("base1-52"))
	hand(["base1-98", "base1-97", "base1-97", "base1-94", "base1-84", "base1-93", "base1-88"])
	deck(["base1-88", "base1-99"], "base1-99", 30)
	m.opponent_energy_played_this_turn = true
	ai.cpu_trainer_phase = "late"
	var with_next: float = ai.cpu_score_trainer_card(find(m.opponent_hand, "Professor Oak"))
	deck(["base1-99", "base1-99"], "base1-99", 30)
	var without: float = ai.cpu_score_trainer_card(find(m.opponent_hand, "Professor Oak"))
	check_fs("A second Oak is the next draw -> Oak now scores higher", with_next > without, "%d vs %d" % [with_next, without])

# ── Energy ──────────────────────────────────────────────────────────────────────────────────────────────────────────
func sc_rhyhorn_no_wasted_grass() -> void:
	cpu_active(mon("base2-61", ["base1-99", "base1-98"]))
	cpu_bench(mon("base2-59"))
	cpu_bench(mon("base1-46"))
	foe(mon("base1-61"))
	hand(["base1-99"])
	deck(["base1-97"])
	var b := best_attach()
	check("Rhyhorn (Grass+Fire, needs Fighting) -> Grass goes to the Bench", b["pokemon"] != m.opponent_active_pokemon, "%s -> %s (%d)" % [nm(b["energy"]), nm(b["pokemon"]), b["score"]])

func sc_rhyhorn_fighting_unlocks() -> void:
	cpu_active(mon("base2-61", ["base1-99", "base1-98"]))
	cpu_bench(mon("base2-59"))
	foe(mon("base1-61"))
	hand(["base1-99", "base1-97"])
	deck(["base1-97"])
	var b := best_attach()
	check("Rhyhorn + Fighting in hand -> Fighting to Rhyhorn", b["pokemon"] == m.opponent_active_pokemon and nm(b["energy"]) == "Fighting Energy", "%s -> %s (%d)" % [nm(b["energy"]), nm(b["pokemon"]), b["score"]])

func sc_rhyhorn_full_bench_gets_energy() -> void:
	cpu_active(mon("base2-61", ["base1-99", "base1-98", "base1-97"]))
	cpu_bench(mon("base2-61"))
	cpu_bench(mon("base1-46"))
	foe(mon("base1-61"))
	hand(["base1-97"])
	deck(["base1-99"])
	var b := best_attach()
	check("Fully powered Rhyhorn, spare Fighting -> Benched Pokémon", b["pokemon"] != m.opponent_active_pokemon, "%s -> %s (%d)" % [nm(b["energy"]), nm(b["pokemon"]), b["score"]])

func sc_energy_search_fetches_missing_type() -> void:
	cpu_active(mon("base2-61"))
	cpu_bench(mon("base2-59"))
	foe(mon("base1-61"))
	hand(["base1-99", "base3-59"])
	deck([])
	var f: float = ai.cpu_energy_fetch_value(c("base1-97"))
	var g: float = ai.cpu_energy_fetch_value(c("base1-99"))
	check("Rhyhorn + Paras, Grass in hand -> Fighting is the fetch", f > g, "fighting %d grass %d" % [f, g])

func sc_energy_retrieval_full_hand() -> void:
	cpu_active(mon("base2-4", ["base1-100"]))
	foe(mon("base1-61"))
	hand(["base1-81", "base1-100", "base1-100", "base1-100", "base1-102", "base1-102"])
	m.opponent_discard_pile = cards(["base1-100", "base1-100", "base1-102"])
	deck(["base1-99"])
	m.opponent_energy_played_this_turn = true
	var s: float = ai.cpu_score_trainer_card(find(m.opponent_hand, "Energy Retrieval"))
	check("Energy Retrieval into a hand of 5 Energy -> held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ── discards ────────────────────────────────────────────────────────────────────────────────────────────────────────
func sc_dce_kept_for_kangaskhan() -> void:
	cpu_active(mon("base1-52", ["base1-97"]))
	foe(mon("base1-61"))
	hand(["base1-96", "base1-97", "base1-97"])
	deck(["base2-5", "base1-99"])
	var v: float = m.trainer_effects._score_card_for_discard(find(m.opponent_hand, "Double Colorless Energy"))
	check("DCE with Kangaskhan still in the deck -> kept", v >= 60.0, "keep %d" % v)

func sc_dce_dumped_when_useless() -> void:
	cpu_active(mon("base1-52", ["base1-97"]))
	foe(mon("base1-61"))
	hand(["base1-96", "base1-97", "base1-97"])
	deck(["base1-97", "base1-97", "base1-97", "base1-97", "base1-97"])
	var v: float = m.trainer_effects._score_card_for_discard(find(m.opponent_hand, "Double Colorless Energy"))
	check("DCE that nothing can use -> first to go", v <= 20.0, "keep %d" % v)

func sc_bill_never_discarded() -> void:
	cpu_active(mon("base1-52", ["base1-97"]))
	foe(mon("base1-61"))
	hand(["base1-91", "base1-97", "base1-97", "base1-94"])
	deck(["base1-99"])
	var d: Array = m.trainer_effects.cpu_get_discard_priority(m.opponent_hand, 3)
	check("Bill is the last card discarded", not d.any(func(k): return k.metadata.get("name", "") == "Bill"), str(d.map(func(k): return k.metadata.get("name", ""))))

# ── Rainbow, lock pieces ────────────────────────────────────────────────────────────────────────────────────────────
func sc_rainbow_unlocks_active() -> void:
	cpu_active(mon("base1-46", ["base1-102"]))       # Charmander: Ember needs Fire + 1
	cpu_bench(mon("base1-44"))                        # Bulbasaur wants Grass
	foe(mon("base1-61"))
	hand(["base5-17", "base1-99"])
	deck(["base1-97"])
	var b := best_attach()
	check("Wrong basic in hand, Rainbow lets the Active attack -> Rainbow to Active", nm(b["energy"]) == "Rainbow Energy" and b["pokemon"] == m.opponent_active_pokemon, "%s -> %s (%d)" % [nm(b["energy"]), nm(b["pokemon"]), b["score"]])

func sc_rainbow_avoided_when_basic_fits() -> void:
	cpu_active(mon("base1-46"))
	foe(mon("base1-61"))
	hand(["base5-17", "base1-98"])
	deck(["base1-97"])
	var b := best_attach()
	check("Fire in hand fits -> Fire, not Rainbow", nm(b["energy"]) == "Fire Energy", "%s -> %s (%d)" % [nm(b["energy"]), nm(b["pokemon"]), b["score"]])

func sc_vileplume_after_trainers() -> void:
	cpu_active(mon("base5-36", ["base1-99"]))
	foe(mon("base1-61"))
	hand(["base5-13", "base1-91"])
	deck(["base1-97", "base1-97", "base1-97", "base1-97"])
	var vp := find(m.opponent_hand, "Dark Vileplume")
	var held: bool = ai.cpu_should_defer_lock(vp, [])
	m.opponent_hand.erase(find(m.opponent_hand, "Bill"))
	var free: bool = not ai.cpu_should_defer_lock(vp, [])
	check("Dark Vileplume waits while Bill is in hand, goes on once it isn't", held and free, "held %s free %s kind %s" % [held, free, ai.cpu_lock_kind(vp)])

func sc_aerodactyl_after_other_evolutions() -> void:
	var aero := c("base3-1")
	var other := {"evo_card": c("base1-24"), "score": 120.0}
	var held: bool = ai.cpu_should_defer_lock(aero, [{"evo_card": aero, "score": 100.0}, other])
	var free: bool = not ai.cpu_should_defer_lock(aero, [{"evo_card": aero, "score": 100.0}])
	check("Aerodactyl waits for the Charmeleon evolution, then goes on", held and free, "held %s free %s kind %s" % [held, free, ai.cpu_lock_kind(aero)])

func sc_rhyhorn_bench_before_deck_rhydon() -> void:
	cpu_active(mon("base2-61", ["base1-99", "base1-98", "base1-99", "base1-98", "base1-97", "base1-97"]))
	cpu_bench(mon("base2-61"))
	cpu_bench(mon("base2-41"))
	cpu_bench(mon("base1-46"))
	foe(mon("base1-65", ["base1-102"]))
	hand(["base1-97", "base1-84"])
	deck(["base1-99", "base1-91", "base2-45"])   # Rhydon somewhere in the deck
	var b := best_attach()
	check("Paid Rhyhorn, Rhydon only in the deck -> Fighting to the Bench", b["pokemon"] != m.opponent_active_pokemon, "%s -> %s (%d)" % [nm(b["energy"]), nm(b["pokemon"]), b["score"]])

func sc_no_energy_on_clefairy_doll() -> void:
	var doll := c("base1-70")
	doll.is_bench_token = true
	doll.current_hp = 10
	cpu_active(doll)
	foe(mon("base1-61"))
	hand(["base1-102"])
	deck(["base1-97"])
	var dead: bool = ai._cpu_energy_dead_target(doll, m.opponent_hand[0])
	check("Clefairy Doll is never an Energy target", dead, "dead %s" % dead)

# ── AUDIT 2026-11-16 ─────────────────────────────────────────────────────────────────────────────────────────────────
func sc_power_saver_still_takes_energy() -> void:
	var g := cpu_active(mon("ex4-9"))   # Team Magma's Groudon: Power Saver locks its attacks for now
	foe(mon("base1-61"))
	hand(["base1-97"])
	deck(["base1-97"])
	var dead: bool = ai._cpu_energy_dead_target(g, m.opponent_hand[0])
	check("Power Saver Groudon (attacks locked for now) still takes Energy", not dead, "dead %s" % dead)

func sc_boost_energy_not_wasted_on_bench() -> void:
	cpu_active(mon("base1-42", ["base1-102"]))
	var bench_mon := cpu_bench(mon("base1-46"))
	foe(mon("base1-61"))
	var boost: card_object = hand(["ex8-93"])[0]
	var on_bench: bool = ai._cpu_one_turn_energy_wasted(bench_mon, boost)
	var on_active: bool = ai._cpu_one_turn_energy_wasted(m.opponent_active_pokemon, boost)
	check("Boost Energy (gone at end of turn): not on the Bench, yes when it unlocks the Active's Bite", on_bench and not on_active, "bench wasted %s, active wasted %s" % [on_bench, on_active])

func sc_no_deck_out_draw_attack() -> void:
	cpu_active(mon("ex15-19", ["base1-97"]))   # Lickitung δ: Lap Up = draw 2, no damage
	foe(mon("base1-61"))
	var lap_up: Dictionary = m.opponent_active_pokemon.metadata["attacks"][0]
	deck(["base1-97"], "base1-97", 0)
	var last_card: bool = ai._cpu_attack_decks_out(lap_up)
	deck(["base1-97"], "base1-97", 10)
	var plenty: bool = ai._cpu_attack_decks_out(lap_up)
	check("Lap Up with 1 card left is skipped, with 11 it is fine", last_card and not plenty, "1 left %s, 11 left %s" % [last_card, plenty])

func sc_cs_waits_for_attach() -> void:
	cpu_active(mon("base1-42", ["base1-102", "base1-102", "base1-102"]))
	cpu_bench(mon("base1-63"))
	foe(mon("base1-56", ["base1-97"]))
	hand(["base1-71", "base1-102", "base1-102", "base1-102"])
	deck(["base1-91", "base1-88", "base1-2", "base1-63"])
	ai.cpu_trainer_phase = "early"
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Computer Search"))
	check("CS + 3 Energy, Energy not attached yet -> waits for the attach", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ---- 2026-11-21 SELF-KO RULES (CPU_AI.self_ko_verdict, the user's soft rules) ----
func _verdict(attack_name: String, attack_kos: bool, other_ko: bool, doomed: bool = false) -> Dictionary:
	var me = m.opponent_active_pokemon
	var atk: Dictionary = {}
	for a in me.metadata.get("attacks", []):
		if a.get("name", "") == attack_name:
			atk = a
	var fx: Array = m.attack_effects.parse_card_text_effects(atk.get("text", ""), me.metadata.get("name", ""))
	# Damage vs HP inputs, worked out the way cpu_phase_attack does (no fixed "big target" HP any more).
	var foe_p = m.player_active_pokemon
	var dr: Dictionary = m.attack_effects.estimate_attack_damage_range(atk, me, foe_p)
	var dmg: int = int(m.calculate_final_damage(dr["min"], me.get_effective_types(), foe_p, me)["damage"])
	var atks: Array = m.get_attacks_for_card(me)
	var idx := -1
	for j in range(atks.size()):
		if atks[j].get("name", "") == attack_name:
			idx = j
	var other: int = ai._cpu_best_other_damage(atks, idx, me.get_effective_types())
	return ai.self_ko_verdict(fx, attack_kos, other_ko, {"cpu_active_guaranteed_ko": doomed}, [], dmg, other)

func _prizes(side: String, n: int) -> void:
	m.set(side + "prize_cards", cards(range(n).map(func(_x): return "base1-97")))

func foe_bench_keep() -> void:
	var k := mon("base1-3"); k.current_location = "bench"; m.player_bench.append(k)   # 120 HP: survives any bench splash

func sc_selfko_thunderpunch_last_prize() -> void:
	cpu_active(mon("base1-20", ["base1-100", "base1-100"], 60))   # Electabuzz at 10 HP
	cpu_bench(mon("base1-58"))
	foe_bench_keep()
	foe(mon("base1-58", [], 20))
	_prizes("player_", 1)
	var v := _verdict("Thunderpunch", true, false)
	check("Thunderpunch at 10 HP, player on their last Prize -> avoid (tails loses the game)", bool(v["self_ko"]) and not bool(v["take"]), str(v))

func sc_selfko_thunderpunch_two_prizes() -> void:
	cpu_active(mon("base1-20", ["base1-100", "base1-100"], 60))
	cpu_bench(mon("base1-58"))
	foe_bench_keep()
	foe(mon("base1-58", [], 20))
	_prizes("player_", 2)
	var v := _verdict("Thunderpunch", true, false)
	check("Thunderpunch at 10 HP, player on 2 Prizes -> take the KO (a coin can't lose the game)", bool(v["self_ko"]) and bool(v["take"]), str(v))

func sc_selfko_thunderpunch_20hp() -> void:
	cpu_active(mon("base1-20", ["base1-100", "base1-100"], 50))   # 20 HP: 10 recoil can't KO
	foe_bench_keep()
	foe(mon("base1-58", [], 20))
	_prizes("player_", 1)
	var v := _verdict("Thunderpunch", true, false)
	check("Thunderpunch at 20 HP -> not a self-KO at all", not bool(v["self_ko"]), str(v))

func sc_selfko_thundertackle_no_bench() -> void:
	cpu_active(mon("gym2-11", ["base1-100", "base1-100", "base1-100"], 70))   # Lt. Surge's Raichu at 10 HP, nothing benched
	foe_bench_keep()
	foe(mon("base1-58", [], 0))
	var v := _verdict("Thundertackle", true, false)
	check("Thundertackle at 10 HP with an empty Bench -> avoid (losing our last Pokémon loses)", bool(v["self_ko"]) and not bool(v["take"]), str(v))

func sc_selfko_selfdestruct_wins() -> void:
	cpu_active(mon("base1-9", ["base1-100", "base1-100", "base1-100", "base1-100"]))
	cpu_bench(mon("base1-3"))
	foe_bench_keep()
	foe(mon("base1-46"))
	_prizes("opponent_", 1)
	var v := _verdict("Selfdestruct", true, false)
	check("Selfdestruct for the CPU's last Prize -> take", bool(v["take"]), str(v))

func sc_selfko_selfdestruct_even_no_reason() -> void:
	cpu_active(mon("base1-9", ["base1-100", "base1-100", "base1-100", "base1-100"]))
	cpu_bench(mon("base1-3"))
	foe_bench_keep()
	foe(mon("base1-46", [], 20))   # 30 HP: Thunder Wave KOs it too
	var v := _verdict("Selfdestruct", true, true)
	check("Selfdestruct, 6 v 6 Prizes, Thunder Wave also KOs -> avoid", bool(v["self_ko"]) and not bool(v["take"]), str(v))

func sc_selfko_selfdestruct_bench_exchange() -> void:
	cpu_active(mon("base1-9", ["base1-100", "base1-100", "base1-100", "base1-100"]))
	cpu_bench(mon("base1-3"))
	foe_bench_keep()
	foe(mon("base1-46"))
	var b1 := mon("base1-58", [], 20); b1.current_location = "bench"; m.player_bench.append(b1)
	var b2 := mon("base1-58", [], 30); b2.current_location = "bench"; m.player_bench.append(b2)
	var v := _verdict("Selfdestruct", true, false)
	check("Selfdestruct KOs Active + 2 damaged Benched (3 Prizes for 1) -> take", bool(v["take"]), str(v))

func sc_selfko_selfdestruct_doomed() -> void:
	cpu_active(mon("base1-9", ["base1-100", "base1-100", "base1-100", "base1-100"]))
	cpu_bench(mon("base1-3"))
	foe_bench_keep()
	foe(mon("base1-46", [], 20))
	var v := _verdict("Selfdestruct", true, true, true)
	check("Selfdestruct when our Active is KO'd next turn anyway -> take", bool(v["take"]), str(v))

func sc_selfko_doubleedge_big_target() -> void:
	cpu_active(mon("base1-3", ["base1-97", "base1-97", "base1-97", "base1-97"], 50))   # Chansey 70 HP, 80 recoil
	cpu_bench(mon("base1-58"))
	foe_bench_keep()
	foe(mon("base1-3", [], 40))   # an 80 HP Chansey only Double-edge reaches
	var v := _verdict("Double-edge", true, false)
	check("Double-edge on a big 80 HP target nothing else reaches -> take", bool(v["take"]), str(v))

func sc_selfko_selfdestruct_tanky_target() -> void:
	cpu_active(mon("base1-9", ["base1-100", "base1-100", "base1-100", "base1-100"]))   # Magneton 60 HP, Thunder Wave 30
	cpu_bench(mon("base1-3"))
	foe_bench_keep()
	foe(mon("base1-3", [], 50))   # 70 HP Chansey: Thunder Wave needs 3 turns, Selfdestruct (80) KOs it now
	var v := _verdict("Selfdestruct", true, false)
	check("Selfdestruct on a 70 HP target our 30-damage attack needs 3 turns for -> take", bool(v["take"]), str(v))

func sc_selfko_selfdestruct_two_turn_target() -> void:
	cpu_active(mon("base1-9", ["base1-100", "base1-100", "base1-100", "base1-100"]))   # Magneton 60 HP
	cpu_bench(mon("base1-3"))
	foe_bench_keep()
	foe(mon("base1-46", ["base1-98", "base1-98"]))   # Charmander 50 HP, Ember 30: needs 2 turns on us, Thunder Wave needs 2 on it
	var v := _verdict("Selfdestruct", true, false)
	check("Selfdestruct on a 50 HP target Thunder Wave KOs in 2 turns before it KOs us -> avoid", bool(v["self_ko"]) and not bool(v["take"]), str(v))

func sc_selfko_overkill_rule() -> void:
	cpu_active(mon("base1-9", ["base1-100", "base1-100", "base1-100", "base1-100"]))
	foe(mon("base1-46", [], 20))   # 30 HP
	var big: Dictionary = ai._self_ko_big_target(m.opponent_active_pokemon, m.player_active_pokemon, 80, 10)
	check("an 80-damage self-KO on a 30 HP Pokemon (10-damage chip needs 3 turns) is overkill -> not big", not bool(big["big"]), str(big))
	var big2: Dictionary = ai._self_ko_big_target(m.opponent_active_pokemon, m.player_active_pokemon, 40, 10)
	check("a 40-damage self-KO on the same 30 HP Pokemon -> big (our 10-damage chip needs 3 turns)", bool(big2["big"]), str(big2))

# ---- 2026-11-21 BABY POKÉMON EVOLUTION (Neo rule) ----
func sc_baby_can_evolve_from() -> void:
	var pichu := mon("neo1-12")
	var tyrogue := mon("neo2-66")
	check("Pikachu evolves from Pichu", m.can_evolve_from(c("base1-58"), pichu))
	check("Hitmonchan evolves from Tyrogue", m.can_evolve_from(c("base1-7"), tyrogue))
	check("Raichu does NOT evolve from Pichu", not m.can_evolve_from(c("base1-14"), pichu))
	check("Pichu does NOT evolve from Pikachu", not m.can_evolve_from(c("neo1-12"), mon("base1-58")))
	check("Electabuzz does NOT evolve from Pichu", not m.can_evolve_from(c("base1-20"), pichu))

func sc_baby_cpu_evolves_pichu() -> void:
	m.turn_number = 7
	var pichu := cpu_active(mon("neo1-12"))
	cpu_bench(mon("base1-58"))
	foe(mon("base1-46"))
	var pk: Array = hand(["base1-58"])
	var targets: Array = m.get_valid_evolution_targets(pk[0], true)
	check("CPU: Pikachu in hand can go onto the Active Pichu", targets == [pichu], str(targets.map(func(p): return p.metadata.get("name", ""))))
	pichu.placed_on_field_this_turn = true
	check("...but not onto a Pichu put into play this turn", m.get_valid_evolution_targets(pk[0], true).is_empty())

# ---- 2026-11-21 DOUBLE DISCARD (Continuous Fireball after Energy Drain) ----
func sc_energy_never_discarded_twice() -> void:
	var p := cpu_active(mon("base1-4", ["base1-98", "base1-98", "base1-98"]))   # Charizard, 3 Fire
	foe(mon("base1-58"))
	var e = p.attached_energies[0]
	m.card_ops.discard_energy_from_pokemon(e, true, false, false)
	m.card_ops.discard_energy_from_pokemon(e, true, false, false)   # a stale list discards the same card again
	var n: int = m.opponent_discard_pile.count(e)
	check("An Energy discarded twice lands in the discard pile once", n == 1 and p.attached_energies.size() == 2, "in pile %d, attached %d" % [n, p.attached_energies.size()])

# ---- 2026-11-23 deck test: Pokémon Flute bait + Sabrina's Gaze on a dead hand ----
func _flute_board() -> void:
	cpu_active(mon("base1-20", ["base1-100", "base1-100"]))      # Electabuzz, Thunderpunch 30+ ready
	foe(mon("base1-8"))                                           # Machamp 100 HP: no KO on the Active
	var ab := c("base1-43")                                       # Abra 30 HP in the player's discard
	ab.current_location = "discard"
	m.player_discard_pile = [ab]
	m.player_bench = [mon("base1-58")]
	deck([])

func sc_flute_bait_with_gust() -> void:
	_flute_board()
	hand(["base1-86", "base1-93"])
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Pokémon Flute"))
	var pick = ai.cpu_flute_pick(m.player_discard_pile)
	check("Flute + Gust in hand, discarded Abra KO-able -> Flute played as bait", s > ai.CPU_TRAINER_PLAY_THRESHOLD and nm(pick) == "Abra", "score %d, pick %s" % [s, nm(pick)])

func sc_flute_held_without_gust() -> void:
	_flute_board()
	hand(["base1-86"])
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Pokémon Flute"))
	check("Flute with no Gust in hand -> held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

func sc_flute_held_when_active_is_ko() -> void:
	_flute_board()
	foe(mon("base1-63"))                                          # Squirtle: Electabuzz already KOs it
	hand(["base1-86", "base1-93"])
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Pokémon Flute"))
	check("Flute when the Active is already a sure KO -> held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

func sc_gaze_on_dead_hand() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	for i in 5:
		cpu_bench(mon("base1-46"))
	foe(mon("base1-8"))
	hand(["gym1-125", "base1-97", "base1-97", "base1-99", "base1-58"])   # spare Energy + a Basic with no room
	deck(["base1-99"], "base1-99", 30)
	m.opponent_energy_played_this_turn = true
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Sabrina's Gaze"))
	check("Sabrina's Gaze on a dead hand (Energy used, bench full) -> played", s > ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

func sc_gaze_held_on_live_hand() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	foe(mon("base1-8"))
	hand(["gym1-125", "base1-58", "base1-63", "base1-98"])               # two Basics to bench + an attach
	deck(["base1-99"], "base1-99", 30)
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Sabrina's Gaze"))
	check("Sabrina's Gaze on a hand that can all be played -> held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ── 2026-11-24 match-log check: when a free attack already KOs, don't pay Energy for overkill ─────────────────────────
## The real attack scorer, dry run: the name of the attack the CPU would use ("" = none).
func dry_attack() -> String:
	ai.attack_dry_run = true
	ai.cpu_phase_attack(ai.build_cpu_evaluation())   # synchronous here: no Metronome on these boards
	ai.attack_dry_run = false
	if ai.dry_run_attack < 0:
		return ""
	return String(m.get_attacks_for_card(m.opponent_active_pokemon)[ai.dry_run_attack].get("name", ""))

func sc_ko_slash_over_flamethrower() -> void:
	cpu_active(mon("base1-24", ["base1-98", "base1-98", "base1-98"]))   # Charmeleon, 3 Fire
	cpu_bench(mon("base1-46"))
	foe(mon("base1-58", [], 10))                                         # Pikachu 30/40: Slash (30) already KOs
	var a := dry_attack()
	check("Both KO, Flamethrower discards -> Slash", a == "Slash", a)

func sc_ko_fire_punch_over_flamethrower() -> void:
	cpu_active(mon("base1-36", ["base1-98", "base1-98", "base1-98"]))   # Magmar, 3 Fire
	cpu_bench(mon("base1-46"))
	foe(mon("base1-58", [], 20))                                         # Pikachu 20/40: Fire Punch (30) already KOs
	var a := dry_attack()
	check("Both KO, Flamethrower discards -> Fire Punch", a == "Fire Punch", a)

# ── 2026-11-24 audit: a Pokémon played from the hand is a fresh card (ISSUE #404 class) ────────────────────────────────
func sc_fresh_from_hand_resets_damage() -> void:
	var k := c("base1-58")                  # Pikachu 40 HP, carrying 30 stale damage from an earlier stint in play
	k.current_hp = 10
	m._fresh_from_hand(k)
	check("A damaged card from the hand arrives at full HP", k.current_hp == k.get_max_hp(), "%d/%d" % [k.current_hp, k.get_max_hp()])

# ── ISSUE #557: 0 damage after everything AND no effect that would land = don't attack ────────────────────────────────
func sc_useless_attack_skipped() -> void:
	cpu_active(mon("base1-47", ["base1-97"]))   # Diglett, 1 Fighting: Dig 10
	cpu_bench(mon("base1-46"))
	foe(mon("base1-57"))                        # Pidgey: Fighting resistance -30 -> Dig does 0
	var a := dry_attack()
	check("Dig into Pidgey's -30 Fighting resistance (0 damage, no effect) -> no attack", a == "", a)
	_reset()
	cpu_active(mon("base1-47", ["base1-97"]))
	cpu_bench(mon("base1-46"))
	foe(mon("base1-58"))                        # Pikachu: no resistance
	a = dry_attack()
	check("Dig into Pikachu still attacks", a == "Dig", a)
	_reset()
	cpu_active(mon("base3-46", ["base1-99"]))   # Ekans, 1 Grass: Spit Poison (0 damage, flip -> Poisoned)
	cpu_bench(mon("base1-46"))
	var p := foe(mon("base1-58"))
	a = dry_attack()
	check("Spit Poison on a healthy Pikachu -> used", a == "Spit Poison", a)
	_reset()
	cpu_active(mon("base3-46", ["base1-99"]))
	cpu_bench(mon("base1-46"))
	p = foe(mon("base1-58"))
	p.is_poisoned = true
	p.poison_damage = 10
	a = dry_attack()
	check("Spit Poison on an already Poisoned Pikachu (0 damage, nothing new) -> no attack", a == "", a)

# ── ISSUE #558: Baltoy (Psychic) into Latias δ's -30 Psychic Resistance only scratches it on 2 heads -> walled ──────────
func sc_baltoy_walled_by_latias() -> void:
	cpu_active(mon("ex13-59", ["ex13-109", "ex13-107"]))   # Baltoy: Ram 10, Doubleslap 20x2 coins (Psychic + Water)
	var odd := cpu_bench(mon("ex13-73", ["ex13-109"]))       # Oddish δ: Tackle 10 (Colorless)
	foe(mon("ex13-21", ["ex13-110"]))                         # Latias δ 70, Psychic Resistance -30
	var t = ai._cpu_walled_retreat_target()
	check("Baltoy walled by Latias δ -> retreats into Oddish δ", t == odd, str(t.metadata.get("name", "") if t != null else "none"))

# ── ISSUE #543: δ isn't part of the name for evolving ────────────────────────────────────────────────────────────────
func sc_delta_evolves_from_delta() -> void:
	var oddish_d := c("ex13-73")
	var ok: bool = m.can_evolve_from(c("ex13-42"), oddish_d)
	check("Gloom δ (Evolves from Oddish) can go on Oddish δ", ok, str(ok))

# ── ISSUE #528: the Pokémon promoted after a KO is not one the CPU would Switch straight back out ──────────────────────
func sc_promote_not_switched_out() -> void:
	cpu_bench(mon("base2-5", ["base1-97"]))                  # Kangaskhan, 1 Energy: Fetch only
	var chan := cpu_bench(mon("base1-7", ["base1-97"]))      # Hitmonchan, 1 Fighting: Jab 20
	foe(mon("base1-63", [], 10))                              # Squirtle 30/40
	m.opponent_active_pokemon = null
	var pick = ai.pick_best_bench_replacement(m.opponent_bench, m.player_active_pokemon, ai.build_cpu_evaluation())
	var again = ai._cpu_replacement_swap_target(pick)
	check("Promoted Pokémon would not be swapped out next turn", again == null or again == pick, "%s -> %s" % [pick.metadata.get("name", ""), again.metadata.get("name", "") if again != null else "stay"])
	check("...and it's Hitmonchan", pick == chan, pick.metadata.get("name", ""))

# ── ISSUE #539: Switch waits while the Active can evolve from the hand ───────────────────────────────────────────────
func sc_evolve_before_switch() -> void:
	cpu_active(mon("base1-42", ["base1-102", "base1-102"]))    # Wartortle
	cpu_bench(mon("base1-7", ["base1-97"]))
	foe(mon("base1-58"))
	m.opponent_active_pokemon.placed_on_field_this_turn = false
	hand(["base1-2", "base1-95"])                               # Blastoise + Switch
	check("Wartortle with Blastoise in hand -> evolve first", ai._cpu_active_evolves_from_hand(), "")
	check("...so Switch scores 0 now", ai._cpu_score_switch() <= 0.0, str(ai._cpu_score_switch()))

# ── ISSUE #540: a 3-Energy retreat isn't paid while the Active hits hard right now ──────────────────────────────────
func sc_heavy_retreat_kept_in() -> void:
	cpu_active(mon("base1-2", ["base1-102", "base1-102", "base1-102"], 40))   # Blastoise 60/100, 3 Water, retreat 3
	cpu_bench(mon("base1-63", ["base1-102"]))
	foe(mon("base1-6", ["base1-102", "base1-102", "base1-102"], 40))          # Gyarados 60/100
	var ok: bool = ai.is_retreat_cost_worthwhile(ai.build_cpu_evaluation())
	check("Blastoise (Hydro Pump 40) into a 60 HP Gyarados -> doesn't pay 3 Energy to retreat", not ok, str(ok))

# ── ISSUE #532: Energy-starved Active + next card not an Energy -> Professor Oak even with Stage 2s held ─────────────
func sc_oak_when_energy_starved() -> void:
	cpu_active(mon("base1-52"))                                  # Machop, no Energy
	foe(mon("base1-58", ["base1-100"]))
	hand(["base1-88", "base1-8", "base1-8"])                     # Professor Oak + 2 Machamp
	deck(["base1-58"], "base1-58", 25)                           # no Energy on top
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Professor Oak"))
	check("Starved Machop, top card no Energy -> Oak played", s > ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)
	_reset()
	cpu_active(mon("base1-52"))
	foe(mon("base1-58", ["base1-100"]))
	hand(["base1-88", "base1-8", "base1-8"])
	deck(["base1-97"], "base1-58", 25)                           # a Fighting Energy is next
	ai.cpu_trainer_phase = "mid"
	check("...but not when the next card is an Energy", not ai._cpu_energy_starved(), "")

# ── ISSUE #555: Energy Search is played on sight unless the deck is thin ─────────────────────────────────────────────
func sc_energy_search_rule() -> void:
	cpu_active(mon("base1-58", ["base1-100"]))                  # Pikachu, ready (Gnaw)
	foe(mon("base1-63"))
	hand(["base1-91", "base1-100"])                              # Bill + a Lightning in hand (the scorer is asked directly)
	deck(["base1-100"], "base1-58", 64)                          # 65 cards, 6 Prizes -> always
	var s1: float = ai._cpu_score_energy_fetch(1, false)
	deck(["base1-100"], "base1-58", 19)                          # 20 cards, 6 Prizes, not needed -> hold
	var s2: float = ai._cpu_score_energy_fetch(1, false)
	check("Energy Search: big deck -> play, thin deck & not needed -> hold", s1 > ai.CPU_TRAINER_PLAY_THRESHOLD and s2 < 0.0, "%d / %d" % [s1, s2])

# ── ISSUE #550: a Berry (Pokémon Tool) can be dropped straight onto a full-HP Pokémon ────────────────────────────────
func sc_berry_drop_on_full_hp() -> void:
	var pika := foe(mon("base1-58"))                             # full HP
	var hd = m.hand_drag
	if hd == null:
		hd = load("res://Scripts/Main_Match_Gameplay_Scripts/Hand_Drag.gd").new()
		hd.main = m
	check("Berry may be dropped on a full-HP Pikachu", hd.trainer_drop_ok(c("neo1-99"), pika), "")
	check("...Potion still may not", not hd.trainer_drop_ok(c("base1-94"), pika), "")

# ── ISSUE #548: effect-granted HP is counted and drawn in its own tint ──────────────────────────────────────────────
func sc_bonus_hp_blocks() -> void:
	var p := foe(mon("base1-58"))                                # Pikachu 40
	p.max_hp_override = 60
	p.current_hp = 60
	check("+20 HP from an effect -> bonus 20", m.hp_bonus_of(p) == 20, str(m.hp_bonus_of(p)))
	var row: HBoxContainer = UIKit.make_damage_counters(60, 60, false, 20)
	check("...row tags its last 2 blocks as bonus", int(row.get_meta(UIKit.HP_BONUS_META, 0)) == 2, "")
	check("...bonus fill differs from base fill", UIKit.hp_block_colour(5, 6, false, 2) != UIKit.hp_block_colour(0, 6, false, 2), "")
	row.free()

# ── ISSUE #542: a once-a-turn Power already used greys out; an any-number-of-times Power doesn't ─────────────────────
func sc_used_power_greys_out() -> void:
	var veno := foe(mon("base2-13"))                             # Venomoth - Shift, once during your turn
	var shift: Dictionary = veno.metadata.get("abilities", [])[0]
	var before: bool = m.powers_and_bodies.is_power_usable(veno, shift)
	veno.power_used_this_turn = true
	check("Shift usable, then greyed once used", before and not m.powers_and_bodies.is_power_usable(veno, shift), "")
	var blas := foe(mon("base1-2"))                              # Blastoise - Rain Dance, as often as you like
	blas.power_used_this_turn = true
	var rd: Dictionary = blas.metadata.get("abilities", [])[0]
	check("...Rain Dance stays usable", m.powers_and_bodies.is_power_usable(blas, rd), "")

# ── ISSUE #556: the CPU picks first or second when it wins the opening toss ──────────────────────────────────────────
func sc_cpu_first_or_second() -> void:
	cpu_active(mon("base1-52"))                                  # Machop: Low Kick 20 for one Energy (x2 into Pikachu)
	foe(mon("base1-58"))
	check("Machop into Pikachu -> go SECOND and hit first", not ai.cpu_choose_go_first(), "")
	_reset()
	cpu_active(mon("base1-2"))                                   # Blastoise: nothing for one Energy
	foe(mon("base1-63"))
	check("Blastoise (no 1-Energy attack) -> go FIRST", ai.cpu_choose_go_first(), "")
	_reset()
	cpu_active(mon("base1-52"))
	foe(mon("base1-58"))
	hand(["base1-75", "base1-75"])                               # two Lass
	check("...two Lass in hand -> go FIRST to disrupt", ai.cpu_choose_go_first(), "")

# ── ISSUE #564: Professor Elm's Training Method fetches the missing middle stage ──────────────────────────────────────
func sc_elm_fetches_middle_stage() -> void:
	cpu_active(mon("neo1-81", ["base1-102"]))                    # Totodile
	cpu_bench(mon("neo1-80"))                                    # Totodile
	foe(mon("base1-58"))
	hand(["neo1-5", "ex10-89"])                                  # Feraligatr + Elm's Training Method
	deck(["neo1-31"], "base1-97", 30)                            # Croconaw in the deck
	ai.cpu_trainer_phase = "mid"
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Professor Elm's Training Method"))
	check("Totodile + Feraligatr in hand, Croconaw in deck -> Elm played", s > ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ── ISSUE #564 (the reported board): δ line - Totodile δ in play, Feraligatr δ in hand, Croconaw δ in the deck ─────────
func sc_elm_fetches_delta_middle_stage() -> void:
	cpu_active(mon("ex15-67", ["base1-102"]))                    # Totodile δ
	foe(mon("base1-58"))
	hand(["ex15-2", "ex15-79"])                                  # Feraligatr δ + Elm's Training Method
	deck(["ex15-27"], "base1-97", 30)                            # Croconaw δ
	ai.cpu_trainer_phase = "mid"
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Professor Elm's Training Method"))
	check("Totodile δ + Feraligatr δ, Croconaw δ in deck -> Elm played", s > ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ── ISSUE #560: Buffer Piece only when the hit is over 20 and survivable after -20, or when it stops a Knock Out ───────
func sc_buffer_piece_rule() -> void:
	cpu_active(mon("base1-63"))                                  # Squirtle 40 (no Fighting Weakness)
	foe(mon("base1-52"))                                         # Machop: Low Kick 20 at most
	check("Against a 20-damage hitter -> Buffer Piece held", ai._cpu_score_buffer_piece() <= 0.0, str(ai._cpu_score_buffer_piece()))
	_reset()
	cpu_active(mon("base1-58"))
	foe(mon("base1-58", ["base1-100"]))                          # Pikachu: Thunder Jolt 30 after one more Energy
	check("...against a 30 hit on 40 HP -> played", ai._cpu_score_buffer_piece() > ai.CPU_TRAINER_PLAY_THRESHOLD, str(ai._cpu_score_buffer_piece()))
	_reset()
	cpu_active(mon("base1-58", [], 20))                          # Pikachu 20/40
	foe(mon("base1-58", ["base1-100"]))
	check("...30 into 20 HP: -20 stops the Knock Out -> played", ai._cpu_score_buffer_piece() >= 90.0, str(ai._cpu_score_buffer_piece()))

# ── ISSUE #563: moving a damage counter moves DAMAGE: the source heals 10, the destination takes 10, nothing invented ──
func sc_move_damage_counter() -> void:
	var ralts := cpu_active(mon("ex15-61", [], 20))              # Ralts δ 30/50
	var seadra := foe(mon("ex15-22"))                            # Seadra δ 70/70
	var n: int = m.powers_and_bodies.move_damage_counters(ralts, seadra, 1, "test")
	check("Ralts 30/50 -> Seadra 70/70: Ralts 40, Seadra 60", n == 1 and ralts.current_hp == 40 and seadra.current_hp == 60, "%d / %d" % [ralts.current_hp, seadra.current_hp])
	var n2: int = m.powers_and_bodies.move_damage_counters(seadra, ralts, 3, "test")   # Seadra has only 1 counter
	check("...moving 3 off a Pokémon with 1 moves just 1", n2 == 1 and seadra.current_hp == 70 and ralts.current_hp == 30, "%d / %d" % [seadra.current_hp, ralts.current_hp])
	var n3: int = m.powers_and_bodies.move_damage_counters(seadra, ralts, 1, "test")   # Seadra is full
	check("...nothing moves off a full-HP Pokémon", n3 == 0 and ralts.current_hp == 30, str(ralts.current_hp))

func foe_bench(p: card_object) -> card_object:
	p.current_location = "bench"
	m.player_bench.append(p)
	return p

# ── ISSUE #572 / #575: a sure hit or a sure Special Condition beats a coin-flip Paralysis ────────────────────────────
func sc_sure_damage_over_flip_paralysis() -> void:
	cpu_active(mon("ex13-70", ["ex13-106", "ex13-106"], 20))   # Mankey δ 30/50: Paralyzing Gaze (flip) / Low Kick 20
	cpu_bench(mon("ex13-55"))
	cpu_bench(mon("ex13-75"))
	foe(mon("ex13-59", ["ex13-109"]))                          # Baltoy 50/50, 1 Psychic
	foe_bench(mon("ex13-22", ["ex13-107"]))
	var a := dry_attack()
	check("Mankey δ vs Baltoy 50/50 -> Low Kick (20 sure) over Paralyzing Gaze (flip)", a == "Low Kick", a)

func sc_sure_poison_over_flip_paralysis() -> void:
	cpu_active(mon("ex12-52", ["ex9-105"]))                    # Gastly: Lick (flip Paralysis) / Smog (Poisoned)
	cpu_bench(mon("ex12-64", ["ex9-103"], 20))                 # Skitty 30/50
	foe(mon("ex12-47", ["ex9-101", "ex9-101", "ex9-106"]))      # Weepinbell 70/70
	foe_bench(mon("ex12-80"))
	var a := dry_attack()
	check("Gastly vs Weepinbell 70/70 -> Smog (sure Poison) over Lick (flip Paralysis)", a == "Smog", a)

# ── ISSUE #573: don't flee a threat when this turn's Energy unlocks a sure Knock Out ─────────────────────────────────
func sc_attach_unlocks_ko_no_retreat() -> void:
	cpu_active(mon("ex13-55", ["ex13-110", "ex13-106"], 40))   # Whiscash 40/80: Earthquake 60 needs F+C+C
	cpu_bench(mon("ex13-75"))
	cpu_bench(mon("ex13-70", ["ex13-110"]))
	cpu_bench(mon("ex13-65"))
	foe(mon("ex13-59", ["ex13-109", "ex13-109"], 20))          # Baltoy 30/50: Doubleslap can KO on 2 heads
	hand(["ex13-106", "ex13-50"])
	var ev: Dictionary = ai.build_cpu_evaluation()
	var go: bool = ai.evaluate_retreat_reasons(ev) and ai.is_retreat_cost_worthwhile(ev)
	check("Whiscash + Fire in hand -> Earthquake KOs Baltoy, so no retreat", not go, str(go))

# ── ISSUE #581: don't pay the only Energy to retreat into a Pokémon that can't attack, from a threat that may not land ──
func sc_no_retreat_into_idle_bench() -> void:
	cpu_active(mon("ex10-74", ["ex9-101"]))                    # Snubbull: Lick 10 + flip Paralysis
	cpu_bench(mon("ex10-74", ["ex9-101"]))
	cpu_bench(mon("ex10-75"))                                  # Spinarak, no Energy
	foe(mon("ex10-70", ["ex9-106", "ex9-102"]))                # Pupitar: Rock Throw 40 (x2 on Snubbull) 1 Energy away
	foe_bench(mon("ex10-79"))
	hand(["ex10-95", "ex10-9", "ex10-64"])                     # no Energy in hand
	var ev: Dictionary = ai.build_cpu_evaluation()
	var go: bool = ai.evaluate_retreat_reasons(ev) and ai.is_retreat_cost_worthwhile(ev)
	check("Snubbull (Lick) stays rather than paying its Energy for an Energy-less Spinarak", not go, str(go))

# ── ISSUE #574: promote the Pokémon a Potion in hand saves from the Knock Out ────────────────────────────────────────
func sc_promote_potion_saved() -> void:
	var skitty := cpu_bench(mon("ex12-64", [], 20))            # Skitty 30/50
	cpu_bench(mon("ex12-52", ["ex9-105"]))                     # Gastly 40/40
	foe(mon("ex12-47", ["ex9-101", "ex9-101", "ex9-106"]))      # Weepinbell: Vine Whip 40
	hand(["ex11-101", "ex9-103", "ex11-101", "ex12-65", "ex12-76"])
	m.opponent_active_pokemon = null
	var pick = ai.pick_best_bench_replacement(m.opponent_bench, m.player_active_pokemon, ai.build_cpu_evaluation())
	check("Gastly 40/40 or Skitty 30/50 + Potion vs Vine Whip 40 -> Skitty", pick == skitty, nm(pick))

# ── ISSUE #576: Potion the Benched Pokémon that's next in line (doomed Active) or in range of Bench damage ──────────────
func sc_potion_next_in_line() -> void:
	cpu_active(mon("ex12-52", ["ex9-105"]))                    # Gastly 40/40: Vine Whip 40 KOs it
	var skitty := cpu_bench(mon("ex12-64", ["ex9-103"], 20))   # Skitty 30/50 comes up next
	foe(mon("ex12-47", ["ex9-101", "ex9-101", "ex9-106"]))
	hand(["ex11-101"])
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Potion"))
	var t = ai.cpu_pick_heal_target(ai.get_all_cpu_field_pokemon(), 20)
	check("Doomed Gastly, Skitty 30/50 next -> Potion played on Skitty", s > ai.CPU_TRAINER_PLAY_THRESHOLD and t == skitty, "score %d on %s" % [s, nm(t)])
	_reset()
	cpu_active(mon("base1-63"))                                # Squirtle 40/40, safe
	var pika := cpu_bench(mon("base1-58", [], 20))             # Pikachu 20/40 on the Bench
	foe(mon("ex13-65", ["ex13-110", "ex13-110"]))              # Exeggcute δ: Pebble Throw 20 to a Benched Pokémon
	hand(["ex11-101"])
	s = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Potion"))
	t = ai.cpu_pick_heal_target(ai.get_all_cpu_field_pokemon(), 20)
	check("Bench Pikachu 20/40 in range of Pebble Throw 20 -> Potion played on it", s > ai.CPU_TRAINER_PLAY_THRESHOLD and t == pika, "score %d on %s" % [s, nm(t)])
	_reset()
	cpu_active(mon("base1-63"))
	cpu_bench(mon("base1-58", [], 20))
	foe(mon("base1-63", ["base1-102"]))                        # Squirtle: no Bench damage
	hand(["ex11-101"])
	s = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Potion"))
	check("...no Bench damage and a safe Active -> Potion still held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ISSUE #581 as played: the lookahead picked Spinarak (no Energy, none in hand) over staying with Snubbull's Lick
func sc_lookahead_retreat_veto_581() -> void:
	var saved_fs: float = CpuWeights.cheat_cards
	CpuWeights.cheat_cards = 0.0   # the game's setting: no foresight (with it, the player's held Fighting makes the KO certain)
	cpu_active(mon("ex10-74", ["ex9-101"]))
	cpu_bench(mon("ex10-74", ["ex9-101"]))
	var sp := cpu_bench(mon("ex10-75"))
	var berry := c("ex10-85"); berry.current_location = "attached"; sp.attached_cards.append(berry)
	cpu_bench(mon("ex10-64"))
	foe(mon("ex10-70", ["ex9-106", "ex9-102"]))
	foe_bench(mon("ex10-79"))
	foe_bench(mon("ex10-54", [], 30))
	hand(["ex10-95", "ex10-9"])
	m.player_hand = cards(["ex9-102", "ex10-73", "ex10-61", "ex10-82", "ex9-106"])
	m.turn_number = 11
	var ev: Dictionary = ai.build_cpu_evaluation()
	var la: Dictionary = ai._la().retreat_choice()
	var why: String = ai._cpu_stay_and_fight_reason(ev, la.get("best")) if la.get("best") != null else "no lookahead pick"
	check("Lookahead's retreat into Energy-less Spinarak is vetoed (Snubbull stays to Lick)", why != "" or nm(la.get("best")) == "Snubbull", "%s / %s" % [nm(la.get("best")), why])
	CpuWeights.cheat_cards = saved_fs


# ═══ QA retest 2026-12-07: CPU rows proven headless ════════════════════════════════════════════════════════════════════
# ISSUE #398: hand-replacing draws (Oak) wait until the hand is used, not first thing.
func sc_qa398_oak_held_early() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	foe(mon("base1-52", ["base1-97"]))
	hand(["base1-88", "base1-98", "base1-58", "base1-94"])
	deck(["base1-99"], "base1-99", 30)
	ai.cpu_trainer_phase = "early"
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Professor Oak"))
	check("#398 Oak with Energy + a Basic still to play, early phase -> held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ISSUE #413: PlusPower waits for the late phase (after evolving / Energy / retreat).
func sc_qa413_pluspower_late_only() -> void:
	cpu_active(mon("base1-46", ["base1-98", "base1-97"]))
	foe(mon("base1-52", ["base1-97"], 10))   # Machop 40 HP, Ember 30 -> PlusPower makes the KO
	hand(["base1-84"])
	deck(["base1-99"])
	var pp := find(m.opponent_hand, "PlusPower")
	ai.cpu_trainer_phase = "early"
	var early: float = ai.cpu_score_trainer_for_play(pp)
	ai.cpu_trainer_phase = "late"
	var late: float = ai.cpu_score_trainer_for_play(pp)
	check("#413 PlusPower held early, played late", early <= ai.CPU_TRAINER_PLAY_THRESHOLD and late > ai.CPU_TRAINER_PLAY_THRESHOLD, "early %d late %d" % [early, late])

# ISSUE #400: a type 'surplus' must keep every usable attack usable (Colorless part counted).
func sc_qa400_type_surplus_keeps_attack() -> void:
	var two := cpu_active(mon("base1-46", ["base1-98", "base1-98"]))   # Ember [R][C] paid by 2 Fire
	foe(mon("base1-52"))
	var s2: int = m.powers_and_bodies._cpu_type_surplus(two, "Fire")
	_reset()
	var three := cpu_active(mon("base1-46", ["base1-98", "base1-98", "base1-98"]))
	foe(mon("base1-52"))
	var s3: int = m.powers_and_bodies._cpu_type_surplus(three, "Fire")
	check("#400 Charmander 2 Fire -> 0 spare (Ember needs both); 3 Fire -> 1 spare", s2 == 0 and s3 == 1, "2F=%d 3F=%d" % [s2, s3])

# ISSUE #402: Potion / Full Heal Energy aren't attached when nothing needs them and a useful basic is held.
func sc_qa402_utility_energy_vs_basic() -> void:
	cpu_active(mon("base1-46"))
	foe(mon("base1-52"))
	hand(["base5-82", "base1-98"])
	deck(["base1-97"])
	var b := best_attach()
	_reset()
	cpu_active(mon("base1-46"))
	foe(mon("base1-52"))
	hand(["base5-81", "base1-98"])
	deck(["base1-97"])
	var b2 := best_attach()
	check("#402 undamaged, no status, Fire in hand -> Fire over Potion Energy and over Full Heal Energy", nm(b["energy"]) == "Fire Energy" and nm(b2["energy"]) == "Fire Energy", "%s / %s" % [nm(b["energy"]), nm(b2["energy"])])

# ISSUE #411: Mewtwo walled by Mr. Mime's Invisible Wall retreats into something that can do damage.
func sc_qa411_walled_retreats() -> void:
	cpu_active(mon("basep-3", ["base1-101", "base1-101"]))   # Psyburn 40 -> 0 through Invisible Wall
	var pika := cpu_bench(mon("base1-58", ["base1-100"]))     # Gnaw 10 gets through
	foe(mon("base2-6", ["base1-101"]))
	hand([])
	deck(["base1-97"])
	var tgt = ai._cpu_walled_retreat_target()
	var ev: Dictionary = ai.build_cpu_evaluation()
	var go: bool = ai.evaluate_retreat_reasons(ev) and ai.is_retreat_cost_worthwhile(ev)
	check("#411 walled Mewtwo -> retreat into Pikachu", tgt == pika and go, "target %s, retreat %s" % [nm(tgt), go])

# ISSUE #455: Lure only when the Benched Pokemon is a better target.
func sc_qa455_lure_only_when_better() -> void:
	# Lure does no damage, so a Bench Pokemon is only a better Defending Pokemon if it gets stranded there
	# (can't attack, costly to retreat) while the current one is a live attacker - or the reverse = pointless.
	var nine := cpu_active(mon("base1-12", ["base1-98", "base1-98"]))
	foe(mon("base1-3"))                                   # Chansey, no Energy: already stranded
	foe_bench(mon("base1-58", ["base1-100"]))             # Pikachu, can Gnaw
	var bad: float = ai.cpu_gust_gain(nine, 0)
	_reset()
	nine = cpu_active(mon("base1-12", ["base1-98", "base1-98"]))
	foe(mon("base1-58", ["base1-100"]))                   # live attacker Active
	foe_bench(mon("base1-3"))                             # Chansey, no Energy, Retreat 1 -> stranded if dragged up
	var good: float = ai.cpu_gust_gain(nine, 0)
	check("#455 Lure gain: stranded foe already Active -> <= min (skip); stranded foe on the Bench -> > min (use)", bad <= ai.GUST_MIN_GAIN and good > ai.GUST_MIN_GAIN, "bad %.0f good %.0f" % [bad, good])

# ISSUE #486: Energy Retrieval for one unneeded Energy while holding one we need -> held.
func sc_qa486_energy_retrieval_trade() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))   # Charmander needs 1 more for Ember
	foe(mon("base1-52"))
	hand(["base1-81", "base1-98"])
	m.opponent_discard_pile = cards(["base1-99"])
	deck(["base1-97"])
	var s: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Energy Retrieval"))
	check("#486 ER: discard the Fire we need for one Grass we don't -> held", s <= ai.CPU_TRAINER_PLAY_THRESHOLD, "score %d" % s)

# ISSUE #506: Team Magma Belt is worthless on a Pokemon with no Evolution in the deck.
func sc_qa506_belt_needs_evolution() -> void:
	cpu_active(mon("ex4-9", ["base1-98"]))       # Team Magma's Groudon - never evolves
	foe(mon("base1-52"))
	hand(["ex4-81"])
	deck(["base1-97"])
	var none: float = ai._cpu_score_ex4_belt("Team Magma")
	_reset()
	cpu_active(mon("ex4-9", ["base1-98"]))
	cpu_bench(mon("ex4-64"))                     # Team Magma's Numel, Camerupt in the deck
	foe(mon("base1-52"))
	hand(["ex4-81"])
	deck(["ex4-19"])
	var some: float = ai._cpu_score_ex4_belt("Team Magma")
	check("#506 Belt: only Groudon -> not played; Numel + Camerupt in deck -> playable", none <= ai.CPU_TRAINER_PLAY_THRESHOLD and some > ai.CPU_TRAINER_PLAY_THRESHOLD, "groudon %d numel %d" % [none, some])

# ISSUE #508: Steven's Advice for 1-2 cards is held unless losing / empty hand / KO risk.
func sc_qa508_steven_held() -> void:
	cpu_active(mon("base1-46", ["base1-98"]))
	foe(mon("base1-52"))                          # 1 Pokemon -> draws 1
	hand(["ex5-92", "base1-98", "base1-94"])
	deck(["base1-97"], "base1-97", 30)
	m.turn_number = 2
	var s1: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Steven's Advice"))
	_reset()
	cpu_active(mon("base1-46", ["base1-98"]))
	foe(mon("base1-52"))
	foe_bench(mon("base1-58"))                    # 2 Pokemon -> draws 2, and the CPU is 3 Prizes behind
	hand(["ex5-92", "base1-98", "base1-94"])
	deck(["base1-97"], "base1-97", 30)
	_prizes("player_", 3)
	var s2: float = ai.cpu_score_trainer_for_play(find(m.opponent_hand, "Steven's Advice"))
	check("#508 Steven for 1 card early -> held; for 2 while 3 Prizes behind -> played", s1 <= ai.CPU_TRAINER_PLAY_THRESHOLD and s2 > ai.CPU_TRAINER_PLAY_THRESHOLD, "1 card %d / 2 cards losing %d" % [s1, s2])

# ISSUE #519: Foul Odor (confuses Gloom too) counts as self-harm; Poisonpowder doesn't.
func sc_qa519_self_harm() -> void:
	var gloom := cpu_active(mon("base2-37", ["base1-99", "base1-99"]))
	var atks: Array = gloom.metadata.get("attacks", [])
	var harm := {}
	for a in atks:
		harm[a.get("name", "")] = ai._cpu_attack_self_harm(a, gloom)
	var foe_p := foe(mon("ex4-25", [], 40))     # Carvanha on 10 HP, Poisoned
	foe_p.is_poisoned = true
	foe_p.poison_damage = 10
	var dies: bool = ai.status_damage_before_next_attack(foe_p, false) >= foe_p.current_hp
	check("#519 Foul Odor = self-harm, Poisonpowder not; poisoned 10 HP Carvanha dies anyway", bool(harm.get("Foul Odor", false)) and not bool(harm.get("Poisonpowder", true)) and dies, "%s dies %s" % [str(harm), dies])

# ISSUE #523: a doomed Beedrill gambles PlusPower on Twineedle for the KO.
func sc_qa523_pluspower_final_stand() -> void:
	cpu_active(mon("base1-17", ["base1-99", "base1-99", "base1-99"], 50))   # Beedrill on 30 HP
	foe(mon("base1-8", ["base1-97", "base1-97", "base1-97", "base1-97"], 30))   # Machamp 70 HP left, Seismic Toss 60
	hand(["base1-84", "base1-84"])
	deck(["base1-97"])
	var s: float = ai._cpu_score_pluspower()
	check("#523 doomed Beedrill, Twineedle max 60 + 2 PlusPower >= 70 -> gamble (85)", s >= 85.0, "score %d" % s)

# ISSUE #585: Croconaw (neo1-31) with Water + Lightning can only pay Screech (Jaw Clamp needs W W C). Screech sets up
# +20 on the next hit - it was written off as "does nothing" (0 damage, no parsed effect) and the CPU passed.
func sc_qa585_screech_used() -> void:
	cpu_active(mon("neo1-31", ["base1-102", "base1-100"]))
	foe(mon("neo1-23"))                           # Magby
	deck(["base1-102"], "base1-102", 20)
	var a := dry_attack()
	check("#585 Croconaw W+L -> uses Screech (not pass)", a == "Screech", "picked '%s' skip=%s" % [a, ai.cpu_skip_reason])

# ISSUE #587: after a Knock Out, promote Lanturn (40/70, Lightning + Water, Lightning in hand -> Floodlight next turn)
# over Totodile (40/40, one Lightning - only Bite for 10) and Mantine (no Energy).
func sc_qa587_promote_lanturn() -> void:
	foe(mon("neo1-49"))                                  # Skiploom
	var toto := cpu_bench(mon("neo1-80", ["base1-100"]))
	cpu_bench(mon("neo1-64"))                            # Mantine
	var lan := cpu_bench(mon("neo1-38", ["base1-100", "base1-102"], 30))
	hand(["base1-100"])
	deck(["base1-102"], "base1-102", 20)
	m.opponent_active_pokemon = null
	var pick = ai.pick_best_bench_replacement(m.opponent_bench, m.player_active_pokemon, ai.build_cpu_evaluation())
	check("#587 promote Lanturn (Floodlight next turn) over Totodile (Bite 10)", pick == lan, "picked %s" % (pick.metadata.get("name", "") if pick != null else "none"))

# ISSUE #589: 1 Prize left vs 3. Magneton (10 HP, Burned) can Triple Smash Bagon (40 HP): one heads in three wins the game
# (87.5%). It retreated to Nincada instead - it must stay in and swing.
func sc_qa589_swing_for_the_win() -> void:
	var mag := cpu_active(mon("ex3-35", ["ex1-109", "ex1-109", "ex1-104"], 70))
	mag.is_burned = true
	cpu_bench(mon("ex3-66", ["ex1-104"]))
	cpu_bench(mon("ex3-57", ["ex1-104"], 10))
	foe(mon("ex3-49", ["ex1-106", "ex1-108"]))
	foe_bench(mon("ex3-52", ["ex1-106", "ex1-106"]))
	hand(["ex1-109"])
	deck(["ex1-104"], "ex1-104", 20)
	_prizes("opponent_", 1)
	_prizes("player_", 3)
	var odds: float = ai._cpu_game_winning_ko_chance(m.opponent_active_pokemon, m.player_active_pokemon)
	var go: bool = ai.evaluate_retreat_reasons(ai.build_cpu_evaluation())
	check("#589 1 Prize left, Triple Smash 87.5% to KO -> no retreat", not go and absf(odds - 0.875) < 0.01, "odds %.3f retreat %s" % [odds, go])


## ISSUE #590: every "can't" names the card + effect behind it. Locks are placed the way dispatch_attack /
## activate_power do it (source first), then the player-facing reason texts are read back.
func sc_qa590_cant_names_cause() -> void:
	var poli := cpu_active(mon("base1-38", ["base1-102", "base1-102"]))
	var pika := foe(mon("base1-58", ["base1-100"]))
	foe_bench(mon("basep-1"))
	card_object.set_source("Poliwhirl's Amnesia", poli.get_instance_id())
	pika.set_effect("cant_attack_next_turn", "end_of_turn")
	card_object.set_source("", -1)
	var r1: String = m.attack_effects.attack_unusable_reason(pika.metadata["attacks"][0], pika)
	check("#590 can't attack -> due to Poliwhirl's Amnesia", "due to Poliwhirl's Amnesia" in r1, r1)
	card_object.set_source("Pikachu's Gnaw", pika.get_instance_id())
	pika.disable_attack("Gnaw", "skip_one_turn")
	card_object.set_source("", -1)
	check("#590 own lock -> it used Gnaw last turn", pika.due_to("attack:gnaw") == " (it used Gnaw last turn)", pika.due_to("attack:gnaw"))
	card_object.set_source("Spinarak's String Shot", poli.get_instance_id())
	pika.set_effect("retreat_locked", "until_benched", -1)
	card_object.set_source("", -1)
	var rr: Dictionary = m.can_retreat(false)
	check("#590 retreat lock -> due to Spinarak's String Shot", "due to Spinarak's String Shot" in String(rr.get("reason", "")), String(rr.get("reason", "")))
	cpu_bench(mon("base3-1"))
	var ev: String = m.evolve_block_reason(c("base1-14"))
	check("#590 evolve -> due to Aerodactyl's Prehistoric Power", "due to Aerodactyl's Prehistoric Power" in ev, ev)
