extends Node
const OUT := "C:/Users/Olly9/AppData/Local/Temp/claude/20de995d2982728d/4151680a-b3e2-41cd-a4c5-6cd6563f922c/scratchpad/frames/"
const SECS := 6.0
func _ready() -> void:
	await get_tree().process_frame
	GameState.entering_from = ""
	var m = load("res://Scenes/Map_Scenes/Celeste_Harbour.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.0).timeout
	var bob = null
	for c in m.get_children():
		if c.name == "WorldBoatBob": bob = c
	var picks := {}
	for b in bob._boats:
		var ax: float = b["params"]["amp"].x
		var key := "%.2f" % ax
		if picks.has(key): continue
		var vis := false
		for d in b["decks"]:
			if is_instance_valid(d) and d.is_visible_in_tree(): vis = true
		if b["decks"].is_empty(): vis = true
		if vis: picks[key] = b["params"]["pivot"]
	print("picks ", picks)
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.5, 2.5)
	m.add_child(cam)
	for key in picks:
		cam.global_position = picks[key]
		cam.make_current()
		for i in int(SECS * 30):
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(OUT + "%s_%04d.png" % [key, i])
	get_tree().quit()
