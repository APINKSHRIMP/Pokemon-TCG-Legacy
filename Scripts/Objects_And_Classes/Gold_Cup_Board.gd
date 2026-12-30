class_name GoldCupBoard
extends CanvasLayer
## The big screen in the Goldridge arena, full size: the 32 who came through the qualifier in two halves, every round one
## column further in, the champion in the middle. Everybody has a plate with their face on it; whoever's out goes grey,
## and the way the player has come is gold. The qualifier itself has no board.
##
##   await GoldCupBoard.show_on(tree, rounds_done)     until the player presses on

signal closed

const LAYER := 60
const SHEET_TOP := Color("0d2c3c")
const SHEET_FOOT := Color("16475a")
const BAND := Color("0a2230")
const PLATE := Color("f4f1e6")
const PLATE_EMPTY := Color(1, 1, 1, 0.07)
const PLATE_OUT := Color("8fa3a8")
const PLATE_YOU := Color("ffd65a")
const PLATE_FRIEND := Color("aef0e4")
const LINE := Color("4fa9ad")
const WAY := Color("ffc83d")
const INK := Color("1d2f38")
const INK_OUT := Color("4d6167")
const PALE := Color("eafcff")
const FADE := 0.25
const PEOPLE_YOU_KNOW := ["Alexander Finalist", "Olly Finalist", "Ellie Finalist", "Mum"]
const TITLE := "e-CARD CHAMPIONSHIP"
const TITLE_SIZE := 46
const FOOT_SIZE := 28
const HEAD_H := 92.0
const FOOT_H := 64.0
const MARGIN := 34.0
const GAP := 20.0
## How many columns wide a half is: the finalists reach over the middle, one above the champion and one below.
const COLUMNS := 4.52
const PLATE_H := 42.0
const PLATE_ROUND := 10
const NAME_SIZE := 20
const FACE := "res://Image_Assets/Character_Sprites/Overworld_Sprites/%s.webp"
const FACE_CELLS := 4
const FACE_PX := 24.0
const FACE_ROOM := 36.0
const CHAMPION := Vector2(380.0, 150.0)
const FOOT := "%s  ·  %d players left"
const FOOT_WON := "CHAMPION!"

static var _open: GoldCupBoard = null

var _columns: Array = []
var _sheet: Control
## Kept for as long as they are on the board.
var _faces: Dictionary = {}


static func show_on(tree: SceneTree, rounds_done: int) -> GoldCupBoard:
	var board := GoldCupBoard.new()
	_open = board
	board.layer = LAYER
	board._columns = GoldCup.board(rounds_done)
	tree.root.add_child(board)
	return board


static func is_open() -> bool:
	return is_instance_valid(_open)


func _ready() -> void:
	_sheet = Control.new()
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.draw.connect(_draw_board)
	add_child(_sheet)
	_sheet.modulate.a = 0.0
	create_tween().tween_property(_sheet, "modulate:a", 1.0, FADE)


func _input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if _sheet.modulate.a < 1.0 or not (clicked or event.is_action_pressed("ui_accept")):
		return
	get_viewport().set_input_as_handled()
	set_process_input(false)
	var tween := create_tween()
	tween.tween_property(_sheet, "modulate:a", 0.0, FADE)
	await tween.finished
	closed.emit()
	queue_free()


func _draw_board() -> void:
	var size := _sheet.size
	var font := UITheme.font("name")
	_sheet.draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [SHEET_TOP, SHEET_TOP, SHEET_FOOT, SHEET_FOOT])
	_sheet.draw_rect(Rect2(0, 0, size.x, HEAD_H), BAND)
	_sheet.draw_rect(Rect2(0, HEAD_H, size.x, 4), WAY)
	_sheet.draw_string(font, Vector2(0, 64), TITLE, HORIZONTAL_ALIGNMENT_CENTER, size.x, TITLE_SIZE, PALE)
	var rounds := _columns.size() - 1
	var foot: String = FOOT_WON if rounds == GoldCup.ROUNDS else FOOT % [GoldCup.ROUND_NAMES[rounds], (_columns[-1] as Array).size()]
	_sheet.draw_string(font, Vector2(0, size.y - 22), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x, FOOT_SIZE, PALE)
	for lines in [true, false]:
		for col in range(1, GoldCup.ROUNDS):
			for i in GoldCup.PLAYERS >> col:
				if lines:
					_draw_way_on(col, i)
				else:
					_draw_plate(font, col, i)
	if rounds == GoldCup.ROUNDS:
		_draw_champion(font, _columns[-1][0])


## Where somebody's plate is: `col` 1 is the round of the last 32.
func _place(col: int, i: int) -> Rect2:
	var size := _sheet.size
	var half: int = (GoldCup.PLAYERS >> col) / 2
	var tall := size.y - HEAD_H - FOOT_H - GAP
	var step := (size.x * 0.5 - MARGIN) / COLUMNS
	var y := HEAD_H + GAP * 0.5 + tall / half * (i % half + 0.5)
	var x := MARGIN + step * (col - 1) if i < half else size.x - MARGIN - step * (col - 1) - (step - GAP)
	# The two finalists sit above and below the middle, so that both have room.
	if half == 1:
		y += CHAMPION.y * (-1.0 if i == 0 else 1.0)
	return Rect2(x, y - PLATE_H * 0.5, step - GAP, PLATE_H)


## From a plate to the one it leads to.
func _draw_way_on(col: int, i: int) -> void:
	if col == GoldCup.ROUNDS - 1:
		return
	var from := _place(col, i)
	var to := _place(col + 1, i / 2)
	var left := i < (GoldCup.PLAYERS >> col) / 2
	var a := Vector2(from.end.x if left else from.position.x, from.get_center().y)
	var b := Vector2(to.position.x if left else to.end.x, to.get_center().y)
	var middle := a.x + (GAP * 0.5 if left else -GAP * 0.5)
	var yours: bool = col + 1 < _columns.size() and _columns[col + 1][i / 2] == "" and _columns[col][i] == ""
	_sheet.draw_polyline([a, Vector2(middle, a.y), Vector2(middle, b.y), b], WAY if yours else Color(LINE, 0.55), 5.0 if yours else 3.0)


func _draw_plate(font: Font, col: int, i: int) -> void:
	var box := _place(col, i)
	if col >= _columns.size():
		_plate(box, PLATE_EMPTY)
		return
	var who: String = _columns[col][i]
	var out: bool = col + 1 < _columns.size() and _columns[col + 1][i / 2] != who
	var colour := PLATE_OUT if out else (PLATE_YOU if who == "" else (PLATE_FRIEND if who in PEOPLE_YOU_KNOW else PLATE))
	_plate(box, colour)
	_draw_face(who, Rect2(box.position + Vector2(4, (PLATE_H - FACE_PX * 1.4) * 0.5), Vector2.ONE * FACE_PX * 1.4), out)
	var text := _shown(who)
	var room := box.size.x - FACE_ROOM - 10.0
	var font_size := NAME_SIZE
	while font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room and font_size > 13:
		font_size -= 1
	_sheet.draw_string(font, box.position + Vector2(FACE_ROOM + 4.0, PLATE_H * 0.5 + font_size * 0.36), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK_OUT if out else INK)


func _plate(box: Rect2, colour: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(PLATE_ROUND)
	if colour != PLATE_EMPTY:
		style.shadow_color = Color(0, 0, 0, 0.28)
		style.shadow_size = 3
		style.shadow_offset = Vector2(0, 2)
	_sheet.draw_style_box(style, box)


## Head and shoulders of their walking sprite.
func _draw_face(who: String, box: Rect2, out: bool) -> void:
	var path := FACE % GoldCup.sprite_of(who)
	if not ResourceLoader.exists(path):
		return
	var sheet: Texture2D = _faces.get_or_add(path, load(path))
	var cell := sheet.get_size() / FACE_CELLS
	var frame := sheet.get_image().get_region(Rect2i(Vector2i.ZERO, cell)).get_used_rect()
	var side := minf(frame.size.x, frame.size.y * 0.62)
	var from := Rect2(frame.position.x + (frame.size.x - side) * 0.5, frame.position.y, side, side)
	_sheet.draw_texture_rect_region(sheet, box, from, Color(0.7, 0.75, 0.78, 0.75) if out else Color.WHITE)


func _draw_champion(font: Font, who: String) -> void:
	var box := Rect2(_sheet.size * 0.5 - CHAMPION * 0.5, CHAMPION)
	_plate(box.grow(8.0), WAY)
	_plate(box, SHEET_TOP)
	_draw_face(who, Rect2(box.position + Vector2(24, 27), Vector2.ONE * FACE_PX * 4.0), false)
	_sheet.draw_string(font, box.position + Vector2(136, CHAMPION.y * 0.5 + 14.0), _shown(who), HORIZONTAL_ALIGNMENT_LEFT, CHAMPION.x - 150.0, 38, WAY)


func _shown(who: String) -> String:
	return UITheme.accents(GoldCup.short_name(who))
