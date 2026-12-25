extends BaseMapScene

const TANKS := {
	"Tank_1": [Vector2(100, 52), ["129_Magikarp", "118_Goldeen", "118_Goldeen", "223_Remoraid"]],
	"Tank_2": [Vector2(100, 52), ["116_Horsea", "116_Horsea", "117_Seadra", "370_Luvdisc"]],
	"Tank_3": [Vector2(100, 52), ["072_Tentacool", "072_Tentacool", "211_Qwilfish"]],
	"Tank_4": [Vector2(100, 52), ["222_Corsola", "370_Luvdisc", "370_Luvdisc", "223_Remoraid"]],
	"Tank_5": [Vector2(104, 52), ["226_Mantine", "223_Remoraid", "223_Remoraid"]],
	"Tank_6": [Vector2(104, 52), ["119_Seaking", "211_Qwilfish", "129_Magikarp"]],
}


func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Aquarium.tscn"
func get_map_data_name() -> String: return "Goldridge_Aquarium"
func get_bgm_path() -> String: return SoundManagerScript.BGM_GOLDRIDGE_AQUARIUM
func get_default_spawn() -> Vector2: return Vector2(320, 442)


func _ready() -> void:
	super._ready()
	AquariumTanks.fill(self, TANKS)
