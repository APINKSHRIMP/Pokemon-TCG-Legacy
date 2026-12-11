extends WorldObjectBase

# ============================================================
# OPPONENT NPC
# ============================================================

var opponent_name: String = ""
var music: String = ""
var deck: String = ""
var prize_cards: int = 6
var meet_text: String = ""
var repeat_text: String = ""
var first_win_text: String = ""
var rematch_win_text: String = ""
var loss_text: String = ""
var coin_reward: String = ""
var cash_reward: String = ""

# Message box colour theme for this opponent — a key from MessageBoxTheme.THEMES, set on their
# entry in All_NPC_Constant_Data.json.
var message_colour: String = ""

# Deck restrictions block (optional).
var restrictions: Dictionary = {}

# Match-wide rule modifiers block (optional).
var match_effects: Array = []

# Optional.
var match_format: String = ""
var sleeve: String = ""

func _ready():
	add_to_group("opponents")
	super._ready()

## Set by a map script whose opponent talks instead of battling (the beaten Windmill
## Mewtwo): shows this bubble instead of the battle ones.
var bubble_override: Texture2D = null

func _get_bubble_texture() -> Texture2D:
	if bubble_override != null:
		return bubble_override
	if GameState.has_beaten_opponent(opponent_name):
		return load("res://Image_Assets/Icons/Message_Icons/old_battle.png")
	else:
		return load("res://Image_Assets/Icons/Message_Icons/new_battle.png")

# Body text only.
func get_greeting_text() -> String:
	return repeat_text if GameState.has_beaten_opponent(opponent_name) else meet_text

func get_result_text(player_won: bool) -> String:
	if player_won:
		return first_win_text if not GameState.has_beaten_opponent(opponent_name) else rematch_win_text
	return loss_text
