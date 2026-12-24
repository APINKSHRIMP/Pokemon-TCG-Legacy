extends Cutscene

# ============================================================
# WINDMILL KEY — the camper in Verdant Forest at Bedtime
# ============================================================
# Talk to him -> he hands over the Mysterious Key -> he runs off down the path and is never
# seen again. He is only out once the Gym Challenge is done, from League Rank 5
# (Verdant_Forest.json).
# ============================================================

const NPC_NAME := "Windmill Key Camper"
const LINES := [
	"I found this mysterious key near the windmill and I was plucking up the courage to let myself in but I'm too scared.",
	"You keep it, I'm too chicken.",
]
const RECEIVED_TEXT := "You received the %s!"
const KEY_ART := "res://Image_Assets/Assorted_Extras/Windmill_Key.png"

const RUN_SPEED := 190.0
## Along the path past him, global. He runs whichever way the player isn't.
const ROUTE_NORTH := [Vector2(3592, 250), Vector2(3590, 70)]
const ROUTE_SOUTH := [Vector2(3575, 470), Vector2(3525, 570), Vector2(3300, 640), Vector2(3270, 760)]
const OFF_SCREEN_MARGIN := 30.0


func run(npc: Node2D) -> void:
	var who := speaker_for(NPC_NAME, "npcs")
	who["node"] = npc
	await say_all(who, LINES)
	GameState.add_item_to_collection(GameState.WINDMILL_KEY_ITEM)
	GameState.set_flag(GameState.WINDMILL_KEY_FOUND_FLAG)
	MapManager.show_item_reveal(RECEIVED_TEXT % GameState.WINDMILL_KEY_LABEL, KEY_ART,
			func(): line_advanced.emit())
	await line_advanced
	close_box()

	var runner := spawn(NPC_NAME, str(who["sprite"]), npc.global_position)
	npc.queue_free()
	var south: bool = player.global_position.y <= runner.global_position.y
	runner.walk_path(ROUTE_SOUTH if south else ROUTE_NORTH, RUN_SPEED)
	while is_instance_valid(runner) and runner.is_walking() and _on_screen(runner):
		player.face_toward(runner.global_position)
		await get_tree().physics_frame
	finish()


func _on_screen(node: Node2D) -> bool:
	var view := node.get_viewport_rect().grow(OFF_SCREEN_MARGIN * player.camera.zoom.x)
	return view.has_point(node.get_global_transform_with_canvas().origin)
