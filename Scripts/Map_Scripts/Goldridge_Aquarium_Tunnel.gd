extends BaseMapScene

const TANKS := {
	"Tank_1": [Vector2(720, 52), ["131_Lapras", "226_Mantine", "170_Chinchou", "170_Chinchou", "170_Chinchou", "171_Lanturn", "171_Lanturn", "117_Seadra", "223_Remoraid", "223_Remoraid"]],
	"Tank_2": [Vector2(300, 52), ["226_Mantine", "170_Chinchou", "170_Chinchou", "116_Horsea", "116_Horsea"]],
	"Tank_3": [Vector2(300, 52), ["073_Tentacruel", "171_Lanturn", "170_Chinchou", "211_Qwilfish"]],
}


func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Aquarium_Tunnel.tscn"
func get_map_data_name() -> String: return "Goldridge_Aquarium_Tunnel"
func get_bgm_path() -> String: return SoundManagerScript.BGM_GOLDRIDGE_AQUARIUM
func get_default_spawn() -> Vector2: return Vector2(400, 206)


func _ready() -> void:
	super._ready()
	AquariumTanks.fill(self, TANKS)
