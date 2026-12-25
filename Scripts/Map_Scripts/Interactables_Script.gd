extends Area2D

# ============================================================
# INTERACTABLES — attached to the "Interactables" Area2D node
# ============================================================
# Each CollisionShape2D child of this node is an interaction
# zone.
#
# "TV"   -> what's on now (TV_Guide.gd). The bed lives in
# Player_House_Upstairs.gd.
#
# To add a plain flavour-text interactable: add a named
# CollisionShape2D under this node in the scene, then add a
# matching entry under the scene's key in Interactables_Data.json.
# ============================================================

const DATA_PATH := "res://Map_Data/Interactables_Data.json"

# Fallback text shown when a non-special shape has no JSON entry.
const MISSING_TEXT := "There's nothing of interest here."

var _scene_root: Node = null
var _player: Node2D = null
var _flavour_text: Dictionary = {}


func _ready() -> void:
	_scene_root = get_parent()
	_player = _scene_root.get_node_or_null("Player") as Node2D
	var scene_key := String(_scene_root.scene_file_path).get_file().get_basename()
	_load_flavour_text(scene_key)


# Loads this scene's flavour-text block from Interactables_Data.json.
func _load_flavour_text(scene_key: String) -> void:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Interactables: cannot open " + DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if data is Dictionary:
		_flavour_text = data.get(scene_key, {})


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_accept"):
		return
	# A dialog is already open — let the player / MapManager handle it.
	if MapManager.wants_message_input() or MapManager.cutscene_active:
		return
	if _player == null or not is_instance_valid(_player) or not _player.can_move:
		return
	var shape_name := _shape_at(_player.global_position)
	if shape_name == "" or (_player.has_method("faces_a_person") and _player.faces_a_person()):
		return
	# Consume the press so it can't also trigger an opponent/NPC interaction.
	get_viewport().set_input_as_handled()
	_trigger(shape_name)


# Returns the name of the CollisionShape2D the world point falls inside,
# or "" if the point is not inside any shape.
func _shape_at(world_pos: Vector2) -> String:
	var local := to_local(world_pos)
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var rect_size: Vector2 = child.shape.size
			var rect := Rect2(child.position - rect_size / 2.0, rect_size)
			if rect.has_point(local):
				return child.name
	return ""


func _trigger(shape_name: String) -> void:
	# The map script answers for its own special shapes (Verdant Forest's windmill door).
	if _scene_root.has_method("on_interactable") and _scene_root.on_interactable(shape_name):
		return
	match shape_name:
		"TV":
			MapManager.show_interactable_message(TVGuide.next_line())
		_:
			var text: String = _flavour_text.get(shape_name, "")
			if text == "":
				text = MISSING_TEXT
			if shape_name.begins_with("Sign_"):
				MapManager.show_interactable_message("[center]" + text + "[/center]", 38)
			else:
				MapManager.show_interactable_message(text)
