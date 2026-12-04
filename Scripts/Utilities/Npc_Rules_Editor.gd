extends VBoxContainer

## The character form's IF -> THEN section (CharacterEditor, N/M in the F placement tool), 2026-12-04.
## Preloaded, no class_name, like Opponent_Rules_Editor.
##
##   setup(is_opponent, self_name, names)   names = every character key (for "Has talked to / beaten")
##   load_from(requires_raw, reactions)     a resolved body's `requires` and `reactions`
##   requires() -> Variant                  what to write as `requires` (null = always on the map)
##   reactions() -> Array                   the IF -> THEN rules ([] for opponents)
##   problems() -> Array                    what is still missing, for the form's status line
##   signal changed
##
## Two parts:
##   ON THE MAP ONLY IF  - `requires`, checked when the map loads (spawn / despawn). Opponents get only this.
##   IF -> THEN          - `reactions`, checked every time the player talks to them (NPCs only).
## Formats: Npc_Conditions.gd. Trades: "base2-68 x2, base3-50" in the two boxes (1-4 cards a side).

signal changed

# ---- tweakables -------------------------------------------------------------
const FONT_SIZE := 21
const TEXT_HEIGHT := 74
const VALUE_WIDTH := 420
const RULE_BG := Color(0.11, 0.12, 0.17)
const RULE_EDGE := Color(0.31, 0.34, 0.44)
const THEN_COLOUR := Color(1.0, 0.80, 0.40)
## Gift types a rule can hand over (the same list as the form's own Gift section).
const GIFTS := [["none", "Nothing"], ["card", "Cards"], ["coin", "Coin"], ["costume", "Costume"],
	["sleeve", "Sleeve"], ["pack", "Packs"], ["available_pack", "Shop unlock"]]
const MAX_TRADE_CARDS := 4
const SELF_LABEL := "THIS NPC"
# -----------------------------------------------------------------------------

var _is_opponent := false
var _self_name := ""
var _names: Array = []
var _spawn_box: VBoxContainer = null
var _spawn_rows: VBoxContainer = null
var _spawn_locked_raw: Variant = null   # an "any"-style gate the rows cannot show: kept as it is
var _spawn_locked := false
var _rules_box: VBoxContainer = null
var _rules: Array = []                  # one Dictionary of widgets per rule block
var _pickers: Array = []
var _medal_items: Array = []            # [label, medal id, tier]


func setup(is_opponent: bool, self_name: String, names: Array) -> void:
	_is_opponent = is_opponent
	_self_name = self_name
	_names = names.duplicate()
	_names.sort_custom(func(a, b): return str(a).naturalnocasecmp_to(str(b)) < 0)
	add_theme_constant_override("separation", 8)
	_build_medal_items()

	add_child(_heading("On the map only if  (checked when the map loads)"))
	add_child(_hint("Leave empty to always be here (on their days and times). Tick NOT to make them leave instead - e.g. NOT Has beaten THIS NPC = gone once beaten."))
	_spawn_box = VBoxContainer.new()
	add_child(_spawn_box)
	_spawn_rows = VBoxContainer.new()
	_spawn_rows.add_theme_constant_override("separation", 6)
	_spawn_box.add_child(_spawn_rows)
	_spawn_box.add_child(_add_button("+ Add condition", func(): _add_condition_row(_spawn_rows, {})))

	if _is_opponent:
		return
	add_child(_heading("IF -> THEN  (checked every time you talk to them)"))
	add_child(_hint("Rules are checked top to bottom; the first whose IF is true replaces their normal lines, gift and trade above. All conditions in one rule must be true. \"Has talked to THIS NPC\" is false on the very first talk - use it to hide something for the second visit."))
	_rules_box = VBoxContainer.new()
	_rules_box.add_theme_constant_override("separation", 12)
	add_child(_rules_box)
	add_child(_add_button("+ Add IF -> THEN rule", func(): _add_rule({})))


## A new character only gets its key when the form is confirmed.
func set_self_name(self_name: String) -> void:
	_self_name = self_name


func load_from(requires_raw: Variant, reactions: Variant) -> void:
	var rows = NpcConditions.requires_to_rows(requires_raw)
	if rows == null:
		# Can't be shown as rows (an "any of" gate) -- keep it exactly as it is.
		_spawn_locked = true
		_spawn_locked_raw = requires_raw
		for child in _spawn_box.get_children():
			child.visible = false
		var note := _hint("Keeps the gate already in the file (edit it there):  " + JSON.stringify(requires_raw))
		_spawn_box.add_child(note)
	else:
		for row in rows:
			_add_condition_row(_spawn_rows, row)
	if _is_opponent or not reactions is Array:
		return
	for rule in reactions:
		if rule is Dictionary:
			_add_rule(rule)


# ============================================================
# READING BACK
# ============================================================

func requires() -> Variant:
	if _spawn_locked:
		return _spawn_locked_raw
	var rows: Array = []
	for row in _spawn_rows.get_children():
		var c := _read_condition(row, true)
		if not c.is_empty():
			rows.append(c)
	return NpcConditions.rows_to_requires(rows)


func reactions() -> Array:
	var out: Array = []
	for r in _rules:
		var rule: Dictionary = {"id": r["id"]}
		var conds: Array = []
		for row in r["conds"].get_children():
			var c := _read_condition(row, false)
			if not c.is_empty():
				conds.append(c)
		if not conds.is_empty():
			rule["if"] = conds
		if r["every"].button_pressed:
			rule["every_time"] = true
		var first: String = r["first"].text.strip_edges()
		var after: String = r["after"].text.strip_edges()
		if first != "": rule["first"] = first
		if after != "": rule["after"] = after
		var gift: String = GIFTS[r["gift"].selected][0]
		if gift != "none":
			rule["gift_type"] = gift
			rule["gift_value"] = r["gift_value"].text.strip_edges()
		if r["trade_on"].button_pressed:
			rule["trade"] = {"give": parse_cards(r["give"].text), "receive": parse_cards(r["receive"].text)}
		if r["despawn"].button_pressed:
			rule["despawn"] = true
		out.append(rule)
	return out


func problems() -> Array:
	var out: Array = []
	for row in _spawn_rows.get_children():
		var p := _row_problem(row)
		if p != "":
			out.append("map condition: " + p)
	for i in _rules.size():
		var r: Dictionary = _rules[i]
		var tag := "rule %d" % (i + 1)
		for row in r["conds"].get_children():
			var p := _row_problem(row)
			if p != "":
				out.append("%s: %s" % [tag, p])
		var gift: String = GIFTS[r["gift"].selected][0]
		if gift != "none" and r["gift_value"].text.strip_edges() == "":
			out.append("%s: what the gift is" % tag)
		if r["trade_on"].button_pressed:
			for side in ["give", "receive"]:
				var p2 := trade_problem(r[side].text)
				if p2 != "":
					out.append("%s: %s (%s)" % [tag, p2, "you give" if side == "give" else "you get"])
		if r["first"].text.strip_edges() == "" and gift == "none" and not r["trade_on"].button_pressed \
				and not r["despawn"].button_pressed:
			out.append("%s: something to say or do" % tag)
	return out


# ============================================================
# TRADES (shared with the form's own Gift section)
# ============================================================

static var _count_re: RegEx = null

## "base2-68 x2, base3-50" -> {"base2-68": 2, "base3-50": 1}
static func parse_cards(text: String) -> Dictionary:
	if _count_re == null:
		_count_re = RegEx.create_from_string("^(\\S+)\\s*[xX]\\s*(\\d+)$")
	var out: Dictionary = {}
	for raw in text.split(","):
		var part := raw.strip_edges()
		if part == "":
			continue
		var count := 1
		var m := _count_re.search(part)
		if m != null:
			part = m.get_string(1)
			count = maxi(1, int(m.get_string(2)))
		var dash := part.find("-")
		if dash > 0:
			part = part.substr(0, dash).to_lower() + part.substr(dash)
		out[part] = int(out.get(part, 0)) + count
	return out


static func cards_text(counts: Variant) -> String:
	if not counts is Dictionary:
		return ""
	var parts: Array = []
	for cid in counts:
		var n := int(counts[cid])
		parts.append(str(cid) if n <= 1 else "%s x%d" % [cid, n])
	return ", ".join(parts)


## "" when fine.
static func trade_problem(text: String) -> String:
	var cards := parse_cards(text)
	if cards.is_empty():
		return "which cards"
	var total := 0
	for cid in cards:
		total += int(cards[cid])
		if MapManager.card_friendly_name(str(cid)) == str(cid):
			return "unknown card %s" % cid
	if total > MAX_TRADE_CARDS:
		return "at most %d cards a side" % MAX_TRADE_CARDS
	return ""


## "Jungle Victreebel x2, Fossil Kabuto" -- what the player will see.
static func cards_preview(text: String) -> String:
	var cards := parse_cards(text)
	var parts: Array = []
	for cid in cards:
		var name := MapManager.card_friendly_name(str(cid))
		var n := int(cards[cid])
		parts.append(name if n <= 1 else "%s x%d" % [name, n])
	return ", ".join(parts)


## Two boxes (player gives / player gets) with a live preview of the friendly names.
## Returns {"box", "give", "receive"}.
static func make_trade_fields(on_change: Callable) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var out := {"box": box}
	for side in ["give", "receive"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var cap := Label.new()
		cap.text = "Player gives" if side == "give" else "Player gets"
		cap.custom_minimum_size = Vector2(150, 0)
		cap.add_theme_font_size_override("font_size", FONT_SIZE)
		row.add_child(cap)
		var edit := LineEdit.new()
		edit.placeholder_text = "Card ids, like  base2-68 x2, base3-50  (1-4 cards)"
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.add_theme_font_size_override("font_size", FONT_SIZE)
		row.add_child(edit)
		box.add_child(row)
		var preview := Label.new()
		preview.add_theme_font_size_override("font_size", FONT_SIZE - 3)
		preview.add_theme_color_override("font_color", DebugFormTheme.INK_DIM)
		preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(preview)
		edit.text_changed.connect(func(t: String):
			var p := trade_problem(t)
			preview.text = ("   " + cards_preview(t)) if p == "" else ("   " + p if t.strip_edges() != "" else "")
			preview.add_theme_color_override("font_color", DebugFormTheme.INK_DIM if p == "" else DebugFormTheme.WARN)
			on_change.call())
		out[side] = edit
	return out


# ============================================================
# CONDITION ROWS
# ============================================================

func _add_condition_row(parent: VBoxContainer, cond: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var neg := CheckBox.new()
	neg.text = "NOT"
	neg.add_theme_font_size_override("font_size", FONT_SIZE)
	neg.button_pressed = bool(cond.get("not", false))
	neg.toggled.connect(func(_p): changed.emit())
	row.add_child(neg)

	var type_pick := OptionButton.new()
	type_pick.add_theme_font_size_override("font_size", FONT_SIZE)
	type_pick.custom_minimum_size = Vector2(330, 0)
	type_pick.fit_to_longest_item = false
	var types: Array = NpcConditions.EDITOR_TYPES.keys()
	for t in types:
		type_pick.add_item(str(NpcConditions.EDITOR_TYPES[t][0]))
	var t0 := str(cond.get("type", "npc_met"))
	type_pick.select(maxi(0, types.find(t0)))
	row.add_child(type_pick)
	row.set_meta("types", types)

	var value_slot := HBoxContainer.new()
	value_slot.add_theme_constant_override("separation", 8)
	value_slot.custom_minimum_size = Vector2(VALUE_WIDTH + 200, 0)
	row.add_child(value_slot)
	row.set_meta("slot", value_slot)
	row.set_meta("neg", neg)
	row.set_meta("type_pick", type_pick)

	var remove := Button.new()
	remove.text = "Remove"
	remove.add_theme_font_size_override("font_size", FONT_SIZE - 2)
	remove.pressed.connect(func():
		row.queue_free()
		await get_tree().process_frame
		changed.emit())
	row.add_child(remove)

	type_pick.item_selected.connect(func(idx: int):
		_build_value(row, str(types[idx]), {})
		changed.emit())
	_build_value(row, str(types[type_pick.selected]), cond)
	parent.add_child(row)
	changed.emit()


func _build_value(row: HBoxContainer, type: String, cond: Dictionary) -> void:
	var slot: HBoxContainer = row.get_meta("slot")
	for c in slot.get_children():
		c.queue_free()
	row.set_meta("type", type)
	var kind := str(NpcConditions.EDITOR_TYPES[type][1])
	row.set_meta("kind", kind)
	match kind:
		"person":
			var pick := _option([SELF_LABEL] + _names)
			var target := str(cond.get("target", NpcConditions.SELF))
			if target == NpcConditions.SELF or target == _self_name:
				target = SELF_LABEL
			_select_text(pick, target)
			slot.add_child(pick)
			row.set_meta("value", pick)
		"medal":
			var labels: Array = []
			for m in _medal_items:
				labels.append(m[0])
			var mp := _option(labels)
			for i in _medal_items.size():
				if _medal_items[i][1] == str(cond.get("medal", "")) and int(_medal_items[i][2]) == int(cond.get("tier", -1)):
					mp.select(i)
			slot.add_child(mp)
			row.set_meta("value", mp)
		"costume", "coin", "sleeve", "pokemon":
			var btn := Button.new()
			btn.add_theme_font_size_override("font_size", FONT_SIZE)
			btn.custom_minimum_size = Vector2(VALUE_WIDTH, 0)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.clip_text = true
			var v := str(cond.get("target", ""))
			btn.set_meta("value", v)
			btn.text = v if v != "" else ("ANY Pokémon" if kind == "pokemon" else "Choose...")
			btn.pressed.connect(_open_picker.bind(btn, kind))
			slot.add_child(btn)
			if kind == "pokemon":
				var any := Button.new()
				any.text = "Any"
				any.add_theme_font_size_override("font_size", FONT_SIZE - 2)
				any.pressed.connect(func():
					btn.set_meta("value", "")
					btn.text = "ANY Pokémon"
					changed.emit())
				slot.add_child(any)
			row.set_meta("value", btn)
		"card":
			var id_edit := LineEdit.new()
			id_edit.placeholder_text = "card id, like base2-68"
			id_edit.custom_minimum_size = Vector2(220, 0)
			id_edit.add_theme_font_size_override("font_size", FONT_SIZE)
			id_edit.text = str(cond.get("card", ""))
			slot.add_child(id_edit)
			var count := _spin(1, 60, int(cond.get("count", 1)))
			slot.add_child(count)
			var name_label := Label.new()
			name_label.add_theme_font_size_override("font_size", FONT_SIZE - 3)
			name_label.add_theme_color_override("font_color", DebugFormTheme.INK_DIM)
			name_label.custom_minimum_size = Vector2(260, 0)
			name_label.clip_text = true
			slot.add_child(name_label)
			var refresh := func(t: String):
				var friendly := MapManager.card_friendly_name(t.strip_edges())
				name_label.text = friendly if friendly != t.strip_edges() else ("unknown card" if t.strip_edges() != "" else "")
				changed.emit()
			id_edit.text_changed.connect(refresh)
			refresh.call(id_edit.text)
			row.set_meta("value", id_edit)
			row.set_meta("count", count)
		"number":
			var spin := _spin(0, 999999, int(cond.get("min", 1)))
			slot.add_child(spin)
			row.set_meta("value", spin)
		"flag":
			var flag := LineEdit.new()
			flag.placeholder_text = "flag key, like gym_challenge_complete"
			flag.custom_minimum_size = Vector2(VALUE_WIDTH, 0)
			flag.add_theme_font_size_override("font_size", FONT_SIZE)
			flag.text = str(cond.get("flag", ""))
			flag.text_changed.connect(func(_t): changed.emit())
			slot.add_child(flag)
			row.set_meta("value", flag)


## The row as a condition dict. `for_spawn`: THIS NPC is written as the real name (the map-load gate
## is evaluated without knowing who it belongs to); in a rule it stays "@self".
func _read_condition(row: Node, for_spawn: bool) -> Dictionary:
	if row.is_queued_for_deletion() or not row.has_meta("type"):
		return {}
	var type := str(row.get_meta("type"))
	var kind := str(row.get_meta("kind"))
	var w = row.get_meta("value")
	if w == null or not is_instance_valid(w):
		return {}
	var c: Dictionary = {"type": type}
	match kind:
		"person":
			var t := _option_text(w)
			if t == SELF_LABEL:
				t = _self_name if for_spawn else NpcConditions.SELF
			c["target"] = t
		"medal":
			if w.selected < 0 or w.selected >= _medal_items.size():
				return {}
			c["medal"] = _medal_items[w.selected][1]
			c["tier"] = int(_medal_items[w.selected][2])
		"costume", "coin", "sleeve", "pokemon":
			c["target"] = str(w.get_meta("value", ""))
		"card":
			c["card"] = w.text.strip_edges()
			c["count"] = int(row.get_meta("count").value)
		"number":
			c["min"] = int(w.value)
		"flag":
			c["flag"] = w.text.strip_edges()
	if row.get_meta("neg").button_pressed:
		c["not"] = true
	return c


func _row_problem(row: Node) -> String:
	if row.is_queued_for_deletion() or not row.has_meta("kind"):
		return ""
	var c := _read_condition(row, false)   # THIS NPC = "@self" here (a new character has no key yet)
	match str(row.get_meta("kind")):
		"person":
			if str(c.get("target", "")) == "":
				return "who"
		"costume", "coin", "sleeve":
			if str(c.get("target", "")) == "":
				return "which " + str(row.get_meta("kind"))
		"card":
			var cid := str(c.get("card", ""))
			if cid == "" or MapManager.card_friendly_name(cid) == cid:
				return "a real card id"
		"flag":
			if str(c.get("flag", "")) == "":
				return "a flag key"
		"medal":
			if c.is_empty():
				return "which medal"
	return ""


# ============================================================
# RULE BLOCKS
# ============================================================

func _add_rule(rule: Dictionary) -> void:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = RULE_BG
	sb.border_color = RULE_EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	var r: Dictionary = {"panel": panel}
	r["id"] = str(rule.get("id", "r%x" % (Time.get_ticks_usec() + randi() % 4096)))

	var top := HBoxContainer.new()
	var title := Label.new()
	title.add_theme_font_size_override("font_size", FONT_SIZE + 2)
	title.add_theme_color_override("font_color", THEN_COLOUR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	r["title"] = title
	top.add_child(_small_button("Move up", func(): _move_rule(panel, -1)))
	top.add_child(_small_button("Move down", func(): _move_rule(panel, 1)))
	top.add_child(_small_button("Remove rule", func(): _remove_rule(panel)))
	col.add_child(top)

	col.add_child(_label("IF all of these are true  (none = always):"))
	var conds := VBoxContainer.new()
	conds.add_theme_constant_override("separation", 6)
	col.add_child(conds)
	r["conds"] = conds
	col.add_child(_add_button("+ Add condition", func(): _add_condition_row(conds, {})))

	var every := CheckBox.new()
	every.text = "Check on every interaction  (unticked: once it has happened, it stays that way even if the IF stops being true)"
	every.add_theme_font_size_override("font_size", FONT_SIZE)
	every.button_pressed = bool(rule.get("every_time", false))
	every.toggled.connect(func(_p): changed.emit())
	col.add_child(every)
	r["every"] = every

	var then_label := _label("THEN:")
	then_label.add_theme_color_override("font_color", THEN_COLOUR)
	col.add_child(then_label)
	var texts := HBoxContainer.new()
	texts.add_theme_constant_override("separation", 20)
	r["first"] = _text_box(texts, "First time it happens  (with a trade: every talk until traded)", str(rule.get("first", "")))
	r["after"] = _text_box(texts, "Every time after that  (empty = say the first line again)", str(rule.get("after", "")))
	col.add_child(texts)

	var gift_row := HBoxContainer.new()
	gift_row.add_theme_constant_override("separation", 10)
	gift_row.add_child(_label("Give gift (once)"))
	var labels: Array = []
	for g in GIFTS:
		labels.append(g[1])
	var gift := _option(labels)
	gift.custom_minimum_size = Vector2(220, 0)
	var g0 := str(rule.get("gift_type", "none"))
	for i in GIFTS.size():
		if GIFTS[i][0] == g0:
			gift.select(i)
	gift_row.add_child(gift)
	var gift_value := LineEdit.new()
	gift_value.placeholder_text = "card ids / coin / costume / sleeve / packs / pack to unlock"
	gift_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gift_value.add_theme_font_size_override("font_size", FONT_SIZE)
	gift_value.text = str(rule.get("gift_value", ""))
	gift_value.text_changed.connect(func(_t): changed.emit())
	gift_row.add_child(gift_value)
	var gift_pick := _small_button("Pick...", func():
		var kinds := {"coin": "coin", "costume": "costume", "sleeve": "sleeve"}
		var g: String = GIFTS[gift.selected][0]
		if kinds.has(g):
			_open_picker(gift_value, kinds[g]))
	gift_row.add_child(gift_pick)
	var sync_gift := func(_i := 0):
		var g: String = GIFTS[gift.selected][0]
		gift_value.visible = g != "none"
		gift_pick.visible = g in ["coin", "costume", "sleeve"]
		changed.emit()
	gift.item_selected.connect(sync_gift)
	sync_gift.call()
	col.add_child(gift_row)
	r["gift"] = gift
	r["gift_value"] = gift_value

	var trade_on := CheckBox.new()
	trade_on.text = "Enable a card trade  (the trade screen opens with the first line)"
	trade_on.add_theme_font_size_override("font_size", FONT_SIZE)
	col.add_child(trade_on)
	var tf := make_trade_fields(func(): changed.emit())
	col.add_child(tf["box"])
	var trade = rule.get("trade", {})
	if trade is Dictionary and not trade.is_empty():
		trade_on.button_pressed = true
		tf["give"].text = cards_text(trade.get("give", {}))
		tf["receive"].text = cards_text(trade.get("receive", {}))
		tf["give"].text_changed.emit(tf["give"].text)
		tf["receive"].text_changed.emit(tf["receive"].text)
	tf["box"].visible = trade_on.button_pressed
	trade_on.toggled.connect(func(p: bool):
		tf["box"].visible = p
		changed.emit())
	r["trade_on"] = trade_on
	r["give"] = tf["give"]
	r["receive"] = tf["receive"]

	var despawn := CheckBox.new()
	despawn.text = "Despawn this NPC afterwards  (fades out when the box closes; gone for good)"
	despawn.add_theme_font_size_override("font_size", FONT_SIZE)
	despawn.button_pressed = bool(rule.get("despawn", false))
	despawn.toggled.connect(func(_p): changed.emit())
	col.add_child(despawn)
	r["despawn"] = despawn

	_rules.append(r)
	_rules_box.add_child(panel)
	for c in rule.get("if", []):
		if c is Dictionary:
			_add_condition_row(conds, c)
	_retitle()
	changed.emit()


func _move_rule(panel: Control, step: int) -> void:
	var i := -1
	for k in _rules.size():
		if _rules[k]["panel"] == panel:
			i = k
	var j := i + step
	if i < 0 or j < 0 or j >= _rules.size():
		return
	var r = _rules[i]
	_rules[i] = _rules[j]
	_rules[j] = r
	_rules_box.move_child(panel, j)
	_retitle()
	changed.emit()


func _remove_rule(panel: Control) -> void:
	for k in _rules.size():
		if _rules[k]["panel"] == panel:
			_rules.remove_at(k)
			break
	panel.queue_free()
	_retitle()
	changed.emit()


func _retitle() -> void:
	for k in _rules.size():
		_rules[k]["title"].text = "RULE %d" % (k + 1)


# ============================================================
# PICKERS + SMALL HELPERS
# ============================================================

func _open_picker(target: Control, kind: String) -> void:
	var k: int = {"coin": AssetPickerOverlay.Kind.COIN, "costume": AssetPickerOverlay.Kind.COSTUME,
		"sleeve": AssetPickerOverlay.Kind.SLEEVE, "pokemon": AssetPickerOverlay.Kind.POKEMON}[kind]
	var current := str(target.get_meta("value", "")) if target is Button else str(target.text)
	var picker := AssetPickerOverlay.new()
	get_tree().current_scene.add_child(picker)
	_pickers.append(picker)
	picker.picked.connect(func(value: String):
		if target is Button:
			target.set_meta("value", value)
			target.text = value
		else:
			target.text = value
		changed.emit())
	picker.setup(k, current)


func _exit_tree() -> void:
	for p in _pickers:
		if p != null and is_instance_valid(p):
			p.queue_free()
	_pickers.clear()


func _build_medal_items() -> void:
	_medal_items = []
	for def in MedalData.all():
		if not def is Dictionary:
			continue
		var id := str(def.get("id", ""))
		var name := str(def.get("name", id))
		_medal_items.append(["ANY %s" % name, id, -1])
		if MedalData.is_tiered(def):
			for t in MedalData.tier_count(def):
				_medal_items.append(["%s %s (or better)" % [MedalData.grade_name(def, t), name], id, t])


func _heading(text: String) -> Control:
	var h := DebugFormTheme.heading(text)
	h.get_child(0).add_theme_font_size_override("font_size", FONT_SIZE)
	return h


func _hint(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", FONT_SIZE - 3)
	l.add_theme_color_override("font_color", DebugFormTheme.INK_DIM)
	return l


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	return l


func _add_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", FONT_SIZE)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(cb)
	return b


func _small_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", FONT_SIZE - 2)
	b.pressed.connect(cb)
	return b


func _option(items: Array) -> OptionButton:
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", FONT_SIZE)
	o.fit_to_longest_item = false
	o.clip_text = true
	o.custom_minimum_size = Vector2(VALUE_WIDTH, 0)
	for it in items:
		o.add_item(str(it))
	o.item_selected.connect(func(_i): changed.emit())
	return o


func _option_text(o: OptionButton) -> String:
	if o.selected < 0:
		return ""
	return o.get_item_text(o.selected)


func _select_text(o: OptionButton, text: String) -> void:
	for i in o.item_count:
		if o.get_item_text(i) == text:
			o.select(i)
			return
	if text != "":
		o.add_item(text)   # a name no file lists any more: keep it rather than lose it
		o.select(o.item_count - 1)


func _spin(lo: int, hi: int, v: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.value = v
	s.custom_minimum_size = Vector2(130, 0)
	s.get_line_edit().add_theme_font_size_override("font_size", FONT_SIZE)
	s.value_changed.connect(func(_v): changed.emit())
	return s


func _text_box(parent: Control, caption: String, value: String) -> TextEdit:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_label(caption))
	var t := TextEdit.new()
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.custom_minimum_size = Vector2(0, TEXT_HEIGHT)
	t.add_theme_font_size_override("font_size", FONT_SIZE)
	t.text = value
	t.text_changed.connect(func(): changed.emit())
	box.add_child(t)
	parent.add_child(box)
	return t
