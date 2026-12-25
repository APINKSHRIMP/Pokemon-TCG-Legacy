class_name ReadingSpots
## Things worth looking at that have no shape of their own in the scene: where the player stands to press Space,
## as [middle x, middle y, width, height]. What they read is in Map_Data/Interactables_Data.json, by the same names.

const InteractablesScript = preload("res://Scripts/Map_Scripts/Interactables_Script.gd")
const SPOTS := {
	"Goldridge_Harbour": {
		"Minecarts": [790, 398, 190, 40], "Cable_Bench": [1970, 866, 60, 40], "Terrace_Bench": [1030, 866, 170, 40],
		"Deck": [1760, 860, 100, 50], "Inn_Bench": [1422, 1158, 60, 44], "Platform": [724, 1524, 80, 44],
		"Stalls": [950, 1936, 270, 44], "Stalls_2": [1902, 1936, 270, 44], "Compass": [1568, 2000, 90, 34],
	},
	"Goldridge_Cliff": {
		"Waterfall": [1423, 716, 220, 50], "Pond": [517, 754, 200, 40], "Little_Pond": [640, 916, 150, 40],
		"Rail": [1000, 962, 700, 34],
	},
	"Goldridge_Ridge": {
		"Weather": [696, 1194, 70, 40], "Stage": [1192, 846, 230, 40], "Stones": [2021, 666, 60, 50], "Stones_2": [1950, 726, 60, 40],
		"Telescope": [1024, 1256, 46, 50], "Telescope_2": [1317, 1256, 46, 50],
	},
	"Goldridge_Mine": {
		"Crystals": [540, 142, 170, 50], "Crystals_2": [278, 520, 80, 36], "Cart": [700, 238, 60, 40], "Stream": [812, 452, 70, 40],
	},
	"Goldridge_Inn": {"Fire": [287, 90, 50, 30], "Pans": [205, 76, 120, 24], "Chest": [36, 252, 50, 26]},
	"Goldridge_Inn_Room": {"Washing": [128, 70, 80, 30], "Stove": [211, 184, 34, 26], "Rods": [34, 186, 34, 26]},
	"Goldridge_Card_Shop": {"Safe": [80, 176, 24, 50], "Drawers": [160, 70, 220, 24]},
	"Goldridge_Silph_Lobby": {"Gate": [247, 230, 60, 36], "Plant": [55, 172, 60, 30]},
	"Goldridge_Silph_Lab": {
		"Reader": [176, 116, 90, 30], "Tube": [62, 130, 50, 26], "Tube_2": [290, 130, 50, 26], "Phone": [280, 212, 40, 28],
	},
	"Goldridge_Aquarium": {
		"Tank_1": [95, 122, 120, 34], "Tank_2": [236, 122, 120, 34], "Tank_3": [407, 122, 120, 34],
		"Tank_4": [545, 122, 120, 34], "Tank_5": [105, 332, 120, 34], "Tank_6": [537, 332, 120, 34],
	},
	"Goldridge_Aquarium_Tunnel": {"Glass": [250, 100, 300, 30], "Glass_2": [600, 100, 260, 30]},
	"Goldridge_Arena": {"Table": [320, 326, 90, 40], "Microphone": [340, 250, 30, 30]},
}


static func add_to(map: Node2D, map_name: String) -> void:
	if not SPOTS.has(map_name):
		return
	var area := map.get_node_or_null("Interactables")
	var is_new := area == null
	if is_new:
		area = Area2D.new()
		area.name = "Interactables"
		area.set_script(InteractablesScript)
	for spot: String in SPOTS[map_name]:
		var at: Array = SPOTS[map_name][spot]
		var shape := CollisionShape2D.new()
		shape.name = spot
		shape.position = Vector2(at[0], at[1])
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(at[2], at[3])
		area.add_child(shape)
	if is_new:
		map.add_child(area)
