class_name PhoneGame
extends Control

## One arcade game. It draws itself, counts `score` and sets `over`; Phone_Games_App.gd does the rest.
## Mouse and pad must be equally good: nothing may ask for aiming a pad cannot do.

const PAPER := Color("20263A")
const INK := Color("F4EFE2")

var entry: Dictionary = {}
var score := 0
var over := false


func hints() -> Array:
	return []


func game_input(_event: InputEvent) -> void:
	pass


## -1, 0 or 1 from the arrows, A / D, the D-pad and the stick.
func held_direction() -> float:
	var dir := Input.get_axis("ui_left", "ui_right")
	if Input.is_key_pressed(KEY_A): dir -= 1.0
	if Input.is_key_pressed(KEY_D): dir += 1.0
	return clampf(dir, -1.0, 1.0)


## A tap: Space, pad A or the left mouse button.
static func is_tap(event: InputEvent) -> bool:
	return UIInput.is_accept(event) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)


func draw_pokeball(at: Vector2, radius: float, turn: float = 0.0) -> void:
	draw_set_transform(at, turn)
	draw_circle(Vector2.ZERO, radius, Color.WHITE, true, -1.0, true)
	var top := PackedVector2Array()
	for i in 25:
		top.append(Vector2.from_angle(PI + PI * i / 24.0) * radius)
	draw_colored_polygon(top, Color("E3413A"))
	draw_line(Vector2(-radius, 0), Vector2(radius, 0), Color("1C1E26"), radius * 0.2)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color("1C1E26"), radius * 0.14, true)
	draw_circle(Vector2.ZERO, radius * 0.32, Color("1C1E26"), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius * 0.18, Color.WHITE, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


## A frame of an overworld Pokémon sheet, or null.
static func pokemon_frame(species: String, column: int, row: int) -> AtlasTexture:
	var path := "res://Image_Assets/Pokemon_Sprites/Overworld_Sprites/%s.webp" % species
	if not ResourceLoader.exists(path):
		return null
	var sheet: Texture2D = load(path)
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	frame.region = Rect2(Vector2(column, row) * sheet.get_size() / 4.0, sheet.get_size() / 4.0)
	return frame
