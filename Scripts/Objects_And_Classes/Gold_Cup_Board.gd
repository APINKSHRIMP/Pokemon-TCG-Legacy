class_name GoldCupBoard
extends CanvasLayer
## The big screen in the Goldridge arena, full size: 64 names either side, every round one column further in, the
## champion in the middle. Whoever's out goes grey.
##
##   await GoldCupBoard.show_on(tree, rounds_done)     until the player presses on

signal closed

const LAYER := 60
const SHEET := Color("0b2430")
const LINE := Color("2f7f86")
const INK := Color("eafcff")
const OUT := Color("577984")
const YOU := Color("ffd84a")
const FRIEND := Color("7df0e2")
const FADE := 0.25
const PEOPLE_YOU_KNOW := ["Alexander Finalist", "Olly Finalist", "Ellie Finalist", "Mum"]
const TITLE := "e-CARD CHAMPIONSHIP"
const TITLE_SIZE := 44
const NAME_SIZES := [17, 18, 19, 20, 22, 26]
const MARGIN := 34.0
const TOP := 84.0
const FOOT := "%s  ·  %d players left"
const FOOT_WON := "CHAMPION"

static var _open: GoldCupBoard = null

var _columns: Array = []
var _sheet: Control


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
	_sheet.draw_rect(Rect2(Vector2.ZERO, size), SHEET)
	_sheet.draw_string(font, Vector2(0, 56), TITLE, HORIZONTAL_ALIGNMENT_CENTER, size.x, TITLE_SIZE, INK)
	var rounds := _columns.size() - 1
	var foot: String = FOOT_WON if rounds == GoldCup.ROUNDS else FOOT % [GoldCup.ROUND_NAMES[rounds], (_columns[-1] as Array).size()]
	_sheet.draw_string(font, Vector2(0, size.y - 18), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, INK)
	var tall := size.y - TOP - 56.0
	var step := (size.x * 0.5 - MARGIN) / 6.4
	for col in GoldCup.ROUNDS:
		var count: int = GoldCup.PLAYERS >> col
		var half := count / 2
		var row := tall / half
		for i in count:
			var left := i < half
			var y := TOP + row * ((i if left else i - half) + 0.5)
			var x := MARGIN + step * col if left else size.x - MARGIN - step * (col + 1)
			_draw_slot(font, col, i, Rect2(x, y - minf(row, 30.0) * 0.5, step - 10.0, minf(row, 30.0)), left)
			if col < GoldCup.ROUNDS - 1:
				var up := i % 2 == 0
				var edge := x + step - 5.0 if left else x - 5.0
				_sheet.draw_line(Vector2(edge, y), Vector2(edge, y + row * (0.5 if up else -0.5)), LINE, 2.0)
	if rounds == GoldCup.ROUNDS:
		_sheet.draw_string(font, Vector2(0, TOP + tall * 0.5 - 60), _shown(_columns[-1][0]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 60, YOU)


func _draw_slot(font: Font, col: int, i: int, box: Rect2, left: bool) -> void:
	_sheet.draw_line(Vector2(box.position.x, box.end.y), box.end, Color(LINE, 0.5), 1.0)
	if col >= _columns.size():
		return
	var who: String = _columns[col][i]
	var colour := YOU if who == "" else (FRIEND if who in PEOPLE_YOU_KNOW else INK)
	if col + 1 < _columns.size() and _columns[col + 1][i / 2] != who:
		colour = OUT
	var text := _shown(who)
	var font_size: int = NAME_SIZES[col]
	while font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > box.size.x and font_size > 11:
		font_size -= 1
	var align := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
	_sheet.draw_string(font, Vector2(box.position.x, box.end.y - 6.0), text, align, box.size.x, font_size, colour)


func _shown(who: String) -> String:
	return UITheme.accents(GoldCup.shown_name(who))
