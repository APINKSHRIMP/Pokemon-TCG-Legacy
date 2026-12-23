class_name SilverServices
extends RefCounted
## PORT SILVER'S SPECIAL PEOPLE, one npc_type each:
##   neo_registrar    the Town Hall desk: joins the Neo League, which starts Neo Points
##   uplink_inventor  Bill, who puts the Uplink (PokemonStorage) on the phone
##   games_champion   pays out for high scores in the phone's games
## MapManager runs steps(), and accept() on a Yes. A step with "do" hands over to that function.

const TYPES := ["neo_registrar", "uplink_inventor", "games_champion"]
const REGISTRATION_FEE := 50

const REGISTRAR_MEET := [
	"Welcome to Port Silver Town Hall! Are you here about the Neo League? Everyone's here about the Neo League.",
	"Once you're registered, every match you play in the city or up at the lake earns you Neo Points, win or lose. You can spend them at the counter over there.",
	"They're separate from the League Points you might have from anywhere else. Different town, different league, different tin.",
]
const REGISTRAR_ASK := "It's $50 to register. Would you like to join the Neo League?"
const REGISTRAR_THANKS := [
	"And... stamped! You're officially in the Neo League. You'll see your Neo Points on your Trainer Card from now on.",
	"Do well enough and you might want to have a look at the tournament hall. The biggest names in Johto are coming here!",
]
const REGISTRAR_REPEAT := "You're all registered! Your Neo Points can be spent just over there. No, I can't give you extra. Everybody asks."

const BILL_MEET := [
	"Oop! Sorry, I was miles away. Have we met? I'm Bill. I invented the Pokémon Storage System! Well, me and Lanette. And Celio. And Amanita fixed it.",
	"Hang on, you don't have any Poké Balls on you. Not one! You're not a trainer at all, are you?",
	"That's brilliant! You're EXACTLY who I've been looking for! You see, every so often somebody gets so close to a Pokémon that it won't go inside a Poké Ball at all.",
	"They just want to walk about with you. Which is lovely, until you need to get on a train, or stay in a hotel, or have a bath.",
	"So I rebuilt the whole system to take Pokémon without a ball. It's a bit cosy, there's only room for 3. But they don't get hungry in there, or tired, or lonely. For them it's like a blink.",
	"And because I got carried away, it runs on your phone! Here, let me just... there we go.",
]
const BILL_NOTICE := "The Uplink has been added to your phone!\nSend up to 3 Pokémon in and bring them out again, wherever you are."
const BILL_AFTER := "Let me know how you get on with it! I'm usually about here somewhere. Unless I've turned myself into something again."
const BILL_REPEAT := [
	"How's the Uplink? Is it working? You can tell me if it's not working. Please don't tell me if it's not working.",
	"I once got stuck as half a Pokémon in my own teleporter. Always check the door's shut, that's my advice.",
	"Three spaces doesn't sound like many, but you should see what the first version did with two.",
]

const CHAMPION_MEET := [
	"Shh, wait, wait, wait... YES! New best! Oh, hi. I'm the reigning, defending phone games champion of Port Silver.",
	"There's no belt or anything. I did ask.",
	"Show me your high scores! If any of them impress me, I'll give you something out of my bag. I've won a LOT of stuff.",
]
const CHAMPION_NOTHING := "Let me see... %s. Hmm. Come back when you've got %s."
const CHAMPION_IMPRESSED := "Hold on. %d in %s?! Alright, that's proper good. Here, you've earned this."
const CHAMPION_ALL := "You've got everything! There's nothing left in my bag except crisps, and you're not having the crisps."
const CLAIMED_KEY := "games_champion_prizes"
## In the order they're paid out. "sleeve" prizes named together are handed over together.
const PRIZES := [
	{"game": "drop",  "score": 20, "kind": "coin",   "items": ["Pikachu Silver 2"]},
	{"game": "zubat", "score": 15, "kind": "coin",   "items": ["Crobat Pink"]},
	{"game": "stack", "score": 12, "kind": "coin",   "items": ["Azumarill Blue"]},
	{"game": "drop",  "score": 50, "kind": "sleeve", "items": ["Pikachu_Pixel"]},
	{"game": "zubat", "score": 40, "kind": "sleeve", "items": ["Eeveelutions_Sprite"]},
	{"game": "stack", "score": 25, "kind": "sleeve", "items": ["Pokemon_Blocks", "Pokemon_Blocks_2"]},
]


static func takes_money(npc_type: String) -> bool:
	return npc_type == "neo_registrar" and not GameState.league_active()


static func steps(npc: Node, seen: bool) -> Array:
	match str(npc.npc_type):
		"neo_registrar":
			if GameState.league_active():
				return [{"text": REGISTRAR_REPEAT}]
			return ([] if seen else _said(REGISTRAR_MEET)) + [{"text": REGISTRAR_ASK, "ask": true}]
		"uplink_inventor":
			if GameState.has_flag(PokemonStorage.FLAG):
				return [{"text": BILL_REPEAT.pick_random()}]
			return _said(BILL_MEET) + [{"do": _unlock_uplink}]
		"games_champion":
			return ([] if seen else _said(CHAMPION_MEET)) + [{"do": _judge_scores}]
	return []


static func accept(npc: Node) -> void:
	if npc.npc_type != "neo_registrar":
		return
	if GameState.get_cash() < REGISTRATION_FEE:
		MapManager._show_message_with_ok(MapManager.REGISTRAR_BROKE_MSG)
		return
	GameState.add_cash(-REGISTRATION_FEE)
	GameState.set_flag(League.NEO_FLAG)
	MapManager._run_npc_steps(_said(REGISTRAR_THANKS), 0)


static func _said(lines: Array) -> Array:
	return lines.map(func(line: String) -> Dictionary: return {"text": line})


static func _unlock_uplink() -> void:
	GameState.set_flag(PokemonStorage.FLAG)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	MapManager.show_big_notice(BILL_NOTICE, func() -> void: MapManager._run_npc_steps(_said([BILL_AFTER]), 0))


# ── the games champion ────────────────────────────────────────────────────────

static func _claimed() -> Array:
	return GameState.progress.get(CLAIMED_KEY, [])


static func _judge_scores() -> void:
	var games := preload("res://Scripts/Phone/Phone_Games_App.gd")
	var names := {}
	for g: Dictionary in games.GAMES:
		names[g["id"]] = g["name"]
	var next := {}
	for i in PRIZES.size():
		if i in _claimed():
			continue
		var prize: Dictionary = PRIZES[i]
		if games.best(prize["game"]) >= int(prize["score"]):
			MapManager._run_npc_steps([{"text": CHAMPION_IMPRESSED % [games.best(prize["game"]), names[prize["game"]]]},
				{"do": _hand_over.bind(i)}], 0)
			return
		if next.is_empty():
			next = prize
	if next.is_empty():
		MapManager._run_npc_steps(_said([CHAMPION_ALL]), 0)
		return
	var scores: Array = games.GAMES.map(func(g: Dictionary) -> String: return "%d in %s" % [games.best(g["id"]), g["name"]])
	MapManager._run_npc_steps(_said([CHAMPION_NOTHING % [", ".join(PackedStringArray(scores)),
		"%d in %s" % [next["score"], names[next["game"]]]]]), 0)


static func _hand_over(index: int) -> void:
	var prize: Dictionary = PRIZES[index]
	GameState.progress[CLAIMED_KEY] = _claimed() + [index]
	var coin: bool = prize["kind"] == "coin"
	var labels: Array = []
	var paths: Array = []
	for item: String in prize["items"]:
		labels.append(item.replace("_", " "))
		if coin:
			GameState.add_coin_to_collection(item)
			paths.append(AssetLookup.resolve("res://Image_Assets/Coins/", item, ".webp"))
		else:
			GameState.add_sleeve_to_collection(item)
			paths.append("res://Image_Assets/Sleeves/%s.webp" % item)
	GameState.save_progress()
	MapManager.show_gift_reveal("You received the %s %s!" % [" and ".join(PackedStringArray(labels)),
		("coin" if coin else "sleeve") + ("s" if labels.size() > 1 else "")], paths, prize["kind"], _judge_scores_again)


## Straight on to the next prize, if there is one; otherwise the conversation ends.
static func _judge_scores_again() -> void:
	var games := preload("res://Scripts/Phone/Phone_Games_App.gd")
	for i in PRIZES.size():
		if i not in _claimed() and games.best(PRIZES[i]["game"]) >= int(PRIZES[i]["score"]):
			_judge_scores()
			return
	MapManager._end_or_next_step([], 0)
