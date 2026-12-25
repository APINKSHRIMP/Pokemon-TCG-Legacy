class_name HallCrowd
extends RefCounted
## The audience of an arena: people on the Marker2Ds of a Node2D called Seats (Left_1.., Top_1.., Right_1..), all of
## them facing the middle. The same people keep the same seats until the time of day moves on.

const FACING := {"Left": "idle_right", "Top": "idle_down", "Right": "idle_left"}


## `full` is how much of the hall is taken (0 to 1); nobody sits in `kept`.
static func fill(map: BaseMapScene, full: float, kept: Array = []) -> void:
	var seats := map.get_node_or_null("Seats")
	if seats == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameState.get_date(), GameState.get_time()])
	var sprites: Array = GymChallengeAudienceManager.NPC_SPRITE_POOL
	for seat: Node2D in seats.get_children():
		if rng.randf() > full or str(seat.name) in kept:
			continue
		var at := map._get_opponents_container().to_local(seat.global_position)
		var pattern: String = FACING.get(str(seat.name).get_slice("_", 0), "idle_down")
		MapManager.spawn_npc_entry({
			"name": Cutscene.AUDIENCE_PREFIX + str(seat.name), "sprite": sprites[rng.randi() % sprites.size()],
			"position": {"x": at.x, "y": at.y}, "pattern": pattern + ("_random" if rng.randf() < 0.3 else ""),
			"sitting": true, "meet_text": "", "repeat_text": "",
		})
