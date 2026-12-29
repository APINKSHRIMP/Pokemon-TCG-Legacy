extends Node

# ═══════════════════════════════════════════════════════════════════════════════════════════
# MATCH EFFECTS — opponent-defined, match-wide rule modifiers.
#
# Opponent entries in NPC_and_Opponent_Data/Characters/*.json may carry a "match_effects" array,
# sibling of "restrictions":
#
#   "match_effects": [
#     {"type": "<effect>", "applies_to": "both"|"player"|"opponent", ...params}
#   ]
#
# "applies_to" is optional (default "both"); "player" = the human, "opponent" = the CPU.
#
# Supported effect types:
#   type_damage_bonus        {pokemon_type:"Fire", amount:20}   that type deals +X attack damage
#   ignore_weakness          {}                                 weakness skipped in damage calc
#   ignore_resistance        {}                                 resistance skipped in damage calc
#   ignore_weakness_and_resistance {}                           both skipped
#   no_retreat               {}                                 retreating is blocked
#   free_retreat             {}                                 retreating costs no energy
#   retreat_cost_modifier    {amount:1}                         added to retreat cost (floor 0)
#   evolved_damage_bonus     {amount:10}                        evolved pokemon deal +X
#   stage_damage_bonus       {basic:0, stage1:10, stage2:20}    per-stage flat attack bonus
#   draw_count               {count:2}                          draw N at turn start instead of 1
#   zero_attack_damage       {}                                 all raw attack damage becomes 0
#   no_healing               {}                                 all healing blocked
#   healing_multiplier       {multiplier:2}                     all healing scaled
#   type_damage_reduction    {pokemon_type:"Grass", amount:20}  damage TO that type reduced by X
#   double_prizes            {}                                 every KO awards 2 prizes
#   powers_blocked           {}                                 all Powers/Bodies off (always both sides)
#   raw_damage_only          {}                                 attacks lose effects; "20x"/"10+" flatten to 20/10
#   rainbow_energy           {}                                 every energy provides any type (DCE provides 2)
#   trainer_discard_cost     {count:1}                          discard N from hand to play a trainer
#   end_of_turn_heal         {amount:10}                        all in-play pokemon heal X at end of turn
#   end_of_turn_damage       {amount:10, from:"the cold"}       all in-play pokemon take X at end of turn
#   no_status_effects        {}                                 special conditions cannot be applied
#   coin_flip_override       {result:"heads"|"tails"}           every coin flip forced
#   energy_attach_full_heal  {}                                 attaching energy fully heals that pokemon
#   energy_attach_halve_hp   {}                                 attaching energy halves HP (round up to 10s, min 10)
#   evolve_full_heal         {}                                 evolving fully heals the pokemon
#   extra_energy_per_turn    {count:2}                          may attach N energy per turn
#   max_hp_modifier          {amount:20}                        all pokemon max HP +/-X (floor 10)
#   poison_damage_multiplier {multiplier:2}                     poison tick damage scaled
#   bench_size_limit         {size:3}                           max bench size
#   opening_hand_size        {count:5}                          opening hand is N cards
#   attack_damage_bonus      {amount:10}                        every attack deals +X
#   damage_reduction         {amount:10}                        every pokemon takes X less from attacks
#   no_weakness              {}                                 these pokemon have no Weakness themselves
#   no_self_damage           {}                                 attacks never hurt their own attacker
#   heads_chance             {percent:75}                       own coin flips land on heads X% of the time
#   attack_energy_to_hand    {}                                 Energy discarded by an attack's own cost or effect returns to hand
#   starting_bench           {card_id:"basep-99", count:3}     the opponent's Bench holds that many copies from the start, taken out of the deck
#   starting_stadium         {card_id:"gym1-115", locked:true} that Stadium is in play from the start, an extra card on top of the deck;
#                                                               locked = it can never be replaced or discarded
#   weakness_multiplier      {pokemon_type:"Water", multiplier:3} Weakness to that type multiplies by X ("applies_to" = the attacker's side)
#
# "pokemon_name" is optional on attack_damage_bonus, damage_reduction, no_weakness, no_self_damage, heads_chance,
# attack_energy_to_hand, no_status_effects, free_retreat, end_of_turn_heal, end_of_turn_damage, ignore_resistance:
# the rule then covers just the pokemon whose name contains it ("Brock's", "Pikachu").
# ignore_resistance also takes "pokemon_type": only attacks of that type ignore it.
# starting_stadium: "applies_to" says whose card it is (the opponent's unless it is "player").
# end_of_turn_heal and end_of_turn_damage also take "active_only" and "own_turn_only" (true = after that side's own
# turn only). end_of_turn_damage: "idle_only" (true = only when that side didn't attack this turn), "from" names what
# hurts them, for the message.
#
# Interaction rules:
#   - no_healing beats all healing (multiplier, end-of-turn, attach/evolve full heals).
#   - zero_attack_damage is applied LAST in damage calc and wins over all bonuses.
#   - no_retreat beats free_retreat.
#   - Conflicting coin_flip_override entries: last in array wins. Forced flips disable
#     Sabrina's ESP re-flip.
#   - double_prizes multiplies after the no_prize_on_ko filter (bench tokens still give 0).
# ═══════════════════════════════════════════════════════════════════════════════════════════

var main: Node
var effects: Array = []

const KNOWN_TYPES := [
	"type_damage_bonus", "ignore_weakness", "ignore_resistance", "ignore_weakness_and_resistance",
	"no_retreat", "free_retreat", "retreat_cost_modifier", "evolved_damage_bonus",
	"stage_damage_bonus", "draw_count", "zero_attack_damage", "no_healing", "healing_multiplier",
	"type_damage_reduction", "double_prizes", "powers_blocked", "raw_damage_only", "rainbow_energy",
	"trainer_discard_cost", "end_of_turn_heal", "end_of_turn_damage", "no_status_effects", "coin_flip_override",
	"energy_attach_full_heal", "energy_attach_halve_hp", "evolve_full_heal", "extra_energy_per_turn",
	"max_hp_modifier", "poison_damage_multiplier", "bench_size_limit", "opening_hand_size",
	"attack_damage_bonus", "damage_reduction", "no_weakness", "no_self_damage", "heads_chance",
	"attack_energy_to_hand", "starting_stadium", "starting_bench", "weakness_multiplier",
]

# ── Setup ─────────────────────────────────────────────────────────────────────────────────

# Parse and validate the match_effects array from the opponent's JSON entry.
func initialize(opp_data: Dictionary) -> void:
	effects = []
	var raw = opp_data.get("match_effects", [])
	if not raw is Array:
		push_warning("match_effects must be an Array — got %s; ignoring." % typeof(raw))
		return
	for entry in raw:
		if not entry is Dictionary or not entry.has("type"):
			push_warning("match_effects entry missing 'type': %s" % str(entry))
			continue
		var etype: String = str(entry["type"])
		if etype not in KNOWN_TYPES:
			push_warning("Unknown match_effects type '%s' — ignored." % etype)
			continue
		var normalized: Dictionary = entry.duplicate()
		var applies = str(entry.get("applies_to", "both"))
		if applies not in ["both", "player", "opponent"]:
			push_warning("match_effects '%s' has invalid applies_to '%s' — using 'both'." % [etype, applies])
			applies = "both"
		normalized["applies_to"] = applies
		effects.append(normalized)

func has_any() -> bool:
	return effects.size() > 0

# ── Internal helpers ──────────────────────────────────────────────────────────────────────

# Does this effect entry apply to the given side?
func _applies(effect: Dictionary, is_opponent: bool) -> bool:
	match effect["applies_to"]:
		"both": return true
		"player": return not is_opponent
		"opponent": return is_opponent
	return false

# All effects of a type that apply to a side, in array order.
func _matching(etype: String, is_opponent: bool) -> Array:
	var out := []
	for e in effects:
		if e["type"] == etype and _applies(e, is_opponent):
			out.append(e)
	return out

# True if any effect of the type applies to the side.
func _active(etype: String, is_opponent: bool) -> bool:
	return _matching(etype, is_opponent).size() > 0

# Does this entry cover this pokemon? Entries with a "pokemon_name" only cover pokemon whose name contains it.
func _covers(effect: Dictionary, card) -> bool:
	var wanted := str(effect.get("pokemon_name", ""))
	if wanted == "":
		return true
	return card != null and card.metadata != null and wanted in str(card.metadata.get("name", ""))

func _active_for(etype: String, is_opponent: bool, card) -> bool:
	for e in _matching(etype, is_opponent):
		if _covers(e, card):
			return true
	return false

func _sum_for(etype: String, is_opponent: bool, card, key: String = "amount") -> int:
	var total := 0
	for e in _matching(etype, is_opponent):
		if _covers(e, card):
			total += int(e.get(key, 0))
	return total

# Last matching entry's numeric param, or the fallback (for override-style effects).
func _last_value(etype: String, is_opponent: bool, key: String, fallback: float) -> float:
	var hits := _matching(etype, is_opponent)
	if hits.size() == 0:
		return fallback
	return float(hits[hits.size() - 1].get(key, fallback))

# True if the card is on the CPU's side of the field.
func is_card_on_opponent_side(card) -> bool:
	return card == main.opponent_active_pokemon or card in main.opponent_bench

# ── Damage (called from calculate_final_damage) ───────────────────────────────────────────

# Flat attack damage bonus from type/evolved/stage effects for this attacker.
func attack_damage_bonus(attacker, attacker_is_opponent: bool) -> int:
	if attacker == null or attacker.metadata == null:
		return 0
	var bonus := _sum_for("attack_damage_bonus", attacker_is_opponent, attacker)
	var attacker_types: Array = attacker.metadata.get("types", [])

	for e in _matching("type_damage_bonus", attacker_is_opponent):
		if str(e.get("pokemon_type", "")) in attacker_types:
			bonus += int(e.get("amount", 0))

	var is_basic: bool = main.is_basic_pokemon(attacker)
	if not is_basic:
		for e in _matching("evolved_damage_bonus", attacker_is_opponent):
			bonus += int(e.get("amount", 0))

	for e in _matching("stage_damage_bonus", attacker_is_opponent):
		var subtypes: Array = attacker.metadata.get("subtypes", [])
		if is_basic:
			bonus += int(e.get("basic", 0))
		elif "Stage 2" in subtypes or "Stage2" in subtypes:
			bonus += int(e.get("stage2", 0))
		elif "Stage 1" in subtypes or "Stage1" in subtypes:
			bonus += int(e.get("stage1", 0))
	return bonus

# Flat reduction for damage dealt TO this defender (damage_reduction, type_damage_reduction).
func damage_reduction_for(defender, defender_is_opponent: bool) -> int:
	if defender == null or defender.metadata == null:
		return 0
	var reduction := _sum_for("damage_reduction", defender_is_opponent, defender)
	var defender_types: Array = defender.metadata.get("types", [])
	for e in _matching("type_damage_reduction", defender_is_opponent):
		if str(e.get("pokemon_type", "")) in defender_types:
			reduction += int(e.get("amount", 0))
	return reduction

func zero_attack_damage(attacker_is_opponent: bool) -> bool:
	return _active("zero_attack_damage", attacker_is_opponent)

func ignore_weakness(attacker_is_opponent: bool) -> bool:
	return _active("ignore_weakness", attacker_is_opponent) \
		or _active("ignore_weakness_and_resistance", attacker_is_opponent)

func ignore_resistance(attacker_is_opponent: bool, attacker = null, attacking_types: Array = []) -> bool:
	for e in _matching("ignore_resistance", attacker_is_opponent):
		if _covers(e, attacker) and (not e.has("pokemon_type") or str(e["pokemon_type"]) in attacking_types):
			return true
	return _active("ignore_weakness_and_resistance", attacker_is_opponent)

# What Weakness to one of these types multiplies by, 0 = whatever the card says.
func weakness_multiplier(attacker_is_opponent: bool, weakness_type: String) -> int:
	for e in _matching("weakness_multiplier", attacker_is_opponent):
		if str(e.get("pokemon_type", "")) == weakness_type:
			return int(e.get("multiplier", 3))
	return 0

# "Global" variants for damage calls that don't know the attacker (CPU planning):
# only true when the effect applies to both sides, so planning never sees a one-sided rule.
func ignore_weakness_global() -> bool:
	return ignore_weakness(true) and ignore_weakness(false)

func ignore_resistance_global() -> bool:
	return ignore_resistance(true) and ignore_resistance(false)

func has_no_weakness(defender, defender_is_opponent: bool) -> bool:
	return _active_for("no_weakness", defender_is_opponent, defender)

func self_damage_blocked(attacker, attacker_is_opponent: bool) -> bool:
	return _active_for("no_self_damage", attacker_is_opponent, attacker)

# True when Energy this attacker's own attack discards goes back to its owner's hand.
func attack_energy_returns(attacker, attacker_is_opponent: bool) -> bool:
	return _active_for("attack_energy_to_hand", attacker_is_opponent, attacker)

func raw_damage_only(attacker_is_opponent: bool) -> bool:
	return _active("raw_damage_only", attacker_is_opponent)

# ── Healing ───────────────────────────────────────────────────────────────────────────────

# Single gate all healing funnels through: 0 when blocked, else scaled by multiplier(s).
func modify_heal_amount(amount: int, target_is_opponent: bool) -> int:
	if amount <= 0:
		return 0
	if healing_blocked(target_is_opponent):
		return 0
	var scaled := float(amount)
	for e in _matching("healing_multiplier", target_is_opponent):
		scaled *= float(e.get("multiplier", 1))
	return int(round(scaled))

func healing_blocked(target_is_opponent: bool) -> bool:
	return _active("no_healing", target_is_opponent)

func end_of_turn_heal_amount(card, side_is_opponent: bool, was_own_turn: bool) -> int:
	return _end_of_turn_total("end_of_turn_heal", card, side_is_opponent, was_own_turn)

func end_of_turn_damage_amount(card, side_is_opponent: bool, was_own_turn: bool, attacked: bool = true) -> int:
	return _end_of_turn_total("end_of_turn_damage", card, side_is_opponent, was_own_turn, attacked)

# What the end-of-turn damage comes from, "" when the rule does not say.
func end_of_turn_damage_source(side_is_opponent: bool) -> String:
	for e in _matching("end_of_turn_damage", side_is_opponent):
		if e.has("from"):
			return str(e["from"])
	return ""

func _end_of_turn_total(etype: String, card, side_is_opponent: bool, was_own_turn: bool, attacked: bool = true) -> int:
	var total := 0
	for e in _matching(etype, side_is_opponent):
		if not _covers(e, card) or (bool(e.get("own_turn_only", false)) and not was_own_turn):
			continue
		if bool(e.get("active_only", false)) and card != main.player_active_pokemon and card != main.opponent_active_pokemon:
			continue
		if attacked and bool(e.get("idle_only", false)):
			continue
		total += int(e.get("amount", 0))
	return total

# ── Turn flow ─────────────────────────────────────────────────────────────────────────────

func turn_start_draw_count(is_opponent: bool) -> int:
	return max(1, int(_last_value("draw_count", is_opponent, "count", 1)))

# Returns -1 when no override (caller uses the normal opening hand size).
func opening_hand_size(is_opponent: bool) -> int:
	return int(_last_value("opening_hand_size", is_opponent, "count", -1))

# ── Retreat ───────────────────────────────────────────────────────────────────────────────

func retreat_blocked(is_opponent: bool) -> bool:
	return _active("no_retreat", is_opponent)

func retreat_is_free(is_opponent: bool, card = null) -> bool:
	return _active_for("free_retreat", is_opponent, card)

func retreat_cost_modifier(is_opponent: bool) -> int:
	var total := 0
	for e in _matching("retreat_cost_modifier", is_opponent):
		total += int(e.get("amount", 0))
	return total

# ── Prizes / powers / status / coins ──────────────────────────────────────────────────────

# Prizes the KO-taker receives per knockout (applies_to selects whose KOs are doubled).
func prizes_per_ko(taker_is_opponent: bool) -> int:
	return 2 if _active("double_prizes", taker_is_opponent) else 1

# Global gate (applies_to intentionally ignored — powers are a shared system).
func powers_blocked() -> bool:
	for e in effects:
		if e["type"] == "powers_blocked":
			return true
	return false

func status_blocked(target_is_opponent: bool, target = null) -> bool:
	return _active_for("no_status_effects", target_is_opponent, target)

func poison_tick_damage(base: int, victim_is_opponent: bool) -> int:
	var scaled := float(base)
	for e in _matching("poison_damage_multiplier", victim_is_opponent):
		scaled *= float(e.get("multiplier", 1))
	return int(round(scaled))

# One coin's roll. `attacker` = the pokemon whose attack is flipping, null for a trainer or power.
func roll_heads(flipper_is_opponent: bool, attacker = null) -> bool:
	for e in _matching("heads_chance", flipper_is_opponent):
		if attacker == null or _covers(e, attacker):
			return randf() * 100.0 < float(e.get("percent", 50))
	return randi() % 2 == 0

# "" = no override; otherwise "heads"/"tails".
func coin_override(flipper_is_opponent: bool) -> String:
	var hits := _matching("coin_flip_override", flipper_is_opponent)
	if hits.size() == 0:
		return ""
	var result = str(hits[hits.size() - 1].get("result", "")).to_lower()
	if result in ["heads", "tails"]:
		return result
	return ""

# ── Energy / evolution / trainers ─────────────────────────────────────────────────────────

func rainbow_energy_active(owner_is_opponent: bool) -> bool:
	return _active("rainbow_energy", owner_is_opponent)

func energy_attach_limit(is_opponent: bool) -> int:
	return max(1, int(_last_value("extra_energy_per_turn", is_opponent, "count", 1)))

func energy_attach_full_heal(is_opponent: bool) -> bool:
	return _active("energy_attach_full_heal", is_opponent)

func energy_attach_halve_hp(is_opponent: bool) -> bool:
	return _active("energy_attach_halve_hp", is_opponent)

static func halve_hp_round_up_10(hp: int) -> int:
	return max(10, int(ceil(hp / 20.0)) * 10)

func evolve_full_heal(is_opponent: bool) -> bool:
	return _active("evolve_full_heal", is_opponent)

func trainer_discard_cost(is_opponent: bool) -> int:
	return max(0, int(_last_value("trainer_discard_cost", is_opponent, "count", 0)))

# ── Field-wide extras ─────────────────────────────────────────────────────────────────────

func max_hp_modifier(side_is_opponent: bool) -> int:
	var total := 0
	for e in _matching("max_hp_modifier", side_is_opponent):
		total += int(e.get("amount", 0))
	return total

# -1 = no override.
func max_bench_size_override() -> int:
	var limit := -1
	for e in effects:
		if e["type"] == "bench_size_limit":
			limit = int(e.get("size", -1))
	return limit

# The Stadium this match opens with: {card_id, applies_to}, {} = none.
func starting_stadium() -> Dictionary:
	for e in effects:
		if e["type"] == "starting_stadium":
			return e
	return {}

func stadium_locked() -> bool:
	return bool(starting_stadium().get("locked", false))

# Takes the cards the opponent's Bench opens with out of `deck`. One Basic Pokemon always stays behind for the opening hand.
func take_starting_bench(deck: Array) -> Array:
	var out := []
	for e in effects:
		if e["type"] != "starting_bench":
			continue
		var copies: Array = deck.filter(func(c) -> bool: return c.uid == str(e.get("card_id", "")))
		for c in copies.slice(0, mini(int(e.get("count", 1)), copies.size() - 1)):
			deck.erase(c)
			out.append(c)
	return out

# ── Announcement ──────────────────────────────────────────────────────────────────────────

# One human-readable uppercase line per effect. The start of each game leaves the Stadium out (`with_stadium`
# false): the card itself is shown there.
func get_announcement_lines(with_stadium: bool = true) -> Array:
	var lines := []
	for line in describe_entries(effects.filter(func(e): return with_stadium or e["type"] != "starting_stadium")):
		lines.append(line + "!")
	return lines

# The same lines for a raw match_effects array, without a match running: the overworld's
# modifiers box lists them before the player accepts (MapManager._show_modifiers_box).
static func describe_entries(raw: Array) -> Array:
	var lines := []
	for e in raw:
		if not e is Dictionary or not e.has("type"):
			continue
		var line := _describe_effect(e)
		if line == "":
			continue
		if e["type"] in ["starting_stadium", "starting_bench"]:
			lines.append(line)
			continue
		match str(e.get("applies_to", "both")):
			"player":
				line += " (YOUR SIDE ONLY)"
			"opponent":
				line += " (OPPONENT'S SIDE ONLY)"
		lines.append(line)
	return lines

# Who a rule covers: "ALL POKEMON", "BROCK'S POKEMON" or "PIKACHU".
static func _subject(e: Dictionary, everyone: String = "ALL POKÉMON") -> String:
	var wanted := str(e.get("pokemon_name", "")).to_upper()
	if wanted == "":
		return everyone
	return wanted + " POKÉMON" if wanted.ends_with("'S") else wanted

static func _describe_effect(e: Dictionary) -> String:
	match e["type"]:
		"attack_damage_bonus":
			return "%s DEAL +%d ATTACK DAMAGE" % [_subject(e), int(e.get("amount", 0))]
		"damage_reduction":
			return "%s TAKE %d LESS DAMAGE" % [_subject(e), int(e.get("amount", 0))]
		"no_weakness":
			return "%s HAVE NO WEAKNESS" % _subject(e)
		"no_self_damage":
			return "%s NEVER HURT THEMSELVES" % _subject(e)
		"heads_chance":
			return "%s FLIP HEADS %d%% OF THE TIME" % [_subject(e), int(e.get("percent", 50))]
		"attack_energy_to_hand":
			return "ENERGY DISCARDED BY %s RETURNS TO THE HAND" % _subject(e)
		"type_damage_bonus":
			return "%s POKÉMON DEAL +%d ATTACK DAMAGE" % [str(e.get("pokemon_type", "?")).to_upper(), int(e.get("amount", 0))]
		"ignore_weakness":
			return "ATTACKS IGNORE WEAKNESS"
		"weakness_multiplier":
			return "WEAKNESS TO %s IS x%d" % [str(e.get("pokemon_type", "")).to_upper(), int(e.get("multiplier", 3))]
		"ignore_resistance":
			if e.has("pokemon_type"):
				return "NO RESISTANCE TO %s" % str(e["pokemon_type"]).to_upper()
			return "ATTACKS IGNORE RESISTANCE" if not e.has("pokemon_name") else "%s IGNORE RESISTANCE" % _subject(e)
		"ignore_weakness_and_resistance":
			return "ATTACKS IGNORE WEAKNESS AND RESISTANCE"
		"no_retreat":
			return "POKÉMON CANNOT RETREAT"
		"free_retreat":
			return "ALL RETREATS ARE FREE" if not e.has("pokemon_name") else "%s RETREAT FOR FREE" % _subject(e)
		"retreat_cost_modifier":
			var amt := int(e.get("amount", 0))
			if amt >= 0:
				return "RETREATING COSTS %d MORE ENERGY" % amt
			return "RETREATING COSTS %d LESS ENERGY" % -amt
		"evolved_damage_bonus":
			return "EVOLVED POKÉMON DEAL +%d DAMAGE" % int(e.get("amount", 0))
		"stage_damage_bonus":
			var parts := []
			if int(e.get("basic", 0)) != 0:
				parts.append("BASIC +%d" % int(e.get("basic", 0)))
			if int(e.get("stage1", 0)) != 0:
				parts.append("STAGE 1 +%d" % int(e.get("stage1", 0)))
			if int(e.get("stage2", 0)) != 0:
				parts.append("STAGE 2 +%d" % int(e.get("stage2", 0)))
			return "POKÉMON DEAL BONUS DAMAGE: " + ", ".join(parts)
		"draw_count":
			return "DRAW %d CARDS AT THE START OF EACH TURN" % int(e.get("count", 1))
		"zero_attack_damage":
			return "ATTACKS DEAL NO DAMAGE - ONLY EFFECTS APPLY"
		"no_healing":
			return "NO HEALING ALLOWED"
		"healing_multiplier":
			if float(e.get("multiplier", 1)) == 2.0:
				return "ALL HEALING IS DOUBLED"
			return "ALL HEALING IS x%s" % str(e.get("multiplier", 1))
		"type_damage_reduction":
			return "%s POKÉMON TAKE %d LESS DAMAGE" % [str(e.get("pokemon_type", "?")).to_upper(), int(e.get("amount", 0))]
		"double_prizes":
			return "EVERY KNOCKOUT AWARDS 2 PRIZE CARDS"
		"powers_blocked":
			return "ALL POKÉMON POWERS ARE BLOCKED"
		"raw_damage_only":
			return "ATTACKS HAVE NO EFFECTS - ONLY PRINTED DAMAGE"
		"rainbow_energy":
			return "EVERY ENERGY COUNTS AS ANY TYPE"
		"trainer_discard_cost":
			var cost := int(e.get("count", 1))
			if cost == 1:
				return "DISCARD 1 CARD TO PLAY A TRAINER"
			return "DISCARD %d CARDS TO PLAY A TRAINER" % cost
		"end_of_turn_heal":
			var healed := _subject(e)
			if bool(e.get("active_only", false)):
				healed = "ACTIVE " + ("POKÉMON" if not e.has("pokemon_name") else healed)
			return "%s HEAL %d HP AT THE END OF %s TURN" % [healed, int(e.get("amount", 0)),
					"THEIR" if bool(e.get("own_turn_only", false)) else "EACH"]
		"end_of_turn_damage":
			var hurt := _subject(e)
			if bool(e.get("active_only", false)):
				hurt = "ACTIVE " + ("POKÉMON" if not e.has("pokemon_name") else hurt)
			if bool(e.get("idle_only", false)):
				hurt += " THAT DON'T ATTACK"
			var from := " FROM " + str(e["from"]).to_upper() if e.has("from") else ""
			return "%s TAKE %d DAMAGE%s AT THE END OF %s TURN" % [hurt, int(e.get("amount", 0)), from,
					"THEIR" if bool(e.get("own_turn_only", false)) else "EACH"]
		"no_status_effects":
			if e.has("pokemon_name"):
				return "%s CANNOT GET SPECIAL CONDITIONS" % _subject(e)
			return "SPECIAL CONDITIONS CANNOT BE APPLIED"
		"coin_flip_override":
			return "EVERY COIN FLIP LANDS ON %s" % str(e.get("result", "heads")).to_upper()
		"energy_attach_full_heal":
			return "ATTACHING ENERGY FULLY HEALS THAT POKÉMON"
		"energy_attach_halve_hp":
			return "ATTACHING ENERGY HALVES THAT POKÉMON'S HP"
		"evolve_full_heal":
			return "EVOLVING FULLY HEALS THE POKÉMON"
		"extra_energy_per_turn":
			return "UP TO %d ENERGY CAN BE ATTACHED EACH TURN" % int(e.get("count", 2))
		"max_hp_modifier":
			var amt := int(e.get("amount", 0))
			if amt >= 0:
				return "ALL POKÉMON HAVE +%d MAX HP" % amt
			return "ALL POKÉMON HAVE %d MAX HP" % amt
		"poison_damage_multiplier":
			if float(e.get("multiplier", 1)) == 2.0:
				return "POISON DAMAGE IS DOUBLED"
			return "POISON DAMAGE IS x%s" % str(e.get("multiplier", 1))
		"bench_size_limit":
			return "BENCH IS LIMITED TO %d POKÉMON" % int(e.get("size", 5))
		"opening_hand_size":
			return "OPENING HANDS ARE %d CARDS" % int(e.get("count", 7))
		"starting_bench":
			return "%d MORE %s START ON THE OPPONENT'S BENCH" % [int(e.get("count", 1)), str(GameDataManager.card(str(e.get("card_id", ""))).get("name", "POKÉMON")).to_upper()]
		"starting_stadium":
			var stadium := str(GameDataManager.card(str(e.get("card_id", ""))).get("name", "A STADIUM")).to_upper()
			return ("%s IS ALWAYS IN PLAY" if bool(e.get("locked", false)) else "%s IS IN PLAY FROM THE START") % stadium
	return ""
