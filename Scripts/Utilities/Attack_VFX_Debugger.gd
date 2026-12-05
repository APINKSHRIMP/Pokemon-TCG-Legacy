extends CanvasLayer

## The in-match ATTACK ANIMATION TESTER. DEL during a match (debug builds only -- the match's own
## _input opens it behind DebugMode.is_enabled()).
##
## Pick any attack in the game (or any animation of the Gen 9 Move Animation Project pack, or a Special Condition)
## and press PLAY.
## OLD vs NEW (2026-12-05): every attack also has its OLD (pre-Gen 9 Mystery Dungeon) animation. "Play NEW" /
## "Play OLD" play either, and "Use OLD in game" swaps the attack to its old one (Attack_VFX.set_swapped ->
## Attack_Animation_Data/attack_anim_swaps.json); the "Swapped" tab lists them, "Old anims" every old recipe.
## When playing:
## the tester hides, the animation plays from your Active to the opponent's, then back the other way,
## and the tester comes back with the same row selected. Nothing in the match changes.
##
##   type to search    Enter / double-click = PLAY    DEL / Escape = close

# ---- tweakables -------------------------------------------------------------
const LAYER := 130
const MARGIN := 60
const TITLE_FONT_SIZE := 34
const FONT_SIZE := 22
const LIST_FONT_SIZE := 20
const NOTE_FONT_SIZE := 18
const BUTTON_HEIGHT := 50
const LIST_WIDTH := 1060
const PANEL_TOP := 120
const PANEL_HEIGHT := 860
const INFO_MIN_HEIGHT := 300
const PAUSE_BETWEEN := 0.45      # seconds between the two directions
const HEADING_COLOUR := Color(1.0, 0.85, 0.4)
const INFO_COLOUR := Color(0.45, 0.85, 1.0)
const NOTE_COLOUR := Color(0.8, 0.84, 0.92)
const BAD_COLOUR := Color(1.0, 0.55, 0.45)
const OLD_COLOUR := Color(1.0, 0.72, 0.35)    # rows / text for attacks swapped to their OLD animation
# -----------------------------------------------------------------------------

enum Mode { ATTACKS, SWAPPED, EFFECTS, OLD_EFFECTS, STATUS, SOUNDS }

var main   # Main_Match_Core_Gameplay_Script
var _mode: int = Mode.ATTACKS
var _search: LineEdit
var _list: ItemList
var _info: Label
var _status: Label
var _both_ways: CheckBox
var _mode_buttons: Array = []
var _old_new_box: VBoxContainer   # Play NEW / Play OLD / swap -- attack tabs only
var _swap_btn: Button
var _rows: Array = []        # the key behind each visible row
var _playing := false
var _last_key := {}          # mode -> last played key, so reopening lands on it


func _ready() -> void:
	layer = LAYER
	_build()
	_fill()
	_search.call_deferred("grab_focus")
	# REPORT BUG (Bug_Report.gd) sits top right; the key hint below leaves room for it.
	BugReport.register_menu(self, close, "match DEL menu (attack animation tester)")


func _build() -> void:
	var root := ColorRect.new()
	root.color = DebugFormTheme.BACKDROP
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = DebugFormTheme.build()
	add_child(root)

	var title := _label("Attack animation tester", TITLE_FONT_SIZE)
	title.position = Vector2(MARGIN, 24)
	root.add_child(title)
	var hint := _label("Type to search.  Enter or double-click plays it.  Del or Esc closes.", NOTE_FONT_SIZE, NOTE_COLOUR)
	hint.position = Vector2(1920 - MARGIN - 900 - BugReport.BUTTON_RESERVE, 36)
	hint.size = Vector2(900, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(hint)

	# Left: mode, search, list.
	var left := VBoxContainer.new()
	left.position = Vector2(MARGIN, PANEL_TOP - 40)
	left.size = Vector2(LIST_WIDTH, PANEL_HEIGHT + 40)
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 10)
	left.add_child(modes)
	for m in [[Mode.ATTACKS, "Attacks"], [Mode.SWAPPED, "Swapped"], [Mode.EFFECTS, "New anims"], [Mode.OLD_EFFECTS, "Old anims"],
			[Mode.STATUS, "Conditions"], [Mode.SOUNDS, "Sounds"]]:
		var b := _button(m[1], _set_mode.bind(m[0]))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		modes.add_child(b)
		_mode_buttons.append(b)
	_search = LineEdit.new()
	_search.placeholder_text = "Search attacks, animations or sounds..."
	_search.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_search.add_theme_font_size_override("font_size", FONT_SIZE)
	_search.text_changed.connect(func(_t): _fill())
	_search.text_submitted.connect(func(_t): _play_selected())
	left.add_child(_search)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_font_size_override("font_size", LIST_FONT_SIZE)
	_list.item_selected.connect(func(_i): _show_info())
	_list.item_activated.connect(func(_i): _play_selected())
	left.add_child(_list)

	# Right: details and buttons.
	var right := VBoxContainer.new()
	right.position = Vector2(MARGIN + LIST_WIDTH + 40, PANEL_TOP)
	right.size = Vector2(1920 - MARGIN * 2 - LIST_WIDTH - 40, PANEL_HEIGHT)
	right.add_theme_constant_override("separation", 12)
	root.add_child(right)
	right.add_child(_label("Selected", FONT_SIZE, HEADING_COLOUR))
	_info = _label("", NOTE_FONT_SIZE, NOTE_COLOUR)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(0, INFO_MIN_HEIGHT)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_info)
	_both_ways = CheckBox.new()
	_both_ways.text = "Play both ways (you -> opponent, then back)"
	_both_ways.button_pressed = true
	_both_ways.focus_mode = Control.FOCUS_NONE
	_both_ways.add_theme_font_size_override("font_size", NOTE_FONT_SIZE)
	right.add_child(_both_ways)
	var play_btn := _button("Play (what the game uses)", _play_selected)
	play_btn.theme_type_variation = "PrimaryButton"
	right.add_child(play_btn)
	_old_new_box = VBoxContainer.new()
	_old_new_box.add_theme_constant_override("separation", 12)
	right.add_child(_old_new_box)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 12)
	_old_new_box.add_child(pair)
	for w in [["Play NEW", "new"], ["Play OLD", "old"]]:
		var b := _button(w[0], _play_selected.bind(w[1]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(b)
	_swap_btn = _button("Use OLD in game", _toggle_swap)
	_old_new_box.add_child(_swap_btn)
	right.add_child(_button("Play the next one", _play_next))
	right.add_child(_button("Close", close))
	_status = _label("", NOTE_FONT_SIZE, INFO_COLOUR)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status)
	_set_mode(Mode.ATTACKS)


# ============================================================
# LIST
# ============================================================

func _set_mode(m: int) -> void:
	_mode = m
	for i in _mode_buttons.size():
		_mode_buttons[i].set_pressed_no_signal(i == m)
	_fill()


func _fill() -> void:
	var vfx = main.attack_vfx
	if vfx == null:
		return
	var q := _search.text.strip_edges().to_lower()
	_list.clear()
	_rows.clear()
	var keys: Array = []
	match _mode:
		Mode.ATTACKS: keys = vfx.attack_names()
		Mode.SWAPPED: keys = vfx.swapped_names()
		Mode.EFFECTS: keys = vfx.recipe_ids()
		Mode.OLD_EFFECTS: keys = vfx.legacy.recipe_ids() if vfx.has_legacy() else []
		Mode.STATUS: keys = vfx.status_kinds()
		Mode.SOUNDS: keys = vfx.sound_clips()
	for k in keys:
		var text := str(k)
		var swapped := false
		if _is_attack_mode():
			var info: Dictionary = vfx.attack_info(text)
			swapped = vfx.is_swapped(text)
			text = "%s   ->   %s" % [k, str(info.get("anim", "?"))]
			if swapped:
				text += "   [OLD in game]"
		elif _mode == Mode.EFFECTS:
			var n: int = vfx.anim_users(text).size()
			if n > 0:
				text = "%s   (%d attack%s)" % [k, n, "" if n == 1 else "s"]
		if q != "" and not q in text.to_lower():
			continue
		_list.add_item(text)
		if swapped:
			_list.set_item_custom_fg_color(_list.item_count - 1, OLD_COLOUR)
		_rows.append(str(k))
	var want := str(_last_key.get(_mode, ""))
	var idx := _rows.find(want)
	if idx < 0 and not _rows.is_empty():
		idx = 0
	if idx >= 0:
		_list.select(idx)
		_list.ensure_current_is_visible()
	_status.text = "%d shown" % _rows.size()
	if _mode == Mode.OLD_EFFECTS and not vfx.has_legacy():
		_status.text = "The old animations' data is missing (Attack_Animation_Data/vfx_recipes.json)."
	_show_info()


func _selected_key() -> String:
	var sel := _list.get_selected_items()
	if sel.is_empty() or sel[0] >= _rows.size():
		return ""
	return _rows[sel[0]]


func _is_attack_mode() -> bool:
	return _mode == Mode.ATTACKS or _mode == Mode.SWAPPED


func _show_info() -> void:
	var key := _selected_key()
	var vfx = main.attack_vfx
	if _old_new_box != null and vfx != null:
		_old_new_box.visible = _is_attack_mode() and vfx.has_legacy()
		if key != "" and _is_attack_mode():
			var sw: bool = vfx.is_swapped(key)
			_swap_btn.text = "Swap back: use NEW in game" if sw else "Swap: use OLD in game"
			_swap_btn.add_theme_color_override("font_color", OLD_COLOUR if sw else DebugFormTheme.ON_BACKDROP)
	if key == "" or vfx == null:
		_info.text = ""
		return
	var lines: Array = []
	var recipe: Dictionary = {}
	match _mode:
		Mode.ATTACKS, Mode.SWAPPED:
			var info: Dictionary = vfx.attack_info(key)
			recipe = vfx.recipe_by_name(key, str(info.get("type", "Colorless")), int(info.get("cost", 1)))
			lines.append(key)
			lines.append("IN GAME: %s animation" % ("OLD" if vfx.is_swapped(key) else "NEW"))
			lines.append("New animation: %s   (chosen by: %s)" % [recipe.get("anim", "?"), info.get("how", "?")])
			var old: Dictionary = vfx.legacy_recipe(key)
			if not old.is_empty():
				var oi: Dictionary = vfx.legacy.attack_info(key)
				lines.append("Old animation: %s   (chosen by: %s)   body %s, reaction %s, element %s" % [old.get("_id", "?"),
					oi.get("how", "type fallback"), old.get("body", "none"), old.get("react", "knock"), old.get("element", "normal")])
			lines.append("Main type: %s   Usual cost: %s   Damaging: %s" % [info.get("type", "?"), info.get("cost", "?"), "yes" if info.get("dmg", false) else "no"])
			if info.has("status"):
				lines.append("Then plays: %s" % ", ".join(info["status"]))
			if info.get("bench", false):
				lines.append("(This attack also damages the Bench.)")
		Mode.EFFECTS:
			recipe = vfx.recipe_by_id(key)
			var pi: Dictionary = vfx.pack.info(key)
			lines.append(key)
			lines.append("%s   %d frames (%.2fs)   impact at frame %d%s   sheet: %s" % [pi.get("section", "?"), int(pi.get("frames", 0)),
				float(pi.get("frames", 0)) / 20.0, int(pi.get("impact", 0)), "   (on itself)" if pi.get("self", false) else "",
				pi.get("graphic", "-")])
			var users: Array = vfx.anim_users(key)
			if not users.is_empty():
				lines.append("Used by: %s%s" % [", ".join(users.slice(0, 12)), " ..." if users.size() > 12 else ""])
				lines.append("(Plays with the first one's element, reaction and sound.)")
		Mode.OLD_EFFECTS:
			var old: Dictionary = vfx.legacy.recipe_by_id(key)
			lines.append(key + "   (OLD Mystery Dungeon recipe)")
			lines.append("Body %s   Reaction %s   Element %s   %d step(s)" % [old.get("body", "none"), old.get("react", "knock"),
				old.get("element", "normal"), (old.get("steps", []) as Array).size()])
			lines.append("Swap an attack to its old animation from the Attacks tab.")
		Mode.STATUS:
			lines.append(key + "  (played when the condition lands)")
		Mode.SOUNDS:
			var si: Dictionary = vfx.sound_info(key)
			lines.append(key)
			lines.append("Length %.2fs   main hit at %.2fs   onsets %s" % [float(si.get("dur", 0)), float(si.get("hit", 0)), str(si.get("onsets", []))])
			lines.append("PLAY auditions it without the animation.")
	if not recipe.is_empty():
		var snd := str(recipe.get("_sfx", recipe.get("sfx", "-")))
		lines.append("Sound: %s%s" % [snd, "   (its own game move)" if recipe.has("_sfx") else ""])
		lines.append("")
		lines.append("Element: %s   Reaction: %s%s%s%s" % [recipe.get("element", "normal"), recipe.get("react", "knock"),
			(" x%d" % int(recipe["hits"])) if int(recipe.get("hits", 1)) > 1 else "",
			"   HEAVY" if str(recipe.get("power", "")) == "heavy" else "", "   + recoil" if recipe.get("recoil", false) else ""])
		for x in recipe.get("extras", []):
			lines.append("  then: " + str(x))
	_info.text = "\n".join(lines)


# ============================================================
# PLAYING
# ============================================================

func _play_next() -> void:
	var sel := _list.get_selected_items()
	var i: int = (sel[0] + 1) if not sel.is_empty() else 0
	if i >= _rows.size():
		return
	_list.select(i)
	_list.ensure_current_is_visible()
	_show_info()
	_play_selected()


## `which`: "new" / "old" plays that version of an attack; "" plays the one the game uses.
func _play_selected(which: String = "") -> void:
	if _playing:
		return
	var key := _selected_key()
	if key == "":
		return
	if _mode == Mode.SOUNDS:
		main.attack_vfx.audition(key)
		_status.text = "Playing: " + key
		return
	var a: card_object = main.player_active_pokemon
	var d: card_object = main.opponent_active_pokemon
	if a == null or d == null:
		_status.text = "Both players need an Active Pokémon on the board."
		_status.add_theme_color_override("font_color", BAD_COLOUR)
		return
	_status.add_theme_color_override("font_color", INFO_COLOUR)
	_last_key[_mode] = key
	_playing = true
	visible = false
	await _play_one_way(key, a, d, which)
	if _both_ways.button_pressed and is_inside_tree():
		await get_tree().create_timer(PAUSE_BETWEEN).timeout
		await _play_one_way(key, d, a, which)
	_playing = false
	if is_inside_tree():
		visible = true
		var ver := ""
		if _is_attack_mode():
			var w: String = which if which != "" else ("old" if main.attack_vfx.is_swapped(key) else "new")
			ver = "  (%s animation)" % w.to_upper()
		_status.text = "Played: " + key + ver


func _play_one_way(key: String, attacker: card_object, defender: card_object, which: String = "") -> void:
	var vfx = main.attack_vfx
	match _mode:
		Mode.ATTACKS, Mode.SWAPPED:
			await vfx.preview_attack(key, attacker, defender, which)
		Mode.EFFECTS:
			await vfx.play(attacker, defender, vfx.recipe_by_id(key), {"damage": vfx.PREVIEW_DAMAGE})
		Mode.OLD_EFFECTS:
			await vfx.legacy.play(attacker, defender, vfx.legacy.recipe_by_id(key), {"damage": vfx.PREVIEW_DAMAGE})
		Mode.STATUS:
			await vfx.preview_status(defender, key)


## Swaps the selected attack between its NEW and OLD animation in game (saved at once).
func _toggle_swap() -> void:
	var key := _selected_key()
	var vfx = main.attack_vfx
	if _playing or key == "" or not _is_attack_mode() or not vfx.has_legacy():
		return
	var on: bool = not vfx.is_swapped(key)
	if not vfx.set_swapped(key, on):
		_status.text = "Couldn't save the swap (attack_anim_swaps.json is only writable when run from the editor)."
		_status.add_theme_color_override("font_color", BAD_COLOUR)
		return
	_last_key[_mode] = key
	_fill()   # the row's tag / the Swapped tab
	_status.add_theme_color_override("font_color", INFO_COLOUR)
	_status.text = "%s now uses its %s animation in game." % [key, "OLD" if on else "NEW"]


func close() -> void:
	if _playing:
		return
	main.close_vfx_debugger()


# ============================================================
# INPUT / HELPERS
# ============================================================

func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.is_echo()):
		return
	if event.keycode == KEY_ESCAPE or (event.keycode == KEY_DELETE and _search.text == ""):
		get_viewport().set_input_as_handled()
		close()
	elif event.keycode in [KEY_UP, KEY_DOWN] and _rows.size() > 0:
		# Arrow keys move the list selection even while the search box has focus.
		get_viewport().set_input_as_handled()
		var sel := _list.get_selected_items()
		var i: int = sel[0] if not sel.is_empty() else 0
		i = clampi(i + (1 if event.keycode == KEY_DOWN else -1), 0, _rows.size() - 1)
		_list.select(i)
		_list.ensure_current_is_visible()
		_show_info()


func _label(text: String, font_size: int, colour: Color = DebugFormTheme.ON_BACKDROP) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	return label


## FOCUS_NONE: Space / Enter would otherwise press the last-clicked button again.
func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.pressed.connect(action)
	return button
