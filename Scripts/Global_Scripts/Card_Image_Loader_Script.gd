class_name CardDisplay
extends TextureRect

# Create a custom signal that will be emitted when this card is clicked to set this card as the "selected" card
signal card_clicked(clicked_card: card_object)

# Declare the card ID as a variable
var card_uid
var card_ref: card_object

# True while this card is showing a sleeve rather than its face — the opponent's hand,
# both players' prize cards, anything dealt face down. The hold-to-enlarge preview asks
# this before showing a card: a face-down card must stay unreadable, and an effect that
# reveals one re-renders it face up, which flips this back to false on its own.
var is_face_down: bool = false

# Set by whichever screen currently has a card preview open on top of the board.
# Static because it is a property of the game, not of any one card: card nodes sit deeper
# in the tree than the screen script, so their _input runs FIRST and the screen's "swallow
# everything while a preview is up" guard cannot reach them. This is that guard's other half.
static var zoom_active: bool = false

# The same guard for any OTHER full-screen match overlay that owns the board — currently
# the Caps Lock message log. Kept separate from zoom_active rather than shared, so closing
# one overlay can never clear the other one's block: they are opened and closed by
# different code paths and a single flag would let a stray _hide_card_zoom() unblock the
# board while the log is still on screen.
static var input_blocked: bool = false

## Whether Alt was held on the click card_clicked is being emitted for, read off the click event
## itself (Alt can read as "down" after an Alt-Tab ate its release). Alt+click on a Pokemon in play
## is what opens its viewer (the match's _handle_card_click).
static var last_click_alt: bool = false

# ISSUE #439: a transformed Pokémon (Fossil Ditto's Transform) periodically shows the card
# it REALLY is, fading in over the card it is copying. Phase-locked to the clock rather
# than a tween, because the board rebuilds its card nodes constantly and a tween would
# restart (and flash) on every rebuild. TWEAKABLE: the three timings and the peak alpha.
const UNDER_FLASH_IN   := 1.0   # fade in (ISSUE #439 retest: 0.5 -> 1.0)
const UNDER_FLASH_OUT  := 1.0   # fade straight back out (0.5 -> 1.0)
const UNDER_FLASH_GAP  := 2.5   # hidden this long before the next flash (5.0 -> 2.5)
const UNDER_FLASH_PEAK := 1.0
var _under_flash: TextureRect = null

# Animation and selection variables
var tween: Tween
var is_selected: bool = false
var original_modulate: Color

# Function to load the card image based on the UID (e.g Base1-1)
func load_card_image(card_passed_uid: String, card_target_size, card_object_ref: card_object = null, face_down: bool = false, sleeve_path: String = ""):
	# Store reference to the card object so we can emit it when clicked
	self.card_ref = card_object_ref
	# OLD ISSUE 309: Lt. Surge's Secret Plan — a face-down card on the Bench shows its back to everyone
	if card_object_ref != null and card_object_ref.secret_plan_face_down:
		face_down = true

	# Remembered so the preview can refuse to enlarge a card the player isn't allowed to see
	self.is_face_down = face_down

	# Store the card UID so we can access it later when clicked
	self.card_uid = card_passed_uid

	# Check the card_passed_uid to make sure it's valid and if not error out
	var split_uid = card_passed_uid.split("-")
	if split_uid.size() != 2:
		print("Invalid UID provided, card_uid:", card_passed_uid)
		return

	# Card details will be for example "Base1-1" "EX2-2"
	var card_set = split_uid[0]

	# Set the image to a null card in case there's any errors
	var card_image_path="res://Image_Assets/null.png"

	# Now find the image based on the card card_uid and size
	# If the image is only being displayed small then no point wasting resources loading large card images and shrinking them down.

	if card_target_size.x < 250 or card_target_size.y < 350:
		if face_down:
			card_image_path = sleeve_path if sleeve_path != "" else "res://Image_Assets/Sleeves/1_Default_English.png"
		else:
			card_image_path="res://Image_Assets/Card_Image_Library/"+card_set+"/Small/"+AssetLookup.card_image_name(card_passed_uid)+".png"
	else:
		if face_down:
			card_image_path = sleeve_path if sleeve_path != "" else "res://Image_Assets/Sleeves/1_Default_English.png"
		else:
			card_image_path="res://Image_Assets/Card_Image_Library/"+card_set+"/Large/"+AssetLookup.card_image_name(card_passed_uid)+".png"
	
	# Now find the image from the path provided. Small card art comes out of SceneCache's
	# card image cache (preloaded on background threads); sleeves and large art load directly.
	var card_texture = SceneCache.card_texture(card_image_path) if "/Small/" in card_image_path else load(card_image_path)
	
	# check that the file could be found and if so load the image
	if card_texture != null:
		
		# We want to resize the image to always be the correct dimensions
		# Therefore we start by gettting the original image dimensions
		var original_card_dimension_width = card_texture.get_width()
		var original_card_dimension_height = card_texture.get_height()
		
		# Calculate scale factor (use the smaller ratio to maintain aspect ratio)
		var scale_x = float(card_target_size.x) / float(original_card_dimension_width)
		var scale_y = float(card_target_size.y) / float(original_card_dimension_height)
		var scale_factor = min(scale_x, scale_y)
		
		# Calculate final size maintaining aspect ratio
		var final_width = int(original_card_dimension_width * scale_factor)
		var final_height = int(original_card_dimension_height * scale_factor)
		
		# Set the texture
		self.texture = card_texture
		
		# Set size
		self.custom_minimum_size = Vector2(final_width, final_height)
		
		# NEW: Set pivot point to center so scaling happens from center
		self.pivot_offset = Vector2(final_width / 2, final_height / 2)
		
		# Set stretch mode to scale proportionally
		self.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		
		# Set stretch mode to scale proportionally
		self.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		self.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		
	else:
		print("Error: Could not load card image at path: ", card_image_path)

	# ISSUE #439: only when this node is showing the COPIED face of a transformed card.
	var under_uid: String = ""
	if card_object_ref != null and not face_down and card_object_ref.is_ditto_transformed 			and card_passed_uid == card_object_ref.uid:
		under_uid = card_object_ref.ditto_original_uid
	_set_underlying_flash(under_uid, card_target_size)

	# CARD SHADOWS (2026-11-30): every card on the match board casts a soft shadow.
	# Only in a match - the deck builder, shops and so on keep their flat cards.
	# A card built off-tree (the bench / Active-focus slots are filled before the slot is
	# added) can't see the board yet, so check again once it joins the tree.
	if is_inside_tree():
		if _board_owner() != null:
			CardShadow.attach(self)
	elif not tree_entered.is_connected(_attach_shadow_if_board):
		tree_entered.connect(_attach_shadow_if_board, CONNECT_ONE_SHOT)


func _attach_shadow_if_board() -> void:
	if _board_owner() != null:
		CardShadow.attach(self)


## ISSUE #439: shows (or, with "", removes) the periodic fade-in of the card underneath.
func _set_underlying_flash(original_uid: String, card_target_size) -> void:
	if original_uid == "":
		if _under_flash != null and is_instance_valid(_under_flash):
			remove_child(_under_flash)
			_under_flash.queue_free()
		_under_flash = null
		set_process(false)
		return
	var split_uid := original_uid.split("-")
	if split_uid.size() != 2:
		return
	var size_dir: String = "Small" if (card_target_size.x < 250 or card_target_size.y < 350) else "Large"
	var path: String = "res://Image_Assets/Card_Image_Library/" + split_uid[0] + "/" + size_dir + "/" 			+ AssetLookup.card_image_name(original_uid) + ".png"
	var tex: Texture2D = SceneCache.card_texture(path) if size_dir == "Small" else load(path)
	if tex == null:
		return
	if _under_flash == null or not is_instance_valid(_under_flash):
		_under_flash = TextureRect.new()
		_under_flash.name = "UnderlyingFlash"
		_under_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_under_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_under_flash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_under_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_under_flash)
		print("ISSUE #439 FIX ACTIVE: underlying-card flash on ", card_uid, " (really ", original_uid, ")")
	_under_flash.texture = tex
	_under_flash.modulate.a = _under_flash_alpha()
	set_process(true)


func _under_flash_alpha() -> float:
	var cycle: float = UNDER_FLASH_IN + UNDER_FLASH_OUT + UNDER_FLASH_GAP
	var t: float = fmod(Time.get_ticks_msec() / 1000.0, cycle)
	if t < UNDER_FLASH_IN:
		return UNDER_FLASH_PEAK * (t / UNDER_FLASH_IN)
	t -= UNDER_FLASH_IN
	if t < UNDER_FLASH_OUT:
		return UNDER_FLASH_PEAK * (1.0 - t / UNDER_FLASH_OUT)
	return 0.0


func _process(_delta: float) -> void:
	if _under_flash == null or not is_instance_valid(_under_flash):
		set_process(false)
		return
	_under_flash.modulate.a = _under_flash_alpha()

# Apply animation and colour effects to show selected card
# Apply visual effect when card is selected
func set_selected(selected: bool) -> void:
	is_selected = selected
	
	if selected:
		# Kill any existing tween to prevent conflicts
		if tween:
			tween.kill()
		
		# Store original color BEFORE starting animation if not already stored
		if original_modulate == Color(0, 0, 0, 0):
			original_modulate = Color.WHITE
		
		# Create new tween for smooth animation
		tween = create_tween()
		tween.set_loops()  # Loop the animation
		
		# Glow and scale happen simultaneously
		tween.tween_property(self, "modulate", Color.WHITE * 1.4, 0.5)
		tween.parallel().tween_property(self, "scale", Vector2(1.03, 1.03), 0.5)
		
		# Return to normal - glow and scale happen simultaneously
		tween.tween_property(self, "modulate", Color.WHITE * 1.0, 0.5)
		tween.parallel().tween_property(self, "scale", Vector2(1.0, 1.0), 0.5)
		
	else:
		# Kill the tween animation
		if tween:
			tween.kill()
			tween = null
		
		# Restore original appearance immediately
		modulate = Color.WHITE
		scale = Vector2(1.0, 1.0)
		
# This function script is used to determine when a card is clicked			
func _input(event: InputEvent) -> void:
	# A card preview is open over the top of everything — clicking to close it must not
	# also pick this card up underneath. See the zoom_active declaration above for why the
	# screen script cannot block this on its own.
	if zoom_active or input_blocked:
		return

	if event is InputEventMouseButton and event.pressed:
		# ISSUE #92 FIX: the mouse wheel is delivered as an InputEventMouseButton with pressed == true,
		# so scrolling with the cursor over a card counted as clicking that card and emitted
		# card_clicked — scrolling a hand of 8+ cards kept selecting whichever card was under the
		# cursor. Scrolling is not a click.
		# The same test now also drops the MIDDLE button, which has no job anywhere in the game and
		# was otherwise landing here as an ordinary click. Both live in UIInput so there is one
		# definition of "this mouse button does nothing" rather than a list copied per call site.
		if UIInput.is_inert_mouse_button(event):
			return
		# Check if the click is actually on this card
		if get_global_rect().has_point(event.position):
			
			# Check the whole ancestor chain, not just the immediate parent — a hidden
			# container further up the tree (e.g. show_enlarged_array_selection_mode hiding
			# the prize-card containers) still leaves this card's own get_global_rect() at its
			# last on-screen position, so a stale card here would otherwise silently eat clicks
			# meant for whatever new array is now drawn over that same screen area.
			if not is_visible_in_tree():
				return
			# A menu over the board (pause, Options, forfeit, match log...) owns the click: this
			# card is underneath it. See the match's board_click_covered().
			var board := _board_owner()
			if board != null and board.board_click_covered(self):
				print("CARD CLICK GUARD: click under a menu ignored (", card_ref.metadata.get("name", "") if card_ref != null else "", ")")
				return

			last_click_alt = (event as InputEventMouseButton).alt_pressed
			card_clicked.emit(card_ref)
			# A double-click plays the card from inside that signal, and playing it rebuilds
			# the hand -- this node can already be out of the tree, where get_tree() is null.
			if not is_inside_tree():
				return

			# AUDIT 2026-11-24: removed a selection-mode block here that never ran - it looked the match up as
			# root.get_child(0) (that is the first autoload) and used has_method() on a variable (always false).

## The match screen this card sits on (the nearest ancestor that can say whether a menu covers
## the board), or null outside a match - the deck builder, shops and so on.
func _board_owner() -> Node:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("board_click_covered"):
			return n
		n = n.get_parent()
	return null

# On card load...
func _ready() -> void:
	# Allow mouse input to pass through to this TextureRect
	mouse_filter = MOUSE_FILTER_PASS
