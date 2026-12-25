class_name AquariumTanks
extends RefCounted
## Fills a map's plain water with swimming Pokemon: each tank is a Marker2D (its middle), a size and who lives there.


## `tanks`: marker -> [size, [species, ...]].
static func fill(map: BaseMapScene, tanks: Dictionary) -> void:
	for tank: String in tanks:
		var middle := map.get_node_or_null(tank) as Node2D
		if middle == null:
			continue
		var size: Vector2 = tanks[tank][0]
		var species: Array = tanks[tank][1]
		var area := Rect2(middle.global_position - size * 0.5, size)
		for i in species.size():
			var fish := PokemonFishTank.new()
			fish.tank_id = tank
			fish.tank_region = area
			fish.bumps = false
			fish.can_cry = OverworldPokemonData.CRY_TEMPLATES.has(OverworldPokemonData.TANK_TEMPLATE)
			fish.configure(species[i])
			fish.size_scale = OverworldPokemonData.tank_fish_scale(species[i], i)
			fish.position = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
			map.add_child(fish)
			map.move_child(fish, map.get_node("Player").get_index())
